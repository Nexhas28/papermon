-- Courses at a layout edge can be split from the entrance that owns
-- them. Read the roof independently, then attach it to any matching
-- elevation in the connected grid. All dimensions below are ROM pixels.
local A={}
local ink,edge=0x424a6b,0x8992a2
local function run(g,x,z,id)
    local w=1
    while w<16 and g:mid(x+w,z)==id+1 do w=w+1 end
    if w<4 or g:mid(x+w,z)~=id+2 then return end
    return w+1
end
local function roof(g,x,z,head,body)
    local w=run(g,x,z,head)
    if not w then return end
    local h=1
    while h<12 and g:mid(x,z+h)==body and run(g,x,z+h,body)==w do h=h+1 end
    return w,h
end
local function entrance(g,x,z,w)
    for i=x,x+w-1 do
        if g:behavior(i,z)==0x65 then return true end
    end
    return false
end

function A.detect(g,x,z,id)
    if id~=0x044 and id~=0x04c and id~=0x2bc and id~=0x2f0 and id~=0x2a4 and id~=0x2a9 then return end
    if not g:covered(x,z) then return end
    local function tile(i,j) return g:mid(x+i,z+j) end
    local function compose(w,d,split,top,part)
        if x+w-1>g.x1 or z+d-1>g.z1 then return end
        return {x=x,z=z,w=w,d=d,top=top,split=split,flat=true,blank=true,annex=part,
            roofRows=math.floor(split/16+.5),type=8,doorX=x+math.floor(w/2),code=id}
    end
    if id==0x2a4 and tile(0,1)==0x2ac and tile(5,1)==0x2ae and tile(0,2)==0x2b4 and tile(5,2)==0x2b6 then
        -- The locked and unlocked doors use different collision data.
        -- The corrugated roof and end panels are common to both states.
        return compose(6,5,55,12,"warehouse")
    elseif id==0x2a9 and tile(6,0)==0x2af and tile(0,1)==0x2b1 and tile(6,1)==0x2b7
        and tile(3,-1)==0x2a6 and tile(3,6)==0x2d3 and z>g.z0 then
        if tile(3,13)==0x30f and z+13<=g.z1 then return end
        -- Only the upper half has streamed in. Keep it a closed volume.
        local b=compose(7,7,80,7,"turret")
        if b then b.z=z-1;b.d=8;b.landmark="tower" end
        return b
    elseif id==0x04c and (not g:covered(x,z-1) or g.source and g:source(x,z)~=g:source(x,z-1)) then
        local w,h=roof(g,x,z,id,id)
        if w and h>=2 and tile(0,h)==0x183 and tile(0,h+2)==0x05c then
            return compose(w,h+4,h*16+15,0,"gateway")
        end
    elseif id==0x044 or id==0x2bc or id==0x2f0 then
        if id==0x2bc and tile(0,-1)==id then return end
        local body=id==0x044 and 0x04c or id==0x2f0 and 0x2f8 or id
        local w,h=roof(g,x,z,id,body)
        if id==0x044 and h and tile(0,h)==0x183 then return end
        if id==0x2f0 and not w and tile(0,1)==body then
            -- A stair header can be drawn over the centre of the first
            -- roof course. Recover its span from the unbroken row below.
            w,h=roof(g,x,z+1,body,body)
            if not w or tile(w-1,0)~=id+2 then return end
            h=h+1
        end
        if w and h>=3 and entrance(g,x,z-1,w) then
            return compose(w,h,h*16-1,1,"rear")
        end
    end
end
-- Return the span hidden by the crown in either streaming state. The
-- terrain pass can reconstruct its backing without changing the UVs.
function A.extend(g,b)
    if b.annex=="turret" then return b.z,b.z+b.d-1 end
    if b.code==0x2cc then
        -- Remove the tower silhouette on both shoulders of its
        -- foundation and continue the visible cliff behind it.
        for _,x in ipairs({b.x-1,b.x+b.w}) do
            for z=b.z,b.z+b.d-1 do
                local c=g:at(x,z)
                if c and c.mid>=0x280 and c.mid<=0x2c7 and c.mid%8==7 then c.buttress=true end
            end
        end
        local f=b.z+b.d
        for i=0,2 do
            local c=g:at(b.doorX+i-1,f)
            if c and c.mid==0x2d3+i then c.unpaint=true end
        end
    end
    local crown=b.z-8
    if b.code~=0x30f or crown<g.z0 then return end
    if g:mid(b.x,crown+1)==0x2a9 and g:mid(b.x+3,crown)==0x2a6 and g:mid(b.x+3,b.z-1)==0x2d3 then
        b.crownRows=b.z-crown
        for z=crown,b.z-1 do for i=b.x,b.x+b.w-1 do
            local c=g:at(i,z)
            -- The outer corners of the first row carry unmodified lawn.
            if z>crown or math.abs(i-b.x-3)<2 then c.unpaint=true end
        end end
        return crown,b.z-1
    end
end

