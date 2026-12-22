-- Game Corner and Prize Exchange. The two roofs share a rear edge.
-- Positions use source pixels north of the door tile's south edge.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local ink,slate,cream=0x52526a,0x7b7b83,0xf6eebd
local brick,ochre,mint=0xde7b52,0xc5b46a,0x83bda4
local purple,lilac=0x836aac,0xdec5ff
local skylight=G.cutBox(8,10,1.15,{{1,1,6,8,.65}})
local arch=G.arch(8,8.5,5,8,18)
local outline=G.arch(16.5,.75,5,8,18)
local fan={{-8,0},{8,0}}
for i=1,11 do
    local angle=math.pi*i/12
    fan[#fan+1]={8*math.cos(angle),8*math.sin(angle)}
end
local transom=G.extrude(fan,2)
local panels={}
local function courses(parts,w,depth)
    -- Stack horizontal sections with a common tangent on each corner.
    local function layer(inset,d,y,h,r,paint,roll)
        local width,length=w-2*inset,depth-2*d
        local key=table.concat({width,length,h,r,roll or 0},":")
        local shape=panels[key]
        if not shape then
            shape=G.panel(width,length,h,r,roll or 0,5)
            panels[key]=shape
        end
        parts:shape(shape,paint,{w/2,y+h/2,-d,pitch=-math.pi/2})
    end
    layer(1,3,0,1,7,{body=ink,front=false})
    layer(1,3,1,5,7,{body=mint,front=false,back=false})
    layer(1,3,6,1,7,{body=0xbde6de,front=false,back=false})
    -- Wrap the four brick courses around both ends. The straight wall
    -- panels cover the bands between the corner tangents.
    for y=7,19,4 do
        layer(1,3,y,2,7,{body=brick,front=false,back=false})
        layer(1,3,y+2,2,7,{body=0xffbb83,front=false,back=false})
    end
    layer(1,3,23,1,7,{body=slate,front=false,back=false})
    layer(.5,1.5,24,1,7,{body=ink,front=false})
    layer(.5,1.5,25,5,7,{body=ochre,front=false,back=false})
    layer(0,1,30,2,8,{body=0xded59c,edge=0xffffee,front=cream},.6)
end

local function lights(parts,w,large)
    -- Pale side reveals avoid broken dark strokes when seen edge-on.
    local paint={body=ochre,left=0xfff6d5,right=0xfff6d5,back=false,
        front=0xeede9c,reveal=0xc5deee,inset=G.art(8,16,8,8,14,.98)}
    for _,x in ipairs(large and {12,28,44,68,84,100} or {12,w-12}) do
        for d=10,large and 32 or 10,22 do
            parts:shape(skylight,paint,{x,32.53,-d,pitch=-math.pi/2})
        end
    end
end

local function marquee(p,parts,c)
    -- Keep the inner opening clear of both the door and its animated overlay.
    for _,x in ipairs({c-12,c+12}) do
        p.box(x-4,0,-4.75,x+4,16,3,ink)
        p.front(x-3,1,-4.8,x+3,16,41,69,6,10,1.1)
    end
    parts:shape(arch,{front=purple,inner=ink,outer=false,back=ink,base=ink},{c,16,1})
    parts:shape(outline,{front=ink,outer=lilac,inner=false,back=ink,base=ink},{c,16,1})
    -- Follow the arch radius exactly. Keep the painted arc out of the
    -- fan so a second stair-stepped edge cannot appear under the rim.
    parts:shape(transom,{body=ink,front=0xd5ac4a},{c,21,3.8})
    for x=-6,6,3 do
        local h=math.sqrt(49-x*x)
        p.box(c+x-.75,21,-4.95,c+x+.75,21+h,-4.8,0xf6ee94)
    end
    for i=0,6 do
        local a=math.pi*i/6
        local x,y=c+12.5*math.cos(a),21+12.5*math.sin(a)
        p.box(x-1,y-1,-5.3,x+1,y+1,-5,0xf6ee94)
    end
end

return function(m,p,b)
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local w,c,large=p.w,p.door+8,b.w==7
    local depth=large and 54 or 38
    p.bounds(1,w-1,3,depth-3,24)
    courses(parts,w,depth)
    lights(parts,w,large)
    -- Use the straight brick courses between the two painted turns.
    local low=b.d*16
    if large then
        p.front(8,7,2.95,c-17,23,8,low-23,c-25,16,1.12)
        p.front(c+17,7,2.95,w-8,23,c+17,low-23,c-25,16,1.12)
        p.front(c-17,7,2.95,c+17,23,17,low-23,2,16,1.12)
        marquee(p,parts,c)
    else
        p.front(8,7,2.95,w-8,23,8,low-23,w-16,16,1.12)
    end
    p.box(c-8,0,1.85,c+8,16,3,0x414a6a)
    p.front(c-8,0,1.8,c+8,16,c-8,low-16,16,16,1.14)
    p.box(c-8,0,.2,c+8,.85,1.85,slate)
end
