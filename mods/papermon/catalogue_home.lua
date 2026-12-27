-- Furniture from TILESET_PLAYERS_HOUSE, using the registered local cutouts.
local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local W={}

-- Elm's home PC is only one cell wide. The base, screen and keyboard share
-- an axis. Keep the two narrow strips down the sides flush with the desk.
function W.computer(p)
    local g=G.new(p,30)
    local ink,grey,metal=pixel(0,6),pixel(1,22),pixel(4,4)
    local wood=pixel(2,24)
    for _,x in ipairs({1,10}) do
        for _,d in ipairs({0,12.5}) do
            local face=d==0 and {x,26,5,3} or wood
            g:box(x,x+5,1,4,d,d+3.75,wood,face)
            g:profile({x,1,x+5,1,x+3.85,0,x+1.15,0},d,d+3.75,d==0 and {x+1,29,3,1} or wood,wood,wood)
        end
    end
    g:box(1,15,4,5,0,16.25,ink)
    g:box(1,15,5,6,.35,16.25,wood)
    g:box(0,16,5,6,0,.35,wood,{0,24,16,1})
    g:box(1,15,6,6.71,0,17,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,6.71,7,0,17,ink,nil,{x,6,2,17})
    end
    g:box(2,14,6.71,7,0,7,ink,nil,grey)
    g:box(2,14,6.71,7,7,9,ink,nil,{2,14,12,2})
    g:box(2,14,6.71,7,9,17,ink,nil,metal)

    -- The keyboard sits above the front lip. Keep the spacing
    -- of the two banks of keys and the long spacebar on the lower one.
    g:box(2,14,7,7.75,1,6,ink)
    for _,x in ipairs({2,13}) do
        g:box(x,x+1,7.75,8,1,6,ink,nil,{x,16,1,5})
    end
    g:box(3,13,7.75,8,1,2,ink,nil,metal)
    g:box(3,13,7.75,8,5,6,ink)
    g:box(3,13,7.75,7.87,3,4,grey,nil,{3,18,10,1})
    for _,r in ipairs({17,19}) do
        g:box(3,13,7.75,8.06,21-r,22-r,grey,nil,{3,r,10,1})
    end

    -- The drive opening sits on the right, directly below the glass.
    g:box(2,14,7,9,9,15.75,grey,{2,12,12,2},ink)
    g:box(2,8,9,10,9,15.75,grey,{2,11,6,1})
    g:box(8,12,9,10,9.28,9.58,ink)
    g:box(8,12,9,10,9.58,15.75,grey)
    g:box(12,14,9,10,9,15.75,grey,{12,11,2,1})
    g:screen(3,13,4,11,9,11,metal,pixel(3,1))
    for _,x in ipairs({2,13}) do g:box(x,x+1,10,17,9,11,ink,nil,nil,grey) end
    g:profile({2,17,14,17,14,10,2,10},11,14,grey,{{2,1,12,1},metal,grey,metal},grey,
        {2.15,15,13.85,15,13.85,10,2.15,10})
    g:box(3,13,11,15,14,15,grey,nil,ink)
end

-- Two shelf bays share a depth and shelf pitch, but the left one has
-- paired doors while the right one has two full-width drawers.
function W.books(p)
    local g=G.new(p,32)
    local ink,wood,dark=pixel(0,0),pixel(1,8),pixel(3,8)
    for _,x in ipairs({0,16}) do
        g:box(x,x+16,24,25,0,7,wood,{x,7,16,1},{x,0,16,7},ink)
        g:box(x+2,x+14,8,24,6,7,wood,ink)
        for _,u in ipairs({x,x+14}) do
            g:box(u,u+2,8,24,0,7,wood,{u,8,2,16})
        end
        local function shelf(r,h)
            g:box(x+2,x+14,32-r-h,32-r,0,6,dark,{x+2,r,12,h},ink)
        end
        shelf(8,1)
        shelf(15,2)
        shelf(x==0 and 23 or 22,x==0 and 1 or 2)
        g:box(x,x+16,0,1,0,7,ink)
        g:box(x,x+16,7,8,0,7,ink)
    end
    local function book(x,w,row,base,d)
        local h=32-row-base-d
        g:box(x,x+w,base,base+h,d,d+4.4,wood,{x,row,w,h},ink)
    end
    for _,x in ipairs({3,5,7,9,12}) do book(x,x==9 and 2 or 1,10,17,.6+x%3*.1) end
    for _,x in ipairs({3,6,9}) do
        local w=x==9 and 4 or 2
        book(x,w,18,9,.68)
        book(x+16,w,10,17,.77)
    end
    book(19,1,19,10,.65)
    book(21,2,19,10,.8)
    book(25,4,20,10,.7)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,1,7,0,7,wood,{x,25,2,6})
    end
    g:box(7,9,1,7,0,7,ink)
    for _,x in ipairs({2,9}) do
        g:box(x,x+5,1,7,.2,7,wood,{x,25,5,6},ink)
        local handle=x==2 and 6 or 9
        g:box(handle,handle+1,3.2,4.95,-.16,.2,dark)
    end
    g:box(16,32,1,7,1,7,wood,ink)
    for _,r in ipairs({25,29}) do
        g:box(16,32,30-r,32-r,.12,1,wood,{16,r,16,2},ink)
        g:box(22,25,30.18-r,30.92-r,-.18,.12,dark,{22,r+1,3,1})
    end
    g:box(16,32,4,5,0,1,dark,{16,27,16,1})
    g:box(16,32,3,4,0,1,ink)
