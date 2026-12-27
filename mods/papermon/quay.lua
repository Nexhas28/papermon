-- Structural pieces for waterfronts. A dock contains paving, posts and
-- blue water on the same tile. Its exposed edges own the retaining walls
-- and rails, and publish the deck level to every moving actor.
local _,module=...
local P,Water,G=module("parts"),module("water"),module("geometry")
local Q={}
local ink,slate,zinc,white=0x434664,0x646e8c,0xa7b6ce,0xe7ebf5
local teal,ochre,stone=0x47996a,0xd78e50,0x896e68
local deck=.205
local function rail(m,x,z,X,Z,h,color)
    local dx,dz=(X-x),(Z-z)
    for i=0,2 do
        local a,b=x+dx*i/3,z+dz*i/3
        m:box({a-.042,h,b-.042},{a+.042,h+.49,b+.042},ink)
        m:box({a-.035,h+.03,b-.035},{a+.035,h+.445,b+.049},zinc)
    end
    m:box({x-.053,h+.411,z-.053},{X+.053,h+.511,Z+.053},slate)
    m:box({x-.055,h+.476,z-.055},{X+.055,h+.54,Z+.055},color)
end
-- Measure the painted bands upwards from the paving. Each end of the
-- wall turns forward by half a source tile while the back edge stays put.
local Mesh=module("mesh")
local function terminalWall(m,g,x,z,W)
    local p=P.at(m,g,x,z-2,nil,nil,deck)
    local rise=Mesh.indoorRise
    local face,turn=40,8/Mesh.indoorDepth
    local back=face-turn
    local function band(a,b,y,Y,f,color)
        p:box(a,y/rise,back,b,Y/rise,f,color,1.14)
    end
    local function panel(a,b,f)
        band(a,b,-1,2,f+.7,0x52526b)
        band(a,b,2,3,f+.5,0xc5bd63)
        band(a,b,3,7,f+.5,0xded67b)
        band(a,b,7,8,f+.5,0xffb594)
        band(a,b,8,25,f,0xde6b63)
    end
    local function crown(a,b,f)
        band(a,b,25,27,f+.4,0x7b7b7b)
        band(a,b,27,31,f+.7,0xadada5)
        band(a,b,31,32,f+.7,0xced6d6)
        band(a,b,32,32.4,f+.5,0xeff7ff)
    end
    local function doorway(a)
        local b=a+24
        band(a,b,21,25,face,0xde6b63)
        -- Set the dark opening behind both jambs and the lintel.
        band(a+3,b-3,0,18,face-5,0x39394e)
        for _,j in ipairs({a,b-3}) do
            band(j,j+3,0,19,face+.8,0x7b7b7b)
            local u=j==a and j+1 or j
            p:box(u,1/rise,face+.8,u+2,19/rise,face+1.1,0xadada5)
        end
        band(a,b,19,21,face+.8,0x7b7b7b)
        band(a+3,b-3,18,19,face+.8,0xadada5)
        p:box(a+1,19/rise,face+.8,b-1,20/rise,face+1.1,0xced6d6)
        p:box(a+3,-1,face-5,b-3,.6,face+2,0x7b7b7b)
    end
    local start=0
    for i=0,W-1 do
        local a=i*16
        local id=g:mid(x+i,z-1)
        local f=face
        if id==0x2cb or id==0x2cd then
            f=face+turn
            panel(start,a,face)
            crown(start,a,face)
            panel(a,a+16,f)
            crown(a,a+16,f)
            start=a+16
        elseif g:mid(x+i,z)==0x2c9 then
            panel(start,a-4,face)
            crown(start,a+20,face)
            doorway(a-4)
            start=a+20
        elseif id==0x292 then
            p:box(a+1,17/rise,f,a+15,23/rise,f+1,0x7b7b84)
            p:front(a+2,a+14,18/rise,22/rise,f+1.05,a+2,25,12,4,1.18,14)
            p:box(a+2,17/rise,f+1,a+14,18/rise,f+1.5,0xcedeef)
            p:light(a+8,f+3,26,38,.44,.27,.12)
        elseif id==0x291 then
            p:box(a+2,7/rise,f,a+14,19/rise,f+2,ink)
            p:front(a+2,a+14,7/rise,19/rise,f+2.05,a+2,28,12,12,1.12)
        end
        g:contact(x+i+.5,z-2+f/16,1.44,.86,.54)
    end
    panel(start,W*16,face)
    crown(start,W*16,face)
