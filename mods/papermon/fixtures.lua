-- Reusable forms for painted objects. Wrapping only the actual front, top
-- and trim leaves the neighbouring wall/floor behind when a model moves.
local _,module=...
local Art,Relief=module("art"),module("relief")
local Catalogue,Mesh,P=module("catalogue"),module("mesh"),module("parts")
local F={}
local ink,slate,metal,paper=0x494b63,0x767c91,0xadb7c9,0xf7f5eb
local rail=0x8cb5ad

local G=module("geometry")
local notice=G.panel(16,12,1.3,.7,.18,1)
local drape=G.patch(6,5,function(u,_,i,j)
    local row=({10,12,15,17,19,23})[j+1]
    local width=({6,6,4.6,3.8,4,4.65})[j+1]
    local depth=.8+({0,.5,1,.25,.95,.5,.1})[i+1]*width/5
    return {u*width,32-row,depth}
end)
local cloth={}
for i,color in ipairs({ink,0xe2c662,0xfff8a0,0xe2c662,0xffed87,0xb99c48}) do
    cloth[i]=G.solid(color,1.22,true)
end
for i=1,#drape.groups do drape.groups[i]=math.floor((i-1)/2)%6+1 end

local windowTiles={{0x21,0x22},{0x29,0x2a}}
local function curtainedWindow(p,height)
    local function y(row,d)
        return (32-row)*height/2+d*Mesh.indoorDepth/Mesh.indoorRise
    end
    p:box(9,y(22,0),0,31,y(10,0),.45,ink)
    p:front(11,29,y(22,.5),y(10,.5),.5,14,10,12,12,1.22)
    p:box(19,y(22,.85),.45,20,y(10,.85),.85,0xb4b4a4)
    p:box(8,y(10.7,1),0,32,y(9,0),1,ink)
    p:box(12,y(23,1.5),0,28,y(22,1.5),1.5,metal)
    p:top(12,28,.5,1.5,y(22,1.5)+.03,12,22,16,1,1.07)
    -- Offset each fold along the view ray to keep the hem level.
    local folds=G.subdivide(drape,0,function(x,h,d) return {x,y(32-h,d),d} end)
    for _,side in ipairs({1,-1}) do
        local x=side==1 and 8 or 32
        p:shape(folds,cloth,{x,0,0,scale={side,1,1}})
        local l=side==1 and x or x-4
        p:box(l,y(18,1.8),.6,l+4,y(16,1.8),1.8,ink)
        p:front(l,l+4,y(18,1.84),y(16,1.84),1.84,l,16,4,2,1.13)
    end
end

-- The bright bells point up at the glass. Tilting the optical axes gives
-- the narrow tubes seven visible rows without crossing the walkable tile.
local optics={body=0x52526a,silver=0xb4b4a4,white=0xffffff,trim=0x83838b,lens=0x789499,brass=0xbda452}
local pedestal=G.lathe({
    {0,0},{5,0,"brass"},{5,.8},{4.2,1.05},{3.6,1.05,"white"},
    {3.15,1.7,"white"},{1.4,1.7},{1.08,2.1},{1.08,12.4},{1.8,12.8},{1.8,14},{0,14}
},12)
local barrel=G.lathe({
    {0,.45,"lens"},{2.25,.45},{2.25,0,"trim"},{3,0,"trim"},{3.42,.84,"white"},
    {3.42,4.6,"silver"},{3.42,5.65},{3.25,6.45},{2.26,6.45,"silver"},
    {2.26,11.3,"trim"},{2.26,12.25},{2.58,12.55},{2.58,13.7,"trim"},
    {1.84,13.7},{1.19,13.7},{1.19,13.05,"lens"},{0,13.05}
},12)
local yoke=G.panel(5.2,7.2,4.6,1.8,.4,2)
local pivot=G.lathe({{0,0},{1.9,0},{1.9,1.8,"trim"},{1.65,2.3,"silver"},{0,2.3}},10)
function F.binoculars(p)
    p:shape(pedestal,optics,{8,0,7.6,scale={1,1,.8}})
    p:shape(yoke,{body=optics.body,edge=optics.trim,front=optics.body},{8,13.25,7.6})
    p:shape(pivot,optics,{8,16.75,9.6,pitch=math.pi/2})
    p:case(3.2,19.1,6.4,12.8,21.7,10.25,.75,optics.body,optics.silver)
    for _,x in ipairs({4.5,11.5}) do
        p:shape(barrel,optics,{x,22.85,1.6,pitch=math.pi/2+.28})
    end
    p:foot(8,7.6,10,8,.48)
end

