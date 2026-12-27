-- Freestanding objects. The interaction cell often contains only the
-- plinth, while a second tile contains the visible object. Consume both
-- parts together, leaving movement and script coordinates unchanged.
local _,module=...
local Art,P,R=module("art"),module("parts"),module("relief")
local G,Mesh=module("geometry"),module("mesh")
local Instances=module("instances")
local Rubble=module("rubble")
local Cargo=module("cargo")
local E={}
local ink,steel,paper=0x52526b,0x93939a,0xdee6e6

local function shape(ts,t)
    if not t then return end
    if t.fixture~=nil then return t.fixture end
    local function px(x,y) return Art.pixel(ts,t,x,y) end
    local a,b,c,d=px(5,4),px(3,9),px(4,6),px(5,7)
    if a==px(4,15) and a==px(9,5) and c==px(7,8) and c==px(7,10) and c==px(11,6)
        and d==px(7,9) and d==px(10,7) and a~=b and a~=c and a~=d and b~=c and b~=d and c~=d then
        t.fixture="plinth"
    else
        local edge,label,band,lid=px(0,0),px(5,4),px(7,4),px(2,1)
        t.fixture=edge==px(9,15) and edge==px(0,11) and edge==px(15,7)
            and label==px(13,9) and label==px(2,11) and band==px(8,8) and band==px(12,12)
            and lid==px(2,6) and lid==px(11,1)
            and edge~=label and edge~=band and edge~=lid and label~=band and label~=lid and band~=lid
            and "crate" or false
    end
    return t.fixture
end

function E.crate(p)
    p:foot(8,8,12,11,.59)
    Cargo.crate(p)
end

-- The dojo's upper stamp includes the square stone cap itself. Only
-- the ten-pixel round finial rises above it. Keep the plaque below.
local finial=G.lathe({{0,0,"rim"},{4,0,"rim"},{5,1.5,"shade"},{5,3,"stone"},
    {4.5,5,"stone"},{3,6.5,"stone"},{0,7}},16)
local finish={rim=G.art(7,11,1,1),shade=G.art(4,9,1,1),stone=G.art(7,7,1,1,21,1.08)}
local function dojoStand(p)
    local row=1/Mesh.indoorRise
    p:case(0,0,1,16,2*row,15,2,ink,steel)
    p:case(1,2*row,2,15,11*row,14,1,0x7b7b7b)
    p:box(3,3*row,14,13,10*row,15,ink)
    p:front(4,12,4*row,10*row,15.04,4,22,8,6,1.2)
    p:case(0,11*row,1,16,12*row,15,1,ink)
    p:case(0,12*row,1,16,17*row,15,1,0x7b7b7b,0xb5b5a5)
    p:case(1,17*row,2,15,18*row,14,1,paper)
    p:shape(finial,finish,{8,18*row,8})
end

function E.statue(p,variant)
    p:foot(8,9,13,11,.65)
    local base=p.g:at(p.x,p.z)
    local obj=base and (base.object or base.underlay)
    if not variant and obj and obj.root=="gym_statue" then variant=obj.finish or obj.root end
    if variant then
        Instances.place(p.g,module("guardian")[variant],p.x,p.height,p.z,1,1,1,p.u,p.v)
        return
    end

    if p.g.primary=="pewter_gym" and base and base.mid==0x2de and p.g:mid(p.x,p.z-1)==0x2d6 then
        return dojoStand(p)
    end

    -- Uncatalogued carvings share the pedestal with different sculptures.
    p:case(.22,0,1.25,15.78,1.57,14.9,1.1,ink,steel)
    p:case(1.13,1.35,2.35,14.87,11.1,13.69,1.04,0x827f87)
    p:front(1.88,14.12,9.24,10.7,13.73,2,20,12,2,1.15)
    p:front(1.88,14.12,1.64,3.39,13.73,2,28,12,2,1.15)
    p:box(3.19,3.39,13.74,12.86,9.24,14.21,ink)
    p:front(3.64,12.37,3.8,8.85,14.26,3.86,21.83,8.32,5.34,1.26)
    p:case(.17,10.32,1.29,15.83,12.23,14.81,.85,0x797a81,0xd2d4d2)
    -- Take the stone palette from the uninterrupted middle of the
    -- sculpture. Upper corners can include arbitrary floor or water.
    local color={}
    for j=7,15 do for i=0,15 do color[R.ink(p.g,p.u*16+i,p.v*16+j)]=true end end
    R.volume(p,{0,0,16,16},{1.07,12.22,5.57,14.93,29.24,10.17},function(c) return color[c] end)
end

