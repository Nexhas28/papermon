-- Pick a 3D battle venue for any Pokémon Crystal (Gen 2) map and encounter.
local okField,FieldMoves=pcall(require,"src.world.gen2.FieldMoves")
if not okField or type(FieldMoves)~="table" then FieldMoves=nil end
local okPerm,Permissions=pcall(require,"src.world.gen2.Permissions")
if not okPerm or type(Permissions)~="table" then Permissions=nil end

local CV={}

-- Battle type constants (src/battle/gen2/Battle.lua).
local BATTLETYPE_FISH=4
local BATTLETYPE_CONTEST=6
local BATTLETYPE_TREE=8

local EXACT={
    -- Johto Gyms
    VIOLET_GYM="gym.flying",
    AZALEA_GYM="gym.bug",
    GOLDENROD_GYM="gym.normal",
    ECRUTEAK_GYM="gym.ghost",
    CIANWOOD_GYM="gym.fighting",
    OLIVINE_GYM="gym.steel",
    MAHOGANY_GYM="gym.ice",
    BLACKTHORN_GYM_1F="gym.dragon",
    BLACKTHORN_GYM_2F="gym.dragon",
    -- Kanto Gyms & Dojo
    PEWTER_GYM="gym.rock",
    CERULEAN_GYM="gym.water",
    VERMILION_GYM="gym.electric",
    CELADON_GYM="gym.grass",
    FUCHSIA_GYM="gym.poison",
    SAFFRON_GYM="gym.psychic",
    SEAFOAM_GYM="gym.fire",
    VIRIDIAN_GYM="gym.ground",
    FIGHTING_DOJO="dojo",
    -- Indigo Plateau Elite Four & Champion
    WILLS_ROOM="league.psychic",
    KOGAS_ROOM="league.poison",
    BRUNOS_ROOM="league.rock",
    KARENS_ROOM="league.dark",
    LANCES_ROOM="league.dragon",
    HALL_OF_FAME="league.champion",
    -- Landmarks
    SILVER_CAVE_ROOM_3="summit",
    TIN_TOWER_ROOF="tin_roof",
    BURNED_TOWER_1F="burned_tower",
    ECRUTEAK_TIN_TOWER_ENTRANCE="pagoda",
    DANCE_THEATER="pagoda",
    WISE_TRIOS_ROOM="pagoda",
    RUINS_OF_ALPH_RESEARCH_CENTER="office",
    DRAGON_SHRINE="league.dragon",
    GOLDENROD_DEPT_STORE_B1F="works",
    ELMS_LAB="office",
    OAKS_LAB="office",
    POWER_PLANT="works",
    UNDERGROUND_PATH="works",
    VERMILION_PORT_PASSAGE="works",
    OLIVINE_PORT_PASSAGE="works",
    FAST_SHIP_B1F="works",
    BATTLE_TOWER_BATTLE_ROOM="gym",
    TRAINER_HOUSE_B1F="gym",
}

local COASTAL={
    ROUTE_12=true,ROUTE_13=true,ROUTE_19=true,ROUTE_20=true,ROUTE_21=true,
    ROUTE_26=true,ROUTE_27=true,ROUTE_32=true,ROUTE_34=true,ROUTE_40=true,ROUTE_41=true,
    NEW_BARK_TOWN=true,CINNABAR_ISLAND=true,PALLET_TOWN=true,
    OLIVINE_CITY=true,OLIVINE_PORT=true,CIANWOOD_CITY=true,CHERRYGROVE_CITY=true,
    VERMILION_CITY=true,VERMILION_PORT=true,
}

local MOUNTAIN={
    SILVER_CAVE_OUTSIDE=true,ROUTE_28=true,ROUTE_45=true,ROUTE_46=true,
}

local BEACH={
    CIANWOOD_CITY=true,OLIVINE_PORT=true,VERMILION_PORT=true,
}

