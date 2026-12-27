-- Additional venues. Each slab consumes exactly its share of painted
-- rows, so even a deep countertop leaves the aisle in the right place.
local _,module=...
local G=module("catalogue_geometry")
local cut=module("catalogue_cutouts")
local Clinic=module("catalogue_clinic")
local V={}
local Mesh=module("mesh")
local pixel=G.pixel

local function bed(g,w,h,rail)
    local timber=pixel(1,h-4)
    local function posts(y,Y,d,D)
        for _,x in ipairs({0,w-4}) do
            g:box(x,x+4,y,Y,d,D,timber,{x,h-Y-d,4,Y-y},{x,h-Y-D,4,D-d})
        end
    end
    posts(0,7,0,1)
    g:box(4,w-4,0,6,0,1,timber,{4,h-6,w-8,6},{4,h-7,w-8,1})
    g:box(0,w,0,4,1,h-8,timber)
    g:box(0,w,4,5,1,h-13,timber,nil,{0,8,w,h-14})
    local back=h-13
    posts(0,10,back,back+3)
    g:box(4,w-4,0,8,back,back+3,timber,{4,5,w-8,8},{4,2,w-8,3})
    g:box(3,w-3,5,6,back-4,back,rail,{3,11,w-6,1},{3,7,w-6,4})
end
function V.bunk(g,w,h) bed(g,w,h,pixel(5,8)) end
function V.bed(g,w,h) bed(g,w,h,pixel(5,7)) end

function V.cabin_table(g,w,h)
    local oak=pixel(1,2)
    for _,x in ipairs({1,w-5}) do
        for _,d in ipairs({1,h-13}) do g:box(x,x+4,0,6,d,d+4,oak) end
    end
    g:box(0,w,6,8,0,h-8,oak,{0,h-8,w,2},{0,0,w,h-8})
end

local function panel(g,w,h,depth)
    g:box(0,w,0,h-depth,0,depth,pixel(1,1),{0,depth,w,h-depth},{0,0,w,depth})
end
function V.screen(g,w,h)
    panel(g,w,h,2)
    for _,x in ipairs({0,w-1}) do g:box(x,x+1,0,h-1,-1,0,pixel(x,4),{x,1,1,h-1}) end
end
function V.lift_wall(g,w,h) panel(g,w,h,3) end
function V.lift_panel(g,w,h)
    panel(g,w,h,2)
    g:box(4,12,3,12,-1,0,pixel(4,4),{4,5,8,9})
end
function V.crate(g,w,h)
    panel(g,w,h,8)
    for _,x in ipairs({0,w-2}) do g:box(x,x+2,0,8,-.4,8,pixel(x,4),{x,8,2,8},{x,0,2,8}) end
