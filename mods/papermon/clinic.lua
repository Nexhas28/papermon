-- All distances are relative to the catalogue anchor of the assembly.
local _,module=...
local Catalogue=module("catalogue")
local Models=module("models")
local Mesh=module("mesh")
local P,F=module("parts"),module("fixtures")
local C={}
local red,coral,ivory=0xc84b41,0xff8675,0xf4f5ea
local metal,steel,ink=0xb6b8bf,0x848593,0x4a4b62

local flowers=module("bouquet")

local function gateCounter(p)
    -- Two red rows above six rows of trim and metal. The front chart
    -- ends before the painted turn. The mitre supplies that turn in 3D.
    local up=1/Mesh.indoorRise
    local y,front=8*up,80
    local function contour(inset,h)
        local a,b=16+inset,front-inset
        local c,d=30-inset,64+inset
        local x,X=16+inset,32-inset
        local ring={}
        for i,q in ipairs({{inset,a},{29,a},{X,19},{X,77},{29,b},{inset,b},{inset,d},{x,d},{x,c},{inset,c}}) do
            ring[i]=p:pt(q[1],h,q[2])
        end
        return ring
    end
    local lower=contour(.6,0)
    local function band(upper,colour,cap,row,rows)
        for i=1,#lower do
            local j=i%#lower+1
            if row and (i==5 or i==9) then
                -- The metal turns one column before the red lip.
                local w=i==5 and (row==75 and 28 or 29) or 16
                p:plane(upper[j],upper[i],lower[i],lower[j],0,i==5 and row or row-48,w,rows,1.15)
            else
                -- At grazing angles a silver strip between two dark
                -- lines breaks the silhouette into alternating dashes.
                local c=i==3 and ink or cap and (i==2 or i==4) and cap or colour
                p.m:solid(upper[j],upper[i],lower[i],lower[j],c,nil,true)
            end
        end
        lower=upper
    end
    band(contour(.6,up),ink)
    band(contour(.6,4*up),0xb4b4a4,0xdee6e6,75,3)
    band(contour(.6,6*up),ink,ink,73,2)
    band(contour(0,6*up),ink)
    local top=contour(0,y)
    band(top,ink,red,71,2)
    -- Each return shares the edge of the long work surface. Use clean
    -- coral under the separate writing pad and vase, with a continuous
    -- one-pixel outer line down the entire right edge.
    p:top(0,29,16,19,y,0,12,29,3)
    p:top(0,16,19,30,y,0,15,16,8)
    p:top(16,32,19,30,y,16,15,16,8)
    p:top(16,32,30,64,y,16,24,16,12)
    p:top(0,16,64,front,y,0,60,16,11)
    -- Row 70 already contains the first red step around the corner.
    p:top(16,32,64,77,y,16,69,16,1)
    p:top(16,29,77,front,y,16,69,13,1)
    local corner=p:pt(29,y,19)
    local a,b=p:pt(29,y,17),p:pt(31,y,19)
    p.m:solid(top[2],top[3],b,a,ink,nil,true)
    p.m:triangle(a,b,corner,coral,nil,true)
    local turn=p:pt(30,y,77)
    p.m:triangle(p:pt(29,y,77),turn,top[5],coral,nil,true)
    p.m:triangle(turn,top[4],top[5],red,nil,true)
    p:case(20,y,40,28,y+.4,54,.75,0xb4b4a4,ivory)
    p:top(20,28,40,54,y+.44,20,37,8,11)
    flowers(p,24,y,front-8)
end

-- Cross-section from the dark outer skirt up over the ivory shoulder,
-- down into the brass channel and finally onto the recessed socket bed.
local shoulder={-2.8,-1,.45,1.35,1.8,1.7,.7,.65,.45,0}
local columns={0,1,2,3,4,5,6,7,8,9,23,24,25,26,27,28,29,30,31,32}
local crown=module("shopart")({key="healing_unit"})[5]
local function bed(row)
    return 14.6-(row-9)*.26
