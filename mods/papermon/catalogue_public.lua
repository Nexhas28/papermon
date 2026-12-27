local _,module=...
local G,Mesh=module("catalogue_geometry"),module("mesh")
local pixel=G.pixel
local P={}

-- The two gate counters and Trade Center console share the same curved
-- base. Trim the face in plan, preserving the steps beside each flute.
local function front(g,x,d,row)
    row=row or 0
    local ink,mid,dark=pixel(4,row),pixel(12,5+row),pixel(1,8+row)
    local r=g.rows-16-d
    local function course(y)
        local function pt(u,v) return g:point(x+u,y,d+v) end
        return {pt(0,3),pt(16,3),pt(15,2.1),pt(14,1.31),pt(12.32,.68),pt(12,.32),
            pt(4,.32),pt(3.68,.68),pt(2,1.31),pt(1,2.1)}
    end
    local top,sole=course(8),course(0)
    local a,b,c,e={x,r+5,16,8},{x+1,r+5,14,9},{x+2,r+5,12,10},{x+4,r+5,8,11}
    g:fan(top,g:point(x+8,8,d+1.94),a)
    g:join(top,sole,{mid,a,b,c,c,e,c,c,b,a})
    g:fan(sole,g:point(x+8,0,d+1.94),ink,true)
    for i=5,11,2 do
        g:box(x+i,x+i+1,0,6.08,d,d+.32,dark,{x+i,r+10,1,6},ink)
    end
end

-- The two short returns stop before the walkable area. Only the tall
-- central run extends all the way to the back.
local function gate(g,x)
    local wing=16-x
    local dark,bright,green=pixel(x+1,56),pixel(x+1,2),pixel(x+8,4)
    for _,d in ipairs({0,48}) do
        front(g,wing,d)
        g:box(wing,wing+16,0,8,d+3,d+8,green,nil,{wing,48-d,16,5},dark)
    end
    front(g,x,0)
    g:box(x,x+16,0,8,3,54,green,nil,{x,31,16,22},dark)
    local l,h=x+(x==0 and 1 or 0),x+(x==0 and 16 or 15)
    g:box(x,x+16,0,8,54,55,bright,nil,{x,1,16,1},dark)
    g:box(l,h,0,8,55,56,dark,nil,{l,0,h-l,1})
end

function P.side(p)
    gate(G.new(p,64),0)
end

local function terminal(g)
    -- The small pad sits behind a low keyboard. Sink the display into
    -- the sloping bezel on the left, facing the attendant.
    local ink,dark=pixel(16,8),pixel(19,8)
    g:box(19,24,8,8.24,43.91,47.76,dark,nil,{19,8,5,4})
    g:box(20,22,8.24,8.45,44.55,46.55,dark,nil,{20,9,2,2})
    g:box(18,29,8,9,32,41.97,ink,{18,23,11,1},{18,13,11,10})
    g:box(19,24,9,9.3,33.7,40.7,dark,nil,{19,14,5,7})
    for _,r in ipairs({14,16,18}) do
        g:box(20,22,9.3,9.61,53.35-r,54.35-r,ink,nil,{20,r,2,1})
    end
    local art={24,9,6,14}
    g:profile({24,11,30,11,30,8,24,8},33.04,40.3,art,{art,dark,ink,ink},dark)
    local function bezel(i,step)
        local k=3.7*i/4
        local a,b=24+i+step,28-i+step
        return {g:point(b,14.7-k,40.3-i),g:point(b,14.7-k,33.04+i),
            g:point(a,11+k,33.04+i),g:point(a,11+k,40.3-i)}
    end
    local rim,glass=bezel(0,0),bezel(.57,.34)
    local back={g:point(30,14.7,40.3),g:point(30,14.7,33.04),g:point(30,11,33.04),g:point(30,11,40.3)}
    g:cap(glass,ink)
    g:join(glass,rim,art)
    g:join(rim,back,{art,art,ink,dark})
    g:cap(back,dark,true)
end

function P.desk(p)
    local g=G.new(p,64)
    gate(g,16)
    terminal(g)
end

