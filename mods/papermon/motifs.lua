-- A prop may be split between cells or repeated over several materials.
-- Compare palette relationships within visible fragments of the artwork.
-- Offsets below are texel indices in one 16 x 16 tile, never map locations.
local _,module=...
local Art,I,P=module("art"),module("instances"),module("parts")
local M={}
local tau=2*math.pi

-- Within each group all probes must be the same ink. Separate groups
-- must be distinct. This makes the match independent of palette swaps.
local patterns={
    -- Pattern corners refer to the bevel and reflection inside the
    -- frame. The cut corners themselves use the room's carpet.
    {"glass",{0x25,0x38,0x5b,0x82,0xa7},{0x46,0x9a,0xb8,0xcd,0xe8},{0x76,0x7d,0x87,0x96,0xe6},
        {0x56,0x5a,0x65,0x69,0x6f},{0x24,0x42,0x61,0x81,0xa1,0xc1},{0x15,0x17,0x1b,0x1d,0x1f}},
    {"glassEnd",{0x04,0x22,0x40,0x63,0x86,0x98},{0x00,0x11,0x26,0x44,0x70,0x78},{0x9e,0xa7,0xb3,0xbc,0xd3,0xea},
        {0x0e,0x6e,0xbb,0xc4,0xca},{0x1a,0x39,0x49,0x58,0x61,0x66}},
    {"pad",{0x24,0x44,0x5a,0x6a,0x7a,0x9a},{0x11,0x3e,0x61,0x8e,0xb1,0xde,0xe6},
        {0x2d,0x4d,0x8d,0xa5,0xaa,0xb4,0xb9},{0x02,0x0a,0x6f,0xaf,0xee,0xf5,0xf9}},
    -- Circular cushion, highlight, stem and foot. The exposed floor
    -- colour varies between rugs, tile, stone and painted stairwells.
    {"stool",{0x32,0x62,0x7b,0x88,0xe8},{0x15,0x28,0x36,0x3c,0x55},{0x05,0x09,0x23,0xd3,0xf5},
        {0x16,0x18,0x25,0x54,0x78},{0x73,0x7c,0x84,0x95,0x9a},{0xb6,0xb9,0xc5,0xc9,0xd9}},
    {"swivel",{0x36,0x47,0x55,0x6b,0x9c},{0x35,0x57,0x69,0x89,0xc7},{0x25,0x29,0x51,0x79,0xa1},
        {0xc1,0xd1,0xe1,0xe4,0xf2},{0xd2,0xdd,0xe2,0xea,0xf4},{0x77,0x78}},
    {"standard",{0x03,0x21,0x6b,0x48},{0x02,0x38,0x75,0x82},{0x06,0x33,0x4b,0x67},{0x01,0x50,0x2f},{0x17,0x18}},
    {"blossom",{0x35,0x45,0x74,0xba},{0x36,0x55,0x63,0xac},{0x81,0xdb,0xe7},{0x3a,0x82,0x95},{0x44,0x8b}},
    {"upright",{0x02,0x14,0x29,0x3b},{0x01,0x41,0x59,0x91},{0x42,0x6a,0x8d},{0x54,0x67,0x94},{0x76,0x85,0x98}},
    {"fallen",{0x05,0x22,0x39,0x6e,0xda},{0x52,0x65,0xea},{0x15,0x35,0x9d,0xc7},{0x23,0x58,0xb3},{0x27,0x45,0x9a}}
}
local function pass(ts,t,test)
    for i=2,#test do
        local group=test[i]
        local first=group[1]
        local col=Art.pixel(ts,t,first%16,math.floor(first/16))
        if col<=0 then return end
        for j=2,i-1 do
            if t[test[j][1]]==col then return end
        end
        for k=2,#group do
            local q=group[k]
            if Art.pixel(ts,t,q%16,math.floor(q/16))~=col then return end
        end
    end
    return test[1]
end
function M.identify(ts,t)
    if not t then return end
    if t.stamp==nil then
        for _,test in ipairs(patterns) do
            t.stamp=pass(ts,t,test)
            if t.stamp then break end
        end
        t.stamp=t.stamp or false
    end
    return t.stamp
end

local ink,edge,metal=0x535369,0x838397,0xcfc7be
function M.uprightDrum(m)
    local p=P.at(m,nil,0,0)
    p:lathe(8,8,6.26,6.85,0,1.3,ink,metal,12)
    p:lathe(8,8,6.49,6.49,1.21,12.85,edge,metal,16,{1.71,5.23,12.58,8.0,1.14})
    p:lathe(8,8,6.81,6.81,13.71,.68,ink,metal,16)
    p:lathe(8,8,6.85,6.3,14.33,.68,edge,metal,16)
    p:lathe(8,8,5.72,5.72,14.94,.18,0x9b979c,0xa69fa7,16)
    p:lathe(8,8,5.24,5.24,15.11,.22,edge,0xcfc8c0,16)
    p:lathe(8.06,9.95,1.05,1.05,15.30,.42,ink,edge,8)
    p:lathe(8.06,9.95,.58,.58,15.71,.12,edge,metal,8)
