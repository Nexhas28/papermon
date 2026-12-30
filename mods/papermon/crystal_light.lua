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
local last,frame,extent,centre,volumeFiltered,volumeFilter,airCache
local retry=0
local EMPTY,HALO_REACHES,PROBES={},{.05,.11,.25},{"probeFeet","probeMiddle","probeHead","probeCrown"}
local airCacheBox={}
local S={} -- monomorphic dirty-check cache per shader stage, cleared in forget()
local U={centre={0,0},shadow={0,0},offset={0,0},focus={0,0},centres={0,0,0,0},pose={0,0,0,0},
    subject={0,0,0,0},cam={0,0,0,0},step={0,0,0},size={0,0},view={0,0},pixel={0,0},
    slope={0,0},shade={0,0,0},ink={0,0,0},snap={0,0},none={0,0,0},zero2={0,0},zero4={0,0,0,0},grid={0,0,1,1}}

local function clearCache()
    for k in pairs(S) do S[k]=nil end
end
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
    local survey=language.."#define SURVEY\n"
    made.scene=program("light",survey..(compact and "#define COMPACT\n#define OPAQUE_PASS\n#define LIT_WINDOWS\n"
        or (relief and "#define RELIEF\n" or "").."#define NO_SPRAY\n#define SOLID\n#define LIT_WINDOWS\n"))
    made.coverage,made.blur=program("coverage",language),program("blur")
    local sun=own(G.newCanvas(768,768,{dpiscale=1,format=height}))
    sun:setFilter("linear","linear")
    local set={sun=sun}
    for _,name in ipairs({"contact","scratch","soft"}) do
        set[name]=own(G.newCanvas(256,256,{dpiscale=1,format=mask}))
        set[name]:setFilter("linear","linear")
    end
    send(made.coverage,"texel",1/768)
    send(made.coverage,"diffusion",0)
    -- No contact map and an even lamp, in the slots the field uses for them.
    contact=own(G.newCanvas(1,1,{dpiscale=1}))
    radiance=own(G.newCanvas(1,1,{dpiscale=1}))
    G.setCanvas(contact)
    G.clear(1,1,0,1)
    -- Send lifetime-constant uniforms once per shader program.
    send(made.sun,"repeated",false)
    send(made.sun,"resolution",{768,768})
    send(made.sun,"originY",.5)
    send(made.sun,"eyeLevel",0)
    send(made.sun,"moment",0)
    local sc=made.scene
    send(sc,"repeated",false)
    send(sc,"originY",.5)
    send(sc,"eyeLevel",0)
    send(sc,"cropOrigin",U.zero2)
    send(sc,"removeForeground",false)
    send(sc,"displayLight",U.zero4)
    send(sc,"trayLight",U.zero4)
    send(sc,"streetDepth",0)
    send(sc,"backgroundFlash",0)
    send(sc,"flashRadius",-1)
    send(sc,"contactHeight",2)
    send(sc,"gridBounds",U.grid)
    send(sc,"ao",contact)
    send(sc,"radiance",radiance)
    send(sc,"lampPower",1)
    send(sc,"shadows",set.sun)
    send(sc,"softMask",set.soft)
    send(sc,"coverageTexel",1/256)
    send(sc,"windowLight",glow)
    if compact then
        made.casters=program("casters")
        for _,name in ipairs({"moving","receivers"}) do
            set[name]=own(G.newCanvas(256,256,{dpiscale=1,format=mask}))
            set[name]:setFilter("linear","linear")
        end
        send(sc,"contactMask",set.receivers)
        send(made.casters,"heights",set.sun)
        send(made.casters,"softMask",set.soft)
        send(made.casters,"closeMask",set.contact)
        send(made.casters,"window",{0,0,1})
    else
        send(sc,"contactMask",set.contact)
        made.air,made.glow=program("air",survey),program("crystal_glow",nil,mod:read("crystal_glow.glsl"))
        send(made.air,"eyeLevel",0)
        send(made.air,"originY",.5)
        send(made.air,"sunMap",set.sun)
        send(made.glow,"windowLight",glow)
        -- Crystal's towers keep their upper floors in focus.
        made.lens=program("lens",survey.."#define UPRIGHT_FOCUS\n"..(mobile and "" or "#define RESOLVE_EDGES\n"))
        send(made.lens,"cutout",U.zero4)
        for i=1,#PROBES do send(made.lens,PROBES[i],U.none) end
        send(made.lens,"flashRadius",-1)
        send(made.lens,"strength",1)
        send(made.lens,"timeShade",U.none)
        if relief then
            made.fine,made.coarse=program("relief",language),program("relief",language.."#define WIDE\n")
            set.relief=own(G.newCanvas(512,256,{dpiscale=1,format="rgba16f"}))
            set.relief:setFilter("nearest","nearest")
            send(made.fine,"texel",1/768)
            send(made.coarse,"texel",1/768)
            send(sc,"relief",set.relief)
        end
    end
    filled=nil
    clearCache()
    shaders,maps=made,set
