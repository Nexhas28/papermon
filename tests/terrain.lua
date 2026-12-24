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
