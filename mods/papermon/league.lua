-- League ornaments. The three courses of a column fit between the
-- plinth and the crown. Leave a strip of carpet visible between rows
-- at the field tilt, even with the whole back wall restored.
local _,module=...
local G,P=module("geometry"),module("parts")
local L,draw={},{}
local ink,slate,white=0x52526a,0x6a7373,0xffffff

local ice=G.panel(15.6,14,8.35,2.4,.62,3)
local seam=G.panel(14.7,13.2,1.1,2.1,0,2)
function draw.ice_column(p)
    p:case(.1,0,.4,15.9,1,15.6,2,ink)
    p:case(.2,1,.6,15.8,5.7,15.4,2.5,0xb4b4a4,0xdedede)
    p:front(3,13,1,5.71,15.43,3,35,10,4,1.13)
    for i=0,2 do
        local y=5.7+9*i
        p:shape(seam,0x318bd5,{8,y+.36,14.6,pitch=-math.pi/2})
        p:shape(ice,{body=0x62b4f6,edge=0x7bcdff,front=0xbde6ff},{8,y+4.84,15,pitch=-math.pi/2})
        -- Each bevel carries its own highlight. Keep the diagonal
        -- reflections on the front and the skylight on the top.
        p:front(2.6,13.4,y+1.29,y+8.41,15.03,3,28-8*i,10,6,1.12,21)
        p:front(1.15,2.6,y+1.29,y+8.41,14.6,1,28-8*i,1,6,1.14,21)
    end
    p:top(2.7,13.3,1.65,14.35,32.74,3,2,10,10,1.05,21)
end

local stone=G.lathe({{0,0},{6.7,0,"line"},{8,1,"dark"},{8,3.8,"edge"},{7.4,5,"light"},
    {6.4,5.5,"line"},{6.4,6.1},{0,6.1}},20)
local course=G.lathe({{0,0},{6.18,0,"line"},{6.18,.74,"light"},{7,1.48,"edge"},
    {7,2.2,"shaft"},{7,8.06,"dark"},{6.4,8.8,"cap"},{0,8.8}},20)
-- Project the dither onto the round shaft and the stepped highlights
-- onto the crown. The recessed joints have their own stone colours.
for _,v in ipairs(course.vertices) do
    if v[2]==8.8 then
        v[4],v[5]=.5+v[1]/12.8,.5+v[3]/12.8
    else
        v[4],v[5]=.5+v[1]/14,(8.06-v[2])/5.86
    end
end
function draw.stone_column(p)
    local style={body=0x94a4b4,line=slate,dark=0x838b8b,light=0xdee6ee,edge=0xb4c5cd,cap=0xdee6ee}
    p:shape(stone,style,{8,0,8})
    for i=0,2 do
        style.shaft=G.art(1,26-i*8,14,5,21,1.12)
        if i==2 then style.cap=G.art(2,2,12,9,21,1.06) end
        p:shape(course,style,{8,6.1+i*8.8,8})
    end
end

local arch=G.arch(4.5,3.32,22.7,10.6,16)
local rim=G.arch(6.7,1.1,22.7,11,16)
function draw.league_arch(p)
    p:case(.1,0,.8,15.9,1,15.2,1.9,ink)
    p:case(.05,1,.5,15.95,5.8,15.5,1.2,0xbd94e6,0xe6c5f6)
    p:front(1.25,14.75,1,5.8,15.53,1,34,14,5,1.1,21)
    p:shape(arch,{body=0xb452cd,inner=0x9439b4,outer=0xe6c5f6},{8,5.8,8})
    p:shape(rim,{body=0xbd94e6,inner=0x9439b4,outer=0xe6c5f6},{8,5.8,8.7})
    -- A recessed violet backing and three striped gold flutes.
    p:case(3.43,5.8,3.2,12.57,28.5,10.8,.65,0x9439b4)
    for x=6,10,2 do
        p:lathe(x,11.06,.99,.99,5.8,22.3,0xbdb452,0xe6de7b,8)
        p:front(x-.7,x,5.8,28.1,12.08,6,13,1,20,1.12,21)
    end
    p:case(5,5.8,3.8,11,30.05,8.5,1,0xb452cd)
    p:case(6,33.85,3.7,10,36.4,14.2,.72,0xe6c5f6,white)
end

-- Cross sections follow the hooked silhouette. Mirror the actual ivory
-- as well as the specular line so each pair turns towards the aisle.
local ivory=G.loft({
    {0,13,0,4.92,5.1},{.12,18,0,4.86,4.96},{.42,22,0,4.57,4.6},
    {1.1,26,0,4,4.06},{2.1,30,0,3.33,3.51},{3.6,34,0,2.25,2.6},
    {5.4,37.7,0,1.22,1.5},{6.55,39.8,0,.34,.42}
},14)
for i,group in ipairs(ivory.groups) do
    if group=="body" then
        local a=ivory.vertices[ivory.indices[3*i-2]]
        local b=ivory.vertices[ivory.indices[3*i-1]]
        local c=ivory.vertices[ivory.indices[3*i]]
        local y=(a[2]+b[2]+c[2])/3
        local u=(a[4]+b[4]+c[4])/3
        if y<19 then ivory.groups[i]="root"
        elseif y>37 then ivory.groups[i]="cap"
        elseif u>.93 or u<.05 then ivory.groups[i]="root"
        elseif u>.56 and u<.71 or y>32 then ivory.groups[i]="light" end
    end
