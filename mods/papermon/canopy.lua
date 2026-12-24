-- Tree crowns are solids with overlapping tiers of leaf clusters. Their
-- upper, middle and under-canopy colours all come from the corresponding
-- bands of the native tree. The same geometry casts the moving shadow.
local _,module=...
local I,Art=module("instances"),module("art")
local C={}
local Water=module("water")
local sin,cos,pi=math.sin,math.cos,math.pi
local function hash(x,z) return (sin(x*63.123+z*98.1)*42313.74)%1 end
function C.branch(m,x,y,z,X,Y,Z,r,R,n,color)
    local A,B={x,y,z+r},{X,Y,Z+R}
    for i=1,n do
        local a=i*2*pi/n
        local s,c=sin(a),cos(a)
        local d,e={x+s*r,y,z+c*r},{X+s*R,Y,Z+c*R}
        m:solid(B,e,d,A,color,.93+.1*cos(3*a))
        A,B=d,e
    end
end

local function trunk(m,phase,spread)
    C.branch(m,0,0,0,.03,.35,.01,.257,.152,8,0x684039)
    C.branch(m,.03,.35,.01,-.02,1.79,-.025,.152,.113,8,0x755144)
    for i=0,4 do
        local a=phase+i*1.257
        local s,c=sin(a),cos(a)
        C.branch(m,.31*s,0,.31*c,.114*s,.29,.114*c,.083,.061,5,0x76513f)
        if spread then
            C.branch(m,0,.49,0,.53*s,1.51,.53*c,.107,.081,5,0x6a483d)
        end
    end
end
local evergreen,broad,park,formal,compact=1,2,3,4,5
-- A closed shell under the leaves prevents sky or grass showing through
-- at grazing angles. The same ring is reused by its upper and lower tier.
local function shell(m,levels,n,phase)
    local prev
    for _,level in ipairs(levels) do
        local r,y,light,jitter=unpack(level)
        local loop={}
        for i=0,n-1 do
            local a=(i/n-.25)*2*pi
            local b=r*(1+.047*sin(3*a+phase)+.028*cos(5*a+phase))
            loop[i]={b*sin(a),y+(jitter or 0)*sin(4*a+phase),b*cos(a)*.95}
        end
        if prev then
            for i=0,n-1 do
                local j=(i+1)%n
                if r==0 then
                    m:tri(prev[i],prev[j],loop[0],0,0,0,0,0,0,light,nil,1)
                elseif prev[i][1]==0 and prev[i][3]==0 then
                    m:tri(prev[0],loop[j],loop[i],0,0,0,0,0,0,light,nil,1)
                else
                    m:quad(prev[i],prev[j],loop[j],loop[i],0,0,0,0,light,nil,1)
                end
            end
        end
        prev=loop
    end
end

local pineLevels={
    {0,3.54},{.408,3.17,1.04,.04},{.557,2.77,.97,.07},
    {.72,2.34,1.01,.087},{.863,1.90,.95,.083},
    {.976,1.49,.98,.12},{.90,1.02,.89,.12},
    {.66,.79,.83,.09},{0,.753,.67}
}
local broadLevels={
    {0,3.38},{.48,3.09,1.04,.068},{.647,2.68,1.01,.09},
    {.856,2.28,1,.10},{1.01,1.78,.98,.093},{.92,1.305,.86,.12},
    {.63,1.06,.83,.11},{0,.965,.73}
}
local function whorl(m,phase,count,r,y,w,h,light)
    local function face(a,b,c,l)
        m:tri(a,b,c,0,0,0,0,0,0,light*l,nil,1)
    end
    for i=1,count do
        local a=phase+i*2*pi/count
        local dx,dz=sin(a),cos(a)
        local H=y+.096*cos(i*2.7+phase)
        local R=r*(.961+.068*sin(i*1.51+phase))
        local function pt(depth,side,height)
            return {R*depth*dx+w*side*dz,H+h*height,(R*depth*dz-w*side*dx)*.95}
        end
        local root,tip=pt(.435,0,.88),pt(.96,.025,-.55)
        local l,r1=pt(.81,-.93,.079),pt(.81,.93,.079)
        local crest=pt(.92,0,.415)
        local ll,rr=pt(.995,-.63,-.225),pt(.995,.63,-.225)
        local peak=pt(1.095,0,-.074)
        face(root,crest,l,1.03)
        face(root,r1,crest,1.01)
        face(l,crest,peak,1.02)
        face(crest,r1,peak,.98)
        face(l,peak,ll,.94)
        face(peak,r1,rr,.96)
        face(ll,peak,tip,.87)
        face(peak,rr,tip,.89)
        local under=pt(.65,0,-.23)
        face(tip,rr,under,.65)
        face(ll,tip,under,.69)
    end
