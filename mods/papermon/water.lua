-- Reflect the current patch and its live sprites through the actual water
-- plane. This buffer is smaller than the main field and is skipped on land.
local _,module=...
local G=love.graphics
local Art=module("art")
local ReefArt,Reefs=module("reefart"),module("reefs")
local Instances,Targets,Mesh=module("instances"),module("targets"),module("mesh")
local min,max,floor,ceil,sin,cos,pi,huge=math.min,math.max,math.floor,math.ceil,math.sin,math.cos,math.pi,math.huge
local Water={}
local mirror,reflected
local distBuf,depthBuf,flagBuf={},{},{}
local rp1,rp2,rp3,rp4={},{},{},{}
local ring12Sin,ring12Cos={},{}
for i=0,12 do
    local a=2*pi*(i%12)/12
    ring12Sin[i],ring12Cos[i]=sin(a),cos(a)
end

-- The two sides of the strip follow the same flight. Use a pair of
-- diverging normals to catch the light across even a thin rock spring.
function Water.stream(m,point,count,u,v,width,depth)
    local vs=m.vertices
    for j=0,count-1 do
        local a,b=j/count,(j+1)/count
        m:quad(point(a,-1),point(a,1),point(b,1),point(b,-1),u,v+a*depth,width,depth/count,1,nil,23)
        local n=#vs
        vs[n-3][10],vs[n-2][10]=a,a
        vs[n-1][10],vs[n][10]=b,b
        for i=n-3,n do
            local p=vs[i]
            p[6],p[7],p[8]=(i==n-3 or i==n) and -.8 or .8,p[7]*.6,p[8]*.6
        end
    end
    return point(1,0)
end

-- The splash and spray are part of the static water batch. The shader
-- advances each bead along a short arc, so even a wide fall needs no
-- particle list, per-frame uploads or extra draw calls. SampleRect.xy
-- holds the launch point, .z selects a waterfall's slower spray,
-- and Pigment stores travel and peak height.
function Water.bead(m,x,y,z,r,dx,peak,dz,fall)
    rp1[1],rp1[2],rp1[3]=x-r,y+r,z
    rp2[1],rp2[2],rp2[3]=x+r,y+r,z
    rp3[1],rp3[2],rp3[3]=x+r,y-r,z
    rp4[1],rp4[2],rp4[3]=x-r,y-r,z
    m:quad(rp1,rp2,rp3,rp4,m.ox,m.oz,1,1,1,nil,32)
    local vs=m.vertices
    for i=#vs-3,#vs do
        local p=vs[i]
        p[4],p[5]=(p[1]-x)/r,(p[2]-y)/r
        p[10],p[11],p[12]=dx,peak,dz
        p[13],p[14],p[15]=x,z,fall and 1 or 0
    end
end

function Water.ripple(m,x,y,z,inner,outer,ratio,segments)
    -- A jet strikes the centre of a filled disc. Swimmers still use
    -- open rings, with their bodies visible through the middle.
    if inner==0 then
        local r,d=outer,outer*ratio
        rp1[1],rp1[2],rp1[3]=x-r,y,z-d
        rp2[1],rp2[2],rp2[3]=x+r,y,z-d
        rp3[1],rp3[2],rp3[3]=x+r,y,z+d
        rp4[1],rp4[2],rp4[3]=x-r,y,z+d
        m:quad(rp1,rp2,rp3,rp4,m.ox,m.oz,1,1,1,nil,31)
        local vs=m.vertices
        for i=#vs-3,#vs do
            local p=vs[i]
            p[4],p[5]=(p[1]-x)/r,(p[3]-z)/d
            p[13],p[14]=x,z
        end
        Water.bead(m,x,y,z,.026,-r*.54,.131,d*.16)
        Water.bead(m,x,y,z,.021,r*.61,.092,-d*.25)
        return
    end
    local ir,or_=inner*ratio,outer*ratio
    rp1[2],rp2[2],rp3[2],rp4[2]=y,y,y,y
    local ox,oz=m.ox,m.oz
    if segments==12 then
        for i=0,11 do
            local s0,c0,s1,c1=ring12Sin[i],ring12Cos[i],ring12Sin[i+1],ring12Cos[i+1]
            rp1[1],rp1[3]=x+inner*s0,z+ir*c0
            rp2[1],rp2[3]=x+inner*s1,z+ir*c1
            rp3[1],rp3[3]=x+outer*s1,z+or_*c1
            rp4[1],rp4[3]=x+outer*s0,z+or_*c0
            m:quad(rp1,rp2,rp3,rp4,ox,oz,1,1,1,nil,18)
        end
        return
    end
    local step=2*pi/segments
    local s0,c0=0,1
    for i=1,segments do
        local a=i<segments and step*i or 0
        local s1,c1=sin(a),cos(a)
        rp1[1],rp1[3]=x+inner*s0,z+ir*c0
        rp2[1],rp2[3]=x+inner*s1,z+ir*c1
        rp3[1],rp3[3]=x+outer*s1,z+or_*c1
        rp4[1],rp4[3]=x+outer*s0,z+or_*c0
        m:quad(rp1,rp2,rp3,rp4,ox,oz,1,1,1,nil,18)
        s0,c0=s1,c1
    end
