-- Rooftop objects and their original drop shadows share pixels with
-- the roof itself. Identify each object by its courses, re-tile just
-- its footprint and use the displaced artwork on the new solid.
local _,module=...
local R={}

-- The seams run across the flat part of the slab. Only the end
-- panels fall away, with the same profile at the front and back.
function R.slopedEnds(p,run,depth,roof)
    local w,v,edge,top=p.w,p.v,roof.edge,roof.top
    local width,lip=w-2*run,roof.fascia
    local function trim(x,y,d,X,Y,D)
        p.skin(v(x,y,d),v(X,Y,D),v(X,Y-3,D),v(x,y-3,d),run,lip,width,3)
    end
    local function panel(x,X,y,Y)
        if y==Y then
            -- Extend the sheet by whole courses, keeping the rear border
            -- and the spacing of the ribs at their original pixel scale.
            local extra=roof.repeatRows or 0
            p.roof(x,X,1+extra,depth,y,Y,x,roof.start,width,lip-roof.start)
            if extra>0 then p.roof(x,X,1,1+extra,y,Y,x,lip-extra,width,extra) end
        elseif roof.cap then
            -- The painted diagonals above this row include the ground.
            p.skin(v(x,y,depth),v(X,Y,depth),v(X,Y,1),v(x,y,1),x,roof.cap,X-x,lip-roof.cap)
        else
            p.skin(v(x,y,depth),v(X,Y,depth),v(X,Y,1),v(x,y,1),run,6,width,4)
        end
        p.solid(v(x,y-3,1),v(X,Y-3,1),v(X,Y-3,depth),v(x,y-3,depth),0x94a4b4)
        trim(x,y,1,X,Y,1)
        trim(X,Y,depth,x,y,depth)
    end
    panel(0,run,edge,top)
    panel(run,w-run,top,top)
    panel(w-run,w,top,edge)
    trim(0,edge,depth,0,edge,1)
    trim(w,edge,1,w,edge,depth)
end

-- The striped metal deck above the portico has a seven-row fascia.
-- Each raised seam runs all the way down the roof to its front lip.
function R.deck(p,b,h,depth)
    local w,v=p.w,p.v
    local fold=b.eave-7
    local y=h+7
    p.box(0,h-1,1,w,y-.1,depth,0x9cac8b)
    p.front(0,h,.95,w,y,0,fold,w,7)
    local function strip(x,X,a,c)
        p.skin(v(x,a,depth),v(X,c,depth),v(X,c,1),v(x,a,1),x,b.top,X-x,fold-b.top)
    end
    strip(0,16,y,y)
    for x=16,w-24,8 do
        strip(x,x+1,y,y+1.5)
        strip(x+1,x+2,y+1.5,y+1.5)
        strip(x+2,x+3,y+1.5,y)
        strip(x+3,x+8,y,y)
        for _,d in ipairs({1,depth}) do
            if d==1 then p.skin(v(x+1,y+1.5,d),v(x+2,y+1.5,d),v(x+3,y,d),v(x,y,d),x,fold,3,2)
            else p.skin(v(x+2,y+1.5,d),v(x+1,y+1.5,d),v(x,y,d),v(x+3,y,d),x,fold,3,2) end
        end
    end
    strip(w-16,w,y,y)
end

-- A composite top row can carry vegetation or ground above the roof.
-- Find the first complete span without changing the physical wall depth.
local function sheetTop(g,b)
    if not g.foreground or not g.at then return end
    for row=0,1 do
        local left,right=g:at(b.x,b.z+row),g:at(b.x+b.w-1,b.z+row)
        if not left or not right then return end
        for y=math.max(0,b.top-row*16),math.min(15,b.top+12-row*16) do
            if g:foreground(left.pair or g.primary,left.mid,1,y)
                and g:foreground(right.pair or g.primary,right.mid,14,y) then return row*16+y end
        end
    end
end

