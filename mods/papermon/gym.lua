-- Gym and dojo fixtures that cross the boundary between wall and floor.
local _,module=...
local P,G,Mesh=module("parts"),module("geometry"),module("mesh")
local Relief,Mask=module("relief"),module("crystal_mask")
local Gym={}
local ink,shadow,lilac=0x52526b,0x9484b5,0xcebde6
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
-- The machine sits flush against the wall at local Z=0. Both conduits
-- continue inside it so there is no exposed end at the backing plane.
local nose=15.95
local lid=17/rise
local rear=-.8
local white=0xf7f7ff
local cover=G.extrude({{-6,0},{6,0},{5.6,2,"side"},{3,4,"light"},
    {-3,4,"side"},{-5.6,2}},nose-rear)
local dial=G.panel(8,8/rise,.85,3.8,0,3)
-- From the wall socket, turn down at the front then into the right flank.
local pipe=G.sweep({{28,16,rear,2.4},{28,16,8,2.4},{28,15.46,10,2.4},
    {28,14,11.46,2.4},{28,12,12,2.4},{28,9,12,2.4},
    {27.53,7.25,12,2.4},{26.25,5.97,12,2.4},{24.5,5.5,12,2.4},{23,5.5,12,2.4}},12)
local socket=G.lathe({{0,0},{3,0},{3,1.3,"rim"},{2.6,1.7},{0,1.7}},12)
local rib=G.lathe({{0,0},{2.65,0},{2.65,1},{0,1}},12)
local function terminal(p)
    p:foot(12,8,17,11,.62)
    p:box(0,0,0,24,lid-.04,nose-.04,ink)
    for _,x in ipairs({0,18}) do
        p:top(x,x+6,0,nose,lid,x,3,6,12,1.08)
    end
    p:shape(cover,{body=shadow,side=lilac,light=white},{12,lid-.05,(nose+rear)/2})
    -- The face is one vertical plane. Leave the centre under the badge
    -- unprinted so the question mark only appears on its raised disk.
    for _,x in ipairs({0,16}) do
        p:front(x,x+8,14/rise,lid,nose,x,15,8,3,1.12)
    end
    p:box(8,14/rise,nose-.05,16,lid,nose,lilac)
    p:front(0,24,0,14/rise,nose,0,18,24,14,1.12)
    p:shape(dial,{body=shadow,front=G.art(8,10,8,8,21,1.18)},{12,14/rise,nose+.4})
    p:shape(pipe,lilac,{0,0,0})
    p:shape(socket,{body=ink,rim=shadow},{28,16,-.15,pitch=math.pi/2})
    p:shape(socket,{body=ink,rim=shadow},{23.8,5.5,12,roll=-math.pi/2})
    for _,z in ipairs({3,6,9}) do p:shape(rib,shadow,{28,16,z,pitch=math.pi/2}) end
    for _,y in ipairs({9,11}) do p:shape(rib,shadow,{28,y,12}) end
end

local function shutter(p,side)
    local h=14/rise
    local rim,metal=0x7b524a,0x8b8b94
    if side then
        -- The rear half of the orange rail sits on the divider.
        p:box(4,0,16,12,h,47,ink)
        p:box(4,0,4,12,h,16,ink)
        p:top(4,12,4,47,h+.04,4,0,8,33)
        p:front(4,12,0,h,47.04,4,33,8,14)
        for i=0,4 do
            local y=3+i*3.1
            p:box(3.8,y,16,12.2,y+1.6,46.8,metal,1.1)
        end
        p:foot(8,32,8,18,.5)
    else
        for x=0,16,16 do
            p:box(x,0,32-9/depth,x+16,h,31,ink)
            p:top(x,x+16,32-9/depth,31,h+.04,x,8,16,9)
            p:front(x,x+16,0,2/rise,31.04,x,29,16,2)
            p:front(x,x+16,12/rise,h,31.04,x,17,16,2)
            for i=0,3 do
                local y=(4+i*2)/rise
                p:box(x+1,y,31,x+15,y+2/rise,31.55,metal)
                p:front(x+1,x+15,y,y+2/rise,31.59,x+1,25-i*2,14,2)
            end
            p:box(x+.8,2/rise,31,x+15.2,4/rise,31.65,rim)
            p:front(x+1,x+15,2/rise,4/rise,31.7,x+1,27,14,2)
            p:foot(x+8,30,11,7,.46)
        end
    end
end

-- The first 62 rows are a single cream lid. The red end panel spans
-- the last two stamps. Continue its timber courses around both sides,
-- stopping the last board at the back wall.
local function partition(p,art)
    local length,height=art[4]-24,24/rise
    local fold=art[2]+length
    p:top(0,16,0,length,height,0,art[2],16,length,1.05)
    p:front(0,16,0,height,length,0,fold,16,24,1.12)
    for z=length,1,-16 do
        local back=math.max(0,z-16)
        local w=z-back
        p:plane(p:pt(0,height,back),p:pt(0,height,z),p:pt(0,0,z),p:pt(0,0,back),16-w,fold,w,24)
        p:plane(p:pt(16,height,z),p:pt(16,height,back),p:pt(16,0,back),p:pt(16,0,z),0,fold,w,24)
        p:foot(8,(back+z)/2,18,w+3,.42)
    end
