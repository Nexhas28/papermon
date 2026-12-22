-- A ship shares its interior tileset with the open promenade. Find the
-- prow, the two shoulders of the hull and the cabin door in the layout.
-- The rail and the floor use the same outline, including diagonal runs.
local _,module=...
local P,Water=module("parts"),module("water")
local Deck={}
local cache=setmetatable({},{__mode="k"})
local floorY=1.145
local ink,slate,zinc,white=0x52526b,0x73738c,0xbdbdce,0xf5f7ff
local sky,paint,brass=0x8484d6,0x9494ad,0xe6d478
-- Quays and the open deck use the exterior camera despite their indoor script flag.
function Deck.coastal(layout,pair)
    return pair=="general__rom_082d4b24" or not not Deck.plan(layout,pair)
end
function Deck.plan(l,pair)
    if pair~="general__rom_082d4d94" then return end
    local h=cache[l]
    if h and h.revision==l._revision then return h.shape end
    h={revision=l._revision}
    cache[l]=h
    local d={w=l.trueWidth or l.width,h=l.trueHeight or l.height,rounds={}}
    for z=0,d.h-1 do
        for x=0,d.w-1 do
            local k=l:midAt(x,z)
            if k==0x358 and l:midAt(x,z+1)==0x360 then d.tip,d.mid=x+.62,z+1.31
            elseif k==0x35b and l:midAt(x+1,z)==0x35c then d.back,d.corner=z+.87,x+.42
            elseif k==0x36b and l:midAt(x+1,z)==0x36c then d.front=z+1.19
            elseif k==0x385 and l:midAt(x,z+1)==0x380 then d.cabin,d.port=x,z
            elseif k==0x3c5 and l:midAt(x+1,z)==0x3c6 then d.pier=x
            elseif k==0x3c7 then d.endPier=x+1
            elseif k==0x39b then d.rounds[#d.rounds+1]={x,z} end
        end
    end
    if not (d.tip and d.back and d.front and d.cabin and d.corner<d.cabin and
        d.mid>d.back and d.mid<d.front and d.tip<d.corner) then return end
    h.shape=d
    return d
end

local function rail(m,g,x,z,X,Z)
    local p=P.at(m,g,x,z,nil,nil,floorY)
    local u,v=(X-x)*16,(Z-z)*16
    local count=math.max(1,math.ceil(math.sqrt(u*u+v*v)/11))
    p:beam(0,0,u,v,-1,1.96,2.4,slate,white)
    p:beam(0,0,u,v,3.8,4.76,.81,ink,zinc)
    p:beam(0,0,u,v,6.51,7.44,.81,ink,zinc)
    p:beam(0,0,u,v,9.76,11.02,1.55,ink,sky)
    for i=0,count-1 do
        local a,b=i*u/count,i*v/count
        p:box(a-.68,1.86,b-.68,a+.68,11.09,b+.68,ink)
        p:box(a-.37,2.14,b+.65,a+.37,9.84,b+.73,paint)
        p:foot(a,b,5.6,4.5,.48)
    end
end

local function hull(m,g,d)
    local x,z,X,Z,mid,r=d.tip,d.back,d.corner,d.front,d.mid,d.w+18
    local nodes={{x,mid-.21},{X,z},{r,z},{r,Z},{X,Z},{x,mid+.21}}
    local u,v=g:sampleOr(0x350,d.cabin-1,d.port)
    local function floor(a,b,l,L)
        -- The native boards repeat in depth. Divide at each full tile
        -- so the half-board at each end retains its pixel scale.
        local i=a
        while i<b-.00001 do
            local j=math.min(math.floor(i)+1,b)
            local p=l+(L-l)*(i-a)/(b-a)
            local q=l+(L-l)*(j-a)/(b-a)
            m:quad({p,floorY,i},{r,floorY,i},{r,floorY,j},{q,floorY,j},u,v+i%1,1,j-i,1.07)
            i=j
        end
    end
    floor(z,mid-.21,X,x)
    floor(mid-.21,mid+.21,x,x)
    floor(mid+.21,Z,x,X)
    local function keel(pt,f)
        local a,b=pt[1],pt[2]
        return {a+math.max(0,X-a)*f*.071,floorY-(floorY+.14)*f,b+(mid-b)*f*.041}
    end
    -- Close the underside of the promenade at the first hull course.
    -- The reflected camera looks up from below. Without this surface,
    -- the planks and the bottoms of all cabin parts share one plane.
    local underside=keel({(r+X)*.5,mid},.15)
    for i,a in ipairs(nodes) do
        local b=nodes[i%#nodes+1]
        m:triangle(underside,keel(b,.15),keel(a,.15),slate,1,true)
        local function band(t,T,color)
            m:solid(keel(b,t),keel(a,t),keel(a,T),keel(b,T),color)
        end
        band(0,.15,white)
        band(.15,.26,slate)
        band(.26,.31,brass)
        band(.31,.88,i==5 and paint or slate)
        band(.88,1,ink)
        rail(m,g,a[1],a[2],b[1],b[2])
    end
end

local function wharf(m,g,d)
    if not d.pier or not d.endPier then return end
    local x,r,z=d.pier,d.endPier,d.back-.07
    local start=math.floor(d.back)-22
    m:box({x,-.08,start},{r,.265,z},slate)
    for i=x,r-1 do
        local mid=i==x and 0x3c5 or i==r-1 and 0x3c7 or 0x3c6
        local u,v=g:sampleOr(mid,i,0)
        for t=start,math.ceil(z)-1 do m:floor(i,t,1,math.min(1,z-t),.269,u,v) end
    end
    for _,a in ipairs({x,r-.41}) do
        for t=start,math.floor(z)-1 do
            m:box({a,.27,t+.03},{a+.41,.455,t+.97},slate)
            m:box({a+.045,.454,t+.082},{a+.365,.486,t+.91},white)
        end
    end
end

local function chair(p)
    for _,x in ipairs({2,14}) do
        p:box(x-.61,4.21,6,x+.61,5.93,24,ink)
        p:box(x-.58,5.51,5.84,x+.58,6.44,24.3,white)
        for _,z in ipairs({7.8,21.88}) do
            p:box(x-.72,0,z-.68,x+.72,5.15,z+.68,slate)
            p:foot(x,z,3.71,3.81,.68)
        end
    end
    p:box(2.36,4.25,8,13.64,5.89,23.93,slate)
    p:top(2.49,13.51,8,23.82,5.95,2.98,12.52,10.03,11.96,1.05)
    local function at(x,t,dy)
        return p:pt(x,6.01+10.2*t+dy,8-5.73*t)
    end
    p:plane(at(2.89,1,0),at(13.11,1,0),at(13.11,0,0),at(2.89,0,0),3,1,10,11,1.18)
    for _,x in ipairs({1.51,13.08}) do
        p:plane(at(x,1,.49),at(x+1.41,1,.49),at(x+1.41,0,.49),at(x,0,.49),1.11,1,1.89,11)
        p.m:solid(at(x,1,.51),at(x,0,.51),at(x,0,-1),at(x,1,-1),ink)
        p.m:solid(at(x+1.41,0,.51),at(x+1.41,1,.51),at(x+1.41,1,-1),at(x+1.41,0,-1),slate)
    end
    p:foot(8,15,12,17,.47)
end
local function bollard(p)
    p:lathe(8,8,7.19,7.03,0,1.63,ink,slate,12)
    p:lathe(8,8,4.27,4.07,1.56,6.03,slate,zinc,12)
    p:lathe(8,8,6.77,6.77,7.19,1.72,ink,zinc,12)
    p:lathe(8,8,6.71,5.67,8.9,.97,zinc,white,12)
    p:top(4.01,11.99,4.01,11.99,9.91,4,3.66,8,3.91)
    p:foot(8,8,12,12,.69)
end
local function cargo(p,u,v)
    p:case(.55,0,.81,15.45,12.64,15.19,1.33,0x956335,0xd6c584)
    p:box(7.08,.14,.56,8.92,12.88,15.48,0x7e552c)
    p:box(.32,1.39,7.21,15.68,12.82,9.16,0x7e552c)
    local q=P.at(p.m,p.g,p.x,p.z,u,v,floorY)
    q:top(1.09,14.91,1.69,14.63,12.93,1.54,.18,12.96,7.47)
    p:foot(8,8,11,11,.72)
end

-- Leave a recessed doorway at each pair of side warps. The built-in
-- entrance and the outer rim are separate from the wide cabin face.
local function cabin(m,g,d)
    local x,z,X,Z=d.cabin,d.back+.071,d.w+18,d.front-1.11
    local lower,upper=floorY,floorY+2.42
    local a,b=d.port,d.port+2
    m:box({x+.91,lower,z},{X,upper,Z},paint)
    m:box({x,lower,z},{x+.91,upper,a},0xdedee6)
    m:box({x,lower,b},{x+.91,upper,Z-.32},0xdedee6)
    m:box({x+.88,lower,a},{x+.9,lower+1.83,b},ink)
    m:box({x,lower+1.86,a},{x+.91,upper,b},white)
    -- The door is side-on to the field camera. Give both warps a
    -- shared recessed threshold that remains legible from above.
    m:box({x-.67,lower,a-.09},{x+.92,lower+.052,b+.09},ink)
    m:box({x-.58,lower+.05,a-.01},{x+.92,lower+.071,b+.01},zinc)
    for i=0,3 do
        local u=x-.49+i*.13
        m:box({u,lower+.071,a+.117},{u+.065,lower+.084,b-.117},slate)
    end
    for j=a,b-1 do g:stand(x,j,lower+.071) end
    for _,s in ipairs({a-.074,b-.046}) do m:box({x-.054,lower,s},{x+.139,lower+1.92,s+.12},slate) end
    for _,s in ipairs({a-.83,b+.83}) do
        m:box({x-.04,lower+.92,s-.32},{x+.016,lower+1.62,s+.32},ink)
        m:box({x-.068,lower+1,s-.26},{x-.03,lower+1.57,s+.26},0x7886ab)
        g:glow(x-.18,s,1.73,1.19,.25,.16,.08)
    end
    local p=P.at(m,g,x,Z,nil,nil,lower)
    p:beam(0,-5.27,5.41,0,0,38.72,1.44,0xdedee6,white)
    p:box(5.33,0,-5.38,15.51,38.72,0,paint)
    p:box(4.93,.74,-.21,16.14,3.03,.22,slate)
    p:box(5.38,2.96,-.31,16.14,3.97,.27,brass)
    m:box({x+1,lower+.04,Z-.04},{X,lower+.21,Z+.013},slate)
    m:box({x+1,lower+.2,Z-.06},{X,lower+.254,Z+.02},brass)
    for _,v in ipairs(d.rounds) do
        local q=P.at(m,g,v[1],Z,v[1],v[2],lower)
        for j=0,10 do
            local pad=(j==0 or j==10) and 5 or (j==1 or j==9) and 4 or 3
            q:box(pad,24-j,-.3,16-pad,25-j,1.49,slate)
            q:front(pad,16-pad,24-j,25-j,1.54,pad,j,16-2*pad,1,1.24,14)
        end
        q:light(8,5.31,19.7,22.07,.31,.16,.073)
    end
    local u,v=g:sampleOr(0x383,d.cabin+3,d.port)
    local q=P.at(m,g,x,z,nil,nil,upper)
    local w,h=(X-x)*16,(Z-z)*16
    q:case(-.43,-.23,-.83,w,.85,h+.6,3.93,slate,white)
    q:case(.34,.83,-.36,w,1.57,h+.16,3.64,white)
    q:case(2.57,1.56,1.21,w,1.91,h-2.37,2,ink,sky)
    m:floor(x+.25,z+.22,X-x-.25,Z-z-.47,upper+.121,u,v,1.04,0)
    for j=math.floor(z),math.floor(Z) do
        g:contact(x,j+.5,1.41,1.07,.53,lower)
        if j==a or j==a+1 then g:glow(x-.51,j+.5,1.43,1.22,.53,.26,.095) end
    end
end

function Deck.draw(m,g)
    local d=Deck.plan(g.layout,g.primary)
    if not d then return false end
    local u,v=g:sampleOr(0x396,d.cabin-1,d.port-2)
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            Water.tile(m,g,x,z,c,true)
            if not c.void and c.mid>=0x350 and c.mid<0x3c5 then
                g:stand(x,z,floorY)
                local p=P.at(m,g,x,z,nil,nil,floorY)
                if c.mid==0x384 and g:mid(x,z+1)==0x38c then chair(p)
                elseif c.mid==0x377 then bollard(p)
                elseif c.mid==0x396 or c.mid==0x397 or c.mid==0x38f then cargo(p,u,v) end
            end
        end
    end
    wharf(m,g,d)
    hull(m,g,d)
    cabin(m,g,d)
    return true
end
return Deck