end

function Q.terminal(m,g)
    if g.primary~="harbor" then return false end
    local Z
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            if g:mid(x,z)==0x2c9 and g:mid(x-1,z)==0x2c8 and g:mid(x+1,z)==0x2ca then
                Z=z;break
            end
        end
        if Z then break end
    end
    if not Z then return false end
    local W=g.layout.trueWidth or g.layout.width
    local H=g.layout.trueHeight or g.layout.height
    terminalWall(m,g,0,Z,W)
    local function floor(x,z)
        if x<0 or x>=W or z<Z or z>=H then return false end
        local c=g:at(x,z)
        return z==Z or c and not c.void and (z==Z+1 or c.mid>=0x280 and c.mid<0x2ac and c.mid~=0x2a5)
    end
    for z=math.max(Z,g.z0),math.min(H-1,g.z1) do
        if g.checkpoint then g.checkpoint(g) end
        for x=math.max(0,g.x0),math.min(W-1,g.x1) do
            local c=g:at(x,z)
            if floor(x,z) then
                local u,v=g:sampleOr(z==Z+1 and 0x282 or 0x281,x,z)
                m:floor(x,z,1,1,deck,u,v)
                g:stand(x,z,deck)
                local opening=g:mid(x,z+1)==0x2ad
                local function edge(a,b,A,B,guard)
                    m:box({a-.022,-.063,b-.022},{A+.022,deck-.01,B+.022},stone)
                    m:box({a-.04,deck-.065,b-.04},{A+.04,deck+.022,B+.04},slate)
                    if guard then rail(m,a,b,A,B,deck+.02,teal) end
                end
                if not floor(x-1,z) then edge(x,z,x,z+1,true) end
                if not floor(x+1,z) then edge(x+1,z,x+1,z+1,true) end
                if not floor(x,z+1) then edge(x,z+1,x+1,z+1,not opening) end
            elseif not c.void then
                if c.mid==0x2a5 then
                    m:box({x,-.06,z},{x+1,deck,z+.28},stone)
                    m:box({x,deck-.06,z},{x+1,deck+.02,z+.3},slate)
                    rail(m,x,z+.1,x+1,z+.1,deck,teal)
                else
                    Water.tile(m,g,x,z,c,true)
                end
                if c.mid==0x2ad then
                    for i=0,7 do
                        local y=deck+.018-i*.013
                        m:box({x+.04,.01,z+i/8},{x+.96,y,z+(i+1)/8},i%2==1 and zinc or white)
                    end
                    g:stand(x,z,.146)
                end
            end
        end
    end
    return true
end

local function bollard(m,x,z,side)
    local a,b=x+(side<0 and .04 or .54),z+.04
    m:box({a,.0,b},{a+.42,.52,b+.92},ink)
    m:box({a+.032,.04,b+.032},{a+.39,.537,b+.89},slate)
    m:box({a+.046,.537,b+.061},{a+.373,.587,b+.86},white)
end
-- The pair of green bundles protrude above the open bin. Only the
-- five rows below the gold lip belong to the handle board.
local cargo=G.lathe({{0,0},{1.6,0},{2.15,1.5,"green"},{2.15,3.8,"green"},
    {1.55,5.1,"crown"},{.86,5.55,"crown"},{0,5.55}},8)