local function warehouse(p)
    local W,H=p.w,26
    p.walls(1.98,W-1.98,3,53,H,2,55,W-4,20)
    p.box(.83,H-2.6,.9,W-.83,H+1.6,55,ink)
    p.front(1,H-2.32,.82,W-1,H+1.65,1,50,W-2,5,1.06)
    p.box(46.55,0,1.91,65.45,22.14,4,0x767986)
    p.front(47,0,1.83,65,21.84,47,63,18,16,1.14)
    p.box(46,.03,.35,66,1.26,3.8,edge)
    for _,x in ipairs({1.7,W-4.1}) do p.box(x,.01,2.36,x+2.4,H,5.25,edge) end
    for _,q in ipairs({{1,32,27.66,39.46,24,24},{32,55,39.46,27.66,12,12}}) do
        local d,D,y,Y,t,h=unpack(q)
        p.roof(.84,W-.84,d,D,y,Y,.84,t,W-1.68,h,1.04)
        for x=4,W-2,8 do
            p.roof(x-.63,x+.63,d,D,y+.47,Y+.47,x-.63,t,1.26,h,1.14)
            for _,s in ipairs({x-.63,x+.63}) do
                if s<x then
                    p.solid(p.v(s,Y+.47,D),p.v(s,y+.47,d),p.v(s,y-.05,d),p.v(s,Y-.05,D),0x935221)
                else
                    p.solid(p.v(s,y+.47,d),p.v(s,Y+.47,D),p.v(s,Y-.05,D),p.v(s,y-.05,d),0x935221)
                end
            end
        end
    end
    for _,x in ipairs({.84,W-.84}) do
        if x==.84 then
            p.tri(p.v(x,27.66,55),p.v(x,39.46,32),p.v(x,27.66,1),5,43,3,21,1,43)
        else
            p.tri(p.v(x,27.66,1),p.v(x,39.46,32),p.v(x,27.66,55),1,43,3,21,5,43)
        end
    end
    p.box(.89,38.94,30.73,W-.89,40.5,33.27,0xad6331)
    p.roof(.92,W-.92,30.71,33.31,40.52,40.52,1,48,W-2,2,1.08)
end
local function rear(p,b)
    -- Keep the threshold clear at the back. The two painted courses
    -- belong to one continuous sheet across the entrance.
    local w,d=p.w,b.d*16
    p.bounds(.71,w-.71,.9,d-2,10.44)
    p.box(.86,0,1,w-.86,9.12,d-2,edge)
    p.box(.55,8.74,.81,w-.55,10.22,d-1,ink)
    p.roof(.56,w-.56,.84,d-1,10.24,10.24,1,1,w-2,d-2)
end
local function cycles(p)
    local w=p.w
    p.bounds(1.14,w-1.14,4.2,57,38)
    p.box(1.14,0,4.2,w-1.14,38,57,0xa5a5b5)
    p.front(1.14,17,4.11,w-1.14,38,1.14,56,w-2.28,7.89,1.05)
    p.front(1.14,.4,4.11,w-1.14,17,1.14,87,w-2.28,9,1.07)
    -- Cut the lower floor back beneath the stripe, leaving the full
    -- width of both entrances visible past the outer support poles.
    p.box(11,0,3.53,w-11,19.87,4.15,ink)
    p.front(11,1.39,3.47,w-11,19.65,11,88,w-22,3.96,1.12)
    for _,x in ipairs({7.75,w-11}) do
        p.box(x,.21,2.06,x+3.25,20.06,4.37,edge)
        p.box(x-.28,.12,1.38,x+3.53,2.41,4.51,ink)
    end
    p.box(10.98,0,-1.53,w-10.98,1.39,4.18,edge)
    p.box(11.02,1.39,-1.21,w-11.02,1.74,4.08,0xa5a5b5)
    for _,x in ipairs({10,26,42}) do
        p.box(x-.21,26.28,3.24,x+11.47,33.17,4.38,ink)
        p.front(x,26.49,3.17,x+11.21,33.07,x,64,11.21,7,1.12,14)
    end
    p.box(.54,37.31,2.29,w-.54,39.12,58.6,edge)
    p.box(.93,38.97,2.77,w-.93,40.61,58.1,0xd1d3df)
    p.roof(3.2,w-3.2,5,55.78,40.67,40.67,5.03,13.07,w-10.06,37.77,1.06)
    -- Use only the sloping striped canvas, without the pavement and
    -- support legs painted into the two tiles underneath the awning.
    for _,x in ipairs({5.22,w-7.11}) do
        p.box(x,0,-6.47,x+1.89,16.56,-4.58,ink)
        p.box(x+.46,.67,-6.56,x+1.56,16.58,-5.43,edge)
    end
    p.roof(3.1,w-3.1,-6.84,4.49,20.16,23.96,3.1,73,w-6.2,7.02,1.14)
    p.front(3.1,16.57,-6.87,w-3.1,20.18,3.1,80,w-6.2,6.99,1.14)
    for _,x in ipairs({3.1,w-3.1}) do
        if x==3.1 then
            p.tri(p.v(x,23.96,4.49),p.v(x,20.16,-6.84),p.v(x,16.57,-6.84),6,74,6,76,6,84)
            p.tri(p.v(x,16.57,4.49),p.v(x,23.96,4.49),p.v(x,16.57,-6.84),6,84,6,74,6,84)
        else
            p.tri(p.v(x,20.16,-6.84),p.v(x,23.96,4.49),p.v(x,16.57,-6.84),6,76,6,74,6,84)
            p.tri(p.v(x,23.96,4.49),p.v(x,16.57,4.49),p.v(x,16.57,-6.84),6,74,6,84,6,84)
        end
    end
end
function A.draw(p,b)
    if b.annex=="rear" then rear(p,b)
    elseif b.annex=="warehouse" then warehouse(p)
    elseif b.code==0x296 and b.tail then cycles(p)
    else return false end
    return true
end
return A