end

local function forget(release)
    for _,resource in ipairs(owned) do release(resource) end
    for _,resource in pairs(buffers or {}) do
        if type(resource)~="number" then release(resource) end
    end
    owned,known,shaders,maps,buffers,contact,radiance,filled,last={},{},nil,nil,nil,nil,nil,nil,nil
    volumeFiltered,volumeFilter,airCache=nil,nil,nil
    clearCache()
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
    buffers,airCache=fresh,nil
    -- Send buffer-bound uniforms once per resize.
    U.view[1],U.view[2]=fresh.x,fresh.y
    send(shaders.glow,"viewSize",U.view)
    if fresh.depth then send(shaders.air,"geometry",fresh.depth) end
    local ls=shaders.lens
    send(ls,"haze",fresh.pong)
    send(ls,"revealed",fresh.view)
    send(ls,"geometry",fresh.depth or fresh.view)
    send(ls,"mist",fresh.volume and 1 or 0)
    send(ls,"hasDepth",not not fresh.depth)
    U.pixel[1],U.pixel[2]=1/fresh.x,1/fresh.y
    send(ls,"pixel",U.pixel)
    S.lensAtm,S.lensAtmFilter,S.lensVolW,S.lensVolH=nil,nil,nil,nil
    S.airVw,S.airVh=nil,nil
end

local function initReady(w,h,dpi)
    if not shaders then initialize() end
    fit(w,h,dpi)
end

-- True once everything the lit frame needs exists. A refusal leaves the
-- caller its plain shader and is tried again later.
function L.ready(w,h,dpi,tick)
    if shaders and buffers and buffers.w==w and buffers.h==h and buffers.dpi==dpi then return true end
    if tick<retry then return false end
    G.push("all")
    local ok,err=pcall(initReady,w,h,dpi)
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
local function soften(src,dst,x,y,side,bound)
    overwrite(dst)
    if not bound then G.setShader(shaders.blur) end
    side=side or 0
    if S.bx~=x or S.by~=y or S.bs~=side then
        S.bx,S.by,S.bs=x,y,side
        U.step[1],U.step[2],U.step[3]=x,y,side
        send(shaders.blur,"stepSize",U.step)
    end
    G.draw(src,0,0,0,dst:getWidth()/src:getWidth(),dst:getHeight()/src:getHeight())
end

local function filter(slope,datum)
    G.setDepthMode()
    G.setBlendMode("replace","premultiplied")
    overwrite(maps.contact)
    G.setShader(shaders.coverage)
    local width,_,diffusion=Sunmap.floorFilter(EMPTY,extent)
    send(shaders.coverage,"sunSlope",slope)
    send(shaders.coverage,"datum",datum)
    if diffusion~=0 then send(shaders.coverage,"diffusion",diffusion) end
    G.draw(maps.sun,0,0,0,1/3,1/3)
    local side
    if device.mobile then width,side=Sunmap.maskFilter(width,256) end
    soften(maps.contact,maps.scratch,width,0,side)
    soften(maps.scratch,maps.soft,0,width,side,true)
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
        send(s,"radius",.076/extent)
        G.draw(maps.moving)
    end
end

-- Move the next draw to a map at x,z cells from the current one.
function L.at(x,z)
    local s,f=frame.shader,frame
    local cx,cz=f.room.focus[1]-x,f.room.focus[2]-z
    local sx,sz=centre[1]-x,centre[2]-z
    local ox,oz=f.origin[1]+x,f.origin[2]+z
    local fx,fz=f.x-x,f.z-z
    if s==shaders.scene then
        if device.compact then
            local mom=f.edge=="outdoor" and f.moment or 0
            if S.fc1~=cx or S.fc2~=cz or S.fc3~=sx or S.fc4~=sz then
                S.fc1,S.fc2,S.fc3,S.fc4=cx,cz,sx,sz
                U.centres[1],U.centres[2],U.centres[3],U.centres[4]=cx,cz,sx,sz
                send(s,"fieldCentres",U.centres)
            end
            if S.fp1~=fx or S.fp2~=fz or S.fp3~=mom then
                S.fp1,S.fp2,S.fp3=fx,fz,mom
                U.pose[1],U.pose[2],U.pose[3],U.pose[4]=fx,fz-.1,mom,0
                send(s,"fieldPose",U.pose)
            end
        else
            if S.scx~=cx or S.scz~=cz then
                S.scx,S.scz=cx,cz
                U.centre[1],U.centre[2]=cx,cz
                send(s,"centre",U.centre)
            end
            if S.ssx~=sx or S.ssz~=sz then
                S.ssx,S.ssz=sx,sz
                U.shadow[1],U.shadow[2]=sx,sz
                send(s,"shadowCentre",U.shadow)
            end
            if S.sfx~=fx or S.sfz~=fz then
                S.sfx,S.sfz=fx,fz
                U.focus[1],U.focus[2]=fx,fz
                send(s,"walkAt",U.focus)
                send(s,"focus",U.focus)
            end
        end
        if S.sox~=ox or S.soz~=oz then
            S.sox,S.soz=ox,oz
            U.offset[1],U.offset[2]=ox,oz
            send(s,"worldOffset",U.offset)
        end
    else
        U.centre[1],U.centre[2]=cx,cz
        U.shadow[1],U.shadow[2]=sx,sz
        U.offset[1],U.offset[2]=ox,oz
        U.focus[1],U.focus[2]=fx,fz
        send(s,"centre",U.centre)
        send(s,"shadowCentre",U.shadow)
        send(s,"walkAt",U.focus)
        send(s,"focus",U.focus)
        send(s,"worldOffset",U.offset)
    end
