-- Urban guard rails are finer than the two-post garden fences. Their
-- cap runs along tile edges and can turn through a half tile. Follow
-- that stroke to a centre node and connect only mutually open ends.
local _,module=...
local Art,I,P,R=module("art"),module("instances"),module("parts"),module("relief")
local Mesh=module("mesh")
local Banks=module("banks")
local Street={}
local ink,blue,shine=0x424a6b,0x325d96,0x9ccef7
local function bar(ts,t)
    if not t then return end
    if t.railing~=nil then return t.railing end
    local function mark(x,y,s,v)
        local c=Art.pixel(ts,t,x,y)
        return (c==shine or c==0x52a5ce or c==0xefefef) and Art.pixel(ts,t,s,v)==ink
    end
    local l,r,u,d=mark(3,4,3,3),mark(11,4,11,3),mark(7,1,6,1),mark(7,10,6,10)
    if l and Art.pixel(ts,t,3,9)==ink or r and Art.pixel(ts,t,11,9)==ink or
        (u or d) and Art.pixel(ts,t,6,8)==ink then
        t.railing={l,r,u,d}
    else t.railing=false end
    return t.railing
end
local paving={0x2e0,0x2e1,0x2e2,0x2e8,0x2e9,0x2ea,0x2eb,0x2ec,0x2f0,0x2f1,0x2f2,0x2f3,0x2f4,0x2f5}
local function ground(m,g,c,x,z)
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    if not t then return false end
    if not t.paving then
        local score,stock=0,0x2e9
        for _,id in ipairs(paving) do
            local sample=Art.tile(ts,id)
            if sample then
                local votes=0
                for j=0,15 do for i=0,15 do
                    if Art.pixel(ts,sample,i,j)==Art.pixel(ts,t,i,j) then votes=votes+1 end
                end end
                if votes>score then score,stock=votes,id end
            end
        end
        t.paving=stock
    end
    local u,v=g:sampleOr(t.paving,x,z,c.pair)
    m:floor(x,z,1,1,0,u,v)
    return true
end
local function post(m)
    local p=P.at(m,nil,0,0)
    p:case(-1.69,0,-1.69,1.69,.99,1.69,.34,ink,blue)
    p:case(-1.13,.97,-1.17,1.13,11.44,1.17,.23,blue)
    p:front(-1,1,1,10.48,1.19,.08,5.51,1.91,8.35,1.21)
    p:case(-1.26,10.55,-1.27,1.26,11.85,1.27,.33,ink,shine)
end
local function beam(m)
    m:box({-.5,.62,-.51},{.5,.71,.51},blue)
    m:box({-.5,.705,-.52},{.5,.74,.52},shine)
    for _,y in ipairs({.19,.36}) do
        m:box({-.5,y,-.35},{.5,y+.061,.35},ink)
        m:box({-.5,y+.06,-.34},{.5,y+.077,.34},0x7385a9)
    end
end
local function upright(g,x,z,pair)
    local u,v=g:sample(0x30d,pair)
    I.place(g,post,x,0,z,1,1,1,u,v)
    g:contact(x,z,.24,.21,.6)
end
function Street.rail(m,g,x,z,c,t)
    local rule=bar(g.sources[c.pair],t)
    if not rule or not ground(m,g,c,x,z) then return false end
    g.railings=g.railings or {}
    local px,pz=x+.5,z+.73
    g.railings[g.key(x,z)]={px,pz,rule,c.pair,g.lift}
    upright(g,px,pz,c.pair)
    return true
end
function Street.join(g)
    local nodes=g.railings
    if not nodes then return end
    local offsets={-1,1,-g.key(0,1),g.key(0,1)}
    local opposite={2,1,4,3}
    for key,p in pairs(nodes) do
        g.lift=p[5]
        for side=1,4 do
            if p[3][side] then
                local nextNode=nodes[key+offsets[side]]
                local paired=nextNode and nextNode[5]==p[5] and nextNode[3][opposite[side]]
                if not paired or side==2 or side==4 then
                    local d=paired and 1 or .416
                    local dx=(side==2 and d or side==1 and -d or 0)
                    local dz=(side==4 and d or side==3 and -d or 0)
                    local x,z=p[1]+dx/2,p[2]+dz/2
                    I.place(g,beam,x,0,z,dx~=0 and d or .099,1,dz~=0 and d or .099)
                    if not paired then upright(g,p[1]+dx,p[2]+dz,p[4]) end
                end
            end
        end
    end
    g.lift,g.railings=nil,nil
