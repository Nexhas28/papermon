-- Gates are part of the live layout. A script can add or remove a
-- complete frame after map load. Match its full sequence of stamps.
-- Let the layout revision invalidate both the leaf and its supports.
local _,module=...
local P,B=module("parts"),module("partitions")
local G={}
local function height(g)
    -- The metal track ends level with the folded wall, including its lip.
    return g.officeWall and B.officeHeight-B.lip or B.height
end
local ink,edge,cap=0x50516a,0x9393a4,0xd4d8df
local function row(g,x,z,first,n)
    for i=0,n-1 do
        local c=g:at(x+i,z)
        if not (c and not c.void and c.mid==first+i and c.coll==7) then return false end
    end
    return true
end
-- Each leaf has a one-pixel recess on both sides. Two half shells
-- meet at the centre, with end faces only against the wall posts.
local Geometry=module("geometry")
local railTop=B.officeHeight*16
local depth=B.officeDepth*16
local function halfLeaf(head,thickness)
    local sill=head*3/22
    local panel=head-sill
    return Geometry.cutBox(8,sill+panel,thickness/2,{{1,sill,6,panel,1}})
end
local crossLeaf=halfLeaf(railTop-.5,depth)
local sideHead=railTop-B.lip*16
local sideLeaf=halfLeaf(sideHead,8)
local track=Geometry.cutBox(32,.5,depth,{})
local function leaves(p,i,face,along)
    local centre=i*8+4
    for side=-1,1,2 do
        local pose,reversed
        if along then
            pose={16+2*side,0,centre,yaw=side*math.pi/2}
            reversed=side==1 -- local left points south
        else
            pose={centre,0,32-depth/2+side*depth/4,yaw=side==-1 and math.pi or 0}
            reversed=side==-1
        end
        local first,last=i==0,i==3
        if reversed then first,last=last,first end
        p:shape(along and sideLeaf or crossLeaf,{body=ink,front=face,inset=face,reveal=edge,back=false,top=false,
            left=first and edge or false,right=last and edge or false},pose)
    end
end

-- Rows 4–7 run across the top. Only rows 8–29 belong on the leaves.
local function cardGate(p)
    local back=32-depth
    local rail=back+depth/4
    p:shape(track,{body=ink,top=false,base=false},{16,railTop-.5,32-depth/2})
    p:top(0,32,back,rail,railTop,0,4,32,1,1.06)
    for i=0,3 do
        local x=i*8
        leaves(p,i,Geometry.art(x,8,8,22,21,1.16),false)
        p:top(x,x+8,rail,32,railTop,x,5,8,3,1.08)
    end
    for x=8,24,16 do p:foot(x,31.2,17.4,11.3,.51) end
end

-- Overhead tracks share their back, front and top with the cornice
-- either side. Each moving sheet has its own lip and recessed body.
local function span(p,width,slats)
    local w,h=width*16,height(p.g)*16
    local back,front=32-16*(B.depth+B.back),32+16*B.front
    if p.g.officeWall then back,front=32-16*B.officeDepth,32 end
    p:box(0,0,back+.08,w,h,31.02,ink)
    p:box(0,h,back,w,h+B.lip*16,front,cap)
    p:box(0,h-2.1,back+.04,w,h,front-.05,edge)
    p:box(0,0,back+.02,w,1.51,front,ink)
    p:box(0,1.44,back+.31,w,2.1,front-.08,edge)
    local left,right=slats and 2.64 or .84,w-(slats and 2.64 or .84)
    p:box(0,2.03,back+.27,left,h-1.87,front-.18,edge)
    p:box(right,2.03,back+.27,w,h-1.87,front-.18,edge)
    p:front(.1,w-.1,h-2.11,h,front,0,slats and 1 or 4,w,3,1.12)
    if slats then
        local step=(h-4.2)/6
        for i=0,5 do
            local y=h-2.1-step*i
            p:box(left,y-step,30.34,right,y,31.42,ink)
            p:plane(p:pt(left,y,31.45),p:pt(right,y,31.45),p:pt(right,y-step,32.01),p:pt(left,y-step,32.01),
                2,i*4+4,w-4,4,1.14)
            p:box(left,y-step,31.43,right,y-step+.21,32.06,ink)
        end
    else
        local step=(right-left)/4
        for i=0,3 do
            local a=left+i*step
            local endZ=31.96-(i%2)*.34
            p:box(a,2.05,30.64,a+step-.1,h-2.05,endZ,ink)
            p:front(a,a+step-.1,2.11,h-2.1,endZ+.04,i*8,7,8,21,1.16)
        end
    end
    for i=0,width-1 do p:foot(i*16+8,31.2,17.4,11.3,.51) end
end

