-- A cliff edge stamp already contains both the sandy lip and the rock
-- below it. Fold the stamp along those breaks, keeping its map-space
-- UVs intact through straight runs, stair openings and both turns.
local _,module=...
local Water,Mesh,Outcrops=module("water"),module("mesh"),module("outcrops")
local Art,Strata=module("art"),module("strata")
local C=module("contour")
local RidgeWall=module("ridgewall")
local Tiers,Outskirts=module("tiers"),module("outskirts")
local B={}

-- In model pixels, art rows = Z * depth + Y * rise at the field pitch.
-- Fit a complete course once. Zoom and perspective must never move it.
function B.rise(g)
    local px=Mesh.cellPixels
    local y=(px-px*Mesh.viewDepth(g))/Mesh.indoorRise
    return math.floor(y+.5)/px
end

-- Each edge is either a level (0 at the foot, 1 on top), or the
-- profile it shares with the next stamp. A back rim starts a new
-- formation even when the previous face ends on the same grid line.
local shapes={}
local function shape(ids,n,e,s,w)
    local edges={n,e,s,w}
    for _,id in ipairs(ids) do shapes[id]=edges end
end
shape({0x71,0x291,0x2cf},1,1,1,1)
shape({0x69,0x6c,0x81,0x289,0x2d7,0x2dc,0x338},"back",1,1,1)
shape({0x68,0x6b,0x80,0x288,0x2fe,0x2db,0x330},"back",1,"west",0)
shape({0x6a,0x6d,0x82,0x28a,0x2ff,0x2dd,0x32f},"back",0,"east",1)
shape({0x70,0x73,0x88,0x290},"west",1,"west",0)
shape({0x72,0x75,0x8a,0x292},"east",0,"east",1)
shape({0x78,0x7b,0x90,0x298},"west","face",0,0)
shape({0x7a,0x7d,0x92,0x29a},"east",0,0,"face")
shape({0x79,0x7c,0x299},1,"face",0,"face")
shape({0xb2,0x29b},1,"face","east",1)
shape({0xb3,0x29c},1,1,"west","face")

shape({0xba},"east","back",1,1)
shape({0xbb},"west",1,1,"back")

-- Slots are local to the type of rock. In particular a secondary
-- outdoor tile can have exactly the same number as a cave wall.
-- Resolve ownership before interpreting a slot, even on a connected
-- patch that spans several palettes.
local function aliases(ids)
    local result={}
    for id,reference in pairs(ids) do result[id]=shapes[reference] end
    return result
end
local field=aliases({
    [0x98]=0x68,[0x99]=0x69,[0x9a]=0x6a,[0xa0]=0x70,[0xa1]=0x70,[0xa2]=0x72,
    [0xa8]=0x78,[0xaa]=0x7a,[0x1f1]=0x70,[0x1f2]=0x72,[0x1f3]=0x70,[0x1f4]=0x72,
    [0x1f5]=0x70,[0x1f6]=0x72,
    -- The crown of a pine on the level below covers part of the face.
    [0xb4]=0x79,[0xb5]=0x79,[0xb6]=0x79
})
local cave=aliases({
    [0x2a3]=0xba,[0x2a4]=0xbb,[0x2c3]=0x298,[0x2c4]=0x299,[0x2c5]=0x29a,
    [0x2c6]=0x290,[0x2c7]=0x292
})
local reference={0x291,0x290,0x292,0x299,0x289,0x288,0x28a,0x298,0x29a,0x29b,0x29c,0x2a3,0x2a4}
local function caveStamp(ts,id)
    local t=Art.tile(ts,id)
    if not t then return end
    if t.caveStamp==nil then t.caveStamp=Art.matchRock(ts,t,reference) end
    return shapes[t.caveStamp] or cave[t.caveStamp]
end
local function rockEdges(pair,id)
    if id<0x200 then return shapes[id] or field[id] end
    return shapes[Strata.profile(pair,id)]
end
-- A tall building can hide several complete rows of cliff. Follow the
-- exposed shoulders only across solid cells, never across a walking lane.
local function backing(g,x,w,z)
    local left,right=g:at(x-1,z),g:at(x+w,z)
    if not left or not right or left.void or right.void or not g:blocked(x-1,z) or not g:blocked(x+w,z) then return end
    local a,b=rockEdges(left.pair,left.mid),rockEdges(right.pair,right.mid)
    if not a or not b then return end
    for i=x,x+w-1 do
        local c=g:at(i,z)
        if not c or c.void or not g:blocked(i,z) or c.water or c.steps or c.deck then return end
    end
    -- A rear corner and a returning flank enclose the outside rim.
    -- Two rear corners one course higher meet over stone, not grass.
    if a[2]==1 and b[4]==1 then
        if a[1]=="back" and b[1]=="back" then return 0x6c end
        return 0x71
    end
    if a[1]=="back" and a[2]==1 and b[4]=="back" or a[2]=="back" and b[1]=="back" and b[4]==1 then
        return 0x69
    end
end

function B.backfill(g,x,w,first,last)
    for z=first,last do
        local stamp=backing(g,x,w,z)
        if stamp then
            for i=x,x+w-1 do
                local c=g:at(i,z)
                c.unpaint,c.plate=nil,nil
                c.buttress,c.eave,c.rockStamp,c.joinStamp=true,true,stamp,stamp
            end
        end
    end
end

-- Only straight, unbroken faces and flanks can supply a distance
-- to a known landing or waterline. A turn has a variable edge.
function B.shelf(pair,id,behavior,indoor,ts)
    if not indoor and Water.wet(behavior) then return "water" end
    local edges
    if indoor then edges=cave[id] or shapes[id] or ts and caveStamp(ts,id)
    else edges=rockEdges(pair,id) end
    if edges==shapes[0x79] then return "face" end
    if edges==shapes[0x70] then return "west" end
    if edges==shapes[0x72] then return "east" end
end
-- A stair through solid rock climbs one course per row.
-- Check the exposed edge on the side facing the opening. The same
-- step behaviour also appears on docks and decorative thresholds.
function B.stairEdge(pair,id,side,indoor,ts)
    local edges=rockEdges(pair,id)
    if ts and not indoor and not edges then edges=shapes[Outcrops.stamp(ts,id)] end
    if indoor and not edges then edges=cave[id] or shapes[id] or caveStamp(ts,id) end
    -- Two flanks with their feet at the opening hold a flight that
    -- descends between them, away from the landing in front.
    if edges and not indoor and edges[side]==0 and edges[6-side]==1 then return -1 end
    return edges and edges[side]=="face"
end
-- The middle of a tall wall can have a different pattern from its
-- crest. A repeated row of almost entirely face colours is still a
-- slope, even when enclosed by rock on every side.
local function wallBody(ts,id,geology)
    local t=Art.tile(ts,id)
    if not t then return end
    if t.wallBody==nil then
        local face,cap=Art.tile(ts,geology.wall),Art.tile(ts,geology.top)
        if not (face and cap) then return end
        local ink={}
        for j=0,15 do for i=0,15 do ink[Art.pixel(ts,face,i,j)]=true end end
        for j=0,15 do for i=0,15 do ink[Art.pixel(ts,cap,i,j)]=nil end end
        local n=0
        for j=0,15 do for i=0,15 do if ink[Art.pixel(ts,t,i,j)] then n=n+1 end end end
        t.wallBody=n>=224
    end
    return t.wallBody
end
-- A second 3x3 bank can repeat the original shapes over rock rather
-- than soil. Verify the whole family: a single rear corner can look
-- more like a flat cap than its ground-level counterpart.
local function upperBank(ts,id,geology)
    local col=id%8
    if col>2 or not geology.floor then return end
    geology.upperBanks=geology.upperBanks or {}
    local banks=geology.upperBanks
    if banks[id]~=nil then return banks[id] end
    banks[id]=false
    local cap,floor=Art.tile(ts,geology.top),Art.tile(ts,geology.floor)
    if not cap or not floor then return end
    local function matches(tile,ref)
        if not tile or not ref then return false end
        local misses=0
        for j=0,15 do for i=0,15 do
            local ink=Art.pixel(ts,ref,i,j)
            if ink==Art.pixel(ts,floor,i,j) then ink=Art.pixel(ts,cap,i,j) end
            if ink~=Art.pixel(ts,tile,i,j) then
                misses=misses+1
                if misses>8 then return false end
            end
        end end
        return true
    end
    for row=-1,1 do
        local centre=id-col+1-row*8
        local t=Art.tile(ts,centre)
        if t~=cap and matches(t,cap) then
            local complete=true
            for _,d in ipairs({-9,-8,-7,-1,1,7,8,9}) do
                if not matches(Art.tile(ts,centre+d),Art.tile(ts,geology.top+d)) then
                    complete=false
                    break
                end
            end
            if complete then
                for j=-1,1 do for i=-1,1 do
                    local offset=j*8+i
                    banks[centre+offset]=shapes[geology.top+offset]
                end end
                return banks[id]
            end
        end
    end
end
-- For a new rock palette, first try the intact part of the stamp.
-- If the entire pattern changes, use the exposed sides of the solid
-- formation. A narrow pillar with opposing faces needs a full contour.
local moon="general__rom_082d4bfc"
local function caveProfile(g,x,z,c,rock)
    if c.springWall then return shapes[0x299] end
    -- The exit light is painted into the rear rim, not a raised fixture.
    if c.beacon then return shapes[0x289] end
    -- An inscription replaces the painted face between two sections
    -- of wall. Its sign is separate, but the rock continues behind it.
    if c.panel then
        local a,b=g:at(x-1,z),g:at(x+1,z)
        local wall=g.geology.wall
        if a and b and a.crag and b.crag and a.mid==wall and b.mid==wall then
            c.joinStamp=wall
            return shapes[0x299]
        end
        return
    end
    if c.outlet or c.entry then return end
    -- This sheet paints a ridge top as a rear rim and a front lip on
    -- separate stamps. Both belong to the one flat top above the face.
    if c.pair==moon then
        if c.mid==0x2df then return shapes[0x289] end
        if c.mid==0x2c2 and g:mid(x,z+1)==0x2e4 then return shapes[0x291] end
        if c.mid==0x2e4 and (g:mid(x,z-1)==0x2c2 or g:mid(x,z-1)==0x2e4) then return shapes[0x299] end
    end
    local ts=g.sources[c.pair]
    local upper=upperBank(ts,c.mid,g.geology)
    if upper then
        c.upperBank=true
        return upper
    end
    local stamp=caveStamp(ts,c.mid)
    if stamp then return stamp end
    if (g:mid(x,z-1)==c.mid or g:mid(x,z+1)==c.mid or g:mid(x-1,z)==c.mid or g:mid(x+1,z)==c.mid)
        and wallBody(ts,c.mid,g.geology) then
        return shapes[0x299]
    end
    local function solid(i,j)
        local n=g:at(i,j)
        return not n or n.void or n.plate or rock(g,i,j)
    end
    local w,e=solid(x-1,z),solid(x+1,z)
    local n,s=solid(x,z-1),solid(x,z+1)
    if not (w or e) or not (n or s) then return end
    local row=not n and 0x288 or not s and 0x298 or 0x290
    return shapes[row+(not w and 0 or e and 1 or 2)]
