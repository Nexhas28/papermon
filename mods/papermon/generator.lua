-- The alternator is drawn across the bottom of the wall, two solid
-- rows and a strip of walkable floor. Keep the whole drive behind that
-- strip, including the end of the shaft and both front mounting shoes.
local _,module=...
local G=module("geometry")
local A={}
local ink,slate,iron,steel=0x52526a,0x7b7b8b,0xa49ca4,0xcdc5bd
local brass=0xd5cdac
local mask={}
for row,left in ipairs({17,16,14,12,10,9,8,7}) do
    mask[#mask+1]={row-1,row,left,48-left}
end
for _,left in ipairs({4,36}) do mask[#mask+1]={44,47,left,left+8} end
mask[#mask+1]={44,45,17,31}
mask[#mask+1]={45,46,21,27}
A.art={0,8,48,47,mask}

-- Map the native bands across the convex cover. The centre strip lies
-- under the raised grille. The end plate has an actual recessed fan.
local cover=G.arch(16.6,4.4,0,26,24)
for i,group in ipairs(cover.groups) do
    if group=="outer" then
        for j=i*3-2,i*3 do
            local v=cover.vertices[cover.indices[j]]
            v[4],v[5]=.5+v[1]/42,.5+v[3]/26
        end
    end
end
local rim=G.arch(20,1.05,0,1.15,24)
local spoke=G.extrude({{-1.36,4},{1.36,4},{1.95,17.1},{-1.95,17.1}},2)
local ring=G.arch(9,2,0,2.1,18)
local disc={{-16.85,0},{16.85,0}}
for i=1,23 do
    local a=i*math.pi/24
    disc[#disc+1]={16.85*math.cos(a),16.85*math.sin(a)}
end
local core=G.extrude(disc,23)
local spindle=G.lathe({{0,0},{6.7,0,"dark"},{6.7,2.2,"bright"},{5.9,3.2,"edge"},
    {4.1,3.2,"dark"},{4.1,3.9,"light"},{3.3,4.8,"edge"},{2.1,4.8,"dark"},
    {2.1,5.55,"cap"},{0,5.55}},12)

local function grille(p)
    p:case(17,29.3,.52,31,32.2,27.7,.45,slate,slate)
    for _,x in ipairs({18,29}) do p:box(x,32.2,1.4,x+1,32.97,26.9,0xffffff) end
    for _,z in ipairs({1.4,25.9}) do p:box(19,32.2,z,29,32.97,z+1,0xffffff) end
    -- Alternate the two shades of metal on the nine louvres.
    for i=0,8 do
        local z=3.3+i*2.66
        p:box(20,32.2,z,28,32.86,z+1.23,iron)
        p:top(20,28,z,z+1.23,32.88,20,11+2*i,8,1,1.06,21)
    end
end

function A.draw(p)
    -- A dark bed connects the four feet. Leave the openings below
    -- the bearing and between the shoes clear all the way to the floor.
    for _,x in ipairs({4,36}) do
        for _,z in ipairs({1.3,22.75}) do
            p:case(x,0,z,x+8,10.6,z+8.8,.72,ink,steel)
            p:case(x+.7,.96,z-.09,x+7.3,9.52,z+8.91,.56,iron,steel)
            p:case(x+.5,8.05,z-.17,x+7.5,10.4,z+9.04,.46,steel,steel)
            p:case(x+3,10.4,z+6.6,x+5,10.94,z+8.6,.47,slate,iron)
        end
    end
    p:case(0,3.25,.25,48,9.54,28.76,.94,ink)
    p:case(.78,4.4,.15,47.22,8.88,28.88,.8,iron)
    p:case(0,8.98,.2,48,10.63,29,.86,slate,steel)
    p:front(.9,47.1,4.4,8.9,28.91,1,48,46,3,1.08,21)
    local axis=10.6
    p:shape(cover,{body=iron,outer=G.art(3,20,42,10,21,1.05),inner=slate,back=slate},{24,axis,13.7})
    p:shape(rim,{body=slate,outer=brass},{24,axis,27.26})
    p:shape(core,ink,{24,axis,12.5})
    local guard={body=slate,front=iron}
    -- Four spokes leave the centre vent open above the shaft.
    for i=-3,3,2 do p:shape(spoke,guard,{24,axis,25.74,roll=i*math.pi/10}) end
    p:shape(ring,guard,{24,axis,25.8})
    p:shape(spindle,{body=ink,dark=ink,bright=brass,edge=iron,light=steel,cap=slate},
        {24,axis,26.32,pitch=math.pi/2})
    grille(p)
    p:foot(24,16,45,29,.7)
end
return A
