-- Match the intact half of an overprinted cliff to the same rock bank.
-- Broad colour matching alone would also catch crates, rooftops and soil.
local _,module=...
local Art,Water,P=module("art"),module("water"),module("parts")
local C=module("contour")
local O={}
local faces={0x71,0x68,0x69,0x6a,0x70,0x72,0x73,0x75,0x78,0x79,0x7a,0x7b,0x7c,0x7d,0xb2,0xb3,0xba,0xbb}
-- A palette is scoped to its own tileset and released with it.
local function rockInk(ts)
    local crest=Art.tile(ts,0x71)
    if not crest then return end
    if not crest.palette then
        local colours={}
        for _,id in ipairs({0x71,0x7c}) do
            local sample=Art.tile(ts,id)
            if sample then
                for j=0,15 do for i=0,15 do colours[Art.pixel(ts,sample,i,j)]=true end end
            end
        end
        crest.palette=colours
    end
    return crest.palette
end
local function search(ts,t)
    if t.bedrock~=nil then return t.bedrock end
    -- Reject non-rock art cheaply. Shared colours can only advance
    -- a candidate to the spatial test, never force a match.
    local palette=rockInk(ts)
    if not palette then return false end
    local count=0
    for j=1,15,4 do for i=2,15,4 do
        if palette[Art.pixel(ts,t,i,j)] then count=count+1 end
    end end
    if count<6 then t.bedrock=false; return false end
    t.bedrock=Art.matchRock(ts,t,faces)
    return t.bedrock
end

function O.stamp(ts,id)
    if id<0x200 then return end
    local t=Art.tile(ts,id)
    return t and search(ts,t)
end

-- A roof can be painted over the cliff behind it. The rows above its
-- eave still repeat the rock of one stamp exactly. Only the ground
-- beside a corner may differ.
local function behind(ts,id)
    local t=Art.tile(ts,id)
    local palette=t and rockInk(ts)
    if not palette then return false end
    if t.eaveRock~=nil then return t.eaveRock end
    local most,match=5,false
    for _,face in ipairs(faces) do
        local ref=Art.tile(ts,face)
        for j=0,ref and 15 or -1 do
            local stone,same=0,true
            for i=0,15 do
                local ink=Art.pixel(ts,ref,i,j)
                if palette[ink] then
                    stone=stone+1
                    if ink~=Art.pixel(ts,t,i,j) then same=false;break end
                end
            end
            if not same or stone<8 then break end
            if j>=most then most,match=j+1,face end
        end
    end
    t.eaveRock=match
    return match
end

-- Ground edged by two rows of rock along its back drops away behind.
function O.rearRim(ts,id)
    local t=Art.tile(ts,id)
    local palette=t and rockInk(ts)
    if not palette then return false end
    if t.rearRim==nil then
        local edge,below=0,0
        for i=0,15 do
            for j=0,1 do if palette[Art.pixel(ts,t,i,j)] then edge=edge+1 end end
            for j=4,15 do if palette[Art.pixel(ts,t,i,j)] then below=below+1 end end
        end
        t.rearRim=edge==32 and below==0
    end
    return t.rearRim
end

-- A straight run of diagonal stamps must share a continuous bank
-- across corners, even where no two tiles have an edge in common.
local function direction(id)
    if id==0x27a then return -1 elseif id==0x27c then return 1 end
end
local function joins(g,x,z,id,d)
    return g:mid(x-d,z-1)==id or g:mid(x+d,z+1)==id
end
local function diagonal(m,g,x,z,c,d)
    Water.tile(m,g,x,z,c,0x273)
    local u,v=g:sampleOr(8,x,z,c.pair)
    local a,b=d==-1 and 1 or 0,d==-1 and 0 or 1
    -- The landward triangle extends underneath the bank. Retain the
    -- moving water right up to the seaward edge without a square patch.
    local function point(i,j) return {x+i,.006,z+j} end
    if d==-1 then
        m:tri(point(1,0),point(1,1),point(0,1),u+1,v,u+1,v+1,u,v+1,1,nil,5)
    else
        m:tri(point(0,0),point(1,1),point(0,1),u,v,u+1,v+1,u,v+1,1,nil,5)
    end
    local r,t=g:sampleOr(0x71,x,z,c.pair)
    local w,h=g:sampleOr(0x7c,x,z,c.pair)
    local rise=.81
    local function loop(i,j)
        local X,Z=x+i,z+j
        local pulse=math.sin((X+g.originX)*1.62+(Z+g.originZ)*2.65)
        local inside=g:at(X-(d==1 and 1 or 0),Z)
        local width=inside and inside.skirt and .758 or 0
        local top=rise+.053*pulse+width*.11
        local function pt(q,y)
            local extra=q*d<0 and -width*d or 0
            return {X+q+pulse*.038+extra,y,Z}
        end
        return {pt(-.556,0),pt(-.509,top-.24),pt(-.33,top),
            pt(.33,top),pt(.509,top-.24),pt(.556,0)}
    end
    local l,q=loop(a,0),loop(b,1)
    -- U runs along the bank on both slopes. Keep the same crest,
    -- bevel and wall bands as a straight section of the shore.
    m:quad(l[3],l[4],q[4],q[3],r,t,.78,1)
    local first=#m.vertices+1
    for i=1,2 do
        local V,H=i==1 and .309 or 0,i==1 and .691 or .309
        m:quad(l[i+1],q[i+1],q[i],l[i],w,h+V,1,H,1.04)
        m:quad(q[6-i],l[6-i],l[7-i],q[7-i],w,h+V,1,H,1.04)
    end
    local function close(ring,back)
        for i=2,5 do
            local j,k=i,i+1
            if back then j,k=k,j end
            m:tri(ring[1],ring[j],ring[k],w,h+1,w+(j-1)/5,h+math.abs(3.5-j)*.38,
                w+(k-1)/5,h+math.abs(3.5-k)*.38,1.04)
        end
    end
    local function separate(i,j)
        local tile=g:at(i,j)
        return not tile or tile.slant~=c.slant or tile.joinSlope
    end
    if separate(x-d,z-1) then close(l,true) end
    if separate(x+d,z+1) then close(q,false) end
    C.shadeFace(m,first,0,rise)
    g:contact(x+.5,z+.55,.88,.84,.49)
    c.diagonal=true