local greens={body=0x6ab462,green=0x83d562,crown=0xbdff8b}
local bin=G.new()
do
    local y,z=5/Mesh.indoorRise,14-9/Mesh.outdoorDepth
    local function ring(a,h,front)
        local b=front or 14-a
        return {{a,h,z+a},{15-a,h,z+a},{15-a,h,b},{a,h,b}}
    end
    local base,rim=ring(0,0),ring(0,y)
    local trim,inner,floor=ring(.92,y,14),ring(2,y,12.67),ring(2,5.3,12.67)
    for i=1,4 do
        local j=i%4+1
        bin:face(rim[i],rim[j],base[j],base[i],i==3 and "handles" or "side")
        if i~=3 then bin:face(rim[i],trim[i],trim[j],rim[j]) end
        bin:face(trim[i],inner[i],inner[j],trim[j],"lip")
        bin:face(inner[j],inner[i],floor[i],floor[j],"inside")
    end
    bin:face(floor[1],floor[4],floor[3],floor[2],"inside")
    bin:face(unpack(base))
end
local boards={body=ink,side=0xbd6a39,lip=0xffbd20,inside=0x9c5229,
    handles=G.art(15,9,-15,5,21,1.14)}
function Q.crate(p)
    p:foot(7.5,8,13,11,.68)
    p:shape(bin,boards)
    for _,x in ipairs({5,10}) do
        p:shape(cargo,greens,{x,5.3,7.5,scale={1,1,1.55}})
    end
end
-- A single folded sheet with a turned-down edge. The native roof starts
-- four rows above the anchor. Its thirteen striped rows and six front
-- rows meet at the fold, including the two half stripes on the ends.
local awning=G.new()
local eave=27
local drip=22+(eave*Mesh.indoorRise-14)/Mesh.outdoorDepth
local ceiling=eave+6/Mesh.indoorRise-1.6
do
    local rise,depth=Mesh.indoorRise,Mesh.outdoorDepth
    local front=drip
    local back=front-(14-2*rise)/depth
    local function rib(x,step)
        local y=eave+6/rise+step
        return {{x,y+2,back},{x,y+2-1/7,back+(front-back)/14},{x,y,front},
            {x,eave+step,front},{x,eave+step,front-1.6},{x,ceiling,front-1.6},
            {x,ceiling,back}}
    end
    local function join(a,b)
        for i,group in ipairs({"edge","roof","front","edge","inside","inside","edge"}) do
            local j=i%7+1
            local u,U=a[1][1]/48,b[1][1]/48
            awning:quad(awning:vertex(a[i],u,0),awning:vertex(a[j],u,1),
                awning:vertex(b[j],U,1),awning:vertex(b[i],U,0),group)
        end
    end
    local a=rib(0,0)
    local function endcap(q,west)
        local function face(i,j,k,l)
            if west then awning:face(q[l],q[k],q[j],q[i],"edge")
            else awning:face(q[i],q[j],q[k],q[l],"edge") end
        end
        face(1,3,6,7)
        face(3,4,5,6)
    end
    endcap(a,true)
    for x=1,47,2 do
        local b=rib(x,x%4==1 and .45 or 0)
        join(a,b)
        a=b
    end
    local b=rib(48,0)
    join(a,b)
    endcap(b,false)
end
local canvas={edge=0x5a5a73,inside=0x94a4b4,roof=G.art(0,-3,48,13,21,.94),
    front=G.art(0,10,48,6,21,1.08)}
local brace=G.extrude({{0,0},{4.5,4.5},{2.5,4.5},{0,2}},4.5)
local timber={body=ink,front=0xd59431,back=ochre}
function Q.canopy(p)
    for _,sign in ipairs({1,-1}) do
        local x=24-21.6*sign
        p:foot(x,20.35,5,6,.86)
        p:box(x-1.55,0,18.7,x+1.55,eave,22,ink)
        p:box(x-.59,.7,22,x+.59,eave-4.5,22.17,0xd59431)
        p:box(x-1.55,eave-4.5,22,x+1.55,eave,drip,ink)
        p:box(x-.59,eave-4.5,drip,x+.59,eave,drip+.14,0xd59431)
        p:shape(brace,timber,{x+sign*1.55,eave-4.5,drip-2.25,scale={sign,1,1}})
    end
    p:box(.85,eave,18.7,47.15,ceiling,drip-1.6,ink)
    p:shape(awning,canvas)
    p:light(24,18,44,29,.26,.193,.11)