end

-- A sign can straddle two cells, with the cap composited onto a tree,
-- a pavement or a roof. Match the body in the local tileset first. Read
-- the silhouette from an unobstructed copy, the ink from this placement.
local signs=module("streetsigns")
local function kind(c)
    if not c then return end
    local bank=signs[c.pair]
    return bank and bank[c.mid] or signs.outdoor[c.mid]
end

local function freestanding(p,typeId)
    local metal=typeId==2
    if metal then
        for _,x in ipairs({2,11}) do
            p:case(x,0,7.83,x+3,5,10.38,.29,ink)
            p:box(x+.49,.7,10.37,x+2.51,4.24,10.53,0x8997a9)
        end
        -- The two runs in row zero extend behind the cap. The first
        -- continuous dark rim after the highlight starts the face.
        local fold=R.fold(p.g,p.u*16+1,p.v*16,14,1,4) or 4
        local left,right,base,peak=.26,15.74,3.54,17.41
        local back,front=7.06,10.91
        local shoulder=back+(front-back)/fold
        local dx=(right-left)/16
        p:top(left,right,shoulder,front,peak,0,1,16,fold-1,1.07,21)
        p:front(left,right,base,peak,front,0,fold,16,13-fold,1.15,21)

        -- Close the stepped outline, keeping the lettering on the front.
        local function wall(x,z,X,Z)
            p.m:solid(p:pt(x,peak,z),p:pt(X,peak,Z),p:pt(X,base,Z),p:pt(x,base,z),ink,nil,true)
        end
        wall(left,shoulder,left,front)
        wall(right,front,right,shoulder)
        local last=left
        for _,u in ipairs({2,10}) do
            local l,r=left+u*dx,left+(u+4)*dx
            p:top(l,r,back,shoulder,peak,u,0,4,1,1.07,21)
            wall(l,shoulder,last,shoulder)
            wall(l,back,l,shoulder)
            wall(r,back,l,back)
            wall(r,shoulder,r,back)
            p.m:solid(p:pt(l,base,shoulder),p:pt(r,base,shoulder),p:pt(r,base,back),p:pt(l,base,back),ink,nil,true)
            last=r
        end
        wall(right,shoulder,last,shoulder)
        p.m:solid(p:pt(left,base,front),p:pt(right,base,front),p:pt(right,base,shoulder),p:pt(left,base,shoulder),ink,nil,true)
    else
        p:box(6.51,0,8.13,9.49,10.02,10.75,0x695047)
        p:box(7.06,.37,10.74,7.89,5.87,10.91,0x986252)
        -- The centre tab and inset rear corners belong to the horizontal
        -- cap. Read the rim across the board, clear of the side outlines.
        local fold=R.fold(p.g,p.u*16+2,p.v*16,12,2,5) or 4
        local left,right,base,peak=.92,15.08,5.22,17.97
        local back,front=7.38,11.16
        local dx,dz=(right-left)/14,(front-back)/fold
        local step=base+(peak-base)/(12-fold)
        local function wall(x,z,X,Z,y,Y)
            p.m:solid(p:pt(x,Y,z),p:pt(X,Y,Z),p:pt(X,y,Z),p:pt(x,y,z),0x695047,nil,true)
        end
        -- Each strip starts at its first painted cap row and ends at
        -- its last face row. Close only the exposed parts of each step.
        local function strip(a,b,first,stop)
            local l,r=left+a*dx,left+b*dx
            local z=back+first*dz
            local y=stop==11 and step or base
            p:top(l,r,z,front,peak,1+a,first,b-a,fold-first,1.07,21)
            p:front(l,r,y,peak,front,1+a,fold,b-a,stop-fold,1.15,21)
            wall(r,z,l,z,y,peak)
            p:top(l,r,front,z,y,1+a,stop-1,b-a,1,.85,21)
        end
        strip(0,1,2,11)
        strip(1,6,1,12)
        strip(6,8,0,12)
        strip(8,13,1,12)
        strip(13,14,2,11)
        for _,side in ipairs({1,-1}) do
            local function edge(i,z,Z,y,Y)
                local x=left+(side==1 and i or 14-i)*dx
                if side==-1 then z,Z=Z,z end
                wall(x,z,x,Z,y,Y)
            end
            edge(0,back+2*dz,front,step,peak)
            edge(1,back+dz,back+2*dz,base,peak)
            edge(1,back+2*dz,front,base,step)
            edge(6,back,back+dz,base,peak)
        end
    end
    p:foot(8,9.42,metal and 11.3 or 8.5,6.5,.57)