end
local function deck(row)
    if row<=3 then return 21.6-row*.16 end
    if row<8 then return 21.12-(row-3)*(21.12-bed(8))/5 end
    if row<=24 then return bed(row) end
    if row<=26 then return bed(24)-(row-24)*.12 end
    return bed(24)-.24-(row-26)*1.36
end

local function unit(p)
    p:foot(16,34,26,18,.62)
    -- Solve for depth at each elevation so that one row of the painted
    -- surface always spans one pixel at the indoor camera angle.
    local function depth(row,y)
        return (row+y*Mesh.indoorRise)/Mesh.indoorDepth
    end
    local function surface(x,row)
        local y=deck(row)+shoulder[math.min(x,32-x,9)+1]
        return p:pt(x,y,depth(row,y))
    end
    local function base(x,row)
        return p:pt(16+(x-16)*.85,0,21+row*.58)
    end
    local centre=p:pt(16,0,32)
    local function rim(x,row,X,last)
        local a,b=surface(x,row),surface(X,last)
        local c,d=base(X,last),base(x,row)
        p.m:triangle(b,a,d,ink,nil,true)
        p.m:triangle(b,d,c,ink,nil,true)
        p.m:triangle(c,d,centre,steel,nil,true)
    end
    -- Follow the cutout steps around the raised display. Each strip
    -- shares its two end profiles with the neighbouring strips.
    local previous=16
    local function strip(row,last,left)
        local right=32-left
        for i=1,#columns-1 do
            local x,X=columns[i],columns[i+1]
            if x>=left and X<=right then
                p:plane(surface(x,row),surface(X,row),surface(X,last),surface(x,last),
                    x,16+row,X-x,last-row,row>=8 and last<=24 and 1 or 1.09)
                if x<previous or X>32-previous then rim(x,row,X,row) end
                if last==28 then rim(X,last,x,last) end
            end
        end
        rim(left,last,left,row)
        rim(right,row,right,last)
        previous=left
    end
    for _,span in ipairs(crown) do
        local first,last,left=unpack(span)
        -- Creases at the top and bottom of the blue display.
        for _,crease in ipairs({3,8}) do
            if first<crease and crease<last then
                strip(first,crease,left)
                first=crease
            end
        end
        strip(first,last,left)
    end
    strip(9,24,0)
    strip(24,26,0)
    strip(26,28,0)

    -- The native green indicators are part of the bed texture. Lift
    -- the ROM overlay just clear of it at both ends of its 14 x 16 stamp.
    p:anchor("tray",9,bed(24)+.2,depth(8,bed(8)),23,bed(8)+.2,depth(24,bed(24)))
end

local function monitor(p)
    p:light(16,23,42,37,.055,.091,.143)
    local top=16.33+13/Mesh.indoorRise
    p:case(4,15.05,16.64,28,top+1,18.28,.82,ink,metal)
    p:front(5,27,16.33,top,18.33,4,10,22,13,1.17)
    p:box(25.9,15.58,18.32,26.8,15.94,18.36,0x71d9ae)
    p:anchor("monitor",5,16.33,18.39,27,top,18.39)
end

local function reception(p)
    -- Both returns and the writing surface share a single countertop height.
    local y=12.85
    p:foot(56,57,79,17,.53)
    p:light(56,57,87,44,.187,.134,.078)
    for _,x in ipairs({0,96}) do
        p:foot(x+8,40,13,22,.55)
        p:case(x+1.4,0,20,x+14.6,10.8,54,1.25,metal,ivory)
        p:case(x+.54,10,19.56,x+15.46,y,54,1.05,red,coral)
    end
    p:case(1.75,0,48,110.25,10.2,62,1.47,ink)
    p:case(2.34,1,47.32,109.66,10.7,62.25,1.46,metal)
    p:front(4,108,1.2,10.18,62.32,4,57,104,6,1.18)
    p:case(.54,9.97,49.5,111.46,y,63.4,2.10,red,coral)
    p:front(3,109,10.64,11.76,63.46,4,55.10,104,1,1.18)
    p:top(14,98,49.6,62.73,y+.03,14,46,25,7,1.0)
    p:box(50,y,51,62,y+.57,60,metal)
    p:top(50.2,61.8,51.12,59.86,y+.60,50,46,12,7)
    flowers(p,8.15,y,52.46)
    flowers(p,103.85,y,52.46)
    -- Freestanding medical terminal, not a crop of the wall behind it.
    p:case(80.4,0,22,95.6,8.7,43.87,1.12,ink,metal)
    p:case(84.5,8,23,95.74,16.33,40,1.36,metal,ivory)
    p:top(85.1,94.98,24,38.89,16.38,85.21,25,9.14,9.8)
    p:front(85.96,94.68,9.23,15.81,40.09,86,35,8.65,5.25)
    p:top(80.62,84.31,26.15,41,8.81,80.34,30.55,4,9.4)
