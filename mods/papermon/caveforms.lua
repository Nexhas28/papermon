-- Shared cave motifs. The same numeric slot can hold a wall, a sign,
-- water or empty sky in different banks. Resolve the bank and behaviour
-- first. Multi-cell inscriptions keep a single unbroken reading surface.
local _,module=...
local P,Art=module("parts"),module("art")
local Water,L=module("water"),module("ladders")
local C,Rubble=module("contour"),module("rubble")
local Craters=module("craters")
local F={}
local ember="general__rom_082d4fec"
local quartz="general__rom_082d501c"
local ochre="general__rom_082d4e0c"
function F.fill(pair,top)
    return pair==ochre and 0x302 or top
end
local ice="general__rom_082d4e24"
local moss="general__rom_082d4e54"
local trimmed=0x2b6
-- The rear edge runs underneath the stone. Ice and moss recolour
-- parts of its silhouette. Other banks must match the plain stone.
function F.trimmedStone(pair,ts)
    if pair==ice or pair==moss or Rubble.caveSkin(ts,trimmed)==0x283 then return trimmed end
end

-- A few rows above the walkable edge depict the far side of the
-- cliff (or the water behind it). Use real cap texels there, keeping
-- the original transition into the floor at its exact pixel offset.
local function inks(ts,t)
    if not t.inks then
        local colors={}
        for j=0,15 do for i=0,15 do colors[Art.pixel(ts,t,i,j)]=true end end
        t.inks=colors
    end
    return t.inks
end
local function rearDepth(ts,t,top,floor)
    local rock,soil=inks(ts,top),inks(ts,floor)
    local outside,crest=0,0
    for j=0,8 do
        local ground=0
        for i=0,15 do
            local color=Art.pixel(ts,t,i,j)
            if soil[color] then ground=ground+1
            elseif rock[color] then crest=crest+1
            elseif j==0 then outside=outside+1 end
        end
        -- A rear border starts with distant scenery, passes through
        -- rock and blends into the floor. Keep the near half intact.
        if j==0 and outside<4 then return false end
        if j>=2 and ground>8 then
            return crest>=8 and math.ceil(j/2)/16
        end
    end
    return false
end
-- The border also marks a drop behind the floor. Level changes stop
-- here, and rock to the north stands on the ground beyond it.
function F.rearRim(ts,id,top,floor)
    local t,a,b=Art.tile(ts,id),Art.tile(ts,top or 0x291),Art.tile(ts,floor or 0x281)
    if not t or not a or not b or t==b then return false end
    t.rearDepth=t.rearDepth or {}
    local depths=t.rearDepth[a] or {}
    t.rearDepth[a]=depths
    if depths[b]==nil then depths[b]=rearDepth(ts,t,a,b) end
    return depths[b]
end
function F.rim(m,g,x,z,c,a,b)
    if not c.plate or g.geology.built then return end
    local ts=g.sources[c.pair]
    -- Recovered ground under a stone needs the same cut as the
    -- exposed strip. Keep the lower slice in its clean floor swatch.
    local depth=F.rearRim(ts,c.soil or c.mid,g.geology.top,g.geology.floor)
    if not depth then return end
    local u,v=g:sample(g.geology.top,c.pair)
    if not u then return end
    m:floor(x,z,1,depth,0,u,v)
    m:floor(x,z+depth,1,1-depth,0,a or x,(b or z)+depth,1.09)
    return true
end

local function crag(c,cap,face,scale)
    c.cliff,c.crag=true,true
    c.rockTop,c.rockFace,c.rockScale=cap,face,scale
    return true
end
local function part(c,name)
    c.form=name
    return true
end

local function plaque(g,x,z,c)
    local id=c.mid
    if c.pair==ember and id==0x350 and g:mid(x+1,z)==0x351 and g:mid(x+2,z)==0x352 then
        c.width=3
        for i=1,2 do part(g:at(x+i,z),"base") end
    elseif (c.pair==ember and id==0x353) or (c.pair==quartz and id==0x2c0 and c.beh==0x20) then
        c.width=1
    elseif c.pair==ember and id==0x35c and g:mid(x,z+1)==0x302
        or c.pair==quartz and id==0x353 and g:mid(x,z+1)==0x35b then
        -- A wall inscription straddles the cliff and the walkable cell
        -- below. Keep the cliff in the contour and strip both overprints.
        g:at(x,z+1).entry=true
        c.panel=true
        return crag(c)
    else return end
    return part(c,"tablet")
