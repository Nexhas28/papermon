-- Run with make check-gpu on a machine with LÖVE 11.5 and a working GPU.
local G=love.graphics
local mod={generation=3}
function mod.read(_,name)
    local file=assert(io.open("mods/papermon/"..name,"rb"))
    local source=file:read("*a")
    file:close()
    return source
end
local function test()
    -- Check LÖVE's actual mobile shader declarations even on desktop.
    local newShader=G.newShader
    G.newShader=function(source)
        local valid,err=G.validateShader(true,source)
        assert(valid,err)
        return newShader(source)
    end
    local now,rate,level=1,60,1
    love.timer.getTime=function() return now end
    local function hz() return rate end
    package.loaded["src.core.RefreshRate"]={hz=hz,measuredHz=hz}
    package.loaded["src.render.Pipelines"]={level=function() return level end}
    local renderer={}
    package.loaded["src.render.Renderer"]=renderer
    local pipelines={}
    mod.hooks,mod.exports={wrap=function() end},{}
    mod.content={render_pipelines={register=function(_,id,def) pipelines[id]=def end}}
    assert(loadfile("mods/papermon/main.lua"))(mod)
    local cathode=pipelines["papermon:cathode"]
    local layers=mod.exports.cathode
    assert(cathode.available(),"Cathode requires GLSL 3 and RGBA16F")
    local scale=6
    local input=G.newCanvas(240*scale,160*scale,{dpiscale=1})
    local function frame(warmup)
        now=now+1/rate
        local w,h=input:getDimensions()
        local dpi=input:getDPIScale()
        local output=cathode.present(input,{width=w,height=h,scale=scale,dpi=dpi,dpiX=dpi,dpiY=dpi,generation=3})
        assert(not G.getCanvas() and not G.getShader(),"leaked graphics state")
        assert(output~=input and output:getWidth()==w and output:getHeight()==h,"missing or mis-sized picture")
        assert(output:getDPIScale()==dpi,"lost physical resolution")
        if not warmup then return output:newImageData() end
    end
    input:renderTo(function()
        G.clear(.38,.50,.61,1)
        G.origin()
        G.scale(scale)
        G.setColor(0,0,0)
        G.rectangle("fill",80,40,130,80)
        G.setColor(1,1,1)
        for y=60,99 do
            for x=100+y%2,139,2 do G.rectangle("fill",x,y,1,1) end
        end
        -- A three-dot-wide O has a one-dot hole.
        for _,x in ipairs({180,182}) do G.rectangle("fill",x,78,1,5) end
        for _,y in ipairs({78,82}) do G.rectangle("fill",181,y,1,1) end
    end)

    -- Compare total light per source dot. Peak voltage alone would mistake
    -- the gaps between scanlines for lost brightness.
    local image=frame()
    local function light(x,y)
        local r,g,b=0,0,0
        for j=y*scale,(y+1)*scale-1 do
            for i=x*scale,(x+1)*scale-1 do
                local red,green,blue=image:getPixel(i,j)
                r,g,b=r+red^2.2,g+green^2.2,b+blue^2.2
            end
        end
        return r/scale^2,g/scale^2,b/scale^2
    end
    local r,g,b=light(40,80)
    assert(math.abs(r-.38^2.2)<.03 and math.abs(g-.50^2.2)<.03 and math.abs(b-.61^2.2)<.03,"flat colour shifted")
    local low,high=1,0
    for y=80*scale,81*scale-1 do
        local _,v=image:getPixel(40*scale,y)
        low,high=math.min(low,v),math.max(high,v)
    end
    assert(high-low>.15,"missing scanlines")
    local even,odd=light(120,80),light(121,80)
    assert(math.abs(even-odd)<.15 and math.abs(even+odd-1)<.25,"checkerboard failed to blend")
    assert(light(180,80)-light(181,80)>.25,"small letter lost its hole")
    input:renderTo(function() G.clear(0,0,0,1) end)
    image=frame()
    assert(light(120,80)>.001,"missing phosphor afterglow")
    now=now+1
    image=frame()
    assert(light(120,80)<.00001,"phosphor failed to fade")
    -- A sudden load on the supply makes the beam bend further. A bright
    -- block should reach past its usual edge, then shrink back into place.
    input:renderTo(function()
        G.origin()
        G.setColor(1,1,1,1)
        G.rectangle("fill",22*scale,0,196*scale,160*scale)
    end)
    image=frame()
    local swollen=light(21,80)
    now=now+1
    image=frame()
    assert(swollen-light(21,80)>.15,"raster failed to swell and recover")
    assert(light(19,80)-light(3,80)>.0001,"missing glass glow")
    input:renderTo(function() G.clear(1,1,1,1) end)
    frame(true)
    now=now+1 -- let the supply settle after the dark-to-light transition
    image=frame()
    assert(math.min(light(120,80))>.93,"lost white brightness")

    -- Both patterns have the exact same finished pixels. Only the
    -- before-sprites canvas knows one black dot covers a red mark.
    input:renderTo(function()
        G.clear(1,1,1,1)
        G.origin()
        G.scale(scale)
        G.setColor(1,0,0)
        G.rectangle("fill",120,80,1,1)
        layers.behind(input,{scale=scale})
        assert(G.getCanvas()==input)
        G.setColor(0,0,0)
        for y=60,99 do
            for x=100+y%2,139,2 do G.rectangle("fill",x,y,1,1) end
        end
        layers.sprites(input)
        assert(G.getCanvas()==input)
    end)
    now=now+1
    image=frame()
    local red,green=light(120,80)
    assert(red-green>.18,"lost detail behind dithered sprite")
    now=now+1
    image=frame()
    red,green=light(120,80)
    assert(math.abs(red-green)<.04,"stale layer leaked into the next picture")

    -- At 1280 pixels high, a neutral field resolves into coloured slots.
    -- At half the resolution those slots would alias and should fade out.
    local function mask()
        input:renderTo(function() G.clear(.5,.5,.5,1) end)
        image=frame()
        local lo,hi=1,-1
        for x=100*scale,120*scale do
            local a,c=image:getPixel(x,80*scale+math.floor(scale/2))
            lo,hi=math.min(lo,a-c),math.max(hi,a-c)
        end
        return hi-lo
    end
    scale=8
    input=G.newCanvas(240*scale,160*scale,{dpiscale=1})
    assert(mask()>.045,"missing coloured slot mask")
    -- A two-pixel stroke crosses a fraction of a scanline. At fullscreen
    -- it should remain legible without bringing back checkerboard dots.
    input:renderTo(function()
        G.origin()
        G.setColor(0,0,0)
        G.rectangle("fill",92*scale,76*scale,58*scale,8*scale)
        G.setColor(1,1,1)
        G.rectangle("fill",94*scale,80*scale+3,18*scale,2)
        for y=76,83 do
            for x=120+y%2,149,2 do G.rectangle("fill",x*scale,y*scale,scale,scale) end
        end
    end)
    now=now+1
    image=frame()
    assert(image:getPixel(100*scale,80*scale+3)-image:getPixel(100*scale,80*scale+2)>.35,"lost sub-line field detail")
    assert(math.abs(light(134,80)-light(135,80))<.15,"sharp edges restored the dither pattern")

    -- At 2x zoom a stripe may be just short of two dots wide, so only
    -- its middle sample disagrees with both neighbours a dot away.
    local cx,cy=120*scale+4,80*scale+4
    input:renderTo(function()
        G.origin()
        G.clear(.12,.12,.12,1)
        G.setColor(1,1,1)
        G.rectangle("fill",cx-6,cy-16,13,16)
        G.rectangle("fill",cx-64,cy+4,58,16)
        G.rectangle("fill",cx+7,cy+4,58,16)
    end)
    now=now+1
    image=frame()
    assert(image:getPixel(cx,cy-1)-image:getPixel(cx,cy)>.35,"false dither broke a solid zoomed edge")

    -- The host keeps sending the 8x UI scale to present while the
    -- overworld moves between 4x and 16x. Check both sprite snapshots
    -- and the native world canvas, then immediately return to the UI.
    local function zoomed(step,native)
        local w,h=input:getDimensions()
        local vw,vh=w/step,h/step
        renderer.worldActive=native
        renderer.worldCanvas={getDimensions=function() return vw,vh end}
        input:renderTo(function()
            G.origin()
            G.clear(.1,.1,.1,1)
            if not native then layers.behind(input,{scale=scale,vw=vw,vh=vh}) end
            G.setColor(1,1,1)
            for y=-16,15 do
                for x=-16+y%2,15,2 do G.rectangle("fill",w/2+x*step,h/2+y*step,step,step) end
            end
            G.rectangle("fill",w/2+20*step,h/2,step,step)
            if not native then layers.sprites(input) end
        end)
        now=now+1
        image=frame()
        local function energy(x)
            local sum=0
            for i=0,step-1 do
                for j=0,step-1 do sum=sum+image:getPixel(w/2+x*step+i,h/2+j)^2.2 end
            end
            return sum/(step*step)
        end
        assert(math.abs(energy(0)-energy(1))<.15,"dither used the UI scale at zoom "..step)
        assert(energy(20)-energy(19)>.38,"lost a solid dot at zoom "..step)
    end
    zoomed(4,false)
    zoomed(16,false)
    zoomed(4,true)
    renderer.worldActive=false
    frame(true) -- restore the UI grid before counting stable refreshes

    -- The host paints into the same canvas even during a crossing. The
    -- second half must still use the colours the first half started with.
    input:renderTo(function() G.clear(.5,.5,.5,1) end)
    rate=120
    for _=1,16 do frame(true) end
    input:renderTo(function() G.clear(1,0,0,1) end)
    image=frame()
    red,green=light(120,95)
    assert(green>.1 and math.abs(red-green)<.04,"lower half sampled the following frame")
    rate=60
    scale=4
    input=G.newCanvas(480,320,{dpiscale=2})
    input:renderTo(function() G.clear(0,0,0,1) end)
    image=frame()
    assert(light(120,80)<.00001,"stale phosphor after resize")
    assert(mask()<.02,"slot mask aliased at low resolution")

    -- On a 2x display both halves of a crossing must reach the right edge
    -- in physical pixels. Across two refreshes a still grey stays as bright.
    input:renderTo(function() G.clear(.5,.5,.5,1) end)
    rate=120
    for _=1,16 do frame(true) end
    local function halves()
        image=frame()
        return light(220,16),light(220,96)
    end
    local top,bottom=halves()
    local nextTop,nextBottom=halves()
    assert(math.abs(top-nextTop)>.15 and (top-nextTop)*(bottom-nextBottom)<0,"beam did not scan at 120 Hz")
    local function grey(v) return math.abs(v-.5^2.2)<.03 end
    assert(grey((top+nextTop)/2) and grey((bottom+nextBottom)/2),"scan changed total light")
    now=now+1/rate
    top,bottom=halves()
    assert(grey(top) and grey(bottom),"beam still scanning after a missed refresh")

    -- On a tall display Battle Scenes clips the picture to a horizontal
    -- band. Both battlers sit outside the clip if restored at 1x instead
    -- of 2x. Keep the player in view when the opponent faints.
    rate=60
    local battle={ww=480,wh=320,dpiY=2,scale=scale}
    local sprite=G.newCanvas(32,32,{dpiscale=1})
    sprite:renderTo(function() G.clear(1,1,1,1) end)
    for i=1,2 do
        local arena=assert(layers.begin(battle))
        G.setCanvas(arena)
        G.clear(.5,.5,.5,1)
        G.setScissor(0,40,480,240)
        layers.behind(arena,battle)
        G.setColor(1,0,0,1)
        G.draw(sprite,124,224)
        G.draw(sprite,124,0) -- above the arena, must stay clipped
        G.setColor(0,1,0,1)
        if i==1 then G.draw(sprite,352,112) end
        G.setColor(1,1,1,1)
        local cards=assert(layers.sprites(arena))
        assert(G.getCanvas()==arena)
        G.setScissor()
        if i==1 then
            G.setCanvas(cards)
            G.origin()
            G.setColor(1,0,0,.5)
            G.setBlendMode("alpha")
            G.rectangle("fill",160,80,160,160)
            -- One physical pixel of white type on an opaque dark card.
            G.setColor(0,0,0,1)
            G.rectangle("fill",40,140,80,40)
            G.setColor(1,1,1,1)
            G.rectangle("fill",55,160,50,.5)
        end
        G.setCanvas()
        now=now+1
        local screen=layers.present(arena,battle,cards)
        assert(screen~=arena and screen:getDPIScale()==2)
        image=screen:newImageData()
        red,green=light(70,120)
        assert(red-green>.5,"player sprite clipped after capturing the arena")
        assert(grey(light(70,8)),"sprite escaped the battle area")
        red,green=light(184,64)
        if i==1 then
            assert(green-red>.5,"opponent sprite clipped after capturing the arena")
        else
            assert(grey(red) and grey(green),"fainted opponent still visible")
        end
        red,green=light(120,80)
        if i==1 then
            assert(math.abs(red-.75^2.2)<.04 and math.abs(green-.25^2.2)<.025,"wrong battle HUD colour")
            assert(image:getPixel(160,320)-image:getPixel(160,321)>.55,"HD card text blurred into a scanline")
        else
            assert(grey(red) and grey(green),"stale HUD over the arena")
        end
    end
    level=0
    cathode.update(1/rate,level)
    assert(not layers.begin({ww=480,wh=320,dpiY=2}),"disabled shader captured a battle")
    cathode.invalidate()
    print("Cathode GPU checks passed")
end

function love.load()
    local ok,err=xpcall(test,debug.traceback)
    if not ok then print(err) end
    love.event.quit(ok and 0 or 1)
end