end

-- A single folded skin per side. The three covers share their edges
-- with the risers, the amber upright and the green control pad. Every
-- vertex on the folds samples its own projected source pixel.
local G=module("geometry")
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
local function stationY(row,z) return (80-row-(79-z)*depth)/rise end
local hinge,face=11+43/depth,70.5
-- The diagonal runs from row 63 to 72, one row above the plinth.
local wingBack,wingFront=11+4/depth,79-9/depth
local wing=G.cached(function()
    local s=G.new()
    local function point(x,row,z)
        return s:vertex({x,stationY(row,z),z},x/14,(row-8)/65)
    end
    local function base(x,z) return point(x,73-(79-z)*depth,z) end
    local a,b=point(0,12,wingBack),point(8,8,11)
    s:quad(a,b,base(8,11),base(0,wingBack),"shell")
    local start=wingBack
    for i=1,3 do
        local z=wingBack+(wingFront-wingBack)*i/3
        local Z=11+(hinge-11)*i/3
        local r=12+16*i
        local c,d=point(0,r-3,z),point(8,r-7,Z)
        local e,f=point(0,r,z),point(8,r-4,Z)
        s:quad(a,c,d,b)
        s:quad(c,e,f,d)
        -- Close the outside all the way down to the chamfered plinth.
        s:quad(a,base(0,start),base(0,z),c,"side")
        a,b,start=e,f,z
    end
    local corner=point(14,64,face)
    s:quad(point(8,43,hinge),b,corner,point(14,49,face))
    local left,right=point(0,63,wingFront),point(10,72,79)
    s:tri(a,left,b)
    s:tri(left,right,b)
    s:tri(b,right,corner)
    -- On the two mitres the silver stripe is five rows deep. Follow
    -- the painted diagonal from column 1, clear of the floor at 0.
    local function trim(x,z,u,row)
        return s:vertex({x,stationY(row,79),z},(u-1)/9,(u+row-75)/14)
    end
    local l,r=trim(0,wingFront,1,74),trim(10,79,10,74)
    s:quad(left,l,r,right,"rim")
    s:quad(l,trim(0,wingFront,1,79),trim(10,79,10,79),r,"trim")
    return s
end)
local function station(p)
    local y=stationY
    local top=y(0,11)
    local seal,teal,cyan=0x39738b,0x629ca4,0x83b4cd
    p:foot(48,64,61,24,.59)

    -- The foot follows the controls around the corners. The long
    -- edges retain one continuous outline when viewed from above.
    local function base(h)
        local ring={}
        for i,q in ipairs({{0,wingBack},{8,11},{88,11},{96,wingBack},{96,wingFront},{86,79},{10,79},{0,wingFront}}) do
            ring[i]=p:pt(q[1],h,q[2])
        end
        return ring
    end
    local lower=base(0)
    for _,pair in ipairs({{79,ink},{75,0xb4b4a4},{73,ink}}) do
        local upper=base(y(pair[1],79))
        for i=1,8 do
            local j=i%8+1
            local colour=(i==4 or i==8) and ink or pair[2]
            if i~=6 and (i~=5 and i~=7 or pair[1]==79) then
                p.m:solid(upper[j],upper[i],lower[i],lower[j],colour,nil,true)
            end
        end
        lower=upper
    end
    p:front(10,86,0,y(73,79),79,10,73,76,7,1.14,21)
    for _,side in ipairs({1,-1}) do
        local x=side==1 and 0 or 96
        local art=G.art(x,8,side*14,65,21,1.09)
        local trim=G.art(x+side,65,side*9,14,21,1.14)
        p:shape(wing(),{body=art,side=seal,shell=teal,rim=ink,trim=trim},{x,0,0,scale={side,1,1}})
    end
    p:box(8,y(73,79),11,88,top-.08,hinge-.08,seal)
    for _,x in ipairs({10,24,70,84}) do
        p:box(x,11.5,10.6,x+2,top-3,11,teal)
    end
    for i=0,3 do p:box(31,17+i*3,10.85,65,18+i*3,11,ink) end

    -- The runners and lid share one chart. Avoid a second painted
    -- corner on the diagonal where the front turns towards the glass.
    p.m:box(p:pt(8,top-.08,11),p:pt(88,top,hinge),cyan,nil,{[5]=true})
    local start=11+1/depth
    for _,x in ipairs({8,87}) do
        p.m:solid(p:pt(x,top,11),p:pt(x+1,top,11),p:pt(x+1,top,start),p:pt(x,top,start),cyan,nil,true)
    end
    p:top(9,87,11,start,top,9,0,78,1,1,21)
    p:top(8,88,start,hinge,top,8,1,80,42,1,21)
    local function strip(a,b,c,d,z,Z,row,last)
        -- The two ends are different widths. Follow the control pads'
        -- source columns on both edges so the vents keep their spacing.
        local p0,p1=p:pt(a,y(row,z),z),p:pt(b,y(row,z),z)
        local p2,p3=p:pt(c,y(last,Z),Z),p:pt(d,y(last,Z),Z)
        local u0,u1,u2,u3=p.u+a/16,p.u+b/16,p.u+c/16,p.u+d/16
        local t,T=p.v+row/16,p.v+last/16
        local region={math.min(u0,u2),t,math.max(u1,u3),T}
        p.m:tri(p0,p1,p3,u0,t,u1,t,u3,T,1.1,nil,21,region)
        p.m:tri(p0,p3,p2,u0,t,u3,T,u2,T,1.1,nil,21,region)
    end
    strip(8,88,14,82,hinge,face,43,49)

    -- Keep each story-dependent gem and the screen on its own live
    -- rectangle. The centre glass is recessed behind the two uprights.
    for _,span in ipairs({{14,24},{24,34},{34,62},{62,72},{72,82}}) do
        local a,b=unpack(span)
        local z=a==34 and face-.75 or face
        p:box(a,10,68,b,y(49,z),z-.05,seal)
        p:front(a,b,y(64,z),y(49,z),z,a,49,b-a,15,1.13,21)
    end
    for _,x in ipairs({23,72}) do p:box(x,13,face,x+1,y(49,face),face+.42,ink) end

    -- The keyboard sits proud of the vented console. Its rear edge
    -- meets the screen sill, while both ends return around the plinth.
    p:front(10,86,y(73,79),y(72,79),79,10,72,76,1,1.14,21)
    strip(14,40,10,40,face,79,64,72)
    strip(56,82,56,86,face,79,64,72)
    p:box(40,y(72,79),face,56,14.7,79,ink)
    p:top(40,56,face,79,14.75,40,66,16,6,1.04,21)
