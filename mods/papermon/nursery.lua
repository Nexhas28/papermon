-- Day Care and club interiors, in source pixels from the complete stamp.
local _,module=...
local G,P,Mesh=module("geometry"),module("parts"),module("mesh")
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local ink=0x52526a
local N,draw={},{}

-- Turn the well upward. Only the seven rows of grille art wrap the
-- front. The top has its own rim, soil and three separate leaf crowns.
local span,rim,well=23/depth,9/rise,3.5
local near=16+span/2
local trough=G.cutBox(16,span,7/rise,{{4,3/depth,8,18/depth,well}})
local troughPaint={body=0x7bbdde,front=false,reveal=0x4a8b62,inset=0xc5ac4a,
    base=G.art(0,30,16,-7,21,1.15)}
local border=G.new()
local function lip(x,z,X,Z,group)
    local a,b=near-(23-z)/depth,near-(23-Z)/depth
    border:face({x,rim,a},{x,rim,b},{X,rim,b},{X,rim,a},group)
end
for _,x in ipairs({0,15}) do lip(x,0,x+1,23,"edge") end
for _,x in ipairs({1,13}) do lip(x,1,x+2,23) end
for _,x in ipairs({3,12}) do lip(x,2,x+1,21,"recess") end
lip(1,0,15,1,"edge")
lip(3,1,13,2)
lip(4,20,12,21,"recess")
lip(3,21,13,23)
local borderPaint={body=0xbdeeee,edge=ink,recess=0x7b9cbd}
local crown=G.lathe({{0,0,"root"},{1.6,0,"root"},{1.8,well-.8,"shade"},
    {3.55,well+.25,"leaf"},{3.1,well+1.6,"leaf"},{2,well+2.55,"tip"},{0,well+2.8}},8)
local leaves={root=0x4a8b62,shade=0x5a9473,leaf=0x8bc583,tip=0xc5ee7b}
local planterFloor={[0x30e]=0x287,[0x2e1]=0x287,[0x30f]=0x288,[0x310]=0x288}
function draw.club_planter(p,obj,fill)
    fill(p.x,p.z,1,2,planterFloor[obj.mid])
    for _,x in ipairs({1,12}) do
        for _,z in ipairs({near-span,near-3}) do p:box(x,0,z,x+3,1/rise,z+3,ink) end
    end
    p:box(1,1/rise,near-span,15,2/rise,near,ink)
    p:shape(trough,troughPaint,{8,5.5/rise,near,pitch=-math.pi/2})
    p:shape(border,borderPaint)
    for i=0,2 do
        local z=near-(17.5-i*6)/depth
        p:shape(crown,leaves,{8,rim-well,z,yaw=math.pi/8,scale={1,1,1.08}})
    end
    p:foot(8,16,12,22,.55)
end

-- One mitred shell around the elbow. The front rail takes the five
-- patterned rows at their original pitch, including the corner repeat.
local deskHeight=9/rise
local desk=G.cached(function()
    local s=G.new()
    local function ring(inset,y,front)
        local l,r=inset,80-inset
        local bend,back=64+inset,48-11/depth+inset
        local f=48-(front or inset)
        local h=y/rise
        return {{l,h,back},{bend,h,back},{bend,h,inset},{r,h,inset},{r,h,f},{l,h,f}}
    end
    local last=ring(0,1,.75)
    local function close(up,y,group)
        s:cap(last,{72,y,40},{1,0,0},{0,0,1},80,48,up,group)
    end
    local function step(row,group)
        for i,a in ipairs(last) do
            local j=i%6+1
            if group=="case" and i==5 then
                s:face(last[j],a,row[i],row[j],"rail")
            else
                local name=type(group)=="table" and group[i] or group
                s:face(a,row[i],row[j],last[j],name)
            end
        end
        last=row
    end
    close(false,1/rise,"outline")
    step(ring(0,6,.75),"case")
    step(ring(0,7),"outline")
    step(ring(0,9),"edge")
    step(ring(1,9),{"case","outline","case","outline","white","outline"})
    step(ring(2,9),"white")
    close(true,deskHeight,"lid")
    return s
end)
local deskPaint={outline=ink,edge=0xb4b4a4,case=0x7b7b7b,white=0xffffff,lid=0xbde6ff,
    rail=G.art(0,47,80,-5,21,1.14)}
