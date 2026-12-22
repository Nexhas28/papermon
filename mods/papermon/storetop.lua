-- Department store roof. The 80-pixel terrace interrupts the six rows
-- of metal grating. Keep the two wings clear of its painted silhouette.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local ink,steel,deck=0x414a6a,0x7b7b83,0x94a4b4
local white,light=0xf6f6ff,0xcddeee
local outline=G.panel(144,90,4,6,0,1)
local eave=G.panel(142,89,5,5,1,1)
local border=G.panel(134,81,1,3,0,1)
local sheet=G.panel(132,79,1,2,0,1)
local room=G.cutBox(80,11,54,{{8,2,64,7,1.5}})
local court=G.cutBox(80,54,2,{{6,6,68,42,1}})

local function rail(p,h)
    local function post(x,d)
        p.box(x-1.5,h,d-1,x+1.5,h+7,d+1,ink)
        p.box(x-.5,h,d-1.1,x+.5,h+7,d+1.1,steel)
    end
    for _,d in ipairs({20,66}) do
        for x=40,104,8 do post(x,d) end
        p.box(35,h+6,d-1.5,109,h+8,d+1.5,ink)
        p.box(36,h+8,d-.5,108,h+8.25,d+.5,0x73cda4)
    end
    for _,x in ipairs({35,109}) do
        for d=20,66,23 do post(x,d) end
        p.box(x-1.5,h+6,21.5,x+1.5,h+8,64.5,ink)
        p.box(x-.5,h+8,19.5,x+.5,h+8.25,66.5,0x73cda4)
    end
end

local function terrace(p,parts,h)
    p.box(32,h,16,112,h+1,70,ink)
    parts:shape(room,{body=deck,reveal=steel,inset=false},{72,h+1,-43})
    -- The glass sits behind the frame. Only the eight blue panes use
    -- the reflective material, leaving the uprights opaque.
    p.box(40,h+3,17.5,104,h+10,17.75,ink)
    p.front(40,h+3,17.42,104,h+4,40,51,64,1)
    for x=41,97,8 do
        p.front(x,h+4,17.35,x+6,h+8,x,46,6,4,1.14,14)
    end
    parts:shape(court,{body=light,front=white,reveal=ink,inset=ink},
        {72,h+13,-16,pitch=-math.pi/2})
    -- Keep a pixel of dark trim visible even when looking straight down
    -- the long sides of the recess.
    p.box(39,h+13,23,105,h+13.15,63,0xe6dea4)
    rail(p,h+14)
end

return function(m,p,b,h,depth)
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local function layer(shape,paint,y,d)
        parts:shape(shape,paint,{72,h+y,-d,pitch=-math.pi/2})
    end
    layer(outline,0x52526a,1,depth-90)
    layer(eave,{body=0xb494de,edge=0xdec5ff,front=0xeee6ff,back=ink},1.5,depth-89)
    layer(border,steel,4.5,depth-85)
    layer(sheet,deck,5,depth-84)
    for _,x in ipairs({9,112}) do
        for i=0,5 do
            local d=16+i*11
            p.box(x,h+5.5,d,x+23,h+6,d+8,steel)
            p.roof(x,x+23,d,d+8,h+6.05,h+6.05,x,10,23,6)
        end
    end
    terrace(p,parts,h+5.5)
end