end

function W.window(p)
    local g=G.new(p,8)
    local ink,blue=pixel(0,7),pixel(7,0)
    for _,x in ipairs({0,8}) do
        g:box(x,x+7,3,7,.25,1,blue,{x,1,7,4},{x,0,7,1})
    end
    g:box(7,8,3,7,0,1,blue)
    g:box(15,16,1,7,0,1,ink)
    g:box(0,15,1,3,0,1,blue,{0,5,15,2})
    g:box(6,9,1.14,1.89,-.21,0,ink)
    g:box(0,16,0,1,0,1,ink)
end

function W.stairs(p)
    local g=G.new(p,16)
    local ink,wood=pixel(0,4),pixel(11,5)
    -- Read from the landing down. One ink row belongs to each riser.
    local front=12
    for i,r in ipairs({0,5,9,13}) do
        local run=({4,3,3,2})[i]
        g:box(0,16,0,5-i,front-run,front,wood,ink,{0,r,16,run})
        front=front-run
    end
end

-- Rounded seat with a bevel, a darker apron and four short legs. Split
-- the crown into sectors so even the edge charts stay within the wood.
function W.stool(p)
    local g=G.new(p,12)
    local ink,dark,oak=pixel(4,0),pixel(1,6),pixel(4,3)
    local function course(y,points)
        local ring={}
        for i=1,#points,2 do ring[#ring+1]=g:point(points[i],y,points[i+1]) end
        return ring
    end
    local crown=course(4.95,{4.1,6.8,7.9,6.8,10,5.61,
        11,4.58,12,3.68,12,2.1,10.06,.92,8,0,4,0,1.94,.92,0,2.1,0,3.68,1,4.58,2,5.61})
    local apron=course(3.88,{4,7,8,7,10,5.95,
        11,4.97,12,3.98,12,1.52,10.76,.51,8,0,4,0,1.24,.51,0,1.52,0,3.98,1,4.97,2,5.95})
    local rim=course(2.84,{4,6.9,8,6.9,9.95,5.95,
        11,4.97,12,3.98,12,1.6,10.76,.51,8,0,4,0,1.24,.51,0,1.6,0,3.98,1,4.97,2,5.95})
    local centre=g:point(6,5.15,3.54)
    local a,b,c,d={4,0,4,10},{2,1,8,9},{1,2,10,8},{0,3,12,5}
    local paint={a,b,c,d,d,d,c,b,c,d,d,d,c,b}
    for i,art in ipairs(paint) do g:triangle(centre,crown[i],crown[i%#crown+1],art) end
    local edge={ink,dark,dark,ink,d,d,c,b,c,d,d,ink,dark,dark}
    g:join(crown,apron,edge)
    g:join(apron,rim,{dark,dark,dark,dark,dark,d,c,b,c,d,dark,dark,dark,dark})
    g:cap(rim,ink,true)
    g:box(4,8,2,2.84,0,1.25,ink)
    for _,x in ipairs({1,8}) do
        g:box(x,x+3,0,2.84,0,1.45,dark,{x,9,3,3},ink)
        g:box(x,x+3,0,2.84,4.25,5.7,oak)
    end
end

return W
