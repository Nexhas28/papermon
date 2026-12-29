-- Water, currents, decks and piers on the outdoor Crystal maps. Water keeps
-- its own place on the live sheet, so the host's ripples run across it.
local _,module=...
local Parts=module("parts")
local S={}

-- The surface lies three pixels below the paths.
S.low=-3
local function set(...)
    local s={}
    for _,id in ipairs({...}) do s[id]=true end
    return s
end
-- Tile bytes mean different things in every tileset, so a name absent here
-- never gets a surface. `rail` is the shadow and piles beneath a deck.
local floor=math.floor
local none={}
local seas={
    TILESET_JOHTO={surface=set(20,50,51,66,67,88),rail=set(73),deck=set(7)},
    TILESET_JOHTO_MODERN={surface=set(20,88),rail=none,deck=none},
    TILESET_KANTO={surface=set(20),rail=set(49),deck=set(75)},
    TILESET_PARK={surface=set(20,95,128,129,144,145),rail=none,deck=none},
    TILESET_FOREST={surface=set(20),rail=none,deck=none},
    TILESET_PORT={surface=set(20),rail=set(34),deck=set(5),pile=set(1,2,17,18)}
}

-- A flat view of a map in eight-pixel tiles, shared by the outdoor builders.
function S.field(g)
    local gw,gh=g.w,g.h
    local fw,fh=gw*2,gh*2
    local tiles,cells={},{}
    local f={g=g,w=fw,h=fh,tiles=tiles,cells=cells,sea=seas[g.tileset] or {surface=none,rail=none,deck=none}}
    for z=0,gh-1 do
        local rowC,rowT0,rowT1=z*gw,z*2*fw,(z*2+1)*fw
        for x=0,gw-1 do
            local c=g:cell(x,z)
            cells[rowC+x]=c
            local ct=c and c.tiles
            local tx=x*2
            tiles[rowT0+tx]=ct and ct[1] or 0
            tiles[rowT0+tx+1]=ct and ct[2] or 0
            tiles[rowT1+tx]=ct and ct[3] or 0
            tiles[rowT1+tx+1]=ct and ct[4] or 0
        end
    end
    function f.tile(x,z)
        if x>=0 and z>=0 and x<fw and z<fh then return tiles[z*fw+x] end
    end
    function f.cell(x,z)
        if x>=0 and z>=0 and x<fw and z<fh then return cells[floor(z/2)*gw+floor(x/2)] end
    end
    return f
end

local function classify(sea,tile,coll)
    if sea.surface[tile] then return "water" end
    if sea.rail[tile] then return "rail" end
    -- The same bricks are a wall on a house. Only a crossing carries 0x72,
    -- or a doormat or floor byte where the pier meets the quay.
    if sea.deck[tile] and (coll==0x72 or coll==0x70 or coll==0) then return "deck" end
    if sea.pile and sea.pile[tile] then return "pile" end
end
function S.kind(f,x,z)
    local c=f.cell(x,z)
    return c and classify(f.sea,f.tile(x,z),c.coll)
end
local wet={water=true,rail=true,pile=true}

-- Look one tile past the edge, into the map joined there. Returns nil when
-- nothing is joined, so an open sea has no wall along the end of the map.
local sides={west={-1,0},east={1,0},north={0,-1},south={0,1}}
function S.beyond(f,x,z)
    local g=f.g
    local maps=g.world and g.world.maps
    if not maps then return end
    local conns=g.def and g.def.connections
    if not conns then return end
    for name,d in pairs(sides) do
        local out=d[1]<0 and x<0 or d[1]>0 and x>=f.w or d[2]<0 and z<0 or d[2]>0 and z>=f.h
        local link=out and conns[name]
        local id=link and (link.mapId or link.map)
        local def=id and maps[id]
        if type(def)=="table" and def.width and def.height then
            local shift=(link.offset or 0)*4
            local u,v
            if d[1]~=0 then u,v=x<0 and def.width*4+x or x-f.w,z-shift
            else u,v=x-shift,z<0 and def.height*4+z or z-f.h end
            if g.sampleRaw then
                local a,b,c,e,coll=g:sampleRaw(id,floor(u/2),floor(v/2))
                if a then
                    local sea=seas[def.tileset]
                    if not sea then return "land" end
                    local q=u%2+2*(v%2)
                    local t=q==0 and a or q==1 and b or q==2 and c or e
                    return classify(sea,t,coll) or "land"
                end
            else
                local signature=g:sample(id,floor(u/2),floor(v/2))
                if signature then
                    local a,b,c,e,coll=signature:match("^(%d+),(%d+),(%d+),(%d+),(%d+)$")
                    if a then
                        local sea=seas[def.tileset]
                        if not sea then return "land" end
                        local q=u%2+2*(v%2)
                        local t=tonumber(q==0 and a or q==1 and b or q==2 and c or e)
                        return classify(sea,t,tonumber(coll)) or "land"
                    end
                end
            end
        end
    end
