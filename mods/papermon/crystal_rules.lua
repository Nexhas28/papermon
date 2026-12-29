-- Only cache reference signatures. Placements follow live blocks and warps.
local _,module=...
local patterns=module("catalogue_patterns")
local Rules={}
local cache
function Rules.clearCache()
    cache=setmetatable({},{__mode="k"})
end
Rules.clearCache()

-- Extra field motifs use the same local sample convention as the catalogue.
-- Identify complete banks before accepting their shorter components.
local function venues(sample)
    local cut=module("catalogue_cutouts")
    local function add(id,key,x,z,w,h,builder,art)
        sample(id,key,nil,x,z,w,h,{builder=builder or "venue."..key,art=art or cut[key]})
    end
    local cabins="FAST_SHIP_CABINS_NNW_NNE_NE"
    -- These sets bring their own cutouts. The forest shrine stands outdoors
    -- and is placed by the landscape.
    for _,set in ipairs({module("catalogue_objects_a"),module("catalogue_objects_b"),module("catalogue_counters")}) do
        for _,o in ipairs(set.samples) do
            if o.family~="shrine" then
                sample(o.map,o.key,nil,o.x,o.z,o.w,o.h,{builder=o.builder,art=set.cutouts[o.key],floor=o.floor})
            end
        end
    end
    add("REDS_HOUSE_2F","bed",0,6,1,2)
    add(cabins,"bunk",7,1,1,2)
    add(cabins,"cabin_table",2,5,2,2)
    add("GOLDENROD_DEPT_STORE_ELEVATOR","lift_panel",3,0,1,1)
    add("BATTLE_TOWER_ELEVATOR","lift_wall",0,0,4,1)
    add("VIOLET_GYM","plinth",3,12,1,2)
    add("VIOLET_GYM","barrier",0,5,1,1)
    add("VIOLET_KYLES_HOUSE","screen",3,0,1,1)
    add("GOLDENROD_MAGNET_TRAIN_STATION","turnstile",8,8,1,2)
    add("GOLDENROD_MAGNET_TRAIN_STATION","station_seat",4,10,1,1)
    add("GOLDENROD_MAGNET_TRAIN_STATION","station_planter",4,14,1,2)
    add("GOLDENROD_MAGNET_TRAIN_STATION","station_counter",13,10,1,4)
    add("GOLDENROD_MAGNET_TRAIN_STATION","train_front",4,4,2,2)
    add("GOLDENROD_MAGNET_TRAIN_STATION","train_door",6,4,1,1)
    add("GOLDENROD_MAGNET_TRAIN_STATION","train_body",7,4,4,2)
    add("GOLDENROD_MAGNET_TRAIN_STATION","train_door",11,4,1,1)
    add("GOLDENROD_MAGNET_TRAIN_STATION","train_back",12,4,2,2)
    add("RADIO_TOWER_2F","console",4,4,2,2)
    add("RADIO_TOWER_2F","hedge_long",0,4,1,4)
    add("RADIO_TOWER_2F","hedge",6,4,1,2)
    add("RADIO_TOWER_2F","books",9,0,1,2)
    add("RADIO_TOWER_5F","radio_table",11,4,2,4)
    add("AZALEA_MART","register",2,2,1,1)
    add("GOLDENROD_DEPT_STORE_5F","link_counter",7,4,2,1)
    add("ROUTE_31_VIOLET_GATE","gate_bar",3,3,4,1,"catalogue_public.gate_bar")
    add("BATTLE_TOWER_1F","link_counter",8,6,3,1)
    add("BATTLE_TOWER_1F","bench",2,8,2,1)
    add("POKECOM_CENTER_ADMIN_OFFICE_MOBILE","bench",10,12,2,1)
    add("POKECOM_CENTER_ADMIN_OFFICE_MOBILE","link_counter",3,8,4,1)
    add("GOLDENROD_UNDERGROUND_WAREHOUSE","crate",2,2,1,1)
    add("HALL_OF_FAME","hall_machine",4,0,2,3)
    add("HALL_OF_FAME","hall_rail",3,1,1,3)
    add("HALL_OF_FAME","hall_rail_right",6,1,1,3)
    add("HALL_OF_FAME","hall_terminal",6,4,1,2)
    add("CELADON_MANSION_1F","books",0,2,1,2)
    add("SPROUT_TOWER_1F","sprout_pillar",9,6,2,3)
    add("SPROUT_TOWER_1F","plinth",7,14,1,2)
    add("CIANWOOD_GYM","plinth",3,14,1,2)
    add("ECRUTEAK_GYM","brazier",3,0,1,2)
    add("OLIVINE_GYM","plinth",3,12,1,2)
    add("BLUES_HOUSE","house_shelf_alt",1,0,1,2)
    -- Same palm, with the loose leaf tips and the shadow taken off the floor.
    add("PLAYERS_NEIGHBORS_HOUSE","house_plant",0,6,1,2,"catalogue_house.palm",cut.palm_floor)
    add("REDS_HOUSE_2F","tv_console",3,4,1,2)
    add("REDS_HOUSE_2F","red_desk",2,0,2,3)
    -- Most desks, including the Rocket PC, have ordinary wall collision.
    -- Match the complete motif, including the floor beneath the mobile desk.
    add("TEAM_ROCKET_BASE_B1F","rocket_pc_desk",18,10,2,2)
    add("REDS_HOUSE_2F","red_pc",0,0,1,2)
    add("DAY_CARE","house_pc",7,0,1,2)
    add("FAST_SHIP_CABINS_SW_SSW_NW","ship_pc",0,0,1,2)
    add("RADIO_TOWER_1F","radio_pc",0,0,1,2)
    add("RADIO_TOWER_1F","radio_terminal",9,5,1,2)
    add("RADIO_TOWER_5F","radio_terminal_high",3,4,1,2)
    add("BATTLE_TOWER_1F","tower_pc",11,5,1,2)
    add("BATTLE_TOWER_1F","tower_terminal",6,5,1,2)
    local mobile="POKECOM_CENTER_ADMIN_OFFICE_MOBILE"
    add(mobile,"mobile_desk",3,26,2,2)
    add(mobile,"mobile_pc",11,6,1,2)
    add(mobile,"mobile_pad",18,7,1,1)
    add(mobile,"mobile_west",24,4,1,8)
    add(mobile,"mobile_bank",25,4,4,8)
    add(mobile,"mobile_east",29,4,1,8)
    add("MOBILE_BATTLE_ROOM","mobile_battle",3,0,4,4)
    add("MOBILE_TRADE_ROOM","mobile_trade",3,0,4,4)
    add("COPYCATS_HOUSE_2F","copycat_tv",5,0,1,2)
    add(mobile,"mobile_terminal",6,6,1,2)
    for _,x in ipairs({2,9,19}) do add(mobile,"mobile_link",x,7,1,2) end
    add("KURTS_HOUSE","kurt_books",2,0,1,2)
    add("KURTS_HOUSE","kurt_books",3,0,1,2)
    add("KURTS_HOUSE","kurt_shelf",5,0,1,2)
    add("KURTS_HOUSE","kurt_bench",12,1,4,2)
    add("KURTS_HOUSE","kurt_bench_end",12,3,1,3)
    add("TEAM_ROCKET_BASE_B1F","rocket_plant",13,12,1,2)
    add("TEAM_ROCKET_BASE_B1F","rocket_chair",18,12,1,1)
    add("SILPH_CO_1F","office_chair",11,4,1,1)
    add("CELADON_MANSION_3F","mansion_desk",0,3,2,2)
    add("LANCES_ROOM","lance_statue",2,6,1,2)
    add("DANCE_THEATER","dance_stage",0,1,12,4)
    add("CELADON_CAFE","roulette_table",2,1,2,3)
    add("CELADON_CAFE","cafe_bar",8,0,1,6)
    add("CELADON_CAFE","cafe_bar_end",9,5,3,1)
    add("DANCE_THEATER","dance_screen",5,6,2,2)
    add("OAKS_LAB","lab_bin",9,3,1,1,"catalogue_public.bin",cut.gym_bin)
    add("OAKS_LAB","oak_notice",4,0,1,1)
    add("GOLDENROD_DEPT_STORE_6F","vending",8,0,1,2,nil,cut.vending_machine)
    add("GOLDENROD_DEPT_STORE_6F","store_plant",0,2,1,2)
    add("GOLDENROD_DEPT_STORE_6F","store_table",2,4,1,2)
    add("GOLDENROD_DEPT_STORE_1F","store_reception",9,0,4,3)
    add("VIOLET_MART","store_rack",11,4,1,2)
    add("GOLDENROD_UNDERGROUND","gate_table",6,10,1,3,"catalogue_public.gate_table")
    add("GOLDENROD_UNDERGROUND","gate_hedge",2,10,1,2)
    add("GOLDENROD_UNDERGROUND","gate_planter",7,13,1,1)
    add("ROUTE_15_FUCHSIA_GATE","gate_arm",2,0,1,4,"catalogue_public.gate_arm")
    add("ROUTE_15_FUCHSIA_GATE","gate_arm_terminal",7,0,1,4,"catalogue_public.gate_arm_terminal",cut.gate_arm)
    add("ROUTE_35_NATIONAL_PARK_GATE","gate_corner",0,2,2,4,"catalogue_public.corner")
    add("ROUTE_35_NATIONAL_PARK_GATE","gate_seat",2,3,1,1)
    add("ROUTE_35_NATIONAL_PARK_GATE","gate_pc",7,0,1,2)
    add("ROUTE_29_ROUTE_46_GATE","gate_counter",0,2,2,4,"catalogue_public.desk",cut.gate_desk)
    add("ROUTE_29_ROUTE_46_GATE","gate_counter_right",8,2,2,4,"catalogue_public.side",cut.gate_side)
    add("AZALEA_GYM","gym_planter",0,0,1,1)
    add("AZALEA_GYM","gym_planter",3,4,1,1)
    add("GOLDENROD_GYM","gym_planter",0,0,1,1)
    add("BLACKTHORN_GYM_1F","dragon_head",4,2,1,1)
    add("AZALEA_POKECENTER_1F","centre_wing",5,0,1,3)
    -- Upstairs the first of its three cells is the end of a doorway.
    add("POKECENTER_2F","centre_wing_end",6,1,1,2)
    add("POKECENTER_2F","centre_divider",3,0,1,4)
    add("POKECENTER_2F","centre_divider",7,0,1,4)
    add("POKECENTER_2F","centre_bar",0,2,2,1)
    add("POKECENTER_2F","centre_bar",4,2,1,1)
    add("POKECENTER_2F","centre_bar",8,2,1,1)
    -- Kanto gyms use the same winged statue in several different tilesets.
    local function statue(map,x,z)
        sample(map,"gym_statue",nil,x,z,1,2,{builder="catalogue_public.statue",art=cut.gym_statue})
    end
    statue("CERULEAN_GYM",2,12)
    statue("CELADON_GYM",3,14)
    statue("FUCHSIA_GYM",3,14)
    statue("SAFFRON_GYM",8,14)