end
local function profile(g,x,z,c,rock,gaps)
    if g.cave and c.void then return end
    if g.cave and c.mouth and c.crag and g.geology and g.geology.wall and g:at(x,z+1) and g:at(x,z+1).entry then
        c.bankDoor,c.mouth=true,nil
        return shapes[0x299],g.geology.wall
    end
    if c.steps or c.apron or c.infill or c.unpaint or c.deck or c.slant or c.form or c.entry then return end
    local id=c.mid
    local ash=Strata.profile(c.pair,id)
    if g.outdoor and id==0xa9 then
        c.bankDoor=true
        return shapes[0x79],0x79
    end
    if ash and id==0x346 then c.bankDoor=true
    elseif c.plate then return end
    if ash then return shapes[ash],0x35c end
    if g.outdoor then
        if g.building and g.building[g.key(x,z)] and not c.eave then return end
        if not rock(g,x,z) then
            -- A passable rock stamp between two painted fronts has
            -- room for the returning face behind its walking centre.
            if field[id] and c.coll==0 and not c.water then
                local function flank(i,side)
                    local n=g:at(i,z)
                    local e=n and (shapes[n.mid] or field[n.mid])
                    return e and e[side]=="face" and rock(g,i,z)
                end
                local floor=g:at(x,z+1)
                if floor and floor.coll==0 and not floor.water and rock(g,x,z-1) and flank(x-1,2) and flank(x+1,4) then
                    c.walkToe,c.joinStamp=true,0x79
                    return shapes[0x79],0x79
                end
            end
            return
        end
        -- A shore stamp contains both water and the rear of a dry bank.
        -- Its southern edge must use the exact profile of the next row.
        if id==0x117 or id==0x11f or id==0x10f or id>=0x214 and id<=0x216 then
            local left=id==0x117 or id==0x214
            local right=id==0x11f or id==0x216
            c.shoreWater=id<0x200 and 0x12b or 0x10d
            return shapes[left and 0x68 or right and 0x6a or 0x69],0x7c
        end
        if c.portal then return shapes[0x7c],0x7c end
        if id<0x200 then
            -- The pine is drawn as a tree. Fold clean rock behind it.
            if id>=0xb4 and id<=0xb6 then c.joinStamp=0x79 end
            return shapes[id] or field[id],0x7c
        end
        if c.buttress and (id>=0x2db and id<=0x2dd or id==0x330 or id==0x338 or id==0x32f) then
            return shapes[id],0x7c
        end
        if c.rockStamp then return shapes[c.rockStamp],0x7c end
        -- Scenery can replace the art of an otherwise continuous
        -- ridge. Recover only the section the neighbouring rock proves.
        local left,right=g:at(x-1,z),g:at(x+1,z)
        local a=left and rockEdges(left.pair,left.mid)
        local b=right and rockEdges(right.pair,right.mid)
        if c.buttress and g.building and (a and a[2]==1 and g.building[g.key(x+1,z)]
            or b and b[4]==1 and g.building[g.key(x-1,z)]) then
            c.interior=true
            return shapes[0x71],0x7c
        end
        if a and b and a[2]=="face" and b[4]=="face" and rock(g,x-1,z) and rock(g,x+1,z) then
            gaps[#gaps+1]={c,x,z}
        end
    elseif c.crag and not c.rockScale and not c.mouth and not g.geology.built then
        if g.geology.top==0x351 then return end
        if shapes[id] and (id>=0x288 and id<=0x29c or id==0x2cf or id==0x2d7 or c.wetCorner) then
            return shapes[id],g.geology.wall
        end
        return cave[id] or caveProfile(g,x,z,c,rock),c.rockFace or g.geology.wall
    end
end

-- The rear corners in the outdoor sheet include an apron of grass,
-- sand or water. Follow a rounded shoulder from the back to the side
-- profile. Keep the apron at ground level and take the rock from the
-- uninterrupted side and cap stamps, including on the stacked tiers.
local shoulder={
    -- depth, foot, intermediate point, crest (in source pixels)
    {0,6,9,14}, {3,4,8,13}, {8,2.5,7.5,13}, {16,2,7.5,13}
}
-- Where the rock ends between two paths the drawing comes to a
-- point. Keep the notch in the turf, then open out into the ordinary
-- cross section at the next flank.
local spur={
    {0,14,15,15.75}, {4,10,12,14.5}, {9,6,9.5,13.5}, {14,3,8,13}, shoulder[4]
}
-- Blend the side normal into the flat cap as the crest turns.
-- At the bottom edge it is identical to the next straight slope.
local function slopeNormal(p,depth,height,h,mirror)
    local tilt=h*16/11*(1-(1-depth)^2*height^2)
    local turn=(1-depth)^2*.55
    local nx,nz=tilt*(mirror and 1 or -1),-tilt*turn
    local len=math.sqrt(nx*nx+1+nz*nz)
    p[6],p[7],p[8]=nx/len,1/len,nz/len
end

-- Spread the rise across both rows of the nested formation. The
-- cross section is identical on the two sides of the shared edge.
local function stacked(lower,upper,h)
    return lower and upper and lower.bankEdges and upper.bankEdges and lower.bankFace==upper.bankFace
        and lower.bankEdges==shapes[0x69] and upper.bankEdges[1]=="back" and upper.bankBase==lower.bankBase+h
end
-- How far the two rows share the rise on either side of a column. The
-- ramp levels out over the last cell, so it never ends in an upright
-- wedge beside a rim or a turn that stands on a single course.
local function ramps(g,x,z,h)
    local lower=g:at(x,z)
    if not stacked(lower,g:at(x,z+1),h) then return 0,0 end
    local function side(dir)
        local n=g:at(x+dir,z)
        return (not n or n.bankBase==lower.bankBase and stacked(n,g:at(x+dir,z+1),h)) and 1 or 0
    end
    return side(-1),side(1)
end

local function backSlope(m,g,x,z,c,base,h)
    local upper=g:at(x,z+1)
    if not stacked(c,upper,h) then return end
    local u,v=g:sampleOr(c.bankFace==0x35c and 0x351 or 0x71,x,z,c.pair)
    local mirror=upper.bankEdges[3]=="east"
    local y=base+h
    -- The middle rim of three starts where the first ramp ended.
    local west,east=ramps(g,x,z-1,h)
    local left,right=ramps(g,x,z,h)
    local function rear(i) return y-(west+(east-west)*i/16)*h/2 end
    local function band(i,j,a,b)
        if mirror then i,j,a,b=16-j,16-i,b,a end
        local l,r=x+i/16,x+j/16
        local start=#m.vertices
        m:quad({l,rear(i),z},{r,rear(j),z},{r,y+b*h/2,z+1},{l,y+a*h/2,z+1},u+i/16,v,(j-i)/16,1,1,nil,21)
        for k=start+1,start+4 do
            local p=m.vertices[k]
            if p[2]>y then slopeNormal(p,0,(p[2]-y)*2/h,h/2,mirror)
            else p[6],p[7],p[8]=0,1,0 end
        end
    end
    if upper.bankEdges[3]==1 then
        band(0,16,left,right)
    else
        local _,foot,mid,top=unpack(shoulder[1])
        band(0,foot,0,0)
        band(foot,mid,0,.75)
        band(mid,top,.75,1)
        band(top,16,1,mirror and left or right)
    end
    return true
end

local function bankRise(g,c)
    return c.bankRise or c.lowBank or g.bankHeight
end
-- A tall ledge in front of a trail needs room for its reverse face.
-- Leave two pixels of relief at the back, then use the field pitch to
-- inset the crest. The walking surface on either side stays put.
local function setback(foot,top)
    local run=(top-foot-2/16)*Mesh.indoorRise/Mesh.outdoorDepth
    return math.max(0,math.min(15,math.floor(run*16+.5)))
end
-- A face can extend several tiles below its shoulder. Repeat the
-- same stamp in short bands so each edge retains native pixel scale.
local function wallStrip(m,left,right,low,high,ul,ur,v)
    local count=math.ceil(math.max(left[2]-low[2],right[2]-high[2]))
    if count==0 then return end
    local dl,dr=(left[2]-low[2])/count,(right[2]-high[2])/count
    for _=1,count do
        local bl={left[1],left[2]-dl,left[3]}
        local br={right[1],right[2]-dr,right[3]}
        m:tri(left,right,br,ul,v,ur,v,ur,v+dr,1,nil,21)
        m:tri(left,br,bl,ul,v,ur,v+dr,ul,v+dl,1,nil,21)
        left,right=bl,br
    end
end
local function rear(m,g,x,z,c,mirror,base,h)
    local id=c.joinStamp or c.mid
    local volcanic=c.bankFace==0x35c
    local cap=volcanic and 0x351 or 0x71
    local flank=volcanic and (mirror and 0x355 or 0x353) or (mirror and 0x75 or 0x73)
    local sea=c.shoreWater and not c.bankEnd
    -- Single channel turns use the ordinary folded shoulder. Only the
    -- exposed side is water, just as on a continuous diagonal run.
    local channel=c.rockStamp and (id==0x27a or id==0x27c)
    local wet=sea or id==0x2db or id==0x2dd or id==0x370 or id==0x372
    -- The ground around the shoulder is whatever its stamp shows there.
    local margin=not (wet or channel) and Art.margin(g,c)
    local grass=margin==1 or id==0x68 or id==0x6a or id==0x360 or id==0x362
    local sand=not grass and (margin or id==0x80 or id==0x82 or id==0x35e or id==0x36c)
    local neighbour=g:at(x+(mirror and 1 or -1),z)
    -- Both ends of the outside edge can already sit on the crest.
    -- Keep the painted curve flush with that landing. An exposed
    -- corner still needs the full shoulder and apron below.
    local north=g:at(x,z-1)
    local toe=mirror and 2 or 1
    -- A nested corner can start inside a cap that is already as high.
    local function level(n,side)
        return n and n.bankEdges and n.bankEdges[side]==1 and n.bankBase+bankRise(g,n)==base+h
    end
    if not (wet or c.bankEnd) and (level(north,3) and level(neighbour,mirror and 4 or 2)
        or north and north.plate==base+h and c.raisedToes and c.raisedToes[toe+2]
        and (c.raisedToes[toe] or neighbour and neighbour.plate==base+h)) then
        m:floor(x,z,1,1,base+h)
        return true
    end
    local outer=grass and 8 or sand and (Art.rim(g,c) or 0xd9) or cap
    local ground=base
    if (grass or sand) and neighbour and not neighbour.weld then
        ground=math.min(base,neighbour.plate or 0)
    end
    -- A raised apron belongs to the lateral landing. It cannot
    -- descend to a lower trail running behind the entire terrace.
    local path=c.backFoot and ground<=c.backFoot and c.backFoot
    local run=path and setback(path,base+h)
    local inside=path and g:at(x+(mirror and -1 or 1),z)
    local landing=inside and not inside.bankEdges and inside.plate==base+h
    local rows=(path or c.pointed) and spur or shoulder
    local function point(i,j,y)
        if sea then
            local t=1-j/16
            y=base+(y-base)*(1-.45*t)
            j=j+.42*t*(16-i)
        elseif run and j<run and y>path and not (landing and i==16) then
            y=path+(y-path)*j/run
        end
        if c.bankEnd and j==16 then y=c.bankEnd end
        return {x+(mirror and 16-i or i)/16,y,z+j/16}
    end
    local u,v,kind,shade
    local function material(mid)
        local a,b=g:sampleOr(mid,x,z,c.pair)
        u,v=a-x,b-z
        kind=mid==outer and (grass or sand) and 5 or 21
        shade=mid==flank and 1.09 or 1
    end
    local function triangle(a,b,d)
        if mirror then b,d=d,b end
        m:tri(a,b,d,u+a[1],v+a[3],u+b[1],v+b[3],u+d[1],v+d[3],shade,nil,kind)
    end
    local function strip(a,b,d,e)
        triangle(a,b,d)
        triangle(a,d,e)
    end
    local layered=stacked(g:at(x,z-1),c,h)
    local low,mid,high={},{},{}
    for k,row in ipairs(rows) do
        local j,i,q,r=unpack(row)
        low[k]=point(i,j,base)
        local rise=layered and h*(.5+j/32) or h
        mid[k]=point(q,j,base+rise*(.5+.25*(1-j/16)^2))
        high[k]=point(r,j,base+rise)
    end
    -- Match the complete edge of the next cell without a T junction
    -- through the last segment of the slope.
    material(flank)
    local first=#m.vertices+1
    for k=1,#rows-1 do
        if k==#rows-1 then
            triangle(low[k],mid[k],low[k+1])
            triangle(mid[k],high[k+1],low[k+1])
            triangle(mid[k],high[k],high[k+1])
        else
            strip(low[k],mid[k],mid[k+1],low[k+1])
            strip(mid[k],high[k],high[k+1],mid[k+1])
        end
    end
    for k=first,#m.vertices do
        local p=m.vertices[k]
        local depth=p[3]-z
        local rise=layered and h*(.5+depth*.5) or h
        if not (c.bankEnd or run) then slopeNormal(p,depth,(p[2]-base)/rise,rise,mirror) end
    end
    material(cap)
    local capFirst=#m.vertices+1
    local west,east=ramps(g,x,z-1,h)
    local corner=point(16,0,base+h-(mirror and west or east)*h/2)
    for k=1,#rows-1 do
        if run then
            local nextCorner=point(16,rows[k+1][1],base+h)
            strip(high[k],corner,nextCorner,high[k+1])
            corner=nextCorner
        else triangle(corner,high[k+1],high[k]) end
    end
    if not run then triangle(corner,point(16,16,base+h),high[#rows]) end
    if layered then
        for k=capFirst,#m.vertices do
            local p=m.vertices[k]
            p[6],p[7],p[8]=0,1,0
        end
    end
    -- Where the lower course starts a row later, turn its flank up
    -- into the shoulder instead of leaving a square ledge behind it.
    local below=outer==cap and not (wet or channel) and not layered and base>0 and neighbour and not neighbour.bankEdges
        and g:at(x+(mirror and 1 or -1),z+1)
    if below and below.bankEdges and below.bankEdges[1]=="back" and below.bankEdges[3]==c.bankEdges[3]
        and below.bankBase+h==base and (neighbour.plate or 0)==below.bankBase then
        material(flank)
        local back=point(0,0,below.bankBase)
        for k=1,#low-1 do triangle(back,low[k],low[k+1]) end
        triangle(back,low[#low],point(0,16,base))
    elseif wet then
        Water.tile(m,g,x,z,c,c.shoreWater or volcanic and 0x12b or 0x1ae)
    else
        if channel then
            Water.tile(m,g,x,z,c,0x273)
            -- A raised course still needs its face down to the waves.
            if base==0 then return true end
            ground=0
        else material(outer) end
        local a=point(0,0,ground)
        local prev
        for k,row in ipairs(rows) do
            local b=point(row[2],row[1],ground)
            if prev then
                if not channel then triangle(a,prev,b) end
                if ground<base then
                    local p,q,d,e=low[k-1],low[k],b,prev
                    if mirror then p,q,d,e=q,p,e,d end
                    local r,t=g:sampleOr(c.bankFace,x,z,c.pair)
                    wallStrip(m,p,q,e,d,r,r+(row[1]-rows[k-1][1])/16,t)
                end
            end
            prev=b
        end
        if not channel then triangle(a,prev,point(0,16,ground)) end
    end
    return true
end

-- Cross sections from toe to crest. The front has two sandy rows,
-- the sides three columns. The outermost pixels meet the floor.
local sections={{0,16,0},{2,15,0},{13,2,1},{16,0,1}}
-- A rock face has a short foot, a steep break and a broad shoulder.
-- Use the same breaks around the corners so fronts and flanks meet.
local caveShoulder={8,8,3/4}
local caveSections={{0,16,0},{2,15,0},{4,12,1/8},caveShoulder,{13,2,1},{16,0,1}}
-- The atlas needs separate vertices on either side of a fold. Share
-- their lighting normals so the lip rolls into the shadow on the face.
-- Leave vertical closures and level caps out of the smoothing group.
function B.collectNormals(m,first)
    local levels=m.rockNormals or {}
    m.rockNormals=levels
    for i=first,#m.vertices do
        local p=m.vertices[i]
        local x,y,z=p[1],p[2],p[3]
        local level=levels[y] or {}
        levels[y]=level
        local column=level[x] or {}
        level[x]=column
        local group=column[z] or {0,0,0}
        column[z]=group
        -- At grade the rim meets ordinary floor quads outside this
        -- smoothing group. Both sides need the floor's upright normal.
        if y==0 and p[9]==5 then group.floor=true end
        group[1],group[2],group[3]=group[1]+p[6],group[2]+p[7],group[3]+p[8]
        group[#group+1]=p
    end
end
function B.smooth(m,g)
    local checkpoint=g and g.checkpoint
    local count=0
    for _,level in pairs(m.rockNormals or {}) do
        for _,column in pairs(level) do
            for _,group in pairs(column) do
                count=count+1
                if checkpoint and count%128==0 then checkpoint(g) end
                local x,y,z=group[1],group[2],group[3]
                if group.floor then x,y,z=0,1,0 end
                local length=math.sqrt(x*x+y*y+z*z)
                -- Back-to-back faces cancel out. Keep their own normals.
                if length>1e-6 then
                    x,y,z=x/length,y/length,z/length
                    for i=4,#group do
                        local p=group[i]
                        -- Only faces turned to the camera are drawn. The
                        -- hidden back of a rim must not turn one away.
                        if y+z>1e-6 or p[7]+p[8]<=1e-6 then p[6],p[7],p[8]=x,y,z end
                    end
                end
            end
        end
    end
    m.rockNormals=nil
end
local dx,dz={0,1,0,-1},{-1,0,1,0}
local opposite={3,4,1,2}
local function sameCourse(c,n)
    return c.bankBase==n.bankBase and c.lowBank==n.lowBank and c.bankRise==n.bankRise
end
-- Round the top of a tall ridge back into its rim. Only lift a
-- sample when all tiles sharing it belong to the same cap, so the
-- perimeter still meets the measured height of every face and turn.
local function ridgeCap(m,g,x,z,c,top)
    -- Only count neighbours that draw this crown. A sloped end or the
    -- rim of an upper shelf keeps a level edge at the measured height.
    local beyond
    local function joins(i,j)
        local n=g:at(x+i,z+j)
        local q=beyond and n and n.outer and n.capCorners
        if q then return math.max(unpack(q))-top<1e-4 and top-math.min(unpack(q))<1e-4 end
        return n and n.ridgeCap and n.bankBase==c.bankBase and not n.bankEnd
            and not (n.upperBank and n.bankEdges[1]=="back")
    end
    local function crown(i,j)
        return joins(i,0) and joins(0,j) and joins(i,j) and 2/16 or 0
    end
    local function point(i,j) return {x+(i+1)/2,top+crown(i,j),z+(j+1)/2} end
    -- Level rock can run on past the edge of the map. Light the crown as if
    -- it did too, or its last slope would draw a line between the two.
    beyond=true
    local first=#m.vertices+1
    local centre=point(0,0)
    local ring={point(-1,-1),point(0,-1),point(1,-1),point(1,0),point(1,1),point(0,1),point(-1,1),point(-1,0)}
    local a=ring[#ring]
    for _,b in ipairs(ring) do
        -- The face gradient would brighten the sloping ring around a cap.
        m:tri(centre,a,b,centre[1],centre[3],a[1],a[3],b[1],b[3],1,nil,0)
        a=b
    end
    B.collectNormals(m,first)
    beyond=false
    for k=first,#m.vertices do
        local p=m.vertices[k]
        p[2]=top+crown((p[1]-x)*2-1,(p[3]-z)*2-1)
    end
end
-- A stacked or stretched front keeps one pitch from toe to crest.
local function tallFace(c)
    if c.continues or c.continued then return true end
    local edges=c.bankEdges
    local inner=edges[3]~=0 and edges[1]==1
    local side=(edges[1]=="back" or inner) and edges[3] or edges[1]
    return c.bankRise and side==1 and (edges[2]=="face" or edges[4]=="face")
end
-- On a high bank, inset the crest from the passable ground behind
-- the rock. Include walkable shallows. An adjacent lower shoulder
-- takes the end of the same bevel, right down to its own landing.
local function trail(g,c,x,z)
    if c.bankEdges[1]~="back" or c.void or c.plate or c.capCorners or c.shoreWater or c.wetCorner or c.water then return end
    local path=g:at(x,z-1)
    if not path or path.coll==7 or path.coll==255 or path.void or path.bankEdges
        or path.steps or path.form or path.deck or path.apron or path.water and path.coll~=0 then return end
    local top=c.bankBase+bankRise(g,c)
    if top<=(path.plate or 0)+g.bankHeight then return end
    c.backFoot=path.plate or 0
    local turn=c.bankEdges[3]==1 and g:at(x,z+1)
    local side=turn and turn.bankEdges and turn.bankEdges[1]=="back" and turn.bankEdges[3]
    if side~="east" and side~="west" then return end
    local outer=g:at(x+(side=="east" and 1 or -1),z)
    if outer and outer.bankEdges==turn.bankEdges and not (outer.shoreWater or outer.wetCorner or outer.void)
        and turn.bankBase+bankRise(g,turn)==top and outer.bankBase+bankRise(g,outer)==turn.bankBase
        and outer.bankBase==c.backFoot then
        c.backTurn,outer.backFoot=turn,c.backFoot
    end
end

-- Carry the bevel around inside corners too. At a change of course
-- the last section is the actual outline of the adjoining shoulder.
local function trailRim(m,g,x,z,c,top,u,v)
    local a,b=c.backFoot,c.backFoot
    if not a then
        local left,right=g:at(x-1,z),g:at(x+1,z)
        a=left and left.backFoot
        b=right and right.backFoot
        if not (a or b) then return end
    end
    local last
    local function column(i,foot,y)
        local d=foot and setback(foot,y)/16 or 0
        local s=x+i/16
        local low,high,front={s,foot or y,z},{s,y,z+d},{s,y,z+1}
        if last then
            local l,h,f=unpack(last)
            local p,q=l[1]-x,i/16
            local e=h[3]-z
            -- Fold the stamp in place. The exposed band on the crest
            -- keeps the grain of the neighbouring rock at its own scale.
            m:tri(l,low,high,u+p,v,u+q,v,u+q,v+d,1,nil,0)
            m:tri(l,high,h,u+p,v,u+q,v+d,u+p,v+e,1,nil,0)
            m:tri(h,high,front,u+p,v+e,u+q,v+d,u+q,v+1,1,nil,0)
            m:tri(h,front,f,u+p,v+e,u+q,v+1,u+p,v+1,1,nil,0)
        end
        last={low,high,front}
    end
    local turn=c.backTurn
    if turn then
        local low=turn.bankBase
        local middle=low+(top-low)*.75
        local _,foot,mid,high=unpack(shoulder[1])
        if turn.bankEdges[3]=="east" then
            column(0,a,top)
            column(16-high,a,top)
            column(16-mid,a,middle)
            column(16-foot,b,low)
            column(16,b,low)
        else
            column(0,a,low)
            column(foot,a,low)
            column(mid,b,middle)
            column(high,b,top)
            column(16,b,top)
        end
    else
        column(0,a,top)
        column(16,b,top)
    end
    return true
end
local function fold(m,g,x,z,c,edges,base,h)
    local front=edges[2]=="face" or edges[4]=="face"
    local back=edges[1]=="back"
    local inner=edges[3]~=0 and edges[1]==1
    local side=(back or inner) and edges[3] or edges[1]
    if back and g.outdoor and side~=1 then
        return rear(m,g,x,z,c,side=="east",base,h)
    end
    local u,v=x,z
    if c.joinStamp then u,v=g:sampleOr(c.joinStamp,x,z,c.pair) end
    if g.outdoor and (c.backFoot or edges[2]=="back" or edges[4]=="back")
        and trailRim(m,g,x,z,c,c.bankEnd or base+h,u,v) then return true end
    -- An upper rim starts on the shelf, not at full height.
    local rim=back and c.upperBank
    if not front and side==1 and not rim then
        if c.shoreWater then
            if not c.bankEnd then Water.tile(m,g,x,z,c,c.shoreWater) end
            local a,b=g:sampleOr(0x71,x,z,c.pair)
            local lip=base+h*.55
            local endY=c.bankEnd or base+h
            m:quad({x,lip,z},{x+1,lip,z},{x+1,endY,z+1},{x,endY,z+1},a,b,1,1)
            return true
        end
        if back and g.outdoor and backSlope(m,g,x,z,c,base,h) then return true end
        if c.bankEnd then
            local west,east=0,0
            if g.outdoor then west,east=ramps(g,x,z-1,h) end
            m:quad({x,base+h-west*h/2,z},{x+1,base+h-east*h/2,z},{x+1,c.bankEnd,z+1},{x,c.bankEnd,z+1},u,v,1,1,1,nil,0)
        elseif c.ridgeCap then ridgeCap(m,g,x,z,c,base+h)
        elseif back and (c.openingLip or g.outdoor and stacked(g:at(x,z-1),c,h)) then
            -- Keep the cap's original lighting across both shoulders.
            local first=#m.vertices+1
            local west,east=ramps(g,x,z-1,h)
            local lip=c.openingLip or {base+h-west*h/2,base+h-east*h/2}
            m:quad({x,lip[1],z},{x+1,lip[2],z},
                {x+1,base+h,z+1},{x,base+h,z+1},u,v,1,1)
            for k=first,#m.vertices do
                local p=m.vertices[k]
                p[6],p[7],p[8]=0,1,0
            end
        else m:floor(x,z,1,1,base+h,u,v,1,c.poolSide and 2 or 0) end
        return true
    end
    local mirror=side=="east"
    local wet=c.wetCorner
    if wet then Water.tile(m,g,x,z,c,0x12b) end
    local first=#m.vertices+1
    -- Doorways, columns and springs have their own meshes. Use a
    -- clean face behind them so the painted details only appear once.
    if c.portal or c.bankDoor or c.springWall then u,v=g:sampleOr(c.bankFace,x,z,c.pair) end
    -- A straight rim paints its crest along the back edge. Rise there at
    -- once, or the hidden return would carry the outline out of view.
    local turn=g.cave and (edges[2]=="back" or edges[4]=="back") and g:at(x+(mirror and 1 or -1),z)
    local lip=(rim or turn and (turn.upperBank or turn.bankEdges==shapes[0x289])) and 0 or 3
    local du,dv=u-x,v-z
    -- Outdoor stamps paint their toe over the surrounding turf. Where
    -- the foot meets open ground rather than a lower course, draw that
    -- flat margin with the same material as the ground beside it.
    local turf=g.outdoor and not wet and not rim and not c.walkToe and Art.margin(g,c)
    for i,edge in ipairs(turf and edges or {}) do
        local n=edge==0 and g:at(x+dx[i],z+dz[i])
        -- Two toes can meet across a strip of the same ground.
        if n and n.bankEdges and n.bankEdges[opposite[i]]~=0 then turf=false end
    end
    if turf then
        if turf==1 and front and side~=1 and not inner then Art.rockCorner(g,x,z,mirror) end
        local gu,gv=Art.groundSample(g,x,z,turf,c.pair)
        turf={gu-x,gv-z}
    end
    -- A pair of terminating flanks can start at a single level cap.
    -- Match its entire cross section instead of cutting a V into it.
    local north=(c.bankEnd or c.ridgeSide) and g:at(x,z-1)
    local south=c.ridgeSide and g:at(x,z+1)
    -- A stretched divider and a short cap can have the same crest.
    local function meets(n)
        return n and n.bankEdges and (sameCourse(c,n) or c.ridgeSide and n.bankBase+bankRise(g,n)==base+h)
    end
    local levelStart=meets(north) and north.bankEdges[3]==1 and not back and not front
    local levelEnd=meets(south) and (south.bankEdges[1]==1 or south.ridgeCap)
    -- Where a flank meets a lower rock layer, taper the whole
    -- adjoining corner with it, including the raised toe.
    local function taper(dir)
        if not c.raisedToes or not g.cave then return end
        local n=g:at(x+dir,z)
        local below=n and n.bankEnd and g:at(x+dir,z+1)
        return below and below.layered and n.bankEdges[dir==1 and 4 or 2]==1 and sameCourse(c,n)
    end
    local leftEnd,rightEnd=taper(-1),taper(1)
    local face=c.flankFace
    local function point(i,j,y)
        if levelStart and j==0 or levelEnd and j==16 then y=1 end
        if mirror then i=16-i end
        if c.raisedToes then
            local corner=(i<8 and 1 or 2)+(j<8 and 0 or 2)
            if c.raisedToes[corner] then
                y=(i<8 and leftEnd or i>=8 and rightEnd) and 1-j/16 or 1
            end
        end
        local level=j==16 and c.bankEnd or (j==0 and c.bankStart or base)+y*h
        -- Beside a descending front the toe follows its pitch, while
        -- the inside edge stays at the height of the divider.
        if face then
            local toe=math.min(base+h,face.bankBase+(1-j/16)*bankRise(g,face))
            level=toe+y*(base+h-toe)
        end
        if c.poolSlope then level=base+y*h+(c.bankEnd-base)*j/16 end
        return {x+i/16,level,z+j/16}
    end
    -- Around a rear corner the ground can be the cap of a lower course.
    local beside=g.cave and back and side~=1 and g:at(x+(mirror and 1 or -1),z)
    local apron=beside and beside.bankEdges and beside.bankEdges[mirror and 4 or 2]==1
        and beside.bankBase+bankRise(g,beside)==base and {}
    local function triangle(a,b,d)
        if wet and a[2]==base and b[2]==base and d[2]==base then return end
        if (b[1]-a[1])*(d[3]-a[3])<(b[3]-a[3])*(d[1]-a[1]) then b,d=d,b end
        -- A front keeps its painted outline along the foot, level with
        -- the straight faces beside it.
        local toe=front and a[3]+b[3]+d[3]>3*z+2.9
        if turf and not toe and a[2]==base and b[2]==base and d[2]==base then
            local gu,gv=unpack(turf)
            return m:tri(a,b,d,a[1]+gu,a[3]+gv,b[1]+gu,b[3]+gv,d[1]+gu,d[3]+gv,1,nil,5)
        end
        -- Light the apron like the cap it belongs to, up to the slope.
        if apron and a[2]==base and b[2]==base and d[2]==base then
            for k=#m.vertices+1,#m.vertices+3 do apron[#apron+1]=k end
            return m:tri(a,b,d,a[1]+du,a[3]+dv,b[1]+du,b[3]+dv,d[1]+du,d[3]+dv,1,nil,0)
        end
        local top=base+h
        -- A flush rear return has no depth. Read down the stamp from
        -- the crest instead of stretching its first row over the face.
        if a[3]==z and b[3]==z and d[3]==z then
            return m:tri(a,b,d,a[1]+du,v+top-a[2],b[1]+du,v+top-b[2],d[1]+du,v+top-d[2],1.09,nil,21)
        end
        -- Coplanar strips share the exposure of the cap.
        local flat=a[2]==top and b[2]==top and d[2]==top
        m:tri(a,b,d,a[1]+du,a[3]+dv,b[1]+du,b[3]+dv,d[1]+du,d[3]+dv,flat and 1 or 1.09,nil,21)
    end
    local function strip(a,b,d,e)
        triangle(a,b,d)
        triangle(a,d,e)
    end
    -- Fracture the middle of long faces. The two breaks run diagonally
    -- at different heights, leaving the full perimeter untouched. Use
    -- map coordinates so a camera patch rebuild keeps the same stone.
    local across=front and side==1
    local along=edges[1]==edges[3] and (side=="west" or side=="east")
    local cut,skew,relief
    if g.cave and (along or across) and not (c.raisedToes or c.bankStart or c.bankEnd or levelStart or levelEnd) then
        local seed=math.floor(math.sin(7.31*x+17.77*z)*15443)
        cut=5+seed%7
        skew=math.floor(seed/7)%5-2
        relief=math.floor(seed/35)%5
    end
    -- A second face continues the pitch of the first. Repeating the
    -- shoulder and toe at each row creates a shelf in the middle.
    local tall=tallFace(c)
    -- Both cells at a seam must draw the same cross section. Beside a
    -- single face of the same course, keep its shoulder along that edge.
    local function pitched(dir)
        local n=front and g:at(x+dir,z)
        if n and n.flankFace==c then return true end
        if tall and n and n.bankEdges and n.bankEdges[dir>0 and 4 or 2]=="face" and sameCourse(c,n) then return tallFace(n) end
        return tall
    end
    local west,east=pitched(-1),pitched(1)
    -- A corner meets the adjoining front along its own face edge.
    local joint=inner==mirror and east or west
    -- Vary only the interior of ordinary faces. Every perimeter vertex
    -- stays on the same profile as the adjoining turn or straight run.
    local detail=cut and not (tall or rim or wet or c.portal or c.outlet or c.bankDoor or c.springWall)
    local peaks
    if detail then
        peaks={}
        local seed=(x+g.originX)*7.31+(z+g.originZ)*17.77
        for k=1,3 do peaks[k]=math.floor(math.sin(seed+k*4.3)*15443)%5/4 end
    end
    local function bands(i,j,y)
        local line={}
        for k=0,4 do
            local level,offset=y,0
            if k>0 and k<4 and y>0 and y<1 then
                local peak=peaks[k]
                level=y<.5 and .12+.16*peak or .66+.21*peak
                offset=y<.5 and peak-.75 or .5+peak
            end
            line[k]=across and point(k*4,j+offset,level) or point(i-offset,k*4,level)
        end
        return line
    end
    local rounded=back and not (wet or rim) and g.cave
    local previous,corner,last,crease
    for _,row in ipairs(g.cave and caveSections or sections) do
        local i,j,y=unpack(row)
        local pitch=1-j/16
        local a,b,d,split
        if detail then
            local line=bands(i,j,y)
            if previous then
                for k=1,4 do strip(previous[k-1],previous[k],line[k],line[k-1]) end
            end
            a=line
        elseif rounded then
            -- Ease the narrow rear return into the full flank.
            local tip=13+3*y
            a,b,d=point(tip,0,y),point(i+(tip-i)/4,6,y),point(i,16,y)
        elseif rim then
            local level=side==1 and 1 or y
            local bend=side==1 and 0 or i*(16-i)/16
            a,b,d=point(i,0,0),point(i+bend,lip+bend,level),point(i,16,level)
        elseif front and side~=1 then
            -- Convex corners meet at the high inside vertex. A concave
            -- return continues the same two profiles past the low vertex.
            local shared=joint and pitch or y
            a=point(i,inner and 16 or 0,y)
            local inset=g.cave and not (inner or wet or tall) and math.min(i,16-i,j,16-j)*.375 or 0
            b=point(i+inset,j-inset,math.min(y,shared))
            d=point(inner and 0 or 16,j,shared)
        elseif edges[2]=="back" or edges[4]=="back" then
            a=point(i,0,y)
            b=point(0,y*lip,y)
        elseif not front then
            a=point(back and 13+3*y or i,0,y)
            b=point(i,16,y)
        else
            a,b=point(0,j,west and pitch or y),point(16,j,east and pitch or y)
            if c.outlet and row==caveShoulder then c.springLip=b end
        end
        if cut and not detail and y>0 and y<1 then
            local offset=y<.5 and math.floor(skew/2) or skew
            local level=y<.5 and relief/12 or 1-relief/16
            if tall then level=1-(j+offset)/16+(relief-2)/32 end
            split=across and point(cut,j+offset,level) or point(i-offset,cut,level)
        end
        -- Pull only the middle of the toe back to the walking centre.
        -- The two outer edges retain the full adjoining wall profile.
        if c.walkToe and j==15 then split=point(8,8,0) end
        if crease and split then
            strip(previous,crease,split,a)
            strip(crease,corner,b,split)
        elseif split then
            triangle(previous,corner,split)
            triangle(previous,split,a)
            triangle(corner,b,split)
        elseif crease then
            triangle(previous,crease,a)
            triangle(crease,b,a)
            triangle(crease,corner,b)
        elseif previous and not detail then
            strip(previous,corner,b,a)
            if d then strip(corner,last,d,b) end
        end
        previous,corner,last,crease=a,b,d,split
    end
    if rounded then
        local toe=point(13/4,6,0)
        triangle(point(0,0,0),point(13,0,0),toe)
        triangle(point(0,0,0),toe,point(0,16,0))
    elseif back and not wet and not rim then
        triangle(point(0,0,0),point(13,0,0),point(0,16,0))
    elseif edges[2]=="back" or edges[4]=="back" then
        strip(point(0,lip,1),point(16,0,1),point(16,16,1),point(0,16,1))
    end
    if g.cave then B.collectNormals(m,first) end
    for _,k in ipairs(apron or {}) do
        local p=m.vertices[k]
        m.rockNormals[p[2]][p[1]][p[3]].floor=true
    end
    if c.continues or rim then return true end
    if g.cave and across then
        g:contact(x+.5,z+.94,.95,.43,.66,base)
    elseif g.cave and along then
        g:contact(x+(mirror and .9 or .1),z+.5,.46,.95,.66,base)
    else
        g:contact(x+.5,z+.56,.91,.84,.54,base)
    end
    return true
end
-- A repeated face can wrap around to the very shelf that supports
-- it. Carry the raised foot through all incident corners, including
-- inside turns, so an overprinted stripe cannot cut a trench.
local function liftToe(g,x,z,c)
    for j=0,1 do for i=0,1 do
        local n=g:at(x-i,z-j)
        if n and sameCourse(c,n) then
            n.raisedToes=n.raisedToes or {}
            n.raisedToes[1+i+j*2]=true
        end
    end end
end
local function joinFeet(g,c,x,z)
    for i,edge in ipairs(c.bankEdges) do
        if edge==0 then
            local n=g:at(x+dx[i],z+dz[i])
            if n and sameCourse(c,n) and n.bankEdges[opposite[i]]==1 then
                liftToe(g,x+math.max(0,dx[i]),z+math.max(0,dz[i]),c)
                liftToe(g,x+math.min(1,dx[i]+1),z+math.min(1,dz[i]+1),c)
            end
        end
    end
end
-- A doubled flank can step sideways where the outer stripe ends
-- on the shelf below. Turn the two slopes together before lifting
-- shared toes, so the exposed end meets the lower shelf at grade.
local function turnFlank(g,c,x,z)
    local side=c.bankEdges[1]
    if (side~="west" and side~="east") or c.bankEdges[3]~=side or c.void then return end
    local east=side=="east"
    local i=x+(east and -1 or 1)
    local inner,below,nextSide=g:at(i,z),g:at(x,z+1),g:at(i,z+1)
    if inner and not inner.void and inner.bankEdges==c.bankEdges and sameCourse(c,inner)
        and nextSide and not nextSide.void and nextSide.bankEdges and nextSide.bankEdges[1]==side and sameCourse(c,nextSide)
        and below and not below.void and below.bankEdges and below.bankEdges[1]==1 and below.bankBase+bankRise(g,below)==c.bankBase then
        c.bankEdges,c.joinStamp=shapes[east and 0x7a or 0x78],c.bankFace+(east and 1 or -1)
        inner.bankEdges=shapes[east and 0xb2 or 0xb3]
        inner.joinStamp=(inner.bankFace==0x35c and 0x334 or 0xb2)+(east and 0 or 1)
    end
end
-- A flank turns into the rear rim beside it. The rim arrives at the
-- foot of that corner, yet both belong to one course.
local function turns(c,n,i)
    if i%2==1 then return end
    local a,b=c.bankEdges,n.bankEdges
    return a[i]=="back" and b[opposite[i]]==1 and b[1]=="back" or a[i]==1 and b[opposite[i]]=="back" and a[1]=="back"
end
-- A cave mouth can be cut through the lower of two wall rows. The row
-- around its arch still stands on the crest to either side of the gap.
local function doorway(g,c,x,z)
    if not (c.bankDoor and g.cave) then return end
    local a,b=g:at(x-1,z+1),g:at(x+1,z+1)
    return a and b and a.bankEdges and b.bankEdges and a.bankEdges[1]==1 and b.bankEdges[1]==1 and a
end
-- The base of a course, read from the ground beside it. Scenery only
-- counts when asked for. So does ground at the end of a flank, which can
-- run out against a path at any height.
local function anchorage(g,c,x,z,scenery,ends)
    local base,flight
    for i,edge in ipairs(c.bankEdges) do
        local n=g:at(x+dx[i],z+dz[i])
        -- A front that turns away still stands on the ground before it,
        -- unless the ground beside it has already fixed its crest.
        local turned=i==3 and c.bankEdges[1]==1 and type(edge)=="string"
        if n and n.steps and n.steps.flight and edge=="face" then
            base,flight=n.steps.base or n.steps.low,true
            break
        elseif n and n.layered and i==3 and (edge=="west" or edge=="east") then
            -- A side running into a painted lower layer ends at its foot.
            base=base or 0
        elseif n and n.climb and not n.steps and c.bankEdges[1]~="back"
            and (type(edge)=="number" or turned and not base or ends and i==3 and not turned)
            and (scenery or (n.coll~=7 or n.bankDoor) and not (i==1 and c.bankEdges==shapes[0x71])) then
            -- A rounded rear shoulder can include an apron on a
            -- different level. The straight face fixes its height.
            -- A flank's high edge fixes the crest even if scenery
            -- beside its toe inherited the same landing height.
            -- A path can wrap around a cliff at the same elevation.
            -- Its far rim cannot lift a section of the continuous crest.
            if not (g.cave and i==3 and edge==0 and base and n.plate==base+g.bankHeight) then
                base=(n.plate or 0)-((edge==0 or turned) and 0 or g.bankHeight)
                -- A roof or a tree hides the face behind it. Only a path
                -- can prove that the rock drops away below the ground.
                if n.coll==7 then base=math.max(base,0) end
                -- A doorway fills the face below. This one starts
                -- on its lintel, not on the floor at its step.
                if n.bankDoor and i==3 and edge==0 then base=base+bankRise(g,n) end
                -- The painted rear rim hides the foot of a wall
                -- standing on the ground beyond this floor.
                if n.rearRim and i==3 and edge==0 then base=base-g.bankHeight end
            end
            if edge==1 and (c.bankEdges[1]=="west" or c.bankEdges[1]=="east") then break end
        end
    end
    if c.bankDoor then
        -- A cave mouth in the crag has no level of its own.
        local entry=g:at(x,z+1)
        base=c.plate or entry and entry.entry and entry.plate or 0
        if doorway(g,c,x,z) then base=base+g.bankHeight end
    end
    return base,flight
end
-- A large hillside takes many frames to solve. Rest every few cells.
local function rest(g,i,every)
    if g.checkpoint and i%every==0 then g.checkpoint(g) end
end
-- A passage can lift a whole map to meet the next one.
local function lowest(g,c) return g.grounds and g.grounds[c.layout] or 0 end
-- Once a flight has established both walking levels, follow the
-- painted slope in either direction from the nearest known edge.
-- A long ridge can return to the same face several courses lower.
local function measure(g,cells,slopes,grounded)
    local queue,caps={},{}
    local k=1
    local function seed(c,x,z,h)
        c.bankBase=grounded and math.max(h,lowest(g,c)) or h
        queue[#queue+1]={c,x,z}
    end
    local function open(x,z) local n=g:at(x,z);return n and n.bankEdges and not (n.bankBase or n.void) and n end
    -- Give each connected cap one level, the one that most of the
    -- slopes around it agree on. A slope standing on it can belong to a
    -- higher tier, so its foot only counts when no crest meets the cap.
    -- Two layouts are drawn apart. A cap ends at their seam, and the
    -- slopes of its own map outrank any across it. The fill beyond
    -- every map belongs to none of them.
    local function seam(c,n) return c.layout and n.layout and c.layout~=n.layout end
    local function settle()
        local groups,owner={},{}
        for idx,q in ipairs(caps) do
            rest(g,idx,128)
            local c,x,z,i,foot=unpack(q)
            local a,b=x+dx[i],z+dz[i]
            local n=open(a,b)
            if n then
                local group=owner[n]
                if not group then
                    group={cells={{n,a,b}},votes={},feet={},far={},farFeet={}}
                    groups[#groups+1],owner[n]=group,group
                    local j=1
                    while j<=#group.cells do
                        rest(g,j,128)
                        local m,u,v=unpack(group.cells[j])
                        for side,edge in ipairs(m.bankEdges) do
                            local o=edge==1 and open(u+dx[side],v+dz[side])
                            if o and not owner[o] and o.bankEdges[opposite[side]]==1 and not seam(m,o) then
                                owner[o]=group
                                group.cells[#group.cells+1]={o,u+dx[side],v+dz[side]}
                            end
                        end
                        j=j+1
                    end
                end
                local near=not seam(c,n)
                local votes=foot and (near and group.feet or group.farFeet) or near and group.votes or group.far
                local level=foot or c.bankBase
                votes[level]=(votes[level] or 0)+1
            end
        end
        caps={}
        for _,group in ipairs(groups) do
            local level,most=0,0
            local tally=next(group.votes) and group.votes or next(group.far) and group.far
                or next(group.feet) and group.feet or group.farFeet
            for h,count in pairs(tally) do
                if count>most or count==most and h>level then level,most=h,count end
            end
            for _,q in ipairs(group.cells) do seed(q[1],q[2],q[3],level) end
        end
    end
    local function flood()
        local first,across=k,k
        repeat
            while k<=#queue do
                -- Carry measured landing heights along each matching crest
                -- and flank. Beyond a change in grade, only a level cap or a
                -- continuous painted front outranks the nearest support.
                while across<=#queue do
                    rest(g,across,64)
                    local c,x,z=unpack(queue[across])
                    for i,edge in ipairs(c.bankEdges) do
                        local a,b=x+dx[i],z+dz[i]
                        local n=open(a,b)
                        if n and slopes and turns(c,n,i) then caps[#caps+1]={c,x,z,i}
                        elseif n and edge==n.bankEdges[opposite[i]] then
                            if slopes and edge==1 then caps[#caps+1]={c,x,z,i}
                            elseif edge=="face" or edge==1 or k==first and edge~=0 and edge~="back" then
                                seed(n,a,b,c.bankBase)
                            end
                        end
                    end
                    across=across+1
                end
                rest(g,k,64)
                local c,x,z=unpack(queue[k])
                for i,edge in ipairs(c.bankEdges) do
                    local a,b=x+dx[i],z+dz[i]
                    local n=open(a,b)
                    local other=n and n.bankEdges[opposite[i]]
                    if n and turns(c,n,i) then
                        if not slopes then seed(n,a,b,c.bankBase) end
                    elseif n and edge==other then
                        if edge~="back" and not (slopes and edge==1) then seed(n,a,b,c.bankBase) end
                    elseif n and slopes and edge==0 and n.bankEdges==shapes[0x71] then
                        caps[#caps+1]={c,x,z,i,c.bankBase-g.bankHeight}
                    elseif n and type(edge)=="number" and type(other)=="number" then
                        seed(n,a,b,c.bankBase+(edge-other)*g.bankHeight)
                    end
                end
                k=k+1
            end
            settle()
        until k>#queue
    end
    -- A roof or a tree shares the plate of the ground around it. That
    -- says nothing about the rock it overlaps, so let the paths settle
    -- every course they reach before using scenery for the rest.
    for pass=1,2 do
        for idx,q in ipairs(cells) do
            rest(g,idx,64)
            local c,x,z=unpack(q)
            local base=not c.bankBase and anchorage(g,c,x,z,pass==2,true)
            if base and not c.void then seed(c,x,z,base) end
        end
        flood()
    end
    return queue
end
-- Openings, pools, shorelines and ridges are built to an exact height.
local function rigid(c)
    return c.plate or c.lowBank or c.upperBank or c.bankDoor or c.portal or c.layered or c.capFloor
        or c.ridgeCap or c.ridgeSide or c.divider or c.continues or c.continued or c.flankFace
        or c.wetCorner or c.shoreWater or c.poolSlope or c.poolSide or c.wallTop or c.wallApron
end
-- Floors that can meet wild Pokemon have a collision code of their own.
local function openFloor(c)
    return (c.coll==0 or c.coll==0x2b) and not (c.bankEdges or c.void or c.cliff or c.weld or c.steps)
end
-- How far a pair of joined edges ends up apart.
local function gap(g,c,n,i,a,b)
    local edge,other=c.bankEdges[i],n.bankEdges[opposite[i]]
    if turns(c,n,i) then return math.abs(b-a)
    elseif edge~="back" and (edge==other or type(edge)=="number" and type(other)=="number" and edge~=other) then
        return math.abs(b-a-(edge==other and 0 or (edge-other)*g.bankHeight))
    end
    return 0
end
local function torn(g,cells,levels)
    for idx,q in ipairs(cells) do
        rest(g,idx,128)
        local c,x,z=unpack(q)
        for i=2,3 do
            local n=levels[c] and g:at(x+dx[i],z+dz[i])
            if n and n.bankEdges and levels[n] and gap(g,c,n,i,levels[c],levels[n])>1e-6 then return true end
        end
    end
end
-- Two readings agree over most of a map. Compare them one patch of
-- disagreement at a time, and take the second only where it meets better,
-- counting the paths beside the rock as well as the rock itself. A step
-- between a path and its rock shows at once, while one between two flanks
-- side by side hardly does, so contact with a path weighs more.
local contact=4
-- How far the foot of a cell ends below the open ground beside it. Trees
-- and buildings stand on that ground too, but they hide part of the drop.
local function trench(g,c,x,z,level)
    local depth=0
    for i=1,4 do
        local n=c.bankEdges[i]==0 and g:at(x+dx[i],z+dz[i])
        if n and not (n.bankEdges or n.cliff or n.weld or n.void or n.water or n.deck or n.steps or n.form or n.layered) then
            local floor=n.plate or lowest(g,n)
            depth=depth+math.max(0,floor-level)*(n.coll==7 and 1 or contact)
        end
    end
    return depth
end
local function choose(g,cells,first,second,anchor,grounded)
    local seen={}
    for idx,start in ipairs(cells) do
        rest(g,idx,128)
        if not seen[start[1]] then
            local area,k={start},1
            local differs=first[start[1]]~=second[start[1]]
            local strain={0,0}
            local function add(which,apart,weight)
                strain[which]=strain[which]+apart/g.bankHeight*weight
            end
            seen[start[1]]=true
            while differs and k<=#area do
                rest(g,k,32)
                local c,x,z=unpack(area[k])
                if anchor then
                    local base,_,certainty=anchor(c,x,z)
                    if base and certainty==1 then
                        local function off(level)
                            local d=math.abs(level-base)
                            return grounded and math.min(d,math.abs(level-math.max(base,lowest(g,c)))) or d
                        end
                        if first[c] then add(1,off(first[c]),contact) end
                        if second[c] then add(2,off(second[c]),contact) end
                    elseif grounded then
                        if first[c] then add(1,trench(g,c,x,z,first[c]),1) end
                        if second[c] then add(2,trench(g,c,x,z,second[c]),1) end
                    end
                end
                for i=1,4 do
                    local a,b=x+dx[i],z+dz[i]
                    local n=g:at(a,b)
                    if n and n.bankEdges and (first[n] or second[n]) then
                        local same=first[n]==second[n]
                        if not same and not seen[n] then seen[n]=true;area[#area+1]={n,a,b} end
                        if same or i==2 or i==3 then
                            if first[c] and first[n] then add(1,gap(g,c,n,i,first[c],first[n]),1) end
                            if second[c] and second[n] then add(2,gap(g,c,n,i,second[c],second[n]),1) end
                        end
                    end
                end
                k=k+1
            end
            local level=strain[2]<strain[1]-1e-6 and second or first
            for i,q in ipairs(area) do
                rest(g,i,256)
                local c=q[1]
                c.bankBase=level[c] or first[c] or second[c]
            end
        end
    end
end
-- Where a reading does not hold together, follow each painted edge from
-- end to end instead and compare the two.
local function retrace(g,cells,anchor,grounded)
    local settled,rock={},{}
    for idx,q in ipairs(cells) do
        rest(g,idx,256)
        if not q[1].void then
            rock[#rock+1]=q
            settled[q[1]]=q[1].bankBase
        end
    end
    if not torn(g,rock,settled) then return end
    local traced=Tiers.levels(g,rock,g.bankHeight,turns,anchor)
    -- An edge that no ground anchors keeps the level it had.
    for idx,q in ipairs(rock) do
        rest(g,idx,256)
        local c=q[1]
        if traced[c]==nil then traced[c]=settled[c]
        elseif grounded then traced[c]=math.max(traced[c],lowest(g,c)) end
    end
    choose(g,rock,settled,traced,anchor)
end
-- Painted tiers can merge where no real ones could, so some join has
-- to give. Read the rock once from its level caps and once from its
-- slopes. Wherever the two disagree, keep the one whose edges meet best
-- there. Joins elsewhere have no say, as they may lie beyond the patch.
local function landings(g,cells)
    -- Most rock touches no ground at all. Find the cells that do just once.
    local shore,touches={},{}
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        local c,x,z=unpack(q)
        if not c.void and anchorage(g,c,x,z,true,true) then
            shore[#shore+1]=q
            touches[c]=true
        end
    end
    -- A path running onto a plain cap would show a rim or a face at any
    -- step between them, so that landing counts twice.
    local function anchor(c,x,z)
        if not touches[c] then return end
        for certainty=1,3 do
            local base,flight=anchorage(g,c,x,z,certainty>1,certainty>2)
            if base then return base,flight and 3 or c.bankEdges==shapes[0x71] and 2 or 1,certainty end
        end
    end
    local queue,listed={},{}
    local function read(slopes,grounded)
        local levels={}
        for idx,q in ipairs(measure(g,shore,slopes,grounded)) do
            rest(g,idx,256)
            local c=q[1]
            levels[c],c.bankBase=c.bankBase,nil
            if not listed[c] then listed[c]=true;queue[#queue+1]=q end
        end
        return levels
    end
    local function settle(levels)
        for _,q in ipairs(queue) do q[1].bankBase=levels[q[1]] end
    end
    local flat=read()
    if torn(g,queue,flat) then choose(g,queue,flat,read(true))
    else settle(flat) end
    retrace(g,cells,anchor)
    -- Rock beside a path can lie level with it or stand on it. It only
    -- sinks below the ground where a lower tier would tear away otherwise.
    local levels,sunk={},false
    for idx,q in ipairs(queue) do
        rest(g,idx,256)
        local c=q[1]
        levels[c],sunk=c.bankBase,sunk or c.bankBase and c.bankBase<lowest(g,c)
        c.bankBase=nil
    end
    if not sunk then return settle(levels) end
    choose(g,queue,read(true,true),levels,anchor,true)
end
-- A cave pool has no walking level. Fill it to the lowest foot of the
-- rock around it, so no wall stops short of the surface. Open water
-- and pools the paths already measured keep their level.
local function basins(g)
    local seen,s={},g.survey or g
    local function pool(c) return c and not (c.void or c.steps) and c.beh~=0x13 and (c.coll==0x29 or Water.wet(c.beh)) end
    for z=s.z0,s.z1 do for x=s.x0,s.x1 do
        rest(g,x-s.x0+1,32)
        local first=g:at(x,z)
        if not seen[first] and pool(first) then
            local queue,k={{first,x,z}},1
            local level,open
            seen[first]=true
            while k<=#queue do
                rest(g,k,64)
                local c,a,b=unpack(queue[k])
                open=open or c.plate
                for i=1,4 do
                    local X,Z=a+dx[i],b+dz[i]
                    local n=g:at(X,Z)
                    if pool(n) then
                        if not seen[n] then
                            seen[n]=true
                            queue[#queue+1]={n,X,Z}
                        end
                    elseif not n or n.void then open=true
                    elseif n.bankEdges then
                        if n.bankEdges[opposite[i]]==0 then level=math.min(level or n.bankBase,n.bankBase) end
                    elseif n.coll==0 then level=math.min(level or n.plate or 0,n.plate or 0) end
                end
                k=k+1
            end
            if level and level>0 and not open then
                for _,q in ipairs(queue) do q[1].plate=level end
            end
        end
    end end
end
-- Ground shut in by rock has no stair to measure. It lies at the level
-- that most of the edges around it share.
local function hollows(g)
    local seen,s={},g.survey or g
    local function ground(c,x,z)
        return not (c.bankEdges or c.climb or c.plate or c.void or c.steps or c.deck or c.water or c.weld or c.cliff)
            and not (g.building and g.building[g.key(x,z)]) and c.coll~=0x29 and not Water.wet(c.beh)
    end
    for z=s.z0,s.z1 do for x=s.x0,s.x1 do
        rest(g,x-s.x0+1,32)
        local first=g:at(x,z)
        if not seen[first] and ground(first,x,z) then
            local queue,k={{first,x,z}},1
            local votes,count,open={},0
            seen[first]=true
            while k<=#queue do
                rest(g,k,64)
                local _,a,b=unpack(queue[k])
                for i=1,4 do
                    local X,Z=a+dx[i],b+dz[i]
                    local n=g:at(X,Z)
                    if not n or n.void or not n.bankEdges and not ground(n,X,Z) then open=true
                    elseif n.bankEdges then
                        local edge=n.bankEdges[opposite[i]]
                        local h=n.bankBase and (edge=="back" and n.bankBase or type(edge)=="number" and n.bankBase+edge*bankRise(g,n))
                        if h then votes[h],count=(votes[h] or 0)+1,count+1 end
                    elseif not seen[n] then
                        seen[n]=true
                        queue[#queue+1]={n,X,Z}
                    end
                end
                k=k+1
            end
            local level
            for h,n in pairs(votes) do if 2*n>count then level=h end end
            if level and level>0 and not open then
                for _,q in ipairs(queue) do q[1].plate=level end
            end
        end
    end end
end
local function openSide(n,height)
    return n and (n.climb or n.coll==0) and not (n.bankEdges or n.steps or n.void or n.water) and (n.plate or 0)<height
end
-- The colours of the plain cap. Stamps paint rock with any others.
local function capInk(g,ts)
    local cap=g.geology and Art.tile(ts,g.geology.top)
    if not cap then return end
    if not cap.ink then
        cap.ink={}
        for j=0,15 do for i=0,15 do cap.ink[Art.pixel(ts,cap,i,j)]=true end end
    end
    return cap.ink
end
-- Share of rock in the four texel rows or columns along one side.
local function rockSide(g,c,side)
    local ts=g.sources[c.pair]
    local tile,top=Art.tile(ts,c.mid),capInk(g,ts)
    if not (tile and top) then return end
    local rock=0
    for k=0,15 do for d=0,3 do
        local i,j=k,d
        if side==2 then i,j=15-d,k elseif side==3 then j=15-d elseif side==4 then i,j=d,k end
        if not top[Art.pixel(ts,tile,i,j)] then rock=rock+1 end
    end end
    return rock/64
end
-- A cap can paint a rock edge against plain cap beside it. The plain
-- side is a lower shelf, not more of the same roof.
local function paintedDrop(g,c,n,i)
    local cap=shapes[0x291]
    if not (c.bankEdges==cap and n.bankEdges==cap and c.pair==n.pair) then return false end
    local a,b=rockSide(g,c,i),rockSide(g,n,opposite[i])
    if not (a and b) then return false end
    return a>=.6 and b<=.2 or b>=.6 and a<=.2
end
-- A narrow strip of rock beside the cap identifies a divider.
-- Solid cliff faces use the ordinary sloping terrain instead.
local function paintedDivider(g,c)
    local ts=g.sources[c.pair]
    local tile,top=Art.tile(ts,c.mid),capInk(g,ts)
    if not (tile and top) then return end
    -- Ignore the horizontal bands painted across a corner stamp.
    local rock=0
    for j=4,11 do for i=0,15 do
        if not top[Art.pixel(ts,tile,i,j)] then rock=rock+1 end
    end end
    return rock<13*8
end
local function fitRidge(g,c,x,z,height)
    local rise=g.bankHeight
    if c.bankEdges==shapes[0x291] or c.bankEdges==shapes[0x289] then
        c.bankBase=height-rise
        -- A divider can use the same painted top all the way to
        -- the path. Fold its exposed shoulder over the vertical drop.
        -- A painted edge above a lower shelf folds down to that shelf.
        if c.bankEdges==shapes[0x291] then
            local function side(i)
                local n=g:at(x+dx[i],z+dz[i])
                if openSide(n,height) then return true end
                if n and n.bankEdges and n.bankBase and n.bankBase<height and (rockSide(g,c,i) or 0)>=.6 then
                    local edge=n.bankEdges[opposite[i]]
                    if edge=="face" then return n.bankBase,n end
                    if edge==0 then return n.bankBase end
                end
                if n and n.bankEdges==shapes[0x291] and n.bankBase and n.bankBase+rise<height
                    and paintedDrop(g,c,n,i) then return n.bankBase+rise end
            end
            local w,west=side(4)
            local e,east=side(2)
            if w and not e or e and not w then
                c.bankEdges,c.ridgeSide=shapes[w and 0x290 or 0x292],true
                c.divider=paintedDivider(g,c)
                local shelf=w or e
                if shelf~=true then c.bankBase,c.bankRise=shelf,height-shelf end
                c.flankFace=west or east
            end
        end
        c.ridgeCap=not c.ridgeSide
        return
    end
    if c.bankBase+rise>=height then return end
    -- Preserve measured stair and landing contacts. A front can
    -- end on a lower shelf instead of dropping to the cave floor.
    for i,edge in ipairs(c.bankEdges) do
        local n=g:at(x+dx[i],z+dz[i])
        if n and (n.steps or edge==1 and n.climb) then return end
    end
    local n=g:at(x,z+1)
    if c.bankEdges[3]==0 and n and n.bankEdges and n.bankEdges[1]==1 then
        c.bankBase=math.min(height-rise,n.bankBase+(n.lowBank or rise))
    end
    if c.bankBase+rise<height then c.bankRise=height-c.bankBase end
end
-- A stack measures the height of the roof behind it. Resolve all
-- columns before following the roof around corners. The ground can
-- be higher on one side of a divider than on the other.
local function caveRidges(g,cells,rise)
    local stacks={}
    for i=#cells,1,-1 do
        rest(g,i,64)
        local c,x,z=unpack(cells[i])
        local n=g:at(x,z+1)
        if c.bankEdges==shapes[0x299] and n and n.bankEdges==c.bankEdges and not c.plate then
            local a,b=g:at(x-1,z),g:at(x+1,z)
            if not (a and a.steps or b and b.steps) then
                c.bankBase=n.bankBase+(n.lowBank or rise)
                c.continues,n.continued=true,true
                stacks[#stacks+1]=cells[i]
            end
        end
    end
    local seen={}
    for _,seed in ipairs(stacks) do
        if not seen[seed[1]] and not seed[1].lowBank then
            local roof={seed}
            seen[seed[1]]=true
            local k,height=1,0
            while k<=#roof do
                rest(g,k,64)
                local c,x,z=unpack(roof[k])
                height=math.max(height,c.bankBase+rise)
                for i,edge in ipairs(c.bankEdges) do
                    local a,b=x+dx[i],z+dz[i]
                    local n=g:at(a,b)
                    if (edge==1 or edge=="east" or edge=="west") and n and not seen[n] and n.bankEdges
                        and n.bankEdges[opposite[i]]==edge and not n.lowBank and not paintedDrop(g,c,n,i) then
                        seen[n]=true
                        roof[#roof+1]={n,a,b}
                    end
                end
                k=k+1
            end
            -- Resolve the fronts first, so a divider sees their final pitch.
            for i,q in ipairs(roof) do
                rest(g,i,32)
                if q[1].bankEdges~=shapes[0x291] then fitRidge(g,q[1],q[2],q[3],height) end
            end
            local divider,rock,landing
            local trims={}
            for i,q in ipairs(roof) do
                rest(g,i,32)
                local c,x,z=unpack(q)
                if c.bankEdges==shapes[0x291] then fitRidge(g,c,x,z,height) end
                divider=divider or c.divider
                if c.bankEdges==shapes[0x299] and not c.continues then
                    local floor=g:at(x,z+1)
                    if floor and floor.plate then landing=true end
                end
                if c.divider and g:mid(x,z+1)==c.mid then trims[c.bankEdges]=c.mid end
                -- Continue the repeating front texture around the sides.
                -- End stamps carry a corner outline, so sample inside a run.
                if not rock and c.continues and g:mid(x+1,z)==c.mid and g:mid(x,z+1)==c.mid then
                    rock=c.mid
                end
            end
            if divider then
                -- At a landing the lower rock row turns into the stair
                -- corners. Keep that row in its own cells and stand just
                -- the upper row upright. Count its depth once across the
                -- connected roof so the cap stays level at the dividers.
                local course=1/Mesh.caveRise
                local top=height-2*rise+course+(landing and rise or course)+RidgeWall.drop
                for _,q in ipairs(roof) do
                    local c,x,z=unpack(q)
                    c.wallTop,c.wallRock=top,rock
                    if c.bankEdges==shapes[0x299] then
                        local lower,rows=c,1
                        if c.continues then
                            local bottom=g:at(x,z+1)
                            if landing then bottom.wallApron=c.bankBase
                            else lower,rows=bottom,2 end
                        end
                        lower.wallRows,lower.wallFoot=rows,lower.bankBase
                        local lip=g:at(x,z-1)
                        lower.wallTop,lower.wallRock=top,rock
                        lower.wallLip=z-1
                        if lip and lip.bankEdges then
                            lip.wallFill=trims[lip.bankEdges] or g.geology.top
                            if lower~=c then c.wallFill=lip.wallFill end
                        end
                    end
                end
            end
        end
    end
end
-- Two complete end rows can touch without any floor between them.
-- Validate the whole span before replacing both ends with one course.
local function joinRidges(g,start,x,z)
    local function matches(c,stamp)
        return c and c.bankEdges==shapes[stamp] and c.pair==start.pair and sameCourse(c,start)
            and not (c.void or c.water or c.wetCorner or c.upperBank or c.bankEnd or c.bankStart
                or c.continues or c.continued or c.portal or c.outlet or c.bankDoor or c.springWall or c.raisedToes)
    end
    for i=x,(g.survey or g).x1 do
        local a,b=g:at(i,z),g:at(i,z+1)
        local col=i==x and 0 or a and a.bankEdges==shapes[0x29a] and 2 or 1
        if not (matches(a,0x298+col) and matches(b,0x288+col)) then return end
        if col==2 then
            for j=x,i do
                local offset=j==x and -1 or j==i and 1 or 0
                for row=z,z+1 do
                    local c=g:at(j,row)
                    c.bankEdges,c.joinStamp=shapes[0x291+offset],g.geology.top+offset
                end
            end
            return
        end
    end
end

-- A painted rear rim can run well beyond the last coloured rock,
-- then repeat across several rows of border. Keep that whole apron at
-- grade. Stacking the repeated rows would invent a new tier per row.
local function joinRims(g,rims,cells)
    local k=1
    while k<=#rims do
        local c,x,z=unpack(rims[k])
        c.rockScale=0
        for i=1,4 do
            local a,b=x+dx[i],z+dz[i]
            local n=g:at(a,b)
            if n and not n.layered and n.pair==c.pair and not (n.void or n.upperBank or n.water
                or n.panel or n.outlet or n.springWall or n.heights) then
                -- The same art can continue past a collision boundary.
                local flat=n.coll==0 and n.mid==c.mid and not (n.cliff or n.form or n.plate or n.steps or n.apron)
                if flat or n.bankEdges==shapes[0x289] then
                    n.layered,n.bankEdges,n.bankFace=true,nil,nil
                    rims[#rims+1]={n,a,b}
                end
            end
        end
        k=k+1
    end
    local banks={}
    for _,q in ipairs(cells) do
        if q[1].bankEdges then banks[#banks+1]=q end
    end
    return banks
end

-- A path can wrap around a divider at a single height. Require a
-- measured floor on both sides and a second matching toe along the
-- run so an isolated obstacle cannot flatten a continuous wall.
local function levelDivider(g,c,x,z,top)
    for i,edge in ipairs(c.bankEdges) do
        local n=edge==1 and g:at(x+dx[i],z+dz[i])
        if n and n.climb and n.plate==top and not (n.steps or n.bankEdges) and c.bankEdges[opposite[i]]==0 then
            for _,j in ipairs({i%4+1,(i+2)%4+1}) do
                local a=g:at(x+dx[j],z+dz[j])
                local b=g:at(x+dx[j]-dx[i],z+dz[j]-dz[i])
                if a and a.bankEdges and a.bankEdges[i]==1 and a.bankEdges[opposite[i]]==0
                    and b and b.plate==top and not (b.steps or b.bankEdges) then return true end
            end
        end
    end
end

-- Fold the rim away from a shaft or pit. Higher courses would also
-- hide the player one step beside it. Carry the low edge across those
-- approaches only when the straight bank continues past them.
local function openingLip(g,c,x,z)
    local rise=bankRise(g,c)
    local top=c.bankBase+rise
    local low=math.min(top,rise*c.heights[1])
    c.openingLip={low,low}
    for _,step in ipairs({-1,1}) do
        local side=step==1 and 2 or 1
        for i=1,c.bankBase>0 and 2 or 1 do
            local n=g:at(x+step*i,z)
            if not (n and n.bankEdges==c.bankEdges and sameCourse(c,n) and not (n.plate or n.upperBank or n.bankEnd)) then break end
            n.openingLip=n.openingLip or {top,top}
            n.openingLip[3-side]=low
            if i==2 then g:at(x+step,z).openingLip[side]=low end
        end
    end
end

-- A measured landing behind the crest fixes the entire stack.
-- Only trace the stack when a support would otherwise lift it.
local function hasLanding(g,x,z,edges)
    local landing
    repeat
        z=z-1
        landing=g:at(x,z)
    until not landing or landing.bankEdges~=edges
    return landing and landing.climb and not landing.bankEdges
end

-- Anchor the foot of a slope to the adjoining walkable path or
-- waterline. Propagate across matching profiles so a second course
-- starts directly on the first, without a second layer of geometry.
function B.plan(g,rock)
    local rise=g.bankHeight
    local cells,rims,gaps,voids={},{},{},{}
    -- Classify the entire patch first. A level map may have no
    -- walkable plateau at all and still contain several rock courses.
    local s=g.survey or g
    for z=s.z0,s.z1 do
        if g.checkpoint and z%4==0 then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            local edges,face
            if not c.fillStamp then edges,face=profile(g,x,z,c,rock,gaps) end
            -- The border is planned last, around the finished map.
            local level=edges==shapes[0x71] and (c.mid==0x71 or c.mid==0x351)
            if c.fillStamp or c.void and edges and (level or g.outdoor and not c.layered) then
                c.outer=true
                voids[#voids+1]={c,x,z}
            elseif c.layered then
                if edges==shapes[0x289] and not c.upperBank then rims[#rims+1]={c,x,z} end
            elseif edges then
                c.bankEdges,c.bankFace=edges,face
                if g.springs and edges==shapes[0x291] and (g:behavior(x-1,z)==0x28 or g:behavior(x+1,z)==0x28) then
                    c.poolSide=true
                end
                cells[#cells+1]={c,x,z}
            end
        end
    end
    -- Dense ridges can fill the patch. Budget the course and corner
    -- passes too, even when a single course spans every sampled row.
    if g.checkpoint then g.checkpoint(g) end
    if g.cave then
        -- A straight rim and an inside turn can share the same artwork.
        -- Rock arriving from the north decides which one this is.
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            local c,x,z=unpack(q)
            if c.bankEdges==shapes[0xba] or c.bankEdges==shapes[0xbb] then
                local n=g:at(x,z-1)
                local side=n and n.bankEdges and n.bankEdges[3]
                local stamp=side=="east" and 0xba or side=="west" and 0xbb or side==1 and 0x289
                if stamp then c.bankEdges=shapes[stamp] end
            end
        end
        -- The rear corner of a nested tier is painted like a turn between
        -- a front and a flank. A turn has the front beside it. Here a rim or
        -- the foot of the next tier arrives on one side, and the tier below
        -- runs past on the other.
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            local c,x,z=unpack(q)
            local side=c.bankEdges==shapes[0xb2] and 1 or c.bankEdges==shapes[0xb3] and -1
            local rim,lower=side and g:at(x-side,z),side and g:at(x+side,z)
            local arrives=rim and rim.bankEdges and (rim.bankEdges[1]=="back" and rim.bankEdges[3]==1
                or rim.bankEdges[side>0 and 2 or 4]==0)
            if arrives and lower and lower.bankEdges and type(lower.bankEdges[side>0 and 4 or 2])=="number" then
                c.bankEdges=shapes[side>0 and 0x28a or 0x288]
            end
        end
    end
    if #rims>0 then cells=joinRims(g,rims,cells) end
    -- Group a continuous course before solving its height. An open
    -- foot can share a grid line with the foot of a separate cliff.
    -- Only a crest or a matched slope joins two cells into one course.
    if g.climb then
        landings(g,cells)
        if g.outdoor then hollows(g) end
    end
    -- Two tiers of a nested ring can merge at a single corner, so that
    -- their shared course stands on itself. Pull them apart there. Each
    -- slope keeps to its nearest foot, on open ground or on a course that
    -- stands there, and steps up where it rests on another tier. The level
    -- caps follow, highest first. A tier in between can end behind the next
    -- one, so a cap only takes the level of a foot when no crest meets it.
    local function divide(course)
        local queue,last,feet={},{},{}
        local function settle(q,level)
            q[1].bankBase,q[1].course=level,nil
            queue[#queue+1]=q
        end
        local function reach(q,flat)
            local c,x,z=unpack(q)
            for i,edge in ipairs(c.bankEdges) do
                local a,b=x+dx[i],z+dz[i]
                local n=g:at(a,b)
                local other=n and n.course==course and n.bankEdges[opposite[i]]
                if not other or edge=="back" or flat~=(edge==1 and other==1) then
                    if other==1 and edge==1 then last[#last+1]=q end
                elseif edge==other then settle({n,a,b},c.bankBase)
                elseif edge==0 and n.bankEdges==shapes[0x71] then feet[#feet+1]={n,a,b,math.max(lowest(g,n),c.bankBase-rise)}
                elseif type(edge)=="number" and type(other)=="number" then
                    settle({n,a,b},math.max(lowest(g,n),c.bankBase+(edge-other)*rise))
                end
            end
        end
        for idx,q in ipairs(course) do
            rest(g,idx,64)
            local c,x,z=unpack(q)
            for i,edge in ipairs(c.bankEdges) do
                local n=edge==0 and c.bankEdges[1]~="back" and not doorway(g,c,x,z) and g:at(x+dx[i],z+dz[i])
                local lower=n and n.bankEdges and n.bankEdges[opposite[i]]==1 and n.course
                if n and openFloor(n) and not n.plate then
                    settle(q,0)
                    break
                elseif lower and lower~=course and lower.grounded and not lower.below then
                    settle(q,rise)
                    break
                end
            end
        end
        local k=1
        while k<=#queue do
            while k<=#queue do
                rest(g,k,64)
                reach(queue[k],false);k=k+1
            end
            -- Cross one ring of caps, then follow any slope it meets.
            local edge=last
            last={}
            table.sort(edge,function(a,b)
                if a[1].bankBase~=b[1].bankBase then return a[1].bankBase>b[1].bankBase end
                if a[3]~=b[3] then return a[3]<b[3] end
                return a[2]<b[2]
            end)
            for idx,q in ipairs(edge) do
                rest(g,idx,64)
                reach(q,true)
            end
            if k>#queue then
                for _,q in ipairs(feet) do
                    if q[1].course==course then settle(q,q[4]) end
                end
                feet={}
            end
        end
    end
    local function solve(border)
        local courses={}
        for idx,seed in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            if not seed[1].course and not seed[1].bankBase and (border or not seed[1].void) then
                local course={seed}
                seed[1].course=course
                courses[#courses+1]=course
                local k=1
                while k<=#course do
                    rest(g,k,64)
                    local c,x,z=unpack(course[k])
                    for i,edge in ipairs(c.bankEdges) do
                        local a,b=x+dx[i],z+dz[i]
                        local n=g:at(a,b)
                        if n and n.void and not border then n=nil end
                        if n and n.bankEdges and not n.bankBase and n.lowBank==c.lowBank then
                            local other=n.bankEdges[opposite[i]]
                            if (edge==other and edge~=0 and edge~="back" or turns(c,n,i)) and not n.course then
                                n.course=course
                                course[#course+1]={n,a,b}
                            elseif edge==0 and other==1 then
                                if n.course==course then course.folded=true end
                                -- Consecutive front faces form a vertical stack. A
                                -- distant gap at grade is weaker evidence than this
                                -- shared lip, unlike side stripes on a single shelf.
                                local vertical=g.outdoor and i==3 and c.bankEdges[1]==1 and n.bankEdges[3]==0
                                course.below=course.below or {}
                                course.below[n]=(vertical or c.upperBank) and "stack" or course.below[n] or "side"
                                course.rests=(course.rests or 0)+1
                            end
                        elseif n and n.bankBase and border then
                            -- The settled map supports its border. Fill that took its
                            -- level from a row of the map is no support of its own.
                            if edge==0 and n.bankEdges[opposite[i]]==1 and not n.void then
                                course.base=math.max(course.base or 0,n.bankBase+bankRise(g,n))
                            end
                        elseif n and not n.void and not n.weld then
                            local lintel=i==3 and doorway(g,c,x,z)
                            if lintel then
                                course.below=course.below or {}
                                course.below[lintel]="stack"
                            elseif n.steps and n.steps.flight and edge=="face" then
                                course.base=math.max(course.base or 0,n.steps.base or n.steps.low)
                            elseif not n.steps and type(edge)=="number" then
                                if n.plate then
                                    course.base=math.max(course.base or 0,n.plate-edge*(c.lowBank or rise))
                                elseif not n.cliff and (edge==0 or n.coll==0 and not n.bankEdges) then
                                    course.grounded=(course.grounded or 0)+(i==3 and math.huge or 1)
                                end
                            end
                        end
                    end
                    k=k+1
                end
            end
        end
        for idx,course in ipairs(border and {} or courses) do
            rest(g,idx,16)
            if course.folded and course.grounded and not course.base and not course[1][1].lowBank then divide(course) end
        end
        -- Lift each unanchored course once, starting with the nearest
        -- floor. Painted ridges can loop back on themselves. Never let a
        -- cycle raise a known landing or accumulate an unbounded height.
        local queue={}
        for idx,course in ipairs(courses) do
            rest(g,idx,16)
            local supported,hasStack=false,false
            for n,join in pairs(course.below or {}) do
                local lower=n.course
                if not lower then course.base=math.max(course.base or 0,n.bankBase+rise)
                elseif lower~=course then
                    supported=true
                    hasStack=hasStack or join=="stack"
                    lower.above=lower.above or {}
                    lower.above[course]=n.lowBank or rise
                end
            end
            -- Scattered ground beside a long course is weaker than the
            -- tier it rests on, unless the ground lies at its front foot.
            local grounded=course.grounded and not hasStack and (border or course.grounded>=(course.rests or 0))
            if not supported or course.base or grounded then
                course.base=course.base or 0
                queue[#queue+1]=course
            end
        end
        local k=1
        while k<=#queue do
            rest(g,k,128)
            local lower=queue[k]
            for upper,h in pairs(lower.above or {}) do
                if not upper.base then
                    upper.base=lower.base+h
                    queue[#queue+1]=upper
                end
            end
            k=k+1
        end
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            local c=q[1]
            if c.course then c.bankBase,c.course=c.course.base or 0,nil end
        end
    end
    solve(false)
    if g.checkpoint then g.checkpoint(g) end
    if not g.climb then
        -- Only a foot on open ground is sure of its level here. A crest
        -- can stop at a doorway or a wall of any height.
        retrace(g,cells,function(c,x,z)
            local crest
            for i,edge in ipairs(c.bankEdges) do
                local n=type(edge)=="number" and c.bankEdges[1]~="back" and g:at(x+dx[i],z+dz[i])
                if n and openFloor(n) then
                    if edge==0 then return n.plate or 0,1,1 end
                    crest=true
                end
            end
            if crest then return 0,1,3 end
        end,true)
        if g.checkpoint then g.checkpoint(g) end
    end
    local edge={}
    for idx,q in ipairs(cells) do
        rest(g,idx,256)
        if q[1].bankBase and not q[1].void then edge[#edge+1]=q end
    end
    local at=1
    while at<=#edge do
        if g.checkpoint and at%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(edge[at])
        for i,side in ipairs(c.bankEdges) do
            local a,b=x+dx[i],z+dz[i]
            local n=g:at(a,b)
            if n and n.void and n.bankEdges and not n.bankBase and n.lowBank==c.lowBank
                and side==n.bankEdges[opposite[i]] and side~=0 and side~="back" then
                n.bankBase=c.bankBase
                edge[#edge+1]={n,a,b}
            end
        end
        at=at+1
    end
    solve(true)
    if g.checkpoint then g.checkpoint(g) end
    if g.cave then caveRidges(g,cells,rise) end
    -- A front can stand on the roof of a ridge that runs into it. Its
    -- painted neighbours may have carried the floor level along the
    -- wall. Start it on that roof, then lift the faces stacked above.
    if g.cave then
        -- The wall keeps its crest over the ridge. Where the two sides
        -- differ, the lower one runs across.
        local function crestBeside(c,x,z)
            local crest
            for d=-1,1,2 do
                local a=x+d
                local n,below=g:at(a,z),g:at(a,z+1)
                while n and n.bankEdges==c.bankEdges and below and below.bankEdges and below.bankEdges[1]==1
                    and below.bankEdges~=c.bankEdges do
                    a=a+d
                    n,below=g:at(a,z),g:at(a,z+1)
                end
                if n and n.bankEdges==c.bankEdges and n.bankBase then
                    local h=n.bankBase+bankRise(g,n)
                    crest=math.min(crest or h,h)
                end
            end
            return crest
        end
        for idx=#cells,1,-1 do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            local c,x,z=unpack(cells[idx])
            local n=c.bankEdges==shapes[0x299] and g:at(x,z+1)
            if n and n.bankEdges and n.bankBase and not c.plate and not c.lowBank then
                local support
                if n.bankEdges==c.bankEdges then support=c.continues and n.bankBase+(n.lowBank or rise)
                elseif n.bankEdges[1]==1 then support=n.bankBase+bankRise(g,n) end
                local overhang=n.ridgeCap and not c.continued and support and c.bankBase>support
                if support and (c.bankBase<support or overhang) and not hasLanding(g,x,z,c.bankEdges) then
                    local crest=c.bankBase+bankRise(g,c)
                    if n.bankEdges~=c.bankEdges then crest=math.max(crest,crestBeside(c,x,z) or crest) end
                    c.bankBase=support
                    c.bankRise=crest-support>rise and crest-support or nil
                end
            end
        end
    end
    -- A doorway occupies the lower face, not the course above it.
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        local door=g:at(x,z+1)
        if door and door.bankDoor and c.bankEdges==shapes[0x79] then
            c.bankBase=door.bankBase+bankRise(g,door)
        end
    end
    -- The arch itself reaches from that course down to its threshold.
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        if doorway(g,c,x,z) then
            local top=c.bankBase+bankRise(g,c)
            c.bankBase=g:at(x,z+1).plate or 0
            c.bankRise=top-c.bankBase
        end
    end
    -- Two slopes can meet toe to toe with no floor between them. The
    -- lower toe is the bottom of that crease. Extend the higher slope
    -- down to it instead of standing it on an upright strip.
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        local drop
        for i,side in ipairs(c.bankEdges) do
            local n=g:at(x+dx[i],z+dz[i])
            -- A toe already resting on a floor or a flight stays there.
            if n and (n.steps or side==0 and not n.bankEdges and not n.void) then drop=nil;break end
            if side==0 and n and n.bankEdges and n.bankEdges[opposite[i]]==0 and n.bankBase<c.bankBase then
                drop=math.min(drop or n.bankBase,n.bankBase)
            end
        end
        if drop and not c.lowBank and not c.plate and not c.continues and not c.continued then
            q[4]=drop
        end
    end
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c=q[1]
        if q[4] then
            c.bankRise=c.bankBase+bankRise(g,c)-q[4]
            c.bankBase=q[4]
        end
    end
    -- Prefer the floor at the exposed foot over a more distant support.
    -- Stretch just this face, keeping its upper edge on the solved roof.
    if g.checkpoint then g.checkpoint(g) end
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        local above,below=g:at(x,z-1),g:at(x,z+1)
        local endCap=c.ridgeSide and not c.divider and not (above and above.ridgeSide or below and below.ridgeSide)
        if not (c.plate or c.void or c.bankDoor or c.portal or c.continues or c.continued or c.upperBank or endCap or c.shoreWater) then
            local foot,conflict,crest
            for i,levelAtEdge in ipairs(c.bankEdges) do
                local n=levelAtEdge==0 and g:at(x+dx[i],z+dz[i])
                -- A single row of rock can span several courses from a
                -- high path to a beach. Fit fronts and flanks alike,
                -- including the ground underneath trees at the crest.
                if g.outdoor and n and c.bankEdges[opposite[i]]==1 then
                    local path=g:at(x-dx[i],z-dz[i])
                    if path and path.climb and path.plate and not (path.steps or path.bankEdges or path.void) then
                        crest=path.plate
                        if n.beh==0x15 and not n.void then foot=0 end
                    end
                end
                -- A boulder in a cave rests on the same floor as the rock.
                local boulder=g.cave and n and n.stone
                if n and (n.climb or n.coll==0 or n.coll==0x2b or boulder) and not (n.void or n.cliff or n.water or n.form
                    or n.bankEdges or n.steps or n.apron or n.deck or n.entry or n.ladder or n.stone and not boulder) then
                    local level=n.plate or 0
                    if g.outdoor and i==3 and n.rearRim then level=level-rise end
                    if foot and foot~=level then conflict=true end
                    foot=level
                end
            end
            local top=c.bankBase+bankRise(g,c)
            if crest and crest>top then
                c.bankRise=crest-c.bankBase
                top=crest
            end
            if foot and not conflict and foot~=c.bankBase then
                if foot<top then c.bankBase,c.bankRise=foot,top-foot
                elseif foot==top and g.cave and not c.lowBank and levelDivider(g,c,x,z,top) then
                    c.bankBase,c.bankRise=top,0
                elseif foot>top and c.bankEdges[1]==c.bankEdges[3] and g.cave and not c.lowBank then
                    local across=g:at(x+(c.bankEdges[2]==0 and -1 or 1),z)
                    if across and across.bankEdges then c.bankBase=foot end
                end
            end
        end
    end
    -- Two flanks of different tiers can end on a single rim. The inside
    -- turn of the lower one would leave a pit in that rim. Carry its crest
    -- up instead, so the step between the tiers stays behind the rim.
    for idx,q in ipairs(cells) do
        if g.checkpoint and idx%128==0 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        local side=c.bankEdges==shapes[0xba] and -1 or c.bankEdges==shapes[0xbb] and 1
        if side and not (c.plate or c.void or c.lowBank or c.bankRise) then
            local top=c.bankBase+rise
            local function crest(n) return n and n.bankEdges and not n.void and n.bankBase+bankRise(g,n) or 0 end
            local south,inner,outer=g:at(x,z+1),crest(g:at(x+side,z)),crest(g:at(x-side,z))
            local level=south and south.bankEdges and south.bankEdges[1]==1 and crest(south) or 0
            if level>top and inner>=level and outer>=level then c.bankRise=level-c.bankBase end
        end
    end
    if g.outdoor then
        -- A missing section must not relay heights from a different
        -- course behind it. Fit it only after solving both neighbours.
        for _,q in ipairs(gaps) do
            local c,x,z=unpack(q)
            local a,b=g:at(x-1,z),g:at(x+1,z)
            if a.bankEdges and b.bankEdges and a.bankBase==b.bankBase and a.lowBank==b.lowBank and a.bankFace==b.bankFace then
                -- A corner can extend above the neighbouring straight
                -- face. Only the common height belongs to the gap.
                c.bankEdges,c.joinStamp,c.bankFace=shapes[0x79],a.bankFace,a.bankFace
                local h=math.min(bankRise(g,a),bankRise(g,b))
                c.bankBase,c.lowBank=a.bankBase,a.lowBank
                if h~=(c.lowBank or rise) then c.bankRise=h end
                cells[#cells+1]=q
            end
        end
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            -- At either end a matching straight front and side
            -- determine the whole cross section of their turn.
            local c,x,z=unpack(q)
            local edges=c.bankEdges
            local inner=edges[1]==1
            local side=edges[inner and 3 or 1]
            if (side=="east" or side=="west") and (edges[2]=="face" or edges[4]=="face") then
                local front=g:at(x+(edges[2]=="face" and 1 or -1),z)
                local flank=g:at(x,z+(inner and 1 or -1))
                if front and front.bankRise and front.bankRise>rise and flank and flank.bankEdges
                    and flank.bankEdges[inner and 1 or 3]==side and sameCourse(front,flank) then
                    c.bankBase,c.bankRise=front.bankBase,front.bankRise
                end
            end
            turnFlank(g,unpack(q))
        end
    end
    if g.cave and g.climb then basins(g) end
    -- A cap or flank can run straight into walkable ground without
    -- a painted front. Finish the last row at the walking height so
    -- closeEdges doesn't hang an extra strip of wall over the floor.
    for index,q in ipairs(cells) do
        if g.checkpoint and index%128==1 then g.checkpoint(g) end
        local c,x,z=unpack(q)
        local n=g:at(x,z+1)
        if c.flankFace then
            local foot=c.flankFace.bankBase
            c.bankBase,c.bankRise=foot,c.bankBase+bankRise(g,c)-foot
        end
        -- Turn the last shoulder into the front instead of flattening
        -- it against a square end. Keep the opposite edge on the face.
        if c.ridgeSide and n and n.bankEdges==shapes[0x299] and sameCourse(c,n) then
            local east=c.bankEdges[1]=="east"
            if openSide(g:at(x+(east and 1 or -1),z+1),c.bankBase+rise) then
                n.bankEdges=shapes[east and 0x29a or 0x298]
            end
        end
        joinFeet(g,c,x,z)
        -- Two straight side profiles may be reached from opposite
        -- landings. Join the full width of their cross sections at
        -- the seam, preserving the pitch across the face.
        local side=c.bankEdges[1]
        if (side=="east" or side=="west") and c.bankEdges[3]==side and n and n.bankEdges==c.bankEdges
            and not (c.flankFace or n.flankFace) and n.bankBase~=c.bankBase and n.lowBank==c.lowBank and n.bankRise==c.bankRise then
            local left,right=g:at(x-1,z+1),g:at(x+1,z+1)
            if left and left.bankEdges and right and right.bankEdges then
                n.bankStart=c.bankBase
            end
        end
        -- A side running into a painted lower layer meets its level
        -- boundary, just as it does at the start of a walkable path.
        if n and n.layered and (side=="east" or side=="west") and c.bankEdges[3]==side
            and (c.bankBase==0 or n.rockScale==0) then
            c.bankEnd=0
        end
        local pool=g.springs and n and (n.form=="poolEdge" or n.beh==0x28 and n.coll==0)
        -- Lower the entire painted approach to the pool. On the far
        -- rim, keep the outside corners on the surrounding rock.
        local bath=g.springs and g:at(x,z-1)
        if pool and (c.bankEdges==shapes[0x291] or c.bankEdges[3]==0) then
            c.bankEnd=n.plate or 0
            c.poolSlope=true
        elseif bath and c.bankEdges==shapes[0x289] and (bath.beh==0x28 or bath.form=="poolEdge" or bath.poolSide) then
            local top=c.bankBase+bankRise(g,c)
            local level=bath.poolSide and bath.bankBase+bankRise(g,bath) or bath.plate or 0
            local left=bath.poolSide and g:behavior(x-1,z-1)~=0x28 and top or level
            local right=bath.poolSide and g:behavior(x+1,z-1)~=0x28 and top or level
            c.capCorners={left,right,top,top}
        elseif c.bankEdges[3]~=0 and not c.water and not c.wetCorner and n and n.coll==0 and (n.beh==0 or n.beh==12)
            and not (n.bankEdges or n.void or n.water or n.steps or n.form or n.deck or n.cliff or n.mouth)
            and not (g.building and g.building[g.key(x,z+1)]) and ((n.plate or 0)<=c.bankBase or n.climb) then
            c.bankEnd=n.plate or 0
        end
    end
    -- Different supports can reach the same patch of unbroken rock.
    -- Interpolate across the cap using one height per shared vertex.
    if g.outdoor then
        if g.checkpoint then g.checkpoint(g) end
        -- A rear corner returning immediately into an inside turn
        -- paints a detail on the plateau. It has no exposed flank.
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            local c,x,z=unpack(q)
            local south=g:at(x,z+1)
            local north=g:at(x,z-1)
            local flank=c.bankEdges[3]
            -- A rear shoulder may meet two walking levels while the
            -- bank behind it continues up a different tier. Anchor the
            -- shoulder to the paths, keeping the taller face separate.
            if c.bankEdges[1]=="back" and (flank=="east" or flank=="west") and not (c.void or c.shoreWater or c.wetCorner) then
                local side=flank=="east" and 1 or -1
                local inside,outside=g:at(x-side,z),g:at(x+side,z)
                local h=inside and inside.climb and not (inside.steps or inside.bankEdges) and inside.plate
                if h and outside and outside.climb and not (outside.steps or outside.bankEdges)
                    and (outside.plate or 0)==c.bankBase and h==c.bankBase+rise and bankRise(g,c)>rise then
                    c.bankRise=nil
                    c.pointed=true
                elseif h and c.bankEnd==h and c.bankBase==h and north and north.bankEdges and outside and outside.bankEdges
                    and north.bankBase+bankRise(g,north)==h and outside.bankBase+bankRise(g,outside)==h then
                    -- The path wraps around a level cap. Its corner
                    -- stamp contributes colour but no additional peak.
                    c.bankRise=0
                    c.capCorners={h,h,h,h}
                end
            end
            local beside=(c.mid==0x6b or c.mid==0x6d) and g:at(x+(c.mid==0x6d and 1 or -1),z)
            local level=beside and (beside.bankEdges and beside.bankBase+bankRise(g,beside) or beside.plate or 0)
            if beside and south and south.bankEdges==shapes[c.mid==0x6d and 0xba or 0xbb]
                and level>=c.bankBase+bankRise(g,c) then
                c.interior,south.interior=true,true
            elseif c.bankEdges[1]=="back" and (flank=="east" or flank=="west") and south and south.bankEdges then
                local side=g:at(x+(flank=="east" and 1 or -1),z)
                local top=c.bankBase+bankRise(g,c)
                if north and north.plate==top and side and sameCourse(c,south)
                    and not (c.shoreWater or c.wetCorner or c.bankEnd or south.bankEnd) then
                    if side.plate==top and south.bankEdges==shapes[flank=="east" and 0xba or 0xbb] then
                        -- The path wraps around both exposed edges at crest height.
                        c.capCorners={top,top,top,top}
                        south.capCorners=c.capCorners
                        c.capFloor=north
                    elseif c.weld and south.bankEdges[1]==flank and south.bankEdges[3]==flank then
                        -- A straight flank can itself have a raised toe where
                        -- the adjoining crest meets it. Otherwise retain its drop.
                        local lifted=south.raisedToes and south.raisedToes[flank=="east" and 2 or 1]
                        if lifted and side.bankEdges and side.bankEdges[flank=="east" and 4 or 2]==1 and sameCourse(c,side) then
                            c.capCorners={top,top,top,top}
                            c.capFloor=north
                        elseif not lifted and not (side.bankEdges or side.water) and (side.plate or 0)==c.bankBase then
                            c.capFloor=north
                        end
                    end
                end
            end
            if (c.joinStamp or c.mid)==0x6c and north and north.bankEdges==shapes[0x71] and not stacked(c,south,rise) then
                c.interior=true
            end
        end
        local function plain(c)
            return c and (c.interior or c.bankEdges==shapes[0x71]) and not (c.plate or c.bankEnd)
        end
        -- A rim or turn keeps its own crest and foot. Where the average
        -- misses it, plain caps stay level as well. That only works if the
        -- step between them hides behind the higher cap to the south.
        local function corner(c,x,z)
            local sum,count=0,0
            local lows,highs={},{}
            local fixed=false
            local function crest(n) return n.bankBase+bankRise(g,n) end
            for j=z-1,z do for i=x-1,x do
                local n=g:at(i,j)
                if plain(n) then
                    local h=crest(n)
                    sum,count=sum+h,count+1
                    lows[j],highs[j]=math.min(lows[j] or h,h),math.max(highs[j] or h,h)
                end
            end end
            local level=sum/count
            for j=z-1,z do for i=x-1,x do
                local n=g:at(i,j)
                local edges=n and not plain(n) and n.bankEdges
                if edges and crest(n)~=level
                    and (edges[j<z and 3 or 1]==1 or edges[i<x and 2 or 4]==1 or n.bankBase~=level) then
                    fixed=true
                end
            end end
            if fixed and lows[z-1]==highs[z-1] and lows[z]==highs[z] and (lows[z-1] or 0)<=(lows[z] or math.huge) then
                return crest(c)
            end
            return level
        end
        for index,q in ipairs(cells) do
            rest(g,index,64)
            local c,x,z=unpack(q)
            if plain(c) then
                c.capCorners={corner(c,x,z),corner(c,x+1,z),corner(c,x+1,z+1),corner(c,x,z+1)}
            end
            trail(g,c,x,z)
        end
    end
    if g.cave and g.geology and g.geology.top then
        for idx,q in ipairs(cells) do
            if g.checkpoint and idx%128==0 then g.checkpoint(g) end
            if q[1].bankEdges==shapes[0x298] then joinRidges(g,unpack(q)) end
            local c=q[1]
            if c.bankEdges==shapes[0x289] and c.heights and c.heights[1]<1 and c.heights[2]<1
                and not (c.plate or c.upperBank or c.bankEnd) then openingLip(g,unpack(q)) end
        end
    end
    if g.checkpoint then g.checkpoint(g) end
    Tiers.ease(g,cells,rise,bankRise,rigid)
    if g.checkpoint then g.checkpoint(g) end
    Outskirts.plan(g,voids,rise,shapes,Water.wet)
    -- A mountain can descend past the level that its paths start from.
    -- The sun map measures every height from the lowest rock.
    local datum=0
    for _,list in ipairs({cells,voids}) do
        for idx,q in ipairs(list) do
            rest(g,idx,128)
            if q[1].bankBase then datum=math.min(datum,unpack(Tiers.heights(q[1],bankRise(g,q[1])))) end
        end
    end
    g.datum=datum
end
-- A flank can end above a lower course, or start below the edge of a
-- level cap. Its art runs on over the exposed step, so the painted side
-- reaches the rock it belongs to without a patch of wall between them.
local function endFace(g,x,z,c,below)
    local edge,source=c.bankEdges[3],c
    if edge~="west" and edge~="east" and below and below.bankEdges then edge,source=below.bankEdges[1],below end
    local face=c.bankFace
    if edge=="west" or edge=="east" then
        local side=edge=="west" and 0 or 2
        if not g.outdoor then
            local own=source.bankEdges==shapes[0x290+side]
                and not (source.wetCorner or source.portal or source.bankDoor or source.springWall)
            face=own and (source.joinStamp or source.mid) or g.geology.top and g.geology.top-1+side or face
        else face=(face==0x35c and 0x353 or 0x73)+side end
    end
    return g:sampleOr(face,x,z,source.pair)
end
-- Adjacent folds can have different breakpoints even when both stamps
-- describe the same course. Compare the actual piecewise linear edges
-- in world space. Keep just the east and south runs until their partners
-- are drawn, then close only the interval between the two profiles.
local function seam(m,g,x,z,c,side,a,b,other,border)
    local axis=side==1 and 1 or 3
    if a[axis]>b[axis] then a,b=b,a end
    local function height(p,q,t)
        return p[2]+(q[2]-p[2])*(t-p[axis])/(q[axis]-p[axis])
    end
    local function point(t,y)
        return axis==1 and {t,y,z} or {x,y,t}
    end
    local u,v
    local function bridge(l,r,h,k,j,f)
        if math.abs(h-j)<1e-6 and math.abs(k-f)<1e-6 then return end
        if not u then
            -- The exposed face on a row boundary belongs to the cell behind.
            local n=not border and g:at(x+dx[side],z+dz[side])
            if c.wallTop or n and n.wallTop then
                u,v=g:sampleOr(c.wallRock or n and n.wallRock or g.geology.wall,x,z,c.pair)
            elseif side==1 and (border or n and n.bankEdges) then
                u,v=endFace(g,x,z-1,n or c,border and g:at(x,z) or c)
            else u,v=g:sampleOr(c.bankFace,x,z,c.pair) end
        end
        local left,right=point(l,math.max(h,j)),point(r,math.max(k,f))
        local low,high=point(l,math.min(h,j)),point(r,math.min(k,f))
        if (h+k>j+f)==(axis==1) then left,right,low,high=right,left,high,low end
        local ul=axis==1 and u+left[1]-x or u
        local ur=axis==1 and u+right[1]-x or u+r-l
        wallStrip(m,left,right,low,high,ul,ur,v)
    end
    for i=1,#other,2 do
        local p,q=other[i],other[i+1]
        local l,r=math.max(p[axis],a[axis]),math.min(q[axis],b[axis])
        if r>l then
            local h,k=height(a,b,l),height(a,b,r)
            local j,f=height(p,q,l),height(p,q,r)
            if (h-j)*(k-f)<0 then
                local t=l+(r-l)*(h-j)/(h-j+f-k)
                local y=height(a,b,t)
                bridge(l,t,h,y,j,y)
                bridge(t,r,y,k,y,f)
            else bridge(l,r,h,k,j,f) end
        end
    end
end
-- Adjacent rows may end at different levels, especially at the
-- back of a new outcrop. Close only unmatched edges, using the
-- actual vertices so the side follows every break in the slope.
-- Keep the part of an outline above or below a height. Each point carries
-- its fraction along the edge for the u coordinate.
local function clip(outline,y,keep)
    local out={}
    for i=1,#outline do
        local p,q=outline[i],outline[i%#outline+1]
        local pin,qin=(p[1][2]-y)*keep>=0,(q[1][2]-y)*keep>=0
        if pin then out[#out+1]=p end
        if pin~=qin then
            local f=(y-p[1][2])/(q[1][2]-p[1][2])
            local P,Q=p[1],q[1]
            out[#out+1]={{P[1]+(Q[1]-P[1])*f,y,P[3]+(Q[3]-P[3])*f},p[2]+(q[2]-p[2])*f}
        end
    end
    return out
end
-- Fill an outline with full tile lengths of rock from the top down. Every
-- point samples the row at its own depth, so a sloped edge never stretches.
local function bands(m,outline,high,low,l,r,w)
    while high>low do
        local foot=math.max(low,high-1)
        local piece=clip(clip(outline,high,-1),foot,1)
        for i=3,#piece do
            local p,q,s=piece[1],piece[i-1],piece[i]
            m:tri(p[1],q[1],s[1],l+(r-l)*p[2],w+high-p[1][2],l+(r-l)*q[2],w+high-q[1][2],
                l+(r-l)*s[2],w+high-s[1][2],1,nil,21)
        end
        high=foot
    end
end
local function closeEdges(m,g,x,z,c,edges,first)
    local open,shared,sunk
    for i,edge in ipairs(edges) do
        local n=g:at(x+dx[i],z+dz[i])
        if n then
            -- Plain ground has no wall of its own. Where a tier drops
            -- below it, the tier closes the step from underneath.
            if c.bankBase<0 and not (n.bankEdges or n.plate or n.void or n.water or n.form or n.steps) then
                sunk=sunk or {}
                sunk[i]=0
            end
            local other=n.bankEdges and n.bankEdges[opposite[i]]
            local same=other==edge and sameCourse(c,n) and edge~="back"
            local foot=n.bankBase or n.plate or 0
            if type(edge)=="number" and (not other or type(other)=="number") then
                same=c.bankBase+edge*bankRise(g,c)<=foot+(other or 0)*bankRise(g,n)
            end
            -- A landing can lift the south end of a nominally level
            -- toe. Close the exposed triangle against the lower floor.
            local lifted=(i==2 or i==4) and c.bankEnd and c.bankEnd>foot
            if edge==0 and not other and (c.raisedToes or lifted or c.capFloor or c.ridgeSide) then same=false end
            if edge==1 and other==0 and sameCourse(c,n) then same=true end
            -- A staggered run can continue one row past the adjacent
            -- shoulder. Close the wedge exposed by its descending end.
            if (i==2 or i==4) and n.bankEnd and not c.bankEnd and type(edge)=="number" and type(other)=="number" then
                local top=c.bankBase+edge*bankRise(g,c)
                if top==foot+other*bankRise(g,n) and n.bankEnd<top then same,foot=false,n.bankEnd end
            end
            -- Only the outdoor rims ramp into each other. A cave keeps both
            -- caps level, with a full course of rock between them.
            if g.outdoor and (i==1 or i==3) then
                local west,east=ramps(g,x,i==1 and z-1 or z,g.bankHeight)
                if west+east==2 then same=true end
            end
            if i==1 and c.bankStart or i==3 and n.bankStart then same=true end
            if n.form=="sky" then same=true end
            -- The landing omits its own rim against welded rock. Match
            -- its flat edge to the actual profile, including a lower
            -- rear corner or an interpolated cap above the landing.
            local landing=g.outdoor and c.weld and n.plate and not (n.steps or n.bankEdges or n.water)
                and c.lowBank==n.lowBank and (c.capCorners or edge==1 or edge=="back" or n.plate>c.bankBase)
            if landing and not c.plate then
                shared=shared or {}
                shared[i]={{x,n.plate,z},{x+1,n.plate,z+1},border=true}
                same=true
            elseif m.bankRuns and n.bankEdges and not (c.plate or n.plate or c.wetCorner or n.wetCorner
                or c.shoreWater or n.shoreWater or (c.bankDoor or n.bankDoor) and not g.cave or c.portal or n.portal) then
                local key=(i==1 or i==4) and c or n
                local runs=m.bankRuns[key]
                if not runs then runs={};m.bankRuns[key]=runs end
                local slot=(i==1 or i==3) and 1 or 2
                if i==2 or i==3 then runs[slot]={} end
                if runs[slot] then
                    shared=shared or {}
                    shared[i]=runs[slot]
                    if i==1 or i==4 then
                        runs[slot]=nil
                        if not next(runs) then m.bankRuns[key]=nil end
                    end
                    same=true
                end
            end
            if c.wallTop and not n.bankEdges then same=false end
            if not same then
                open=open or {}
                open[i]=foot
            end
        end
    end
    if not (open or shared or sunk) then return end
    local u,v=g:sampleOr(c.wallRock or c.bankFace,x,z,c.pair)
    local function join(a,b)
        local side
        if a[1]==b[1] then
            if a[1]==x then side=4 elseif a[1]==x+1 then side=2 end
        elseif a[3]==b[3] then
            if a[3]==z then side=1 elseif a[3]==z+1 then side=3 end
        end
        if side==3 and c.wallRows then return end
        local run=shared and shared[side]
        if run then
            local axis=(side==1 or side==3) and 1 or 3
            if a[axis]==b[axis] then return end
            if run.border and (side==2 or side==3) then
                if a[axis]>b[axis] then a,b=b,a end
                seam(m,g,x+dx[side],z+dz[side],c,opposite[side],run[1],run[2],{a,b},true)
            elseif side==1 or side==4 then seam(m,g,x,z,c,side,a,b,run)
            else
                if a[axis]>b[axis] then a,b=b,a end
                run[#run+1],run[#run+2]=a,b
            end
            return
        end
        local ledge=sunk and sunk[side]
        if ledge and math.min(a[2],b[2])<ledge-1e-6 then
            -- Start where the slope passes below the ground beside it.
            local p,q=a,b
            if a[2]~=b[2] then
                local f=(ledge-a[2])/(b[2]-a[2])
                local cross={a[1]+(b[1]-a[1])*f,ledge,a[3]+(b[3]-a[3])*f}
                if a[2]>ledge then p=cross elseif b[2]>ledge then q=cross end
            end
            local outline={}
            if q[2]<ledge then outline[1]={{q[1],ledge,q[3]},0} end
            if p[2]<ledge then outline[#outline+1]={{p[1],ledge,p[3]},1} end
            outline[#outline+1]={p,1}
            outline[#outline+1]={q,0}
            bands(m,outline,ledge,math.min(p[2],q[2]),u,u+math.abs(q[1]-p[1])+math.abs(q[3]-p[3]),v)
        end
        local level=open and open[side]
        if not level or math.max(a[2],b[2])<=level then return end
        local l,w=u,v
        if side==3 and not c.wallTop then l,w=endFace(g,x,z,c,g:at(x,z+1));l=l+a[1]-x end
        local r=l+(side==3 and b[1]-a[1] or math.abs(b[1]-a[1])+math.abs(b[3]-a[3]))
        local top=math.max(a[2],b[2])
        local av,bv=w+top-a[2],w+top-b[2]
        -- Only the first band follows the slope. Repeat the face below
        -- it in full tile lengths and clip the last band at the foot.
        local bottom=math.max(level,top-1)
        local t=w+top-bottom
        if math.min(a[2],b[2])<bottom then
            -- A steep diagonal drops below the first band. Clip every band
            -- to the edge, or a full-width band stands above the low end.
            local low=math.min(level,a[2],b[2])
            bands(m,{{a,0},{b,1},{{b[1],low,b[3]},1},{{a[1],low,a[3]},0}},top,level,l,r,w)
            return
        end
        if b[2]>bottom then m:tri(a,b,{b[1],bottom,b[3]},l,av,r,bv,r,t,1,nil,21) end
        if a[2]>bottom then m:tri(a,{b[1],bottom,b[3]},{a[1],bottom,a[3]},l,av,r,t,l,t,1,nil,21) end
        while bottom>level do
            local nextY=math.max(level,bottom-1)
            m:quad({a[1],bottom,a[3]},{b[1],bottom,b[3]},{b[1],nextY,b[3]},{a[1],nextY,a[3]},
                l,w,r-l,bottom-nextY,1,nil,21)
            bottom=nextY
        end
    end
    local V,I=m.vertices,m.indices
    for i=first,#I,3 do
        local a,b,d=V[I[i]],V[I[i+1]],V[I[i+2]]
        local area=(b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1])
        if math.abs(area)>1e-8 then join(b,a);join(d,b);join(a,d) end
    end
end
-- Cut a diagonal against the actual cross section of the bank below.
-- The exposed edge extends to the water even on a multi-course shore.
function B.diagonal(m,g,x,z,c)
    local d=c.joinSlope
    local south,side=g:at(x,z+1),g:at(x-d,z)
    if not (south and side and south.bankEdges and (side.bankEdges or side.plate)) then return end
    local edge=south.bankEdges[1]
    if edge~=(d<0 and "west" or "east") and edge~=1 then return end
    local height=side.plate
    if side.bankEdges then
        local flank=side.bankEdges[d<0 and 4 or 2]
        if flank=="back" or flank=="face" then flank=1 end
        if type(flank)~="number" then return end
        height=side.bankBase+flank*bankRise(g,side)
        if side.shoreWater then height=side.bankBase+.55*bankRise(g,side) end
    end
    Water.tile(m,g,x,z,c,0x273)
    local tip={d<0 and x+1 or x,height,z}
    local u,v=g:sampleOr(d<0 and 0x73 or 0x75,x,z,c.pair)
    local last,outer
    for _,row in ipairs(sections) do
        local i=row[1]/16
        local y=south.bankBase+(edge==1 and 1 or row[3])*bankRise(g,south)
        local p={x+(d<0 and i or 1-i),y,z+1}
        if last then
            local a,b=last,p
            if d<0 then a,b=b,a end
            m:tri(tip,a,b,u+tip[1]-x,v,u+a[1]-x,v+1,u+b[1]-x,v+1,1,nil,21)
        end
        outer,last=outer or p,p
    end
    local a,b=tip,outer
    if d>0 then a,b=b,a end
    u,v=g:sampleOr(0x7c,x,z,c.pair)
    local l,r={a[1],0,a[3]},{b[1],0,b[3]}
    if a[2]>0 then m:tri(a,b,l,u,v,u+1,v,u,v+1,1,nil,21) end
    if b[2]>0 then m:tri(l,b,r,u,v+1,u+1,v,u+1,v+1,1,nil,21) end
    return true
end
-- The native corner contains both rock and path. Split the
-- stamp into runs so only path pixels take the floor lighting.
local function paintedCorner(m,g,x,z,c)
    local path=c.capFloor
    local ts,soil=g.sources[c.pair],g.sources[path.pair]
    local tile,floor=Art.tile(ts,c.mid),Art.tile(soil,path.mid)
    if not (tile and floor) then return false end
    local palette={}
    for j=0,15 do for i=0,15 do palette[Art.pixel(soil,floor,i,j)]=true end end
    -- Blend from the level path into the straight flank's cross section.
    -- Split runs at both folds so the south edge matches it exactly.
    local mirror=c.bankEdges[3]=="east"
    local foot,crest=sections[2][1],sections[3][1]
    local function point(i,j)
        local t=math.max(0,math.min(1,(crest-(mirror and 16-i or i))/(crest-foot)))
        return {x+i/16,path.plate-(path.plate-c.bankBase)*t*j/16,z+j/16}
    end
    for j=0,15 do
        local start,kind=0,nil
        for i=0,16 do
            local nextKind=i<16 and (palette[Art.pixel(ts,tile,i,j)] and 5 or 0)
            local across=mirror and 16-i or i
            if nextKind~=kind or not c.capCorners and (across==foot or across==crest) then
                if kind and c.capCorners then
                    m:floor(x+start/16,z+j/16,(i-start)/16,1/16,c.capCorners[1],nil,nil,1,kind)
                elseif kind then
                    m:quad(point(start,j),point(i,j),point(i,j+1),point(start,j+1),
                        x+start/16,z+j/16,(i-start)/16,1/16,1,nil,kind)
                end
                start,kind=i,nextKind
            end
        end
    end
    return true
end
-- Level rock with nothing but more void on every side needs no edges.
local function level(g,x,z,c)
    local q=c.capCorners
    if not q or math.max(unpack(q))-math.min(unpack(q))>1e-4 then return false end
    for i=1,4 do
        local n=g:at(x+dx[i],z+dz[i])
        if n and not n.outer then return false end
    end
    return true
end
function B.draw(m,g,x,z,c)
    local edges=c.bankEdges
    if not edges then return end
    if c.outer and g.cave and level(g,x,z,c) then
        local u,v=g:sample(c.fillStamp,c.pair)
        if u then m:floor(x,z,1,1,c.capCorners[1],u,v,1,5) end
        return true
    end
    local first=#m.indices+1
    local base,h=c.bankBase-(c.plate or 0),bankRise(g,c)
    local start=#m.vertices+1
    if c.wallTop then
        RidgeWall.cap(m,g,x,z,c.wallTop)
    elseif c.wallApron then
        RidgeWall.course(m,x,z,z,c.wallApron,base,1)
    elseif not (c.capFloor and paintedCorner(m,g,x,z,c)) then
        if c.capCorners then
            local q=c.capCorners
            local u,v=x,z
            if c.joinStamp then u,v=g:sampleOr(c.joinStamp,x,z,c.pair) end
            m:quad({x,q[1],z},{x+1,q[2],z},{x+1,q[3],z+1},{x,q[4],z+1},u,v,1,1,1,nil,0)
            -- The stamp paints level rock. Slope lighting would turn the
            -- cell into a grey slab between the caps on either side.
            for k=start,#m.vertices do
                local p=m.vertices[k]
                p[6],p[7],p[8]=0,1,0
            end
        else fold(m,g,x,z,c,edges,base,h) end
    end
    C.shadeFace(m,start,base,h,21)
    if c.warp then
        local straight={}
        for i=1,4 do
            local n=type(edges[i])=="string" and edges[i]~="back" and g:at(x+dx[i],z+dz[i])
            straight[i]=n and n.capCorners and not n.capFloor
        end
        Tiers.bend(m,start,x,z,c.warp,Tiers.heights(c,h),straight)
    end
    if c.bankDoor and g.cave then
        closeEdges(m,g,x,z,c,edges,first)
        module("archway")(m,g,x,z,c.bankFace,c.pair,h,1/h,1,base)
    elseif c.bankDoor then Strata.arch(m,g,x,z,c)
    else closeEdges(m,g,x,z,c,edges,first) end
    if c.wallRows then
        RidgeWall.front(m,g,c,x,z+1,c.wallTop-RidgeWall.drop,c.wallFoot)
    end
    if c.portal then Outcrops.gate(m,g,x,z,c) end
    return true
end

-- A fence or support can cover part of a cliff stamp. The scenery
-- supplies the foreground, so fold the clean rock behind it and
-- join its actual edges to the neighbouring course.
function B.underlay(m,g,x,z,c)
    if not (c.rockStamp and c.bankEdges) then return end
    c.joinStamp=c.rockStamp
    return B.draw(m,g,x,z,c)
end
return B