local OUTDOOR_TILESETS={
    TILESET_JOHTO=true,TILESET_JOHTO_MODERN=true,TILESET_KANTO=true,
    TILESET_BATTLE_TOWER_OUTSIDE=true,TILESET_PARK=true,TILESET_FOREST=true,
}

local INDOOR_TILESETS={
    TILESET_TOWER="pagoda",
    TILESET_RUINS_OF_ALPH="ruins",
    TILESET_RADIO_TOWER="office",
    TILESET_FACILITY="office",
    TILESET_LAB="office",
    TILESET_UNDERGROUND="works",
    TILESET_BATTLE_TOWER_INSIDE="gym",
}

local function isIcePath(id,tileset)
    return id:find("^ICE_PATH")~=nil or tileset=="TILESET_ICE_PATH"
end

local function isCaveMap(id,env,tileset)
    if id=="ILEX_FOREST" then return false end
    if env=="CAVE" or env=="DUNGEON" then return true end
    if tileset=="TILESET_CAVE" or tileset=="TILESET_DARK_CAVE" then return true end
    return id:find("^WHIRL_ISLAND")~=nil
        or id:find("^SLOWPOKE_WELL")~=nil
        or id:find("^UNION_CAVE")~=nil
        or id:find("^DARK_CAVE")~=nil
        or id:find("^MOUNT_MORTAR")~=nil or id:find("^MT_MORTAR")~=nil
        or id=="MOUNT_MOON" or id=="MT_MOON"
        or id=="TOHJO_FALLS"
        or id:find("^DRAGONS_DEN")~=nil
        or id:find("^SILVER_CAVE_ROOM")~=nil or id=="SILVER_CAVE_ITEM_ROOMS"
        or id=="BURNED_TOWER_B1F"
        or id=="DIGLETTS_CAVE"
        or id:find("^ROCK_TUNNEL")~=nil
        or id=="VICTORY_ROAD"
end

local function isCoastal(id)
    if COASTAL[id] then return true end
    return id:find("^OLIVINE_")~=nil or id:find("^CIANWOOD_")~=nil
        or id:find("^CHERRYGROVE_")~=nil or id:find("^VERMILION_")~=nil
end

local function landmark(id)
    local exact=EXACT[id]
    if exact then return exact end
    if id:find("^SPROUT_TOWER_") or id:find("^TIN_TOWER_") then return "pagoda" end
    if id:find("^RUINS_OF_ALPH_") and id~="RUINS_OF_ALPH_OUTSIDE" then return "ruins" end
    if id:find("^RADIO_TOWER_") or id:find("^LAV_RADIO_TOWER_")
        or id:find("^SILPH_CO_") or id:find("^OLIVINE_LIGHTHOUSE_")
        or id:find("_DEPT_STORE_") then
        return "office"
    end
    if id:find("^TEAM_ROCKET_BASE_") or id:find("^GOLDENROD_UNDERGROUND") then return "works" end
    return nil
end

function CV.venue(mapId,env,tileset,opts)
    local id=type(mapId)=="string" and mapId or ""
    env=type(env)=="string" and env or ""
    tileset=type(tileset)=="string" and tileset or ""
    opts=type(opts)=="table" and opts or {}

    local water=opts.surfing or opts.fishing
    local place=landmark(id)
    if place then return place end

    if isIcePath(id,tileset) then return water and "icecavepool" or "icecave" end

    if id=="BURNED_TOWER_B1F" then return water and "cavepool" or "cave" end
    if id=="ILEX_FOREST" then return water and "pond" or "forest" end

    if water then
        if isCaveMap(id,env,tileset) then return "cavepool" end
        if isCoastal(id) then return "sea" end
        return "pond"
    end

    if id=="CINNABAR_ISLAND" then return "volcano" end
    if MOUNTAIN[id] then return "mountain" end
    if BEACH[id] then return "beach" end

    if env=="CAVE" or tileset=="TILESET_CAVE" or tileset=="TILESET_DARK_CAVE" then return "cave" end

    local outdoors=env=="ROUTE" or env=="TOWN"
        or (env=="" and (OUTDOOR_TILESETS[tileset] or id:find("^ROUTE_")))
    if outdoors then
        if opts.tree then return "forest" end
        if opts.grass or (opts.contest and id:find("^NATIONAL_PARK")) then return "tallgrass" end
        return "route"
    end

    local indoor=INDOOR_TILESETS[tileset]
    if indoor then return indoor end
    if tileset:find("_WORD_ROOM$") then return "ruins" end
    return "indoors"