end
function L.sheet(image)
    local w,h=image:getDimensions()
    if S.shW~=w or S.shH~=h then
        S.shW,S.shH=w,h
        U.size[1],U.size[2]=w,h
        send(frame.shader,"sheetSize",U.size)
    end
end

-- f: room, x and z of the subject in cells, its foot lift, edge, daytime,
-- origin of the map in the connected world, datum, windows (their ink at
-- night, from L.windows), key of everything that casts. cast(shader) draws the casters. Floors stay out of the sun map.
function L.sun(f,cast)
    frame=f
    f.look,f.slope=L.look(f.edge,f.daytime)
    f.moment=f.edge=="outdoor" and love.timer.getTime()%7200 or 0
    local room=f.room
    -- A room shown whole is drawn at its own span, not that of the host view.
    extent=Camera.sunExtent(room.cam,room.span*room.w/room.h,room.span)
    local texel=extent/256
    local x=math.floor((room.focus[1]+f.origin[1])/texel+.5)*texel-f.origin[1]
    local z=math.floor((room.focus[2]+f.origin[2])/texel+.5)*texel-f.origin[2]
    U.snap[1],U.snap[2]=x,z
    if last and last.key==f.key and last.datum==f.datum
        and Sunmap.cached(last,last.grid,U.snap,f.slope,extent,.25) then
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
    local s=shaders.sun
    f.shader=s
    send(s,"extent",extent)
    send(s,"datum",f.datum)
    send(s,"sunSlope",f.slope)
    send(s,"camera",room.cam)
    cast(s)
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
    local room,sl=f.room,f.slope
    if S.room~=room or S.ext~=extent or S.dat~=f.datum or S.sl~=sl then
        S.room,S.ext,S.dat,S.sl=room,extent,f.datum,sl
        send(s,"extent",extent)
        send(s,"datum",f.datum)
        send(s,"sunSlope",sl)
        U.size[1],U.size[2]=room.w,room.h
        send(s,"resolution",U.size)
        send(s,"gameSize",U.size)
        send(s,"camera",room.cam)
        send(s,"depthScale",room.depthScale)
    end
    if f.edge=="outdoor" and not device.compact then
        if S.mom~=f.moment then S.mom=f.moment;send(s,"moment",f.moment) end
    end
    if S.look~=f.look or S.edge~=f.edge or S.win~=f.windows then
        S.look,S.edge,S.win=f.look,f.edge,f.windows
        send(s,"indoors",f.edge=="outdoor" and 0 or 1)
        send(s,"cave",f.edge=="cave" and 1 or 0)
        send(s,"dusk",f.look.dusk)
        send(s,"timeShade",f.look.shade)
        local ink=f.windows
        send(s,"windowPower",ink and 1 or 0)
        send(s,"windowInk",ink or U.none)
    end
    return s,b.depth and b.view
end

