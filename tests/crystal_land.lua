-- Outdoor scenes on synthetic Crystal maps, without a host or a GPU.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
love=love or {graphics={}}
local Mesh,Land,Shores=import("mesh"),import("crystal_land"),import("crystal_shores")
local none={}

local function grid(tileset,art,cells,def)
    local g={tileset=tileset,w=#art[1],h=#art,def=def or {},world={maps={}},art=art}
    g.image={getDimensions=function() return g.w*16,g.h*16 end}
    function g.inBounds(_,x,z) return x>=0 and z>=0 and x<g.w and z<g.h end
    function g.warp(_,x,z)
        for i,w in ipairs(g.def.warps or none) do
            if w.x==x and w.y==z then return {index=i,def=w} end
        end
    end
    function g:cell(x,z)
        if not self:inBounds(x,z) then return end
        local d=assert(cells[art[z+1]:sub(x+1,x+1)],"unknown cell")
        local coll=d[5]
        return {x=x,z=z,tiles={d[1],d[2],d[3],d[4]},coll=coll,warp=self:warp(x,z),
            walkable=coll==0 or coll==0x18 or coll==0x14 or coll>=0x70 and coll<0x80 or coll>=0xa0 and coll<0xb8,
            water=coll==0x29,ledge=coll>=0xa0 and coll<0xb0,door=coll==0x71,caveExit=coll==0x7b}
    end
    function g.sample() end
    return g
end

local function build(g,matches)
    local s=Land.build(g,matches or {})
    assert(s.camera=="follow" and s.edge=="outdoor" and s.ground(37)==37)
    for _,m in ipairs({s.base,s.front}) do
        assert(#m.indices%3==0)
        for _,i in ipairs(m.indices) do assert(i>=1 and i<=#m.vertices and i%1==0,"bad index") end
        for _,v in ipairs(m.vertices) do
            assert(#v==16)
            for i=1,16 do assert(v[i]==v[i] and math.abs(v[i])<1e4,"vertex is not finite") end
            for i=4,5 do assert(v[i]>=-1e-9 and v[i]<=1+1e-9,"UV outside the map") end
            assert(v[13]<=v[15]+1e-9 and v[14]<=v[16]+1e-9)
        end
    end
    local foot,last=-math.huge,0
    for _,r in ipairs(s.ranges) do
        assert(r.footPx>foot and r.endIndex>last and r.endIndex%3==0,"ranges must ascend")
        foot,last=r.footPx,r.endIndex
    end
    assert(last==#s.front.indices,"scenery missing from the ranges")
    return s
end
local function kinds(s)
    local n={}
    for _,o in ipairs(s.items) do n[o.kind]=(n[o.kind] or 0)+1 end
    return n
end
local function peak(m,x,z)
    local y=-math.huge
    for _,v in ipairs(m.vertices) do
        if v[1]>=x-1e-6 and v[1]<=x+1+1e-6 and v[3]>=z-1e-6 and v[3]<=z+1+1e-6 then y=math.max(y,v[2]*16) end
    end
    return y
end
-- Floor that sources its pixels from the given cell.
local function sampled(g,m,x,z,u,v)
    for i=1,#m.vertices,4 do
        local a,c=m.vertices[i],m.vertices[i+2]
        if c and a[7]>.99 and a[1]>=x and c[1]<=x+1 and a[3]>=z and c[3]<=z+1 then
            return math.floor(a[4]*g.w+1e-6)==u and math.floor(a[5]*g.h+1e-6)==v
        end
    end
end

local lawn,path={5,5,5,5,0},{6,6,6,6,0}
local crown,trunk={30,31,46,47,0x07},{46,47,62,63,0x07}
local water={20,20,20,20,0x29}

-- Trees, signs, flowers and grass. The floor under a trunk is lawn, and
-- under a sign it is whatever surrounds the sign.
local g=grid("TILESET_JOHTO",{"tplppp","Tplpsp","llllpp","gfclll"},{
    t=crown,T=trunk,p=path,l=lawn,s={78,79,94,95,0x07},g={4,4,4,4,0x18},f={3,5,5,3,0},c={19,21,29,69,0x12}
})
local s=build(g)
local n=kinds(s)
assert(n.fir==1 and n.sign==1 and n.sapling==1 and #s.items==3)
assert(sampled(g,s.base,0,0,2,0) or sampled(g,s.base,0,0,0,2),"tree stands on paving")
assert(sampled(g,s.base,4,1,4,0) or sampled(g,s.base,4,1,3,1) or sampled(g,s.base,4,1,5,1) or sampled(g,s.base,4,1,4,2))
assert(peak(s.front,0,1)>30 and peak(s.base,0,3)>1 and peak(s.base,1,3)>1 and peak(s.base,5,0)==0)
assert(s.ranges[1].footPx==32 and s.ranges[2].footPx==64,"objects must sort by their feet")
-- Blossoms keep the live tile that the host animates.
for _,v in ipairs(s.base.vertices) do
    if v[1]>=1 and v[1]<=2 and v[3]>=3 and v[2]>0 and v[2]<2.3/16 and math.abs(v[1]-1.25)<1e-6 then
        assert(math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6)
    end
end
-- A cut tree is only there while the block and its collision say so.
g.art[4]="gfllll"
assert(not kinds(build(g)).sapling,"a felled tree came back")
local cut=grid("TILESET_KANTO",{"xc"},{x={44,44,44,44,0},c={45,46,61,62,0x12}})
assert(kinds(build(cut)).shrub==1)
cut=grid("TILESET_JOHTO",{"xc"},{x=lawn,c={19,21,29,69,0}})
assert(#build(cut).items==0)

-- One byte, four meanings. Tile 30 is a tree in Johto and a cliff in
-- Kanto, 7 a hall, bench or roof, and 20 is nothing at all in the tower.
local kanto=grid("TILESET_KANTO",{"at","bk"},{
    a=crown,b=trunk,t={64,65,80,81,0x07},k={42,43,58,59,0x07}
})
n=kinds(build(kanto))
assert(not n.fir and n.bush==1 and n.bollard==1,"Johto tiles leaked into Kanto")
assert(build(grid("TILESET_JOHTO_MODERN",{"b"},{b={64,65,80,81,0x07}})).items[1]==nil)

-- Without lawn a tree spreads its own green, and other props find whatever
-- floor there is. A map without any floor falls back to its own picture.
local bare=grid("TILESET_JOHTO",{"tp","Tp"},{t=crown,T=trunk,p=path})
s=build(bare)
assert(kinds(s).fir==1 and sampled(bare,s.base,0,0,0,0) and sampled(bare,s.base,0,1,0,0))
s=build(grid("TILESET_JOHTO",{"ps"},{p=path,s={78,79,94,95,0x07}}))
assert(kinds(s).sign==1 and s.base.vertices[5][4]==0,"no floor found without lawn")
assert(kinds(build(grid("TILESET_JOHTO",{"t","T"},{t=crown,T=trunk}))).fir==1)

-- A mixed flower cell can be the only lawn on a map. Repeat its clean
-- quarter at native scale under the tree without repeating the blossom.
do
    local flower=grid("TILESET_JOHTO",{"tf","Tp"},{t=crown,T=trunk,p=path,f={3,5,5,3,0}})
    local base=build(flower).base
    local count=0
    for i=1,#base.indices,3 do
        local a,b,c=base.vertices[base.indices[i]],base.vertices[base.indices[i+1]],base.vertices[base.indices[i+2]]
        if a[1]+b[1]+c[1]<3 then
            assert((a[15]-a[13])*flower.w==.5 and (a[16]-a[14])*flower.h==.5,"lawn tile stretched")
            local u,v=a[13]*flower.w,a[14]*flower.h
            assert(u==1.5 and v==0 or u==1 and v==.5,"flowers repeated under the tree")
            count=count+1
        end
    end
    assert(count==16,"incomplete lawn under tree")
    -- One paved cell north of the sign must not win a distance tie
    -- against sand on the other three sides.
    local beach=grid("TILESET_KANTO",{"ppp","asa","aaa"},{
        p={35,35,35,35,0},a={57,57,57,57,0},s={70,71,86,87,7}})
    local sand=build(beach).base
    assert(sampled(beach,sand,1,1,0,1) or sampled(beach,sand,1,1,2,1) or sampled(beach,sand,1,1,1,2),
        "paving ran through the beach")
end

-- Rock nobody can reach rises, with sloping faces. The same tiles stay flat
-- where a path leads onto them, and a cave stays clear at its threshold.
local rock={60,60,60,60,0}
local side={
    r=rock,p=path,N={44,44,60,60,0xb2},S={60,60,76,76,0x07},W={59,60,59,60,0x07},E={60,61,60,61,0x07},
    m={70,71,86,87,0x7b},A={43,44,59,60,0x07},B={44,45,60,61,0x07},C={59,60,75,76,0x07},D={60,61,76,77,0x07}
}
local cliff=grid("TILESET_JOHTO",{"pppppp","pANNBp","pWrrEp","pCmSDp","pppppp"},side,{warps={{x=2,y=3},{x=0,y=0}}})
s=build(cliff)
assert(peak(s.front,2,2)>=12 and peak(s.front,2,1)>=12,"unreachable rock should stand up")
assert(peak(s.front,5,2)<=0 and peak(s.base,0,2)==0 and peak(s.base,2,4)<=0,"a cliff spilled over the path")
for i=1,#s.front.indices do
    local v=s.front.vertices[s.front.indices[i]]
    assert(not (v[1]>2.01 and v[1]<2.99 and v[3]>3.01),"rock drawn in front of a cave warp")
end
side.W={60,60,60,60,0}
s=build(cliff)
assert(#s.front.indices==0,"a walkable summit left the ground")
side.W={59,60,59,60,0x07}

-- Rock meeting the edge keeps its height, so a connected map continues it.
local edge=grid("TILESET_JOHTO",{"rr","SS","pp"},side)
s=build(edge)
local top=0
for _,v in ipairs(s.front.vertices) do
    if v[3]==0 and v[7]>0 then
        assert(math.abs(v[2]*16-12)<1e-6,"dip at a map seam")
        top=top+1
    end
end
assert(top>0,"missing clifftop at seam")

-- A neighbouring cell with the same dirt tile can still be a flat path.
-- Every exposed section closes to ground with outward triangles. A
-- double rim through the middle of the plateau must stay at its height.
do
    local ridge=grid("TILESET_JOHTO",{"rrr","fff","rrr"},{r=rock,f={76,76,76,76,7}})
    local mesh=build(ridge).front
    local walls={0,0,0,0}
    for i=1,#mesh.indices,3 do
        local a,b,c=mesh.vertices[mesh.indices[i]],mesh.vertices[mesh.indices[i+1]],mesh.vertices[mesh.indices[i+2]]
        if a[7]==0 then
            local sideIndex=a[6]==-1 and 1 or a[6]==1 and 2 or a[8]==-1 and 3 or a[8]==1 and 4
            assert(sideIndex and math.min(a[2],b[2],c[2])==0 and math.max(a[2],b[2],c[2])==12/16)
            for _,v in ipairs({a,b,c}) do
                assert(v[1]==(sideIndex==1 and 0 or ridge.w) and sideIndex<=2
                    or v[3]==(sideIndex==3 and 0 or ridge.h) and sideIndex>2,"inverted perimeter wall")
                assert(v[14]*ridge.h==1 and v[16]*ridge.h==1.5,"wall did not use a dry cliff face")
            end
            walls[sideIndex]=walls[sideIndex]+1
        else
            assert(a[2]*16==12 and b[2]*16==12 and c[2]*16==12,"uneven summit between cliffs")
        end
    end
    for _,count in ipairs(walls) do assert(count==12,"incomplete perimeter") end
    -- Route 31 and Route 19 both have a two-tile drop to a path.
    for _,spec in ipairs({{"TILESET_JOHTO",60,76,6,12},{"TILESET_KANTO",17,55,44,16}}) do
        local name,r,t,p,h=unpack(spec)
        local slope=grid(name,{"r","s","p"},{r={r,r,r,r,7},s={t,t,t,t,7},p={p,p,p,p,0}})
        local middle=0
        for _,v in ipairs(build(slope).front.vertices) do
            if v[7]>0 and v[3]==1.5 then
                assert(math.abs(v[2]*16-h*.55)<1e-6,"lost intermediate cliff height")
                middle=middle+1
            end
        end
        assert(middle>0)
        local border={}
        for i=1,16 do border[i]=r end
        assert(Land.borderHeight(name,border)==h)
        border[16]=t
        assert(not Land.borderHeight(name,border))
    end
    -- Goldenrod's train bed shares a tan tile with the annex roof.
    local track=grid("TILESET_JOHTO_MODERN",{"tt","tt"},{t={54,54,70,70,7}})
    assert(#build(track).front.indices==0,"Magnet Train track became a cliff")
end

-- Ledges fall toward the landing side, including around their corners.
local ledge=grid("TILESET_JOHTO",{"hj","sp"},{h={5,5,5,5,0xa3},s={76,76,5,5,0x07},j={5,5,5,5,0xa4},p=lawn})
local f=Shores.field(ledge)
assert(Land.drop(f,0,2)[2]==1 and not Land.drop(f,1,3))
local corner=Land.drop(f,2,1)
assert(corner[1]==1 and corner[2]==1)
s=build(ledge)
assert(peak(s.base,0,1)>3 and peak(s.base,0,0)<=peak(s.base,0,1) and #s.front.indices==0)

-- Each jump crosses a full 16px cell. The stones are painted on its far
-- half, beyond an 8px strip of grass. At a corner both runs get a wedge,
-- each facing its own landing, not the other arm of the jump.
do
    local turn=grid("TILESET_JOHTO",{"pjr","pdp","ppp"},{
        p=path,j={5,5,5,5,0xa4},r={5,61,5,61,7},d={5,5,76,76,7}})
    local field=Shores.field(turn)
    for i=0,1 do
        local right,down=Land.drop(field,5,i),Land.drop(field,2+i,3)
        assert(right and right[1]==1 and right[2]==0,"missing east-facing ledge")
        assert(down and down[1]==0 and down[2]==1,"missing south-facing ledge")
    end
    assert(not Land.drop(field,4,0) and not Land.drop(field,2,2),"ledge on plain grass")
    local run=build(turn).base
    local across,along=0,0
    for _,v in ipairs(run.vertices) do
        if v[2]*16==2.4 then
            if v[1]==2.75 and v[6]<0 then across=across+1 end
            if v[3]==1.75 and v[8]<0 then along=along+1 end
        end
    end
    assert(across==4 and along==4,"each stone needs a wedge on its uphill edge")
    local left=grid("TILESET_KANTO",{"ljp"},{l={39,44,39,44,7},j={44,44,44,44,0xa9},p=path})
    assert(Land.drop(Shores.field(left),0,1)[1]==-1)
end

-- Bank art in a water cell is a dry stone. Water stays under the paths.
local shore=grid("TILESET_JOHTO",{"ppp","sww","www","www"},{p=path,s={76,76,20,20,0x29},w=water})
s=build(shore)
assert(s.shores.water==34 and peak(s.base,0,1)>3 and peak(s.base,1,2)==Shores.low)
assert(s.lift(8,16)==0 and s.lift(8,32)==Shores.low and s.lift(8,24)==Shores.low/2)

-- Nothing on the ground keeps a painted shadow. The floor under a house, a
-- sign, a tree or a ledge comes from open ground, at full light, and roads,
-- grass, flowers, water and mats keep their own tiles.
do
    local house={26,27,1,2,0x07}
    local yard=grid("TILESET_JOHTO",{"pppppp","pabcrp","pdefgp","psphop","pppjjp","wwpmpp"},{
        p=path,r={5,5,5,5,0},g={4,4,4,4,0x18},o={3,5,5,3,0},w=water,m={64,64,64,64,0x70},
        a={16,17,10,11,0x07},b={17,17,11,11,0x07},c={17,18,11,12,0x07},d=house,e={27,27,2,2,0x07},f={27,28,2,22,0x07},
        s={78,79,94,95,0x07},h={30,31,62,63,0x07},j={5,5,76,76,0xa3}})
    local shaded={}
    for _,t in ipairs({26,28,1,2,22,16,18,78,79,94,95,30,31,62,63,76}) do shaded[t]=true end
    s=build(yard)
    assert(#s.buildings==1 and kinds(s).sign==1 and kinds(s).fir==1)
    local own={}
    for i=1,#s.base.indices,3 do
        local u,v,x,z,flat=0,0,0,0,true
        for k=0,2 do
            local q=s.base.vertices[s.base.indices[i+k]]
            u,v,x,z=u+q[4]*yard.w/3,v+q[5]*yard.h/3,x+q[1]/3,z+q[3]/3
            flat=flat and q[2]==0 and q[7]>.99
            if q[2]==0 and q[7]>.99 then assert(q[10]==1 and q[11]==1 and q[12]==1,"shaded ground at "..x..","..z) end
        end
        if flat then
            local c=yard:cell(math.floor(u),math.floor(v))
            local t=c.tiles[1+math.floor(u%1*2)+2*math.floor(v%1*2)]
            assert(not shaded[t],"painted shadow on the ground from tile "..t)
            if math.floor(u)==math.floor(x) and math.floor(v)==math.floor(z) then own[t]=true end
        end
    end
    for _,t in ipairs({4,5,6,64}) do assert(own[t],"lost its own ground: "..t) end
    assert(s.shores.water==8)
end

-- Rails, stakes and posts ignore the sixteen-pixel grid.
local fence=grid("TILESET_JOHTO_MODERN",{"rv","pp"},{r={90,90,89,89,0x07},v={74,6,74,6,0x07},p=path})
n=kinds(build(fence))
assert(n.rail==2 and n.stake==2)
assert(kinds(build(grid("TILESET_KANTO",{"p"},{p={14,14,85,85,0x07}}))).post==2)
for _,ts in ipairs({"TILESET_JOHTO","TILESET_JOHTO_MODERN"}) do
    local cornerFence=grid(ts,{"r","v"},{r={90,90,74,89,7},v={74,6,74,6,7}})
    local count=kinds(build(cornerFence))
    assert(count.rail==2 and count.stake==2,"rail end missing above a row of stakes")
end

-- A park tree covers four cells. Benches, bins and beds of flowers follow
-- their tiles, and long grass stands above the short kind.
local park=grid("TILESET_PARK",{"abuv","cdxy","gsll","llll"},{
    a={12,13,28,29,0x07},b={14,15,30,31,0x07},c={44,45,60,61,0x07},d={46,47,62,63,0x07},
    u={7,8,23,24,0x07},v={9,10,25,26,0x07},x={39,40,0,0,0},y={41,42,0,0,0},
    g={58,59,74,75,0x14},s={4,4,4,4,0x18},l={1,1,1,1,0}
})
s=build(park)
n=kinds(s)
assert(n.oak==1 and n.bench==1 and #s.items==2)
assert(peak(s.base,0,2)>peak(s.base,1,2) and s.ranges[1].footPx==32)
assert(kinds(build(grid("TILESET_PARK",{"q"},{q={12,13,28,29,0x07}}))).oak==nil,"a clipped tree lost its trunk")

-- The top triangles of turned props must face the light. Check both
-- regional trees using the same builders as the repeating border.
for _,sample in ipairs({{s.front,38.5,14},{build(kanto).front,16.5,14}}) do
    local mesh,h,expected=unpack(sample)
    local caps=0
    for i=1,#mesh.indices,3 do
        local a,b,c=mesh.vertices[mesh.indices[i]],mesh.vertices[mesh.indices[i+1]],mesh.vertices[mesh.indices[i+2]]
        if math.min(a[2],b[2],c[2])*16>=h then
            assert(a[7]>.5,"upside-down tree cap")
            caps=caps+1
        end
    end
    assert(caps==expected,"incomplete tree cap")
end
do
    local wall=grid("TILESET_PARK",{"abc"},{a={5,27,5,67,7},b={5,83,5,43,7},c={37,38,53,54,7}})
    local raised,vertices={},build(wall).base.vertices
    for i=1,#vertices,4 do
        local v=vertices[i]
        if v[7]==1 and v[2]*16==5 then
            local x,z=math.floor(v[1]*2),math.floor(v[3]*2)
            raised[z*wall.w*2+x]=true
        end
    end
    for _,i in ipairs({0,1,2,3,6,7,8,9,10,11}) do assert(raised[i],"gap in park wall") end
end

-- The two raised roofs with a floor of their own.
local ridge={2,2,2,2,0}
local tower=grid("TILESET_TOWER",{"vrwrv"},{v={1,1,1,1,0x07},r={6,22,36,37,0x07},w=ridge})
s=build(tower)
assert(peak(s.base,2,0)==0,"the ridge walk must stay level")
local eave=0
for _,v in ipairs(s.base.vertices) do if v[1]==1 then eave=math.min(eave,v[2]) end end
assert(eave<-.5,"the temple roof should fall away")
local ship=grid("TILESET_PORT",{"wwww","whhw","whhw","wwww"},{w=water,h={45,51,58,94,0x07}})
s=build(ship)
assert(peak(s.front,1,1)>=14 and s.shores.water==48)

-- Buildings claim their plot from the props, and thick woods get lighter.
local town=grid("TILESET_JOHTO",{"pppp","pbbp","pbdp","pppp"},{
    p=path,b={27,27,27,27,0x07},d={55,56,57,58,0x71}
},{warps={{x=2,y=2}}})
local house={key="johto_cottage",building=true,x=1,z=1,w=2,h=2,art={x=0,y=0,w=32,h=32}}
s=build(town,{house,{key="johto_sign",x=0,z=0,w=1,h=1}})
assert(#s.buildings==1 and s.ranges[1].footPx==48 and peak(s.front,1,2)>20)
town.def.warps=nil
s=build(town,{house})
assert(#s.buildings==0 and #s.front.indices==0 and peak(s.base,2,2)==0,"an unmatched door was covered")
local function wood(size)
    local rows={}
    for i=1,size,2 do rows[i],rows[i+1]=("t"):rep(size),("T"):rep(size) end
    local w=build(grid("TILESET_JOHTO",rows,{t=crown,T=trunk}))
    return #w.front.vertices/#w.items
end
assert(wood(26)<wood(8)*.5,"a forest needs lighter trees")

-- A door in the house behind counts, so the one in front stays shallow, and a
-- mat beside a wall gives both neighbours of a gate their doorway.
local lane=grid("TILESET_JOHTO",{"pppp","pbbp","pbdp","pbbp","pbdp","mbbp","pbdp"},{
    p=path,m={5,5,5,5,0x7e},b={27,27,27,27,0x07},d={55,56,57,58,0x71}
},{warps={{x=2,y=2},{x=2,y=4},{x=2,y=6},{x=0,y=5}}})
local list={}
for i,z in ipairs({1,3,5}) do
    list[i]={key="johto_cottage",building=true,x=1,z=z,w=2,h=2,art={x=0,y=0,w=32,h=32}}
end
s=build(lane,list)
assert(#s.buildings==3)
local gate,middle
for _,o in ipairs(s.buildings) do
    if o.z==5 then gate=o elseif o.z==3 then middle=o end
end
assert(gate.portals and #gate.portals==1 and gate.portals[1][1]==-1,"a side entrance has no doorway")
assert(not middle.portals and middle.depth==20,"the door behind a house is hidden")

-- Unknown sets keep their picture.
s=build(grid("TILESET_NOWHERE",{"p"},{p=path}))
assert(#s.base.indices==6 and #s.front.indices==0 and Mesh.outdoorDepth)
print("ok crystal land")
