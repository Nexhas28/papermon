-- Walkable structures over water. Split the old composite into a clean
-- water plane, piers, beams and a walkable surface. The same datum drives
-- scenery, event objects and actors even at a junction or a map seam.
local _,module=...
local Art,P,Water=module("art"),module("parts"),module("water")
local I,Street=module("instances"),module("streets")
local W={}
local planks="general__rom_082d4b0c"
local timber=5.59/16

-- Two boards and an open gap repeat every eight pixels. Compare against
-- the live board samples; a nail, quay or shadow at the edge can vary.
local function grain(g,c)
    if not c or c.pair~=planks or c.mid<0x280 or c.coll==7 or c.coll==0x29 then return end
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    if not t then return end
    if t.grain~=nil then return t.grain end
    local a,b=Art.tile(ts,0x2f4),Art.tile(ts,0x2fc)
    if not a or not b then return end
    local face,edge=Art.pixel(ts,a,4,3),Art.pixel(ts,a,4,6)
    if face==edge or face<0 or edge<0 then return end
    local cross,long,diagonal=0,0,0
    for j=0,15 do for i=0,15 do
        local col=Art.pixel(ts,t,i,j)
        if col==Art.pixel(ts,a,i,j) then cross=cross+1 end
        if col==Art.pixel(ts,b,i,j) then long=long+1 end
        if col==face or col==edge then diagonal=diagonal+1 end
    end end
    t.grain=cross>=180 and 1 or long>=164 and 2 or diagonal>=110 and 3 or false
    return t.grain
end
local function wood(g,x,z)
    local c=g:at(x,z)
    if not c or c.pair~=planks then return end
    if c.mid==2 then
        local neighbors=0
        for _,q in ipairs({{-1,0},{1,0},{0,-1},{0,1}}) do
            if grain(g,g:at(x+q[1],z+q[2])) then neighbors=neighbors+1 end
        end
        if neighbors>=2 then return 3 end
    end
    return grain(g,c)
end

local function boards(sideways)
    return function(m)
        local p=P.at(m,nil,0,0)
        for i=0,8,8 do
            local a,b=i+.73,i+7.86
            if sideways then
                p:box(a,3.54,0,b,5.55,16,0x875730)
                p:top(a,b,0,16,5.59,i+1.23,.29,6.65,15.46,1.02)
                p:front(a,b,3.64,5.51,16.01,i+1.12,12.42,6.72,2.1,.81)
            else
                p:box(0,3.54,a,16,5.55,b,0x835434)
                p:top(0,16,a,b,5.59,.18,i+1.22,15.64,6.65,1.02)
                p:front(0,16,3.74,5.49,b+.025,.61,i+5.88,14.78,1.98,.85)
            end
        end
    end
end
W.planking={boards(false),boards(true)}
local function girder(m)
    -- Bear against the underside of the boards. At a long free edge
    -- their end grain and the joist share the same vertical plane.
    m:box({-.5,.082,-.5},{.5,3.54/16,.5},0x775134)
    m:box({-.49,.173,-.55},{.49,.201,.55},0xb88b4f)
end
local function pier(m)
    local p=P.at(m,nil,0,0)
    p:case(-1.88,-1,-1.88,1.88,6.21,1.88,.45,0x784c30,0xb38a51)
    -- The collar wraps over the planks. Sharing their exact plane
    -- makes the outer lip trade depth order with the boards on reload.
    p:case(-2.01,3.97,-2.01,2.01,timber*16+.29,2.01,.54,0x4b5164,0x6a7281)
    p:case(-1.99,6.13,-1.99,1.99,6.91,1.99,.53,0x936233,0xdfb66f)
    p:box(-.96,6.91,-.97,.96,7.23,.97,0xb08752)
end
local function stake(g,x,z)
    I.place(g,pier,x,0,z,1,1,1)
    g:contact(x,z,.59,.63,.79)
    g:contact(x,z,.26,.23,.55,timber)
