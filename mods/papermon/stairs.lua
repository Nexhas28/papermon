-- Direction comes from the live stair warp. Its footprint must also
-- contain the two supporting columns. Several non-interactive wall
-- tiles have the same behavior and must stay walls.
local _,module=...
local P,Art=module("parts"),module("art")
local Relief,Mesh=module("relief"),module("mesh")
local Architecture=module("architecture")
local S={}
local steel,ink=0x9b9ba9,0x44435a

-- Read the pigment of the treads from the two donor columns. In a new
-- tileset the same flight may be oak, marble, painted steel or carpet.
local function pigment(g,left,z)
    local votes={}
    local best,col=0,0xe2dfd3
    for i=0,1 do
        local c=g:at(left+i,z)
        local ts=g.sources[c.pair]
        local t=Art.tile(ts,c.mid)
        if t then
            for u=1,15 do
                for v=1,14,2 do
                    local q=Art.pixel(ts,t,u,v)
                    if q>0 then
                        local l=(math.floor(q/65536)+math.floor(q/256)%256*2+q%256)/1020
                        votes[q]=(votes[q] or 0)+l^3
                        if votes[q]>best then best,col=votes[q],q end
                    end
                end
            end
        end
    end
    return col
end

local function pitchedBeam(p,l,r,z,Z,u,v,h,c,light)
    if l>r then l,r,u,v=r,l,v,u end
    if z>Z then z,Z=Z,z end
    local m=p.m
    local A,B,C,D=p:pt(l,u,z),p:pt(r,v,z),p:pt(r,v,Z),p:pt(l,u,Z)
    local E,F,G,H=p:pt(l,u-h,z),p:pt(r,v-h,z),p:pt(r,v-h,Z),p:pt(l,u-h,Z)
    m:solid(A,B,C,D,c,light,true)
    m:solid(D,C,G,H,c,light,true)
    m:solid(B,A,E,F,c,light,true)
    m:solid(C,B,F,G,c,light,true)
    m:solid(A,D,H,E,c,light,true)
    m:solid(H,G,F,E,c,light,true)
end

-- Local depths are in source pixels. Move geometry only, leaving the
-- texture origin on the donor tile and the interaction grid untouched.
local function centreFlight(p,back,front,centre)
    p.z=p.z+((centre or 8)-(back+front)/2)/16
end

-- House stairs share the landing's origin. The eight steps each climb
-- two painted rows, with the plaster return flush against the near side.
function S.houseFlight(p)
    local line,gold,light=0x52526a,0xd5c56a,0xf6ee94
    local rise=2/Mesh.indoorRise
    -- Leave the central walking area of the next row clear of the rail.
    local half=12
    local back,front=8-half,8+half
    local function height(x) return (x-16)*rise/4 end
    p:foot(32,front-3,28,12,.44)
    p:box(2,.02,back+.5,14,.39,front-.5,line)
    p:top(2,14,back+.5,front-.5,.42,2,1,12,21,1.12)
    for i=0,5 do
        for _,z in ipairs({back-.3,front-.5}) do
            p:box(2+i*2,.03,z,3+i*2,.33,z+.8,line)
        end
    end

    for i=0,7 do
        local x,y=16+4*i,(i+1)*rise
        -- The entry matches the rug. Beyond it the treads extend into
        -- the wall recess to retain the full 22 painted rows.
        local rear=i==0 and back or front-22/Mesh.indoorDepth
        p:box(x,0,rear-.7,x+4,y-1,front+.7,0xb4b4a4)
        p:box(x,y-1,rear-.7,x+4,y,front+.7,line)
        p:box(x+.92,y,rear+2,x+4,y+.12,front-2,gold)
        p:box(x+.92,y,rear+.65,x+4,y+.19,rear+2,light)
        p:box(x+.92,y,front-2,x+4,y+.19,front-.65,light)
    end
    p:box(16,0,front+.7,48,.94,front+1.1,line)
    -- Join the balusters to the pitched cap at their centre lines.
    local function rail(z,Z,low,high,color)
        pitchedBeam(p,16,48,z,Z,high,height(48)+high,high-low,color)
    end
    for i=0,4 do
        local x=17+i*7.4
        local y=height(x)
        p:box(x-.7,y+.3,front-1.6,x+.7,y+6.6,front+.5,line)
        p:box(x-.4,y+1,front+.5,x+.4,y+6.6,front+.68,0xac9441)
    end
    rail(front-2,front+.86,5.9,6.8,line)
    rail(front-2.04,front+.92,6.8,8.4,0xac9441)
    rail(front-1.8,front+.65,8.4,8.58,light)
end

local G=module("geometry")
-- Keep the landing aligned with the warp. A recessed wall adds depth
-- behind the player, while the front rail stays beyond their feet.
local insetDepth=18
local frontEdge=25.5
local side,landingEdge=4,31.6
local treadWidth=(landingEdge-side)/8
local firstStep,drop,thickness=-.9,2.1,1.3
local bed=firstStep-7*drop-thickness
local shallowOffset=8-(1.5+frontEdge)/2
local step=G.panel(treadWidth,24,thickness,.5,.18,1)
-- The warp is one row in front of the fitted wall. Centre the
-- flight between the back lining and front rail on that tile.
local warpCentre=16+8
local halfRun=frontEdge+insetDepth-warpCentre
local deepStep=G.panel(treadWidth,2*halfRun,thickness,.5,.18,1)
local runner=G.panel(12,22,.5,.65,.16,1)
local halfRug=17
local landingRug=G.panel(12,2*halfRug,.5,.65,.16,1)
local function handrail(p,line,extra)
    local apron=frontEdge+extra
    -- Join the two runs under a continuous white cap. Leave one source
    -- pixel of the dark frame exposed along both sides and at each end.
    p:box(0,5.4,apron,32,8.7,30.5+extra,line)
    p:box(0,5.4,0,5,8.7,apron,line)
    p:box(1,8.7,1,4,8.82,26.7+extra,0xfffdf5)
    p:box(1,8.7,26.7+extra,31,8.82,29.3+extra,0xfffdf5)
    p:box(1,6.65,30.5+extra,31,8.4,30.62+extra,0xdee6e6)
