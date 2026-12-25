-- Run the real room cache, catalogue, escalator model and atlas painting
-- against two small layouts. Record both texture layers in place of LÖVE.
local function noop() end
local G={setCanvas=noop,setBlendMode=noop,clear=noop,draw=noop}
love={graphics=G,timer={getTime=os.clock}}
function G.newCanvas(w,h)
    return {getDimensions=function() return w,h end,setFilter=noop,release=noop}
end
function G.newSpriteBatch()
    local b={slots={},setTexture=noop,release=noop}
    function b:clear() self.slots={} end
    function b:add(quad,x,y) self.slots[y*1024+x]=quad end
    return b
end
local sheet={image={},overImage={}}
local Tiles={_pairs={network=sheet},ensureAlt=noop}
function Tiles.get(pair) return Tiles._pairs[pair] end
function Tiles.slotFor(_,mid) if mid~=Tiles.missing then return mid+1 end end
function Tiles.quad(_,slot) return slot end
function Tiles.overQuad(_,slot) return -slot end
local World={world={}}
function World.worldMidAt(x,z,def)
    local l=def.midLayout
    return l:midAt(x,z),l.pair,x<0 or z<0 or x>=l.width or z>=l.height
end
local behaviors={}
package.loaded["src.core.game3.tileset_native"]=Tiles
package.loaded["src.core.game3.map"]=World
package.loaded["src.core.game3.asset_stream"]={}
package.loaded["src.core.game3.scripting.interaction_scripts"]={behaviors={network=behaviors}}
local terrain={}
local module=assert(loadfile("tools/papermon_modules.lua"))({terrain=terrain,water={prepare=noop}})
local Scenery,Grid,Mesh,Clinic=module("scenery"),module("grid"),module("mesh"),module("clinic")
Grid.prepareContact,Grid.occlusion=noop,noop
function terrain.draw(m,g)
    m:floor(2,0,1,1,0,g:sample(0x281))
    Clinic.populate(m,g,0,0)
end
function Mesh:upload() return self end
function Mesh:release() self.released=true end

local function room(rows)
    local l={pair="network",width=3,height=3,_revision=0}
    function l:midAt(x,z) return rows[z+1] and rows[z+1][x+1] or 0 end
    function l:collAt(x) return x==2 and self.coll or 0 end
    function l:elevAt(x) return x==2 and self.elev or 0 end
    local def={mapType=8,midLayout=l}
    local function draw(force) return Scenery.acquire(def,1,1,14,9,force) end
    return draw,def,l
end
local function up() return {{0x2d0,0x2d1},{0x2d8,0x2d9},{0x2e0,0x2e1}} end
local function equal(a,b)
    if type(a)~="table" then return a==b end
    if #a~=#b then return false end
    for i,v in ipairs(a) do if not equal(v,b[i]) then return false end end
    return true
end
local fresh=assert(loadfile("mods/papermon/scenery.lua"))({},module)
local function ride(rows,steps)
    local draw,def,l=room(rows)
    local g,m=draw()
    assert(#m.vertices>4 and #m.indices>6)
    local function check()
        l._revision=l._revision+1
        assert(not Scenery.canReuse(def),"slept through an escalator edit")
        local version=g.paintVersion
        local nextGrid,nextMesh=draw()
        assert(nextGrid==g and nextMesh==m and not m.released,"rebuilt the room")
        assert(g.paintVersion==version+1 and g.revision==l._revision and Scenery.canReuse(def))
        -- A new definition forces the second cache to build this exact frame.
        local _,reference=fresh.acquire({mapType=8,midLayout=l},1,1,14,9)
        assert(equal(m.vertices,reference.vertices) and equal(m.indices,reference.indices),"changed escalator geometry")
        local b=g.batches[sheet]
        assert(b.under.slots[(g.x1+1-g.x0)*16]==Tiles.slotFor(sheet,0x281),"lost material sample")
        for z,row in ipairs(rows) do
            for x,mid in ipairs(row) do
                local c=g:at(x-1,z-1)
                local px,py=(x-1-g.x0)*16,(z-1-g.z0)*16
                local slot=Tiles.slotFor(sheet,mid)
                assert(c.mid==mid and c.object.mid==rows[1][1])
                assert(b.positions[slot][1]==px and b.positions[slot][2]==py)
                assert(b.under.slots[py*1024+px]==slot and b.over.slots[py*1024+px]==-slot)
            end
        end
        assert(draw()==g and g.paintVersion==version+1,"repainted an unchanged room")
    end
    for _,stage in ipairs({2,3,1,3,2,1}) do
        for _,step in ipairs(steps) do
            local x,z=step[1],step[2]
            rows[z][x]=step[stage+2]
            if stage~=1 then check() end
        end
        if stage==1 then check() end -- the host restores the whole flight at once
    end
    local version=g.paintVersion
    assert(draw(true)==g and g.paintVersion==version+1,"lost display reset")
end
ride(up(),{
    {1,1,0x2d0,0x30a,0x308},{2,1,0x2d1,0x30b,0x309},{1,2,0x2d8,0x312,0x310},{2,2,0x2d9,0x313,0x311}})
Scenery.compact,fresh.compact=true,true
ride({{0x2db,0x2dc},{0x2e3,0x2e4},{0x2eb,0x2ec}},{
    {1,2,0x2e3,0x316,0x314},{2,2,0x2e4,0x317,0x315},{1,3,0x2eb,0x31e,0x31c}})
Scenery.compact=false

-- A valid anchor edit must not mask any other change in the same tick.
local function rebuild(edit,rows)
    rows=rows or up()
    local draw,_,l=room(rows)
    local g,m=draw()
    rows[1][1],l._revision=0x30a,1
    edit(rows,l)
    local other,mesh=draw()
    assert(other~=g and mesh~=m and m.released and g:mid(0,0)==0x2d0,"accepted a partial edit")
    Tiles.missing,behaviors[0x30a],Tiles._pairs.network=nil,nil,sheet
end
rebuild(noop,{{0x2d0,0x2d1},{0x2d8,0x2d9},{0x2e0,0}})
rebuild(function(rows) rows[2][1]=0x309 end)
rebuild(function(rows) rows[3][2]=0 end)
rebuild(function(_,l) l.coll=7 end)
rebuild(function(_,l) l.elev=3 end)
rebuild(function() behaviors[0x30a]=0x83 end)
rebuild(function() Tiles.missing=0x30a end)
rebuild(function() Tiles._pairs.network={image={}} end)
print("Verified escalator atlas updates, room mesh reuse and fallback on layout edits")