end
local function strata(c,id)
    if c.pair==ember then
        if id==0x306 or id==0x307 or id>=0x310 and id<=0x312 or id>=0x318 and id<=0x31a
            or id>=0x343 and id<=0x345 or id>=0x34b and id<=0x34d then
            return crag(c,0x311,0x319,.75)
        elseif id>=0x313 and id<=0x317 or id>=0x31b and id<=0x31d then
            return crag(c,0x314,0x31c,.43)
        elseif id>=0x32e and id<=0x33a or id==0x360 or id==0x361 then
            return crag(c)
        end
    elseif c.pair==quartz then
        if id==0x2b7 then return part(c,"sky") end
        if id==0x338 then return part(c,"depth") end
        if id==0x317 then
            c.stone,c.soil,c.cluster=true,0x32c,"basalt"
            return true
        end
        if id>=0x308 and id<=0x30d or id==0x310 or id==0x312 or id==0x314 or id==0x316
            or id==0x31a or id==0x31b or id==0x340 or id>=0x323 and id<=0x336 or id==0x339 or id==0x33a then
            return crag(c,0x32c,0x30c,.61)
        elseif id==0x30e or id==0x30f or id==0x313 or id==0x315 or id>=0x318 and id<=0x31d then
            return crag(c)
        end
    elseif c.pair==ochre then
        if id==0x2b7 then
            c.stone,c.soil,c.cluster=true,0x2fc,"ochre"
            return true
        end
        if id==0x2e4 or id==0x2e5 or id>=0x308 and id<=0x31a then
            return crag(c,0x302,0x299)
        end
    elseif c.pair==ice or c.pair==moss then
        if id==trimmed then
            c.stone,c.rockSkin,c.overprint=true,0x283,id
            return true
        end
        if id==0x2fe or id==0x2ff or id==0x29d or id==0x306 or id==0x31d or id==0x348 then
            c.wetCorner=id==0x2fe or id==0x2ff
            return crag(c)
        end
    end
end

-- Layered rock has no cardinal edge table. Expose the same relief
-- band to the full-layout solver before the visible patch is built.
function F.bandScale(pair,id)
    local c={pair=pair}
    strata(c,id)
    return c.rockScale
end

-- A trickle of water embedded in a wall spans four cells. Confirm
-- the painted stream reaches the pool on both sides before separating
-- the rock, wet floor and moving water. Other banks reuse the indices.
local function spring(g,x,z,c)
    local ts=g.sources[c.pair]
    local function shows(i,j,id)
        local n=g:at(i,j)
        return n and (n.mid==id or n.pair==c.pair and Art.twin(ts,Art.tile(ts,n.mid),{id}))
    end
    if not (shows(x,z,0x2ee) and shows(x+1,z,0x2ef) and shows(x,z+1,0x2f6) and shows(x+1,z+1,0x2f7)) then return end
    local col=Art.pixel(ts,Art.tile(ts,0x2ee),15,15)
    if not col or col<=0 or col%256<=math.floor(col/65536)%256+48 then return end
    if Art.pixel(ts,Art.tile(ts,0x2ef),0,15)~=col or
        Art.pixel(ts,Art.tile(ts,0x2f6),13,1)~=col or Art.pixel(ts,Art.tile(ts,0x2f7),2,1)~=col then return end
    local right=g:at(x+1,z)
    c.outlet,c.springWall,right.springWall=true,true,true
    crag(right)
    part(g:at(x,z+1),"spring")
    part(g:at(x+1,z+1),"spring")
    return crag(c)
