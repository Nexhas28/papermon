-- Synthetic stamps exercise the production pixel readers, planners and drawing code.
local art={}
function art.tile(ts,id) return ts and ts[id] end
function art.pixel(_,tile,x,z)
    if type(tile)=="table" then return tile[z*16+x] end
    return tile(x,z)
end
function art.extent(ts,id) return ts[id].extent end
local modules={art=art,water={},instances={}}
local import=assert(loadfile("tools/papermon_modules.lua"))(modules)
local Walls,Cornice,Flooring=import("walls"),import("cornice"),import("flooring")
local Mesh,Stairs=import("mesh"),import("stairs")
local Camera=import("camera")
local function near(a,b) return math.abs(a-b)<1e-8 end

-- The enclosed ferry room keeps its pier but has no exterior roof
-- or repeating border beyond the railing.
do
    local Deck,Quay=import("deck"),import("quay")
    local layout={trueWidth=7,trueHeight=5,width=8,height=6}
    assert(not Deck.coastal(layout,"harbor"))
    assert(Deck.coastal(layout,"general__rom_082d4b24"))
    local g={layout=layout,primary="harbor",x0=-1,x1=8,z0=-1,z1=6}
    function g:mid(x,z)
        if z==1 then return x==0 and 0x2cb or x==6 and 0x2cd or 0x290 end
        if z==2 then return x>=2 and x<=4 and 0x2c6+x or 0x298 end
        return z==4 and 0x2a5 or 0x282
    end
    function g:at(x,z) return {mid=self:mid(x,z)} end
    function g:sampleOr(_,x,z) return x,z end
    function g:contact() end
    function g:glow() end
    local tiles=0
    function g:stand(x,z)
        assert(x>=0 and x<7 and z>=2 and z<=3)
        tiles=tiles+1
    end
    local m=Mesh.new({getDimensions=function() return 256,256 end})
    assert(Quay.terminal(m,g) and tiles==14)
    local rail=false
    for _,v in ipairs(m.vertices) do
        assert(v[3]>=0 and v[3]<5,"terminal extended beyond room")
        if v[3]>4 and v[2]>.5 then rail=true end
    end
    local function front(x,y)
        local depth=-math.huge
        for i=1,#m.vertices,4 do
            local a,b=m.vertices[i],m.vertices[i+2]
            if a[3]==b[3] and a[1]<x and b[1]>x and a[2]>y and b[2]<y then
                depth=math.max(depth,a[3])
            end
        end
        assert(depth>0,"missing harbour wall face")
        return depth
    end
    local center=front(1.5,1.5)
    for _,x in ipairs({.5,6.5}) do
        assert(near((front(x,1.5)-center)*Mesh.indoorDepth,.5),"flat harbour corner")
    end
    assert(front(3.5,1.5)<center and front(2.84,1.5)>center,"door must sit behind its frame")
    assert(front(1.5,.6)>center,"flush harbour trim")
    assert(rail,"missing basin railing")
end

-- A playable roof twice the width of its city footprint should enlarge
-- the supporting shell only. Street tiles and instances share one origin.
do
    local texture={getDimensions=function() return 256,256 end}
    local m=Mesh.new(texture)
    local city={x0=0,z0=0,atlasRow=16,contacts={}}
    local view={width=12,back=2,link={front=10},field=city}
    local g={texture=texture,overlook=view}
    import("overlook").draw(m,g,function(street,field)
        field.hostBuilding={x=4,w=6,firstVertex=2,lastVertex=3,envelope={height=4,front=9,rear=5}}
        street.vertices={{7,0,9},{4,4,5},{10,4,9},{8,0,10}}
        field.instanceOrder={"tree"}
        field.instances={tree={{8,0,10,0,1,1.2,1,0,2}}}
    end)
    local a,b,c,d=unpack(m.vertices)
    assert(b[1]==0 and b[2]==0 and b[3]==view.back and c[1]==view.width and c[3]==view.link.front)
    assert(a[1]==6 and a[2]==-view.depth and a[3]==8 and d[1]-a[1]==1 and d[3]-a[3]==1)
    local tree=g.instances.tree[1]
    assert(tree[1]==d[1] and tree[2]==d[2] and tree[3]==d[3] and tree[5]==1 and tree[6]==1.2 and tree[7]==1)
end

local function stripes(x) return 1+x%8 end
local function room()
    local g={x0=0,x1=7,z0=0,z1=9,primary="test",sources={test={}},cells={},panel={}}
    function g.key(x,z) return z*16+x end
    function g:at(x,z) return self.cells[self.key(x,z)] end
    function g:blocked(x,z) return self:at(x,z).coll==7 end
    function g:mid(x,z) return self:at(x,z).mid end
    function g:behavior(x,z) return self:at(x,z).beh end
    function g.contact() end
    function g:put(x,z,coll,pixel,half)
        local k=self.key(x,z)
        local l,w=half or 0,half and 8 or 16
        local c={pair="test",mid=k,coll=coll,beh=0,extent={l=l,r=l+w,t=0,b=16,n=16*w,rect=true}}
        self.cells[k]=c
        self.sources.test[k]=pixel or stripes
        return c
    end
    return g
end

-- Both orientations of the live card-key gate must meet the office
-- coping. An open passage has no leaf, even when the adjoining wall stays.
do
    local shutters,partitions=import("shutters"),import("partitions")
    for _,side in ipairs({false,true}) do
        local g=room()
        g.primary,g.officeWall=Mesh.officePair,{0,0}
        function g:motif() return 0,0 end
        local start=side and 0x3c0 or 0x3b0
        for z=0,(side and 2 or 1) do for x=0,1 do
            g:put(x,z,7).mid=start+z*(side and 2 or 8)+x
        end end
        local m=Mesh.new({getDimensions=function() return 128,128 end})
        assert(shutters.fit(m,g,0,0,start,function() end))
        local top=0
        for _,v in ipairs(m.vertices) do top=math.max(top,v[2]) end
        local rail=side and .45/16 or 0
        assert(near(top,partitions.officeHeight+rail),"card-key gate below adjoining wall")
        if side then
            local faces,caps={},{}
            for _,v in ipairs(m.vertices) do
                local x,z=v[1]*16,v[3]*16-16
                if v[9]==21 then
                    assert(near(v[14]*128,8) and near(v[16]*128,30),"side leaf includes a cap or floor")
                    if near(x,13) or near(x,19) then
                        assert(v[6]*(x-16)>2.99,"side leaf faces inwards")
                        faces[math.floor(z/8)*2+(x>16 and 1 or 0)]=true
                    end
                elseif near(v[2],top) and v[7]>.99 then
                    assert(x>=14 and x<=18,"silver strip touches rail edge")
                    caps[math.floor(z/8)]=true
                end
            end
            for i=0,3 do
                assert(faces[2*i] and faces[2*i+1] and caps[i],"missing inset leaf or silver strip")
            end
        else
            local sheets,frames,caps={},{},{}
            local back=32-partitions.officeDepth*16
            for _,v in ipairs(m.vertices) do
                if v[9]>=0 then
                    local first,stop=v[14]*128,v[16]*128
                    assert(first>=4 and stop<=30,"floor sampled on gate")
                    if first<8 then
                        assert(stop<=8 and near(v[2],top),"silver cap folded onto gate face")
                        if first==5 then caps[v[13]*128]=true end
                    elseif first==8 then
                        local u=v[13]*128
                        assert(near(stop,30) and near(v[15]*128-u,8),"wrong card leaf cutout")
                        local key=u+(v[8]>0 and 0 or 1)
                        local z=v[3]*16
                        local inset=v[8]>0 and 32-z or z-back
                        assert(math.abs(v[8])>.99,"card leaf faces sideways")
                        if near(inset,1) then
                            local offset=v[4]*128-u
                            assert(near(offset,1) or near(offset,7),"inset samples a frame stripe")
                            sheets[key]=true
                        else
                            assert(near(inset,0),"card leaf faces inwards or leaves a gap")
                            frames[key]=true
                        end
                    end
                end
            end
            for u=0,24,8 do
                assert(caps[u] and sheets[u] and sheets[u+1],"missing cap or inset card-key panel")
                assert(frames[u] and frames[u+1],"missing raised frame on one face")
            end
        end
        g:put(1,1,0).mid=0x334
        assert(not shutters.fit(m,g,0,0,start,function() error("gate across open passage") end))
    end
end

