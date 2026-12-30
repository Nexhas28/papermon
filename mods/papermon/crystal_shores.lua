-- Water, currents, decks and piers on the outdoor Crystal maps. Water keeps
-- its own place on the live sheet, so the host's ripples run across it.
local _,module=...
local Parts,Grid=module("parts"),module("crystal_grid")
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

-- Connections are in 32-pixel blocks. Place direct neighbours first, then
-- their neighbours, which can fill a corner or the overhang of a short map.
local sides={"west","east","north","south"}
local function connected(f)
    local g=f.g
    local maps=g.world and g.world.maps
    if not maps or not g.def or not next(g.def.connections or none) then return none end
    local out,seen={},{}
    if g.id then seen[g.id]=true end
    local function add(def,x,z,w,h)
        local links=def.connections or none
        for _,side in ipairs(sides) do
            local link=links[side]
            local id=link and (link.mapId or link.map)
            local other=id and maps[id]
            if other and not seen[id] and other.width and other.height then
                local W,H,offset=other.width*4,other.height*4,(link.offset or 0)*4
                local dx=side=="west" and -W or side=="east" and w or offset
                local dz=side=="north" and -H or side=="south" and h or offset
                out[#out+1]={id=id,def=other,x=x+dx,z=z+dz,w=W,h=H}
                seen[id]=true
            end
        end
    end
    add(g.def,0,0,f.w,f.h)
    for i=1,#out do
        local n=out[i]
        add(n.def,n.x,n.z,n.w,n.h)
    end
    return out
end

local function across(f,x,z)
    f.neighbours=f.neighbours or connected(f)
    for _,n in ipairs(f.neighbours) do
        local u,v=x-n.x,z-n.z
        if u>=0 and v>=0 and u<n.w and v<n.h then
            return n.def.tileset,f.g:sampleLive(n.id,floor(u/2),floor(v/2))
        end
    end
end
function S.beyond(f,x,z)
    local ts,a,b,c,d,coll=across(f,x,z)
    if not a then return end
    -- All offsets are whole blocks, so the quadrant is unchanged.
    local q=x%2+2*(z%2)
    local t=q==0 and a or q==1 and b or q==2 and c or d
    local sea=seas[ts]
    return sea and classify(sea,t,coll) or "land",t,ts,coll
end

function S.wet(f,x,z)
    local inside=f.tile(x,z)
    local kind
    if inside then kind=S.kind(f,x,z) else kind=S.beyond(f,x,z) end
    if not inside and not kind then return nil end
    return wet[kind] or false,kind
end

-- Host feet are at (8,16) in a 16-pixel cell. Blend the heights at the
-- ends of a step, retaining only this small table after the mesh is uploaded.
function S.interpolate(w,h,heights,padding)
    local pad=padding or 0
    return function(wx,wz)
        local x=math.max(0,math.min(w-1,(wx-8)/16+pad))
        local z=math.max(0,math.min(h-1,(wz-16)/16+pad))
        local i,j=floor(x),floor(z)
        local k,dx,dz=j*w+i,x-i,z-j
        local a,b=heights[k] or 0,heights[k+1] or 0
        local c,d=heights[k+w] or 0,heights[k+w+1] or 0
        return (a+(b-a)*dx)*(1-dz)+(c+(d-c)*dx)*dz
    end
end

-- Mixed shore cells can be surfed even where one corner is a dry stone.
-- Conversely the hull in the port has water collision but no water surface.
local function depth(sea,a,b,c,d)
    if not sea then return end
    local t=sea.surface
    if t[a] or t[b] or t[c] or t[d] then return S.low end
end
function S.lift(f)
    local w,h=f.g.w,f.g.h
    local heights,stride={},w+2
    for z=0,h-1 do
        for x=0,w-1 do
            local c=f.cells[z*w+x]
            if c and c.water then
                local t=c.tiles
                heights[(z+1)*stride+x+1]=depth(f.sea,t[1],t[2],t[3],t[4])
            end
        end
    end
    -- Include a one-cell margin, so the same crossing has the same height
    -- on either side of the change of map coordinates.
    local function edge(x,z)
        local ts,a,b,c,d,coll=across(f,x*2,z*2)
        local k=(z+1)*stride+x+1
        if not a then
            local i,j=math.max(0,math.min(w-1,x)),math.max(0,math.min(h-1,z))
            heights[k]=heights[(j+1)*stride+i+1]
        elseif Grid.permission(coll)=="water" then
            heights[k]=depth(seas[ts],a,b,c,d)
        end
    end
    for x=-1,w do edge(x,-1);edge(x,h) end
    for z=0,h-1 do edge(-1,z);edge(w,z) end
    if next(heights) then return S.interpolate(stride,h+2,heights,1) end
end

local function pilePost(p,x,v,low)
    p:top(x,x+1.5,v,v+1.5,0,x,v+3,1,1,1)
    p:front(x,x+1.5,low,0,v+1.5,x,v+3,1,4,.95)
    p:plane(p:pt(x+1.5,0,v+1.5),p:pt(x+1.5,0,v),p:pt(x+1.5,low,v),p:pt(x+1.5,low,v+1.5),x,v+3,1,4,.7)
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

-- Face the water, carrying the dry tile's last row or column down the bank.
-- At map seams the dry tile can belong to a different sheet. A negative
-- sample width borrows pixels from the water side instead.
local function bank(p,x,z,dx,dz,width,light)
    local l,t,low=x*8,z*8,S.low
    if dz~=0 then
        local e=dz<0 and t or t+8
        local a,b=dz<0 and l or l+8,dz<0 and l+8 or l
        p:plane(p:pt(a,0,e),p:pt(b,0,e),p:pt(b,low,e),p:pt(a,low,e),a,e,b-a,dz*width,light)
    else
        local e=dx<0 and l or l+8
        local a,b=dx<0 and t or t+8,dx<0 and t+8 or t
        p:plane(p:pt(e,0,a),p:pt(e,low,a),p:pt(e,low,b),p:pt(e,0,b),e,a,dx*width,b-a,light)
    end
end

-- Keep the raised strips on the deck. At a corner, stop the horizontal
-- strip at the side strip to avoid two overlapping tops.
local function kerb(p,x,z,dx,dz,west,east)
    local l,t=x*8,z*8
    local X,Z,Y=l+8,t+8,1.6
    local u,v,w,h
    if dx~=0 then
        u,v,w,h=dx<0 and l or X-1,t,1,8
        l=dx<0 and l or X-1.5
        X=l+1.5
    else
        v,h=dz<0 and t or Z-1,1
        t=dz<0 and t or Z-1.5
        Z=t+1.5
        if west then l=l+1.5 end
        if east then X=X-1.5 end
        u,w=l,X-l
    end
    p:top(l,X,t,Z,Y,u,v,w,h,.92)
    p:front(l,X,0,Y,Z,u,v+h-1,w,1,.8)
    p:plane(p:pt(X,Y,t),p:pt(l,Y,t),p:pt(l,0,t),p:pt(X,0,t),u+w,v,-w,1,.72)
    p:plane(p:pt(l,Y,Z),p:pt(l,0,Z),p:pt(l,0,t),p:pt(l,Y,t),u,v+h,1,-h,.68)
    p:plane(p:pt(X,Y,t),p:pt(X,0,t),p:pt(X,0,Z),p:pt(X,Y,Z),u+w,v,-1,h,.68)
end

-- Place the side kerbs before fitting the north and south strips.
local directions={{-1,0,.68},{1,0,.62},{0,-1,.8},{0,1,.92}}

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
    -- The selected border belongs to the current map. Keep both versions
    -- of the rim for a neighbour which can be seen with either border.
    local edges=f.g.edgeMeshes
    local dry=edges and Parts.at(edges.dry,nil,0,0) or not f.g.waterBorder and p
    local sea=edges and Parts.at(edges.wet,nil,0,0) or f.g.waterBorder and p
    for z=0,fh-1 do
        local row=z*fw
        for x=0,fw-1 do
            local kind=not (taken and taken[row+x]) and S.kind(f,x,z)
            if kind then
                count[kind]=count[kind]+1
                if kind=="deck" then
                    -- A rail tile already draws the edge above it.
                    local west,east
                    for i=1,#directions do
                        local d=directions[i]
                        local water,nextKind=S.wet(f,x+d[1],z+d[2])
                        if water and not (d[2]==1 and nextKind=="rail") then
                            kerb(p,x,z,d[1],d[2],west,east)
                            if d[1]<0 then west=true elseif d[1]>0 then east=true end
                            count.kerb=count.kerb+1
                        end
                    end
                else
                    if kind=="pile" then
                        p:top(x*8,x*8+8,z*8,z*8+8,S.low,(donorX or x)*8,(donorZ or z)*8,8,8,1)
                    else
                        surface(p,x*8,z*8,kind,f.cell(x,z).coll,x,z)
                    end
                    for i=1,#directions do
                        local d=directions[i]
                        local u,v=x+d[1],z+d[2]
                        local wetted=S.wet(f,u,v)
                        if wetted==nil and dry then
                            bank(dry,x,z,d[1],d[2],-2,d[2]<0 and 1 or 1.22)
                            count.skirt=count.skirt+1
                        elseif wetted==false then
                            bank(p,x,z,d[1],d[2],f.tile(u,v) and 1 or -1,d[3])
                            count.bank=count.bank+1
                        end
                    end
                end
            end
        end
    end
    if sea then
        -- Water fill continues the sea at its own level. Only the dry
        -- sections of an unconnected edge need a wall down to that level.
        local function step(x,z,dx,dz,light)
            if not S.wet(f,x,z) and not S.beyond(f,x+dx,z+dz) then
                bank(sea,x+dx,z+dz,-dx,-dz,1,light)
            end
        end
        for x=0,fw-1 do step(x,0,0,-1,.92);step(x,fh-1,0,1,.8) end
        for z=0,fh-1 do step(0,z,-1,0,.62);step(fw-1,z,1,0,.68) end
    end
    return count
end
return S
