-- Choose a renderer for each Crystal map. Measured rooms come first, then
-- the renderer of the tileset, then a textured floor for anything unknown.
local _,module=...
local Grid,Mesh,Parts=module("crystal_grid"),module("mesh"),module("parts")
local Scene={}

local function set(names)
    local out={}
    for name in names:gmatch("%S+") do out["TILESET_"..name]=true end
    return out
end
local landscape=set("JOHTO JOHTO_MODERN KANTO BATTLE_TOWER_OUTSIDE PARK FOREST")
local rock=set("CAVE RUINS_OF_ALPH ICE_PATH DARK_CAVE BETA_WORD_ROOM HO_OH_WORD_ROOM KABUTO_WORD_ROOM "
    .."OMANYTE_WORD_ROOM AERODACTYL_WORD_ROOM")

-- Tilesets are shared by unlike places, so the header has a say as well.
function Scene.profile(g)
    if g.id=="TIN_TOWER_ROOF" then return "land" end
    if g.tileset=="TILESET_PORT" then return g.environment=="ROUTE" and "land" or "rooms" end
    if landscape[g.tileset] then return "land" end
    if rock[g.tileset] and g.environment~="INDOOR" and g.id~="HALL_OF_FAME" then return "caves" end
    return "rooms"
end

local function bedroomSlots(g)
    local blocks=g.blocks
    return blocks[9]~=5,blocks[12]~=5,blocks[4]~=2
end

-- In these rooms an actor on the same row as a foot stands behind it.
local function behind(ranges)
    local out={}
    for i,range in ipairs(ranges) do out[i]={footPx=range[1]+.01,endIndex=range[2]} end
    return out
