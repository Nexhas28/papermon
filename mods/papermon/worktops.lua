-- Furniture footprints are read from the ends, rails and shadow row.
-- Geometry is fitted to the blocked cells. The source rectangle can be
-- larger than that footprint, and the extra ink must leave the floor too.
local _,module=...
local P,R=module("parts"),module("relief")
local Mesh=module("mesh")
local Models=module("models")
local Computers=module("deskcomputers")
local W={}
local up=1/Mesh.indoorRise
local ink,slate,light=0x49475e,0x818497,0xe2e1ed
local wood=0x956937

-- Keep the apron, top and equipment together. Only the posts span
-- the distance down to the floor. All local measurements are pixels.
function W.raised(p,pixels)
    local q=P.at(p.m,p.g,p.x,p.z,p.u,p.v,p.height+pixels/16)
    q.depthOffset,q.depthUnit=p.depthOffset,p.depthUnit
    return q
end

local function tableLegs(p,w,d,leg,lift)
    lift=lift or 0
    local floor=W.raised(p,-lift)
    for _,x in ipairs({1.21,w-3.42}) do
        for _,z in ipairs({1.31,d-3.53}) do
            floor:box(x,.02,z,x+2.21,lift+10.43,z+2.22,ink)
            floor:box(x+.28,.62,z+.18,x+1.92,lift+10.2,z+2.28,leg)
        end
    end
    floor:foot(w*.5,d*.5,w*.81,d*.82,.51)
end
local function tableFrame(p,w,d,top,leg,lift)
    local x0,x1=.69,w-.69
    local z0,z1=.85,d-.85
    tableLegs(p,w,d,leg,lift)
    -- Keep the five exposed pixels of leg below a continuous apron.
    local bottom=math.min(8.07,5/Mesh.indoorRise-(lift or 0))
    p:case(x0,bottom,z0,x1,10.81,z1,.87,ink)
    p:case(x0,bottom+.58,z0-.14,x1,10.15,z1+.18,.79,leg)
    p:case(.21,10.35,.17,w-.21,11.86,d-.17,.93,slate,top)
end

function W.frame(p,w,d,top,leg,lift)
    tableFrame(p,w,d,top,leg,lift)
    p:support(w/16,d/16,12.016)
end

-- Read a two-colour repeat only inside an exposed region. Reject any
-- continuation containing an outline, a prop, a glint or its shadow.
-- A stripe is constant across the grain. The check is two texels wide.
local function repeatPatch(p,u,v,w,h,striped)
    local ax,az=p.u*16,p.v*16
    local period=striped and 1 or 4
    local function pixel(i,j) return R.ink(p.g,ax+i,az+j) end
    for j=v,v+h-4 do
        for i=u,u+w-4 do
            local a,b=pixel(i,j),pixel(i,j+1)
            if a>=0 and b>=0 and a~=b then
                local width=w-(i-u)
                local span,rows
                for y=0,math.min(8,v+h-j)-1 do
                    for x=0,width-1 do
                        local phase=striped and y or math.floor(x/2)+y
                        if pixel(i+x,j+y)~=(phase%2==0 and a or b) then width=x; break end
                    end
                    if width<4 then break end
                    if y>=3 and y%2==1 then
                        span,rows=width-width%period,y+1
                    end
                end
                if span then return i,j,span,rows end
            end
        end
    end
end

-- Repeat the clean swatch at native pitch. Clip the source together
-- with the last strip so a partial repeat never changes texel width.
function W.pattern(p,x,X,z,Z,y,u,v,w,h,striped,pitch)
    pitch=pitch or 1
    local i,j,span,rows=repeatPatch(p,u,v,w,h,striped)
    if not i then return end
    for a=x,X-.001,span do
        for b=z,Z-.001,rows/pitch do
            local r,f=math.min(a+span,X),math.min(b+rows/pitch,Z)
            p:top(a,r,b,f,y,i,j,r-a,(f-b)*pitch,1.04)
        end
    end
end

