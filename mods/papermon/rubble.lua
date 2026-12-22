-- Adjacent loose rocks have separate silhouettes, unlike the lips of
-- a plateau. Share one closed model per profile. Its visible facets
-- project onto the stone's own artwork without the painted drop shadow.
local _,module=...
local I,Art=module("instances"),module("art")
local R={}
local function boulder(phase,small,stone)
    return function(m)
        local function point(h,r,j)
            local a=j*math.pi/5
            local d=r*(1+.11*math.cos(3*a+phase)+.073*math.sin(5*a+phase))
            local x,z=d*math.sin(a),d*math.cos(a)
            local y=r==0 and h or h*(1+.17*x-.198*z+(h>.3 and .12 or .048)*math.cos(3*a+phase))
            if stone then
                local dx,dz=(x+.078*h)*stone[3],(z-.064*h)*stone[3]
                local u=(stone[5]+stone[7]*x)/16
                local v=(stone[6]+stone[8]*(.293-y+.37*z))/16
                return {{(stone[1]+dx)/16,y*stone[4]/16,(stone[2]+dz)/16},u,v}
            end
            local u=small and .443+.52*x or .54+.71*x
            local v=small and .582-.267*y+.207*z or .626-.466*y+.32*z
            return {{x+.078*h,y,z-.064*h},u,v}
        end
        local function face(a,b,c,light)
            m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],light)
        end
        local cap,base=point(.668,0,0),point(.003,0,0)
        local upper,mid,lower={},{},{}
        for j=0,9 do
            upper[j]=point(.468,.293,j)
            mid[j]=point(.235,.442,j)
            lower[j]=point(.003,.421,j)
        end
        for j=0,9 do
            local k=(j+1)%10
            face(cap,upper[k],upper[j],1.09)
            face(upper[j],upper[k],mid[j],1.06)
            face(mid[j],upper[k],mid[k],1.02)
            face(mid[j],mid[k],lower[j],.93)
            face(lower[j],mid[k],lower[k],.91)
            face(base,lower[j],lower[k],.87)
        end
    end
end
local profiles={boulder(.39),boulder(1.09),boulder(2.84)}
local fragment=boulder(2.3,true)

function R.place(g,x,z,u,v,size,rise,small)
    local bias=math.sin((x+(g.originX or 0))*63.123+(z+(g.originZ or 0))*98.1)*42313.74%1
    local build=small and fragment or profiles[1+math.floor(bias*3)]
    local step=rise*(.933+.137*bias)
    I.place(g,build,x+.5,0,z+.49,size,step,.986*size,u,v,1.025)
    g:contact(x+.5,z+.52,.79*size,.72*size,.69)
end

-- A pile has several lit crowns separated by dark outlines. Sampling
-- the entire tile for one rock projects those outlines across its top.
-- Each member gets a separate closed surface and a crop inside its rim.
-- Rows give the local centre, diameter, height and native material crop.
local function heap(rows)
    local models={}
    for i,row in ipairs(rows) do models[i]=boulder(1.47*i,false,row) end
    return function(m) for _,build in ipairs(models) do build(m) end end
