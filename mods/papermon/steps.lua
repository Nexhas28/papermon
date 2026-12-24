-- Regular stair stamps use two or four source rows per tread. Some
-- run for several cells. Group each run before drawing the approach so
-- the landing, risers, actor and its shadow share one height function.
local _,module=...
local Art=module("art")
local pixels=module("mesh").cellPixels
local S={}
local function pattern(ts,t)
    if t.stepProfile then return t.stepProfile end
    local stripe={}
    for i=0,pixels-1 do
        local c=Art.pixel(ts,t,pixels/2,i)
        stripe[i]=math.floor(c/65536)%256+2*(math.floor(c/256)%256)+c%256
    end
    local span=math.abs(stripe[0]-stripe[1])+math.abs(stripe[2]-stripe[3])
    local stride=span>320 and 2 or 4
    local at=0
    local n=pixels/stride
    local u,v=0,1
    -- A landing can be painted across half the tile. Short downward
    -- approaches sometimes start on a dark riser rather than a tread.
    if stripe[0]==stripe[1] and stripe[2]==stripe[3] and stripe[2]>stripe[0] then
        at,n=2,3
    elseif stripe[0]==stripe[1] and stripe[2]<stripe[3] and stripe[2]==stripe[4] and stripe[3]==stripe[5] then
        at,n,stride=2,3,2
    end
    if stripe[at]<stripe[at+stride/2] then u,v=1,0 end
    local q={start=at,count=n,stride=stride,light=u*stride/2,dark=v*stride/2}
    t.stepProfile=q
    return q
end

function S.plan(g)
    if g.grade then return end
    local s=g.survey or g
    for z=s.z1,s.z0,-1 do
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if c.beh==0x2a and not c.void and not c.fringe and not c.threshold then
                local ts=g.sources[c.pair]
                local t=Art.tile(ts,c.mid)
                if t then
                    local q=pattern(ts,t)
                    local nextCell=g:at(x,z+1)
                    local lower=nextCell and nextCell.steps
                    local low=lower and lower.high or nextCell and nextCell.deck or 0
                    -- Only the painted treads consume climbing distance.
                    -- Keep indoor trim shallow until a landing fixes it.
                    local depth=q.count*q.stride/pixels
                    local dy=g.bankHeight and g.bankHeight*depth/q.count or .044*math.min(1,4/q.count)
                    if c.plank then low,dy=0,c.deck/q.count end
                    c.steps={profile=q,depth=depth,low=low,high=low+dy*q.count,rise=dy,reversed=c.plank=="up"}
                    g.steps=true
                    local a=g:at(x,z-1)
                    if not c.plank and a and not a.void and not a.threshold and not a.fringe and not a.deck and
                        (a.coll==0 or a.coll==0x2b) and (a.beh==0 or a.beh==8 or a.beh==12) then
                        a.apron=c.steps.high
                    end
                end
            end
        end
    end
end

local function foot(g,x,z)
    local j=math.floor(z)
    local c=g:at(x,j)
    if not c then return 0 end
    -- The last board at a beach or stone threshold is only a single
    -- riser. Roll the foot and shadow through it over a few pixels.
    -- The idle pose (.78) still lands on the exact step.
    local u=z-j
    if not c.steps and not c.apron and (u<.165 or u>.835) then
        local n=g:at(x,u<.165 and j-1 or j+1)
        if n and not n.steps and not n.apron and (c.deck or n.deck) and c.deck~=n.deck then
            local mix=.5-math.min(u,1-u)/.33
            mix=mix*mix*(3-2*mix)
            return (c.deck or 0)*(1-mix)+(n.deck or 0)*mix
        end
    end
    local h=c.plate or 0
    if c.apron then return h+c.apron*(z-j) end
    local run=c.steps
    if not run then return c.deck or h end
    local p=run.profile
    local s=math.max(0,math.min(p.count,((z-j)*pixels-p.start)/p.stride))*(run.courses or 1)
    if run.flight then
        local i=math.floor(s)
        local d=s-i
        local t=math.max(0,math.min(1,run.reversed and d/.761 or (d-.239)/.761))
        s=i+t*t*(3-2*t)
    end
    if run.reversed then return h+run.low+run.rise*s end
    return h+run.high-run.rise*s