-- Spread the light of the windows over whatever is drawn around them.
local function halo()
    local b,room=buffers,frame.room
    local s=shaders.glow
    overwrite(b.ping)
    G.setShader(s)
    send(s,"spill",U.none)
    G.draw(b.view,0,0,0,b.ping:getWidth()/room.w,b.ping:getHeight()/room.h)
    -- In map cells, so the halo keeps its size at any zoom.
    local cell=room.cam[3]/room.w
    local aspect=room.w/room.h
    for i=1,#HALO_REACHES do
        local reach=HALO_REACHES[i]
        soften(b.ping,b.pong,reach*cell,0,nil,i>1)
        soften(b.pong,b.ping,0,reach*cell*aspect,nil,true)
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
        local gkey=f.geomKey or f.key
        local cachedAir=outdoors==0 and gkey~=nil and airCache
            and airCache.volume==volume and airCache.depth==b.depth
            and airCache.key==gkey and airCache.w==w and airCache.h==h
            and airCache.c1==cam[1] and airCache.c2==cam[2]
            and airCache.c3==cam[3] and airCache.c4==cam[4]
            and airCache.fx==room.focus[1] and airCache.fz==room.focus[2]
        if not cachedAir then
            airCache=nil
            local s=shaders.air
            beginLighting(volume)
            G.setShader(s)
            if S.airOut~=outdoors or S.aRoom~=room or S.airVw~=w or S.airVh~=h then
                S.airOut,S.aRoom,S.airVw,S.airVh=outdoors,room,w,h
                send(s,"outdoors",outdoors)
                send(s,"camera",cam)
                send(s,"depthScale",room.depthScale)
                U.view[1],U.view[2]=w,h
                send(s,"viewSize",U.view)
            end
            if S.afx~=room.focus[1] or S.afz~=room.focus[2] then
                S.afx,S.afz=room.focus[1],room.focus[2]
                send(s,"centre",room.focus)
            end
            if outdoors>.5 then
                if S.aox~=f.origin[1] or S.aoz~=f.origin[2] then
                    S.aox,S.aoz=f.origin[1],f.origin[2]
                    send(s,"origin",f.origin)
                end
                if S.adat~=f.datum or S.aext~=extent or S.asl~=f.slope then
                    S.adat,S.aext,S.asl=f.datum,extent,f.slope
                    send(s,"datum",f.datum)
                    send(s,"extent",extent)
                    send(s,"sunSlope",f.slope)
                end
                if S.asx~=centre[1] or S.asz~=centre[2] then
                    S.asx,S.asz=centre[1],centre[2]
                    send(s,"shadowCentre",centre)
                end
                if S.amom~=f.moment then S.amom=f.moment;send(s,"moment",f.moment) end
            end
            G.draw(b.view,0,0,0,volume:getWidth()/room.w,volume:getHeight()/room.h)
            if outdoors==0 and gkey~=nil then
                airCacheBox.volume,airCacheBox.depth,airCacheBox.key=volume,b.depth,gkey
                airCacheBox.w,airCacheBox.h=w,h
                airCacheBox.c1,airCacheBox.c2,airCacheBox.c3,airCacheBox.c4=cam[1],cam[2],cam[3],cam[4]
                airCacheBox.fx,airCacheBox.fz=room.focus[1],room.focus[2]
                airCache=airCacheBox
            end
        end
        if b.resolved and outdoors>.5 then
            beginLighting(b.resolved)
            local vw,vh=volume:getDimensions()
            if S.airVw~=vw or S.airVh~=vh then
                S.airVw,S.airVh=vw,vh
                U.view[1],U.view[2]=vw,vh
                send(shaders.air,"viewSize",U.view)
            end
            S.airOut=-1
            send(shaders.air,"outdoors",-1)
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
    soften(b.ping,b.pong,0,width,nil,true)
    overwrite(f.output)
    local s=shaders.lens
    G.setShader(s)
    local dx,dz=f.x-room.focus[1],f.z-room.focus[2]
    local x,y,depth,unit=Camera.project(cam,dx,(f.lift or 0)+.75,dz)
    local atm=volume or b.view
    if S.lensAtm~=atm or S.lensAtmFilter~=volumeFilter then
        S.lensAtm,S.lensAtmFilter=atm,volumeFilter
        send(s,"atmosphere",atm)
    end
    if volume then
        local vw,vh=volume:getDimensions()
        if S.lensVolW~=vw or S.lensVolH~=vh then
            S.lensVolW,S.lensVolH=vw,vh
            U.view[1],U.view[2]=vw,vh
            send(s,"volumeSize",U.view)
        end
    end
    local sx,sy=w/2+x,h/2+y
    if S.ls1~=sx or S.ls2~=sy or S.ls3~=unit or S.ls4~=depth then
        S.ls1,S.ls2,S.ls3,S.ls4=sx,sy,unit,depth
        U.subject[1],U.subject[2],U.subject[3],U.subject[4]=sx,sy,unit,depth
        send(s,"subject",U.subject)
    end
    if S.lRoom~=room or S.lLook~=look or S.lOut~=outdoors then
        S.lRoom,S.lLook,S.lOut=room,look,outdoors
        send(s,"inverseDistance",cam[4])
        send(s,"depthScale",room.depthScale)
        send(s,"lensScale",scale)
        send(s,"outdoors",outdoors)
        send(s,"dusk",look.dusk)
        send(s,"shaftDim",1-look.glow)
        U.size[1],U.size[2]=room.w,room.h
        send(s,"gameSize",U.size)
    end
    G.draw(b.view)
    G.setShader()
end
return L