end

local function grown(boughs,phase)
    return function(m)
        local wide=boughs==broad or boughs==park
        m.canopy=true
        trunk(m,phase,wide)
        local initial=#m.vertices
        shell(m,wide and broadLevels or pineLevels,12,phase)
        if boughs==compact then
            whorl(m,phase+.42,8,1.025,1.36,.456,.56,1.01)
            whorl(m,phase+.02,8,.954,1.95,.416,.66,1.04)
            whorl(m,phase+.74,7,.844,2.5,.394,.57,1.08)
        elseif wide then
            whorl(m,phase+.1,9,1,1.5,.429,.83,.95)
            whorl(m,phase+.4,8,.95,2.04,.491,.86,.99)
            whorl(m,phase+.9,7,.69,2.62,.421,.84,1.02)
        else
            whorl(m,phase+.08,9,1.016,1.31,.398,.76,1.02)
            whorl(m,phase+.44,8,.954,1.78,.41,.76,1)
            whorl(m,phase+.12,7,.81,2.26,.381,.73,1.01)
            whorl(m,phase+.76,6,.581,2.776,.315,.687,.97)
        end
        -- Blend the surface normal with the crown's envelope. Retain the
        -- ridges without alternating black and bright triangles.
        for i=initial+1,#m.vertices do
            local p=m.vertices[i]
            -- Continuous source-space UVs across the boughs keep individual
            -- pixels square on the front ridges and aligned at each seam.
            -- Leave the relief, parallax and shadows to the actual mesh.
            local x,y,z=p[1],p[2],p[3]
            local h=.773*y-.633*z
            local u,v
            if boughs==compact then
                -- Short topiary shares a tile with the next crown. Its
                -- leaves occupy only the central sixteen source rows.
                v=math.min(15.15,math.max(.81,1.05+5.52*(2.69-h)))
                local range=math.min(6.39,.68+v*.93)
                u=8+math.max(-range,math.min(range,6.11*x+.15*sin(v*.46+phase)))
            elseif boughs==formal then
                v=math.min(24.68,math.max(1.37,1.3+8.41*(2.76-h)))
                local range=math.min(7.23,1.09+v*.63)
                u=8+math.max(-range,math.min(range,6.91*x+.34*sin(v*.46+phase)))
            elseif boughs==evergreen then
                v=math.min(35.5,math.max(6,5.25+11.15*(2.76-h)))
                local range=math.max(2,math.min(14,(v-4)*.79))
                u=16+math.max(-range,math.min(range,14*x+.59*sin(v*.46+phase)))
            elseif boughs==broad then
                v=math.min(30.8,math.max(.6,1+12.88*(2.69-h)))
                local range=math.min(20.8,12+v*.85)
                u=24+math.max(-range,math.min(range,20.86*x+.79*cos(.5*v+phase)))
            else
                v=math.min(21,math.max(1.3,1+8.64*(2.61-h)))
                local range=20-math.max(0,v-17)*2.22
                u=24+math.max(-range,math.min(range,20.18*x+1.52*cos(phase)))
            end
            p[4],p[5]=u/16,v/16
            p[13],p[14],p[15],p[16]=0,0,wide and 3 or 2,wide and 2 or 3
            if boughs==formal then p[15],p[16]=1,25/16 end
            if boughs==compact then p[9],p[15],p[16]=0,1,1 end
            local nx,ny,nz=p[6],p[7],p[8]
            if nx*p[1]+nz*p[3]+ny*(p[2]-1.5)<-.1 then nx,ny,nz=-nx,-ny,-nz end
            local a,b,c=.47*nx+p[1],.54*ny+.24+(p[2]-1.64)*.47,.47*nz+p[3]
            local len=math.max(1e-6,math.sqrt(a*a+b*b+c*c))
            p[6],p[7],p[8]=a/len,b/len,c/len
        end
    end