end
local socket=G.lathe({{0,10},{5,10,"line"},{5.84,11,"dark"},{5.84,13.3,"lip"},
    {5.25,15.2,"lip"},{4.78,15.2,"line"},{4.62,13},{0,13}},16)
function draw.dragon_fang(p,obj)
    p:case(.1,0,.2,15.9,.94,15.8,2,ink)
    p:case(.2,.94,.33,15.8,6.3,15.67,1.9,0x94948b,0xdee6e6)
    p:front(2,14,1,6.28,15.7,2,34,12,5,1.12,21)
    p:case(.4,6.3,.55,15.6,7.23,15.45,2,ink)
    p:case(.1,7.23,.25,15.9,11.23,15.75,1.8,0xac9441,0xf6ee94)
    p:front(2,14,7.25,11.2,15.78,2,29,12,4,1.15,21)
    p:case(.12,11.23,.28,15.88,12,15.72,1.82,0xd5c56a,0xf6ee94)
    p:shape(socket,{body=ink,line=0x62626a,dark=0xc58383,lip=0xe6aca4},{8,1,8})
    p:shape(ivory,{body=0xbdbdc5,root=0x94949c,light=0xd5d5de,cap=white},
        {8,0,8,scale={obj.finish=="left" and -1 or 1,1,1}})
end

function L.draw(m,g,obj)
    local v=obj.top+(obj.art[2]>=8 and .5 or 0)
    local p=P.at(m,g,obj.x,obj.z,obj.x,v)
    p:foot(8,8,14,13,.64)
    draw[obj.key](p,obj)
end

local floors={ice_column=0x2a8,stone_column=0x2d0,league_arch=0x2f0,dragon_fang=0x310}
function L.fit(m,g,obj,fill)
    local x,z=obj.x,obj.top
    local carpet=floors[obj.key]
    if obj.z==z+1 then
        -- Restore the lower course of the rail behind the back pair.
        local upper=g:mid(x,z-1)
        g.panel[g.key(x,z)]=upper==0x286 and 0x287 or 0x285
        fill(x,z+1,1,2,carpet)
    else
        fill(x,z,1,3,carpet)
    end
    -- A three-pixel shadow from the round base spills to the left.
    if obj.key=="stone_column" then
        local foot=z+2
        local side=g:mid(x-1,foot)
        if side==0x34c or side==0x358 then fill(x-1,foot,1,1,carpet) end
    end
    L.draw(m,g,obj)
end

-- The carpet border is blocked, but flush with the aisle. The identical
-- gold stamps *across* the aisle are the lid of a wall two courses high.
-- Its first row is walkable, including where a statue masks the lid.
local Mesh,Relief=module("mesh"),module("relief")
local function rail(m,g,paint,carpet,x,z,stop)
    local width=(stop-x)*16
    local height=32*Mesh.indoorDepth/Mesh.indoorRise
    -- Below the two-pixel lintel the outline turns down at both jambs.
    -- Read their positions from the ink so the passage stays carpeted
    -- even when the warp itself has a blocking collision code.
    local v=z*16+17
    local edge=Relief.ink(g,x*16,v)
    local left,right
    for u=1,width-2 do
        if Relief.ink(g,x*16+u,v+1)==edge then left,right=left or u,u end
    end
    local cuts={}
    if left and right-left>16 then cuts[1]={left+1,0,right-left-1,height*30/32} end
    -- Match the projected pitch of the surrounding floor. Keep the rear
    -- two rows free for feet and place the wall on the last solid row.
    local panel=G.cutBox(width,height,16,cuts)
    P.at(m,g,x,z):shape(panel,{body=0xa45241,base=false,reveal=ink,
        front=G.art(0,16,width,32,Mesh.wallArt,1.09),top=G.art(0,0,width,16,Mesh.wallArt,1.06)},
        {width/2,0,40})
    for i=x,stop-1 do
        for j=z,z+2 do paint[g.key(i,j)]=carpet end
        local c=g:at(i,z)
        c.wall,c.wallRows,c.wallHeight=true,3,height/16
        for j=z,z+2 do g:at(i,j).wallOwner=z end
    end
end

function L.surround(m,g,paint,plain)
    local first,last,west,east,carpet
    for _,obj in ipairs(g.catalogue) do
        if obj.owner=="league.lua" then
            first=math.min(first or obj.z,obj.z)
            last=math.max(last or obj.z,obj.z)
            west=math.min(west or obj.x,obj.x)
            east=math.max(east or obj.x,obj.x)
            carpet=plain[floors[obj.key]]
        end
    end
    if not carpet or west==east then return end
    local cap=g:mid(west,last+1)
    if cap<0 or g:mid(east,last+1)~=cap then return end
    for _,dir in ipairs({-1,1}) do
        local i=(dir<0 and west or east)+dir
        while g:mid(i,last+1)==cap and not g:blocked(i,last) do i=i+dir end
        if g:mid(i,last+1)==cap then
            for j=first,last do
                if g:blocked(i,j) then paint[g.key(i,j)]={i,j} end
            end
        end
    end
    -- A second run can enclose an antechamber beyond the gate.
    for j=last+1,g.z1-2 do
        local i=g.x0
        while i<=g.x1 do
            local l=i
            while i<=g.x1 and g:mid(i,j)==cap do i=i+1 end
            if i-l>=3 and g:blocked(l,j+1) and g:blocked(l,j+2) then rail(m,g,paint,carpet,l,j,i) end
            i=i+1
        end
    end
end
return L