end
function M.upright(g,x,z)
    -- In a queue each successive lid covers part of the preceding
    -- label. Sample a complete label at the open end of this run.
    local at=z
    while at<g.z1 do
        local c=g:at(x,at+1)
        if not c or c.stamp~="upright" then break end
        at=at+1
    end
    I.place(g,M.uprightDrum,x,0,z,1,1,1,x,at)
    g:contact(x+.5,z+.5,.86,.84,.59)
end

-- Construct a transverse cylinder in the direction of the painted end
-- faces. Its ribs and both caps have thickness, even in a dense heap.
function M.fallenDrum(m)
    local p=P.at(m,nil,0,0)
    local function point(d,r,i)
        local a=(i%12)*tau/12
        local lateral=math.sin(a)*r
        return p:pt(8+.669*d+.743*lateral,5.41+math.cos(a)*r,8-.743*d+.669*lateral)
    end
    local function band(d,r,D,R,color)
        for i=0,11 do
            local a,b,c,f=point(d,r,i),point(d,r,i+1),point(D,R,i+1),point(D,R,i)
            if color then m:solid(a,b,c,f,color)
            else
                -- Project the uninterrupted diagonal panel down the barrel,
                -- instead of repeating a dark rim on every radial segment.
                local function material(v)
                    return .5+(v[1]-.5)*.81,.49+(v[3]-.5)*.49-(v[2]-.34)*.71
                end
                local u,v=material(a)
                local U,V=material(b)
                local x,y=material(c)
                local X,Y=material(f)
                m:tri(a,b,c,u,v,U,V,x,y,1.16)
                m:tri(a,c,f,u,v,x,y,X,Y,1.16)
            end
        end
    end
    band(-4.83,5.03,4.83,5.03)
    for _,side in ipairs({1,-1}) do
        band(4*side,5.03,4.29*side,5.38,ink)
        band(4.29*side,5.38,5.08*side,5.38,edge)
        band(5.08*side,5.38,5.48*side,4.59,ink)
        local at=5.48*side
        local center=point(at,0,0)
        local u,v=4.8/16,9.34/16
        local function cap(i)
            local a=i*tau/12
            return point(at,4.59,i),u+.207*math.sin(a),v-.264*math.cos(a)
        end
        for i=0,11 do
            local l,a,b=cap(i)
            local r,c,d=cap(i+side)
            m:tri(center,l,r,u,v,a,b,c,d,1.16)
        end
    end
end
function M.fallen(g,x,z)
    g:contact(x+.5,z+.52,.93,.81,.62)
    I.place(g,M.fallenDrum,x,0,z,1,1,1,x,z)
end

-- The host can replace the visible flower tile as part of its animation.
-- The recognition pass and the petals use the same imported inks.
-- Each bloom has its own stem and leaves on the restored surface.
function M.blossom(m,g,x,z)
    local p=P.at(m,g,x,z)
    local ts=g.sources[g.primary]
    local t=Art.tile(ts,g:mid(x,z))
    local function color(a,b) return Art.pixel(ts,t,a,b) end
    local leaf,green,soft=color(1,8),color(2,8),color(6,12)
    local red,pink,light=color(5,3),color(6,3),color(4,4)
    for i=0,8 do
        local a=tau*i/9
        local s,c=math.sin(a),math.cos(a)
        local function pt(r,h,w) return p:pt(8+s*r-c*w,h,8+c*r+s*w) end
        local l,r=pt(4.5,2,-1.98),pt(4.5,2,1.98)
        local base,tip,ridge=pt(.29,.16,0),pt(7.23,3.67+.94*math.cos(3*a),0),pt(4.81,3.38,0)
        m:triangle(base,l,ridge,leaf,.91)
        m:triangle(base,ridge,r,soft)
        m:triangle(l,tip,ridge,soft,1.01)
        m:triangle(ridge,tip,r,green,1.04)
    end
    for _,center in ipairs({{5.6,6.1,7.2},{10.4,9.3,5.88}}) do
        local X,Z,H=unpack(center)
        p:box(X-.65,.32,Z-.65,X+.65,H-.37,Z+.65,leaf)
        local base=p:pt(X,H-.93,Z)
        for i=0,4 do
            local function pt(j,r,h)
                local a=j*tau/5
                return p:pt(X+math.cos(a)*r,H+h-math.sin(a)*r*.36,Z+math.sin(a)*r)
            end
            local l,r=pt(i-.5,2.95,.3),pt(i+.5,2.95,.3)
            local tip,middle=pt(i,3.62,.49),pt(i,2.72,-.71)
            m:triangle(base,l,tip,pink,1.18)
            m:triangle(base,tip,r,i%2==0 and pink or red,1.15)
            m:triangle(l,middle,tip,red,.94)
            m:triangle(tip,middle,r,red,.97)
        end
        p:case(X-1.11,H-.93,Z-1.08,X+1.11,H+.34,Z+1.08,.41,red,light)
    end
    p:foot(8,8,11.3,10.6,.47)