end

-- Old masonry can be combined with a cliff face. The two halves of
-- each column occupy different rows of the source sheet.
local function gateway(g,x,z,c)
    if c.pair~="general__rom_082d507c" or (c.mid~=0x357 and c.mid~=0x358) then return end
    if g:mid(x-1,z)~=0x32e or g:mid(x+1,z)~=0x367 then return end
    if g:mid(x-1,z+1)~=0x336 or g:mid(x+1,z+1)~=0x36f then return end
    for i=-1,1 do
        local tile=g:at(x+i,z)
        tile.buttress,tile.portal=true,i
    end
    g:at(x-1,z+1).infill=0xc6
    g:at(x+1,z+1).infill=0xc6
end
function O.plan(g,x,z,c)
    if c.void or c.infill or c.unpaint or c.passage or c.buttress or c.seaCanopy then return end
    local id=c.mid
    -- A single rock behind a 45-degree bend shares the entire outer
    -- rim with two sloped cells. Widen their joint instead of extruding
    -- a disconnected pillar through the top. Leave broad plateaus intact.
    local bank=g:mid(x,z-1)
    local side=direction(bank)
    if side and g:mid(x+side,z)==bank and c.coll==7 and (id==0x73 or id==0x75 or id==0x31d or id==0x31f) then
        local nextCell,below=g:at(x-side,z),g:at(x,z+1)
        if nextCell and below and nextCell.coll==0 and below.coll==0 then
            -- A rear rim below this joint is the bottom of the rock
            -- stamp. Keep its artwork on the level skirt so the rim
            -- doesn't project into grass when the plateau rises.
            local rim=below.mid>=0x132 and below.mid<=0x134
            c.infill,c.skirt=rim and id or 1,true
            return
        end
    end
    if id==0x357 or id==0x358 then gateway(g,x,z,c) end
    -- A rim beside the beach can carry the shallow-water flag of the
    -- sand it replaced. Solid rock art still decides what it is.
    if c.coll~=7 or c.beh~=0 and c.beh~=0x10 and c.beh~=0x17 or id<0x200 or id<=0x216 and id>=0x214 then return end
    local d=direction(id)
    if d and joins(g,x,z,id,d) then
        c.slant=d
        if not g.slants then g.slants={} end
        g.slants[#g.slants+1]={x,z,c}
        return
    end
    if c.berth then return end
    local building=g.building[g.key(x,z)]
    if building then
        local match=z==building.z and not building.onWater and behind(g.sources[c.pair],id)
        if match then c.buttress,c.rockStamp,c.eave,c.plate=true,match,true,nil end
        return
    end
    local match=O.stamp(g.sources[c.pair],id)
    if match then c.buttress,c.rockStamp=true,match end
end

function O.gate(m,g,x,z,c)
    local p=P.at(m,g,x,z)
    if c.portal==0 then
        p:box(1.09,0,14.4,14.91,13.91,16.76,0x412c30)
        p:front(1.27,14.73,.65,13.77,16.8,1.26,1,13.46,14,1.07)
        p:box(1,.02,16.68,15,.89,18.16,0x939198)
    else
        p:foot(8,17,14.5,12,.69)
        p:lathe(8,16.88,6.84,6.13,0,1.69,0x5a5a73,0xadbdce,12)
        p:lathe(8,16.88,5.89,5.92,1.67,12.41,0x7b7b84,0x94a5b5,12,{2.1,10.83,11.8,9.24,1.13})
        p:lathe(8,16.88,6.18,7.05,14.06,2.1,0xabbccc,0xc5d6de,12)
        p:lathe(8,16.88,6.21,5.64,16.12,1,0xc5d6de,0xeff7ff,12)
    end
end
function O.tile(m,g,x,z,c)
    diagonal(m,g,x,z,c,c.slant)
end
return O
