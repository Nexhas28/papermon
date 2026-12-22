local _,module=...
local Art,C,I=module("art"),module("contour"),module("instances")
local Water=module("water")
local Strata,archway=module("strata"),module("archway")
local Outcrops=module("outcrops")
local Banks=module("banks")
local L={plan=Outcrops.plan}
local function hedge(g,x,z)
    local id=g:mid(x,z)
    return id>=0x13d and id<=0x13f or id>=0x145 and id<=0x147 or
        id>=0x14d and id<=0x14f or id==0x157
end
local function ledge(g,x,z)
    local t=g:at(x,z)
    if not t then return false end
    if t.mid==0x6f then
        local west,south=g:at(x-1,z),g:at(x,z+1)
        return west and west.beh==0x3b and south and (south.beh==0x39 or south.mid==0x8d)
    end
    return t.returnLip or t.beh==0x3b or t.beh==0x38 or t.beh==0x39 or
        t.mid==0x8d or t.mid==0x8e or t.mid==0x9d or t.mid==0x9e
end
-- A rock shelf can occupy only the lower half of a shore tile. Its
-- crest still joins the adjoining dry cliff, even on a different bank.
local marine={[0x10f]=true,[0x117]=true,[0x11f]=true}
local function shore(id) return marine[id] or id>=0x214 and id<=0x216 end
local ridges={}
for _,range in ipairs({{0x68,0x6d},{0x70,0x73},{0x75,0x75},{0x78,0x7d},
        {0x80,0x82},{0x88,0x88},{0x8a,0x8a},{0x90,0x90},{0x92,0x92},
        {0x98,0x9a},{0xa0,0xa2},{0xa8,0xaa},{0xb2,0xb6},{0xba,0xbb},{0x1f1,0x1f6}}) do
    for mid=range[1],range[2] do ridges[mid]=true end
end
function L.barrier(pair,id,behavior,ts)
    return ridges[id] or shore(id) or Strata.profile(pair,id) or Water.wet(behavior)
        or Water.channelWave(ts,id,behavior) or Outcrops.stamp(ts,id)
end
local function ridge(g,x,z)
    local cell=g:at(x,z)
    if not cell then return false end
    if cell.buttress or cell.rockFill then return true end
    local id=cell.mid
    if id==0x2b7 then return g:at(x,z).pair=="general__rom_082d4b84" end
    return (ridges[id] or shore(id)) and (id==0xa9 or g:blocked(x,z))