end
local broken=heap({
    {4.17,4.95,7.89,6.39,4.07,3.54,4.19,3.06},
    {10.69,5.18,8.52,7.06,10.6,3.95,5.1,3.89},
    {7.49,10.28,11.06,10.36,6.62,10.74,6.93,4.52}
})
local quartet=heap({
    {4.62,4.65,7.37,8.1,4.76,3.21,5.02,4.46},
    {10.76,5.64,8.01,8.94,10.79,5.95,5.34,4.22},
    {4.47,10.47,8.88,8.6,4.19,10.33,5.46,4.87},
    {10.95,11,7.98,7.18,10.81,12.41,4.41,3.24}
})
local trio=heap({
    {6.86,5.41,11.22,8.95,7.45,5.43,7.47,4.1},
    {3.41,11.78,5.54,4.43,2.84,12.4,3.78,2.91},
    {11.16,11.31,7.71,6.12,11.51,12.11,4.66,3.52}
})
local shards=heap({
    {5.96,5.37,8.31,7.43,6.14,4.7,4.06,3.12},
    {11.64,5.45,6.27,5.81,11.45,5.59,2.44,3.21},
    {3.84,11.02,6.48,5.32,3.18,10.56,3.31,3.33},
    {10.21,10.99,8.91,7.66,9.43,9.88,5.17,3.42}
})
-- Two extra banks place these same clusters over a different material.
-- Matching the centre of each crown keeps the sandy and blue margins
-- off the facets even when the path behind the cluster changes.
local clusters={
    basalt=heap({
        {8.29,5.93,11.44,9.24,8.48,5.87,7.27,5.34},
        {3.53,11.46,6.35,5.77,3.55,11.89,4.27,3.44},
        {11.6,11.56,7.54,6.59,11.63,12.33,4.91,3.52}
    }),
    ochre=heap({
        {9.42,5.91,11.31,9.81,9.05,4.75,6.21,5.22},
        {3.95,9.02,6.49,5.89,3.43,7.74,4.08,3.19},
        {7.74,11.77,7.99,6.39,7.15,11.68,4.82,2.24}
    })
}
local function pieces(ts,t)
    if not t then return end
    if t.coarse~=nil then return t.coarse end
    local function px(i,j) return Art.pixel(ts,t,i,j) end
    local a,b=px(4,1),px(7,7)
    if a==px(4,2) and a==px(10,4) and a==px(3,9) and a==px(10,11)
        and a~=b and b==px(5,5) then t.coarse=quartet
    elseif px(7,4)==px(12,10) and px(7,4)==px(3,11) and px(12,10)==px(11,11)
        and px(6,10)==px(7,10) and px(5,7)~=px(6,10) and px(7,4)~=px(5,7) then t.coarse=trio
    elseif px(6,3)==px(10,4) and px(6,3)==px(2,9) and px(6,3)==px(7,9)
        and px(5,3)~=px(6,3) and px(5,3)==px(9,8) and px(5,3)==px(8,9) then t.coarse=shards
    else t.coarse=false end
    return t.coarse
end

local function pile(g,model,x,z,u,v)
    I.place(g,model,x,0,z,1,1,1,u,v,1.04)
    g:contact(x+.5,z+.54,.89,.81,.81)
end

-- A closed stone gate is a two-cell ridge. Give each strip its
-- own height and shoulder, with a continuous projection of the two
-- original cliff stamps across the crest. Both cells stay on the path.
local ridge={
    {.027,.26,.44,.173},{.212,.488,.54,.878},{.426,.426,.43,1.141},
    {.682,.482,.48,.834},{.881,.435,.54,.985},{1.015,.452,.41,1.226},
    {1.264,.443,.45,.802},{1.447,.461,.35,.907},{1.674,.44,.48,.734},
    {1.867,.391,.50,.546},{1.978,.183,.48,.11}
}
local function barrier(m,g,x,z)
    local function face(a,b,c,light)
        m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],light)
    end
    local prev
    for i,strip in ipairs(ridge) do
        local d,r,u,h=unpack(strip)
        local function pt(a,b)
            local X,Y=.5+r*a,b*h
            return {{x+X,Y,z+d},x+.5+.813*(X-.5),z+.291+.773*d-.219*Y}
        end
        local row={pt(-1,0),pt(-.956,.46),pt(-.533,.786),pt((u-.5)/r,1),
            pt(.641,.678),pt(.891,.429),pt(1,0)}
        if prev then
            for j=1,6 do
                face(prev[j],prev[j+1],row[j],1.072)
                face(row[j],prev[j+1],row[j+1],1.061)
            end
        end
        if not prev or i==#ridge then
            local anchor=pt(0,0)
            for j=1,6 do
                if prev then face(row[j],row[j+1],anchor,1.12)
                else face(row[j+1],row[j],anchor,.98) end
            end
        end
        prev=row
    end
    g:contact(x+.5,z+.51,.786,.864,.731)
    g:contact(x+.5,z+1.49,.786,.864,.731)
end
-- The same cave stones are printed over different floors, sometimes
-- baked into the background instead of stored as an overlay. Compare
-- just the silhouette, excluding every pixel of the plain cave floor.
function R.caveSkin(ts,id)
    if id==0x282 or id==0x283 then return id end
    local t=Art.tile(ts,id)
    if not t then return end
    if t.caveSkin~=nil then return t.caveSkin end
    local floor=Art.tile(ts,0x281)
    local function matches(ref)
        if not (floor and ref) then return end
        local n=0
        for j=0,15 do for i=0,15 do
            local color=Art.pixel(ts,ref,i,j)
            if color~=Art.pixel(ts,floor,i,j) then
                if color~=Art.pixel(ts,t,i,j) then return false end
                n=n+1
            end
        end end
        return n>=64
    end
    t.caveSkin=matches(Art.tile(ts,0x282)) and 0x282 or matches(Art.tile(ts,0x283)) and 0x283 or false
    return t.caveSkin