end
local post=G.lathe({{0,0},{1.4,0},{1.4,1},{1,1.4},{1,6.2},{0,6.2}},8)
function S.descending(p,wall)
    if not wall then p.z=p.z+shallowOffset/16 end
    local extra=wall and insetDepth or 0
    local apron=frontEdge+extra
    local rear=wall and warpCentre-halfRun or 1.5
    local line=0x45455c
    -- Fit the eight steps between the linings. The last tread rests
    -- directly on the bed and needs no additional riser.
    p:box(0,bed-.5,0,32,bed,32+extra,line)
    -- Below floor level the field already attenuates light. Use a pale
    -- plaster return so the back wall remains legible behind the flight.
    p:box(0,bed,0,32,-.24,rear,0xccc6b9,1.36)
    p:box(0,-.24,0,32,0,rear,line)
    p:box(0,bed,apron,32,-.06,32+extra,0xb4b4a4)
    p:box(0,bed,rear,side,0,apron,0xb4b4a4)
    p:box(landingEdge,bed,rear,32,.08,apron,line)
    for i=0,7 do
        local left,y=landingEdge-(i+1)*treadWidth,firstStep-i*drop
        local gold=G.solid(i<4 and 0xe7d36b or 0xc6aa49,1.24)
        if i<7 then p:box(left,bed,rear,left+treadWidth,y-thickness,apron,0x826937) end
        p:shape(wall and deepStep or step,{body=line,edge=line,front=gold},
            {left+treadWidth/2,y-thickness/2,apron,pitch=-math.pi/2})
        p:box(left,y,rear+.25,left+.8,y+.09,apron-.25,line)
        p:box(left+.8,y,rear+.25,left+treadWidth-.2,y+.09,rear+2.9,i<4 and 0xf6ee94 or 0xd5c56a)
    end
    for i=0,3 do
        p:shape(post,line,{4+i*8,0,28+extra})
        p:box(3.3+i*8,1,28.8+extra,4.7+i*8,6.08,29.1+extra,0xdee6e6)
        p:shape(post,line,{2.5,0,3+i*(7.5+extra/3)})
    end
    handrail(p,line,extra)
    p:shape(wall and landingRug or runner,{body=line,front=G.art(34,1,12,22)},
        {40,.27,wall and warpCentre+halfRug or 8-shallowOffset+11,pitch=-math.pi/2})
end

