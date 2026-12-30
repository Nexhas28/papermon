-- Run the Gen 2 pipeline over synthetic maps with stand-in renderers and a
-- graphics backend that keeps LÖVE's state stack.
local stubs,built={},{}
local fail={}
local function noop() end
local state={canvas=nil,shader=nil}
local stack,draws={},{}
local meshes,canvases,ellipses,clears={},{},0,nil
local focus,camera,ratio
ratio=1
local refuse,refuseFormat
local casts,passes,sent,sendCount={},{},{},0
local G={isActive=function() return true end}
for _,name in ipairs({"origin","setScissor","setColor","rectangle","translate","scale","setBlendMode",
    "setStencilTest","setColorMask","setMeshCullMode"}) do G[name]=noop end
function G.push() stack[#stack+1]={canvas=state.canvas,shader=state.shader,depth=state.depth} end
function G.pop() state=assert(table.remove(stack),"unbalanced pop") end
function G.getStackDepth() return #stack end
function G.setCanvas(c) state.canvas=type(c)=="table" and c[1] or c end
function G.setShader(s) state.shader=s end
function G.setDepthMode(mode) state.depth=mode end
function G.clear(...)
    -- Only the field itself, not the light's own maps.
    if state.canvas.w>1 and not state.canvas.options.format then clears={...} end
end
local driver={"OpenGL","4.5","Test","Test"}
-- Only tile GPUs drop a colour buffer, before a pass that fills it.
function G.discard(colour,depth) assert(colour~=depth and (depth or driver[1]=="OpenGL ES")) end
local formats={depth24=true,rgba16f=true,r16f=true,rg8=true}
function G.getRendererInfo() return unpack(driver) end
function G.getCanvasFormats() return formats end
function G.getSupported() return {glsl3=true} end
function G.ellipse() ellipses=ellipses+1 end
function G.newCanvas(w,h,options)
    if refuseFormat and options.format==refuseFormat then error("out of target memory",0) end
    local c={w=w,h=h,options=options,release=function(self) assert(not self.released);self.released=true end,
        setFilter=function(self,min) self.filter=min end}
    function c:getWidth() return self.w end
    function c:getHeight() return self.h end
    function c:getDimensions() return self.w,self.h end
    function c:getDPIScale() return options.dpiscale end
    function c:getPixelDimensions() return self.w*options.dpiscale,self.h*options.dpiscale end
    canvases[#canvases+1]=c
    return c
end
function G.newShader(source)
    local function has(text) return source:find(text,1,true) end
    local name=has("#define SUN_PASS\n") and "sun" or has("streetDepth") and "lit" or has("probeFeet") and "lens"
        or has("shaftSteps") and "air" or has("fieldCentres") and "lit" or has("Pigment") and "plain" or "filter"
    name=source:match("^#pragma language glsl3\n#define (%u+)\n// Cathode,") or name
    return {name=name,source=source,hasUniform=function(_,n) return has(n)~=nil end,send=function(_,key,value)
        sendCount=sendCount+1
        sent[name]=sent[name] or {}
        sent[name][key]=type(value)=="table" and {unpack(value)} or value
        if name=="lens" and key=="atmosphere" then sent.lens.atmosphereFilter=value.filter end
        -- The plain shader's focus is the lit one's centre: the camera target in the map drawn next.
        if key==(name=="plain" and "focus" or "centre") then focus={value[1],value[2]} elseif key=="camera" then camera=value end
    end,release=function(self) assert(not self.released);self.released=true end}
end
function G.newMesh(_,count)
    if refuse then refuse=refuse-1; if refuse==0 then refuse=nil;error("out of graphics memory",0) end end
    local m={count=count,released=false}
    function m:setVertices(rows) self.rows=rows end
    function m:setVertexMap(indices) self.indices=indices;self.range={1,#indices} end
    function m:getVertexCount() return self.count end
    function m:setTexture(image) self.texture=image end
    function m:setDrawRange(first,n)
        assert(first>=1 and n>0 and first+n-1<=#self.indices)
        self.range={first,n}
    end
    function m:release() assert(not self.released,"released twice");self.released=true end
    meshes[#meshes+1]=m
    return m
end
function G.draw(mesh)
    if not mesh.indices then
        assert(mesh.w and not mesh.released and mesh~=state.canvas and state.shader and not state.depth,"bad full-screen pass")
        passes[#passes+1]=state.shader.name
        return
    end
    assert(not mesh.released,"drew a released mesh")
    assert(mesh.texture and not mesh.texture.released and state.canvas and state.shader and state.depth=="less")
    local list=state.shader.name=="sun" and casts or draws
    list[#list+1]={shader=state.shader.name,mesh=mesh,image=mesh.texture,x=focus[1],z=focus[2],first=mesh.range[1],count=mesh.range[2]}
end

local printed={}
local hooks,pipeline,cathode={},nil,nil
local clock,level,tv=0,1,0
local env
env=setmetatable({love={graphics=G,timer={getTime=function() return clock end}},print=function(line) printed[#printed+1]=line end,
    require=function(name)
        if name=="src.render.Playfield" then return {ratio=function() return ratio end} end
        if name=="src.ui.gen2.OptionsMenu" then return {menu=true} end
        assert(name=="src.render.Pipelines",name)
        return {level=function(id) return id=="papermon:hd" and level or tv end}
    end,built=built,fail=fail},{__index=_G})
env.load=function(source,name) return setfenv(assert(loadstring(source,name)),env) end
-- Floor plus one strip per row, so each range can be told apart.
local renderer=[[
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
return {build=function(g,matches)
    if fail[NAME] then error(NAME.." refused "..g.id,0) end
    built[#built+1]={name=NAME,id=g.id,dark=g.dark,matches=matches,g=g}
    local base,front,ranges=Mesh.new(g.image),Mesh.new(g.image),{}
    Parts.at(base,nil,0,0):top(0,g.w*16,0,g.h*16,0,0,0,g.w*16,g.h*16,1)
    for z=1,g.h do
        Parts.at(front,nil,0,z-1):front(0,16,0,8,16,0,0,16,8,1)
        ranges[z]={footPx=z*16,endIndex=#front.indices}
    end
    return {base=base,front=front,ranges=ranges,camera=fail.camera}
end}]]
for _,name in ipairs({"land","rooms","caves"}) do
    stubs["crystal_"..name]="local NAME='"..name.."'\n"..renderer
end
stubs.crystal_rules="return {match=function(g) if fail.rules then error('rules refused',0) end return {{key=g.id}} end}"
local mod={generation=2,hooks={wrap=function(_,name,hook) hooks[name]=hook end},content={render_pipelines={
    register=function(_,id,def)
        if id=="papermon:hd" then pipeline=def elseif id=="papermon:cathode" then cathode=def end
    end}}}
function mod:read(name)
    local stub=stubs[name:gsub("%.lua$","")]
    if stub then return stub end
    local f=assert(io.open("mods/papermon/"..name))
    local source=f:read("*a")
    f:close()
    return source
end
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)

-- Host side.
local blockset,collision={},{}
for i=1,8 do
    blockset[i],collision[i]={},{0,0,0,0}
    for j=1,16 do blockset[i][j]=i==2 and ({30,31,30,31,46,47,46,47,46,47,46,47,62,63,62,63})[j] or i end
end
local sets=setmetatable({},{__index=function(t,k) t[k]={blocks=blockset,collision=collision};return t[k] end})
local images={}
local function image(w,h)
    local i={getDimensions=function() return w,h end,release=function() error("released a picture of the host") end}
    images[#images+1]=i
    return i
end
local maps={}
local function map(id,tileset,environment,w,h,extra)
    local def={id=id,tileset="TILESET_"..tileset,environment=environment,width=w,height=h,blocks={},borderBlock=1,palette="PALETTE_AUTO"}
    for i=1,w*h do def.blocks[i]=3 end
    for k,v in pairs(extra or {}) do def[k]=v end
    maps[id]=def
    return def
end
local borderImage=image(32,32)
local fillBlock=1
local world
world={maps=maps,tilesets=sets,daytime="DAY",neighbors={},player={px=48,py=64},flyHides=noop,isCrystal=function() return true end,
    borderCacheKey=function(self,id) if fillBlock then return id,maps[id],sets[maps[id].tileset],fillBlock end end,
    borderImageFor=function() return borderImage end}
local people={}
local function enter(id)
    local def=maps[id]
    world.map={id=id,def=def,tileset=sets[def.tileset],blocks=def.blocks}
    world.mapImage=image(def.width*32,def.height*32)
end
local ctx={state=world,cam={x=0,y=0},vw=160,vh=144,width=640,height=576,level=1}
local order
function world:drawPeople(scale,at)
    assert(scale==1/ratio)
    for _,z in ipairs(people) do
        at(math.floor(-ctx.cam.x)+56,math.floor(-ctx.cam.y)+z,function() order[#order+1]={foot=z,draws=#draws} end)
    end
end
local function frame()
    draws,order,ellipses,built,casts,passes,sendCount={}, {},0,built,{},{},0
    for i=#built,1,-1 do built[i]=nil end
    local canvas=pipeline.drawWorld(ctx)
    assert(#stack==0 and state.canvas==nil and state.shader==nil,"graphics state was not restored")
    return canvas
end
local function follow(px,py)
    world.player.px,world.player.py=px,py
    ctx.cam.x,ctx.cam.y=px-ctx.vw/2+16,py-ctx.vh/2+8
end

-- Every kind of place reaches its renderer and returns a canvas.
local Scene
do
    local import=assert(loadfile("tools/papermon_modules.lua"))({})
    Scene=import("crystal_scene")
    for _,row in ipairs({
        {"land","JOHTO","TOWN"},{"land","JOHTO_MODERN","ROUTE"},{"land","KANTO","TOWN"},{"land","BATTLE_TOWER_OUTSIDE","ROUTE"},
        {"land","PARK","ROUTE"},{"land","FOREST","CAVE"},{"land","PORT","ROUTE"},{"land","TOWER","ROUTE","TIN_TOWER_ROOF"},
        {"rooms","PORT","INDOOR","CERULEAN_GYM"},{"rooms","TOWER","DUNGEON"},{"rooms","GATE","GATE"},{"rooms","CAVE","INDOOR"},
        {"rooms","ICE_PATH","INDOOR","HALL_OF_FAME"},{"rooms","ICE_PATH","CAVE","HALL_OF_FAME"},{"rooms","MADE_UP","INDOOR"},
        {"caves","CAVE","CAVE"},{"caves","ICE_PATH","CAVE"},{"caves","DARK_CAVE","CAVE"},{"caves","RUINS_OF_ALPH","DUNGEON"},
        {"caves","KABUTO_WORD_ROOM","DUNGEON"},{"land","JOHTO","CAVE","DRAGONS_DEN_B1F"}}) do
        local got=Scene.profile({id=row[4] or "ANY",tileset="TILESET_"..row[2],environment=row[3]})
        assert(got==row[1],row[2].." "..row[3].." went to "..got)
    end
end
map("GYM","TRAIN_STATION","INDOOR",5,9)
map("MART","MART","INDOOR",6,4)
map("TOWN","JOHTO","TOWN",10,9)
map("CAVE","CAVE","CAVE",10,9)
map("WEIRD","MADE_UP","CAVE",4,4)
for id,name in pairs({GYM="rooms",MART="rooms",TOWN="land",CAVE="caves",WEIRD="rooms"}) do
    enter(id)
    local seen
    for l=1,2 do
        ctx.level=l
        local canvas=assert(frame(),id.." fell through to the flat view")
        assert(canvas~=seen and #draws>0 and (l==1)==(camera[4]>0))
        seen=canvas
        if l==1 then assert(#built==1 and built[1].name==name and built[1].matches[1].key==id) else assert(#built==0) end
    end
end
ctx.level=1

-- A small room stays put. A long one, a town and a cave follow the player.
people={}
local function centre(id,px,py)
    enter(id)
    follow(px,py)
    assert(frame())
    local base=draws[#draws]
    return base.x,base.z
end
local x,z=centre("MART",32,32)
assert(x==6 and z==4)
x,z=centre("MART",96,64)
assert(x==6 and z==4)
for _,id in ipairs({"GYM","TOWN","CAVE"}) do
    x,z=centre(id,64,64)
    local X,Z=centre(id,80,96)
    assert(X==x+1 and Z==z+2 and x==5 and z==4.5,id.." must follow the player")
end
fail.camera="follow"
map("MART2","MART","INDOOR",6,4)
x=centre("MART2",32,32)
assert(x==3,"a renderer can ask for the following camera")
fail.camera=nil

-- Rows are drawn before an actor once their foot is at or above the actor's.
enter("GYM")
people={16,63,64,288}
follow(64,64)
frame()
local rows={}
for i,entry in ipairs(order) do
    local count=0
    for j=1,entry.draws do
        if draws[j].mesh.indices and #draws[j].mesh.indices==18*6 then count=count+draws[j].count/6 end
    end
    rows[i]=count
end
assert(table.concat(rows,",")=="1,3,4,18",table.concat(rows,","))
assert(#order==4 and ellipses==1)

-- Billboards land on their projected foot at every pixel ratio.
do
    local translate,scale,drawPeople=G.translate,G.scale,world.drawPeople
    local moves,scales
    G.translate=function(a,b) moves[#moves+1]={a,b} end
    G.scale=function(a,b) scales[#scales+1]={a,b} end
    people={100}
    local seen
    for _,d in ipairs({1,2,1.5}) do
        ratio=d
        moves,scales={},{}
        assert(frame())
        assert(scales[1][1]==d and scales[1][2]==d and moves[2][1]==-(math.floor(-ctx.cam.x)+56))
        if seen then assert(seen[1]==moves[1][1] and seen[2]==moves[1][2]) end
        seen=moves[1]
        assert(scales[2][1]==scales[2][2] and scales[2][1]>3)
    end
    local sharp=0
    for _,c in ipairs(canvases) do
        if not c.released and c.w==ctx.width and c.options.dpiscale==1.5 then sharp=sharp+1 end
    end
    assert(sharp==3,"the field, its view and its depth keep the screen's pixel ratio")
    ratio=1
    G.translate,G.scale,world.drawPeople=translate,scale,drawPeople
end
people={}

-- Edits to the same map replace its meshes once and release the old ones.
enter("TOWN")
follow(144,120)
frame()
local function alive()
    local n=0
    for _,m in ipairs(meshes) do if not m.released then n=n+1 end end
    return n
end
local count,made=alive(),#meshes
maps.TOWN.blocks[5]=4
assert(frame() and #built==1 and alive()==count and #meshes==made+2)
assert(frame() and #built==0 and #meshes==made+2)
world.mapImage=image(320,288)
assert(frame() and #built==0 and draws[#draws].image==world.mapImage,"a new palette needs no geometry")
world.daytime="NITE"
assert(frame() and #built==1)
maps.TOWN.warps={}
assert(frame() and #built==1)
world.mapImage=image(320,256)
assert(not frame(),"the picture belongs to another map")
enter("TOWN")

-- Connected maps: skipped while pending or out of view, flat for a frame,
-- then built one by one with the right offset.
map("EAST","JOHTO","ROUTE",5,9)
map("SOUTH","JOHTO","ROUTE",10,5)
map("FAR","JOHTO","ROUTE",5,5)
local east={id="EAST",ox=320,oy=0}
world.neighbors={east,{id="SOUTH",ox=0,oy=288,image=image(320,160)},{id="FAR",ox=2000,oy=0,image=image(160,160)}}
follow(260,250)
frame()
local function named(id)
    for _,b in ipairs(built) do if b.id==id then return true end end
end
assert(not named("EAST") and not named("FAR") and not named("SOUTH"))
east.image=image(160,288)
frame()
assert(named("SOUTH") and #built==1)
frame()
assert(named("EAST") and #built==1)
frame()
assert(#built==0)
local here,there
for _,d in ipairs(draws) do
    if d.image==world.mapImage then here=d elseif d.image==east.image then there=d end
end
assert(here.x-there.x==20 and here.z==there.z,"a connected map must sit at its offset")
-- An actor south of the seam has every northern row behind it.
people={288+16}
frame()
local behind,ahead=0,0
for i,d in ipairs(draws) do
    local southern=d.image==world.neighbors[2].image and #d.mesh.indices>6
    local northern=d.image==world.mapImage and #d.mesh.indices>6
    if northern then assert(i<=order[1].draws,"a northern row covered the actor") end
    if southern and i<=order[1].draws then behind=behind+d.count elseif southern then ahead=ahead+d.count end
end
assert(behind==6 and ahead==9*6)
people={}
-- Crossing the seam reuses both maps.
made=#meshes
local town=world.mapImage
enter("SOUTH")
world.neighbors={{id="TOWN",ox=0,oy=-288,image=town}}
follow(260,10)
assert(frame() and #built==0 and #meshes==made)
-- A broken neighbour costs only itself.
maps.TOWN.blocks[6]=5
fail.land=true
refuse=1
assert(frame() and #draws>0)
fail.land=nil
assert(frame() and #built==0,"a failed neighbour waits before the next attempt")
world.neighbors={}

-- The border surrounds the map without covering it or a connected one.
do
    enter("TOWN")
    local ox,oz=320,0
    world.neighbors={{id="EAST",ox=ox,oy=oz,image=image(160,288)}}
    follow(260,250)
    frame();frame()
    local function covered()
        local cells,total={},0
        for _,d in ipairs(draws) do
            if d.image==borderImage then
                local i,j=here.x,here.z
                for _,b in ipairs(draws) do if b.image==world.mapImage then i,j=b.x,b.z break end end
                i,j=i-d.x,j-d.z
                for k=d.first,d.first+d.count-1,3 do
                    local a,b,c=d.mesh.rows[d.mesh.indices[k]],d.mesh.rows[d.mesh.indices[k+1]],d.mesh.rows[d.mesh.indices[k+2]]
                    if a[2]==0 and b[2]==0 and c[2]==0 and a[7]==1 then
                        local cx,cz=math.floor((a[1]+b[1]+c[1])/3)+i,math.floor((a[3]+b[3]+c[3])/3)+j
                        cells[cx..","..cz]=true
                        total=total+1
                        assert(cx<0 or cz<0 or cz>=18 or cx>=30,"border under a map at "..cx..","..cz)
                    end
                end
            end
        end
        return cells,total
    end
    local cells=covered()
    for _,key in ipairs({"10,18","19,18","20,18","22,19","12,20"}) do assert(cells[key],"missing border at "..key) end
    -- The map is 20 cells wide, which is no multiple of the border patch.
    world.neighbors={}
    follow(300,100)
    frame()
    local borderless=0
    for _,d in ipairs(draws) do if d.image==borderImage then borderless=borderless+d.count end end
    assert(borderless>0)
    fillBlock=2
    frame()
    local peak=0
    for _,d in ipairs(draws) do
        if d.image==borderImage then for _,v in ipairs(d.mesh.rows) do peak=math.max(peak,v[2]) end end
    end
    assert(peak==0,"water and floor borders stay flat")
    fillBlock=nil
    frame()
    for _,d in ipairs(draws) do assert(d.image~=borderImage,"a black void has no border") end
    fillBlock=1
end

-- Darkness has no trims or shadows until Flash, and Flash works both ways.
map("DARK","DARK_CAVE","CAVE",10,9,{palette="PALETTE_DARK"})
enter("DARK")
world.daytime="DARK"
follow(144,120)
frame()
assert(#built==1 and built[1].dark and ellipses==0 and clears[1]==0 and clears[2]==0 and clears[3]==0)
world.flashUsed,world.daytime=true,"NITE"
frame()
assert(#built==1 and not built[1].dark and ellipses==1 and clears[3]>0)
world.flashUsed,world.daytime=false,"DARK"
frame()
assert(#built==1 and built[1].dark and ellipses==0)
world.daytime="DAY"

-- Every lit place casts its raised geometry into the sun map, draws with the
-- field's own light and finishes through the air and lens. Floors never cast.
local function count(name)
    local n=0
    for _,pass in ipairs(passes) do if pass==name then n=n+1 end end
    return n
end
local function only(name)
    for _,d in ipairs(draws) do if d.shader~=name then return false end end
    return #draws>0
end
people={}
local shades={}
for _,row in ipairs({{"TOWN",0,0,"DAY"},{"TOWN",0,0,"MORN"},{"TOWN",0,0,"NITE"},{"MART",1,0,"DAY"},{"CAVE",1,1,"NITE"}}) do
    pipeline.invalidate()
    enter(row[1])
    world.daytime=row[4]
    follow(64,64)
    frame()
    assert(#casts>0 and only("lit") and count("air")==1 and count("lens")==1,row[1].." is not lit")
    assert(sent.lit.indoors==row[2] and sent.lit.cave==row[3] and sent.lens.outdoors==1-row[2])
    assert(sent.lens.atmosphereFilter==(row[2]==0 and "nearest" or "linear"),"indoor lens early-out requires linear atmosphere")
    assert(sent.lens.timeShade[1]==0 and sent.lens.timeShade[2]==0 and sent.lens.timeShade[3]==0,"lens night flare must not trigger in Crystal")
    assert((sent.lens.shaftDim>0)==(row[2]==0),"Crystal lens shaftDim must track outdoor look.glow")
    for _,d in ipairs(casts) do
        for i=d.first,d.first+d.count-1,3 do
            local peak=0
            for k=i,i+2 do peak=math.max(peak,d.mesh.rows[d.mesh.indices[k]][2]) end
            assert(peak>0 or d.image==borderImage,"a floor in the sun map")
        end
    end
    shades[row[4]..row[1]]=table.concat(sent.lit.timeShade,",")..sent.lit.dusk
end
assert(shades.DAYTOWN~=shades.MORNTOWN and shades.DAYTOWN~=shades.NITETOWN)
-- Lit windows burn at night only, outdoors only, in the palette's own colour.
do
    local dim={{120,110,190},{90,90,150},{60,60,100},{0,0,0}}
    local row={1,1,1,1,2,1,1,3}
    world.palettes={bg={dim,{{240,240,80},{130,110,140},{130,110,80},{0,0,0}},{{255,255,130}}},
        environments={TOWN={DAY=row,MORN=row,NITE=row},CAVE={NITE=row,DARK=row}}}
    local function power(id,daytime)
        pipeline.invalidate()
        sent.lit,sent.filter=nil,nil
        enter(id)
        world.daytime=daytime
        follow(64,64)
        frame()
        return sent.lit and sent.lit.windowPower,#passes
    end
    local on,busy=power("TOWN","NITE")
    assert(on==1 and only("lit"))
    local ink=sent.lit.windowInk
    assert(math.abs(ink[1]*255-240)<1e-6 and math.abs(ink[3]*255-80)<1e-6)
    assert(sent.lit.windowLight[1]>sent.lit.windowLight[2] and sent.lit.windowLight[2]>sent.lit.windowLight[3])
    assert(sent.filter.spill[1]>sent.filter.spill[3],"the halo must be warm")
    local off,quiet=power("TOWN","DAY")
    assert(off==0 and quiet==busy-8,"windows glow by day")
    assert(power("TOWN","MORN")==0 and power("MART","NITE")==0 and power("CAVE","NITE")==0)
    world.flashUsed=false
    assert(power("DARK","DARK")==nil and #passes==0,"windows glow in a dark cave")
    -- Phones without the lens still light the glass.
    driver={"OpenGL ES","3.2","Imagination","PowerVR Rogue GE8300"}
    assert(power("TOWN","NITE")==1)
    driver={"OpenGL","4.5","Test","Test"}
    -- A palette whose walls are as bright leaves nothing to tell them apart.
    dim[1]={235,240,90}
    assert(power("TOWN","NITE")==0)
    world.palettes,world.daytime=nil,"NITE"
    assert(power("TOWN","NITE")==0)
    world.daytime="DAY"
end
-- The Gen 3 field never asks for it.
do
    local field,light=io.open("mods/papermon/renderer.lua"):read("*a"),io.open("mods/papermon/light.glsl"):read("*a")
    assert(not field:find("LIT_WINDOWS",1,true) and not field:find("crystal_glow",1,true))
    local without=light:gsub("#ifdef LIT_WINDOWS\n.-\n#e[ln][sd][ei]f?\n","")
    assert(not without:find("window[ILP]"),"window light outside its own switch")
end
-- A base keeps its raised parts in the sun map as well, once and at the end.
do
    local source=stubs.crystal_land
    stubs.crystal_land=source:gsub("for z=1,g.h do",
        "Parts.at(base,nil,2,2):top(0,16,0,16,8,0,0,16,16,1)\n    for z=1,g.h do",1)
    pipeline.invalidate()
    enter("TOWN")
    frame()
    local raised
    for _,d in ipairs(casts) do if d.first==13 and d.count==6 then raised=d end end
    assert(raised,"a raised part of the base must cast")
    for _,d in ipairs(draws) do if d.mesh==raised.mesh then assert(d.first==1 and d.count==12) end end
    stubs.crystal_land=source
    pipeline.invalidate()
end
-- The sun map is kept while nothing moves and made again when it must be.
world.daytime="DAY"
enter("TOWN")
follow(144,120)
frame()
assert(#casts>0)
frame()
assert(#casts==0 and only("lit") and count("lens")==1,"a still view keeps its sun map")
-- Tall fronts stay in focus here. The field's own lens is left as it was.
do
    local crystal,field=io.open("mods/papermon/crystal_light.lua"):read("*a"),io.open("mods/papermon/renderer.lua"):read("*a")
    assert(crystal:find("#define UPRIGHT_FOCUS",1,true) and not field:find("UPRIGHT_FOCUS",1,true),"only Crystal keeps towers sharp")
end
follow(176,120)
frame()
assert(#casts>0,"walking needs new shadows")
maps.TOWN.blocks[7]=6
frame()
assert(#casts>0,"an edited map needs new shadows")
-- Clouds and shadow texels stay put across a connection.
do
    local nb={id="SOUTH",ox=0,oy=288,image=image(320,160)}
    world.neighbors={nb}
    follow(160,270)
    frame();frame()
    local before={sent.lit.worldOffset[1]+sent.lit.centre[1],sent.lit.worldOffset[2]+sent.lit.centre[2]}
    enter("SOUTH")
    world.neighbors={{id="TOWN",ox=0,oy=-288,image=image(320,288)}}
    follow(160,270-288)
    frame()
    assert(sent.lit.worldOffset[1]+sent.lit.centre[1]==before[1] and sent.lit.worldOffset[2]+sent.lit.centre[2]==before[2])
    world.neighbors={}
end
-- Other people stand on a contact shadow too, unless they are hidden.
enter("TOWN")
follow(64,64)
people={96}
world.npcs={{px=48,py=80},{px=48,py=80,hiddenByMovement=true},{px=0,py=0}}
frame()
assert(ellipses==2)
world.npcs=nil
people={}
-- Darkness gets no light, shafts, lens or shadow. Flash brings them back.
pipeline.invalidate()
enter("DARK")
world.flashUsed,world.daytime=false,"DARK"
frame()
assert(only("plain") and #casts==0 and #passes==0 and clears[1]+clears[2]+clears[3]==0,"light in a dark cave")
world.flashUsed,world.daytime=true,"NITE"
frame()
assert(only("lit") and #casts>0 and count("lens")==1 and sent.lit.cave==1)
world.flashUsed,world.daytime=false,"DARK"
frame()
assert(only("plain") and #casts==0 and #passes==0)
world.daytime="DAY"
-- Refused light targets cost the light, not the frame, and come back later.
for _,format in ipairs({"r16f","depth24"}) do
    pipeline.invalidate()
    enter("TOWN")
    printed={}
    env.print=function(line) printed[#printed+1]=line end
    refuseFormat=format
    assert(frame() and only("plain") and #casts==0)
    refuseFormat=nil
    assert(frame() and only("plain") and #printed==1 and printed[1]:find("Crystal lighting",1,true))
    for _=1,120 do frame() end
    assert(only("lit") and count("lens")==1,"light must return")
end
-- Without a readable depth buffer the lens still runs, without the air.
pipeline.invalidate()
formats={r16f=true}
frame()
assert(only("lit") and count("air")==0 and count("lens")==1 and sent.lens.hasDepth==false)
-- The smallest GPUs draw the lit field directly.
pipeline.invalidate()
driver={"OpenGL ES","2.0","Imagination","PowerVR Rogue GE8300"}
frame()
assert(only("lit") and #casts>0 and count("air")==0 and count("lens")==0)
driver={"OpenGL","4.5","Test","Test"}
formats={depth24=true,rgba16f=true,r16f=true,rg8=true}
pipeline.invalidate()
for _,c in ipairs(canvases) do assert(c.released,"a light target outlived the field") end

-- A renderer that fails leaves a textured floor and one message.
printed={}
env.print=function(line) printed[#printed+1]=line end
map("BROKEN","CAVE","CAVE",4,4)
fail.caves,fail.rules=true,true
enter("BROKEN")
assert(frame() and frame() and #draws>0 and #printed==1 and printed[1]:find("rules refused",1,true))
fail.caves,fail.rules=nil,nil
-- An unexpected bedroom size uses the general renderer.
map("PLAYERS_HOUSE_2F","PLAYERS_ROOM","INDOOR",5,5)
enter("PLAYERS_HOUSE_2F")
assert(frame() and built[1].name=="rooms")

-- An error half way through leaves the host's state alone and the next
-- frame is whole again.
enter("TOWN")
frame()
local whole=#draws
local drawPeople=world.drawPeople
function world:drawPeople(_,at)
    G.push("all")
    at(10,10,function() error("sprite went missing",0) end)
end
local depth=#stack
assert(not pipeline.drawWorld(ctx) and #stack==depth and state.canvas==nil)
world.drawPeople=drawPeople
assert(frame() and #draws==whole)

-- Overlays and fades stay with the host.
world.bgOverlay=noop
assert(not frame())
world.bgOverlay,world.fade=nil,"black"
assert(not frame())
world.fade=nil

-- Indoor/cave atmosphere (SSAO) caching, airtight invalidation and dirty-checked uniforms.
do
    pipeline.invalidate()
    world.daytime="DAY"
    enter("MART")
    follow(48,48)
    frame()
    local firstSends=sendCount
    assert(only("lit") and count("air")==1 and count("lens")==1 and sent.lens.atmosphereFilter=="linear")
    -- Walking inside a whole-room interior changes neither camera nor depth: air pass stays cached.
    follow(80,64)
    frame()
    assert(only("lit") and count("air")==0 and count("lens")==1 and sendCount<firstSends/4,
        "steady indoor frame should skip air pass and redundant uniform sends")
    -- Any geometry edit, camera level change, or resize must invalidate the cached air pass.
    maps.MART.blocks[2]=4
    frame()
    assert(count("air")==1,"block edit must invalidate indoor air cache")
    frame()
    assert(count("air")==0)
    ctx.level=2
    frame()
    assert(count("air")==1,"camera level change must invalidate indoor air cache")
    ctx.level=1
    frame()
    assert(count("air")==1)
    ctx.width=800
    frame()
    assert(count("air")==1,"resize must invalidate indoor air cache")
    ctx.width=640
    frame()
    assert(count("air")==1)
    -- An outdoor frame overwrites the shared volume target; returning indoors must recompute it.
    enter("TOWN")
    follow(64,64)
    frame()
    assert(count("air")==1 and sent.lens.atmosphereFilter=="nearest")
    enter("MART")
    follow(48,48)
    frame()
    assert(count("air")==1 and sent.lens.atmosphereFilter=="linear","returning indoors after outdoors must recompute air")
    frame()
    assert(count("air")==0)
    -- Caves cache air while still and invalidate immediately when the camera pans or border changes.
    enter("CAVE")
    follow(64,64)
    frame()
    assert(count("air")==1)
    frame()
    assert(count("air")==0,"still cave frame should reuse air pass")
    follow(80,64)
    frame()
    assert(count("air")==1,"moving camera in cave must invalidate air cache")
    frame()
    assert(count("air")==0)
    fillBlock=nil
    frame()
    assert(count("air")==1,"removing cave border must invalidate air cache")
    fillBlock=1
    -- Daytime and palette switches update dirty-checked uniforms immediately without invalidate().
    enter("TOWN")
    local dim={{120,110,190},{90,90,150},{60,60,100},{0,0,0}}
    local row={1,1,1,1,2,1,1,3}
    world.palettes={bg={dim,{{240,240,80},{130,110,140},{130,110,80},{0,0,0}},{{255,255,130}}},
        environments={TOWN={DAY=row,MORN=row,NITE=row}}}
    world.daytime="DAY"
    follow(64,64)
    frame()
    assert(sent.lit.dusk==0 and sent.lit.windowPower==0)
    world.daytime="MORN"
    frame()
    assert(sent.lit.dusk>0 and sent.lit.windowPower==0 and sent.lit.timeShade[1]<0)
    world.daytime="NITE"
    frame()
    assert(sent.lit.dusk==0 and sent.lit.windowPower==1 and sent.lit.timeShade[1]>0)
    world.daytime="DAY"
    frame()
    assert(sent.lit.windowPower==0 and sent.lit.timeShade[1]==0)
    world.palettes=nil
    -- Moving NPCs update contact shadows cleanly across frames with duplicate-position dedup.
    people={64,96}
    world.npcs={{px=48,py=80},{px=48,py=80},{px=48,py=48}}
    frame()
    assert(ellipses==3)
    world.npcs={{px=48,py=80}}
    frame()
    assert(ellipses==2)
    world.player.jumping,world.npcs[1].jumping=true,true
    frame()
    assert(ellipses==0,"host already draws the jump shadows")
    world.player.jumping=nil
    world.npcs,people=nil,{}
    pipeline.invalidate()
end

-- Maps out of use for a while are released. Invalidation releases the rest,
-- as often as it is called, and never a picture of the host.
for _=1,901 do frame() end
assert(alive()==3,"only the town and its border should remain")
for _=1,2 do
    pipeline.invalidate()
    assert(alive()==0)
    for _,c in ipairs(canvases) do assert(c.released) end
end
assert(frame() and #built==1)
pipeline.invalidate()

-- Exercise the real shore builder with one dry map and one connected sea.
-- The host selects a single fill block for both, and can edit either map.
do
    local oldSet,land,rules=sets.TILESET_JOHTO,stubs.crystal_land,stubs.crystal_rules
    stubs.crystal_land,stubs.crystal_rules=nil,nil
    local path,water={},{}
    for i=1,16 do path[i],water[i]=5,20 end
    sets.TILESET_JOHTO={blocks={{},path,water},collision={{},{0,0,0,0},{41,41,41,41}}}
    map("COAST","JOHTO","ROUTE",2,2,{blocks={1,1,1,1},connections={east={mapId="POOL",offset=0}}})
    map("POOL","JOHTO","ROUTE",2,2,{blocks={2,2,2,2},connections={west={mapId="COAST",offset=0}}})
    local nb={id="POOL",ox=64,oy=0,image=image(64,64)}
    world.neighbors={nb}
    enter("COAST")
    follow(48,24)
    local function drawn(picture)
        local mesh,n=nil,0
        for _,d in ipairs(draws) do
            if d.image==picture then mesh,n=d.mesh,n+d.count end
        end
        return mesh,n
    end
    assert(frame() and frame()) -- replace the neighbour's temporary floor
    local coast,dry=drawn(world.mapImage)
    local pool,skirt=drawn(nb.image)
    assert(coast and pool)
    fillBlock=2
    assert(frame())
    local sameCoast,bank=drawn(world.mapImage)
    local samePool,wet=drawn(nb.image)
    assert(coast==sameCoast and pool==samePool and bank>dry and wet<skirt,"changing the fill must switch only the exposed banks")

    local drawPeople,translate=world.drawPeople,G.translate
    local positions
    G.translate=function(_,y) positions[#positions+1]=y end
    world.drawPeople=function(_,_,at)
        for _,x in ipairs({56,64,72}) do at(math.floor(-ctx.cam.x)+x,math.floor(-ctx.cam.y)+32,noop) end
    end
    for l=1,2 do
        ctx.level,positions=l,{}
        assert(frame())
        assert(positions[1]<positions[3] and positions[3]<positions[5],"actors should descend smoothly into the connected sea")
    end
    world.blockEdits={POOL={[1]=2}}
    maps.POOL.blocks[1]=1
    positions={}
    assert(frame())
    assert(positions[1]==positions[3] and positions[3]==positions[5],"edited connection still has a drop")
    assert(coast.released and pool.released,"live edge edit left stale meshes")
    world.drawPeople,G.translate,world.blockEdits=drawPeople,translate,nil
    nb.image=image(32,32)
    assert(frame() and not drawn(nb.image),"stale neighbour picture was drawn over the border")
    world.neighbors={}

    -- At survey zoom the clip range must cover both ends of the visible
    -- ground, and every depth reader must agree with the writer.
    ctx.vw,ctx.vh=3600,2160
    follow(48,24)
    for l=1,2 do
        ctx.level=l
        assert(frame())
        local scale=sent.plain.depthScale
        assert(scale>0 and scale*(ctx.vh/32)*camera[2]/camera[1]<1,"survey view clips the ground")
        assert(sent.lit.depthScale==scale and sent.air.depthScale==scale and sent.lens.depthScale==scale)
    end
    ctx.vw,ctx.vh,ctx.level,fillBlock=160,144,1,1
    -- The camera can look past the last patch of sky below the tower,
    -- even when the same patch would cover the view at ground level.
    map("TIN_TOWER_ROOF","TOWER","ROUTE",10,8,{borderBlock=0})
    enter("TIN_TOWER_ROOF")
    fillBlock=0
    follow(144,56)
    assert(frame())
    local top=math.huge
    for _,d in ipairs(draws) do
        if d.image==borderImage then
            local y,z=-58/16,-d.z
            local k=1-(z*camera[2]+y*camera[1])*camera[4]
            top=math.min(top,ctx.height/2+(z*camera[1]-y*camera[2])*camera[3]/k)
        end
    end
    assert(top<=0,"missing sky over the north edge of the roof")
    pipeline.invalidate()
    fillBlock=1
    sets.TILESET_JOHTO,stubs.crystal_land,stubs.crystal_rules=oldSet,land,rules
end

-- F7 labels, the notice after a change and the Options group.
assert(table.concat(pipeline.levels,",")=="OFF,3D,HGSS" and not pipeline.ownsField)
local texts={}
G.getFont=function() return {getWidth=function(_,t) return #t end,getHeight=function() return 8 end} end
G.print=function(t) texts[#texts+1]=t end
for _,l in ipairs({1,2,0,1}) do
    level=l
    hooks["render.hud"](noop,nil,{width=640,height=576})
end
assert(table.concat(texts,";")=="PAPERMON: HGSS;PAPERMON: OFF;PAPERMON: 3D")
clock=2
hooks["render.hud"](noop,nil,{width=640,height=576})
assert(#texts==3)
assert(cathode.present and not cathode.drawWorld and cathode.defaultLevel==0)
local crt={id="pipeline:papermon:cathode",label=cathode.label,cycle=noop,text=function() return tv==1 and "ON" or "OFF" end}
local rowsOut=hooks["ui.options.rows"](function()
    return {{id="sound"},{id="pipeline:papermon:hd",label="PAPERMON"},crt,{id="cancel",cancel=true}}
end)
local pushed
rowsOut[2].activate({stack={top=function() return {options={}} end,push=function(_,s) pushed=s end}})
assert(#rowsOut==3 and rowsOut[2].id=="group.papermon" and rowsOut[3].cancel)
assert(pushed.rows[1].label=="DISPLAY MODE" and pushed.rows[2]==crt and pushed.view[2]==crt and pushed.view[3].cancel)

-- Exercise the real snapshot calls around drawPeople and the complete
-- present pass. The field uses survey zoom while the display stays at FIT.
do
    enter("TOWN")
    follow(64,64)
    ctx.vw,ctx.vh,ctx.scale=320,288,2
    world.fitScale=function() return 4 end
    ratio,tv=2,1
    formats.rgba16f=false
    assert(not cathode.available() and crt.text()=="N/A")
    formats.rgba16f=true
    assert(cathode.available() and crt.text()=="ON")
    local field=assert(frame())
    assert(count("BACKDROP")==1 and count("COVER")==1)
    local screen={scale=4,dpiY=ratio}
    local picture=cathode.present(field,screen)
    assert(picture~=field and picture:getDPIScale()==ratio and not state.canvas and not state.shader and #stack==0)
    assert(sent.VEIL and sent.VEIL.pictureSize[1]==320 and sent.VEIL.pictureSize[2]==288)
    assert(sent.SCREEN.pictureSize[1]==320 and sent.SCREEN.pictureSize[2]==288,"lost survey zoom at present")
    sent.VEIL=nil
    assert(cathode.present(field,screen)==picture and not sent.VEIL,"sprite layer leaked into a menu")
    assert(sent.SCREEN.pictureSize[1]==160 and sent.SCREEN.pictureSize[2]==144,"field zoom leaked into a menu")
    tv=0
    cathode.update(1/60,tv)
    assert(picture.released and not field.released and crt.text()=="OFF")
    tv,refuseFormat=1,"rgba16f"
    assert(cathode.present(field,screen)==field and crt.text()=="FAILED" and #stack==0 and not state.canvas)
    cathode.update(1/60,tv)
    assert(not cathode.available() and not field.released)
    refuseFormat=nil
    cathode.update(1/60,0)
    assert(cathode.available() and cathode.present(field,screen)~=field,"shader did not recover after cycling")
    pipeline.invalidate()
    cathode.invalidate()
    for _,c in ipairs(canvases) do assert(c.released,"Cathode target outlived the field") end
end
print("Crystal dispatch, cameras, ordering, connections, borders, lighting, darkness, recovery and cleanup passed")
