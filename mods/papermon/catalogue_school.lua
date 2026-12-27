local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local S={}

-- The two lab wall pieces share their dark outside moulding. Glass
-- sits just behind the surface. Only the right one has a centre rail.
local function fitting(p,rail)
    local g=G.new(p,9)
    local ink,blue=pixel(0,0),pixel(4,1)
    g:box(0,14,0,8,.7,1,ink)
    g:box(1,13,7.73,8,0,.7,ink)
    g:box(1,13,1,7.73,.23,.7,blue,{1,1,12,7})
    for _,x in ipairs({0,13}) do
        g:box(x,x+1,1,8,0,.7,ink)
    end
    g:box(0,14,0,1,0,.7,ink)
    g:box(6,8,1,1.88,-.2,.23,ink)
    if rail then g:box(1,13,5,6,0,.23,ink) end
end

function S.window(p) fitting(p,false) end
function S.notice(p) fitting(p,true) end

-- Keep the two lines of writing on just the recessed slate. A short
-- holder projects above the right end of the long lower ledge.
function S.board(p)
    local g=G.new(p,16)
    local ink,wood,green=pixel(0,0),pixel(0,3),pixel(4,3)
    g:box(0,48,3,14,1.22,2,wood)
    g:box(0,48,14,14.4,0,1.6,ink)
    g:box(2,46,3,14,.29,1.22,green,{2,2,44,11},ink)
    for _,x in ipairs({0,46}) do
        g:box(x,x+2,3,14,0,1.22,wood,{x,2,2,11},ink)
    end
    g:box(0,48,2,3,0,2,ink)
    g:box(0,48,0,1,0,2,ink)
    g:box(0,48,1,2,-.33,2,green,{0,14,48,1},ink,wood)
    g:box(40,45,3,6,.1,.29,ink,{40,10,5,3})
    for _,x in ipairs({41,43}) do
        g:box(x,x+1,3,5,-.22,.1,wood,{x,11,1,2},ink)
    end
end

-- Six rows across the padded, backless seat. The low rail leaves
-- one row of clear floor below the centre and a slim runner at the foot.
function S.chair(p)
    local g=G.new(p,12)
    local ink,blue=pixel(0,5),pixel(1,6)
    g:box(0,12,5,6,0,5,blue,{0,6,12,1},{0,1,12,5},ink)
    g:box(1,11,5,6,5,6,ink)
    for _,x in ipairs({0,9}) do
        g:box(x,x+3,1,5,0,1.3,ink,{x,7,3,4})
        g:box(x,x+3,1,5,3.65,5,blue)
        g:box(x,x+3,0,1,0,5,ink)
    end
    g:box(3,9,2,5,.08,1.3,ink,{3,7,6,3})
    g:box(3,9,0,.68,0,.69,ink)
end

function S.desk(p)
    local g=G.new(p,16)
    local ink,oak,wood=pixel(0,0),pixel(3,4),pixel(1,9)
    g:box(0,32,7,8,0,8,ink,nil,{0,0,32,8})
    for _,x in ipairs({0,29}) do
        g:box(x,x+3,0,7,0,1.6,wood,{x,9,3,7})
        g:box(x,x+3,0,7,6,7.8,wood)
        g:box(x,x+3,3.6,7,1.6,6,oak)
    end
    -- Grooves separate the planks of the apron. Their pitch varies
    -- across the centre of the desk.
    g:box(3,29,4,7,.55,1.12,ink)
    for _,span in ipairs({{3,5},{6,10},{11,13},{14,18},{19,21},{22,26},{27,29}}) do
        g:box(span[1],span[2],4,7,.16,.55,wood)
    end
    g:box(3,29,3,4,0,1.25,ink)
    g:box(3,29,2,3,.18,1.11,wood)
    g:box(3,29,1,2,0,1.25,ink)
end

local function crown(g,x,top)
    local ink,dark=pixel(1,0),pixel(1,8)
    g:box(x,x+16,top-1,top,0,7,dark,{x,g.rows-top,16,1},{x,1,16,7},ink)
    g:box(x+1,x+15,top-1,top,7,8,ink)
end

function S.lectern(p)
    local g=G.new(p,16)
    local ink,oak,wood=pixel(2,8),pixel(3,9),pixel(1,9)
    crown(g,0,8)
    g:box(1,15,0,1,0,7.5,ink)
    g:box(0,16,1,2,0,7.5,wood,{0,14,16,1})
    g:box(0,16,2,3,0,7.5,ink)
    g:box(2,14,3,7,1,7.5,wood)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,3,7,0,7.5,wood,{x,9,2,4})
    end
    g:box(7,9,3,7,0,1,ink)
    for _,x in ipairs({2,9}) do
        g:box(x,x+5,3,7,.23,1,oak)
    end
end

-- This double bookcase has three open tiers. The third tier holds
-- five books per bay in place of the lab's paired cupboard doors.
function S.books(p)
    local g=G.new(p,32)
    local ink,wood,dark=pixel(0,8),pixel(4,4),pixel(1,8)
    for _,x in ipairs({0,16}) do
        crown(g,x,24)
        g:box(x,x+16,0,1,0,7.65,ink)
        g:box(x,x+16,1,2,0,7.65,dark,{x,30,16,1},ink)
        for _,u in ipairs({x,x+14}) do
            g:box(u,u+2,2,23,0,7.65,dark,{u,9,2,21})
        end
        g:box(x+2,x+14,2,23,6.6,7.65,wood,ink)
        local function book(a,b,r,base,d)
            local top=32-r-d
            g:box(x+a,x+b,base,top,d,5.75,dark,{x+a,r,b-a,top-base},ink)
        end
        for _,r in ipairs({10,18}) do
            local base=27-r
            g:box(x+2,x+14,base-2,base,0,6.6,dark,{x+2,r+5,12,2},ink)
            book(3,5,r,base,.7)
            book(6,7,r,base,.8)
            book(8,10,r,base,.9)
            book(11,13,r,base,1)
        end
        for _,u in ipairs({3,5,7,9,12}) do
            book(u,u+(u==9 and 2 or 1),26,2,.64+.07*(u%3))
        end
    end
end

return S
