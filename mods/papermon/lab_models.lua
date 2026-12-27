-- Local lengths are native pixels. Benches use the front contact at Z=16
-- so a deep top can extend north of the origin. UVs use the 160 x 192 bake.
local _,module=...
local Mesh=module("mesh")
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local M={counterHeight=6/rise,bedHeight=9,panelHeight=12.5}
local function sample(x,y) return {x+.5,y+.5,0,0} end
local ink,slate,steel,ivory=sample(16,32),sample(1,16),sample(10,17),sample(12,16)
local oak,umber=sample(99,4),sample(99,8)
local function plane(p,a,b,c,d,art,light)
    p:plane(a,b,c,d,art[1],art[2],art[3],art[4],light or 1)
end

-- Work in source rows on each part. A horizontal run consumes depth,
-- a vertical run consumes height. Register bevels by their corner UVs.
local function chart(p,a,b,c,d)
    local function triangle(i,j,k)
        p.m:tri(i,j,k,i[4]/16,i[5]/16,j[4]/16,j[5]/16,k[4]/16,k[5]/16,1)
    end
    triangle(a,b,c)
    triangle(a,c,d)
end

-- A closed panel. Give one-off details their own front or top chart.
local function box(p,x,y,z,X,Y,Z,paint,top,face,backY)
    local a,b,c,d=p:pt(x,backY or Y,z),p:pt(X,backY or Y,z),p:pt(X,Y,Z),p:pt(x,Y,Z)
    local e,f,g,h=p:pt(x,y,z),p:pt(X,y,z),p:pt(X,y,Z),p:pt(x,y,Z)
    plane(p,a,b,c,d,top or paint,1)
    plane(p,a,d,h,e,paint,.95)
    plane(p,c,b,f,g,paint,.89)
    plane(p,d,c,g,h,face or paint,face and 1 or .91)
    plane(p,b,a,e,f,paint,.86)
    plane(p,h,g,f,e,paint,.64)
end

local function band(p,a,b,paint)
    for i=1,#a do
        local j=i%#a+1
        plane(p,a[i],a[j],b[j],b[i],paint,i%2==0 and .91 or 1)
    end
end
local function cap(p,a,paint,up)
    local u,v=paint[1]/16,paint[2]/16
    for i=2,#a-1 do
        local b,c=a[i],a[i+1]
        if up then b,c=c,b end
        p.m:tri(a[1],b,c,u,v,u,v,u,v,up and 1 or .72)
    end
end
-- Each case has a cap eight rows deep, two eight-row shelf intervals
-- and a cupboard. Use the actual widths of the four spines in each bay.
M.shelfDepth=8/depth
function M.shelves(p,u,v)
    local Z=M.shelfDepth
    local function y(r) return (32-r)/rise end
    local function face(x,X,a,b)
        return {u+x,v+a,X-x,b-a}
    end
    local function trim(x,X,a,b,material)
        box(p,x,y(b),1,X,y(a),Z,material,ink,face(x,X,a,b))
    end
    box(p,0,0,0,64,y(9),1,oak)
    box(p,0,y(9),0,64,y(8),Z,oak,face(0,64,0,8),face(0,64,8,9))
    trim(0,64,29,32,umber)
    for x=0,48,16 do
        trim(x,x+2,9,29,oak)
        trim(x+14,x+16,9,29,oak)
        trim(x+2,x+14,15,17,umber)
        trim(x+2,x+14,23,24,umber)
        -- Paired inset doors and a dark centre stile.
        local inset=.2
        for _,l in ipairs({x+2,x+9}) do
            box(p,l,y(29),1,l+5,y(24),Z-inset/depth,oak,umber,face(l,l+5,24-inset,29-inset))
        end
        trim(x+7,x+9,24,29,umber)
        for _,r in ipairs({9,17}) do
            box(p,x+2,y(r+6),1,x+14,y(r),1.5,ink)
            for i,spine in ipairs({{3,5},{6,7},{8,10},{11,13}}) do
                local l,right=x+spine[1],x+spine[2]
                local recess=.6+i*.1
                local first,last=r+1,r+6-recess
                box(p,l,y(r+6),2,right,y(first+recess),Z-recess/depth,
                    umber,ink,face(l,right,first,last))
            end
        end
    end
end

-- A row on the bed runs across the rails as well as the recessed tray.
-- Solve the depth at each elevation so that the painted edges meet again
-- at the field angle. The controls and both rows of lights share this rule.
function M.bedDepth(row,y)
    y=y or M.bedHeight
    return 32+(row-32+y*rise)/depth
end
local tracks={0,1,2,3,4,6,7,8,9,12,20,23,24,25,26,28,29,30,31,32}
local rows={0,1,2,3,5,6,7,8,9,10,11,13,22,23,24,25,26,27,28}
local railProfile={-1,0,1,2,2.6,2.6,2.5,1.5,0,0}