local glazing={{0x2a8,0x2a9},{0x2b0,0x2b1}}
local function lookout(p,h)
    local g,x,z=p.g,p.u,p.v
    local u,v=g:motif(g.primary,glazing)
    if not u then return end
    p=P.at(p.m,g,p.x,p.z,u,v)
    p:box(0,0,0,32,h,.65,0x777878)
    p:front(1,31,3,h-2,.7,1,3,30,25,1.14)
    p:box(0,1,0,32,3,1.6,0xe8e8e0)
    p:box(0,h-2,0,32,h-.8,1,0xd8d8d0)
    for i=x,x+1 do
        g.panel[g.key(i,z)],g.panel[g.key(i,z+1)]=0x287,0x28f
        local a,b=g:sample(0x2b8+i-x)
        if a then g:at(i,z+1).wallFloor={a,b} end
    end
    return true
end

-- One frame around both panes. The sill and shade stand proud of the
-- diagonally striped glass, which keeps the same chart as the frame.
local sash=G.cutBox(32,15/Mesh.indoorRise,1/Mesh.indoorDepth,{
    {1,4/Mesh.indoorRise,14,6/Mesh.indoorRise,.85},{17,4/Mesh.indoorRise,14,6/Mesh.indoorRise,.85}})
local windowArt=G.art(0,9,32,15,21,1.14)
local sashPaint={body=0x52526a,front=windowArt,inset=windowArt,reveal=0x7b7b62}

-- Require intact wall geometry beneath the entire catalogue footprint.
function F.wallMount(p,height)
    local g,x,z=p.g,p.u,p.v
    local mount=Catalogue.anchor(g,x,z)
    if not mount or mount.owner~="fixtures.lua" or mount.pair~=g.primary then return end
    local width=mount.w*16
    for i=x,x+mount.w-1 do
        for j=0,mount.h-1 do
            local c=g:at(i,z+j)
            local e=c and c.extent
            if not e or c.artCrop or g.panel[g.key(i,z+j)] then return end
            -- A rectangular matte above the cutout is outside the frame.
            if e.n~=256 and not (j==0 and Relief.mountMatte(e,mount)) then
                return
            end
        end
    end
    if mount.builder=="bikeparts.lua" then
        local back=mount.wallpaper[2]
        if not g:sample(back) then return end
        module("bikeparts")(p,mount.key)
        mount.drawn=true
        g.panel[g.key(x,z+1)]=back
        return true
    end
    if mount.key=="club_window" then
        local top,bottom=unpack(mount.wallpaper)
        if not g:sample(top) or not g:sample(bottom) then return end
        p:shape(sash,sashPaint,{16,9/Mesh.indoorRise,.5/Mesh.indoorDepth})
        for i=x,x+1 do
            g.panel[g.key(i,z)],g.panel[g.key(i,z+1)]=top,bottom
        end
        return true
    end
    if mount.key=="lookout_window" then
        local face=g:at(x,z).wallHeight or height
        return lookout(p,math.min(face*16,mount.art[4]/Mesh.indoorRise))
    end
    if mount.key=="notice" then
        if not g:sample(0x20) or not g:sample(0x28) then return end
        p:shape(notice,{body=ink,front=G.art(0,12,16,12,21,1.14)},{8,4*height+1.4,.65,scale={1,height/2,1}})
        p:box(5,9*height+1.4,1.3,11,10*height+1.4,1.7,ink)
        p:box(6,9.3*height+1.4,1.7,10,9.85*height+1.4,1.9,0xe6d57b)
        g.panel[g.key(x,z)],g.panel[g.key(x,z+1)]=0x20,0x28
        return true
    end
    if mount.key=="curtained_window" or mount.key=="clinic_poster" then
        local top,bottom=unpack(mount.wallpaper or {0x20,0x28})
        if not g:sample(top) or not g:sample(bottom) then return end
        if mount.underlay then
            local u,v=g:motif(g.primary,windowTiles)
            if not u then return end
            p=P.at(p.m,g,p.x,p.z,u,v,p.height)
        end
        if mount.key=="clinic_poster" then
            F.regionMap(P.at(p.m,g,p.x,p.z-1,p.u,p.v,p.height))
        else curtainedWindow(p,height) end
        for i=x,x+1 do
            g.panel[g.key(i,z)]=top
            g.panel[g.key(i,z+1)]=bottom
        end
        return true
    end
    local wallpaper=mount.wallpaper
    if not wallpaper then return end
    local ts=g.sources[g.primary]
    local left,right,first,last=width,0,32,0
    -- The telephone casts a one-colour shadow along its bottom and
    -- right edges. Let the field's lighting pass cast it instead.
    local function pixel(i,j) return Relief.ink(g,x*16+i,z*16+j) end
    local shade=width==16 and pixel(4,22)
    -- A seat below the phone owns the bottom of the same metatile.
    -- Stop the wallpaper comparison at its first row of upholstery.
    local below=g:at(x,z+1).underlay
    local stop=below and (below.top-z)*16+below.art[2] or 32
    for k,id in ipairs(wallpaper) do
        local tile=Art.tile(ts,id)
        if not tile or not g:sample(id) then return end
        for j=0,15 do
            local row=(k-1)*16+j
            if row>=stop then break end
            for i=0,width-1 do
                local c=pixel(i,row)
                if c~=shade and c~=Art.pixel(ts,tile,i%16,j) then
                    left,right=math.min(left,i),math.max(right,i+1)
                    first,last=math.min(first,row),math.max(last,row+1)
                end
            end
        end
    end
    if right-left<10 or last-first<10 or first<8 or last>23 or left<1 or right>=width then return end
    -- Offset the apparent drop caused by projecting the object toward the camera.
    local handsetDepth=3.75
    local lift=width==16 and 2.4 or 1.3
    if below then
        -- The seat projects one cell from the wall. Recover the rows
        -- lost to foreshortening and the projecting receiver together.
        lift=(16-(16-handsetDepth)*Mesh.indoorDepth)/Mesh.indoorRise
    end
    local function y(row) return height*(32-row)/2+lift end
    local function face(a,b,t,f,depth)
        p:front(a,b,y(f),y(t),depth,a,t,b-a,f-t,1.09)
    end
    local a,b,t,f=left,right,first,last
    if width==32 then
        -- Recess the canvas behind four rails, including the seam
        -- between stamps. Keep the original frame and canvas texels.
        p:box(a,y(f),0,b,y(t),1,ink)
        local function rim(l,r,top,bottom)
            p:box(l,y(bottom),1,r,y(top),1.9,0x993c36)
            face(l,r,top,bottom,1.95)
        end
        rim(a,b,t,t+2)
        rim(a,b,f-2,f)
        rim(a,a+2,t+2,f-2)
        rim(b-2,b,t+2,f-2)
        face(a+2,b-2,t+2,f-2,1.05)
    else
        local split=a+5
        p:case(a+1,y(f),0,b,y(t),2.25,.42,ink,metal)
        face(split,b,t+1,f,2.3)
        -- Handset projects beyond the keypad and attaches at both ends.
        p:case(a,y(f),2.05,split,y(t+1),3.7,.5,slate,paper)
        face(a,split,t+2,f,handsetDepth)
    end
    for i=x,x+mount.w-1 do
        for j=0,mount.h-1 do g.panel[g.key(i,z+j)]=wallpaper[j+1] end
    end
    return true
