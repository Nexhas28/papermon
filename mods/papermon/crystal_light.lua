-- Light Crystal scenes with the field's own shaders and sun map. renderer.lua
-- needs the Gen 3 game, so its passes are repeated here for meshes that come
-- as one map each, at an offset from the map being played.
local mod,module=...
local G=love.graphics
local Camera,Sunmap=module("camera"),module("sunmap")
local L={}

-- As in the field, but lower indoors. These rooms are shown whole, where a
-- short shadow would stay hidden behind its own counter or shelf.
local slopes={cave={-1.14,-.69},indoor={-.78,.26},outdoor={-.84,.48}}
-- The host's picture already has the palette of the hour, so these only shape
-- the light. shade is what each channel loses outdoors and may be negative.
-- fill is even light added everywhere, which also makes shadows lighter.
-- glow is what remains of the sun shafts.
local looks={
    DAY={dusk=0,shade={0,0,0},fill={0,0,0},glow=.6},
    MORN={dusk=.3,shade={-.03,-.02,.02},fill={.06,.05,.04},glow=.7},
    NITE={dusk=0,shade={.10,.06,-.07},fill={.14,.13,.12},glow=.12},
    indoor={dusk=0,shade={0,0,0},fill={0,0,0},glow=1},
    cave={dusk=0,shade={0,0,0},fill={.44,.40,.31},glow=1}
}
-- Lit glass on the screen, whatever the light around it: the native yellow,
-- a little warmer.
local glow={.99,.90,.48}
-- The most light a wall of windows lays on what is around it, redder as in
-- the field. A single window gives about a third of that.
local spill={.46,.27,.09}
function L.look(edge,daytime)
    if edge=="indoor" then return looks.indoor,slopes.indoor end
    if edge=="cave" then return looks.cave,slopes.cave end
    return looks[daytime] or looks.DAY,slopes.outdoor
end

-- At night the host's palette dims every colour but the lightest yellow, and
-- outdoors only lit windows are drawn with it. Return that colour, or nil if
-- the hour or an edited palette gives the windows nothing of their own.
local yellow=5
function L.windows(g,edge)
    if g.dark or g.daytime~="NITE" or edge~="outdoor" then return end
    local data=g.world.palettes
    local place=data and data.environments and (data.environments[g.environment] or data.environments.TOWN)
    local row=place and place.NITE
    local pool=row and data.bg and data.bg[row[yellow]]
    local ink=pool and pool[1]
    if not ink then return end
    for slot=1,7 do
        for i,c in ipairs(data.bg[row[slot]] or {}) do
            local gap=math.max(math.abs(c[1]-ink[1]),math.abs(c[2]-ink[2]),math.abs(c[3]-ink[3]))
            if gap<40 and not (slot==yellow and i==1) then return end
        end
    end
    return {ink[1]/255,ink[2]/255,ink[3]/255}
end

local owned,known,shaders,maps,buffers,device={},{},nil,nil,nil,nil
local contact,radiance,filled
local last,frame,extent,centre,volumeFiltered,volumeFilter
local retry=0