function M.bed(p)
    local function surface(x,v)
        local d=math.min(x,32-x)
        local y=M.bedHeight
        if v==0 then
            y=(32-32*depth)/rise
        elseif v<9 then
            local level=d>=8 and M.panelHeight or (d>=2 and d<=6 and 11.35 or 10.25)
            y=math.max(11.25-(v-1),y+(level-y)*math.min(1,(9-v)/4))
        elseif v<25 then
            local t=math.min(1,(v-9)/4,(25-v)/3)
            y=y+t*railProfile[math.min(9,d)+1]
        else
            y=y+(4/rise-y)*(v-25)/3
        end
        -- Round the low toe into the side walls and raise the centre latch.
        if d<=3 and v>16 then y=y-2.9*(v-16)/(12*rise) end
        if d>=12 and v>=25 and v<=27 then y=y+.35 end
        return p:pt(x,y,M.bedDepth(v,y))
    end
    local mid=p:pt(16,0,16)
    local function skirt(a,b,front)
        -- Carry the top trim and darker plinth around the unseen sides.
        -- On the toe these same strips own their original painted rows.
        local function level(q,y)
            local u=(q[1]-p.x)*16
            local r=48+(q[3]-p.z-2)*16*depth-y*rise
            return {q[1],p.height+y/16,q[3],u,r}
        end
        local function section(q)
            local y=(q[2]-p.height)*16
            return {level(q,y),level(q,y-.45),level(q,.35),level(q,0)}
        end
        local l,r=section(a),section(b)
        for i=1,3 do
            if front then chart(p,l[i],r[i],r[i+1],l[i+1])
            else plane(p,l[i],r[i],r[i+1],l[i+1],i==2 and slate or ink) end
        end
        local s,t=ink[1]/16,ink[2]/16
        p.m:tri(l[4],r[4],mid,s,t,s,t,s,t,.7)
    end
    for j=2,#rows do
        local v,V=rows[j-1],rows[j]
        for i=2,#tracks do
            local x,X=tracks[i-1],tracks[i]
            local a,b,c,d=surface(x,v),surface(X,v),surface(X,V),surface(x,V)
            p:plane(a,b,c,d,x,16+v,X-x,V-v,1)
            if j==2 then skirt(b,a) end
            if j==#rows then skirt(d,c,true) end
            if i==2 then skirt(a,d) end
            if i==#tracks then skirt(c,b) end
        end
    end
end

-- Describe a worktop by its front edge in the source and its clearance
-- from the floor. Set an item on it by the row where it makes contact.
-- Place the edge at the painted baseline independently of collision.
local function bench(p,u,v,w,fold,base,metal)
    local timber=metal and slate or umber
    local h=base/rise
    local skirt=3/rise
    local function z(row) return 16+(row-fold)/depth end
    local function art(x,r,width,height) return {u+x,v+r,width,height} end
    local back=metal and z(11) or z(0)
    for _,x in ipairs({1,w-7}) do
        box(p,x,0,12,x+6,skirt,16,timber,timber,art(x,fold+base-3,6,3))
        box(p,x,0,back+1,x+6,skirt,back+5,timber)
    end
    -- Recess the stretcher behind the front posts. The last row between
    -- the wooden feet belongs to the shadow on the floor.
    local recess=metal and .25 or .75
    local clearance=metal and .15 or .25
    local first=fold+base-3-recess
    box(p,7,clearance/rise,12,w-7,skirt,z(fold-recess),timber,timber,art(7,first,w-14,3-clearance))
    box(p,7,1/rise,back+1,w-7,skirt,back+3,timber)

    local function plank(x,X,top)
        box(p,x,skirt,back,X,h,16,metal and steel or oak,top,art(x,fold,X-x,base-3))
    end
    if w==48 then
        plank(0,w,art(0,0,w,fold))
    elseif metal then
        -- A steel desktop with stepped rear corners. Only the clear trim
        -- is on this surface. Equipment has its own charts and shadows.
        plank(0,2,art(0,11,2,13))
        plank(2,29,steel)
        plank(29,32,art(29,11,3,13))
        box(p,2,skirt,z(9),30,h,z(10),steel,art(2,9,28,1))
        box(p,1,skirt,z(10),2,h,z(11),steel,slate)
        box(p,2,skirt,z(10),30,h,z(11),steel,ivory)
        box(p,30,skirt,z(10),31,h,z(11),steel,ink)
    else
        -- The entire right-hand print and the strip between devices
        -- are flush with the desk. Use clean metal under each raised
        -- part so the neighbouring marks never repeat on its housing.
        local function flat(x,X,a,b,material)
            local face=b==fold and art(x,fold,X-x,base-3) or nil
            box(p,x,skirt,z(a),X,h,z(b),oak,material or art(x,a,X-x,b-a),face)
        end
        flat(0,2,0,15)
        flat(2,14,0,1,ivory)
        flat(2,14,1,15,steel)
        flat(14,15,0,15)
        flat(15,21,0,1)
        flat(15,21,1,10,steel)
        flat(15,21,10,11)
        flat(15,17,11,15)
        flat(17,21,11,15,steel)
        flat(21,32,0,15)
    end
    return h,z,art
