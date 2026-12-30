-- Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
-- Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
-- https://github.com/jeff-strutb/nativeshvc/tree/e83289edccebc9823e2afd727c2d7a30552e1dec
local mod=...
local G=love.graphics
local hasRate,Rate=pcall(require,"src.core.RefreshRate")
local hasRenderer,Renderer=pcall(require,"src.render.Renderer")
local C={}
local floor,min,max=math.floor,math.min,math.max
local common,code
local shaders,targets={},{}
local picture,view={0,0},{0,0}
local previous,turn,last,layer,background,layerSource
local scan={over=0,stable=0,interval={0,0}}

local function program(name)
    local shader=shaders[name]
    if shader then return shader end
    if not common then
        common=assert(mod:read("cathode.glsl"))
        local signal=assert(mod:read("cathode_signal.glsl"))
        local veil=assert(mod:read("cathode_veil.glsl"))
        local tube=assert(mod:read("cathode_tube.glsl"))
        code={LINES=signal,WEAVE=signal,WAVE=signal,WOVEN=signal,DOTS=signal,VIDEO=signal,LAID=signal,
            BACKDROP=veil,COVER=veil,VEIL=veil,SCREEN=tube,BEAM=tube,SCAN=tube,
            GUN=assert(mod:read("cathode_gun.glsl")),GLASS=assert(mod:read("cathode_glass.glsl"))}
    end
    shader=G.newShader("#pragma language glsl3\n#define "..name.."\n"..common.."\n"..code[name])
    shaders[name]=shader
    return shader
end

-- Intermediates are physical texels. Only the canvases the host draws
-- to or presents use its logical dimensions and DPI.
local function target(key,w,h,format,dpi)
    local t=targets[key]
    if t and t:getWidth()==w and t:getHeight()==h and math.abs(t:getDPIScale()-(dpi or 1))<.00001 then return t end
    local fresh=G.newCanvas(w,h,{dpiscale=dpi or 1,format=format or "rgba16f"})
    targets[key]=fresh
    if t then t:release() end
    fresh:setFilter("linear","linear")
    return fresh
end

local function reset()
    G.origin()
    G.setScissor()
    G.setDepthMode()
    G.setStencilTest()
    G.setColorMask(true,true,true,true)
    G.setMeshCullMode("none")
    G.setColor(1,1,1,1)
    G.setBlendMode("replace","premultiplied")
end

local function pass(name,out,...)
    local shader=program(name)
    G.setShader()
    G.setCanvas(out)
    if shader:hasUniform("pictureSize") then shader:send("pictureSize",picture) end
    if shader:hasUniform("viewSize") then shader:send("viewSize",view) end
    for i=1,select("#",...),2 do
        local key,value=select(i,...)
        shader:send(key,value)
    end
    G.setShader(shader)
    G.rectangle("fill",0,0,out:getDimensions())
    return out
end

-- The present context describes the UI even at OUT7 or IN14. Use the
-- actual world extent, including the host's even-pixel camera rounding.
-- Limit both axes together so a wide survey keeps square dots.
local function fieldRaster(vw,vh)
    local step=max(1,vw/1024,vh/576)
    return max(16,floor(vw/step+.5)),max(1,floor(vh/step+.5))
end

local function raster(w,h,ctx,dpi)
    if ctx and ctx.vw and ctx.vh then return fieldRaster(ctx.vw,ctx.vh) end
    -- Native scale is in framebuffer pixels for Gen 3 and window units
    -- for Crystal. Extend the dot grid across widescreen and tall margins.
    local scale=ctx and ctx.scale
    if mod.generation==2 and scale then
        scale=scale*(ctx.dpiY or dpi)
    end
    scale=max(1,scale or floor(min(w/(mod.generation==2 and 160 or 240),h/(mod.generation==2 and 144 or 160))))
    local lines=min(576,max(1,floor(h/scale+.5)))
    local dots=min(1024,max(16,floor(w/scale+.5)))
    return dots,lines
end

local function presentRaster(input,w,h,ctx,dpi)
    if input~=targets.battle then
        -- Use exactly the grid captured around the actors, also on an
        -- idle frame. A native field can have no snapshots at all.
        if layer then return targets.cover:getWidth()/3,targets.cover:getHeight() end
        if mod.generation==2 then
            local game=mod.game
            local world=game and game.frameWorldActive and game.world
            if world and world.viewW and world.viewH then return fieldRaster(world.viewW,world.viewH) end
        elseif hasRenderer and Renderer.worldActive and Renderer.worldCanvas then
            return fieldRaster(Renderer.worldCanvas:getDimensions())
        end
    end
    return raster(w,h,ctx,dpi)