end

local wet={[0x28]=true,[0x10]=true,[0x11]=true,[0x13]=true,[0x15]=true,[0x16]=true,[0x17]=true}
-- A script can block a current without changing its direction or artwork.
-- All four directions still share the pool plane with the open channel.
local currents={[0x50]=34,[0x51]=35,[0x52]=36,[0x53]=37}
for direction in pairs(currents) do wet[direction]=true end

function Water.wet(behavior) return wet[behavior] end

local coast={[0x112]=true,[0x113]=true,[0x11a]=true,[0x11b]=true}
local beach={[0x200]=0x202,[0x208]=0x202,[0x201]=0x204,[0x209]=0x204}
local rimHeight={[0x108]=.25,[0x109]=.25,[0x1f8]=.5,[0x1f9]=.5}
local ocean={{0x12b,0x1d9}}
local channel={{0x273,0x276}}
local function blend(m,g,x,z,c,palette)
    local u,v=g:motif(c.pair,palette)
    if not u then return false end
    c.deep=true
    g.water.deep=true
    m:floor(x,z,1,1,0,u,v,1,19)
    return true
end
local function rock(m,g,x,z,c)
    local role=ReefArt.part(g,c)
    if not role then return false end
    local i,j=role.x,role.z
    local X,Z=x-i,z-j
    -- Choose one owner even if the top-left corner belongs to another
    -- layout. All four cells receive water. The model is placed once.
    local key=g.key(X,Z)
    local owners=g.reefs
    if not owners then owners={};g.reefs=owners end
    if not owners[key] then
        local dx,dz=X+(g.originX or 0),Z+(g.originZ or 0)
        local s=math.sin(dx*9.11+dz*5.71)
        Instances.place(g,Reefs[role.key],X+1,0,Z+1,1+.045*s,1-.1*s,1)
        g:contact(X+1,Z+1,1,.95,.64)
        owners[key]=true
        c.reef=true
    end
    local id=c.mid
    if c.beh==0x11 and blend(m,g,x,z,c,channel) then return true end
    if (id==0x212 or id==0x213 or id==0x21a or id==0x21b) and blend(m,g,x,z,c,ocean) then return true end
    local a,b=g:sampleOr(beach[id] or 0x12b,x,z,c.pair)
    local h=rimHeight[id]
    if h then
        m:floor(x,z,1,h,0,x,z,1,2)
        m:floor(x,z+h,1,1-h,0,a,b+h,1,2)
    elseif coast[c.mid] then
        local bankX=i==0 and x or x+.75
        m:floor(bankX,z,.25,1,0,bankX,z,1,2)
        m:floor(i==0 and x+.25 or x,z,.75,1,0,a+(i==0 and .25 or 0),b,1,2)
    else m:floor(x,z,1,1,0,a,b,1,2) end
    return true