-- Fitted desks and adjoining consoles share a front edge. The lab
-- desktop has eleven visible rows between the wall and the apron.
W.wallDeskDepth=11/Mesh.indoorDepth
function W.desk(p,spec)
    local w,edge=spec.width,spec.edge
    local d=spec.wall and W.wallDeskDepth or math.min((edge-spec.back)/Mesh.indoorDepth,15.75)
    local rise=Mesh.indoorRise
    -- Only the apron and legs set the height, even when the top is cropped to one tile.
    local h=(spec.floor-edge)/rise
    local line=spec.line
    local function sample(i,j,fallback)
        local c=R.ink(p.g,p.u*16+i,p.v*16+j)
        if c<0 then return fallback end
        return c
    end
    local border=sample(1,line,slate)
    local frame=sample(math.floor(w/2),line-1,wood)
    local under=h-(line-edge+1)/rise
    local front=d-.7
    -- Follow upright outlines down from the lip. A shadow crossing the
    -- knee opening does not have two continuous upright boundaries.
    local function post(i)
        for j=line+1,line+4 do
            if sample(i,j,-1)~=border then return false end
        end
        return true
    end
    local function side(start,step)
        local span=4
        if post(start) then
            for n=3,math.floor(w*.4) do
                if post(start+step*n) then span=n+1; break end
            end
        end
        local x=step>0 and start or start-span+1
        local X=x+span
        if span>=8 then
            -- The pedestal art includes the narrow rim around the
            -- handle. Use it once, flush with the apron above.
            p.m:box(p:pt(x,0,.76),p:pt(X,under,d),frame,nil,{[6]=true})
            p:front(x,X,0,under,d+.04,x,line+1,span,spec.floor-line-1,1.13,21)
            p:foot((x+X)/2,d/2,span,d-.6,.52)
        else
            for _,z in ipairs({.78,front-2.48}) do
                if spec.striped then
                    -- Only the inked centre reaches the floor. The two
                    -- grey corners beside it belong to the cast shadow.
                    p:box(x+1,0,z,X-1,up,z+2.48,border)
                    p.m:box(p:pt(x,up,z),p:pt(X,under,z+2.48),border,nil,{[6]=true})
                    p:front(x,X,up,under,z+2.48,x,line+1,span,spec.floor-line-2,1.13,21)
                else
                    p:box(x,0,z,X,under,z+2.48,border)
                    p:box(x+.54,.38,z+2.48,X-.54,under,z+2.56,frame)
                end
                p:foot((x+X)/2,z+1.24,span+1,4,.5)
            end
        end
    end
    side(1,1)
    side(w-2,-1)
    p:case(.14,under,.12,w-.14,h,d,.52,border,frame)
    p:front(1,w-1,under,h,d+.04,1,edge,w-2,line-edge+1,1.09)
    local patch=spec.patch
    W.pattern(p,1,w-1,.85,d-.65,h+.04,patch[1],patch[2],patch[3],patch[4],spec.striped,Mesh.indoorDepth)
    if not spec.wall then p:support(w/16,1,h+.04) end
    return P.at(p.m,p.g,p.x,p.z,p.u,p.v,p.height+h/16),d
end

-- A raised rear edge projects over the floor behind it. Preserve the
-- visible gap in the stamp when the next surface back is a wall.
local function clearance(p,gap,back,height)
    p.g:at(p.x,p.z).wallClearance=((gap+Mesh.indoorRise*height)/Mesh.indoorDepth-back)/16
end

local G=module("geometry")
local cup=G.lathe({{0,0},{2.5,0},{3.1,4.7,"lip"},{2.3,4.7,"well"},{2,2.4,"well"},{0,2.4}},10)
local handle=G.sweep({{2.6,3.8,0,.55},{4.1,3.8,0,.55},{4.5,2.5,0,.55},{4,1.3,0,.55},{2.4,1.3,0,.55}},5)
function W.mug(p,x,z,paint)
    p:shape(cup,paint,{x,0,z})
    p:shape(handle,paint.handle,{x,0,z})
end

