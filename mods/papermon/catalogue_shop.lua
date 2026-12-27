local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local M={}

-- The cooler and the end bay have identical twin vent slots. Recess each
-- one in a stepped cover. Its four outside edges are folded down to form
-- the metal surround immediately below the lid.
local function lid(g,x)
    local metal,ivory,ink=pixel(1,1),pixel(3,2),pixel(0,0)
    g:box(x,x+16,23,23.74,0,8,metal,{x,8,16,1})
    local function strip(l,r,t,b)
        g:box(x+l,x+r,23.74,24,8-b,8-t,ink,{x+l,8,r-l,1},{x+l,t,r-l,b-t},metal,ink)
    end
    strip(0,5,0,8)
    strip(11,16,0,8)
    for _,r in ipairs({2,4}) do
        strip(5,11,r-1,r)
        g:box(x+5,x+11,23.74,23.78,7-r,8-r,ivory,nil,{x+5,r,6,1})
    end
    strip(5,11,0,1)
    strip(5,11,5,8)
end

-- Cooler with a separate frame, recessed glass and a raised U-shaped
-- handle. Cover the patch behind the pull with plain glass so no second
-- handle appears when looking behind it.
local function door(g,x)
    local ink,metal,blue,ivory=pixel(0,0),pixel(1,1),pixel(2,20),pixel(3,2)
    g:box(x+1,x+15,0,1,0,8,ink)
    g:box(x,x+16,1,2,0,8,blue,{x,30,16,1})
    g:box(x,x+16,2,23,1.15,8,metal,nil,ink,nil,ivory)
    g:box(x,x+16,2,3,0,1.15,ivory,{x,29,16,1})
    for _,i in ipairs({0,14}) do g:box(x+i,x+i+2,3,23,0,1.15,ivory,{x+i,9,2,20},ink,blue) end
    for _,y in ipairs({3,22}) do g:box(x+2,x+14,y,y+1,0,1.15,ink) end
    for _,i in ipairs({2,13}) do g:box(x+i,x+i+1,4,22,0,1.15,ink) end
    local function glass(l,r,t,b,plain)
        g:box(x+l,x+r,32-b,32-t,.36,1.15,blue,not plain and {x+l,t,r-l,b-t} or nil)
    end
    glass(3,11,10,28)
    glass(11,13,10,17)
    glass(11,13,17,23,true)
    glass(11,13,23,28)
    local pull={x+11,17,4,6}
    local l,h=x+11,x+15
    for _,y in ipairs({9,13}) do
        g:profile({l,y+2.25,h,y+2.25,h,y+1,l,y+1},-1.19,.36,pull,{pull,ink,ink,ink},ink,
            {l,y+2,h,y+2,h,y,l,y})
    end
    g:box(x+11,x+13,11.25,14,-1.19,-.63,ink,{x+11,19,2,2})
    g:box(x+14,x+15,11,13,-.39,0,blue,{x+14,19,1,2})
    lid(g,x)
end

function M.cooler(p)
    local g=G.new(p,32)
    for _,x in ipairs({0,16}) do door(g,x) end
end

-- Four separated packages in each dark bay. On the lower shelf of the
-- long display the second row has three differently sized packages.
local function bay(g,x,wide)
    local metal,ivory,ink=pixel(1,1),pixel(3,2),pixel(0,0)
    local bottom=wide and 9 or 8
    for _,i in ipairs({0,14}) do
        g:box(x+i,x+i+2,bottom,23,0,8,metal,{x+i,9,2,23-bottom},ink)
    end
    g:box(x+2,x+14,bottom,23,6.6,8,metal,ink,nil,nil,ivory)
    local function strip(t,b)
        g:box(x+2,x+14,32-b,32-t,0,6.6,metal,{x+2,t,12,b-t},ink)
    end
    strip(9,11)
    strip(14,wide and 17 or 19)
    strip(wide and 21 or 22,32-bottom)
    local grey=pixel(1,9)
    local function pack(i,w,t,b,d)
        local y=32-b
        local l,r,Y=x+i,x+i+w,31.36-t
        local art={l,t,w,b-t}
        g:profile({l,y+1,r,y+1,r,y,l,y},d,5.6,art,ink,ink)
        g:profile({l,Y,r,Y,r,y+1,l,y+1},d+.05,5.6,art,{ink,grey,ink,grey},grey)
    end
    for i=3,12,3 do
        pack(i,2,11,14,.74)
        if not wide then pack(i,2,19,22,.74) end
    end
    if wide then
        pack(3,3,17,21,.78)
        pack(7,4,17,21,.74)
        pack(11,3,18,21,.79)
    end
