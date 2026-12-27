local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local C={}

-- A horizontal bed, measured in projected rows. The level tray is
-- six rows above the floor. The front runner follows the cut corners.
local function chassis(g,ink,slate)
    for _,edge in ipairs({{0,3,3},{3,4,1},{4,28,0},{28,29,1},{29,32,3}}) do
        local x,X,d=unpack(edge)
        g:box(x,X,0,1,d,24,ink,{x,31-d,X-x,1})
        g:box(x,X,1,4,d,24,slate,{x,28-d,X-x,3},ink)
    end
    for _,x in ipairs({0,29}) do
        g:box(x,x+3,4,6,3,16,slate,{x,23,3,2},{x,10,3,13})
        g:box(x,x+3,4,6,16,24,slate)
    end
    for _,x in ipairs({3,25}) do
        g:box(x,x+4,4,6,3,16,ink,nil,{x,10,4,13})
    end
    g:box(7,25,4,6,3,15,ink)
    g:box(7,25,4,6,15,16,ink,nil,{7,10,18,1})
    g:box(3,29,4,6,16,24,ink)
    -- The front fascia of the pad slopes down to a four-row-high toe.
    for _,pair in ipairs({{3,4},{4,12},{12,20},{20,28},{28,29}}) do
        local x,X=unpack(pair)
        local d=(x==3 or x==28) and 1 or 0
        local function row(y,D)
            return {g:point(x,y,D),g:point(X,y,D),g:point(X,4,D),g:point(x,4,D)}
        end
        local art={x,23,X-x,5}
        local near=row(4.29,d)
        local crest=row(x==12 and 6.37 or 5.86,1.15)
        local rear=row(6,3)
        g:cap(near,art)
        g:join(near,crest,{art,ink,ink,ink})
        g:join(crest,rear,{art,ink,ink,ink})
        g:cap(rear,slate,true)
    end
end

-- Sweep the bright rails upward out of the side mouldings. A real gap
-- separates the two catches on each side of the flat treatment surface.
local function rail(g,x,ink,steel)
    local function rib(d,y)
        return {g:point(x+1,y,d),g:point(x+5,y,d),g:point(x+6,y-.24,d),
            g:point(x+6,6,d),g:point(x,6,d),g:point(x,y-.24,d)}
    end
    local art={x,9,6,16}
    local face={art,art,art,ink,art,art}
    local front=rib(3.41,6.43)
    g:cap(front,art)
    for _,v in ipairs({{4.83,7.2},{6.58,7.76},{12.73,7.76},{15.39,6.63}}) do
        local a=rib(v[1],v[2])
        g:join(front,a,face)
        front=a
    end
    g:cap(front,steel,true)
    local clip=x==1 and 7 or 24
    for _,r in ipairs({12,20}) do
        g:box(clip,clip+1,6,6.55,23.45-r,25.45-r,steel,ink,{clip,r,1,2})
    end
end

function C.bed(p)
    local g=G.new(p,32)
    local ink,slate,steel=pixel(10,12),pixel(1,0),pixel(4,10)
    chassis(g,ink,slate)
    rail(g,1,ink,steel)
    rail(g,25,ink,steel)
    -- Raised back bank with two end housings and an inset green scale.
    for _,x in ipairs({0,24}) do
        g:box(x,x+8,6,8,21,24,slate,{x,3,8,2},{x,0,8,3})
        g:box(x,x+8,6,7.32,18,21,ink,nil,{x,3.68,8,3})
        g:box(x,x+8,6,6.87,16,18,slate,{x,9,8,1},{x,7,8,2})
    end
    for _,x in ipairs({3,5,7,24,26,28}) do
        g:box(x,x+1,7.32,7.55,19.5,20.78,slate,{x,5,1,1},{x,3.67,1,1.28})
    end
    g:box(8,24,6,8,22,24,ink,nil,{8,0,16,2})
    g:profile({8,6.94,24,6.94,24,6,8,6},18.06,22,ink,{{8,2,16,5},ink,ink,ink},ink,
        {8,8,24,8,24,6,8,6})
    g:box(8,24,6,6.54,16,18.06,ink,{8,9,16,1},{8,7,16,2})
end