end

-- A common coping and stepped foot for both lengths of divider. Fold
-- the last cream row over the lip so the short wall clears the PC vents.
-- The full front has twenty rows down to the floor. The PC hides fourteen.
local function divider(short)
    local s=G.new()
    local run,rows=short and 26 or 34,short and 6 or 20
    local rimZ=16+(run-1)/depth
    local front=rimZ+.25/depth
    local paint={body=0xbd624a,band=0xe68b62,edge=0x52526a,trim=0xe6bd73,
        top=G.art(1,8,15,run),front=G.art(1,8+run,15,rows,21,1.1)}
    local function ring(y,z,d)
        local l,r=1+d,16-d
        return {{l,y/rise,16},{l,y/rise,z},{r,y/rise,z},{r,y/rise,16}}
    end
    local a=ring(20.75,rimZ,0)
    local function uv(q,v) return s:vertex(q,(q[1]-1)/15,v) end
    local lip=(run-1)/run
    s:quad(uv(a[1],0),uv(a[2],lip),uv(a[3],lip),uv(a[4],0),"top")
    local previous=lip
    local function band(y,d,side,chart)
        local b=ring(y,front,d)
        for i=1,4 do
            local j=i%4+1
            if i==2 and chart then
                local v=chart=="top" and 1 or (20-y)/rows
                s:quad(uv(a[i],previous),uv(b[i],v),uv(b[j],v),uv(a[j],previous),chart)
                previous=chart=="top" and 0 or v
            else
                s:face(a[i],b[i],b[j],a[j],side)
            end
        end
        a=b
    end
    band(20,0,"trim","top")
    band(18,0,"trim","front")
    band(14,0,"body","front")
    local lower=not short and "front"
    band(9,0,"body",lower)
    band(5,0,"band",lower)
    band(2,0,"body",lower)
    band(0,2,"edge",lower)
    s:face(a[1],a[4],a[3],a[2],"edge")
    return {s,paint}