end
function F.plan(g,x,z,c)
    if c.form or c.entry then return true end
    local id=c.mid
    if c.beh==0x66 and id==0x286 then return part(c,"pit") end
    if c.beh==8 and Craters.plan(g,x,z,c) then return true end
    if c.beh==0x28 then return part(c,"pool") end
    if g.springs and c.coll==0 and (g:behavior(x-1,z)==0x28 or g:behavior(x+1,z)==0x28) then
        return part(c,"poolEdge")
    end
    if c.beh==0x39 or c.beh==0x3b or
        id==0x2b9 and g:behavior(x-1,z)==0x3b and g:behavior(x,z+1)==0x39 or
        id==0x2b0 and g:behavior(x+1,z)==0x3b and g:behavior(x,z-1)==0x39 then
        c.sideLedge=c.beh==0x39
        g.ledges=g.ledges or {}
        g.ledges[#g.ledges+1]={c,x,z}
        return part(c,"ledge")
    end
    if c.coll~=7 then return end
    if spring(g,x,z,c) or c.springWall then return true end
    if id==0x2c9 or id==0x319 and c.pair==ochre then
        if g:behavior(x,z-1)==0x65 and g:mid(x-1,z)==id-1 and g:mid(x+1,z)==id+1 then
            c.beacon=true
            g:glow(x+.5,z-7/16,22/16,17/16,.47,.29,.094)
            return crag(c)
        end
    end
    if id==0x2c8 or id==0x2ca then return crag(c) end
    if id==0x354 and c.pair==ember or id==0x347 and c.pair==quartz then
        return part(c,"pedestal")
    end
    return plaque(g,x,z,c) or strata(c,id)
end

-- Jump behaviour also occurs on the lip of an impassable rock mass.
-- Wait until both neighbours are classified. Splitting a continuous
-- cliff here would insert a freestanding ledge between two wall rows.
local ledgeRise=3/16
function F.join(g)
    for _,q in ipairs(g.ledges or {}) do
        local c,x,z=unpack(q)
        local a,b=g:at(x,z-1),g:at(x,z+1)
        if c.beh==0x3b and a and a.crag and b and b.crag then
            c.form=nil
            crag(c)
        else
            g:stand(x,z,ledgeRise)
        end
    end
end

-- Keep a multicolour cliff and its transition into the ordinary bank
-- on one surface. A painted lip can separate the walk from the first
-- full row of the lower layer.
local function scaledRock(g,x,z)
    local c=g:at(x,z)
    return c and c.rockScale
end
function F.relief(g,x,z,c)
    if c.crag and not (c.mouth or c.panel or c.outlet or c.springWall or c.plate) then
        for j=z-1,z+1 do for i=x-1,x+1 do
            if scaledRock(g,i,j) then c.layered=true;return end
        end end
        local north,south=g:at(x,z-1),g:at(x,z+1)
        if north and north.climb and south and south.crag and scaledRock(g,x,z+2) then
            c.layered=true
            return
        end
    end
    -- Leave a descending ladder or pit visible behind the north lip.
    local function opening(i,j)
        local n=g:at(i,j)
        return n and (n.form=="pit" or n.shaft)
    end
    local left,middle,right=opening(x-1,z-1),opening(x,z-1),opening(x+1,z-1)
    local sw,se=opening(x-1,z),opening(x+1,z)
    if left or middle or right or sw or se then
        c.heights={(left or middle) and .295 or 1,(middle or right) and .295 or 1,se and .295 or 1,sw and .295 or 1}
    end
end

-- A summit stamp has sky painted into the gaps between boulders.
-- Cut only that ink from the patch copy, so the sky seen through
-- the silhouette never receives the slope's shading or casts a shadow.
local function touchesSky(g,x,z)
    for j=z-1,z+1 do for i=x-1,x+1 do
        local n=g:at(i,j)
        if n and n.form=="sky" then return true end
    end end
end
function F.sky(m,g)
    local sky=g.geology.sky
    local u,v=g:sampleOr(sky.mid,sky.x,sky.z,sky.pair)
    -- Keep the backdrop below recessed ladders as well as the rock.
    m:floor(g.x0,g.z0,g.x1-g.x0+1,g.z1-g.z0+1,-1,u,v,1,9)
    local ink=g:pixel(sky.pair,sky.mid,0,0)
    for z=g.z0,g.z1 do for x=g.x0,g.x1 do
        local c=g:at(x,z)
        if c.mid==sky.mid and c.pair==sky.pair then
            c.form="sky"
        elseif (c.plate or c.crag and (c.layered or c.bankEdges)) and c.pair==sky.pair then
            local ts=g.sources[c.pair]
            local t=Art.tile(ts,c.mid)
            if t and inks(ts,t)[ink] and touchesSky(g,x,z) then
                g.padding=g.padding or {}
                for j=0,15 do for i=0,15 do
                    if Art.pixel(ts,t,i,j)==ink then
                        g.padding[#g.padding+1]={(x-g.x0)*16+i+.5,(z-g.z0)*16+j+.5,0,0,0,0}
                    end
                end end
            end
        end
    end end
end

-- A painted terrace can sit entirely inside a level part of the mesh.
-- Compare the two halves in each direction, excluding the outlines
-- and floor at the outer edges. A few flecks do not imply a slope.
local function reliefLight(g,c)
    local ts=g.sources and g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    if not t then return end
    if t.reliefLight~=nil then return t.reliefLight end
    local x,z,sum=0,0,0
    local corners={0,0,0,0}
    for j=0,15 do for i=0,15 do
        local ink=Art.pixel(ts,t,i,j)
        if not ink or ink<0 then t.reliefLight=false;return end
        local luma=.3*math.floor(ink/65536)+.6*(math.floor(ink/256)%256)+.1*(ink%256)
        if i>=2 and i<14 and j>=2 and j<14 then
            sum=sum+luma
            x=x+(i<8 and luma or -luma)
            z=z+(j<8 and luma or -luma)
        end
        if (i<4 or i>=12) and (j<4 or j>=12) then
            local k=(j<8 and 0 or 2)+(i<8 and 1 or 2)
            corners[k]=corners[k]+luma/16
        end
    end end
    -- Either flank can face the light. Fronts fall towards the south.
    -- A dark line above a pale floor is the return to level ground.
    local half=6*12
    x,z=x/half,math.max(0,z/half)
    local threshold=math.max(6,math.abs(x)*.5,z*.5)
    local function slope(d)
        local amount=math.max(0,math.abs(d)-threshold)
        return d<0 and -amount or amount
    end
    x,z=slope(x),slope(z)
    -- Limit the combined gain at corners. Darker courses already have
    -- deep shadows in their palette, so preserve more of their fill.
    local scale=math.max(10,math.abs(x)+z)
    local shadow=.44*math.min(1,sum/(2*half*105))
    local function corner(v)
        return 1+(v>0 and .26 or shadow)*v/scale
    end
    t.reliefLight={corner(x+z),corner(z-x),corner(x-z),corner(-x-z),tones=corners}
    return t.reliefLight
end

-- The grid plane is shared with paths, water and the foot of the
-- surrounding banks. Average only interior elevations. On an open
-- summit, the lower bands descend from the exposed walking surface.
local function bandPoint(g,x,z,light,index)
    local sum,level=0,nil
    local gain,count=0,0
    for j=z-1,z do for i=x-1,x do
        local q=g:at(i,j)
        if q and q.layered then
            sum=sum+(q.rockScale or 1)
            -- Match the lighting of continuous stone at a turn. A
            -- different tone on the other side indicates a new ledge.
            if light and light[index]~=1 then
                local other=reliefLight(g,q)
                local k=1+(x-i)+2*(z-j)
                if other and other[k]~=1 and math.abs(other.tones[k]-light.tones[index])<22 then
                    gain,count=gain+other[k],count+1
                end
            end
        else
            level=math.max(level or 0,q and q.plate or 0)
        end
    end end
    local y=level or (sum/4-(g.geology.sky and 1 or 0))*g.bankHeight
    return {x,y,z,count>0 and gain/count or 1}
end

-- The original stamp can contain several colours of rock, sky or a
-- corner of the adjacent landing. Preserve the whole stamp at 1:1.
function F.band(m,g,x,z)
    local c=g:at(x,z)
    local gains=reliefLight(g,c)
    local a,b=bandPoint(g,x,z,gains,1),bandPoint(g,x+1,z,gains,2)
    local e,d=bandPoint(g,x,z+1,gains,3),bandPoint(g,x+1,z+1,gains,4)
    -- Match the floor material where the painted rim runs into it.
    local light,kind=g.geology.sky and 1.03 or 1,21
    if c.rockScale==0 then light,kind=1.09,5 end
    m:tri(a,b,d,x,z,x+1,z,x+1,z+1,light,nil,kind)
    m:tri(a,d,e,x,z,x+1,z+1,x,z+1,light,nil,kind)
    local v=m.vertices
    for i,p in ipairs({a,b,d,a,d,e}) do C.rockLight(v[#v-6+i],p[4]) end
end

local function substrate(m,g,x,z,id)
    local u,v=g:sampleOr(id,x,z)
    m:floor(x,z,1,1,0,u,v,1.05)
end
-- The source contains a half-tile lip and its own floor. Fold the
-- original in the jump direction and taper only the ends of the run.
local function ledge(m,g,x,z,c)
    local side=c.sideLedge
    local first=#m.vertices+1
    local function endHeight(d)
        local n=g:at(x+(side and 0 or d),z+(side and d or 0))
        return n and n.form=="ledge" and n.sideLedge==side and ledgeRise or 0
    end
    local function band(a,b,ha,hb)
        local function point(i,j)
            local h=i==.5 and (j==a and ha or hb) or 0
            if side then return {x+1-i,h,z+j} end
            return {x+j,h,z+i}
        end
        for i=0,.5,.5 do
            if side then
                m:quad(point(i+.5,a),point(i,a),point(i,b),point(i+.5,b),x+.5-i,z+a,.5,b-a,1,nil,21)
            else
                m:quad(point(i,a),point(i,b),point(i+.5,b),point(i+.5,a),x+a,z+i,b-a,.5,1,nil,21)
            end
        end
    end
    band(0,.25,endHeight(-1),ledgeRise)
    band(.25,.75,ledgeRise,ledgeRise)
    band(.75,1,ledgeRise,endHeight(1))
    C.shadeFace(m,first,0,ledgeRise)
end

local function pigment(g,c,i,j)
    local ts=g.sources[c.pair]
    local color=Art.pixel(ts,Art.tile(ts,c.mid),i,j)
    return color and color>0 and color or 0x656572
end
local function sign(p,c,W)
    local offset=c.panel and 8 or 0
    local height=c.panel and 3.8 or 0
    local z=c.panel and 8 or 0
    local dark=pigment(p.g,c,0,offset)
    local mid=pigment(p.g,c,2,offset+1)
    local light=pigment(p.g,c,3,offset+3)
    p:case(.38,height,z+.65,W-.38,height+2.03,z+14.76,.86,dark,mid)
    p:case(.81,height+1.94,z+1.36,W-.81,height+10.67,z+9.7,.67,mid,light)
    -- Sloping glass, with physical cheeks and a continuous lower rail.
    local function at(a,y,b) return p:pt(a,y+height,b+z) end
    local l,r=.85,W-.85
    local a,b=at(l,10.81,9.25),at(r,10.81,9.25)
    local d,e=at(l,2.1,14.04),at(r,2.1,14.04)
    p:top(l,r,1.99+z,9.25+z,height+10.81,1,offset+.88,W-2,3.06,1.02)
    p:plane(a,b,e,d,.78,offset+4,W-1.56,10.72,1.115)
    p.m:triangle(a,d,at(l,1.97,9.25),dark)
    p.m:triangle(b,at(r,1.97,9.25),e,mid)
    p:box(.65,height+1.67,z+13.94,W-.65,height+2.25,z+14.55,dark)
    if not c.panel then p:foot(W*.5,9,W*.77,12,.64) end
end

local function socket(p,c)
    local dark=pigment(p.g,c,0,0)
    local mid=pigment(p.g,c,1,1)
    local pale=pigment(p.g,c,8,2)
    p:case(.48,0,.48,15.52,1.73,15.52,.83,dark,mid)
    p:case(1.03,1.62,1.03,14.97,4.67,14.97,.91,mid,pale)
    -- The open recess must not be sealed by the top of a box.
    local function rim(a,b,A,B)
        p:box(a,4.62,b,A,6.11,B,mid)
        p:top(a,A,b,B,6.13,a,b,A-a,B-b,1.03)
    end
    rim(1,1,15,5);rim(1,9,15,15);rim(1,5,6,9);rim(10,5,15,9)
    p:top(6,10,5,9,4.71,6,5,4,4,.72)
    p:support(1,1,6.13,-1.8)
    p:foot(8,8,14,14,.62)
end

function F.detail(m,g,x,z,c)
    local p=P.at(m,g,x,z)
    if c.outlet then
        local X,Z=x+1,z+1
        local below=g:at(x,z+1)
        local pool=c.springPool or below and below.plate or 0
        local lip=c.springLip
        local start=lip and lip[2] or .716
        local back=lip and Z-lip[3] or .089
        local function point(t,side)
            local y=start+(pool+.006-start)*t*(.24+.76*t)
            return {X+(.081-.042*t)*side,y,Z-back+(.235+back)*t}
        end
        local a=Water.stream(m,point,10,x+.949,z+.543,.10,.342)
        Water.ripple(m,a[1],pool+.017,a[3],0,.241,.75)
        g:glow(X,Z+.129,.75,.66,.013,.045,.099)
        return
    end
    if c.panel then return sign(p,c,16) end
end
function F.draw(m,g,x,z,c,light)
    local role=c.form
    if role=="crater" then return Craters.draw(m,x,z,c,light) end
    if role=="pit" then return L.pit(m,g,x,z,c) end
    if role=="sky" then return end
    if role=="depth" then return Water.tile(m,g,x,z,c,0x276) end
    if role=="spring" then return Water.tile(m,g,x,z,c,c.mid) end
    if role=="poolEdge" then return m:floor(x,z,1,1,0,x,z,1,2) end
    if role=="pool" then
        -- The source includes the rim and steam. The water material
        -- shades only blue texels, leaving the rock at its native width.
        return Water.tile(m,g,x,z,c)
    end
    if role=="ledge" then return ledge(m,g,x,z,c) end
    substrate(m,g,x,z,role=="pedestal" and 0x281 or 0x2fc)
    if role=="tablet" then sign(P.at(m,g,x,z),c,c.width*16)
    elseif role=="pedestal" then socket(P.at(m,g,x,z),c) end
end
return F