function draw.nursery_counter(p,_,fill)
    local g,x,z=p.g,p.x,p.z
    g.panel[g.key(x+4,z)]=0x2bb
    fill(x,z+1,5,2,0x287)
    p:shape(desk(),deskPaint)
    -- Only the right foot is exposed in the stamp. The trough hides
    -- the opposite end. Leave air under the rail on both arms.
    for _,a in ipairs({1,76}) do
        p:box(a,0,43.5,a+3,1/rise,46.5,ink)
    end
    p:box(1,0,34,4,1/rise,37,ink)
    for _,a in ipairs({65,76}) do p:box(a,0,1,a+3,1/rise,4,ink) end
    P.at(p.m,g,x,z+2):support(5,1,deskHeight)
    P.at(p.m,g,x+4,z+1):support(1,1,deskHeight)
    for i=0,4 do p:foot(8+i*16,41,17,11,.48) end
    p:foot(72,16,12,23,.5)
end

-- The two ends frame a walkable opening. Mirror the same short panel
-- and long return for the narrower pen, keeping both noses rounded.
local penFront=29/depth
local function rail(bend)
    local s=G.new()
    local function ring(i,h)
        local y=h/rise
        local f,b=penFront-i,penFront-4/depth+i
        local c=1.5-i*.5
        if bend then
            -- Two pixels of each end cap project into the open tile.
            -- Keep the rest of the sill inside the blocked column.
            local l,r=2+i,12-i
            return {{4+i,y,i},{r,y,i},{r,y,f-c},{r-c,y,f},{l+c,y,f},
                {l,y,f-c},{l,y,b+c},{l+c,y,b},{4+i,y,b}}
        end
        return {{i,y,b},{16,y,b},{18-i,y,b+c},{18-i,y,f-c},{16,y,f},{i,y,f}}
    end
    local last=ring(0,0)
    local function close(up,y,group)
        s:cap(last,{8,y/rise,penFront-2/depth},{1,0,0},{0,0,1},20,penFront,up,group)
    end
    local function step(i,h,group)
        local row=ring(i,h)
        for n,a in ipairs(last) do
            local j=n%#row+1
            if not bend and i==0 and h==8 and n==5 then
                s:face(last[j],a,row[n],row[j],"slots")
            else s:face(a,row[n],row[j],last[j],group) end
        end
        last=row
    end
    close(false,0,"ink")
    step(0,1,"ink")
    step(0,2,"body")
    step(0,3,"shadow")
    step(0,8,"body")
    step(.9,8,"ink")
    step(1.7,8,"body")
    close(true,8,"cap")
    return s
end
local short,corner=rail(false),rail(true)
local penPaint={body=0xacac83,ink=ink,shadow=0x838383,cap=0xdedeac}
function draw.playpen(p,obj,fill)
    local g,x,z=p.g,p.x,p.z
    local left=obj.back=="left"
    local dir=left and -1 or 1
    local width=obj.w*16
    local start=left and width or 0
    local pose={start,0,0,scale={dir,1,1}}
    local paint=setmetatable({slots=G.art(start,43,dir*16,-5,21,1.12)},{__index=penPaint})
    p:shape(short,paint,pose)
    pose[1]=start+(width-20)*dir
    p:shape(corner,penPaint,pose)
    p:foot(start+dir*9,penFront-2,14,7,.46)
    p:foot(start+dir*(width-12),penFront/2,8,25,.45)

    -- Move the grass up to the skirting, preserving the eight-pixel
    -- speckle repeat. Only the opening uses the grass-to-tile seam.
    local side=left and x or x+obj.w-1
    g.panel[g.key(side,z)]=0x2bb
    fill(side,z+1,1,2,0x287)
    local first=left and x+1 or x
    local u,v
    if g.sampleOr then u,v=g:sampleOr(0x2ee,first+1,z+1)
    else u,v=g:sample(0x2ee) end
    if not u or not v then u,v=first+1,z+1 end
    fill(first,z+1,obj.w-1,1,{u,v})
    fill(first,z+2,obj.w-1,1,0x303)
    for i=first,first+obj.w-2 do
        g:at(i,z).wallFloor={u,v}
        local cell=g:at(i,z+1)
        cell.wallCut,cell.wallDonor={.5,.5},{u,v+.5}
    end
end

function N.fit(m,g,obj,fill)
    draw[obj.key](P.at(m,g,obj.left,obj.top),obj,fill)
end
return N