end
local Mesh=module("mesh")
-- A run beside a fitted desk shares its recessed wall and front edge.
-- Other wall panels sit proud of the wall, like partition bookcases.
local function besideDesk(g,x,z)
    for step=-1,1,2 do
        local i=x
        repeat
            i=i+step
            local c=g:at(i,z)
            local obj=c and c.object
            if obj and (obj.key=="lab_desk" or obj.key=="pickup_desk") then return true end
        until not obj or obj.root~="control_panel"
    end
end

function M.panel(m,g,x,z,first,rows)
    local source=z-1
    local upper=g:at(x,source)
    local last=math.min(first,16)
    if first<16 then upper.artCrop={x,z-1,1,last/16} end
    local back=g:at(x,z-2)
    local front=16
    if g.officeWall and module("architecture").dividerEdge(back) then
        -- Stand clear of the two restored wall courses, like the
        -- neighbouring glass cabinets.
        z,front=z+1,8
    elseif g.primary==module("mansion").pair then
        z,front=z+1,8
    elseif not (back and not back.void and back.extent and back.extent.n>0) then
        g:at(x,z).artCrop={x,z-1+(last-3)/16,1,2/16}
        if besideDesk(g,x,z) then
            front=module("worktops").wallDeskDepth
        else
            z,front=z+1,8
        end
    end
    -- Continue surplus lid rows on the upright face at native pitch.
    local pitch=Mesh.viewDepth(g)
    local count=math.min(rows or (first==12 and 10 or 8),math.floor(front*pitch))
    local depth,fold=count/pitch,first+count
    local p=P.at(m,g,x,z,x,source)
    p:foldedBox(0,front-depth,16,depth,(40-fold)/Mesh.indoorRise,0,first,fold,40,ink)
    p:foot(8,front-depth/2,16,depth,.55)
end

-- The white lid sits at different heights on large and small cabinets.
-- Find its uninterrupted rows so the controls always stay on the face,
-- including the part originally drawn in the next traversable cell.
function M.console(m,g,x,z)
    local upper,lower=g:at(x,z-1),g:at(x,z+1)
    if not upper or upper.void or upper.coll~=7 or not lower or lower.void then return end
    if lower.coll~=0 and lower.coll~=0x2b then return end
    local obj=g:at(x,z).object
    if obj and obj.root=="control_panel" then
        module("models").draw(m,g,obj)
        return true
    end
    local ts=g.sources[g.primary]
    local a,b=Art.tile(ts,upper.mid),Art.tile(ts,g:mid(x,z))
    if not a or not b then return end
    local t,f,start
    for j=-6,10 do
        local n=0
        for i=2,13 do
            local k=Art.pixel(ts,j<0 and a or b,i,j%16)
            if k>0 and k%256>215 and math.floor(k/256)%256>215 then n=n+1 end
        end
        if n>=10 then start=start or j
        elseif start then
            if j-start>=5 then t,f=start,j;break end
            start=nil
        end
    end
    if not f then
        -- A twin-terminal switch has no lid. The two ceramic columns
        -- cross the wall stripe and the vent continues into the floor.
        local light=Art.pixel(ts,b,3,8)
        local cover=Art.pixel(ts,b,5,8)
        local edgeColor=Art.pixel(ts,b,2,13)
        if light==cover or cover==edgeColor or light==edgeColor or light~=Art.pixel(ts,b,10,8)
            or cover~=Art.pixel(ts,b,12,8) or edgeColor~=Art.pixel(ts,b,10,13)
            or Art.pixel(ts,b,3,7)~=cover then return end
        local p=P.at(m,g,x,z)
        p:foot(8,9,13,12,.54)
        p:case(.17,0,.19,15.83,13.4,14.74,1.04,ink,metal)
        p:front(.41,15.59,.66,9.44,14.78,.46,13,15.08,10.64,1.08)
        p:front(.48,15.52,9.41,13.21,14.79,.5,10,15,3.01)
        p:case(.08,13.06,.02,15.92,13.86,15.06,.92,edge,0xc0cada)
        p:top(.54,15.46,.94,14.22,13.92,.59,3.32,14.82,8.89)
        for _,at in ipairs({3.9,12.1}) do
            p:case(at-1.72,13.89,1.92,at+1.72,21.88,5.48,.46,ink,metal)
            p:box(at-1.13,15.07,5.46,at+1.13,19.65,5.57,0xdd8e53)
            p:front(at-1.23,at+1.23,14.52,21.31,5.6,at-1.24,-3.12,2.52,5.9)
        end
        upper.artCrop={x,z-1,1,.48}
        return true
    end
    M.panel(m,g,x,z,16+t-1,f-t+1)
    return true
end
return M
