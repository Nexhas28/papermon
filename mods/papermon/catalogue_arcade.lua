local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local A={}

-- White-bordered metal stools used both at the games and at café tables.
function A.stool(p)
    local g=G.new(p,11)
    local ink,grey,metal=pixel(0,5),pixel(1,9),pixel(1,6)
    for _,x in ipairs({0,9}) do
        for _,d in ipairs({0,3.08}) do
            g:box(x,x+3,0,1,d,d+1.65,ink)
            g:box(x,x+3,1,3,d,d+1.65,grey,d==0 and {x,8,3,2} or grey)
        end
    end
    local function course(y,s,t,d,w)
        return {g:point(w,y,d),g:point(12-w,y,d),g:point(12-s,y,d-w+s),g:point(12-s,y,t),
            g:point(s,y,t),g:point(s,y,d-w+s)}
    end
    local top=course(5,0,0,6,1.21)
    local rim=course(5.15,.88,.84,4.95,1.31)
    local base=course(3,0,0,6,1.21)
    local seat={1,1,10,5}
    local front={0,1,12,7}
    g:cap(rim,seat)
    g:join(rim,top,{ink,ink,front,front,front,ink})
    g:join(top,base,{metal,grey,metal,front,metal,grey})
    g:cap(base,ink,true)
end

-- Two overlapping cans to the left of the baize and one at the right.
local function can(g,x,r)
    local d=16-r-7
    local function ring(y,w,t)
        local m,z=x+2.5,d+1.54
        return {g:point(m-w*.54,y,z+t),g:point(m+w*.54,y,z+t),
            g:point(m+w,y,z+t*.42),g:point(m+w,y,z-t*.42),
            g:point(m+w*.54,y,z-t),g:point(m-w*.54,y,z-t),
            g:point(m-w,y,z-t*.42),g:point(m-w,y,z+t*.42)}
    end
    local art={x,r,5,7}
    local lid=ring(11.04,2.08,1.31)
    local rim=ring(10.85,2.43,1.54)
    local body=ring(10.15,2.43,1.54)
    local heel=ring(7.43,2.46,1.51)
    local base=ring(7,2.43,r==2 and 1.99 or 1.51)
    local ink,blue=pixel(0,0),pixel(3,9)
    g:cap(lid,art)
    g:join(lid,rim,art)
    g:join(rim,body,art)
    g:join(body,heel,{blue,blue,art,art,art,art,art,blue})
    g:join(heel,base,art)
    g:cap(base,ink,true)
end

function A.table(p)
    local g=G.new(p,23)
    local ink,metal,grey,blue=pixel(0,0),pixel(1,16),pixel(6,18),pixel(12,5)
    for _,d in ipairs({0,13.43}) do
        for _,x in ipairs({3,25}) do
            g:box(x,x+4,0,1,d,d+2.57,ink)
            g:box(x,x+4,1,5,d,d+2.57,metal,d==0 and {x,18,4,4} or metal,ink,grey)
        end
        local function brace(l,r,y,t,far,c)
            local a={g:point(l,5,t),g:point(r,5,t),g:point(l==7 and l or r,y,t)}
            local b={g:point(l,5,far),g:point(r,5,far),g:point(l==7 and l or r,y,far)}
            g:cap(a,c)
            g:join(a,b,ink)
            g:cap(b,grey,true)
        end
        brace(7,13,2,d,d+1.85,ink)
        brace(19,25,2,d,d+1.85,ink)
        brace(7,11,3,d-.24,d,grey)
        brace(21,25,3,d-.24,d,grey)
    end
    g:box(0,32,5,6,0,16,ink)
    g:box(0,32,6,6.79,0,16,metal,{0,16,32,1})
    for _,y in ipairs({0,14}) do
        g:box(0,32,6.79,7,14-y,16-y,ink,nil,{0,y,32,2})
    end
    for _,x in ipairs({0,30}) do g:box(x,x+2,6.79,7,2,14,ink,nil,{x,2,2,12}) end
    g:box(2,30,6.79,7,2,14,blue)
    local trim=pixel(2,2)
    for _,x in ipairs({2,28,29}) do
        g:box(x,x+1,7,7.03,12,14,trim)
        g:box(x,x+1,7,7.03,2,4,trim)
    end
    g:box(3,4,7,7.03,13,14,trim)
    g:box(3,4,7,7.03,2,3,trim)
    can(g,3,2)
    can(g,2,6)
    can(g,24,4)