end
-- Fold a prop out of nothing but its own rows. A part owns columns x..X.
-- Rows top..fold lie flat and consume depth, rows fold..foot stand up and
-- consume height. The cutout supplies legs, gaps and rounded corners, and
-- hidden sides repeat the outline drawn on that edge. Columns or rows left
-- out of every part (a baked shadow) are cleared from the floor only.
local function clip(runs,x,X)
    local out={}
    for _,r in ipairs(runs or {}) do
        local a,b=math.max(x,r[1]),math.min(X,r[2])
        if a<b then out[#out+1]={a,b} end
    end
    return out
end
local function same(a,b)
    if #a~=#b then return false end
    for i,r in ipairs(a) do
        if r[1]~=b[i][1] or r[2]~=b[i][2] then return false end
    end
    return true
end
local function outside(runs,hull)
    local out={}
    for _,r in ipairs(runs) do
        local x=r[1]
        for _,q in ipairs(hull) do
            if q[2]>x and q[1]<r[2] then
                if q[1]>x then out[#out+1]={x,q[1]} end
                x=math.max(x,q[2])
            end
        end
        if x<r[2] then out[#out+1]={x,r[2]} end
    end
    return out
end
local function groups(rows,s,first,last)
    local out={}
    local v=first
    while v<last do
        local runs=clip(rows[v],s.x,s.X)
        local stop=v+1
        while stop<last and same(runs,clip(rows[stop],s.x,s.X)) do stop=stop+1 end
        out[#out+1]={v,stop,runs}
        v=stop
    end
    return out
end
local function fold(g,h,rows,s)
    local lift=s.lift or 0
    local near=h-s.foot-lift
    local deep=s.fold-s.top
    local depth=deep>0 and deep or s.depth or 2
    local fronts=groups(rows,s,s.fold,s.foot)
    local tops=groups(rows,s,s.top,s.fold)
    if #fronts==0 then
        -- A tabletop whose front belongs to the next part.
        for _,t in ipairs(tops) do
            for _,r in ipairs(t[3]) do
                g:box(r[1],r[2],lift-.5,lift,near+s.fold-t[2],near+s.fold-t[1],pixel(r[1],t[1]),nil,
                    {r[1],t[1],r[2]-r[1],t[2]-t[1]})
            end
        end
        return
    end
    for i,f in ipairs(fronts) do
        local y,Y=lift+s.foot-f[2],lift+s.foot-f[1]
        for _,r in ipairs(f[3]) do
            local x,X=r[1],r[2]
            local ink=pixel(x,f[1])
            local face,side={x,f[1],X-x,f[2]-f[1]},{x,f[1],1,f[2]-f[1]}
            if i==1 and deep>0 then
                -- Only the uppermost course carries the plan of the top.
                for j,t in ipairs(tops) do
                    local a,b=near+s.fold-t[2],near+s.fold-t[1]
                    for _,q in ipairs(clip(t[3],x,X)) do
                        g:box(q[1],q[2],y,Y,a,b,ink,j==#tops and {q[1],f[1],q[2]-q[1],f[2]-f[1]} or nil,
                            {q[1],t[1],q[2]-q[1],t[2]-t[1]},{q[1],f[1],1,f[2]-f[1]})
                    end
                end
                for _,q in ipairs(outside({r},tops[#tops][3])) do
                    g:box(q[1],q[2],y,Y,near,near+1,ink,{q[1],f[1],q[2]-q[1],f[2]-f[1]})
                end
            elseif #f[3]>1 and depth>8 then
                g:box(x,X,y,Y,near,near+3,ink,face,nil,side)
                g:box(x,X,y,Y,near+depth-4,near+depth-1,ink)
            else
                g:box(x,X,y,Y,near,near+(deep>0 and math.max(1,depth-1) or depth),ink,face,nil,side)
            end
        end
    end
    for _,t in ipairs(tops) do
        for _,q in ipairs(outside(t[3],fronts[1][3])) do
            g:box(q[1],q[2],lift+s.foot-s.fold-1,lift+s.foot-s.fold,near+s.fold-t[2],near+s.fold-t[1],
                pixel(q[1],t[1]),nil,{q[1],t[1],q[2]-q[1],t[2]-t[1]})
        end
    end
end
local function solid(...)
    local parts={...}
    return function(g,_,h,m)
        for _,s in ipairs(parts) do fold(g,h,s.rows or m.rows,s) end
    end
end
local function part(x,X,top,crease,foot,lift,rows,depth)
    return {x=x,X=X,top=top,fold=crease,foot=foot,lift=lift,rows=rows,depth=depth}
end
-- Row runs of something small standing on another part, in cutout rows.
local function outline(bands,x,y)
    local rows={}
    for _,b in ipairs(bands) do
        for v=b[1],b[2]-1 do
            local row=rows[y+v] or {}
            row[#row+1]={x+b[3],x+b[4]}
            rows[y+v]=row
        end
    end
    return rows
end

-- A second Parts origin for a small model standing on a larger one: its own
-- cutout starts at column x and row y, set back and raised in native rows.
local function shift(p,x,y,setback,lift)
    local q=setmetatable({},getmetatable(p))
    for k,v in pairs(p) do q[k]=v end
    q.x,q.z=p.x+x/16,p.z-setback/16/Mesh.indoorDepth
    q.height=p.height+lift/16/Mesh.indoorRise
    q.u,q.v=p.u+x/16,p.v+y/16
    return q
end

-- Foliage runs back along the floor. The pot and the lobe over it stand up.
function V.hedge(g,_,h,m) fold(g,h,m.rows,part(0,16,0,h-16,h)) end
V.hedge_long=V.hedge
V.radio_table=solid(part(1,32,8,50,55),
    part(1,14,9,9,23,5,outline(cut.microphone,0,0),.5),
    -- The feet of the studio window share the first cell with the table.
    part(0,32,0,0,8,8,nil,.1))
V.sprout_pillar=solid(part(0,28,0,24,48))
V.house_shelf_alt=solid(part(0,16,0,8,32))
V.kurt_books=V.house_shelf_alt
V.kurt_shelf=solid(part(0,16,0,8,24))
local apricorn={{0,1,1,4},{1,3,0,5},{3,4,0,5},{4,5,1,4}}
V.kurt_bench=solid(part(16,64,0,24,32),part(0,16,0,32,32,8),
    part(27,32,8,10,13,8,outline(apricorn,27,8)),part(34,39,10,12,15,8,outline(apricorn,34,10)),
    part(48,56,8,17,20,8))
V.kurt_bench_end=solid(part(0,16,0,32,40))
V.hall_machine=solid(part(0,32,0,10,32))
V.hall_rail=solid(part(0,8,0,32,40))
V.hall_rail_right=V.hall_rail
V.hall_terminal=solid(part(0,16,1,7,19))
V.vending=solid(part(0,16,0,7,32))
-- A broad crown above a tapered pot. Only the dark rim and the pottery
-- below it belong to the pot, not the diamonds behind its corners.
function V.rocket_plant(g)
    local leaf,clay=pixel(3,3),pixel(8,20)
    -- Follow the left, centre and right clusters around the crown.
    local function leaves(x,X,foldRow,near)
        local rows=16-foldRow
        g:box(x,X,8-near,24-foldRow-near,near,near+foldRow,leaf,
            {x,foldRow,X-x,rows},{x,0,X-x,foldRow},{0,foldRow,8,rows},{x,0,X-x,rows})
    end
    leaves(0,3,9,2)
    leaves(3,6,8,1)
    leaves(6,10,7,1)
    leaves(10,13,8,1)
    leaves(13,16,9,2)
    g:box(3,13,2,7,0,1,clay,{3,17,10,5},{3,16,10,1},{3,17,1,5})
    g:box(3,13,2,7,1,8,clay,nil,nil,{6,19,5,3})
    g:box(4,12,1,2,0,7,clay,{4,22,8,1})
    g:box(5,11,0,1,0,6,clay,{5,23,6,1})
end

-- The near rail rises above the seat. Both the free chairs and the
-- chair tucked beneath the mansion desk use these same twelve rows.
local function officeChair(g,x,t)
    local wood=pixel(x+3,t+4)
    g:box(x+1,x+11,0,3,8,9,wood,nil,{x+1,t,10,1})
    g:box(x,x+12,0,3,1,8,wood,nil,{x,t+1,12,7})
    g:box(x,x+12,0,5,0,1,wood,{x,t+7,12,5},{x,t+6,12,1},{x,t+7,1,5})
end
function V.office_chair(g) officeChair(g,0,0) end
V.rocket_chair=V.office_chair

function V.mansion_desk(g)
    local wood=pixel(1,16)
    g:box(0,3,0,3,10,22,wood,{0,19,3,3})
    g:box(18,32,0,3,10,22,wood,{18,19,14,3})
    g:box(0,32,3,5,10,26,wood,{0,17,32,2})
    -- The monitor turns towards the keyboard. Its outline steps down
    -- towards the centre of the desk. Keep the desktop beneath it plain.
    local oak=pixel(17,2)
    local function board(x,X,t,b)
        g:box(x,X,5,6,26-b,26-t,oak,b==16 and {x,16,X-x,1} or nil,{x,t,X-x,b-t})
    end
    local function monitor(x,X,t,b)
        if t>0 then board(x,X,0,t) end
        board(x,X,b,16)
        g:box(x,X,5,6,26-b,26-t,oak)
        g:box(x,X,6,12,26-b,20-t,wood,{x,b-6,X-x,6},{x,t,X-x,b-t-6})
    end
    board(0,19,0,16)
    monitor(19,20,4,11)
    monitor(20,21,3,12)
    monitor(21,22,2,12)
    monitor(22,24,1,13)
    monitor(24,27,1,14)
    monitor(27,29,2,13)
    monitor(29,30,3,12)
    monitor(30,31,4,11)
    board(31,32,0,16)
    officeChair(g,4,20)
end

-- Crown and plinth are separate courses. The leftmost tip has daylight
-- below it, so it ends before the other two points of the crown.
function V.lance_statue(g,_,_,m)
    local stone=pixel(6,18)
    -- Each step of the crest rests on the same stone core. Set the
    -- back slightly in from its tips, without repeating the face motif.
    g:box(1,15,7,15,3,5,stone,{1,6,14,8})
    g:box(2,14,7,15,5,6,stone)
    g:box(2,13,7,15,6,7,stone)
    for row=0,4 do
        for _,span in ipairs(m.rows[row]) do
            local x,X=math.max(row==4 and 1 or 2,span[1]),span[2]
            if x<X then
                g:box(x,X,15,16,7-row,8-row,stone,row==4 and {x,5,X-x,1} or nil,{x,row,X-x,1})
            end
        end
    end
    g:box(1,2,15,16,6,8,stone,{1,2,1,1},{1,0,1,2})
    g:box(1,15,2,7,0,3,stone,{1,17,14,5},{1,14,14,3},{1,17,1,5})
    g:box(1,15,2,7,3,10,stone,nil,nil,{1,17,1,5})
    for _,x in ipairs({0,15}) do
        g:box(x,x+1,7,14,3,5,stone,{x,7,1,7},{x,5,1,2})
        g:box(x,x+1,2,6,0,1,stone,{x,18,1,4},{x,17,1,1})
    end
    g:box(1,15,1,2,0,8,stone,{1,22,14,1})
    g:box(3,13,0,1,0,7,stone,{3,23,10,1})
end

-- The boards end on row 56. The two breaks in the fascia alternate a
-- single tread with a single riser, descending to the tatami at row 64.
function V.dance_stage(g,w,h)
    local wood=pixel(0,2)
    local function stage(x,X,near)
        g:box(x,X,0,4,near,h-4,wood,{x,h-4-near,X-x,4},{x,0,X-x,h-4-near})
    end
    stage(0,16,0)
    stage(32,w-32,0)
    stage(w-16,w,0)
    for _,x in ipairs({16,w-32}) do
        stage(x,x+16,3)
        for i=0,2 do
            local row=h-2-2*i
            g:box(x,x+16,0,i+1,i,i+1,wood,{x,row+1,16,1},{x,row,16,1})
        end
    end
end

-- The octagonal top recedes by one pixel at each successive corner.
-- Leave the centre motif flat. Only the inset foot reaches the floor.
function V.roulette_table(g)
    local rim=pixel(8,30)
    local function strip(x,X,d)
        g:box(x,X,12,14,d-8,22-d,rim,{x,30-d,X-x,2},{x,d,X-x,30-2*d},{x,30-d,1,2})
    end
    strip(7,25,0)
    for i=0,6 do
        strip(i,i+1,7-i)
        strip(31-i,32-i,7-i)
    end
    g:box(8,24,4,12,0,14,rim)
    for i,x in ipairs({8,9,10,13}) do
        g:box(x,32-x,4-i,5-i,0,14,rim,{x,31+i,32-2*x,1})
    end
end
-- Continue the horizontal bands of the rail along the long side.
function V.cafe_bar(g)
    local oak=pixel(9,85)
    g:box(0,15,3,8,0,79,oak,{0,80,15,5},{0,1,15,79},{9,80,1,5})
    g:box(4,15,3,8,79,80,oak,nil,{4,0,11,1},{9,80,1,5})
    g:box(1,15,1,3,0,79,oak,{1,85,14,2},nil,{9,85,1,2})
    g:box(2,15,0,1,0,79,oak,{2,87,13,1})
end
V.cafe_bar_end=solid(part(0,48,0,8,16))

V.store_plant=solid(part(0,16,0,24,32))
V.store_table=solid(part(0,16,0,26,30))
V.store_rack=solid(part(0,16,0,25,32))
V.store_reception=solid(part(0,16,0,31,40),part(16,48,24,31,40),part(48,64,8,31,40),
    part(49,63,8,15,24,9))
V.gate_planter=solid(part(0,16,0,8,16))
V.gym_planter=V.gate_planter
V.gate_hedge=solid(part(0,16,0,24,32))
V.station_planter=V.gate_hedge
V.gate_seat=solid(part(0,12,0,6,12))
for key,builder in pairs(module("catalogue_computers")) do V[key]=builder end
for key,builder in pairs(module("catalogue_objects_a").builders) do V[key]=builder end
V.red_desk=solid(part(0,32,0,14,23))
V.tv_console=solid(part(0,16,0,6,16),part(0,16,16,20,26),part(0,16,26,31,32))
V.dragon_head=solid(part(0,16,0,3,16))
V.dance_screen=solid(part(0,32,0,4,19))
V.station_seat=solid(part(0,16,3,12,16),part(0,16,0,1,3,4))
V.station_counter=solid(part(0,16,0,49,64))
V.train_front=solid(part(0,32,0,7,29))
V.train_back=V.train_front
V.train_body=solid(part(0,64,0,7,29))
-- The passenger walks through the lower half of this cell. Hang the piece
-- of roof and wall above it in line with the rest of the carriage.
V.train_door=solid(part(0,16,0,7,16,13))
V.brazier=solid(part(0,16,16,16,32,0,nil,4),part(0,16,0,0,16,16,nil,.5))
V.oak_notice=solid(part(0,14,0,0,14,0,nil,.5))
V.centre_divider=solid(part(0,16,0,58,64))
V.centre_bar=solid(part(0,32,0,10,16))
-- The counter turns a corner and runs back to the wall. The link terminal
-- stands on it, six rows above the floor.
function V.centre_wing(g,_,h,m)
    fold(g,h,m.rows,part(8,16,0,h-6,h))
    fold(g,h,m.rows,part(0,8,h-24,h-6,h))
    Clinic.link(shift(g.p,3,h-24,4,6))
end
V.centre_wing_end=V.centre_wing

function V.barrier(g,w,h) panel(g,w,h,12) end
function V.books(g,w,h) panel(g,w,h,7) end
function V.console(g,w,h)
    panel(g,w,h,6)
    for _,x in ipairs({0,11,22}) do
        for _,y in ipairs({8,16}) do
            g:box(x,x+10,y,y+8,-.7,0,pixel(x,9),{x,h-y-8,10,8})
        end
    end
end
function V.register(g,w,h)
    panel(g,w,h,9)
    g:box(3,w-3,7,10,1,6,pixel(3,5),{3,5,w-6,3},{3,0,w-6,5})
end
function V.link_counter(g,w,h) panel(g,w,h,8) end
function V.turnstile(g,w,h)
    g:box(0,w,0,6,0,10,pixel(4,21),{0,h-6,w,6},{0,h-16,w,10})
    g:box(2,w-2,6,23,3,9,pixel(3,7),{2,6,w-4,17},{2,0,w-4,6})
end
function V.plinth(g,w,h)
    g:box(0,w,0,5,0,9,pixel(2,27),{0,h-5,w,5},{0,h-14,w,9})
    g:box(2,w-2,5,20,2,7,pixel(3,13),{2,10,w-4,15})
    g:box(1,w-1,20,24,1,8,pixel(2,9),{1,7,w-2,4},{1,0,w-2,7})
end
function V.bench(g,w,h)
    for x=0,w-16,16 do
        g:box(x,x+16,0,4,0,9,pixel(3,12),{x,h-4,16,4},{x,3,16,9})
        g:box(x+1,x+15,4,6,9,10,pixel(4,1),{x+1,1,14,2},{x+1,0,14,1})
    end
end
return V
