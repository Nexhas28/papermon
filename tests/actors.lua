-- The live pose packer against a recording mesh and a faked Game3 host.
-- No GPU: quads, uploads and canvas calls are logged and checked.
local function noop() end
local log,canvases,depth={},{},0
local graphics=setmetatable({},{__index=function() return noop end})
function graphics.push() depth=depth+1 end
function graphics.pop() depth=depth-1 end
local scissor
function graphics.setScissor(x,y,w,h) if x then scissor={x,y,w,h} end end
function graphics.newCanvas(w,h)
    local c={w=w,h=h,setFilter=noop,getHeight=function() return h end}
    canvases[#canvases+1]=c
    return c
end
love={graphics=graphics}

local host={}
local function service(path,value)
    host[path:match("[^.]+$")]=value
    package.loaded[path]=value
end
local game="src.core.game3."
service(game.."player",{isVisible=function() return true end,jumpSpriteY=noop,walkPhase=noop,drawFlip=noop})
service(game.."objects",{forDraw=function() return host.list end,walkPhase=noop,fadeAlpha=noop})
local sheet={width=16,height=32,quads={[0]={}},image={}}
service(game.."ow_sprites",{getDraw=function() return sheet end,pose=function() return 0 end,
    draw=function() return true end,playerGraphicsId=function() return 7 end})
service(game.."field_effects",{_anims={},flyActive=noop,drawFront=noop,
    surfBlobWorldPos=function() if host.mount then return 24,40 end end,surfBlobY2=noop,drawSurfBlob=function() return true end,
    loadSheet=function() return {quads={[0]={}},image={}} end,
    collectActors=function(out) for i,a in ipairs(host.extras) do out[i]=a end end,
    playerReflectionPose=function() return nil,0,0 end})
service(game.."surf_bob",{})
service(game.."ss_anne_cutscene",{isActive=noop})
service(game.."field_view",{})
service("src.world.game3.Follower",{actor=function() return host.buddy end})
service(game.."map",{world={},current="here"})
service(game.."ghosts",{forDraw=function() return host.ghosts end})
service(game.."scripting.space",{})
service(game.."warp_arrow",{_state={visible=false}})

-- Each quad records its arguments and appends four vertices, so uploads,
-- rebasing and index ranges behave like the real builder.
local uploads,buffers={},0
local Mesh={indoorDepth=.75}
function Mesh.new()
    local m={vertices={},indices={}}
    local function four(x,y,z)
        local n=#m.vertices
        for i=1,4 do m.vertices[n+i]={x,y,z,0,0,0,0,1,4} end
        for _=1,6 do m.indices[#m.indices+1]=n+1 end
    end
    function m.actorQuad(_,x,y,z,u,v,w,h,sx,sy,kind,gap,support)
        log[#log+1]={"actor",x=x,y=y,z=z,u=u,v=v,w=w,h=h,sx=sx,sy=sy,kind=kind,gap=gap,support=support}
        four(x,y,z)
    end
    function m.quad(_,a,b,c,_,u,v,w,h,_,_,kind)
        log[#log+1]={"quad",x=(a[1]+b[1])/2,y=c[2],z=c[3],u=u,v=v,w=w,h=h,kind=kind}
        four((a[1]+b[1])/2,c[2],c[3])
    end
    function m.contactShadow() log[#log+1]={"shadow"} end
    function m.upload(self,previous)
        if #self.vertices==0 then return end
        if not previous then buffers=buffers+1;previous={id=buffers} end
        uploads[#uploads+1]=previous
        return previous
    end
    return m
end
local ripples,strips={},0
local modules={mesh=Mesh,
    water={ripple=function(_,x,y,z) ripples[#ripples+1]={x,y,z} end},
    props={batch=function() return {draws={}} end,upload=noop,prepare=noop},
    targets={erase=function() strips=strips+1 end}}
local import=assert(loadfile("tools/papermon_modules.lua"))(modules)
modules.camera=assert(loadfile("mods/papermon/camera.lua"))({},import)

local Player,View,Effects,World=host.player,host.field_view,host.field_effects,host.map
local Actors
local function reset()
    log,ripples={},{}
    host.list,host.extras,host.buddy,host.ghosts={},{},nil,nil
    Player.px,Player.py,Player.cellX,Player.cellY=32,48,2,3
    Player.facing,Player.surfing,Player.hideReflection="down",false,nil
    View.hideActors,Effects._anims,World.world=false,{},{}
    host.mount=false
    modules.actors=nil
    Actors=import("actors")
end
local grid={outdoor=true,compact=true,key=noop,at=function() return {} end,
    surface=function() return 0 end,actorSurface=function() return 0 end}
local ctx={cam={x=0,y=0},width=960,height=640,vw=240,vh=160}
local function update(g,motion,isReset)
    log={}
    return Actors.update(ctx,g or grid,nil,isReset,nil,nil,motion)
end
local function quads(name)
    local found={}
    for _,q in ipairs(log) do if q[1]==name then found[#found+1]=q end end
    return found
end
local function near(a,b) return math.abs(a-b)<1e-8 end
-- Feet of a 16px actor at pixel px,py.
local function at(q,px,py,message)
    assert(q and near(q.x,px/16+.5) and near(q.z,py/16+.78),message)
end

-- 90 and 120 Hz presents fall between ticks. Uniform steps move on the
-- local map and its neighbours, and the game's own positions stay put.
reset()
local function walker(cellX)
    return {cellX=cellX,cellY=2,targetX=cellX+1,targetY=2,px=cellX*16+4,py=32,
        progress=2,stepFrames=8,moving=true,graphicsId=1}
end
local npc,foreign,still,ghost=walker(1),walker(3),{cellX=5,cellY=2,graphicsId=1},walker(1)
foreign.foreign={}
host.list={npc,foreign,still}
host.ghosts={ghost}
World.world={{id="here",ox=0,oy=0},{id="north",ox=0,oy=-10}}
for _,case in ipairs({{motion=nil,px=0,py=0,npc=0},{motion={x=1,y=.5,phase=.5},px=1,py=.5,npc=1}}) do
    update(grid,case.motion,true)
    local q=quads("actor")
    assert(#q==5,"expected the player, three local actors and one neighbour")
    at(q[1],32+case.px,48+case.py,"player ignored the presented position")
    at(q[2],20+case.npc,32,"walking NPC not interpolated")
    at(q[3],52,32,"a scripted foreign actor was interpolated")
    at(q[4],80,32,"standing NPC drifted")
    at(q[5],20+case.npc,-128,"neighbouring NPC not interpolated")
    assert(npc.px==20 and ghost.px==20 and Player.px==32 and Player.py==48,"interpolation wrote to the host")
end
-- The surf mount travels with its rider between ticks.
reset()
Player.surfing=true
host.mount=true
for _,motion in ipairs({false,{x=2,y=0,phase=.5}}) do
    update(grid,motion or nil)
    local mount=quads("quad")[1]
    assert(mount and near(mount.x,(24+16+(motion and 2 or 0))/16),"surf mount left its rider behind")
end

-- Mod renderers size their own box. Large ones must not be cut off, and
-- bad answers fall back to the ordinary 48px box.
reset()
local asked,drew
local answer
local modded={x=64,y=80,facing="left",renderer={
    drawSize=function(_,facing) asked=facing;return unpack(answer) end,
    draw=function(_,x,y,cx,cy) drew={x-cx,y-cy,unpack(scissor)} end}}
host.extras={modded}
for _,case in ipairs({
    {{51,49},52,49,1},{{10,10},48,48,1},{{500,500},128,128,1},{{60.2,70.2},62,71,1},
    {{96,96,9},96,96,4},{{96,96,.01},96,96,.25},{{96,96,"x"},96,96,1},
    {{nil,96},48,48,1},{{96,"tall"},48,48,1},
}) do
    answer=case[1]
    update(grid,nil,true)
    local q=quads("actor")[2]
    local w,h,k=case[2],case[3],case[4]
    assert(q and q.w==w and q.h==h,"wrong box "..tostring(q and q.w).."x"..tostring(q and q.h))
    assert(near(q.sx,k/16) and near(q.sy/quads("actor")[1].sy,k),"wrong mod scale")
    -- The renderer draws its 16px cell centred on the bottom of the box.
    local x,y,sx,sy,sw,sh=unpack(drew)
    assert(sx==q.u and sy==q.v and sw==w and sh==h,"pose not scissored to its box")
    assert(x+8==q.u+w/2 and y+16==q.v+h,"pose drawn off centre in its box")
end
assert(asked=="left","renderer was not told which way it faces")
-- A full atlas drops the extra actor rather than overlapping another.
answer={128,128}
for i=1,7 do host.extras[i]=modded end
update(grid,nil,true)
local boxes=quads("actor")
assert(#boxes==7,"expected the player and six large boxes")
for i=2,#boxes do
    local a=boxes[i]
    assert(a.u+a.w<=511 and a.v>=272 and a.v+a.h<=543,"box outside the pose strip")
end

-- Followers and foreign avatars draw through the same path, honour hidden
-- reflections and cast a contact shadow only indoors.
reset()
local calls=0
host.buddy={x=16,y=16,draw=function() calls=calls+1 end,eventObject={hideReflection=true}}
host.list={{cellX=3,cellY=2,virtualId=9,foreign={},draw=function() calls=calls+1 end,hideReflection=true},
    {cellX=4,cellY=2,virtualId=10,foreign={},draw=function() calls=calls+1 end}}
update()
local q=quads("actor")
assert(calls==3 and #q==4,"follower or foreign avatar missing")
assert(q[1].kind==4 and q[2].kind==26 and q[3].kind==26 and q[4].kind==4,"hidden reflection ignored")
assert(#quads("shadow")==0,"outdoor sun shadow doubled")
local indoors=setmetatable({outdoor=false},{__index=grid})
update(indoors,nil,true)
assert(#quads("shadow")==4,"indoor actor lost its contact shadow")

-- Untamed Advanced injects the follower, wild encounters and effects
-- only inside the native field draw. Papermon sees the exported pools.
do
    reset()
    local other
    local mod={find=function(id) if id=="untamed_advanced" then return other end end}
    Actors=assert(loadfile("mods/papermon/actors.lua"))(mod,import)
    local bounds={minX=0,maxX=10,minZ=0,maxZ=10}
    local pending,draws,shiftX,shiftY=nil,0,0,0
    function graphics.translate(x,y) shiftX,shiftY=x,y end
    function graphics.origin() shiftX,shiftY=0,0 end
    local function draw(self,x,y)
        local u,v,w,h=unpack(scissor)
        assert(x+8==u+w/2 and y+16==v+h,"Untamed expects screen coordinates at the base of its box")
        assert(not pending and shiftX==0 and shiftY==0,"the previous actor's icon leaked into this pose")
        if not self.fx then
            assert(w>=64 and h>=76,"large jumping pose clipped")
            if (self.emote or -1)>=0 or (self.icon or -1)>=0 then pending={x,y} end
        end
        draws=draws+1
        return true
    end
    local buddy={active=true,visible=true,px=48,py=64,draw=draw,emote=1,icon=-1}
    local wild={active=true,visible=true,px=85,py=32,draw=draw,moving=true,hideReflection=true,emote=-1,icon=0}
    local plain={active=true,visible=true,px=32,py=32,draw=draw,emote=-1,icon=-1}
    local unplaced={active=true,visible=true,draw=draw}
    local sparkle={active=true,visible=true,px=80,py=33,draw=draw,fx=true}
    local engine={actors={buddy,wild,plain,unplaced},Owe={fx={sparkle}}}
    function engine.flushOverlays()
        if not pending then return end
        local u,v,w,h=unpack(scissor)
        assert(w==16 and pending[1]+shiftX==u and pending[2]+shiftY==v+h-16,"icon missed its atlas strip")
        pending=nil
    end
    local outline
    local function frame()
        log,draws={},0
        local _,_,range=Actors.update(ctx,indoors,bounds)
        outline=range
        assert(not pending and depth==0,"Untamed left an overlay or graphics state behind")
        return quads("actor")
    end
    assert(#frame()==1,"missing mod changed the scene")
    other={exports={engine=engine}}
    local live=frame()
    assert(#live==4 and draws==4 and #host.list==0,"missing or duplicate Untamed actors")
    at(live[2],48,64,"follower misplaced")
    at(live[3],85,32,"mid-step encounter snapped to a tile")
    at(live[4],32,32,"plain encounter misplaced")
    assert(live[3].kind==26 and Actors.walking(bounds),"moving encounter lost reflection flag or idle pacing")
    local effects=quads("quad")
    assert(#effects==3 and #quads("shadow")==4,"icons or spawn effect missing or casting shadows")
    for _,effect in ipairs(effects) do assert(effect.kind==8,"effect included in reflections") end
    buddy.invisible,wild.px,plain.active,sparkle.active=true,512,false,false
    assert(#frame()==1 and draws==0 and not Actors.walking(bounds),"recalled or distant actor still active")
    wild.px,wild.visible=85,false
    assert(#frame()==1 and not Actors.walking(bounds),"invisible encounter drawn")
    wild.visible,View.hideActors=true,true
    assert(#frame()==0 and draws==0 and not Actors.walking(bounds),"scripted hide missed Untamed actors")
    View.hideActors,wild.active=false,false
    assert(#frame()==1 and draws==0,"despawned actor retained")

    -- Static Pokémon are normal map events. Only mapped IDs with Mod
    -- sprites enabled use Untamed's animated draw hook in place of the cache.
    engine.C,engine.V={OW_STATIC_RESKIN=true},{reskin={[109]=143}}
    host.list={{cellX=3,cellY=2,graphicsId="109",facing="left"},{cellX=5,cellY=2,graphicsId=1}}
    local sprites=host.ow_sprites
    local original=sprites.draw
    function sprites.draw(gid,x,y,cx,cy,facing)
        assert(gid=="109" and facing=="left","reskinned the wrong map event")
        assert(x-cx+8==scissor[1]+32 and y-cy+16==scissor[2]+64,"reskin clipped")
        draws=draws+1
        return true
    end
    for _=1,2 do
        frame()
        assert(outline[3]==18 and draws==1,"animated reskin cached or duplicated")
    end
    host.list[1].raiseY=-8
    local raised=frame()[2]
    at(raised,48,32,"jump moved the reskinned event across the map")
    assert(near(raised.y,.02+8*raised.sy),"reskin lost its jump height")
    engine.C.OW_STATIC_RESKIN=false
    assert(frame()[2].w==16 and draws==0,"disabled reskin remained active")
    sprites.draw=original
    buddy.invisible,other=false,nil
    frame()
    assert(outline[3]==18 and draws==0,"disabled mod kept drawing")
    graphics.translate,graphics.origin=nil,nil
end

-- Scripts hide every actor, the mount included.
reset()
Player.surfing,View.hideActors=true,true
host.mount=true
host.buddy={x=16,y=16,draw=function() error("hidden follower drawn") end}
host.list={{cellX=1,cellY=1,graphicsId=1}}
host.extras={{x=0,y=0,renderer={draw=function() error("hidden mod actor drawn") end}}}
local _,_,outline=update()
assert(#log==0 and not outline,"hidden actors left geometry behind")

-- On phones a still field redraws at 15 Hz. Only a walker the last frame
-- could show lifts that. Count the finished frames of the real renderer.
do
    local function stub(t) return setmetatable(t or {},{__index=function() return noop end}) end
    local function canvas(w,h)
        w,h=w or 256,h or 256
        return stub({getWidth=function() return w end,getHeight=function() return h end,
            getDimensions=function() return w,h end})
    end
    Mesh.indoorRise,Mesh.viewDepth=.66,function() return .75 end
    local drawn,now=0,0
    local g=stub({newCanvas=canvas,newShader=function() return stub() end,
        getRendererInfo=function() return "OpenGL ES","3.2","test","test" end,
        getSupported=function() return {} end,getCanvasFormats=function() return {} end})
    local place=setmetatable({compact=false,originX=0,originZ=0,mask={},texture=canvas(),
        x0=0,z0=0,x1=59,z1=59},{__index=grid})
    local buffer={view=canvas(),final=canvas(),ping=canvas(),pong=canvas()}
    local parts={camera=modules.camera,sunmap=dofile("mods/papermon/sunmap.lua"),
        scenery=stub({canReuse=function() return true end,acquire=function() return place,{} end}),
        targets=stub({group=function() return buffer end,fit=function(_,w,h) return canvas(w,h) end}),
        fieldfx=stub({mosaicLevel=function() return 0 end}),
        focus=stub({project=function() drawn=drawn+1;return {} end}),
        grid=stub({canonical=function(pair) return pair end}),
        timeofday=stub({dusk=function() return 0 end})}
    local layout={width=60,height=60,pair="p"}
    local maps={here={mapType=2,midLayout=layout},room={mapType=8,midLayout=layout}}
    local session={map="here"}
    local services={["src.core.game3.player"]=Player,
        ["src.core.game3.runtime"]={getSession=function() return session end},
        ["src.core.game3.field_effects"]={bgFlashAlpha=function() return 0 end},
        ["src.core.FrameCap"]={current=60},["src.core.RefreshRate"]={},["src.core.FixedStep"]={}}
    local env=setmetatable({love={graphics=g,timer={getTime=function() return now end}},
        require=function(name) return services[name] or stub() end},{__index=_G})
    local field={cam={x=200,y=240},width=960,height=640,vw=240,vh=160,level=1,worldCanvas=canvas(),
        game={data={maps=maps}}}
    -- Finished frames in one second at 60 Hz, once the view has settled.
    local function redraws(cellX,change,map,walks)
        reset()
        session.map=map or "here"
        place.outdoor,place.still=session.map=="here",session.map=="room"
        Player.px,Player.py=320,320
        local npc={cellX=cellX,cellY=20,graphicsId=1,visible=true}
        host.list={npc}
        -- The host's own list still holds the characters it does not draw.
        host.objects._order,host.objects._byId={1},{npc}
        if change then change(npc) end
        parts.actors,parts.idle=Actors,assert(loadfile("mods/papermon/idle.lua"))()
        local render=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)(
            {read=function() return "" end},function(name) return parts[name] or stub() end).render
        for i=0,75 do
            now=100+i/60
            npc.moving=walks~=false and i%17~=16
            npc.px=cellX*16+(npc.moving and i%17 or 0)
            render(field)
            if i==15 then drawn=0 end
        end
        return drawn
    end
    local function idle(count) return count>=12 and count<=15 end
    assert(redraws(22)==60,"drew a visible walker at the idle rate")
    assert(idle(redraws(48)),"a walker outside the view kept the field awake")
    assert(idle(redraws(22,function(npc) npc.visible=false;host.list={} end)),"woke for a character the host does not draw")
    assert(idle(redraws(22,function() View.hideActors=true end)),"woke while every character was hidden")
    -- Rooms have no bounds, and a scripted offset can reach back into view.
    -- A room still reuses its picture between steps, and when nobody walks.
    assert(redraws(48,nil,"room")>50,"drew a walker in a room at the idle rate")
    assert(redraws(48,nil,"room",false)==0,"redrew a still room")
    assert(idle(redraws(22,nil,nil,false)),"a standing character kept the field awake")
    assert(redraws(48,function(npc) npc.raiseX=-400 end)==60,"drew a scripted offset at the idle rate")
    -- The same rule covers a connected map, at its own offset.
    local function neighbour(npc)
        host.list,host.ghosts={},{npc}
        World.world={{id="here",ox=0,oy=0},{id="east",ox=20,oy=0}}
    end
    assert(redraws(2,neighbour)==60,"drew a walker on the next map at the idle rate")
    assert(idle(redraws(22,neighbour)),"a distant walker on the next map kept the field awake")
    host.objects._order,host.objects._byId=nil,nil
    Mesh.indoorRise,Mesh.viewDepth=nil,nil
end

-- The occlusion outline covers the rider and, when surfing, the mount.
reset()
host.list={{cellX=1,cellY=1,graphicsId=1}}
_,_,outline=update()
assert(outline[1]==1 and outline[2]==6 and outline[3]==12,"wrong walking outline")
Player.surfing=true
host.mount=true
_,_,outline=update()
assert(outline[1]==1 and outline[2]==12 and outline[3]==18,"mount left out of the outline")
-- The rider sits above the water and a hidden reflection stays hidden.
Player.hideReflection=true
update()
assert(near(quads("actor")[1].y,.02+.45) and quads("actor")[1].kind==26,"wrong mounted pose")
assert(quads("quad")[1].kind==26,"mount still reflected")

-- Emotes float above the head, hot springs ripple and flat grass covers
-- or host shadows are not drawn again.
reset()
local function flat() error("redundant flat effect drawn") end
local emotes=0
host.extras={{kind="field_effect_grass",x=0,y=0,draw=flat},{kind="field_effect_npc_grass",x=0,y=0,draw=flat},
    {kind="field_effect_shadow",x=0,y=0,draw=flat},
    {kind="field_effect_emote",x=32,y=16,draw=function() emotes=emotes+1 end},
    {kind="field_effect_hot_springs",x=48,y=64,draw=flat}}
update()
local emote=quads("quad")[1]
assert(emotes==1 and #quads("quad")==1,"wrong attached effects")
assert(near(emote.y,1.65) and emote.w==16 and emote.h==16,"emote sank into its owner")
assert(#ripples==1 and near(ripples[1][1],3.5) and near(ripples[1][3],4.57),"hot spring ripple misplaced")
-- Tracks follow the raised ground. Hidden ones leave nothing behind.
reset()
Effects._anims={{kind="tracks",visible=true,cx=2,cy=3,frame=0},{kind="tracks",visible=false,cx=4,cy=3},
    {kind="ripple",cx=5,cy=6,frame=0},{kind="ripple",cx=5},{kind="dust",cx=1,cy=1}}
update(setmetatable({surface=function() return .5 end},{__index=grid}))
local marks=quads("quad")
assert(#marks==2,"wrong ground marks")
assert(near(marks[1].y,.509) and near(marks[2].y,.009),"ground marks left their surface")

-- Never rewrite the buffer the GPU is still reading: the two newest frames
-- alternate, for actors and contact shadows alike.
reset()
local shaded=setmetatable({outdoor=false},{__index=grid})
function Mesh.contactShadow(m) m.vertices[#m.vertices+1]={0,0,0};log[#log+1]={"shadow"} end
local make=Mesh.new
function Mesh.new()
    local m=make()
    m.contactShadow=Mesh.contactShadow
    return m
end
local seen={}
for i=1,6 do
    Player.px=32+i
    local actors,ground=update(shaded)
    assert(actors and ground and actors~=ground,"missing stream")
    seen[i]={actors,ground}
end
for i=2,6 do
    assert(seen[i][1]~=seen[i-1][1],"rewrote the actor buffer in flight")
    assert(seen[i][2]~=seen[i-1][2],"rewrote the shadow buffer in flight")
end
assert(seen[1][1]==seen[3][1] and seen[2][2]==seen[4][2],"allocated a buffer every frame")
Mesh.new=make
-- A connected view shifts every vertex exactly once.
local actors=update(setmetatable({dx=10,dz=20},{__index=grid}))
assert(actors,"missing rebased actors")
local moved
local upload=uploads
do
    local previous=Mesh.new
    function Mesh.new()
        local m=previous()
        local send=m.upload
        m.upload=function(self,old) if not moved then moved=self.vertices[1] end;return send(self,old) end
        return m
    end
    update(setmetatable({dx=10,dz=20},{__index=grid}))
    Mesh.new=previous
end
-- A stationary event shares its rows between frames: they must not drift.
host.list={{cellX=4,cellY=2,graphicsId=1}}
local view=setmetatable({dx=10,dz=20},{__index=grid})
local shared
do
    local previous=Mesh.new
    function Mesh.new()
        local m=previous()
        local send=m.upload
        m.upload=function(self,old)
            if #self.vertices>4 then shared=self.vertices[5] end
            return send(self,old)
        end
        return m
    end
    for _=1,3 do update(view) end
    Mesh.new=previous
end
assert(shared and near(shared[1],4.5+10) and near(shared[3],2.78+20),"cached actor drifted across the map edge")
assert(upload and near(moved[1],Player.px/16+.5+10) and near(moved[3],48/16+.78+20),"wrong rebase")
-- Leaving the field releases both buffer pairs and the pose canvas.
local released={}
Actors.disposeField(function(...)
    for i=1,select("#",...) do local v=select(i,...);if v then released[#released+1]=v end end
end)
assert(#released==5,"expected four streams and the pose canvas, got "..#released)

-- A mod that errors while drawing must not leave the graphics stack pushed
-- or the atlas bound for the next frame.
reset()
host.extras={{x=0,y=0,renderer={draw=function() error("broken draw") end}}}
local ok,err=pcall(update)
assert(not ok and tostring(err):find("broken draw",1,true),"draw error swallowed")
assert(depth==0,"graphics state leaked after a failed draw")
host.extras={}
update()
assert(depth==0 and #quads("actor")==1,"packer stayed broken after an error")

-- The warm-up allocates and erases once, before the first field frame.
reset()
local made,erased=#canvases,strips
Actors.warmup()
Actors.warmup()
assert(#canvases==made+1 and canvases[#canvases].w==512 and canvases[#canvases].h==544,"wrong warm-up canvas")
assert(strips==erased+1 and depth==0,"repeated or leaking warm-up")

-- Use the real mesh writer: a previous pose still participates in
-- Idle.poses and a stationary event can outlive both stream buffers.
do
    local real=assert(loadfile("mods/papermon/mesh.lua"))()
    function real:upload() return self end
    modules.mesh=real
    local canvas=graphics.newCanvas
    function graphics.newCanvas(w,h)
        local c=canvas(w,h)
        function c:getDimensions() return w,h end
        return c
    end
    reset()
    local event={cellX=4,cellY=2,graphicsId=1}
    host.list={event}
    local function pack(prior)
        local frame={}
        Actors.update(ctx,shaded,nil,false,frame,prior)
        return frame
    end
    local one=pack()
    local idle=one.body.vertices[5]
    Player.px=48
    event.moving=true
    event.cellX=7
    local two=pack(one)
    assert(not two.matched and one.body.vertices[1][1]==2 and two.body.vertices[1][1]==3,"overwrote the prior pose")
    assert(one.marks.vertices[1]~=two.marks.vertices[1],"overwrote the prior contact shadow")
    local three=pack(two)
    assert(three.matched and three.body.vertices[1]==one.body.vertices[1],"failed to reuse the older stream")
    assert(three.marks.vertices[1]==one.marks.vertices[1],"failed to reuse the older contact shadow")
    event.cellX,event.moving=4,false
    local four=pack(three)
    assert(four.body.vertices[5]==idle and idle[1]==4,"recycled a stationary event")
    -- Distinct indoor actors sharing scratch shadowPose keep their own contact UVs.
    local tall={width=16,height=32,quads={[0]={}},image={}}
    local wide={width=32,height=16,quads={[0]={}},image={}}
    local origGetDraw=host.ow_sprites.getDraw
    host.ow_sprites.getDraw=function(gid) return gid==2 and wide or tall end
    host.list={{cellX=2,cellY=2,graphicsId=2,moving=true},{cellX=5,cellY=2,graphicsId=1,moving=true}}
    local five=pack(four)
    local v1,v2=five.marks.vertices[5],five.marks.vertices[9]
    assert(v1 and v2 and (v1[15]-v1[13])~=0 and (v2[15]-v2[13])~=0
        and (v1[15]-v1[13])>(v2[15]-v2[13]),"shared shadowPose corrupted distinct actor shadows")
    host.ow_sprites.getDraw=origGetDraw
end
