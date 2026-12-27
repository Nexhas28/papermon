-- Furniture and portable radio from TILESET_TRADITIONAL_HOUSE.
local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local T={}

-- The two bright stripes on the tilted shaft climb one row per two
-- columns. Keep them on the rod, off the horizontal cover underneath.
local function aerial(g,ink,gold,brass)
    local function section(x,radius)
        local function pt(band,d)
            local z=2.03-.12*(x-3)+d*radius
            local row=math.max((band-x)/2,.06+(band-10)*.035)
            return g:point(x,math.max(7,14-row-z),z)
        end
        return {pt(10,.12),pt(12,-.7),pt(13,-.81),pt(14,-.7),
            pt(16,.12),pt(14.5,.75),pt(11.5,.75)}
    end
    local prev=section(2.1,.69)
    g:cap(prev,ink)
    for _,x in ipairs({4.2,6,10,12,13,13.83}) do
        local ring=section(x,math.min(1,.27+(13.83-x)*.29))
        g:join(prev,ring,{ink,gold,brass,ink,ink,brass,ink})
        prev=ring
    end
    g:cap(prev,ink,true)
    g:box(3,5,7,7.44,1,2.95,ink)
    g:box(5,6,7,7.44,1.21,2.7,brass,nil,ink)
end

function T.radio(p)
    local g=G.new(p,14)
    local ink,gold,brass,slate=pixel(0,7),pixel(8,5),pixel(8,2),pixel(1,8)
    g:box(1,14,0,1,0,4,ink)
    g:box(1,14,1,6,.35,4,slate)
    g:box(1,14,6,7,.35,3,slate,nil,gold)
    g:box(1,10,6,7,0,.35,slate,nil,gold)
    g:box(13,14,6,7,0,.35,slate,nil,gold)
    g:box(1,14,6,7,3,4,slate,nil,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+1,1,7,0,4,ink,nil,nil,slate)
    end
    aerial(g,ink,gold,brass)
    -- Separate handwheel, two switches and a tall recessed dial.
    local wheel={3.26,5.75,4.74,5.75,6,4.7,6,3.35,4.74,2.28,3.26,2.28,2,3.35,2,4.7}
    g:profile(wheel,-.1,.35,ink,ink,ink)
    g:profile({3,5.38,5,5.38,5,3.38,3,3.38},-.38,-.1,{3,9,2,2},slate,ink)
    g:box(7,9,4,6,-.04,.35,ink)
    g:box(7,9,2,3,-.04,.35,ink)
    g:box(10,11,2,7.63,0,.35,ink)
    g:box(12,13,2,7.63,0,.35,ink)
    g:box(11,12,2,7.63,.18,.35,ink,{11,6,1,6})
    g:box(14,15,2.2,7.2,-.2,0,slate,{14,7,1,5},ink)
    g:profile({15,7.2,16,7.2,16,2.2,15,2.2},-.2,1.43,ink,ink,ink,
        {15,5.57,16,5.57,16,2.2,15,2.2})
end

-- Caps share a two-step rear bevel. Keep the entire run of diagonal
-- grain at its native spacing and take the front moulding from the next row.
local function lid(g,x,row,w,depth)
    local ink,wood=pixel(x+2,row),pixel(x+2,row+1)
    local y=g.rows-row-depth
    g:box(x,x+w,y-1,y,0,depth-2,wood,{x,row+depth,w,1},{x,row+2,w,depth-2},ink)
    g:box(x+1,x+w-1,y-1,y,depth-2,depth-1,wood,nil,{x+1,row+1,w-2,1},ink)
    g:box(x+2,x+w-2,y-1,y,depth-1,depth,wood,nil,ink,ink,ink)
end

function T.table(p)
    local g=G.new(p,39)
    local ink,wood=pixel(0,32),pixel(1,33)
    lid(g,0,0,32,32)
    g:box(0,32,5,6,0,31,wood,{0,33,32,1})
    g:box(0,32,4,5,0,31,ink)
    for _,x in ipairs({1,26}) do
        for _,d in ipairs({0,27}) do
            local face=d==0 and {x,35,5,3} or wood
            g:box(x,x+5,1,4,d,d+3.75,wood,face)
            g:profile({x,1,x+5,1,x+3.85,0,x+1.15,0},d,d+3.75,ink,ink,ink)
        end
    end
end

-- Plinth with the two exposed bevels and the one-row shadow below.
local function base(g,x,ink,wood)
    g:box(x+1,x+15,0,1,0,7.8,ink)
    g:box(x,x+16,1,2,0,7.8,wood,{x,30,16,1})
end