function W.woven(p,w,h)
    local inset=w<h and 8 or 0
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local fold=h-8
    local height=8/rise
    local function row(v) return h-(fold-v)/depth end
    local back=row(5)
    clearance(p,5,back,height)
    p:support(w/16,h/16,height)
    p:foot((inset+w)/2,(back+h)/2,(w-inset)*.84,(h-back)*.82,.51)

    -- The outer lip, the inset frame and the feet each have distinct
    -- grey borders. Keep their painted fronts on consecutive rows.
    local trim=0x414a6a
    local function frame(x,X,z,Z,first,last)
        local y,Y=(h-last)/rise,(h-first)/rise
        p.m:box(p:pt(x,y,z),p:pt(X,Y,Z),trim,nil,{[5]=true,[6]=true})
        p:front(x,X,y,Y,Z,x,first,X-x,last-first,1.13,21)
    end
    frame(inset,w,back,h,fold,fold+2)
    frame(inset+1,w-1,back+1,h,fold+2,fold+4)
    for _,x in ipairs({inset+1,w-5}) do
        frame(x,x+4,back+1,back+5,fold+4,h)
        frame(x,x+4,h-4,h,fold+4,h)
    end
    -- A complete checker at native pitch. Restore the nine rows under
    -- the mug from a clean repeat in the same phase on each tabletop.
    local mug=w<h and 20 or 12
    local function cloth(x,X,a,b,u,v)
        p:top(x,X,row(a),row(b),height,u or x,v or a,X-x,b-a,1.04,21)
    end
    cloth(inset+1,w-1,5,6)
    for _,x in ipairs({inset,w-1}) do
        p.m:solid(p:pt(x,height,back),p:pt(x+1,height,back),
            p:pt(x+1,height,row(6)),p:pt(x,height,row(6)),trim)
    end
    cloth(inset,w,6,mug)
    cloth(inset,24,mug,mug+9)
    if w<h then
        cloth(24,32,mug,mug+9,24,mug-10)
    else
        cloth(24,32,mug,mug+9,16,mug)
        cloth(32,w,mug,mug+9)
    end
    cloth(inset,w,mug+9,fold)
    W.mug(W.raised(p,height),26.95,row(mug+5.6),
        {body=0x6262ac,lip=0xa4a4ff,well=0x52526a,handle=0xa4a4ff})
end

