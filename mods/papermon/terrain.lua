local _,module=...
local Interior=module("interior")
local Fences=module("fences")
local Street=module("streets")
local Land=module("landforms")
local Art=module("art")
local B=module("buildings")
local T={}
local Canopy=module("canopy")
local Groundcover=module("groundcover")
local Water=module("water")
local Quay=module("quay")
local Deck=module("deck")
local Walkways=module("walkways")
local Masonry=module("masonry")
local Terrace=module("terrace")
local Steps=module("steps")
local Bridges=module("bridges")
local Doorstep=module("doorstep")
local Portico=module("portico")
local Parks,Stall=module("parks"),module("stall")
local Rubble=module("rubble")
local function grass(m,g,x,z,shade)
    local u,v=g:swatch(2+(x+g.originX+(z+g.originZ)*3)%4,0)
    m:floor(x,z,1,1,0,u,v,shade)
end
local Fountains=module("fountains")

local Plateau=module("plateau")
local Banks=module("banks")
local function surface(m,g,x,z,c)
    c=c or g:at(x,z)
    if c.distant then return end
    local id=c.mid
    if c.infill then
        if c.stall then Stall.draw(m,g,x,z,c) end
        if c.cairn or c.gardenRock then Rubble.draw(g,x,z,c) end
        return Art.ground(m,g,x,z,c.infill,1,c.pair)
    end
    if c.unpaint then return Art.ground(m,g,x,z) end
    if g.dock and Quay.tile(m,g,x,z,c) then return end
    if Bridges.tile(m,g,x,z,c) then return end
    local building=g.building[g.key(x,z)]
    -- A secondary roof stamp can contain half a pine above the eave.
    if id>=0x280 then Canopy.covered(g,x,z,c) end
    -- Composite tiles can own both a roof and a rail on its back edge.
    local fence=Fences.collect(m,g,x,z,c,building)
    if building then
        -- The cliff behind a house continues down to its back wall.
        if c.eave and Land.raise(m,g,x,z,c) then return end
        -- A shoreline and a roof can share an atlas cell. The roof
        -- already has its own pitch, so keep the water and reef below.
        if z==building.z and c.beh==0x15 and not building.onWater then
            return Water.tile(m,g,x,z,c,"roof")
        end
        if building.onWater then
            Water.tile(m,g,x,z,c,true)
            if not c.support then g:stand(x,z,building.support) end
            return
        end
        -- A projecting planter or canopy owns part of the next cell.
        -- Its doorstep keeps the actual street boundary underneath.
        if z>=building.z+building.d then
            if building.code==0x296 then return Art.ground(m,g,x,z,0xd4,1,c.pair) end
            if id<0x280 then return m:floor(x,z,1,1,0) end
            local ts=g.sources[c.pair]
            return Art.ground(m,g,x,z,Art.substrate(ts,Art.tile(ts,id),true),nil,c.pair)
        end
        if z==building.z and Doorstep.rearPath(m,g,x,z) then return end
        if building.paving then
            local u,v=g:sampleOr(building.paving,x,z,c.pair)
            return m:floor(x,z,1,1,0,u,v)
        end
        return grass(m,g,x,z,1)
    end
    if c.rearSill then return Doorstep.rearPath(m,g,x,z,c.rearSill) end
    if c.gatePath and not fence then return Art.ground(m,g,x,z,c.gatePath,1,c.pair) end
    if fence or id>=0x280 and Parks.tile(m,g,x,z,c) or Terrace.tile(m,g,x,z,c) or Masonry.tile(m,g,x,z,c)
        or Walkways.timber(m,g,x,z,c) or Street.sign(m,g,x,z,c) then return end
    if id>=0x2cd and id<=0x2d8 and c.pair:find("4b3c",1,true) then
        if g.sward then c.basin=true; Fountains.verge(g,x,z,c) end
        grass(m,g,x,z,1)
        if id==0x2d1 then Fountains.garden(m,g,x,z) end
        return
    end
    if Steps.tile(m,g,x,z,c) or Land.raise(m,g,x,z,c) or Canopy.draw(m,g,x,z,c) then return end
    if not Groundcover.draw(m,g,x,z,c) and not Water.tile(m,g,x,z,c) then
        m:floor(x,z,1,1,0)
    end
