-- A boarding gate can be on one map and the canopy on the next.
-- Find its three-wide threshold and five-wide ribbed roof, then draw
-- the whole terminal once from whichever map supplies it.
local _,module=...
local Art,P,G,Mesh=module("art"),module("parts"),module("geometry"),module("mesh")
-- Fronts of the two trusses, two map rows apart.
local L={trusses={41,71.5}}
local ink,slate,grey,steel=0x414a6a,0x7b7b83,0x94a4b4,0xacbdcd
local pale,white,blue=0xcddeee,0xdee6ee,0x4a83c5
local red,coral,rose,orange,cream=0xac2029,0xcd524a,0xde6a62,0xee9473,0xffcd8b
local function rib(g,x,z)
    local c=g:at(x,z)
    if not c or c.void or c.mid<0x280 or c.coll~=7 then return end
    local id=c.mid
    if g:mid(x-1,z)~=id or g:mid(x+1,z)~=id or
       g:mid(x-2,z)~=id-1 or g:mid(x+2,z)~=id+1 then return end
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,id)
    if not t then return end
    if t.corrugated==nil then
        local n=0
        for i=0,7 do
            local a=Art.pixel(ts,t,i,8)
            if a==Art.pixel(ts,t,i+8,8) and math.floor(a/65536)%256>a%256+56 then n=n+1 end
        end
        t.corrugated=n==8 and Art.pixel(ts,t,2,8)~=Art.pixel(ts,t,4,8)
    end
    if t.corrugated then return c end
end

-- The floating terminal, measured from the common landing stamp. One
-- column is one pixel. The roof is a single flat sheet: its painted
-- ribs run unbroken from the back edge to the gutter. Everything stays
-- south of the first row, whose outer tiles are open to surfers.
local row=1/Mesh.indoorRise
local deck,eave,crown=4*row,36.3,43.9
local rear,back,wall,lip,front=17,34.6,77.3,78.6,79.6

local function flat(p,x,X,z,Z,y,colour)
    p.m:solid(p:pt(x,y,z),p:pt(X,y,z),p:pt(X,y,Z),p:pt(x,y,Z),colour,nil,true)
end

-- Each fold is lit from the west. Its cut end shows a paler lip.
local function fold(width)
    return G.extrude({{0,0},{width,0,"shade"},{width-1,1.5,"crest"},{1,1.5,"sun"}},1)
end
local wide,narrow=fold(6),fold(5)
local sheet={body=orange,sun=cream,shade=G.solid(coral,1.5),front=false,back=false}
local tip={body=coral,sun=cream,shade=G.solid(coral,1.5),front=red,back=false}
local tail={body=ink,crest=slate,front=false}
local function roof(p)
    p:box(0,eave,back,80,eave+1.5,front,ink)
    p:box(1,eave+1.5,back+.3,79,crown,front-.1,red)
    for _,x in ipairs({0,79}) do p:box(x,eave+1.5,back,x+1,crown+.2,front,ink) end
    p:box(1,crown-3.05,front-.1,79,crown-1.5,front+.35,coral)
    flat(p,1,79,back,back+1.3,crown+.06,ink)
    flat(p,1,79,back+1.3,front,crown+.06,rose)
    for i=0,9 do
        local x=i==0 and 1 or 2+i*8
        local shape=i==0 and wide or narrow
        for _,s in ipairs({{back,back+1.3,tail},{back+1.3,front-1.3,sheet},{front-1.3,front,tip}}) do
            p:shape(shape,s[3],{x,crown+.06,(s[1]+s[2])/2,scale={1,1,s[2]-s[1]}})
        end
    end
end

