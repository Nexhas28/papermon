local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Rooms,Mask,Mesh=import("crystal_rooms"),import("crystal_mask"),import("mesh")
local function grid(id,set,w,h)
    local g={id=id,tilesetId=set,w=w,h=h,cells={},environment="INDOOR",world={maps={}}}
    function g:inBounds(x,z) return x>=0 and x<self.w and z>=0 and z<self.h end
    function g:cell(x,z)
        if not self:inBounds(x,z) then return end
        local i=z*w+x
        if not self.cells[i] then
            local coll=z==0 and 7 or 0
            self.cells[i]={x=x,z=z,walkable=coll==0,coll=coll,signature="1,2,3,4,"..coll}
        end
        return self.cells[i]
    end
    function g:warp(x,z) return self:cell(x,z).warp end
    function g.sample() return nil end
    return g
end

local function validate(scene)
    assert(scene.edge=="indoor" and #scene.base.indices>0)
    assert(math.abs(scene.ground(16)*Mesh.indoorDepth-16)<1e-6)
    local stop,foot=0,0
    for _,range in ipairs(scene.ranges) do
        assert(range.footPx>foot and range.endIndex>stop)
        stop,foot=range.endIndex,range.footPx
    end
    assert(stop==#scene.front.indices)
    for _,mesh in ipairs({scene.base,scene.front}) do
        for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i]) end
        for _,v in ipairs(mesh.vertices) do
            for i=1,16 do assert(math.abs(v[i])<math.huge) end
            assert(v[4]>=0 and v[5]>=0 and v[4]<=1 and v[5]<=1)
        end
    end
end

for _,set in ipairs({5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,27,28,29}) do
    local id=({[9]="CERULEAN_GYM",[19]="FAST_SHIP_1F",[29]="HALL_OF_FAME"})[set] or "TEST"
    local g=grid(id,set,18,8)
    local scene=Rooms.build(g,{})
    validate(scene)
    assert(scene.camera=="follow")
    local raised=false
    for _,v in ipairs(scene.base.vertices) do if v[2]>0 then raised=true end end
    assert(raised,"back wall missing")