end

local function scroll(p)
    local hem,bar=(6+depth)/rise,(22+depth)/rise
    p:box(2,hem,0,14,bar,.96,ink)
    p:front(2,14,hem,bar,1,2,10,12,16,1.12)
    p:foldedBox(1,0,14,1/depth,bar+2/rise,1,7,8,10,ink,nil,bar)
end

-- The flower crosses the skirting onto a walkable board. Keep the
-- whole spray together above a turned blue pot against the wall.
local vase=G.lathe({{0,0,"ink"},{1.6,0,"ink"},{3,1.8,"blue"},{3,3.8,"shade"},
    {1.6,5.6,"ink"},{2,6,"blue"},{2,7,"ink"},{0,7}},10)
local glaze={ink=G.art(5,20,1,1),blue=G.art(7,21,1,1),shade=G.art(8,20,1,1)}
local function flower(p,obj)
    p:foot(8,6,6,5,.55)
    p:shape(vase,glaze,{8,0,6})
    local top=(8+7*depth)/rise
    local mask=Mask.new(obj)
    -- The lower leaf hangs beside the neck. Omit the printed pot.
    local leafEnd={[8]=8,[9]=6,[10]=6,[11]=3}
    Relief.carve(p,{1,8,12,12},{1,top-12/rise,6,13,top,7},function(x,y)
        return x<(leafEnd[y] or mask.w) and Mask.contains(mask,x,y)
    end,0)
end

function Gym.draw(m,g,obj,fill)
    local x,z,key=obj.x,obj.z,obj.key
    local p=P.at(m,g,x,z,obj.left,obj.top)
    if key=="dojo_partition" or key=="dojo_scroll" then
        g.panel[g.key(x,z)],g.panel[g.key(x,z+1)]=0x2c1,0x2c9
        local wall=P.at(m,g,x,z+2,x,z)
        if key=="dojo_partition" then
            fill(x,z+2,1,4,0x2c0)
            partition(wall,obj.art)
        else
            scroll(wall)
        end
    elseif key=="dojo_vase" then
        g.panel[g.key(x,z)]=0x2c9
        fill(x,z+1,1,1,0x2c0)
        flower(P.at(m,g,x,z+1,x,z),obj)
    elseif key=="gym_pillar" then
        -- Only the foot overlaps the walkable strip. Keep both solid
        -- courses available to the wall planner until the fold is known.
        fill(x,z+2,1,1,0x289)
    elseif key=="quiz_machine" then
        if fill then
            local skin=g:mid(x,z-1)==0x2c8 and 0x28b or 0x2a2
            for i=x,x+1 do g.panel[g.key(i,z-1)]=skin end
            fill(x,z,2,1,0x289)
        end
        terminal(p)
    elseif key=="gym_shutter" or key=="gym_side_shutter" then
        local side=key=="gym_side_shutter"
        if fill then
            if side then
                g.panel[g.key(x,z)]=0x2a2
                fill(x,z+1,1,2,0x281)
            else
                fill(x,z,2,2,0x281)
            end
        end
        shutter(p,side)
    end
end

-- The green cloth lies over the cornice, turns around its lip and
-- hangs to a stepped point. Leave the flame on one uninterrupted face.
local function banner(p,height,art)
    local edge=0x5a735a
    local u,v,w,_,hem=unpack(art)
    local l,r=u,u+w
    local y,z=height+.5,1.15
    local fold=z-.6
    local back=fold-4/depth
    local shoulder=y-(1-(z-fold)*depth)/rise
    local function row(i) return shoulder-(i-5)/rise end
    p:box(l,shoulder,back,r,y-.04,fold,edge)
    p:top(l,r,back,fold,y,u,v,w,4,1.08)
    p:plane(p:pt(l,y,fold),p:pt(r,y,fold),p:pt(r,shoulder,z),p:pt(l,shoulder,z),u,4,w,1,1.1)
    local function cloth(t,b,a,c)
        p:box(l+a,row(b),0,l+c,row(t),z-.04,edge)
        p:front(l+a,l+c,row(b),row(t),z,u+a,t,c-a,b-t,1.19)
    end
    cloth(5,hem[1][1],0,w)
    for _,cut in ipairs(hem) do cloth(unpack(cut)) end
end

-- Half-round pilaster. The wall hides the rear of each ring. Project
-- the painted shaft onto the curve and clear the coplanar wall lid.
local function pillar(p,height)
    local bronze,gold,light=0x9c8339,0xd5c56a,0xf6ee94
    local low,high=5/rise,height-5/rise
    p:foot(8,1,7,5,.55)
    p:lathe(8,0,4,5,0,1.5,ink,ink,12)
    p:lathe(8,0,5,5,1.5,low-3,bronze,gold,12,{3,31,10,2,1.12})
    p:lathe(8,0,5,5,low-1.5,1.5,ink,light,12)
    p:lathe(8,0,4,4,low,high-low,ink,ink,12,{4,12,8,15,1.12})
    p:lathe(8,0,4,4.5,high,1.5,ink,ink,12)
    p:lathe(8,0,4.5,5,high+1.5,height-high-1.5+.15,bronze,light,12,{3,5,10,4,1.1})