end

function M.ends(p)
    local g=G.new(p,32)
    local ink,wood,dark=pixel(0,0),pixel(4,25),pixel(3,24)
    for _,x in ipairs({0,16}) do
        lid(g,x)
        bay(g,x,false)
        g:box(x+1,x+15,0,1,0,8,ink)
        g:box(x,x+16,1,2,0,8,ink)
        g:box(x,x+16,2,8,1,8,wood)
        for _,i in ipairs({0,14}) do g:box(x+i,x+i+2,2,8,0,1,dark,{x+i,24,2,6}) end
        g:box(x+2,x+14,2,8,.28,1,wood,{x+2,24,12,6})
        g:box(x+5,x+11,3,4,-.23,.28,ink)
        g:box(x+5,x+11,2.17,3,-.17,.28,ink,{x+5,29,6,1})
    end
end

function M.display(p)
    local g=G.new(p,32)
    local ink,metal,ivory=pixel(0,0),pixel(1,1),pixel(3,2)
    local yellow,orange=pixel(3,26),pixel(1,24)
    g:box(1,31,0,1,0,8,ink)
    for _,b in ipairs({{1,2,orange},{2,5,yellow},{5,7,orange},{7,8,ink}}) do
        g:box(0,32,b[1],b[2],0,8,b[3],{0,32-b[2],32,b[2]-b[1]})
    end
    g:box(0,16,8,9,0,8,ink)
    bay(g,0,true)
    -- Separate enamel panel on the right, with a dark rectangular pull.
    g:box(16,32,8,23,1.3,8,metal,nil,ink,nil,ivory)
    g:box(16,32,8,23,.19,1.3,ink,{16,9,16,15})
    for _,y in ipairs({9,12}) do g:box(27,30,y,y+1,-.38,.19,ink,{27,31-y,3,1}) end
    for _,i in ipairs({27,29}) do g:box(i,i+1,10,12,-.38,-.16,ink,{i,20,1,2}) end
    g:box(0,32,23,24,0,8,metal,{0,8,32,1},{0,0,32,8},metal,ink)
end

-- Clerk on the left. The register sits on a small drawer at the third
-- cell, with the low input bank to the left of the raised reader. The
-- rest of the counter is bare, including the open end where the next
-- run joins it in the source map.
function M.counter(p)
    local g=G.new(p,72)
    local ink,metal,ivory,grey,wood=pixel(0,0),pixel(1,1),pixel(3,3),pixel(4,26),pixel(3,69)
    for _,band in ipairs({{0,1,ink},{1,4,wood},{4,5,ink},{5,6,wood},{6,7,pixel(3,65)},{7,8,ink}}) do
        local y,Y,c=unpack(band)
        g:box(0,16,y,Y,0,64,c,{0,72-Y,16,Y-y},nil,c,c)
    end
    -- Replace the occluded footprint on the slab with the same ivory
    -- as the long unbroken stretch in front of the register.
    g:box(0,16,8,8.25,0,24,ink,nil,{0,40,16,24})
    for _,x in ipairs({0,14}) do g:box(x,x+2,8,8.25,24,40,ink,nil,{x,5,2,16}) end
    g:box(2,14,8,8.25,24,40,metal,nil,ivory)
    g:box(0,16,8,8.25,40,63.75,ink,nil,{0,0,16,24})
    g:box(2,13,8.25,9,24,34,ink)
    g:box(2,14,9,10,24,34,grey,{2,38,12,1})
    g:box(2,14,10,11,24,34,ink,nil,{2,27,12,10})
    local art={2,24,13,14}
    -- Sloping keys and a stepped paper roll housing.
    g:profile({3,11.38,7,12.76,7,11,3,11},25,29.8,art,{art,ink,ink,grey},grey)
    for _,r in ipairs({31,33,35}) do
        g:profile({4,12.08,6,12.77,6,12.21,4,11.47},59.47-r,60.47-r,art,{art,ink,ink,metal},grey)
    end
    g:box(3,8,11,13,31.9,34,ink,{3,27,5,2},{3,25,5,2})
    g:box(4,7,13,14,31,34,grey,{4,27,3,1},{4,24,3,3})
    g:box(4,7,11,13,31,31.9,ink,{4,28,3,2})
    g:profile({8,13.2,12,15,14,14.2,14,11,8,11},28.69,31.9,art,{art,art,art,ink,art},grey)
    g:profile({8,13.37,11,15,12.44,15,15,12.54,15,10.48,8,10.48},31.9,33,art,{art,art,art,art,ink,art},grey)
end

return M