-- Keep the raised lip hollow. A cap with the tile stretched around
-- the side would repeat the baked shadow and the opening on each face.
function E.canister(p)
    p:foot(8,8,10,9,.62)
    p:lathe(8,8,4.3,4.93,0,1.06,ink,0x9a9ca5,12)
    local function mark(i,r,h)
        local a=i*math.pi/6
        return p:pt(8+math.sin(a)*r,h,8+math.cos(a)*r)
    end
    for i=0,11 do
        local upper,lower=mark(i,5.46,10.7),mark(i,4.88,1.02)
        p:plane(upper,mark(i+1,5.46,10.7),mark(i+1,4.88,1.02),lower,4.09+i%3*2,9.18,1.82,4.28,.98)
        local inner=mark(i,3.96,11.28)
        p.m:solid(upper,mark(i+1,5.46,10.7),mark(i+1,5.48,11.28),mark(i,5.48,11.28),steel)
        p.m:solid(mark(i,5.48,11.28),mark(i+1,5.48,11.28),mark(i+1,3.96,11.28),inner,paper)
        p.m:solid(inner,mark(i+1,3.96,11.28),mark(i+1,3.78,6),mark(i,3.78,6),ink)
    end
    p:lathe(8,8,3.94,3.94,5.25,.78,ink,0x3c3b59,12)
end

-- All markers of a given design share geometry. Each samples the
-- carved front and stepped cap from its own map cell at draw time.
function E.graveMarker(m,gold)
    local p=P.at(m,nil,0,0)
    p:case(.32,0,1.86,15.68,1.68,14.46,.92,0x524769,0x766598)
    p:case(.91,1.58,2.19,15.09,3.22,13.99,.91,gold and 0x80552f or 0x675489,gold and 0xe7bd69 or 0xa18cc7)
    p:case(2.39,3.17,3.1,13.61,12.24,12.36,1.11,gold and 0xce8c21 or 0x6e5f97,gold and 0xf7efa5 or 0xae97db)
    p:front(2.71,13.29,3.17,12.23,12.43,2.85,6.51,10.27,6.82,1.13)
    p:top(3.2,12.8,3.34,11.8,12.29,3.8,2.32,8.25,4.12)
    p:case(3.61,12.15,3.85,12.39,13.41,11.36,1.01,gold and 0xdead3a or 0x9f87c4,gold and 0xfff3c6 or 0xe7d3ff)
    p:top(4.81,11.19,4.4,10.82,13.45,5.03,1.2,5.94,2.58)
end
local function violet(m) E.graveMarker(m,false) end
local function amber(m) E.graveMarker(m,true) end
-- The lower half is sometimes occupied by the stair rail, and even
-- the grass behind identical stones differs. The central carving at
-- the top is intact on every version. Reuse an unobstructed face.
local function carving(ts,id)
    local t=Art.tile(ts,id)
    if not t then return end
    if t.carving~=nil then return t.carving end
    local function same(ref)
        local tile=Art.tile(ts,ref)
        if not tile then return false end
        for j=0,7 do for i=5,10 do
            if Art.pixel(ts,t,i,j)~=Art.pixel(ts,tile,i,j) then return false end
        end end
        return true
    end
    t.carving=same(0x291) and 0x291 or same(0x289) and 0x289 or false
    return t.carving
end
function E.marker(g,x,z,source)
    local u,v=g:sampleOr(source,x,z)
    local gold=source==0x289
    local depth=module("stairs").supportDepth(g,x,z)
    g:contact(x+.5,z+.59*depth,.76,.62*depth,.48)
    Instances.place(g,gold and amber or violet,x,0,z,1,1,depth,u,v)
end
function E.fluted(p)
    p:foot(8,8,13.6,11.3,.61)
    p:case(.26,0,.68,15.74,2.23,15.32,1.17,ink,steel)
    p:case(.92,2.16,1.41,15.08,3.5,14.59,1.28,steel,paper)
    p:lathe(8,8,6.41,5.9,3.46,18.86,ink,steel,12,{1,28,14,14,1.16})
    p:case(.62,22.26,1.01,15.38,23.93,14.99,1.13,ink,steel)
    p:case(.18,23.85,.7,15.82,25.13,15.3,1.25,steel,paper)
    -- Take the neutral pigments from the complete lower face, keeping
    -- the coloured floor and its diagonal weave out of the relief.
    local mask={}
    for j=16,23 do for i=0,15 do mask[R.ink(p.g,p.u*16+i,p.v*16+j)]=true end end
    R.volume(p,{0,8,16,16},{1.07,25.1,5.57,14.93,41.94,10.17},function(c) return mask[c] end)
end

-- The anchor tile identifies the finish. Both yellow floor variants
-- share the same bike, including the shape used outside the shop.
local bicycleColour={[0x282]="yellow",[0x284]="red"}
function E.bicycle(p,id)
    module("parked_bicycle")(p,assert(bicycleColour[id],"unknown shop bicycle"))