end

local function ignore() end
local function indexFor(g)
    local maps=g.world and g.world.maps
    if not maps or not g.tileset then return {} end
    local sets=cache[maps] or {}
    cache[maps]=sets
    if sets[g.tileset] then return sets[g.tileset] end
    local index,order={},0
    local function sample(id,key,_,x,z,w,h,opt)
        local def=maps[id]
        if not def or def.tileset~=g.tileset then return end
        local cells={}
        for dz=0,h-1 do
            for dx=0,w-1 do
                local signature=g:sample(id,x+dx,z+dz)
                if not signature then return end
                cells[#cells+1]=signature
            end
        end
        opt=opt or {}
        local a=opt.art or {0,0,w*16,h*16}
        local art={a[1],a[2],a[3],a[4],a[5],x=a[1],y=a[2],w=a[3],h=a[4],spans=a[5]}
        local group=index[cells[1]] or {}
        index[cells[1]]=group
        order=order+1
        group[#group+1]={key=key,map=id,w=w,h=h,art=art,cells=cells,order=order,
            building=opt.building or false,builder=opt.builder,floor=opt.floor,root=opt.root or key,ax=x,az=z}
    end
    -- Bedroom decoration slots and live OBJ events belong to separate layers.
    -- Venue samples come first, so a corrected cutout beats the shared one.
    venues(sample)
    patterns(sample,ignore,ignore)
    sets[g.tileset]=index
    return index
end

local function fits(g,r,x,z,firstCell)
    local rw,rh=r.w,r.h
    if x+rw>g.w or z+rh>g.h then return false end
    local cells=r.cells
    local building=r.building
    local door=false
    if building and (firstCell.door or firstCell.coll==0x71 or firstCell.coll==0x79)
        and (firstCell.warp or g:warp(x,z)) then door=true end
    local idx=1
    for dz=0,rh-1 do
        local v=z+dz
        for dx=0,rw-1 do
            if idx>1 then
                local u=x+dx
                local cell=g:cell(u,v)
                if not cell or cell.signature~=cells[idx] then return false end
                if building and (cell.door or cell.coll==0x71 or cell.coll==0x79)
                    and (cell.warp or g:warp(u,v)) then door=true end
            end
            idx=idx+1
        end
    end
    return not building or door
end

local function before(a,b)
    if #a.rule.cells~=#b.rule.cells then return #a.rule.cells>#b.rule.cells end
    if a.rule.order~=b.rule.order then return a.rule.order<b.rule.order end
    return a.start<b.start
end

function Rules.match(g)
    local index=indexFor(g)
    if not next(index) then return {} end
    local candidates={}
    local gw,gh=g.w,g.h
    for z=0,gh-1 do
        local row=z*gw
        for x=0,gw-1 do
            local c=g:cell(x,z)
            local group=c and index[c.signature]
            if group then
                for i=1,#group do
                    local r=group[i]
                    if fits(g,r,x,z,c) then candidates[#candidates+1]={rule=r,start=row+x,x=x,z=z} end
                end
            end
        end
    end
    table.sort(candidates,before)
    local result,occupied={},{}
    for ci=1,#candidates do
        local p=candidates[ci]
        local r=p.rule
        local rw,rh=r.w,r.h
        local free=true
        for dz=0,rh-1 do
            local base=p.start+dz*gw
            for dx=0,rw-1 do
                if occupied[base+dx] then free=false break end
            end
            if not free then break end
        end
        if free then
            -- Claim the whole rectangle, including every door on a double facade.
            for dz=0,rh-1 do
                local base=p.start+dz*gw
                for dx=0,rw-1 do occupied[base+dx]=true end
            end
            result[#result+1]={key=r.key,x=p.x,z=p.z,w=rw,h=rh,art=r.art,builder=r.builder,floor=r.floor,
                building=r.building,root=r.root,map=r.map,ax=r.ax,az=r.az}
        end
    end
    return result
end
Rules.venues=venues
return Rules
