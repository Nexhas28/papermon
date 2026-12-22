-- From the repository root run luajit tests/folds.lua. No game data required.
local tiles={}
local art={}
function art.tile(_,id) return tiles[id] end
function art.pixel(_,tile,x,z) return tile.pixel(x,z) end
local function module(name)
    assert(name=="art")
    return art
end
local R=assert(loadfile("mods/papermon/relief.lua"))({},module)
local g={sources={test={}},primary="test",panel={},x0=0,x1=1,z0=0,z1=0}
function g.key(x,z) return z*8192+x end
function g.at(_,x,z)
    if z==0 and tiles[x] then return {mid=x,pair="test",coll=7,extent={n=256}} end
end

local function detect(fn)
    tiles[0]={pixel=fn}
    return R.fold(g,1,0,14,1,12)
end
assert(detect(function(x,y)
    if x>=6 and x<=9 then return 7 end
    if y==4 then return 2 end
    return y<9 and 1 or 3
end)==9,"a glint or strap stole the fold")
assert(not detect(function(_,y) return y==5 and 1 or 2 end),"single-row highlight")
assert(not detect(function(_,y) return y<6 and 1 or y<10 and 2 or 3 end),"ambiguous bands")
assert(not detect(function(x,y) return x<8 and y>=7 and 2 or 1 end),"half-width stripe")
assert(not detect(function(_,y) return y<7 and 1 or -1 end),"missing pixels")

local function stamp(fold)
    return {pixel=function(x,y)
        if x==0 or x==15 then return 1 end
        return y<fold and 2 or 3
    end}
end
tiles[0],tiles[1]=stamp(8),stamp(8)
local q=R.components(g,{},1)
assert(q[0]==q[1] and q[0].fold==8,"continuous edge")
tiles[1]=stamp(10)
q=R.components(g,{},1)
assert(q[0]==q[1] and not q[0].fold,"conflicting tile cuts")
tiles[1]=stamp(8)
g.panel[1]=5
assert(not R.components(g,{},1)[0].fold,"borrowed wall art")
print("Verified fold voting, ambiguous input, missing art, connected edges and wall replacements")

-- A turn reaches the last playable row. The parallel wall above it
-- shares a dark outline, but its face must stay visible.
do
    local edge={sources=g.sources,primary=g.primary,panel={},key=g.key,x0=0,x1=4,z0=0,z1=2}
    local cells={}
    function edge:at(x,z) return cells[g.key(x,z)] end
    local function put(x,z,mid,coll)
        local c={mid=mid,pair="test",coll=coll or 7,extent={n=256}}
        cells[g.key(x,z)]=c
        return c
    end
    tiles[2]={pixel=function() return 2 end}
    tiles[3]={pixel=function(_,y) return y==15 and 1 or 3 end}
    tiles[4]={pixel=function(_,y) return y==0 and 1 or 2 end}
    put(2,0,2)
    local stem=put(2,1,2)
    put(0,1,3)
    put(0,2,4)
    put(1,2,4)
    local tip=put(2,2,2)
    local floor=put(3,2,2,0)
    put(4,2,2)
    local turn=g.key(2,2)
    local function plan(...) return R.components(edge,{},2,...) end
    local parts=plan()
    assert(parts[turn]==parts[2] and parts[turn].height==.62,"end cap changed the height of the run")
    assert(parts[g.key(0,2)]==parts[turn] and parts[g.key(0,1)]~=parts[turn],"joined across a dark outline")
    assert(not parts[g.key(4,2)],"started an independent solid on the last row")
    stem.coll=0x90
    assert(plan()[turn].height==.72,"lost the counter height")
    assert(not plan(function(c) return c==tip end)[turn],"raised an excluded motif")
    tip.extent.n=128
    assert(not plan()[turn],"raised a partial border")
    tip.extent.n=256
    tip.threshold=true
    assert(not plan()[turn],"raised a threshold")
    tip.threshold=nil
    floor.coll=7
    assert(not plan()[turn],"raised a solid border")
end

-- A ladder hides the centre of a stone. Its exposed sides still
-- distinguish a plain floor, a rear strip and a solid wall.
local modules={art=art,instances={place=function() end}}
local function caveModule(name) return modules[name] or {} end
for _,name in ipairs({"rubble","ladders","caveforms"}) do
    modules[name]=assert(loadfile("mods/papermon/"..name..".lua"))({},caveModule)
end
local function paint(id,pixel) tiles[id]={pixel=pixel,coarse=false} end
local function plain() return 1 end
local function edge(_,y) return y<8 and 2 or 1 end
local function stone(floor)
    return function(x,y)
        if x>=3 and x<=12 then return 3 end
        return floor(x,y)
    end