end
-- Some layouts use the ordinary collision value inside a solid bank.
-- Only inherit stone for a whole, enclosed patch of plain crest artwork.
-- An open neighbour, stair, landing or unknown patch edge vetoes the fill.
local function closeCrest(g,x,z)
    local checkpoint=g.checkpoint
    local queue={}
    local enclosed,stone=true,false
    local function visit(i,j)
        local c=g:at(i,j)
        if not c then enclosed=false;return end
        if g:blocked(i,j) then
            if ridges[c.mid] and not c.void then stone=true end
        elseif c.mid~=0x71 or c.plate or c.deck or c.steps or c.apron or c.beh~=0 then
            enclosed=false
        elseif not c.crestSeen then
            c.crestSeen=true
            queue[#queue+1]={i,j,c}
        end
    end
    visit(x,z)
    local n=1
    while n<=#queue do
        if checkpoint and n%256==0 then checkpoint(g) end
        local i,j=unpack(queue[n])
        visit(i-1,j);visit(i+1,j);visit(i,j-1);visit(i,j+1)
        n=n+1
    end
    if enclosed and stone then
        for _,q in ipairs(queue) do q[3].rockFill=true end
    end
end

-- The second set of edge stamps describes a shelf within a cliff.
-- Require a lower bank on the exposed side. The same edge against
-- grass or water can be the only face of the entire formation.
local back={[0x6b]=true,[0x6c]=true,[0x6d]=true}
local front={[0x7b]=true,[0x7c]=true,[0x7d]=true}
local left={[0x6b]=true,[0x73]=true,[0x7b]=true}
local right={[0x6d]=true,[0x75]=true,[0x7d]=true}
-- Each inside corner continues exactly two edges, even when a
-- different level runs along the opposite side of the same tile.
local turns={[0xb2]={1,1},[0xb3]={-1,1},[0xba]={1,-1},[0xbb]={-1,-1}}
local function innerRim(g,x,z)
    local c=g:at(x,z)
    if not c or c.void or c.infill or c.unpaint or c.plate or not g:blocked(x,z) then return false end
    local id=c.mid
    return back[id] and ridge(g,x,z-1) or front[id] and ridge(g,x,z+1)
        or left[id] and ridge(g,x-1,z) or right[id] and ridge(g,x+1,z)
end

-- Seed the high side of the rim, then propagate only through plain cap
-- art. A path, an arch, an outer edge or the next riser ends the shelf.
local function planRocks(g)
    local checkpoint=g.checkpoint
    local edges={}
    local s=g.survey or g
    for z=s.z0,s.z1 do
        if checkpoint and z%2==0 then checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if c.mid==0x71 then
                if not c.crestSeen and not g:blocked(x,z) then closeCrest(g,x,z) end
            elseif ridges[c.mid] and not c.void then
                edges[#edges+1]={x,z,c}
            end
        end
    end
    local queue={}
    local function fill(x,z)
        local c=g:at(x,z)
        if c and c.mid==0x71 and not c.void and not c.upperRock and not c.infill and not c.unpaint
            and not c.plate and ridge(g,x,z) then
            c.upperRock=true
            queue[#queue+1]={x,z}
        end
    end
    for i,edge in ipairs(edges) do
        if checkpoint and i%128==0 then checkpoint(g) end
        local x,z,c=unpack(edge)
        local id=c.mid
        if innerRim(g,x,z) then
            c.upperRock=true
            if left[id] then fill(x+1,z) end
            if right[id] then fill(x-1,z) end
            if front[id] then fill(x,z-1) end
            if back[id] then fill(x,z+1) end
        elseif turns[id] and ridge(g,x,z) then
            local dx,dz=unpack(turns[id])
            if innerRim(g,x+dx,z) or innerRim(g,x,z+dz) then c.upperRock=true end
        end
    end
    local n=1
    while n<=#queue do
        if checkpoint and n%256==0 then checkpoint(g) end
        local x,z=unpack(queue[n])
        fill(x-1,z);fill(x+1,z);fill(x,z-1);fill(x,z+1)
        n=n+1
    end
end

-- A surfable tile above the rock needs room for the mount. Ease the
-- stone up from the waterline towards the dry shelf. All cells at one
-- vertex inspect the same four neighbours before choosing its height.
local function slope(g,x,z,scale)
    local f,crest=.616,nil
    for j=z-1,z do for i=x-1,x do
        if ridge(g,i,j) then
            local c=g:at(i,j)
            if not shore(c.mid) then
                -- Folded banks use measured courses, while contour heights
                -- are multipliers. Match the dry crest in world units.
                local h=1
                if c.bankEdges then
                    h=c.bankBase+(c.bankRise or c.lowBank or g.bankHeight)
                    if j<z and c.bankEnd then h=c.bankEnd end
                end
                crest=math.max(crest or h,h)
            elseif j==z then f=.365 end
        end
    end end
    return crest and crest/scale or f
end
-- Where both dry sides of a diagonal bank meet a plateau, cut the
-- shared terrain mesh itself. The last corner of a run may meet the
-- raised ground it climbs to. Free-standing banks use a swept strip.
function L.connect(g)
    planRocks(g)
    if not g.slants then return end
    for _,q in ipairs(g.slants) do
        local x,z,c=unpack(q)
        local d=c.slant
        local side=g:at(x-d,z)
        if (ridge(g,x-d,z) or side and (side.plate or 0)>0) and ridge(g,x,z+1) and not ridge(g,x,z-1) and not ridge(g,x+d,z) then
            c.joinSlope,c.buttress=d,true
        end
    end
    g.slants=nil
end
local function grass(m,g,x,z) Art.ground(m,g,x,z) end
local function base(m,g,x,z,c)
    local id=c.mid
    if c.buttress then
        if id>=0x27a and id<=0x27c then return Water.tile(m,g,x,z,c,0x273) end
        if c.beh==0x10 then return Water.tile(m,g,x,z,c,0x1ae) end
    end
    if marine[id] then return Water.tile(m,g,x,z,c,true) end
    if shore(id) then return Water.tile(m,g,x,z,c,0x10d) end
    local path=(id>=0x80 and id<=0x82 or id>=0x8f and id<=0x9e or id>=0xb8 and id<=0xbb or id==0xc8 or id==0xc9)
    Art.ground(m,g,x,z,Art.rim(g,c) or (path and 0xd9 or nil),nil,c.pair)
end
local hedgeProfile={
    occupied=hedge,foot=.084,lip=.048,inset=.13,radius=.238,
    bevel=.119,split=.295,shade=.99,contact=.69,floor=grass,
    height=function(x,z) return .695+.016*math.cos(x*4.2+z*2.7) end,
    materials=function(g,c,x,z)
        -- Only the centre tile has a clean band of leaves from edge to edge.
        local u,v=g:sampleOr(0x13e,x,z,c.pair)
        return u,v+.069,1,.48,u,v+.50,1,.487
    end
}
-- Bridge returns are solid embankments cut to the width of the rail.
local bridgeLip={
    rock=true,
    occupied=ledge,foot=.016,lip=.022,inset=.057,radius=.162,
    bevel=.056,split=.235,shade=1.09,contact=.24,floor=base,kind=5,
    height=function(x,z) return .282+.009*math.cos(x*2.35+z) end,
    materials=function(g,c,x,z)
        local u,v=g:sampleOr(8,x,z,c.pair)
        local r,t=g:sampleOr(0x87,x,z,c.pair)
        return u,v,1,.485,r,t+9/16,1,6/16
    end
}
L.ridge=ridge
function L.rock(g,x,z)
    return ridge(g,x,z) or Strata.wall(g,x,z)
end
-- Keep variation in the imported texels. The geometry follows the tile grid.
local function grain(x,z)
    return (math.sin(x*37.19+z*79.43)*16807.31)%1
end
-- Sweep a grassy incline from grade to the jump edge. Walk the edge
-- with the drop on the right, turning around a common inside vertex.
-- Enclosed ground faces stay with the turf in the player cutaway.
local ledgeFace=28
-- A path border contains both turf and dirt, so the dominant rim colour
-- loses the stripe. Continue the straight border through the tapered cap.
local function pathBorder(g,x,z,c)
    if c.beh~=0x3b then return end
    local west,east=ledge(g,x-1,z),ledge(g,x+1,z)
    if west==east then return end
    local border=west and 0xdd or 0xdb
    local above,below=g:at(x,z-1),g:at(x,z+1)
    if (below and below.pair==c.pair and below.mid==border)
        or (above and above.pair==c.pair and above.mid==border) then
        return border
    end
end
local function bank(m,g,x,z,c)
    local id=c.mid
    local soil=pathBorder(g,x,z,c) or Art.rim(g,c)
    local rock=0x87
    if c.pair=="sevii_outdoor" and id>=0x363 and id<=0x36f then
        local earth=id<0x368 or id==0x36f
        rock,soil=earth and 0x364 or 0x369,earth and 0x385 or nil
    end
    local u,v=g:swatch(2+(x+g.originX+(z+g.originZ)*3)%4,0)
    if soil then u,v=g:sampleOr(soil,u,v,c.pair) end
    local r,t=g:sampleOr(rock,x,z,c.pair)
    -- Avoid the mixed grass row and the baked shadow below the rock.
    t=t+9/16
    local heel,rim,foot,openStart
    local sideways=c.beh==0x38 or c.beh==0x39
    local function grassTri(a,b,d)
        local first=#m.vertices+1
        m:tri(a,b,d,u+a[1]-x,v+a[3]-z,u+b[1]-x,v+b[3]-z,u+d[1]-x,v+d[3]-z,1,nil,5)
        -- Share the cross-slope normal across the diagonal at tapered ends.
        for n=first,#m.vertices do
            local vert=m.vertices[n]
            local point=n==first and a or n==first+1 and b or d
            vert[6],vert[7],vert[8]=point[4] or 0,point[5] or 1,point[6] or 0
        end
    end
    -- Lower the exposed lip to one pixel and move it back so the
    -- grass meets grade gently without shortening the visible rock face.
    local function profile(i,j,a,b,open,flush)
        local p,q={x+i,0,z+j},{x+a,0,z+b}
        local noise=grain(x+a+g.originX,z+b+g.originZ)
        -- The rise of a side ledge never shows from the south. Spread its
        -- face across the eight pixels it fills in the source stamp and
        -- keep the short turf behind it gentle. It comes down to grade,
        -- at full width, where the run meets rock.
        local across=b==j
        local run=(open or across) and .5 or (11+math.floor(noise*3))/16
        local h=open and 1/16 or across and (flush and 0 or 3/16) or (noise<.35 and 4 or 5)/16
        local k={x+i+(a-i)*run,h,z+j+(b-j)*run}
        local dx,dz=k[1]-p[1],k[3]-p[3]
        local span=math.sqrt(dx*dx+dz*dz)
        -- Keep the grassy approach close to the adjoining floor's
        -- lighting. The rock face carries the sharp break in grade.
        local tilt=h*.35
        local len=math.sqrt(span*span+tilt*tilt)
        k[4],k[5],k[6]=-dx*tilt/(span*len),span/len,-dz*tilt/(span*len)
        return p,k,q
    end
    -- At an inside bend both banks end at the same foot. Join their
    -- crests with a single triangular face and fill the turf behind it.
    if id==0x6f then
        local nw,westRim,corner=profile(0,0,0,1)
        local se,southRim=profile(1,1,0,1)
        grassTri(nw,{x+1,0,z},se)
        grassTri(nw,se,southRim)
        grassTri(nw,southRim,westRim)
        local width=math.sqrt((southRim[1]-x)^2+(westRim[3]-z-1)^2)
        m:tri(westRim,southRim,corner,r,t,r+width,t,r+width/2,t+6/16,1,nil,ledgeFace)
        g:contact(x,z+1,.5,.36,.25)
        return
    end
    local lipInset,toeInset=1/16,6/16
    local function cap(p,k,q,dx,dz,first)
        local corner={q[1],0,q[3]}
        k[1],k[3]=k[1]+dx*lipInset,k[3]+dz*lipInset
        q[1],q[3]=q[1]+dx*toeInset,q[3]+dz*toeInset
        if first then
            grassTri(p,k,corner)
            grassTri(corner,k,q)
        else
            grassTri(p,corner,k)
            grassTri(corner,q,k)
        end
    end
    local function section(i,j,a,b,open,flush)
        local p,k,q=profile(i,j,a,b,open,flush)
        if heel then
            local length=math.sqrt((q[1]-foot[1])^2+(q[3]-foot[3])^2)
            local startU=r+math.floor((1-length)*16*grain(x+a+g.originX+31,z+b+g.originZ))/16
            local endU=startU+length
            local nx,nz=(foot[3]-q[3])/length,(q[1]-foot[1])/length
            if openStart then cap(heel,rim,foot,nz,-nx,true) end
            if open then cap(p,k,q,-nz,nx,false) end
            grassTri(heel,p,k)
            grassTri(heel,k,rim)
            local first=#m.vertices+1
            local bottom=t+6/16
            local topLeft,topRight=startU+(openStart and lipInset or 0),endU-(open and lipInset or 0)
            local lowLeft,lowRight=startU+(openStart and toeInset or 0),endU-(open and toeInset or 0)
            -- Mirror the diagonal so both ends slope down from the inner rim.
            if sideways then
                local function own(k0,k1,k2) m:tri(k0,k1,k2,k0[1],k0[3],k1[1],k1[3],k2[1],k2[3],1,nil,ledgeFace) end
                if open then own(rim,k,q);own(rim,q,foot) else own(rim,k,foot);own(k,q,foot) end
            elseif open then
                m:tri(rim,k,q,topLeft,t,topRight,t,lowRight,bottom,1,nil,ledgeFace)
                m:tri(rim,q,foot,topLeft,t,lowRight,bottom,lowLeft,bottom,1,nil,ledgeFace)
            else
                m:tri(rim,k,foot,topLeft,t,topRight,t,lowLeft,bottom,1,nil,ledgeFace)
                m:tri(k,q,foot,topRight,t,lowRight,bottom,lowLeft,bottom,1,nil,ledgeFace)
            end
            -- Light both triangles as one face despite small changes in rim height.
            local tilt=sideways and .53 or .8
            for n=first,#m.vertices do
                local vert=m.vertices[n]
                vert[6],vert[7],vert[8]=nx*tilt,math.sqrt(1-tilt*tilt),nz*tilt
            end
            g:contact((foot[1]+q[1])/2,(foot[3]+q[3])/2,.5,.36,.25)
        end
        heel,rim,foot,openStart=p,k,q,open
    end
    -- A run ends square against rock and tapers into open ground.
    local function solid(i,j)
        local n=g:at(i,j)
        return n and not ledge(g,i,j) and (n.bankEdges or ridge(g,i,j)) and true
    end
    local above,below=solid(x,z-1),solid(x,z+1)
    local west,east=ledge(g,x-1,z) or solid(x-1,z),ledge(g,x+1,z) or solid(x+1,z)
    local north,south=above or ledge(g,x,z-1),below or ledge(g,x,z+1)
    if id==0x8d or id==0x9d then
        base(m,g,x,z,c)
        section(1,0,0,0,not north,above)
        section(1,0,0,.625)
        section(1,0,.125,.875)
        section(1,0,.375,1)
        section(1,0,1,1,not east)
    elseif id==0x8e or id==0x9e then
        base(m,g,x,z,c)
        section(0,0,0,1,not west)
        section(0,0,.625,1)
        section(0,0,.875,.875)
        section(0,0,1,.625)
        section(0,0,1,0,not north,above)
    elseif c.beh==0x39 then
        section(1,0,0,0,not north,above)
        section(1,.5,0,.5)
        section(1,1,0,1,not south,below)
    elseif c.beh==0x38 then
        section(0,1,1,1,not south,below)
        section(0,.5,1,.5)
        section(0,0,1,0,not north,above)
    else
        section(0,0,0,1,not west)
        section(.5,0,.5,1)
        section(1,0,1,1,not east)
        -- The rock beside a square end can have its own foot there.
        for i=0,1 do
            if solid(x+2*i-1,z) then
                local p,k,q=profile(i,0,i,1)
                if i==1 then p,q=q,p end
                m:tri(p,k,q,r+p[3]-z,t+6/16-p[2],r+k[3]-z,t+6/16-k[2],r+q[3]-z,t+6/16-q[2],1,nil,ledgeFace)
            end
        end
    end
end
-- Four corner offsets select a native-pixel swatch. Adjacent cells share
-- both endpoints, so the detail continues across tile and map boundaries.
local function crest(g,c,x,z)
    local ts=g.sources[c.pair]
    local tile=Art.tile(ts,0x71)
    if not tile then return g:sampleOr(0x71,x,z,c.pair) end
    local i,j=x+g.originX,z+g.originZ
    local function bit(a,b) return grain(a,b)<.5 and 0 or 1 end
    local a,b,d,e=bit(i,j),bit(i+1,j),bit(i,j+1),bit(i+1,j+1)
    local key=a+2*b+4*d+8*e
    local cache=g.crestSamples
    if not cache then cache={};g.crestSamples=cache end
    local variants=cache[ts]
    if not variants then variants={};cache[ts]=variants end
    if variants[key] then return unpack(variants[key]) end
    local slot=g.sampleCount
    local u,v=g:swatch(slot%8,math.floor(slot/8))
    if v>g.z1-2 then return g:sampleOr(0x71,x,z,c.pair) end
    g.sampleCount=slot+1
    variants[key]={u,v}
    local px,pz=(u-g.x0)*16,(v-g.z0)*16
    for row=0,15 do
        local start,finish=a+(d-a)*row/15,b+(e-b)*row/15
        for col=0,15 do
            local q=start+(finish-start)*col/15
            local sx=(col+math.floor(3*q+.5))%16
            local sy=(row+math.floor(1.5*q+.5))%16
            Art.extend(g,px+col,pz+row,Art.pixel(ts,tile,sx,sy))
        end
    end
    return u,v
end
local band={{0x7c,0x7c}}
local function rockMaterial(g,c,x,z)
    local u,v=crest(g,c,x,z)
    local r,t=g:motif(c.pair,band)
    if r then r=r+math.floor(16*grain(x+g.originX+36,z+g.originZ))/16
    else r,t=g:sampleOr(0x7c,x,z,c.pair) end
    return u,v,1,1,r,t,1,1
end
local rockProfile={
    rock=true,
    -- The face recedes four pixels before the narrow crest bevel.
    terrain=true,occupied=ridge,pixelRim=true,foot=0,lip=4/16,inset=5/16,radius=7/16,
    bevel=2/16,split=2/16,shade=1.025,contact=.47,floor=base,
    height=function() return 1 end,materials=rockMaterial
}
local raised={
    rock=true,
    occupied=function(g,x,z)
        local c=g:at(x,z)
        return c and c.upperRock
    end,
    -- Set the higher course back from the lower lip.
    pixelRim=true,foot=1/16,lip=4/16,inset=5/16,radius=7/16,
    bevel=2/16,split=2/16,shade=1.06,
    bottom=.75,underside=0x664751,
    height=function() return 1.75 end,
    materials=rockMaterial
}
local function boulder(m)
    -- Same imported rock face across the facets of an irregular stone.
    local high,low={},{}
    local function rim(theta,index)
        local dx,dz=math.sin(theta),math.cos(theta)
        local r=.458+.037*math.cos(theta*3)
        low[index]={r*dx,.002,r*dz}
        high[index]={.71*r*dx,.37+.061*math.sin(theta*3),.71*r*dz}
    end
    for i=0,7 do rim(i*math.pi/4,i) end
    local centre={-.032,.589,.05}
    for i=0,7 do
        local j=(i+1)%8
        local p,q=high[i],high[j]
        m:quad(p,q,low[j],low[i],.281,.43,.385,.41,1.05)
        m:tri(centre,q,p,.49,.25,.5+q[1],.26+q[3]*.54,.5+p[1],.26+p[3]*.54)
    end
end

function L.raise(m,g,x,z,c)
    local id=c.mid
    if id>=0x132 and id<=0x134 then
        local north=g:at(x,z-1)
        -- The two-pixel rim also joins dry cliffs, sometimes running
        -- under trees at the same height. Erase it on an open path
        -- or where a sloping rock already owns the water's edge.
        if north and (north.water and (north.slant or ridge(g,x,z-1))
            or not north.water and not g:blocked(x,z-1) and (north.plate or 0)>=(c.plate or 0)) then
            Art.ground(m,g,x,z)
            return true
        end
    end
    if c.slant then
        if not c.joinSlope then Outcrops.tile(m,g,x,z,c);return true end
        c.diagonal=true
        if Banks.diagonal(m,g,x,z,c) then return true end
    end
    if c.bankEdges and Banks.draw(m,g,x,z,c) then return true end
    if hedge(g,x,z) then C.cell(m,g,x,z,hedgeProfile,c)
    elseif c.returnLip then C.cell(m,g,x,z,bridgeLip,c)
    elseif ledge(g,x,z) then
        local first=#m.indices+1
        local start=#m.vertices+1
        bank(m,g,x,z,c)
        C.shadeFace(m,start,0,4/16,ledgeFace)
        -- Retain the actual ramp and face triangles for contact shadows.
        -- Plateau.finish can still lift them after this pass.
        local surface={}
        for i=first,#m.indices,3 do
            local a,b,d=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            if a[2]>0 or b[2]>0 or d[2]>0 then
                local n=#surface
                surface[n+1],surface[n+2],surface[n+3]=a,b,d
            end
        end
        c.ledgeSurface=surface
        if #surface>0 then m:pin(start) end
    elseif ridge(g,x,z) then
        -- A support beneath scenery on a measured plateau already
        -- receives the floor height in Plateau.finish. Extruding the
        -- same corner heights here would lift it a second time.
        if c.buttress and c.plate and not (c.portal or c.rockStamp) then
            base(m,g,x,z,c)
            return true
        end
        if shore(id) then
            local scale=g.corners and c.lowBank or 1
            c.heights={slope(g,x,z,scale),slope(g,x+1,z,scale),
                slope(g,x+1,z+1,scale),slope(g,x,z+1,scale)}
        end
        C.cell(m,g,x,z,rockProfile,c)
        if c.upperRock then C.cell(m,g,x,z,raised,c) end
        if c.portal then Outcrops.gate(m,g,x,z,c) end
        if id==0xa9 then
            local run=rockProfile.lip-rockProfile.foot
            archway(m,g,x,z,0x7c,c.pair,.952,run/(rockProfile.height()-rockProfile.bevel))
        end
    elseif id==0x9f or id==0xb7 or id==0xaf then
        base(m,g,x,z,c)
        local u,v=g:sampleOr(0x9f,x,z,c.pair)
        I.place(g,boulder,x+.5,0,z+.55,1,1,1,u,v)
        g:contact(x+.5,z+.55,.85,.77,.75)
    else return false end
    return true
end
return L
