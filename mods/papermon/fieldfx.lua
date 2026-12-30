-- Gen1Recomp presents a claimed field directly, then draws its UI. Put
-- the host's field-only effects on the same image, including the frame
-- where the encounter begins. Never tick or change the effect state.
local G=love.graphics
local Transition=require("src.core.game3.battle_transition")
local Fade=require("src.ui.game3.fade")
local Native=require("src.core.game3.field_view")
local Effects=require("src.core.game3.field_effects")
local Display=require("src.core.game3.display")
local Weather=require("src.core.game3.weather")
local FieldWeather=require("src.core.game3.field_weather")
local Pipelines=require("src.render.Pipelines")
local Hooks=require("src.mods.Runtime")
local _,module=...
local Targets=module("targets")
local FX={}
local effects,fallback,backdrop,mirrored

local function reset()
    G.origin()
    G.setColorMask(true,true,true,true)
    G.setMeshCullMode("none")
    G.setDepthMode()
    G.setShader()
    G.setScissor()
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha")
end
-- Hosts predating the transition flag clear claimed fields to opaque white.
-- Replay just the overlay on transparency before sampling it in the 3D pass.
function FX.prepare(ctx)
    if not ctx.claimed or ctx.transition~=nil then return end
    G.setCanvas(ctx.worldCanvas)
    G.clear(0,0,0,0)
    Effects.drawOverlay(ctx.cam.x,ctx.cam.y)
end

-- A claimed field starts transparent on hosts with the transition flag.
-- Check the CPU counters before any of our own draws. Flush queued sprites
-- first so this also detects overlays supplied by other mods.
local stats={}
function FX.emptyOverlay(ctx)
    if not ctx.claimed or ctx.actorMode~="mod" or ctx.transition~=false then return false end
    if not G.flushBatch or not G.getStats then return false end
    G.flushBatch()
    return G.getStats(stats).drawcalls==0
end

-- Only hand out a cached image when every remaining consumer will leave
-- it alone. Weather, wipes and custom passes get their own writable canvas.
function FX.canShare()
    if Fade.barnDoorWipeActive() or not FieldWeather.getWeather or not Weather.rseEngine or Weather.rseEngine() then return false end
    local w=FieldWeather.getWeather()
    if not w or w~=Weather.NONE and w~=Weather.SUNNY then return false end
    if not Hooks.wantsHook or Hooks.wantsHook("render.compose") or not Pipelines.list then return false end
    for _,entry in ipairs(Pipelines.list()) do
        -- Our own present pass only reads the composite and never writes
        -- to the field, so it is safe to keep the cached room.
        if entry.def.worldPresent or entry.def.present and entry.id~="papermon:cathode" then return false end
    end
    return true
end

-- Only scenery receives FireRed's poison pulse. Keep its original depth
-- attached when drawing the unpixelated actors, doors and field effects.
function FX.mosaicLevel()
    return Native.bgMosaicLevel and Native.bgMosaicLevel() or 0
end
local backgroundTargets={{"view",1,"nearest"},{"depth",1,"nearest","depth24",false}}
function FX.background(view,final,depth)
    if depth then return final,depth end
    -- Compact devices normally use transient depth. For a pulse it must
    -- survive the switch from the background image to the main field.
    local w,h=view:getDimensions()
    backdrop=Targets.group(backdrop,w,h,backgroundTargets)
    return backdrop.view,backdrop.depth
end
local uGameSize,uOrigin,mosaicTarget={0,0},{0,0},{nil,depthstencil=nil}
function FX.mosaic(ctx,level,shader,background,view,depth)
    local block=level+1
    local ox,oy=math.floor((ctx.vw-Display.W)/2),math.floor((ctx.vh-Display.H)/2)
    uGameSize[1],uGameSize[2]=ctx.vw,ctx.vh
    uOrigin[1],uOrigin[2]=ox%block,oy%block
    shader:send("gameSize",uGameSize)
    shader:send("origin",uOrigin)
    shader:send("blockSize",block)
    mosaicTarget[1],mosaicTarget.depthstencil=view,depth
    G.setCanvas(mosaicTarget)
    G.setDepthMode()
    G.setShader(shader)
    G.draw(background)
    mosaicTarget[1],mosaicTarget.depthstencil=nil,nil
    G.setDepthMode("less",true)
