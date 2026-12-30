-- Run from the repository root with luajit tests/battleview_render.lua.
-- A battle view (exports.battle) can look low and turn about its centre.
-- The real visibility filters must keep whatever that view shows, and
-- project() must only place figures on a view that finished drawing.
local function noop() end
local function stub(t) return setmetatable(t or {},{__index=function() return noop end}) end
local function shader() return stub({hasUniform=function() return true end}) end
local instanced
love={graphics=stub({newShader=shader,
    newMesh=function(_,n) return stub({getVertexCount=function() return n end}) end,
    drawInstanced=function(_,count) instanced=count end})}

local parts={art=stub(),reefart=stub(),reefs=stub(),targets=stub({fit=function() return "mirror" end})}
local function module(name)
    if parts[name]==nil then parts[name]=assert(loadfile("mods/papermon/"..name..".lua"))({},module) end
    return parts[name]
end
parts.mesh=assert(loadfile("mods/papermon/mesh.lua"))()
local Mesh,Camera,Instances,Water=module("mesh"),module("camera"),module("instances"),module("water")

-- A 15 by 10 tile view at the field's size and default lens.
local W,H,width,height=1500,1000,15,10
local centre={100.5,100.78}
local function view(pitch,yaw)
    local cam=Camera.new({},1,H/height,height)
    cam[1],cam[2]=math.sin(math.rad(pitch)),math.cos(math.rad(pitch))
    if yaw~=0 then cam.turn={math.sin(math.rad(yaw)),1-math.cos(math.rad(yaw))} end
    -- As the renderer sets them for a battle view.
    cam.lift,cam.nearCut=0,2.5
    cam.reach,cam.across=Camera.reach(cam,height,width)
    return cam
end
-- Where a point on the ground lands, as fractions of the picture.
local function spot(cam,x,z)
    local u,v=Camera.project(cam,x-centre[1],0,z-centre[2])
    return .5+u/W,cam.originY+v/H
end
local function shown(cam,x,z)
    local u,v=spot(cam,x,z)
    return u>0 and u<1 and v>0 and v<1
end

-- One tile of everything a filter decides on: a placement and its canopy,
-- a pond, a terrain chunk.
local function place(x,z)
    local row={x+.5,0,z+.5,1,1,1,1}
    local batch={rows={row},bounds={-.5,0,-.5,.5,.2,.5},stream=stub(),
        canopy={views={},mesh=stub()},[1]="model",[2]=0}
    local chunk={minX=x,maxX=x+1,minZ=z,maxZ=z+1,minY=0,maxY=0,first=1,last=1,count=6,pass=true}
    local runs={{x=x,right=x+1,z=z}}
    return {filterInstances=true,draws={batch},tileSize={1,1},
        chunks={bands={chunk},list={chunk}},
        water={x=x,X=x,z=z,Z=z,low=0,high=0,runs=runs},
        texture=stub({getDimensions=function() return 16,16 end}),originX=0,originZ=0}
end
local function rows(g) return g.draws[1][2] end
local function chunks(g) return #g.chunks.view[true] end
local function canopy(g,cam)
    instanced=0
    Instances.draw(g,shader(),false,false,{minX=-1e9,maxX=1e9,minZ=-1e9,maxZ=1e9,
        cam=cam,centre=centre,scale=cam[3],w=W,h=H})
    return instanced
end
-- The mirror's bands must reach the pond's own pixel at a quarter size.
local function mirrored(g,cam)
    local mw,mh=math.ceil(W*.25),math.ceil(H*.25)
    local bands=Water.mirrorBands(g.water.runs,cam,centre,W,H,mw,mh)
    local u,v=spot(cam,g.water.x+.5,g.water.z+.5)
    local i=math.floor(v*mh/8)
    return bands.left[i]<=u*mw and bands.right[i]>=u*mw
end
local function filter(g,cam)
    local extent,across=Camera.sunExtent(cam,width,height)
    Instances.prepare(g,centre,cam,width,height,{0,0},extent,false,across)
    Mesh.cull(g,centre[1],centre[2],cam,width,height)
end

-- The reported case: 20 degrees of turn and 14 of tilt put this tile's
-- centre on the picture's left, where its grass and pond were dropped.
do
    centre[1],centre[2]=100,100
    local cam=view(14,20)
    local u,v=spot(cam,86.5,88.5)
    assert(math.abs(u-.091)<.001 and math.abs(v-.238)<.001,"wrong reported spot")
    local g=place(86,88)
    filter(g,cam)
    assert(rows(g)==1 and canopy(g,cam)==1,"grass dropped")
    assert(chunks(g)>0,"ground dropped")
    assert(Water.visible(g.water.runs,cam,centre,W,H,0,0) and mirrored(g,cam),"pond dropped")
    assert(Water.render(g,stub(),nil,nil,cam,centre,W,H,0,"",{0,0})=="mirror","no reflection")
end