end
local g=grid("TEST",5,8,8)
local entries={{key="invalid",builder="bad"}}
local function add(x,z,name,w,h)
    entries[#entries+1]={key=name,x=x,z=z,w=w,h=h,builder="venue."..name}
end
add(5,5,"bunk",1,2)
add(1,1,"cabin_table",2,2)
add(3,1,"console",2,2)
add(1,4,"invalid",1,1)
add(8,4,"bed",1,2)
add(6,0,"lift_panel",1,1)
g:cell(6,0).warp={index=1,def={}}
local scene=Rooms.build(g,entries)
validate(scene)
assert(scene.camera=="room" and #scene.ranges==2)
assert(scene.ranges[1].footPx==48 and scene.ranges[2].footPx==112)
assert(scene.ranges[1].endIndex<#scene.front.indices)
local swatch=Mask.swatches(g,{[9]=true})
assert(swatch(1,1).x~=1 and swatch(1,1).z==1)
-- Check triangle centres because adjacent wall edges share x=6 and x=7.
local base=scene.base
for i=1,#base.indices,3 do
    local x,y,z=0,0,0
    for j=i,i+2 do
        local v=base.vertices[base.indices[j]]
        x,y,z=x+v[1]/3,y+v[2]/3,z+v[3]/3
    end
    if x>6.001 and x<6.999 and z<scene.ground(1) then assert(y<=0) end
end
local hall=grid("FAST_SHIP_CABINS",19,16,32)
local fixtures={}
import("crystal_rules").venues(function(_,name,_,_,_,w,h,opt)
    local o={key=name,builder=opt.builder,art=opt.art,x=1,z=1,w=w,h=h}
    local result=Rooms.build(hall,{o})
    validate(result)
    if name=="dance_stage" then
        assert(#result.front.indices==0,"stage must stay behind dancers")
        assert(result.lift(24,64)==4/Mesh.indoorRise and result.lift(24,76)==2/Mesh.indoorRise)
        assert(result.lift(24,80)==0 and result.lift(24,96)==0)
    else
        assert(#result.front.indices>0,name)
    end
    fixtures[name]=true
end)
assert(fixtures.console and fixtures.plinth and fixtures.bunk and fixtures.turnstile)
print("Crystal room profiles, wall folds, open warps, camera hints, venue meshes and actor ranges passed")

-- The PC leaves eight painted wall pixels above its case. Rendering
-- those on the floor instead of the standing wall breaks the north rim.
local function backWall(room,x,source,band)
    local height=13/(16*Mesh.indoorRise)
    local face=room.ground(1)
    local cap,total=0,0
    local function near(a,b) return math.abs(a-b)<1e-6 end
    local vs=room.base.vertices
    for i=1,#vs,4 do
        local a,b,c,d=vs[i],vs[i+1],vs[i+2],vs[i+3]
        if near(a[1],x) and near(b[1],x+1) and near(c[3],face) and near(d[3],face) then
            if near(a[2],height) and near(c[2],height) then
                assert(near(a[3],room.ground(13/16)) and near(b[3],a[3]))
                cap=cap+1
            elseif near(a[3],face) and near(b[3],face) and a[2]>d[2] then
                total=total+a[2]-d[2]
            end
            if source then
                local step=room.base.su
                assert(a[13]>=source*step-1e-6 and a[15]<=(source+1)*step+1e-6,"fixture left in wall")
                assert(a[16]<=band*room.base.sv/16+1e-6,"wall sampled floor")
            end
        end
    end
    assert(cap==1 and near(total,height),"broken back wall at column "..x)
end
local center=grid("CHERRYGROVE_POKECENTER_1F",7,10,8)
for x=3,8 do center:cell(x,0).tiles={2,2,2,2} end
local clinic=Rooms.build(center,{
    {key="centre_pc",x=9,z=0,w=1,h=2,builder="catalogue_clinic.computer",art={0,8,16,24}},
    {key="centre_bed",x=0,z=0,w=2,h=2,builder="catalogue_clinic.bed",art=import("catalogue_cutouts").centre_bed},
})
validate(clinic)
assert(#clinic.front.indices>0)
for x=0,9 do backWall(clinic,x) end
backWall(clinic,9,8,16)
for _,v in ipairs(clinic.front.vertices) do assert(v[3]>clinic.ground(1),"wall intersects appliance") end

local mart=grid("VIOLET_MART",12,4,8)
local shop=Rooms.build(mart,{
    {key="mart_counter",builder="catalogue_shop.counter",x=2,z=0,w=1,h=5,art={0,8,16,72}},
    {key="mart_cooler",builder="catalogue_shop.cooler",x=0,z=0,w=2,h=2,art=import("catalogue_cutouts").mart_cooler},
})
validate(shop)
assert(#shop.ranges==2)
for x=0,3 do backWall(shop,x) end
backWall(shop,2,2,8)
local house=grid("HOUSE",5,8,8)
local room=Rooms.build(house,{{key="house_window",builder="catalogue_house.window",x=1,z=0,w=1,h=1,
    art=import("catalogue_cutouts").house_window}})
backWall(room,1)
assert(#room.front.vertices>0)
for _,v in ipairs(room.front.vertices) do assert(v[3]>room.ground(1),"window behind wall") end
print("Crystal back wall stays flush behind the PC, healing bed, cooler, counter and window")

-- Sample the floor triangle pair beneath a source pixel. An intact pattern
-- has the same local coordinates after substitution, even across a mask.
local function floorPixel(s,x,z)
    local vs=s.base.vertices
    for i=1,#vs,4 do
        local a,c=vs[i],vs[i+2]
        local dx=x-a[1]*16
        local dz=z-a[3]*16*Mesh.indoorDepth
        if a[2]==0 and c[2]==0 and dx>=0 and dz>=0 and x<c[1]*16 and z<c[3]*16*Mesh.indoorDepth then
            assert(a[10]==1 and a[11]==1 and a[12]==1,"fixed floor tint")
            return math.floor(a[4]*16/s.base.su+dx),math.floor(a[5]*16/s.base.sv+dz)
        end
    end
    error("missing floor")
end
local function paint(c,tiles)
    c.tiles=tiles
    c.signature=table.concat(tiles,",")..","..c.coll
end
local function plain(roomGrid,x,z,tile)
    paint(roomGrid:cell(x,z),{tile,tile,tile,tile})
end
-- A nearer hallway swatch must not leak onto the pink office carpet.
local mansion=grid("CELADON_MANSION_3F",13,6,6)
for z=1,5 do
    for x=0,5 do plain(mansion,x,z,1) end
end
plain(mansion,1,4,17)
local office=Rooms.build(mansion,{{key="mansion_desk",builder="venue.mansion_desk",x=3,z=2,w=2,h=2,
    art=import("catalogue_cutouts").mansion_desk}})
for _,point in ipairs({{49,35},{52,60},{76,61}}) do
    local u,v=floorPixel(office,point[1]+.5,point[2]+.5)
    assert(u==16+point[1]%16 and v==64+point[2]%16,"mansion desk left the wrong floor")
end

local lobby=grid("CHERRYGROVE_POKECENTER_1F",7,10,8)
for z=1,7 do
    for x=0,9 do plain(lobby,x,z,17) end
end
for _,p in ipairs({{3,1},{4,1},{6,1},{7,1},{8,1},{9,2},{0,3},{1,3},{2,3},{3,3},{4,3},{5,3}}) do
    paint(lobby:cell(p[1],p[2]),{1,1,17,17})
end
local link=lobby:cell(5,1)
link.coll,link.walkable=7,false
paint(link,{1,15,3,37})
local mat=lobby:cell(3,7)
mat.coll,mat.warp=0x70,{index=1}
paint(mat,{1,1,17,17})
local stairs=lobby:cell(0,7)
stairs.coll,stairs.stair=0x72,true
paint(stairs,{1,1,17,17})
paint(lobby:cell(6,4),{1,1,32,33})
local cleaned=Rooms.build(lobby,{{key="centre_link",builder="catalogue_clinic.link",x=5,z=1,w=1,h=2,
    art=import("catalogue_cutouts").centre_link}})
validate(cleaned)
local function checkPixel(x,z,expected)
    local u,v=floorPixel(cleaned,x+.5,z+.5)
    assert(u%16==x%16 and v%16==z%16)
    local src=lobby:cell(math.floor(u/16),math.floor(v/16))
    assert(src.tiles[1]==expected,"wrong donor at "..x..","..z)
end
for _,p in ipairs({{3,1},{6,1},{9,2},{0,3},{5,3},{5,1},{6,4}}) do checkPixel(p[1]*16+3,p[2]*16+3,17) end
checkPixel(5*16+12,16+3,1) -- terminal casing next to the eight-pixel patch
checkPixel(6*16+2,4*16+13,1) -- bottom equipment half of the 2F cell
checkPixel(3*16+2,7*16+2,1)
checkPixel(2,7*16+2,1)
local donor=Mask.swatches(lobby,{})
assert(donor(3,3).tiles[1]==17)

-- The gate's shadow and donor are the reverse of the clinic's.
for _,case in ipairs({
    {8,17,1},{13,151,135},{15,17,1},{15,81,82},{18,17,32},
    {19,35,4},{21,1,17},{22,1,17},{22,37,48},
}) do
    local set,shade,tile=unpack(case)
    local entry=grid("TEST",set,2,2)
    paint(entry:cell(0,1),{shade,shade,tile,tile})
    plain(entry,1,1,tile)
    local u,v=floorPixel(Rooms.build(entry,{}),2.5,19.5)
    assert(u==18 and v==19)
    entry:cell(1,1).water=true
    assert(floorPixel(Rooms.build(entry,{}),2.5,19.5)==2,"missing donor must keep original")
end
local store=grid("TEST",12,2,2)
paint(store:cell(0,1),{27,27,1,1})
plain(store,1,1,1)
assert(floorPixel(Rooms.build(store,{}),2.5,18.5)==2,"elevator mat was removed")
assert(Mask.swatches(store,{})(0,1).x==1)
print("Crystal clean floor swatches, mixed terminal cells and preserved mats passed")

-- Hand-built rooms share the same neutral floor requirement. Only inspect
-- level floor faces, excluding the stair treads and model side panels.
local function neutral(mesh)
    local area=0
    for i=1,#mesh.indices,3 do
        local a,b,c=mesh.vertices[mesh.indices[i]],mesh.vertices[mesh.indices[i+1]],mesh.vertices[mesh.indices[i+2]]
        if a[2]==0 and b[2]==0 and c[2]==0 and a[7]>.99 then
            local size=math.abs((b[1]-a[1])*(c[3]-a[3])-(b[3]-a[3])*(c[1]-a[1]))/2
            if size>.05 then
                area=area+size
                assert(a[10]==1 and a[11]==1 and a[12]==1,"fixed floor shadow")
            end
        end
    end
    assert(area>32)
end
neutral(import("bedroom").build({getDimensions=function() return 128,96 end},true,true,true))
neutral(import("elms_lab").build({getDimensions=function() return 160,192 end}))

-- Real tile patterns. "#" marks a solid cell; the rest is walkable floor.
local function plan(id,set,rows,legend)
    local out=grid(id,set,#rows[1],#rows)
    for z,row in ipairs(rows) do
        for x=1,#row do
            local tiles=assert(legend[row:sub(x,x)],"unknown cell")
            local c=out:cell(x-1,z-1)
            c.walkable=tiles.walk or false
            c.coll=tiles.coll or (tiles.walk and 0 or 7)
            c.door,c.warp=tiles.door,tiles.warp
            paint(c,tiles)
        end
    end
    return out
end
-- Highest surface above the centre of a cell, optionally only in one mesh.
local function heightAt(s,x,row)
    local z,best=s.ground(row/16),0
    for _,mesh in ipairs({s.base,s.front}) do
        local vs=mesh.vertices
        for i=1,#vs,4 do
            local a,c=vs[i],vs[i+2]
            if a[7]>.99 and a[1]<x and c[1]>x and a[3]<z and c[3]>z then best=math.max(best,a[2]) end
        end
    end
    return best*16*Mesh.indoorRise
end
local function lift(s,x,row,expected,what)
    local got=heightAt(s,x,row)
    assert(math.abs(got-expected)<1e-4,what..": "..got.." rows, not "..expected)
end

-- Hidden walls, lava, drops and the blank space outside stay on the floor.
local floor={13,14,15,31,walk=true}
for _,case in ipairs({
    {"FUCHSIA_GYM",10,{55,55,55,55}},{"DRAGON_SHRINE",10,{135,136,151,152}},
    {"BLACKTHORN_GYM_1F",18,{66,67,82,83}},{"BLACKTHORN_GYM_1F",18,{64,64,80,80}},
    {"VIOLET_GYM",15,{0,0,0,0}},{"VIOLET_GYM",15,{52,52,2,2}},
    {"ECRUTEAK_GYM",16,{15,15,15,15}},{"FAST_SHIP_1F",19,{1,1,1,1}},
}) do
    local place=plan(case[1],case[2],{"......","......","..##..","..##..","......"},{["."]=floor,["#"]=case[3]})
    local s=Rooms.build(place,{})
    validate(s)
    assert(#s.front.indices==0,case[1].." raised a flat cell")
    lift(s,2.5,40,0,case[1])
end

-- Wall runs keep one height, their caps join, and each row of cells sorts
-- on its own: people north of a row are behind it, people south in front.
for _,case in ipairs({
    {"OLIVINE_LIGHTHOUSE_1F",19,{5,6,21,22},{32,33,48,49},16},
    {"TIN_TOWER_1F",23,{49,65,49,65},{32,33,72,73},13},
    {"GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES",28,{3,3,12,12},{4,4,20,20},8},
    {"TEAM_ROCKET_BASE_B1F",11,{34,34,34,34},{34,34,34,34},13},
}) do
    local place=plan(case[1],case[2],{
        ".........",
        ".........",
        ".C.......",
        ".CCC..CC.",
        ".CFF..FF.",
        ".F.......",
        ".........",
    },{["."]=floor,C=case[3],F=case[4]})
    local s=Rooms.build(place,{})
    validate(s)
    local rows=case[5]
    if case[2]~=11 then
        assert(#s.ranges==4,case[1].." has "..#s.ranges.." rows")
        for i,foot in ipairs({48,64,80,96}) do assert(s.ranges[i].footPx==foot) end
        -- The upright of the T is one solid from its north end to its foot.
        for _,row in ipairs({50,66,90}) do lift(s,1.5,row,rows,case[1].." cap") end
        lift(s,2.5,48+rows+4,rows,case[1].." arm")
    end
    lift(s,4.5,70,0,case[1].." doorway")
    lift(s,1.5,40,0,case[1].." north")
    lift(s,1.5,100,0,case[1].." south")
    -- No face stands between two cells of the same run.
    local vs=s.front.vertices
    for i=1,#vs,4 do
        local a=vs[i]
        if case[2]~=11 and a[8]>.9 then
            assert(a[3]>s.ground(79/16),case[1].." split inside a run")
        end
    end
end

-- The Rocket PC shares its top two tiles with the blue wall. A donor
-- on the left suffices even where a bookcase interrupts the far end.
do
    local place=plan("TEAM_ROCKET_BASE_B1F",28,{"......",".WAB..","..CD..","......"},{
        ["."]={16,16,16,16,walk=true},W={4,4,20,20},A={4,4,64,65},B={4,4,78,79},
        C={80,93,38,39},D={94,95,54,55}
    })
    local pc=Rooms.build(place,{{key="rocket_pc_desk",builder="venue.rocket_pc_desk",
        x=2,z=1,w=2,h=2,art=import("catalogue_cutouts").rocket_pc_desk}})
    validate(pc)
    for x=2,3 do
        lift(pc,x+.5,28,8,"missing wall band behind PC")
    end
    assert(pc.ranges[#pc.ranges].footPx==47,"desk shadow counted as a foot")
end

-- A cabin door stands in the plane of its wall, under the wall's own top.
local cabin=plan("FAST_SHIP_1F",19,{
    "........","........","RRRRRRRR","WWWDWWWW","........","........",
},{["."]=floor,R={5,6,21,22},W={16,16,18,18},D={14,15,30,31,walk=true,coll=0x71,door=true,warp={index=1}}})
local deck=Rooms.build(cabin,{})
validate(deck)
for x=0,7 do lift(deck,x+.5,56,16,"cap above the cabin door") end
do
    local seen=false
    local vs=deck.front.vertices
    for i=1,#vs,4 do
        local a,c=vs[i],vs[i+2]
        if a[8]>.9 and a[1]==3 and c[1]==4 then
            assert(math.abs(a[3]-deck.ground(4))<1e-6)
            local u=math.floor(a[4]/deck.front.su+1e-6)
            seen=seen or u==3
        end
        assert(math.abs(a[7])>.9 or a[8]>.9 or a[1]==0 or a[1]==8,"door left a recess")
    end
    assert(seen,"door art missing from the wall")
end
-- Blank space enclosed by a run is the top of that run.
local ring=Rooms.build(plan("FAST_SHIP_1F",19,{
    "......","......",".RRRR.",".RVVR.",".RVVR.",".RRRR.",".WWWW.","......",
},{["."]=floor,R={5,6,21,22},V={1,1,1,1},W={16,16,18,18}}),{})
validate(ring)
for row=52,110,8 do lift(ring,2.5,row,16,"enclosed blank") end

-- The partitions between the upstairs counters run on without steps.
local booth=Rooms.build(plan("POKECENTER_2F",7,{
    "WWBWW","..B..","..B..","..E..",".....",
},{["."]={17,17,17,17,walk=true},W={2,2,2,2},B={54,55,70,71},E={22,23,56,57}}),{})
validate(booth)
for row=23,62,6 do lift(booth,2.5,row,8,"upstairs partition") end

-- A plant brings its own painted background. Its whole cells are floor.
local parlour=plan("TEST",5,{"WWWW","....","....","...."},{["."]={1,1,1,1,walk=true},W={0,0,0,0}})
for z=1,2 do
    local c=parlour:cell(1,z)
    c.walkable,c.coll=false,7
    paint(c,{9,9,9,9})
end
local potted=Rooms.build(parlour,{{key="house_plant",builder="catalogue_house.palm",x=1,z=1,w=1,h=2,
    art=import("catalogue_cutouts").palm_floor}})
validate(potted)
assert(#potted.ranges==1 and potted.ranges[1].footPx==48)
for row=17,46,4 do
    for px=17,31,3 do
        local u,v=floorPixel(potted,px,row)
        assert(parlour:cell(math.floor(u/16),math.floor(v/16)).tiles[1]==1,"plant left its background")
    end
end
print("Crystal flat drops, joined wall runs, doors, partitions and plant floors passed")

-- The ground floor of the player's house, at one world unit per cell.
do
    local rear,front,ranges=import("crystal").downstairs({getDimensions=function() return 160,128 end})
    assert(#ranges==2 and ranges[1][1]==64 and ranges[2][1]==80 and ranges[2][2]==#front.indices)
    local function quads(mesh,emit)
        for i=1,#mesh.vertices,4 do
            local a,b,c=mesh.vertices[i],mesh.vertices[i+1],mesh.vertices[i+2]
            emit(a,b,c,a[13]/mesh.su*16,a[14]/mesh.sv*16,a[15]/mesh.su*16,a[16]/mesh.sv*16)
        end
    end
    local covered,steps={},{}
    quads(rear,function(a,_,c,l,t,_,b)
        -- Planks, and nothing painted in front of them, cover the wall.
        if a[1]<9 and a[3]==1 and c[3]==1 and a[8]>.9 and a[1]%1==0 and c[1]==a[1]+1 then
            covered[a[1]]=(covered[a[1]] or 0)+a[2]-c[2]
            local cell=math.floor(l/16+1e-6)
            assert(b<=16.001 and cell<9 and cell~=3,"wall sampled furniture")
            assert(cell~=2 and cell~=4 or b<=8.001,"appliance painted on the wall")
        end
        if a[2]==0 and c[2]==0 and a[7]>.9 and c[3]-a[3]>.99 then
            local x,z=a[1],a[3]
            if x==9 and z==0 or x>=5 and x<=6 and z>=3 and z<=5 then
                assert(math.floor(l/16+1e-6)==8,"stairs or table left on the floor at "..x..","..z)
            end
            assert(t>=0)
        end
    end)
    for x=0,8 do assert(math.abs((covered[x] or 0)*Mesh.indoorRise-1)<1e-6,"wall missing at "..x) end
    for _,v in ipairs(rear.vertices) do
        if v[7]>.9 and v[1]>=9 and v[3]<=1 and v[2]>0 then steps[math.floor(v[2]*160+.5)]=true end
    end
    local n=0
    for _ in pairs(steps) do n=n+1 end
    assert(n>=4,"the stairs need their four treads")
    local sides,lowest=0,math.huge
    quads(front,function(a,b,c,_,t,_,v)
        if a[1]==b[1] and (a[1]==3 or a[1]==4) then
            assert(t>=47.9 and v<=64.1,"partition side is not planks")
            sides=sides+math.abs(b[3]-a[3])
        end
        if a[1]>=5 then lowest=math.min(lowest,c[2]) end
    end)
    assert(math.abs(sides-6)<1e-6 and lowest==0)
end
print("Crystal ground floor wall, partition, table and stairs passed")

-- Daylight below the exit of a cave gym is painted floor.
do
    local cave=grid("SEAFOAM_GYM",24,6,6)
    local function put(x,z,tiles)
        local c=cave:cell(x,z)
        c.walkable,c.coll,c.tiles=false,7,tiles
    end
    put(3,3,{26,27,22,22})
    assert(#Rooms.build(cave,{}).front.indices==0,"exit light is raised")
    put(1,3,{12,13,28,29})
    assert(#Rooms.build(cave,{}).front.indices>0,"a boulder lies flat")
end
-- An arm between two counters stays level from one to the other.
do
    local annex=grid("TEST",21,6,8)
    for z,tiles in pairs({[2]={52,52,36,36},[3]={177,82,177,82},[4]={177,82,177,14},[5]={52,52,36,36}}) do
        local c=annex:cell(2,z)
        c.walkable,c.coll,c.tiles=false,7,tiles
    end
    local mesh=Rooms.build(annex,{}).front
    local rows={}
    for i=1,#mesh.vertices,4 do
        local a,c=mesh.vertices[i],mesh.vertices[i+2]
        if a[7]>.9 and a[1]<2.25 and c[1]>2.25 then
            assert(math.abs(a[2]*16*Mesh.indoorRise-8)<1e-6,"the arm changes height")
            for row=math.floor(a[3]*16*Mesh.indoorDepth+.5),math.floor(c[3]*16*Mesh.indoorDepth+.5)-1 do
                assert(not rows[row],"two tops at row "..row)
                rows[row]=math.floor(a[14]*128+.5)+row-math.floor(a[3]*16*Mesh.indoorDepth+.5)
            end
        end
    end
    -- Every row of floor from the first counter to the last shows the art
    -- eight rows further up the map.
    for row=40,95 do assert(rows[row]==row-8,"the arm breaks at row "..row) end
end
print("Crystal floor light and counter arms passed")