-- Same two inset doors under the lower bookcase and the shrine.
local function doors(g,ink,wood)
    base(g,0,ink,wood)
    g:box(0,16,2,3,0,7.8,ink)
    g:box(0,16,8,9,0,7.8,ink)
    g:box(7,9,3,8,0,7.8,ink)
    for _,x in ipairs({0,13}) do
        g:box(x,x+3,3,8,0,7.8,wood,{x,24,3,5})
    end
    for _,x in ipairs({3,9}) do
        g:box(x,x+4,3,8,.25,7.8,wood)
        g:box(x+1,x+3,4,6,0,.25,ink)
        g:box(x+1,x+2,5.3,6.7,-.33,0,wood,{x+1,26,1,1},pixel(x+1,25))
    end
end

function T.shrine(p)
    local g=G.new(p,32)
    local ink,wood,gilt=pixel(0,8),pixel(1,12),pixel(3,12)
    doors(g,ink,wood)
    lid(g,0,0,16,8)
    g:box(0,16,9,10,0,7.8,wood,{0,22,16,1})
    g:box(0,16,10,11,0,7.8,ink)
    g:box(4,12,11,22,6.8,7.8,wood,ink)
    g:box(0,16,22,23,0,6.85,wood,{0,9,16,1})
    for _,x in ipairs({0,12}) do
        g:box(x,x+4,11,22,0,7.8,wood,{x,10,4,11})
    end
    -- A stepped pedestal sits inside the recess, behind the two posts.
    g:box(5,11,11,12.7,1.3,5.5,ink,{5,18,6,2})
    g:box(6,10,12.7,14,1.3,5.5,ink)
    g:box(5,11,14,15,1,5.8,wood,{5,16,6,1},ink)
    g:box(6,10,15,15.7,1.3,5.5,ink)
    g:box(6,10,15.7,16.7,1.3,5.5,gilt,nil,ink)
    g:box(7,9,16.7,19.5,1.5,4.5,wood,{7,11,2,3},ink)
end

function T.cabinet(p)
    local g=G.new(p,32)
    local ink,wood=pixel(0,17),pixel(2,22)
    lid(g,0,8,16,8)
    doors(g,ink,wood)
    -- Low bay with two upright clusters and a book lying on the shelf.
    g:box(2,14,9,15,6.75,7.8,wood,ink)
    g:box(2,14,9,10,0,6.75,wood,nil,ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,9,15,0,7,wood,{x,17,2,6})
    end
    for _,v in ipairs({{3,1,19},{5,2,19},{9,4,20}}) do
        local x,w,r=unpack(v)
        g:box(x,x+w,10,31.32-r,.68,5.3,wood,{x,r,w,21.32-r},ink)
    end
    -- Six drawers: split top row, two thin drawers and two deep ones.
    base(g,16,ink,wood)
    lid(g,16,0,16,8)
    for _,x in ipairs({16,29}) do
        g:box(x,x+3,2,23,0,7,wood,{x,9,3,21})
    end
    g:box(19,29,2,23,6,7,wood,ink)
    for _,r in ipairs({9,13,16,19,24,29}) do
        g:box(19,29,31-r,32-r,0,6,ink)
    end
    local function drawer(x,X,r,R)
        g:box(x,X,32-R,32-r,.18,6,wood,{x,r,X-x,R-r},ink)
    end
    drawer(19,23,10,13)
    drawer(24,29,10,13)
    g:box(23,24,19,22,0,6,ink)
    for _,x in ipairs({20,27}) do g:box(x,x+1,20.18,20.98,-.12,.18,ink) end
    for _,r in ipairs({14,17,20,25}) do
        drawer(19,29,r,r<20 and r+2 or r+4)
        if r<20 then
            g:box(23,25,31.15-r,32-r,-.15,.18,ink)
        else
            local y=30-r
            for _,x in ipairs({22,25}) do
                g:box(x,x+1,y-.04,y+1.08,-.27,.18,ink)
            end
            g:box(22.65,25.35,y-.62,y+.11,-.5,-.17,ink)
        end
    end
end

-- Slightly domed cloth with a bound edge. The three lobes are a single
-- print on top of the cushion, with uninterrupted blue fabric underneath.
function T.cushion(p)
    local g=G.new(p,16)
    local ink,blue=pixel(3,0),pixel(14,3)
    local function course(y,l,d,w)
        local r=16-l
        return {g:point(l+w,y,14-d),g:point(r-w,y,14-d),g:point(r,y,14-d-w),
            g:point(r,y,d+w),g:point(r-w,y,d),g:point(l+w,y,d),g:point(l,y,d+w),g:point(l,y,14-d-w)}
    end
    local crown=course(2.84,1,1.82,1.22)
    local top=course(2,0,0,2.1)
    local seam=course(.95,.05,.05,2.05)
    local bottom=course(0,.68,.28,1.57)
    local cloth,corner={1,1,14,13},{0,10,16,4}
    g:fan(crown,g:point(8,3.46,7),cloth)
    g:join(crown,top,{ink,ink,ink,corner,cloth,corner,ink,ink})
    g:join(top,seam,{blue,ink,blue,corner,blue,corner,blue,ink})
    g:join(seam,bottom,ink)
    g:cap(bottom,blue,true)
end

return T
