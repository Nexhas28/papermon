-- Burgled house: fallen furniture and floor debris. The upright table
-- and chairs keep their shared builders. The loose objects use their
-- own shapes and the snapped leg comes from the damaged table art.
local _,module=...
local P,R,Art=module("parts"),module("relief"),module("art")
local G,Mesh=module("geometry"),module("mesh")
local B={}
local ink,white,grey,gold,tan=0x52526a,0xffffff,0x94948c,0xac9441,0xd5c56a
-- Art rows covered by one pixel of height at the field pitch.
local lift=Mesh.indoorRise/Mesh.indoorDepth

local function key(i,j) return (j+256)*1024+i+256 end

-- Compare the live artwork with the intact stamp for that cell. Cells are
-- relative to the placement's art origin, e.g. intact["0,-1"].
local function changed(p,intact)
    local g=p.g
    local ax,az=p.u*16,p.v*16
    return function(i,j)
        local c=R.ink(g,ax+i,az+j)
        if c<=0 then return end
        local ci,cj=math.floor(i/16),math.floor(j/16)
        local mid=intact[ci..","..cj]
        if not mid then return end
        local cell=g:at(p.u+ci,p.v+cj)
        local ts=cell and g.sources[cell.pair]
        local t=ts and Art.tile(ts,mid)
        if t and Art.pixel(ts,t,i%16,j%16)==c then return end
        return c
    end
end

-- A height field over source pixels. Each top keeps its native screen
-- row: a pixel raised by h moves h*lift rows south. Sides take the
-- colour of the edge pixel and run down to the floor.
function B.raise(p,l,t,r,b,height,side)
    local H={}
    local function h(i,j)
        if i<l or i>=r or j<t or j>=b then return 0 end
        local k=key(i,j)
        local v=H[k]
        if v==nil then v=height(i,j) or 0; H[k]=v end
        return v
    end
    local faces=0
    for j=t,b-1 do
        local i=l
        while i<r do
            local y=h(i,j)
            local e=i+1
            while e<r and h(e,j)==y do e=e+1 end
            if y>0 then
                local z=j+y*lift
                p:top(i,e,z,z+1,y,i,j,e-i,1,1,21)
                faces=faces+1
            end
            i=e
        end
        for x=l,r-1 do
            local y=h(x,j)
            if y>0 then
                local z=j+y*lift
                local function wall(q1,q2,q3,q4,light)
                    local a1,a2,a3,a4=p:pt(unpack(q1)),p:pt(unpack(q2)),p:pt(unpack(q3)),p:pt(unpack(q4))
                    if side then p.m:solid(a1,a2,a3,a4,side,light,true)
                    else p:plane(a1,a2,a3,a4,x,j,1,1,light,21) end
                end
                if h(x,j+1)<y then wall({x,y,z+1},{x+1,y,z+1},{x+1,0,z+1},{x,0,z+1},.82) end
                if h(x,j-1)<y then wall({x+1,y,z},{x,y,z},{x,0,z},{x+1,0,z},.82) end
                if h(x-1,j)<y then wall({x,y,z},{x,y,z+1},{x,0,z+1},{x,0,z},.9) end
                if h(x+1,j)<y then wall({x+1,y,z+1},{x+1,y,z},{x+1,0,z},{x+1,0,z+1},.9) end
            end
        end
    end
    return faces
end

local function within(test,height)
    return function(i,j)
        local c=test(i,j)
        return c and height(c,i,j)
    end
end
-- The host converts the native palette with its own rounding, so match
-- broad colour families rather than exact packed values.
local function family(c)
    local r,g,b=math.floor(c/65536)%256,math.floor(c/256)%256,c%256
    local hi=math.max(r,g,b)
    if hi<0x70 then return "ink" end
    if r>=g and g>b+30 and r>0x90 then return "gold" end
end

-- The left front leg snapped off and lies beside the table. A stub of
-- it remains under the corner. The apron line above stays on the top.
local function brokenTable(p)
    module("domestic").tableSet(p,true)
    local diff=changed(p,{["0,1"]=0x130,["0,2"]=0x134})
    B.raise(p,0,28,11,35,within(diff,function(c)
        local f=family(c)
        return (f=="ink" or f=="gold") and 2.5
    end),ink)
end

local book=module("closedbook")

-- The cloth is gathered into two ridges. Each section runs from
-- hem to hem through the folds and back under the cloth.
local cloth=G.new()
do
    local last
    local rows={
        {4.1,3.2,4,5.1,6.6,7.85,.65,.38,.55},
        {5.4,1.9,3.4,5,7.1,9,1.85,.95,1.45},
        {6.9,1,3.8,5.8,7.8,10.6,2.4,1.3,1.86},
        {8.1,2.6,4.5,6.2,8.2,10.9,1.92,.76,1.13},
        {9.25,4,4.6,5.25,5.7,6.4,.65,.36,.43},
    }
    for index,row in ipairs(rows) do
        local z,l,a,b,c,r,h,y,k=unpack(row)
        local ring={{l,0,z},{l,.32,z},{a,h,z},{b,y,z},{c,k,z},{r,.32,z},{r,0,z},{c,0,z},{b,0,z},{a,0,z}}
        if last then
            for i,group in ipairs({"hem","body","crease","body","shade","hem","hem","hem","hem","hem"}) do
                local j=i%#ring+1
                cloth:face(last[i],ring[i],ring[j],last[j],group)
            end
        end
        if not last or index==#rows then
            for i=2,5 do
                local u,v=ring[i],ring[i+1]
                local d,e=ring[(12-i)%10+1],ring[12-i]
                if last then cloth:face(d,e,v,u,"hem") else cloth:face(u,v,e,d,"hem") end
            end
        end
        last=ring
    end
