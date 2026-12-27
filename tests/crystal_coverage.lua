-- No argument: a small asset-free dispatch matrix. Pass the local Crystal
-- import root to validate all generated definitions without writing assets.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Grid=import("crystal_grid")
local file=io.open("mods/papermon/crystal_scene.lua","r")
local Scene,Caves
if file then
    file:close()
    Scene=import("crystal_scene")
else
    Caves=import("crystal_caves")
end

local function matrix()
    local names=[[
        JOHTO JOHTO_MODERN KANTO BATTLE_TOWER_OUTSIDE HOUSE PLAYERS_HOUSE POKECENTER GATE PORT LAB
        FACILITY MART MANSION GAME_CORNER ELITE_FOUR_ROOM TRADITIONAL_HOUSE TRAIN_STATION CHAMPIONS_ROOM
        LIGHTHOUSE PLAYERS_ROOM POKECOM_CENTER BATTLE_TOWER_INSIDE TOWER CAVE PARK RUINS_OF_ALPH RADIO_TOWER
        UNDERGROUND ICE_PATH DARK_CAVE FOREST BETA_WORD_ROOM HO_OH_WORD_ROOM KABUTO_WORD_ROOM
        OMANYTE_WORD_ROOM AERODACTYL_WORD_ROOM UNKNOWN
    ]]
    local maps,sets={},{}
    local n=0
    for name in names:gmatch("%S+") do
        n=n+1
        local id,ts="TEST_"..name,"TILESET_"..name
        local outside=n<=4 or n==9 or n==25 or n==31
        local cave=n==24 or n==26 or n==29 or n==30 or (n>=32 and n<=36)
        maps[id]={id=id,tileset=ts,tilesetId=n,width=2,height=2,blocks={1,1,1,1},borderBlock=1,
            environment=outside and "ROUTE" or cave and "CAVE" or "INDOOR",objects={},warps={},
            palette=n==30 and "PALETTE_DARK" or "PALETTE_DAY",
            expected=n<=36 and (outside and "land" or cave and "caves" or "rooms") or nil}
        sets[ts]={blocks={{},{12,13,22,22,28,29,22,22,22,22,22,22,22,22,22,22}},collision={{},{7,0,0,0}}}
    end
    return maps,sets
end

local function finite(n) return math.abs(n)<math.huge end
local function validate(mesh)
    if not mesh then return 0 end
    assert(#mesh.indices%3==0,"partial triangle")
    for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i],"bad vertex index") end
    for _,v in ipairs(mesh.vertices) do
        for j=1,16 do assert(finite(v[j]),"nonfinite vertex") end
        for j=4,5 do
            assert(v[j]>=-1e-7 and v[j]<=1+1e-7,"UV out of range: "..v[j])
        end
    end
    return #mesh.indices
end

local world={flashUsed=false}
if arg[1] then
    local dir=arg[1].."/data/generated/"
    world.maps=dofile(dir.."maps.lua")
    world.tilesets=dofile(dir.."tilesets.lua")
else
    world.maps,world.tilesets=matrix()
end

local stats,errors,ids={},{},{}
local dark,ordinary=0,0
local function checkFloor(g,s)
    local flat={}
    for i=1,#s.base.vertices,4 do
        local v=s.base.vertices[i]
        assert(v[2]==0 and math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6)
        flat[v[3]*g.w+v[1]]=true
    end
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            if c.warp or c.coll~=7 then assert(flat[z*g.w+x],"missing floor at "..x..","..z) end
        end
    end
end

-- Exercise the live signatures too. A missing computer still produces a
-- valid generic mesh, so triangle counts and finite UVs alone miss it.
local function computers(g,matches,image)
    local occupied={}
    for _,o in ipairs(matches) do
        if o.key:find("_pc",1,true) then
            assert(import("crystal_fixtures").build(image,o),"missing PC mesh for "..o.key)
            for x=o.x,o.x+o.w-1 do
                for z=o.z,o.z+o.h-1 do occupied[z*g.w+x]=o.key end
            end
        end
    end
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            if g:cell(x,z).coll==0x93 then
                assert(occupied[z*g.w+x],("unmodeled PC at %d,%d"):format(x,z))
            end
        end
    end
    if g.id=="TEAM_ROCKET_BASE_B1F" then
        assert(occupied[11*g.w+19]=="rocket_pc_desk","B1F event desk fell back to plain counter")
    end
end

local function run(id)
    local def=world.maps[id]
    local image={getDimensions=function() return def.width*32,def.height*32 end}
    world.daytime=def.palette=="PALETTE_DARK" and "DARK" or def.palette=="PALETTE_NITE" and "NITE" or "DAY"
    local g=Grid.new(world,id,image)
    assert(g.dark==(def.palette=="PALETTE_DARK"),"wrong DARK state")
    if g.dark then dark=dark+1 elseif g.tilesetId==30 then ordinary=ordinary+1 end
    local result
    if Scene then
        result=Scene.build(g)
        if def.expected then assert(result.profile==def.expected,"unexpected profile "..tostring(result.profile)) end
        if id=="DRAGONS_DEN_B1F" then
            assert(result.profile=="land" and result.scene.edge=="cave" and #result.scene.buildings==1)
        end
        if id=="HALL_OF_FAME" or id=="SEAFOAM_GYM" then assert(result.profile=="rooms") end
    else
        result={profile="direct-caves",scene=Caves.build(g,{})}
    end
    local profile=result.profile
    if profile=="rooms" and arg[1] then computers(g,result.matches,image) end
    local p=stats[profile] or {maps=0,triangles=0,fallback=0,unmodeled=0}
    stats[profile]=p
    p.maps=p.maps+1
    if result.fallback then p.fallback=p.fallback+1 end
    for _,match in ipairs(result.matches or {}) do
        if not match.builder and not match.building then p.unmodeled=p.unmodeled+1 end
    end
    local s=result.scene
    local base,front=validate(s.base),validate(s.front)
    assert(base+front>0,"empty geometry")
    if not Scene or profile=="caves" then
        checkFloor(g,s)
        if Scene then assert(front>0,"missing cave relief") end
    end
    local depth,last=-math.huge,0
    for _,r in ipairs(s.ranges) do
        assert(finite(r.footPx) and r.footPx>=depth,"unordered feet")
        assert(r.endIndex>last and r.endIndex<=front and r.endIndex%3==0,"bad range")
        depth,last=r.footPx,r.endIndex
    end
    assert(last==0 or last==front,"unclaimed front triangles")
    p.triangles=p.triangles+(base+front)/3
    assert(not result.err,tostring(result.err))
end

for id in pairs(world.maps) do ids[#ids+1]=id end
table.sort(ids)
assert(#ids==(arg[1] and 388 or 37),"unexpected map count: "..#ids)
for _,id in ipairs(ids) do
    local ok,err=pcall(run,id)
    if not ok then errors[#errors+1]=id..": "..tostring(err) end
end
local profiles={}
for profile in pairs(stats) do profiles[#profiles+1]=profile end
table.sort(profiles)
for _,profile in ipairs(profiles) do
    local p=stats[profile]
    print(("%s: %d maps, %d triangles, %d fallbacks, %d matches without builders"):format(
        profile,p.maps,p.triangles,p.fallback,p.unmodeled))
end
assert(#errors==0,table.concat(errors,"\n"))
if arg[1] then assert(dark==13 and ordinary==4,"incorrect DARK header counts") end
if arg[1] and Scene then assert(stats.caves.maps==49,"incorrect cave dispatch count") end
print(("Crystal coverage passed: %d maps, 0 errors"):format(#ids))