-- At an open map edge there is no foreground floor to mask the
-- underside of the well. Bevel the buried ends back under the rim.
local slope=Mesh.indoorDepth/Mesh.indoorRise
local function inset(p,l,r,y,Y,z,Z,color,light)
    local low=math.max(y,(z-32)/slope)
    if low>=Y then return end
    local corner=(Z-32)/slope
    local loop={{z,low}}
    if 32+low*slope>z+.0001 then loop[#loop+1]={32+low*slope,low} end
    if corner<Y then loop[#loop+1]={Z,corner} end
    loop[#loop+1]={math.min(Z,32+Y*slope),Y}
    loop[#loop+1]={z,Y}
    p:shape(G.extrude(loop,r-l),G.solid(color,light),{(l+r)/2,0,0,yaw=-math.pi/2})
end

local wellApron=8
-- A painted well has two light rows between three continuous outlines.
-- Keep the cap and fascia in their own tileset, including mirrored ends.
local function wellTrim(p)
    local function sample(x,z) return Relief.ink(p.g,p.u*16+x,p.v*16+z) end
    local line,cap=sample(16,22),sample(16,23)
    if line<=0 or cap<=0 or line==cap then return end
    for i=4,27 do
        if sample(i,22)~=line or sample(i,23)~=cap or sample(i,24)~=cap
            or sample(i,27)~=line or sample(i,31)~=line then return end
    end
    -- Only a U-shaped sill repeats the two cap rows and outline
    -- across the back. A wall behind an L-shaped sill stays visible.
    local rear=sample(16,-7)==cap and sample(16,-6)==cap and sample(16,-3)==line
    return {line=line,cap=cap,side=sample(16,26),body=sample(16,28),rear=rear}
end

-- Some upright props share a stamp with the back of a stair opening.
-- Reserve the same half row for their bases as for the supporting floor.
function S.supportDepth(g,x,z)
    for dx=-2,2 do
        local c=g:at(x+dx,z+1)
        if c and c.coll==0x72 and (dx<0 and c.beh==0x6e or dx>0 and c.beh==0x6f) then
            return wellApron/16
        end
    end
    return 1
end

-- Read the two colours of the sloping rail only when its stripes
-- repeat at the same pitch across the flight, in either direction.
local function railPaint(p,right)
    local function sample(i,j)
        return Relief.ink(p.g,p.u*16+(right and 31-i or i),p.v*16+math.floor(i/2)+j)
    end
    local cap,shade=sample(5,5),sample(5,7)
    if cap<=0 or shade<=0 or cap==shade then return end
    for i=5,25,4 do
        if sample(i,5)~=cap or sample(i,6)~=cap or sample(i,7)~=shade then return end
    end
    return {cap=cap,side=shade}
end

-- The solid-sided flights have a four-pixel tread, a two-row rise
-- and a continuous band below the diagonal. Read in uphill order so
-- the west and east flights use the same section and colour breaks.
function S.panelFlight(p,right,paired)
    local function sample(x,y)
        return Relief.ink(p.g,p.u*16+(right and x or 31-x),p.v*16+y)
    end
    local line,base=sample(0,0),sample(25,25)
    local cap,shade=sample(14,13),sample(14,15)
    local plinth=sample(25,24)==base and 5 or 4
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local rear,front=8-14.1,8+14.1
    for i=0,7 do
        local a=4*i
        local x=right and a or 28-a
        local y=(2*i+1)/rise
        local l,r=x+(right and 1 or 0),x+(right and 4 or 3)
        p:box(x,0,rear,x+4,y-.1,front,line)
        p:box(l,y-.1,rear+1/depth,r,y,rear+3/depth,sample(a+2,-2*i))
        -- The pale two-row nosing is distinct from the rear shadow
        -- and the lavender tread. Read both edges before the guard.
        local light=sample(a+2,2-2*i)
        p:box(l,y-.1,rear+3/depth,r,y,rear+5/depth,light)
        -- The near guard hides the last six projected rows. Put the
        -- second stripe immediately above it, not underneath the rail.
        local tread=sample(a+2,5-2*i)
        p:box(l,y-.1,rear+5/depth,r,y,rear+13/depth,tread)
        p:box(l,y-.1,rear+13/depth,r,y,rear+15/depth,light)
        p:box(l,y-.1,rear+15/depth,r,y,front,tread)
    end
    -- Fill the triangular side all the way down to the coloured plinth.
    -- The crown follows the step pitch, with a separate dark lower lip.
    local function panel(z,Z,h,bottom)
        local function heights(low)
            local a,b=low/rise,(low+16)/rise
            if right then return a,b end
            return b,a
        end
        local a,b=heights(h)
        local body=G.extrude({{0,bottom},{32,bottom},{32,b},{0,a}},Z-z)
        p:shape(body,G.solid(sample(25,21),1.18),{0,0,(z+Z)/2})
        local function stripe(u,v,y,t,c)
            local l,r=heights(h+y)
            pitchedBeam(p,0,32,u,v,l,r,t/rise,c,1.15)
        end
        stripe(z,Z,1,1,line)
        stripe(z,Z,2,1,shade)
        stripe(z,Z,3,1,sample(14,14))
        stripe(z,z+1/depth,3.2,.2,sample(14,paired and 12 or 11))
        stripe(z+1/depth,Z,3.2,.2,cap)
    end
    p:box(0,0,front,32,1/rise,front+4,line)
    p:box(0,1/rise,front,32,plinth/rise,front+4,base,1.22)
    panel(front,front+4,5.2,plinth/rise)
    if paired then panel(rear-1.8,rear+1.6,2.4,0) end
    p:foot(16,front-2,24,13,.44)
end

-- A lined well, stringers and guard rails cover all four return edges.
local function build(p,right,down,tread,home,painted,exposed,well,centre)
    -- An open well matches the painted frame. It starts half a row behind
    -- the warp, centres the full-depth opening on the warp and keeps the
    -- broad front rim on the row in front.
    local open=down and centre==8
    local trim=(well or open) and wellTrim(p)
    local rear=(well or open) and wellApron-16 or 0
    local back,depth=home and 1.6 or 1.3,home and 24 or 29.5
    if well then back,depth=8-10.5/Mesh.indoorDepth,8+10.5/Mesh.indoorDepth
    elseif painted then back,depth=.16,22.5
    elseif open then back,depth=8-14,8+14
    elseif centre==16 then back=32-depth
    elseif centre==8 then back,depth=8-14.1,8+14.1 end
    local railBack=(well or open) and rear+1.3 or back
    local finish=not down and not painted and not home and railPaint(p,right)
    local border=trim and trim.body or finish and finish.side or painted and painted.border or home and 0x996c49 or steel
    local edge=finish and finish.cap or painted and painted.edge or home and 0xffe6a0 or 0xebecef
    local function x(a) return right and a or 32-a end
    local function box(l,r,y,Y,z,Z,q,luma)
        l,r=x(l),x(r)
        if r<l then l,r=r,l end
        if exposed and Z>32+y*slope then
            inset(p,l,r,y,Y,z,Z,q,luma)
        else p:box(l,y,z,r,Y,Z,q,luma) end
    end
    local front=trim and depth+4/Mesh.indoorDepth or open and depth+2 or 32
    local landing=down and p.g:at(p.x,p.z+1)
    local partition=landing and landing.stairFront and not trim and open
    local bottom=down and -17.5 or -.25
    local function rise(a)
        if painted then return a*.5/math.sqrt(1-Mesh.indoorDepth^2) end
        return down and -a*.462 or a*.54
    end
    if down then
        box(0,32,bottom-.4,bottom,rear,32,ink)
        if exposed then
            -- The lowest treads end short of the front sill after clipping.
            -- Close the slope from the bed up to the sill across all eight.
            local base=bottom-.4
            local toe=32+base*slope
            local lining=G.extrude({{toe,base},{toe+1,base},{depth,(depth-32)/slope}},32)
            p:shape(lining,ink,{16,0,0,yaw=-math.pi/2})
        end
        box(0,32,bottom,.11,rear,back,ink)
        box(0,32,bottom,trim and 0 or .11,depth,front,ink)
        -- The end risers already close the well below their treads.
        -- Carry only the exposed edge up to the landing or guard.
        box(0,.35,rise(4)+.07,.11,back,depth,ink)
        box(31.3,32,rise(32),trim and 0 or .11,back,depth,ink)
        if not trim then
            box(0,32,.11,.44,rear,back,steel)
            box(0,32,.11,.44,depth,depth+1.6,steel)
            box(0,32,.11,.43,depth+1.6,front,border)
        end
    end
    for i=0,7 do
        local a,b=i*4,(i+1)*4
        local y=rise(painted and a+2 or down and b or b-.4)
        local intensity=down and 1-i*.041 or .98+i*.008
        local lip=down and 0 or .08
        box(a,b,bottom,y-.62,back-lip,depth+lip,painted and painted.base or border,intensity*.86)
        local color=tread
        if trim then
            -- Sample the clear centre of each step above the near sill.
            color=Relief.ink(p.g,p.u*16+x(a+2),p.v*16+19)
            intensity=(open and 1.55 or 1.28)-i*.025
        elseif partition then
            -- A wall cap below the steps can dominate the pigment vote.
            -- Read each exposed stripe before it meets the painted cap.
            color=Relief.ink(p.g,p.u*16+x(a+2),p.v*16+math.min(18,12+i))
            intensity=1.45-i*.035
        end
        box(a,b,y-.62,y,back,depth,color,intensity)
        if painted then box(a,a+.62,y,y+.08,back,depth,painted.ink)
        elseif trim and open then box(a,a+1,y,y+.07,back,depth,trim.line)
        elseif down then box(a,a+.43,y,y+.07,back,depth,ink)
        else box(a,a+.48,y,y+.09,back,depth,edge) end
    end
    local function beam(a,b,z,Z,u,v,h,c)
        local l,r=x(a),x(b)
        if not right then l,r,u,v=r,l,v,u end
        pitchedBeam(p,l,r,z,Z,u,v,h,c)
    end
    if painted then
        -- The wall is the back edge. A single handrail stands on the
        -- exposed stringer, parallel to the pitch of the eight treads.
        local h=rise(32)
        beam(0,32,depth-.5,depth+1,1.8,h+1.8,2.9,painted.ink)
        beam(0,32,depth-.6,depth+1.1,1.97,h+1.97,1.6,border)
        box(0,32,0,.62,depth+.09,24,painted.ink)
        local rail=10
        for i=0,4 do
            local a=.1+i*7.68
            local y=rise(a+.55)
            box(a,a+1.08,y+.92,y+rail-1,depth-.42,depth+.82,border)
        end
        beam(0,32,depth-.78,depth+1.23,rail,h+rail,2.15,painted.ink)
        beam(0,32,depth-.84,depth+1.29,rail+.25,h+rail+.25,1.68,painted.tread)
        beam(0,32,depth-.89,depth+1.34,rail+.48,h+rail+.48,.56,edge)
        p:foot(16,depth-2,24,13,.44)
        return
    end
    if trim then
        local h=6/Mesh.indoorRise
        p:foldedBox(0,depth,32,front-depth,h,0,22,26,32,trim.side)
        local low=3/Mesh.indoorRise
        if trim.rear then
            box(0,32,.11,1,rear,back,trim.line)
            box(0,32,1,low,rear,back,trim.side)
            box(0,32,low,low+.2,rear,back,trim.cap)
        end
        local start=trim.rear and back or rear
        box(29,32,0,low,start,depth,trim.side)
        box(29,32,low,low+.2,start,depth,trim.cap)
        box(31.3,32,low+.2,low+.31,rear,depth,trim.line)
        return front
    end
    local backed=open
    for i=p.x,p.x+1 do
        backed=backed and Architecture.inside(p.g,i,p.z-2) and p.g:blocked(i,p.z-2)
    end
    -- A wall already closes its edge of the well. An extra rail here
    -- pokes out beside the end of the landing when viewed from the aisle.
    local rails={}
    if not backed then rails[#rails+1]=railBack-1.09 end
    if not partition then rails[#rails+1]=depth-.5 end
    for _,z in ipairs(rails) do
        if not down then
            beam(.1,31.95,z,z+1.53,1.9,19.1,3.55,border)
            beam(.1,31.95,z-.16,z+1.63,2.14,19.34,.73,edge)
        end
        local h=down and 4.65 or 6.29
        -- Match the post to the exposed end of the stringer. The
        -- handrail should not balance beyond the head of the stairs.
        local margin=down and .43 or .05
        for i=0,4 do
            local a=margin+i*(32-2*margin-.96)/4
            local y=down and .17 or rise(a)
            box(a,a+.96,y,y+h,z,z+1.13,border,.89)
        end
        local H=h+(down and 0 or rise(31.5))
        beam(0,32,z-.31,z+1.41,h+.76,H+.76,1.34,border)
        beam(0,32,z-.32,z+1.42,h+1.11,H+1.11,.47,edge)
    end
    if down then
        box(30.47,32,.15,5.25,railBack,depth,border)
        box(30.27,32,5.25,5.84,railBack,depth,edge)
    else
        p:foot(16,depth-2,24,13,.44)
    end
    return front
end

-- One wooden tread under each strip of runner. Work in projected
-- source rows to keep the pitch even from the landing to the wall.
function S.estate(m,g,obj)
    local down=obj.key=="estate_well"
    local p=P.at(m,g,obj.left+(down and 0 or 1),obj.z)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local line,rim,cream,gold=0x52526a,0x7b7b8b,0xffeebd,0xbda473
    local pink,rose=0xf6cdee,0xbd839c
    local function box(x,X,y,Y,z,Z,c,l)
        p:box(x,y/rise,z/depth,X,Y/rise,Z/depth,c,l or 1.18)
    end
    local start=down and 0 or -8
    local carpetEdge=4.8
    local function tread(x,X,y,front,c,light)
        -- The exposed end and carpet share a single support plane.
        -- Keep a thin dark border around the pale end grain.
        box(x,X,y-.48,y,0,front,line)
        box(x+.8,X,y,y+.04,.8,carpetEdge-1.6,cream,1.35)
        box(x+.8,X,y,y+.04,carpetEdge-1.6,carpetEdge-.7,gold,1.32)
        box(x,x+.85,y,y+.14,carpetEdge,front,rim)
        box(x+.85,X,y,y+.14,carpetEdge,front,c,light)
        box(x+.85,x+1.85,y+.14,y+.21,carpetEdge,front,0xffbda4,light)
        box(x+.85,X,y+.14,y+.23,carpetEdge+1,carpetEdge+1.9,cream)
    end
    if down then
        box(0,4,-14,0,0,10,line)
        box(0,4,0,7,0,22.4,rim)
        box(1,3,7,7.08,0,22.4,pink,1.4)
        -- The top step continues across the landing at floor level.
        box(32,39,0,.12,0,carpetEdge,line)
        box(32,38.2,.12,.16,.8,carpetEdge-.7,cream)
    else
        -- The bare bottom step runs all the way to the handrail.
        -- Its top stays below the walking clearance across the warp.
        box(-8,-2,0,1.76,0,22.55,line)
        box(-7.2,-2,1.76,1.8,.8,22.55,gold,1.26)
        box(-7.2,-2,1.8,1.84,.8,3.2,cream,1.35)
        box(-7.2,-2,1.8,1.84,4.1,4.8,line)
        box(-7.2,-6.4,1.8,1.84,4.8,22.55,cream)
    end
    local first,count=down and 4 or -2,down and 7 or 9
    local width=(32-first)/count
    local pitch=down and 2 or (20.8-1.8)/count
    for i=0,count-1 do
        local x=first+i*width
        local y=(down and -.25 or 20.8)-pitch*(count-1-i)
        local front=down and 23.52+y or 22.5
        if down then
            -- Bevel the underside back under the rim of the opening.
            local section={{0,-14/rise},{10/depth,-14/rise},{front/depth,(y-.48)/rise},{0,(y-.48)/rise}}
            p:shape(G.extrude(section,width),line,{x+width/2,0,0,yaw=-math.pi/2})
            box(x,x+width,y,0,0,.42,rim,1.55)
        else
            box(x,x+width,0,y-.48,0,front,gold)
        end
        tread(x,x+width,y,front,down and i<4 and 0xb05d41 or 0xde8563,down and 1.65 or 1.2)
    end
    -- The posts and rail alone cross the landing, outside the two
    -- walking lanes. A dark lower lip frames the pale inset on each post.
    local function top(x) return down and 8.45 or 5.5+(x+8)*.5 end
    for x=start,start+36,4 do
        local h=top(x+2)
        local y=down and 0 or math.max(0,h-8)
        box(x,x+4,y,h-2,22.55,24,line)
        box(x+1,x+3,y+.9,h-2,24,24.06,down and gold or cream,1.35)
        box(x+1,x+3,y+.9,y+1.6,24.06,24.09,gold)
    end
    local function band(a,b,z,Z,c,l)
        pitchedBeam(p,start,start+40,z/depth,Z/depth,(top(start)-a)/rise,
            (top(start+40)-a)/rise,(b-a)/rise,c,l)
    end
    band(0,3.45,22.4,24.12,line)
    band(-.05,1.7,22.64,24.16,pink,1.42)
    band(1.7,2.57,24.12,24.16,rose,1.35)
    if down then
        box(0,40,0,1.8,22.41,24.1,line)
        box(1,39,.32,1.16,24.1,24.15,cream)
    end
end

-- Each four-pixel tread rises two screen rows. The solid cheeks
-- continue three pixels past the first riser onto the landing.
local gateRise=2/Mesh.indoorRise
-- The full silhouette is 52 rows including floor depth and the climb.
local railHeight=(52-32*Mesh.indoorDepth)/Mesh.indoorRise-8*gateRise
local gateSide=G.extrude({{-3,4},{32,4},{32,railHeight-5+8*gateRise},{-3,railHeight-5-.75*gateRise}},2)
function S.gateFlight(p)
    local line,plaster,cap=0x52526a,0xb4b4a4,0xdee6de
    for i=0,7 do
        local x,y=i*4,(i+1)*gateRise
        p:box(x,0,2,x+4,y,30,line)
        p:box(x+1,y,4,x+4,y+.12,30,0xffffff)
        p:box(x+1,y,2,x+4,y+.2,4,cap)
    end
    for _,z in ipairs({0,30}) do
        p:box(-3,0,z,32,1,z+2,line)
        p:box(-3,1,z,32,3,z+2,0xd58341)
        p:box(-3,3,z,32,4,z+2,0xdec56a)
        p:shape(gateSide,plaster,{0,0,z+1})
        local function rail(y,h,c)
            pitchedBeam(p,-3,32,z,z+2,y-.75*gateRise,y+8*gateRise,h,c)
        end
        rail(railHeight-3.5,1.5,line)
        rail(railHeight-1,2.5,cap)
        rail(railHeight,1,0x838383)
    end
    p:foot(16,28,24,13,.44)
end

-- Decorative flights have no warp. Test both directions for eight
-- equal treads across the two wall stamps and a continuous sill below.
local function paintedFlight(g,x,z,right)
    local function pixel(i,j)
        return Relief.ink(g,x*16+(right and 31-i or i),z*16+j)
    end
    local outline,edge,tread,rail=pixel(0,1),pixel(0,2),pixel(0,4),pixel(3,1)
    if math.min(outline,edge,tread,rail)<=0 or outline==edge or edge==tread or tread==rail then return end
    for i=0,7 do
        local u,v=4*i,1+2*i
        if pixel(u+3,v)~=rail or pixel(u+3,v+4)~=rail then return end
        for j=u,u+2 do
            if pixel(j,v)~=outline or pixel(j,v+1)~=edge or pixel(j,v+3)~=tread then return end
        end
    end
    for i=0,31 do
        if pixel(i,38)~=rail or pixel(i,39)~=outline then return end
    end
    return {tread=tread,edge=edge,border=pixel(1,19),base=pixel(1,35),ink=rail}
end

-- Reserve both the painted stair and its foot before folding the wall.
-- Borrow the unoccluded pair of wall panels with the same upper trim.
function S.decorative(m,g,run,paint,plain)
    local lanes,z=run.lanes,run.z
    if z+3>g.z1 then return end
    local function free(x)
        local c=g:at(x,z+2)
        local foot=g:at(x,z+3)
        return c and c.coll==7 and not c.void and not c.swept and not c.upright
            and foot and not foot.void and foot.coll==0 and not foot.threshold
            and paint[g.key(x,z+2)]==nil and paint[g.key(x,z+3)]==nil
    end
    for i=1,#lanes-3,2 do
        local x=lanes[i].x
        if free(x) and free(x+1) then
            local spec=paintedFlight(g,x,z+1,false)
            local right=not spec
            if right then spec=paintedFlight(g,x,z+1,true) end
            local back=0
            for k=i,i+3 do back=math.max(back,lanes[k].offset) end
            if spec and back<=8 then
                for j=1,#lanes-3,2 do
                    local u=lanes[j].x
                    if g:mid(u,z)==g:mid(x,z) and g:mid(u+1,z)==g:mid(x+1,z)
                        and g:at(u,z+2).coll==0 and g:at(u+1,z+2).coll==0 then
                        -- The stairs pass under the projecting trim. Set
                        -- only the lower wall back to the rear tread edge.
                        for k=0,3 do
                            lanes[i+k].source=lanes[j+k].x
                            lanes[i+k].body=z+2
                        end
                        for k=x,x+1 do
                            paint[g.key(k,z+2)]=plain.base
                            g:at(k,z+3).wallCut={.5,.5}
                        end
                        build(P.at(m,g,x,z+2),right,false,spec.tread,false,spec)
                        break
                    end
                end
            end
        end
    end
end

function S.gateWell(p,exposed)
    -- The upper guard occupies a third solid row behind the warp.
    return build(p,false,true,0xffffff,false,nil,exposed,true)
end

local function occupied(g,x,z)
    local c=g:at(x,z)
    return c and not c.void and c.extent and c.extent.n>0
end
-- The landing can be a different material from the main floor. Compare
-- only the exposed half opposite the steps, where no stringer is painted.
-- A carpet or border survives even if it occupies a single corridor.
local function landing(g,x,z,dir,plain,fallback,strict)
    local c=g:at(x,z)
    if not c then return fallback end
    local ts=g.sources[c.pair]
    local src=Art.tile(ts,c.mid)
    if not src then return fallback end
    -- A tile that continues past the flight, or backs the whole room, has
    -- none of the frame on it. Half of a door mat or a kerb can match its
    -- exposed side exactly, so never look for a donor.
    local own=plain[c.mid]
    if own and (own==plain.base or g:mid(x-dir,z)==c.mid) then return own end
    local best,result,id=strict and 19 or 11,fallback,math.huge
    for mid,at in pairs(plain) do
        if type(mid)=="number" and mid~=c.mid then
            -- Walkable tiles under a warp can still carry the painted
            -- end of a rail. Never copy it onto another landing.
            local above=g:at(at[1],at[2]-1)
            local tile=not (above and above.coll==0x72) and Art.tile(ts,mid)
            if tile then
                local score=0
                for j=1,14,3 do
                    for i=0,3 do
                        local u=dir==1 and i*2 or 15-i*2
                        if Art.pixel(ts,src,u,j)==Art.pixel(ts,tile,u,j) then score=score+1 end
                    end
                end
                if score==20 and plain[g:mid(x-dir,z)]==at then return at end
                if score>best or score==best and score>=12 and mid<id then
                    best,result,id=score,at,mid
                end
            end
        end
    end
    return result
end
-- The painted frame and its shadow spill a few pixels onto the approach
-- above and below the warp. Clear them only from walkable tiles whose
-- open half is plain floor and which differ from the floor beyond.
local function walkable(c)
    return c and not c.void and (c.coll==0 or c.coll==0x2b and c.beh==8)
end
local function remnant(g,x,z,dir,plain)
    local c=g:at(x,z)
    local beyond=g:at(x-dir,z)
    if not walkable(c) or not beyond or beyond.mid==c.mid then return end
    if walkable(beyond) and beyond.pair==c.pair and plain[beyond.mid] then
        local ts=g.sources[c.pair]
        local a,b=Art.tile(ts,c.mid),Art.tile(ts,beyond.mid)
        if not a or not b then return end
        local spill=false
        for v=0,15 do
            for i=0,15 do
                local u=dir==1 and i or 15-i
                if Art.pixel(ts,a,u,v)~=Art.pixel(ts,b,u,v) then
                    if i<8 then return end
                    spill=true
                end
            end
        end
        return spill and plain[beyond.mid] or nil
    end
    return landing(g,x,z,dir,plain,nil,true)
end
-- The last rows below the frame show the floor that runs under a rising
-- flight. Continue the approach or the row in front where they match it
-- more closely than the main floor. A wall can cut into the far tile.
local function beneath(g,paint,x,z,dir,plain,floor)
    local approach=paint[g.key(x,z)] or floor
    local run=floor
    for i=x+dir,x+2*dir,dir do
        local c=g:at(i,z)
        local ts=g.sources[c.pair]
        local src=Art.tile(ts,c.mid)
        local function rows(at)
            local q=at and g:at(at[1],at[2])
            local ref=q and q.pair==c.pair and Art.tile(ts,q.mid)
            if not src or not ref then return 0 end
            for j=15,0,-1 do for u=0,15 do
                if Art.pixel(ts,src,u,j)~=Art.pixel(ts,ref,u,j) then return 15-j end
            end end
            return 16
        end
        local ahead=g:at(i,z+1)
        local best=rows(floor)
        if best>0 then run=floor end
        for _,at in ipairs({approach,ahead and plain[ahead.mid] or floor}) do
            local n=rows(at)
            if n>best then best,run=n,at end
        end
        paint[g.key(i,z)]=run
    end
end
-- On some floors a solid shadow runs below the entire painted frame.
-- Require the rest of the stamp to match the donor pixel for pixel.
local function floorBelow(g,x,z,plain)
    local c=g:at(x,z)
    if not walkable(c) then return end
    local ts=g.sources[c.pair]
    local src=Art.tile(ts,c.mid)
    if not src then return end
    local shadow=Art.pixel(ts,src,0,0)
    for j=0,2 do for i=0,15 do
        if Art.pixel(ts,src,i,j)~=shadow then return end
    end end
    local function matches(ref)
        if not ref or Art.pixel(ts,ref,0,0)==shadow then return false end
        for j=3,15 do for i=0,15 do
            if Art.pixel(ts,src,i,j)~=Art.pixel(ts,ref,i,j) then return false end
        end end
        return true
    end
    local best,floor=math.huge
    for id,at in pairs(plain) do
        if type(id)=="number" and id<best and matches(Art.tile(ts,id)) then best,floor=id,at end
    end
    return floor
end

local function surround(m,g,paint,left,z,plain,floor,front)
    for i=left,left+1 do
        paint[g.key(i,z-1)]=false
        m:floor(i,z-1,1,wellApron/16,0,floor[1],floor[2])
        if front<32 then
            local donor=floorBelow(g,i,z+2,plain)
            local swatch=donor or g:at(i,z+1).stairFront or floor
            local offset=front/16-1
            m:floor(i,z+1+offset,1,1-offset,0,swatch[1],swatch[2]+offset)
            if donor then paint[g.key(i,z+2)]=donor end
        end
    end
end

-- A landing window spans two rows. When its header stops at the
-- stairs, continue the plain wall from the opposite side of the warp.
local function backing(g,x,z,dir,header,under)
    local panelAboveWarp=g:at(x,z-1)
    if not panelAboveWarp.object or under~=panelAboveWarp.mid or header==g:mid(x,z-2) then return under end
    local i=x-dir
    while Architecture.inside(g,i,z-2) and Architecture.inside(g,i,z-1) do
        local head,panel=g:at(i,z-2),g:at(i,z-1)
        if head.pair~=panelAboveWarp.pair or panel.pair~=panelAboveWarp.pair or head.coll~=7 then break end
        if head.mid==header and panel.coll==7 and not panel.object and not panel.swept
            and Architecture.inside(g,i,z) and not g:blocked(i,z) and Architecture.banded(g,i,z-2) then
            return panel.mid
        end
        i=i-dir
    end
    return under
end

function S.place(m,g,x,z,c,paint,plain)
    local behavior=c.beh
    if c.coll~=0x72 or behavior<0x6c or behavior>0x6f then return false end
    local dir=behavior%2==0 and 1 or -1
    local down=behavior>=0x6e
    local left=x+(dir==1 and 1 or -2)
    if g:behavior(x,z-1)==behavior and g:at(x,z-1).coll==0x72 then return true end
    for i=left,left+1 do
        if not occupied(g,i,z) or g:at(i,z).coll~=7 or not occupied(g,i,z+1) then return false end
    end
    local home=g.primary=="player_house"
    local floor=(g.primary=="house" and plain[0x281]) or plain.base
    if c.object and c.object.key=="gate_stairs" then
        -- Both posts project onto the landing. The rear rail also
        -- reaches one row beyond the rest of the painted flight.
        paint[g.key(left+1,c.object.top)]=floor
        for j=z-1,z+1 do
            for i=x,left+1 do paint[g.key(i,j)]=floor end
        end
        S.gateFlight(P.at(m,g,left,z))
        return true
    end
    local exposed=down and not occupied(g,left,z+2) and not occupied(g,left+1,z+2)
    if c.object and c.object.key=="gate_well" then
        for j=z-1,z+1 do
            paint[g.key(x,j)]=floor
            for i=left,left+1 do paint[g.key(i,j)]=false end
        end
        -- Keep the floor leading up to the rear guard. Only the lower
        -- half of the source row belongs to the stairwell.
        local front=S.gateWell(P.at(m,g,left,z),exposed)
        surround(m,g,paint,left,z,plain,floor,front)
        return true
    end
    -- A second live warp row shares the same flight and both walking lanes.
    local nextRow=g:at(x,z+1)
    local centre=nextRow and nextRow.coll==0x72 and nextRow.beh==behavior and 16 or 8
    local wall=occupied(g,x,z-2) and g:blocked(x,z-2) and g:blocked(x,z-1)
        and (not occupied(g,x,z-3) or Architecture.dividerEdge(g:at(x,z-3)))
    if wall then
        local under=g:mid(x,z-1)
        if home then under=g:mid(x,z)==0x07 and 0x28 or (g:mid(x,z)==0x1d and 0x28 or 0xb0) end
        if g.primary:find("4d94",1,true) then under=0x294 end
        for i=left,left+1 do
            if not down and occupied(g,i,z-2) then g:at(i,z-2).stairHeader=x end
            -- A painted handrail or the end of a rear partition may
            -- extend into the header. Require two matching wall samples.
            if centre==8 and i==x+2*dir and (not down or not home and occupied(g,i,z-3))
                and g:mid(x+dir,z-2)==g:mid(x,z-2) and g:mid(i,z-2)~=g:mid(x,z-2) then
                g.panel[g.key(i,z-2)]=g:mid(x,z-2)
            end
            -- A matching header lets the landing panel continue across
            -- both steps. Keep distinct window bays over the near column.
            local panel=g:at(i,z-1)
            if not down or i==x+2*dir or not home and panel and not panel.object and g:mid(i,z-2)==g:mid(x,z-2) then
                local header=g.panel[g.key(i,z-2)] or g:mid(i,z-2)
                g.panel[g.key(i,z-1)]=backing(g,x,z,dir,header,under)
            end
        end
    end
    for i=left,left+1 do
        if not wall and occupied(g,i,z-1) then
            paint[g.key(i,z-1)]=floor
        end
        for j=z,z+1 do
            if down then paint[g.key(i,j)]=false else paint[g.key(i,j)]=floor end
        end
    end
    for j=z,z+1 do
        local k=g.key(x,j)
        if occupied(g,x,j) then paint[k]=home and floor or landing(g,x,j,dir,plain,floor) end
    end
    if not down and not home then beneath(g,paint,x,z+1,dir,plain,floor) end
    if home and not down and dir>0 and wall then
        for i=left,left+1 do
            local head=g:at(i,z-2)
            if head then head.fixtureRow=z-1 end
        end
        S.houseFlight(P.at(m,g,x,z))
        return true
    end
    if home and down and dir<0 then
        -- A fitted wall folds back one row. Start the well at that plane,
        -- keeping the carpet UVs and the warp on their original row.
        local back=wall and z-1 or z
        local start=frontEdge+(wall and insetDepth-16 or shallowOffset)
        for i=left,left+1 do
            if wall then
                local head=g:at(i,z-2)
                if head then head.fixtureRow=back end
                paint[g.key(i,back)]=false
            else
                paint[g.key(i,z-1)]=false
                m:floor(i,z-1,1,1+shallowOffset/16,0,floor[1],floor[2])
            end
            m:floor(i,z+start/16,1,2-start/16,0,floor[1],floor[2]+start/16-1)
        end
        S.descending(P.at(m,g,left,back,left,z),wall)
        return true
    end
    if not home then
        for _,j in ipairs({z-1,z+2}) do
            local donor=remnant(g,x,j,dir,plain)
            if donor then paint[g.key(x,j)]=donor end
        end
    end
    if home then
        local p=P.at(m,g,x,z)
        centreFlight(p,1.1,22.64,centre)
        p:case(.6,.006,1.1,15.4,.47,22.64,.32,ink)
        p:top(.8,15.2,1.23,22.49,.51,.85,1.1,14.3,21.5,1.16)
    end
    if c.object and (c.object.key=="estate_stairs" or c.object.key=="estate_well") then
        S.estate(m,g,c.object)
    else
        -- Continue the landing material under the stairs up to the
        -- divider. The room's main floor can be a different colour.
        local band=Architecture.landingBand(g,left,z+1)
        if band and band==Architecture.landingBand(g,left+1,z+1) then
            local approach=paint[g.key(x,z)] or floor
            for i=left,left+1 do
                g:at(i,z+1).stairFront=approach
                if not down then paint[g.key(i,z)]=approach end
            end
        end
        -- Both ends meet the same rear wall as the landing. Fit the
        -- continuous run to the back of the steps, including its trim.
        if wall and centre==8 then
            for i=left,left+1 do
                local head=g:at(i,z-2)
                if head then
                    head.fixtureRow=z-1+wellApron/16
                    head.fixtureFloor=paint[g.key(x,z)]
                end
            end
        end
        local flight=g:at(left,z).object
        if not down and flight and flight.root=="panel_stairs" then
            S.panelFlight(P.at(m,g,left,z),dir>0,flight.h==4)
            return true
        end
        local front=build(P.at(m,g,left,z),dir>0,down,pigment(g,left,z),home,nil,exposed,false,centre)
        if down and centre==8 then surround(m,g,paint,left,z,plain,floor,front) end
    end
    return true
end
return S