end

function S.wet(f,x,z)
    local inside=f.tile(x,z)
    local kind
    if inside then kind=S.kind(f,x,z) else kind=S.beyond(f,x,z) end
    if not inside and not kind then return nil end
    return wet[kind] or false
end

local function pilePost(p,x,v,low)
    p:front(x,x+1.5,low,0,v+1.5,x,v+3,1,4,.95)
    p:plane(p:pt(x+1.5,0,v),p:pt(x+1.5,0,v+1.5),p:pt(x+1.5,low,v+1.5),p:pt(x+1.5,low,v),x,v+3,1,4,.7)
    p:plane(p:pt(x,0,v),p:pt(x,0,v+1.5),p:pt(x,low,v+1.5),p:pt(x,low,v),x,v+3,1,4,.7)
end

local function surface(p,u,v,kind,coll,tx,tz)
    local low=S.low
    if coll==0x24 or coll==0x2c then
        -- Four tiles meet at the eye of a whirlpool. Pull that corner down.
        local eye=tz%2==0 and (tx%2==0 and 3 or 4) or (tx%2==0 and 2 or 1)
        local y1,y2,y3,y4=low,low,low,low
        if eye==1 then y1=low-5 elseif eye==2 then y2=low-5 elseif eye==3 then y3=low-5 else y4=low-5 end
        local a,b=p:pt(u,y1,v),p:pt(u+8,y2,v)
        local c,d=p:pt(u+8,y3,v+8),p:pt(u,y4,v+8)
        local l,t=p.u+u/16,p.v+v/16
        local r,e=l+.5,t+.5
        local box={l,t,r,e}
        if eye==1 or eye==3 then
            p.m:tri(a,b,c,l,t,r,t,r,e,1,nil,nil,box)
            p.m:tri(a,c,d,l,t,r,e,l,e,1,nil,nil,box)
        else
            p.m:tri(a,b,d,l,t,r,t,l,e,1,nil,nil,box)
            p.m:tri(b,c,d,r,t,r,e,l,e,1,nil,nil,box)
        end
    elseif coll==0x33 or coll==0x3b then
        -- Falling water bellies out of the cliff in one step per tile.
        p:plane(p:pt(u,low,v),p:pt(u+8,low,v),p:pt(u+8,low+2,v+4),p:pt(u,low+2,v+4),u,v,8,4,1)
        p:plane(p:pt(u,low+2,v+4),p:pt(u+8,low+2,v+4),p:pt(u+8,low,v+8),p:pt(u,low,v+8),u,v+4,8,4,1)
    else
        p:top(u,u+8,v,v+8,low,u,v,8,8,1)
    end
    if kind=="rail" then
        -- Two square piles stand under each tile of the deck.
        pilePost(p,u+1.5,v,low)
        pilePost(p,u+5,v,low)
    end
end

-- The outer row or column of a dry tile, continued down to the water. A
-- south-facing bank is the only one drawn at full height on screen.
local function bank(p,x,z,dx,dz,inside,light)
    local l,t=x*8,z*8
    local low=S.low
    -- Take the swatch from this side of the map edge.
    local sx,sz=inside and l+dx*8 or l,inside and t+dz*8 or t
    if dz<0 then
        p:plane(p:pt(l,0,t),p:pt(l+8,0,t),p:pt(l+8,low,t),p:pt(l,low,t),sx,sz+(inside and 7 or 0),8,1,light)
    elseif dx<0 then
        p:plane(p:pt(l,0,t+8),p:pt(l,0,t),p:pt(l,low,t),p:pt(l,low,t+8),sx+(inside and 7 or 0),sz,1,8,light)
    else
        p:plane(p:pt(l+8,0,t),p:pt(l+8,0,t+8),p:pt(l+8,low,t+8),p:pt(l+8,low,t),sx+(inside and 0 or 7),sz,1,8,light)
    end
