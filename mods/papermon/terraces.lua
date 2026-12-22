-- Mint tiled tenements. Depth in the building builder runs north from
-- the doorstep, while Parts measures Z south from the same origin.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local ink,slate,mint=0x414a6a,0x7b7b83,0x73ac94
local rim,olive=0xd5dea4,0x8b945a
local casing=G.cutBox(24,21,3,{{4,0,16,16}})
-- The cap overhangs the shaft by one pixel. Use only the four
-- fascia rows on its front, leaving the painted roof shadow behind.
local cap=G.cutBox(22,20,5,{{3,3,16,14,1.5}})
local function chimney(p,parts,u,h,depth)
    local x,d=u+12,depth-22
    p.box(x-10,h+3,d+1,x+10,h+6,d+19,ink)
    p.front(x-9,h+4,d+.95,x+9,h+6,u+3,28,18,1,1.1)
    parts:shape(cap,{body=ink,front=G.art(u+1,8,22,16,10,1.08),
        base=G.art(u+1,28,22,-4,10,1.1),reveal=ink,inset=false},
        {x,h+8.5,-d,pitch=-math.pi/2})
    p.roof(x-8,x+8,d+3,d+17,h+9.5,h+9.5,u+4,14,16,8)
end
local parapets={}

local function deck(p,parts,b,h,depth)
    local w=p.w
    if not parapets[w] then
        parapets[w]=G.cutBox(w,depth,5,{{5,5,w-10,depth-10,2}})
    end
    -- Rotate the opening skyward. The recessed floor carries unbroken
    -- eight-pixel courses even under the footprint of a roof vent.
    parts:shape(parapets[w],{body=olive,front=rim,reveal=slate,back=ink,inset=olive},
        {w/2,h+2.5,-1,pitch=-math.pi/2})
    for x=6,w-7,24 do
        local width=math.min(24,w-6-x)
        for d=7,depth-6,16 do
            local span=math.min(16,depth-5-d)
            p.roof(x,x+width,d,d+span,h+3.06,h+3.06,7,32-span,width,span)
        end
    end
    p.box(0,h-1,1,w,h,depth+1,ink)
    p.front(0,h,.95,w,h+5,0,b.w==4 and 38 or 54,w,5,1.08)
    for _,x in ipairs({0,w-1}) do
        p.box(x,h+5,1,x+1,h+5.25,depth+1,ink)
    end
    p.box(1,h+5,depth,w-1,h+5.25,depth+1,slate)
    p.box(1,h+5,depth-1,w-1,h+5.25,depth,0xf6f6ff)
    for _,q in ipairs(b.equipment or {}) do chimney(p,parts,q.u,h,depth) end
end

local function entrance(p,parts,low)
    local x=p.door
    parts:shape(casing,{body=mint,front=G.art(x-4,low-21,24,21,10,1.12),reveal=ink},
        {x+8,0,-1.7})
    p.front(x,0,2,x+16,16,x,low-16,16,16,1.14)
    p.box(x,0,0,x+16,.8,2.1,slate)
end

local function window(p,x,y,t)
    -- The dark surround is two pixels wide on each side of the glass.
    p.box(x,y,1.8,x+13,y+9,3.1,0x5a5a73)
    p.front(x+2,y+1,1.74,x+11,y+8,x+2,t+1,9,7,1.18,14)
    p.box(x,y-2,1.25,x+13,y,3.1,0xacbdcd)
    p.front(x,y-2,1.19,x+13,y,x,t+9,13,2,1.12)
end

return function(m,p,b)
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local w,v=p.w,p.v
    local tall=w>64
    local top=tall and 60 or 44
    local low=b.d*16
    -- Only the top four pixels of the last elevation survive behind
    -- the next roof. Use those brick pixels to close its hidden wall.
    local clipped=low==top+4
    local h=clipped and 18 or low-top
    local depth=b.deckDepth and b.deckDepth+4 or tall and 60 or 44
    p.bounds(1,w-1,3,depth-1,h)
    p.box(1,0,3.1,w-1,h-(b.deckDepth and 14 or 1),depth-1,mint)
    if clipped then
        -- The source cuts through the glass. Keep the exposed lintel and
        -- pane tops at native pitch and carry the siding down behind the roof.
        p.front(1,h-4,3,w-1,h,1,top,w-2,4,1.1)
        p.front(1,0,3,w-1,h-4,22,top,6,4)
        for _,x in ipairs({9,w-23}) do
            p.box(x,h-4,1.8,x+13,h-1,3.1,0x5a5a73)
            p.front(x+2,h-4,1.74,x+11,h-2,x+2,top+2,9,2,1.18,14)
        end
    else
        p.front(1,0,3,w-1,h,1,top,w-2,h,1.1)
    end
    for _,x in ipairs({1,w-6}) do
        p.box(x,0,2,x+5,h-1,depth,0x6a948b)
        local side=x==1 and .95 or w-.95
        local first,dir=x==1 and depth or 2,x==1 and -1 or 1
        -- Sample only the brick strip clear of both the door and window.
        local u=tall and 22 or 36
        for d=0,depth-3,4 do
            local span=math.min(4,depth-2-d)
            local a,c=first+d*dir,first+(d+span)*dir
            p.skin(v(side,h,a),v(side,h,c),v(side,0,c),v(side,0,a),u,top,span,low-top,.95)
        end
        p.front(x,0,1.94,x+5,h,x,top,5,low-top,1.12)
    end
    if w==112 then
        for _,x in ipairs({29,69}) do
            p.box(x,0,2,x+14,h-1,3.1,mint)
            p.front(x,0,1.94,x+14,h,x,top,14,h,1.1)
        end
    end
    if not clipped then
        local bays=tall and 3 or 2
        for t=top+1,low-12,16 do
            local y=low-t-9
            -- Repeat a complete storey on the rear, without a second door.
            local d=depth-.95
            p.skin(v(w-6,y+10,d),v(6,y+10,d),v(6,y-6,d),v(w-6,y-6,d),6,top,w-12,16,.91)
            for i=0,bays-1 do
                local x=9+i*(w-32)/(bays-1)
                if b.blank or y>=16 or x>=p.door+16 or x+13<=p.door then window(p,x,y,t) end
            end
        end
        if not b.blank then entrance(p,parts,low) end
    end
    if b.deckDepth then p.box(0,h-1,.85,w,h-.15,4,ink)
    else deck(p,parts,b,h,depth) end
end