end

local function planter(p,x,z,s)
    p:foot(x,z,12*s,9*s,.58)
    p:lathe(x,z,4.24*s,4.26*s,0,1.05*s,0x675c6b,0x8e807e)
    p:lathe(x,z,4.14*s,5.55*s,s,5*s,0xd4b990,0x785434)
    p:lathe(x,z,5.32*s,5.4*s,4.25*s,.74*s,0x6a6276,0x6a6276)
    p:lathe(x,z,5.9*s,5.9*s,5.46*s,1.46*s,0xffedcc,0xffedcc)
    p:lathe(x,z,4.53*s,4.53*s,6.9*s,.16*s,0x664238,0x664238)
end

-- Bound the spread, not the height, where a pot has a neighbouring
-- wall, another pot or the edge of a cutaway. Leave the other side
-- free to grow over an open floor.
local function clearance(p,x,z)
    local gx,gz=p.x+x/16,p.z+z/16
    local i,j=math.floor(gx),math.floor(gz)
    local function limit(a,b,span)
        local c=p.g:at(a,b)
        if not c or c.void or c.coll==7 or c.coll==255 or c.extent and c.extent.n==0 then
            return math.max(3,span*16-.8)
        end
        return 16
    end
    local left,right=limit(i-1,j,gx-i),limit(i+1,j,i+1-gx)
    local back,front=limit(i,j-1,gz-j),limit(i,j+1,j+1-gz)
    return function(dx,dz,size)
        local w=dx<0 and left or right
        local d=dz<0 and back or front
        return math.min(size,w/math.max(.01,math.abs(dx)),d/math.max(.01,math.abs(dz)))
    end
end

