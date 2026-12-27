-- Native Papermon meshes for the HOUSE tileset. Each builder takes a
-- Parts origin at the front floor contact, with UVs at the trimmed cutout.
local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local H={palm=module("catalogue_palm")}

-- The radio and TV stand on the same cupboard. Its front two posts flank
-- a recessed door, with a bright catch on the left and a black strike plate.
local function cabinet(g)
    local ink,wood=pixel(0,16),pixel(1,16)
    -- Outer stiles run down to dark shoes. Shorten the top of each
    -- front post towards the inside so the TV base clears its corners.
    for _,x in ipairs({0,13}) do
        local left=x==0 and 1 or 13
        g:box(x,x+3,0,.9,0,1.55,ink)
        g:profile({x,8,x+3,8,x+3,.9,x,.9},0,1.55,{x,16,3,7},wood,wood,
            {x,6.8,x+3,6.8,x+3,.9,x,.9})
        g:box(left,left+2,6.8,8,1.55,4.45,ink)
        g:box(left,left+2,0,.9,4.45,6,ink)
        g:box(left,left+2,.9,8,4.45,6,wood,nil,nil,nil,{0,16,2,7})
    end
    g:box(1,15,2,3,1.55,4.45,ink)
    g:box(1,15,3,6.8,1.55,4.45,wood)
    g:box(3,13,2,3,0,1.55,ink)
    g:box(3,13,7,8,0,1.55,ink)
    g:box(3,13,3,7,.35,1.55,wood)
    g:box(3,13,6.8,8,1.55,4.45,wood)
    g:box(3,13,2,8,4.45,6,wood,nil,nil,nil,{6,16,6,6})
    g:box(4,6,3,5,.1,.35,ink)
    g:box(4,5,4.4,5.8,-.45,.1,pixel(4,19),nil,pixel(4,18))
end

-- The cap is chamfered in plan. Keep the aerial separate from both lid
-- materials, including the small patch that it hides at the field angle.
local function lid(g,ink,ivory)
    local function plan(y,l,r,back,corner,front)
        return {
            g:point(4.4,y,back),g:point(11.6,y,back),
            g:point(r,y,corner),g:point(r,y,front),
            g:point(14,y,front),g:point(2,y,front),
            g:point(l,y,front),g:point(l,y,corner)
        }
    end
    local rim=plan(17,1,15,4,3,0)
    local base=plan(16,1,15,4,3,0)
    local panel=plan(17.16,1.87,14.13,2.84,2,1.16)
    g:cap(panel,ivory)
    g:join(panel,rim,{ink,ink,ink,ivory,ink,ivory,ink,ink})
    g:join(rim,base,{ink,ink,ink,ink,ivory,ink,ink,ink})
    g:cap(base,ink,true)
    -- Upright short mast with an octagonal barrel and a smaller end cap.
    local function ring(y,rx,rz)
        local pts={}
        for i=0,7 do
            local angle=(i-3.5)*math.pi/4
            pts[i+1]=g:point(13.5+rx*math.sin(angle),y,2.4+rz*math.cos(angle))
        end
        return pts
    end
    local a,b,c=ring(21.22,.63,.36),ring(20.74,1.37,.45),ring(17.55,1.37,.45)
    g:cap(a,ink)
    g:join(a,b,ink)
    local d=ring(17,.7,.42)
    g:join(b,c,{ink,ink,ink,ivory,ink,ink,ink,ivory})
    g:join(c,d,ink)
    g:cap(d,ink,true)
end

