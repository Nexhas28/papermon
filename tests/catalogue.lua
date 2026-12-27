-- Exercise the production catalogue on synthetic cells without a host.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local C=import("catalogue")
local function grid(pair,rows)
    local g={x0=0,z0=0,x1=#rows[1]-1,z1=#rows-1,primary=pair}
    for _,row in ipairs(rows) do
        for i,id in ipairs(row) do row[i]={pair=pair,mid=id,beh=0,coll=0} end
    end
    function g:at(x,z)
        return rows[z+1] and rows[z+1][x+1]
    end
    function g:mid(x,z)
        local c=self:at(x,z)
        return c and c.mid or -1
    end
    return g
end

-- A painted head over the rail belongs to a carving on the blocked
-- row. The plaque comes from the same material as an exposed plinth.
do
    local g=grid("building__rom_082d50c4",{{0x240,0x240,0x310},{0x290,0x249,0x290}})
    g:at(0,1).coll=7
    assert(#C.scan(g)==2)
    local hidden,shown=C.anchor(g,0,1),C.anchor(g,1,1)
    assert(hidden.root=="gym_statue" and hidden.root==shown.root)
    assert(hidden.art[4]==16 and shown.art[4]==32 and hidden.underlay[1][3]==shown.mid)
    assert(not C.anchor(g,0,0) and not C.anchor(g,2,1))
    g:at(0,1).mid=0x310
    assert(#C.scan(g)==1 and not g:at(0,0).underlay)
end

-- The first foot and the second crown use opposite halves of one
-- walkable cell. Losing one base must not delete its neighbour.
do
    local g=grid("building__rom_082d50c4",{{0x343},{0x349},{0x341},{0x34a},{0x34d}})
    assert(#C.scan(g)==2)
    local rear,front=C.anchor(g,0,1),C.anchor(g,0,4)
    assert(rear.root=="ice_column" and front.root==rear.root)
    assert(rear.art[2]+rear.art[4]==40 and front.top*16+front.art[2]==41)
    assert(not C.anchor(g,0,2))
    g:at(0,4).mid=0x2a8
    assert(#C.scan(g)==1 and C.anchor(g,0,1))
    g:at(0,4).mid=0x34d
    g:at(0,1).mid=0x2a8
    assert(#C.scan(g)==1 and C.anchor(g,0,4))
end

-- Both orientations share the same clean window. A broken support
-- must leave the entire painted motif alone, including the floor.
for side=0,1 do
    local bay=grid("house",{{0x2a8,0x2a9},{0x2b0,0x2b1},{0x2b8,0x2b9}})
    bay:at(side,1).mid=0x2c0+side
    bay:at(side,2).mid=0x2c8+side
    assert(#C.scan(bay)==2)
    local pane=C.anchor(bay,0,0)
    assert(pane.root=="lookout_window" and pane.underlay[side+1][3]==0x2b0+side)
    assert(C.anchor(bay,side,1).root=="binoculars" and bay:at(side,2).underlay==pane)
    bay:at(side,2).mid=0x281
    assert(#C.scan(bay)==0)
end

-- Both backings use the same floor controls. A script opening either
-- gate must release the complete painted span on the next scan.
do
    local pair="building__rom_082d4d7c"
    for _,head in ipairs({{0x290,0x2a0},{0x2c8,0x2c9}}) do
        local g=grid(pair,{head,{0x298,0x2a8}})
        assert(#C.scan(g)==1 and C.anchor(g,0,1).root=="quiz_machine")
        g:at(1,0).mid=0x28b
        assert(#C.scan(g)==0)
    end
    for _,rows in ipairs({{{0x29d,0x29e},{0x2a5,0x2a6}},{{0x297},{0x29f},{0x2a7}}}) do
        local g=grid(pair,rows)
        assert(#C.scan(g)==1 and C.anchor(g,0,0).root=="gym_shutter")
        g:at(0,1).mid=0x281
        assert(#C.scan(g)==0 and not g:at(0,0).object)
    end
    assert(#C.scan(grid("pewter_gym",{{0x2d6},{0x2de}}))==0)
end

local room=grid("player_house",{
    {1,1,0x286,1,1},{0x43,0x44,0x35,0x44,0x46},{0x53,0x45,0x28e,0x45,0x56},
    {0x53,0x45,0x296,0x45,0x56},{0x5b,0x5c,0x5c,0x5c,0x5e}})
assert(#C.scan(room)==2)
local rug=C.anchor(room,0,1)
assert(rug.key=="rug" and room:at(2,1).underlay==rug and C.anchor(room,2,1).key=="console")
room:at(4,4).mid=1
assert(#C.scan(room)==1 and not room:at(2,1).underlay and C.anchor(room,2,1).key=="console")

for _,pair in ipairs({"viridian_outdoor","pallet_outdoor"}) do
    local fences=grid(pair,{{0xe7,0xfd,0xe6}})
    fences.outdoor=true
    assert(#C.scan(fences,true)==3)
    assert(C.anchor(fences,0,0).root=="white_picket_fence" and C.anchor(fences,1,0).root=="white_picket_fence")
    assert(C.anchor(fences,2,0).root=="wooden_fence")
    fences:at(0,0).void=true
    assert(#C.scan(fences)==2 and not fences:at(0,0).object,"rescan kept an old fence assignment")
    local covered=grid(pair,{{0xd6,0xd7,0x227,0xe8,0xf0,0xf5}})
    covered.outdoor=true
    assert(#C.scan(covered)==6)
    for i,box in ipairs({{0,2,16,11,0xe7},{0,2,16,11,0xe7},{8,2,8,11,0xe7},
                         {1,2,14,12,0xe6},{1,0,6,16},{10,0,4,16}}) do
        local obj=C.anchor(covered,i-1,0)
        assert(covered:at(i-1,0).object==obj and obj.mid==covered:mid(i-1,0))
        for j=1,4 do assert(obj.art[j]==box[j],"fence shadow or neighbouring post in cutout") end
        if box[5] then assert(obj.underlay[1][3]==box[5],"obscured fence stamp") end
    end
end
-- Repeated stamps share a trace across patches, including empty ones.
-- Replacing the sheet must pick up the new pixels at the same IDs.
do
    local pair,reads,checks="viridian_outdoor",0,0
    local function scan(sheet)
        local g=grid(pair,{{0xe7,0xe7,0xfd},{0xe7,0xfd,0xfd}})
        g.outdoor,g.sources=true,{[pair]=sheet}
        function g:checkpoint() checks=checks+1 end
        function g:foreground(_,id,_,y)
            reads=reads+1
            return id==0xe7 and y>=sheet.top
        end
        assert(#C.scan(g)==6)
        local trace=import("silhouette")
        for z=0,1 do
            for x=0,2 do
                local obj=C.anchor(g,x,z)
                local art=trace(g,obj,{0,0,16,16,"strip"})
                assert(art[2]==(obj.mid==0xe7 and sheet.top or 0))
            end
        end
    end
    local sheet={top=3}
    scan(sheet)
    local first=reads
    assert(first>0 and checks>=6,"all three catalogue passes must yield between rows")
    scan(sheet)
    assert(reads==first,"repeated fence traces")
    scan({top=7})
    assert(reads==first*2,"stale outline after a tileset change")
end
local indoor=grid("player_house",{{0xf5},{0xfd}})
assert(#C.scan(indoor)==1 and C.anchor(indoor,0,1).root=="plant_pot")

local mixed=grid("pallet_outdoor",{{14,0x2ab,4},{30,0x2ba,5},{20,21,3}})
mixed.outdoor=true
function mixed:pixel(_,id,x,y)
    local ref=({[0x2ab]=15,[0x2ba]=31})[id] or id
    return ref*256+x+y*16
end
assert(#C.scan(mixed)==4)
assert(C.anchor(mixed,0,2).root=="pine_tree" and mixed:at(1,1).underlay==C.anchor(mixed,0,2))
assert(C.anchor(mixed,2,0).root=="red_flowers" and C.anchor(mixed,2,1).root=="shrub")
assert(C.anchor(mixed,2,2).root=="wooden_sign")
do
    -- Alternate foliage on two different banks, a mismatched leaf,
    -- and a walkable stamp with the same colours.
    local g=grid("general__rom_082d4b54",{{0x2f4,0x29f,0x2ab,0x2ac,0x2ad}})
    g.outdoor=true
    for x=0,3 do g:at(x,0).coll=7 end
    function g:pixel(pair,mid,x,y)
        if mid==5 or y<2 or x==0 or mid==0x2ac and x==8 and y==7 then return mid end
        return x+y
    end
    assert(#C.scan(g)==3)
    for x=0,2 do
        local obj=C.anchor(g,x,0)
        assert(obj.root=="shrub" and obj.underlay[1][3]==5)
    end
    assert(not C.anchor(g,3,0) and not C.anchor(g,4,0))
end
local other=grid("pewter_outdoor",{{14,0x2ab},{30,0x2ba},{20,21}})
other.outdoor=true
assert(#C.scan(other)==0,"Pallet composite IDs are local to the pair")
local remapped=grid("other_outdoor",{{14,0x390},{30,0x391},{20,21}})
remapped.outdoor=true
function remapped:pixel(_,id,x,y)
    local ref=({[0x390]=15,[0x391]=31})[id] or id
    return y==0 and 1 or ref*256+x+y*16
end
assert(#C.scan(remapped)==1 and C.anchor(remapped,0,2).root=="pine_tree")
local garden=grid("player_house",{{4,5,14,15},{2,3,30,31},{0,0,20,21}})
assert(#C.scan(garden)==0,"outdoor IDs must not leak indoors")

local pines=grid("viridian_outdoor",{{14,15},{30,31},{22,23},{30,31},{38,39}})
pines.outdoor=true
assert(#C.scan(pines)==2)
local upper,lower=C.anchor(pines,0,2),C.anchor(pines,0,4)
assert(upper.root=="pine_tree" and upper.root==lower.root and upper.builder=="canopy.lua")
assert(upper.underlay[5][3]==38 and lower.underlay[1][3]==14 and pines:mid(0,2)==22)
assert(#C.scan(pines)==2 and C.anchor(pines,0,2).top==0)
pines:at(1,4).mid=0
assert(#C.scan(pines)==1 and not C.anchor(pines,0,4))

-- A roof can replace the whole base, including at a cropped north edge.
local hidden=grid("other_outdoor",{{30,29},{0x301,0x302}})
hidden.outdoor=true
hidden:at(0,0).coll,hidden:at(1,0).coll=7,7
assert(#C.scan(hidden)==1)
local crown=C.anchor(hidden,0,0)
assert(crown.root==upper.root and crown.art==upper.art and crown.underlay==upper.underlay)
assert(hidden:at(1,0).underlay==crown and not hidden:at(0,1).underlay)
hidden:at(1,1).void=true
assert(#C.scan(hidden)==0)
hidden:at(1,1).void=nil
hidden:at(1,0).mid=0
assert(#C.scan(hidden)==0)
hidden:at(1,0).mid=29
function hidden.pixel(_,_,id,x,y)
    local ref=({[0x301]=36,[0x302]=37})[id] or id
    return ref*256+x+y*16
end
assert(#C.scan(hidden)==0,"forest arch already supplies the pine")

-- A roof overlaps only the lower half of the left middle panel.
local partial=grid("other_outdoor",{{0x286,29},{0x28e,0x28c}})
partial.outdoor=true
partial:at(0,0).coll,partial:at(1,0).coll=7,7
function partial.pixel(_,_,id,x,y)
    if id==0x286 and y<8 then id=28 end
    return id*256+x+y*16
end
assert(#C.scan(partial)==1 and C.anchor(partial,0,0).root==upper.root,"missing composite pine")
partial:at(0,0).mid=0x287
assert(#C.scan(partial)==0,"unrelated roof added a pine")

local trade=grid("building__rom_082d4c44",{
    {0x28b,0x28c,0x28d,0x28e},{0x293,0x294,0x295,0x296},{0x29b,0x29c,0x29d,0x29e}})
-- Supply foreground stubs distinct from placement IDs. The projecting
-- fittings share a column with a disconnected, lower chair.
function trade:foreground(_,id,x,y)
    if id==0x28b then return x>=13 and y>=10 end
    if id==0x28e then return x<3 and y>=10 end
    if id==0x293 then return y>=3 and x>=1 and x<=12 end
    if id==0x296 then return y>=3 and x>=3 and x<=14 end
    if id==0x29b then return y<5 and x>=1 and x<=12 end
    if id==0x29e then return y<5 and x>=3 and x<=14 end
    if id==0x28c or id==0x28d then return y>=3 end
    return id==0x294 or id==0x295 or y<8
end
assert(#C.scan(trade)==3)
local machine=C.anchor(trade,1,0)
assert(machine.root=="trade_machine" and machine.builder=="linkroom.lua" and machine.art[3]==38 and machine.art[4]==37)
assert(trade:at(2,2).object==machine)
local orangeLeft,orangeRight=C.anchor(trade,0,1),C.anchor(trade,3,1)
assert(orangeLeft.root=="chair" and orangeRight.root=="chair" and orangeLeft.builder=="seating.lua")
assert(orangeLeft.art[1]==1 and orangeRight.art[1]==3 and orangeLeft.art[4]==18)
trade:at(2,2).mid=0
assert(#C.scan(trade)==2 and not C.anchor(trade,1,0),"incomplete trade machine")
trade:at(0,2).mid=0
assert(#C.scan(trade)==1 and not C.anchor(trade,0,1),"incomplete trade chair")

local recorders=grid("building__rom_082d4c44",{{0x334,0x335,0x336,0x337},{0x33c,0x33d,0x33e,0x33f}})
function recorders:foreground(_,id,_,y) return id>=0x33c or y>=5 end
assert(#C.scan(recorders)==4)
for i,colour in ipairs({"red","green","yellow","blue"}) do
    local obj=C.anchor(recorders,i-1,0)
    assert(obj.root=="recorder_machine" and obj.key=="recorder_machine_"..colour)
    assert(obj.builder=="linkroom.lua")
    assert(obj.art[2]==5 and obj.art[4]==27 and recorders:at(i-1,1).object==obj)
end
recorders:at(0,1).mid=0x33e
assert(#C.scan(recorders)==3 and not C.anchor(recorders,0,0))

do
    local arcade="building__rom_082d4cec"
    local room=grid(arcade,{
        {0x287,0x28d,0x28e,0x28a,0x28b,0x28c,0x28d,0x28e,0x287},
        {0x297,0x2c4,0x2dc,0x299,0x29c,0x299,0x2db,0x314,0x28f},
        {0x29b,0x2a1,0x2a4,0x2a1,0x2a4,0x2a1,0x2a4,0x2a1,0x2a3},
        {0x292,0x290,0x290,0x290,0x290,0x290,0x290,0x290,0x290}})
    assert(#C.scan(room)==6)
    local desk=C.anchor(room,0,0)
    assert(desk.root=="exchange_counter" and desk.art[4]==39)
    for x=2,6,2 do
        assert(C.anchor(room,x,2).root=="exchange_pad" and room:at(x,2).underlay==desk)
    end
    for _,x in ipairs({1,6}) do assert(C.anchor(room,x,0).root=="prize_rack") end
    room:at(8,3).mid=0
    assert(#C.scan(room)==0)
    for _,left in ipairs({true,false}) do
        local rack=grid(arcade,{{left and 0x2da or 0x2ca,0x2cb},{0x2cc,0x2cd},{left and 0x295 or 0x313,0x296}})
        assert(#C.scan(rack)==1 and C.anchor(rack,0,0).root=="prize_rack")
        rack:at(1,2).mid=0
        assert(#C.scan(rack)==0)
    end
end

do
    local bank=grid("building__rom_082d4cec",{
        {0x2aa,0x2b8,0x2b9,0x2ab},{0x2b2,0x2b8,0x2b9,0x2b3},{0x2ba,0x2c0,0x2c1,0x2bb}})
    for z=0,2 do
        bank:at(1,z).coll,bank:at(2,z).coll=7,7
    end
    assert(#C.scan(bank)==12)
    for z=0,2 do
        assert(C.anchor(bank,0,z).root=="arcade_stool" and C.anchor(bank,1,z).back=="left")
        assert(C.anchor(bank,2,z).root=="arcade_cabinet" and C.anchor(bank,3,z).back=="right")
    end
    bank:at(1,2).mid=0
    assert(#C.scan(bank)==6 and not C.anchor(bank,0,0))
    bank:at(3,1).coll=7
    assert(#C.scan(bank)==0)
end

do
    local desk=grid("building__rom_082d4c44",{
        {0x338,0x339,0x33a,0x33b},{0x340,0x341,0x342,0x343},{0x348,0x349,0x34a,0x34b}})
    assert(#C.scan(desk)==1 and C.anchor(desk,0,0).root=="record_desk")
    assert(not C.anchor(desk,3,2) and desk:at(3,2).object==C.anchor(desk,0,0))
    desk:at(1,1).mid=0
    assert(#C.scan(desk)==0 and not C.anchor(desk,3,2))
end

do
    local store="building__rom_082d4e6c"
    local seats=grid(store,{{0x316,0x312},{0x31e,0x31a},{0x326,0x322}})
    assert(#C.scan(seats)==2)
    local left,right=C.anchor(seats,0,0),C.anchor(seats,1,0)
    assert(left.root=="store_bench" and right.root==left.root and left.key~=right.key)
    local desk=grid(store,{
        {0x2cb,0x2cc,0x2cc,0x2cc,0x2cc,0x2cc,0x2cd,0x2ca},
        {0x2d3,0x2d4,0x2d4,0x2d4,0x2d4,0x2d4,0x2d5,0x2c9},
        {0x2db,0x2d9,0x2da,0x2da,0x2da,0x2da,0x2dd,0x2d1},
        {0x2e3,0x2e4,0x2e5,0x2ce,0x2e5,0x2e5,0x2f3,0x2d1},
        {0x2eb,0x2d4,0x2d4,0x2d6,0x2d4,0x2d4,0x2fb,0x2d1},
        {0x2dc,0x2dc,0x2dc,0x2dc,0x2dc,0x2dc,0x2dc,0x2d2}
    })
    desk:at(6,4).beh=0x84
    assert(#C.scan(desk)==3)
    local counter=C.anchor(desk,0,1)
    assert(counter.root=="service_island" and desk:at(6,4).underlay==counter)
    assert(C.anchor(desk,3,3).root=="service_pad" and C.anchor(desk,6,4).root=="store_directory")
    local shelf=grid(store,{{0x2e9,0x304,0x304},{0x2d4,0x2d6,0x2d4}})
    assert(#C.scan(shelf)==1)
    local pad=C.anchor(shelf,1,1)
    assert(pad.root=="service_pad" and pad.art[2]==13 and pad.art[4]==10 and pad.top==0 and pad.h==2)
    assert(shelf:at(1,0).object==pad and not shelf:at(2,0).object)
    local mesh=import("mesh").new({getDimensions=function() return 256,128 end},0,0)
    function desk:contact() end
    local carpet
    local market=assert(loadfile("mods/papermon/market.lua"))({},function(name)
        if name=="fixtures" then return {} end
        return import(name)
    end)
    seats.stand=function(_,x,z,height)
        assert(height==9/16)
        seats:at(x,z).raised=true
    end
    seats.contact=desk.contact
    for x=0,1 do
        assert(market.fit(import("mesh").new({getDimensions=function() return 256,128 end},0,0),seats,x,0,nil,function() end))
        for z=0,2 do assert(seats:at(x,z).raised,"missing bench support") end
    end
    -- The crown narrows toward the wall. The dial has ten upright
    -- source rows, with space below it for the white shelf and cabinet.
    local stand=grid(store,{{0x2ef},{0x2f7},{0x2ff}})
    stand.contact=desk.contact
    C.scan(stand)
    local Mesh=import("mesh")
    local phoneMesh=Mesh.new({getDimensions=function() return 256,128 end},0,0)
    assert(market.fit(phoneMesh,stand,0,1,nil,function() end))
    local rear,front,keys=math.huge,-math.huge,0
    for _,v in ipairs(phoneMesh.vertices) do
        local x,y,z=16*v[1],16*v[2]*Mesh.indoorRise,16*(v[3]-1)
        if y>=23.99 and z<6 then
            assert(x>=4 and x<=13,"square backing behind phone crown")
            rear=math.min(rear,z)
        end
        if v[9]>=0 and x==15 and math.abs(z-(16-4/Mesh.indoorDepth+.04))<.001 then
            assert(math.abs(y-14)<.001 or math.abs(y-24)<.001)
            keys=keys+1
        end
        front=math.max(front,z)
    end
    assert(keys>=2 and math.abs((front-rear)*Mesh.indoorDepth-8)<.1,"phone face or projected depth")
    -- Check each 8x8 quadrant once. Keep the original trim on the
    -- outside and sample the unshadowed repeat on the inside.
    desk.key=function(x,z) return 16*z+x end
    desk.propHeights={}
    local covered,paint={},{}
    function mesh:floor(x,z,w,d,y,u,v)
        assert(y==0)
        for i=x,x+w-.5,.5 do for j=z,z+d-.5,.5 do
            local k=desk.key(i,j)
            assert(covered[k]==nil,"overlapping carpet")
            if u then assert(u==2 and v==2.5) end
            covered[k]=u~=nil
        end end
    end
    assert(market.fit(mesh,desk,0,1,nil,function(_,_,_,_,sample) carpet=sample end,paint))
    for i=0,7.5,.5 do for j=1,5.5,.5 do
        if i>=7 or j>=5 then
            assert(paint[desk.key(math.floor(i),math.floor(j))]==false)
            assert(covered[desk.key(i,j)]==(i<7.5 and j<5.5),"carpet shadow or missing border")
        else assert(covered[desk.key(i,j)]==nil) end
    end end
    assert(carpet[1]==2 and carpet[2]==2.5,"carpet must start below the painted shadow")
    assert(#mesh.indices>0)
    for _,v in ipairs(mesh.vertices) do
        assert(v[1]<=1.1 or v[1]>=5.9 or v[3]<=2.1 or v[3]>=3.9,"counter intrudes into clerk space")
    end
    desk:at(0,0).mid=0
    assert(#C.scan(desk)==1 and C.anchor(desk,6,4).source=="behavior","orphaned counter props")

    -- One desk with a free-standing rounded end. A register pad sits
    -- over the back run and still matches on a partial counter.
    local turn=grid(store,{
        {0x2f2,0x2e9,0x2e9,0x304,0x2e9,0x2e9,0x2e9,0x2ea},
        {0x2eb,0x2d4,0x2d4,0x2d6,0x2d4,0x2d4,0x2d4,0x2d5},
        {0x2c1,0x2c5,0x2c5,0x2c5,0x2c5,0x2c5,0x2c5,0x2dd},
        {0x2c1,0x2c0,0x2c0,0x2c0,0x2c0,0x2c0,0x2c0,0x2e2}
    })
    assert(#C.scan(turn)==2)
    local elbow=C.anchor(turn,0,1)
    assert(elbow.root==counter.root and elbow.key=="sales_counter" and elbow.builder=="storecounter.lua")
    assert(turn:at(7,3).underlay==elbow and turn:at(3,1).underlay==elbow)
    assert(C.anchor(turn,3,1).key=="service_pad" and not C.anchor(turn,7,3))
    turn:at(7,3).mid=0x2c0
    assert(#C.scan(turn)==1 and C.anchor(turn,3,1).key=="service_pad" and not turn:at(7,3).underlay)
end

local phones=grid("building__rom_082d4e6c",{{0x2ef,0x2ef},{0x2f7,0x2f7},{0x2ff,0x2ff}})
phones:at(0,1).beh=0x96
assert(#C.scan(phones)==2)
local phone=C.anchor(phones,0,1)
assert(phone.builder=="market.lua")
assert(phone.root=="pay_phone" and phone.beh==0x96 and phone.art[2]==8 and phone.art[4]==32)
assert(phones:at(0,2).object==phone and C.anchor(phones,1,1).root==phone.root)
phones:at(0,2).mid=0
C.scan(phones)
assert(C.anchor(phones,0,1).source=="behavior","incomplete phone should retain the interaction hint")

-- Neither a detached CRT nor a partial bench may swallow an interaction
-- hint. Both rows of each device belong to the same mounted assembly.
do
    local desk=grid("building__rom_082d4f14",{{0x2c0,0x2c1},{0x2c4,0x2c5},{0x2c2,0x286}})
    desk:at(0,1).beh=0x97
    assert(#C.scan(desk)==2)
    local computer=C.anchor(desk,0,1)
    assert(computer.root=="lab_desk" and computer.beh==0x97 and computer.art[2]==6)
    assert(desk:at(0,0).object==computer and C.anchor(desk,0,2).root=="low_stool")
    desk:at(1,0).mid=0x286
    assert(#C.scan(desk)==2 and C.anchor(desk,0,1).source=="behavior" and not desk:at(0,0).object)
    assert(C.anchor(desk,0,2).key=="safari_stool")

    local bench=grid("building__rom_082d4e6c",{
        {0x2f2,0x30b,0x30c,0x2e9,0x30b,0x30c,0x2ea},
        {0x2eb,0x313,0x314,0x2d4,0x313,0x314,0x2ee}})
    assert(#C.scan(bench)==3 and C.anchor(bench,0,0).root=="demo_counter")
    for _,x in ipairs({1,4}) do
        local station=C.anchor(bench,x,1)
        assert(station.root=="demo_station" and bench:at(x+1,0).object==station)
        assert(bench:at(x+1,1).underlay==C.anchor(bench,0,0))
    end
    bench:at(6,1).mid=0x2c0
    assert(#C.scan(bench)==0,"detached demo stations")
end
local lab=grid("oak_lab",{{0x6d,0x6e,0x293},{0x75,0x76,0x29b},{0x285,0x286,0x80}})
lab:at(0,1).beh=0x97
local objects=C.scan(lab)
assert(#objects==2 and objects[1].key=="lab_desk" and objects[1].owner=="study.lua")
assert(lab:at(1,2).object==objects[1] and not C.anchor(lab,1,2))
assert(C.anchor(lab,2,1).label=="Plant pot" and lab:at(2,0).object==objects[2])
assert(not lab:at(2,2).object,"metatile ID is not a behaviour")
lab:at(0,2).mid=0x7d
assert(C.scan(lab)[2].source=="behavior","mixed laboratory desk feet")
lab:at(1,2).mid=0x7e
local research=C.scan(lab)[1]
assert(research.root=="lab_desk" and lab:at(0,1).object==research and lab:at(1,2).object==research)
lab:at(1,2).pair="house"
lab:at(2,0).void=true
local hints=C.scan(lab)
assert(#hints==1 and hints[1].source=="behavior" and hints[1].label=="Computer" and not hints[1].owner)
assert(not lab:at(0,0).object and not lab:at(2,1).object,"stale match after a layout change")
assert(#C.scan(grid("house",{{0x293},{0x29b}}))==0,"secondary pair leak")
local desk=grid("player_house",{{0x287,0x20},{0x28f,0x86},{0x297,0x5a}})
desk:at(0,0).beh=0x81
assert(#C.scan(desk)==1 and C.anchor(desk,0,1).key=="desk","hint displaced a later anchor")
desk:at(1,1).mid=0
assert(C.scan(desk)[1].source=="behavior","incomplete desk")
local shop=grid("network",{{0x285},{0x62}})
assert(#C.scan(shop)==0)
shop:at(0,1).beh=0x83
assert(C.scan(shop)[1].key=="clinic_pc")
local link=grid("network",{{0x326,0x376},{0x62,0x37e}})
link:at(0,1).beh=0x83
assert(#C.scan(link)==2 and C.anchor(link,1,1).key=="club_return" and C.anchor(link,1,1).w==1)
link:at(1,0).mid=0
assert(#C.scan(link)==1,"require both halves of the desk return")
-- Re-scan each layout through startup and shutdown. Geometry must stay
-- claimed while the screen continues to sample the live tile.
local function powerCycle(g,key,off,on)
    local terminal=key=="clinic_pc" or key=="club_pc"
    if terminal then
        g:at(0,1).beh=0x83
        function g:foreground(_,mid) return mid~=on end
    end
    for _,mid in ipairs({off,on,off,on,off,on,off}) do
        g:at(0,1).mid=mid
        C.scan(g)
        local obj=C.anchor(g,0,1)
        assert(obj and obj.key==key and obj.mid==mid and obj.art,key.." lost its screen")
        assert(g:at(0,0).object==obj and g:at(g.x1,g.z1).object==obj,key.." lost its footprint")
        if terminal then
            for _,span in ipairs(obj.art[5]) do
                assert(span[2]<=8 or span[1]>=24,"screen must retain all 16 columns")
            end
        end
    end
end
powerCycle(shop,"clinic_pc",0x62,0x63)
for _,stamp in ipairs({{"oak_lab",0x304,0x30b},{"building__rom_082d4f74",0x2e0,0x2f0},
    {"building__rom_082d4ecc",0x3ef,0x3f7},{"building__rom_082d5094",0x2cb,0x2cd},
    {"building__rom_082d4cec",0x2fc,0x304}}) do
    local g=grid(stamp[1],{{stamp[2]},{0x62},{stamp[3]}})
    assert(#C.scan(g)==0,"terminal missing its interaction")
    powerCycle(g,"clinic_pc",0x62,0x63)
    if stamp[1]=="building__rom_082d4f74" then
        assert(C.anchor(g,0,1).wallpaper[3]==0x287,"baked shadow in front of the Day Care PC")
    end
    g:at(0,2).mid=0
    assert(C.scan(g)[1].source=="behavior" and not g:at(0,0).object,"incomplete terminal claimed the wall")
end
powerCycle(grid("network",{{0x326},{0x62}}),"club_pc",0x62,0x63)
powerCycle(grid("player_house",{{0x287,0x20},{0x28f,0x86},{0x297,0x5a}}),"desk",0x28f,0x28a)
powerCycle(grid("player_house",{{0x100,0x101},{0x28f,0x289},{0x290,0x291}}),"desk",0x28f,0x28a)
assert(#C.scan(grid("network",{{0x285},{0x63}}))==0,"lit PC bypassed behaviour check")

-- The tower display reuses the tile numbers of the clinic escalator.
-- Both fitted assemblies need complete, pair-specific stamps.
do
    local tower="building__rom_082d5094"
    local function verify(key,az,top,foot)
        local g=grid(tower,{top,foot})
        assert(#C.scan(g)==1)
        local obj=assert(C.anchor(g,0,az))
        assert(obj.root==key and obj.builder=="clinic.lua" and obj.w==2 and obj.h==2)
        assert(g:at(1,1).object==obj and g:at(0,0).object==obj)
        g:at(1,0).pair="network"
        assert(#C.scan(g)==0,"cross-tileset clinic stamp")
        g:at(1,0).pair=tower
        g:at(1,1).mid=0
        assert(#C.scan(g)==0,"incomplete clinic stamp")
    end
    verify("healing_unit",1,{0x2bd,0x2be},{0x2c5,0x2c6})
    verify("healing_monitor",0,{0x2d0,0x2d1},{0x2d8,0x2d9})
end

-- Vase colours are painted directly onto both kinds of clinic counter.
-- A loose end tile alone does not establish a standing vase.
do
    local g=grid("network",{{0x2b9,0x2bc,0x2bc,0x298,0x2bc,0x2bc,0x2bd}})
    assert(#C.scan(g)==3)
    local counter=C.anchor(g,1,0)
    assert(counter.key=="reception" and counter.left==0)
    for _,x in ipairs({0,6}) do
        local vase=C.anchor(g,x,0)
        assert(g:at(x,0).underlay==counter and vase.root=="clinic_vase" and vase.art[2]==-10)
    end
    local gate=grid("network",{{0x330},{0x338},{0x331},{0x2b5},{0x2bd}})
    assert(#C.scan(gate)==2 and C.anchor(gate,0,4).root=="clinic_vase")
    assert(gate:at(0,4).underlay==C.anchor(gate,0,0))
    gate:at(0,0).mid=0
    g:at(1,0).mid=0
    assert(#C.scan(gate)==0 and #C.scan(g)==0)
end

-- Escalator sections advance one per tick, leaving mixed frames.
local function ride(g,key,sections)
    for _,stage in ipairs({2,3,1,3,2,1}) do
        for _,section in ipairs(sections) do
            local x,z=section[1],section[2]
            g:at(x,z).mid=section[stage+2]
            C.scan(g)
            local obj=C.anchor(g,0,0)
            assert(obj and obj.key==key and g:at(x,z).object==obj,key.." lost a moving section")
        end
    end
    g:at(1,2).mid=0
    assert(#C.scan(g)==0,"incomplete escalator")
end
ride(grid("network",{{0x2d0,0x2d1},{0x2d8,0x2d9},{0x2e0,0x2e1}}),"escalator_up",{
    {0,0,0x2d0,0x30a,0x308},{1,0,0x2d1,0x30b,0x309},{0,1,0x2d8,0x312,0x310},{1,1,0x2d9,0x313,0x311}})
ride(grid("network",{{0x2db,0x2dc},{0x2e3,0x2e4},{0x2eb,0x2ec}}),"escalator_down",{
    {0,1,0x2e3,0x316,0x314},{1,1,0x2e4,0x317,0x315},{0,2,0x2eb,0x31e,0x31c}})
local counter=grid("house",{{0x2a4,0x2a5,0x2a5,0x2a6,0x2a4,0x2a5}})
assert(#C.scan(counter)==1 and C.anchor(counter,0,0).w==4 and not counter:at(4,0).object)
local seats={{0x4c,0x4d},{0x54,0x55}}
assert(C.scan(grid("house",seats))[1].key=="dining_table")
assert(#C.scan(grid("pallet_outdoor",{{0x4c,0x4d},{0x54,0x55}}))==0,"wrong primary")
do
    local desk=grid("building__rom_082d4ecc",{{0x2bb,0x2c4},{0x2c3,0x2c4},{0x2c0,0x2c2}})
    local obj=C.scan(desk)[1]
    assert(obj.key=="rocket_computer_desk" and C.anchor(desk,1,1)==obj)
    assert(obj.left==0 and obj.top==0 and obj.art[3]==32 and obj.art[4]==40)
    local solo=grid("building__rom_082d4ecc",{{0x2bb,0x2ba},{0x3f4,0x2ba},{0x2c0,0x2c2}})
    local other=C.scan(solo)[1]
    assert(other.key==obj.key and other.root==obj.root and C.anchor(solo,1,1)==other)
    assert(other.mid==0x2ba and other.art[3]==32 and other.art[4]==40)
    solo:at(0,1).mid=0x2c3
    assert(#C.scan(solo)==0,"incomplete CRT-only desk")
    desk:at(1,0).mid=0x2ba
    assert(#C.scan(desk)==0,"a single laptop should not claim a warehouse desk")
end
local office=grid("building__rom_082d4ecc",{{0x378,0x379,0x37a},{0x2b8,0x2b9,0x2ba},{0x380,0x381,0x382}})
local tableTop=C.scan(office)[1]
assert(tableTop.key=="office_table" and tableTop.w==3 and tableTop.h==3)
office:at(1,1).void=true
assert(#C.scan(office)==0,"hole in a variable footprint")
-- A source key is a placement, a root is shared geometry. Editing either
-- constructor below must reach every caller, even through a different pair.
local function only(pair,rows)
    local matches=C.scan(grid(pair,rows))
    assert(#matches==1 and matches[1].source=="pattern")
    return matches[1]
end
do
    local club,industrial="building__rom_082d4f74","building__rom_082d4ecc"
    -- The same checker must continue under all three neighbouring units.
    assert(only(club,{{0x2b3,0x2b3},{0x2d3,0x2d4},{0x2db,0x2dc}}).wallpaper[3]==0x287)
    assert(only(club,{{0x2d7},{0x35},{0x2e7}}).wallpaper[3]==0x287)
    assert(only(club,{{0x2bf},{0x35},{0x2cf}}).wallpaper[3]==0x288)
    for _,top in ipairs({0x30e,0x2e1,0x30f,0x310}) do
        local obj=only(club,{{top},{0x2e9}})
        assert(obj.root=="club_planter" and obj.builder=="nursery.lua" and obj.art[4]==32)
        assert(#C.scan(grid(club,{{top},{0x287}}))==0,"partial planter on a plain floor")
    end
    local desk=only(club,{{0x28c,0x31b,0x31c,0x31d,0x31a},
        {0x318,0x316,0x316,0x316,0x319},{0x320,0x320,0x320,0x320,0x321}})
    assert(desk.root=="nursery_counter" and desk.x==4 and desk.top==0 and desk.art[4]==40)
    local pen=only(club,{{0x2f7,0x2bb,0x2bb,0x28e},{0x2f6,0x2ee,0x2ee,0x2f1},{0x2f2,0x2f3,0x2f4,0x2f5}})
    assert(pen.root=="playpen" and pen.back=="left" and pen.art[1]==8 and pen.art[3]==56)
    local wide=only(club,{{0x28c,0x28d,0x28d,0x2bb,0x302},{0x297,0x2ee,0x2ee,0x2ee,0x304},
        {0x2fc,0x2fd,0x303,0x2fe,0x2ff}})
    assert(wide.root==pen.root and wide.back=="right" and wide.art[3]==72)
    local gold=only(club,{{0x282,0x282},{0x28a,0x28a}})
    assert(gold.root=="club_window" and gold.wallpaper[2]==0x2ba)
    local combined=grid(club,{{0x284,0x285,0x285,0x2b3,0x2b3},{0x28c,0x28d,0x28d,0x2bb,0x302},
        {0x297,0x2ee,0x2ee,0x2ee,0x304},{0x2fc,0x2fd,0x303,0x2fe,0x2ff}})
    assert(#C.scan(combined)==2 and C.anchor(combined,1,0).root=="club_window")
    assert(combined:at(1,1).underlay==C.anchor(combined,4,1) and C.anchor(combined,4,1).root=="playpen")
    local rear=only(club,{{0x2c2,0x2c3},{0x2ca,0x2cb}})
    assert(rear.root=="sofa" and rear.art[2]==8)
    for i,back in ipairs({"left","right"}) do
        local side=only(club,{{0x2bf+i},{0x2c7+i}})
        assert(side.root==rear.root and side.back==back and side.art[4]==31)
        assert(#C.scan(grid(club,{{0x2bf+i},{0x2ca-i}}))==0,"mismatched sofa arms")
    end
    for _,head in ipairs({0x320,0x39d}) do
        local couch=only(industrial,{{head,head+1,head+2},{0x328,0x329,0x32a}})
        assert(couch.root==rear.root and couch.art[4]==23)
    end
end
do
    local g=grid("building__rom_082d4c2c",{{0x2e8,0x2e9,0x2f2,0x2f3},{0x2ea,0x2eb,0x2f4,0x2f5},
        {0x2ec,0x2ed,0x2ec,0x2ed}})
    assert(#C.scan(g)==2)
    for _,x in ipairs({0,2}) do
        local obj=C.anchor(g,x,1)
        assert(obj.root=="museum_case" and obj.w==2 and obj.art[2]==8)
        assert(g:at(x+1,2).object==obj and g:at(x,0).object==obj)
    end
    g:at(1,2).mid=0x134
    assert(#C.scan(g)==1 and not C.anchor(g,0,1),"incomplete cabinet support")
    local dolls=only("building__rom_082d4f14",{{0x2ed,0x2ee},{0x2f5,0x2f6},{0x2ef,0x2f7}})
    assert(dolls.root=="dining_table" and dolls.h==3 and dolls.art[4]==39)
end
do
    local club="building__rom_082d4f74"
    local g=grid(club,{{0x2b7,0x2f9},{0x2a5,0x2a7}})
    assert(#C.scan(g)==2)
    local book,support=C.anchor(g,0,0),C.anchor(g,0,1)
    assert(g:at(0,0).underlay==support and book.root=="diary" and book.art[3]==15)
    local wide=only(club,{{0x29d,0x29e,0x29f},{0x2a5,0x2a6,0x2a7}})
    assert(wide.root==support.root and wide.art[3]==48)
    g:at(1,1).mid=0x287
    assert(#C.scan(g)==0,"a book requires the whole table")
end
-- The rubble has three floor backings. The yellow drums next to it
-- still use their own two-row art and stacked labels.
do
    local g=grid("building__rom_082d4e9c",{{0x2b5,0x2b6,0x2e2,0x2d8,0x2d9}})
    for x=0,4 do g:at(x,0).coll=7 end
    assert(#C.scan(g)==3)
    for x=0,2 do
        local obj=C.anchor(g,x,0)
        assert(obj.root=="plant_rubble" and obj.builder=="stonepile.lua" and obj.art[3]==15 and obj.art[4]==15)
    end
    assert(not C.anchor(g,3,0) and not C.anchor(g,4,0),"replaced an upright drum")
end
for _,first in ipairs({0x2e8,0x2eb}) do
    local rows={}
    for n=first,first+24,8 do rows[#rows+1]={n,n+1,n+2} end
    local g=grid("building__rom_082d4e9c",rows)
    g:at(0,1).beh=0x95
    assert(#C.scan(g)==1)
    local obj=C.anchor(g,0,1)
    assert(obj.root=="generator" and obj.w==3 and obj.h==4 and obj.art[4]==47)
    g:at(2,3).mid=0x29f
    C.scan(g)
    assert(not C.anchor(g,0,1) or C.anchor(g,0,1).root~="generator","mixed generator feet")
end
-- Both host naming schemes must select the same floor and tabletop models.
for _,pair in ipairs({"building__sea_cottage","building__rom_082d4eb4"}) do
    for _,id in ipairs({0x28d,0x2b0,0x2b3}) do
        assert(only(pair,{{id}}).root=="book_stack")
    end
end
for _,case in ipairs({
    {"building__condominiums",{{0x295,0x296,0x297},{0x29d,0x29e,0x29f},{0x2a5,0x2a6,0x2a7}},2,1,2},
    {"oak_lab",{{0x2e8,0x311,0x2ea},{0x2e8,0x2e9,0x312},{0x2f0,0x2f1,0x2f2}},1,0,3},
}) do
    local pair,rows,x,z,n=unpack(case)
    local g=grid(pair,rows)
    assert(#C.scan(g)==n)
    local book=C.anchor(g,x,z)
    assert(book.key=="desk_book" and book.root=="floor_book" and book.builder=="closedbook.lua")
    assert(book.art[3]==12 and book.art[4]==14 and g:at(x,z).underlay==C.anchor(g,0,z))
    g:at(0,0).mid=0
    assert(#C.scan(g)==0 and not C.anchor(g,x,z))
end
for _,pair in ipairs({"building__condominiums","building__rom_082d4f8c"}) do
    local tableGrid=grid(pair,{{0x2c5,0x2c6,0x2c6,0x2c7},{0x2cd,0x2ce,0x2ce,0x2cf},
        {0x2d5,0x2d6,0x2d6,0x2d7},{0x2dd,0x2de,0x2de,0x2df}})
    assert(#C.scan(tableGrid)==3)
    local support=C.anchor(tableGrid,0,1)
    assert(support.key=="reading_table")
    for x=1,2 do
        assert(tableGrid:at(x,1).underlay==support and C.anchor(tableGrid,x,1).root=="book_stack")
    end
    tableGrid:at(1,1).mid=0x2d6
    assert(#C.scan(tableGrid)==2 and not C.anchor(tableGrid,1,1))
    tableGrid:at(0,0).mid=0
    assert(#C.scan(tableGrid)==0 and not C.anchor(tableGrid,2,1))
end
-- A partial table must never claim a serving or replace the floor.
do
    local pair="building__rom_082d4f44"
    for _,row in ipairs({{0x2bb,0x2ba},{0x2b9,0x2c3}}) do
        local g=grid(pair,{row,{0x2c1,0x2c2}})
        assert(#C.scan(g)==2)
        local table=C.anchor(g,0,1)
        local x=g:mid(0,0)==0x2bb and 0 or 1
        assert(table.root=="dining_table" and g:at(x,0).underlay==table)
        assert(C.anchor(g,x,0).root==(x==0 and "drink_mug" or "meal"))
        g:at(1,1).mid=0x2d4
        assert(#C.scan(g)==0)
    end
end
local lab=grid("oak_lab",{{0x29f,0x2a3,0x2a4},{0x29f,0x2ab,0x2ac},{0x288,0x2b3,0x2b4}})
assert(#C.scan(lab)==3 and C.anchor(lab,0,0).root=="book_stack" and C.anchor(lab,0,1).root=="book_stack")
local machine=only("oak_lab",{{0x2b8,0x2b9},{0x2c0,0x2c1},{0x2dc,0x2dd}})
assert(machine.root=="lab_machine" and machine.root==C.anchor(lab,1,1).root)
assert(#C.scan(grid("oak_lab",{{0x2b8,0x2b9},{0x2c0,0x2c1}}))==0)
local house=only("house",{{0xdd,0xde},{0xe5,0xe6},{0x14d,0x14e}})
local center=only("network",{{0x2c9,0x2ca},{0x2cb,0x2cc},{0x2cd,0x2ce}})
do
    local waiting=only("network",{{0x29c,0x29d},{0x2a4,0x2a5}})
    assert(waiting.root=="clinic_table" and waiting.builder=="fixtures.lua")
    assert(waiting.art[3]==30 and waiting.art[4]==30)
    local Mesh=import("mesh")
    local mesh=Mesh.new({getDimensions=function() return 32,32 end})
    local g={key=function(x,z) return z*2+x end,propHeights={},contact=function() end}
    local fixtures=assert(loadfile("mods/papermon/fixtures.lua"))({},function(name)
        if name=="art" or name=="relief" then return {} end
        return import(name)
    end)
    fixtures.table(import("parts").at(mesh,g,0,0))
    for k=0,3 do assert(g.propHeights[k]==12.07/16) end
    local highlights,glass=0,0
    for _,v in ipairs(mesh.vertices) do
        if v[9]==Mesh.glass then
            assert(v[7]>.99 and v[2]==g.propHeights[0])
            glass=glass+1
        else
            assert(v[9]==-2)
        end
        assert(v[1]>=1/16 and v[1]<=31/16 and v[3]>=1/16 and v[3]<=31/16)
        if v[2]>g.propHeights[0] then
            assert(v[7]>.99 and v[2]-g.propHeights[0]<.01)
            highlights=highlights+1
        end
    end
    assert(highlights==20 and glass==24)
    for _,compact in ipairs({true,false}) do
        mesh:partition(g,8,compact)
        assert(g.chunks.hasGlass)
        local last=g.chunks.list[#g.chunks.list]
        assert(last.pass=="glass" and last.count==glass)
    end
end
local narrow=only("house",{{0x10e},{0x116},{0x11e}})
assert(house.root=="bookshelf" and center.root==house.root and narrow.root~=house.root)
assert(house.art[1]==1 and house.art[2]==11 and house.art[3]==30 and house.art[4]==29)
local bed=only("building__rom_082d4ecc",{{0x399,0x39a,0x39b},{0x3a1,0x3a2,0x3a3}})
local homeBed=only("player_house",{{0x283,0x284,0x285},{0x28b,0x28c,0x28d},{0x293,0x294,0x295}})
local bunk=only("general__rom_082d4d94",{{0x328,0x329,0x32a},{0x330,0x331,0x332}})
do
    local g=grid("general__rom_082d4d94",{{0x2c8,0x2c9,0x2eb,0x2ea,0x2f2},
        {0x2d4,0x2d1,0x2bf,0x2bf,0x2bf},{0x2d8,0x2d9,0x2d4,0x299,0x299}})
    assert(#C.scan(g)==5)
    local loaded,plate=C.anchor(g,0,1),C.anchor(g,4,0)
    assert(g:at(0,1).underlay==C.anchor(g,0,0) and not C.anchor(g,2,2))
    assert(loaded.root=="meal" and loaded.root==plate.root and loaded.art[4]==2*plate.art[4])
    local left,right=C.anchor(g,2,0),C.anchor(g,3,0)
    assert(left.root=="galley_fittings" and left.root==right.root and left.art[5][1][3]==right.art[5][1][3]+8)
    local bins=grid(g.primary,{{0x298,0x289,0x299,0x28a}})
    assert(#C.scan(bins)==2)
    local blue,grey=C.anchor(bins,1,0),C.anchor(bins,3,0)
    assert(blue.root=="wastebasket" and grey.root==blue.root and blue.art[3]==14 and grey.art[3]==10)
end
assert(homeBed.root=="bed" and bed.root==homeBed.root and bunk.root=="bunk","regular beds and ship bunks need distinct roots")
assert(bed.w==1 and bed.art[1]==-4 and bed.art[3]==24,"bed lost its shared margins")
do
    local guest=only("building__rom_082d4f14",{{0x2e8,0x2e9,0x2ea},{0x2f0,0x2f1,0x2f2}})
    assert(guest.root==bed.root and guest.x==guest.left+1 and guest.w==3 and guest.h==2)
    assert(guest.art[1]==12 and guest.art[3]==24 and guest.art[4]==32,"guest bed includes carpet")
end
local hits={}
local function record(_,_,obj) hits[obj.root]=(hits[obj.root] or 0)+1 end
local builders={bookshelves={draw=record},parts={at=function() return {} end},
    seating={chair=function(_,obj) record(nil,nil,obj) end}}
local models=assert(loadfile("mods/papermon/models.lua"))({},function(key) return assert(builders[key]) end)
for _,obj in ipairs({house,center,only("player_house",{{0x4b}}),only("house",{{0x2e6}}),
        only("building__rom_082d4c2c",{{0x126}})}) do
    models.draw({}, {},obj)
end
assert(hits.bookshelf==2 and hits.chair==3)
-- Burgled house: ransacked storage. The ransacked hutch, dresser and
-- green case are variants of the shared roots. The hutch has no bin.
do
    local burgled="building__rom_082d4fa4"
    local g=grid(burgled,{
        {0x281,0x282,0x287,0x285,0x286},{0x289,0x28a,0x28f,0x28d,0x28e},{0x291,0x292,0x297,0x295,0x296}})
    assert(#C.scan(g)==3,"ransacked storage")
    local hutch,dresser,shelf=C.anchor(g,0,1),C.anchor(g,2,1),C.anchor(g,3,1)
    assert(hutch.root=="hutch" and hutch.builder=="domestic.lua" and hutch.wallpaper and hutch.w==2 and hutch.h==3)
    assert(dresser.root=="drawers" and dresser.builder=="domestic.lua" and dresser.wallpaper)
    assert(shelf.root=="bookshelf" and shelf.builder=="bookshelves.lua" and shelf.w==2 and shelf.h==3)
    assert(shelf.art[1]==1 and shelf.art[2]==11 and shelf.art[3]==30 and shelf.art[4]==29,"green case crop")
    for x=0,1 do assert(g:at(x,2).object==hutch and not g:at(x,2).underlay,"ransacked hutch bin") end
    g:at(4,2).mid=0x14e
    assert(#C.scan(g)==2 and not g:at(3,1).object,"incomplete ransacked case")
end
-- A long bridge has to be found from the layout, before a patch is cut.
do
    local rows={{},{},{},{},{},{}}
    for i=1,14 do
        rows[1][i]=i==1 and 0x36d or i==14 and 0x36f or 0x36e
        rows[2][i],rows[3][i],rows[4][i],rows[5][i],rows[6][i]=0x133,0xd4,0xdc,0xdc,0x366
    end
    local l={width=20,height=10,_revision=1}
    function l.midAt(_,x,z) return rows[z-1] and rows[z-1][x-2] or 1 end
    local found=C.spans(l)
    assert(#found==1 and found[1].x==3 and found[1].z==2 and found[1].w==14 and found[1].h==6,"missing bridge span")
    assert(C.spans(l)==found,"searched an unchanged layout twice")
    rows[4][7]=1
    l._revision=2
    assert(#C.spans(l)==0,"kept a broken bridge span")
end
print("Verified catalogue anchors, primary and secondary tilesets, hints, revisions and incomplete footprints")