end
-- The toolbox sits diagonally on the floor, with its lid propped
-- open behind a recessed tray. Keep the dark well visible from above.
local tray=G.cutBox(9,8,4,{{1,1,7,6,3}})
local lid=G.cutBox(9,5,1.3,{{1,1,7,3,.6}})
function E.toolbox(p)
    local red,light=0xcd3129,0xff7b4a
    local yaw=math.pi/4
    local x,z=6.7,9
    p:shape(tray,{body=red,reveal=0x94524a,front=light,inset=ink},
        {x+2.83,2,z+2.83,yaw=yaw,pitch=-math.pi/2})
    p:shape(lid,{body=ink,front=light,reveal=red,inset=0x94524a},
        {x-2.6,3.8,z-2.6,yaw=yaw,pitch=-.29})
    p:foot(x,z,10,9,.54)
end

local function replaceFloor(g,x,z,plain,paint)
    local best=-1
    local uv=plain.base
    for _,dx in ipairs({-1,1,-2,2}) do
        local c=g:at(x+dx,z)
        if c and not c.void and c.coll==0 and not c.doorRug and not c.threshold then
            local f=plain[c.mid]
            local score=(f==plain.base and 8 or 3)-math.abs(dx)
            if f and score>best then uv,best=f,score end
        end
    end
    paint[g.key(x,z)]=uv
end

-- A small display stand is split across a solid slot and the top
-- half of a walkable slot. Put the plaque on the case, and place the
-- live exhibit on the same centre as the top of the plinth.
function E.display(p)
    p:foot(8,12,12,10,.63)
    p:case(.91,0,6.38,15.09,2.13,18.05,.94,0x565260,ink)
    p:case(1.43,1.93,6.67,14.57,9.62,17.74,.81,0xa58c52)
    p:case(.46,9.36,5.31,15.54,10.81,18.92,1.03,0x79673c,0xdece4a)
    p:top(1.39,14.61,6.14,18.09,10.86,1.46,9.41,13.07,8.74,1.1)
    p:front(2.33,13.67,2.58,8.72,17.81,2.06,18.56,11.86,5.35,1.16)
    p:support(1,1,10.86,3.2)
end

function E.fit(m,g,x,z,id,plain,fill,paint)
    local c=g:at(x,z)
    if c.coll~=7 and c.coll~=0x82 then return end
    local pair=g.primary
    if Rubble.debris(g,x,z,id,fill) then return true end
    if id==0x2b0 and g:mid(x,z+1)==0x2df and g:at(x,z+1).coll==0 then
        fill(x,z,1,2,0x281)
        E.display(P.at(m,g,x,z))
    elseif pair=="building__rom_082d4efc" and carving(g.sources[pair],id) then
        fill(x,z,1,1,0x282)
        E.marker(g,x,z,carving(g.sources[pair],id))
    elseif pair=="building__rom_082d4efc" and id==0x2cf and g:mid(x,z+1)==0x2d7 and
            (g:mid(x,z-1)==0x2c6 or g:mid(x,z-1)==0x2de) then
        fill(x,z-1,1,3,0x282)
        if g:mid(x,z+2)==0x2df then fill(x,z+2,1,1,0x282) end
        E.fluted(P.at(m,g,x,z+.63,x,z-1))
        c.stamp="fluted"
    elseif id==0x2b8 and pair=="building__rom_082d4d34" then
        fill(x,z,1,1,0x281)
        E.canister(P.at(m,g,x,z))
    elseif bicycleColour[id] and pair=="building__rom_082d4c5c" then
        local lead=g:mid(x-1,z)
        if lead~=0x281 and lead~=0x283 and lead~=0x2a2 then return end
        local left=lead==0x281 and 0x2a3 or 0x29e
        E.bicycle(P.at(m,g,x,z),id)
        fill(x-1,z,1,1,left)
        fill(x,z,1,1,0x29e)
    elseif id==0x28b and pair=="building__rom_082d4c5c" then
        fill(x,z,1,1,0x29e)
        E.toolbox(P.at(m,g,x,z))
    else
        local ts=g.sources[pair]
        local object=shape(ts,Art.tile(ts,id))
        local obj=c.object or c.underlay
        if object=="crate" and z>1 then
            paint[g.key(x,z)]=plain.base
            E.crate(P.at(m,g,x,z))
        elseif (object=="plinth" or obj and obj.root=="gym_statue" and obj.z==z)
                and z>g.z0 and not paint[g.key(x,z-1)] then
            local upper=g:at(x,z-1)
            if not upper or upper.void or upper.coll==7 or upper.coll==255 then return end
            local u,v=x,z
            if obj and obj.root=="gym_statue" and obj.underlay then
                -- Leave the rail intact and borrow the matching plaque for
                -- the carving. Its footprint is the blocked cell, not the aisle.
                u,v=g:sampleOr(obj.underlay[1][3],x,z)
                paint[g.key(x,z)]={x,z}
            else
                replaceFloor(g,x,z,plain,paint)
            end
            replaceFloor(g,x,z-1,plain,paint)
            E.statue(P.at(m,g,x,z,u,v-1))
        else return end
    end
    return true
end
return E