end

function M.counter(p)
    bench(p,96,48,48,16,6,false)
end

-- Revolve the opening and both bands around column 7. The centre of
-- the ink run is half a texel left of the middle of the cell.
function M.bin(p)
    local top=(16-6*depth-5.5)/rise
    local function ring(y,r)
        local a={}
        for i=1,32 do
            local t=math.pi*2*(i-1)/32
            a[i]=p:pt(7.5+math.sin(t)*r,y,10+math.cos(t)*r)
        end
        return a
    end
    local a=ring(0,4.23)
    cap(p,a,ink,false)
    -- Narrow ink edges on the body widen on the lower band.
    for _,step in ipairs({{1.45,5.08,ink},{2.5,5.1,ink},{4.03,5.15,ivory,4},{5.62,5.2,slate,5},
        {top-1.6,5.3,ivory,5},{top-.25,5.48,ivory,5},{top,5.48,ink},{top,4.42,ink},
        {5.6,3.35,slate},{4.08,3.32,ink},{1,3.25,slate}}) do
        local b=ring(step[1],step[2])
        for i=1,#a do
            local j=i%#a+1
            local sector=math.min((i-1)%16,(-i)%16)
            local paint=step[4] and sector>=step[4] and ink or step[3]
            plane(p,b[i],b[j],a[j],a[i],paint)
        end
        a=b
    end
    cap(p,a,slate,true)
end

local function workstation(p,v,fold,base,metal)
    local h,z,art=bench(p,32,v,32,fold,base,metal)
    local function unit(x,X,first,split,last,paint,slope)
        slope=slope or 0
        local y=h+(last-split)/rise
        box(p,x,h,z(first+last-split+slope),X,y,z(last),paint,
            art(x,first,X-x,split-first),art(x,split,X-x,last-split),y+slope/rise)
    end
    -- A section's depth is measured back from its face. The return
    -- carries the matching UV for the sloping edges of that section.
    local function point(x,r,contact,d)
        local q=p:pt(x,h+(contact-d-r)/rise,z(contact-d))
        q[4],q[5]=32+x,v+r
        return q
    end
    local function crt(x,top,bottom,contact,gx,gy,gw,gh)
        local X=x+12
        local function ring(l,r,t,b,d)
            return {point(l,t,contact,d),point(r,t,contact,d),
                point(r,b,contact,d),point(l,b,contact,d)}
        end
        local function join(a,b,paint,edge)
            for i=1,4 do
                local j=i%4+1
                if not paint or i==1 and edge then
                    chart(p,a[i],a[j],b[j],b[i])
                else
                    plane(p,a[i],a[j],b[j],b[i],paint,i==3 and .7 or 1)
                end
            end
        end
        -- The narrower neck drops below the crown at the rear. Only
        -- the crown, bezel and recessed face carry the original image.
        local tail=5.25
        local a=ring(x+2,X-2,1,bottom-tail-.75,tail)
        plane(p,a[2],a[1],a[4],a[3],steel)
        local b=ring(x+2,X-2,.6,bottom-top-1,top+1)
        join(a,b,slate)
        local c=ring(x+1.1,X-1.1,0,bottom-top,top)
        join(b,c,steel)
        local d=ring(x,X,1,bottom-top+1,top-1)
        join(c,d,ink,true)
        local e=ring(x,X,top,bottom,0)
        if top>1 then join(d,e,steel,true) end
        local f=ring(gx-.3,gx+gw+.3,gy-.25,gy+gh+.3,0)
        local glass=ring(gx,gx+gw,gy,gy+gh,.32)
        join(e,f)
        join(f,glass)
        plane(p,glass[1],glass[2],glass[3],glass[4],art(gx,gy,gw,gh))
        if metal then
            -- The three dark columns under the second screen form a
            -- narrow neck, with open space under either end of the CRT.
            box(p,21,h,z(11),24,h+4/rise,z(13),slate,ink,art(21,9,3,4))
            box(p,20,h+4/rise,z(11.9),26,h+(contact-bottom)/rise,z(13),ink)
        else
            box(p,x,h,z(contact-3),X,h+(contact-bottom)/rise,z(contact),
                slate,ink,art(x,bottom,12,contact-bottom))
        end
        for i=1,3 do
            local l=x+2+i*1.7
            box(p,l,a[3][2]*16-p.height*16+.4,z(contact-tail-.2),
                l+.8,a[1][2]*16-p.height*16-.4,z(contact-tail),ink)
        end
    end
    local function mouse(x,X,first,last,pad,inset)
        local function corner(u,r,lift)
            local q=p:pt(u,h+(lift+pad)/rise,z(r+lift+pad))
            q[4],q[5]=32+u,v+r
            return q
        end
        local l,r=x+inset,X-inset
        local a={corner(x,first+1,0),corner(X,first+1,0),corner(X,last,0),corner(x,last,0)}
        local b={corner(l,first,1.4),corner(r,first,1.4),corner(r,last-1.8,1.4),corner(l,last-1.8,1.4)}
        plane(p,a[4],a[3],a[2],a[1],slate)
        plane(p,b[1],b[2],b[3],b[4],art(l,first,r-l,last-first-1.8))
        for i=1,4 do
            local j=i%4+1
            chart(p,a[i],a[j],b[j],b[i])
        end
    end
    return h,z,art,unit,crt,mouse
