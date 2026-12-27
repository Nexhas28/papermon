-- Buildings folded from synthetic matches, without a host or a GPU.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
love=love or {graphics={}}
local Mesh,Parts=import("mesh"),import("parts")
local Facades,Shores=import("crystal_facades"),import("crystal_shores")

local floor={5,5,5,5,0}
local brick={27,27,27,27,0x07}
local entry={55,56,57,58,0x71}
local function grid(tileset,w,h,fill,edits,warps)
    local cells={}
    for k,v in pairs(edits or {}) do cells[k]=v end
    local g={tileset=tileset,w=w,h=h,def={connections={}},world={maps={}},edits=cells}
    function g.inBounds(_,x,z) return x>=0 and z>=0 and x<w and z<h end
    function g:cell(x,z)
        if not self:inBounds(x,z) then return end
        local d=cells[x..","..z] or fill
        local c={x=x,z=z,tiles={d[1],d[2],d[3],d[4]},coll=d[5],walkable=d[5]==0,water=d[5]==0x29,
            door=d[5]==0x71,warp=warps and warps[x..","..z] and {index=1} or nil}
        return c
    end
    return g
end
local function rect(g,x,z,w,h,cell)
    for j=z,z+h-1 do for i=x,x+w-1 do g.edits[i..","..j]=cell end end
end
local function match(key,x,z,w,h,spans)
    return {key=key,building=true,x=x,z=z,w=w,h=h,art={x=0,y=0,w=w*16,h=h*16,spans=spans}}