-- Every tile whose centre shows, at every tilt and turn the Battle Camera
-- reaches: each filter keeps it. The battle's centre is a cell's feet.
centre[1],centre[2]=100.5,100.78
local seen=0
for _,pitch in ipairs({14,30,48.68,55}) do
    for _,yaw in ipairs({-20,-10,0,10,20}) do
        local cam=view(pitch,yaw)
        for z=60,115 do
            for x=70,131 do
                if shown(cam,x+.5,z+.5) then
                    seen=seen+1
                    local g=place(x,z)
                    filter(g,cam)
                    local at=" at "..x..","..z.." pitch "..pitch.." yaw "..yaw
                    assert(rows(g)==1,"placement dropped"..at)
                    assert(canopy(g,cam)==1,"canopy dropped"..at)
                    assert(chunks(g)>0,"chunk dropped"..at)
                    assert(Water.visible(g.water.runs,cam,centre,W,H,0,0),"pond dropped"..at)
                    assert(mirrored(g,cam),"mirror band missed"..at)
                    assert(Water.render(g,stub(),nil,nil,cam,centre,W,H,0,"",{0,0}),"reflection skipped"..at)
                end
            end
        end
    end
end
assert(seen>1000,"too few tiles in view")

-- The caches know the turn: the same view turned the other way filters again.
do
    local g=place(86,88)
    filter(g,view(14,-20))
    assert(rows(g)==0 and chunks(g)==0,"a tile behind the view kept")
    filter(g,view(14,20))
    assert(rows(g)==1 and chunks(g)>0,"a turned view reused an unturned filter")
end

-- Seen from the field's own camera, an unturned view filters as before.
do
    local cam=view(48.68,0)
    local g=place(100,99)
    filter(g,cam)
    assert(rows(g)==1 and chunks(g)>0 and Water.visible(g.water.runs,cam,centre,W,H,0,0),"the field's view lost a tile")
end

-- The solid pass culls back faces from the same turned eye as the others.
do
    local light=io.open("mods/papermon/light.glsl"):read("*a")
    local eyes=0
    for line in light:gmatch("[^\n]*camera%.w%+vec3%([^\n]*") do
        eyes=eyes+1
        assert(line:find("viewTurn.x*camera.y",1,true),"an eye that ignores the turn: "..line)
    end
    assert(eyes==3,"expected three eye directions, found "..eyes)
end

-- The real renderer: a view that fails after its camera is set, here in
-- the water pass, leaves nothing for project() to place a figure on.
do
    local function canvas(w,h)
        w,h=w or 256,h or 256
        return stub({getWidth=function() return w end,getHeight=function() return h end,
            getDimensions=function() return w,h end})
    end
    local failing=false
    local grid={compact=false,outdoor=true,originX=0,originZ=0,mask={},texture=canvas(),
        x0=0,z0=0,x1=59,z1=59,draws={},building={},
        key=function(x,z) return x..","..z end,
        actorSurface=function() return .25 end,surface=function() return 0 end}
    local buffer={view=canvas(),final=canvas(),ping=canvas(),pong=canvas(),depth=canvas(),volume=canvas()}
    local field={camera=Camera,mesh=Mesh,sunmap=dofile("mods/papermon/sunmap.lua"),
        scenery=stub({canReuse=function() return true end,acquire=function() return grid,{} end}),
        targets=stub({group=function() return buffer end,fit=function(_,w,h) return canvas(w,h) end}),
        fieldfx=stub({mosaicLevel=function() return 0 end}),
        focus=stub({project=function() return {} end}),
        grid=stub({canonical=function(pair) return pair end}),
        timeofday=stub({dusk=function() return 0 end}),
        water=stub({render=function() if failing then error("late failure",0) end end})}
    local G=stub({newCanvas=canvas,newShader=shader,
        getRendererInfo=function() return "OpenGL","4.6","test","test" end,
        getSupported=function() return {} end,getCanvasFormats=function() return {} end})
    local session={map="here"}
    local services={["src.core.game3.player"]={px=320,py=320},
        ["src.core.game3.runtime"]={getSession=function() return session end},
        ["src.core.game3.field_effects"]={bgFlashAlpha=function() return 0 end},
        ["src.core.FrameCap"]={current=60},["src.core.RefreshRate"]={},["src.core.FixedStep"]={}}
    local env=setmetatable({love={graphics=G,timer={getTime=function() return 100 end}},
        require=function(name) return services[name] or stub() end},{__index=_G})
    local renderer=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)(
        {read=function() return "" end},function(name) return field[name] or stub() end)
    local layout={width=60,height=60,pair="p"}
    local ctx={cam={x=0,y=0},width=1500,height=1000,vw=240,vh=160,level=1,
        game={data={maps={here={mapType=2,midLayout=layout}}}},
        battle={x=20.5,z=20.78,tall=10,pitch=math.rad(14),fov=math.rad(30),yaw=math.rad(20)}}
    failing=true
    local ok,err=pcall(renderer.render,ctx)
    assert(not ok and err=="late failure","the view did not fail late")
    assert(renderer.project(20,20)==nil,"projected onto a failed first view")
    failing=false
    assert(renderer.render(ctx),"no view")
    assert(ctx.battle.depth==buffer.depth,"wrong depth canvas on a finished view")
    local u,v,size=renderer.project(20,20)
    assert(u and v and size and size>0,"no figure on a finished view")
    -- The map may be unavailable before the next render sets up its camera.
    session.map="missing"
    assert(renderer.render(ctx)==nil and renderer.project(20,20)==nil,"projected onto the previous map")
    session.map="here"
    assert(renderer.render(ctx) and renderer.project(20,20),"no projection after the map returned")
    -- A later failure takes the finished view's place away too.
    failing=true
    assert(not pcall(renderer.render,ctx) and renderer.project(20,20)==nil,"projected onto a failed view")
end
print("battleview_render ok ("..seen.." tiles)")