-- In a side passage the two rows of floor carry the gate. The first
-- stamp extends onto the adjacent wall. Match the four inset panels
-- of the transverse gate on both sides, with the silver strips on top.
local function sideGate(p,u,v)
    for i=0,3 do
        local z=i*8
        local face=Geometry.art(u+8*(i%2),v+8,8,22,21,1.14)
        leaves(p,i,face,true)
        p:box(14,railTop+.22,z,18,railTop+.45,z+7,0xcdd5d5)
    end
    p:box(12,sideHead,0,20,railTop,32,ink)
    p:box(13,railTop,0,19,railTop+.22,32,0x739c94)
    for z=8,24,16 do p:foot(16,z,12.5,17,.51) end
end

-- The mansion roller spans five cells. Allow for the slat pitch on
-- either side and the projected depth of the full track.
local function sideRoller(p,deep,u,v)
    local mesh=module("mesh")
    local d,mid=deep*16,8
    local left,right=mid-2.47,mid+2.47
    local h=(73-d*mesh.indoorDepth)/mesh.indoorRise-B.lip*16
    p:box(left,0,1.74,right,h,d-1.74,ink)
    p:box(left-.38,h,0,right+.38,h+B.lip*16,d,cap)
    p:box(left+.35,h+B.lip*16,.98,right-.35,h+B.lip*16+.28,d-.99,0xacacb4)
    for j=1,deep*2-1 do
        p:box(left+.49,h+B.lip*16+.26,j*8-.54,right-.49,h+B.lip*16+.45,j*8+.54,cap)
    end
    for _,z in ipairs({0,d-1.74}) do
        p:box(left-.14,0,z,right+.14,h,z+1.74,edge)
    end
    for side=-1,1,2 do
        local x=side<0 and left-.05 or right+.05
        for j=0,deep-1 do
            local a,b=j*16,(j+1)*16
            if j==0 then a=1.74 end
            if j==deep-1 then b=d-1.74 end
            if side>0 then a,b=b,a end
            local delta,endX=(h-2)/6,x+side*.48
            for i=0,5 do
                local y=h-i*delta
                p:plane(p:pt(x,y,a),p:pt(x,y,b),p:pt(endX,y-delta,b),p:pt(endX,y-delta,a),
                    u,v+4+4*i,16,4,1.12)
            end
        end
    end
    for i=0,deep-1 do p:foot(mid,i*16+8,12.5,17,.51) end
end
local steel={{0x3b0},{0x3b8}}
local roller={{0x2f9},{0x301}}
local function vertical(m,g,x,z,id,fill)
    local w,n,slats,floor
    local owner=g:at(x,z)
    if id==0x350 and g:mid(x,z+1)==0x358 then
        local d=g:mid(x,z+2)==0x362 and 2 or 0
        if not (row(g,x,z+2,0x360+d,1) and row(g,x,z+3,0x368+d,1) and row(g,x,z+4,0x370+d,1)) then return end
        w,n,slats,floor=1,5,true,d==0 and 0x284 or 0x286
    elseif id==0x3c0 and row(g,x,z,0x3c0,2) and row(g,x,z+1,0x3c2,2) and row(g,x,z+2,0x3c4,2) then
        -- The first row is a partition end with a rail across
        -- its face. Keep the end as part of the continuous wall and
        -- restore its clean front when drawing the separate gate.
        g.panel[g.key(x,z)],g.panel[g.key(x+1,z)]=0x347,0x346
        z=z+1
        w,n,slats,floor=2,2,false,0x334
    else return end
    local u,v=g:motif(g.primary,slats and roller or steel)
    if not u then return end
    fill(x,z,w,n,floor)
    local p=P.at(m,g,x,z)
    if slats then sideRoller(p,n,(u-x)*16,(v-z)*16)
    else sideGate(p,(u-x)*16,(v-z)*16) end
    owner.stamp="sideGates"
    return true
end
function G.fit(m,g,x,z,id,fill)
    local office=g.primary=="building__rom_082d4ecc"
    local estate=g.primary=="building__rom_082d4f2c"
    if not (office or estate) then return end
    if office and id==0x3c0 or estate and id==0x350 then return vertical(m,g,x,z,id,fill) end
    local w,mid,floor
    if office and id==0x3b0 then w,mid,floor=2,0x3b8,0x334
    elseif office and (id==0x2ce or id==0x2c6) then w,mid,floor=2,0x2d6,0x281
    elseif estate and id==0x2f8 then
        local cellar=g:mid(x,z+1)==0x354
        w,mid,floor=3,cellar and 0x354 or 0x300,cellar and 0x286 or 0x284
    else return end
    if not (row(g,x,z,id,w) and row(g,x,z+1,mid,w)) then return end
    fill(x,z,w,2,floor)
    local p=P.at(m,g,x,z)
    if id==0x3b0 then cardGate(p) else span(p,w,estate) end
    for i=0,w-1 do g:at(x+i,z).shutter=true end
    g:at(x,z).stamp="shutters"
    return true
end
return G