end
-- Extrude one continuous sheet along a run of falling water. Height
-- and flow phase are evaluated at shared vertices, including between
-- adjoining lanes. The landing foam spans the whole lower edge.
local function cascade(m,g,x,z)
    local first=#m.vertices+1
    local function falling(i,j) return g:behavior(i,j)==0x13 end
    local top,finish=z,z+1
    while falling(x,top-1) do top=top-1 end
    while falling(x,finish) do finish=finish+1 end
    local length=finish-top
    local fall=math.min(1.09,.49+.16*length)
    local pool=g:at(x,finish)
    local low=pool and pool.plate or 0
    -- Meet the raised pool or the foot of the bank it pours from. The
    -- dark outlet is painted just above that foot.
    local lip=g:at(x,top-1)
    if lip and lip.bankBase and lip.bankEdges[3]==0 and lip.bankBase>low then fall=lip.bankBase
    elseif lip and lip.water and (lip.plate or 0)>0 then fall=lip.plate end
    local function y(at)
        local k=math.min(1,math.max(0,(at-top)/length))
        return low+(fall-low)*(1-k*k*(3-2*k))
    end
    local left,right=not falling(x-1,z),not falling(x+1,z)
    local function edge(X,a,b,u,v,t)
        m:joint(X,a)
        -- End the last segment exactly on the pool plane. It has only
        -- three distinct vertices, including one shared with the pool.
        if v==low then
            local A,B,D={X,u,a},{X,low,b},{X,low,a}
            if t then A,B=B,A end
            m:tri(A,B,D,x+.125,z,x+.735,z,t and x+.735 or x+.125,z+.8,1,nil,17)
        else
            if t then a,b,u,v=b,a,v,u end
            m:quad({X,u,a},{X,v,b},{X,low,b},{X,low,a},x+.125,z,.61,.8,1,nil,17)
        end
    end
    if top==z then
        local h=y(top)
        local a=z-.39
        m:quad({x,low,a},{x+1,low,a},{x+1,h,z},{x,h,z},x,z,1,.26,.92,nil,17)
        if left then m:triangle({x,low,a},{x,h,z},{x,low,z},0x5399c1) end
        if right then m:triangle({x+1,low,z},{x+1,h,z},{x+1,low,a},0x5399c1) end
    end
    for i=0,3 do
        local a,b=z+i*.25,z+(i+1)*.25
        local u,v=y(a),y(b)
        m:quad({x,u,a},{x+1,u,a},{x+1,v,b},{x,v,b},x,a,1,.25,1.08,nil,17)
        if left then edge(x,a,b,u,v,false) end
        if right then edge(x+1,a,b,u,v,true) end
    end
    -- Carry the distance from the lip over the whole run and both
    -- return faces. Only the two banks shade the flow, never a seam
    -- between lanes. A feeder pool shows through at the upper bend.
    local feeder=lip and (lip.water or wet[lip.beh]) and 1 or 0
    for i=first,#m.vertices do
        local p=m.vertices[i]
        if p[9]==17 then
            p[4],p[5]=p[3]-top,length
            p[13],p[14],p[15]=left and p[1]-x or 1,right and x+1-p[1] or 1,feeder
        end
    end
    if finish==z+1 and pool and not pool.void and (wet[pool.beh] or pool.coll==0x29) then
        -- Only spread whitewater into a receiving pool. Some streams
        -- run off the edge of a map or disappear behind a ledge.
        local a,b=finish-.04,finish+.49
        m:quad({x,low+.035,a},{x+1,low+.035,a},{x+1,low+.012,b},{x,low+.012,b},m.ox,m.oz,1,1,1,nil,33)
        for i=0,5 do
            local drift=i%2==0 and .078 or -.078
            Water.bead(m,x+(i+.5)/6,low+.053,finish+.035,.036,drift,.27+.097*(i%3),.15+.04*(i%4),true)
        end
    end
    g:stand(x,z,y(z+.66))
end
-- Deep water is a second palette of the same animated wave pattern.
-- Keep the two live swatches side by side. The distance into the darker
-- basin controls their mix, so no tile-sized step remains beside a reef.
local offshore={[0x26d]=true,[0x26e]=true,[0x26f]=true,[0x275]=true,[0x276]=true,[0x27d]=true,[0x27f]=true}
local function shelf(m,g,x,z,c)
    local id=c.mid
    if c.beh==0x11 then return offshore[id] and blend(m,g,x,z,c,channel) end
    if c.beh~=0x15 then return false end
    if not (id>=0x1d0 and id<=0x1d2 or id>=0x1d8 and id<=0x1da or id>=0x1e0 and id<=0x1e2) then return false end
    return blend(m,g,x,z,c,ocean)
end

local function register(g,x,z,c,polished)
    local body=g.water
    if not body then
        body={x=x,z=z,X=x,Z=z}
        g.water=body
    end
    body.x,body.z=math.min(body.x,x),math.min(body.z,z)
    body.X,body.Z=math.max(body.X,x),math.max(body.Z,z)
    if polished then c.polished=true else c.water=true end
end

-- Ice and polished stone are reflective without a wave displacement.
-- Only change horizontal floor faces. Pillars and walls can use tiles
-- with the same behaviour but must never become part of the mirror.
function Water.polish(m,g)
    if not g.hasPolish then return end
    for _,at in ipairs(m.ground) do
        local first=m.indices[at]
        local p=m.vertices[first]
        if p[9]==5 and p[2]==0 then
            local x,z=math.floor(p[1]),math.floor(p[3])
            local c=g:at(x,z)
            if c and c.beh==0x23 and not c.void and c.coll~=7 then
                register(g,x,z,c,true)
                for i=first,first+3 do m.vertices[i][9]=25 end
            end
        end
    end