end

local pines={grown(evergreen,.1),grown(evergreen,2.8),grown(evergreen,4.32)}
C.pine=pines[1]
local broadLeaf={grown(broad,.1),grown(broad,1.86),grown(broad,3.81)}
local acacia={grown(park,.7),grown(park,3.1)}
local copse={{0x288,0x289,0x28a},{0x2a0,0x2a1,0x2a2}}
local savanna={{0x31d,0x31e,0x31f},{0x305,0x306,0x307}}
-- Cache full crown depth. For a low bank only the part of each triangle
-- below its crest needs clearance, so branches can project over the rock.
local reaches,prototypes={},{}
local function reach(g,build,crest)
    if not crest and reaches[build] then return reaches[build] end
    local m=prototypes[build]
    if not m then
        m=module("mesh").new(g.texture)
        build(m)
        prototypes[build]=m
    end
    local far=0
    if not crest then
        for _,v in ipairs(m.vertices) do far=math.max(far,v[3]) end
        reaches[build]=far
    else
        for i=1,#m.indices,3 do
            for j=0,2 do
                local a,b=m.vertices[m.indices[i+j]],m.vertices[m.indices[i+(j+1)%3]]
                if a[2]<=crest then far=math.max(far,a[3]) end
                if (a[2]<=crest)~=(b[2]<=crest) then
                    far=math.max(far,a[3]+(b[3]-a[3])*(crest-a[2])/(b[2]-a[2]))
                end
            end
        end
    end
    return far