end
function S.height(g,x,z)
    local i=math.floor(x+.5)
    local d=x+.5-i
    if d<.16 then
        local t=.5+3.125*d
        return foot(g,i-1,z+.78)*(1-t)+foot(g,i,z+.78)*t
    elseif d>.84 then
        local t=3.125*(d-.84)
        return foot(g,i,z+.78)*(1-t)+foot(g,i+1,z+.78)*t
    end
    return foot(g,i,z+.78)
end

function S.tile(m,g,x,z,c)
    if not g.steps then return end
    local l,r=x,x+1
    local cheek=0x6d6c77
    local function free(i)
        local side=g:at(i,z)
        return not side or not (side.steps or side.apron)
    end
    if c.apron then
        local h=c.apron
        m:quad({l,0,z},{r,0,z},{r,h,z+1},{l,h,z+1},x,z,1,1,1,nil,5)
        if free(l-1) then m:triangle({l,h,z+1},{l,0,z+1},{l,0,z},cheek) end
        if free(r) then m:triangle({r,0,z},{r,0,z+1},{r,h,z+1},cheek) end
        return true
    end
    local run=c.steps
    if not run then return end
    local q=run.profile
    local prev=g:at(x,z-1)
    if not run.flight and not run.reversed and (not prev or not (prev.steps or prev.apron or prev.deck)) then
        m:solid({r,run.high,z},{l,run.high,z},{l,0,z},{r,0,z},cheek)
    end
    -- An elevated deck has a recessed beam and an air space between
    -- boards. The final riser must reach the foundation, even when the
    -- walking surface continues at deck height rather than at grade.
    local nextCell=g:at(x,z+1)
    local toe=run.reversed and run.high or run.low
    if toe>0 and not run.flight and not (nextCell and nextCell.steps) then
        m:solid({l,toe,z+1},{r,toe,z+1},{r,0,z+1},{l,0,z+1},cheek)
    end
    local west,east=free(l-1),free(r)
    -- Split a cheek at the lower tread as well as the upper one. This
    -- keeps both vertical joints identical down to the shared floor.
    local function side(X,a,b,h,lower,splitFirst)
        local A,B={X,h,a},{X,h,b}
        if lower and lower>0 then
            local E={X,lower,splitFirst and a or b}
            m:triangle(A,B,E,cheek)
            if splitFirst then A=E else B=E end
        end
        m:solid(A,B,{X,0,b},{X,0,a},cheek)
    end
    local function section(a,b,h,u,v,lower)
        if west then m:joint(l,a) end
        if east then m:joint(r,a) end
        m:quad({l,h,a},{r,h,a},{r,h,b},{l,h,b},x,u,1,v,1.04)
        if h<=0 then return end
        if west then side(l,a,b,h,lower,run.reversed) end
        if east then side(r,b,a,h,lower,not run.reversed) end
    end
    if q.start>0 then section(z,z+q.start/pixels,run.reversed and run.low or run.high,z,q.start/pixels) end
    -- Repeat the painted stripes within a steep flight. Only the depth
    -- of each tread changes, leaving the shared source profile intact.
    local courses=run.courses or 1
    local count=q.count*courses
    for i=0,count-1 do
        local a=z+(q.start+i*q.stride/courses)/pixels
        local b=a+q.stride/(courses*pixels)
        local row=z+(q.start+i%q.count*q.stride)/pixels
        local level=run.reversed and i or count-i-1
        local h=run.low+(level+1)*run.rise
        local lower=run.low+level*run.rise
        local d=q.stride/(2*pixels)
        -- The risers of a descending flight face away. Its treads
        -- carry both painted stripes, or the steps would disappear.
        if run.reversed and run.flight then section(a,b,h,row,2*d,lower)
        else section(a,b,h,row+q.light/pixels,d,lower) end
        if run.reversed then
            m:quad({r,h,a},{l,h,a},{l,lower,a},{r,lower,a},x,row+q.dark/pixels,1,d,1.1)
        else
            m:quad({l,h,b},{r,h,b},{r,lower,b},{l,lower,b},x,row+q.dark/pixels,1,d,1.1)
        end
    end
    local last=z+(q.start+q.count*q.stride)/pixels
    if last<z+1 then section(last,z+1,run.reversed and run.high or run.low,last,z+1-last) end
    return true
end
return S