-- Eight staggered perforations share a single grille. Keep the two
-- colours of the speaker cloth aligned across the lips of the recesses.
local function speaker(g,ink,ivory,steel)
    local face={1,8,6,5}
    local function frame(x,X,y,Y,d)
        return {g:point(x,Y,d),g:point(X,Y,d),g:point(X,y,d),g:point(x,y,d)}
    end
    for i=0,3 do
        local y=15.5-i
        for _,x in ipairs({1,4}) do
            local u=3.5-i%2+(x==4 and 2 or 0)
            local sheet=frame(x,x+3,y-.5,y+.5,.08)
            local rim=frame(u-.42,u+.42,y-.42,y+.42,.08)
            local hole=frame(u-.35,u+.35,y-.34,y+.34,.33)
            g:join(rim,sheet,face)
            g:join(hole,rim,ink)
            g:cap(hole,ink)
        end
    end
    for _,x in ipairs({1,4}) do
        g:cap(frame(x,x+3,11,12,.08),face)
    end
    local function perimeter(d)
        local ring={g:point(1,16,d),g:point(4,16,d)}
        for y=16,11,-1 do ring[#ring+1]=g:point(7,y,d) end
        ring[#ring+1]=g:point(4,11,d)
        for y=11,15 do ring[#ring+1]=g:point(1,y,d) end
        return ring
    end
    local back=perimeter(.68)
    local sides={ivory,ivory}
    for i=3,#back do sides[i]=steel end
    g:join(perimeter(.08),back,sides)
    g:fan(back,g:point(4,13.5,.68),steel,true)
end

function H.radio(p)
    local g=G.new(p,24)
    local ink,ivory,steel,slate=pixel(0,12),pixel(6,5),pixel(6,12),pixel(6,13)
    cabinet(g)
    g:box(0,16,8,9,0,6,slate,{0,15,16,1},ink)
    g:box(0,16,9,10,.12,4.1,ink,{0,14,16,1})
    g:box(0,16,10,11,0,4,slate,{0,13,16,1},ink)
    g:box(1,15,11,16,.68,4,steel)
    for _,x in ipairs({0,15}) do
        g:profile({x,16.3,x+1,16.3,x+1,11,x,11},0,1.7,ink,{ink,slate,ink,slate},slate)
        g:profile({x,16.3,x+1,16.3,x+1,11,x,11},1.7,4,slate,{ink,slate,ink,slate},ink,
            {x,14,x+1,14,x+1,11,x,11})
    end
    lid(g,ink,ivory)
    -- Separate perforated speaker, sunken tuning window and button strip.
    speaker(g,ink,ivory,steel)
    g:box(7,8,11,16,.1,.68,steel,{7,8,1,5},ivory)
    g:box(8,13,13.8,16,.38,.68,ink,{8,8,5,2})
    g:box(13,15,11,16,.1,.68,slate,{13,8,2,5},ink)
    g:box(8,13,11,13.8,.12,.68,steel,{8,10,5,2.7})
    for x=8,12,2 do
        g:box(x,x+1,11.31,11.92,-.32,.12,ink)
    end
end

-- Keep the dark screen surround on the bezel. The glint is part of the
-- convex glass and occurs only on the front, between columns 3 and 7.
function H.television(p)
    local g=G.new(p,24)
    local ink,blue=pixel(0,6),pixel(1,6)
    cabinet(g)
    g:box(1,15,8,9,0,6,ink)
    -- Short, wide fascia in front of a narrower, stepped CRT hood.
    g:box(0,16,18,19,0,2,blue,{0,5,16,1},{0,3,16,2},ink)
    g:box(0,16,9,10,0,2,blue,{0,14,16,1},ink,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,10,18,0,2,blue,{x,6,2,8},ink,ink)
    end
    for _,x in ipairs({4,11}) do
        g:box(x,x+1,9.28,9.9,-.21,0,ink)
    end
    local step={1.2,18,14.8,18,14.8,10,1.2,10}
    g:profile({1,18,15,18,15,10,1,10},2,5,ink,{{1,1,14,3},blue,ink,blue},ink,step)
    g:profile(step,5,7.2,ink,{ink,blue,ink,blue},blue,{2.4,16.8,13.6,16.8,13.6,11.4,2.4,11.4})
    g:box(1,15,9,10,2,5,ink)
    g:screen(2,14,6,14,0,2,ink,blue)
end

-- Two kinds of joinery recur in the shelf and table: the bevel under
-- each foot and a pair of stepped braces inside each opening.
local function stand(g,w,span)
    local ink,wood=pixel(0,25),pixel(3,25)
    for _,x in ipairs({0,w-4}) do
        local left=x==0
        local post={x,6,x+4,6,x+4,1,x,1}
        local shoe={x,1,x+4,1,x+(left and 4 or 2.85),0,x+(left and 1.15 or 0),0}
        for _,d in ipairs({0,span-3}) do
            g:profile(post,d,d+3,d==0 and {x,25,4,5} or wood,wood,wood)
            g:profile(shoe,d,d+3,ink,ink,ink)
        end
        local side=left and .45 or w-1.6
        g:box(side,side+1.15,3,6,3,span-3,wood)
        -- The exposed mitres terminate at different distances from the centre.
        local a,b=left and 4 or w-5,left and 5 or w-7
        g:box(a,a+1,1,3,0,1.3,wood,{a,28,1,2})
        g:box(b,b+2,2,3,0,1.3,ink)
        g:box(a,a+1,1,3,span-1.3,span,wood)
        g:box(b,b+2,2,3,span-1.3,span,wood)
    end
    g:box(4,w-4,3,6,0,1.3,wood,{4,25,w-8,3})
    g:box(4,w-4,3,6,span-1.3,span,wood)
end

-- Preserve the rear corner cuts. The diagonal marks on the table belong
-- to the flat top and never run down an apron or appear under the table.
local function cap(g,w,span)
    local ink,wood=pixel(1,0),pixel(4,4)
    local y=31-span
    g:box(0,w,y-1,y,0,span-1,wood,{0,span,w,1},{0,1,w,span-1},ink)
    g:box(1,w-1,y-1,y,span-1,span,wood,nil,ink,ink,ink)
end

function H.table(p)
    local g=G.new(p,31)
    stand(g,32,24)
    cap(g,32,24)
end

function H.shelf(p)
    local g=G.new(p,31)
    local ink,wood=pixel(0,8),pixel(3,8)
    stand(g,16,8)
    g:box(0,16,6,7,0,8,ink)
    g:box(2,14,7,22,7,8,wood,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,7,22,0,8,wood,{x,9,2,15})
    end
    g:box(2,14,15,16,0,7,wood,nil,ink)
    g:box(2,11,14,15,0,7,wood)
    g:box(2,11,7,8,0,7,wood,nil,ink)
    g:box(10,11,8,14,0,7,wood)
    g:box(11,14,10,11,0,7,wood,{11,20,3,1},ink)
    -- Separate volumes in two recessed bays. The dark spaces between
    -- books expose the shelf floor and the shadowed back of the case.
    local function book(x,w,row,d)
        local y=row==10 and 16 or 8
        local h=31-row-d-y
        g:box(x,x+w,y,y+h,d,d+4.5,wood,{x,row,w,h},ink)
    end
    book(3,1,10,.65)
    book(5,1,10,.85)
    book(7,1,10,.6)
    book(9,2,10,.56)
    book(12,1,10,.8)
    book(3,2,18,.75)
    book(6,1,18,.55)
    book(8,1,18,.9)
    cap(g,16,8)
end

-- Rounded upholstery above a narrow underframe. The highlight on
-- the crown is woven into the top. The piping continues around the seat.
function H.stool(p)
    local g=G.new(p,11)
    local ink,red=pixel(0,6),pixel(4,6)
    local function course(y,points)
        local ring={}
        for i=1,#points,2 do ring[#ring+1]=g:point(points[i],y,points[i+1]) end
        return ring
    end
    local crown=course(5.2,{3,4.85,9,4.85,10.05,4.28,11,3.5,11,.76,10.33,0,1.67,0,1,.76,1,3.5,1.95,4.28})
    local edge=course(5,{3.85,6,8.15,6,10.36,5,12,3.7,12,1.03,10,0,2,0,0,1.03,0,3.7,1.64,5})
    local seam=course(4,{3.85,6,8.15,6,10.36,5,12,3.7,12,1.03,10,0,2,0,0,1.03,0,3.7,1.64,5})
    local base=course(3.12,{3.4,5.8,8.6,5.8,10.6,4.7,11.7,3.8,11.7,2,9.95,0,2.05,0,.3,2,.3,3.8,1.4,4.7})
    g:cap(crown,{1,1,10,5})
    g:join(crown,edge,ink)
    g:join(edge,seam,{red,red,red,red,ink,red,ink,red,red,red})
    g:join(seam,base,ink)
    g:cap(base,ink,true)
    g:box(3,9,.92,3.12,.08,1.1,ink,{3,8,6,2})
    for _,x in ipairs({0,11}) do
        local foot=x==0 and 1 or 8
        local a,b=x==0 and 1 or 10,x==0 and 2 or 11
        g:profile({x,3.15,x+1,3.15,x+1,1,x,1},0,1.65,ink,ink,ink,
            {x+.18,3.75,x+1.18,3.75,x+1,1,x,1})
        g:profile({x,1.05,x+1,1.05,b,0,a,0},0,.83,ink,ink,ink)
        g:profile({foot,.9,foot+3,.9,foot+3,0,foot,0},0,1,ink,ink,ink,
            {foot,.38,foot+3,.38,foot+3,0,foot,0})
        g:box(a,b,0,3.44,3.7,4.9,ink)
        g:box(foot,foot+3,0,.8,3.8,4.8,ink)
    end
end

-- Short, wall-mounted fixtures sit against a closed back. The cream mat
-- stands proud of the blue print. Keep the image off the return edges.
function H.map(p)
    local g=G.new(p,12)
    local ink,cream,blue=pixel(0,0),pixel(1,1),pixel(2,2)
    g:box(0,14,0,11,.8,1,ink)
    for _,x in ipairs({0,13}) do g:box(x,x+1,0,11.2,0,.8,ink) end
    for _,y in ipairs({0,10.95}) do g:box(1,13,y,y==0 and 1 or 11.2,0,.8,ink) end
    for _,x in ipairs({1,12}) do g:box(x,x+1,1,10.95,.1,.8,cream) end
    g:box(2,12,1,2,.1,.8,cream)
    g:box(2,12,10,10.95,.1,.8,cream)
    g:box(2,12,2,10,.34,.8,blue,{2,2,10,8})
end

-- Sweep the curtain folds inwards to the tie, then release them over
-- the sill. The reflection belongs to each pane only once.
local function curtain(g,right,ink,blue)
    local x=right and 12 or 0
    local stripe={x,0,4,11}
    local function section(row,w)
        local left=right and 16-w or 0
        local function fold(t,d)
            local lift=row==0 and 11 or row==11 and .75 or 12-row-d
            return g:point(left+w*t,lift,d)
        end
        return {fold(0,.98),fold(1,.98),fold(1,.21),fold(.73,.03),fold(.5,.32),fold(.27,.03),fold(0,.21)}
    end
    local top=section(0,4)
    g:fan(top,g:point(x+2,11,.83),stripe)
    local paint={blue,ink,stripe,stripe,stripe,stripe,ink}
    for _,s in ipairs({{2.72,4},{3.5,3.2},{4.75,2.87},{5.45,2},{6.35,2.92},{7.6,3.1},{8.5,4},{11,4}}) do
        local lower=section(s[1],s[2])
        g:join(top,lower,paint)
        top=lower
    end
    g:fan(top,g:point(x+2,.75,.83),ink,true)
    local hem=right and 14 or 0
    g:box(hem,hem+2,0,.75,0,.84,ink)
end

function H.window(p)
    local g=G.new(p,12)
    local ink,blue=pixel(0,0),pixel(1,1)
    g:box(7,9,3,10.6,0,1.4,ink)
    for _,x in ipairs({2,9}) do
        g:box(x,x+5,2.1,10.6,.98,1.4,blue,{x,.42,5,8.5},{x,0,5,1})
        g:box(x,x+5,1.6,2.1,.46,1.4,ink)
    end
    curtain(g,false,ink,blue)
    curtain(g,true,ink,blue)
end

return H