-- Long upright leaves have a ridged spine. Both faces take their colour
-- from the central blades of this plant, including palette variants.
function F.fern(p)
    local extraDepth=8*(Mesh.viewDepth(p.g)-Mesh.indoorDepth)
    planter(p,8,8,.94)
    local spread=clearance(p,8,8)
    for i=0,13 do
        local a=i*2.39996
        local dx,dz=math.sin(a),math.cos(a)
        local radius=spread(dx,dz,9.6-.42*i)
        local rise=12+i*1.32-extraDepth/Mesh.indoorRise
        local function cross(t,s)
            local d=radius*(t*1.35-.35*t*t)
            local span=2.02*s*(.37+math.sin(t*2.96))*(1-t*t*t)
            local h=6.38+rise*(1.55*t-.55*t*t)+(.48-math.abs(s)*.59)*(1-t)
            return p:pt(8+dx*d-dz*span,h,8+dz*d+dx*span)
        end
        local light=.78+.024*i
        local l,c,r=cross(0,-1),cross(0,0),cross(0,1)
        for _,t in ipairs({.40,.75}) do
            local L,C,R=cross(t,-1),cross(t,0),cross(t,1)
            p:plane(L,C,c,l,8.1,7.44,1.79,4.27,light*1.14)
            p:plane(C,R,r,c,3.11,9.21,1.77,3.58,light)
            l,c,r=L,C,R
        end
        local tip=cross(1,0)
        local u,v=p.u+9/16,p.v
        p.m:tri(tip,c,l,u+.05,v+.391,u+.05,v+.58,u-.05,v+.58,light*1.2)
        p.m:tri(tip,r,c,u+.05,v+.391,u+.098,v+.58,u+.05,v+.58,light)
    end
end

-- Work in the same frame as the catalogue cutout. Each section gives
-- (column, row, depth) at the two margins of one blade. Depth is measured
-- from the stalk, positive towards the front of the pot.
local shoot={
    {8,6.6,0}, {5.4,3.8,-1.7, 10.6,3.8,-1.7}, {6,1.05,-3.15, 10,1.05,-3.15},
    {7,1,-3.45, 9,1,-3.45}, {7.1,.18,-3.9, 8.9,.18,-3.9}, {8,0,-4}
}
local heart={
    {8,4.9,-.15}, {6.1,5,1.3, 9.9,5,1.3}, {6.3,5.3,3.35, 9.7,5.3,3.35},
    {7,6.6,4.05, 9,6.6,4.05}, {8,7.85,4.35}
}
local bud={
    {8,5.4,0}, {5.82,2,-3, 5,5.45,.05}, {3,2,-3.8, 2.15,5,-1.9}, {2,2.1,-3.95}
}
local blade={
    {8,5.15,0}, {5,4.25,-.02, 5,9.85,2.95}, {2.32,5,0, 2.32,10,2.47},
    {2,6,.02, 2,9,1.58}, {1.22,6.1,.01, 1.22,9,1.05},
    {1,7,0, 1,9,.65}, {.12,7.25,0, .12,8.94,.28}, {0,8.88,.14}
}
local fan={
    {8,5.25,0}, {5.4,5.1,1.3, 8.1,6.5,2.3}, {4,6.65,3.35, 8.05,8.2,5.1},
    {3.5,8.2,4.12, 6,9.85,5.22}, {4.1,10,4.78}
}
local outer={
    {8,8.85,0}, {4,8.6,1.3, 4,13.95,4.7}, {2.35,9.65,.06, 2.35,14,2.32},
    {2,11,.04, 2,14,1.45}, {1.15,11.38,0, 1.15,14,.29}, {1,13.8,.14}
}
local flank={
    {8,7.7,0}, {4,6,-1.7, 4,9.5,2.4}, {2.65,6.65,-2.4, 2.65,10.5,2.55},
    {2.55,8.35,-1.95, 2.55,12.2,2.35}, {2.35,10.45,-1.5, 2.35,13.4,1.58}, {2.22,13.5,.4}
}
local inner={
    {8,9.6,0}, {4.4,9.8,3.4, 7.5,10.6,4.8}, {4.1,12,4.75, 7.3,13,5.68},
    {4.15,14.55,4.79, 6.95,14.9,5.65}, {5,15,4.94, 6.8,15.35,5.5}, {5.84,16,5.15}
}
local pendant={
    {8,7.35,0}, {6,9,5.3, 10,9,5.3}, {5.95,10.5,6.45, 10.05,10.5,6.45},
    {6.04,13,6.8, 9.96,13,6.8}, {6.6,14.4,6.6, 9.4,14.4,6.6}, {8,15,6.25}
}

