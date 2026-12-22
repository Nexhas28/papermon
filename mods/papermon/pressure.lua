-- Wall-mounted pressure vessel, finned cooler and two return pipes.
-- The painted silhouette includes the valve, both elbows and the cooler.
local _,module=...
local T={}
-- Trace the irregular outline, not the rectangular wall behind it.
local mask={}
local function strip(l,r,top,bottom)
    mask[#mask+1]={top-8,bottom-8,l,r}
end
strip(6,7,10,14)
strip(7,8,9,16)
strip(8,15,8,16)
strip(15,16,9,16)
strip(16,17,10,14)
for i,span in ipairs({{40,46},{26,47},{24,48},{23,48},{22,47},{18,46}}) do
    strip(i-1,i,span[1],span[2])
end
strip(6,9,16,44)
strip(9,14,16,45)
strip(14,16,16,44)
strip(16,17,16,47)
strip(17,18,14,47)
strip(18,31,13,47)
strip(31,32,14,47)
for _,offset in ipairs({0,12}) do
    strip(32,34,25+offset,31+offset)
    strip(34,37,25+offset,34+offset)
    strip(37,38,26+offset,34+offset)
    strip(38,39,27+offset,34+offset)
end
T.art={0,8,39,40,mask}

local G=module("geometry")
local ink,steel,silver,white=0x52526a,0x8b8b94,0xb4b4a4,0xeeeeee
local vessel=G.lathe({{0,0},{9,0},{9,1,"side"},{9.5,2,"side"},{9.5,12,"band"},
    {9.7,13,"side"},{9.7,15,"shoulder"},{7,18,"light"},{5.5,19},{0,19}},16)
local finish={body=ink,side=silver,band=steel,shoulder=0xd5d5d5,light=white}
-- The twelve painted rows between the returns are floor depth, not
-- height. Both elbows leave the same side of the control cabinet.
local spacing=12/module("mesh").indoorDepth
local collar=2.4
local function drain(controls)
    local path=G.path(controls,5)
    path[#path+1]={0,0,0,path[#path][4]}
    return G.sweep(path,8,false,false)
end
local elbow=drain({{-6.5,9,0,2.15},{-1.6,9,0,2.15},{0,8,0,2.15},{0,4,0,2.15}})
local inlet=drain({{4,10,-5,2},{0,10,-2,2},{0,8,0,2},{0,4,0,2}})
local function socket(p,x,z,r)
    p:lathe(x,z,r,r,0,1.2,ink,steel)
    p:foot(x,z,2*r,2*r,.54)
end
local wheel=G.lathe({{3,0},{5,0},{5,1,"red"},{5,2,"bright"},{3,2,"red"},{3,0}},12)
function T.draw(p)
    -- Low control cabinet and radiator fins.
    local front=spacing+2*collar
    p:case(16,0,.1,32,19,front,.5,ink,silver)
    p:front(16,32,0,18,front+.06,16,34,16,13,1.12,21)
    p:case(17,19,.4,31.9,36,8.5,.75,0x8b8b59,0xcdc56a)
    for i=0,6 do
        local x=18+2*i
        p:box(x,20,1,x+1.1,36.4,9,0xf6ee94)
    end
    -- Keep the vessel beside the deeper cabinet, with the inlet at
    -- its front edge and the wheel centred over the shoulder.
    local axis=11
    p:shape(vessel,finish,{10.8,0,axis+.5,scale={1,1,.76}})
    p:front(9,14,2,15,axis+7.95,9,34,5,11,1.1,21)
    p:shape(inlet,silver,{2,0,axis+8})
    socket(p,2,axis+8,2.2)
    for i=0,1 do
        local z=collar+i*spacing
        p:shape(elbow,white,{36.5,0,z})
        socket(p,36.5,z,collar)
    end
    -- Raised neck, red collar, spindle and open hand wheel.
    p:lathe(11,axis,5.7,6,18,3,0xbd624a,0xe68b62,12)
    p:lathe(11,axis,5.6,5.6,21,14,white,0xd5d5d5,12)
    p:lathe(11,axis,5.6,3,35,3,0xd5d5d5,white,12)
    p:lathe(11,axis,1.6,1.6,38,8,ink,silver)
    p:shape(wheel,{body=ink,red=0xbd624a,bright=0xe68b62},{11,44,axis})
    for _,d in ipairs({-2.6,2.6}) do p:beam(8.4,axis+d,13.6,axis-d,44.3,45.4,1,ink) end
    p:foot(11,axis+1,17,12,.54)
    p:foot(24,front/2,15,front-2,.54)
end
return T