end

-- Sample the actual colour attachment on both sides of the sprite draw.
-- Keep just the three samples per dot used by the dither filter.
local function capture(name,out,src)
    local shader=program(name)
    reset()
    G.setShader()
    G.setCanvas(out)
    if name=="COVER" then shader:send("behind",targets.backdrop) end
    G.setShader(shader)
    G.draw(src,0,0,0,out:getWidth()/src:getWidth(),out:getHeight()/src:getHeight())
end

function C.begin(ctx)
    local dpi=ctx.dpiY or 1
    return target("battle",ctx.ww,ctx.wh,"normal",dpi)
end

function C.behind(src,ctx,displayDpi)
    layer,background,layerSource=nil,nil,nil
    local w,h=src:getPixelDimensions()
    -- Mobile field renderers can use a smaller intermediate canvas.
    -- Align the samples to the final display grid in either case.
    local dpi=src:getDPIScale()
    if ctx and ctx.state then
        dpi=displayDpi or G.getDPIScale()
        w,h=floor(ctx.width*dpi+.5),floor(ctx.height*dpi+.5)
    elseif ctx and ctx.rects then
        if ctx.rects.cut then return end
        w,h=ctx.width,ctx.height
    end
    local dots,lines=raster(w,h,ctx,dpi)
    capture("BACKDROP",target("backdrop",3*dots,lines,"normal"),src)
    -- LÖVE 11.5 restores the scissor before the canvas on pop. Return
    -- to the battle's DPI first or the 1x snapshot clips both battlers
    -- to the upper left of a high-DPI, letterboxed arena.
    if src==targets.battle then G.setCanvas(src) end
    background=src
end

function C.sprites(src)
    if background~=src then return end
    local w,h=targets.backdrop:getDimensions()
    capture("COVER",target("cover",w,h,"normal"),src)
    layer,background,layerSource=true,nil,src
    -- Battle Scenes can draw the remaining cards into a transparent
    -- layer. The signal filter should never remove dots from the HUD.
    if src==targets.battle then
        local overlay=target("overlay",src:getWidth(),src:getHeight(),"normal",src:getDPIScale())
        G.setShader()
        G.setCanvas(overlay)
        G.clear(0,0,0,0)
        return overlay
    end
end

function C.reuse(src)
    layer=src==layerSource
end

function C.clearLayers()
    layer,background=nil,nil
end

-- The host may draw at 60 even on a 120 Hz panel. Require a matching
-- measured cadence before scanning, and stop immediately on a missed
-- refresh. A crossing takes a whole number of refreshes. Slowly move the
-- start phase so the same LCD rows aren't lit on every other refresh.
local function crossing(now)
    local dt=last and now-last
    last=now
    local hz=hasRate and Rate.hz and Rate.hz() or 0
    local measured=hasRate and Rate.measuredHz and Rate.measuredHz() or 0
    if hz<119 or math.abs(measured-hz)>.03*hz or not dt or math.abs(dt*hz-1)>.35 then
        scan.stable,scan.over=0,0
        return true
    end
    scan.stable=scan.stable+1
    if scan.stable<12 then return true end
    local over=min(16,floor(1.03*hz/60))
    local fresh=over~=scan.over
    if fresh then
        scan.over,scan.step,scan.finish=over,1/(over+1/960),0
        scan.current=nil
    end
    scan.finish=scan.finish+scan.step
    if scan.finish>1.000001 then
        scan.finish=scan.finish-1
        fresh=true
    end
    scan.interval[1],scan.interval[2]=scan.finish-scan.step,scan.finish
    return fresh
end

local average,across,down,total={2,0},{0,0},{0,1},{1,0}
local function excite(input,wide,dots,lines,elapsed,overlay)
    local t=targets
    local grid=3*dots
    local lit=pass("LINES",target("lines",wide,lines),"picture",input)
    if layer and t.cover:getHeight()==lines and t.cover:getWidth()==grid then
        lit=pass("VEIL",target("veil",wide,lines),"lines",lit,"shown",t.cover,"behind",t.backdrop)
    end
    -- Detect alternating dots on the logical grid. Transfer only the
    -- correction back to the HD raster so sub-dot edges stay in place.
    local weave=pass("WEAVE",target("weave",grid,lines),"lines",lit)
    local wave=pass("WAVE",target("wave",grid,lines),"dots",weave)
    local sure=pass("WOVEN",target("sure",grid,lines),"dots",weave,"waves",wave)
    local ran=pass("DOTS",target("ran",grid,lines),"dots",weave,"waves",wave,"sure",sure)
    local drive=pass("VIDEO",target("drive",wide,lines),"lines",lit,"dots",weave,"ran",ran)
    if overlay then drive=pass("LAID",t.lines,"drive",drive,"overlay",overlay) end
    local phosphor=target("phosphor"..turn,wide,2*lines)
    local glass=target("glass"..turn,dots,lines)
    local was=t["phosphor"..(1-turn)] or drive
    local old=t["glass"..(1-turn)] or drive
    pass("GUN",phosphor,"drive",drive,"before",was,"elapsed",elapsed)

    local function spread(out,from,step,near)
        return pass("GLASS",target(out,dots,lines),"from",from,"glassPass",step,
            "elapsed",elapsed,"near",near or from,"before",old)
    end
    local near=spread("near",drive,average)
    local blur=spread("across",near,across)
    blur=spread("spread",blur,down)
    spread("glass"..turn,blur,total,near)
    return phosphor,glass