local function face(p,x,X,y,Y,z,colour)
    p.m:solid(p:pt(x,Y,z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(x,y,z),colour,nil,true)
end

-- Native rows of the painted arrow. Each half row lists the outer pale
-- edge, the red field and the light centre, from the middle outwards.
local arrow={{7},{7,6},{7,5,1},{6,4,2},{5,3,1},{4,2},{3,1},{2}}
-- The windows, arrow and stripes share one upright front. Every painted
-- row keeps its native height on the wall, counted up from the ledge.
local function facade(p)
    local function at(n) return deck+(82-n)*row end
    local sill,shade=at(69),at(66)
    -- Three windows are set one row deep, so each sill shows as one row.
    local glass=wall-1/Mesh.outdoorDepth
    p:box(2,deck,back+1,78,eave,glass,steel)
    p:box(2,deck,glass,78,sill,wall,steel)
    local x=2
    for _,bay in ipairs({11,35,59,80}) do
        local X=math.min(bay-1,78)
        p:box(x,sill,glass,X,shade,wall,steel)
        p:box(x,shade,glass,X,eave,wall,slate)
        if bay<78 then
            p:box(bay-1,sill,glass,bay,eave,wall,slate)
            p:box(bay+10,sill,glass,bay+11,eave,wall,slate)
            flat(p,bay,bay+10,glass,wall,sill+.05,pale)
            face(p,bay,bay+10,sill,eave,glass+.05,ink)
        end
        x=bay+11
    end
    for _,s in ipairs({{75,76,29},{77,78,31},{78,79,32}}) do
        face(p,3,s[3],at(s[2]),at(s[1]),wall+.06,blue)
        face(p,80-s[3],77,at(s[2]),at(s[1]),wall+.06,blue)
    end
    for i,v in ipairs(arrow) do
        for j,colour in ipairs({pale,coral,orange}) do
            if v[j] then face(p,40-v[j],40+v[j],at(72+i),at(71+i),wall+.06*j,colour) end
        end
    end
    -- Dark corners and their light inner edge.
    for _,a in ipairs({1,78}) do p:box(a,deck,wall-1,a+1,eave,wall+.02,ink) end
    face(p,2,3,deck,shade,wall+.06,pale)
    face(p,77,78,at(80),shade,wall+.06,pale)
    face(p,77,78,deck,at(80),wall+.06,slate)
    -- The boarding door at the back lines up with the pier.
    p:box(29,deck,back+.5,51,28,back+1,slate)
    p:box(30.5,deck,back+.2,49.5,26.5,back+.5,ink)
end

-- The low base carries the building and a landing behind it. In front
-- only its narrow ledge projects past the wall.
local function base(p)
    p:box(1,-1,rear,79,deck-.05,lip-.2,ink)
    p:box(2,-1,lip-.2,78,deck-.05,lip,grey)
    face(p,2,3,0,deck,lip+.05,pale)
    face(p,77,78,0,deck,lip+.05,slate)
    flat(p,2,78,wall,lip,deck,pale)
    flat(p,2,78,rear,back+1,deck,pale)
    flat(p,3,77,rear+1.4,back+1,deck+.06,steel)
end

-- A short ramp climbs from the boards onto the raised landing.
local function gangway(p)
    local function ramp(x,X,z,Z,y,colour)
        local function h(k) return 4+(k+4.6)*2.1/(rear+5.6)+y end
        p.m:solid(p:pt(x,h(z),z),p:pt(X,h(z),z),p:pt(X,h(Z),Z),p:pt(x,h(Z),Z),colour,nil,true)
    end
    p:box(22,1,-4.6,58,3.9,rear,ink)
    ramp(22,58,-4.6,rear+1,0,ink)
    ramp(23,57,-3.4,rear+1,.06,white)
    ramp(24,56,-2.1,rear+1,.12,steel)
end

-- An open box truss moors each side of the building to a braced leg on
-- its own pile. Build the west side and mirror it for the east.
local function bar(rise,run,thick)
    return G.extrude({{0,0},{run,-rise},{run,thick-rise},{0,thick}},1)
end
local brace,strut=bar(6.5,6,1),bar(7.3,6,1.1)
local function truss(p,side,z)
    local b=z-8
    local function X(a,e)
        if side>0 then a,e=80-e,80-a end
        return a,e
    end
    local function box(a,e,y,Y,c,d,colour,top)
        local x,w=X(a,e)
        p:box(x,y,c,w,Y,d,colour)
        if top then flat(p,x,w,c,d,Y+.05,top) end
    end
    local function slant(shape,x,sign,y,c,colour)
        if side>0 then x,sign=80-x,-sign end
        p:shape(shape,colour,{x,y,c,scale={sign,1,.9}})
    end
    -- Pile
    box(-15,-5,-1,deck,z-9,z+1,ink)
    box(-14,-6,-1,deck-1.5,z+1,z+1.2,grey)
    box(-14,-6,deck-1.5,deck,z+1,z+1.2,pale)
    local l,r=X(-14,-6)
    flat(p,l,r,z-9,z-7.6,deck+.05,slate)
    flat(p,l,r,z-7.6,z+1.2,deck+.05,pale)
    -- Upper and lower chords, tied at the outer end and over the leg.
    box(-15,0,25,26.5,b-1.2,b,ink)
    for _,c in ipairs({b,z-1.3}) do
        box(-14,0,25,26.5,c,c+1.3,coral,cream)
        box(-14,0,16.5,18,c,c+1.3,coral)
        box(-14,-13,deck,16.5,c,c+1.3,rose)
        box(-7,-6,deck,16.5,c,c+1.3,rose)
        box(-14,-13,18,25,c,c+1.3,coral)
        box(-7,-6,18,25,c,c+1.3,coral)
    end
    for _,a in ipairs({-14,-7}) do
        box(a,a+1,25,26.5,b+1.3,z-1.3,coral,cream)
        box(a,a+1,16.5,18,b+1.3,z-1.3,red)
    end
    for _,a in ipairs({-13,0}) do
        local x,to=a,a<0 and -7 or -6
        if side>0 then x,to=80-x,80-to end
        p:beam(x,b+1,to,z-1,25.4,26.35,1.35,red,coral)
        local sign=a<0 and 1 or -1
        slant(brace,a,sign,24,z-.65,coral)
        slant(brace,a,sign,23,z-.65,red)
    end
    -- Leg brace, its foot rail and the dark line under the truss.
    box(-13,-7,deck,deck+1.5,z-1.3,z,rose)
    slant(strut,-13,1,14.8,z-.65,red)
    slant(strut,-13,1,13.7,z-.65,red)
    box(-13,-7,15.1,16.5,z-1.3,z-.05,ink)
    box(-6,0,15.1,16.5,z-1.3,z-.05,ink)
    for _,c in ipairs({b,z-1.3}) do box(-15,-14,deck,26.5,c,c+1.2,ink) end
    box(-6,-5,deck,15.1,z-1.3,z-.1,ink)
    -- A dark plate bolts the inner end to the side wall.
    box(0,2,15.1,26.5,b,z,ink)
    p:foot((l+r)/2,z-4,10,10,.62)
end

-- Follow every waterline with the narrow broken line of live foam.
local function foam(p)
    local function strip(x,X,z,Z)
        local function at(a,c) return {p.x+a/16,.009,p.z+c/16} end
        p.m:quad(at(x,z),at(X,z),at(X,Z),at(x,Z),0,0,1,1,1,nil,13)
    end
    local function ring(x,X,z,Z)
        strip(x-1.1,X+1.1,Z,Z+1.3)
        strip(x-1.1,x,z,Z)
        strip(X,X+1.1,z,Z)
    end
    ring(1,79,rear,lip)
    for _,z in ipairs(L.trusses) do
        ring(-15,-5,z-9,z+1.2)
        ring(85,95,z-9,z+1.2)
    end
end

-- An isolated model omits the water effect and the ramp,
-- which is painted on the boarding tile behind the terminal.
function L.terminal(p,isolated)
    base(p)
    facade(p)
    roof(p)
    for _,z in ipairs(L.trusses) do for _,side in ipairs({-1,1}) do truss(p,side,z) end end
    if not isolated then
        gangway(p)
        foam(p)
    end
end

-- The corner beside each truss is open water. Continue that exact wave
-- pattern under the building instead of assuming the deep channel.
local waves={0x12b,0x273,0x276}
local function wave(g,x,z,pair)
    local c=g:at(x,z)
    local ts=g.sources[pair]
    local corner=c and not c.void and c.pair==pair and Art.tile(ts,c.mid)
    if not corner then return true end
    for _,id in ipairs(waves) do
        local open=Art.tile(ts,id)
        local same=open~=nil
        for j=0,8 do
            for i=0,15 do
                if not same or Art.pixel(ts,corner,i,j)~=Art.pixel(ts,open,i,j) then same=false;break end
            end
            if not same then break end
        end
        if same then return id end
    end
    return true
end

local function mark(m,g,x,z,pair,h)
    local water=wave(g,x-3,z+1,pair)
    for j=z+1,z+5 do for i=x-3,x+3 do
        local c=g:at(i,j)
        if c then c.landing=water end
    end end
    local c=g:at(x,z)
    if c and not c.void then
        c.berth=true
        for i=x-1,x+1 do
            local plank=g:at(i,z)
            plank.boarding=true
            plank.pier=true
            plank.deck=h
        end
        g.steps=true
    end
    L.terminal(P.at(m,g,x-2,z+1))
end
function L.plan(m,g,x,z,c,h)
    if c.beh==0x65 and c.coll==0x71 and g:mid(x-1,z)==c.mid-1 and g:mid(x+1,z)==c.mid+1 then
        local r=rib(g,x,z+1)
        if r then mark(m,g,x,z,r.pair,h) end
    elseif c.mid>=0x280 and not c.landing and c.coll==7 and (not g:covered(x,z-1)) then
        -- A cropped sheet can start at the middle roof course. Recover
        -- its back edge from the next course, eight swatches later.
        local r=rib(g,x,z)
        if r and g:mid(x,z+1)==c.mid+8 and g:mid(x,z+2)~=c.mid+16 then
            mark(m,g,x,z-2,r.pair,h)
        end
    end
end
return L
