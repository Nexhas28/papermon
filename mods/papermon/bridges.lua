-- Physical plank runs, including their buried edges and landings. An
-- individual cell can carry the bridge, the original verge, and the
-- first half of a raised ledge. Detect the whole cross-section first.
local _,module=...
local Art,I,Land=module("art"),module("instances"),module("landforms")
local P,Water=module("parts"),module("water")
local Landing=module("landings")
local Drawbridge=module("drawbridge")
local B={}
-- Clear complete submerged reef stamps only in the shipping lane. Keep
-- their native data for collision, inspection and adjacent wave rendering.
function B.channels(g)
    for _,obj in ipairs(g.catalogue or {}) do
        if obj.key=="drawbridge" then
            -- Align the last step on each bank with the gap between
            -- the posts. Keep the land surface and native collisions.
            for _,x in ipairs({obj.left-1,obj.left+obj.w}) do
                for row=1,obj.h-2 do
                    local c=g:at(x,obj.top+row)
                    if c and not c.void and c.coll==0 then
                        c.footOffset=Drawbridge.footOffset(row,true)
                    end
                end
            end
            for x=obj.left,obj.left+obj.w-1 do
                for z=obj.top-6,obj.top+obj.h+5 do
                    local c=g:at(x,z)
                    if c and not c.void and c.pair==obj.pair then
                        if c.object==obj then
                            c.channel=0x12b
                            if c.coll==0 then
                                c.deck=Drawbridge.height
                                c.footOffset=Drawbridge.footOffset(z-obj.top)
                                g.steps=true
                                g.narrowDeck=true
                            end
                        elseif c.coll==7 and (c.beh==0x11 or c.beh==0x15) then
                            local id=c.mid
                            if id==0x112 or id==0x11a then c.channel=0x12a
                            elseif id==0x113 or id==0x11b then c.channel=0x12c
                            else c.channel=0x12b end
                        end
                    end
                end
            end
        end
    end
end
local ink,edge,rail,cap=0x5e4d44,0x855634,0xb08245,0xf6d884
local height=3.73/16
local canal="general__rom_082d4af4"
function B.pier(m)
    local p=P.at(m,nil,0,0)
    p:box(0,1.11,0,16,2.52,16,0x785339)
    for i=0,3 do
        local z=i*4
        p:box(0,2.42,z+.25,16,3.69,z+3.99,0x9d7036)
        p:top(0,16,z+.25,z+3.99,3.73,.02,z+.17,15.96,3.80,1.035)
    end
end
local function pile(m)
    local p=P.at(m,nil,0,0)
    p:lathe(0,0,2.04,2.12,-.66,6.41,edge,cap,8)
    p:lathe(0,0,2.29,2.31,2.87,1.28,0x535268,0x9293a3,8)
    p:lathe(0,0,2.17,1.97,5.74,.51,0xa37940,cap,8)
    p:box(-.68,6.18,-.68,.68,6.31,.68,0x956d4a)
end
local function support(g,x,z)
    local key=g.key(math.floor(x+.5),math.floor(z+.5))
    local marks=g.piles
    if not marks then marks={};g.piles=marks end
    if marks[key] then return end
    marks[key]=true
    I.place(g,pile,x,0,z,1,1,1)
    g:contact(x,z,.44,.49,.79)
    g:contact(x,z,.28,.31,.54,height)
end
local function openWater(c)
    return c and (c.beh==0x11 or c.beh==0x15 or c.coll==0x29)
end
local function panel(m,g,x,z,c)
    -- Join the quay through the corner without two posts or a flat
    -- painted shadow in front of the real supporting timbers.
    Water.tile(m,g,x,z,c,true)
    local tx,tz=x,z
    if c.boarding then tx,tz=g:sampleOr(0x1c6,x,z,c.pair) end
    I.place(g,B.pier,x,0,z,1,1,1,tx,tz)
    local function side(ax,az,bx,bz,neighbor)
        if not openWater(neighbor) then return end
        local X,Z=x+ax,z+az
        local U,V=x+bx,z+bz
        m:box({X-.038,.008,Z-.038},{U+.038,height-.016,V+.038},ink)
        m:box({X-.042,height-.078,Z-.042},{U+.042,height+.014,V+.042},0x9a7748)
        m:box({X-.04,height+.008,Z-.04},{U+.04,height+.039,V+.04},0xd2aa68)
        local function corner(v,w)
            local n=0
            for i=v-1,v do for j=w-1,w do
                local tile=g:at(i,j)
                if tile and tile.pier then n=n+1 end
            end end
            if n==1 or n==3 or (v+g.originX+w+g.originZ)%2==0 then support(g,v,w) end
        end
        corner(X,Z)
        corner(U,V)
    end
    side(0,0,0,1,g:at(x-1,z))
    side(1,0,1,1,g:at(x+1,z))
    side(0,0,1,0,g:at(x,z-1))
    side(0,1,1,1,g:at(x,z+1))