end
local function check(g,o)
    local image={getDimensions=function() return g.w*16,g.h*16 end}
    local m=Mesh.new(image)
    Facades.draw(Parts.at(m,nil,o.x,o.z),o)
    assert(#m.indices>0 and #m.indices%3==0,"empty building")
    for _,i in ipairs(m.indices) do assert(i>=1 and i<=#m.vertices,"bad index") end
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        local x,y,z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local X,Y,Z=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        assert((Y*z-Z*y)*a[6]+(Z*x-X*z)*a[7]+(X*y-Y*x)*a[8]>1e-8,"flat or reversed face")
        -- The sprites show no far side of a roof, so none may be made up.
        assert(a[7]<.05 or a[8]>-.05,o.key.." has a roof slope to the rear")
        -- Down a roof the art keeps its own scale.
        if a[7]>.6 then
            for _,e in ipairs({{a,b},{b,c},{c,a}}) do
                local p,q=e[1],e[2]
                local dv=math.abs(p[5]-q[5])*g.h*16
                if math.abs(p[4]-q[4])<1e-9 and dv>1 then
                    local dx,dy,dz=p[1]-q[1],p[2]-q[2],p[3]-q[3]
                    local stretch=math.sqrt(dx*dx+dy*dy+dz*dz)*16/dv
                    assert(stretch>.85 and stretch<1.18,o.key.." stretches its roof: "..stretch)
                end
            end
        end
    end
    local top,south,north,left,right=0,-math.huge,math.huge,math.huge,-math.huge
    for _,v in ipairs(m.vertices) do
        for i=1,16 do assert(v[i]==v[i] and math.abs(v[i])<1e4,"vertex is not finite") end
        assert(v[4]*g.w>=o.x-1e-6 and v[4]*g.w<=o.x+o.w+1e-6 and v[5]*g.h>=o.z-1e-6 and v[5]*g.h<=o.z+o.h+1e-6,
            o.key.." samples its neighbours: "..v[4]*g.w-o.x..","..v[5]*g.h-o.z)
        assert(v[2]>=-1e-6,"a building sinks into the ground")
        top,south,north=math.max(top,v[2]),math.max(south,v[3]),math.min(north,v[3])
        left,right=math.min(left,v[1]),math.max(right,v[1])
    end
    return m,top*16,south,north,left,right
end
local function place(g,matches) return Facades.place(Shores.field(g),matches) end

-- A building stands on its front wall and goes back as far as it says.
local function solid(g,o)
    local m,top,south,north,left,right=check(g,o)
    local plot=(o.z+o.h)*16
    local depth=Facades.depth(o)
    assert(depth==math.floor(depth) and depth>=24,o.key.." is a thin front: "..depth)
    assert(math.abs(south*16-plot)<=7 and math.abs(north*16-(plot-depth))<=5,o.key.." is not as deep as it says")
    assert(left>=o.x-1e-6 and right<=o.x+o.w+1e-6,o.key.." leaves its plot")
    return top,south,north,depth,m
end

-- One door, a full roof and a shorter front of the same house.
local g=grid("TILESET_JOHTO",12,10,floor,nil,{["3,5"]=true})
rect(g,2,2,4,4,brick)
g.edits["3,5"]=entry
local full,part=match("johto_house",2,2,4,4),match("gate_front",2,4,4,2)
local list,used=place(g,{part,full})
assert(#list==1 and list[1].key=="johto_house","a partial front beat the whole house")
assert(used[2*12+2] and used[5*12+5] and not used[6*12+2])
assert(#place(g,{part})==1,"a cropped front must still stand when nothing longer fits")
assert(#place(g,{full,match("johto_mart",2,2,4,4)})==1,"duplicated annexe")
local top,south,north=solid(g,list[1])
assert(top>40 and math.abs(south-6)<.25 and north>=2 and north<3.2,"house outside its plot")

-- No door, no warp behind it, a road or pond through it, or a second exit.
assert(#place(g,{match("johto_house",6,2,4,4)})==0)
g.edits["3,5"]=brick
assert(#place(g,{full})==0,"a warp without a door is not an entrance")
g.edits["3,5"]=entry
for _,cell in ipairs({floor,{20,20,20,20,0x29}}) do
    g.edits["4,3"]=cell
    assert(#place(g,{full})==0,"a building covers a road or water")
end
g.edits["4,3"]=brick
local pit=grid("TILESET_JOHTO",12,10,floor,g.edits,{["3,5"]=true,["5,4"]=true})
assert(#place(pit,{full})==0,"a building hides another exit")

-- Two doors on one wide front belong to a single building.
local plateau=grid("TILESET_KANTO",10,8,floor,nil,{["4,5"]=true,["5,5"]=true})
rect(plateau,1,0,8,6,brick)
plateau.edits["4,5"],plateau.edits["5,5"]=entry,entry
plateau.def.connections.north={}
list=place(plateau,{match("indigo_plateau",1,0,8,6),match("kanto_center",3,2,4,4)})
assert(#list==1 and list[1].open,"a front cut by the map edge needs no roof here")
solid(plateau,list[1])

-- Each kind of roof keeps finite geometry inside its own art.
local kinds={
    {"elm_lab",6,4},{"department_store",6,8},{"radio_tower",4,12},{"lighthouse",4,14},{"tin_tower",4,8},
    {"sprout_tower",4,5},{"traditional_hall",6,3},{"pallet_house",4,3},{"kanto_cottage",4,2},{"kanto_gym",8,4},
    {"celadon_store",6,8},{"silph_co",8,12},{"kanto_center",4,4},{"kanto_mart",4,4},{"park_gate",4,4},
    {"battle_tower",10,10},{"power_plant",10,4},{"center_front",4,2},{"unlisted",4,4}
}
local tops={}
for _,k in ipairs(kinds) do
    local town=grid("TILESET_JOHTO",14,16,brick)
    local o=match(k[1],1,1,k[2],k[3])
    tops[k[1]]=solid(town,o)
end
assert(tops.lighthouse>tops.tin_tower and tops.tin_tower>tops.sprout_tower and tops.silph_co>tops.celadon_store)
assert(tops.radio_tower==192,"something stands on the Radio Tower")
assert(tops.kanto_cottage<tops.pallet_house)

-- A roof shows the outline in row 0 once at most, along its rear edge, and is
-- as wide there as at the eaves. Flat roofs carry nothing at all, and pitched
-- ones climb without a break from the front eave to the rear wall.
for _,k in ipairs({{"johto_house",4,4,"shed"},{"elm_lab",6,4,"shed"},{"traditional_hall",6,3,"hip"},{"park_gate",4,4,"hip"},
    {"pallet_house",4,3,"level"},{"kanto_gym",6,4,"level"},{"kanto_center",4,4,"flat",32,3},{"kanto_mart",4,4,"flat",32,3},
    {"oak_lab",6,4,"flat",32,3},{"silph_co",8,12,"flat",32,3},{"celadon_store",6,8,"flat",32,3},
    {"celadon_mansion",6,6,"flat",32,3},{"power_plant",10,4,"flat",32,3},{"department_store",6,8,"flat",32,2}}) do
    for _,depth in ipairs({24,28,36,44,56,72}) do
        local o=match(k[1],1,1,k[2],k[3])
        o.depth=depth
        local built,peak,low,back=check(grid("TILESET_JOHTO",14,16,brick),o)
        local outline,roofs=0,{}
        local rear,front={99,0},{99,0}
        for i=1,#built.indices,3 do
            local t={}
            for n=0,2 do t[n+1]=built.vertices[built.indices[i+n]] end
            if t[1][7]>.3 then
                local v=math.min(t[1][5],t[2][5],t[3][5])*256-16
                local n=math.min(t[1][3],t[2][3],t[3][3])
                if v<.5 and k[4]~="hip" then
                    outline=outline+1
                    assert(math.abs(n-back)<.1,k[1].." repeats its outline")
                end
                for _,q in ipairs(t) do
                    roofs[#roofs+1]=q
                    for _,e in ipairs({{back,rear},{low,front}}) do
                        if math.abs(q[3]-e[1])<.02 then
                            e[2][1],e[2][2]=math.min(e[2][1],q[1]),math.max(e[2][2],q[1])
                        end
                    end
                end
            end
        end
        assert(outline<=2,k[1].." shows its outline twice")
        assert(math.abs(rear[1]-front[1])<1e-6 and math.abs(rear[2]-front[2])<1e-6,k[1].." has cut its roof corners")
        if k[4]=="flat" then
            local scale=k[3]*16-32<=48 and 1.15 or 1
            assert(math.abs(peak-((k[3]*16-32)*scale+2+k[6]))<1e-6,k[1].." has something on its roof")
        elseif k[4]=="shed" then
            local eave=peak-depth*.22
            local run=(low-back)*16
            for _,q in ipairs(roofs) do
                if q[2]*16>eave-.01 then
                    assert(math.abs(q[2]*16-eave-depth*.22*(low-q[3])*16/run)<.02,k[1].." has a seam in its roof")
                end
            end
        end
    end
end
-- The ends of a Kanto gable keep the chequer drawn there, and doors, windows
-- and signs come forward with their own pixels.
local cottage=match("pallet_house",0,0,4,3)
cottage.marks={{"door",16,32,16,16},{"window",40,32,16,8},{"sign",0,32,16,8}}
local mesh=check(grid("TILESET_KANTO",4,3,brick),cottage)
local ends,frame=0,{}
for i=1,#mesh.indices,3 do
    local a,b,c=mesh.vertices[mesh.indices[i]],mesh.vertices[mesh.indices[i+1]],mesh.vertices[mesh.indices[i+2]]
    if a[7]>.5 and math.abs(a[6])>.3 then
        ends=ends+1
        for _,v in ipairs({a,b,c}) do assert(v[4]*64>=1.99 and v[4]*64<=14.01 and v[5]*48<=13.01,"the ends lost their chequer") end
    end
    -- Relief, in front of the wall. Its texels must be the ones beneath it.
    if a[8]>.99 and (a[5]~=b[5] or b[5]~=c[5]) and math.min(a[3],b[3],c[3])>3+1.2/16 and math.max(a[2],b[2],c[2])*16<16*1.15+.01 then
        for _,v in ipairs({a,b,c}) do
            assert(math.abs(v[4]*64-v[1]*16)<.01 and math.abs((48-v[5]*48)*1.15-v[2]*16)<.01,"relief moves the art")
        end
        frame[#frame+1]=a
    end
end
assert(ends>0 and #frame>=16,"relief is missing")
-- The two halves of a front cut by the map edge agree on where its rear is.
local upper=match("annex",1,1,4,2)
upper.over,upper.base=32,32
upper.design={roof="hip",split=32,lip=4}
upper.depth=24
local lower=match("gate_front",1,0,4,2)
lower.open=true
assert(Facades.depth(upper)==Facades.depth(lower),"a building steps at the map edge")
local _,over=check(grid("TILESET_JOHTO",6,4,brick),upper)
assert(over>32,"an upper half fell to the ground")

-- Nothing but the ground stands at a house's foot, and its body is closed on
-- both sides. No strip of roof rises past the ridge line, as a parapet did.
local function sides(key,w,h,split)
    local wall=5
    local town=grid("TILESET_KANTO",w+2,h+2,brick)
    local m=check(town,match(key,1,1,w,h,{{split,h*16,wall,w*16-wall}}))
    local ridge,left,right=0,0,0
    for _,v in ipairs(m.vertices) do
        if v[7]>.5 then ridge=math.max(ridge,v[2]) end
    end
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        assert(math.max(a[2],b[2],c[2])<=ridge+1e-6,key.." has fins above its roof")
        if math.abs(a[6])>.99 and a[1]==b[1] and b[1]==c[1] then
            local area=math.abs((b[3]-a[3])*(c[2]-a[2])-(c[3]-a[3])*(b[2]-a[2]))/2
            if math.abs(a[1]-1-wall/16)<1e-6 then left=left+area end
            if math.abs(a[1]-1-w+wall/16)<1e-6 then right=right+area end
            -- The outline of the front is one or two columns wide.
            for _,v in ipairs({a,b,c}) do
                local column=v[4]*town.w*16-16
                assert(math.abs(a[1]-1-wall/16)>1e-6 or column>=8-1e-6 or math.min(a[3],b[3],c[3])>h+1-1e-6,key.." has a black side")
            end
        end
    end
    assert(left>1 and math.abs(left-right)<1e-6,key.." is not solid")
end
for _,k in ipairs({{"oak_lab",6,4,32},{"kanto_center",4,4,32},{"johto_house",4,4,32},{"pallet_house",4,3,24},{"kanto_gym",6,4,40}}) do
    sides(k[1],k[2],k[3],k[4])
end

-- A warp mat against a side wall gets a doorway in it, on that side only.
local hall=match("kanto_house",1,1,4,4)
hall.portals={{-1,33,63}}
local plain=check(grid("TILESET_KANTO",6,6,brick),match("kanto_house",1,1,4,4))
local m=check(grid("TILESET_KANTO",6,6,brick),hall)
assert(#m.indices==#plain.indices+6,"a side entrance needs one doorway")

-- Doors, mats and signs just north of a building show over its roof. Its rear
-- wall comes forward for them. Far ones change nothing.
local function clear(key,spots,h)
    local o=match(key,2,2,4,h or 4)
    Facades.clear({o},spots)
    return o
end
local whole=clear("kanto_house",{})
assert(whole.depth==56 and clear("kanto_house",{{0,16,32}}).depth==56,"shallow without a reason")
local near=clear("kanto_house",{{32,48,32}})
assert(near.depth>=24 and near.depth<56 and Facades.height(near,near.depth)<=64*Mesh.indoorDepth+.5,"a door is hidden")
assert(clear("kanto_house",{{32,48,32,true}}).depth>=near.depth,"a fence counts for more than a door")
local one,two=match("kanto_house",0,2,4,4),match("kanto_house",4,2,4,4)
Facades.clear({one,two},{{16,32,16}})
assert(one.depth==two.depth,"a row of houses has a ragged rear edge")

-- Gaps in a mask stay open. A cut-back mast leaves the upper right corner
-- empty and closes the lower roof beneath it.
local mast=match("radio_tower",0,0,4,4,{{0,32,0,32},{40,64,0,16},{40,64,48,64}})
m=check(grid("TILESET_JOHTO_MODERN",4,4,brick),mast)
local lid
for i=1,#m.indices,3 do
    local x,row,up=0,0,true
    for k=0,2 do
        local v=m.vertices[m.indices[i+k]]
        x,row=x+v[4]*64/3,row+v[5]*64/3
        up=up and v[7]>.99
        if up and v[1]>2.5 then lid=true end
    end
    assert(not (row<31 and x>33) and not (row>41 and x>17 and x<47),"masked background was lifted")
end
assert(lid,"open lower roof")
-- Doorless rows are only raised from a complete outline of walls.
local function row(town,x,z)
    town.edits[x..","..z]={16,17,10,11,0x07}
    town.edits[(x+1)..","..z]={17,18,11,12,0x07}
    town.edits[x..","..z+1]={26,27,1,2,0x07}
    town.edits[(x+1)..","..z+1]={27,28,2,22,0x07}
end
local town=grid("TILESET_JOHTO_MODERN",8,6,floor,nil,{["1,2"]=true})
row(town,1,1)
row(town,3,1)
town.edits["1,2"]={26,27,1,2,0}
assert(#place(town,{})==1,"an open warp was buried")
town=grid("TILESET_JOHTO_MODERN",8,6,floor)
row(town,1,1)
row(town,3,1)
list=place(town,{})
assert(#list==2 and list[1].key=="annex" and list[2].x==3)
solid(town,list[1])
town.edits["4,2"]={27,28,2,22,0}
assert(#place(town,{})==1,"a house was guessed over a path")
-- Its roof alone, at the south edge, is held up by the next map's walls.
town=grid("TILESET_JOHTO_MODERN",4,2,floor)
row(town,1,1)
list=place(town,{})
assert(#list==1 and list[1].over==32)
local _,_,front=check(town,list[1])
assert(front>3.9,"cropped roof hangs over this map")
-- Gatehouses, locked houses and fronts cut by the sides of the map are all
-- raised. Left on the floor they would keep their painted shadows.
local function paint(town,x,z,rows)
    for j=1,#rows,2 do
        for i=1,#rows[j],2 do
            local a,b=rows[j],rows[j+1]
            local lock=a[i]==55 or a[i+1]==55
            town.edits[(x+(i-1)/2)..","..(z+(j-1)/2)]={a[i],a[i+1],b[i],b[i+1],lock and 0x71 or 7}
        end
    end
end
local gate={{49,54,54,52},{65,72,72,68},{65,72,72,68},{81,82,82,84},{26,7,7,28},{26,38,38,28},{26,7,7,28},{1,2,2,22}}
town=grid("TILESET_JOHTO",6,8,floor)
paint(town,1,1,gate)
list=place(town,{})
assert(#list==1 and list[1].w==2 and list[1].h==4,"a gatehouse is still flat")
solid(town,list[1])
town=grid("TILESET_JOHTO",6,4,floor)
paint(town,1,1,{{16,17,17,18},{10,11,11,12},{26,55,56,28},{1,57,58,22}})
assert(#place(town,{})==1,"a locked house is still flat")
for _,side in ipairs({0,4}) do
    town=grid("TILESET_JOHTO",6,4,floor)
    local west=side==0
    paint(town,side,1,west and {{17,17,17,18},{11,11,11,12},{27,27,27,28},{2,2,2,22}}
        or {{16,17,17,17},{10,11,11,11},{26,27,27,27},{1,2,2,2}})
    list=place(town,{})
    assert(#list==1 and list[1].x==side and list[1].w==2,"a front cut by the map edge is still flat")
    check(town,list[1])
end
town=grid("TILESET_KANTO",6,6,floor)
paint(town,1,1,{{5,6,83,83,8,9},{21,56,18,18,56,25},{21,56,18,18,56,25},{21,22,23,23,24,25},
    {37,38,10,10,40,41},{15,34,34,34,34,31},{15,10,10,10,10,31},{29,26,26,26,26,60}})
assert(#place(town,{})==1,"a tall Kanto house is still flat")
-- Side walls continue the plain wall round the corner. A window there would
-- glow along the whole side at night. In the door's course of a gabled house
-- the windows outnumber the plain tiles. The top course here has nothing else.
local function plainSides(rows,key,courses)
    local w,h=#rows[1],#rows
    town=grid("TILESET_KANTO",w/2+2,h/2+2,floor,nil,{["2,"..h/2]=true})
    paint(town,1,1,rows)
    town.edits["2,"..h/2][5]=0x71
    list=place(town,{match(key,1,1,w/2,h/2,{{24,h*8,5,w*8-5}})})
    assert(#list==1 and list[1].key==key and list[1].skin,key.." has no side walls")
    local built=check(town,list[1])
    local seen={}
    for i=1,#built.indices,3 do
        local a,b,c=built.vertices[built.indices[i]],built.vertices[built.indices[i+1]],built.vertices[built.indices[i+2]]
        local flush=math.abs(a[1]-1-5/16)<1e-6 or math.abs(a[1]-1-w/2+5/16)<1e-6
        if math.abs(a[6])>.99 and flush and math.min(a[3],b[3],c[3])<h/2+1-1e-6 then
            local column=math.floor((a[4]+b[4]+c[4])/3*town.w*2)-1
            local row=math.floor((a[5]+b[5]+c[5])/3*town.h*2)-1
            local tile=rows[row] and rows[row][column]
            assert(tile and not ({[10]=1,[50]=1,[11]=1,[12]=1,[27]=1,[28]=1})[tile],
                key.." has a window or door on its side: "..tostring(tile))
            seen[row]=true
        end
    end
    for _,row in ipairs(courses) do assert(seen[row],key.." side misses course "..row) end
end
plainSides({{5,6,7,7,7,7,8,9},{21,22,23,23,23,23,24,25},{37,38,50,34,50,50,40,41},
    {92,23,23,23,23,23,23,93},{15,34,11,12,10,10,34,31},{29,26,27,28,26,26,26,60}},"pallet_house",{4,5,6})
plainSides({{5,6,7,7,7,7,8,9},{21,22,23,23,23,23,24,25},{37,38,50,34,50,50,40,41},
    {92,10,10,10,10,10,10,93},{15,34,11,12,10,10,34,31},{29,26,27,28,26,26,26,60}},"pallet_house",{5,6})
-- The flat tops of the Radio Tower, over the mast and the lower wing, are the
-- dark steel bar drawn across columns 10 to 21 of row 17. The ink beside it
-- turned them into black boxes.
local tops,wing=0,0
mast=check(grid("TILESET_JOHTO_MODERN",4,12,brick),match("radio_tower",0,0,4,12,{{0,1,1,3},{1,96,0,32}}))
for i=1,#mast.indices,3 do
    local a,b,c=mast.vertices[mast.indices[i]],mast.vertices[mast.indices[i+1]],mast.vertices[mast.indices[i+2]]
    if a[7]>.99 then
        for _,v in ipairs({a,b,c}) do
            local x,row=v[4]*64,v[5]*192
            assert(x>10 and x<22 and row>17 and row<18,"the Radio Tower has a black roof")
        end
        tops=tops+1
        if math.min(a[1],b[1],c[1])>=2-1e-6 then wing=wing+1 end
    end
end
assert(tops>wing and wing>=2,"the lower wing of the Radio Tower is open")
-- The same bytes elsewhere are not a house.
local park=grid("TILESET_FOREST",8,6,floor)
row(park,1,1)
assert(#place(park,{})==0)
print("ok crystal facades")
