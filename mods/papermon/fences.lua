-- Fence tiles are half-cell lattices. Lay the horizontal rails with the
-- posts, then resolve the north/south joints across tiles and corners.
local _,module=...
local I,P,Art=module("instances"),module("parts"),module("art")
local G,Mesh=module("geometry"),module("mesh")
local F={}
local shapes=module("fenceshapes")

-- A secondary tileset can combine any of the post halves with pavement,
-- rivers, trees or roofs. Match the cap and the shaft in that pair.
local horizontal={{2,2},{4,2},{3,3},{4,4},{1,7},{4,7},{5,8}}
local upright={{3,0},{4,3},{3,4},{4,5},{3,7},{4,8},{3,11}}
local Street=module("streets")
local Banks=module("banks")
local function composite(ts,t)
    if not t then return end
    if t.fence~=nil then return t.fence end
    local function match(mid,offset,probes)
        local ref=Art.tile(ts,mid)
        if not ref then return false end
        local misses=0
        for _,q in ipairs(probes) do
            local original=Art.pixel(ts,ref,q[1],q[2])
            if original<0 or original~=Art.pixel(ts,t,offset+q[1],q[2]) then
                misses=misses+1
                if misses>1 then return false end
            end
        end
        return true
    end
    local bits,vertical,wood=0,true,false
    for i=0,1 do
        local off,b=i*8,i+1
        if match(0xe7,off,horizontal) then
            bits=bits+b; vertical=false
            if Art.pixel(ts,t,off+2,0)==Art.pixel(ts,Art.tile(ts,0xfc),2,0) then bits=bits+4*b end
        elseif match(0xf4,off,upright) then bits=bits+5*b
        elseif match(0xe6,off,horizontal) then
            bits=bits+b; vertical=false; wood=true
            if Art.pixel(ts,t,off+2,0)==Art.pixel(ts,Art.tile(ts,0xf0),2,0) then bits=bits+4*b end
        end
    end
    t.fence=bits>0 and {bits,vertical,wood} or false
    return t.fence
end

-- The white plank has one arch from foot to foot. Its edge rounds over
-- towards both faces, so turning it around preserves the grey outline.
local picketDepth=.75/Mesh.outdoorDepth
local picketShape=G.cached(function()
    local rise,depth=Mesh.indoorRise,Mesh.outdoorDepth
    -- Split two projected pixels between depth and rise. More rise
    -- keeps the far highlight behind the ridge even off camera centre.
    local h,d,bevel=9/rise,picketDepth,1.25/rise
    local s=G.new()
    local function edge(p)
        local row=13-p[2]*rise-(d-math.abs(p[3]))*depth
        return s:vertex(p,.5+p[1]/6,(row-3)/10)
    end
    for _,side in ipairs({1,-1}) do
        local face,ridge,stroke={},{},{}
        local function point(x,y,w)
            local i=#face+1
            face[i]={x,y,side*d}
            ridge[i]={x,w and y+bevel or y,0}
            if w then
                stroke[i]=w<2 and {x,y+(1-w/2)*bevel,side*d*w/2} or face[i]
            end
        end
        point(-3*side,0)
        point(3*side,0)
        for i=0,12 do
            local a=(side==1 and i or 12-i)*math.pi/12
            local x,t=3*math.cos(a),math.sin(a)
            -- Project an inner 2 by 3 arc one pixel inside the outer
            -- 3 by 4 arc. The enamel ends before the two shoulders.
            local width=x*x<4 and 4*t-3*math.sqrt(1-x*x/4) or 2
            point(x,(5+4*t)/rise,width)
        end
        s:cap(face,{0,h/2,side*d},{1,0,0},{0,1,0},6,h,false,"face")
        for i=1,#face do
            local j=i%#face+1
            local a,b=stroke[i],stroke[j]
            if a and b then
                s:face(ridge[i],ridge[j],b,a,"outline")
                if b~=face[j] then s:tri(edge(a),edge(b),edge(face[j]),"curve") end
                if a~=face[i] then s:tri(edge(a),edge(face[j]),edge(face[i]),"curve") end
            else
                s:quad(edge(ridge[i]),edge(ridge[j]),edge(face[j]),edge(face[i]),i==1 and "foot" or "curve")
            end
        end
    end
    return s
end)
local enamel={face=G.art(1,4,6,9,21,1.15),curve=G.art(1,3,6,10,21,1.08),
    outline=G.art(2,2,4,1),foot=0x5a5a73}
local function picket(m)
    P.at(m,nil,0,0):shape(picketShape(),enamel)
end