-- Blue terminal beside the bed. The pale left panel and the right-hand
-- switch bank sit on a shallow console below a deep CRT.
function C.terminal(p)
    local g=G.new(p,31)
    local ink,blue,metal,grey=pixel(0,0),pixel(1,8),pixel(1,20),pixel(7,26)
    g:box(0,15,0,1,0,16,ink,{0,30,15,1})
    g:box(0,16,1,5,0,16,metal,{0,26,16,4})
    g:box(0,16,5,6,0,16,ink,{0,25,16,1})
    g:box(0,16,6,6.65,0,9,metal,{0,24,16,1})
    g:box(0,3,6.65,7,0,8,ink,nil,{0,16,3,8})
    g:box(3,8,6.65,7.17,.83,7,grey,nil,{3,17,5,6})
    g:box(3,8,6.65,7,0,.83,ink,nil,{3,23,5,1})
    g:box(3,8,6.65,7,7,8,ink)
    g:box(8,16,6.65,7,0,8,metal,nil,{8,16,8,8})
    for _,x in ipairs({11,13}) do
        for _,d in ipairs({2,4,6}) do
            g:box(x,x+1,7,7.22,d,d+.85,grey,nil,{x,23-d,1,1})
        end
    end
    g:box(0,16,6.65,7,8,9,ink)
    g:box(0,16,6,8,9,16,blue,{0,14,16,2},ink)
    g:screen(2,14,6,14,9,11,{2,6,12,8},blue)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,8,16,9,11,blue,{x,6,2,8})
    end
    g:box(0,16,16,17,9,11,blue,{0,5,16,1},{0,3,16,2})
    g:profile({0,17,16,17,16,8,0,8},11,15,blue,{{0,0,16,3},blue,blue,blue},blue,
        {0,16,16,16,16,8,0,8})
    g:box(2,14,8,15.2,15,16,blue,nil,ink)
end

function C.computer(p)
    local g=G.new(p,24)
    local ink,slate,metal=pixel(0,0),pixel(1,20),pixel(3,4)
    g:box(0,16,0,1,0,14,ink)
    for _,x in ipairs({0,11}) do
        g:box(x,x+5,1,4,0,14,slate,{x,20,5,3})
    end
    g:box(5,11,1,4,.27,14,ink,{5,20,6,3})
    g:box(0,16,4,5,0,14,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,5,5.63,0,11.37,slate,{x,18,2,1},{x,7,2,11})
        g:profile({x,5.63,x+2,5.63,x+2,5,x,5},11.37,14,ink,ink,slate,
            {x,10,x+2,10,x+2,5,x,5})
    end
    g:box(2,14,5,5.42,0,5.6,ink,{2,18,12,1})
    g:box(2,14,5.42,6,0,4,ink,{2,18,12,1},{2,14,12,4})
    for _,d in ipairs({0,1,2}) do
        g:box(3,13,6,6.21,d,d+.85,slate,nil,{3,17-d,10,1})
    end
    g:box(2,14,5.42,5.78,4,5.6,metal,nil,{2,13,12,1})
    g:box(2,14,5,7.4,5.6,14,slate,{2,11,12,3},ink)
    g:screen(2,14,4,11,5.6,7.6,metal,slate,{2,2,12,2})
    g:profile({2,14.4,14,14.4,14,7.4,2,7.4},7.6,12.6,slate,{{2,0,12,2},slate,slate,slate},slate,
        {2,11.4,14,11.4,14,7.4,2,7.4})
    g:profile({2,11.4,14,11.4,14,7.4,2,7.4},12.6,14,slate,slate,slate,
        {2,9.78,14,9.78,14,7.4,2,7.4})
end

