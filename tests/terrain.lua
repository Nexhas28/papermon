-- Only the dry half of this shore needs a fallback floor.
local cells={[0]={mid=1,pair="test",beh=0},[1]={mid=0x12b,pair="test",beh=0x15}}
local g={outdoor=true,x0=0,x1=1,z0=0,z1=0,sources={},building={}}
function g.key(x,z) return z*8192+x end
function g:at(x,z) return cells[self.key(x,z)] end

local floors,claims=0,0
local passes={}
local function record(name)
    return function() passes[#passes+1]=name end
end
local m={join=record("join"),align=record("align"),stitch=record("stitch")}
function m.floor(_,x,z,w,d,y)
    assert(x==0 and z==0 and w==1 and d==1 and y==0,"fallback floor outside the dry cell")
    assert(#passes==0,"floor drawn after polishing began")
    floors=floors+1
end
local water={polish=record("polish")}
function water.tile(_,_,x,z,c)
    if c.beh~=0x15 then return false end
    assert(x==1 and z==0,"water claimed the wrong cell")
    assert(#passes==0,"water drawn after polishing began")
    claims=claims+1
    return true
end

local function noop() end
local skip=setmetatable({},{__index=function() return noop end})
local modules={water=water,buildings={detect=function() return {} end,join=noop},
    terrace={plan=noop,shelve=noop,tile=noop,finish=record("finish")}}
local Terrain=assert(loadfile("mods/papermon/terrain.lua"))({},function(name) return modules[name] or skip end)
Terrain.draw(m,g)
assert(floors==1,"expected one dry floor, got "..floors)
assert(claims==1,"expected one water claim, got "..claims)
local order=table.concat(passes," ")
assert(order=="polish join align finish stitch","unexpected terrain pass order: "..order)
print("Verified dry and wet terrain cells and mesh finishing order")

-- Reuse an actual gym's curved roof and textured walls in a shifted
-- patch. Include a box with a hidden face and a changing neighbour.
local loaded={}
local function import(name)
    if not loaded[name] then loaded[name]=assert(loadfile("mods/papermon/"..name..".lua"))({},import) end
    return loaded[name]
end
local Mesh,Buildings=import("mesh"),import("buildings")
local def={}
local plan=modules.buildings
plan.extend,plan.doorHeight=noop,Buildings.doorHeight
function plan.detect(grid)
    return {{type=6,x=2,z=3,w=7,d=5,doorX=5,panes={{width=grid.width}}}}
end
function plan.draw(mesh,b)
    Buildings.draw(mesh,b)
    mesh:box({10,0,2},{11,1,3},0x123456,nil,{[3]=true})
end
function plan.join(mesh,_,grid)
    if grid.x0<0 then mesh:box({11,0,2},{12,1,3},0x456789) end
end
local function patch(x,width,previous,rows)
    local blank={void=true,distant=true,mid=0}
    local grid={def=def,outdoor=true,x0=x,x1=12,z0=x,z1=10,building={},sources={},key=g.key,
        width=width,contact=noop,at=function() return blank end}
    local mesh=Mesh.new({getDimensions=function() return 1097+x,823+x end},x,x)
    mesh.recycled=rows
    Terrain.draw(mesh,grid,previous)
    return grid,mesh
end
local first,original=patch(-3,4)
local nextGrid,reused=patch(1,4,first,original:recycle())
local rebuilt,full=patch(1,4)
assert(nextGrid.reusedBuildings==1 and not rebuilt.reusedBuildings)
assert(nextGrid.structures[1].rear==rebuilt.structures[1].rear)
assert(nextGrid.structures[1].envelope.front==rebuilt.structures[1].envelope.front)
assert(#reused.vertices==#full.vertices and #reused.indices==#full.indices)
for i,row in ipairs(full.vertices) do
    for j=1,16 do assert(reused.vertices[i][j]==row[j],"changed vertex "..i..", component "..j) end
end
for i,index in ipairs(full.indices) do assert(reused.indices[i]==index,"changed index "..i) end
assert(not patch(1,5,nextGrid).reusedBuildings,"reused a building whose cladding changed")
print("Verified exact streamed building geometry and invalidation")

-- Graded Terrace.level callback reuses one closure without losing per-cell coordinates.
do
    local visited={}
    local gradedModules={
        water={tile=function() return false end,polish=noop},
        buildings={detect=function() return {} end,join=noop},
        terrace={plan=noop,shelve=noop,tile=function() return false end,finish=noop,
            level=function(_,_,c,z,fn)
                assert(c and c.z==z)
                fn()
            end},
    }
    local GradedTerrain=assert(loadfile("mods/papermon/terrain.lua"))({},function(name) return gradedModules[name] or skip end)
    local gridCells={}
    for z=0,2 do for x=0,2 do gridCells[z*8192+x]={mid=8,pair="plain",beh=0,z=z} end end
    local gg={outdoor=true,x0=0,x1=2,z0=0,z1=2,sources={},building={},grade=function() return 0 end,
        key=g.key,at=function(_,x,z) return gridCells[z*8192+x] end}
    local gm={join=noop,align=noop,stitch=noop,floor=function(_,x,z) visited[z*3+x+1]=true end}
    GradedTerrain.draw(gm,gg)
    for i=1,9 do assert(visited[i],"graded terrain missed cell "..i) end
end