end

-- Find the unobstructed floor that retains the most exposed pixels.
-- Ice borders can run underneath an entire row of stones.
local function caveSoil(g,c)
    local geology=g.geology
    local stamp=c.overprint
    if geology.soils[stamp] then return geology.soils[stamp] end
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,stamp)
    local best,soil=0,geology.floor
    for id in pairs(geology.floors) do
        local ref=Art.tile(ts,id)
        local n=0
        for j=0,15 do for i=0,15 do
            if Art.pixel(ts,t,i,j)==Art.pixel(ts,ref,i,j) then n=n+1 end
        end end
        if n>best or n==best and id<soil then best,soil=n,id end
    end
    geology.soils[stamp]=soil
    return soil
end
function R.cave(m,g,x,z,c,rim,light)
    if c.overprint then c.soil=caveSoil(g,c) end
    local a,b=g:sampleOr(c.soil or g.geology.floor,x,z)
    if not (c.overprint and rim(m,g,x,z,c,a,b)) then m:floor(x,z,1,1,0,a,b,light) end
    if c.stopper then
        if c.stopper=="head" then barrier(m,g,x,z) end
        return
    end
    local mid=c.rockSkin or c.mid
    local u,v=x,z
    if c.rockSkin then u,v=g:sampleOr(c.rockSkin,x,z) end
    local small=mid==0x283
    local cluster=clusters[c.cluster] or small and pieces(g.sources[c.pair],Art.tile(g.sources[c.pair],mid))
    if cluster and not c.tower then return pile(g,cluster,x,z,u,v) end
    R.place(g,x,z,u,v,small and .95 or 1.046,c.tower and 1.26 or small and .788 or .984)
end

-- Some floor banks contain heaps on exposed earth. Match both the
-- occupied artwork and its soil palette before selecting the substrate.
local brightStone={[0x29b]=0x29c,[0x2a2]=0x293,[0x2a3]=0x294,[0x2a4]=0x2b0}
function R.debris(g,x,z,id,fill)
    if brightStone[id] and g.primary=="pewter_gym" then
        fill(x,z,1,1,brightStone[id])
        R.place(g,x,z,x,z,1.02,.96,false)
        g:at(x,z).stamp="gravel"
        return true
    end
    if id~=0x2cb and id~=0x2cc then return end
    local ts=g.sources[g.primary]
    local earth,t=Art.tile(ts,0x2c1),Art.tile(ts,id)
    if not earth or not t then return end
    local small=id==0x2cb
    if t.debris==nil then
        local soil=Art.pixel(ts,t,1,1)
        local a,b=Art.pixel(ts,t,6,7),Art.pixel(ts,t,7,7)
        local n=0
        for j=0,15,2 do for i=0,15,2 do
            if Art.pixel(ts,earth,i,j)==soil then n=n+1 end
        end end
        t.debris=n>45 and soil~=a and soil~=b and a~=b and a==Art.pixel(ts,t,5,8)
            and b==Art.pixel(ts,t,9,8) and a==Art.pixel(ts,t,small and 8 or 3,small and 7 or 12)
    end
    if not t.debris then return end
    fill(x,z,1,1,0x2c1)
    if small then
        R.place(g,x,z,x,z,.64,.59,true)
    else
        pile(g,broken,x,z,x,z)
    end
    return true