local function own(resource)
    owned[#owned+1]=resource
    return resource
end
local function send(shader,name,...)
    local inputs=known[shader]
    if inputs[name]==nil then inputs[name]=shader:hasUniform(name) end
    if inputs[name] then shader:send(name,...) end
end
local function program(name,prefix,source)
    local shader=own(G.newShader((prefix or "")..assert(source or mod:read(name..".glsl"))))
    known[shader]={}
    return shader
end

local function initialize()
    local renderer,_,_,gpu=G.getRendererInfo()
    local formats=G.getCanvasFormats(true)
    local compact=Camera.compact(renderer,gpu)
    local mobile=renderer=="OpenGL ES" and not compact
    local language=mobile and G.getSupported().glsl3 and "#pragma language glsl3\n" or ""
    device={renderer=renderer,compact=compact,mobile=mobile,depth=not compact and formats.depth24}
    local height=formats.r16f and "r16f" or "normal"
    local mask=formats.rg8 and "rg8" or "normal"
    -- Crystal art has no holes, water or spray, so one solid program does.
    local relief=not compact and formats.rgba16f
    local made={}
    made.sun=program("light",language.."#define SUN_PASS\n#define SOLID\n")
    made.scene=program("light",compact and "#define COMPACT\n#define OPAQUE_PASS\n#define LIT_WINDOWS\n"
        or language..(relief and "#define RELIEF\n" or "").."#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n")
    made.coverage,made.blur=program("coverage",language),program("blur")
    local sun=own(G.newCanvas(768,768,{dpiscale=1,format=height}))
    sun:setFilter("linear","linear")
    local set={sun=sun}
    for _,name in ipairs({"contact","scratch","soft"}) do
        set[name]=own(G.newCanvas(256,256,{dpiscale=1,format=mask}))
        set[name]:setFilter("linear","linear")
    end
    send(made.coverage,"texel",1/768)
    if compact then
        made.casters=program("casters")
        for _,name in ipairs({"moving","receivers"}) do
            set[name]=own(G.newCanvas(256,256,{dpiscale=1,format=mask}))
            set[name]:setFilter("linear","linear")
        end
    else
        made.air,made.glow=program("air",language),program("crystal_glow",nil,mod:read("crystal_glow.glsl"))
        -- Crystal's towers keep their upper floors in focus.
        made.lens=program("lens","#define UPRIGHT_FOCUS\n"..(mobile and "" or "#define RESOLVE_EDGES\n")..language)
        if relief then
            made.fine,made.coarse=program("relief",language),program("relief",language.."#define WIDE\n")
            set.relief=own(G.newCanvas(512,256,{dpiscale=1,format="rgba16f"}))
            set.relief:setFilter("nearest","nearest")
            send(made.fine,"texel",1/768)
            send(made.coarse,"texel",1/768)
        end
    end
    -- No contact map and an even lamp, in the slots the field uses for them.
    contact=own(G.newCanvas(1,1,{dpiscale=1}))
    radiance=own(G.newCanvas(1,1,{dpiscale=1}))
    G.setCanvas(contact)
    G.clear(1,1,0,1)
    filled=nil
    shaders,maps=made,set
end

local function forget(release)
    for _,resource in ipairs(owned) do release(resource) end
    for _,resource in pairs(buffers or {}) do
        if type(resource)~="number" then release(resource) end
    end
    owned,known,shaders,maps,buffers,contact,radiance,filled,last={},{},nil,nil,nil,nil,nil,nil,nil
    volumeFiltered,volumeFilter=nil,nil
end
function L.disposeField(release)
    forget(release)
    retry=0
end
local function free(object) object:release() end

-- The scene keeps the caller's units, whatever the pixel ratio of the screen.
local function fit(w,h,dpi)
    local b=buffers
    if b and b.w==w and b.h==h and b.dpi==dpi then return end
    if device.compact then buffers={w=w,h=h,dpi=dpi} return end
    local W=Camera.fieldSize(w*dpi,h*dpi,device.renderer,false)
    local ratio=W/w
    local fresh={w=w,h=h,dpi=dpi}
    local formats=G.getCanvasFormats(true)
    local float=formats.rgba16f and "rgba16f" or "normal"
    local ok,err=pcall(function()
        fresh.view=G.newCanvas(w,h,{dpiscale=ratio})
        fresh.view:setFilter("linear","linear")
        local x,y=fresh.view:getPixelDimensions()
        fresh.x,fresh.y=x,y
        local function part(name,scale,filter,format)
            fresh[name]=G.newCanvas(math.ceil(x/scale),math.ceil(y/scale),{dpiscale=1,format=format})
            fresh[name]:setFilter(filter,filter)
        end
        part("ping",4,"linear")
        part("pong",4,"linear")
        if device.depth then
            fresh.depth=G.newCanvas(w,h,{dpiscale=ratio,format="depth24",readable=true})
            fresh.depth:setFilter("nearest","nearest")
            part("volume",4,device.mobile and "linear" or "nearest",float)
            if device.mobile and formats.rgba16f then part("resolved",4,"nearest",float) end
        end
    end)
    if not ok then
        for _,resource in pairs(fresh) do if type(resource)~="number" then resource:release() end end
        error(err,0)
    end
    for _,resource in pairs(b or {}) do if type(resource)~="number" then resource:release() end end
    buffers=fresh
end

-- True once everything the lit frame needs exists. A refusal leaves the
-- caller its plain shader and is tried again later.
function L.ready(w,h,dpi,tick)
    if tick<retry then return false end
    G.push("all")
    local ok,err=pcall(function()
        if not shaders then initialize() end
        fit(w,h,dpi)
    end)
    G.pop()
    if ok then return true end
    if not shaders then forget(free) end
    retry=tick+120
    return false,err
end

local function overwrite(target)
    G.setCanvas(target)
    if device.renderer=="OpenGL ES" then G.discard(true,false) end
end
-- Discarded half-float targets can retain NaNs on Adreno.
local function beginLighting(target)
    G.setCanvas(target)
    if device.mobile then G.clear(0,0,0,1) end
end
local step={0,0,0}
local function soften(src,dst,x,y,side)
    overwrite(dst)
    G.setShader(shaders.blur)
    step[1],step[2],step[3]=x,y,side or 0
    send(shaders.blur,"stepSize",step)
    G.draw(src,0,0,0,dst:getWidth()/src:getWidth(),dst:getHeight()/src:getHeight())
end

local function filter(slope,datum)
    G.setDepthMode()
    G.setBlendMode("replace","premultiplied")
    overwrite(maps.contact)
    G.setShader(shaders.coverage)
    local width,_,diffusion=Sunmap.floorFilter({},extent)
    send(shaders.coverage,"sunSlope",slope)
    send(shaders.coverage,"datum",datum)
    send(shaders.coverage,"diffusion",diffusion)
    G.draw(maps.sun,0,0,0,1/3,1/3)
    local side
    if device.mobile then width,side=Sunmap.maskFilter(width,256) end
    soften(maps.contact,maps.scratch,width,0,side)
    soften(maps.scratch,maps.soft,0,width,side)
    if maps.relief then
        beginLighting(maps.relief)
        G.setShader(shaders.fine)
        G.draw(maps.sun,0,0,0,1/3,1/3)
        G.setShader(shaders.coarse)
        G.draw(maps.sun,256,0,0,1/3,1/3)
    end
    if device.compact then
        -- No billboard casts here, so only fold both masks into one.
        G.setCanvas(maps.moving)
        G.clear(0,0,0,1)
        overwrite(maps.receivers)
        local s=shaders.casters
        G.setShader(s)
        send(s,"heights",maps.sun)
        send(s,"softMask",maps.soft)
        send(s,"closeMask",maps.contact)
        send(s,"window",{0,0,1})
        send(s,"radius",.076/extent)
        G.draw(maps.moving)
    end
end

local U={centre={0,0},shadow={0,0},offset={0,0},focus={0,0},centres={0,0,0,0},pose={0,0,0,0},subject={0,0,0,0},
    cam={0,0,0,0},probe={0,0,0},cutout={0,0,0,0},none={0,0,0},size={0,0},grid={0,0,1,1}}

-- Move the next draw to a map at x,z cells from the current one.
function L.at(x,z)
    local s,f=frame.shader,frame
    U.centre[1],U.centre[2]=f.room.focus[1]-x,f.room.focus[2]-z
    U.shadow[1],U.shadow[2]=centre[1]-x,centre[2]-z
    U.offset[1],U.offset[2]=f.origin[1]+x,f.origin[2]+z
    U.focus[1],U.focus[2]=f.x-x,f.z-z
    if device.compact then
        local c,p=U.centres,U.pose
        c[1],c[2],c[3],c[4]=U.centre[1],U.centre[2],U.shadow[1],U.shadow[2]
        p[1],p[2],p[3],p[4]=U.focus[1],U.focus[2]-.1,f.moment,0
        send(s,"fieldCentres",c)
        send(s,"fieldPose",p)
    end
    send(s,"centre",U.centre)
    send(s,"shadowCentre",U.shadow)
    send(s,"walkAt",U.focus)
    send(s,"focus",U.focus)
    send(s,"worldOffset",U.offset)
end
function L.sheet(image)
    U.size[1],U.size[2]=image:getDimensions()
    send(frame.shader,"sheetSize",U.size)
end

local function common(s,resolution)
    send(s,"repeated",false)
    send(s,"extent",extent)
    send(s,"datum",frame.datum)
    send(s,"sunSlope",frame.slope)
    send(s,"resolution",resolution)
    send(s,"camera",frame.room.cam)
    send(s,"originY",.5)
    send(s,"eyeLevel",0)
    send(s,"moment",frame.moment)
end

-- f: room, x and z of the subject in cells, its foot lift, edge, daytime,
-- origin of the map in the connected world, datum, windows (their ink at
-- night, from L.windows), key of everything that casts. cast(shader) draws the casters. Floors stay out of the sun map.
function L.sun(f,cast)
    frame=f
    f.look,f.slope=L.look(f.edge,f.daytime)
    f.moment=love.timer.getTime()%7200
    local room=f.room
    -- A room shown whole is drawn at its own span, not that of the host view.
    extent=Camera.sunExtent(room.cam,room.span*room.w/room.h,room.span)
    local texel=extent/256
    local x=math.floor((room.focus[1]+f.origin[1])/texel+.5)*texel-f.origin[1]
    local z=math.floor((room.focus[2]+f.origin[2])/texel+.5)*texel-f.origin[2]
    if last and last.key==f.key and last.datum==f.datum
        and Sunmap.cached(last,last.grid,{x,z},f.slope,extent,.25) then
        centre=last.centre
        return
    end
    last=nil
    centre={x,z}
    G.setCanvas({maps.sun,depth=true})
    G.origin()
    G.setScissor()
    G.setColor(1,1,1,1)
    G.setBlendMode("replace","premultiplied")
    G.clear(0,0,0,1,0,1)
    f.shader=shaders.sun
    common(f.shader,{768,768})
    cast(f.shader)
    G.discard(false,true)
    G.origin()
    filter(f.slope,f.datum)
    last={key=f.key,datum=f.datum,grid=true,centre=centre,slope=f.slope,extent=extent}
end

-- Bind the field's program and its canvas. Returns the shader to draw with.
function L.begin(output)
    local f,b=frame,buffers
    local s=shaders.scene
    if filled~=f.look then
        G.setCanvas(radiance)
        G.clear(f.look.fill[1],f.look.fill[2],f.look.fill[3],1)
        filled=f.look
    end
    f.output=output
    if device.compact then G.setCanvas({output,depth=true})
    elseif b.depth then G.setCanvas({b.view,depthstencil=b.depth})
    else G.setCanvas({b.view,depth=true}) end
    f.shader=s
    U.size[1],U.size[2]=f.room.w,f.room.h
    common(s,U.size)
    send(s,"cropOrigin",{0,0})
    send(s,"removeForeground",false)
    send(s,"displayLight",{0,0,0,0})
    send(s,"trayLight",{0,0,0,0})
    send(s,"streetDepth",0)
    send(s,"backgroundFlash",0)
    send(s,"flashRadius",-1)
    send(s,"gameSize",U.size)
    send(s,"contactHeight",2)
    send(s,"gridBounds",U.grid)
    send(s,"ao",contact)
    send(s,"radiance",radiance)
    send(s,"lampPower",1)
    send(s,"shadows",maps.sun)
    send(s,"softMask",maps.soft)
    send(s,"contactMask",device.compact and maps.receivers or maps.contact)
    send(s,"coverageTexel",1/256)
    if maps.relief then send(s,"relief",maps.relief) end
    send(s,"indoors",f.edge=="outdoor" and 0 or 1)
    send(s,"cave",f.edge=="cave" and 1 or 0)
    send(s,"dusk",f.look.dusk)
    send(s,"timeShade",f.look.shade)
    send(s,"windowPower",f.windows and 1 or 0)
    send(s,"windowInk",f.windows or U.none)
    send(s,"windowLight",glow)
    return s
end

-- Spread the light of the windows over whatever is drawn around them.
local function halo()
    local b,room=buffers,frame.room
    local s=shaders.glow
    overwrite(b.ping)
    G.setShader(s)
    send(s,"windowLight",glow)
    send(s,"spill",U.none)
    send(s,"viewSize",{b.x,b.y})
    G.draw(b.view,0,0,0,b.ping:getWidth()/room.w,b.ping:getHeight()/room.h)
    -- In map cells, so the halo keeps its size at any zoom.
    local cell=room.cam[3]/room.w
    for _,reach in ipairs({.05,.11,.25}) do
        soften(b.ping,b.pong,reach*cell,0)
        soften(b.pong,b.ping,0,reach*cell*room.w/room.h)
    end
    G.setCanvas(b.view)
    G.setShader(s)
    send(s,"spill",spill)
    G.setBlendMode("add","premultiplied")
    G.draw(b.ping,0,0,0,room.w/b.ping:getWidth(),room.h/b.ping:getHeight())
    G.setBlendMode("replace","premultiplied")
end

-- Air and lens, from the finished view to the canvas given to L.begin.
function L.finish()
    if device.compact then return end
    local f,b=frame,buffers
    local room,look=f.room,f.look
    local w,h=b.x,b.y
    local ratio=w/room.w
    local outdoors=f.edge=="outdoor" and 1 or 0
    local cam=U.cam
    cam[1],cam[2],cam[3],cam[4]=room.cam[1],room.cam[2],room.cam[3]*ratio,room.cam[4]
    G.origin()
    G.setScissor()
    G.setColor(1,1,1,1)
    G.setDepthMode()
    G.setBlendMode("replace","premultiplied")
    if f.windows then halo() end
    local volume=b.volume
    if volume then
        local s=shaders.air
        beginLighting(volume)
        G.setShader(s)
        send(s,"geometry",b.depth)
        send(s,"outdoors",outdoors)
        send(s,"camera",cam)
        send(s,"eyeLevel",0)
        send(s,"originY",.5)
        send(s,"centre",room.focus)
        send(s,"viewSize",{w,h})
        send(s,"origin",f.origin)
        send(s,"sunMap",maps.sun)
        send(s,"datum",f.datum)
        send(s,"shadowCentre",centre)
        send(s,"extent",extent)
        send(s,"sunSlope",f.slope)
        send(s,"moment",f.moment)
        G.draw(b.view,0,0,0,volume:getWidth()/room.w,volume:getHeight()/room.h)
        if b.resolved and outdoors>.5 then
            beginLighting(b.resolved)
            send(s,"viewSize",{volume:getDimensions()})
            send(s,"outdoors",-1)
            G.draw(volume)
            volume=b.resolved
        elseif not device.mobile then
            -- Outdoors reads sixteen nearest centres; indoors averages
            -- 2x2 quads first to skip empty neighbourhoods.
            local mode=outdoors>.5 and "nearest" or "linear"
            if volumeFiltered~=volume or volumeFilter~=mode then
                volume:setFilter(mode,mode)
                volumeFiltered,volumeFilter=volume,mode
            end
        end
    end
    local scale=Camera.lensScale(room.span,outdoors==0)
    local width=.00355*scale
    soften(b.view,b.ping,width*h/w,0)
    soften(b.ping,b.pong,0,width)
    overwrite(f.output)
    local s=shaders.lens
    G.setShader(s)
    local dx,dz=f.x-room.focus[1],f.z-room.focus[2]
    local x,y,depth,unit=Camera.project(cam,dx,(f.lift or 0)+.75,dz)
    U.subject[1],U.subject[2],U.subject[3],U.subject[4]=w/2+x,h/2+y,unit,depth
    send(s,"haze",b.pong)
    -- An actor behind scenery stays hidden, as on the original screen.
    send(s,"revealed",b.view)
    send(s,"cutout",U.cutout)
    for _,name in ipairs({"probeFeet","probeMiddle","probeHead","probeCrown"}) do send(s,name,U.probe) end
    send(s,"geometry",b.depth or b.view)
    send(s,"atmosphere",volume or b.view)
    if volume then send(s,"volumeSize",{volume:getDimensions()}) end
    send(s,"mist",volume and 1 or 0)
    send(s,"subject",U.subject)
    send(s,"inverseDistance",cam[4])
    send(s,"hasDepth",not not b.depth)
    send(s,"flashRadius",-1)
    send(s,"strength",1)
    send(s,"lensScale",scale)
    send(s,"outdoors",outdoors)
    send(s,"dusk",look.dusk)
    -- Crystal lights windows with its own halo pass, so only dim the shafts.
    send(s,"timeShade",U.none)
    send(s,"shaftDim",1-look.glow)
    send(s,"pixel",{1/w,1/h})
    send(s,"gameSize",{room.w,room.h})
    G.draw(b.view)
    G.setShader()
end
return L