-- The same terminal and top on a counter with only its near return, and on
-- the straight arms and tables. Both keep the scalloped front.
function P.corner(p)
    local g=G.new(p,64)
    local dark,bright,green=pixel(17,56),pixel(17,2),pixel(24,4)
    front(g,0,0,48)
    front(g,16,0,48)
    g:box(0,16,0,8,3,8,green,nil,{0,48,16,5},dark)
    g:box(16,32,0,8,3,54,green,nil,{16,2,16,51},dark)
    g:box(16,32,0,8,54,55,bright,nil,{16,1,16,1},dark)
    g:box(17,31,0,8,55,56,dark,nil,{17,0,14,1})
    terminal(g)
end
local function arm(rows,computer)
    return function(p)
        local g=G.new(p,rows)
        local dark,bright,green=pixel(1,rows-8),pixel(1,2),pixel(8,4)
        front(g,0,0)
        g:box(0,16,0,8,3,rows-10,green,nil,{0,2,16,rows-13},dark)
        g:box(0,16,0,8,rows-10,rows-9,bright,nil,{0,1,16,1},dark)
        g:box(1,15,0,8,rows-9,rows-8,dark,nil,{1,0,14,1})
        if computer then
            -- The desk art starts one cell to the left, 16 rows higher.
            local q=setmetatable({},getmetatable(p))
            for k,v in pairs(p) do q[k]=v end
            q.x,q.z=p.x-1,p.z+24/16/Mesh.indoorDepth
            q.u,q.v=p.u-1,p.v+1
            terminal(G.new(q,64))
        end
    end
end
P.gate_table,P.gate_arm,P.gate_arm_terminal=arm(48),arm(56),arm(56,true)
function P.gate_bar(p)
    local g=G.new(p,16)
    local dark,green=pixel(1,8),pixel(8,4)
    for x=0,48,16 do front(g,x,0) end
    g:box(0,64,0,8,3,7,green,nil,{0,1,64,4},dark)
    g:box(0,64,0,8,7,8,dark,nil,{0,0,64,1})
end

function P.trade(p)
    local g=G.new(p,16)
    local ink,green=pixel(3,0),pixel(12,5)
    for _,x in ipairs({0,16}) do
        front(g,x,0)
        local l=x==0 and 1 or 16
        g:box(x,x+16,0,8,3,7,green,nil,{x,1,16,4},green,ink)
        g:box(l,l+15,0,8,7,8,ink)
        -- Opposed docking pads with inset bright strips.
        local u=x==0 and 3 or 21
        g:box(u,u+8,8,8.34,.76,6.66,ink,{u,7,8,1},{u,1,8,6})
        local s=x==0 and 8 or 22
        g:box(s,s+2,8.34,8.61,2.39,5.39,ink,nil,{s,2,2,3})
    end
end

-- Same turned profile as lab_models.bin. Translate the axis into this
-- 11 by 14 crop. Sample all three materials on the gym bin itself.
function P.bin(p)
    local g=G.new(p,14)
    local ink,grey,cream=pixel(5,0),pixel(5,1),pixel(5,9)
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local h=(10.5-6*depth)/rise
    local function oval(y,r)
        local ring={}
        for i=0,31 do
            local a=i*math.pi/16
            ring[i+1]=g:point(5.5-math.sin(a)*r,y*rise,(6-math.cos(a)*r)*depth-1)
        end
        return ring
    end
    local a=oval(0,4.23)
    g:cap(a,ink,true)
    for _,step in ipairs({{1.45,5.08,ink},{2.5,5.1,ink},{4.03,5.15,cream,4},{5.62,5.2,grey,5},
        {h-1.6,5.3,cream,5},{h-.25,5.48,cream,5},{h,5.48,ink},{h,4.42,ink},
        {5.6,3.35,grey},{4.08,3.32,ink},{1,3.25,grey}}) do
        local b=oval(step[1],step[2])
        local colours={}
        for i=1,32 do
            local sector=math.min(i-1,32-i)
            colours[i]=step[4] and sector>=step[4] and sector<7 and ink or step[3]
        end
        g:join(b,a,colours)
        a=b
    end
    g:cap(a,grey)
end

