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

-- The void beyond a map repeats one 32-pixel block of the host's border.
-- Known tree blocks grow the field's trees. Others stay flat.
Scene.patch=6
local firs={TILESET_JOHTO=true,TILESET_JOHTO_MODERN=true,TILESET_BATTLE_TOWER_OUTSIDE=true}
function Scene.border(image,tileset,block)
    local m,cells=Mesh.new(image),{}
    local tall=firs[tileset] and block[1]==30 and block[3]==30
    local small=tileset=="TILESET_KANTO" and block[1]==64 and block[9]==64
    local tree=(tall or small) and module("route").fixtures.tree
    -- The two columns of clear lawn beside the crown, as {row,rows}. One flat
    -- colour would leave a step where the grass of the map ends.
    local lawn=small and {12,4} or {0,8}
    for z=0,Scene.patch-1,2 do
        for x=0,Scene.patch-1 do
            local first=#m.indices
            local p=Parts.at(m,nil,x,z,x%2,0)
            if tree then
                for v=0,31,lawn[2] do
                    for u=0,15,2 do p:top(u,u+2,v,v+lawn[2],0,0,lawn[1],2,lawn[2],1) end
                end
                tree(p,tall)
                if small then tree(Parts.at(m,nil,x,z+1,x%2,1),false) end
            else p:top(0,16,0,32,0,0,0,16,32,1) end
            -- A cell is {x,z,start,count}, one column of two rows.
            cells[#cells+1]={x,z,first+1,#m.indices-first}
        end
    end
    return m,cells
end
return Scene
