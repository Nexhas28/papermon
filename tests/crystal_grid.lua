-- Decode synthetic Crystal maps without LÖVE or game data.
local load=assert(loadfile("tools/papermon_modules.lua"))
local import=load({})
local Grid=import("crystal_grid")

-- The host's own permission table: 0 is land, 1 water, 15 wall.
local rows={
    "000000070000000f","00w00w0000w00w00","111011171110111f","1111111111111111",
    "0000000000000000","0000000000000000","00w0000000w00000","0000000000000000",
    "wwwww000wwwww000","wwwwwwwwwwwwwwww","0000000000000000","0000000000000000",
    "1111111111111111","0000000000000000","0000000000000000","000000000000000f"}
local collision={{255,255,255,255}}
local blocks={{}}
for i=1,16 do blocks[1][i]=200+i end
for id=1,64 do
    collision[id+1],blocks[id+1]={},{}
    for i=0,3 do collision[id+1][i+1]=(id-1)*4+i end
    for i=1,16 do blocks[id+1][i]=(id*16+i)%256 end
end
local ids={}
for i=1,64 do ids[i]=i end
local ts={blocks=blocks,collision=collision}
local world={tilesets={T=ts},maps={
    ALL={id="ALL",width=8,height=8,tileset="T",tilesetId=7,environment="CAVE",palette="PALETTE_DARK",blocks=ids,borderBlock=3},
    EDGE={id="EDGE",width=2,height=1,tileset="T",blocks={0,99},borderBlock=2,warps={{x=1,y=1,destMap="ALL"}}}}}
local g=assert(Grid.new(world,"ALL"))
assert(g.w==16 and g.h==16 and g.tilesetId==7 and g.environment=="CAVE" and g.map==nil)
local seen=0
for z=0,15 do
    for x=0,15 do
        local c=g:cell(x,z)
        local mark=rows[math.floor(c.coll/16)+1]:sub(c.coll%16+1,c.coll%16+1)
        assert(c.walkable==(mark=="0"),"permission of collision "..c.coll)
        assert(c.water==(mark=="1"),"water of collision "..c.coll)
        assert(c==g:cell(x,z) and c.x==x and c.z==z)
        seen=seen+1
    end
end
assert(seen==256)
local function kinds(coll)
    -- Find the cell that carries this byte.
    local block=math.floor(coll/4)
    local c=g:cell(block%8*2+coll%2,math.floor(block/8)*2+math.floor(coll%4/2))
    assert(c.coll==coll)
    return c
end
assert(kinds(0x18).grass and kinds(0x14).grass and not kinds(0x12).grass)
assert(kinds(0x23).ice and kinds(0x23).walkable and not kinds(0x29).ice)
assert(kinds(0xa3).ledge and kinds(0x90).counter and not kinds(0x91).counter)
assert(kinds(0x71).door and kinds(0x79).door and not kinds(0x7a).door and not kinds(0x70).door)
assert(kinds(0x7a).stair and kinds(0x7b).caveExit and not kinds(0x7b).stair and not kinds(0x60).door)
-- What each byte says beyond walking. No other byte carries a tag.
local tags={cutTree={0x12,0x1a},headbuttTree={0x15,0x1d},whirlpool={0x24,0x2c},buoy={0x27},waterfall={0x33,0x3b},
    pit={0x60,0x68},ladder={0x72},warpPanel={0x7c},bookshelf={0x91},pc={0x93},radio={0x94},townMap={0x95},
    martShelf={0x96},tv={0x97},window={0x9d},incense={0x9f},curb={0xb0,0xb1,0xb2}}
local tagged={}
for name,bytes in pairs(tags) do
    for _,coll in ipairs(bytes) do
        assert(not tagged[coll])
        tagged[coll]=name
    end
end
local carpets={[0x70]="south",[0x76]="west",[0x78]="north",[0x7e]="east"}
for coll=0,255 do
    local c=kinds(coll)
    for name in pairs(tags) do assert((c[name] or false)==(tagged[coll]==name),name.." on "..coll) end
    assert(c.warpDir==carpets[coll],"carpet "..coll)
    assert((c.furniture or false)==(coll>=0x91 and coll<=0x9f and coll~=0x98),"furniture "..coll)
end
assert(kinds(0x27).furniture==nil and not kinds(0x27).water and kinds(0x24).water and kinds(0x60).walkable)
assert(not kinds(0x9d).walkable and not kinds(0x98).furniture and kinds(0x98).counter)
-- Four quadrants of block 1, whose tiles are 17..32.
for i,want in ipairs({{17,18,21,22,0},{19,20,23,24,1},{25,26,29,30,2},{27,28,31,32,3}}) do
    local x,z=(i-1)%2,math.floor((i-1)/2)
    assert(g:cell(x,z).signature==table.concat(want,","))
    assert(g:sample("ALL",x,z)==table.concat(want,","))
    local a,b,c,d,coll=g:sampleRaw("ALL",x,z)
    assert(a==want[1] and b==want[2] and c==want[3] and d==want[4] and coll==want[5])