end
local function place(g,x,z,size,height,pair,forest,swatch,edge,rise)
    local sx,sz=x+(g.originX or 0),z+(g.originZ or 0)
    local n=hash(sx,sz)
    local s=size*(.957+.074*n)
    local h=height*(.936+.135*hash(sz,sx))
    local u,v=g:swatch(0,0)
    if swatch then
        local a,b=g:motif(pair,swatch)
        if a then u,v=a,b else forest=pines end
    end
    local offset=(n-.5)*.084
    local build=forest[1+math.floor(n*#forest)]
    local depth=s
    if edge then
        -- Keep the centre on its row until shortening the boughs would
        -- flatten the tree. Retain the usual variation at the original root.
        local radius=reach(g,build,rise and rise/h)
        local extent=radius*s
        edge=edge-.01
        if z+extent>edge then
            local ratio=math.max(.68,(edge-z)/extent)
            depth=s*ratio
            z=edge-extent*ratio
        end
    end
    g:contact(x,z,1.41*s,1.34*depth,.84)
    I.place(g,build,x+offset,0,z,s,h,depth,u,v,.953+.077*hash(sx+31,sz-9))
end

-- The one-cell avenue tree can be painted across three wall courses.
-- Its source origin is the tip of the crown, not the metatile boundary.
local topiary=grown(formal,.12)
function C.topiary(g,x,z,u,v)
    I.place(g,topiary,x,0,z,.477,.645,.458,u,v,1.04)
    g:contact(x,z,.81,.74,.72)
end

local clipped={grown(compact,.4),grown(compact,2.7)}
function C.compact(g,x,z)
    local n=hash(x,z)
    I.place(g,clipped[1+math.floor(n*2)],x+.5,0,z+.49,.452,.40+.025*n,.441,x,z-.5,1.18)
    g:contact(x+.5,z+.49,.78,.72,.72)
end

-- A forest entrance occupies both halves of a two-cell warp.
-- Its top and side panels include the branches of the trees on
-- either side. Match the complete arch before removing the stamp.
function C.passage(g,x,z,c)
    if c.beh~=0x64 or c.void or g:behavior(x+1,z)~=c.beh then return end
    local pivot=c.mid
    if g:mid(x+1,z)~=pivot+1 or x<=g.x0 or x+2>g.x1 or z-2<g.z0 then return end
    for j=-2,-1 do for i=-1,2 do
        if g:mid(x+i,z+j)~=pivot+8*j+i then return end
    end end
    for j=-2,0 do for i=-1,2 do
        local cell=g:at(x+i,z+j)
        if cell.pair~=c.pair or cell.void then return end
    end end
    -- The trees rooted to the west belong to the previous column.
    -- The arch supplies the middle crown and the eastern column.
    for j=-2,0 do for i=-1,2 do
        g:at(x+i,z+j).passage=true
    end end
    for _,q in ipairs({{1,-1.79},{3,-1.59},{3,.41}}) do
        place(g,x+q[1],z+q[2],1.024,1,c.pair,pines)
    end
    for i=0,1 do
        local t=g:at(x+i,z)
        t.groveGate=true
        g:contact(x+i+.5,z+.02,1.34,1.84,.77)
    end
end

-- At a point of land the upper crown occupies a row of open water.
-- Decouple the two surfaces and leave enough space for both shoulders.
function C.cape(g,x,z,c)
    if c.pair~="general__rom_082d507c" or c.mid~=0x35b then return end
    for j=0,2 do for i=0,2 do
        local first=j==0 and 0x35b or j==1 and 0x360 or 0x363
        if g:mid(x+i,z+j)~=first+i then return end
    end end
    for i=0,2 do g:at(x+i,z).seaCanopy=true end
    for j=1,2 do
        g:at(x+1,z+j).unpaint=true
        for i=0,2,2 do g:at(x+i,z+j).buttress=true end
    end
    place(g,x+1.5,z+2.227,.889,1.05,c.pair,pines)
end
local Flora=module("fieldflora")
-- A visible root can still have a roof in its other half. Check both
-- panels and the next row, which the outer branches can reach.
-- A gatehouse can be wider at the front. Its outer columns start at the
-- shoulder, not at the back wall of the narrow section.
local function roofEdge(g,x,z)
    local edge
    for j=z,z+1 do for i=x,x+1 do
        local b=g.building[g.key(i,j)]
        if b and b.rear then
            local back,rear=b.back,b.rear
            if back and (i<back.x or i>=back.x+back.w) then rear=rear+back.d end
            edge=math.min(edge or math.huge,rear)
        end
    end end
    return edge
end

function C.covered(g,x,z,c)
    if not Flora.coveredPine(g,x,z,c) then return end
    local edge,low=roofEdge(g,x,z+1),nil
    for i=x,x+1 do
        local base=g:at(i,z+1)
        if module("masonry").wall(base) then
            edge=math.min(edge or math.huge,z+1)
        elseif base.bankEdges then
            local rise=base.bankBase+(base.bankRise or base.lowBank or g.bankHeight)-(g.lift or 0)
            if rise>0 then low=math.max(low or 0,rise) end
        end
    end
    place(g,x+1,z+1+.41,1.024,1,c.pair,pines,nil,edge or low and z+1,not edge and low)
end
function C.draw(m,g,x,z,c)
    local pair,id=c.pair,c.mid
    if c.seaCanopy then
        return Water.tile(m,g,x,z,c,0x273)
    elseif c.passage then
        Art.ground(m,g,x,z,nil,c.groveGate and .90 or 1)
    elseif Flora.isPine(id) then
        local bank=c.void and Water.verge(m,g,x,z,c)
        local composite=(id==0xfa or id==0xfb) and Water.pineSurface(g:at(x,z-1))
        if not bank then Art.ground(m,g,x,z,composite and 0x133 or nil,nil,pair) end
        if c.submerged then return true end
        if Flora.roots[id] and (not c.void or Flora.isPine(g:mid(x+1,z))) then
            place(g,x+1,z+.41,1.024,1,pair,pines,nil,roofEdge(g,x,z))
        elseif id==28 or id==30 then C.covered(g,x,z,c)
        elseif id==35 then place(g,x+.5,z+.51,.68,.71,pair,pines) end
    elseif Flora.inForest(pair,id) then
        if Flora.grove(id) then
            Art.ground(m,g,x,z)
            if id==0x291 or id==0x2a1 then place(g,x+.5,z+.935,1.445,1.17,pair,broadLeaf,copse) end
        elseif id==0x281 or id==0x286 then
            local u,v=g:swatch(id==0x286 and 3 or 0,3)
            m:floor(x,z,1,1,0,u,v)
        else return false end
    elseif Flora.safari(pair,id) then
        Art.ground(m,g,x,z)
        if id==0x306 or id==0x2f6 or id==0x321 then place(g,x+.5,z+.81,1.43,.88,pair,acacia,savanna) end
    else return false end
    return true
end
return C
