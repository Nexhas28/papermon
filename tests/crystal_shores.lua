-- Water, piers and bridges on synthetic maps, without a host or a GPU.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
love=love or {graphics={}}
local Mesh,Shores=import("mesh"),import("crystal_shores")

-- Cells are {tl,tr,bl,br,coll}. Rows hold one letter to a cell.
local function grid(tileset,art,cells,extra)
    local g={tileset=tileset,w=#art[1],h=#art,def={connections={}},world={maps={}}}
    function g.inBounds(_,x,z) return x>=0 and z>=0 and x<g.w and z<g.h end
    function g:cell(x,z)
        if not self:inBounds(x,z) then return end
        local d=assert(cells[art[z+1]:sub(x+1,x+1)],"unknown cell")
        return {x=x,z=z,tiles={d[1],d[2],d[3],d[4]},coll=d[5],water=d[5]>=0x20 and d[5]<0x40,
            walkable=d[5]==0 or d[5]==0x72 or d[5]==0x70}
    end
    function g.sample() end
    for k,v in pairs(extra or {}) do g[k]=v end
    return g
end
local function build(g,taken)
    local image={getDimensions=function() return g.w*16,g.h*16 end}
    local m=Mesh.new(image)
    local f=Shores.field(g)
    local count=Shores.build(m,f,taken)
    assert(#m.indices%3==0)
    for _,i in ipairs(m.indices) do assert(i>=1 and i<=#m.vertices and i%1==0,"bad index") end
    for _,v in ipairs(m.vertices) do
        for i=1,16 do assert(v[i]==v[i] and math.abs(v[i])<1e4,"vertex is not finite") end
        assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1,"UV outside the map")
    end
    return count,m,f
end
-- The texture coordinate of a live surface must equal its own position.
local function live(g,m,x,z)
    local seen=0
    for _,v in ipairs(m.vertices) do
        if v[7]>.99 and v[2]<0 and v[1]>=x and v[1]<=x+1 and v[3]>=z and v[3]<=z+1 then
            assert(math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6,"water moved off its live tile")
            seen=seen+1
        end
    end
    return seen
end

local sea={20,20,20,20,0x29}
local path={6,6,6,6,0}
local g=grid("TILESET_JOHTO",{"ppppp","w=www","w=www","wrwww","wwwww"},{
    p=path,w=sea,["="]={7,7,7,7,0x72},r={73,73,20,20,0x29}
})
local count,m,f=build(g)
assert(count.water==17*4+2 and count.rail==2 and count.deck==8,"deck and water confused")
assert(count.kerb==8,"kerbs belong on both open sides of a bridge")
assert(Shores.kind(f,2,2)=="deck" and Shores.kind(f,2,6)=="rail" and Shores.kind(f,0,2)=="water" and not Shores.kind(f,0,0))
assert(live(g,m,0,1)>=16 and live(g,m,4,4)>=16,"animated water lost its own UVs")
for _,v in ipairs(m.vertices) do
    -- Nothing but the kerb may cover the walkway of a bridge.
    if v[2]<0 and v[7]>.5 then assert(not (v[1]>1.01 and v[1]<1.99 and v[3]>1.01 and v[3]<2.99),"water over a bridge") end
end

-- The same byte is a brick wall on a house and a deck over water. Pink
-- paving has its own byte in the modern set and never counts as a deck.
local wall=grid("TILESET_JOHTO",{"b"},{b={7,7,7,7,0x07}})
assert(build(wall).deck==0)
local road=grid("TILESET_JOHTO_MODERN",{"bq"},{b={7,7,7,7,0x72},q={50,51,66,67,0x07}})
count=build(road)
assert(count.deck==0 and count.water==0,"tile bytes leaked between tilesets")

-- Collision alone does not decide. A stone in a water cell stays dry, and
-- a fountain with grass collision is still water.
local mixed=grid("TILESET_JOHTO",{"s"},{s={76,76,20,20,0x29}})
count,m=build(mixed)
assert(count.water==2 and count.bank==2,"a bank must meet its half cell of water")
assert(build(grid("TILESET_PARK",{"f"},{f={20,95,128,129,0x14}})).water==4)

-- Whirlpools pull the shared corner down. Currents stay level and live.
local whirl=grid("TILESET_JOHTO",{"wv"},{w={50,51,66,67,0x24},v={88,88,88,88,0x27}})
count,m=build(whirl)
assert(count.water==8)
local lowest=0
for _,v in ipairs(m.vertices) do
    if v[2]<lowest then lowest=v[2]; assert(v[1]==.5 and v[3]==.5 or v[2]==Shores.low/16) end
    if v[7]>.5 then assert(math.abs(v[4]*2-v[1])<1e-6 and math.abs(v[5]-v[3])<1e-6) end
end
assert(lowest<Shores.low/16-.2,"flat whirlpool")
local falls=grid("TILESET_JOHTO",{"w"},{w={20,20,20,20,0x33}})
count,m=build(falls)
local crest=-1
for _,v in ipairs(m.vertices) do crest=math.max(crest,v[2]) end
assert(count.water==4 and crest>Shores.low/16,"flat waterfall")

-- The end of an open map needs no bank, and nor does joined water. Land on
-- the next map does, with its texture taken from this side of the seam.
local shore=grid("TILESET_JOHTO",{"ww"},{w=sea})
count,m=build(shore)
assert(count.bank==0 and count.skirt==8,"an open edge leaves a gap below the host's border")
-- Every outer edge rises from the water to the paths, in the water's pixels.
local rim={}
for _,v in ipairs(m.vertices) do
    if v[2]==0 then
        rim[v[1]..","..v[3]]=true
        assert(v[1]==0 or v[1]==2 or v[3]==0,"a step in open water")
    end
end
for _,k in ipairs({"0,0","0,1","2,0","2,1","1,0"}) do assert(rim[k],"open edge at "..k) end
for _,case in ipairs({{"20,20,20,20,41",0},{"5,5,5,5,0",4}}) do
    local asked={}
    shore.world.maps.NORTH={tileset="TILESET_JOHTO",width=3,height=2}
    shore.def.connections.north={mapId="NORTH",offset=-1}
    shore.sample=function(_,id,x,z) asked[id..x..","..z]=true; return case[1] end
    count=build(shore)
    assert(count.bank==case[2] and count.skirt==4,"wrong seam at a connected map")
    assert(asked["NORTH2,3"] and asked["NORTH3,3"],"connection offset ignored")
end
shore.def.connections.north=nil
shore.world.maps.WEST={tileset="TILESET_KANTO",width=2,height=1}
shore.def.connections.west={map="WEST",offset=0}
shore.sample=function(_,_,x) assert(x==3); return "44,44,44,44,0" end
assert(build(shore).bank==2)

-- Port piles stand in borrowed water, and a building hides what it covers.
local port=grid("TILESET_PORT",{"wo","do"},{w=sea,o={1,2,17,18,0x07},d={5,5,5,5,0x72}})
count,m=build(port)
assert(count.pile==8 and count.deck==4 and count.kerb==2)
for _,v in ipairs(m.vertices) do
    if v[7]>.99 and v[2]<0 then assert(v[4]<=.5 and v[5]<=.5,"a pile repeats beneath itself") end
end
local taken={}
for i=0,15 do taken[i]=true end
count,m=build(port,taken)
assert(count.water==0 and #m.indices==0)
print("ok crystal shores")