end

-- Resolve the backing plane after the cornice has chosen its fold.
function Gym.mount(m,g,obj,front,height)
    local x,z=obj.x,obj.z
    local p=P.at(m,g,x,front,x,z)
    if obj.key=="gym_pillar" then
        g.panel[g.key(x,z)]=0x287
        g.panel[g.key(x,z+1)]=0x28f
        pillar(p,height)
        return
    end
    g.panel[g.key(x,z)]=0x283
    if obj.key=="gym_picture" then
        g.panel[g.key(x,z+1)]=0x28b
        p:box(1,9/rise,0,15,23/rise,1.4,ink)
        p:front(1,15,9/rise,23/rise,1.45,1,9,14,14)
    else
        banner(p,height,obj.art)
    end
end
-- A partition is printed across three rows. The cap starts in the last
-- three pixels of the preceding floor or wall. Follow its colour through
-- turns before the generic relief pass can fold each column separately.
local function rails(g)
    local colour=g:pixel(g.primary,0x294,5,5)
    if not colour or colour==0 then return end
    local caps,seen={},{}
    local function green(mid)
        if seen[mid]==nil then
            local count=0
            for i=0,15 do
                if g:pixel(g.primary,mid,i,5)==colour then count=count+1 end
            end
            seen[mid]=count>=8
        end
        return seen[mid]
    end
    for z=g.z0+1,g.z1-1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if c and not c.void and not c.fringe and c.coll==7 and green(c.mid) then
                caps[g.key(x,z)]=true
            end
        end
    end
    local function cap(x,z) return caps[g.key(x,z)] end
    -- A silver duct occupies the middle of a double rail. Require both
    -- edges and the duct motif so an open passage stays open.
    for z=g.z0+1,g.z1-1 do
        for x=g.x0+1,g.x1-1 do
            local id=g:mid(x,z)
            if (id==0x2cc or id==0x2d4) and cap(x-1,z) and cap(x+1,z) then
                caps[g.key(x,z)]=true
            end
        end
    end
    return cap
end

function Gym.walls(m,g,paint,plain)
    if g.primary~="building__rom_082d4d7c" then return end
    local cap=rails(g)
    if not cap then return end
    local height=19/rise
    -- Opposite branches can meet a divider one row apart. Fit each
    -- border independently so the breaks in the outline meet the branch.
    local function border(p,x,start,stop,back,front,u)
        local first,a=start,back
        local function span(last,b)
            if last>first then
                p:top(u,u+8,(a-front)*16,(b-front)*16,height,u,
                    (first-stop)*16-3,8,(last-first)*16,1.05)
            end
            first,a=last,b
        end
        for z=start+1,stop-1 do
            if cap(x,z) and not cap(x,z-1) and not cap(x,z+1) then
                span(z,z+2-1/depth)
                span(z+1,z+2)
            end
        end
        span(stop+1,front)
    end
    local function draw(x,start,stop)
        local key=g.key
        local behind=g:at(x,start-1)
        if not behind or not g:at(x,stop+1) then return end
        local back=start+2-1/depth
        if behind.coll==7 then
            -- The first cap is overprinted on both rows of the back wall.
            g.panel[key(x,start-1)],g.panel[key(x,start)]=0x283,0x28b
            back=start+1
        else
            paint[key(x,start-1)]=plain.base
        end
        local front=stop+2
        local p=P.at(m,g,x,front,x,stop)
        local t=16*(back-front)
        p:box(0,0,t,16,height-.04,-.04,ink)
        if g:mid(x,start)==0x2cc then
            -- The silver ridge starts four pixels above the green trim.
            p:top(0,16,t,0,height,0,(start-stop)*16-7,16,(stop-start+1)*16+4,1.05)
        else
            border(p,x-1,start,stop,back,front,0)
            border(p,x+1,start,stop,back,front,8)
        end
        if g:mid(x,stop)==0x2d4 then
            -- The raised shutter replaces the painted socket in the lip.
            local u,v=g:sampleOr(0x29a,x,stop)
            p=P.at(m,g,x,front,u,v)
        end
        p:front(0,16,16/rise,height,0,0,13,16,3)
        local k=key(x,stop+1)
        local u,v=x,stop+1
        if g.panel[k] then u,v=g:sampleOr(g.panel[k],u,v) end
        P.at(m,g,x,front,u,v):front(0,16,0,16/rise,0,0,0,16,16)
        for z=start,stop+1 do
            if z>start or behind.coll~=7 then paint[key(x,z)]=plain.base end
        end
        g:contact(x+.5,front,1.24,.78,.39)
    end
    for x=g.x0,g.x1 do
        local z=g.z0+1
        while z<g.z1 do
            if cap(x,z) then
                local first=z
                while cap(x,z+1) do z=z+1 end
                draw(x,first,z)
            end
            z=z+1
        end
    end
end

return Gym