-- Wooden stakes keep their octagonal cut ends and dark bevels.
local profile={
    {0,2.96,2.96,1.31},{1.12,2.93,2.93,1.24,"edge"},
    {9.04,2.84,2.84,1.15},{9.84,2.28,2.28,.97,"bark"}
}
local stakeShape=G.cached(function()
    local s,prev=G.new()
    for n,q in ipairs(profile) do
        local y,x,z,c,finish=unpack(q)
        local ring={{c-x,y,z},{x-c,y,z},{x,y,z-c},{x,y,c-z},
                    {x-c,y,-z},{c-x,y,-z},{-x,y,c-z},{-x,y,z-c}}
        if prev then
            for i=1,8 do
                local j=i%8+1
                s:face(prev[i],prev[j],ring[j],ring[i],finish or (i%2==0 and "edge" or "shaft"))
            end
        end
        if n==1 or n==#profile then
            s:cap(ring,{0,y,0},{1,0,0},{0,0,-1},2*x,2*z,n==1,n==1 and "edge" or "top")
        end
        prev=ring
    end
    return s
end)
local woodPaint={shaft=G.art(2,13,4,-6,21,1.16),edge=0x5a3941,bark=0x7b4a4a,top=G.art(2,3,4,4)}
local function stake(m)
    P.at(m,nil,0,0):shape(stakeShape(),woodPaint)
end
local function rail(m)
    -- Length and width swap at placement time so the lit stripe
    -- continues at the same height through a corner in either direction.
    local p=P.at(m,nil,0,0)
    p:box(-8,3.9,-8,8,5.25,8,0x5a5a73)
    p:box(-8,5.25,-8,8,6.8,8,0xf6f6ff,1.13)
    p:box(-8,6.8,-8,8,7.61,8,0x7b7b83)
end
-- The posts stand eight pixels apart. Fit both ends of a low timber
-- tie to the taper between the foot and the bevel of each stake.
local function halfGap(y)
    local a,b=profile[2],profile[3]
    return 4-a[3]-(b[3]-a[3])*(y-a[1])/(b[1]-a[1])
end
local low,high=halfGap(1.54),halfGap(2.62)
local tie=G.extrude({{-low,1.54},{low,1.54},{high,2.62},{-high,2.62}},1.616)
local function timber(m)
    P.at(m,nil,0,0):shape(tie,0x5a3941,{0,0,0,yaw=-math.pi/2})
end

function F.collect(m,g,x,z,cell,building)
    local id=cell.mid
    local rule=shapes[cell.lampRail or id]
    local ts=g.sources[cell.pair]
    local t
    if not rule then
        if id<0x280 or cell.coll~=7 then return false end
        t=Art.tile(ts,id)
        if not building and Street.rail(m,g,x,z,cell,t) then return true end
        rule=composite(ts,t)
        if not rule then return false end
    end
    if building and z~=building.z then return false end
    if not building and not Banks.underlay(m,g,x,z,cell) then
        local floor=(id==0xde or id==0xdf) and 0x133 or nil
        if t and not floor then floor=Art.substrate(ts,t) end
        Art.ground(m,g,x,z,floor)
    end
    F.place(g,x,z,cell.pair,rule,cell.lampBase)
    return true
end
function F.place(g,x,z,pair,rule,lampBase)
    local list=g.posts
    if not list then list={}; g.posts=list end
    local bits,vertical,wood=unpack(rule)
    local row=bits%4
    local u,v=g:sampleOr(wood and 0xe6 or 0xe7,x,z,pair)
    for i=0,3 do
        if bits%2==1 then
            local a,b=2*x+i%2,2*z+(i<2 and 1 or 0)
            local key=g.key(a,b)
            local px,pz=a*.5+.25,b*.5+.25
            list[key]={px,pz,wood,i>=2,g.lift or 0}
            -- The lamp takes the north post's place. Retain the joint
            -- so the rails on either side still end at its pedestal.
            if not (lampBase and i>=2) then
                I.place(g,wood and stake or picket,px,0,pz,1,1,1,u,v)
                g:contact(px,pz,.37,.31,.74)
            end
        end
        bits=math.floor(bits/2)
    end
    -- In the horizontal sprite the rail fills each occupied half-cell,
    -- including the one pixel beyond the last post. Adjacent spans meet
    -- at the tile edge and each inherits its own floor elevation.
    if not wood and not vertical and row~=0 then
        local centre=row==1 and .25 or row==2 and .75 or .5
        I.place(g,rail,x+centre,0,z+.75,row==3 and 1 or .5,1,.101)
    end
end
function F.join(g)
    Street.join(g)
    if not g.posts then return end
    for key,p in pairs(g.posts) do
        local south=g.posts[key+g.key(0,1)]
        if south and south[3]==p[3] and south[5]==p[5] and (p[4] or south[4]) then
            if p[3] then
                I.place(g,timber,p[1],p[5],p[2]+.25,1,1,1)
            else
                I.place(g,rail,p[1],p[5],p[2]+.25,.101,1,(8-2*picketDepth)/16)
            end
        end
    end
    g.posts=nil
end
return F
