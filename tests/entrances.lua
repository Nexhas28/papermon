-- Synthetic walkable tiles span the foot of a doorway and its steps.
-- Exercise both the map planner and the generated mesh without game data.
local art={}
function art.tile(ts,id) return ts and ts[id] end
function art.pixel(_,tile,x,z) return tile(x,z) end
local modules={art=art,annex={draw=function() end}}
local function import(name) return modules[name] or {} end
local function load(name) return assert(loadfile("mods/papermon/"..name..".lua"))({},import) end
modules.doorstep=load("doorstep")
modules.relief=load("relief")
modules.architecture=load("architecture")
local gridSource=assert(loadfile("mods/papermon/grid.lua"))
setfenv(gridSource,setmetatable({love={},require=function() return {} end},{__index=_G}))
local Grid=gridSource({},import)
local Portico,Buildings=load("portico"),load("buildings")

-- A disconnected roof band and a flattened lower layer must not
-- change the measured height or create a planter on a bare wall.
do
    local b={x=0,z=0,w=7,d=6,doorX=3,split=48}
    local g={}
    function g:at(x,z) return {pair="test",mid=x*10+z} end
    function g:pixel(_,mid,_,y)
        local x,row=math.floor(mid/10),mid%10*16+y
        local green=row<54 or (x==1 or x==5) and row>=69
        return green and 0x448833 or 0x838383
    end
    local roots,drop=modules.doorstep.plantings(g,b)
    assert(#roots==2 and roots[1]==1 and roots[2]==5 and drop==0)
    function g:pixel() return 0x448833 end
    assert(not modules.doorstep.plantings(g,b),"flat green wall")
end
-- The mansion stairs end halfway across the approach. At rest the
-- actor stands on grass, then crosses two distinct treads to the door.
do
    local entry={x=0,z=0,w=7,d=4,doorX=3,model=load("models").mansion}
    local street=setmetatable({cells={}},Grid)
    for z=3,4 do street.cells[street.key(3,z)]={} end
    Portico.plan(nil,street,entry)
    local function height(depth) return street:actorSurface(3,4+depth/16-.78)*16 end
    assert(street:surface(3,4)==0 and height(8.1)==0)
    assert(height(7.9)==2 and height(5.1)==2)
    assert(height(4.9)==4 and height(0)==4)
    assert(street:surface(2,3.5)==0 and street:surface(4,3.5)==0)
end

local function plan(start,side,missing)
    local b={x=1,z=1,w=11,d=7,doorX=6,code=0x2b3}
    local g=setmetatable({sources={test={}},cells={}},Grid)
    g.cells[g.key(6,7)]={}
    for i=5,7 do
        g.cells[g.key(i,8)]={mid=i,pair="test",beh=0}
        g.sources.test[i]=function(x,z)
            local u=math.min((i-5)*16+x,(7-i)*16+15-x)
            if z<start or u==side-1 then return 0x303030 end
            if u<side then return z<start+2 and 0xffffff or 0x777777 end
            return z%4<2 and 0xffffff or 0x656565
        end
    end
    if missing then g.sources.test[missing]=nil end
    Portico.plan(nil,g,b)
    return b,g
end

local b,g=plan(4,6)
local q=b.approach
assert(q.count==3 and q.side==6 and q.landing==9,"cross-tile stair bands")
for x=5,7 do assert(g:surface(x,8)==3/16,"actor support") end
assert(g:surface(6,7.65)==9/16 and g:surface(6,7.8)==6/16 and g:surface(6,8.25)==0,"moving feet")
do
    local solid,approach=g.key(4,7),g.key(6,8)
    g.cells[solid]={coll=7}
    g.propHeights={[solid]=.75,[approach]=.75}
    assert(g:actorSurface(4,7)==.75 and g:surface(4,7)==0,"actor intersects a solid worktop")
    assert(g:actorSurface(6,8)==3/16,"overhanging art lifts a walker off the step")
    g.cells[solid].serviceEdge=true
    for _,x in ipairs({4,4.25,4.5,4.75,5}) do
        assert(g:serviceX(x,7)==5 and g:actorSurface(g:serviceX(x,7),7)==g:surface(5,7))
    end
    assert(g:serviceX(5.25,7)==5.25 and g:serviceX(4,8)==4)
    assert(g:relative(2,1):actorSurface(2,6)==.75,"actor and scenery use different origins")
end
local _,two=plan(8,5)
assert(two:surface(6,7.75)==6/16 and two:surface(6,8)==3/16,"do not descend before the riser")
local m={treads={},walls=0}
function m:box(a,c)
    local x,y,z=(a[1]-b.x)*16,c[2]*16,(c[3]-b.z-b.d)*16
    if z>0 and x==70 then
        assert((c[1]-b.x)*16==106,"intruding into a plinth")
        self.treads[z]=y
    elseif z==16 and (x==64 or x==106) then
        assert(y==q.landing and a[2]==0 and (c[1]-a[1])*16==6,"upright sides")
        self.walls=self.walls+1
    end
end
function m.quad() end
function m.triangle() end
function m.solid() end
Buildings.draw(m,b)
assert(m.walls==2 and m.treads[8]==16*g:surface(6,7) and m.treads[12]==6 and m.treads[16]==16*g:surface(6,8))
for _,example in ipairs({plan(4,6,5),plan(4,0),(plan(12,6))}) do
    local fallback=example.approach
    assert(fallback and fallback.landing==6 and fallback.side==5,"missing art, plain stripes or a single band")
end
-- An unwarped staircase occupies two blocked stamps, part of the wall
-- behind it, and half of a walkable row. Leave the remaining floor intact.
modules.parts=load("parts")
modules.mesh=load("mesh")
for _,name in ipairs({"geodata","geocurves","geoforms","geometry"}) do modules[name]=load(name) end
local Stairs=load("stairs")
local function flight(right,broken)
    local grid=setmetatable({cells={},sources={test={}},z1=3},Grid)
    local function pixel(i,j)
        if right then i=31-i end
        local y=j-1-math.floor(i/4)*2
        if broken and i==12 and y==0 then return 7 end
        if j==38 then return 4 elseif j==39 then return 1 end
        if i%4==3 then return 4 end
        if y==0 then return 1 elseif y==1 then return 2 elseif y==3 then return 3 end
        return 5
    end
    local lanes={}
    for x=0,3 do
        for z=0,3 do
            local k=grid.key(x,z)
            grid.cells[k]={mid=z==0 and x%2 or k,coll=(z<2 or x<2 and z==2) and 7 or 0,pair="test"}
            grid.sources.test[k]=function(i,j) return pixel(x*16+i,(z-1)*16+j) end
        end
        lanes[#lanes+1]={x=x,offset=0}
        lanes[#lanes+1]={x=x+.5,offset=0}
    end
    lanes[1].offset=8
    function grid.contact() end
    local mesh={levels={},posts=0,high=0}
    function mesh:box(a,c,rgb)
        assert(a[3]>2 and c[3]<=3.5,"stairs must fit between the recessed wall and carpet")
        if a[3]>3.3 and c[2]-a[2]>.4 then self.posts=self.posts+1 end
        if rgb==3 then self.levels[math.floor(a[1]*4)]=c[2] end
    end
    function mesh:solid(a,second,c,d)
        for _,v in ipairs({a,second,c,d}) do
            assert(v[3]>3.3,"unexpected rear handrail")
            self.high=math.max(self.high,v[2])
        end
    end
    local paint={}
    Stairs.decorative(mesh,grid,{lanes=lanes,z=0},paint,{base={2,3}})
    if broken then
        assert(not next(paint) and not next(mesh.levels) and not lanes[1].source,"partial flight")
        return
    end
    assert(mesh.posts==5 and mesh.high>math.max(mesh.levels[0],mesh.levels[7])+.5,"raised front handrail")
    assert(lanes[1].source==2 and lanes[4].source==3.5 and paint[grid.key(1,2)],"backing")
    assert(lanes[1].body==2 and lanes[1].offset==8,"keep the projecting trim above the stairs")
    for x=0,1 do assert(grid:at(x,3).wallCut[1]==.5,"stair foot") end
    for i=1,7 do assert((mesh.levels[i]>mesh.levels[i-1])==right,"stair direction") end
end
flight(false,false)
flight(true,false)
flight(false,true)

-- A host that labels tilesets by decomp symbol must reach the same
-- rules as one that reports their header addresses.
do
    assert(Grid.canonical("general__rom_082d4e54")=="general__rom_082d4e54" and Grid.canonical("sevii_outdoor")=="sevii_outdoor")
    assert(Grid.canonical("general__rom_082d4e34")=="general__rom_082d4e54","LeafGreen Cerulean Cave")
    assert(Grid.canonical("rom_082d4bdc__rom_082d50bc")=="rom_082d4bfc__rom_082d50dc","LeafGreen cave and Hall of Fame")
    assert(Grid.canonical("rom_082d50d4")=="rom_082d50d4","outside the tileset table")
    local labelled=assert(loadfile("mods/papermon/grid.lua"))
    local symbols={[0x000]="General",[0x270]="PewterGym",[0x390]="SeafoamIslands",[0x3c0]="CeruleanCave"}
    setfenv(labelled,setmetatable({love={},require=function(name)
        return name=="src.import.gba.frlg_tileset_symbols" and symbols or {}
    end},{__index=_G}))
    local canonical=labelled({},import).canonical
    assert(canonical("general__cerulean_cave")=="general__rom_082d4e54","renamed cave tileset lost its rules")
    assert(canonical("general__seafoam_islands")=="general__rom_082d4e24","renamed ice tileset lost its rules")
    assert(canonical("pewter_gym")=="pewter_gym" and canonical("general__rom_082d4bfc")=="general__rom_082d4bfc")
    assert(canonical("general__unlisted")=="general__unlisted" and canonical(nil)==nil)
end
print("Verified entrance steps, moving feet, upright plinths, non-warp stair flights and tileset labels")
