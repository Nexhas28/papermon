-- Cathode, adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.
-- Modified 2026-12-30 for Papermon and LÖVE. AGPL-3.0, see CATHODE-LICENSE.
-- https://github.com/jeff-strutb/nativeshvc/tree/e83289edccebc9823e2afd727c2d7a30552e1dec
local mod=...
local G=love.graphics
local es=G.getRendererInfo()=="OpenGL ES"
local checks,probeEnabled={},es
local hasRate,Rate=pcall(require,"src.core.RefreshRate")
local hasRenderer,Renderer=pcall(require,"src.render.Renderer")
local C={}
local packed=es and not G.getCanvasFormats(true).rgba16f
local low={}
local single={SCREEN=true,SCAN=true,BACKDROP=true,COVER=true}
local floor,min,max=math.floor,math.min,math.max
local common,code,outputHeader,storeHeader
local shaders,targets={},{}
local picture,view={0,0},{0,0}
local previous,turn,last,layer,background,layerSource
local scan={over=0,stable=0,interval={0,0}}

local function program(name)
    C.stage=name
    local shader=shaders[name]
    if shader then return shader end
    if not common then
        common=assert(mod:read("cathode.glsl"))
        outputHeader=assert(mod:read("cathode_output.glsl"))
        storeHeader=assert(mod:read("cathode_store.glsl"))
        local signal=assert(mod:read("cathode_signal.glsl"))
        local veil=assert(mod:read("cathode_veil.glsl"))
        local tube=assert(mod:read("cathode_tube.glsl"))
        code={LINES=signal,WEAVE=signal,WAVE=signal,WOVEN=signal,DOTS=signal,VIDEO=signal,LAID=signal,
            BACKDROP=veil,COVER=veil,VEIL=veil,SCREEN=tube,BEAM=tube,SCAN=tube,
            GUN=assert(mod:read("cathode_gun.glsl")),GLASS=assert(mod:read("cathode_glass.glsl"))}
        code.LOAD=code.GLASS
    end
    local header=packed and not single[name] and storeHeader or outputHeader
    local flags=packed and "#define CATHODE_PACKED\n" or ""
    shader=G.newShader("#pragma language glsl3\n#define "..name.."\n"..flags..header..common.."\n"..code[name])
    shaders[name]=shader
    return shader
end

-- Intermediates are physical texels. Only the canvases the host draws
-- to or presents use its logical dimensions and DPI.
local function target(key,w,h,format,dpi)
    local t=targets[key]
    if t and t:getWidth()==w and t:getHeight()==h and math.abs(t:getDPIScale()-(dpi or 1))<.00001 then return t end
    C.stage=key
    local pair=packed and not format
    local options={dpiscale=dpi or 1,format=format or (pair and "rgba8" or "rgba16f")}
    local fresh=G.newCanvas(w,h,options)
    if pair then low[fresh]=G.newCanvas(w,h,options) end
    targets[key]=fresh
    if t then
        if low[t] then low[t]:release();low[t]=nil end
        t:release()
    end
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
    if low[out] then G.setCanvas(out,low[out]) else G.setCanvas(out) end
    -- As with field lighting, start mobile float targets with finite
    -- values. BEAM can be filling just the bottom half of a saved frame.
    if es and out:getFormat()=="rgba16f" and name~="BEAM" then G.clear(0,0,0,0) end
    if shader:hasUniform("pictureSize") then shader:send("pictureSize",picture) end
    if shader:hasUniform("viewSize") then shader:send("viewSize",view) end
    for i=1,select("#",...),2 do
        local key,value=select(i,...)
        if low[value] then shader:send(key,value,low[value])
        else shader:send(key,value) end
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
        if packed then
            local rows=step==total and pass("LOAD",target("rowLoads",1,48),"from",from) or from
            return pass("GLASS",target(out,dots,lines),"from",from,"glassPass",step,
                "elapsed",elapsed,"near",near or from,"before",old,"rowLoads",rows)
        end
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
        "cards",overlay or input,"scene",targets.drive,"surface",input)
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
    if low[now] then G.setCanvas(now,low[now]) else G.setCanvas(now) end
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

-- Retry the same frame once with byte-backed intermediate buffers.
-- Snapshots and battle cards belong to this frame, keep them for replay.
function C.retry(method,reason)
    if not es or packed or method=="begin" then return false end
    packed=true
    print("[papermon] Cathode retry with packed buffers",method,C.stage,reason,G.getRendererInfo())
    for _,shader in pairs(shaders) do shader:release() end
    shaders,checks={},{}
    for key,t in pairs(targets) do
        if t:getFormat()=="rgba16f" then
            t:release()
            targets[key]=nil
        end
    end
    previous,last,turn=nil,nil,nil
    scan.over,scan.stable,scan.current,scan.was,scan.cards=0,0,nil,nil,nil
    return true
end

-- Some ES drivers accept the programs but return a red or nearly black
-- picture. Compare with the source so fades and red flashes stay intact.
-- Options may obscure the first good frames. Keep checking at 2 Hz per
-- mode, with a short burst when only part of the picture turns red.
local function corruption(input,output,mode,now)
    local check=checks[mode]
    if not check then
        check={remaining=3,nextAt=now}
        checks[mode]=check
    end
    if check.remaining>0 then check.remaining=check.remaining-1
    elseif now<check.nextAt then return end
    check.nextAt=now+.5
    local probe=target("probe",16,8,"normal")
    G.setShader()
    G.setCanvas(probe)
    G.draw(input,0,0,0,8/input:getWidth(),8/input:getHeight())
    G.draw(output,8,0,0,8/output:getWidth(),8/output:getHeight())
    G.setCanvas()
    local data=probe:newImageData()
    local red,bright,lost=0,0,0
    for y=0,7 do
        for x=0,7 do
            local r,g,b=data:getPixel(x+8,y)
            local ir,ig,ib=data:getPixel(x,y)
            if r>.95 and max(g,b)<.06 and ir-max(ig,ib)<.55 then red=red+1 end
            if max(ir,ig,ib)>.35 then
                bright=bright+1
                if max(r,g,b)<.04 then lost=lost+1 end
            end
        end
    end
    data:release()
    if red>=48 then return "red output "..red.."/64" end
    -- A scanning beam can legitimately leave half the screen dark.
    -- Confirm the loss across successive frames before switching modes.
    local dark=bright>=16 and lost>=.8*bright
    if dark and check.dark then return "black output "..lost.."/"..bright end
    check.dark=dark
    if (red>=8 or dark) and now>=(check.retryAt or 0) then
        check.remaining,check.retryAt=2,now+2
    end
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
        if view[1]~=w or view[2]~=h then checks={} end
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
    local mode=scan.over>0 and "scan" or layer and "layers" or "screen"
    display(output,fresh,phosphor,glass,overlay,input)
    if probeEnabled then
        local ok,reason=pcall(corruption,input,output,mode,now)
        if not ok then
            -- Drawing may work even when a driver refuses readback.
            probeEnabled=false
            print("[papermon] Cathode output check unavailable",reason)
        elseif reason then error(reason,0) end
    end
    C.clearLayers()
    return output
end

function C.disposeField(release)
    for _,obj in pairs(shaders) do release(obj) end
    for _,obj in pairs(targets) do release(obj) end
    for _,obj in pairs(low) do release(obj) end
    low={}
    previous,last,turn,layerSource=nil,nil,nil,nil
    shaders,targets={},{}
    checks={}
    scan.over,scan.stable,scan.current,scan.was,scan.cards=0,0,nil,nil,nil
    C.clearLayers()
end
return C