end

-- Past an open edge the host's border lies level with the paths. Close the
-- step with the water's own outer pixels, so its ripples carry on up it.
-- The light makes up for the shader's shade on walls that face sideways.
local function skirt(m,p,x,z,dx,dz)
    local l,t,low=x*8,z*8,S.low
    if dz<0 then
        p:plane(p:pt(l,0,t),p:pt(l+8,0,t),p:pt(l+8,low,t),p:pt(l,low,t),l,t,8,2,1)
    else
        local e=dx<0 and l or l+8
        local a,b=dx<0 and t+8 or t,dx<0 and t or t+8
        local u,v=e/16,t/16
        local U=(dx<0 and l+2 or l+6)/16
        local box={math.min(u,U),v,math.max(u,U),v+.5}
        local A,B,C,D=p:pt(e,0,a),p:pt(e,0,b),p:pt(e,low,b),p:pt(e,low,a)
        m:tri(A,B,C,u,a/16,u,b/16,U,b/16,1.22,nil,nil,box)
        m:tri(A,C,D,u,a/16,U,b/16,U,a/16,1.22,nil,nil,box)
    end
end

-- A low kerb marks the open side of a bridge or pier.
local function kerb(p,x,z,dx,dz)
    local l,t=x*8,z*8
    local X,Z,Y=l+8,t+8,1.6
    if dx~=0 then
        local a=dx<0 and l or X-1.5
        p:top(a,a+1.5,t,Z,Y,dx<0 and l or X-1,t,1,8,.92)
        local inner=dx<0 and a+1.5 or a
        p:plane(p:pt(inner,Y,Z),p:pt(inner,Y,t),p:pt(inner,0,t),p:pt(inner,0,Z),dx<0 and l or X-1,t,1,8,.68)
        p:front(a,a+1.5,0,Y,Z,dx<0 and l or X-1,Z-1,1,1,.8)
    else
        local a=dz<0 and t or Z-1.5
        p:top(l,X,a,a+1.5,Y,l,dz<0 and t or Z-1,8,1,.92)
        p:front(l,X,0,Y,a+1.5,l,dz<0 and t or Z-1,8,1,.72)
    end
end

local deckDirs={{-1,0},{1,0},{0,1}}
local bankDirs={{0,-1,.8},{-1,0,.68},{1,0,.62}}

-- Draw every wet tile and the banks and decks around it. `taken` marks the
-- tiles under a building. Returns what was found, for the tests.
function S.build(m,f,taken)
    local count={water=0,rail=0,deck=0,pile=0,bank=0,kerb=0,skirt=0}
    local donorX,donorZ
    if f.sea.surface[20] then
        local fw=f.w
        for i=0,fw*f.h-1 do
            if f.tiles[i]==20 then donorX,donorZ=i%fw,floor(i/fw) break end
        end
    end
    local p=Parts.at(m,nil,0,0)
    local fw,fh=f.w,f.h
    for z=0,fh-1 do
        local row=z*fw
        for x=0,fw-1 do
            local kind=not (taken and taken[row+x]) and S.kind(f,x,z)
            if kind then
                count[kind]=count[kind]+1
                if kind=="deck" then
                    -- A rail tile already draws the edge above it.
                    for i=1,3 do
                        local d=deckDirs[i]
                        if S.wet(f,x+d[1],z+d[2]) and not (d[2]==1 and S.kind(f,x,z+1)=="rail") then
                            kerb(p,x,z,d[1],d[2])
                            count.kerb=count.kerb+1
                        end
                    end
                else
                    if kind=="pile" then
                        p:top(x*8,x*8+8,z*8,z*8+8,S.low,(donorX or x)*8,(donorZ or z)*8,8,8,1)
                    else
                        surface(p,x*8,z*8,kind,f.cell(x,z).coll,x,z)
                    end
                    for i=1,3 do
                        local d=bankDirs[i]
                        local wetted=S.wet(f,x+d[1],z+d[2])
                        if wetted==nil and kind~="pile" then
                            skirt(m,p,x,z,d[1],d[2])
                            count.skirt=count.skirt+1
                        elseif wetted==false then
                            bank(p,x,z,d[1],d[2],f.tile(x+d[1],z+d[2])~=nil,d[3])
                            count.bank=count.bank+1
                        end
                    end
                end
            end
        end
    end
    return count
end
return S