end
local partitions={[32]=divider(true),[54]=divider(false)}

local function linkDesk(p,span,terminal)
    local w=span*16
    p:foot(w/2,57,w*.71,16,.47)
    p:case(.16,.03,48,w-.24,9.96,62,1.34,metal)
    p:front(1.58,w-1.37,1,9.16,62.07,terminal and 2 or 1,9,w-3,6,1.14)
    p:case(-.3,9.7,49.5,w,11.67,62.66,1.1,red,coral)
    p:top(1.08,w-1.18,49.62,62,11.73,1.22,-2.61,w-2.6,9)
    if not terminal then return end

    -- The swing gate joins the two counters. Its white cap occupies just
    -- three rows of the stamp. Keep the red stripe on the upright leaf.
    local lip=8/rise
    p:box(-16,0,55,-.5,lip,59,ink)
    p:box(-16,lip,55,0,lip+1,59,steel)
    p:top(-16,0,55,59,lip+1.04,-16,0,14,3,1.02,21)
    p:front(-16,-1,0,lip,59.05,-16,3,15,8,1.12,21)
    p:box(-1,0,55,0,lip,59.1,ink)

    -- The pedestal continues four rows onto the floor stamp. Step its
    -- shoulders out under the instrument housing, leaving both feet inset.
    local x=w
    local neck,head=6/rise,9/rise
    local cap=head+10/rise
    p:foot(x+8,59,11,11,.46)
    p:box(x+3,0,56,x+13,1/rise,65,ink)
    p:box(x+2,1/rise,56,x+14,neck,65,ink)
    p:front(x+2,x+14,1/rise,neck,65.05,x+2,14,12,5,1.12,21)
    p:box(x+2,neck,55,x+14,head,65,steel)
    p:front(x+2,x+14,neck,head,65.05,x+2,11,12,3,1.12,21)
    -- Keep the square bezel and its one-pixel outline across the fold.
    p:box(x,head,59,x+16,cap,65,ink)
    p:top(x,x+16,59,65,cap+.05,x,-3,16,4,1.02,21)
    p:front(x,x+16,head,cap,65.06,x,1,16,10,1.12,21)

    -- Carry the coral divider into the back of the display. The narrow
    -- silver rail rises above its two shoulders.
    p:case(x+.5,0,30,x+15.5,cap-3,60,1,red,coral)
    p:case(x+5,cap-3,30,x+11,cap+3,59,1,ink,steel)
    p:top(x+6,x+10,31,58,cap+3.05,x+6,-28,4,25,1.02,21)
end
local function securityGate(p)
    local h=22/Mesh.indoorRise
    p:box(3,0,15,29,h,16.68,ink)
    p:front(3,29,0,h,16.77,3,9,26,22)
    for _,x in ipairs({2,28}) do p:box(x,0,15,x+2,h,17,metal) end