end
-- Cairns have wide feet and a sequence of tapered, overlapping
-- strata. Reuse the stone palette of each band across its rim and
-- crown. The end courses exclude the baked shadow and path pixels.
local stack={
    {15.65,14.89,0,13.63,46,60.57},
    {16.21,12.77,11.31,21.14,38.94,47.87},
    {15.33,10.66,19.05,27.23,31.43,39.12},
    {16.19,13.39,25.08,37.22,21.11,31.49},
    {15.54,10.02,35.04,43.97,13.34,21.91},
    {15.86,6.70,42.26,49.12,6.5,12.91},
    {16.20,4.41,47.69,53.79,1.3,6.33}
}
local function cairn(m)
    local function face(a,b,c,k)
        m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],k)
    end
    for level,band in ipairs(stack) do
        local x,r,low,high,t,v=unpack(band)
        local function pt(i,f,h)
            local a=i*math.pi/6+level*.393
            local k=f*(1+.054*math.sin(3*a+level)+.06*math.cos(5*a))
            local X,Z=math.sin(a)*k,math.cos(a)*k
            local y=low+(high-low)*(h+.043*f*math.cos(3*a-level))
            return {{(x-16+X*r)/16,y/16,Z*.795*r/16},
                (x+.861*r*X)/16,(t+(v-t)*(.151+.76*(1-h)+Z*.172))/16}
        end
        local last={}
        local bottom,upper=pt(0,0,.03),pt(0,0,1.07)
        local ends={{.764,.047,.89},{1,.315,.97},{.96,.68,1.045},{.642,.923,1.072}}
        for ix,w in ipairs(ends) do
            local ring={}
            for i=0,11 do ring[i]=pt(i,w[1],w[2]) end
            for i=0,11 do
                local j=(i+1)%12
                if ix==1 then face(bottom,ring[i],ring[j],.77)
                else
                    face(ring[i],ring[j],last[i],w[3])
                    face(last[i],ring[j],last[j],w[3])
                end
                if ix==#ends then face(upper,ring[j],ring[i],1.09) end
            end
            last=ring
        end
    end
end

-- Loose rocks are recoloured and printed over several different
-- paths. Compare the entire silhouette, permitting a one-to-one
-- palette substitution and ignoring the exposed background pixels.
function R.loose(ts,id)
    local t=Art.tile(ts,id)
    if not t then return false end
    if t.loose~=nil then return t.loose end
    t.loose=false
    local ref=Art.tile(ts,0x9f)
    if not ref then return false end
    local bg=Art.pixel(ts,ref,0,0)
    local forward,reverse={},{}
    local count=0
    for j=0,15 do for i=0,15 do
        local a=Art.pixel(ts,ref,i,j)
        if a~=bg then
            local b=Art.pixel(ts,t,i,j)
            if b<0 or forward[a] and forward[a]~=b or reverse[b] and reverse[b]~=a then return false end
            if not forward[a] then count=count+1 end
            forward[a],reverse[b]=b,a
        end
    end end
    t.loose=count>=4
    return t.loose
end

local function soil(g,x,z,c)
    local ts=g.sources[c.pair]
    local t,ref=Art.tile(ts,c.mid),Art.tile(ts,0x9f)
    local bg=Art.pixel(ts,ref,0,0)
    local best,mid=0,1
    local function score(id)
        local tile=Art.tile(ts,id)
        if not tile or tile==t then return end
        local hits=0
        for j=0,15 do for i=0,15 do
            if Art.pixel(ts,ref,i,j)==bg and Art.pixel(ts,t,i,j)==Art.pixel(ts,tile,i,j) then hits=hits+1 end
        end end
        if hits>best then best,mid=hits,id end
    end
    for _,offset in ipairs({{0,1},{-1,0},{1,0},{0,-1}}) do
        local n=g:at(x+offset[1],z+offset[2])
        if n and n.pair==c.pair and n.coll==0 and not n.void then score(n.mid) end
    end
    -- Intact grass, path and sand swatches for enclosed clusters.
    for _,id in ipairs({1,0xe0,0x115,0x207,0x385}) do score(id) end
    return mid
end

function R.outdoors(g,x,z,c)
    if c.infill then return end
    if c.coll==7 and R.loose(g.sources[c.pair],c.mid) then
        c.infill,c.gardenRock=soil(g,x,z,c),true
        return
    end
    if c.pair~="general__rom_082d5064" then return end
    if c.mid~=0x2c0 then return end
    for j=0,3 do for i=0,1 do
        if g:mid(x+i,z+j)~=c.mid+i+8*j then return end
    end end
    for j=0,3 do for i=0,1 do
        g:at(x+i,z+j).infill=j==0 and 1 or j==1 and 0xd1 or 0xd9
    end end
    if g:mid(x-1,z+3)==0x2c2 then g:at(x-1,z+3).infill=0xd8 end
    if g:mid(x+2,z+3)==0x2ca then g:at(x+2,z+3).infill=0xda end
    c.cairn=true
end
function R.draw(g,x,z,c)
    if c.gardenRock then return R.place(g,x,z,x,z,1.045,.887) end
    I.place(g,cairn,x+1,0,z+2.93,1,1,1,x,z)
    g:contact(x+1,z+3,1.94,1.44,.78)
end
return R