end
-- Six rows of lattice, eighteen rows of paving. Keep the red band,
-- rolled collars and the lantern hood on one continuous turned profile.
local plinthY=6/Mesh.indoorRise
local plinth=G.extrude({{4,0},{28,0},{28,plinthY,"paving"},{4,plinthY}},24)
local stonework={body=0x7b7b83,paving=0xcddeee,front=G.art(4,26,24,6,21,1.14)}
local beacon=G.lathe({
    {0,plinthY},{6.8,plinthY},{8,10.6,"shade"},{8,12.2,"light"},
    {8,15.9,"red"},{8,19.5,"light"},{8,21.5,"shade"},{7.4,22.4,"light"},
    {8,23.2,"silver"},{8,25.9,"light"},{7.25,27.1,"white"},
    {5.4,27.1,"silver"},{4.9,39.6},{5.4,41},{7.7,42.4,"shade"},
    {8,44.3,"white"},{8,45.55,"silver"},{6.7,46.6,"shade"},
    {6.45,47.5,"light"},{5.5,49.5,"white"},{2.4,51.8,"shade"},
    {1.8,52.4,"light"},{1.65,56.9,"white"},{1.2,57.8,"white"},{0,57.8}},16)
local enamel={body=0x414a6a,shade=0x7b7b83,silver=0x94a4b4,light=0xcddeee,
    red=0xde6a62,white=0xf6f6ff}
function Q.beacon(p)
    p:shape(plinth,stonework,{0,0,16})
    p:shape(beacon,enamel,{16,0,16})
    p:light(16,16,42,45,.64,.47,.22)
end
-- The truck faces west. Tyres meet the sides of the raised chassis,
-- leaving daylight underneath when seen from either end.
local tyre=G.lathe({{0,0},{3.55,0},{4,.45},{4,3.55},{3.55,4,"wall"},
    {2.35,4,"disc"},{2.05,4.27,"hub"},{1.15,4.27,"disc"},{1,4.5,"cap"},{0,4.5}},12)
local rubber={body=0x32394f,wall=0x414a6a,disc=0x7b7b83,hub=0x94a4b4,cap=0xcddeee}
local cab=G.extrude({{4.75,13},{20.25,13,"rear"},{20.25,21},{9.5,21,"glass"},
    {4.75,14.4}},21.5)
local window=G.extrude({{6.5,13.4},{18,13.4},{18,20.7},{10.4,20.7}},.35)
local glass=G.art(7,15,11,6,21,1.08)
local steel,paint,edge=0x94a4b4,0xcddeee,0x414a6a
local roof=G.extrude({{8.8,21},{20.6,21},{20.6,22.3},{10,22.3,"shine"}},22)
local cabPaint={body=steel,rear=paint,glass=edge}
function Q.truck(p)
    p:foot(23.5,16,42,21,.82)
    p:box(7.6,4,8,45.3,8.35,24,edge)
    for _,x in ipairs({14,36}) do
        for _,sign in ipairs({-1,1}) do
            p:shape(tyre,rubber,{x,4,16+sign*8,pitch=sign*math.pi/2})
        end
    end
    p:box(1,4.3,4,7.6,7.5,28,edge)
    p:box(1.05,5,3.92,5.9,6.65,28.08,paint)
    p:box(2,7.5,4.6,8.7,8.35,27.4,steel)
    for _,z in ipairs({4,24}) do
        p:case(18.9,4.8,z,30.9,8.35,z+4,1.35,slate)
        p:box(20.3,5.5,z-.1,29.5,6.7,z+4.1,steel)
    end
    -- Separate raked windscreen, window pillars and the cab roof. Keep
    -- the painted reflection on the side windows, clear of the bonnet.
    p:box(2,8.35,4.75,20.25,13,27.25,steel)
    p:box(1.7,13,4.75,4.75,14.4,27.25,paint)
    p:box(1.7,14.4,4.75,2.6,14.75,27.25,white)
    p:box(1.8,8.6,9,2,11.9,23,edge)
    for _,z in ipairs({5.5,23.5}) do p:box(1.6,9.5,z,2,12,z+3,white) end
    p:shape(cab,cabPaint,{0,0,16})
    for _,sign in ipairs({-1,1}) do
        local z=16+sign*10.75
        p:shape(window,{body=edge,front=glass},{0,0,z+sign*.175,scale={1,1,sign}})
        p:front(13-5*sign,13+5*sign,8.35,13,16+sign*11.3,13-5*sign,21,10*sign,5,1.13,21)
    end
    p:shape(roof,{body=edge,shine=white},{0,0,16})
    p:top(9.95,19.92,5.94,26.06,22.34,10,0,10,15,1.04,21)
    -- The four plank seams end inside the rails. The red stripe belongs
    -- to the near board, entirely below the projected wooden floor.
    p:box(20.25,8.35,4,46,13.65,28,edge)
    p:top(21,44,6,26,13.7,21,6,23,14,1.02,21)
    p:box(20.25,13.65,4,46,17.4,6,edge)
    p:box(21,17.4,4.5,45,17.68,5.75,paint)
    p:box(20.25,13.65,6,21,16.3,26,slate)
    p:box(44,13.65,6,46,16.3,26,steel)
    p:box(44,16.3,6,45,16.61,26,paint)
    p:box(20.25,13.65,26,46,16.3,28,paint)
    p:front(21,45,8.35,16.3,28.04,21,21,24,5,1.13,21)
    p:box(46,9.4,5,46.19,15.3,27,steel)
    p:box(46.19,10.5,5,46.32,12.4,27,0xcd524a)