end

-- Connected maps can disagree on what to repeat beyond the real land.
-- A diagonal between a forest border and a sea border would leave bare
-- squares and half a tree over the waves. Continue the bank between
-- the two wet sides, in decorative space only.
function Water.verge(m,g,x,z,c)
    local function wetCell(i,j)
        local a=g:at(i,j)
        return a and (a.beh==0x15 or a.beh==0x11)
    end
    if not (wetCell(x,z-1) or wetCell(x+1,z) or wetCell(x,z+1) or wetCell(x-1,z)) then return false end
    -- A single border cell jutting into the sea on three sides has
    -- no room for a tree. Remove it before inspecting any diagonals.
    local function point(i,j)
        local a=g:at(i,j)
        if not a or not a.void then return false end
        local sn=wetCell(i,j-1)
        local ss=wetCell(i,j+1)
        local se=wetCell(i+1,j)
        local sw=wetCell(i-1,j)
        return sn and ss and (se or sw) or se and sw and (sn or ss)
    end
    local function sea(i,j)
        return wetCell(i,j) or point(i,j)
    end
    if point(x,z) then
        c.submerged=true
        return Water.tile(m,g,x,z,c,true)
    end
    local n,e,s,w=sea(x,z-1),sea(x+1,z),sea(x,z+1),sea(x-1,z)
    if not (n or e or s or w) then return false end
    local tile={{x,0,z},{x+1,0,z},{x+1,0,z+1},{x,0,z+1}}
    local u,v=g:sampleOr(0x133,x,z,c.pair)
    local function bank(a,b)
        local dx,dz=b[1]-a[1],b[3]-a[3]
        local d=.121/math.sqrt(dx*dx+dz*dz)
        local function pt(t,f) return {t[1]-dz*f,.004,t[3]+dx*f} end
        m:quad(pt(a,0),pt(b,0),pt(b,d),pt(a,d),u,v,1,2/16,1,nil,5)
    end
    local corner=n and w and 1 or n and e and 2 or e and s and 3 or s and w and 4
    if corner then
        local a,b=tile[(corner+2)%4+1],tile[corner%4+1]
        local function inset(l,k,r,id,mat)
            local i,j=g:sampleOr(id,x,z,c.pair)
            i,j=i-x,j-z
            m:tri(l,k,r,l[1]+i,l[3]+j,k[1]+i,k[3]+j,r[1]+i,r[3]+j,1,nil,mat)
        end
        register(g,x,z,c)
        inset(a,tile[corner],b,0x12b,2)
        inset(b,tile[(corner+1)%4+1],a,8,5)
        bank(a,b)
    else
        local i,j=g:sampleOr(8,x,z,c.pair)
        m:floor(x,z,1,1,0,i,j)
        if n then bank(tile[1],tile[2]) end
        if e then bank(tile[2],tile[3]) end
        if s then bank(tile[3],tile[4]) end
        if w then bank(tile[4],tile[1]) end
    end
    return true
end
-- Some impassable surf has no water behaviour. A square of still
-- waves breaks the reflection, so prove an exact palette and pattern
-- match. Preserve the painted sidewall on either edge of a channel.
local channelWaves={0x273,0x272,0x274}
local function matchesWave(ts,t,id)
    local wave=Art.tile(ts,id)
    if not wave or Art.pixel(ts,wave,1,1)==Art.pixel(ts,wave,10,1) and
        Art.pixel(ts,wave,0,13)==Art.pixel(ts,wave,10,1) then return false end
    for j=0,15 do for i=0,15 do
        if Art.pixel(ts,wave,i,j)~=Art.pixel(ts,t,i,j) then return false end
    end end
    return true
end
-- Both callers process blocked stamps. Detect them before plateau
-- propagation as well as when choosing the animated floor texture.
function Water.channelWave(ts,mid,behavior)
    if mid<0x280 or behavior~=0 then return false end
    local t=Art.tile(ts,mid)
    if not t then return false end
    if t.flatWave~=nil then return t.flatWave end
    t.flatWave=false
    for _,id in ipairs(channelWaves) do
        if matchesWave(ts,t,id) then t.flatWave=id;break end
    end
    return t.flatWave