end
local function occupy(g,b,rect,foundation)
    local footprint=rect.copyFrom or rect
    for dz=0,footprint.d-1 do
        g:contact(rect.x+.26,footprint.z+dz+.5,.89,1.1,.38)
        g:contact(rect.x+rect.w-.26,footprint.z+dz+.5,.89,1.1,.38)
    end
    for z=rect.z,rect.z+rect.d-1+(rect.tail or 0) do
        for x=rect.x,rect.x+rect.w-1 do
            g.building[g.key(x,z)]=b
            local c=g:at(x,z)
            if c and g.climb and z<rect.z+rect.d and not c.steps then
                if z==rect.z and c.beh==0x15 then c.plate=nil
                else c.plate=foundation end
            end
        end
    end
end
-- Trees behind a building stop short of its farthest edge, including the
-- solid trim still in the queue.
local function rearEdge(m,first,box)
    local rear=math.huge
    local verts,solids=m.vertices,m.solids
    for i=first,#verts do
        local z=verts[i][3]
        if z<rear then rear=z end
    end
    for i=box,#solids do
        local z=solids[i].lo[3]
        if z<rear then rear=z end
    end
    return rear
end
-- B.draw depends on the fully surveyed building, including its foundation,
-- cladding and roof. Party walls are joined separately after every building
-- is in place. Ignore those links and the outputs of the previous draw.
local derived={neighbors=true,geometry=true,rear=true,envelope=true,windows=true,firstVertex=true,lastVertex=true}
local function samePlan(a,b,skip)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do
        if not (skip and skip[k]) and not samePlan(v,b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k]==nil and not (skip and skip[k]) then return false end
    end
    return true
end
local function building(m,g,b,previous)
    if not g.def or g.resident or g.overlook then return B.draw(m,b) end
    local old=previous and previous.def==g.def and not previous.released and previous.building[g.key(b.x,b.z)]
    if old and old.geometry and old.geometry.kind==m.kind and samePlan(b,old,derived) then
        b.geometry,b.envelope,b.windows=old.geometry,old.envelope,old.windows
        g.reusedBuildings=(g.reusedBuildings or 0)+1
        m:replayBuilding(b.geometry)
    else
        b.geometry=m:recordBuilding(B.draw,b)
    end