-- Small round padded pedestal opposite the docking pads.
function P.seat(p)
    local g=G.new(p,13)
    local ink,grey,metal=pixel(4,0),pixel(3,10),pixel(6,1)
    local function course(y,k)
        local a={}
        for _,q in ipairs({{-1.8,8},{1.8,8},{3.76,6.57},{4.97,5.74},{5.11,4.55},
            {6,3.98},{6,2.88},{4.92,1.97},{4.92,1},{3.71,.38},{2,0},
            {-2,0},{-3.71,.38},{-4.92,1},{-4.92,1.97},{-6,2.88},{-6,3.98},
            {-5.11,4.55},{-4.97,5.74},{-3.76,6.57}}) do
            a[#a+1]=g:point(6+q[1]*k,y,4+(q[2]-4)*k)
        end
        return a
    end
    local crown,rim,edge,welt=course(5.23,.69),course(5,1),course(3.55,1),course(3,.8)
    local a,b,c,d,e={4,0,4,9},{2,1,8,11},{1,2,10,7},{0,4,12,3},{2,5,8,7}
    local fabric={a,b,b,c,c,d,d,c,c,b,b,b,c,c,d,d,c,c,b,b}
    g:fan(crown,g:point(6,5.43,4),b)
    g:join(crown,rim,fabric)
    g:join(rim,edge,{metal,grey,ink,grey,d,d,d,c,c,e,e,e,c,c,d,d,d,grey,ink,grey})
    g:join(edge,welt,{grey,ink,ink,grey,d,d,d,c,c,e,e,e,c,c,d,d,d,grey,ink,ink})
    g:fan(welt,g:point(6,3,4),ink,true)
    local function pad(y,w,depth)
        local function pt(x,z) return g:point(6+x*w,y,3.55+depth*z) end
        return {pt(-.57,1),pt(.57,1),pt(1,.43),pt(1,-.43),pt(.93,-.78),
            pt(.65,-1),pt(-.65,-1),pt(-.93,-.78),pt(-1,-.43),pt(-1,.43)}
    end
    local foot,ankle,post=pad(0,4,3.55),pad(1.37,4.12,3.43),pad(3.21,3.82,3.43)
    local f={3,9,6,4}
    g:cap(post,e)
    g:join(post,ankle,{grey,ink,grey,e,e,e,e,e,grey,ink})
    g:join(ankle,foot,{ink,grey,ink,e,e,f,e,e,ink,grey})
    g:cap(foot,ink,true)
end

local function pedestal(g,metal,grey,ink)
    local function course(y)
        return {g:point(0,y,8),g:point(16,y,8),g:point(16,y,3.2),g:point(15,y,2.1),
            g:point(14,y,1.21),g:point(13.71,y,0),g:point(3.08,y,0),g:point(2,y,1.13),g:point(0,y,3.14)}
    end
    local a,b=course(3),course(0)
    local f,l,t={0,26,16,3},{1,26,14,4},{2,26,12,5}
    local sole={3,26,11,6}
    g:fan(a,g:point(8,3,4),metal)
    g:join(a,b,{grey,grey,f,l,t,sole,t,l,grey})
    g:fan(b,g:point(8,0,4),ink,true)
    g:box(0,16,3,6,0,8,metal,{0,26,16,3})
    g:box(0,16,6,7,0,8,grey,{0,25,16,1},ink)
    g:box(0,16,7,8,.23,8,metal,{0,24,16,1})
    -- The plaque is set back from the surround. Neither its dark frame
    -- nor its reflected highlight continues onto the sides.
    g:box(0,16,8,13,.83,7,metal)
    for _,x in ipairs({0,12}) do g:box(x,x+4,8,13,0,.83,grey,{x,19,4,5}) end
    g:box(4,12,12,13,0,.83,metal)
    for _,x in ipairs({4,11}) do g:box(x,x+1,8,12,0,.83,ink) end
    for _,y in ipairs({8,11}) do g:box(5,11,y,y+1,0,.83,ink) end
    g:box(5,11,9,11,.33,.83,grey,{5,21,6,2})
    for _,x in ipairs({0,13}) do g:box(x,x+3,13,14,0,6,grey,{x,18,3,1},{x,12,3,6}) end
    g:box(3,13,13,14,0,2,grey,{3,18,10,1},{3,16,10,2})
    g:box(3,13,13,14,2,7.88,metal)
    for _,x in ipairs({1,13}) do g:box(x,x+2,13,14,6,7,grey,nil,{x,11,2,1}) end
end

function P.statue(p)
    local g=G.new(p,32)
    local ink,grey,metal=pixel(6,0),pixel(6,6),pixel(5,17)
    pedestal(g,metal,grey,ink)
    local stone={2,1,12,15}
    local function ring(x,y,r,near,far)
        local d=(far-near)*.26
        return {g:point(x-r*.57,y,far),g:point(x+r*.57,y,far),
            g:point(x+r,y,far-d),g:point(x+r,y,near+d),
            g:point(x+r*.62,y,near),g:point(x-r*.62,y,near),
            g:point(x-r,y,near+d),g:point(x-r,y,far-d)}
    end
    local function carve(art,...)
        local first=select(1,...)
        g:cap(first,art.top or art)
        for i=2,select("#",...) do
            local nextRing=select(i,...)
            g:join(first,nextRing,{grey,metal,art,art,art,art,art,metal})
            first=nextRing
        end
        g:cap(first,grey,true)
    end
    -- Tapered haunches, light chest and raised forefeet.
    carve(stone,ring(8,19.1,3.85,3,7.23),ring(8,17.1,4.52,1.75,7.85),ring(8,14,4.37,2,7.72))
    carve(stone,ring(8,18.79,2.78,1.68,3.4),ring(8,17.57,3.29,1.31,3.8),ring(8,15.48,1.97,1.98,3.51))
    for _,x in ipairs({4,12}) do
        carve(stone,ring(x,17.32,1.09,3.08,5.78),ring(x,14.95,1.61,1.72,5.1),ring(x,14,1.73,1.53,4.72))
    end
    -- Face, two side crests and a short projecting muzzle.
    carve(stone,ring(8,22.94,3.28,4.2,7.64),ring(8,21.38,5.31,2.84,7.79),ring(8,18.43,4.01,2.88,7.33))
    carve(stone,ring(8,22.62,1.7,1.85,3.85),ring(8,21.3,2.9,.87,4.6),ring(8,19.9,2.74,1.55,3.64))
    local crest={2,1,12,7,top={6,0,3,7}}
    carve(crest,ring(7.5,24.51,1.35,6.14,7.49),ring(8,23.65,3.27,4.74,7.36),ring(8,21.36,2.1,4.17,6.9))
    for _,x in ipairs({3.66,12.34}) do
        carve(stone,ring(x,23.33,1.44,5.32,7.67),ring(x,22.62,1.66,4.45,7.43),ring(x,19.7,1.41,3,6.45))
    end
    for _,x in ipairs({1.09,13.71}) do
        g:profile({x,22.97,x+1.2,22.97,x+1.2,22.51,x,22.51},6.16,7.11,ink,ink,grey)
    end
    -- Three-dimensional side scrolls. A flared tip narrows where the
    -- two lobes meet, just above the plinth.
    for _,right in ipairs({false,true}) do
        local function rib(x,top,bottom,d)
            local function pt(r,z)
                return g:point(right and 16-x or x,32-r-z,z)
            end
            return {pt(top+.7,d+.65),pt(top,d+.39),pt(top+.23,d-.39),
                pt(bottom-.28,d-1.42),pt(bottom,d-.78),pt(bottom-.39,d+.44)}
        end
        local tip=rib(.04,7.14,8.74,5.63)
        local peak=rib(1.19,6.17,9.43,5.47)
        local waist=rib(1.99,5.91,10.12,5.16)
        local root=rib(4.41,6.55,13.07,5)
        local a,b={0,7,16,2},{1,6,14,4}
        g:cap(tip,ink,right)
        local function join(l,r,art)
            if not right then l,r=r,l end
            g:join(r,l,{grey,art,art,art,grey,metal})
        end
        join(tip,peak,a)
        join(peak,waist,b)
        join(waist,root,stone)
        g:cap(root,grey,not right)
        local x=right and 13 or 3
        carve({1,11,14,5},ring(x,15.46,1.74,4.1,5.52),ring(x,14,1.98,3.45,5.6))
    end
end

return P