-- Short angled link terminal. The bottom is cut back in two stages.
function C.link(p)
    local g=G.new(p,14)
    local ink,blue=pixel(0,4),pixel(1,9)
    local function pt(x,r,d) return g:point(x,14-r-d,d) end
    local roof={pt(3.79,0,7),pt(5.68,0,7),pt(8,1.56,5.51),pt(10,2.38,4.52),
        pt(11.98,4.11,4.1),pt(11.98,5.06,2.97),pt(11,5.64,2.48),
        pt(8,7,0),pt(0,4,3),pt(1,3.54,3.46),pt(2,2.43,4.57),pt(3,1.19,5.81)}
    local base={g:point(3.79,0,7),g:point(5.68,0,7),g:point(8,0,6.35),g:point(10,0,5.71),
        g:point(11.98,0,4.84),g:point(11.98,0,4.78),g:point(11,0,3.6),
        g:point(8,0,0),g:point(0,0,3),g:point(1,0,3.46),g:point(2,0,4.57),g:point(3,0,5.81)}
    local peak=pt(5,3.82,3.72)
    local a,b,c={3,0,3,12},{3,1,5,10},{2,2,8,8}
    local d,e,f={1,3,10,7},{0,4,12,6},{0,4,11,7}
    for i,art in ipairs({a,b,c,d,e,e,e,d,d,d,c,a}) do g:triangle(peak,roof[i],roof[i%#roof+1],art) end
    local side={blue,blue,blue,blue,e,false,false,false,false,blue,blue,blue}
    for i,paint in ipairs(side) do
        if paint then
            local j=i%#roof+1
            g:triangle(base[i],base[j],roof[j],paint)
            g:triangle(base[i],roof[j],roof[i],paint)
        end
    end
    local function rect(x,X,y,Y,h)
        local function corner(u,v) return g:point(u,v,3-.375*u+h) end
        return {corner(x,Y),corner(X,Y),corner(X,y),corner(x,y)}
    end
    local bezel=rect(1.95,7,2.29,6.14,0)
    local glass=rect(2.28,6.69,2.63,5.72,.24)
    local ankle,toe=g:point(0,.8,3),g:point(8,.38,0)
    local rim={roof[9],roof[8],toe,ankle}
    g:join(bezel,rim,{f,{5,4,3,10},{1,6,8,6},f})
    g:join(glass,bezel,{2,5,6,6})
    g:cap(glass,{2,4,6,8})
    local heel=g:point(11,1.06,3.6)
    g:triangle(base[6],base[7],heel,ink)
    g:triangle(base[6],heel,roof[7],ink)
    g:triangle(base[6],roof[7],roof[6],ink)
    g:triangle(base[9],base[10],ankle,blue)
    g:triangle(base[10],roof[10],ankle,blue)
    g:triangle(roof[10],roof[9],ankle,blue)
    local sideArt={8,3,3,8}
    local corner=pt(8.82,11.56,.84)
    g:triangle(heel,toe,corner,ink)
    g:triangle(heel,corner,roof[8],sideArt)
    g:triangle(corner,toe,roof[8],sideArt)
    g:triangle(heel,roof[8],roof[7],sideArt)
    g:triangle(base[7],base[8],toe,ink)
    g:triangle(base[7],toe,heel,ink)
    local edge=g:point(6,0,0)
    g:triangle(ankle,toe,edge,ink)
    g:triangle(ankle,edge,base[9],ink)
    g:triangle(toe,base[8],edge,ink)
    table.insert(base,9,edge)
    g:fan(base,g:point(6,0,4),ink,true)
end

-- Rounded yellow cushion with a centre tuft and stepped feet.
function C.seat(p)
    local g=G.new(p,16)
    local ink,orange=pixel(2,0),pixel(1,8)
    local function course(y,s,t,d,w)
        return {g:point(w,y,d),g:point(16-w,y,d),g:point(16-s,y,d-w+s),g:point(16-s,y,t+w-s),
            g:point(16-w,y,t),g:point(w,y,t),g:point(s,y,t+w-s),g:point(s,y,d-w+s)}
    end
    local crown=course(6.32,1,1,8.64,2)
    local rim=course(6,0,0,10,2.1)
    local welt=course(4,0,0,10,1.08)
    local seat=course(2,0,0,9.5,.51)
    local fabric={1,1,14,12}
    local hem={0,2,16,12}
    g:fan(crown,g:point(8,6.17,5),fabric)
    g:join(crown,rim,{ink,fabric,hem,hem,hem,hem,hem,fabric})
    g:join(rim,welt,{orange,ink,orange,hem,hem,hem,orange,ink})
    g:join(welt,seat,{ink,orange,orange,hem,hem,hem,orange,orange})
    g:cap(seat,ink,true)
    g:box(1,15,1,2,0,9,orange,{1,14,14,1})
    for _,x in ipairs({2,11}) do
        for _,d in ipairs({0,6.5}) do g:box(x,x+3,0,1,d,d+2.35,ink) end
    end
end

-- Keep the three separate round fittings on the countertop. Their
-- bright centres belong to the caps, with dark trim around the base.
function C.counter(p)
    local g=G.new(p,16)
    local ink,blue,cream=pixel(0,0),pixel(0,8),pixel(0,4)
    g:box(0,80,0,1,0,10,ink)
    g:box(0,80,1,5,0,10,blue)
    g:box(0,80,5,6,0,2,ink,nil,{0,8,80,2})
    g:box(0,80,5,6,2,8,cream,nil,nil,nil,ink)
    g:box(0,80,5,6,8,10,ink,nil,{0,0,80,2})
    for _,x in ipairs({33,41,73}) do
        local function round(y,t,d)
            local a=x+3.5
            return {g:point(a-t*.46,y,4.7+d),g:point(a+t*.46,y,4.7+d),
                g:point(a+t,y,4.7+d*.37),g:point(a+t,y,4.7-d*.37),
                g:point(a+t*.46,y,4.7-d),g:point(a-t*.46,y,4.7-d),
                g:point(a-t,y,4.7-d*.37),g:point(a-t,y,4.7+d*.37)}
        end
        local art={x,2,7,6}
        local foot,body,cap=round(6,3.54,2.73),round(7.11,3.64,2.26),round(8.27,1.62,1.09)
        g:cap(cap,art)
        g:join(cap,body,art)
        g:join(body,foot,art)
        g:cap(foot,ink,true)
    end
end

-- Escalator in side elevation. The two diagonal stripes run on separate
-- rails. The four pale patches between them sit on level treads.
function C.stairs(p)
    local g=G.new(p,16)
    local ink=pixel(0,0)
    local function height(x) return math.min(8,9-.5*x) end
    local function handrail(l,r,d,t,art)
        local a,b=height(l),height(r)
        g:profile({l,a,r,b,r,0,l,0},d,t,art,{art,ink,ink,ink},ink)
    end
    handrail(0,2,0,1.32,{0,6,2,10})
    handrail(2,16,0,1.32,{2,7,14,9})
    -- The upper boundary advances two pixels per row. Split the rear
    -- handrail at the mask steps so it cannot pick up the wall behind it.
    handrail(0,2,6.68,8,{0,0,2,9})
    handrail(2,3,6.68,8,{2,0,1,9})
    for x=3,15,2 do
        local r=(x-1)/2
        handrail(x,math.min(16,x+2),6.68,8,{x,r,math.min(16-x,2),10-r})
    end
    -- Continue the red trim along the outside of the far rail without
    -- painting a second set of treads on its back.
    local stripe=pixel(1,1)
    g:profile({0,7.77,2,7.77,2,7,0,7},8,8.15,ink,stripe,stripe)
    g:profile({2,7.77,16,.77,16,0,2,7},8,8.15,ink,stripe,stripe)
    for i,y in ipairs({6,4,2,1}) do
        local x=(i-1)*4
        g:box(x,x+4,0,y,1.32,6.68,ink,nil,{x,9.32-y,4,5.36})
    end
end

-- The two wall signs share the same chamfered frame and recessed plate.
function C.sign(p)
    local g=G.new(p,9)
    local frame=pixel(1,0)
    local function outline(k,d)
        local a,b=1.19+k,12.81-k
        return {g:point(a,9-k-d,d),g:point(b,9-k-d,d),
            g:point(14-k,7.81-k-d,d),g:point(14-k,1.19+k-d,d),
            g:point(b,k-d,d),g:point(a,k-d,d),
            g:point(k,1.19+k-d,d),g:point(k,7.81-k-d,d)}
    end
    local outer=outline(0,0)
    local inner=outline(.82,.22)
    local back=outline(.51,.68)
    back[4],back[5],back[6],back[7]=g:point(13.49,1,.68),g:point(12.49,0,.68),
        g:point(1.51,0,.68),g:point(.51,1,.68)
    local print={1,1,12,7}
    g:cap(inner,print)
    g:join(inner,outer,frame)
    g:join(outer,back,frame)
    g:cap(back,frame,true)
end

-- The small warp at the Link Club uses the same sliding door as the
-- lower centre of the capsule. Use one rebated glass panel and two
-- separate lower slats. All chart coordinates are local to the doorway.
local function door(g,x,r)
    local ink,ivory=pixel(x,r),pixel(x+1,r+1)
    g:box(x,x+16,0,15,.88,1,ink)
    g:box(x,x+16,0,1,0,.88,ink)
    g:box(x,x+16,14.72,15,0,.88,ink,{x,r+1,16,1})
    for _,i in ipairs({x,x+15}) do g:box(i,i+1,1,14.72,0,.88,ink) end
    for _,i in ipairs({x+1,x+14}) do g:box(i,i+1,1,14.72,0,.88,ivory) end
    g:box(x+2,x+14,14,14.72,0,.88,ivory)
    local function pane(t,d)
        local l,h=x+2+t,x+14-t
        return {g:point(l,14-t-d,d),g:point(h,14-t-d,d),g:point(h,7+t-d,d),g:point(l,7+t-d,d)}
    end
    local rim,glass=pane(0,0),pane(.85,.51)
    g:cap(glass,{x+3,r+3,10,5})
    g:join(glass,rim,{x+2,r+2,12,7})
    local back={g:point(x+2,14,.88),g:point(x+14,14,.88),g:point(x+14,7,.88),g:point(x+2,7,.88)}
    g:join(rim,back,ink)
    g:cap(back,ink,true)
    for _,y in ipairs({1,6}) do g:box(x+2,x+14,y,y+1,0,.88,ivory) end
    for _,y in ipairs({2,4}) do
        g:box(x+2,x+14,y,y+1,.32,.88,ink,{x+2,r+15-y,12,1})
        g:box(x+2,x+14,y+1,y+2,0,.88,ink)
    end
end
function C.door(p)
    door(G.new(p,16),0,0)
end

-- Sweep the blue cover across the cabinet. Two high glass shoulders
-- slope into the flat roof, then turn down over the front lintel.
local function canopy(g,ink,blue,pale)
    local function rib(x,y,lip)
        return {g:point(x,22.9,1),g:point(x,23,1),g:point(x,23,lip),
            g:point(x,y,32-y),g:point(x,y,48-y),g:point(x,22.9,23)}
    end
    local prev=rib(0,23.42,1.3)
    g:fan(prev,g:point(0,23.08,14),ink,true)
    for _,q in ipairs({{2,24.31,1.8,pale},{8,25,6,pale},{10,25,6,ink},{16,25,6,blue},
                        {32,25,6,ink},{38,25,6,blue},{40,25,6,ink},{46,24.31,1.8,pale},{48,23.42,1.3,pale}}) do
        local cur=rib(q[1],q[2],q[3])
        local art={0,0,48,25}
        g:join(cur,prev,{blue,art,art,art,q[4],blue})
        prev=cur
    end
    g:fan(prev,g:point(48,23.08,14),ink)
end

function C.capsule(p)
    local g=G.new(p,48)
    local ink,blue,pale,slate=pixel(0,0),pixel(14,1),pixel(2,34),pixel(18,1)
    door(g,16,32)
    -- Outer plinth wraps the cream and dark blue stripes around the base.
    for _,seg in ipairs({{0,1,ink},{1,4,blue},{4,5,ink},{5,6,pale},{6,8,blue}}) do
        local y,Y,c=unpack(seg)
        local r=48-Y
        for _,x in ipairs({0,32}) do
            g:box(x,x+16,y,Y,0,23,c,{x,r,16,Y-y},{x,r-1,16,1},c,c)
        end
        g:box(16,32,y,Y,1,23,c)
    end
    g:box(0,16,8,22.9,1,23,blue,{0,24,16,15})
    g:box(32,48,8,22.9,1,23,blue,{32,24,16,15})
    g:box(16,32,8,22.9,1,23,blue,{16,24,16,15})
    canopy(g,ink,blue,pale)
    -- Over-door indicator, divided shutter guide and three sockets.
    g:box(14,34,16,23,.64,1,ink,{14,24,20,7})
    g:box(17,31,18,22.65,.21,.64,slate,{17,25,14,5},{17,25,14,1})
    for _,x in ipairs({19,23,28}) do g:box(x,x+2,19,21,.03,.21,slate,{x,27,2,2}) end
    for _,x in ipairs({17,25}) do g:box(x,x+6,16,17,.01,.64,slate,nil,ink) end
    -- A low sloping instrument bank, with three separate keys on the
    -- right and the wider central release in front.
    local art={16,0,16,11}
    g:profile({16,25.9,32,25.9,32,25,16,25},14.1,19.86,art,{art,ink,ink,ink},slate,
        {16,28.14,32,28.14,32,25,16,25})
    for _,r in ipairs({1,3,5}) do
        local y=28.33-r*.28
        g:box(27,31.82,y-1.11,y,47-r-y,48-r-y,slate,ink,{27,r,5,1})
    end
    g:box(21,27,25,25.89,12.11,14.11,slate,nil,{21,8,6,2})
end

return C