end
local function build(m,g,previous)
    if Quay.terminal(m,g) then return end
    if not g.outdoor then return Interior.draw(m,g) end
    if g.marine and Deck.draw(m,g) then return end
    if g.sources.general__rom_082d4b24 then Quay.scan(m,g) end
    Bridges.channels(g)
    -- Resolve shared ownership before the floor pass. Lamp heads,
    -- bicycles and gangways all extend into a neighbouring square.
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if not c.void then
                Bridges.plan(m,g,x,z,c)
                if c.mid>=0x280 then
                    Parks.plan(g,x,z,c)
                    if c.mid==0x2a8 and c.pair=="sevii_outdoor" then Stall.plan(g,x,z) end
                    if c.mid==0x35b then Canopy.cape(g,x,z,c) end
                    if c.beh==0x64 then Canopy.passage(g,x,z,c) end
                    Rubble.outdoors(g,x,z,c)
                end
            end
        end
    end
    Terrace.plan(g)
    if g.checkpoint then g.checkpoint(g) end
    Steps.plan(g)
    if g.checkpoint then g.checkpoint(g) end
    Plateau.plan(g,Banks.stairEdge,Rubble.loose,Land.barrier)
    if g.checkpoint then g.checkpoint(g) end
    local structures=B.detect(g)
    if g.checkpoint then g.checkpoint(g) end
    g.structures=structures
    for _,b in ipairs(structures) do
        if g.checkpoint then g.checkpoint(g) end
        local firstRow,lastRow=B.extend(g,b)
        local link=g.roofLink
        if link and b.doorX==link.door and b.z+b.d-1==link.row then
            b.deckDepth=link.span*b.w*16/link.width
            g.hostBuilding=b
        end
        Walkways.foundation(m,g,b)
        -- One foundation for the whole model, its animated door and
        -- the floor under its footprint. Piers own a separate deck.
        local foundation
        if g.climb and not b.onWater then
            local street=g:at(b.doorX,b.z+b.d)
            foundation=street and street.plate
            b.support,g.lift=foundation,foundation
        end
        Art.cladding(g,b)
        Portico.plan(m,g,b)
        b.doorHeight=B.doorHeight(b)
        local first,box=#m.vertices+1,#m.solids+1
        if g.checkpoint then g.checkpoint(g) end
        building(m,g,b,previous)
        if g.checkpoint then g.checkpoint(g) end
        b.rear=rearEdge(m,first,box)
        if b==g.hostBuilding then b.firstVertex,b.lastVertex=first,#m.vertices end
        local footprint=b.copyFrom or b
        for dx=0,b.w-1 do
            g:contact(b.x+dx+.5,footprint.z+footprint.d-.24,1.22,.81,.41)
        end
        occupy(g,b,b,foundation)
        if b.back then occupy(g,b,b.back,foundation) end
        if b.back or b.annex=="rear" then Doorstep.rearLanding(g,b.back or b) end
        g.lift=nil
        if firstRow then Banks.backfill(g,b.x,b.w,firstRow,lastRow) end
    end
    B.join(m,structures,g)
    if g.checkpoint then g.checkpoint(g) end
    local s=g.survey or g
    for z=s.z0,s.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if c.mid>=0x200 or c.mid==0x73 or c.mid==0x75 then Land.plan(g,x,z,c) end
        end
    end
    Land.connect(g)
    if g.checkpoint then g.checkpoint(g) end
    Plateau.join(g,Land.rock)
    if g.checkpoint then g.checkpoint(g) end
    Terrace.shelve(g,Land.ridge)
    if g.checkpoint then g.checkpoint(g) end
    Banks.plan(g,Land.ridge)
    if g.survey then g:crop() end
    if g.checkpoint then g.checkpoint(g) end
    g.distances=nil
    -- Only the actual ground pass owns lawn. Model parts, material samples
    -- and later overlays may also emit flat faces.
    if g.sward then m.lawnGrid=g end
    local checkpoint=g.checkpoint
    if g.grade then
        local curX,curZ,curC
        local function gradedSurface() surface(m,g,curX,curZ,curC) end
        for z=g.z0,g.z1 do
            for x=g.x0,g.x1 do
                if checkpoint and (x-g.x0)%8==0 then checkpoint(g) end
                curX,curZ,curC=x,z,g:at(x,z)
                Terrace.level(m,g,curC,z,gradedSurface)
            end
        end
    elseif g.high then
        for z=g.z0,g.z1 do
            for x=g.x0,g.x1 do
                if checkpoint and (x-g.x0)%8==0 then checkpoint(g) end
                local c=g:at(x,z)
                if c and c.plate then
                    Plateau.begin(m,g,c)
                    surface(m,g,x,z,c)
                    Plateau.finish(m,g,c,x,z)
                else
                    surface(m,g,x,z,c)
                end
            end
        end
    else
        for z=g.z0,g.z1 do
            for x=g.x0,g.x1 do
                if checkpoint and (x-g.x0)%8==0 then checkpoint(g) end
                surface(m,g,x,z)
            end
        end
    end
    m.lawnGrid=nil
    Fences.join(g)
    if g.checkpoint then g.checkpoint(g) end
end
function T.draw(m,g,previous)
    m.ground,m.solids={},{}
    if g.outdoor or g.cave then g.bankHeight=Banks.rise(g) end
    if g.outdoor or g.cave then m.bankRuns={} end
    build(m,g,previous)
    m.bankRuns=nil
    Water.polish(m,g)
    if g.checkpoint then g.checkpoint(g) end
    m:join(g)
    if g.checkpoint then g.checkpoint(g) end
    m:align(g)
    if g.checkpoint then g.checkpoint(g) end
    Terrace.finish(m,g)
    if g.checkpoint then g.checkpoint(g) end
    m:stitch(g)
    if g.checkpoint then g.checkpoint(g) end
    if g.overlook then module("overlook").draw(m,g,T.draw) end
end
return T
