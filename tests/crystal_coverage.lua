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
-- Count the horizontal area of triangles, not merely a vertex at each
-- origin. A missing half of a waterfall and a duplicated floor must fail.
local function checkFloor(g,s)
    local floors,tops={},{}
    local rocks=g.tilesetId==24 or g.tilesetId==29 or g.tilesetId==30
    local function lift(x,z) return s.lift and s.lift(x*16+8,z*16+16) or 0 end
    local function stair(c)
        return rocks and c.coll==0 and c.tiles[1]==(g.tilesetId==29 and 174 or 54)
    end
    local function sideDirection(c)
        local t=c.tiles
        if g.tilesetId==29 then
            if t[3]==168 and t[4]==169 then return 1 end
            if t[3]==172 and t[4]==173 then return -1 end
        elseif t[1]==t[2] then
            if t[1]==21 then return 1 end
            if t[1]==23 then return -1 end
        end
    end
    local function waterfall(x,z,at)
        local first,last=z,z
        while first>0 and g:cell(x,first-1).waterfall do first=first-1 end
        while last<g.h and g:cell(x,last).waterfall do last=last+1 end
        local bottom=lift(x,last)
        if first>0 then assert(lift(x,first-1)==bottom+32,"waterfall flows uphill") end
        return bottom+32*(last-at)/(last-first)+(at%1==.5 and 2 or 0)
    end
    local nx,nz=0,0
    for _,m in ipairs({s.base,s.front}) do
        local areas=m==s.base and floors or tops
        for i=1,#m.indices,3 do
            local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            local u,v=(a[1]+b[1]+c[1])/3,(a[3]+b[3]+c[3])/3
            local x,z=math.floor(u),math.floor(v)
            local k=z*g.w+x
            if rocks then
                local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
                local ex,ey,ez=c[1]-a[1],c[2]-a[2],c[3]-a[3]
                nx,nz=nx+ey*dz-ez*dy,nz+ex*dy-ey*dx
                if math.abs(a[6])==1 then
                    for _,p in ipairs({a,b,c}) do assert(math.abs(p[5]*g.h-p[3])<1e-6,"wall side lost its art row") end
                elseif m==s.front then
                    local dir=sideDirection(g:cell(x,z))
                    if dir then
                        local high=lift(x+dir,z)
                        assert(a[6]*dir<0 and a[7]>0,"reversed cave slope")
                        for _,p in ipairs({a,b,c}) do
                            local inside=(p[1]-x-.5)*dir
                            if inside==.5 then assert(p[2]*16==high,"slope misses terrace") end
                            if inside==-.5 then assert(p[2]*16==high-16,"slope misses lower level") end
                        end
                    end
                    -- A rounded stone moves the highlight towards the
                    -- top, but it never borrows art from the next stone.
                    for _,p in ipairs({a,b,c}) do
                        assert(math.abs(p[4]*g.w-p[1])<1e-6 and math.abs(p[5]*g.h-p[3])<=1,"rock UV outside its footprint")
                    end
                end
            end
            -- Skip carvings and ledges standing on a complete floor.
            if a[7]>.001 and (rocks or m==s.base or not floors[k]) then
                local area=((b[1]-a[1])*(c[3]-a[3])-(b[3]-a[3])*(c[1]-a[1]))/2
                areas[k]=(areas[k] or 0)+area
            end
            if m==s.base and a[7]>.001 then
                local cell=assert(g:cell(x,z),"out-of-bounds cave floor")
                local q=1+math.floor(u*2)%2+2*(math.floor(v*2)%2)
                for _,p in ipairs({a,b,c}) do
                    local depth=lift(x,z)
                    local artX,artZ=p[1],p[3]
                    if cell.pit then depth=-4
                    elseif cell.waterfall then depth=waterfall(x,z,p[3])
                    elseif cell.water and cell.tiles[q]~=20 then depth=depth+3
                    elseif stair(cell) then
                        local tread=z+math.floor((v-z)*4)/4
                        depth=depth+8-(tread-z)*16
                        artZ=tread+(p[3]-tread)/2
                        if x>0 and stair(g:cell(x-1,z)) then artX=x+.5+(p[1]-x)/2 end
                    elseif rocks and cell.coll==7 and not cell.warp then
                        -- Wall art on a jump only occupies the far half.
                        local t=cell.tiles[q]
                        local rim=g.tilesetId==29 and (t==153 or t==169 or t==156 or t==186 or t==200 or t==205)
                            or t==21 or t==23 or t==37 or t==38 or t==39
                        depth=rim and 6 or 0
                    end
                    assert(math.abs(p[2]*16-depth)<1e-6,"wrong cave bed at "..x..","..z)
                    -- Guardians and paired plaques borrow a bare floor tile.
                    if cell.warp or cell.coll~=7 then
                        assert(math.abs(p[4]*g.w-artX)<1e-6 and math.abs(p[5]*g.h-artZ)<1e-6,"floor lost live art")
                    end
                end
            elseif m==s.base then
                for _,p in ipairs({a,b,c}) do assert(p[2]>=-4/16 and p[2]<=5,"face outside cave levels") end
                assert(math.max(a[2],b[2],c[2])-math.min(a[2],b[2],c[2])<=.500001,"stretched cave face")
            end
        end
    end
    -- For each solid cave the outer boundary is level. Hence signed
    -- side areas must cancel, including the sloped tops and waterfall ends.
    if rocks then assert(math.abs(nx)+math.abs(nz)<1e-6,"open or reversed cave faces") end
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c,k=g:cell(x,z),z*g.w+x
            local area=(floors[k] or 0)+(c.coll==7 and not c.warp and tops[k] or 0)
            assert(math.abs(area-1)<1e-6,"incomplete or overlapping surface at "..x..","..z)
            local y=lift(x,z)
            if stair(c) then
                local below=g:cell(x,z+1)
                assert(y==lift(x,z-1)-8 and y==lift(x,z+1)+(below.water and 11 or 8),"disconnected stair")
                for i=0,4 do
                    local wx,wz=x*16+8,z*16+8+i*4
                    local level=y+8-i*4
                    assert(s.followHeight(wx,wz)==level,"uneven camera on stair")
                    if i==4 and below.water then level=level-3 end
                    assert(s.lift(wx,wz)==level,"foot missed stair")
                end
            elseif c.waterfall then assert(math.abs(y-waterfall(x,z,z+.5))<1e-6,"waterfall height")
            elseif c.water then assert(y%16==13,"surf height")
            elseif c.ledge or c.ice or c.pit or not rocks then
                assert(y==0,"low floor raised at "..x..","..z)
            else
                assert(y%16==0 and y>=0 and y<=80,"invalid landing height")
                if c.coll==0xb2 then assert(y>=16,"sunken north rim") end
            end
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