-- Twin uprights extend the lid by two pixels. Keep the gap between
-- them and reject stripes whose outline ends at the panel seam.
do
    local g=room()
    local broken=false
    for z=1,2 do
        g:put(1,z,7,function(i,j)
            local y=(z-1)*16+j
            if broken and i==1 and y==16 then return 9 end
            i=i%8
            if y<4 then return 1 end
            if i==0 or i==7 then return y==4 and 2 or 3 end
            if y>=29 then return 5 end
            if i==1 or i==6 then return 4 end
            return y<6 and 1 or y==6 and 2 or 3
        end)
    end
    local cap={start=0,fold=4/16,height=28/16/Mesh.indoorRise,front=3}
    local m=Mesh.new({getDimensions=function() return 256,256 end})
    Cornice.ribs(m,g,1,1,cap)
    assert(#m.vertices==32)
    for i=1,32,16 do
        local a,b,c=m.vertices[i],m.vertices[i+1],m.vertices[i+2]
        assert(near(a[1],1+1/16+(i-1)/32) and near(b[1]-a[1],6/16))
        assert(a[2]==cap.height and a[3]==3 and near((c[3]-3)*Mesh.indoorDepth,2/16))
        assert(m.vertices[i+4][3]==c[3] and m.vertices[i+6][2]==0)
    end
    broken=true
    Cornice.ribs(m,g,1,1,cap)
    assert(#m.vertices==48,"broken outline should suppress only the damaged upright")
end

-- An outlined divider has six rows of lid artwork on otherwise
-- walkable floor. A broken end or a claimed panel must veto the run.
for _,variant in ipairs({"closed","open","claimed"}) do
    local g,paint=room(),{}
    for x=1,5 do
        for z=3,5 do
            g:put(x,z,z==3 and 0 or 7,function(i,j)
                local y=(z-4)*16+j
                if y< -6 then return 7 end
                if y==-6 and (x~=1 or i~=0) and (x~=5 or i~=15) then return 1 end
                if y==31 or x==1 and i==0 or x==5 and i==15 and (variant~="open" or y~=12) then return 1 end
                return y<4 and 2 or y<24 and 3 or 4
            end)
        end
        g:put(x,6,0)
    end
    if variant=="claimed" then paint[g.key(3,5)]=false end
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    local cap=g:at(1,4).wallCap
    if variant=="closed" then
        assert(cap and cap.start==-6/16 and cap.fold==10/16 and cap.front==6)
        assert(near(cap.height*Mesh.indoorRise,28/16) and near((6-cap.back)*Mesh.indoorDepth,10/16))
        for x=1,5 do
            assert(g:at(x,4).wallCap==cap and g:at(x,5).wallOwner==4)
            assert(g:at(x,3).floorTrim[1]==10/16 and not g:at(x,3).wallOwner)
        end
    else
        assert(not cap and not g:at(1,3).floorTrim)
    end
end

-- Staggered branches share the height of the spine, but each side
-- has to open its outline at a different source row.
do
    local g,paint=room(),{}
    g.primary="building__rom_082d4d7c"
    function g:pixel(_,mid) return mid==0x294 and 2 or 1 end
    for z=0,9 do
        for x=0,7 do g:put(x,z,0) end
    end
    g:put(3,0,7)
    for z=1,7 do g:put(3,z,7).mid=0x294 end
    g:put(3,8,7)
    for x,z in pairs({[1]=4,[2]=4,[4]=5,[5]=5,[7]=5}) do
        g:put(x,z,7).mid=0x294
        g:put(x,z+1,7)
    end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    import("gym").walls(m,g,paint,{base=42})
    assert(g.panel[g.key(3,0)]==0x283 and g.panel[g.key(3,1)]==0x28b)
    assert(paint[g.key(3,8)]==42 and paint[g.key(2,3)]==42)
    assert(not paint[g.key(6,5)] and not paint[g.key(6,6)],"filled shutter opening")
    for z=4,5 do
        local matches=0
        for _,v in ipairs(m.vertices) do
            if near(v[1],3.5) and near(v[2],19/16/Mesh.indoorRise)
                and near(v[3],z+2-1/Mesh.indoorDepth) and near(v[5],z-3/16) then
                matches=matches+1
            end
        end
        assert(matches>=2,"divider trim missed branch")
    end
end

-- An inset cap crosses both a stair opening and a return. A matching
-- wall across the aisle has furniture covering its entire baseboard.
do
    local g,paint=room(),{}
    local function cap(x,y)
        if y<5 then return x+9 end
        return y<13 and 1 or y==13 and 2 or 3
    end
    for _,x in ipairs({1,2,3,5,6}) do
        g:put(x,3,7,cap)
        g:put(x,4,7)
        g:put(x,5,x<5 and 0 or 7,function(_,y) return math.min(7,y+1) end)
        if x>=5 then
            paint[g.key(x,4)]={1,4}
            paint[g.key(x,5)]={2,6}
        end
    end
    -- Similar trim without a baseboard is not evidence of a wall.
    for x=1,3 do
        g:put(x,6,7,cap)
        g:put(x,7,7)
        g:put(x,8,0)
    end
    paint[g.key(2,3)]=false
    g:put(2,2,0)
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    local left,right=g:at(1,3).cornice,g:at(5,3).cornice
    assert(not g:at(2,6).cornice and not g:at(2,8).floorTrim)
    assert(left and right and left~=right and #left.lanes==6 and #right.lanes==4)
    assert(g:at(2,3).stairOpening and g:at(2,3).cornice==left)
    assert(g:at(3,4).wallOwner==3 and g:at(3,5).floorTrim[2]==.5)
    assert(right.lanes[1].skin[1]==1 and not g:at(5,5).floorTrim)
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    Cornice.draw(m,g)
    local ends={}
    for _,v in ipairs(m.vertices) do
        if math.abs(v[6])>.9 and v[1]>=5 and near(v[2],0) then
            assert(near(v[5],5) and v[4]>=1 and v[4]<2,"fixture ink on landing return")
            ends[v[1]]=true
        end
    end
    assert(ends[5] and ends[7])
    assert(near(m.vertices[1][5],3+5/16) and near(m.vertices[3][5],3+13/16))
end

-- The bottom strip of a kitchen stack can be walkable even though
-- its texture contains the cabinet doors. Keep the cap, door and
-- shadow behind that row and preserve the original texture samples.
for _,key in ipairs({"hutch","sink"}) do
    for _,coll in ipairs({0,7}) do
        local g=room()
        for x=1,6 do
            g:put(x,1,7)
            g:put(x,2,7)
            g:put(x,3,coll)
        end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        m.solids={}
        local row=coll==0 and 2 or 3
        function g:contact(_,z) assert(z>=row and z<row+1,"shadow left fixture row") end
        assert(import("domestic").fit(m,g,3,2,{key=key,w=2},{[1]=true},function() end))
        m:join()
        local front=0
        for _,v in ipairs(m.vertices) do front=math.max(front,v[3]) end
        assert(front>row+.7 and front<=row+1,key.." overlaps the approach")
        if key=="hutch" then
            -- The last row is floor shadow between the two feet.
            -- Keep the face at its original pitch above that gap.
            local lid,face=0,0
            for _,v in ipairs(m.vertices) do
                if v[9]==21 and near(v[13],3+1/16) and near(v[15],3+24/16) then
                    if near(v[14],1+12/16) and near(v[16],1+24/16) then lid=lid+1 end
                    if near(v[14],1+24/16) and near(v[16],1+39/16) then
                        assert(near(v[2]*Mesh.indoorRise+v[5],1+40/16))
                        face=face+1
                    end
                end
            end
            assert(lid==4 and face==4,"hutch lid or front sampled floor shadow")
        end
        Walls.plan(g,{},9)
        for x=1,6 do
            local head=g:at(x,1)
            assert((head.wallFront or 1+head.wallRows)==row,"split backing wall")
            assert(g:at(x,3).coll==coll,"fixture changed native collision")
        end
    end
end

-- Burgled house: ransacked storage. The hutch restores plain wallpaper but
-- lays its cracked wall columns back on the wall plane. A green case whose foot row is blocked
-- only by MB_BURGLARY debris stands on the same wall row as the fitted
-- hutch, so the shared run keeps one backing plane with no floor gap.
do
    local g=room()
    for x=1,6 do
        g:put(x,1,7)
        g:put(x,2,7)
        g:put(x,3,x>=5 and 7 or 0).beh=x>=5 and 0xa2 or 0
    end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m.solids={}
    local filled={}
    function g.sample() return 1,1 end
    assert(import("domestic").fit(m,g,1,2,{key="ransacked_hutch",w=2,wallpaper={1,2,3}},{},
        function(x,z) filled[g.key(x,z)]=true end))
    for x=1,2 do
        assert(g.panel[g.key(x,1)]==1 and g.panel[g.key(x,2)]==2,"ransacked hutch wallpaper")
        assert(filled[g.key(x,3)],"ransacked hutch foot floor")
    end
    -- The cracks beside the model return on the wall plane at wall height.
    local crack={}
    for _,v in ipairs(m.vertices) do
        local first=3-Walls.profile(2)*Mesh.indoorRise
        if near(v[13],2.5) and near(v[14],first) and near(v[15],3) and near(v[16],3) then
            crack[#crack+1]=v
            assert(math.abs(v[3]-2)<.01 and v[1]>=2.49 and v[1]<=3.01,"crack decal off the wall plane")
        end
    end
    local high=0
    for _,v in ipairs(crack) do high=math.max(high,v[2]) end
    assert(#crack>0 and math.abs(high-Walls.profile(2))<.01,"ransacked hutch lost the wall cracks")
    local Bookshelves=import("bookshelves")
    assert(Bookshelves.standing(g,5,2,2)==2,"burgled case left the wall row")
    g:at(5,3).beh=0
    assert(Bookshelves.standing(g,5,2,2)==3,"blocked foot moved an intact case")
    g:at(5,3).beh=0xa2
    Walls.plan(g,{},9)
    for x=1,6 do
        local head=g:at(x,1)
        assert((head.wallFront or 1+head.wallRows)==2,"ransacked storage split the backing wall")
    end
end

-- Interior bookcases may occupy either end of a partition. Carry the
-- same front through bare panels, but stop at a different wall run.
for _,left in ipairs({2,5}) do
    local g=room()
    for x=1,6 do
        local head=g:put(x,1,7)
        if x>=2 then head.crossWall=true end
        g:put(x,2,7)
        g:put(x,3,0)
    end
    assert(import("parts").wallRow(g,left,2,2)==2)
    Walls.plan(g,{},9)
    for x=2,6 do assert(g:at(x,1).wallFront==2,"stepped partition above bookcase") end
    assert(not g:at(1,1).wallFront,"fixture moved adjoining exterior wall")
end

-- A plain divider repeats the rear elevation across open floor. Leave
-- the passage and unrelated blocks with only a matching top alone.
do
    local g=room()
    for x=0,7 do
        for z=1,9 do g:put(x,z,0) end
        g:put(x,1,7).mid=71
        g:put(x,2,7).mid=72
        if x~=3 and x~=6 then
            g:put(x,5,7).mid=71
            g:put(x,6,7).mid=x==7 and 73 or 72
        end
    end
    Walls.plan(g,{},9)
    for x=0,7 do
        if x<3 or x==4 or x==5 then
            assert(g:at(x,5).wallRows==2 and g:at(x,6).wallOwner==5,"flat divider")
        else
            assert(not g:at(x,5).wallOwner and not g:at(x,6).wallOwner,"divider crossed passage or block")
        end
    end
end

-- A fitted cabinet breaks up the middle of a two-row divider with open
-- floor behind. Its bare neighbour must share the same vertical face.
for _,left in ipairs({1,2}) do
    local g=room()
    g.layout={width=8}
    for z=0,9 do
        for x=0,7 do g:put(x,z,0) end
    end
    for x=1,3 do
        g:put(x,3,7)
        g:put(x,4,7)
    end
    for x=left,left+1 do
        g:put(x,4,0x89)
        g.panel[g.key(x,3)],g.panel[g.key(x,4)]=1,2
    end
    import("parts").wallRow(g,left,4,2)
    import("partitions").plan(g,{},{})
    Walls.plan(g,{},9)
    for x=1,3 do assert(g:at(x,3).wallFront==4,"divider clips fitted cabinet") end
    assert(not g:at(4,3).wallFront,"divider extended into the aisle")
end

-- A five-row cap turns from both rails onto the sign and adjoining wall.
-- Without a shared crease the original divider profile must survive.
for _,fold in ipairs({5,6,false}) do
    local function panel(x,y)
        return fold and y>=fold and 20 or stripes(x)
    end
    local g=room()
    g.layout={width=8}
    for z=0,9 do
        for x=0,7 do g:put(x,z,0) end
    end
    for z=2,5 do
        g:put(3,z,7,stripes,0)
        g:put(4,z,7,stripes,8)
    end
    for x=3,4 do
        g:put(x,6,7,panel)
        g:put(x,7,7)
    end
    do
        local e=g:at(2,1).extent
        e.b,e.n=8,128
        g:put(2,2,7,panel)
        g:put(2,3,7)
    end
    -- At the other corner a control panel covers the lower row.
    for x=5,6 do
        local e=g:at(x,1).extent
        e.b,e.n=8,128
        g:put(x,2,7,panel)
        g:put(x,3,7)
    end
    g:at(5,2).artCrop={5,2,1,.75}
    g:at(5,3).stamp="console"
    g:at(6,2).object={wallpaper={g:mid(6,2),g:mid(6,3)}}
    local partitions,paint=import("partitions"),{[g.key(5,3)]={5,4}}
    partitions.plan(g,paint,{base=1})
    if fold then
        assert(g:at(5,2).crossWall and not g:at(5,2).artCrop,"open wall above console")
        for z=2,3 do assert(g.panel[g.key(5,z)]==g:mid(6,z),"lost console backing") end
    else assert(g:at(5,2).artCrop and not g:at(5,2).crossWall) end
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    for x=3,4 do
        local head=g:at(x,6)
        assert(head.crossWall and (head.wallCap~=nil)==(fold~=false))
    end
    if fold then
        local cap=g:at(3,6).wallCap
        assert(cap==g:at(4,6).wallCap and cap.fold==fold/16 and cap.height==g:at(2,2).wallCap.height)
        assert(near(cap.height*Mesh.indoorRise,2-fold/16))
        local m=Mesh.new({getDimensions=function() return 128,128 end},0,0)
        local rear=g:at(2,2).wallCap
        rear.front,rear.back=rear.front-.5,rear.back-.5
        g:at(2,2).wallFront,g:at(2,2).wallFloor=rear.front,{2,4}
        partitions.draw(m,g)
        local corner=m.vertices[1]
        assert(near(corner[3],rear.back) and near(m.vertices[3][3],rear.front),"corner missed recessed cap")
        assert(near(corner[5],2*m.sv) and near(m.vertices[3][5],(2+rear.fold)*m.sv),"outline through corner")
        local ends={}
        for _,v in ipairs(m.vertices) do
            if v[9]==Mesh.wallArt and near(v[3],cap.back) then
                assert(near(v[2],cap.height) and v[7]==1)
                ends[v[1]]=true
            end
        end
        assert(ends[3] and ends[3.5] and ends[4.5] and ends[5],"missing rail at sign")
    end
end

-- A container stack can cover the lower course below a divider lid.
-- The wall continues across it with the nearest bare panel as its face.
do
    local g=room()
    g.primary,g.layout="building__rom_082d4ecc",{width=8}
    function g:motif() return 0,0 end
    for z=0,9 do
        for x=0,7 do g:put(x,z,0) end
    end
    for x=1,5 do
        local e=g:at(x,1).extent
        e.b,e.n=8,128
        g:put(x,2,7).mid=0x289
        g:put(x,3,7).mid=x<3 and 0x291 or 0x292
    end
    g:at(3,3).mid,g:at(4,3).mid=0x310,0x311
    g:put(3,4,7).mid,g:put(4,4,7).mid=0x318,0x319
    local paint,plain,placed={},{base=1},0
    -- The container model needs LÖVE. Count its placements instead.
    local function place() placed=placed+1 end
    local Cargo=assert(loadfile("mods/papermon/cargo.lua"))({},function(name)
        return name=="instances" and {place=place} or import(name)
    end)
    Cargo.plan(g,paint,plain)
    assert(placed==1 and g:at(3,3).stamp=="containers" and paint[g.key(3,4)]~=nil)
    import("partitions").plan(g,paint,plain)
    for x=1,5 do assert(g:at(x,2).crossWall,"container cut the cross wall") end
    for x=3,4 do assert(paint[g.key(x,3)]==nil and not g.panel[g.key(x,2)]) end
    assert(g.panel[g.key(3,3)]==0x291 and g.panel[g.key(4,3)]==0x292,"container art on the wall face")
    assert(paint[g.key(3,4)]~=nil,"container front left the floor")
    Walls.plan(g,paint,9)
    for x=1,5 do
        assert(g:at(x,2).wallRows==2 and g:at(x,3).wallOwner==2 and g:at(x,2).wallFront==g:at(1,2).wallFront)
    end
end

-- Recognise the same five-row lid on both striped and plain panels.
-- Ignore the thin centre joint between panels when sampling a return.
for _,joint in ipairs({true,false}) do
    local g=room()
    local panel=import("architecture").officePanel
    local vent,rail=false,false
    g:put(2,2,7,function(x,y)
        if y==0 then return 3 end
        if y<5 then return 5 end
        if y==5 or (joint and x==8) then return 2 end
        if vent and y>=12 then return 6 end
        return 1
    end)
    local bottom=g:put(2,3,7,function(x,y)
        if rail and x==15 then return 2 end
        if y>=14 then return y end
        return joint and x==8 and 2 or 1
    end)
    assert(panel(g,2,2),"missing plain office return")
    vent=true
    assert(not panel(g,2,2),"vent on partition side")
    vent,rail=false,true
    assert(not panel(g,2,2),"rail on partition side")
    rail,bottom.coll=false,0
    assert(not panel(g,2,2),"floor as wall panel")
end

-- Two office rails can end at the same cross wall even when only
-- one returns around the corner. Keep the void between them open.
do
    local g=room()
    local partitions=import("partitions")
    local h=partitions.officeHeight
    g.officeWall,g.wallSkin={2,6},{2,6}
    local q={3,2,6,5,3,5}
    g.partitions={q}
    for x=3,4 do
        for z=2,5 do g:put(x,z,7,stripes,x==3 and 0 or 8) end
        g:put(x,6,7).crossWall=true
    end
    local last=g:at(3,5).extent
    last.b,last.n=8,64
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    partitions.draw(m,g)
    local sides,back={},8-partitions.officeDepth
    local recess=false
    for i=1,#m.vertices,4 do
        local a,c=m.vertices[i],m.vertices[i+2]
        if a[2]==h and c[2]==h then
            assert(a[9]==Mesh.wallArt and c[1]-a[1]==.5 and near(c[3],back),"fused office wall top")
            assert(a[4]==a[1]*m.su and c[4]==c[1]*m.su,"lost rail outline")
            sides[a[1]]=true
        elseif a[7]==1 and a[1]==3.5 and c[1]==4.5 then
            recess=a[2]<h and a[3]==q.top and near(c[3],back)
        end
    end
    assert(sides[3] and sides[4.5] and recess,"missing office wall separation")
end

-- A cross wall beside a gap raises the rail that it meets. The gap itself
-- is dark, but the outer rail of a room keeps its painted top.
for _,wide in ipairs({true,false}) do
    local g=room()
    local partitions=import("partitions")
    local X=wide and 5 or 4
    g.partitions={{3,0,6,X,3,wide and 5 or 3.5}}
    for z=0,6 do for x=3,X-1 do g:put(x,z,7) end end
    local side=g:put(2,2,7)
    side.crossWall,side.voidCap=true,true
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    local box,tops=m.box,0
    function m:box(a,b,color,...)
        if near(a[2],partitions.voidHeight) then
            assert(color==(wide and partitions.voidEdge or partitions.edge),"wrong colour on the rail top")
            tops=tops+1
        end
        return box(self,a,b,color,...)
    end
    partitions.draw(m,g)
    assert(tops>0,"rail below its cross wall")
end

-- An outside half-wall has a single strip. Use the facing corner
-- stamp at either end of the room and leave the missing half empty.
for _,left in ipairs({3,3.5}) do
    local g=room()
    local h=27/16/Mesh.indoorRise
    local q={3,1,6,4,left,left+.5}
    g.partitions={q}
    for z=1,7 do g:put(3,z,7) end
    local front=g:at(3,6)
    front.crossWall,front.wallCap=true,{height=h,front=8,back=7.6,fold=5/16}
    local side=g:put(left==3 and 2 or 4,1,7)
    side.wall,side.wallFloor,side.wallFront=true,{1,2},2.5
    side.wallCap={height=h,front=2.5,back=2.1,fold=5/16}
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    import("partitions").draw(m,g)
    assert(q.cap==front.wallCap and q.top==side.wallCap.back)
    assert(near(m.vertices[1][5],m.sv) and near(m.vertices[3][3],2.5),"missing half-wall corner")
    for _,v in ipairs(m.vertices) do
        assert(v[1]>=left and v[1]<=left+.5 and v[2]<=h,"overhanging half-wall")
    end
end

-- Batching must omit both the textured faces and the shared end faces.
do
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    m.solids={}
    for x=0,1 do m:box({x,0,0},{x+1,2,1},0xffffff,nil,{[5]=true,[6]=true}) end
    m:join()
    assert(#m.vertices==16,"only the two backs and outer ends should remain")
    for _,v in ipairs(m.vertices) do
        assert(v[7]==0 and v[8]<=0,"solid over the wall cap or wallpaper")
    end
end

-- A gold lid turns over two diagonal panels. Its top and bottom outlines
-- must agree on both sides, even with a walkable stamp above the windows.
for _,width in ipairs({6,8}) do
    local g,paint=room(),{}
    g.layout={width=width,height=9}
    for z=0,7 do
        for x=0,width-1 do
            local side=x==0 or x==width-1
            g:put(x,z,(side or z==1 or z==0 and x~=3) and 7 or 0,function(i,j)
                local u,v=x*16+i,z*16+j
                u=math.min(u,width*16-1-u)
                if u>=16 and v%24==7+math.max(0,24-u) then return 2 end
                return 1
            end)
        end
    end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    local k=g.key(width-2,2)
    local original=g.sources.test[k]
    g.sources.test[k]=stripes
    assert(not Walls.surround(m,g,paint) and not next(paint) and #m.vertices==0,"reject an unmatched foot")
    g.sources.test[k]=original
    assert(Walls.surround(m,g,paint) and m.kind==0)
    local v=m.vertices
    assert(near((2-v[1][3])*Mesh.indoorDepth,.5) and v[3][5]==.5,"fold eight rows onto the lid")
    assert(near(v[5][2]*Mesh.indoorRise,1.5) and v[5][5]==.5 and v[7][5]==2,"keep 24 rows upright")
    for _,dir in ipairs({1,-1}) do
        local inner=dir==1 and 1 or width-1
        local join,foot,finish=false,false,false
        for _,p in ipairs(v) do
            if p[1]==inner and p[9]==Mesh.wallArt then
                if p[3]==2.5 and p[2]==v[1][2] and p[7]==1 then join=true end
                if p[3]==2.5 and p[2]==0 and near(p[6],dir/math.sqrt(2)) then foot=true end
                if p[3]==8 and p[2]==v[1][2] and p[7]==1 then finish=true end
            end
        end
        assert(join and foot and finish,"join the lid, mitre and entrance at full height")
        local x=dir==1 and 1 or width-2
        local floor=g:at(x,2)
        assert(floor.wallCut[dir==1 and 1 or 2]==.5 and floor.wallDonor[1]==x and floor.wallDonor[2]==2.5)
    end
end

-- The portholes belong to one continuous face, even with a walkable
-- cell in the middle of the mural. Exercise more than one room width.
for _,width in ipairs({6,8}) do
    local g=room()
    g.primary,g.whole,g.layout="building__rom_082d4d1c",true,{width=width,height=6}
    g.sources[g.primary]=g.sources.test
    function g:sampleOr() return 0,0 end
    for z=0,4 do for x=0,width-1 do
        g:put(x,z,(z>=3 or z==1 and x==3) and 0 or 7).mid=0x2c1
    end end
    g.sources.test[0x2c1]={[7*16+8]=1,deck=true}
    local basin=assert(loadfile("mods/papermon/basins.lua"))({},function(name)
        if name=="art" or name=="mesh" then return import(name) end
    end)
    basin.lane=function() end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m.solids={}
    assert(basin.draw(m,g))
    local v=m.vertices
    local a,b,c=v[5],v[6],v[7]
    assert(a[1]==1.5 and b[1]==width-1.5 and a[4]==a[1] and b[4]==b[1],"stop wallpaper at the posts")
    assert(near((a[2]-c[2])*Mesh.indoorRise,c[5]-a[5]) and c[5]==3,"preserve porthole scale")
    assert(near((a[3]-v[1][3])*Mesh.indoorDepth,a[5]) and v[1][5]==0,"fold the full cap")
    for _,dir in ipairs({-1,1}) do
        local inner=dir<0 and 1 or width-1
        local panels,cap,post=0,false,false
        local lid,face,turn=false,false,false
        for i=9,#v,4 do
            local p,q,s=v[i],v[i+1],v[i+2]
            if p[1]==inner and p[6]==-dir then
                assert(p[2]==a[2] and s[2]==c[2] and p[5]==a[5] and s[5]==c[5],"align side stripes with the back")
                local span=(q[3]-p[3])*dir
                assert(math.min(p[3],q[3])>=3.5 and q[4]-p[4]==span,"keep the first bay clear of the post")
                panels=panels+span
            elseif p[7]==1 and (p[1]+q[1])/2==inner then
                lid=q[4]-p[4]==1 and p[2]==a[2] and p[3]==3 and s[3]==3.5 and p[5]==a[5] and s[5]==a[5]+.5
            elseif p[8]==1 and (p[1]+q[1])/2==inner-dir*.25 then
                face=p[3]==3.5 and p[2]==a[2] and s[2]==c[2] and p[5]==a[5]+.5 and s[5]==3.5
            elseif p[1]==inner-dir*.5 and p[6]==-dir then
                turn=math.min(p[3],q[3])==3 and math.max(p[3],q[3])==3.5 and p[5]==a[5]+.5 and s[5]==3.5
            elseif near((p[1]+q[1])/2,inner+dir*.25) then
                if p[7]==1 then cap=p[2]==a[2] and p[3]==3.5 and s[3]==5 end
                if p[8]==1 then post=p[3]==5 and p[2]==a[2] and s[2]==c[2] and q[4]-p[4]==.5 end
            end
        end
        assert(lid and face and turn,"fold both corner posts and include their feet")
        assert(panels==1.5 and cap and post,"full-height walls must reach both entrance posts")
    end
end

-- The pool's shadow row carries the support marks, not the walking tile.
do
    local g=room()
    g.originX,g.originZ=0,0
    function g:sampleOr(_,x,z) return x,z end
    function g:stand(x,z,h) self:at(x,z).support=h end
    local deps={water={tile=function() end},parts=import("parts"),mesh=Mesh,contour=import("contour")}
    local basin=assert(loadfile("mods/papermon/basins.lua"))({},function(name) return deps[name] end)
    local c=g:put(2,2,0)
    c.poolDeck=true
    local below=g:put(2,3,0x29)
    local pixel=1/(16*Mesh.indoorRise)
    for id,offset in pairs({[0x2bd]=4,[0x2bb]=12,[0x2c7]=12,[0x2bc]=false}) do
        below.mid=id
        local m=Mesh.new({getDimensions=function() return 128,128 end})
        basin.lane(m,g,2,2,c)
        local top,base,foot=0,math.huge,false
        for _,v in ipairs(m.vertices) do
            top=math.max(top,v[2])
            if v[9]==21 then base=math.min(base,v[2]) end
            if v[2]<0 then
                assert(offset and math.abs(v[1]-2-offset/16)<3/16,"post on the wrong half of the span")
                foot=true
            end
        end
        assert(near(top,8*pixel) and near(c.support,top) and near(base,5*pixel),"keep feet and trim at native height")
        assert(foot==(offset~=false),"match the painted supports")
    end
    below.mid,below.coll,below.doorRug,below.poolTile=0x2c9,7,{},true
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    m.solids={}
    basin.lane(m,g,2,2,c)
    local seam=false
    for _,v in ipairs(m.vertices) do
        if v[3]==3 and v[9]==0 then
            assert(near(v[2],c.support),"deck corner below the tiled landing")
            seam=true
        end
        assert(v[9]~=21 or v[8]<.1,"raised trim across the exit")
    end
    assert(seam and #m.solids==0,"continuous deck at the tiled landing")
end

-- The two Cable Club floor emblems share three rows of six source tiles.
do
    local g=room()
    g.primary,g.layout="network",{width=8,height=5}
    function g:sample() return 0,0 end
    for z=0,4 do
        for x=0,7 do
            local c=g:put(x,z,0)
            c.mid=z>=2 and x>=1 and x<=6 and 0x368+(z-2)*8+x-1 or 0x281
        end
    end
    g:at(0,0).mid,g:at(7,0).mid=0x2a0,0x2a6
    local function venue(_,_,plan)
        for z=2,4 do for x=0,7 do
            assert(plan.cells[g.key(x,z)].original==(x>=1 and x<=6),"incomplete Cable Club floor emblem")
        end end
    end
    local deps={shell={venue=venue},clinic={populate=function() end}}
    local venues=assert(loadfile("mods/papermon/venues.lua"))({},function(name) return deps[name] or import(name) end)
    assert(venues.draw({},g))
    g.catalogue={{key="club_terminal",x=2,z=1,w=3}}
    deps.shell.venue=function(_,_,plan)
        assert(not plan.cells[g.key(4,2)] and plan.cells[g.key(5,2)].original)
    end
    local strips={}
    local function floor(_,x,z,w,d,y,u,v)
        assert(x==4 and w==1 and d==.5 and y==0)
        strips[z]={u,v}
    end
    assert(venues.draw({floor=floor},g))
    assert(strips[2][1]==0 and strips[2][2]==0 and strips[2.5][1]==4 and strips[2.5][2]==2.5)
end

do
    local g=room()
    local base,hidden,prop={extent={n=256}},{},{}
    for i=0,255 do
        base[i]=i%3+1
        hidden[i],prop[i]=base[i],base[i]
    end
    for _,i in ipairs({17,30,209,222}) do hidden[i],prop[i]=4,4 end
    prop[128]=4
    local donor=g:put(1,1,0,base)
    local barrier=g:put(2,2,7,hidden)
    local object=g:put(3,2,7,prop)
    local post={}
    for i=0,255 do post[i]=7 end
    local endPost=g:put(4,2,7,post)
    g:put(3,1,0).beh=0x67
    local paint={}
    local _,masked=Flooring.new(g,{}, {[donor.mid]=12},paint)
    local pieces=import("relief").components(g,paint,9,masked)
    assert(paint[barrier.mid] and not pieces[barrier.mid] and barrier.coll==7,"do not reveal a hidden barrier")
    assert(pieces[object.mid].height<.2,"keep the warp visible behind a solid divider")
    assert(pieces[object.mid].height==pieces[endPost.mid].height,"keep adjoining patterns level")
end

do
    local g=room()
    g.layout,g.z1={width=8},3
    for x=0,7 do
        local e=g:put(x,0,7).extent
        e.t,e.n=8,128
        g:put(x,1,7)
        g:put(x,2,7)
        g:put(x,3,0)
    end
    import("partitions").plan(g,{},{})
    assert(g:at(3,0).elevation==3 and g:at(3,0).headerInset==.5,"keep the rail on the back panel")
end

-- A fitted terminal brings a two-course wall back one row. The end
-- half-lanes still turn forward if the lid and the skirting agree.
for _,broken in ipairs({false,true}) do
    local g,paint=room(),{}
    for x=1,6 do
        for z=1,3 do
            g:put(x,z,z==3 and 0 or 7,function(i,j)
                local offset=(x==1 and i<8 or x==6 and i>=8) and 8 or 0
                local row=(z-1)*16+j-offset
                if broken and offset>0 and row==27 then return 42 end
                if row<4 then return 1 end
                if row<24 then return 2 end
                return row<32 and row or 3
            end)
        end
    end
    g:at(4,1).fixtureRow=2
    paint[g.key(1,3)]={3,3}
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    for _,x in ipairs({1,6}) do
        local head=g:at(x,1)
        local side=x==1 and -1 or 1
        local cap=assert(head.wallCap)
        assert(cap.front==2)
        if broken then
            assert(not head.cornerPost and not g:at(x,3).wallCut)
        else
            assert(head.cornerPost==side)
            if x==1 then assert(not g:at(x,3).wallCut,"overwrote the furniture floor")
            else assert(g:at(x,3).wallCut[2]==.5 and g:at(x,3).postDonor[1]==5.5) end
            local m=Mesh.new({getDimensions=function() return 16,16 end})
            Cornice.fittedPost(m,x,1,cap,side)
            local v=m.vertices
            assert(#v==16 and near((v[3][3]-cap.front)*Mesh.indoorDepth,.5))
            assert(v[3][5]==1.75 and v[7][5]==3.5 and v[7][2]==0 and v[7][8]==1)
            assert(v[9][6]==-1 and v[13][6]==1)
        end
    end
end

-- Three courses across the back, with matching half-width posts
-- printed across the ends of the side strips and onto the floor.
for _,broken in ipairs({false,true}) do
    local g=room()
    g.layout,g.x0,g.x1,g.z0={width=8},-1,8,-1
    for z=-1,9 do
        for x=-1,8 do g:put(x,z,255).void=true end
    end
    for x=0,7 do
        local offset=x==0 and 8 or x==7 and 0 or nil
        for z=0,offset and 8 or 3 do
            local function pixel(i,j)
                if z==0 then return j<7 and 1 or 2 end
                if z==6 then return j<8 and 1 or 2 end
                if broken and x==7 and z==8 and j==15 then return 99 end
                -- Paired stripes leave one column pair for the side faces.
                return 1+math.floor(i/2)%4
            end
            g:put(x,z,(z==1 and x==3 or z==3 and not offset) and 0 or 7,pixel,offset)
        end
    end
    for z=0,2 do g:at(3,z).mid=g:mid(2,z) end
    import("partitions").plan(g,{},{})
    Walls.plan(g,{},9)
    Cornice.plan(g,{},9)
    local cap=g:at(2,0).wallCap
    if broken then
        assert(not cap and not g:at(1,3).wallCut,"unmatched post altered the room")
    else
        assert(cap.fold==7/16 and cap.left==.5 and cap.right==7.5)
        assert(g:at(1,3).wallCut[1]==.5 and g:at(6,3).wallCut[2]==.5)
        local floor={}
        function floor:floor(x,_,_,_,_,u,v)
            if x==1 and not self.sample then self.sample={u,v} end
        end
        Flooring.underWall(floor,1,3,g:at(1,3),{4,5})
        assert(floor.sample[1]==4 and floor.sample[2]==5,"restored the painted shadow below the post")
        floor.sample=nil
        Flooring.underWall(floor,1,3,g:at(1,3))
        assert(floor.sample[1]==1.5 and floor.sample[2]==3,"missing adjacent floor fallback")
        assert(#g.sideWalls==2)
        for _,q in ipairs(g.sideWalls) do
            assert(q.back==cap.front and q.height==cap.height and q.post==6.5 and q.front==9)
            assert(g:at(q.x,8).sideWall==q)
        end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        Walls.draw(m,g)
        local v=m.vertices
        assert(#v==64 and v[11][5]==6.5 and v[15][5]==9,"upright entrance post UVs")
        for _,i in ipairs({0,#v/2}) do
            local nose=cap.front+.5/Mesh.indoorDepth
            local lid,face,flank=v[i+3],v[i+17],v[i+21]
            assert(near(lid[3],nose) and face[3]==lid[3] and lid[5]==15/16 and face[5]==lid[5])
            assert(v[i+19][5]==3.5 and v[i+19][2]==0,"post foot must stand above the floor")
            assert(flank[1]==(i==0 and 1.5 or 6.5) and flank[6]==(i==0 and 1 or -1))
            assert(near(math.abs(flank[3]-v[i+22][3]),nose-cap.front),"corner must project in plan")
            -- One stretched column pair, never a stripe per row of depth.
            local a,b=v[i+29],v[i+30]
            assert(a[1]==(i==0 and 1 or 7) and near(math.abs(a[3]-b[3]),9-nose),"inner face spans the aisle")
            assert(math.min(a[4],b[4])==2 and near(math.abs(a[4]-b[4]),2/16) and a[5]==cap.fold,"banded inner face")
        end
        assert(g:at(1,0).cornerPost==-1 and g:at(6,0).cornerPost==1)
    end
end

-- Both thin returns use the outline as part of their width. A gap
-- in the seam must leave the interrupted edge unclaimed.
for _,broken in ipairs({false,true}) do
    local g,paint=room(),{}
    local ink=function(x,y) return broken and y==0 and 81 or stripes(x) end
    for _,x in ipairs({1,6}) do
        for z=1,3 do
            local e=g:put(x,z,7,z==3 and ink or stripes).extent
            e.l,e.r,e.n=x==1 and 9 or 0,x==1 and 16 or 7,112
        end
        for i=x==1 and 0 or 5,x==1 and 2 or 7 do
            g:put(i,4,7,function(u,v)
                if v<5 then return stripes(u) end
                return v<13 and 10 or v==13 and 11 or 12
            end)
            g:put(i,5,7)
            g:put(i,6,0,function(_,v) return v+1 end)
        end
    end
    for x=2,5 do
        g:put(x,1,7,function(_,v) return v<5 and 10 or 11 end)
        g:put(x,2,7)
    end
    g:at(5,4).stairFront={5,6}
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    assert(#g.sideWalls==(broken and 0 or 2))
    local cap=assert(g:at(2,1).wallCap)
    assert(cap==g:at(5,1).wallCap and cap.fold==5/16)
    if broken then
        assert(cap.left==1+9/16 and cap.right==6+7/16,"interrupted edge lost its rear cap")
        for _,x in ipairs({1,6}) do
            assert(g:at(x,1).wallCap==cap and g:at(x,2).wallOwner==1)
        end
    else
        assert(cap.left==2 and cap.right==6,"rear wall not closed at landing returns")
    end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    Walls.draw(m,g)
    for _,q in ipairs(g.sideWalls) do
        local landing=g:at(q.x,4).cornice
        assert(near(landing.front-landing.back,3-q.back),"landing trim covers stairwell")
        assert(near(landing.height-landing.lift,19/16/Mesh.indoorRise))
        if q.x==6 then
            assert(landing.lift==0 and cap.height>landing.height,"return hides the steps")
        else
            assert(landing.height==cap.height,"level landing changed height")
        end
        -- The lid must touch the rear cap across its full thickness
        -- and end flush with the front wall, with no exposed end face.
        local rear,turn,front=0,0,0
        for _,v in ipairs(m.vertices) do
            if v[1]==q.l or v[1]==q.r then
                if near(v[3],landing.back) then
                    assert(v[2]<=landing.height,"wall projects above the landing")
                    if v[9]==Mesh.wallArt and v[2]==landing.height then front=front+1 end
                elseif v[9]==Mesh.wallArt then
                    assert(v[2]==cap.height,"rear corner dropped below the lid")
                    if near(v[3],cap.back) then rear=rear+1 end
                    if near(v[3],cap.front) then turn=turn+1 end
                end
            end
        end
        assert(rear==2 and front==2 and (q.x~=6 or turn==4),"disconnected wall trim")
        for i=0,1 do
            local x=q.x+i*q.dx
            assert(g:at(x,4).stairOpening and paint[g.key(x,5)]==false,"floor extends outside the corner")
        end
        assert(not g:at(q.x-q.dx,4).stairOpening and paint[g.key(q.x-q.dx,5)]~=false,"lost inside floor")
        assert(q.r-q.l==7/16 and q.front==g:at(q.x,4).cornice.back)
        assert(g:at(q.x,3).sideWall==q and q.back<q.front)
        for j=q.z,q.stop-1 do
            local c=g:at(q.x,j)
            assert(c.sideWall==q and not (c.wallOwner or c.wallRows or c.wallCap or c.wallFront),"landing strip counted twice")
        end
    end
end

local function corner(dx)
    local g=room()
    for z=1,2 do
        g:put(3,z,7,stripes,dx==1 and 0 or 8)
        g:put(3-dx,z,7)
        g:put(3,z+2,7)
        g:put(3+dx,z+2,7)
    end
    return g
end
for dx=-1,1,2 do
    local g=corner(dx)
    Walls.plan(g,{},9)
    local q=g.sideWalls[1]
    assert(#g.sideWalls==1 and q.turn and q.dx==dx and q.stop==3,"mirrored two-row return")
    assert(g:at(3,1).sideWall==q and g:at(3,2).sideWall==q)
    assert(g:at(3,3).wallTurn==q and g:at(3,4).wallFoot==q,"return owns both full stamps")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m.solids={}
    Walls.draw(m,g)
    local body=m.solids[1]
    assert(body.lo[1]==(dx==1 and 3 or 3.5) and body.hi[1]==body.lo[1]+.5)
    assert(near(body.lo[3],3-.51) and near(body.hi[3],5-.51),"join both rear faces")
    assert(m.vertices[1][6]==-dx,"inward side-wall normal")
    assert(m.vertices[1][5]==3 and m.vertices[3][5]==5,"sample the full return")
end
for _,damage in ipairs({
    function(g) g.sources.test[g.key(3,2)]=function(x,z) return z==0 and x==2 and 99 or stripes(x) end end,
    function(g) g:at(3,3).swept=true end,
    function(g) g.panel[g.key(3,4)]=1 end,
    function(g,paint) paint[g.key(3,2)]=false end
}) do
    local g,paint=corner(1),{}
    damage(g,paint)
    Walls.plan(g,paint,9)
    assert(#g.sideWalls==0 and not g:at(3,1).sideWall and not g:at(3,3).wallTurn,"broken seam or prior claim")
end

-- Descending house stairs cut the floor only inside the well. Recover
-- the floor under both sets of front posts from the clean donor tile.
for back=2,3 do
    local g,paint=room(),{}
    g.primary="player_house"
    for x=1,3 do
        for z=back-1,4 do g:put(x,z,7) end
    end
    local warp=g:at(3,3)
    warp.coll,warp.beh=0x72,0x6f
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,3,3,warp,paint,{base={5,6}}))
    if back==2 then
        Walls.plan(g,paint,9)
        for x=1,2 do
            assert(g:at(x,1).wallFront==back,"stair return must meet the wall")
            assert(paint[g.key(x,2)]==false and paint[g.key(x,3)]==false)
            assert(paint[g.key(x,4)]==false,"cut the floor beneath the extended flight")
        end
    end
    local floor,frame,cap=0,{},{}
    local extra=back==2 and 18 or 0
    local offset=back==2 and 0 or -5.5
    local first,last=math.huge,-math.huge
    local left,right=math.huge,-math.huge
    local treadBack,treadFront=math.huge,-math.huge
    for _,v in ipairs(m.vertices) do
        local x,y,z=(v[1]-1)*16,v[2]*16,(v[3]-back)*16
        if v[9]~=5 then z=z-offset end
        if v[9]==5 and z<0 then
            assert(back==3 and z>=-16 and z<=offset and near(v[5],7+z/16))
        elseif v[9]==5 then
            assert(y==0 and z>=25.5+extra+offset and z<=32+(3-back)*16 and v[4]>=5 and v[4]<=6 and near(v[5],5+z/16-(3-back)))
            floor=floor+1
        elseif x>32 then
            first,last=math.min(first,z),math.max(last,z)
            left,right=math.min(left,x),math.max(right,x)
        elseif x>28.5 and near(y,-.9) and v[7]>.99 then
            treadBack,treadFront=math.min(treadBack,z),math.max(treadFront,z)
        elseif v[7]>.99 and y>8 then
            local surface=v[10]<.4 and frame or cap
            surface[x.."/"..z]=true
        end
    end
    assert(floor==8,"missing stair apron")
    local warpX,warpZ=(3.5-1)*16,(3.5-back)*16
    assert(near((left+right)/2,warpX) and near((first+last)/2+offset,warpZ),"rug must centre on the warp")
    assert(near((treadBack+treadFront)/2+offset,warpZ),"top step must centre on the warp")
    assert(frame["0/0"] and frame["32/"..(30.5+extra)] and cap["1/1"] and cap["31/"..(29.3+extra)],"missing handrail outline")
end

-- Check the actual landing tread in both directions. Two consecutive
-- warp rows share one flight, centred between the two approach lanes.
-- A deep room keeps the full flight. At an open edge the descending
-- flight bevels its buried ends, so only require most of the width.
for behavior=0x6c,0x6f do
    for rows=1,2 do
    for _,deep in ipairs({true,false}) do
        local g,paint=room(),{}
        for x=1,5 do
            for z=2,deep and 5 or 4 do g:put(x,z,7) end
        end
        for z=3,2+rows do
            local c=g:at(3,z)
            c.coll,c.beh=0x72,behavior
        end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        local plain={base={5,6}}
        assert(Stairs.place(m,g,3,3,g:at(3,3),paint,plain))
        local level=behavior>=0x6e and -4*.462 or 3.6*.54
        local second=behavior>=0x6e and -8*.462 or 7.6*.54
        local first,last=math.huge,-math.huge
        local rear,front=math.huge,-math.huge
        for _,v in ipairs(m.vertices) do
            if v[7]>.99 and near(v[2]*16,level) then
                first,last=math.min(first,v[3]),math.max(last,v[3])
            elseif v[7]>.99 and near(v[2]*16,second) then
                rear,front=math.min(rear,v[3]),math.max(front,v[3])
            end
        end
        -- Two warp rows share both lanes, so that flight starts later. An
        -- open well keeps the 28 rows of its painted opening.
        local width=(front-rear)*16
        if deep or behavior<0x6e then
            local full=rows==2 and 27 or behavior>=0x6e and 28 or 28.2
            assert(near(width,full),"centred entry narrowed the rest of the flight")
        else
            assert(width>=25,"bevel removed too much of the open flight")
        end
        -- Every flight shares its centre with the live walking lane(s).
        local centre=6+rows
        assert(near(first+last,centre),"landing tread missed the stair warp")
        if rows==2 then
            local count=#m.vertices
            assert(Stairs.place(m,g,3,4,g:at(3,4),paint,plain) and #m.vertices==count)
        end
    end
    end
end

-- Only a well with a second painted cap gets a rail across the back.
for _,right in ipairs({true,false}) do
    for _,rear in ipairs({true,false}) do
        local g,paint=room(),{}
        for x=1,5 do
            for z=2,5 do
                g:put(x,z,7,function(i,j)
                    if z==4 and (j==7 or j==8) then return 0xeeee00 end
                    if rear and z==2 and (j==9 or j==10) then return 0xeeee00 end
                    return 0x555566
                end)
            end
        end
        local warp=g:at(3,3)
        warp.coll,warp.beh=0x72,right and 0x6e or 0x6f
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        assert(Stairs.place(m,g,3,3,warp,paint,{base={1,2}}))
        local side,across=false,false
        for _,v in ipairs(m.vertices) do
            if v[2]*16>1 and v[3]<3 then
                local x=(v[1]-(right and 4 or 1))*16
                if (right and x or 32-x)>=29 then side=true else across=true end
            end
        end
        assert(side and across==rear,"painted stairwell return differs from the sprite")
    end
end

-- An open well straddles the warp like its painted frame. The row behind
-- keeps half its floor, solid objects there get no rear rail, and the
-- frame's spill beside the warp gives way to the floor beyond it.
for _,spill in ipairs({true,false}) do
    local g,paint=room(),{}
    local function floor(i,j) return (i+2*j)%5==0 and 2 or 3 end
    local function edge(i,j) return i>=12 and 9 or floor(i,j) end
    local plain={base={1,3}}
    for x=1,5 do
        for z=1,5 do
            local c=g:put(x,z,(x>=3 and x<=4 and z<=4) and 7 or 0,
                x==2 and (z==2 or z==5) and spill and edge or floor)
            if c.coll==0 then plain[c.mid]={x,z} end
        end
    end
    local warp=g:at(2,3)
    warp.coll,warp.beh=0x72,0x6e
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,2,3,warp,paint,plain))
    for _,z in ipairs({2,5}) do
        local want=spill and plain[g.key(1,z)] or nil
        assert(paint[g.key(2,z)]==want,"frame spill beside the warp")
    end
    assert(paint[g.key(3,2)]==false and paint[g.key(4,2)]==false)
    local first,last,behind=math.huge,-math.huge,-math.huge
    for _,v in ipairs(m.vertices) do
        local z=(v[3]-3)*16
        if v[9]==5 and v[1]>=3 and v[1]<=5 and v[3]<3 then behind=math.max(behind,v[3])
        elseif v[7]>.99 and near(v[2]*16,-4*.462) then first,last=math.min(first,z),math.max(last,z)
        elseif v[2]*16>1 and z< -6.5 then
            assert(v[1]>=3+30/16,"rear rail cut through the objects behind the well")
        end
    end
    assert(near(behind,2.5),"missing half row of floor behind the well")
    assert(near(first,-6) and near(last,22),"open well tread must centre on the warp at full depth")
end

-- The half facing away from the flight can match two donors exactly.
-- Reject the one with a painted rail immediately below the warp.
do
    local g,paint=room(),{}
    local function floor() return 19 end
    for i=1,5 do
        for z=1,5 do g:put(i,z,(i==3 or i==4) and z<=4 and 7 or 0,floor) end
    end
    g:put(2,4,0,function(u) return u<8 and 19 or 9 end)
    local warp=g:at(2,3)
    warp.coll,warp.beh=0x72,0x6e
    local clean={5,4}
    local plain={base={1,5},[g.key(2,4)]={2,4},[g.key(5,4)]=clean}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,2,3,warp,paint,plain))
    assert(paint[g.key(2,3)]==clean,"painted rail copied onto landing")
end

-- Clean floor beside a flight stays as it is. Half of a door mat matches
-- its exposed side exactly, so a donor search would copy the other half.
-- The floor may continue past the flight or meet an object there.
for _,right in ipairs({true,false}) do
    for _,object in ipairs({true,false}) do
        local g,paint=room(),{}
        local function floor(i,j) return (i+2*j)%5+1 end
        local x,beyond=right and 2 or 5,right and 1 or 6
        local left=3
        for i=1,6 do
            for z=1,5 do
                g:put(i,z,(i==left or i==left+1) and z<=4 and 7 or 0,floor)
            end
        end
        local clean,mat=g.key(x,4),g.key(beyond,1)
        g:put(beyond,1,0,function(i,j)
            if right and i>=11 or not right and i<5 then return 0xce5242 end
            return floor(i,j)
        end)
        g:at(x,5).mid=clean
        for z=4,5 do
            if object then g:put(beyond,z,7,function() return 0x8d73bd end)
            else g:at(beyond,z).mid=clean end
        end
        local warp=g:at(x,3)
        warp.coll,warp.beh=0x72,right and 0x6c or 0x6d
        local own={x,4}
        local plain={[clean]=own,[mat]={beyond,1}}
        plain.base=object and own or {beyond,1}
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        assert(Stairs.place(m,g,x,3,warp,paint,plain))
        assert(paint[g.key(x,4)]==own,"door mat copied beside the stairs")
        local below=paint[g.key(x,5)]
        assert(below==nil or below==own,"door mat copied below the stairs")
    end
end

-- The open rows below a rising flight can belong to a stripe on the
-- approach or to the kerb in front, instead of the room's main floor.
-- Without a match of its own, the far tile continues the near one.
for _,right in ipairs({true,false}) do
    for _,kerb in ipairs({true,false}) do
        local g,paint=room(),{}
        local dir=right and 1 or -1
        local x=right and 2 or 5
        local near,far=x+dir,x+2*dir
        local function floor(i,j) return (i+2*j)%5+1 end
        local function stripe(_,j) return j>7 and 0x528b94 or 0x948b5a end
        local function edge(i,j) return (right and i>11 or not right and i<4) and 0xaca46a or floor(i,j) end
        local function framed(art)
            return function(i,j) return j<13 and 0x7b7b7b or art and art(i,j) or 0x52526a end
        end
        for i=1,6 do for z=1,5 do g:put(i,z,0,floor) end end
        for _,i in ipairs({near,far}) do
            for z=2,4 do g:put(i,z,7,framed()) end
        end
        g:put(near,4,7,framed(stripe))
        if kerb then g:put(far,4,7,framed(edge)); g:put(far,5,0,edge) end
        g:put(x,4,0,stripe)
        g:at(x-dir,4).mid=g.key(x,4)
        local warp=g:at(x,3)
        warp.coll,warp.beh=0x72,right and 0x6c or 0x6d
        local base,line,front={x-dir,5},{x,4},{far,5}
        local plain={base=base,[g.key(x-dir,5)]=base,[g.key(x,4)]=line,[g.key(far,5)]=front}
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        assert(Stairs.place(m,g,x,3,warp,paint,plain))
        assert(paint[g.key(near,4)]==line,"stripe stopped at the foot of the stairs")
        assert(paint[g.key(far,4)]==(kerb and front or line),"floor under the far end of the stairs")
    end
end

-- A native sill wraps over the edge with no gap or double-painted
-- floor. Move only the frame shadow, preserving any detail below it.
for _,x in ipairs({2,5}) do
    local g,paint=room(),{}
    local function floor(i,j) return (i+2*j)%5+1 end
    local function rim(_,j)
        if j==6 or j==11 or j==15 then return 13 end
        return (j==7 or j==8) and 15 or 17
    end
    for i=1,6 do
        for z=2,5 do g:put(i,z,0,floor) end
    end
    for i=3,4 do
        g:put(i,2,7)
        g:put(i,3,7)
        g:put(i,4,7,rim)
        g:put(i,5,0,function(u,v)
            if v<3 or i==4 and v==9 and u==3 then return 99 end
            return floor(u,v)
        end)
    end
    local warp=g:at(x,3)
    warp.coll,warp.beh=0x72,x==2 and 0x6e or 0x6f
    local donor={1,3}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,x,3,warp,paint,{base=donor,[g.key(1,3)]=donor}))
    assert(Stairs.supportDepth(g,3,2)==.5 and Stairs.supportDepth(g,4,2)==.5)
    assert(Stairs.supportDepth(g,x,2)==1 and Stairs.supportDepth(g,3,3)==1)
    assert(paint[g.key(3,5)]==donor and not paint[g.key(4,5)],"cleared more than the rim shadow")
    local front=3+(22+4/Mesh.indoorDepth)/16
    local cap,face,edge,join=false,false,-math.huge,math.huge
    for _,v in ipairs(m.vertices) do
        if v[9]==21 then
            cap=cap or near(v[14],3+22/16) and near(v[16],3+26/16)
            face=face or near(v[14],3+26/16) and near(v[16],5)
            edge=math.max(edge,v[3])
        elseif v[9]==5 and v[3]>=4 then join=math.min(join,v[3]) end
        assert(v[2]<=0 or v[3]>=2.5,"well extends into the markers")
    end
    assert(cap and face and near(edge,front) and near(join,front),"sill and floor must share an edge")
end

-- A stair behind a divider shares its floor with the warp. The front
-- wall replaces the extra guard only if the lid spans both columns.
for _,broken in ipairs({false,true}) do
    local g,paint=room(),{}
    local function carpet() return 19 end
    if broken then
        -- A walkable half-row behind the wall marks a divider.
        g.layout={width=8}
        for i=0,7 do
            for z=0,9 do g:put(i,z,0).void=true end
        end
        for i=1,5 do
            local strip=g:put(i,0,0).extent
            strip.b,strip.n=8,128
        end
    end
    for i=1,5 do
        for z=1,5 do g:put(i,z,z<=2 and 7 or 0,carpet) end
    end
    for i=3,4 do
        g:put(i,3,7)
        g:put(i,4,7,function(u,v)
            if broken and i==4 and u==12 and v==9 then return 99 end
            return v<13 and 10 or v==13 and 11 or 12
        end)
    end
    local warp=g:at(2,3)
    warp.coll,warp.beh=0x72,0x6e
    local donor={1,3}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,2,3,warp,paint,{base={5,4},[g.key(1,3)]=donor}))
    local guard=false
    for _,v in ipairs(m.vertices) do
        if v[1]<4 and v[2]>.2 and v[3]>4 then guard=true end
    end
    assert(guard==broken,"front rail crossed the landing wall")
    if broken then import("partitions").plan(g,paint,{base=donor}) end
    Walls.plan(g,paint,9)
    for i=1,5 do
        local head=g:at(i,1)
        assert(not head.voidCap and (not broken or head.crossWall),"divider lid split at stair")
        assert(head.wallFloor==donor,"landing floor split behind the warp")
        assert(head.wallFront==2.5 and not head.fixtureInset,"split skirting at stair landing")
    end
    for i=3,4 do
        assert((g:at(i,4).stairFront==donor)==not broken,"unmatched landing material")
    end
end

-- A highlighted cap can span the last row of the painted steps and
-- the bottom of the warp itself. Rebuild the whole span as one wall.
do
    local g,paint=room(),{}
    local function cap(_,v)
        if v==3 or v==4 then return v end
        return v<14 and 10 or v==14 and 11 or 12
    end
    for i=1,5 do
        for z=1,6 do g:put(i,z,z<=2 and 7 or 0) end
        if i>=3 then g:put(i,3,7) end
        if i<=4 then
            g:put(i,4,7,cap)
            g:put(i,5,7,function() return 12 end)
        end
    end
    local warp=g:at(2,3)
    warp.coll,warp.beh=0x72,0x6e
    g:at(3,1).mid=g:mid(2,1)
    g:at(3,2).object={source="behavior",label="Window"}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,2,3,warp,paint,{base={5,4}}))
    assert(not g.panel[g.key(3,2)],"lost a window behind the steps")
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    local run=g:at(1,4).cornice
    for i=1,4 do
        assert(run and run.stairs and run.fold==14 and g:at(i,4).cornice==run,"split highlighted divider")
    end
end

-- The gate flight paints onto the landing and above the high end of
-- the rear rail. Leave the two adjacent floor cells untouched.
do
    local g,paint=room(),{}
    local floor={5,6}
    for x=1,3 do
        for z=1,4 do g:put(x,z,z>=3 and 7 or 0) end
    end
    local warp=g:at(1,3)
    warp.coll,warp.beh,warp.object=0x72,0x6c,{key="gate_stairs",top=1}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,1,3,warp,paint,{base=floor}))
    for x=1,3 do
        for z=2,4 do assert(paint[g.key(x,z)]==floor,"painted gate post or tread") end
    end
    assert(paint[g.key(3,1)]==floor and not paint[g.key(2,1)] and not paint[g.key(1,1)])
end

-- A two-row window above the warp ends where the plain stair header
-- begins. Both handednesses share the full height of the partition.
for _,dir in ipairs({1,-1}) do
    local g,paint=room(),{}
    local x=dir==1 and 2 or 5
    local function top(_,v) return v==0 and 1 or v<5 and 2 or 3 end
    for i=1,6 do
        g:put(i,1,7,top)
        g:put(i,2,7,function(_,v) return v<8 and 3 or 4 end)
        for j=3,4 do g:put(i,j,(i==3 or i==4) and 7 or 0) end
    end
    for i=3,4 do g:at(i,1).mid=g:mid(x-dir,1) end
    g:at(x,2).object={key="window"}
    local warp=g:at(x,3)
    warp.coll,warp.beh=0x72,dir==1 and 0x6c or 0x6d
    local m=Mesh.new({getDimensions=function() return 128,128 end})
    assert(Stairs.place(m,g,x,3,warp,paint,{base={1,4}}))
    assert(not g.panel[g.key(x,2)],"lost landing window")
    for i=3,4 do assert(g.panel[g.key(i,2)]==g:mid(x-dir,2),"partial window behind stair") end
    g.partitionFold=5/16
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    local cap=assert(g:at(x,1).wallCap,"missing stair wall cap")
    assert(cap.front==2.5 and near((cap.front-cap.back)*Mesh.indoorDepth,5/16))
    assert(near(cap.height*Mesh.indoorRise,27/16),"compressed stair wall")
    for i=1,6 do assert(g:at(i,1).wallCap==cap,"split wall over landing") end
end

-- A walkable panel still joins the side if solid panels flank it.
for _,lanes in ipairs({1,2}) do
    local g,paint=room(),{}
    for z=1,9 do g:put(4,z,7,stripes,0) end
    for z=1,4 do
        g:put(3,z,z==1 and 0 or 7)
        g:put(2,z,7)
        g:put(1,z,z<=2 and 7 or z<=2+lanes and 0x72 or 0).beh=z<=2 and 0 or 0x6c
    end
    g:at(2,1).mid=g:mid(1,1)
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    assert(Stairs.place(m,g,1,3,g:at(1,3),paint,{base={0,6}}))
    assert((g.panel[g.key(3,1)]==g:mid(1,1))==(lanes==1),"double landing lost the continuous fascia")
    assert(g.panel[g.key(3,2)]==g:mid(1,2),"wall backing over stair")
    assert(g:at(3,1).stairHeader==1,"replace the painted rail above the stair")
    Walls.plan(g,paint,9)
    local q=g.sideWalls[1]
    assert(#g.sideWalls==1 and not q.turn and q.front==10 and g:at(4,9).sideWall==q,"straight to map edge")
    Walls.connect(g)
    local _,depth=Walls.profile(2)
    assert(q.back==2+lanes/2-depth,"side trim stopped short of stair wall")
    g:at(2,1).coll=0
    assert(not Walls.panel(g,3,1,9),"unsupported walkable head")
end

local function linedTop(_,y)
    if y==5 or y==7 then return 5 end
    return y<8 and 6 or 4
end

-- A lined cap turns onto two mirrored side walls. Their last tiles
-- contain just half a stamp, with the walking flag and no collision.
do
    local g=room()
    for _,x in ipairs({1,6}) do
        local side=x==1 and 8 or 0
        for z=1,5 do g:put(x,z,7,stripes,side) end
        local tip=g:put(x,6,0,stripes,side)
        tip.extent.b,tip.extent.n=8,64
        g:put(x,7,0).extent.n=0
    end
    for x=2,5 do
        local function rib(i,j)
            if x==5 then i=15-i end
            if (x==2 or x==5) and i<7 then
                if j<20 then return 10+i end
                if i==5 and j==20 or i==4 and j==22 or i==0 and j==23 then return 16 end
            end
            return 3
        end
        g:put(x,1,7,linedTop)
        g:put(x,2,x==3 and 0x72 or 7,rib)
        g:put(x,3,0,function(i,j) return rib(i,j+16) end)
    end
    Walls.plan(g,{},9)
    Cornice.plan(g,{},9)
    local run=g.cornices[1]
    assert(#g.cornices==1 and run.lined and run.fold==8 and run.trim==8,"inset cap and fascia through a door")
    assert(#g.sideWalls==2 and run.front==3,"joined walls stay on the grid")
    for _,side in ipairs(g.sideWalls) do
        assert(side.profile==run and side.back==run.back and side.height==run.height,"connected cap corner")
        assert(side.front==6.5 and g:at(side.x,6).sideWall==side,"partial side-wall end")
    end
    assert(run.lanes[1].post==1 and run.lanes[8].post==-1,"both corner posts")
    assert(g:at(2,3).wallCut[1]==.5 and g:at(5,3).wallCut[2]==.5 and not g:at(4,3).wallCut,"only post ink leaves the floor")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m.kind=5
    Cornice.draw(m,g)
    local door,window,trim,post=0,0,0,0
    for i=1,#m.vertices,4 do
        local a,c=m.vertices[i],m.vertices[i+2]
        assert(a[9]==Mesh.wallArt,"consistent scale on every adjoining face")
        if a[8]==1 and c[2]==0 and a[1]>=3 and a[1]<5 then
            local rows=a[1]<4 and 24 or 16
            assert(near((c[5]-a[5])*16,rows) and near(a[2]*Mesh.indoorRise*16,rows),"native vertical pitch")
            assert(near(c[4]-a[4],c[1]-a[1]) and a[3]==run.front and c[3]==a[3],"unbroken plane")
            if rows==24 then door=door+1 else window=window+1 end
        elseif a[8]==1 and a[3]>run.front and near(c[5]-a[5],.5) then
            assert(near(c[2],run.height-.5/Mesh.indoorRise),"projecting fascia")
            trim=trim+1
        elseif a[3]==run.front+run.lip and near(a[2],run.height-.5/Mesh.indoorRise) and a[8]>0 and a[8]<1 then
            post=post+1
        end
    end
    assert(door==2 and window==2 and trim==6 and post>0,"both halves of the door and window, post meets ledge")
    Walls.draw(m,g)
    assert(m.kind==5,"restore the incoming material")
end

-- Raise real furniture alongside a two-row wall. Its feet must stay in
-- their blocked tiles, with the painted strip of floor visible behind.
do
    local P,Worktops=import("parts"),import("worktops")
    local g=room()
    g.propHeights={}
    for x=1,6 do
        g:put(x,1,7,linedTop)
        g:put(x,2,7)
        for z=3,4 do g:put(x,z,7,function(i,j) return 1+(math.floor(i/2)+j)%2 end) end
    end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    Worktops.woven(P.at(m,g,1,3),48,32)
    local start=#m.vertices+1
    Worktops.bunk(P.at(m,g,5,3))
    Walls.plan(g,{},9)
    Cornice.plan(g,{},9)
    local run=g.cornices[1]
    local cam=Camera.new(g,3,16)
    local function gap(first,last)
        local top=math.huge
        for i=first,last do
            local v=m.vertices[i]
            assert(v[3]>=3 and v[3]<=5,"furniture footprint")
            local x,y=Camera.project(cam,v[1]-4,v[2],v[3]-run.front)
            local wall=Camera.project(cam,v[1]-4,run.height,run.back-run.front,true)
            assert(near(x,wall) and near(x,(v[1]-4)*16),"wall, furniture and floor lean apart")
            top=math.min(top,y)
        end
        return top
    end
    assert(run.front>2 and run.front<3 and run.lanes[12].front==run.front,"one straight rear wall")
    -- One straight wall clears the deeper of the two objects. The
    -- narrower woven tabletop inherits the extra space behind the bed.
    local tableSpace,bedSpace=g:at(1,3).wallClearance,g:at(5,3).wallClearance
    assert(near(3-run.front,math.max(tableSpace,bedSpace)),"rear wall setback")
    local tableGap=5+16*Mesh.indoorDepth*math.max(0,bedSpace-tableSpace)
    assert(near(gap(1,start-1),tableGap) and math.abs(gap(start,#m.vertices)-3)<.05,"floor above table and bed")
    assert(g.propHeights[g.key(3,4)] and not g.propHeights[g.key(3,5)],"support follows blocked cells")
    local shell=import("shell")
    local exit=g:at(4,4)
    exit.doorRug={left=3.5,right=5.5,top=4.5,front=5.5,dx=0}
    m.solids={}
    local before=#m.vertices
    shell.exit(m,g,4,4)
    assert(#m.solids==1 and #m.vertices==before+4 and m.vertices[before+3][3]==5.5,"keep mat without a raised sill")
end

-- Small rooms follow every fractional step and explicit host pan.
do
    local layout={width=15,height=11}
    local view={cam={x=0,y=0},vw=240,vh=160,width=1024,height=768,level=1}
    local _,_,_,h=Camera.frame(view,layout,true)
    assert(near(h,15.5*768/1024+5*Mesh.indoorRise*2*math.tan(math.rad(16.18/2))),"room zoom changed")
    for level=1,3 do
        view.level=level
        for _,w in ipairs({10,15,19}) do
            layout.width=w
            for _,offset in ipairs({{0,0},{4,8},{96,96},{(w-1)*16,144}}) do
                view.cam.x,view.cam.y=offset[1]-112,offset[2]-72
                local x,z=Camera.frame(view,layout,true)
                local fx,fz=Camera.frame(view,layout,false)
                assert(near(x,fx) and near(z,fz) and near(x,offset[1]/16+.5) and near(z,offset[2]/16+.73),
                    "indoor camera lost player movement or pan")
            end
        end
    end
    local roomCam=Camera.new({},1,768/h,h)
    local field=Camera.new({outdoor=true},1,48,10)
    local cave=Camera.new({cave=true},1,48,10)
    local office=Camera.new({officeDepth=Camera.officeDepth(Mesh.officePair,1)},1,16,10)
    local ortho=Camera.new({officeDepth=Camera.officeDepth(Mesh.officePair,3)},3,16)
    local flat=Camera.new({officeDepth=Camera.officeDepth(Mesh.officePair,2)},2,16)
    assert(near(ortho[1],14/16) and near(flat[1],1) and ortho[4]==0 and flat[4]==0)
    local ds=Camera.new({},2,48)
    assert(ds[4]==0 and near(ds.originY,.5))
    local angle=math.rad(41.32)
    for _,cam in ipairs({field,cave,roomCam,office}) do
        assert(near(cam[1],math.cos(angle)) and near(cam[2],math.sin(angle)))
        assert(near(cam.originY,.5))
        local distance=(cam==roomCam and h or 10)*.5/math.tan(math.rad(16.18/2))
        for _,z in ipairs({-4,0,4}) do
            local x,y=Camera.project(cam,2,1,z)
            local mag=cam[3]*distance/(distance-z*math.sin(angle)-math.cos(angle))
            assert(near(x,2*mag) and near(y,(z*math.cos(angle)-math.sin(angle))*mag),"TILT projection")
        end
    end
    for _,size in ipairs({{256,192},{192,320},{384,160}}) do
        local vw,vh=unpack(size)
        local ctx={cam={x=0,y=0},vw=vw,vh=vh,width=4*vw,height=4*vh}
        for _,indoors in ipairs({true,false}) do
            local _,_,width,height=Camera.frame(ctx,layout,indoors)
            assert(near(width*16,vw) and near(height*16,vh),"field zoom differs from native")
        end
    end
    -- Both ends of the Pixel portrait field must receive shadows even
    -- just before the snapped centre refreshes. Include the other views.
    for level=1,3 do
        local height=36.625
        local cam=Camera.new({outdoor=true},level,1508/height,height)
        local span=Camera.sunExtent(cam,1080/2340*height,height)
        for _,edge in ipairs({0,1}) do
            local _,z=Camera.ground(cam,0,(edge-cam.originY)*1508)
            assert(math.abs(z)+.25+span/512<span*.496,"portrait shadows stop inside the field")
        end
    end
    assert(Camera.sunExtent(field,24,10)==24*1.6,"landscape shadow resolution changed")
    -- In parallel views a vertical step translates every row equally. Neither a roof nor
    -- its footprint should drift sideways or change size during the step.
    for _,cam in ipairs({ortho,flat,ds}) do
        for _,z0 in ipairs({-12,0,9}) do
            for _,elevation in ipairs({0,3}) do
                local x0,y0=Camera.project(cam,4,elevation,z0)
                for tick=-16,16 do
                    local step=tick/16
                    local u,v,_,unit=Camera.project(cam,4,elevation,z0-step)
                    assert(near(u,x0) and near(unit,cam[3]),"vertical walk stretches scenery")
                    assert(near(v-y0,-step*cam[1]*cam[3]),"uneven camera scroll")
                end
            end
        end
    end
    assert(near(field[1],roomCam[1]) and near(cave[1],roomCam[1]) and near(ds[1],roomCam[1]),"mismatched camera tilt")
    local ux,uy,ud,uu=Camera.project(ds,4,2,-3)
    local vx,vy,vd,vu=Camera.project(ds,4,2,-3,true)
    assert(near(ux,vx) and near(uy,vy) and near(ud,vd) and near(uu,vu),"wall vs model projection divergence")
    for _,cam in ipairs({roomCam,field,cave,ds}) do
        for _,dz in ipairs({-4,0,4}) do
            local u,v=Camera.project(cam,-3,0,dz)
            local a,b=Camera.ground(cam,u,v)
            assert(near(a,-3) and near(b,dz),"ground projection")
        end
    end
end

-- Mobile field targets follow rotation without changing the visible map.
do
    for _,size in ipairs({{1248,1972},{2448,1848},{1920,1080}}) do
        local w,h=unpack(size)
        local x,y=Camera.fieldSize(w,h,"OpenGL ES")
        assert(math.abs(x*y-1024*1024)<2048 and math.abs(x/w-y/h)<.001,"mobile field budget")
        local a,b=Camera.fieldSize(h,w,"OpenGL ES")
        assert(a==y and b==x,"rotation changed field scale")
        local u,v=Camera.fieldSize(w,h,"OpenGL")
        assert(u==w and v==h,"desktop field downscaled")
    end
    assert(Camera.compact("OpenGL ES","PowerVR Rogue GE8300"))
    assert(not Camera.compact("OpenGL ES","Adreno"))
    local x,y=Camera.fieldSize(1024,768,"OpenGL ES",true)
    assert(x==1024 and y==768,"Brick must render at panel resolution")
    local w,h=Camera.fieldSize(720,1280,"OpenGL ES")
    assert(w==720 and h==1280,"small field resampled")
end

-- Simulate presentation times separately from the fixed game ticks.
do
    local now,state=0,{}
    local function walk(count,hz,cap)
        local budget
        for _=1,count do
            now=now+1/hz
            budget=Camera.budget(state,now,true,cap)
        end
        return budget
    end
    assert(walk(180,60)==704,"unstable budget on a native 60 Hz panel")
    walk(1,20)
    assert(walk(60,60)==704,"one delayed frame reduced field quality")
    assert(walk(180,30,30)==704,"lower host cap treated as GPU pressure")
    -- A load, an idle screen and a pause in movement all break the sample.
    now=now+1
    assert(walk(9,30)==704)
    Camera.budget(state,now+1,false)
    now=now+2
    assert(walk(9,30)==704,"load or idle time counted against movement")
    assert(walk(9,30)==528,"severe slowdown did not reduce field cost")
    local w,h=Camera.fieldSize(1080,2340,"OpenGL ES",false,704)
    local x,y=Camera.fieldSize(2340,1080,"OpenGL ES",false,704)
    assert(w==y and h==x and math.abs(w*h-704^2)<2048)
    assert(walk(180,30)==528,"missing field resolution floor")
    assert(walk(120*17,120)==608,"sustained headroom did not restore one level")
    assert(walk(120*54,120)==1024,"failed to restore the full budget")
    assert(walk(120,60,60)==1024,"switching to a 60 FPS cap reduced quality")
    state={}
    assert(walk(150,75,75)==704)
    assert(walk(300,60,75)==704,"switch to 60 Hz treated as sustained GPU pressure")
    assert(walk(150,75,75)==704)
    assert(walk(128,64,75)==608,"one drop in headroom reduced quality twice")
    state={}
    assert(walk(40,50)==608)
    assert(walk(60*47,60,60)==704,"a 60 Hz screen cannot recover quality")
end

-- The same fraction of the view should stay in focus when a tall
-- viewport shows more tiles. Pixel density alone must not change it.
do
    local function lens(w,h,vh,indoors)
        local ctx={cam={x=0,y=0},vw=240,vh=vh,width=w,height=h,level=1}
        local _,_,_,height=Camera.frame(ctx,{width=40,height=40},indoors)
        return height*Camera.lensScale(height,indoors)
    end
    for _,indoors in ipairs({false,true}) do
        local reference=lens(1024,768,160,indoors)
        assert(near(reference,indoors and 9.6 or 9.35),"standard lens calibration")
        assert(near(lens(1848,2448,318,indoors),reference),"portrait focus band shrank")
        assert(near(lens(2048,1536,160,indoors),reference),"resolution changed focus")
    end
end

-- Use the room renderer, bypassing only unrelated prop generators.
-- Neither a square, a stepped edge nor a cropped tile can grow a rail.
do
    local function noop() end
    local skip={draw=noop,populate=noop,plan=noop,fit=noop,indoor=noop,wallMount=noop}
    import("catalogue")
    import("openings") -- wall openings: real cut in the room renderer
    local function loadRoom(name)
        return modules[name] or skip
    end
    local Interior=assert(loadfile("mods/papermon/interior.lua"))({},loadRoom)
    -- A projecting exit mat covers only part of its three floor tiles.
    -- In a room with mixed surfaces the entrance may be a different
    -- material from the most common floor elsewhere in the room.
    do
        local g=room()
        g.layout={width=7,height=9}
        g.def={midLayout=g.layout}
        for z=0,9 do for x=0,7 do g:put(x,z,255).void=true end end
        for z=1,6 do for x=1,6 do
            local c=g:put(x,z,0)
            if z<5 then c.mid=g.key(1,1) end
        end end
        local sand={extent=g:at(1,1).extent}
        for i=0,255 do sand[i]=4 end
        g.sources.test[g.key(1,1)]=sand
        g:at(3,6).beh=0x65
        for x=2,4 do
            local l,r=x==2 and 11 or 0,x==4 and 5 or 16
            g:put(x,7,7).extent={l=l,r=r,t=0,b=4,n=(r-l)*4,rect=true}
        end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        Interior.draw(m,g)
        local cells=0
        for i=1,#m.vertices,4 do
            local a=m.vertices[i]
            if a[9]==5 and a[1]>=2 and a[1]<=4 and a[3]==6 then
                assert(a[4]==a[1] and a[5]==6,"exit mat erased the entrance floor")
                cells=cells+1
            end
        end
        assert(cells==3 and g:at(3,6).doorRug,"missing floor under projecting mat")
    end
    -- The glass cabinet projects from the divider without moving the
    -- wall or reaching the foot of a sprite walking in front of it.
    do
        local g=room()
        local m=Mesh.new({getDimensions=function() return 256,256 end})
        for x=1,2 do
            local edge=g:put(x,2,0)
            edge.extent.b,edge.extent.n=8,128
            g:put(x,3,7)
            g:put(x,4,0x89)
            g:put(x,5,0)
        end
        local obj={root="fitted_cabinet",key="glass_cabinet",x=1,z=4,w=2,wallpaper={1,2,3}}
        obj.art=import("cutouts")(obj,g)
        Interior.fixture(m,g,obj,function() end)
        for x=1,2 do
            local head=g:at(x,3)
            assert(not head.fixtureRow and not head.fixtureInset)
        end
        local back,front=math.huge,0
        for _,v in ipairs(m.vertices) do
            back,front=math.min(back,v[3]),math.max(front,v[3])
        end
        assert(back>=5 and back<5.01 and near((front-back)*Mesh.indoorDepth,.5))
        assert(front<5.78,"cabinet overlaps the walking sprite")
    end

    -- Only the research room's display case carries the pipe. Keep the
    -- eight-row lid and the silver label's crop independent of the stem.
    do
        import("pipe_display")
        local function display(mid,first)
            local g=room()
            for z=2,5 do g:put(1,z,7) end
            local obj={root="fitted_cabinet",key="display_cabinet",pair="oak_lab",mid=mid,x=1,z=4,w=1,
                art={0,first,16,40-first,{{0,1,2,14},{1,3,1,15}}},wallpaper={1,2,3}}
            local m=Mesh.new({getDimensions=function() return 256,256 end})
            Interior.fixture(m,g,obj,noop)
            assert(obj.drawn and g.panel[g.key(1,4)]==2)
            return m
        end
        local m=display(0x31f,18)
        local h,d=13/Mesh.indoorRise,8/Mesh.indoorDepth
        local left,right,back,front=16,0,16,0
        local bore,stem,label=false,false,0
        for _,v in ipairs(m.vertices) do
            local x,y,z=(v[1]-1)*16,v[2]*16,(v[3]-5)*16-.08
            left,right=math.min(left,x),math.max(right,x)
            back,front=math.min(back,z),math.max(front,z)
            assert(y>=0 and y<=h+3.56 and (v[9]==-2 or v[9]==21))
            if y>h+1 and x>7 and x<7.5 and v[6]<-.9 then bore=true end
            if y>h+1 and x>15 and v[6]>.9 then stem=true end
            if v[9]==21 then
                assert(near(v[8],1) and near(z,d+.32))
                assert(near(v[13]*256,20) and near(v[14]*256,79) and near(v[15]*256,28) and near(v[16]*256,82))
                label=label+1
            elseif y<=h then
                assert(z<=d+.321 and (z<=d+.001 or x>=4 and x<=12))
            end
        end
        assert(near(left,0) and near(right,16) and near(back,0) and near(front,d+.32))
        assert(#m.indices==352*3 and label==6 and bore and stem,"incomplete smoking pipe display")
        local other=display(0x326,20)
        for _,v in ipairs(other.vertices) do assert(v[2]*16<=12/Mesh.indoorRise+.001,"pipe on Three Island") end
    end

    local function highlight(_,j)
        if j==0 then return 7 end
        return j<5 and 6 or 4
    end
    local function moulding(_,j)
        return ({7,6,9,9})[j+1] or 4
    end
    for _,header in ipairs({false,stripes,linedTop,highlight,moulding}) do
        local g=room()
        g.layout={width=7,height=9}
        g.def={midLayout=g.layout}
        for z=0,9 do for x=0,7 do g:put(x,z,255).void=true end end
        for z=1,6 do
            for x=z==5 and 2 or 1,z<4 and 6 or 5 do
                g:put(x,z,header and z<=2 and 7 or 0,z==1 and header or stripes)
            end
        end
        local last=g:put(5,6,0,{})
        last.extent.b,last.extent.n=8,128
        for i=0,255 do g.sources.test[last.mid][i]=i<128 and 1 or 0 end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        m.solids={}
        local fold=header==moulding and 4/16 or 5/16
        if header==highlight or header==moulding then
            g:put(2,1,7,stripes)
            g:at(4,1).artCrop={4,1,1,10/16}
        end
        Interior.draw(m,g)
        assert(#g.sideWalls==0 and #m.vertices>0)
        if header then assert(g:at(3,2).wallOwner==1 and g:at(3,1).wallRows==2) end
        if header==highlight or header==moulding then
            local cap=g:at(1,1).wallCap
            assert(cap.fold==fold and cap==g:at(6,1).wallCap,"one lid across a fixture")
            local lid,face=false,false
            for i=1,#m.vertices,4 do
                local a,c=m.vertices[i],m.vertices[i+2]
                if a[1]==4 and a[9]==Mesh.wallArt then
                    if a[7]==1 and a[5]==1 then
                        assert(near((c[3]-a[3])*Mesh.indoorDepth,fold) and c[5]==1+fold,"native cap pitch")
                        lid=true
                    elseif a[8]==1 and a[5]==1+fold then
                        assert(near((a[2]-c[2])*Mesh.indoorRise,10/16-fold) and c[5]==1+10/16,"native cropped face pitch")
                        face=true
                    end
                end
            end
            assert(lid and face,"no lost or doubled rows across the fold")
        end
        for _,box in ipairs(m.solids) do
            assert(header and box.hi[3]<=3.1 and box.lo[1]>=1 and box.hi[1]<=7,"unexpected floor border")
        end
        for _,v in ipairs(m.vertices) do
            if not header or v[3]>3.5 then assert(v[2]==0,"unsupported vertical floor face") end
        end
    end
end

local function croppedLid(_,y)
    if y<5 then return 0 end
    if y==5 then return 1 end
    return y<13 and 2 or 3
end

-- A cropped lid can sit above two complete courses. The door and a
-- fitted column interrupt the vertical stripes, but the rest line up.
-- A shelf, a walkable strip or an occupied foot must remain separate.
for _,case in ipairs({"wall","shelf","floor","occupied","unpainted warp"}) do
    local g,paint=room(),{}
    for x=1,6 do
        local head=g:put(x,3,7,croppedLid)
        head.mid=g.key(1,3)
        head.extent.t,head.extent.n=5,11*16
        g:put(x,4,7)
        local interrupted=x==2 or x==4 or case=="shelf"
        g:put(x,5,case=="floor" and 0 or 7,interrupted and function() return 1 end or stripes)
        g:put(x,6,0)
    end
    g.panel[g.key(2,5)]=g.key(1,5)
    if case=="occupied" then paint[g.key(6,5)]={6,6} end
    if case=="unpainted warp" then g:at(4,5).coll,g:at(4,5).beh=0x71,0x60 end
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    local cap=g:at(1,3).wallCap
    local tall=case=="wall"
    local rows=tall and 3 or 2
    for x=1,6 do
        local head=g:at(x,3)
        assert(head.wallRows==rows and head.wallCap==cap,"split rear wall")
        assert(g:at(x,5).wallOwner==(tall and 3 or nil),"wrong lower course owner")
    end
    assert(cap.front==3+rows and cap.start==5/16 and cap.fold==8/16,"shifted wall top")
    assert(near(cap.height*Mesh.indoorRise,rows-13/16),"compressed wall face")
end

-- No majority at the top of a wall. Keep the two-row wall ownership
-- even when the fold is ambiguous, including above an open floor.
do
    local g=room()
    for x=1,4 do
        g:put(x,1,7,function(_,y) return y<(x<=2 and 5 or 7) and 2 or 3 end)
        g:put(x,2,7)
        g:put(x,3,0)
    end
    Walls.plan(g,{},9)
    Cornice.plan(g,{},9)
    local pieces=import("relief").components(g,{},9)
    for x=1,4 do
        assert(not g:at(x,1).wallCap and not g:at(x,1).cornice and g:at(x,2).wallOwner==1)
        assert(not pieces[g.key(x,2)] and not g:at(x,3).wallOwner,"exclusive panel and floor ownership")
    end
end

-- A fitted cabinet owns only the rows before the floor pattern resumes.
do
    local g,paint=room(),{}
    local A=import("architecture")
    for z=1,3 do
        g:put(3,z,z<=2 and 7 or 0,function(i,j)
            local y=(z-1)*16+j
            if y>=40 then return 90+i%2 end
            if y<11 then return 1 end
            if i==0 or i==15 then return 2 end
            if y==11 then return 7 end
            return y<19 and 3 or 4+y%3
        end)
    end
    local floor=g:at(3,3)
    assert(A.cabinet(g,3,1,paint)==11,"trace the fixture past the wall stamp")
    floor.wallCut={.5,nil}
    assert(not A.cabinet(g,3,1,paint),"wall skirting already owns the seam")
    floor.wallCut=nil
    paint[g.key(3,3)]=false
    assert(not A.cabinet(g,3,1,paint),"keep a previously claimed footprint")
    paint[g.key(3,3)]=nil
    local stamp=g.sources.test[floor.mid]
    g.sources.test[floor.mid]=function(i,j) return i==1 and j<8 and 90 or stamp(i,j) end
    assert(A.cabinet(g,3,1,paint)==11,"a single shared edge colour must not split a cabinet")
    g.sources.test[floor.mid]=function(i,j) return j==0 and 77 or stamp(i,j) end
    assert(not A.cabinet(g,3,1,paint),"require the frame to cross the seam")
end

-- A fixture obscures the moulding, leaving the lid and the striped
-- baseboard as independent evidence for the position of each return.
do
    local function profile(fold,shift,extra,wide,damage)
        local g,paint=room(),{}
        for x=1,6 do
            for z=1,3 do
                g:put(x,z,z<=2 and 7 or 0,function(i,j)
                    local moved=x==1 and i<8 or x==3 and i>=8 or x==4 or x==5 and i<8 or wide and x==2
                    local row=(z-1)*16+j
                    local y=row-(moved and shift or 0)
                    if y<fold then return 4 end
                    if y==fold then return 5 end
                    if extra>0 and y==fold+1 then return 4 end
                    if y<fold+6 then return x==4 and 20+y or 6 end
                    if y==fold+6 then return 2 end
                    local foot=row-(moved and shift+extra or 0)
                    if foot<28 then return 3 end
                    if foot<30 then return (i+1)%4<2 and 8 or 9 end
                    if foot==30 then return 7 end
                    if foot==31 then return 10 end
                    return 11
                end)
            end
        end
        if damage then damage(g,paint) end
        Walls.plan(g,paint,9)
        Cornice.plan(g,paint,9)
        return g,g.cornices[1]
    end
    for _,wide in ipairs({false,true}) do
        local g,run=profile(7,8,0,wide)
        assert(run.stepped and run.trim==7 and run.fold==7 and run.lip>0,"recover interrupted fascia")
        assert(not run.lanes[1].inset and run.lanes[7].inset and run.lanes[8].inset,"keep the fixture intact")
        assert(g:at(1,3).wallCut[1]==.5 and not g:at(1,3).wallCut[2] and not g:at(3,3).wallCut[1])
        assert(g:at(3,3).wallCut[2]==.5 and not g:at(6,3).wallCut,"cut only the projected halves")
        assert(near((g:at(1,1).leftFront-g:at(1,1).rightFront)*Mesh.indoorDepth,.5))
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        Cornice.draw(m,g)
        local lid,board,trim=false,false,false
        for i=1,#m.vertices,4 do
            local a,c=m.vertices[i],m.vertices[i+2]
            if a[1]==4 and a[7]==1 and a[5]==1 then
                assert(near((c[3]-a[3])*Mesh.indoorDepth,15/16) and c[5]==1+15/16)
                lid=true
            elseif a[1]==4 and a[8]==1 and c[2]==0 then
                assert(a[9]==Mesh.wallArt and near(a[2]*Mesh.indoorRise,25/16))
                assert(near(a[5],1+15/16) and near(c[5],3.5),"no missing or stretched fixture rows")
                board=true
            elseif a[1]==1 and a[8]==1 and near(a[5],1+15/16) then
                assert(near(a[3],run.lanes[1].front+run.lip) and near(c[5]-a[5],7/16))
                trim=true
            end
        end
        assert(lid and board and trim)
    end
    local g,run=profile(5,6,2)
    assert(run.stepped and run.trim==0 and g:at(1,3).wallCut[1]==.5,"inset highlight and striped skirting")
    g,run=profile(5,6,2,false,function(grid)
        grid:at(2,1).artCrop={2,1,1,10/16}
        grid:at(2,2).artCrop={2,1+9/16,1,1/16}
    end)
    assert(run.lanes[1].offset==8 and run.lanes[3].offset==0,"a cropped stamp cannot suppress adjacent corners")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    Cornice.draw(m,g)
    local intact=false
    for i=1,#m.vertices,4 do
        local a,c=m.vertices[i],m.vertices[i+2]
        if a[1]==2 and a[8]==1 and a[5]==1+5/16 then
            assert(near((a[2]-c[2])*Mesh.indoorRise,5/16) and c[5]==1+10/16)
            intact=true
        end
    end
    assert(intact,"preserve the visible rows above a fitted object")
    for overlap=0,1 do
        local _,fitted=profile(7,8,0,false,function(grid,paint)
            for _,x in ipairs({1,3}) do
                local obj={left=x,art={x==1 and 8-overlap or 0,0,8+overlap,32}}
                grid:at(x,2).object=obj
                grid:at(x,3).object=obj
                grid:at(x,3).coll=7
                grid.panel[grid.key(x,2)]=3
                paint[grid.key(x,3)]={}
            end
        end)
        local offset=overlap==0 and 8 or 0
        assert(fitted.lanes[1].offset==offset and fitted.lanes[6].offset==offset,"respect fitted art on both returns")
    end
    g,run=profile(7,8,-8)
    assert(not run and g:at(1,1).wallCap and not g:at(1,3).wallCut,"ignore unconfirmed top displacement")
    g,run=profile(6,5,0,false,function(grid,paint)
        grid:at(1,3).threshold=true
        paint[grid.key(3,3)]=false
        grid.panel[grid.key(4,2)]=3
    end)
    assert(not g:at(1,3).wallCut and not g:at(3,3).wallCut and not g:at(4,3).wallCut)
    assert(run.lanes[9].offset==5 and g:at(5,3).wallCut[1]==5/16,"respect prior claims on neighbouring panels")
end

-- A room can step forward beside open space without a painted side
-- wall. Join both runs at the step, on either side of the room.
for _,dx in ipairs({1,-1}) do
    for _,case in ipairs({"step","floor","height","gap"}) do
        local g=room()
        g.x0,g.x1,g.z0=-7,8,-1
        for z=-1,9 do for x=-7,8 do g:put(x,z,255).void=true end end
        local function put(x,...) return g:put(dx>0 and x or -1-x,...) end
        local function run(l,r,z,post,fold)
            for x=l,r do
                for j=0,2 do
                    put(x,z+j,j<2 and 7 or 0,function(i,y)
                        if dx<0 then i=15-i end
                        local lane=x*2+math.floor(i/8)
                        local offset=lane==post and 8 or 0
                        local v=j*16+y-offset
                        if offset>0 and j*16+y<fold+offset then
                            local row=j*16+y
                            return row==0 and 1 or row==fold+offset-2 and 3 or 2
                        end
                        if v==0 then return 1 elseif v<fold then return 2
                        elseif v==fold then return 3 elseif v<fold+6 then return 4
                        elseif v==fold+6 then return 3 elseif v<28 then return 5
                        elseif v<32 then return v-20 end
                        return 20
                    end)
                end
            end
        end
        run(-5,-1,0,-1,5)
        run(case=="gap" and 1 or 0,5,4,3,case=="height" and 7 or 5)
        for z=3,8 do for x=-5,5 do
            if x<0 or z>6 then put(x,z,0,function() return 20 end) end
        end end
        if case=="floor" then put(0,2,0,function() return 20 end) end
        Walls.plan(g,{},9)
        Cornice.plan(g,{},9)
        assert(#g.cornices==2,"two runs either side of the step")
        if case~="step" then
            assert(#g.stepWalls==0,"joined unrelated walls: "..case)
        else
            local q=g.stepWalls[1]
            assert(#g.stepWalls==1 and q.x==0 and q.dx==dx and q.z==0 and q.stop==4)
            assert(q.line and q.line.inset==1,"moulding stops at the corner")
            local m=Mesh.new({getDimensions=function() return 16,16 end})
            g.cornices,g.sideWalls={},{}
            Walls.draw(m,g)
            local inner,outer,lid=false,false,false
            for i=1,#m.vertices,4 do
                local a,b,c=m.vertices[i],m.vertices[i+1],m.vertices[i+2]
                for j=i,i+3 do
                    assert(m.vertices[j][1]*dx>=-.0021,"return covers the walkable floor")
                end
                assert(a[7]>=0,"return lid faces down")
                local t,f=math.min(a[3],b[3]),math.max(a[3],b[3])
                if near(a[6],-dx) and c[2]==0 then
                    assert(near(t,q.start) and near(f,q.front) and near(c[5],2),"gap beside the skirting")
                    inner=true
                elseif near(a[6],dx) then
                    assert(near(t,q.back) and near(f,q.join) and a[9]==-1,"open outer face")
                    outer=true
                elseif near(a[7],1) and near(math.abs(a[1]),5/16) and near(math.abs(c[1]),.002) then
                    assert(f>q.join and near(math.abs(c[5]-a[5]),5/16),"gap or stretched outline on the lid")
                    lid=true
                end
            end
            assert(inner and outer and lid,"incomplete return at the step")
        end
    end
end

-- A cropped view can include the middle of a painted rail without
-- either corner. Its two surfaces must retain the narrow footprint.
for dx=-1,1,2 do
    local g=room()
    local offset=dx<0 and 8 or 0
    for z=0,8 do
        g:put(3,z,7,stripes,offset)
        g:put(3-dx,z,0)
    end
    Walls.plan(g,{},9)
    local q=g.sideWalls[1]
    assert(#g.sideWalls==1 and q.low and q.l==3+offset/16 and q.r==q.l+.5)
    assert(q.back==0 and q.front==9 and g:at(3,8).sideWall==q,"painted edge spans the patch")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m.solids={}
    Walls.draw(m,g)
    assert(#m.solids==1 and m.solids[1].lo[2]==0 and m.vertices[3][5]==9,"one continuous cap")
end

-- One half-stamp steps forward eight pixels. A full divider projects four cells.
local function elevation(extra)
    local g,paint=room(),{}
    for x=1,6 do
        for z=1,7 do
            local function pixel(u,v)
                local offset=x==4 and 64 or x==2 and u>=8 and 8 or 0
                local y=(z-1)*16+v-offset
                if y<6 then return 1 end
                if y==6 or y==11 then return 2 end
                if y<11 then return 3 end
                if y==28+extra or y==31+extra then return 4 end
                return 5
            end
            g:put(x,z,(z<=2 or x==4 and z<=6) and 7 or 0,pixel)
        end
    end
    Walls.plan(g,paint,9)
    Cornice.plan(g,paint,9)
    assert(#g.cornices==1)
    local run=g.cornices[1]
    assert(run.fold==6 and run.trim==6 and run.extra==extra)
    assert(run.lanes[3].front==3 and run.lanes[4].front==3.5 and run.lanes[7].front==7)
    for z=3,6 do assert(g:at(4,z).swept and paint[g.key(4,z)]==false,"divider footprint") end
    assert(not g:at(4,7).swept and not g:at(2,3).swept,"keep walkable cells")
    local rise=math.sqrt(1-Mesh.indoorDepth^2)
    local m={faces={}}
    function m:quad(a,b,c,_,u,v,w,h)
        if b[1]>a[1] and u==1 and w==.5 then
            self.faces[v*16]={rows=h*16,height=(a[2]-c[2])*rise*16}
        end
    end
    Cornice.draw(m,g)
    local faces=m.faces
    assert(faces[16].rows==6 and faces[16].height==0,"six-pixel lid")
    assert(faces[22].rows==6 and near(faces[22].height,6),"six-pixel fascia")
    assert(near(faces[28].rows,20) and near(faces[28].height,20),"wall face at native scale")
    if extra>0 then assert(near(faces[48].rows,8) and near(faces[48].height,8),"extended base") end
    return g
end
elevation(0)
local g=elevation(8)
local tile=g:at(2,3)
assert(tile.wallCut[1]==.5 and tile.wallCut[2]==1,"independent cuts across a step")
local floor={area=0}
function floor:floor(x,z,w,d,_,u,v)
    assert(w==.5 and d>0)
    if z==3 then
        assert((x==2 or x==2.5) and u==x-1 and v==8 and d==(x==2 and .5 or 1),"donated strip")
    else
        assert(x==2 and z==3.5 and d==.5 and u==5 and v==6.5,"retain the exposed floor")
    end
    self.area=self.area+w*d
end
Flooring.underWall(floor,2,3,tile,{5,6},{1,8})
assert(floor.area==1,"replace a single floor tile")

-- A painted strip can cover both the grout and small highlights. Only
-- replace the whole stamp when every changed pixel fits the same ramp.
do
    local plan=room()
    local base,shadow,marked={extent={n=256}},{},{}
    local fill,joint,dark=0xe0e0e8,0xc0c0c8,0xa0a0a8
    for i=0,255 do
        local grout=(i%16+math.floor(i/16))%5==0
        base[i]=grout and joint or fill
        shadow[i]=i%16<8 and (grout and dark or joint) or base[i]
        marked[i]=shadow[i]
    end
    base[3],base[21]=0xffffff,0xffffff
    shadow[3],shadow[21]=joint,fill
    marked[3]=0x805533
    local donor=plan:put(3,3,0,base)
    local strip=plan:put(0,3,0,shadow)
    local rug=plan:put(0,4,0,marked)
    local plain={[donor.mid]={3,3}}
    local paint={}
    local recover,_,margin=Flooring.new(plan,plain,{[donor.mid]=12},paint)
    assert(not recover(0,3,strip,nil,true,false),"do not relight an isolated pattern")
    assert(recover(0,3,strip,nil,false,true)==plain[donor.mid],"recover the strip along the left rail")
    assert(not recover(0,4,rug,nil,false,true),"preserve unrelated ink even at a highlight")
    strip.threshold=true
    assert(not recover(0,3,strip,nil,false,true),"preserve the doorway")
    strip.threshold=nil
    local crop={4,5,1,.5}
    assert(recover(0,3,strip,crop,false,true)==crop,"preserve the explicit UV crop")
    -- The outline under a raised step can cross the top of the strip.
    -- Keep those rows verbatim. An uneven edge is not an outline.
    local lipped,smeared={},{}
    for i=0,255 do
        lipped[i]=i<16 and 0x6a5252 or i<32 and 0x8b7b7b or shadow[i]
        smeared[i]=i<16 and 0x6a5252 or i<32 and (i%2==0 and 0x8b7b7b or 0x707070) or shadow[i]
    end
    local step=plan:put(0,5,0,lipped)
    plan:put(0,6,0,shadow)
    assert(recover(0,5,step,nil,false,true)==plain[donor.mid],"relight the floor below a step outline")
    assert(step.wallCut[1]==2/16 and step.wallCut[2]==2/16,"keep the painted outline rows")
    assert(step.wallDonor[1]==0 and step.wallDonor[2]==5,"the outline keeps its own artwork")
    -- Above clean floor the same stamp is the shadow at a wall foot.
    local foot=plan:put(0,7,0,lipped)
    plan:put(0,8,0,base)
    assert(not recover(0,7,foot,nil,false,true) and not foot.wallCut,"keep the shadow along a wall foot")
    local uneven=plan:put(0,9,0,smeared)
    plan:put(0,10,0,shadow)
    assert(not recover(0,9,uneven,nil,false,true) and not uneven.wallCut,"an uneven edge is not an outline")
    -- An exposed wall recess should continue the floor bordering the
    -- room. A different surface or a cropped donor cannot prove a match.
    assert(not margin(0,3),"do not extend a border onto unrelated flooring")
    rug.mid=donor.mid
    assert(margin(0,3)==plain[donor.mid],"preserve the boards in a bare wall recess")
    paint[plan.key(0,3)]=crop
    assert(not margin(0,3),"ignore a cropped fixture backing")
    paint[plan.key(0,3)]={0,3}
    strip.coll=7
    assert(margin(0,3)==plain[donor.mid],"continue the boards beneath a fitted fixture")
    local turn=plan:put(1,3,0)
    turn.mid=strip.mid
    plan:put(1,4,0).mid=strip.mid
    plan:put(2,4,0)
    assert(margin(1,3)==plain[donor.mid],"turn the covered floor at a shaded corner")
    rug.mid=strip.mid
    assert(not margin(1,3),"a repeated dark stripe alone cannot identify a corner")
end

-- A fitted wall carries a projecting foot only when both the seam
-- and the floor beneath it match. A solid edge is not enough.
do
    local function shifted(detail,mark)
        local g,paint=room(),{}
        local boards,art={extent={n=256}},{extent={n=256}}
        for i=0,255 do
            boards[i]=i%3==0 and 0xeeeeee or 0xaaaaaa
            art[i]=i<128 and 0x222222+i%5 or boards[i]
        end
        if mark then art[230]=0x123456 end
        local wall=g:put(1,1,7,function(x) return detail and art[x] or art[0] end)
        g:put(1,2,0,art)
        local donor=g:put(1,3,0,boards)
        local ref={1,3}
        local _,_,margin=Flooring.new(g,{[donor.mid]=ref,base=ref},{[donor.mid]=4},paint)
        local sample=margin(1,2,wall)
        if not sample then
            assert(not paint[g.key(1,2)] and not wall.floorTrim)
            return false
        end
        assert(paint[g.key(1,2)]==ref and wall.floorTrimZ==2)
        assert(wall.floorTrim[1]==.5 and wall.floorTrim[2]==.5)
        return true
    end
    assert(shifted(true,false),"trim should follow the wall")
    assert(not shifted(false,false),"single ink cannot establish a join")
    assert(not shifted(true,true),"preserve the marking on the floor")
end

-- A long counter can leave more half-shaded stamps than clean ones.
-- Recover the whole perimeter and the backing beneath the exit rugs.
do
    local g=room()
    local clean,half,full={extent={n=256}},{extent={n=256}},{}
    for i=0,255 do
        local light=(i%4<2)
        clean[i]=light and 0xe6de9c or 0xdec56a
        full[i]=light and 0xdec56a or 0xbda452
        half[i]=i<128 and full[i] or clean[i]
    end
    half[20],full[20]=0xbda452,0xbda452
    local a,b=g:put(3,3,0,clean),g:put(2,2,0,half)
    local edge=g:put(0,4,0,full)
    local plain={[a.mid]={3,3},[b.mid]={2,2}}
    plain.base=plain[b.mid]
    local recover=Flooring.new(g,plain,{[a.mid]=8,[b.mid]=14},{})
    assert(plain.base==plain[a.mid],"clean backing for door rugs")
    assert(recover(0,4,edge,nil,false,true)==plain[a.mid],"remove both halves of a perimeter shadow")
    assert(not recover(0,4,edge,nil,false,false),"leave isolated floor art intact")
end

-- A rug edge can tie the boards in a small room and reach the count
-- first in scan order. Back walls and doorways with the boards unless
-- a patterned floor outnumbers every plain material.
do
    local inks={0xe6de9c,0xdec56a,0xc5ac62,0xbda452}
    local function board(i) return inks[1+math.floor(i/16)%4] end
    local function check(repeats,expected,message)
        local g=room()
        local boards,edge,pattern={extent={n=256}},{extent={n=256}},{extent={n=256}}
        for i=0,255 do
            local j=math.floor(i/16)
            boards[i]=board(i)
            edge[i]=j<3 and board(i) or j==3 and 0x737373 or j<6 and 0xf6e652 or 0x5a7bb4
            pattern[i]=0x5a7bb4+(i%6)*0x081008
        end
        local a,b=g:put(5,4,0,boards),g:put(2,3,0,edge)
        local c=g:put(1,1,0,pattern)
        local plain={[a.mid]={5,4},[b.mid]={2,3},[c.mid]={1,1}}
        local counts={[a.mid]=4,[b.mid]=4}
        if repeats then counts={[a.mid]=3,[c.mid]=repeats} end
        plain.base=plain[repeats and c.mid or b.mid]
        Flooring.new(g,plain,counts,{})
        assert(plain.base==plain[expected=="boards" and a.mid or c.mid],message)
    end
    check(nil,"boards","a rug edge must not become the room backing")
    check(40,"pattern","keep a patterned floor that outnumbers the boards")
end

-- Footprints cross the shadow band below a wall. Relight the shaded
-- boards around them so the band matches its recovered neighbours,
-- but leave the marks, furniture art and partial shadows painted.
do
    local ink={A=0xc5bd8b,B=0x94835a,C=0xd5d594,D=0xac9c73,E=0x7b7b7b}
    local function stamp(rows)
        local t={extent={n=256}}
        for j=0,15 do for i=0,15 do t[j*16+i]=ink[rows[j+1]:sub(i+1,i+1)] end end
        return t
    end
    local clean=stamp({"AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","BBBBBBBBBBBBBBBB",
        "CCCCCCCCCCCCCCCC","CCCCCCCCCCCCCCCC","CCCCCCCCCCCCCCCC","DDDDDDDDDDDDDDDD",
        "AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","BBBBBBBBBBBBBBBB",
        "CCCCCCCCCCCCCCCC","CCCCCCCCCCCCCCCC","CCCCCCCCCCCCCCCC","DDDDDDDDDDDDDDDD"})
    local shadeRows={"DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","EEEEEEEEEEEEEEEE",
        "AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","BBBBBBBBBBBBBBBB",
        "DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","DDDDDDDDDDDDDDDD","EEEEEEEEEEEEEEEE",
        "AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","AAAAAAAAAAAAAAAA","BBBBBBBBBBBBBBBB"}
    local shaded=stamp(shadeRows)
    local prints=stamp({"DDDDDDDEDDDDDDDD","DDDDEEDEEDDDDDDD","DDDDEEEEEDDDDDDD","EEEEEEEEEEEEEEEE",
        "AAAEEEEEEEDAAAAA","AAAAEEEEEEDAAAAA","AAAAAABEEDAAAAAA","BBBBBBBBBBBBBBBB",
        "DDDDDDDDDDDEDDDD","DDDDDDDDEEDEEDDD","DDDDDDDDEEEEEEDD","EEEEEEEEDEEEEEEE",
        "AAAAAAAEEEEEEEDA","AAAAAAAAEEEEEEDA","AAAAAAAAAAEEEDAA","BBBBBBBBBBBBBBBB"})
    local function relit(tile)
        local g=room()
        local a,b=g:put(5,6,0,clean),g:put(0,4,0,shaded)
        g:put(2,1,7)
        local c=g:put(2,2,0,tile)
        local plain={[a.mid]={5,6},[b.mid]={0,4},[c.mid]={2,2}}
        plain.base=plain[a.mid]
        local recover,_,_,clear=Flooring.new(g,plain,{[a.mid]=8,[b.mid]=3,[c.mid]=1},{})
        assert(clear(b.mid)==plain[a.mid],"the shaded boards must recover")
        local points={}
        art.extend=function(_,u,v,colour) points[#points+1]={u,v,colour} end
        local base=recover(2,2,c,nil,false,false)
        art.extend=nil
        for _,p in ipairs(points) do
            local i,j=p[1]-32,p[2]-32
            assert(i>=0 and i<16 and j>=0 and j<16,"relight only the stamp's own texels")
            assert(tile[j*16+i]==shaded[j*16+i] and p[3]==clean[j*16+i],"keep the marks")
        end
        return base,#points
    end
    local base,n=relit(prints)
    assert(base==nil and n==196,"relight the boards around footprints")
    -- A deeper shadow over one quadrant follows the shade ramp.
    local step={[ink.A]=ink.D,[ink.D]=ink.B}
    local partial,drawer={extent={n=256}},{extent={n=256}}
    for k=0,255 do
        local i,j=k%16,math.floor(k/16)
        partial[k]=(i>=8 and j>=8) and step[shaded[k]] or shaded[k]
        drawer[k]=prints[k]==shaded[k] and shaded[k] or 0x52526a
    end
    local _,marks=relit(partial)
    assert(marks==0,"a partial shadow is not a mark")
    base,n=relit(drawer)
    assert(base==nil and n==0,"furniture art stays on its painted floor")
end

-- A patterned carpet can have a separate shadow palette. Keep the
-- pattern in phase, including where a sill occupies one corner.
do
    local plan=room()
    local carpet,shade,sill,mark,alternate={extent={n=256}},{},{},{},{}
    for i=0,255 do
        local motif=i%3==0
        carpet[i]=motif and 0xf6d5ac or 0xff9483
        alternate[i]=motif and 0xcdac73 or 0xcd6a5a
        shade[i]=i%16<8 and alternate[i] or carpet[i]
        sill[i]=i<128 and i%16<8 and 0x629cac or shade[i]
        mark[i]=shade[i]
    end
    mark[220]=0x123456
    local donor=plan:put(5,6,0,carpet)
    local strip=plan:put(0,3,0,shade)
    local mixed=plan:put(1,3,0,sill)
    local rug=plan:put(0,4,0,mark)
    local other=plan:put(0,5,0,alternate)
    local plain={[donor.mid]={5,6}}
    local recover=Flooring.new(plan,plain,{[donor.mid]=10},{})
    assert(recover(0,3,strip,nil,false,true)==plain[donor.mid],"independent carpet colours")
    assert(not recover(0,4,rug,nil,false,true),"preserve the ink on a marked carpet")
    plan:put(0,4,7)
    assert(not recover(0,5,other,nil,false,true),"preserve a different full carpet colour")
    assert(not recover(1,3,mixed,nil,false,true),"a mixed tile must be below a fixture")
    plan:put(1,2,7)
    local sample=recover(1,3,mixed,nil,false,false)
    assert(sample==plain[donor.mid] and mixed.floorTrim[1]==.5 and mixed.floorTrim[2]==0)
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    Flooring.underWall(m,1,3,mixed,sample,plain[donor.mid])
    assert(#m.vertices==12 and m.vertices[1][4]==1 and m.vertices[1][5]==3,"keep the sill")
    assert(m.vertices[5][4]==5 and m.vertices[5][5]==6.5 and m.vertices[9][4]==5.5,"preserve pattern phase")
end

-- A repeated half stamp establishes the palette for a full shadow
-- with a cool outline. A lone inlay or an extra detail must survive.
do
    local function recoverShadow(repeats,mark,joins)
        local g=room()
        local floor,half,solid={extent={n=256}},{extent={n=256}},{}
        local inks={0xd5ac5a,0xac835a,0x947352}
        local shades={0x947352,0x6a5a52,0x52526a}
        for i=0,255 do
            local k=i%3+1
            floor[i],solid[i]=inks[k],shades[k]
            half[i]=i<128 and solid[i] or floor[i]
        end
        if joins then
            for _,offset in ipairs({0,128}) do
                floor[offset],half[offset],solid[offset]=0x737373,0x737373,0x737373
            end
            for i=1,joins do
                floor[i],half[i],solid[i]=0xaca49c,0x737373,0x737373
            end
        end
        if mark then solid[60]=0xffffff end
        local ref=g:put(3,3,0,floor)
        local band=g:put(1,2,0,half)
        local edge=g:put(0,4,0,solid)
        local plain={base={3,3},[band.mid]={1,2}}
        plain[ref.mid]=plain.base
        local recover=Flooring.new(g,plain,{[ref.mid]=12,[band.mid]=repeats},{})
        return recover(0,4,edge,nil,false,true)==plain.base
    end
    assert(recoverShadow(2),"missing full wall shade")
    assert(recoverShadow(2,false,2),"recover sparse grout joins")
    assert(not recoverShadow(2,false,10),"preserve a fifth pattern colour")
    assert(not recoverShadow(1),"unconfirmed floor recolour")
    assert(not recoverShadow(2,true),"preserve the marking")
end

-- A darker green carpet can gain one blue level. On tiled floors
-- the grout can gain one red level alongside a regular two-step ramp.
do
    local function strip(clean,shade,region)
        local plan=room()
        local stampArt,paint={extent={n=256}},{}
        for i=0,255 do
            local j=i%#clean+1
            stampArt[i]=clean[j]
            paint[i]=region(i%16,math.floor(i/16)) and shade[j] or clean[j]
        end
        local donor=plan:put(3,3,0,stampArt)
        local edge=plan:put(0,4,0,paint)
        local plain={[donor.mid]={3,3}}
        local recover=Flooring.new(plan,plain,{[donor.mid]=12},{})
        return recover(0,4,edge,nil,false,true)==plain[donor.mid]
    end
    local carpet={0xadce31,0x84b531}
    local shade={0x84b531,0x5a9c3a}
    local orange={0xffce8c,0xe69442}
    local deep={0xe69442,0xb56319}
    for _,region in ipairs({
        function(_,z) return z<8 end,
        function(x) return x<8 end,
        function(x,z) return x<8 or z<8 end,
        function(x,z) return x<8 and z<8 end
    }) do
        assert(strip(carpet,shade,region),"recover tinted carpet border")
        assert(strip(orange,deep,region),"recover high-contrast elevator border")
        assert(strip({0xadd6ff,0x8cbdf7,0x63b5e6},{0x8cbdf7,0x7badde,0x6b94d6},region),"recover tinted grout")
    end
    local function half(_,z) return z<8 end
    assert(not strip(carpet,{0x73a529,0x5a9c3a},half),"unrelated tint without a shared ramp")
    assert(not strip(carpet,{0x84b531,0x5a9c42},half),"larger hue change")
    assert(not strip(carpet,{0x84b531,0x52bd3a},half),"two channels rise")
    assert(not strip({0xadce31,0x84b539},{0x84b539,0x5a9c42},half),"two tinted inks")
    assert(not strip(orange,{0xe69442,0xb55219},half),"two high-contrast steps")
    assert(not strip(orange,deep,function() return true end),"solid orange inlay")
    assert(not strip(orange,deep,function(x,z) return z<8 or x==5 end),"orange tile marking")
    assert(not strip(carpet,shade,function() return true end),"full recolour")
    assert(not strip(carpet,shade,function(x,z) return x<8 or z==9 end),"preserve the extra stripe")
    local dotted,tinted={},{}
    for i=1,31 do
        local ink=(i-1)%2+1
        dotted[i],tinted[i]=carpet[ink],shade[ink]
    end
    dotted[32],tinted[32]=0xeeeeee,shade[1]
    assert(strip(dotted,tinted,half),"recover the shaded half of a dotted carpet")
    assert(not strip(dotted,tinted,function() return true end),"darker accents do not make a recolour partial")
end

-- Grates beside crates and desks share three inks. Only the thin outer
-- bevel turns grey in shade. Keep the two-tone bars and bevel intact.
do
    local function recoverGrate(region,alter)
        local plan=room()
        local clean,shade={extent={n=256}},{}
        local ramp={0xc5c59c,0xa5a563,0x848452,0x7b7b7b}
        for i=0,255 do
            local x,z=i%16,math.floor(i/16)
            local bevel=x==15 and z>0 or z==15 and x>0
            local ink=bevel and 3 or (x==0 or z==0 or (z+1)%4<2) and 2 or 1
            clean[i]=ramp[ink]
            shade[i]=ramp[region(x,z) and ink+1 or ink]
        end
        if alter then alter(clean,shade) end
        local donor=plan:put(3,3,0,clean)
        local edge=plan:put(2,2,0,shade)
        plan:put(2,1,7)
        local plain={[donor.mid]={3,3}}
        local recover=Flooring.new(plan,plain,{[donor.mid]=12},{})
        return recover(2,2,edge,nil,false,false)==plain[donor.mid] and not edge.floorTrim
    end
    local function top(_,z) return z<8 end
    local function left(x) return x<8 end
    assert(recoverGrate(top),"grate below a crate")
    assert(recoverGrate(left),"grate beside a desk")
    assert(recoverGrate(function(x,z) return z<8 or x<8 end),"grate inside corner")
    assert(recoverGrate(function(x,z) return z<8 and x>z end),"diagonal grate edge")
    assert(not recoverGrate(function() return true end),"solid grate recolour")
    assert(not recoverGrate(function(x,z) return z<8 and x>z+1 end),"unrelated diagonal")
    assert(not recoverGrate(top,function(_,s) s[34]=0x123456 end),"floor decal")
    assert(not recoverGrate(top,function(_,s) s[104]=0x848452 end),"different bar colour")
    assert(not recoverGrate(left,function(_,s)
        for i=241,247 do s[i]=0x7b7b84 end
    end),"coloured edge")
    assert(not recoverGrate(top,function(c,s)
        c[31],c[33],s[31],s[33]=c[33],c[31],s[33],s[31]
    end),"bevel ink inside a bar")
end

-- Ship planks use a third ink at the end of a board. Its darker
-- outline has a higher blue channel than the unshadowed nail.
do
    local plan=room()
    local boards,shade={extent={n=256}},{}
    for i=0,255 do
        boards[i]=i%4==0 and 0xa48b52 or 0xcdb47b
        shade[i]=i<128 and (i%4==0 and 0x836229 or 0xa48b52) or boards[i]
    end
    boards[19],shade[19]=0x836229,0x52526a
    local donor=plan:put(3,3,0,boards)
    local strip=plan:put(2,2,0,shade)
    plan:put(2,1,7)
    local grout={}
    for i=0,255 do grout[i]=shade[i] end
    grout[63]=0x836229
    local skipped=plan:put(0,2,0,grout)
    local plain={[donor.mid]={3,3}}
    local recover=Flooring.new(plan,plain,{[donor.mid]=8},{})
    assert(recover(2,2,strip,nil,false,false)==plain[donor.mid] and not strip.floorTrim,"recover all three board colours")
    assert(recover(0,2,skipped,nil,false,true)==plain[donor.mid],"one intersection skips a shade on the same ramp")
end
-- A blank margin above a mounted frame must not interrupt the wall band,
-- including when the first panel of the run is a window.
do
    local function plan(left,margin,mount)
        local g=room()
        for x=1,6 do
            local c=g:put(x,1,7,function(_,y) return y==0 and 1 or y<4 and 2 or 3 end)
            c.wallRows,c.wallOwner,c.wallFront=2,1,2
            g:put(x,2,7).wallOwner=1
            if x==left or x==left+1 then
                c.extent.t,c.extent.n=margin,256-margin*16
                c.underlay=mount
            end
        end
        Cornice.plan(g,{},8)
        local cap=g:at(1,1).wallCap
        for x=2,6 do assert(g:at(x,1).wallCap==cap) end
        return cap
    end
    local frame={owner="fixtures.lua",top=1,art={0,2,32,28}}
    for _,x in ipairs({1,3}) do
        local cap=assert(plan(x,2,frame))
        assert(cap.start==0 and cap.fold==4/16 and cap.front==2)
        assert(near((cap.front-cap.back)*Mesh.indoorDepth,4/16) and near(cap.height*Mesh.indoorRise,28/16))
        assert(not plan(x,2,nil) and not plan(x,3,frame))
    end
end

-- Lookout frames start below two rows of matte. Cropping into the
-- actual frame must still prevent a mount on an incomplete wall.
do
    local g=room()
    g.primary="house"
    for j,row in ipairs({{0x2a8,0x2a9},{0x2b0,0x2c1},{0x2b8,0x2c9}}) do
        for i,id in ipairs(row) do
            local c=g:put(i,j,j==3 and 0 or 7)
            c.pair,c.mid=g.primary,id
            if j==1 then c.extent.t,c.extent.n=2,224 end
        end
    end
    function g:motif(_,rows)
        assert(rows[2][1]==0x2b0 and rows[2][2]==0x2b1)
        return 0,0
    end
    function g:sample(id) return id,0 end
    import("catalogue").scan(g)
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    local p=import("parts").at(m,g,1,2,1,1)
    local e=g:at(2,1).extent
    e.t,e.n=3,208
    assert(not import("fixtures").wallMount(p,2.45))
    e.t,e.n=2,224
    assert(import("fixtures").wallMount(p,2.45))
    for i=1,2 do
        assert(g.panel[g.key(i,1)]==0x287 and g.panel[g.key(i,2)]==0x28f)
        assert(g:at(i,2).wallFloor[1]==0x2b7+i)
    end
end

-- The Mansion's cap and the first two cells of a return both project
-- onto the same depth row. No wall should extend north of that joint.
for _,turn in ipairs({{0x2e3,0x2a0,0x2e4,0x2a4},{0x32d,0x335,0x32e,0x336}}) do
    local estate=import("mansion")
    local A=import("architecture")
    local g,paint=room(),{}
    g.primary=estate.pair
    function g:sampleOr(_,x,z) return x,z end
    for z=0,9 do
        for x=0,7 do g:put(x,z,0).mid=0x284 end
    end
    for x=1,5 do
        g:put(x,1,7).mid=x==3 and 0x2f7 or 0x2a2
        g:put(x,2,7).mid=0x2aa
        g:put(x,3,7).mid=0x2b2
    end
    for z=2,6 do g:put(3,z,7).mid=0x2b4 end
    -- Both outer walls fold at the rear but continue straight across
    -- the second room's header. Their painted strips are half a tile.
    for _,x in ipairs({0,7}) do
        local ids=x==0 and {0x2a0,0x2a8,0x2a8,turn[1],turn[2],0x2a8}
            or {0x2a4,0x2ac,0x2ac,turn[3],turn[4],0x2ac}
        for z,id in ipairs(ids) do
            g:put(x,z,7,stripes,x==0 and 8 or 0).mid=id
            g.sources.test[id]=stripes
        end
    end
    paint[g.key(6,3)]={6,1}
    g:at(6,1).mid=0x287
    g:at(6,2).mid=0x285
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    estate.plan(m,g,paint,{base=42,[0x286]=43,[0x284]=44})
    Walls.plan(g,paint,g.z1)
    assert(paint[g.key(6,1)]==43 and paint[g.key(6,2)]==44 and paint[g.key(6,3)]==43,"painted doorway shadows")
    local crown,outer={},{[.5]={},[7.5]={}}
    for _,v in ipairs(m.vertices) do
        if outer[v[1]] and near(v[2],31/Mesh.indoorRise/16) then outer[v[1]][v[3]]=true end
        assert(v[3]>=3 and v[3]<=7,"unfolded return")
        if v[2]>31/Mesh.indoorRise/16 then
            assert(v[9]<0,"unfolded corner painted on the lid")
            if v[1]<1 and v[3]>=4 and v[3]<=6 then
                assert(v[3]%1==0,"false elbow on straight return")
            end
            crown[v[1]]=true
        end
    end
    for _,x in ipairs({0,7}) do
        for z=1,6 do
            local c=g:at(x,z)
            assert(A.half(c,c.extent.l) and (z==1 or A.continues(g,x,z,c.extent.l)))
            local owner=math.max(z,3)
            assert(c.wallOwner==owner and not c.sideWall and not c.wallRows,"lost return ownership")
            assert((c.wall or false)==(z==owner) and g:at(x,owner).wall,"folded header has no support")
            local profile=outer[x+.5]
            assert(profile[owner] and profile[owner+1],"gap in an exterior return")
        end
    end
    for x=1,6 do assert(crown[x],"missing cap") end
    assert(paint[g.key(3,6)]==42 and not paint[g.key(4,6)])
end
-- A side shutter ends at a post that continues across the two
-- displaced rows of a four-way join. Check the lid through its centre.
do
    local estate=import("mansion")
    local g=room()
    g.primary=estate.pair
    function g:sampleOr(_,x,z) return x,z end
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do g:put(x,z,0).mid=0x286 end
    end
    for _,x in ipairs({1,3}) do g:at(x,2).mid=0x2a2 end
    for i,id in ipairs({0x372,0x2ef,0x2f7,0x2b4,0x2b4,0x2b4}) do
        g:at(2,i-1).mid=id
    end
    for i,id in ipairs({0x2ec,0x2f6,0x2ed,0x2f5,0x2b4}) do g:at(5,i-1).mid=id end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    estate.plan(m,g,{},{base=42})
    assert(g:at(5,1).wallOwner==3 and g:at(5,2).wallOwner==2 and g:at(5,2).wall,"crossing return folded into header")
    local spans={}
    for i=1,#m.vertices,4 do
        local a,b=m.vertices[i],m.vertices[i+2]
        if a[2]>31/Mesh.indoorRise/16 and a[1]<2.25 and b[1]>2.25 then
            for pixel=a[3]*16,b[3]*16-1 do spans[pixel]=true end
        end
    end
    for pixel=32,79 do assert(spans[pixel],"break in shutter post at folded header") end
end
-- The Power Plant paints a T two rows above its footprint. Its stem
-- crosses the horizontal lid, and two fixtures obscure the front.
do
    local plant=import("powerplant")
    local g,paint=room(),{}
    g.primary,g.layout=plant.pair,{width=8,height=10}
    function g:motif(pair,rows)
        assert(pair==self.primary and rows[1][1]==0x28d and rows[2][1]==0x295)
        return 3,3
    end
    local function put(x,z,id,coll,half)
        local c=g:put(x,z,coll or 7,stripes,half)
        c.mid,c.pair,c.beh=id,g.primary,8
        return c
    end
    for z=0,9 do for x=0,7 do put(x,z,0x29f,0x2b) end end
    put(3,0,0x290,0x2b)
    put(3,1,0x298)
    for x,id in ipairs({0x2a1,0x2a2,0x2a4,0x2a2,0x2a3}) do
        put(x,2,id,x~=3 and 0x2b or 7)
        put(x,3,0x28d)
        put(x,4,0x295)
    end
    put(2,4,0x2ee).stamp="console"
    put(4,4,0x2e8)
    g.panel[g.key(4,4)]=0x295
    put(6,2,0x2a2,0x2b)
    put(6,3,0x28d) -- no solid support below
    for z=2,4 do put(7,z,0x297,7,0) end
    put(2,9,0x2aa)
    put(6,9,0x2ac)
    for x=3,5 do put(x,9,0x2c6+x).fringe=true end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    plant.plan(m,g,paint,{base=42,[0x29f]=43})
    assert(g:at(1,2).wallOwner==4 and not g:at(1,2).wall and paint[g.key(1,2)]==43,"lid left in walking lane")
    assert(not g:at(6,2).wallOwner and not g:at(6,4).wall,"wall across unsupported floor")
    for z=2,4 do
        local c=g:at(3,z)
        assert(c.wall and c.wallOwner==z,"stem lost at junction")
    end
    local area,perimeter,sills,front=0,0,0,{}
    for i=1,#m.vertices,4 do
        local a,b=m.vertices[i],m.vertices[i+2]
        if a[3]>=9 then
            assert(math.max(a[1],b[1])<=3 or math.min(a[1],b[1])>=6,"sill across exit mat")
            if a[7]==1 then sills=sills+1 end
        elseif a[7]==1 then
            assert(near(a[2]*Mesh.indoorRise,2*Mesh.indoorDepth) and a[5]==a[3]-2,"misaligned lid")
            assert(a[1]<7 or b[1]==7.5,"outer return widened")
            area=area+(b[1]-a[1])*(b[3]-a[3])
        else
            perimeter=perimeter+math.abs(b[1]-a[1])+math.abs(b[3]-a[3])
            if a[8]==1 and a[3]==5 then
                assert(a[5]==3 and b[5]==5,"wrong wall courses")
                front[a[1]]=a[4]
            end
        end
    end
    -- Seven joined squares have sixteen exposed edges. The isolated
    -- half-width return adds three more units of exposed wall.
    assert(area==7.5 and perimeter==19 and sills==2,"missing lid, internal face or broken sill")
    assert(front[1]==1 and front[5]==5 and front[2]==3 and front[4]==3,"wrong backing beside a fixture")
    local panel=Mesh.new(m.texture)
    import("motifs").panel(panel,g,2,4,18,8)
    assert(#panel.vertices>0,"missing control panel")
    for _,v in ipairs(panel.vertices) do
        assert(v[3]>=5 and v[3]<=5.5,"control panel buried in wall or blocking the aisle")
    end
end
-- The two halves of the electrical box must lift off the same wall.
-- Check the projected bottom edge, including the depth of the lid.
do
    local plant,catalogue=import("powerplant"),import("catalogue")
    local g=room()
    g.primary,g.layout=plant.pair,{width=8,height=10}
    function g:motif() return 5,0 end
    for z=0,9 do for x=0,7 do
        local c=g:put(x,z,0x2b)
        c.mid,c.pair=0x29f,g.primary
    end end
    for z,id in ipairs({0x2a2,0x2b9,0x2ba}) do
        local c=g:at(2,z)
        c.mid,c.coll=id,z==1 and 0x2b or 7
    end
    catalogue.scan(g)
    local box=catalogue.anchor(g,2,3)
    assert(box and box.root=="power_box" and box.art[4]==14)
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    plant.plan(m,g,{},{base=42})
    local backing,door,latch,low=false,0,0,math.huge
    for _,v in ipairs(m.vertices) do
        if v[9]==Mesh.wallArt then
            if v[8]==1 then
                assert(v[4]>=5,"flat box left behind the case")
                backing=true
            end
        else
            local depth=(v[3]-4)*16
            assert(depth>=0 and depth<4 and v[1]>=2.125 and v[1]<=2.875)
            low=math.min(low,16*v[2]*Mesh.indoorRise/Mesh.indoorDepth-depth)
            if v[9]==21 and v[8]>.99 then
                if near(v[13],2+5/16) then door=depth end
                if near(v[13],2+10/16) then latch=depth end
            end
        end
    end
    assert(backing and box.drawn and near(low,8),"case shifted over the baseboard")
    assert(door>3 and latch>door,"flat door or missing latch")
    g:at(2,2).mid=0x28d
    catalogue.scan(g)
    assert(not catalogue.anchor(g,2,3),"box without a lid")
end
-- Wall openings: a walk-through warp painted as a dark hole is cut out of
-- the face and given depth. Cast reference-pitch rays through the room and
-- require the original pixels everywhere, with the hole really open.
do
    local Openings=import("openings")
    local function noop() end
    local skip={draw=noop,populate=noop,plan=noop,fit=noop,indoor=noop,wallMount=noop}
    local Interior=assert(loadfile("mods/papermon/interior.lua"))({},function(name) return modules[name] or skip end)
    local dark,rim,wallpaper,floor=2,3,4,8
    -- Map pixels around the warp at (3,2); rows count from the top of (3,1).
    local function jagged(px,j)
        local spans={[10]={52,58},[11]={50,60},[12]={50,60}}
        local s=spans[j] or j>=13 and {47,64}
        if j>=29 then return px>=47 and px<=64 and rim or nil end
        if j>=25 then return px>=47 and px<=64 and ((px+j)%2==0 and dark or rim) or nil end
        if s and px>=s[1] and px<=s[2] then return dark end
        if s and (px==s[1]-1 or px==s[2]+1) or j==9 and px>=51 and px<=59 then return rim end
    end
    local function square(px,j)
        if j>=29 then return px>=47 and px<=64 and rim or nil end
        if j>=12 and px>=47 and px<=64 then return dark end
        if j>=10 and px>=45 and px<=66 then return 5 end
    end
    -- Dark corners flank a lintel below the light. The opening begins
    -- one pixel lower, in the bottom two tiles of the striped wall.
    local function gate(px,j)
        if j>=12 and px>=47 and px<=64 then
            if j==12 and px>=50 and px<=61 then return rim end
            if j>=29 and px>47 and px<64 then return floor end
            return dark
        end
        return wallpaper+stripes(px)
    end
    local function build(shape,behaviour,tall)
        local g=room()
        g.layout={width=7,height=9}
        g.def={midLayout=g.layout}
        for z=0,9 do for x=0,7 do g:put(x,z,255).void=true end end
        local first=tall and 2 or 1
        if tall then
            for x=1,6 do
                local head=g:put(x,1,7,croppedLid)
                head.mid=g.key(1,1)
                head.extent.t,head.extent.n=5,11*16
            end
        end
        for z=first,6 do
            for x=1,6 do
                local wall=z<=first+1
                local c=g:put(x,z,wall and 7 or 0,function(i,j)
                    if not wall then return floor end
                    local row=(z-first)*16+j
                    if not tall and row<4 then return ({7,6,9,9})[row+1] end
                    return shape(x*16+i,row) or wallpaper
                end)
                if x==3 and z==first+1 then c.coll,c.beh=tall and 0x71 or 0x72,behaviour end
            end
        end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        m.solids={}
        Interior.draw(m,g)
        return g,m
    end
    -- Nearest textured hit along the view ray through screen row Y.
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local function cast(g,m,X,Y)
        local best,hit=-math.huge
        local vs,is=m.vertices,m.indices
        for t=1,#is,3 do
            local A,B,C=vs[is[t]],vs[is[t+1]],vs[is[t+2]]
            local function screen(v) return v[1],v[3]*depth-v[2]*rise,v[3]*rise+v[2]*depth end
            local ax,ay,ad=screen(A)
            local bx,by,bd=screen(B)
            local cx,cy,cd=screen(C)
            local den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
            if math.abs(den)>1e-12 then
                local w1=((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/den
                local w2=((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/den
                local w3=1-w1-w2
                local d=w1*ad+w2*bd+w3*cd
                if w1>=-1e-9 and w2>=-1e-9 and w3>=-1e-9 and d>best+1e-7 then
                    best=d
                    if A[9]<0 then hit=false
                    else
                        local u=w1*A[4]+w2*B[4]+w3*C[4]
                        local v=w1*A[5]+w2*B[5]+w3*C[5]
                        u=math.max(A[13],math.min(A[15]-1e-9,u))
                        v=math.max(A[14],math.min(A[16]-1e-9,v))
                        local px,py=math.floor(u*16),math.floor(v*16)
                        local c=g:at(math.floor(px/16),math.floor(py/16))
                        hit=g.sources.test[c.mid](px%16,py%16)
                    end
                end
            end
        end
        return hit
    end
    local function native(g,m,shape,f)
        for j=4,31 do
            for px=42,69 do
                -- The face plane carries row j at its reference height.
                local y=(32-j-.5)/16/rise
                local Y=f*depth-y*rise
                local want=shape(px,j) or wallpaper
                assert(cast(g,m,(px+.5)/16,Y)==want,("opening pixel %d,%d differs at the reference pitch"):format(px,j))
            end
        end
    end
    local function faceCovers(m,x,y,f)
        for i=1,#m.vertices,4 do
            local a,c=m.vertices[i],m.vertices[i+2]
            if a[3]==f and c[3]==f and a[9]==Mesh.wallArt and math.min(a[1],c[1])<x and math.max(a[1],c[1])>x
                and math.min(a[2],c[2])<y and math.max(a[2],c[2])>y then return true end
        end
        return false
    end
    for _,case in ipairs({{jagged,7,true},{square,3,false},{gate,3,false,true}}) do
        local shape,rows,irregular,tall=unpack(case)
        local g,m=build(shape,Openings.behaviour,tall)
        local cap=g:at(1,1).wallCap
        assert(cap and cap==g:at(6,1).wallCap,"one lid across the opening")
        local f=cap.front
        assert(f==(tall and 4 or 3) and g:at(3,1).wallRows==f-1,"opening moved the wall")
        local op=g:at(3,1).opening
        assert(op and #g.openings==1,"warp hole not traced")
        assert(op.z==f-2 and op.floor==rows and op.irregular==irregular,"traced outline")
        assert(op.l==47 and op.r==65,"wrong door width")
        if tall then assert(op.top==13,"lost the lintel between the two dark corners") end
        assert(#Openings.rear(g,1,1,7)==1 and #Openings.rear(g,2,1,7)==0,"wrong rear cut")
        -- No face pixel inside the hole, none lost beside it.
        for j=op.top,31 do
            local s=op.rows[j]
            local y=(32-j-.5)/16/rise
            assert(not faceCovers(m,(s[1]+s[2])/32,y,f),"face left across the hole")
            assert(faceCovers(m,(s[1]-.5)/16,y,f) and faceCovers(m,(s[2]+.5)/16,y,f),"face cut beyond the hole")
        end
        -- The floor carries the threshold, the back face sits behind the lid.
        local D=math.max(rows,math.ceil((f-cap.back)*depth*16-1e-6))/16/depth
        local floorFound,backFound=false,false
        for i=1,#m.vertices,4 do
            local a,c=m.vertices[i],m.vertices[i+2]
            if a[9]==5 and near(a[2],.003) and near(a[3],f-rows/16/depth) and near(c[3],f) then
                assert(near(a[5],f-rows/16) and near(c[5],f),"threshold rows on the opening floor")
                floorFound=true
            end
            if a[9]==Mesh.wallArt and near(a[3],f-D) and near(c[3],f-D) and a[1]==op.l/16 then backFound=true end
            -- The rear closure stays open below the top of the hole.
            if a[9]==Mesh.wallSolid and near(a[3],cap.back) and near(c[3],cap.back) then
                local l,r=math.min(a[1],c[1]),math.max(a[1],c[1])
                assert(not (l<3.5 and r>3.5 and math.min(a[2],c[2])<.5),"rear closure behind the hole")
            end
        end
        assert(floorFound and backFound,"missing opening floor or back")
        assert(f-D<cap.back+1e-9,"opening shallower than the wall")
        native(g,m,shape,f)
    end
    -- An animated door (0x69) keeps its painted face.
    local g,m=build(square,0x69)
    assert(#g.openings==0 and not g:at(3,1).opening)
    assert(faceCovers(m,3.5,1,g:at(3,1).wallCap.front),"animated door was cut")
end
print("Verified wall joins, stairs, sprite scale, trim, open cabin edges, furniture, dividers, floor cuts and painted shadow recovery")