end
-- In still ponds the original shade extends four pixels into the
-- water on every outer tile. Supply the two actual paint swatches to
-- the shader so reconstructed banks can receive the new wall shadow.
local function pond(m,g,x,z,c)
    if not g.outdoor or (c.beh~=0x10 and c.beh~=0x1b) or c.mid==0x1ae then return end
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    if not t then return end
    if t.inland==nil then
        local bank=c.beh==0x1b and 0x359 or 0x1a6
        local ref=Art.tile(ts,bank)
        local d=Art.pixel(ts,ref,8,5)
        local b=Art.pixel(ts,ref,8,13)
        t.inland=false
        if d and b and d>0 and b>0 and d~=b and d%256>math.floor(d/65536)%256+40 and b%256>math.floor(b/65536)%256+40 then
            local found=false
            for j=0,15,2 do
                for i=0,15,2 do
                    if Art.pixel(ts,t,i,j)==d then found=true;break end
                end
                if found then break end
            end
            if found then t.inland={{c.mid,bank}} end
        end
    end
    if not t.inland then return end
    local u,v=g:motif(c.pair,t.inland)
    if not u then return end
    m:floor(x,z,1,1,0,u,v,1,20)
    return true
end
-- A puddle shows water at its centre. The bed of a channel that has
-- run dry keeps the same behaviour over plain ground.
local function filled(ts,id)
    local t=Art.tile(ts,id)
    local ink=t and Art.pixel(ts,t,8,8)
    return not ink or ink%256>math.floor(ink/65536)%256+48
end
-- The same pine crown is painted over two different wave patterns.
-- The canopy supplies the tree and restores the bank one row below.
function Water.pineSurface(c)
    if not c then return end
    if c.beh==0x15 and (c.mid==0x10a or c.mid==0x10b) then return 0x12b end
    if c.beh==0x11 and (c.mid==0x255 or c.mid==0x25d) then return 0x273 end
end
-- A built basin already identifies its water. A rim can cover the
-- centre pixel used to classify unmarked outdoor tiles.
function Water.basin(m,g,x,z,c,mid)
    register(g,x,z,c)
    local u,v=g:sampleOr(mid,x,z,c.pair)
    m:floor(x,z,1,1,0,u,v,1,2)
end

function Water.tile(m,g,x,z,c,unpainted)
    if c.beh==0x16 and not filled(g.sources[c.pair],c.mid) then return false end
    -- Native surf collision also covers currents and still basins.
    -- Their behaviour controls travel, independent of the water layer.
    if not unpainted and c.coll~=0x29 and not wet[c.beh] then
        unpainted=c.coll==7 and Water.channelWave(g.sources[c.pair],c.mid,c.beh)
        if not unpainted then return false end
    end
    if c.beh==0x28 then g:stand(x,z,-.78) end
    register(g,x,z,c)
    if unpainted=="roof" and rock(m,g,x,z,c) then return true end
    unpainted=unpainted or Water.pineSurface(c)
    if unpainted then
        local clean=type(unpainted)=="number" and unpainted or 0x12b
        local u,v=g:sampleOr(clean,x,z,c.pair)
        m:floor(x,z,1,1,0,u,v,1,2)
    elseif c.beh==0x13 then cascade(m,g,x,z)
    elseif currents[c.beh] then
        -- Keep the actual channel artwork and the puzzle's direction
        -- even when the passage is blocked by a boulder.
        m:floor(x,z,1,1,0,x,z,1,currents[c.beh])
    elseif not pond(m,g,x,z,c) and not shelf(m,g,x,z,c) and not rock(m,g,x,z,c) then
        m:floor(x,z,1,1,0,x,z,1,2)
    end
    return true
end

-- Continue the surrounding sea under a floating prop. Deep water takes
-- the same graded basin as its neighbours, so no edge shows between them.
function Water.open(m,g,x,z,c,wave)
    register(g,x,z,c)
    if offshore[wave] and blend(m,g,x,z,c,channel) then return true end
    return Water.tile(m,g,x,z,c,wave)
end