end
local specials={
    PLAYERS_HOUSE_2F={w=8,h=6,build=function(g)
        local Bedroom=module("bedroom")
        local base,front=Bedroom.build(g.image,bedroomSlots(g))
        return {base=base,front=front,ranges=behind({{64,#front.indices}}),
            project=function(point,wx,wz,world)
                local p,z,lift,light=world.player,wz,0,1
                if wx==p.px+8 and wz==p.py+16 then z,lift,light=Bedroom.stairPose(wx,wz) end
                local x,y,scale=point(wx/16,z/16,lift/16)
                -- The two doll slots sit at the centre of the raised table.
                if wz==80 and wx>=64 and wx<96 then y=y-4*scale end
                return x,y,scale,scale,light
            end}
    end},
    PLAYERS_HOUSE_1F={w=10,h=8,build=function(g)
        local base,front,ranges=module("crystal").downstairs(g.image)
        return {base=base,front=front,ranges=behind(ranges)}
    end},
    ELMS_LAB={w=10,h=12,build=function(g)
        local Lab=module("elms_lab")
        local base,front,ranges=Lab.build(g.image)
        return {base=base,front=front,ranges=behind(ranges),ground=Lab.ground,
            project=function(point,wx,wz,world) return Lab.project(point,wx,wz,world.healAnim) end}
    end}
}

local function special(g)
    local room=specials[g.id]
    return room and g.w==room.w and g.h==room.h and room
end

-- Only slot occupancy changes the bedroom mesh. Variants reuse the live UVs.
function Scene.layout(g)
    if g.id=="PLAYERS_HOUSE_2F" and special(g) then
        local bed,plant,poster=bedroomSlots(g)
        return (bed and 1 or 0)+(plant and 2 or 0)+(poster and 4 or 0)
    end
end

local renderers={
    land=function() return module("crystal_land") end,
    rooms=function() return module("crystal_rooms") end,
    caves=function() return module("crystal_caves") end
}
local edges={land="outdoor",rooms="indoor",caves="cave"}

-- Keep only ranges the shared draw loop can follow. Everything left over is
-- drawn after the actors.
local function finish(scene,profile)
    assert(type(scene)=="table","no scene")
    local base,front=scene.base,scene.front
    local total=front and #front.indices or 0
    assert(base and #base.indices>0 or total>0,"empty scene")
    local ranges,foot,last={},-math.huge,0
    for _,range in ipairs(scene.ranges or {}) do
        local z,stop=range.footPx,range.endIndex
        assert(z>=foot and stop>=last and stop<=total and stop%3==0,"unordered ranges")
        if stop>last then ranges[#ranges+1]={footPx=z,endIndex=stop} end
        foot,last=z,stop
    end
    if last<total then ranges[#ranges+1]={footPx=math.huge,endIndex=total} end
    scene.ranges=ranges
    scene.edge=scene.edge or edges[profile]
    return scene
end

function Scene.build(g)
    local profile=Scene.profile(g)
    if profile=="caves" and g.ts then
        local i=g.border+1
        local kind,height=Scene.borderKind(g.tileset,g.ts.blocks[i],g.ts.collision and g.ts.collision[i])
        g.waterBorder,g.caveBorder=kind=="water",height
    end
    local room=special(g)
    local result={profile=profile,matches={},fallback=false}
    local function try(build)
        local ok,scene=pcall(function() return finish(build(),profile) end)
        if ok then result.scene=scene;return true end
        result.err=result.err or tostring(scene)
    end
    if room and try(function() return room.build(g) end) then return result end
    local ok,matches=pcall(function() return module("crystal_rules").match(g) end)
    if ok then result.matches=matches or {} else result.err=result.err or tostring(matches) end
    if try(function() return renderers[profile]().build(g,result.matches) end) then return result end
    result.fallback=true
    result.scene=finish(Grid.fallback(g),profile)
    return result
end

-- The host repeats a 32-pixel block. Preserve its live palette and animation
-- while continuing the field's height and silhouettes over the boundary.
Scene.patch=6
local firs=set("JOHTO JOHTO_MODERN BATTLE_TOWER_OUTSIDE")
local oaks=set("PARK FOREST")
function Scene.borderKind(tileset,block,coll)
    if not block then return "flat",0 end
    if tileset=="TILESET_CAVE" or tileset=="TILESET_DARK_CAVE" then
        if block[1]==12 and block[2]==13 and block[5]==28 and block[6]==29 then return "rocks",0 end
        if block[1]==22 or block[1]==38 then return "shelf",module("crystal_elevation").rise end
    elseif tileset=="TILESET_ICE_PATH" then
        if block[1]==132 and block[2]==133 then return "iceberg",0 end
        if block[1]==170 and block[2]==170 then return "shelf",module("crystal_elevation").rise end
    end
    if firs[tileset] and block[1]==30 and block[3]==30 then return "fir",0 end
    if tileset=="TILESET_KANTO" and block[1]==64 and block[9]==64 then return "bush",0 end
    if oaks[tileset] and block[1]==12 and block[2]==13 and block[3]==14 and block[4]==15 then return "oak",0 end
    if block[1]==20 and coll and coll[1]==0x29 and coll[2]==0x29 and coll[3]==0x29 and coll[4]==0x29 then
        return "water",module("crystal_shores").low
    end
    if tileset=="TILESET_TOWER" and block[1]==1 then return "void",module("crystal_land").voidHeight end
    if landscape[tileset] and (block[1]==17 or block[1]==60) then
        local height=module("crystal_land").borderHeight(tileset,block)
        if height then return "cliff",height end
    end
    return "flat",0
end

local function cliff(p,h)
    -- Connections and map edges are block aligned. Each exposed side
    -- meets the lower paths at zero even if the whole next block is hidden.
    p:top(0,32,0,32,h,0,0,32,32,1)
    p:front(0,32,0,h,32,0,32-h,32,h,.88)
    p:plane(p:pt(32,h,0),p:pt(0,h,0),p:pt(0,0,0),p:pt(32,0,0),0,0,32,h,.84)
    p:plane(p:pt(0,h,0),p:pt(0,h,32),p:pt(0,0,32),p:pt(0,0,0),0,0,32,h,.8)
    p:plane(p:pt(32,h,32),p:pt(32,h,0),p:pt(32,0,0),p:pt(32,0,32),0,0,32,h,.8)
end

-- Piece together a full 8px lawn tile from exposed grass around each
-- silhouette. Repeating just its leftmost columns creates bright stripes.
-- Rectangles are {x,z,width,height,sourceX,sourceZ} in the live block.
local lawn={
    fir={{0,0,2,8,0,0},{2,0,6,3,10,0},{2,3,6,1,1,0},{2,4,2,3,0,4},{4,4,4,3,0,0},{2,7,6,1,1,0}},
    bush={{0,0,2,3,0,0},{0,3,2,5,14,1},{2,0,1,8,15,1},{3,0,2,8,14,13},
        {5,0,1,8,14,13},{6,0,2,3,0,0},{6,3,2,5,14,1}},
    TILESET_PARK={{0,0,3,8,0,16},{3,0,3,3,16,3},{3,3,3,5,3,17},{6,0,2,8,30,16}},
    TILESET_FOREST={{0,0,1,8,0,24},{1,0,4,2,1,0},{1,2,4,3,2,29},{1,5,4,3,1,29},{5,0,3,8,29,24}}
}
local function grass(p,width,rects)
    for z=0,31,8 do
        for x=0,width-1,8 do
            for _,r in ipairs(rects) do
                local u,v=x+r[1],z+r[2]
                p:top(u,u+r[3],v,v+r[4],0,r[5],r[6],r[3],r[4],1)
            end
        end
    end
end

function Scene.border(image,tileset,block,coll)
    local m,cells=Mesh.new(image),{}
    local kind,height=Scene.borderKind(tileset,block,coll)
    local tree=kind=="fir" and module("route").fixtures.tree
    local props=(kind=="oak" or kind=="bush") and module("crystal_land").props
    local size=(tree or kind=="bush") and 1 or 2
    for z=0,Scene.patch-1,2 do
        for x=0,Scene.patch-1,size do
            local first=#m.indices
            local p=Parts.at(m,nil,x,z,x%2,0)
            if tree or props then
                grass(p,size*16,lawn[kind] or lawn[tileset])
                if tree then tree(p,true)
                elseif kind=="oak" then props.oak(p,nil,12)
                else
                    props.bush(p,nil,12)
                    props.bush(Parts.at(m,nil,x,z+1,x%2,1),nil,12)
                end
            elseif kind=="cliff" then cliff(p,height)
            elseif kind=="rocks" then
                local rocks=module("crystal_rocks")
                for j=0,1 do
                    for i=0,1 do rocks.boulder(m,x+i,z+j,i,j,1,1) end
                end
            elseif kind=="iceberg" then module("crystal_rocks").boulder(m,x,z,0,0,2,18/16)
            else p:top(0,32,0,32,height,0,0,32,32,1) end
            cells[#cells+1]={x,z,first+1,#m.indices-first,size}
        end
    end
    return m,cells
end
return Scene