end

-- The monitor covers both wall courses. The tray starts one course
-- lower and finishes on a blocked floor cell. Set the same wall plane
-- for either assembly so the wall cannot swallow the back of the tray.
function C.fit(m,g,obj,fill)
    local upper,lower,floor=unpack(obj.wallpaper)
    local z=obj.top-(floor and 1 or 0)
    for i=obj.left,obj.left+obj.w-1 do
        local head=g:at(i,z)
        if head then head.fixtureRow=z+1 end
        if not floor then g.panel[g.key(i,z)]=upper end
        g.panel[g.key(i,z+1)]=lower
    end
    if floor then fill(obj.left,obj.z,obj.w,1,floor) end
    C.populate(m,g,obj.x,obj.z)
end

function C.populate(m,g,x,z)
    local match=Catalogue.anchor(g,x,z)
    if not match then return end
    -- The venue has already laid clean floor under the gate. Restore
    -- each carving on its plinth without repainting the wall above it.
    if match.root=="gym_statue" then
        return module("exhibits").statue(P.at(m,g,x,z,match.left,match.top))
    end
    if match.owner~="clinic.lua" then return end
    local key=match.key
    if key=="healing_unit" then
        unit(P.at(m,g,x,z-2))
    elseif key=="healing_monitor" then
        monitor(P.at(m,g,x,z))
    elseif key=="reception" then
        reception(P.at(m,g,match.left,z-3))
    elseif key=="clinic_pc" or key=="club_pc" then
        local wall=key=="clinic_pc"
        F.terminal(P.at(m,g,x,wall and z-1 or z-.90,x,z-1))
    elseif key=="clinic_shelf" then
        Models.draw(m,g,match)
    elseif key=="clinic_poster" then
        F.regionMap(P.at(m,g,x,z))
    elseif key=="clinic_plant" or key=="club_plant" then
        local row=key=="clinic_plant" and P.wallRow(g,x,z-1,1) or z
        F.plant(P.at(m,g,x,row,x,z),8,8,.95)
    elseif key=="clinic_stool" or key=="clinic_stool_alt" then
        F.stool(P.at(m,g,x,z),key=="clinic_stool_alt")
    elseif key=="clinic_table" then
        F.table(P.at(m,g,x,z))
    elseif key=="escalator_up" or key=="escalator_down" then
        F.escalator(P.at(m,g,x,z),key=="escalator_down")
    elseif key=="network_machine" then
        station(P.at(m,g,x,z))
    elseif key=="club_door" then
        local p=P.at(m,g,x,z)
        p:box(.14,0,15.66,15.86,26.4,16.65,ink)
        p:front(1,15,.08,25.7,16.71,1,9,14,22,1.07,6)
    elseif key=="club_partition" then
        P.at(m,g,x,z):shape(unpack(partitions[match.art[4]]))
    elseif key=="club_desk" or key=="club_return" then
        linkDesk(P.at(m,g,x,z-3,x,z),match.w,false)
    elseif key=="club_terminal" then
        local p=P.at(m,g,x,z-3,x,z)
        linkDesk(p,2,true)
    elseif key=="clinic_gate" then
        securityGate(P.at(m,g,x+.5,z+.02,x+.5,z))
    elseif key=="gate_left" or key=="gate_right" then
        local p=P.at(m,g,x,z)
        local d,plinth,h=4/depth,1/rise,10/rise
        local zFront=14.76
        local zBack=zFront-d
        local topY=plinth+h
        p:box(1,0,zBack,15,plinth,zFront,ink)
        P.at(m,g,x,z,x,z,plinth/16):foldedBox(1,zBack,14,d,h,1,0,4,14,steel)
        p:box(1.1,topY,zBack,14.9,topY+16/rise,zBack+1.4,steel)
        p:front(1,15,topY,topY+16/rise,zBack+1.45,1,-16,14,16)
    elseif key=="gate_counter" then
        gateCounter(P.at(m,g,x-1,z))
    end
end
return C