function F.plant(p,x,z,scale)
    local s=scale or 1
    local obj=p.g:at(p.u,p.v).object
    local u,v=obj.left,obj.top+(obj.art and obj.art[2] or 4)/16
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    -- Scale each half of the crown as a unit. Clamping individual
    -- points against a wall flattens the tip and its underside together.
    local spread=clearance(p,x,z)
    local leftScale,rightScale=spread(-8,0,s),spread(8,0,s)
    local backScale,frontScale=spread(0,-6,s),spread(0,7.1,s)
    p:foot(x,z,10*s,8*s,.54)
    -- Turn the foot, flared pot, rolled lip, soil and segmented cane
    -- as one profile. Each step samples the local variant's palette.
    local profile={
        {3.55,0},{3.55,.9,26},{4.25,1.5,25},{4.35,2.9,25},{4.6,3.8,24},
        {4.65,5,23},{5.25,5.4,24},{5.25,6.6,22},{4.8,7.3,20,3},
        {3.65,7.3,18,4},{3.45,6.3,20,5},{1.85,6.3,21}
    }
    for row=20,15,-1 do
        profile[#profile+1]={row%2==0 and 1.65 or 1.93,6.3+(21-row)*1.6,row}
    end
    profile[#profile+1]={1.45,21,14}
    profile[#profile+1]={.45,29,7}
    local previous
    for _,step in ipairs(profile) do
        local radius,height,row,col=unpack(step)
        local ring={}
        for i=1,12 do
            local angle=i*math.pi/6
            ring[i]=p:pt(x+s*radius*math.sin(angle),height*s,z+s*radius*math.cos(angle))
        end
        if previous then
            for i=1,12 do
                local j=i%12+1
                local shade=(i%6==2 or i%6==3) and .74 or 1.08
                p.m:quad(ring[i],ring[j],previous[j],previous[i],u+((col or 7)+.5)/16,v+(row+.5)/16,0,0,
                    shade,nil,Mesh.uprightArt)
            end
        end
        previous=ring
    end
    local apex=p:pt(x,29.4*s,z)
    local capU,capV=u+7.5/16,v+7.5/16
    for i=1,12 do
        p.m:tri(apex,previous[i%12+1],previous[i],capU,capV,capU,capV,capU,capV,1,nil,Mesh.uprightArt)
    end

    -- Loft diamond sections along the original blade margins. The two
    -- ridges move along the viewing ray, keeping the painted fold intact.
    local crop={u,v,u+1,v+1}
    local function bladeMesh(pattern,sign,drop,width)
        local function point(col,row,d,relief)
            local dx=(col-8)*sign
            local h=(23.8-row+d*depth)/rise+relief*depth
            d=d+relief*rise
            if drop then d,h=-d*.84,h-drop end
            return {p:pt(x+dx*width*(dx<0 and leftScale or rightScale),h*s,z+d*(d<0 and backScale or frontScale)),
                u+(8+dx)/16,v+row/16}
        end
        local function face(a,b,c,upper)
            if upper then
                local cross=(b[2]-a[2])*(c[3]-a[3])-(b[3]-a[3])*(c[2]-a[2])
                if (cross<0)~=(drop~=nil) then b,c=c,b end
                p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],drop and .91 or 1.05,nil,Mesh.uprightArt,crop)
            else
                local U,V=u+7.5/16,v+6.5/16
                p.m:tri(a[1],b[1],c[1],U,V,U,V,U,V,.91,nil,Mesh.uprightArt)
            end
        end
        local first,last=pattern[1],pattern[#pattern]
        local root=point(first[1]-.14,first[2],first[3],0)
        local tip=point(last[1],last[2],last[3],0)
        local prev
        for k=2,#pattern-1 do
            local a,b,c,d,e,f=unpack(pattern[k])
            local function spine(offset) return point((a+d)/2,(b+e)/2,(c+f)/2,offset) end
            local rib={point(a,b,c,0),spine(.36),point(d,e,f,0),spine(-.48)}
            for i=1,4 do
                local j=i%4+1
                if prev then
                    face(prev[i],rib[i],rib[j],i<=2)
                    face(prev[i],rib[j],prev[j],i<=2)
                else face(root,rib[i],rib[j],i<=2) end
                if k==#pattern-1 then face(rib[i],tip,rib[j],i<=2) end
            end
            prev=rib
        end
    end
    bladeMesh(shoot,1,nil,1)
    bladeMesh(heart,1,nil,1)
    for sign=-1,1,2 do
        for _,pattern in ipairs({bud,blade,fan,flank,outer,inner}) do bladeMesh(pattern,sign,nil,1) end
        bladeMesh(blade,sign,.45,.95)
        bladeMesh(outer,sign,.6,.96)
        bladeMesh(inner,sign,1,.85)
        bladeMesh(fan,sign,3.4,.88)
    end
    bladeMesh(pendant,1,nil,1)
    bladeMesh(pendant,1,1.8,.9)
end

-- Read the four narrow rows behind the white lid as a taper in plan.
-- Nine rows of lid cover seven rows of depth. A gentle fall towards
-- the glass supplies the remaining two without crossing the back wall.
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
local pitch=7/(9*depth)
local rear=16.2
local screen,toe=rear+9*pitch,rear+9*pitch+6/depth
local deck=6/rise
local function lid(row)
    return (19-2*(row-8)/9)/rise
end
local bezel=G.cutBox(16,11/rise,5*pitch,{{2,1/rise,12,8/rise,.65}})
local monitor=G.subdivide(bezel,0,function(x,y,z)
    local inset=2.5*pitch-z
    if y>10/rise then
        y=y+inset*2/(9*pitch*rise)
    elseif math.abs(x)==6 and y>0 and inset<1 then
        -- Recess the live glass along the field sightline. Each row
        -- still meets the same pixel on the surrounding bezel.
        y=y-inset*depth/rise
    end
    return {x+8,y+deck,screen-inset}
end)
local casework=G.cutBox(16,deck,toe-rear,{
    {0,0,1,2/rise},{1,0,1,1/rise},{14,0,1,1/rise},{15,0,1,2/rise}
})
local display=G.art(0,17,16,11,21,1.14)
local rim,shell=0x52526a,0xb4b4a4
local casing={body=rim,front=display,inset=display,top=G.art(0,12,16,5,21,1.02),back=shell,base=false,left=false,right=false}
local cabinet={body=rim,top=false,front=G.art(0,34,16,6,21,1.14),back=shell,left=false,right=false}

-- The flanks project into the outline near the edge of the screen.
-- Use a second shade of the rim so the inset stays dark at grazing angles.
local sidePanel=G.new()
local paint={body=rim,shell=0x636379}
local function panel(z,Z,y,h,H)
    local edge={{0,y,z},{0,y,Z},{0,H,Z},{0,h,z}}
    local inset={{0,y+1,z+1},{0,y+1,Z-1},{0,H-1,Z-1},{0,h-1,z+1}}
    for i=1,4 do
        local j=i%4+1
        sidePanel:face(edge[i],edge[j],inset[j],inset[i])
    end
    sidePanel:face(inset[1],inset[2],inset[3],inset[4],"shell")
end
panel(rear,toe,2/rise,deck,deck)
panel(rear+4*pitch,screen,deck,lid(12),lid(17))

function F.terminal(p)
    p:light(8,26,21,26,.028,.074,.09)
    p:foot(8,(rear+toe)/2,12,12,.6)
    p:shape(casework,cabinet,{8,0,(rear+toe)/2})
    p:top(0,16,screen,toe,deck,0,28,16,6,1.02,21)
    p:shape(monitor,casing)
    p:shape(sidePanel,paint)
    p:shape(sidePanel,paint,{16,0,0,scale={-1,1,1}})

    -- Carry the narrowed tube all the way down to the keyboard deck.
    -- Each return shares the edge of the next wider section.
    for i=0,3 do
        local x,X=4-i,12+i
        local y,Y=lid(8+i),lid(9+i)
        local z,Z=rear+i*pitch,rear+(i+1)*pitch
        local a,b,c,d=p:pt(x,y,z),p:pt(X,y,z),p:pt(X,Y,Z),p:pt(x,Y,Z)
        p:plane(a,b,c,d,x,8+i,X-x,1,1.02,21)
        local function back(l,r)
            p.m:solid(p:pt(r,y,z),p:pt(l,y,z),p:pt(l,deck,z),p:pt(r,deck,z),shell,nil,true)
        end
        if i==0 then back(x,X) else back(x,x+1) back(X-1,X) end
        p.m:solid(a,d,p:pt(x,deck,Z),p:pt(x,deck,z),rim,nil,true)
        p.m:solid(c,b,p:pt(X,deck,z),p:pt(X,deck,Z),rim,nil,true)
        for _,l in ipairs({0,X}) do
            local r=l+x
            p.m:solid(p:pt(l,deck,z),p:pt(r,deck,z),p:pt(r,deck,Z),p:pt(l,deck,Z),shell,nil,true)
        end
    end
    for i=1,3 do p:box(5,deck+3*i,rear-.16,11,deck+3*i+1,rear,rim) end
end

function F.poster(p,x0,x1,y0,y1,u,v,w,h,frame)
    local z=16.48
    p:box(x0-.52,y0-.53,15.8,x1+.52,y1+.52,z,frame or slate)
    p:front(x0,x1,y0,y1,z+.07,u,v,w,h,1.14)
end

function F.regionMap(p)
    F.poster(p,4,27.7,12,27.6,4.4,12,23.1,11.8)
end

-- Roll the piping under the cushion and draw the centre down into
-- a shallow tuft. The two clinic colours share the same top chart.
local cushion=G.cached(function()
    local s=G.new()
    local function ring(w,d,c,h)
        local ids={}
        for i,q in ipairs({{-w+c,-d},{w-c,-d},{w,-d+c},{w,d-c},{w-c,d},{-w+c,d},{-w,d-c},{-w,-d+c}}) do
            ids[i]=s:vertex({q[1],h,q[2]},.5+q[1]/14,.5+q[2]/13.6)
        end
        return ids
    end
    local function band(a,b,group)
        for i=1,8 do
            local j=i%8+1
            s:quad(a[i],b[i],b[j],a[j],group)
        end
    end
    local base=ring(6.6,6.4,1,4.15)
    local edge=ring(7,6.8,1.18,4.9)
    local side=ring(7,6.8,1.18,6.05)
    local crown=ring(6.1,5.9,.85,7.02)
    local seam=ring(2,1.55,.65,7.02)
    band(base,edge,"pipe")
    band(edge,side,"body")
    band(side,crown,"seat")
    band(crown,seam,"seat")
    local button=s:vertex({0,6.38,0},.5,.5)
    local centre=s:vertex({0,4.15,0})
    for i=1,8 do
        local j=i%8+1
        s:tri(button,seam[j],seam[i],"seat")
        s:tri(centre,base[i],base[j],"pipe")
    end
    return s
end)

function F.stool(p,blue)
    p:foot(8,8,12,11,.58)
    -- The grey stripe is a continuous plinth, not four exposed legs.
    p:case(1.5,0,1.5,14.5,1.4,14.5,.9,ink)
    p:case(1.6,1.4,1.6,14.4,4.15,14.4,.85,0xacaca4,slate)
    p:front(2,14,1.4,4.15,14.46,2,12,12,2,1.14,21)
    p:shape(cushion(),{seat=G.art(1,.85,14,9.5),pipe=ink,body=blue and 0x5294c5 or 0xe6b44a},{8,0,8})
    p:cushion(7.02)
end

-- Trace the frame in section. Only the lip surrounds the aperture;
-- a solid cap below the pane would hide the floor and the sleds.
local function tableTop(p,height)
    local white,porcelain,glass=0xffffff,0xe5e8e8,0xd8e3e5
    local function ring(inset,y,corner)
        local a,b=inset,32-inset
        local l,r=a+corner,b-corner
        return {p:pt(l,y,a),p:pt(r,y,a),p:pt(b,y,l),p:pt(b,y,r),
            p:pt(r,y,b),p:pt(l,y,b),p:pt(a,y,r),p:pt(a,y,l)}
    end
    local function band(a,b,colour)
        for i=1,8 do
            local j=i%8+1
            p.m:solid(a[i],a[j],b[j],b[i],colour,nil,true)
        end
    end
    local base=ring(1,9.3,3.5)
    local edge=ring(1,10.3,3.5)
    local top=ring(1,height,3.5)
    local outline=ring(1.7,height,3.1)
    local pane=ring(3.2,height,2.3)
    local underside=ring(3.2,9.3,2.3)
    band(base,edge,ink)
    band(edge,top,white)
    band(top,outline,slate)
    band(outline,pane,white)
    band(pane,underside,porcelain)
    band(underside,base,slate)
    local centre=p:pt(16,height,16)
    for i=1,8 do p.m:pane(centre,pane[i],pane[i%8+1],glass) end
end

function F.table(p)
    local height=12.07
    p:foot(16,16,24,21,.34)
    -- Two sled frames with recessed uprights and rubber end pads.
    for _,x in ipairs({5,27}) do
        for _,z in ipairs({5,27}) do
            p:box(x-1.6,0,z-1.6,x+1.6,1.3,z+1.6,ink)
            p:box(x-1.35,2.4,z-1.35,x+1.35,8.5,z+1.35,slate)
            p:box(x-.8,2.4,z+1.35,x+.8,8.5,z+1.55,metal)
        end
        p:case(x-1.6,1.3,3.4,x+1.6,2.4,28.6,.8,slate,metal)
        p:case(x-1.8,8.5,3,x+1.8,9.3,29,1,0x495457,0x758588)
    end
    tableTop(p,height)

    -- Parallel glints clipped inside the inset pane.
    local function glint(x,z,length,width,colour)
        local y=height+.045
        p.m:solid(p:pt(x,y,z),p:pt(x+width,y,z),
            p:pt(x+width-length,y,z+length),p:pt(x-length,y,z+length),colour,nil,true)
    end
    glint(11,5,6,2,0xffffff)
    glint(16,5,11,1,0xe8fcff)
    glint(23,5,18,3,0xe8fcff)
    glint(27,10,16,1.5,0xffffff)
    glint(26,21,6,2,0xe8fcff)
    p:support(2,2,height)
end

-- Both runs meet the landing at the right. Trace a closed rail section
-- from the kick strip up the mint panel and across the inset red belt.
local treadDrop=3/Mesh.indoorRise
local function handrail(down)
    local s=G.new()
    local left=(40-36*Mesh.indoorDepth)/Mesh.indoorRise
    local high=left-8/Mesh.indoorRise
    if down then
        -- The lowest tread reaches the inside edge of the near rail.
        -- Subtract both drops when fitting the 32-row silhouette.
        left=2.1
        high=(32-28*Mesh.indoorDepth)/Mesh.indoorRise-2*treadDrop
    end
    local stations={{0,left},{16,high},{26,high},{28,high},{30.4,high-1.6},{32,high-3.4}}
    local prev
    for n,station in ipairs(stations) do
        local x,y=unpack(station)
        local pale=math.max(1.05,y-5.7)
        local ring={}
        local belt=n==4 and "glint" or (n>5 or down and n==2) and "turn" or "belt"
        local profile={{0,0,"ink"},{0,4,"shoe"},{.64,4,"body"},{pale,4,"pale"},{y-.86,4,"ink"},
            {y,3.54,"ink"},{y,2.77,belt},{y,1.23,"ink"},{y,.46,"ink"},{y-.86,0,"pale"},
            {pale,0,"body"},{.64,0,"shoe"}}
        for i,q in ipairs(profile) do ring[i]=s:vertex({x,q[1],q[2]}) end
        local cap=(n==1 or n==#stations) and s:vertex({x,y/2,2})
        for i,q in ipairs(profile) do
            local j=i%#profile+1
            if prev then s:quad(prev[i],ring[i],ring[j],prev[j],q[3]) end
            if n==1 then s:tri(cap,ring[i],ring[j],"ink")
            elseif cap then s:tri(cap,ring[j],ring[i],"ink") end
        end
        prev=ring
    end
    return s
end
local upward,downward=handrail(false),handrail(true)
local railPaint={body=rail,pale=0xc5decd,ink=0x52526a,shoe=0x7b7b8b,belt=0xff6231,turn=0x9c735a,glint=0xffffff}

function F.escalator(p,down)
    local back,front=down and 8 or 5,down and 36 or 37
    for _,z in ipairs({back,front}) do p:shape(down and downward or upward,railPaint,{0,0,z}) end

    if down then
        -- The host moves the sprite from the right-hand floor cell.
        -- Its plate and threshold share Y=0, with no lip or riser.
        local a,b=back+4,front
        for _,z in ipairs({back+2,front+2}) do p:foot(16,z,29,5,.36) end
        local function plate(x,X,y,first,last,repeatRow,light)
            -- The near rail hides more rows with each drop. Keep one
            -- texel per projected row, repeating the stripes under it.
            local seam=a+(last-first)/Mesh.indoorDepth
            local rows=math.floor((b-seam)*Mesh.indoorDepth+.5)
            p:top(x,X,a,seam,y,x,first,X-x,last-first,light,21)
            p:top(x,X,seam,b,y,x,repeatRow,X-x,rows,light,21)
            if y>=0 then return end
            -- Line the open well on both sides and close the riser
            -- against the next higher plate. Keep the tread art level.
            p.m:solid(p:pt(x,0,a),p:pt(X,0,a),p:pt(X,y,a),p:pt(x,y,a),rail)
            p.m:solid(p:pt(X,0,b),p:pt(x,0,b),p:pt(x,y,b),p:pt(X,y,b),rail)
            p.m:solid(p:pt(X,y,b),p:pt(X,y,a),p:pt(X,y+treadDrop,a),p:pt(X,y+treadDrop,b),ink)
        end
        -- Compensate for the field shader's extra falloff below the floor.
        plate(0,8,-2*treadDrop,24,35,27,1.56)
        plate(8,16,-treadDrop,20,32,26,1.42)
        plate(16,31,0,16,32,30,1.08)
        p.m:solid(p:pt(31,0,a),p:pt(32,0,a),p:pt(32,0,b),p:pt(31,0,b),0xe6de9c)
        p.m:solid(p:pt(0,0,b),p:pt(0,0,a),p:pt(0,-2*treadDrop,a),p:pt(0,-2*treadDrop,b),ink)
        return
    end

    -- Three stepped plates carry the host's moving tread patterns.
    -- Each chart ends before the painted rail on the neighbouring row.
    p:foot(16,(back+front)/2+2,29,front-back,.58)
    local function step(x,X,h,first,last)
        p:box(x,0,back+4,X,h,front,ink)
        p:top(x,X,back+4,front,h+.04,x,first,X-x,last-first,1.02,21)
        p:box(X-.72,h-.64,back+4,X,h+.12,front,0xcdbdc5)
    end
    step(0,8,13.1,9,24)
    step(8,16,7.05,13,28)
    step(16,31,1,16,32)
    p:box(31,0,back+4,32,1,front,ink)
    p:box(31,1,back+4,32,1.18,front,0xe6de9c)
end
return F