-- Two distance-transform sweeps. A shore, deep pool and waterfall use
-- different shading. Texture filtering interpolates smoothly between cells.
function Water.prepare(g)
    if not g.water then return end
    -- Bound the finished terrain, including any raised pools and stair
    -- landings. The chunk bands already include every submitted triangle.
    if g.grade or g.high or g.climb then
        if g.chunks then
            local low,high=0,0
            for _,band in ipairs(g.chunks.bands) do
                low,high=math.min(low,band.minY),math.max(high,band.maxY)
            end
            g.water.low,g.water.high=low,high
        end
    else
        g.water.low,g.water.high=0,0
    end
    local w,h=g.x1-g.x0+1,g.z1-g.z0+1
    local src=love.image.newImageData(w,h)
    g.water.src=src
    local stride=w+2
    local d=distBuf
    local depth=g.water.deep and depthBuf or nil
    local flags=flagBuf
    -- Pad a one-cell border with distance 5 so both sweeps stay in a dense
    -- 1-based array with zero nil checks or negative-index hash probes.
    for i=1,stride do
        d[i]=5
        d[(h+1)*stride+i]=5
    end
    if depth then
        for i=1,stride do
            depth[i]=5
            depth[(h+1)*stride+i]=5
        end
    end
    local runs={}
    g.water.runs=runs
    local x0,z0,checkpoint=g.x0,g.z0,g.checkpoint
    for z=0,h-1 do
        if checkpoint and z%3==0 then checkpoint(g) end
        local rowBase=(z+1)*stride
        d[rowBase+1],d[rowBase+stride]=5,5
        if depth then depth[rowBase+1],depth[rowBase+stride]=5,5 end
        local gz=z0+z
        local run
        for x=0,w-1 do
            local j=rowBase+x+2
            local c=g:at(x0+x,gz)
            if c.water or c.polished then
                if not run then
                    run={x=x0+x,z=gz}
                    runs[#runs+1]=run
                end
                run.right=x0+x+1
            else run=nil end
            local beh=c.beh
            flags[j]=beh==0x13 and 1 or (beh==0x16 or beh==0x10 or beh==0x1b) and 2 or 0
            if c.water then
                local v=5
                local n1=d[j-1]+1; if n1<v then v=n1 end
                local n2=d[j-stride]+1; if n2<v then v=n2 end
                local n3=d[j-stride-1]+1.414; if n3<v then v=n3 end
                local n4=d[j-stride+1]+1.414; if n4<v then v=n4 end
                d[j]=v
            else
                d[j]=0
            end
            if depth then
                if c.deep then
                    local v=5
                    local n1=depth[j-1]+1; if n1<v then v=n1 end
                    local n2=depth[j-stride]+1; if n2<v then v=n2 end
                    local n3=depth[j-stride-1]+1.414; if n3<v then v=n3 end
                    local n4=depth[j-stride+1]+1.414; if n4<v then v=n4 end
                    depth[j]=v
                else
                    depth[j]=0
                end
            end
        end
    end
    for z=h-1,0,-1 do
        if checkpoint and z%3==0 then checkpoint(g) end
        local rowBase=(z+1)*stride
        for x=w-1,0,-1 do
            local j=rowBase+x+2
            -- A neighbour is at least one unit away. Dry cells and the
            -- first shoreline ring already have their final distances.
            local dv=d[j]
            if dv>1 then
                local n1=d[j+1]+1; if n1<dv then dv=n1 end
                local n2=d[j+stride]+1; if n2<dv then dv=n2 end
                local n3=d[j+stride+1]+1.414; if n3<dv then dv=n3 end
                local n4=d[j+stride-1]+1.414; if n4<dv then dv=n4 end
                d[j]=dv
            end
            local pv=0
            if depth then
                pv=depth[j]
                if pv>1 then
                    local n1=depth[j+1]+1; if n1<pv then pv=n1 end
                    local n2=depth[j+stride]+1; if n2<pv then pv=n2 end
                    local n3=depth[j+stride+1]+1.414; if n3<pv then pv=n3 end
                    local n4=depth[j+stride-1]+1.414; if n4<pv then pv=n4 end
                    depth[j]=pv
                end
                pv=pv/5
            end
            local f=flags[j]
            src:setPixel(x,z,dv/5,f==1 and 1 or 0,f==2 and 1 or 0,pv)
        end
    end
    if checkpoint then checkpoint(g) end
    g.water.distance=G.newImage(src)
    g.water.distance:setFilter("linear","linear")
    src:release()
    g.water.src=nil
end
-- A patch can contain several disconnected ponds with dry land between
-- them. Project each run with the widest possible lens scale and a
-- tile of shoreline padding. Only skip the mirror if all runs miss.
function Water.visible(runs,cam,centre,w,h,low,high)
    local s,c,scale,inv=cam[1],cam[2],cam[3],cam[4]
    local top,bottom=h*cam.originY/scale,h*(1-cam.originY)/scale
    local half,x,z=w*.5/scale,centre[1],centre[2]
    low,high=(low or 0)-(cam.lift or 0),(high or 0)-(cam.lift or 0)
    local turn=cam.turn
    local turnBox=turn and Mesh.turnBox
    for i=1,#runs do
        local run=runs[i]
        local left,right,far=run.x-x-1,run.right-x+1,run.z-z-1
        local near=far+3
        if turnBox then left,right,far,near=turnBox(cam,left,right,far,near) end
        local k=max(.25,1-inv*(far*c+low*s))
        if far*s-high*c>bottom*k then
            -- Runs go north to south. A turned view meets them out of order.
            if not turn then break end
        elseif near*s-low*c>=-top*k and left<=half*k and right>=-half*k then return true end
    end
    return false
end
local uSheet,uCam,uRes,uBounds={0,0},{0,0,0,0},{0,0},{minX=0,maxX=0,minZ=0,maxZ=0}
local uOffset,noTurn,mirrorTarget={0,0},{0,0},{nil,depth=true}
local bandCache,mirrorState={},{}
-- Bound every possible reflectedUV lookup, including the clamped edges
-- of the mirror and the two texels spanning each filtered sample. Runs
-- include polished stone. Reflection coordinates use the ground plane
-- even on raised terrain. Keep the camera lift in the projection.
local bands={left={},right={},_version=0}
-- The reflected crown need only reach a band sampled by water or ice.
-- Include both ends of each perspective interval and a raster pixel.
function bands:reaches(view,left,right,top,bottom,k0,k1)
    local x,y,p=view.w*.5,view.h*view.cam.originY,view.scale
    local a=x+min(left/k0,left/k1)*p-1
    local b=x+max(right/k0,right/k1)*p+1
    local first=floor((y+min(top/k0,top/k1)*p-1)/8)
    local last=floor((y+max(bottom/k0,bottom/k1)*p+1)/8)
    local bLeft,bRight=self.left,self.right
    for i=max(0,first),min(self.last,last) do
        if a<=bRight[i] and b>=bLeft[i] then return true end
    end
    return false
end

function Water.mirrorBands(runs,cam,centre,w,h,W,H)
    if not runs or not runs[1] then return end
    local nRuns=#runs
    local s,c,scale,inv=cam[1],cam[2],cam[3],cam[4]
    local originY,lift=cam.originY,cam.lift
    local turn=cam.turn
    local ts,tc=turn and turn[1] or 0,turn and turn[2] or 0
    local dx,dz=centre[1],centre[2]
    if bandCache.runs==runs and bandCache.n==nRuns and bandCache.dx==dx and bandCache.dz==dz
        and bandCache.s==s and bandCache.c==c and bandCache.scale==scale and bandCache.inv==inv
        and bandCache.originY==originY and bandCache.lift==lift and bandCache.ts==ts and bandCache.tc==tc
        and bandCache.w==w and bandCache.h==h and bandCache.W==W and bandCache.H==H then
        return bands
    end
    local sx,sy=scale*W/w,scale*H/h
    local x,y=W*.5,H*originY
    local left,right=bands.left,bands.right
    local lastBand=floor((H-1)/8)
    bands.last=lastBand
    for i=0,lastBand do left[i],right[i]=huge,-huge end
    -- pool() offsets at most .043 and .076 cells in the two axes.
    local padX,padY=2+.044*sx,2+.077*sy
    local turnBox=turn and Mesh.turnBox
    for r=1,nRuns do
        local run=runs[r]
        local l,rn,z0,z1=run.x-dx,run.right-dx,run.z-dz,run.z-dz+1
        if turnBox then l,rn,z0,z1=turnBox(cam,l,rn,z0,z1) end
        local k0=max(.25,1-inv*(z0*c-lift*s))
        local k1=max(.25,1-inv*(z1*c-lift*s))
        local a=min(W-1,x+min(l/k0,l/k1)*sx-padX)
        local b=max(0,x+max(rn/k0,rn/k1)*sx+padX)
        local lo,hi=z0*s+lift*c,z1*s+lift*c
        local top=y+min(lo/k0,lo/k1)*sy-padY
        local bottom=y+max(hi/k0,hi/k1)*sy+padY
        local first=max(0,min(lastBand,floor(top/8)))
        local last=max(0,min(lastBand,floor(bottom/8)))
        for i=first,last do
            if a<left[i] then left[i]=a end
            if b>right[i] then right[i]=b end
        end
    end
    bandCache.runs,bandCache.n,bandCache.dx,bandCache.dz=runs,nRuns,dx,dz
    bandCache.s,bandCache.c,bandCache.scale,bandCache.inv=s,c,scale,inv
    bandCache.originY,bandCache.lift,bandCache.ts,bandCache.tc=originY,lift,ts,tc
    bandCache.w,bandCache.h,bandCache.W,bandCache.H=w,h,W,H
    bands._version=bands._version+1
    return bands
end
function Water.warmup(source,language)
    if not mirror then
        mirror=G.newShader((language or "").."#define MIRROR_PASS\n"..source)
        mirrorState.shader=nil
    end
end
function Water.render(g,mesh,actors,gate,cam,centre,w,h,t,source,walker,props)
    local wt=g.water
    if not wt then return end
    local dx,dz=.775*w/cam[3]+1,1.52*h/cam[3]+1
    if cam.reach then dx,dz=max(dx,cam.across+1),max(dz,cam.reach+1) end
    if cam.turn then dx,dz=Mesh.turnReach(cam,dx,dz) end
    local cx,cz=centre[1],centre[2]
    if wt.x>cx+dx or wt.X+1<cx-dx or wt.z>cz+dz or wt.Z+1<cz-dz then return end
    if wt.low and not Water.visible(wt.runs,cam,centre,w,h,wt.low,wt.high) then return end
    if not mirror then Water.warmup(source) end
    local W,H=ceil(w*.25),ceil(h*.25)
    reflected=Targets.fit(reflected,W,H)
    mirrorTarget[1]=reflected
    G.setCanvas(mirrorTarget)
    G.clear(0,0,0,0,0,1)
    G.setDepthMode("lequal",true)
    G.setBlendMode("replace","premultiplied")
    G.setShader(mirror)
    local st=mirrorState
    local fresh=st.shader~=mirror
    if fresh then
        st.shader=mirror
        st.hasTurn=mirror:hasUniform("viewTurn")
    end
    mirror:send("repeated",false)
    local sw,sh=g.texture:getDimensions()
    if fresh or st.sw~=sw or st.sh~=sh then
        uSheet[1],uSheet[2]=sw,sh
        mirror:send("sheetSize",uSheet)
        st.sw,st.sh=sw,sh
    end
    if fresh or st.cx~=cx or st.cz~=cz then
        mirror:send("centre",centre)
        st.cx,st.cz=cx,cz
    end
    local lift=cam.lift
    if fresh or st.lift~=lift then
        mirror:send("eyeLevel",lift)
        st.lift=lift
    end
    local ox,oz=g.originX,g.originZ
    if fresh or st.ox~=ox or st.oz~=oz then
        uOffset[1],uOffset[2]=ox,oz
        mirror:send("worldOffset",uOffset)
        st.ox,st.oz=ox,oz
    end
    local originY=cam.originY
    if fresh or st.originY~=originY then
        mirror:send("originY",originY)
        st.originY=originY
    end
    local c1,c2,c3,c4=cam[1],cam[2],cam[3]*H/h,cam[4]
    if fresh or st.c1~=c1 or st.c2~=c2 or st.c3~=c3 or st.c4~=c4 then
        uCam[1],uCam[2],uCam[3],uCam[4]=c1,c2,c3,c4
        mirror:send("camera",uCam)
        st.c1,st.c2,st.c3,st.c4=c1,c2,c3,c4
    end
    if st.hasTurn then
        local turn=cam.turn or noTurn
        local t1,t2=turn[1],turn[2]
        if fresh or st.t1~=t1 or st.t2~=t2 then
            mirror:send("viewTurn",turn)
            st.t1,st.t2=t1,t2
        end
    end
    if fresh or st.W~=W or st.H~=H then
        uRes[1],uRes[2]=W,H
        mirror:send("resolution",uRes)
        st.W,st.H=W,H
    end
    mirror:send("moment",t)
    local wx,wz=walker[1],walker[2]
    if fresh or st.wx~=wx or st.wz~=wz then
        mirror:send("walkAt",walker)
        st.wx,st.wz=wx,wz
    end
    local minX,maxX=max(wt.x-3,cx-dx),min(wt.X+4,cx+dx)
    local minZ,maxZ=max(wt.z-4,cz-dz),min(wt.Z+4,cz+dz)
    uBounds.minX,uBounds.maxX,uBounds.minZ,uBounds.maxZ=minX,maxX,minZ,maxZ
    -- The same near to far order as the main view (renderer.lua).
    uBounds.cam,uBounds.centre,uBounds.scale,uBounds.w,uBounds.h=cam,centre,c3,W,H
    uBounds.wet=g.hasCanopy and Water.mirrorBands(wt.runs,cam,centre,w,h,W,H)
    Instances.draw(g,mirror,true,false,uBounds)
    Mesh.drawBounds(mesh,g,minX,maxX,minZ,maxZ,nil,"casters")
    G.setDepthMode("less",true)
    if gate then G.draw(gate) end
    if actors then G.draw(actors) end
    Instances.draw(props,mirror,true,false,uBounds)
    G.discard(false,true)
    return reflected
end
function Water.disposeField(release)
    bandCache.runs=nil
    mirrorState.shader=nil
    mirrorTarget[1]=nil
    distBuf,depthBuf,flagBuf={},{},{}
    release(mirror,reflected)
end
return Water