end
local sheet=G.cutBox(6,.4,7,{})
local function papers(p)
    -- One lined sheet on the west cell. The blue book's shadow ends
    -- above the cloth and never becomes part of either object.
    p:shape(sheet,{body=0xc5bdd5,top=G.art(-6,3,6,7)},{-3,0,6.5+.4*lift})
    p:shape(cloth,{body=white,shade=0xeeeef6,crease=0xe6e1ef,hem=0xc5bdd5})
end
-- The pot rolled onto its side with the mouth towards the south-west.
-- Its white lip and the soil inside face the leaves, which spill west
-- across the boards with a trail of gold earth.
local radius,length=3.5,9
local pot=G.cached(function(detail)
    local r,l=radius,length
    return G.lathe({{0,0,"ink"},{r*.63,0,"ink"},{r*.69,.6,"body"},{r*.77,2,"ink"},{r*.79,3,"body"},
        {r*.86,4.7,"ink"},{r*.87,5.8,"body"},{r*.94,l-1.7,"ink"},{r*.96,l-.55,"ink"},{r,l,"lip"},
        {r*.74,l,"soil"},{r*.68,l-.8,"soil"},{0,l-.8}},({10,14,18})[detail])
end)
local potPaint={body=grey,ink=ink,lip=white,soil=tan}
-- The barrel tapers. Its shoulder and the rim, not the narrow base,
-- are the two points which rest on the boards.
local roll=math.pi/2-math.atan(.14*radius/(length-4.7))
local resting=radius*math.sin(roll)-length*math.cos(roll)
local stem=G.sweep({{20.7,3,20.2,.69},{18.4,1.42,20.7,.67},
    {16.1,.68,20.2,.6},{13.4,.64,19.7,.5},{10.4,.76,19.3,.44}},7)
local clod=G.loft({{0,0,0,1,.86},{-.12,.55,.06,.86,.75},{.05,.94,0,.5,.38}},6)
local fresh={edge=0x465b56,back=0x397352,light=0xa4ffb4,body=0x6ac56a}
local shade={edge=ink,back=0x395b52,light=0x6ac56a,body=0x529452}
local function blade(x,z,u,v,width,rise,paint)
    local dx,dz=x-u,z-v
    local span=math.sqrt(dx*dx+dz*dz)
    local leaf=G.leaf(span,width,rise,.51,.45,6)
    -- Pitch each base up to the stalk while the tip touches down.
    local low=math.huge
    for _,q in ipairs(leaf.vertices) do
        q[2]=q[2]+.45*(1+q[3]/span)
        low=math.min(low,q[2])
    end
    return {leaf,paint,{x,-low,z,yaw=math.atan2(dx,dz)}}
end
local fronds={
    blade(16.1,20.2,17.4,14.4,3.8,1.25,shade),
    blade(13.4,19.7,13.2,11.4,4.2,1.88,fresh),
    blade(10.4,19.3,7.3,11.4,5,1.61,fresh),
    blade(10.4,19.3,3.3,21.5,5.4,1.72,fresh),
    blade(11.9,19.5,5.6,25.9,4.1,1.48,shade),
    blade(13.4,19.7,13.6,25.9,4.4,1.65,fresh),
    blade(16.1,20.2,18.3,24.8,3.66,1.24,shade),
}
local function plant(p)
    p:shape(pot(),potPaint,{27.8,resting,16.3,roll=roll,yaw=.5})
    p:shape(stem,0x806433)
    for _,leaf in ipairs(fronds) do p:shape(unpack(leaf)) end
    for _,lump in ipairs({{19.4,18,1.55},{18.3,19.45,.84},{19.4,22.2,1.22},{17.8,21.55,.61}}) do
        local x,z,r=unpack(lump)
        p:shape(clod,{body=gold,cap=tan},{x,0,z,scale={r,r,r}})
    end
    p:foot(24,18.6,10,6,.47)
    p:foot(11.8,20.6,14,9,.35)
end
-- Fill each claimed cell with the material it would show when tidy.
function B.prepare(_,obj,fill)
    local x,z=obj.left,obj.top
    if obj.root=="dining_table" then
        fill(x,z,2,2,0x12c)
        fill(x,z+2,2,1,0x134)
    elseif obj.root=="chair" then
        fill(obj.x,obj.z,1,1,0x12c)
    else
        fill(obj.x,obj.z,1,1,0x109)
        if obj.root=="plant_pot" then fill(x,z,2,2,0x109) end
    end
end

function B.draw(m,g,obj,isolated)
    local x,z=obj.x,obj.z
    if obj.root=="chair" then
        -- The adjacent straight chair supplies the unrotated upholstery.
        local row=obj.key=="rotated_chair" and (obj.back=="left" and -1 or 1) or 0
        return module("seating").chair(P.at(m,g,x,z,x,z+row),obj)
    end
    local p=P.at(m,g,obj.left,obj.top)
    if obj.root=="dining_table" then brokenTable(p)
    elseif obj.root=="floor_book" then book(p,obj.key)
    elseif obj.key=="loose_papers" then
        local q=P.at(m,g,x,z)
        papers(q)
        if not isolated then book(q,"blue_book") end
    elseif obj.key=="toppled_plant" then plant(p) end
end
return B
