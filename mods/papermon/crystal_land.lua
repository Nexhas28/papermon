-- Outdoor Crystal maps. Each tileset names its own tiles, because the same
-- byte is a tree in one and a brick in the next. Anything unnamed stays on
-- the ground exactly as it was painted.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local Grid,Route=module("crystal_grid"),module("route")
local Shores,Facades=module("crystal_shores"),module("crystal_facades")
local Land={voidHeight=-58}
local rise,slope=Mesh.indoorRise,Mesh.indoorDepth
local floor,min,max=math.floor,math.min,math.max

local function set(...)
    local s={}
    for _,id in ipairs({...}) do s[id]=true end
    return s
end
local none={}
-- ground  open floor, the only source for the patch under a raised object
-- lawn    the part of it that belongs under trees
-- dirt    the top of a rock mass, raised where nobody can walk
-- rim     the rock face around a mass, or a loose ledge or bank
-- The tan roof tiles (54/72 and Modern's 50/70) are also used along
-- the Magnet Train line. Only tile 60 forms a Johto cliff top.
local johto={
    ground=set(5,6),lawn=set(5),grass=set(4),flower=3,dirt=set(60),height=12,
    rim=set(43,44,45,59,61,75,76,77,92,93),mouth=set(70,71,86,87),bed=76,
    fir={30,set(46,19)},cut=19,sign=78,rail={90,89},stake=74
}
local sets={
    TILESET_JOHTO=johto,
    TILESET_JOHTO_MODERN={
        ground=set(0,5,6,47),lawn=set(5),grass=set(4),flower=3,dirt=set(60),height=12,
        rim=set(41,42,43,44,45,59,61,71,72,75,76,77,92,93),mouth=set(34,39,40,69),bed=76,
        fir={30,set(19,46)},sign=78,rail={90,89},stake=74
    },
    TILESET_BATTLE_TOWER_OUTSIDE={
        ground=set(5,6,47),lawn=set(5),grass=none,dirt=set(60),height=12,
        rim=set(43,44,45,59,61,75,76,77),mouth=none,bed=76,fir={30,set(19,46)},sign=78,rail={90,89}
    },
    TILESET_KANTO={
        ground=set(4,35,44,48,57,91),lawn=set(44),grass=set(82),flower=3,dirt=set(17),height=16,
        rim=set(1,2,19,30,36,39,51,52,53,54,55,84),mouth=set(72,73,88,89),face=55,
        bush=64,cut=45,board={70,71,86,87},bollard=42,post={14,85},track=set(16,32,33)
    },
    TILESET_PARK={
        ground=set(0,1,2,6,22),lawn=set(1),grass=set(4),long=set(58,59,74,75),flower=3,
        dirt=none,rim=none,mouth=none,height=0,oak=12,sign=69,kerb=21,plank=set(5,27,43,51,52,53,54,67,83),hoop={35,37},
        bench=7,bin=90,statue=76,planter=55
    },
    TILESET_FOREST={
        ground=set(5),lawn=set(5),grass=none,flower=3,dirt=none,height=0,
        rim=set(9,11,25,27,41,42,43),mouth=none,oak=12,sapling=38,cut=40,board={1,6,21,22},shrine=16
    },
    TILESET_PORT={
        ground=set(49),lawn=none,grass=none,dirt=none,rim=none,mouth=none,height=14,hull=true,pile=1
    },
    TILESET_TOWER={
        ground=set(2),lawn=none,grass=none,dirt=none,rim=none,mouth=none,height=0,
        tiles=set(6,22,36,37,52,53),void=set(1),beam=set(80,81,82,83)
    }
}

function Land.borderHeight(tileset,block)
    local T=sets[tileset]
    if not T or not block then return end
    for i=1,16 do if not T.dirt[block[i]] then return end end
    return T.height
end

local circleCache={}
local function unitCircle(segments)
    local c=circleCache[segments]
    if not c then
        local sin,cos={},{}
        local step=2*math.pi/segments
        for k=1,segments do
            local a=step*k
            sin[k],cos[k]=math.sin(a),math.cos(a)
        end
        c={sin=sin,cos=cos}
        circleCache[segments]=c
    end
    return c
end

-- A ball, drum or trunk turned around a vertical axis. Points take their
-- colour from the row and column where they appear in the drawing.
local function turned(p,art,cx,cz,rings,squash,segments,light)
    local u,v,w,h,foot=art[1],art[2],art[3],art[4],art[5]
    local r0=rings[1][2]*squash
    if not foot then
        -- Put the furthest visible point on the first row of the drawing.
        foot=0
        for _,ring in ipairs(rings) do foot=max(foot,.5+ring[1]*rise+(r0+ring[2]*squash)*slope) end
    end
    local region={p.u+u/16,p.v+v/16,p.u+(u+w)/16,p.v+(v+h)/16}
    local function point(y,x,z)
        local s=max(.5,min(w-.5,w/2+x))
        local t=max(.5,min(h-.5,foot-y*rise-(r0-z)*slope))
        return {p:pt(cx+x,y,cz+z),p.u+(u+s)/16,p.v+(v+t)/16}
    end
    local trig=unitCircle(segments)
    local sinT,cosT=trig.sin,trig.cos
    local last
    for i=1,#rings do
        local ring=rings[i]
        local ry,rr,rs=ring[1],ring[2],ring[2]*squash
        local points={}
        for k=1,segments do
            points[k]=point(ry,rr*sinT[k],rs*cosT[k])
        end
        if last then p.m:artBand(points,last,(ring[3] or 1)*(light or 1),region) end
        last=points
        if i==#rings then
            local top=point(ry+(ring[4] or 0),0,0)
            for k=1,segments do
                local a,b=points[k],points[k%segments+1]
                p.m:tri(top[1],b[1],a[1],top[2],top[3],b[2],b[3],a[2],a[3],light or 1,nil,nil,region)
            end
        end
    end
end

-- A closed box whose lid and front take consecutive rows of one drawing.
local function block(p,x,X,y,Y,z,Z,u,v,w,lid,face)
    p:top(x,X,z,Z,Y,u,v,w,lid,1)
    p:front(x,X,y,Y,Z,u,v+lid,w,face,1)
    p:plane(p:pt(x,Y,z),p:pt(x,Y,Z),p:pt(x,y,Z),p:pt(x,y,z),u,v,1,lid+face,.82)
    p:plane(p:pt(X,Y,Z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(X,y,Z),u+w-1,v,1,lid+face,.78)
end

local props={}
-- Round Kanto trees stand a cell apart, on one trunkless ball of leaves.
function props.bush(p,_,segments)
    turned(p,{0,0,16,16},8,8.5,{{0,5},{3,7.2,.72},{8,7.9,.9},{13,6.4,1.05},{16.5,3.2,1.12,1}},.95,segments)
end
-- The broad park and forest trees cover two by two cells.
function props.oak(p,_,segments)
    turned(p,{9,17,14,14,14},16,27,{{0,6.5},{3,4.2,.85},{12,3.4,.8},{25,3.4,.6}},.55,8)
    turned(p,{0,0,32,17},16,25,{{22,11,.62},{25,15,.8},{30,15.6,.95},{35,12.5,1.08},{38.5,7,1.14,1}},.6,segments)
end
Land.props={bush=props.bush,oak=props.oak}

function props.shrub(p)
    turned(p,{4,8,8,8,8},8,10,{{0,2.2},{6,1.6,.8}},1,6)
    for i=0,1 do
        turned(p,{i*7,0,9,9},4.5+7*i,9,{{5,1.5},{7,4.2,.75},{10,4.4,.95},{13,2.4,1.1,1}},.9,8)
    end
end
function props.bollard(p)
    turned(p,{0,0,16,16},8,8.5,{{0,6.6},{7,6.6,.95},{8.4,5.8,1.05}},1,12)
end
function props.pile(p)
    turned(p,{0,0,16,15},8,8.5,{{Shores.low,6.4},{9,6.4,.92},{12,4.8,1},{13,2,1.08,.4}},.95,12)
end
function props.post(p,_,_,u)
    turned(p,{u+1,2,6,13},u+4,11,{{0,2.8},{12,2.8,.95},{14.5,1.4,1.05,.3}},1,6)
end
-- A board on two short feet, in front of a thin shadowed back.
function props.board(p)
    local y,Y=4,18
    for _,x in ipairs({2,11}) do block(p,x,x+3,0,y,8,9.5,x,12,3,1,2) end
    block(p,0,16,y,Y,7,9.5,0,1,16,1,10)
end
function props.sign(p) Route.fixtures.sign(p) end
function props.sapling(p) Route.fixtures.sapling(p) end
function props.fir(p,_,segments,tall) Route.fixtures.tree(p,tall,segments) end
function props.shrine(p)
    module("catalogue_objects_b").place(p.m,"ilex_shrine",p.x,p.z,slope/rise)
end

-- A backrest, a deep seat and the shaded legs, over two cells.
function props.bench(p)
    Facades.fold(p,{0,0,32,21},{{0,-9},{7,-8},{16,0},{21,0}},{front=17,depth=10,open=true})
end
function props.bin(p)
    turned(p,{1,0,13,14},7.5,8,{{0,4.2},{9,5.4,.95},{10,5.6,1.05}},.95,10)
end
function props.statue(p)
    turned(p,{0,8,24,8},12,10,{{0,10},{3,10,.9},{4,8,1}},.8,12)
    turned(p,{4,0,16,11},12,9,{{4,3},{7,6.5,.85},{11,7,1},{15,5,1.08},{17,2,1.12,.4}},.8,12)
end
function props.planter(p,o)
    local h=o.h*8
    Facades.fold(p,{0,0,o.w*8,h},{{0,-(h-8)/slope},{h-8,0},{h,0}},{front=h,depth=(h-8)/slope})
end

-- Johto rails stand on turned posts, one to each tile. `across` runs west
-- to east. The other kind is drawn end on.
local function rail(p,u,v)
    local z=v+13
    block(p,u+1,u+6,0,20,z-2,z+1,u+1,v,5,1,13)
    block(p,u,u+8,12,15.5,z-1.5,z,u,v+3,8,1,2)
end
local function stake(p,u,v)
    block(p,u+2.5,u+6,0,19,v+2,v+5,u+3,v,3,2,5)
    block(p,u+3.2,u+5.3,12,15.5,v,v+8,u+3,v,2,6,2)
end

local function pyramid(p,u,v,y)
    -- Fold a blossom around its centre. Its corners stay on its live tile.
    local a,b,c,d=p:pt(u,0,v),p:pt(u+8,0,v),p:pt(u+8,0,v+8),p:pt(u,0,v+8)
    local o=p:pt(u+4,y,v+4)
    local l,t=p.u+u/16,p.v+v/16
    local r,e,x,z=l+.5,t+.5,l+.25,t+.25
    local box={l,t,r,e}
    p.m:tri(a,b,o,l,t,r,t,x,z,.96,nil,nil,box)
    p.m:tri(b,c,o,r,t,r,e,x,z,.94,nil,nil,box)
    p.m:tri(c,d,o,r,e,l,e,x,z,1.05,nil,nil,box)
    p.m:tri(d,a,o,l,e,l,t,x,z,1,nil,nil,box)
end
-- Long grass bends in two tufts per tile, higher than the short kind.
local function tuft(p,u,v)
    p:top(u,u+8,v,v+8,0,u,v,8,8,1)
    for i=0,1 do
        local a=u+4*i
        local k,b=a+2,a+4
        local y=4+(p.x*3+p.z*5+i)%3*.5
        p:plane(p:pt(a,0,v+1),p:pt(k,y,v+3),p:pt(k,y,v+7),p:pt(a,0,v+8),a,v,2,8,1)
        p:plane(p:pt(k,y,v+3),p:pt(b,0,v+1),p:pt(b,0,v+8),p:pt(k,y,v+7),k,v,2,8,.94)
        p.m:tri(p:pt(k,y,v+7),p:pt(b,0,v+8),p:pt(a,0,v+8),
            p.u+k/16,p.v+(v+3)/16,p.u+b/16,p.v+(v+8)/16,p.u+a/16,p.v+(v+8)/16,1.04)
    end
end

-- Mark cells that can be reached from an entrance, person or sign. The top
-- of a cliff often has floor collision although no path leads onto it.
local steps={{1,0},{-1,0},{0,1},{0,-1}}
local function reach(f,dirt)
    local g=f.g
    local seen,queue={},{}
    local function open(c) return c and (c.walkable or c.water or c.warp or c.ledge) end
    local function bare(c)
        for i=1,4 do if dirt[c.tiles[i]] then return true end end
        return false
    end
    local function push(x,z)
        local c=g:cell(x,z)
        if open(c) and not seen[z*g.w+x] then
            seen[z*g.w+x]=true
            queue[#queue+1]=c
        end
    end
    local def=g.def or none
    for _,list in ipairs({def.warps or none,def.objects or none,def.coordEvents or none}) do
        for _,e in ipairs(list) do if e.x and e.y then push(e.x,e.y) end end
    end
    for _,e in ipairs(def.bgEvents or none) do
        if e.x and e.y then for _,d in ipairs(steps) do push(e.x+d[1],e.y+d[2]) end end
    end
    -- Paths also enter from joined maps, but never across bare rock.
    local gw,gh=g.w,g.h
    for x=0,gw-1 do
        local c=g:cell(x,0)
        if c and not bare(c) then push(x,0) end
        c=g:cell(x,gh-1)
        if c and not bare(c) then push(x,gh-1) end
    end
    for z=0,gh-1 do
        local c=g:cell(0,z)
        if c and not bare(c) then push(0,z) end
        c=g:cell(gw-1,z)
        if c and not bare(c) then push(gw-1,z) end
    end
    local i=1
    while queue[i] do
        local c=queue[i]
        i=i+1
        for _,d in ipairs(steps) do
            local o=g:cell(c.x+d[1],c.z+d[2])
            if c.caveExit and d[2]~=1 then o=nil end
            -- 0xb2 closes the north side of a cell, 0xb0 and 0xb1 its sides.
            local wall=d[2]==1 and o and o.coll==0xb2 or d[2]==-1 and c.coll==0xb2
                or d[1]==1 and (c.coll==0xb0 or o and o.coll==0xb1)
                or d[1]==-1 and (c.coll==0xb1 or o and o.coll==0xb0)
            if o and not wall then push(o.x,o.z) end
        end
    end
    return seen
end

-- Heights on the corners between tiles, in pixels. A corner is raised when
-- rock surrounds it, so each rim tile slopes down to the ground outside.
local function relief(f,T,taken)
    local g=f.g
    local W=f.w+1
    local high,rim,heights={},{},{}
    local seen=T.hull and none or reach(f,T.dirt)
    for z=0,f.h-1 do
        for x=0,f.w-1 do
            local i=z*f.w+x
            local t=f.tiles[i]
            local c=f.cell(x,z)
            if not taken[i] and c then
                if T.hull then
                    if not c.walkable and not c.warp and not Shores.kind(f,x,z) and not T.ground[t] then high[i]=true end
                else
                    if T.dirt[t] and not c.warp and not c.water and not seen[floor(z/2)*g.w+floor(x/2)] then high[i]=true end
                    rim[i]=T.rim[t] or T.mouth[t]
                end
            end
        end
    end
    -- A summit people walk on stays level with the solid corners around it.
    local level={}
    for i,t in pairs(f.tiles) do
        local cell=floor(i/f.w/2)*g.w+floor(i%f.w/2)
        if T.dirt[t] and seen[cell] and not taken[i] then level[#level+1]=i end
    end
    local head=1
    while level[head] do
        local i=level[head]
        head=head+1
        for _,d in ipairs(steps) do
            local x,z=i%f.w+d[1],floor(i/f.w)+d[2]
            local k=z*f.w+x
            if x>=0 and z>=0 and x<f.w and z<f.h and high[k] and not T.hull then
                high[k]=nil
                level[#level+1]=k
            end
        end
    end
    local function around(x,z)
        local rock,any=true,false
        for j=z-1,z do
            for i=x-1,x do
                if i>=0 and j>=0 and i<f.w and j<f.h then
                    local k=j*f.w+i
                    if high[k] then any=true elseif not rim[k] or f.cell(i,j).water then rock=false end
                end
            end
        end
        return rock,any
    end
    for z=0,f.h do
        for x=0,f.w do
            local rock,any=around(x,z)
            if rock and any then heights[z*W+x]=T.height end
        end
    end
    -- Both regions have two-tile slopes. A pair of rims between two high
    -- shelves stays level instead of cutting a trench into the summit.
    local half={}
    for z=0,f.h do
        for x=0,f.w do
            local k=z*W+x
            if not heights[k] and around(x,z) then
                if x>0 and x<f.w and heights[k-1] and heights[k+1]
                    or z>0 and z<f.h and heights[k-W] and heights[k+W] then
                    half[k]=T.height
                else
                    for j=max(0,z-1),min(f.h,z+1) do
                        for i=max(0,x-1),min(f.w,x+1) do
                            if heights[j*W+i] then half[k]=T.height*.55 end
                        end
                    end
                end
            end
        end
    end
    for k,y in pairs(half) do heights[k]=y end
    local function corners(x,z)
        return heights[z*W+x] or 0,heights[z*W+x+1] or 0,heights[(z+1)*W+x+1] or 0,heights[(z+1)*W+x] or 0
    end
    return corners,high,rim
end

local function slab(p,u,v,size,a,b,c,d,rough)
    local A,B,C,D=p:pt(u,a,v),p:pt(u+size,b,v),p:pt(u+size,c,v+size),p:pt(u,d,v+size)
    if a+c==b+d and (not rough or a==b and b==c) then return p:plane(A,B,C,D,u,v,size,size,1) end
    -- Rock faces bulge between their corners.
    local l,t=p.u+u/16,p.v+v/16
    local r,e=l+size/16,t+size/16
    local x,z=(l+r)/2,(t+e)/2
    local y=(a+b+c+d)/4
    if rough then y=min(max(a,b,c,d),y+1.2+(p.x*5+p.z*3+u/8+v/4)%3*.6) end
    local o=p:pt(u+size/2,y,v+size/2)
    local box={l,t,r,e}
    p.m:tri(A,B,o,l,t,r,t,x,z,1,nil,nil,box)
    p.m:tri(B,C,o,r,t,r,e,x,z,1,nil,nil,box)
    p.m:tri(C,D,o,r,e,l,e,x,z,1,nil,nil,box)
    p.m:tri(D,A,o,l,e,l,t,x,z,1,nil,nil,box)
end

-- Close a vertical section in the order its top edge faces outwards.
-- A slope terminating at ground has just one nondegenerate triangle.
local function closeEdge(m,x,z,X,Z,a,b,u,v,light)
    local A,B={x,a/16,z},{X,b/16,Z}
    local C,D={X,0,Z},{x,0,z}
    local U,V=u+.5,v+.5
    local box={u,v,U,V}
    if b>0 then m:tri(A,B,C,u,v,U,v,U,V,light,nil,nil,box) end
    if a>0 then m:tri(A,C,D,u,v,U,V,u,V,light,nil,nil,box) end
end

-- Find the closest open floor for every cell, so a patch under an object
-- continues whatever surrounds it. A map without lawn simply never offers any.
local function donors(f,taken,under,only)
    local g=f.g
    local gw,gh,fw=g.w,g.h,f.w
    local from,qx,qz={}, {}, {}
    if not next(only) then return from end
    local partial
    local tail=0
    local function scan(strict)
        for z=0,gh-1 do
            local row=z*gw
            local trow=z*2*fw
            for x=0,gw-1 do
                local c=f.cells[row+x]
                local i=trow+x*2
                local clean=c and not c.warp and not c.water and not taken[i] and (not strict or c.walkable and c.coll==0)
                if clean then
                    local t=c.tiles
                    if only[t[1]] and only[t[2]] and only[t[3]] and only[t[4]]
                        and not (under[i] or under[i+1] or under[i+fw] or under[i+fw+1]) then
                        from[row+x]={x,z,t[1]==t[2] and t[1]==t[3] and t[1]==t[4] and t[1]}
                        tail=tail+1
                        qx[tail],qz[tail]=x,z
                    elseif strict and not partial then
                        for k=0,3 do
                            local u,v=k%2,floor(k/2)
                            if only[t[k+1]] and not under[i+v*fw+u] then
                                partial={x+u/2,z+v/2}
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    scan(true)
    if tail==0 and not partial then scan(false) end
    local i=1
    while i<=tail do
        local x,z=qx[i],qz[i]
        i=i+1
        local src=from[z*gw+x]
        for s=1,4 do
            local d=steps[s]
            local a,b=x+d[1],z+d[2]
            if a>=0 and b>=0 and a<gw and b<gh then
                local k=b*gw+a
                if not from[k] then
                    from[k]=src
                    tail=tail+1
                    qx[tail],qz[tail]=a,b
                end
            end
        end
    end
    return from,partial
end

-- A sign on the edge of a path often has several equally close patches.
-- Prefer the material touching most sides. Only actual floor cells vote.
local function surrounding(g,open,x,z)
    local best=open[z*g.w+x]
    if not best then return end
    local votes,n={},1
    for _,step in ipairs(steps) do
        local u,v=x+step[1],z+step[2]
        local d=open[v*g.w+u]
        if d and d[1]==u and d[2]==v and d[3] then
            local k=d[3]
            votes[k]=(votes[k] or 0)+1
            if votes[k]>n then best,n=d,votes[k] end
        end
    end
    return best
end

-- Which way a one-way ledge drops, from the hop cells beside the stone.
function Land.drop(f,x,z)
    local here=Grid.hop(f.cell(x,z))
    if here then return here end
    local T=sets[f.g.tileset]
    if not T or not T.rim[f.tile(x,z)] then return end
    -- Collision is in 16px cells. Both 8px halves of the obstacle share
    -- one takeoff cell, even when its other side is also a legal jump.
    for _,d in ipairs(steps) do
        local hop=Grid.hop(f.cell(x-2*d[1],z-2*d[2]))
        if hop and hop[1]*d[1]+hop[2]*d[2]==1 then return d end
    end
end
-- Retain a wedge of earth behind the stones on the upper side of a ledge.
local function wedge(p,u,v,hop)
    local y=2.4
    if hop[2]~=0 then
        local z=hop[2]>0 and v or v+8
        local Z=v+4
        if hop[2]>0 then p:plane(p:pt(u,0,z),p:pt(u+8,0,z),p:pt(u+8,y,Z),p:pt(u,y,Z),u,v,8,4,1)
        else p:plane(p:pt(u,y,Z),p:pt(u+8,y,Z),p:pt(u+8,0,z),p:pt(u,0,z),u,v+4,8,4,1) end
    else
        local x=hop[1]>0 and u or u+8
        if hop[1]>0 then p:plane(p:pt(x,0,v),p:pt(u+4,y,v),p:pt(u+4,y,v+8),p:pt(x,0,v+8),u,v,4,8,1)
        else p:plane(p:pt(u+4,y,v),p:pt(x,0,v),p:pt(x,0,v+8),p:pt(u+4,y,v+8),u+4,v,4,8,1) end
    end
end

-- Recognise every raised object. Claims are per tile, as park furniture
-- and fences ignore the sixteen-pixel grid.
local function survey(f,T,taken)
    local items,under={},{}
    local tile=f.tile
    local function claim(x,z,w,h)
        for j=z,z+h-1 do
            for i=x,x+w-1 do
                local k=j*f.w+i
                if i<0 or j<0 or i>=f.w or j>=f.h or taken[k] or under[k] then return false end
            end
        end
        for j=z,z+h-1 do
            for i=x,x+w-1 do under[j*f.w+i]=true end
        end
        return true
    end
    local function add(kind,x,z,w,h,extra)
        if claim(x,z,w,h) then items[#items+1]={kind=kind,x=x,z=z,w=w,h=h,extra=extra,foot=math.ceil((z+h)/2)*16} end
    end
    local function match(x,z,ids)
        return tile(x,z)==ids[1] and tile(x+1,z)==ids[2] and tile(x,z+1)==ids[3] and tile(x+1,z+1)==ids[4]
    end
    for z=0,f.h-1 do
        for x=0,f.w-1 do
            local t=tile(x,z)
            local even=x%2==0 and z%2==0
            local c=f.cell(x,z)
            if taken[z*f.w+x] or under[z*f.w+x] then t=nil end
            if t and even then
                if T.cut==t and (c.coll==0x12 or c.coll==0x1a) then
                    add(T==johto and "sapling" or "shrub",x,z,2,2)
                elseif T.fir and t==T.fir[1] and tile(x+1,z)==31 then
                    if T.fir[2][tile(x,z+2)] and T.fir[2][tile(x,z+1)] then add("fir",x,z,2,4,true)
                    elseif tile(x,z+1)==62 then add("fir",x,z,2,2) end
                elseif t==T.sapling then add("fir",x,z,2,2)
                elseif t==T.bush and tile(x+1,z)==65 then add("bush",x,z,2,2)
                elseif t==T.oak and tile(x+3,z+3)==63 then add("oak",x,z,4,4)
                elseif t==T.sign then add("sign",x,z,2,2)
                elseif T.board and match(x,z,T.board) then add("board",x,z,2,2)
                elseif t==T.bollard then add("bollard",x,z,2,2)
                elseif t==T.shrine and tile(x+1,z)==18 then add("shrine",x,z,2,3)
                end
            end
            if t and not under[z*f.w+x] then
                if T.rail and t==T.rail[1] and (tile(x,z+1)==T.rail[2] or T.stake and tile(x,z+1)==T.stake) then
                    add("rail",x,z,1,2)
                elseif t==T.stake then add("stake",x,z,1,1)
                elseif T.post and t==T.post[1] and tile(x,z+1)==T.post[2] then add("post",x,z,1,2)
                elseif t==T.bench and tile(x+3,z)==10 then add("bench",x,z,4,3)
                elseif t==T.bin and tile(x+1,z)==91 then add("bin",x,z,2,2)
                elseif t==T.statue and tile(x+2,z)==78 then add("statue",x,z,3,2)
                elseif t==T.planter then
                    local w,h=1,1
                    while tile(x+w,z)==56 do w=w+1 end
                    while tile(x,z+h)==71 do h=h+1 end
                    if tile(x+w,z)==57 and tile(x,z+h)==87 then add("planter",x,z,w+1,h+1) end
                end
            end
        end
    end
    return items,under
end

local function edging(p,T,t,u,v)
    -- Shallow edging that people walk beside or across.
    if T.track and T.track[t] then
        if t==16 then block(p,u+2,u+7,0,2,v,v+8,u+2,v,5,8,0)
        elseif t==32 then block(p,u,u+8,0,2,v+2,v+7,u,v+2,8,4,1)
        else
            local q=Parts.at(p.m,nil,p.x+u/16,p.z+v/16,p.u+u/16,p.v+v/16)
            turned(q,{0,0,8,8},4,4.5,{{0,3.8},{4,3.8,.9},{5,2.8,1.05}},1,8)
        end
    elseif t==T.kerb then block(p,u,u+8,0,4,v,v+8,u,v,8,7,1)
    elseif T.plank and T.plank[t] then block(p,u,u+8,0,5,v,v+7,u,v+1,8,4,3)
    elseif T.hoop and t==T.hoop[1] then
        -- Half a bent iron hoop. The next tile carries the other half.
        block(p,u+2,u+3,0,8,v+5,v+6,u+2,v+4,1,1,3)
        block(p,u+2,u+8,8,9,v+5,v+6,u+4,v,4,1,1)
    elseif T.hoop and t==T.hoop[1]+1 then
        block(p,u+5,u+6,0,8,v+5,v+6,u+3,v+4,1,1,3)
        block(p,u,u+6,8,9,v+5,v+6,u,v,3,1,1)
    elseif T.hoop and (t==T.hoop[2] or t==T.hoop[2]+1) then block(p,u,u+8,0,5,v,v+4,u,v+1,8,2,2) end
end

-- The pagoda roof falls away on both sides of the ridge walk.
local function pitch(f,T)
    local left,right=f.w,-1
    for i,t in pairs(f.tiles) do
        if T.ground[t] or T.beam[t] then
            left,right=min(left,i%f.w),max(right,i%f.w+1)
        end
    end
    return function(x)
        local d=max(0,left-x,x-right)
        return right<0 and 0 or -min(d,12)*4.5
    end
end

local function detail(items)
    -- Keep a wood within the same vertex budget as a few garden trees.
    local n=0
    for _,o in ipairs(items) do
        if o.kind=="fir" or o.kind=="bush" or o.kind=="oak" then n=n+1 end
    end
    if n<=90 then return 24,14 elseif n<=180 then return 16,12 elseif n<=300 then return 12,10 end
    return 8,8
end

local function identity(px) return px end
function Land.build(g,matches)
    local T=sets[g.tileset] or {ground=none,lawn=none,grass=none,dirt=none,rim=none,mouth=none,height=0}
    local image=g.image or {getDimensions=function() return g.w*16,g.h*16 end}
    local base,front=Mesh.new(image),Mesh.new(image)
    local f=Shores.field(g)
    local W=f.w
    local taken,rows={},{}
    local places=Facades.place(f,matches)
    for _,o in ipairs(places) do
        for z=o.z*2,(o.z+o.h)*2-1 do
            for x=o.x*2,(o.x+o.w)*2-1 do taken[z*W+x]=true end
        end
    end
    local items,under=survey(f,T,taken)
    local spots={}
    for _,o in ipairs(items) do
        local soft=o.kind=="rail" or o.kind=="post" or o.kind=="stake"
        if soft or o.kind=="sign" or o.kind=="board" then
            spots[#spots+1]={o.x*8,(o.x+o.w)*8,(o.z+o.h)*8,soft}
        end
    end
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            -- Doors in other buildings count as well as open mats.
            if c.warp then spots[#spots+1]={x*16,x*16+16,z*16+16} end
        end
    end
    local corners,high,rim=relief(f,T,taken)
    for i in pairs(high) do
        local x,z=i%W*8,floor(i/W)*8
        spots[#spots+1]={x,x+8,z+8,true}
    end
    Facades.clear(places,spots)
    local open,floorTile=donors(f,taken,under,T.ground)
    local lawn,lawnTile=donors(f,taken,under,T.lawn)
    local function queue(foot,tag,a,b,c,d,e,q,r,s,t)
        local row=rows[foot]
        if not row then row={n=0}; rows[foot]=row end
        local n=row.n
        row[n+1]=tag;row[n+2]=a;row[n+3]=b;row[n+4]=c;row[n+5]=d
        row[n+6]=e;row[n+7]=q;row[n+8]=r;row[n+9]=s;row[n+10]=t
        row.n=n+10
    end

    -- Sample dry rock rather than the waterline or the pixels of a doorway.
    local stone,face
    if next(T.dirt) then
        local wall=T.bed or T.face
        for i=0,W*f.h-1 do
            local x,z=i%W,floor(i/W)
            local t=f.tiles[i]
            if not taken[i] and (t==wall or T.dirt[t]) then
                local dry=not f.cell(x,z).water
                if dry and (not face or t==wall and f.tiles[face]~=wall) then face=i end
                if t==T.bed and x%2==0 and f.tiles[i+1]==t and not taken[i+1] then
                    if dry or not stone then stone={x/2+.25,z/2} end
                    if dry then break end
                end
            end
        end
    end
    local fall=T.tiles and pitch(f,T)
    local drawn=Shores.build(base,f,taken)

    -- Patch the floor under an object with open ground, at full light. The
    -- shadow painted at the foot of the object goes, and the sun casts
    -- another. Trees prefer lawn, where there is any.
    local wooded={}
    for _,o in ipairs(items) do
        if o.kind=="fir" or o.kind=="bush" or o.kind=="oak" or o.kind=="shrub" or o.kind=="sapling" then
            for z=o.z,o.z+o.h-1 do
                for x=o.x,o.x+o.w-1 do wooded[z*W+x]=o end
            end
        end
    end
    local function patch(p,x,z,size)
        local i=z*W+x
        local cx,cz=floor(x/2),floor(z/2)
        local k=cz*g.w+cx
        local u,v=x%2*8,z%2*8
        local o=wooded[i]
        local d=o and lawn[k]
        local tile=o and lawnTile
        if not d and not tile and o and (o.kind=="fir" or o.kind=="bush") then
            -- With no lawn to borrow, spread the green at the corner of the tree.
            return p:top(u,u+size,v,v+size,0,(o.x/2-p.u)*16+.5,(o.z/2-p.v)*16+.5,0,0,1)
        end
        if not d and not tile then
            -- A dry ledge or fence can occupy just half a cell. Continue
            -- the exposed strip of its own floor before borrowing another.
            if size==8 and not f.cells[k].water then
                for j=0,3 do
                    local a,b=cx*2+j%2,cz*2+floor(j/2)
                    local idx=b*W+a
                    if T.ground[f.tiles[idx]] and not under[idx] and not taken[idx] then
                        return p:top(u,u+8,v,v+8,0,(a/2-p.u)*16,(b/2-p.v)*16,8,8,1)
                    end
                end
            end
            d,tile=surrounding(g,open,cx,cz),floorTile
        end
        if d then p:top(u,u+size,v,v+size,0,(d[1]-p.u)*16+u,(d[2]-p.v)*16+v,size,size,1)
        elseif tile then
            for b=v,v+size-8,8 do
                for a=u,u+size-8,8 do p:top(a,a+8,b,b+8,0,(tile[1]-p.u)*16,(tile[2]-p.v)*16,8,8,1) end
            end
        else p:top(u,u+size,v,v+size,0,u,v,size,size,1) end
    end

    local sk={}
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            local plain,buried,mass=true,true,true
            for j=0,1 do
                for i=0,1 do
                    local tx,tz=x*2+i,z*2+j
                    local k=tz*W+tx
                    local t=f.tiles[k]
                    local covered=taken[k] or under[k]
                    if not covered then buried=false end
                    local kind=Shores.kind(f,tx,tz)
                    sk[j*2+i+1]=kind
                    if covered or T.grass[t] or T.long and T.long[t] or t==T.flower or rim[k] or high[k]
                        or T.kerb==t or T.plank and T.plank[t] or T.track and T.track[t] or T.hoop
                        or T.void and (T.void[t] or T.tiles[t] or T.beam[t])
                        or kind and kind~="deck" then plain=false end
                    if mass then
                        local a,b,q,d=corners(tx,tz)
                        if not (high[k] and a==T.height and b==a and q==a and d==a) then mass=false end
                    end
                end
            end
            if plain then Parts.at(base,nil,x,z):top(0,16,0,16,0,0,0,16,16,1)
            elseif buried then patch(Parts.at(base,nil,x,z),x*2,z*2,16)
            elseif mass then
                queue((z+1)*16,1,x,z)
            else
                local p=Parts.at(base,nil,x,z)
                for j=0,1 do
                    for i=0,1 do
                        local tx,tz=x*2+i,z*2+j
                        local k=tz*W+tx
                        local t,u,v=f.tiles[k],i*8,j*8
                        local kind=sk[j*2+i+1]
                        if taken[k] or under[k] then patch(p,tx,tz,8)
                        elseif kind and kind~="deck" then
                            if kind=="pile" and t==T.pile and i==0 and j==0 then
                                queue((z+1)*16,2,x,z)
                            end
                        elseif high[k] or rim[k] then
                            local a,b,q,d=corners(tx,tz)
                            if a+b+q+d>0 or high[k] then
                                local rock=rim[k] and not T.mouth[t] and not high[k]
                                -- A cave mouth stays behind whoever stands in it.
                                if c.warp or T.mouth[t] then slab(p,u,v,8,a,b,q,d,false)
                                else
                                    queue((z+1)*16,3,x,z,u,v,a,b,q,d,rock)
                                end
                            elseif T.mouth[t] then p:top(u,u+8,v,v+8,0,u,v,8,8,1)
                            else
                                local hop=Land.drop(f,tx,tz)
                                patch(p,tx,tz,8)
                                Route.fixtures.ledge(p,u,v,stone,true)
                                if hop then wedge(p,u,v,hop) end
                            end
                        elseif T.grass[t] then Route.fixtures.grass(p,u,v,1)
                        elseif T.long and T.long[t] then tuft(p,u,v)
                        elseif t==T.flower then pyramid(p,u,v,2.2)
                        elseif T.void and T.void[t] then
                            p:top(u,u+8,v,v+8,Land.voidHeight,u,v,8,8,1)
                        elseif T.tiles and T.tiles[t] then
                            local a,b=fall(tx),fall(tx+1)
                            p:plane(p:pt(u,a,v),p:pt(u+8,b,v),p:pt(u+8,b,v+8),p:pt(u,a,v+8),u,v,8,8,1)
                        elseif T.beam and T.beam[t] then block(p,u,u+8,0,4,v,v+8,u,v,8,7,1)
                        else
                            p:top(u,u+8,v,v+8,0,u,v,8,8,1)
                            edging(p,T,t,u,v)
                        end
                    end
                end
            end
        end
    end

    -- A connected cliff may share a tile ID with an entirely flat path.
    -- Seal our own relief on every side, independent of the current fill.
    -- Shores owns the remaining step from ground to water.
    if not T.hull and next(high) then
        local function seal(x,z,X,Z,a,b,light)
            if a+b==0 then return end
            local foot=(floor(min(z,Z,f.h-1)/2)+1)*16
            queue(foot,4,x/2,z/2,X/2,Z/2,a,b,face%W/2,floor(face/W)/2,light)
        end
        for x=0,f.w-1 do
            local a,b=corners(x,0)
            seal(x+1,0,x,0,b,a,.78)
            local _,_,c,d=corners(x,f.h-1)
            seal(x,f.h,x+1,f.h,d,c,.9)
        end
        for z=0,f.h-1 do
            local a,_,_,d=corners(0,z)
            seal(0,z,0,z+1,a,d,.82)
            local _,b,c=corners(f.w-1,z)
            seal(f.w,z+1,f.w,z,c,b,.8)
        end
    end

    local firs,rounds=detail(items)
    for i=1,#items do
        local o=items[i]
        queue(o.foot,5,o)
    end
    for i=1,#places do
        local o=places[i]
        queue((o.z+o.h)*16+(o.over or 0),6,o)
    end

    local feet,ranges={},{}
    for foot in pairs(rows) do feet[#feet+1]=foot end
    table.sort(feet)
    for fi=1,#feet do
        local foot=feet[fi]
        local row=rows[foot]
        for i=1,row.n,10 do
            local tag=row[i]
            if tag==1 then
                Parts.at(front,nil,row[i+1],row[i+2]):top(0,16,0,16,T.height,0,0,16,16,1)
            elseif tag==2 then
                props.pile(Parts.at(front,nil,row[i+1],row[i+2]))
            elseif tag==3 then
                slab(Parts.at(front,nil,row[i+1],row[i+2]),row[i+3],row[i+4],8,row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
            elseif tag==4 then
                closeEdge(front,row[i+1],row[i+2],row[i+3],row[i+4],row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
            elseif tag==5 then
                local o=row[i+1]
                local p=Parts.at(front,nil,o.x/2,o.z/2)
                if o.kind=="rail" then rail(p,0,0)
                elseif o.kind=="stake" then stake(p,0,0)
                elseif o.kind=="post" then props.post(p,o,8,0)
                else props[o.kind](p,o,o.kind=="fir" and firs or rounds,o.extra) end
            else
                local o=row[i+1]
                Facades.draw(Parts.at(front,nil,o.x,o.z),o)
            end
        end
        local stop=#front.indices
        if stop>(ranges[#ranges] and ranges[#ranges].endIndex or 0) then
            ranges[#ranges+1]={footPx=foot,endIndex=stop}
        end
    end
    return {base=base,front=front,ranges=ranges,ground=identity,lift=Shores.lift(f),camera="follow",
        -- The shrine cavern is drawn with town tiles, under cave light.
        edge=g.id=="DRAGONS_DEN_B1F" and "cave" or "outdoor",
        buildings=places,items=items,shores=drawn}
end
return Land