end
paint(10,plain)
paint(11,edge)
paint(0x281,plain)
paint(0x283,stone(plain))
paint(0x299,function() return 4 end)
paint(0x2b6,stone(edge))
local forms=modules.caveforms
local trim=forms.trimmedStone("test",{})
assert(trim==0x2b6,"trimmed stone was not recognized")
local upper
local field={sources={test={}},geology={floor=10,floors={[10]=8,[11]=8},soils={}}}
function field.at(_,x,z) if x==0 and z==0 then return upper end end
function field.sampleOr(_,id) return id,0 end
function field.contact() end
local function ladder(background)
    paint(12,function(x,y)
        if x>=2 and x<=13 then return 1 end
        if y>=7 and y<12 then return 6 end
        return background(x,y)
    end)
    upper={mid=12,pair="test",coll=7,cliff=true}
    modules.ladders.plan(field,0,1,{mid=0x296,beh=0x61,coll=0x72,pair="test"},trim)
end
local function checkFloor(c,expected)
    assert(c.stone and not c.entry and not c.cliff and c.rockSkin==0x283,"lost ladder stone")
    local mesh={floor=function(...) assert(select(7,...)==expected,"lost floor under stone") end}
    modules.rubble.cave(mesh,field,0,0,c,forms.rim)
end
ladder(plain)
checkFloor(upper,10)
ladder(edge)
checkFloor(upper,11)
local adjacent={mid=trim,pair="general__rom_082d4e54",coll=7}
field.sources[adjacent.pair]={}
assert(forms.plan(field,1,0,adjacent))
checkFloor(adjacent,11)
-- The rear of a raised strip is replaced with clean cap art on
-- both sides of the stone. Its lower slice must use the floor swatch.
paint(13,function() return 7 end)
paint(11,function(_,y) return y<4 and 2 or y<8 and 7 or 1 end)
field.geology.top=13
field.sample=field.sampleOr
upper.plate=.375
local slices={}
modules.rubble.cave({floor=function(...) slices[#slices+1]={...} end},field,0,0,upper,forms.rim)
assert(#slices==2 and slices[1][5]==.25 and slices[1][7]==13,"missing cap under ladder")
assert(slices[2][3]==.25 and slices[2][5]==.75 and slices[2][7]==11 and slices[2][8]==.25,"wrong stone floor UV")
ladder(function() return 4 end)
assert(upper.crag and not upper.stone,"ladder detached from wall")
assert(upper.joinStamp==0x299,"painted ladder left on the wall behind the rails")
ladder(function() return 5 end)
assert(upper.entry and not upper.stone,"unrelated ladder top gained a stone")
paint(0x2b6,function() return 5 end)
assert(not forms.trimmedStone("other",{}),"unrelated bank supplied a stone")
print("Verified ladder and stone floor recovery")

-- A side slope meets the floor at its north end and a raised path
-- at its south end. Measure only faces on the exposed boundary.
modules.mesh=dofile("mods/papermon/mesh.lua")
modules.contour=dofile("mods/papermon/contour.lua")
local banks=assert(loadfile("mods/papermon/banks.lua"))({},caveModule)
local texture={getDimensions=function() return 128,128 end}
local function sideArea(direction,rise)
    local edges=direction==1 and {"east",0,"east",1} or {"west",1,"west",0}
    local cell={bankEdges=edges,bankEnd=rise,bankBase=0}
    local grid={cave=true,bankHeight=.75,sampleOr=function() return 0,0 end,contact=function() end}
    function grid.at(_,x,z)
        if z==0 and x==direction then return {} end
        if z==0 and x==0 then return cell end
    end
    local mesh=modules.mesh.new(texture)
    assert(banks.draw(mesh,grid,0,0,cell))
    local area,side=0,(direction+1)/2
    for i=1,#mesh.indices,3 do
        local a,b,c=mesh.vertices[mesh.indices[i]],mesh.vertices[mesh.indices[i+1]],mesh.vertices[mesh.indices[i+2]]
        if a[1]==side and b[1]==side and c[1]==side then
            area=area+math.abs((b[2]-a[2])*(c[3]-a[3])-(b[3]-a[3])*(c[2]-a[2]))/2
        end
    end
    return area
end
for _,direction in ipairs({-1,1}) do
    assert(sideArea(direction,.375)==.375/2,"open or duplicated side below raised landing")
    assert(sideArea(direction,0)==0,"level toe gained a wall")
end
print("Verified both sides of lifted cave slopes")