end
local function joist(g,x,z,horizontal)
    I.place(g,girder,x,0,z,horizontal and 1 or .17,1,horizontal and .17 or 1)
    g:contact(x,z,horizontal and .83 or .54,horizontal and .54 or .83,.54)
end
-- Only a footprint approached on a boardwalk and flanked by water
-- gets a marine foundation. Ordinary gates share the very same roof.
function W.foundation(m,g,b)
    if not g.sources[planks] then return end
    local left,right=0,0
    local f=b.z+b.d
    local function wet(x,z)
        local c=g:at(x,z)
        return c and c.coll==0x29
    end
    for j=b.z,f-1 do
        if wet(b.x-1,j) then left=left+1 end
        if wet(b.x+b.w,j) then right=right+1 end
    end
    if math.min(left,right)<2 or not (wood(g,b.doorX,f) or wood(g,b.doorX,b.z-1)) then return end
    b.support,b.onWater=timber,true
    local x,X=b.x+.04,b.x+b.w-.04
    m:box({x+.066,-.03,b.z+.21},{X-.066,timber-.071,f-.12},0x646474)
    m:box({x,timber-.093,b.z+.11},{X,timber,f-.02},0x95a3af)
    for _,a in ipairs({x+.16,X-.16}) do
        for _,z in ipairs({b.z+.32,f-.27}) do stake(g,a,z) end
    end
end
function W.timber(m,g,x,z,c)
    if c.pair~=planks then return false end
    if c.mid>=0x308 and c.mid<=0x30b and c.coll==0x29 then
        -- The old painted shadow includes a second set of flat posts.
        -- Retain the shore at its end, using the clean variant.
        Water.tile(m,g,x,z,c,c.mid==0x30b and 0x12a or true)
        return true
    end
    local k=wood(g,x,z)
    if not k then return false end
    Water.tile(m,g,x,z,c,true)
    g:stand(x,z,timber)
    if k==3 then
        local u,v=x,z
        if c.mid>=0x310 and c.mid<=0x315 then
            -- A stair and the foot of the gate are painted over half
            -- the landing. The gate already has an upright threshold.
            local stock=c.mid<=0x312 and 0x2f0 or 0x300
            u,v=g:sampleOr(stock+(c.mid-0x310)%3,x,z,c.pair)
        elseif c.mid==2 then
            local id=wood(g,x+1,z) and 0x2f1 or 0x2f2
            u,v=g:sampleOr(id,x,z,c.pair)
            Street.sign(m,g,x,z,c,timber)
        end
        m:box({x,.199,z},{x+1,timber-.003,z+1},0x946435)
        m:floor(x,z,1,1,timber,u,v,1,0)
    else
        I.place(g,W.planking[k],x,0,z,1,1,1,x,z)
    end
    local left,right=not wood(g,x-1,z),not wood(g,x+1,z)
    local back,front=not wood(g,x,z-1),not wood(g,x,z+1)
    if left then joist(g,x+.133,z+.5,false) end
    if right then joist(g,x+.867,z+.5,false) end
    if back then joist(g,x+.5,z+.133,true) end
    if front then joist(g,x+.5,z+.867,true) end
    local function wet(i,j)
        local tile=g:at(i,j)
        return tile and tile.coll==0x29
    end
    local L,R=left and wet(x-1,z),right and wet(x+1,z)
    local N,S=back and wet(x,z-1),front and wet(x,z+1)
    if L and N then stake(g,x+.069,z+.069) end
    if L and S then stake(g,x+.069,z+.931) end
    if R and N then stake(g,x+.931,z+.069) end
    if R and S then stake(g,x+.931,z+.931) end
    -- Opposing posts must line up across the width of the deck. Use
    -- only the longitudinal world coordinate for each run.
    if not (L or R) and (x+g.originX)%3==0 then
        if N then stake(g,x+.51,z+.069) end
        if S then stake(g,x+.51,z+.931) end
    end
    if not (N or S) and (z+g.originZ)%3==0 then
        if L then stake(g,x+.069,z+.51) end
        if R then stake(g,x+.931,z+.51) end
    end
    return true
end
return W