end

local function isSurfing(state)
    if FieldMoves and type(FieldMoves.isSurfing)=="function" then
        local ok,res=pcall(FieldMoves.isSurfing,state)
        if ok then return res==true end
    end
    return state=="surf" or state=="surf_pika"
end

local function isGrass(coll)
    if type(coll)~="number" then return false end
    if Permissions and type(Permissions.isGrass)=="function" then
        local ok,res=pcall(Permissions.isGrass,coll)
        if ok and res then return true end
    end
    if Permissions and type(Permissions.isSuperTallGrass)=="function" then
        local ok,res=pcall(Permissions.isSuperTallGrass,coll)
        if ok and res then return true end
    end
    local b=coll%256
    return b==0x10 or b==0x14 or b==0x18 or b==0x1c
end

local function isWater(coll)
    if type(coll)~="number" then return false end
    if Permissions and type(Permissions.isWater)=="function" then
        local ok,res=pcall(Permissions.isWater,coll)
        if ok then return res==true end
    end
    local b=coll%256
    local hi=math.floor(b/16)
    return hi==0x3 or hi==0xc or (hi==0x2 and (b%4)~=3)
end

local optsScratch={}
local lastMap,lastEnv,lastTile,lastSurf,lastFish,lastGrass,lastTree,lastContest,lastVenue
function CV.forState(st)
    local world=type(st)=="table" and type(st.game)=="table" and st.game.world or nil
    local map=type(world)=="table" and world.map or nil
    local def=type(map)=="table" and map.def or nil
    local mapId=(type(map)=="table" and map.id) or (type(def)=="table" and def.id) or ""
    local env=(type(def)=="table" and def.environment) or (type(map)=="table" and map.environment) or ""
    local tileset=(type(def)=="table" and def.tileset) or (type(map)=="table" and map.tileset) or ""

    local coll
    if type(world)=="table" and type(world.playerCollision)=="function" then
        local ok,c=pcall(world.playerCollision,world)
        if ok then coll=c end
    end

    local battle=type(st)=="table" and type(st.battle)=="table" and st.battle or nil
    local bt=battle and battle.battleType
    local surfing=(type(world)=="table" and isSurfing(world.playerState)) or isWater(coll)
    local fishing=bt==BATTLETYPE_FISH or bt=="fish"
    local tree=bt==BATTLETYPE_TREE or bt=="tree"
    local contest=(type(st)=="table" and st.contest and true) or bt==BATTLETYPE_CONTEST or bt=="contest" or false
    local grass=isGrass(coll)

    if lastVenue~=nil and mapId==lastMap and env==lastEnv and tileset==lastTile
            and surfing==lastSurf and fishing==lastFish and grass==lastGrass
            and tree==lastTree and contest==lastContest then
        return lastVenue
    end

    optsScratch.surfing,optsScratch.fishing,optsScratch.grass,optsScratch.tree,optsScratch.contest=
        surfing,fishing,grass,tree,contest
    lastMap,lastEnv,lastTile,lastSurf,lastFish,lastGrass,lastTree,lastContest=
        mapId,env,tileset,surfing,fishing,grass,tree,contest
    lastVenue=CV.venue(mapId,env,tileset,optsScratch)
    return lastVenue
end

return CV
