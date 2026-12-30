local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Caves,Grid=import("crystal_caves"),import("crystal_grid")
local function grid(set,w,h)
    local g={tilesetId=set,w=w,h=h,image={getDimensions=function() return w*16,h*16 end},cells={}}
    function g:cell(x,z)
        if x<0 or x>=w or z<0 or z>=h then return end
        local c=self.cells[z*w+x]
        local coll=c.coll
        c.x,c.z=x,z
        c.walkable,c.water=Grid.permission(coll)=="land",Grid.permission(coll)=="water"
        c.pit=coll==0x60 or coll==0x68
        c.waterfall=coll==0x33 or coll==0x3b
        c.ledge=coll>=0xa0 and coll<=0xaf
        c.caveExit=coll==0x7b
        return c
    end
    for i=0,w*h-1 do g.cells[i]={tiles={1,1,1,1},coll=0} end
    return g
end

local function build(g)
    local s=Caves.build(g,{})
    assert(s.ground(23.75)==23.75 and s.camera=="follow" and s.edge=="cave")
    for _,m in ipairs({s.base,s.front}) do
        assert(m.texture==g.image and #m.indices%3==0)
        for i=1,#m.indices,3 do
            local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            local x,y,z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
            local u,v,w=c[1]-a[1],c[2]-a[2],c[3]-a[3]
            assert((v*z-w*y)*a[6]+(w*x-u*z)*a[7]+(u*y-v*x)*a[8]>1e-8,"degenerate or reversed triangle")
        end
        for _,v in ipairs(m.vertices) do
            for _,n in ipairs(v) do assert(math.abs(n)<math.huge) end
            assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1)
        end
    end
    local depth,last=0,0
    for _,r in ipairs(s.ranges) do
        assert(r.footPx>depth and r.endIndex>last and r.endIndex%3==0)
        depth,last=r.footPx,r.endIndex
    end
    assert(last==#s.front.indices)
    return s
end

-- An L-shaped cliff has a level cap and exposed vertical faces all the
-- way to the ground, with no side through the middle of the cap.
local corner=grid(24,2,2)
for i=0,2 do corner.cells[i]={coll=7,tiles={38,38,38,38}} end
local scene=build(corner)
assert(#scene.ranges==2 and #scene.front.indices==18)
for _,v in ipairs(scene.front.vertices) do assert(v[2]==1 and v[7]==1) end
local sides={}
for _,v in ipairs(scene.base.vertices) do
    if v[7]==0 then
        assert(v[1]<=1 or v[3]<=1)
        if math.abs(v[6])>.99 then sides[v[1]]=true end
    end
end
assert(sides[0] and sides[1] and sides[2])
local function floorOnly(g)
    local s=build(g)
    assert(#s.front.indices==0 and #s.base.vertices==4*g.w*g.h)
    for _,v in ipairs(s.base.vertices) do
        assert(v[2]==0 and math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6)
    end
end
for _,id in ipairs({24,29,30}) do
    local codes={0,0x70,0x71,0x72,0x7a,0x7b,0x23,0x2b,0x27,0xa0,0xff}
    local g=grid(id,#codes+1,1)
    g.def={objects={{x=0,y=0,sprite="BOULDER"}}}
    for i,code in ipairs(codes) do g.cells[i-1].coll=code end
    local exit=g.cells[#codes]
    exit.coll,exit.warp,exit.tiles=7,{index=1},{38,38,38,38}
    floorOnly(g)
    exit.warp=nil
    local s=build(g)
    assert(#s.front.indices==6 and #s.base.indices>#codes*6)
    for _,v in ipairs(s.front.vertices) do assert(v[1]>=#codes and v[4]*g.w>=#codes-1e-6) end
end
for _,id in ipairs({26,32,33,34,35,36}) do
    local g=grid(id,3,2)
    g.cells[0]={coll=7,tiles={14,15,30,31}}
    g.cells[3]={coll=7,tiles={46,47,62,63}}
    g.cells[1]={coll=7,tiles={6,6,26,27}}
    g.cells[2]={coll=0,tiles={136,137,152,153}}
    g.cells[4].coll,g.cells[5].coll=0x60,0x7b
    local s=build(g)
    assert(#s.ranges==2 and s.ranges[2].footPx==32)
    -- Both cells under a guardian have a floor, without a second copy of the figure.
    for i=1,2 do
        local v=s.base.vertices[(i-1)*8+1]
        assert(v[1]==0 and v[3]==i-1 and v[4]==2/3 and v[5]==0)
    end
    local peak=0
    for _,v in ipairs(s.front.vertices) do
        peak=math.max(peak,v[2])
        assert(v[1]<=2 and (v[1]<=1 or v[3]<=1))
    end
    assert(peak>1)
    g.cells[3].warp={}
    for _,v in ipairs(build(g).front.vertices) do assert(v[3]<=1) end
end
print("Crystal cave clearance, corners and carvings passed")

-- A north rim raises the connected landing, including its ladder. A
-- different tileset may use the same bytes for unrelated floor markings.
for _,id in ipairs({24,30,29,26,34}) do
    local g=grid(id,3,2)
    g.cells[0]={coll=7,tiles={12,13,28,29}}
    g.cells[3].tiles=({[26]={12,17,3,12},[34]={136,137,152,153},[29]={25,155,154,25}})[id] or {1,1,1,1}
    g.cells[4]={coll=0xb2,tiles={36,36,22,22}}
    g.cells[5]={coll=0x72,tiles={40,41,56,57},warp={}}
    local s=build(g)
    local high=(id==26 or id==34) and 0 or 16
    assert((s.lift and s.lift(40,32) or 0)==high)
    local n=0
    for _,v in ipairs(s.base.vertices) do
        if v[7]==1 then
            n=n+1
            assert(v[10]==1 and v[11]==1 and v[12]==1,"baked floor shading")
            assert(math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6,"terrain marking changed")
        end
    end
    assert(n==20)
end
print("Crystal stone, cliff, puzzle and ladder floors receive lighting without baked tints")

-- Measure the area of an axis-aligned face by its triangles. The sign
-- rules out a matching wall on the opposite side of the same plane.
local function area(m,axis,pos,sign)
    local total=0
    local j,k=axis%3+1,(axis+1)%3+1
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        if a[axis]==pos and a[axis+5]*sign>.99999 then
            total=total+math.abs((b[j]-a[j])*(c[k]-a[k])-(b[k]-a[k])*(c[j]-a[j]))/2
        end
    end
    return total
end

-- Cross the two sides of the same terrace. There must be no second
-- vertical wall at the foot, the shoulder or the join with the landing.
for _,id in ipairs({24,29,30}) do
    local g=grid(id,5,5)
    local tiles=id==29 and {
        {136,137,152,153},{140,141,156,157},{168,169,168,169},{172,173,172,173},
        {184,185,200,201},{128,129,144,145},{188,189,204,205}
    } or {
        {1,5,5,21},{7,1,23,7},{21,21,21,21},{23,23,23,23},
        {21,37,37,38},{38,38,38,38},{39,23,38,39}
    }
    for i,k in ipairs({6,8,11,13,16,17,18}) do g.cells[k]={coll=7,tiles=tiles[i]} end
    g.cells[7].coll=0xb2
    local s=build(g)
    local seen={}
    for _,v in ipairs(s.front.vertices) do
        if v[3]==2.5 then
            local x=v[1]
            local y=({[1]=0,[1.5]=.75,[2]=1,[3]=1,[3.5]=.75,[4]=0})[x]
            assert(v[2]==y and (x<=2 and v[6]<0 or x>=3 and v[6]>0),"wrong side slope")
            assert(math.abs(v[4]*5-x)<1e-6 and math.abs(v[5]*5-v[3])<1e-6,"rotated flank texture")
            seen[x]=true
        elseif v[3]==4 then assert(v[2]==0,"floating front corner") end
    end
    for x=1,4,.5 do
        assert(x==2.5 or seen[x],"missing shoulder")
        for dir=-1,1,2 do assert(area(s.base,1,x,dir)==0,"duplicate wall") end
    end
    for z=2,4,.5 do
        for dir=-1,1,2 do assert(area(s.base,3,z,dir)==0,"gap between corner and side") end
    end
end

-- Cave block $31 appears in pairs behind Victory Road's first terrace.
-- The central 16px square is flat and the entire 32px rim meets the floor.
for _,id in ipairs({24,30}) do
    local g=grid(id,2,2)
    for i,tiles in ipairs({{5,36,21,22},{36,7,22,23},{21,22,37,38},{22,23,38,39}}) do
        g.cells[i-1]={coll=7,tiles=tiles}
    end
    local s=build(g)
    assert(area(s.front,2,1,1)==1,"cave outcrop lost its square top")
    for _,v in ipairs(s.front.vertices) do
        if v[1]==0 or v[1]==2 or v[3]==0 or v[3]==2 then
            assert(v[2]==0,"point on cave outcrop perimeter")
        end
    end
    assert(#s.base.indices==0,"unexpected wall around cave outcrop")
end

-- A pier steps down onto a lower wall. The step, top and face use
-- consecutive rows rather than stretching the entire swatch over each.
do
    local g=grid(26,1,2)
    g.cells[0]={coll=7,tiles={8,9,10,11}}
    g.cells[1]={coll=7,tiles={10,11,10,11}}
    local m=build(g).front
    assert(area(m,3,0,-1)==12/16 and area(m,3,1,1)==4/16 and area(m,3,2,1)==8/16)
    assert(area(m,1,0,-1)==20/16 and area(m,1,1,1)==20/16)
    local a,b,c
    for _,v in ipairs(m.vertices) do
        if v[7]>0 then assert(v[8]<=0,"sloping down instead of a step") end
        if v[8]==1 and v[3]==1 and v[2]==8/16 then a=v[5] end
        if v[7]==1 and v[3]==1 and v[2]==8/16 then b=v[5] end
        if v[7]==1 and v[3]==2 then c=v[5] end
    end
    assert(a==b and a>.5 and a<c and c<1,"folded wall lost an art band")
end

-- The two neighboring profiles cross at z=.5. Each side must stop there,
-- and the two art strips must follow the actual clipped depth.
do
    local m=import("mesh").new(grid(24,2,1).image)
    local row={[0]={back=0,top=.75,drop=true},[1]={back=.25,top=.5,drop=true}}
    for x=0,1 do import("crystal_rocks").draw(m,x,0,row) end
    assert(area(m,1,1,1)==1/16 and area(m,1,1,-1)==1/16)
    for _,v in ipairs(m.vertices) do
        if math.abs(v[6])>.99 then assert(v[5]==v[3],"clipped rock side sampled a different row") end
    end
end

-- A down-right hop raises only the far strip of each receiving stone.
-- It never raises the takeoff cell, the landing or an entire 16px block.
do
    local g=grid(24,3,3)
    g.cells[4].coll=0xa4
    for _,k in ipairs({1,3,5,7}) do g.cells[k]={coll=7,tiles={38,38,38,38}} end
    g.cells[5].tiles={1,23,1,23}
    g.cells[7].tiles={1,1,38,38}
    local s=build(g)
    assert(area(s.base,2,0,1)==6 and area(s.base,2,6/16,1)==1 and area(s.front,2,1,1)==2)
    assert(area(s.base,3,3,1)==6/16 and area(s.base,1,2.5,-1)==6/16)
    g.cells[4].coll=0xad
    s=build(g)
    assert(area(s.base,1,0,-1)==6/16 and area(s.base,1,.5,1)==6/16)
end

-- Victory Road's flight and Silver Cave's consecutive flights. Every
-- stair is ordinary FLOOR in Crystal. Keep both approaches level, and
-- check every intermediate foot position in a three-flight descent.
for _,id in ipairs({24,29,30}) do
    local g=grid(id,1,7)
    local tiles=id==29 and {174,175,190,191} or {54,55,54,55}
    for z=1,5,2 do g.cells[z].tiles=tiles end
    local s=build(g)
    local last=48
    for px=0,96 do
        local top=48-16*math.floor(px/32)
        local distance=math.max(0,math.min(16,px%32-8))
        local y=s.lift(8,px+16)
        assert(s.followHeight(8,px+16)==top-distance,"camera follows individual risers")
        assert(last>=y and last-y<2.5,"abrupt or reversed step")
        if distance%4==0 then assert(y==top-distance,"foot missed tread or climbed early") end
        last=y
    end
    for z=1,5,2 do
        assert(area(s.base,3,z,1)==0,"extra half-step at top")
        for i=0,3 do
            local y=(7-z)/2-i/4
            assert(area(s.base,2,y,1)==(i==0 and 1.25 or .25),"missing stair tread")
            assert(area(s.base,3,z+(i+1)/4,1)==.25,"uneven or duplicated riser")
        end
        for _,v in ipairs(s.base.vertices) do
            if v[8]==1 and v[3]>z and v[3]<=z+1 then
                local bottom=(7-z)/2-(v[3]-z)
                local artZ=v[3]-(v[2]-bottom)/2
                assert(math.abs(v[5]*7-artZ)<1e-6,"riser lost its dark rows")
            end
        end
    end
    for i=1,#s.base.indices,3 do
        local lo,hi=math.huge,-math.huge
        for j=i,i+2 do
            local v=s.base.vertices[s.base.indices[j]]
            lo,hi=math.min(lo,v[2]),math.max(hi,v[2])
        end
        assert(hi-lo<=.5,"stretched side band")
    end
end

-- Union Cave B2F has two cells across a single flight. Its interior
-- seam has neither a vertical face nor a second copy of the wall shadow.
do
    local g=grid(24,2,3)
    for i=2,3 do g.cells[i].tiles={54,55,54,55} end
    local s=build(g)
    assert(area(s.base,1,1,1)+area(s.base,1,1,-1)==0)
    local right={}
    for _,v in ipairs(s.base.vertices) do
        if v[7]==1 and v[1]==2 and v[3]>1 and v[3]<2 then
            assert(v[13]==.75 and v[15]==1,"interior tread repeats the left shadow")
            right[v[2]]=true
        end
    end
    for i=1,4 do assert(right[i/4]) end
    for px=16,48 do assert(s.lift(8,px)==s.lift(16,px) and s.lift(8,px)==s.lift(24,px)) end
end

-- A north rim separates two walkable cells. The cave entrance's
-- southern approach, rather than its northern wall, sets its height.
do
    local g=grid(30,1,5)
    g.cells[1].coll=0xb2
    g.cells[2].coll=0x7b
    g.cells[4].coll=0x72
    local s=build(g)
    assert(s.lift(8,16)==0 and s.lift(8,32)==16)
    assert(s.lift(8,48)==0 and s.lift(8,64)==0 and s.lift(8,80)==0)
end

-- An upper pool, a lower pool and a stair share one height calculation.
-- The camera follows the underlying slope without the two-pixel ripples.
do
    local g=grid(24,1,6)
    g.cells[1].tiles={54,55,54,55}
    for z=2,5 do
        local waterfall=z==3 or z==4
        local t=waterfall and 64 or 20
        g.cells[z]={coll=waterfall and 0x33 or 0x29,tiles={t,t,t,t}}
    end
    local s=build(g)
    for z,h in ipairs({48,40,29,23,7,-3}) do assert(s.lift(8,z*16)==h) end
    for z,h in ipairs({48,40,32,24,8,0}) do assert(s.followHeight(8,z*16)==h) end
    assert(area(s.base,3,2,1)==7/16,"last riser and shore must meet the water")
    assert(s.lift(8,36)==36 and s.lift(8,40)==29 and s.followHeight(8,40)==32)
end

do
    local g=grid(24,2,2)
    g.cells[0]={coll=0xa4,tiles={1,1,1,1}}
    g.cells[1]={coll=7,tiles={1,23,1,23}}
    g.cells[2]={coll=7,tiles={1,1,38,38}}
    g.cells[3]={coll=7,tiles={1,23,38,39}}
    local s=build(g)
    assert(area(s.base,2,6/16,1)==1.75 and area(s.base,2,0,1)==2.25,"missing corner of hop lip")
end

-- Adjacent stones retain two crowns and meet on the floor between them.
do
    local g=grid(24,2,1)
    for k=0,1 do g.cells[k]={coll=7,tiles={12,13,28,29}} end
    local m=build(g).front
    local crowns={}
    for _,v in ipairs(m.vertices) do
        if v[1]==1 then assert(v[2]==0) end
        if v[2]==1 then crowns[v[1]]=true end
    end
    assert(crowns[.5] and crowns[1.5])
end

-- The falling water meets a still pool on the left and a pit on the
-- right. The bank areas include the triangular sides of its crest.
do
    local g=grid(30,4,1)
    g.cells[0]={coll=0x29,tiles={20,20,20,20}}
    g.cells[1]={coll=0x33,tiles={64,64,64,64}}
    g.cells[2]={coll=0x60,tiles={1,1,1,1},warp={}}
    g.cells[3].coll=0x23
    local s=build(g)
    assert(#s.front.indices==0)
    assert(area(s.base,1,0,1)==3/16 and area(s.base,1,1,-1)==1/16)
    assert(area(s.base,1,2,1)==2/16 and area(s.base,1,3,-1)==4/16)
    assert(s.lift(8,16)==-3 and s.lift(16,16)==-2 and s.lift(24,16)==-1 and s.lift(40,16)==0)
    g.waterBorder=true
    s=build(g)
    assert(area(s.base,1,0,1)==0 and area(s.base,1,4,1)==3/16,"water border seam")
    g.waterBorder=false
    assert(area(build(g).base,1,0,1)==3/16,"ignored actual border")
    g=grid(24,1,1)
    g.cells[0]={coll=0x29,tiles={38,38,20,20}}
    s=build(g)
    assert(area(s.base,2,0,1)==.5 and area(s.base,2,-3/16,1)==.5)
    assert(area(s.base,3,.5,1)==3/16,"missing half-cell bank")
    for _,v in ipairs(s.base.vertices) do
        if v[7]>.001 then assert(v[1]==v[4] and v[3]==v[5],"water left its animation") end
    end
    for _,coll in ipairs({0x24,0x2c,0x30,0x3b,0x68}) do
        g.cells[0]={coll=coll,tiles={20,20,20,20}}
        local cell=build(g)
        assert(cell.base.vertices[1][2]==(coll==0x68 and -4/16 or -3/16))
    end
end

-- No part of the small slab may share the plane of the lintel behind
-- it. A changed lintel or a missing half of the paired plaque cancels it.
do
    local g=grid(26,1,2)
    g.cells[0]={coll=7,tiles={6,6,35,75}}
    local m=build(g).front
    local max=0
    for _,v in ipairs(m.vertices) do
        if v[3]>1 then
            assert(v[3]>=1+.25/16 and v[2]<11/16)
            max=math.max(max,v[3])
        end
    end
    assert(max>1 and area(m,3,1,1)==11/16,"missing slab or coplanar surface")
    g.cells[0].tiles[1]=8
    for _,v in ipairs(build(g).front.vertices) do assert(v[3]<=1,"script survived a changed wall") end
    g=grid(26,2,1)
    g.cells[0]={coll=7,tiles={6,6,71,72}}
    g.cells[1]={coll=7,tiles={6,6,73,74}}
    assert(#build(g).base.indices==12,"no floor under paired plaques")
    g.cells[1].warp={}
    assert(#build(g).base.indices==6,"incomplete plaque covered an exit")
end
print("Crystal cave joins, clipped art, water, pits, hop directions and Ruins panels passed")