function R.scan(g,b)
    if not b.split or b.split<35 then return end
    b.sheetTop=sheetTop(g,b)
    local function course(i,j) return g:mid(b.x+i,b.z+j) end
    local first=course(0,1)
    local equipment={}
    for i=1,b.w-1 do
        local u=i*16
        if first==0x2e0 and i>=2 and i+1<b.w and course(i,1)==0x2e2 and course(i+1,1)==0x2e3 then
            equipment[#equipment+1]={type="vent",u=u}
        elseif first==0x288 and i>=2 and i+1<b.w and course(i,0)==0x285 and course(i+1,0)==0x286
            and course(i,1)==0x28d and course(i+1,1)==0x28e then
            equipment[#equipment+1]={type="fan",u=u}
        elseif first==0x32c and course(i,0)==0x325 and course(i,1)==0x32d
            and course(i,2)==0x296 and i+1<b.w then
            equipment[#equipment+1]={type="stack",u=u}
        end
    end
    if equipment[1] then
        b.flat=true
        b.equipment=equipment
    end
end

-- Map each subdivision back onto the same pitch. Shared vertices lie
-- on the original plane even when the object straddles the ridge.
function R.pitch(p,b,d,D,y,Y,t,h)
    local width=p.w-2
    if not b.equipment then
        p.roof(.5,p.w-.5,d,D,y,Y,1,t,width,h)
        return
    end
    local function x(u) return .5+(p.w-1)*(u-1)/width end
    local function section(v,V)
        if V<=v then return end
        local f,g=(v-t)/h,(V-t)/h
        local rear,front=D+(d-D)*f,D+(d-D)*g
        local high,low=Y+(y-Y)*f,Y+(y-Y)*g
        local function panel(a,c,u)
            if c<=a then return end
            p.roof(x(a),x(c),front,rear,low,high,u,v,c-a,V-v)
        end
        local active=1
        for _,q in ipairs(b.equipment) do
            local a,c,u,period
            if q.type=="stack" then
                if v<16 then a,c,u,period=q.u,q.u+16,32,16
                else a,c,u,period=q.u-5,q.u+24,7,4 end
            else
                a,c,u,period=q.u,q.u+24,q.u-24,24
            end
            panel(active,a,active)
            for i=a,c-1,period do panel(i,math.min(i+period,c),u) end
            active=c
        end
        panel(active,p.w-1,active)
    end
    local last=b.equipment[1].type=="stack" and 43 or 32
    local v=t
    for _,bound in ipairs({16,last}) do
        if v<bound and t+h>bound then section(v,bound);v=bound end
    end
    section(v,t+h)
end

local steel,dark=0x94a5b5,0x424a6b
-- Broken courses recede in plan. The last two stones straddle a gap
-- where the original art shows the cliff behind the lintel.
function R.stone(p)
    local height,top=24,28.04
    local function course(l,r,t,endRow)
        local d,D=1+(35-endRow)*1.5,1+(35-t)*1.5
        p.box(l,height,d,r,28,D,dark)
        p.roof(l,r,d,D,top,top,l,t,r-l,endRow-t)
        if t>=11 then
            p.box(l+1,0,d,r-1,height,D,0xac944a)
        end
    end
    course(0,48,27,35)
    course(3,45,24,27)
    course(0,48,19,24)
    course(3,46,16,19)
    course(5,45,15,16)
    course(8,42,12,15)
    course(9,41,11,12)
    course(13,21,7,11)
    course(29,37,7,11)
    p.front(0,height,.95,48,28,0,35,48,4)

    -- Set the opening back behind the jambs. Keep sand off the plinths.
    p.bounds(1,47,1,37,height)
    p.front(1,19,.94,47,height,1,39,46,5)
    p.front(1,0,.94,47,19,2,44,44,15)
    for _,x in ipairs({8,32}) do
        p.box(x,0,0,x+8,height,3,dark)
        p.front(x,0,-.05,x+8,height,x,39,8,24)
    end
    for i=0,2 do
        local d,y,t=-6+3*i,1.5*(i+1),61-3*i
        p.box(16,0,d,32,y,d+3,0xac944a)
        p.roof(16,32,d,d+3,y+.04,y+.04,16,t,16,2)
    end
end

-- Two Island. The blue sheet sits inside four raised cream rails.
-- Keep the pink sign on the front of the rail, clear of the blue ribs.
function R.arcadeDeck(p,_,h,d)
    local w,y=p.w,h+2
    p.box(.5,h-1,1,w-.5,y,d,dark)
    p.roof(4,w-4,5,d-4,y+.04,y+.04,6,6,w-12,28)
    for _,x in ipairs({.5,w-4}) do
        p.box(x,y,5,x+3.5,y+3,d-4,0x9c9c73)
        p.roof(x,x+3.5,5,d-4,y+3.04,y+3.04,x<1 and 0 or w-4,6,4,28)
    end
    for _,z in ipairs({1,d-4}) do
        p.box(.5,y,z,w-.5,y+3,z+4,0xbdbd94)
        p.roof(.5,w-.5,z,z+4,y+3.04,y+3.04,1,z==1 and 34 or 1,w-2,z==1 and 2 or 3)
    end
    p.front(.5,h-1,.95,w-.5,y+3,2,37,20,5)
    p.box(23.8,h-8,-1,56.2,y+3,3.1,0x7b5273)
    p.front(23.8,h-8,-1.05,56.2,y+3,24,36,32,13,1.1)
end

-- One Island. Keep the rear highlight and corner caps. Fill only the
-- painted sign's footprint with matching four-pixel tiles.
function R.network(p)
    local v,y=p.v,34.04
    -- The bottom corners of the stamp contain grass. Inset the base
    -- course alone so the white corner posts retain their full width.
    p.bounds(2,110,3,75,26)
    p.front(2,4,3,110,26,2,69,108,22,1.1)
    p.front(2,0,3,110,4,5,91,102,4,1.1)
    p.skin(v(110,26,75),v(2,26,75),v(2,0,75),v(110,0,75),5,69,102,26,.86)
    for _,x in ipairs({2,110}) do
        local d,D=3,75
        if x==2 then d,D=D,d end
        p.skin(v(x,26,d),v(x,26,D),v(x,0,D),v(x,0,d),4,69,2,24)
    end
    p.front(48,0,1.8,64,16,48,80,16,16,1.14)
    p.box(47.6,0,.15,64.4,.85,3,steel)
    p.box(.5,26,1,111.5,34,77,0xb45200)
    p.front(.5,26,.95,111.5,34,0,61,112,8)
    local seam=1+76*28/51
    p.roof(.5,40,1,seam,y,y,0,33,40,28)
    p.roof(40,72,1,seam,y,y,8,33,32,28)
    p.roof(72,111.5,1,seam,y,y,72,33,40,28)
    p.roof(.5,7,seam,77,y,y,0,16,7,17)
    p.roof(7,105,seam,77,y,y,7,10,98,23)
    p.roof(105,111.5,seam,77,y,y,105,16,7,17)

    -- The arch narrows gradually, with a rounded crown and a wide
    -- central highlight. Its dot continues onto the fascia at row 61.
    local center=v(56,y,.95)
    local last
    for _,section in ipairs({{.95,16,13},{13,15,12},{23,12,10},{30,8,7},{34,4,4}}) do
        local d,w,h=unpack(section)
        local ring={}
        for i=0,16 do
            local angle=math.pi*i/16
            local x,r=-math.cos(angle),math.sin(angle)
            ring[i]=v(56+w*x,y+h*r,d)
            if i>0 then
                if last then
                    local colour=i>=7 and i<=10 and 0xffe69c or 0xffcd6a
                    p.solid(ring[i-1],ring[i],last[i],last[i-1],colour)
                else
                    local a=angle-math.pi/16
                    p.tri(center,ring[i-1],ring[i],56,61,56-w*math.cos(a),61-h*math.sin(a),56+w*x,61-h*r,1.1)
                end
            end
        end
        last=ring
    end
    local endPoint=v(56,y,35)
    for i=1,16 do p.solidTri(endPoint,last[i],last[i-1],0xffcd6a) end
end

-- The north map boundary cuts through the fourth window. Continue the
-- 24-pixel course to eight floors, with a matching return at each corner.
function R.trainerTower(p,top,trim)
    local v=p.v
    local function course(y,Y,t,height)
        local function wall(x,z,X,Z,u,width,light)
            p.skin(v(x,Y,z),v(X,Y,Z),v(X,y,Z),v(x,y,z),u,t,width,height,light)
        end
        wall(14,9,98,9,14,84,1.15)
        wall(98,9,106,20,98,8)
        wall(106,20,106,46,104,2)
        wall(106,46,98,57,98,8)
        wall(98,57,14,57,14,84,.95)
        wall(14,57,6,46,6,8)
        wall(6,46,6,20,6,2)
        wall(6,20,14,9,6,8)
    end
    local h=25.5
    course(h,h+75,12,75)
    h=h+75
    for _=4,8 do
        course(h,h+24,12,24)
        h=h+24
    end
    p.box(4,h-1,8,108,h+2,59,top)
    for _,x in ipairs({7,103}) do p.box(x,h+2,12,x+2,h+3,55,trim) end
    for _,z in ipairs({10,55}) do p.box(7,h+2,z,105,h+3,z+2,trim) end
end

local flue
function R.chimney(p,h,depth,parts)
    local G=module("geometry")
    flue=flue or G.cutBox(16,16,4,{{2,2,12,12,3}})
    local front=depth-24
    p.box(57,h-9,front,71,h+6.1,front+14,steel)
    p.front(57,h-9,front-.05,71,h+6,57,18,14,5)
    -- Reserve the painted bands for the upright lip. The flue floor
    -- sits three pixels below the rim with a continuous two-pixel return.
    parts:shape(flue,{body=dark,front=0xcddeee,base=G.art(56,18,16,-4,10,1.1),
        reveal=0x7b7b83,inset=0x414a6a},{64,h+8,-front+1,pitch=-math.pi/2})
end

local function stack(p,u,d,h)
    local center=u+8
    local v=p.v
    local function loop(half,y)
        return {v(center-half,y,d-half),v(center+half,y,d-half),
                v(center+half,y,d+half),v(center-half,y,d+half)}
    end
    local low,high=loop(12,h+4),loop(7,h+9)
    p.box(center-12,h+1,d-12,center+12,h+4,d+12,dark)
    for i=1,4 do
        local j=i%4+1
        p.skin(high[i],high[j],low[j],low[i],u+1,32,14,6,1.04)
    end
    local top=h+31
    for _,r in ipairs({{h+9,top,11,20},{top,top+1.5,9,2}}) do
        local a,c=loop(7,r[1]),loop(7,r[2])
        for i=1,4 do
            local j=i%4+1
            p.skin(c[i],c[j],a[j],a[i],u+1,r[3],14,r[4],1.09)
        end
    end
    -- Recess the flue inside its facing. Coincident surfaces can trade
    -- depth order as the camera moves, especially at the far clip range.
    p.box(center-6.94,h+8.93,d-6.94,center+6.94,h+31,d+6.94,dark,.72)
    for _,s in ipairs({-7,5}) do
        p.box(center+s,top,d-7,center+s+2,top+1.6,d+7,steel)
        p.box(center-5,top,d+s,center+5,top+1.6,d+s+2,steel)
    end
    p.roof(center-5,center+5,d-5,d+5,top+.03,top+.03,u+3,4,10,5)
end

local function cabinet(p,u,d,h,fan)
    local top=h+(fan and 17 or 11)
    local front,rear=d-9,d+9
    local body=fan and 0xcebd63 or 0x7b7b84
    local trim=fan and 0xf7ef4a or 0xb5bd84
    p.box(u+1,h+1,front,u+21,h+6.5,rear,dark)
    p.box(u,h+6,front-.3,u+22,top,rear+.3,body)
    p.front(u,h+6,front-.33,u+22,top,u,fan and 16 or 24,22,fan and 12 or 4,1.11)
    p.box(u-.32,top-.87,front-.66,u+22.32,top+.29,rear+.66,trim)
    if fan then
        p.roof(u,u+22,front-.42,rear+.42,top+.31,top+.31,u,2,22,14)
        for k=0,2 do
            local y=h+7.82+k*2.88
            p.box(u+1,y,front-.83,u+21,y+.61,front+.18,trim)
        end
    else
        p.roof(u,u+22,front-.42,rear+.42,top+.31,top+.31,u+1,9,22,15)
        for _,a in ipairs({u,u+20}) do p.box(a,top+.25,front,a+2,top+.98,rear,trim) end
        for _,a in ipairs({front,rear-2}) do p.box(u+2,top+.25,a,u+20,top+.98,a+2,trim) end
    end
end

function R.raise(p,b,height,depth)
    for _,q in ipairs(b.equipment) do
        if q.type=="stack" then stack(p,q.u,depth*.53,height)
        else cabinet(p,q.u,depth-14,height,q.type=="fan") end
    end
end
return R