end

-- Octagonal café table. The two bands below the top follow its mitres.
-- The small crescent visible at the bottom is the foot of the pedestal.
function A.cafe(p)
    local g=G.new(p,28)
    local ink,pink,ivory,red=pixel(7,0),pixel(8,3),pixel(10,1),pixel(30,8)
    local function course(y,s,t,d,w)
        return {g:point(w,y,d),g:point(32-w,y,d),g:point(32-s,y,d-w+s),g:point(32-s,y,t+w-s),
            g:point(29.92,y,t+w-2.08),g:point(32-w,y,t),g:point(w,y,t),g:point(2.08,y,t+w-2.08),
            g:point(s,y,t+w-s),g:point(s,y,d-w+s)}
    end
    local rim=course(7,0,0,21,7.19)
    local line=course(7.08,1,.1,19.92,7.19)
    local top=course(7.12,2,.17,18.88,7.19)
    g:cap(top,pink)
    local corners={0,7,32,10}
    g:join(top,line,{ivory,red,red,corners,pink,pink,pink,corners,ivory,ivory})
    g:join(line,rim,{ink,ink,ink,corners,pink,pink,pink,corners,ink,ink})
    local lip,band,base=course(6,0,0,21,7.19),course(5,0,0,21,7.19),course(4,0,0,21,7.19)
    g:join(rim,lip,{ink,ink,ink,corners,ink,ink,ink,corners,ink,ink})
    g:join(lip,band,{pink,red,red,corners,red,{7,22,18,1},pink,corners,pink,pink})
    g:join(band,base,ink)
    g:cap(base,red,true)
    local function foot(y,k)
        local pts={}
        for _,q in ipairs({{-3,0},{3,0},{6,1},{7,2},{8,3},{9,6.6},{9,14},{8,18},
            {7.13,18.71},{6.04,19.73},{3.17,20.27},{2.98,21},{-2.98,21},{-3.17,20.27},
            {-6.04,19.73},{-7.13,18.71},{-8,18},{-9,14},{-9,6.6},{-8,3},{-7,2},{-6,1}}) do
            pts[#pts+1]=g:point(16+k*q[1],y,10.5+k*(10.5-q[2]))
        end
        return pts
    end
    local edge,flare,neck,support=foot(0,1),foot(.48,.97),foot(2.4,.51),foot(4,.51)
    local function palette()
        local a,b,c,d={8,24,16,1},{9,24,14,2},{10,24,12,3},{13,24,6,4}
        return {pink,red,red,red,red,red,red,a,b,c,c,d,c,c,b,a,pink,pink,pink,pink,pink,pink}
    end
    g:cap(support,pink)
    g:join(support,neck,pink)
    g:join(neck,flare,palette())
    g:join(flare,edge,palette())
    g:cap(edge,ink,true)
end

function A.vending(p)
    local g=G.new(p,32)
    local ink,pink,red=pixel(3,0),pixel(3,2),pixel(2,8)
    local function course(y,d)
        d=d or 0
        return {g:point(1.2,y,7),g:point(14.8,y,7),g:point(16,y,6),
            g:point(16,y,d),g:point(0,y,d),g:point(0,y,6)}
    end
    local rim,hem=course(25),course(24)
    g:cap({rim[1],rim[2],rim[3],rim[6]},ink)
    g:cap({rim[6],rim[3],rim[4],rim[5]},{0,1,16,6})
    g:join(rim,hem,{ink,red,red,ink,red,red})
    g:cap(hem,ink,true)
    g:box(1,15,0,1,0,6.8,ink)
    local upper,base=course(24,1.42),course(1,1.42)
    g:cap(upper,red)
    g:join(upper,base,red)
    g:cap(base,red,true)
    for _,x in ipairs({0,14}) do g:box(x,x+2,1,24,0,1.42,red,{x,8,2,23}) end
    g:box(2,14,23,24,0,1.42,red)
    -- Three recessed windows of different widths in the black bezel.
    for _,y in ipairs({17,22}) do g:box(2,14,y,y==17 and 19 or 23,0,1.42,ink) end
    for _,x in ipairs({2,5,10,13}) do g:box(x,x+1,19,22,0,1.42,ink) end
    for _,x in ipairs({3,6,11}) do
        local w=x==6 and 4 or 2
        g:box(x,x+w,19,22,.31,1.42,pink,{x,10,w,3})
    end
    -- Recessed coin panel and the two selectors alongside it.
    g:box(2,14,12,17,.08,1.42,pink,{2,15,12,5})
    g:box(3,6,15,16,-.28,.08,ink)
    for _,x in ipairs({3,5}) do g:box(x,x+1,14,15,-.28,.08,ink) end
    g:box(8,13,13,16,-.14,.08,ink)
    g:box(9,10,14,15,-.37,-.14,pink)
    g:box(11,12,14,15,-.37,-.14,red)
    -- The striped motif is carried only by the lower front insert.
    g:box(2,14,1,2,.08,1.42,pink)
    for _,x in ipairs({2,13}) do g:box(x,x+1,2,12,.08,1.42,pink) end
    g:box(3,13,2,12,.37,1.42,ink,{3,20,10,10})
end

-- One pair of outward-facing machines per row of stools. Split the bevel
-- at both pixel steps of the back corners so no part of the unpainted
-- floor is available to the sloping facets of the cover.
local function lid(g,x,d,colour,ink)
    local function course(z)
        local function pt(u,v) return g:point(x+u,v,z) end
        return {pt(0,13.8),pt(1.09,14.89),pt(2.2,16),pt(13.8,16),pt(14.91,14.89),
            pt(16,13.8),pt(16,13),pt(0,13)}
    end
    local roof={x+2,0,12,100}
    local shoulder={x+1,1,14,100}
    local side={x,2,16,104}
    local a,b=course(d),course(d+16)
    g:fan(a,g:point(x+8,14.4,d),d==0 and side or colour)
    g:join(a,b,{side,shoulder,roof,shoulder,side,side,ink,side})
    g:fan(b,g:point(x+8,14.4,d+16),colour,true)
    -- Separate access plate and the two dark fasteners in each lid.
    local u=x==0 and 8 or 18.21
    local i=x==0 and 12 or 19
    local t=82-d
    g:box(u,u+5.79,16,16.18,d+.88,d+13.82,colour,nil,{math.floor(u),t,6,13})
    for _,v in ipairs({d+2.35,d+13.35}) do
        g:box(i+.08,i+.92,16.18,16.34,v-.42,v+.42,ink)
    end
end

local function player(g,x,d,colour,shade,ink)
    -- Only the upper rim and end plate are seen in the map. Carry the
    -- colour scheme of this half down to its own player-facing console.
    local function box(l,h,y,Y,t,b,c)
        if x~=0 then l,h=32-h,32-l end
        g:box(l,h,y,Y,d+t,d+b,c)
    end
    local light=pixel(4,4)
    box(0,1.3,6,13,d==0 and 1 or 0,1.5,colour)
    box(0,1.3,6,13,14.5,16,colour)
    box(0,1.3,6,7.63,1.5,14.5,colour)
    box(0,1.3,12,13,1.5,14.5,shade)
    box(.43,1.3,7.63,12,1.5,14.5,ink)
    for i=0,2 do
        local k=2.8+3.68*i
        box(.2,.43,8.52,11.22,k,k+2.96,light)
        box(.02,.2,9.43,10.31,k+.81,k+2.15,shade)
    end
end

local function endcap(g,x,colour,ink)
    local l,h=x,x+16
    local u=x==0 and 10 or 18
    g:box(l,u,6,13,0,1,colour,{l,99,u-l,7})
    g:box(u+3,h,6,13,0,1,colour,{u+3,99,h-u-3,7})
    for y=6,12 do
        local vent=y>6 and y%2==0
        g:box(u,u+3,y,y+1,vent and .38 or 0,1,vent and ink or colour,{u,111-y,3,1})
    end
end

function A.machines(p)
    local g=G.new(p,112)
    local ink=pixel(3,0)
    for _,x in ipairs({0,16}) do
        local colour,shade=pixel(x+6,100),pixel(x+6,107)
        local l,h=x==0 and 1 or 16,x==0 and 16 or 31
        g:box(l,h,0,1,0,96,ink)
        g:box(l,h,1,4,0,96,colour,{l,108,h-l,3})
        g:box(l,h,4,5,0,96,shade,{l,107,h-l,1})
        g:box(l,h,5,6,0,96,ink)
        endcap(g,x,colour,ink)
        g:box(x==0 and 1.3 or 16,x==0 and 16 or 30.7,6,13,1,96,colour)
        for d=0,80,16 do
            lid(g,x,d,colour,ink)
            player(g,x,d,colour,shade,ink)
        end
    end
end

local planter=module("catalogue_planter")

-- A rounded crown with two smaller side shoots. Coordinates around the
-- widest ring follow the projected edge. Each layer then recedes around
-- the trunk, giving a rounded volume in profile as well as from above.
local function leaves(g,outline,paint,depth,radius)
    local shade,light=pixel(3,10),pixel(6,1)
    local n=#outline/2
    local x,r=0,0
    for i=1,#outline,2 do x,r=x+outline[i]/n,r+outline[i+1]/n end
    local function point(u,v,w)
        local d=depth-.56*(v-r)+radius*w
        return g:point(u,31-v-d,d)
    end
    local function ring(k,w)
        local pts={}
        for i=1,#outline,2 do
            local spread=k*(1+.013*math.sin(1.33*i)*w)
            pts[#pts+1]=point(x+(outline[i]-x)*spread,r+(outline[i+1]-r)*spread,w)
        end
        return pts
    end
    local front,lip,middle,back=ring(.47,-.88),ring(.83,-.56),ring(1,0),ring(.78,.67)
    local colours={}
    for i=1,n do colours[i]=i%4==1 and shade or light end
    g:fan(front,point(x,r,-1.03),paint.core)
    g:join(front,lip,paint)
    if paint.rim then
        local edge=ring(.898,-.411)
        g:join(lip,edge,paint)
        g:join(edge,middle,paint.rim)
    else
        g:join(lip,middle,paint)
    end
    g:join(middle,back,colours)
    for i=1,n do colours[i]=i%3==0 and light or shade end
    local heel=ring(.38,.94)
    g:join(back,heel,colours)
    g:fan(heel,point(x,r,1),shade,true)
end

function A.plant(p)
    local g=G.new(p,31)
    local dark,wood,ink=pixel(3,23),pixel(4,23),pixel(5,30)
    planter(g,1,dark,wood)
    local function bark(y,w)
        return {g:point(8-w*.57,y,3.2+w*.71),g:point(8+w*.57,y,3.2+w*.71),
            g:point(8+w,y,3.2),g:point(8+w*.57,y,3.2-w*.71),
            g:point(8-w*.57,y,3.2-w*.71),g:point(8-w,y,3.2)}
    end
    local top,waist,root=bark(18.9,1.91),bark(8.43,1.94),bark(6.1,2.1)
    local stem={6,14,4,10}
    g:cap(top,ink)
    g:join(top,waist,{dark,ink,stem,stem,stem,wood})
    g:join(waist,root,{dark,ink,stem,stem,stem,wood})
    g:cap(root,ink,true)
    local a,b,c,d,e={5,0,6,14},{3,1,10,13},{2,2,12,12},{1,3,14,8},{0,5,16,4}
    leaves(g,{5.57,0,10.33,0,13.19,1.41,14.9,3.26,16,5.56,16,8.35,14.84,10.47,
        12.21,12.29,9.25,14.7,6,14.6,2.5,11.98,1,9.89,0,8.14,0,5.6,1,3.48,2.94,1.23},
        {a,b,d,d,e,d,c,c,{3,3,10,12},c,d,d,e,d,d,b,core={2,3,12,8},
            rim={ink,ink,ink,ink,ink,ink,c,c,{3,3,10,12},c,ink,ink,ink,ink,ink,ink}},3.51,4.13)
    local l,f={1,12,6,3},{3,12,4,5}
    leaves(g,{2,11.57,5,11.57,7,13,7,16.98,3.15,16.98,1,14.7,1,12.26},
        {l,l,f,f,{2,12,5,4},l,l,core=l},1.24,1.73)
    local r,t={8,9,7,5},{8,10,5,6}
    leaves(g,{10.1,9.42,13.2,9.42,15,11.31,14.89,13.33,12.95,16,9,16,8.26,13.56},
        {r,r,r,{8,9,6,6},t,t,r,core=r,rim={r,r,r,ink,t,t,r}},.96,2.05)
end

return A