end

-- The host repeats its native-width wipe over the UI after the world pass.
-- Remove just those two opaque strips before the UI is composited.
local wipeCanvas,wipeRects
function FX.finishUI()
    local canvas=wipeCanvas
    local rects=wipeRects
    wipeCanvas,wipeRects=nil,nil
    local edges=canvas and Fade._wipe
    if not edges or G.getCanvas()~=canvas then return end
    G.push("all")
    G.setScissor()
    if edges.lhs>0 then Targets.erase(0,0,edges.lhs,Display.H) end
    if edges.rhs<Display.W then Targets.erase(edges.rhs,0,Display.W-edges.rhs,Display.H) end
    -- The map banner is painted before the native strips. Restore its
    -- visible portion using the UI plane's own scale and letterbox offset.
    if rects then
        local popup=require("src.ui.game3.map_name_popup")
        if popup.isActive() then
            local offset=rects.vux-rects.uox
            local step=rects.vuw/Display.W
            local left=math.max(0,math.ceil((offset+edges.lhs*step)/rects.Ux))
            local right=math.min(Display.W,math.floor((offset+edges.rhs*step)/rects.Ux))
            if right>left then
                reset()
                G.setScissor(left,0,right-left,Display.H)
                popup.draw()
            end
        end
    end
    G.pop()
end

function FX.finish(ctx,scene)
    wipeCanvas,wipeRects=nil,nil
    local wipe=Fade.barnDoorWipeActive()
    if not ctx.transition and not wipe then return scene end
    local w,h=ctx.vw,ctx.vh
    local sx,sy=ctx.width/w,ctx.height/h
    reset()
    if ctx.transition and Transition.isActive() then
        local fx=Transition._fx
        local redraw=fx and fx.def and fx.def.redraw
        effects=Targets.fit(effects,w,h,"nearest")
        G.setCanvas(effects)
        G.clear(0,0,0,0)
        if redraw then
            -- Only effects which remap the original scanlines require
            -- a low-resolution copy of the field as their input.
            G.draw(scene,0,0,0,1/sx,1/sy)
        end
        local drawn=Transition.drawWorld(effects,w,h)
        G.setCanvas(scene)
        if drawn then
            G.setBlendMode("alpha","premultiplied")
            G.draw(effects,0,0,0,sx,sy)
        end
    end
    if wipe then
        G.setCanvas(scene)
        -- Map the entire native animation onto the current output, even
        -- when the player resizes the window partway through the wipe.
        G.scale(ctx.width/Display.W,ctx.height/Display.H)
        Fade.drawWorldWipe(Display.W,Display.H)
        wipeCanvas,wipeRects=ctx.uiCanvas,ctx.rects
    end
    return scene
end

-- An owner cannot decline a frame during texture streaming. Preserve
-- the host's own field when no valid 3D patch is ready or when the
-- active graphics driver rejects an optional effect.
local prepared={afterPrepare=true}
function FX.native(ctx)
    reset()
    G.setCanvas(ctx.worldCanvas)
    G.clear(0,0,0,1)
    -- prepareFrame already advanced the host's crossfade for this frame.
    Native.draw(ctx.game,ctx.vw,ctx.vh,ctx.claimed and prepared or nil)
    fallback=Targets.fit(fallback,ctx.width,ctx.height,"nearest")
    reset()
    G.setCanvas(fallback)
    G.setBlendMode("replace","premultiplied")
    G.draw(ctx.worldCanvas,0,0,0,ctx.width/ctx.vw,ctx.height/ctx.vh)
    return FX.finish(ctx,fallback)
end

function FX.orient(image)
    local ok,Host=pcall(require,"src.render.Renderer")
    if not ok or type(Host)~="table" or not Host.mirrorsWorldOverride or not Host.mirrorsWorldOverride() then return image end
    local w,h=image:getDimensions()
    mirrored=Targets.fit(mirrored,w,h)
    reset()
    G.setCanvas(mirrored)
    G.setBlendMode("replace","premultiplied")
    G.draw(image,0,h,0,1,-1)
    reset()
    return mirrored
end
function FX.disposeField(release)
    release(effects,fallback,mirrored)
    Targets.release(backdrop)
end
return FX
