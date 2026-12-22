-- Bill's laboratory. The chamber lids and transfer line straddle the
-- wall seam. Only the two lower courses occupy the floor.
local _,module=...
local G,P=module("geometry"),module("parts")
local S={}
local ink,shadow,steel,light=0x52526a,0x628b83,0x94b4ac,0xcde6e6
local green,mint=0x52ac73,0x83e6a4
local function backing(g,x,z)
    -- Clean plaster immediately under the cornice.
    g:at(x,z).artCrop={x,z-3/16,1,2/16}
end
function S.prepare(g,obj,fill)
    local x,z=obj.x,obj.z
    if obj.key=="transporter" or obj.key=="transfer_tube" then
        for i=x,x+obj.w-1 do backing(g,i,z-1) end
        fill(x,z,obj.w,1,0x290)
        if obj.key=="transporter" then fill(x,z+1,3,1,0x288) end
    elseif obj.key=="packing_box" then
        fill(x,z,1,1,obj.mid==0x2b2 and 0x290 or 0x288)
    else
        fill(x,obj.top,obj.w,obj.h,0x288)
    end
end

-- Keep the hatch on a straight panel between the octagonal returns.
local bonnet=G.lathe({{0,0},{16,0,"ink"},{17,1,"shadow"},{17,4,"steel"},
    {15,6,"light"},{10,7,"steel"},{9,7,"light"},{6,7,"shadow"},
    {5,6,"green"},{4,7,"mint"},{0,7}},16)
local paint={body=ink,ink=ink,shadow=shadow,steel=steel,light=light,green=green,mint=mint}
local hatch=G.cutBox(16,21,3,{{1,1,14,19,1}})
local function chamber(p)
    p:case(6,0,1,42,3,31,9,ink,shadow)
    p:case(6,3,1,42,5,31,9,shadow,steel)
    p:case(7,5,2,41,27,30,9,steel,shadow)
    for _,x in ipairs({7,39}) do
        p:box(x,5,10,x+2,27,22,shadow)
        p:box(x,6,11,x+2.2,26,13,light)
    end
    for _,x in ipairs({14,32}) do
        p:box(x,4,27,x+2,27,30.5,shadow)
        p:box(x,6,30.5,x+2,22,30.75,light)
    end
    -- Keep live door artwork on the moving portion alone.
    p:shape(hatch,{body=ink,reveal=shadow,inset=false},{24,5,30})
    p:front(17,31,6,25,30.56,17,27,14,18,1.12,21)
    p:box(17,2,30,31,4,31.5,green)
    p:shape(bonnet,paint,{24,26,16,scale={1,1,.92}})
    -- Four pale catches break the annular lid around the green lens.
    for i=0,3 do
        local angle=i*math.pi/2
        local x,z=24+12*math.sin(angle),16+11*math.cos(angle)
        p:box(x-3,31,z-3,x+3,33,z+3,steel)
        p:box(x-2,33,z-2,x+2,33.4,z+2,light)
    end
    p:case(19,24,29,29,29,32,1,ink,steel)
    p:front(20,28,24.5,29,32.05,20,20,8,6,1.1,21)
    p:foot(24,16,36,29,.68)
    p:light(24,16,19,16,.014,.078,.043)
end

-- The central four tiles cover the glass. Each socket extends another
-- eight pixels into its neighbour and lands on the chamber's side wall.
local tube=G.lathe({
    {0,0},{6.4,0,"ink"},{6.4,1,"steel"},{6.12,3.8,"light"},
    {5.65,4.7,"shadow"},{5.45,5.7,"light"},{5.95,6.45,"steel"},
    {5.95,7.4,"shadow"},{5.38,8,"glass"},{5.38,72,"shadow"},
    {5.95,72.6,"steel"},{5.95,73.55,"light"},{5.45,74.3,"shadow"},
    {5.65,75.3,"light"},{6.12,76.2,"steel"},{6.4,79,"ink"},{6.4,80},{0,80}
},16)
-- The reflection follows the curvature instead of intersecting the pipe.
for i,band in ipairs(tube.groups) do
    if band=="glass" then
        local u=tube.vertices[tube.indices[i*3-2]][4]
        if u>=.5 and u<.625 then tube.groups[i]="glint"
        elseif u>=.75 and u<1 then tube.groups[i]="green" end
    end
end
local enamel={body=ink,ink=ink,shadow=shadow,steel=steel,light=light,
    glass=0x73de94,glint=0x94f6b4,green=0x52b46a}
local function transfer(p)
    p:shape(tube,enamel,{-8,23,16,roll=-math.pi/2})
end

local function carton(p)
    p:case(.4,0,.4,15.6,11,15.6,.6,0x837331,0xeee68b)
    p:front(.5,15.5,0,11,15.65,0,9,16,7,1.12,21)
    p:top(.5,15.5,.5,15.5,11.05,0,1,16,8,1.08,21)
    p:foot(8,8,15,15,.6)
end
local function blueCartons(p,count)
    -- The overlapping sprite shows only the upper part of the rear face.
    -- Sample the complete front of the last carton for both boxes.
    local first=(count-1)*12
    for i=0,count-1 do
        local z=i*16
        p:foldedBox(0,z+2,16,12,10,0,first,first+9,first+16,0x6373ac)
        -- White packing tape runs across the seam and folds over both ends.
        p:box(1,10,z+6,15,10.15,z+10,0xffffff,1.08)
        for _,x in ipairs({0,15}) do
            p:box(x,10,z+6,x+1,10.15,z+10,0x8996af)
            local side=x==0 and -.04 or 16
            p:box(side,8,z+6,side+.04,10,z+10,0xb4bdce)
        end
        p:foot(8,z+8,15,12,.6)
    end
end
-- The orange slip runs under the plan. Clip the folded corner out of
-- the printed face so the orange pixels never travel with the fold.
local plan=G.extrude({{0,0},{12,0},{16,4},{16,16},{0,16}},.24)
local fold=G.extrude({{12,0},{16,4},{12,4}},.16)
-- Lift the tip away from the print along the diagonal hinge.
for _,v in ipairs(fold.vertices) do v[3]=v[3]+(v[2]+12-v[1])*.16 end
local planArt={body=0x5a8b73,front=G.art(0,0,16,16,21,1.04)}
local crease={body=0x5a8b73,front=G.art(12,12,4,4,21,.96)}
local function plans(p)
    p:beam(10,18,18,14,0,.2,9,0x837b39)
    p:beam(10.8,17.6,17.2,14.4,.2,.26,7.2,0xee944a)
    p:shape(plan,planArt,{0,.38,16,pitch=-math.pi/2})
    p:shape(fold,crease,{0,.58,16,pitch=-math.pi/2})
end
function S.draw(m,g,obj)
    local p=P.at(m,g,obj.x,obj.z,obj.left,obj.top)
    if obj.key=="transporter" then chamber(p)
    elseif obj.key=="transfer_tube" then transfer(p)
    elseif obj.key=="packing_box" then carton(p)
    elseif obj.root=="blue_carton" then blueCartons(p,obj.h)
    elseif obj.key=="loose_plans" then plans(p) end
end
return S