end
-- Assemble complete motifs once. A tile lying on an adjoining land map
-- can share a numerical ID without sharing the same surroundings.
function Q.scan(m,g)
    local maritime={}
    local function claim(x,z,w,h,kind)
        for j=z,z+h-1 do for i=x,x+w-1 do maritime[g.key(i,j)]=kind end end
    end
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if c.pair=="general__rom_082d4b24" and not c.void then
                local id=c.mid
                if id==0x2d5 and g:mid(x-1,z)==0x2d4 and g:mid(x+1,z)==0x2d6 then
                    Q.canopy(P.at(m,g,x-1,z))
                    claim(x-1,z-1,3,3,"pier")
                    if g:mid(x,z-2)==0x309 then claim(x-1,z-2,3,1,"pier") end
                elseif (id==0x2df or id==0x2cf) and c.beh==0x15 then
                    local x0=id==0x2df and x-1 or x
                    Q.beacon(P.at(m,g,x0,z+.62,x0,z))
                    claim(x0,z-1,2,4,"wet")
                elseif id==0x315 and g:mid(x+2,z)==0x317 and g:mid(x,z+1)==0x318 then
                    Q.truck(P.at(m,g,x,z))
                    claim(x,z,3,2,"pier")
                end
            end
        end
    end
    g.dock=maritime
end
function Q.tile(m,g,x,z,c)
    local assigned=g.dock and g.dock[g.key(x,z)]
    if assigned=="wet" or g.marine and c.void then
        Water.tile(m,g,x,z,c,true)
    elseif assigned=="pier" or c.pair=="general__rom_082d4b24" and
            (c.mid==0x302 or c.mid==0x303 or c.mid==0x31f or c.mid==0x31b or c.mid==0x325 or
                c.mid==0x2e1 and g.marine) then
        local u,v=g:sampleOr(0x1c1,x,z,c.pair)
        m:floor(x,z,1,1,0,u,v,1.03)
        if assigned then return true end
        if c.mid==0x302 or c.mid==0x303 or c.mid==0x325 then bollard(m,x,z,c.mid==0x303 and 1 or -1) end
        if c.mid==0x31b or c.mid==0x325 then
            m:box({x+.04,0,z+.08},{x+.96,.55,z+.44},ink)
            m:box({x+.08,.51,z+.11},{x+.92,.59,z+.4},white)
        elseif c.mid==0x31f then
            Q.crate(P.at(m,g,x,z))
        end
    else return false end
    return true
end
return Q
