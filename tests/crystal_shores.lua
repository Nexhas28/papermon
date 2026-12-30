-- Water, piers and bridges on synthetic maps, without a host or a GPU.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
love=love or {graphics={}}
local Mesh,Shores,Grid=import("mesh"),import("crystal_shores"),import("crystal_grid")

-- Cells are {tl,tr,bl,br,coll}. Rows hold one letter to a cell.
local function grid(tileset,art,cells,extra)
    local g={tileset=tileset,w=#art[1],h=#art,def={connections={}},world={maps={}}}
    function g.inBounds(_,x,z) return x>=0 and z>=0 and x<g.w and z<g.h end
    function g:cell(x,z)
        if not self:inBounds(x,z) then return end
        local d=assert(cells[art[z+1]:sub(x+1,x+1)],"unknown cell")
        return {x=x,z=z,tiles={d[1],d[2],d[3],d[4]},coll=d[5],water=Grid.permission(d[5])=="water",
            walkable=d[5]==0 or d[5]==0x72 or d[5]==0x70}
    end
    function g.sampleLive() end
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
assert(count.bank==0 and count.skirt==12,"an open edge leaves a gap below the host's border")
-- Every outer edge rises from the water to the paths, in the water's pixels.
local rim={}
for _,v in ipairs(m.vertices) do
    if v[2]==0 then
        rim[v[1]..","..v[3]]=true
        assert(v[1]==0 or v[1]==2 or v[3]==0 or v[3]==1,"a step in open water")
    end
end
for _,k in ipairs({"0,0","0,1","2,0","2,1","1,0","1,1"}) do assert(rim[k],"open edge at "..k) end
for _,case in ipairs({{sea,0},{path,4}}) do
    local asked={}
    shore.world.maps.NORTH={tileset="TILESET_JOHTO",width=3,height=2}
    shore.def.connections.north={mapId="NORTH",offset=-1}
    shore.sampleLive=function(_,id,x,z) asked[id..x..","..z]=true; return unpack(case[1]) end
    count=build(shore)
    assert(count.bank==case[2] and count.skirt==8,"wrong seam at a connected map")
    assert(asked["NORTH2,3"] and asked["NORTH3,3"],"connection offset ignored")
end
shore.def.connections.north=nil
shore.world.maps.WEST={tileset="TILESET_KANTO",width=2,height=1}
shore.def.connections.west={map="WEST",offset=0}
shore.sampleLive=function(_,_,x) assert(x==3); return 44,44,44,44,0 end
assert(build(shore).bank==2)

-- Port piles stand in borrowed water, and a building hides what it covers.
local port=grid("TILESET_PORT",{"wo","do"},{w=sea,o={1,2,17,18,0x07},d={5,5,5,5,0x72}})
count,m=build(port)
assert(count.pile==8 and count.deck==4 and count.kerb==4)
for _,v in ipairs(m.vertices) do
    if v[7]>.99 and v[2]<0 then assert(v[4]<=.5 and v[5]<=.5,"a pile repeats beneath itself") end
end
local taken={}
for i=0,15 do taken[i]=true end
count,m=build(port,taken)
assert(count.water==0 and #m.indices==0)

-- Each wall faces in towards the pond. Carry the adjacent dry pixel
-- along the edge without rotating the texture on the east and west walls.
local pond=grid("TILESET_JOHTO",{"ppp","pwp","ppp"},{p=path,w=sea})
count,m,f=build(pond)
assert(count.bank==8 and count.skirt==0)
local walls=0
for _,v in ipairs(m.vertices) do
    if v[7]==0 then
        local x,z,nx,nz=v[1],v[3],v[6],v[8]
        assert((1.5-x)*nx+(1.5-z)*nz==.5,"bank faces away from the pond")
        local edge=v[2]==0 and 0 or 1/16
        assert(math.abs(v[4]*3-(x-nx*edge))<1e-6 and math.abs(v[5]*3-(z-nz*edge))<1e-6,"bank swatch turned")
        walls=walls+1
    end
end
assert(walls==32)
local lift=assert(Shores.lift(f))
assert(lift(24,32)==Shores.low and lift(8,32)==0 and lift(16,32)==Shores.low/2)
assert(lift(24,40)==Shores.low/2 and lift(16,40)==Shores.low/4,"height changed abruptly during a step")
local boat=grid("TILESET_PORT",{"whd"},{w=sea,h={43,44,57,58,0x21},d={5,5,5,5,0x72}})
lift=assert(Shores.lift(Shores.field(boat)))
assert(lift(8,16)==Shores.low and lift(24,16)==0 and lift(40,16)==0,"ship or deck sank into the sea")
assert(Shores.lift(Shores.field(mixed))(8,16)==Shores.low,"a surfable shore lifted the actor")

-- Bridge strips turn corners without doubling their tops. Both sides of
-- every pile have outward normals.
local island=grid("TILESET_JOHTO",{"www","w=w","wrw"},{w=sea,["="]={7,7,7,7,0x72},r={73,73,20,20,0x29}})
count,m=build(island)
assert(count.kerb==6,"north edge of deck needs a kerb, south already has a rail")
local area,east,west=0,0,0
for i=1,#m.vertices,4 do
    local a,b,d=m.vertices[i],m.vertices[i+1],m.vertices[i+3]
    if a[2]>0 and a[7]==1 then
        area=area+(b[1]-a[1])*(d[3]-a[3])*256
    elseif a[1]>1 and a[1]<2 and a[3]>=2 and a[3]<2.5 and a[2]<=0 then
        if a[6]==1 then east=east+1 elseif a[6]==-1 then west=west+1 end
    end
end
assert(area==16*1.5*2+13*1.5,"overlapping kerb tops")
assert(east==4 and west==4,"reversed pile faces")

-- A cached neighbour can meet flat or recessed fill. Only the matching
-- six half-cell edges should need to bridge the change of level.
local inlet=grid("TILESET_JOHTO",{"wp"},{w=sea,p=path})
local image={getDimensions=function() return 32,16 end}
inlet.edgeMeshes={wet=Mesh.new(image),dry=Mesh.new(image)}
count,m=build(inlet)
assert(count.bank==2 and #m.indices==6*6,"border leaked into the permanent mesh")
for mode,edge in pairs(inlet.edgeMeshes) do
    assert(#edge.indices==6*6,"missing "..mode.." border faces")
    for _,v in ipairs(edge.vertices) do
        local x=mode=="wet" and 1.5 or .5
        assert((v[1]-x)*v[6]+(v[3]-.5)*v[8]==(mode=="wet" and .5 or -.5),"backwards fill face")
        assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1,"border sampled outside the map")
    end
end
inlet.edgeMeshes=nil
inlet.waterBorder=true
count,m=build(inlet)
assert(count.skirt==0 and #m.indices==12*6,"water fill left a step across the sea")
for _,v in ipairs(m.vertices) do
    if v[7]==0 then assert(v[1]>=1,"water fill must join open water without a wall") end
end

-- The host leaves original blocks in blockEdits and mutates the live array.
-- A short northern connection also exposes its western neighbour at the edge.
local corner=grid("TILESET_JOHTO",{"pppp"},{p=path})
corner.def.connections.north={mapId="N",offset=1}
corner.world.maps.N={tileset="TILESET_JOHTO",width=1,height=1,connections={west={mapId="NW",offset=0}}}
corner.world.maps.NW={tileset="TILESET_KANTO",width=1,height=1}
local changed=false
function corner:sampleLive(id,x,z)
    if id=="NW" then
        assert(x>=0 and x<=1 and z==1)
        if not changed then return 51,51,51,20,0x29 end
    end
    return unpack(path)
end
function corner:sampleRaw() error("read an original block at a live seam") end
f=Shores.field(corner)
local kind,tile,ts,coll=Shores.beyond(f,1,-1)
assert(kind=="water" and tile==20 and ts=="TILESET_KANTO" and coll==0x29)
assert(Shores.beyond(f,0,-1)=="land" and Shores.beyond(f,5,-1)=="land")
assert(Shores.lift(f)(8,8)==Shores.low/2,"height discontinuity at the connection")
changed=true
assert(Shores.beyond(f,1,-1)=="land" and not Shores.lift(f),"neighbour edit left stale water")
print("ok crystal shores")