end

-- The roof occupies eight projected rows. The last four enamel strips
-- meet the stepped seam on the door, inside the two columns of dark ink.
local G=module("geometry")
local rise,depth=Mesh.indoorRise,Mesh.outdoorDepth
local rear,roll=2.4,1/depth
local front=rear+8/depth
local function mailHeight(row) return 24-(row-18)/rise end
local base=mailHeight(28)
local function barrel(length)
    return G.extrude({
        {-6,base},{6,base,"wall"},{6,mailHeight(22)},{5,mailHeight(20),"right"},
        {4,mailHeight(19),"pale"},{2,24,"white"},{-2,24,"pale"},
        {-4,mailHeight(19),"left"},{-5,mailHeight(20)},{-6,mailHeight(22),"wall"}
    },length)
end
local back=G.cached(function() return barrel(roll) end)
local shell=G.cached(function() return barrel(front-rear-roll) end)
local backPaint={body=ink,back=0x94a4b4,front=false}
local roofPaint={body=ink,back=false,front=false,wall=0x94a4b4,
    left=G.art(3,14,1,4),right=G.art(12,14,1,4),pale=G.art(4,14,2,4),white=G.art(6,14,4,4)}
-- Close the front in three parts. The brow ends exactly at the door,
-- with the side strokes continuing all the way to the lower fold.
local brow=G.cached(function()
    local s=G.new()
    local y=mailHeight(20)
    s:cap({{-5,y,0},{5,y,0},{4,mailHeight(19),0},{2,24,0},{-2,24,0},{-4,mailHeight(19),0}},
        {0,mailHeight(19),0},{1,0,0},{0,1,0},10,2/rise,false)
    for _,side in ipairs({-1,1}) do
        local a,b=5*side,6*side
        if side<0 then a,b=b,a end
        s:face({a,base,0},{b,base,0},{b,side<0 and y or mailHeight(22),0},
            {a,side<0 and mailHeight(22) or y,0},"edge")
    end
    return s
end)
local browPaint={body=G.art(3,18,10,2,21,1.12),edge=ink}
local door=G.cached(function()
    return G.cutBox(10,8/rise,1.25,{{3,6/rise,4,1/rise,.95}})
end)
local doorPaint={body=false,front=G.art(3,20,10,8,21,1.12),reveal=ink,inset=0x303955}
local function mailbox(p)
    p:case(6.1,0,6.08,9.9,base,9.92,.52,ink)
    p:box(7,.65,9.8,9,base-.82,10.06,0x94a4b4)
    p:case(4,base-.85,4,12,base,11.55,.65,ink)
    p:shape(back(),backPaint,{8,0,rear+roll/2})
    p:shape(shell(),roofPaint,{8,0,(rear+roll+front)/2})
    p:shape(brow(),browPaint,{8,0,front})
    p:shape(door(),doorPaint,{8,base,front-.625})
    -- The pale fold is below the four-pixel slot. Set both it and the
    -- plate slightly proud of their matching rows on the door.
    p:box(5,mailHeight(23),front-.1,11,mailHeight(22),front+.34,0xcddeee,1.12)
    p:box(5,mailHeight(26),front-.1,11,mailHeight(24),front+.38,0xf6f6ff,1.12)
end