end

function M.computer(p)
    local h,z,art,unit,crt,mouse=workstation(p,16,15,7,false)
    -- Only these four parts rise out of the flat 32 x 15 work surface.
    -- The PC occupies six columns beside the monitor, above the mouse.
    crt(2,3,10,11,4,4,8,5)
    unit(2,14,11,14.7,15,ink,1)
    -- The four-pixel dark slot is recessed into the case. Its opening
    -- has a top, bottom and two inner sides, visible from close angles.
    local low,high=h+4/rise,h+5/rise
    box(p,15,h,z(7),21,low,z(10),steel,slate,art(15,6,6,4))
    box(p,15,low,z(7),16,high,z(10),steel)
    box(p,16,low,z(7),20,high,z(9.7),slate,ink,ink)
    box(p,20,low,z(7),21,high,z(10),steel)
    box(p,15,high,z(7),21,h+6/rise,z(10),steel,art(15,1,6,3),art(15,4,6,1))
    mouse(17,21,11,15,0,.4)
end

function M.desk(p)
    local h,z,art,unit,crt,mouse=workstation(p,67,24,5,true)
    crt(18,1,9,14.75,20,2,8,4)
    unit(16,21,10,12,13,slate)
    unit(24,29,10,12,13,slate)
    unit(16,29,13,18.3,19,ink,.65)
    unit(16,29,19,23,24,slate)
    unit(15,16,20,22,23,ink)
    -- Keep the mouse off the pad's chart. Its narrow crown rolls into
    -- four sides, with the two pale buttons on the upward-facing patch.
    local pad=h+.3/rise
    for _,s in ipairs({{4,7},{7,12},{12,14}}) do
        local x,X=unpack(s)
        local middle=x==7
        box(p,x,h,z(11.3),X,pad,z(18),slate,
            middle and steel or art(x,11,X-x,6.7),art(x,17.7,X-x,.3))
        if middle then
            -- The pad's rear seam and front binding continue behind the mouse.
            box(p,x,pad,z(11.35),X,pad+.05/rise,z(12.35),steel,slate)
            box(p,x,pad,z(17.35),X,pad+.05/rise,z(18),steel,art(x,17,X-x,.65))
        end
    end
    mouse(7,12,12,17,.3,1)

    -- Sweep a continuous lead along the native one-pixel bends. It
    -- drops over the pad's edge and plugs into the keyboard at the right.
    local path={{9.5,17.3,.3},{9.5,18,.3},{9.5,18.75},{8.5,19.5},
        {8.5,20.5},{9.5,21.5},{10.5,21.5},{11.5,22.5},{12.5,22.5},
        {13.5,21.5},{14.5,20.5},{15.5,19.5},{16.75,18.9}}
    local prev
    for i,q in ipairs(path) do
        local l,r=path[math.max(1,i-1)],path[math.min(#path,i+1)]
        local dx,dz=r[1]-l[1],z(r[2])-z(l[2])
        local scale=.36/math.sqrt(dx*dx+dz*dz)
        local x,y,w=q[1],h+(q[3] or 0)/rise,z(q[2])
        local function corner(s,t) return p:pt(x+s*dz*scale,y+t,w-s*dx*scale) end
        local ring={corner(-1,.35),corner(1,.35),corner(1,0),corner(-1,0)}
        if prev then band(p,prev,ring,slate)
        else plane(p,ring[2],ring[1],ring[4],ring[3],slate) end
        prev=ring
    end
    plane(p,prev[1],prev[2],prev[3],prev[4],slate)
end
return M