end

local function tube(name,out,phosphor,glass,overlay,input)
    return pass(name,out,"phosphor",phosphor,"glass",glass,"hasCards",overlay~=nil,
        "cards",overlay or glass,"scene",targets.drive,"surface",input)
end
-- The host can redraw both canvases between refreshes. Hold the lower
-- half (plus one row for filtering) with the phosphor it belongs to.
local function hold(key,src,w,h,split)
    if not src then return end
    local copy=target(key,w,h,"normal")
    G.setShader()
    G.setCanvas(copy)
    G.setScissor(0,split-1,w,h-split+1)
    G.draw(src,0,0,0,w/src:getWidth(),h/src:getHeight())
    return copy
end
-- Run the expensive tube pass on each half only when the beam reaches
-- it. The first crossing needs a whole picture for the previous glow.
local function display(output,fresh,phosphor,glass,overlay,input)
    if scan.over==0 then return tube("SCREEN",output,phosphor,glass,overlay,input) end
    local w,h=view[1],view[2]
    local now=target("tube"..turn,w,h)
    local split=math.ceil(h/2)
    -- Set scissors in the tube's physical pixels, never the output
    -- window's logical units on a high-DPI screen.
    G.setShader()
    G.setCanvas(now)
    if fresh then
        scan.was=scan.current or now
        scan.partial=scan.current and scan.finish<=.5
        scan.current=now
        if scan.partial then G.setScissor(0,0,w,split) end
        tube("BEAM",now,phosphor,glass,overlay,input)
        if scan.partial then
            hold("surface",input,w,h,split)
            scan.cards=hold("cards",overlay,w,h,split)
        end
    elseif scan.partial then
        G.setScissor(0,split,w,h-split)
        tube("BEAM",now,phosphor,glass,scan.cards,targets.surface)
        scan.partial=false
    end
    G.setScissor()
    return pass("SCAN",output,"tube_now",now,"tube_was",scan.was,"crossing",scan.interval)
end

function C.present(input,ctx,overlay)
    if targets.battle and input~=targets.battle then
        targets.battle:release()
        if targets.overlay then targets.overlay:release() end
        targets.battle,targets.overlay=nil,nil
    end
    local w,h=input:getPixelDimensions()
    local dpi=input:getDPIScale()
    local dots,lines=presentRaster(input,w,h,ctx,dpi)
    if view[1]~=w or view[2]~=h or picture[1]~=dots or picture[2]~=lines then
        previous,last=nil,nil
        view[1],view[2],picture[1],picture[2]=w,h,dots,lines
    end
    reset()
    local output=target("output",input:getWidth(),input:getHeight(),"normal",dpi)
    local now=love.timer.getTime()
    local fresh=crossing(now)
    local phosphor,glass
    if fresh then
        local wide=floor(w/h*min(1920,max(1344,h))/64+.5)*64
        wide=min(4096,max(512,wide))
        turn=turn==1 and 0 or 1
        local elapsed=previous and max(1/240,now-previous) or -1
        previous=now
        phosphor,glass=excite(input,wide,dots,lines,elapsed,overlay)
    else
        phosphor,glass=targets["phosphor"..turn],targets["glass"..turn]
    end
    C.clearLayers()
    return display(output,fresh,phosphor,glass,overlay,input)
end

function C.disposeField(release)
    for _,obj in pairs(shaders) do release(obj) end
    for _,obj in pairs(targets) do release(obj) end
    previous,last,turn,layerSource=nil,nil,nil,nil
    shaders,targets={},{}
    scan.over,scan.stable,scan.current,scan.was,scan.cards=0,0,nil,nil,nil
    C.clearLayers()
end
return C