end

-- Planks at an approach have rivets on the visible outer ends. Keep the
-- native nail row on the boards, separate from the long side guards.
function B.walkway(m)
    local p=P.at(m,nil,0,0)
    p:box(0,-.08,0,16,2.83,16,edge)
    for j=0,12,4 do
        p:box(0,2.8,j+.26,16,3.69,j+3.96,0xab8046)
        p:top(0,16,j+.24,j+3.96,3.73,.04,j+.06,15.92,3.87,1.015)
    end
end
local function posts(m)
    local p=P.at(m,nil,0,0)
    p:case(-2.01,-.05,-2.01,2.01,13.21,2.01,.31,edge,cap)
    p:case(-2.23,1.03,-2.23,2.23,2.59,2.23,.37,ink,rail)
    p:box(-1.46,2.58,2,1.46,11.86,2.08,0xc09755)
    p:case(-2.72,12.12,-2.72,2.72,13.07,2.72,.47,edge)
    p:case(-2.63,13.03,-2.63,2.63,14.61,2.63,.43,rail,cap)
    p:case(-1.79,14.55,-1.79,1.79,14.77,1.79,.21,0xc19d53,0xf3dd84)
end
local function railing(m,g,x,z,c)
    local sign=c.guard
    local center=x+.5+.255*sign
    local at=center-.017*sign
    if not c.returnLip then
        Art.ground(m,g,x,z,8,nil,c.pair)
    else
        if sign<0 then c.westInset=center-x else c.eastInset=x+1-center end
        Land.raise(m,g,x,z,c)
    end
    local pre=g:at(x,z-1)
    local post=g:at(x,z+1)
    local first=not pre or pre.guard~=sign
    local last=not post or post.guard~=sign
    local a,b=z+(first and .15 or 0),z+(last and .85 or 1)
    local r=sign>0 and x+1 or x
    -- The edge board meets the varying stair heights along its side.
    -- Its textured surface supplies the top of the beam.
    m:box({math.min(center,r),-.01,z},{math.max(center,r),height,z+1},edge,nil,{[5]=true})
    local u,v=g:sampleOr(0x2e5,x,z,c.pair)
    m:floor(math.min(center,r),z,math.abs(center-r),1,height,u,v,1.04,0)
    m:box({center-.057,.282,a},{center+.057,.395,b},rail)
    m:box({center-.079,.621,a},{center+.079,.759,b},edge)
    m:box({center-.083,.722,a},{center+.083,.788,b},cap)
    local function stake(pos)
        I.place(g,posts,at,0,pos,1,1,1)
        g:contact(at,pos,.45,.46,.74)
    end
    if first then stake(a) end
    if c.mid==0x2ee or c.mid==0x2ef then stake(z+.37) end
    if last then stake(b) end
end
local function lane(g,x,z)
    local m=g:mid(x,z)
    if m==0x2e5 and g:mid(x-1,z)==0x2ce and g:mid(x+1,z)==0x2e6 then return "flat" end
    if m==0x2dd and g:mid(x-1,z)==0x2c6 and g:mid(x+1,z)==0x2de then return "up" end
    if m==0x2ed and g:mid(x-1,z)==0x2d6 and g:mid(x+1,z)==0x2ed then return "down" end
end
function B.plan(m,g,x,z,c)
    local id=c.mid
    if id>=0x280 then Landing.plan(m,g,x,z,c,height) end
    if c.coll==0 and ((id>=0x1bd and id<=0x1bf) or (id>=0x1c5 and id<=0x1c7)) then
        c.pier=true
        c.deck=height
        g.steps=true
    elseif c.pair==canal and c.coll==0 then
        local kind=lane(g,x,z)
        if kind then
            for i=-1,1 do
                local plank=g:at(x+i,z)
                plank.plank=kind
                plank.deck=height
                g.steps=true
            end
            for _,sign in ipairs({1,-1}) do
                local guard=g:at(x-2*sign,z)
                if guard and guard.coll==7 and guard.pair==canal then
                    guard.guard=sign
                    guard.returnLip=guard.mid==0x2df
                end
            end
        end
    end
end

function B.tile(m,g,x,z,c)
    if c.channel then
        Water.tile(m,g,x,z,c,c.channel)
        local obj=c.object
        if obj and obj.left==x and obj.top==z then Drawbridge.draw(m,g,x,z) end
    elseif c.landing then
        Water.open(m,g,x,z,c,c.landing)
    elseif c.pier then
        panel(m,g,x,z,c)
    elseif c.plank=="flat" then
        I.place(g,B.walkway,x,0,z,1,1,1,x,z)
    elseif c.guard then
        railing(m,g,x,z,c)
    elseif c.mid>=0x1cd and c.mid<=0x1cf and openWater(c) then
        local above=g:at(x,z-1)
        if not (above and above.pier) then return false end
        Water.tile(m,g,x,z,c,true)
    else return false end
    return true
end
return B