end
assert(not g:sampleRaw("ALL",16,0) and not g:sampleRaw("NOWHERE",0,0))
-- Bank 1 tile bytes keep their value.
assert(g:cell(0,2).tiles[1]>=128)
assert(not g:cell(-1,0) and not g:cell(0,16) and not g:warp(16,0) and not g:sample("ALL",16,0) and not g:sample("NOWHERE",0,0))

-- Block 0 shows the border block and blocks movement. A block the tileset
-- does not have stays solid.
local e=assert(Grid.new(world,"EDGE"))
assert(e:cell(0,0).signature=="33,34,37,38,255" and not e:cell(0,0).walkable)
assert(e:cell(2,0).signature=="0,0,0,0,255")
assert(e:sample("EDGE",2,0)==nil)
assert(e:warp(1,1).index==1 and e:cell(1,1).warp.def.destMap=="ALL" and not e:warp(0,0))
assert(not Grid.new(world,"NOWHERE"))
world.maps.LOST={width=1,height=1,tileset="GONE",blocks={1}}
assert(not Grid.new(world,"LOST"))

-- The live map wins over its header, while samples keep the original block.
world.map={id="ALL",def=world.maps.ALL,tileset=ts,blocks=ids}
world.blockEdits={ALL={[1]=1}}
ids[1]=5
local live=Grid.new(world,"ALL")
assert(live.map==world.map and live:cell(0,0).tiles[1]==81 and g:cell(0,0).tiles[1]==17)
assert(live:sample("ALL",0,0)=="17,18,21,22,0")
-- Terrain follows the actual shared edge. A second edit to the same block
-- changes the picture again while the host's undo entry remains the same.
assert(e:sampleLive("ALL",0,0)==81)
assert(e:neighboursCurrent(world))
ids[2]=6
assert(e:neighboursCurrent(world),"unrelated edit rebuilt the neighbour")
ids[2],ids[1]=2,6
assert(not e:neighboursCurrent(world) and e:sampleLive("ALL",0,0)==97)
assert(e:neighboursCurrent(world))
world.map.blocks={0}
local first,_,_,_,coll=e:sampleLive("ALL",0,0)
assert(first==49 and coll==255,"block zero needs border art and wall collision")
world.map.blocks=ids
assert(not e:neighboursCurrent(world))
ids[1]=1

-- Darkness follows the header and Flash.
assert(g.dark and g.daytime=="DAY" and not g.flashUsed and not e.dark)
world.flashUsed,world.daytime=true,"NITE"
local lit=Grid.new(world,"ALL")
assert(not lit.dark and lit.flashUsed and lit.daytime=="NITE")

-- The fallback covers the whole floor and never raises an exit.
local image={getDimensions=function() return 64,32 end}
local scene=Grid.fallback(Grid.new(world,"EDGE",image))
local area=0
local V,I=scene.base.vertices,scene.base.indices
for i=1,#I,3 do
    local a,b,c=V[I[i]],V[I[i+1]],V[I[i+2]]
    area=area+math.abs((b[1]-a[1])*(c[3]-a[3])-(c[1]-a[1])*(b[3]-a[3]))/2
end
assert(area==8,"incomplete floor")
V,I=scene.front.vertices,scene.front.indices
local previous,open=0,{}
for _,range in ipairs(scene.ranges) do
    assert(range.endIndex>previous and range.footPx%16==0)
    previous=range.endIndex
end
assert(previous==#I and #I>0)
for i=1,#I,3 do
    local a,b,c=V[I[i]],V[I[i+1]],V[I[i+2]]
    local x,z=(a[1]+b[1]+c[1])/3,(a[3]+b[3]+c[3])/3
    assert(not (x>1 and x<2 and z>1 and z<2),"raised a warp")
    for _,v in ipairs({a,b,c}) do
        for j=1,16 do assert(v[j]==v[j] and math.abs(v[j])<1e3) end
        assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1)
    end
    -- Outward faces, so the relief is closed above the floor.
    local X,Y,Z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
    local p,q,r=c[1]-a[1],c[2]-a[2],c[3]-a[3]
    assert((q*Z-r*Y)*a[6]+(r*X-p*Z)*a[7]+(p*Y-q*X)*a[8]>0,"reversed face")
    for _,pair in ipairs({{a,b},{b,c},{c,a}}) do
        if pair[1][2]>0 and pair[2][2]>0 then
            local function name(v) return v[1]..","..v[3] end
            local m,n=name(pair[1]),name(pair[2])
            if m>n then m,n=n,m end
            open[m..";"..n]=(open[m..";"..n] or 0)+1
        end
    end
end
for edge,count in pairs(open) do assert(count==2,"open edge "..edge) end
print("Crystal cells, collisions, warps, samples and fallback relief passed")