-- The white band turns over the arch. Its three painted rows measure
-- depth; only the remaining fifteen rows belong to the upright face.
local gymDepth=3/depth
local gymPaint={body=ink,back=0x94a4b4,front=G.art(0,12,15,15,21,1.15)}
local gymBoard=G.cached(function()
    -- Trace the shoulders through the centre of each pixel step.
    -- Each sloping strip reads its own opaque rows, never the scenery.
    local outline={{0,0},{15,0}}
    local crown={{15,15.4,14},{14,12.8,12},{13,11.4,11},{12,10.4,10},{10,9,9},
        {5,9,10},{3,10.4,11},{2,11.4,12},{1,12.8,14},{0,15.4}}
    for i,edge in ipairs(crown) do
        local x,row,first=unpack(edge)
        outline[#outline+1]={x,(24-row)/rise,first and i}
        if first then gymPaint[i]=G.art(x,first,crown[i+1][1]-x,3,21,1.04) end
    end
    return G.extrude(outline,gymDepth)
end)
local function gymSign(p)
    local y=3.54
    p:shape(gymBoard(),gymPaint,{.5,y,10.6-gymDepth/2})
    for _,x in ipairs({2,11.35}) do
        p:box(x,0,7.19,x+1.79,y,9.81,ink)
        p:box(x+.28,.5,9.81,x+1.5,y,9.98,0xb6c1cb)
    end
end

local function service(p,typeId,ts)
    local mail=typeId==0x169
    local cap=Art.tile(ts,typeId-8)
    if not cap then return end
    if mail then
        mailbox(p)
    else
        gymSign(p)
    end
    p:foot(8,8,mail and 10 or 12,mail and 8 or 6,.63)
    return true
end

local function substrate(m,g,x,z,c)
    local id=c.mid
    if c.pair=="general__rom_082d4b9c" and id>=0x280 then return ground(m,g,c,x,z) end
    local floor
    if id==2 then floor=Art.underfoot(g,x,z,c.pair)
    elseif id==0x327 and c.pair=="general__rom_082d4b3c" then floor=0x342 end
    Art.ground(m,g,x,z,floor,1,c.pair)
    return true
end

-- Lattice supports are drawn across two vertical tiles. Require a
-- compatible upper half, preserve the holes between the steel braces
-- and sample the strip above the footing for the front of the plinth.
local trusses={
    [0x350]={0x351,10,1},[0x353]={0x354,10,5},
    [0x2de]={0x2ed,2,1},[0x357]={0x354,2,5}
}
local red={[0xce524a]=true,[0xffce8c]=true,[0xad2129]=true}
local function truss(m,g,x,z,c)
    if c.pair~="general__rom_082d4b0c" then return false end
    local q=trusses[c.mid]
    if q and g:mid(x,z+1)==q[1] then
        local p=P.at(m,g,x,z+1,x,z)
        local _,t,l=unpack(q)
        p:foot(l+5,9,13,11,.59)
        p:case(l-.68,0,3,l+10.68,4.28,13,.7,ink,0xcedeef)
        p:front(l,l+10,.48,4.16,13.07,l,t+20,10,5,1.08)
        R.volume(p,{0,t,16,20},{0,4.16,5.63,16,25.17,11.06},function(color) return red[color] end)
        p:box(0,24.3,5.48,16,25.44,11.22,0x7b323a)
        p:top(0,16,5.44,11.29,25.48,1,t+1,14,1,1.09)
        if not Banks.underlay(m,g,x,z,c) then Art.ground(m,g,x,z,t==10 and 0x7c or nil,nil,c.pair) end
    else
        local above=trusses[g:mid(x,z-1)]
        if (above and c.mid==above[1]) or c.mid==0x352 and g:mid(x,z-1)==0x351
            or c.mid==0x355 and g:mid(x,z-1)==0x354 then
            Art.ground(m,g,x,z)
        else return false end
    end
    return true
end
function Street.sign(m,g,x,z,c,support)
    local id=c.mid
    if id<0x280 and id~=2 and id~=3 and id~=0x160 and id~=0x161 and id~=0x168 and id~=0x169 then return false end
    if id>=0x280 and not support and truss(m,g,x,z,c) then return true end
    local t=kind(c)
    if t==2 or t==3 then
        freestanding(P.at(m,g,x,z,nil,nil,support),t)
        if support then return true end
    elseif t then
        if z<=g.z0 or not service(P.at(m,g,x,z,x,z-1),t,g.sources[c.pair]) then return false end
    else
        local below=g:at(x,z+1)
        local bottom=kind(below)
        if not bottom or bottom<0x168 or c.pair~=below.pair then return false end
        local ts=g.sources[c.pair]
        local ref,top=Art.tile(ts,bottom-8),Art.tile(ts,id)
        if not ref or not top then return false end
        for i=4,10 do
            if Art.pixel(ts,ref,i,15)~=Art.pixel(ts,top,i,15) then return false end
        end
    end
    return substrate(m,g,x,z,c)
end
return Street