-- A bed has a one-cell centre but the drawn mattress projects either
-- side. Neighbouring beds can share the same margin tile.
local function blanket(p,profile,rows,fold,inset)
    local x,X=profile[1][1],profile[#profile][1]
    local bottom=rows[#rows][4] and 5 or 4
    for i=2,#profile do
        local l,y=unpack(profile[i-1])
        local r,Y=unpack(profile[i])
        local a,b=p:pt(l,y,9),p:pt(r,Y,9)
        p.m:solid(b,a,p:pt(l,5,9),p:pt(r,5,9),light)
        local v,back=fold,9
        for _,row in ipairs(rows) do
            local z,rise,nextV,turn=unpack(row)
            local scale=1-(turn or 0)
            local c,d=p:pt(r,5+rise+(Y-5)*scale,z),p:pt(l,5+rise+(y-5)*scale,z)
            local u=v==fold and math.max(x+inset,math.min(X-inset-(r-l),l)) or l
            p:plane(a,b,c,d,u,v,r-l,nextV-v)
            if l==x then p.m:solid(a,d,p:pt(x,bottom,z),p:pt(x,bottom,back),slate) end
            if r==X then p.m:solid(c,b,p:pt(X,bottom,back),p:pt(X,bottom,z),slate) end
            a,b,v,back=d,c,nextV,z
        end
        if not rows[#rows][4] then p.m:solid(a,b,p:pt(r,4,31),p:pt(l,4,31),light) end
    end
end

-- The top two source rows each inset one pixel at either end.
local headRail={}
for i=0,2 do
    local l,r,y=-3+i,19-i,13+i
    local base=i==0 and 11 or y-1
    headRail[i+1]=G.extrude({{l,base},{r,base},{r,y},{l,y}},2)
end
local mattress=G.panel(22,29,3,2,.8,2)
local pillow=G.panel(12,6,2,1.6,.85,2)
-- Roll the duvet down both sides, with an extra ridge at the folded edge.
-- Run V northwards for outward winding, then reverse the source rows.
local duvet=G.patch(10,6,function(_,_,i,j)
    local x=({-4,-3.6,-2.5,-1,2,8,14,17,18.5,19.6,20})[i+1]
    local h=({4.8,7.2,8.5,9.2,9.6,9.7})[math.min(i,10-i)+1]
    local z=({31,30,27,15,12,10,9})[j+1]
    local lift=({-1,-.35,0,0,.15,.65,.25})[j+1]
    return {x,h+lift*(h-4.8)/5,z}
end)
for _,v in ipairs(duvet.vertices) do v[4],v[5]=(v[1]+4)/24,(31-v[3])/22 end

function W.bed(p,key)
    local home=key=="bed"
    p:localDepth(16,Mesh.indoorDepth/Mesh.viewDepth(p.g))
    local head=p.g:at(p.x,p.z)
    if head and head.coll==0 then p.g:stand(p.x,p.z,p.height+10.05/16) end
    p:foot(8,16,16,24,.56)
    for _,x in ipairs({-2,15}) do
        for _,z in ipairs({2,27}) do p:box(x,0,z,x+3,3,z+3,ink) end
    end
    p:box(-3,2,1,19,5,31,ink)
    for _,x in ipairs({-3,16}) do
        p:box(x,4,1,x+3,12,3,ink)
        p:front(x,x+3,6,11,3.04,x,home and 1 or 3,3,4)
    end
    for i,strip in ipairs(headRail) do
        local face=G.art(i-4,(home and 1 or 3)-i,24-2*i,1)
        p:shape(strip,{body=ink,front=face},{0,0,2})
    end
    p:shape(mattress,{body=slate,edge=slate,front=light},{8,6.5,31,pitch=-math.pi/2})
    local sheet=home and 6 or 8
    -- The open rails of the white bed show carpet beside the pillow.
    -- Take the sheet from the first uninterrupted row of the blanket.
    for _,x in ipairs({-2,14}) do p:top(x,x+4,3,9,8.05,x,key=="guest_bed" and 12 or sheet,4,1) end
    p:shape(pillow,{body=slate,edge=0xd7d5e0,front=G.art(3,sheet-3,10,3)},{8,9,9,pitch=-math.pi/2})
    p:shape(duvet,G.art(-4,27,24,key=="guest_bed" and -15 or sheet-25))
    p:box(-3,3,30,19,6,31,slate)
    p:front(-3,19,3,8.6,31.05,-3,27,22,3)
end

-- Ship bunks have a narrow metal frame and a recessed striped pillow.
function W.bunk(p)
    clearance(p,3,.5,10)
    p:foot(8,16,16,24,.56)
    for _,x in ipairs({-1,14}) do
        for _,z in ipairs({2,27}) do
            p:box(x,0,z,x+3,4,z+3,ink)
        end
    end
    p:case(-2,2,1,18,5,31,1,ink)
    p:case(0,5,.5,16,8,28,1,slate,light)
    p:case(2,8,.5,14,10,8,1,slate)
    p:top(3,13,.5,8,10.05,3,3,10,6)
    -- Keep the mattress inside the curved sheet. Turn the hem down
    -- onto the rail so no white vertical panel shows at the foot.
    local profile={{-2,5.1},{-1,7.3},{0,8.5},{2,9},{14,9},{16,8.5},{17,7.3},{18,5.1}}
    blanket(p,profile,{{12,.45,12},{15,0,14},{28,0,24},{29.5,0,25,.1},{30.5,0,26,.4},{31,0,27,1}},10,1)
    p:front(-2,18,2,5,31.05,-2,27,20,3)
end

-- One turned profile keeps the polished foot, neck, seat welt and
-- piping concentric. The ring in the source is the piping itself.
local crown=13.12
local pedestal=G.lathe({
    {0,0},{3.5,0},{4,.85,"silver"},{3.54,1.52,"glint"},
    {3.27,1.68,"silver"},{2.04,1.73},{1.6,2.52,"steel"},
    {1.38,8.52},{2.15,9.12},{4.84,9.12,"welt"},
    {5.83,10.36},{6,11.23,"orange"},{5.69,12.42,"cream"},
    {4.36,12.86,"orange"},{0,crown}
},12)
local upholstery={body=0x52526a,steel=0x7b7b7b,silver=0xc5bdd5,glint=0xe6eef6,
    welt=0xbd624a,orange=0xe68b62,cream=0xf6eea4}
function W.stool(p,wide)
    p:foot(8,8,10.45,9.86,.52)
    if not wide then
        p:shape(pedestal,upholstery,{8,0,8})
        p:cushion(crown)
        return
    end
    -- The wider museum chair has its own printed cushion.
    p:lathe(8,8,4.13,4.45,0,1.33,ink,light)
    p:lathe(8,8,1.92,1.73,1.31,4.63,slate,ink)
    local r=6.46
    p:lathe(8,8,r-1,r,5.91,2.21,0x984f40,0xffd69a,12)
    p:lathe(8,8,r-.78,r-.99,8.09,.73,0xde7e59,0xee9060,12)
    local center,radius=7.47,5.35
    for i=0,11 do
        local function point(j)
            local a=j*math.pi/6
            local dx,dz=math.cos(a),math.sin(a)
            return p:pt(8+dx*(r-.99),8.83,8+dz*(r-.99)),8+dx*radius,center+dz*radius
        end
        local A,u,v=point(i)
        local B,a,b=point(i+1)
        p.m:tri(p:pt(8,9.18,8),A,B,p.u+.5,p.v+center/16,p.u+u/16,p.v+v/16,p.u+a/16,p.v+b/16,1.11)
    end
    p:cushion(9.18)
end
-- The ruled desks and the woven workstations use the same equipment.
-- Local Z is measured in projected rows. The base, two upper covers and
-- narrow side return each own their section of the original stamp.
local pearl,shadow=0xb4b4a4,0x52526a
function W.equipment(p,f,u,v,mirror)
    p:case(2,0,f-10,14,4*up,f,.4,shadow,pearl)
    p:front(2,14,0,4*up,f+.03,u+2,v+15,12,4,1.15,21)
    for i=0,1 do
        local x=2+i*6
        local step=(i==1)~=mirror and 1 or 0
        local back=f-9+step
        p:box(x,4*up,back,x+6,10*up,f-1,shadow)
        p:box(x+.5,4*up,back-.08,x+5.5,9*up,back,pearl)
        p:top(x,x+6,back,f-1,10*up+.03,u+x,v+step,6,8-step,1,21)
        p:front(x,x+6,4*up,10*up,f-.97,u+x,v+8,6,6,1.15,21)
    end
    local side=mirror and 0 or 14
    p:box(side,4*up,f-7,side+2,9*up,f-2,pearl)
    p:top(side,side+2,f-7,f-2,9*up+.03,u+side,v+4,2,5,1,21)
    p:front(side,side+2,4*up,9*up,f-1.97,u+side,v+9,2,5,1.15,21)
end

-- A single inclined lid with an exposed hinge. The six-pixel diagonal
-- in the stamp is the slope of the screen, independent of the keyboard.
local screen=G.extrude({{0,5.8},{5.2,.6},{5.8,1.2},{.6,6.4}},9.6)
local function laptop(p,mirror)
    local x,z=mirror and 16 or 0,mirror and 16 or 20
    local left=mirror and 3 or 5
    local sign=mirror and -1 or 1
    p:case(left,0,z-10,left+8,up,z,.28,shadow)
    p:top(left,left+8,z-10,z,up+.02,left,5,8,10,1,21)
    p:front(left,left+8,0,up,z+.02,left,15,8,1,1.12,21)
    p:shape(screen,shadow,{x,0,z-4.8,scale={sign,up,1}})
    local function strip(a,b,back,front,color,h)
        if mirror then a,b=b,a end
        local function point(t,d) return p:pt(x+sign*t,(h-t)*up,z-d) end
        p.m:solid(point(a,back),point(b,back),point(b,front),point(a,front),color,1,true)
    end
    strip(.9,5.5,9,.6,pearl,7.04)
    strip(2,4,8.4,1.4,0x9cd5ff,7.09)
    strip(4,4.9,8.4,1.4,0x5294c5,7.09)
    p:light(mirror and 9 or 7,z-5,11,10,.048,.102,.127)
end

local function notes(p,right)
    local a=right and 4 or 3
    p:box(a,0,1,a+24,.47,16,slate)
    p:top(a,a+24,1,16,.53,4,0,24,15,1.04)
end

-- Use a single rail and top across the whole run, from a small desk
-- to an eight-cell conference table. Props keep their individual poses.
function W.office(m,g,x,z,obj,fill)
    local w,h=obj.w,obj.h-2
    local u,v=g:sample(0x2b9)
    if not u then return false end
    -- Only the repeating top loses rows to foreshortening.
    -- Cap the apron so long desks don't hide people standing behind
    -- them. The support grid stays on the blocked rows.
    local rise,pitch=Mesh.indoorRise,Mesh.viewDepth(g)
    local apron=math.min(4,h*16*(1-pitch))
    -- Limit the lip to five world pixels so it clears the next cell.
    local lip=math.min(4,5*pitch)
    local width,depth=w*16,h*16*pitch+lip
    local top=(8+apron+4-lip)/rise
    local base=P.at(m,g,x,z+1)
    fill(x,z,w,h+2,obj.mid==0x2b0 and 0x281 or 0x334)
    base:foot(width/2,h*8,width*.81,h*13,.51)
    base:support(w,h,top)
    local floor=base:localDepth(0,1/pitch)
    local rail=top-3/rise
    floor:box(0,rail,0,width,top,depth,shadow)
    floor:front(0,width,top-3/rise,top,depth+.02,0,h*16,width,3)
    if apron>0 then
        for _,b in ipairs({1.5,depth-3.5}) do
            floor:box(5,5/rise,b,width-5,rail,b+2,shadow)
            floor:box(5,6/rise,b-.1,width-5,rail,b+2.1,0x7b7b7b)
        end
    end
    for _,a in ipairs({1,width-5}) do
        floor:box(a+.8,5/rise,5,a+3.2,rail,depth-4,shadow)
        for _,b in ipairs({1,depth-4}) do
            floor:box(a+1,0,b,a+3,up,b+4,shadow)
            floor:box(a,up,b,a+4,rail,b+4,shadow)
            floor:box(a-.04,up+.04,b+1,a+4.04,rail-.04,b+3,0x7b7b7b)
        end
        -- Posts sit one pixel in from the rim in 3D. In the sprite
        -- their dark outlines run right up to the edge of the stamp.
        local column=a==1 and 0 or width-4
        floor:front(a,a+4,up,5/rise,depth+.02,column,h*16+3,4,4)
    end
    local plate=P.at(m,g,x,z+1,u,v,top/16):localDepth(0,1/pitch)
    for start=0,depth,16 do
        local rows=math.min(16,depth-start)
        if rows<=0 then break end
        for i=0,w-1 do
            plate:top(i*16,i*16+16,start,start+rows,.02,0,0,16,rows)
        end
    end
    floor:top(0,width,0,1,top+.04,0,-4,width,1)
    for _,a in ipairs({0,width-3}) do
        floor:top(a,a+3,1,depth,top+.04,a,-3,3,depth-1)
    end
    for j=z+1,z+h do for i=x,x+w-1 do
        local k=g:mid(i,j)
        local remaining=(z+h+1-j)*16*pitch+lip
        local q=P.at(m,g,i,j,i,j,top/16)
        -- Match the source row of each computer while keeping its full
        -- base behind the front trim, even on a one-row desk.
        local crt=k==0x2bb and g:mid(i,j+1)==0x2c3
        if (crt or k==0x2c4) and obj.mid~=0x2b0 then
            q:localDepth(0,Mesh.indoorDepth/pitch)
            if crt then
                Computers.crt(q,0,math.min(23.5,remaining-6.3)/Mesh.indoorDepth)
            else
                Computers.laptop(q,0,0,math.min(11.5,remaining-5.3)/Mesh.indoorDepth,6,6)
            end
        elseif crt or k==0x2c4 then
            local inset=math.max(0,(crt and 32 or 20)-remaining)
            q.z=j-inset/(16*pitch)
            q:localDepth(0,1/pitch)
            if crt then W.equipment(q,32,0,9,false) else laptop(q,false) end
        elseif k==0x326 or k==0x32e then notes(q:localDepth(0,1/pitch),k==0x326)
        elseif k==0x397 or k==0x398 then
            local first=k==0x397 and -6 or 2
            q:localDepth(0,1/pitch):foldedBox(2,k==0x397 and 0 or 1,12,12,2/rise,2,first,first+12,first+14,ink)
        end
    end end
    return true
end

-- A second family has a two-pixel rim, a solid-backed top and
-- one or two rows of equipment. Read the end pieces to recover depth.
function W.metal(m,g,x,z,obj,fill)
    local id,w,h=obj.mid,obj.w,obj.h-1
    local floor=P.at(m,g,x,z)
    local width,depth=w*16,h*16
    fill(x,z,w,h+1,id==0x36d and 0x334 or 0x281)
    local unit=Mesh.indoorDepth/Mesh.viewDepth(g)
    floor:localDepth(depth/2,unit)
    floor:foot(width/2,depth/2,width*.81,depth*.82,.51)
    local top=12*up+.26
    floor:support(w,h,top)
    -- Wide steel feet under a shallow skirt. The four raised rails
    -- surround a recessed work surface with one dark and one lit return.
    local steel,shade=0xcdcdd5,0xacaca4
    for _,a in ipairs({1,width-6}) do
        for _,b in ipairs({1,depth-7}) do
            floor:box(a,0,b,a+5,8*up,b+6,shadow)
            floor:box(a+1,2*up,b-.04,a+4,8*up-.04,b+6.04,0x7b7b7b)
        end
    end
    floor:box(1.5,5*up,1.5,width-1.5,8*up,depth-1.5,shadow)
    floor:box(1,8*up,0,width-1,11*up,depth,0x7b7b7b)
    floor:box(1,11*up,0,width-1,top,depth,shade,1.08)
    floor:box(1,top,0,width-1,top+.02,depth,steel)
    for _,a in ipairs({0,width-1}) do floor:box(a,8*up,0,a+1,top+.4,depth,shadow) end
    for _,a in ipairs({1,width-4}) do floor:box(a,top+.02,0,a+3,top+.4,depth,steel) end
    for _,b in ipairs({0,depth-4}) do
        floor:box(4,top+.02,b,width-4,top+.4,b+4,steel)
        for _,a in ipairs({2,width-3}) do floor:box(a,top+.4,b+1,a+1,top+.51,b+2,shade) end
    end
    for _,a in ipairs({4,width-5}) do
        floor:box(a,top+.02,4,a+1,top+.33,depth-4,a==4 and shade or 0xeeeef6)
    end
    floor:box(5,top+.02,4,width-5,top+.33,5,shade)
    floor:box(5,top+.02,depth-5,width-5,top+.33,depth-4,0xeeeef6)
    for j=z+1,z+h-1 do for i=x,x+w-1 do
        local k=g:mid(i,j)
        local q=P.at(m,g,i,j,i,j,top/16):localDepth(depth/2-(j-z)*16,unit)
        if k==0x391 then
            local pad=P.at(m,g,i,j,i,j,q.height):localDepth(0,1/Mesh.viewDepth(g))
            laptop(pad,true)
        elseif k==0x388 or k==0x316 or k==0x31e then
            q:box(4,.02,0,28,.54,16,ink)
            q:top(4,28,0,16,.57,4,0,24,16,1,21)
        end
    end end
    return true
end

local function sink(p)
    -- Cut the worktop around the bowl. The drain belongs on the floor
    -- of the basin, five pixels below the surrounding steel.
    local steel,shade=0xbdbdcd,0x9494ac
    p:box(3,9,0,29,12,4,steel)
    p:box(3,9,14,29,12,16,steel)
    for _,x in ipairs({3,28}) do p:box(x,9,4,x+1,12,14,steel) end
    p:box(4,6,4,28,7,14,slate)
    p:top(5,27,5,13,7.05,5,16,22,6)
    for _,x in ipairs({4,27}) do p:box(x,7,4,x+1,12,14,slate) end
    p:box(5,7,4,27,12,5,shade)
    p:box(5,7,13,27,12,14,light)
    -- Twin taps and a bent spout over the opening.
    for _,x in ipairs({11,19}) do
        p:box(x,12,1,x+2,14,3,slate)
        p:box(x-.5,14,1,x+2.5,15,3,light)
    end
    p:box(15,12,1,17,18,3,slate)
    p:box(15,18,1,17,19,8,light)
    p:box(15,16,6,17,18,8,slate)
end

local dish=G.lathe({{0,0},{5,0},{6,1,"rim"},{6.7,2,"white"},{5.4,2,"well"},{4.8,1.4,"well"},{0,1.4}},12)
local glaze={body=0x52526a,rim=0xc5bdd5,white=0xffffff,well=0x52526a}
local shipGlaze={body=0x52526a,rim=0x73738b,white=0xffffff,well=0xdedee6}
-- The galley uses a smaller plate. The same eight rows of food appear
-- once on the long counter and twice on each loaded island panel.
function W.plates(p,kind,y)
    if kind=="table_meal" or kind=="counter_meal" then
        local x=kind=="table_meal" and 7 or 8
        p:shape(dish,glaze,{x,y,9})
        p:top(x-5,x+5,5,13,y+2.05,x-5,4,10,6,1.08)
        return
    end
    local pair=kind=="island_plates"
    for i=0,pair and 1 or 0 do
        local b=i*8
        local z=pair and b+4 or 5.5
        p:shape(dish,shipGlaze,{9.5,y,z,scale={.8,.73,pair and .59 or .8}})
        p:top(7,12,z-2,z+2,y+1.5,7,b+2,5,4,1.15)
    end
end

local function fitting(p,x,z)
    p:lathe(x,z,3.48,3.13,0,1.12,0x52526a,0x9494ac,10)
    p:case(x-2.5,1.12,z-1.6,x+2.5,2.38,z+1.6,.82,0x52526a,0x73738b)
    for _,u in ipairs({x-1.5,x+.5}) do
        p:box(u,2.38,z-1.1,u+1,2.84,z+1.1,0xffffff)
    end
end

function W.countertop(m,g,x,z,obj,height)
    if obj.root=="meal" then
        W.plates(P.at(m,g,x,z,x,z,height),obj.key,0)
    elseif obj.key=="galley_fittings" then
        local p=P.at(m,g,x,z,x,z,height)
        local back=obj.mid==0x2eb and 12.5 or 4.5
        fitting(p,back,5)
        fitting(p,17-back,12.5)
    else return end
    obj.drawn=true
    return true
end

function W.island(m,g,x,z,obj,fill)
    local h=obj.h-2
    fill(x,z,2,h+2,0x299)
    -- The final blocked row includes the front of the sink and
    -- its supports. Place the basin at that end of the run.
    local lift=16/Mesh.indoorRise-12
    local base,d=W.raised(P.at(m,g,x,z+1),lift),(h+1)*16
    tableLegs(base,32,d,slate,lift)
    base:support(2,h+1,12.016)
    for _,u in ipairs({1,29}) do
        base:box(u,9,0,u+2,12,d,slate)
        base:top(u,u+2,0,d,12.05,u,0,2,d*Mesh.indoorDepth)
    end
    base:top(3,29,0,2,12.05,3,-3,26,2)
    base:front(1,31,9,12,d+.05,1,d-8,30,2)
    base:box(4,5/Mesh.indoorRise-lift,d-2,28,9,d,slate)
    base:front(4,28,3,9,d+.05,4,d-6,24,5)
    for j=z+1,z+h do
        local id=g:mid(x,j)
        local p=P.at(m,g,x,j,x,j,base.height)
        if j==z+h then
            p:box(3,9,0,29,12,16,0xbdbdcd)
            p=P.at(m,g,x,j+1,x,j,base.height)
        end
        if id==0x2d2 then sink(p)
        else p:box(3,9,0,29,12,16,0xbdbdcd) end
        if id==0x2d4 then W.plates(p,"island_plates",12) end
    end
    return true
end

function W.fit(m,g,x,z,obj,fill)
    if not obj or obj.owner~="worktops.lua" then return end
    local id,key=obj.mid,obj.key
    if key=="bunk" then
        fill(x-1,z,3,2,id==0x329 and 0x31c or 0x324)
        W.bunk(P.at(m,g,x,z))
    elseif key=="woven" then
        fill(x,z,obj.w,obj.h,id==0x338 and 0x31c or 0x324)
        W.woven(P.at(m,g,x,z),obj.w*16,obj.h*16)
    elseif key=="side_chair" then
        fill(x,z,1,1,id==0x303 and 0x298 or id==0x334 and 0x31c or 0x324)
        Models.draw(m,g,obj)
    elseif key=="island" then return W.island(m,g,x,z,obj,fill)
    elseif key=="rocket_computer_desk" then
        local left,back=obj.left,obj.top
        -- The separate rear trim occupies the last four rows of the shaded floor.
        if g:mid(left,back-1)==0x3e3 and g:mid(left+1,back-1)==0x3e5 then
            fill(left,back-1,2,1,0x282)
        end
        fill(left,back,2,3,0x281)
        module("rocketdesk")(P.at(m,g,left,back),id==0x2c4)
        obj.drawn=true
    elseif key=="office_table" then return W.office(m,g,x,z,obj,fill)
    elseif key=="metal_table" then return W.metal(m,g,x,z,obj,fill)
    elseif key=="office_bed" or key=="guest_bed" then
        fill(x-1,z,3,2,key=="guest_bed" and 0x286 or 0x334)
        W.bed(P.at(m,g,x,z),key)
    else return end
    return true
end
return W
