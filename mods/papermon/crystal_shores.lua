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
local none={}
local seas={
    TILESET_JOHTO={surface=set(20,50,51,66,67,88),rail=set(73),deck=set(7)},
    TILESET_JOHTO_MODERN={surface=set(20,88),rail=none,deck=none},
    TILESET_KANTO={surface=set(20),rail=set(49),deck=set(75)},
    TILESET_PARK={surface=set(20,95,128,129,144,145),rail=none,deck=none},
    TILESET_FOREST={surface=set(20),rail=none,deck=none},
    TILESET_PORT={surface=set(20),rail=set(34),deck=set(5),pile={1,2,17,18}}
}

-- A flat view of a map in eight-pixel tiles, shared by the outdoor builders.
function S.field(g)
    local f={g=g,w=g.w*2,h=g.h*2,tiles={},cells={},sea=seas[g.tileset] or {surface=none,rail=none,deck=none}}
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            f.cells[z*g.w+x]=c
            for i=0,3 do
                f.tiles[(z*2+math.floor(i/2))*f.w+x*2+i%2]=c and c.tiles[i+1] or 0
            end
        end
    end
    function f.tile(x,z)
        if x>=0 and z>=0 and x<f.w and z<f.h then return f.tiles[z*f.w+x] end
    end
    function f.cell(x,z)
        if x>=0 and z>=0 and x<f.w and z<f.h then return f.cells[math.floor(z/2)*g.w+math.floor(x/2)] end
    end
    return f
end

local function classify(sea,tile,coll)
    if sea.surface[tile] then return "water" end
    if sea.rail[tile] then return "rail" end
    -- The same bricks are a wall on a house. Only a crossing carries 0x72,
    -- or a doormat or floor byte where the pier meets the quay.
    if sea.deck[tile] and (coll==0x72 or coll==0x70 or coll==0) then return "deck" end
    if sea.pile then
        for _,id in ipairs(sea.pile) do
            if id==tile then return "pile" end
        end
    end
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
    for name,d in pairs(sides) do
        local out=d[1]<0 and x<0 or d[1]>0 and x>=f.w or d[2]<0 and z<0 or d[2]>0 and z>=f.h
        local link=out and g.def and g.def.connections and g.def.connections[name]
        local id=link and (link.mapId or link.map)
        local def=id and maps[id]
        if type(def)=="table" and def.width and def.height then
            local shift=(link.offset or 0)*4
            local u,v
            if d[1]~=0 then u,v=x<0 and def.width*4+x or x-f.w,z-shift
            else u,v=x-shift,z<0 and def.height*4+z or z-f.h end
            local signature=g:sample(id,math.floor(u/2),math.floor(v/2))
            if signature then
                local bytes={}
                for n in signature:gmatch("%d+") do bytes[#bytes+1]=tonumber(n) end
                local sea=seas[def.tileset]
                return sea and classify(sea,bytes[1+u%2+2*(v%2)],bytes[5]) or "land"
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

local function surface(p,u,v,kind,coll,tx,tz)
    local low=S.low
    if coll==0x24 or coll==0x2c then
        -- Four tiles meet at the eye of a whirlpool. Pull that corner down.
        local y={low,low,low,low}
        local eye=tz%2==0 and (tx%2==0 and 3 or 4) or (tx%2==0 and 2 or 1)
        y[eye]=low-5
        local a,b=p:pt(u,y[1],v),p:pt(u+8,y[2],v)
        local c,d=p:pt(u+8,y[3],v+8),p:pt(u,y[4],v+8)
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
        for _,x in ipairs({u+1.5,u+5}) do
            p:front(x,x+1.5,low,0,v+1.5,x,v+3,1,4,.95)
            p:plane(p:pt(x+1.5,0,v),p:pt(x+1.5,0,v+1.5),p:pt(x+1.5,low,v+1.5),p:pt(x+1.5,low,v),x,v+3,1,4,.7)
            p:plane(p:pt(x,0,v),p:pt(x,0,v+1.5),p:pt(x,low,v+1.5),p:pt(x,low,v),x,v+3,1,4,.7)
        end
    end
end

-- The outer row or column of a dry tile, continued down to the water. A
-- south-facing bank is the only one drawn at full height on screen.
local function bank(m,x,z,dx,dz,inside,light)
    local p=Parts.at(m,nil,0,0)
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
local function skirt(m,x,z,dx,dz)
    local p=Parts.at(m,nil,0,0)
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
local function kerb(m,x,z,dx,dz)
    local p=Parts.at(m,nil,0,0)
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

-- Draw every wet tile and the banks and decks around it. `taken` marks the
-- tiles under a building. Returns what was found, for the tests.
function S.build(m,f,taken)
    local count={water=0,rail=0,deck=0,pile=0,bank=0,kerb=0,skirt=0}
    local donor
    for i=0,f.w*f.h-1 do
        if f.tiles[i]==20 and f.sea.surface[20] then donor={i%f.w,math.floor(i/f.w)} break end
    end
    local p=Parts.at(m,nil,0,0)
    for z=0,f.h-1 do
        for x=0,f.w-1 do
            local kind=not (taken and taken[z*f.w+x]) and S.kind(f,x,z)
            if kind then
                count[kind]=count[kind]+1
                if kind=="deck" then
                    -- A rail tile already draws the edge above it.
                    for _,d in ipairs({{-1,0},{1,0},{0,1}}) do
                        if S.wet(f,x+d[1],z+d[2]) and not (d[2]==1 and S.kind(f,x,z+1)=="rail") then
                            kerb(m,x,z,d[1],d[2])
                            count.kerb=count.kerb+1
                        end
                    end
                else
                    if kind=="pile" then
                        local d=donor or {x,z}
                        p:top(x*8,x*8+8,z*8,z*8+8,S.low,d[1]*8,d[2]*8,8,8,1)
                    else
                        surface(p,x*8,z*8,kind,f.cell(x,z).coll,x,z)
                    end
                    for _,d in ipairs({{0,-1,.8},{-1,0,.68},{1,0,.62}}) do
                        local wetted=S.wet(f,x+d[1],z+d[2])
                        if wetted==nil and kind~="pile" then
                            skirt(m,x,z,d[1],d[2])
                            count.skirt=count.skirt+1
                        elseif wetted==false then
                            bank(m,x,z,d[1],d[2],f.tile(x+d[1],z+d[2])~=nil,d[3])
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
