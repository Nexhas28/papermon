-- Stable identities for reusable geometry. A pattern describes a placement
-- (including its substrate, trim, facing and palette). Several patterns
-- can bind to one model. Never merge by display name or by tile ID alone.
local _,module=...
local M={}
local aliases={}
local function model(id,label,builder,keys)
    local root={id=id,label=label,builder=builder}
    for _,key in ipairs(keys) do
        assert(not aliases[key],"Duplicate model binding "..key)
        aliases[key]=root
    end
    return root
end

-- Authored event spawns use native graphics IDs, independent of the map's
-- tileset. Two different pickups can share a builder and keep separate art.
M.events={
    [92]={"poke_ball","Poké Ball"},[93]={"town_map","Town Map"},[94]={"pokedex","Pokédex"},
    [95]={"cut_tree","Cut tree"},[96]={"rock_smash_rock","Rock Smash rock"},
    [97]={"pushable_boulder","Pushable boulder"},[98]={"fossil","Fossil"},
    [99]={"ruby","Ruby"},[100]={"sapphire","Sapphire"},[101]={"old_amber","Old Amber"},
    [102]={"gym_sign","Gym sign"},[103]={"event_sign","Sign"},[104]={"trainer_tips","Trainer Tips"},
    [105]={"clipboard","Clipboard"},[106]={"meteorite","Meteorite"},[107]={"lapras_doll","Lapras doll"},
    [108]={"seagallop","Seagallop ferry"},[151]={"ss_anne","S.S. Anne"},
}
model("event_stone","Boulder and fossil","props.lua",{"pushable_boulder","fossil"})
model("gem","Gem","props.lua",{"ruby","sapphire"})
model("event_sign","Sign","props.lua",{"gym_sign","event_sign","trainer_tips"})

-- Buildings are identified by their complete plan, since several unrelated
-- entrances share the Gym door tile. Keep the plans that differ in width apart.
M.mansion={id="pokemon_mansion",label="Pokémon Mansion",builder="cinnabar.lua",apron={40,72},
    steps={outer=8,stride=3,rise=2,count=2}}
M.islandLab={id="cinnabar_lab",label="Cinnabar Pokémon Lab",builder="cinnabar.lua",apron={66,94}}
M.tower={id="pokemon_tower",label="Pokémon Tower",builder="tower.lua"}
M.gym={id="gym_building",label="Gym",builder="buildings.lua"}
M.checkpoint={id="route_checkpoint",label="East–west gatehouse",builder="checkpoint.lua"}
M.gatehouse={id="route_gatehouse",label="North–south gatehouse",builder="gatehouse.lua"}
model("drawbridge","Ocean drawbridge","drawbridge.lua",{"drawbridge"})
model("offshore_rock","Offshore rock","reefs.lua",{"split_reef","reef_crag"})
model("control_panel","Control panel","motifs.lua",{"control_panel"})
model("pressure_tank","Pressure tank","pressure.lua",{"pressure_tank"})
model("generator","Power generator","generator.lua",{"generator"})
model("curtained_window","Curtained window","fixtures.lua",{"curtained_window"})
model("club_window","Double window","fixtures.lua",{"club_window"})
model("house_stairs","House stairs","stairs.lua",{"house_stairs","stairs_down"})
model("panel_stairs","Panelled stairs","stairs.lua",{"panel_stairs_east","panel_stairs_west"})
model("gate_well","Gate stairwell","stairs.lua",{"gate_well"})
model("gate_stairs","Gate stairs","stairs.lua",{"gate_stairs"})
model("house_counter","Counter","interior.lua",
    {"house_counter","corner_counter","wall_counter","straight_counter","path_left","path_right","serving_counter","counter_return"})
model("rug","Floor rug","interior.lua",{"rug","gym_mat"})
model("card_gate","Card-key gate","shutters.lua",{"card_gate","side_card_gate"})
model("estate_shutter","Roller shutter","shutters.lua",{"estate_shutter","estate_side_shutter"})
model("estate_stairs","Mansion staircase","stairs.lua",{"estate_stairs"})
model("estate_well","Mansion stairwell","stairs.lua",{"estate_well"})
model("estate_column","Panelled column","mansion.lua",{"estate_column"})
model("switch_statue","Switch statue","mansion.lua",{"switch_statue"})
model("arched_window","Arched window","mansion.lua",{"arched_window"})
model("notebook","Notebook and pencil","study.lua",{"notebook"})
model("diary","Open diary","study.lua",{"diary"})
model("school_table","Study table","study.lua",{"school_table","checked_table","checked_stand"})
model("gym_statue","Gym statue","exhibits.lua",{"gym_statue","league_statue","league_plinth"})
model("ice_column","Ice column","league.lua",{"ice_column"})
model("stone_column","Stone column","league.lua",{"stone_column"})
model("league_arch","Fluted arch","league.lua",{"league_arch"})
model("dragon_fang","Dragon fang","league.lua",{"dragon_fang"})
model("stone_bollard","Stone bollard","masonry.lua",{"stone_bollard"})
model("market_stall","Market stall","stall.lua",{"market_stall"})
model("market_crate","Market crate","stall.lua",{"market_crate","stacked_crates"})
model("market_bins","Tiered market bins","stall.lua",{"market_bins"})
model("market_jar","Market jar","stall.lua",{"market_jar"})
model("market_planter","Market planter","stall.lua",{"market_planter"})
model("grave_marker","Grave marker","exhibits.lua",{"violet_marker","gold_marker"})
model("memorial_statue","Memorial statue","exhibits.lua",{"memorial_statue"})
model("gym_bin","Gym trash can","exhibits.lua",{"gym_bin"})
model("shop_frame","Wall bicycle frame","bikeparts.lua",{"shop_frame"})
model("shop_handlebar","Wall bicycle handlebar","bikeparts.lua",{"shop_handlebar"})
model("bicycle","Bicycle","exhibits.lua",{"shop_bicycle","parked_bicycle"})
model("repair_stool","Open red toolbox","exhibits.lua",{"toolbox"})
model("round_stool","Round stool","worktops.lua",{"swivel_stool","pedestal_stool"})
model("low_stool","Low stool","seating.lua",{"safari_stool","table_stool","demo_stool"})
model("power_drum","Industrial drum","motifs.lua",{"upright_drum","fallen_drum"})
model("gym_flowers","Gym flowers","motifs.lua",{"gym_flowers"})
model("streetlamp","Streetlamp","parks.lua",{"lamp_left","lamp_right"})
model("harbour_beacon","Harbour beacon","quay.lua",{"harbour_beacon"})
model("dock_canopy","Dock canopy","quay.lua",{"dock_canopy"})
model("dock_crate","Dock cargo crate","quay.lua",{"dock_crate"})
model("dock_truck","Dock truck","quay.lua",{"dock_truck"})
model("ferry_terminal","Ferry terminal","landings.lua",{"ferry_terminal","ferry_terminal_south"})
model("garden_fountain","Fountain","fountains.lua",{"garden_fountain","pool_fountain"})
model("gym_pillar","Gym wall pillar","gym.lua",{"gym_pillar"})
model("gym_shutter","Gym shutter","gym.lua",{"gym_shutter","gym_side_shutter"})
model("console","Game console","interior.lua",{"console"})
model("notice","Wall notice","fixtures.lua",{"notice"})
model("clinic_poster","Region map","fixtures.lua",{"clinic_poster"})
model("wall_phone","Telephone","fixtures.lua",{"wall_phone"})
model("painting","Framed painting","fixtures.lua",{"painting"})
model("wastebasket","Wastebasket","domestic.lua",{"roof_bin","kitchen_bin","ship_bin"})
model("hutch","Kitchen cabinet","domestic.lua",{"hutch","kitchen_hutch","ransacked_hutch"})
model("fitted_cabinet","Fitted cabinet","interior.lua",{"storage_cabinet","glass_cabinet","display_cabinet"})
model("sink","Kitchen sink","domestic.lua",{"sink","kitchen_sink"})
model("galley_fittings","Galley fittings","worktops.lua",{"galley_fittings"})
model("tv","Television","domestic.lua",{"tv"})
model("fridge","Refrigerator","domestic.lua",{"fridge"})
model("drawers","Dresser","domestic.lua",{"drawers","ransacked_drawers"})
model("desk","Computer desk","domestic.lua",{"desk"})
model("exchange_counter","Exchange counter","exchanges.lua",{"exchange_counter"})
model("exchange_pad","Exchange pad","exchanges.lua",{"exchange_pad"})
model("prize_rack","Prize rack","exchanges.lua",{"exchange_wall","exchange_floor"})
model("chair","Chair","seating.lua",{"checked_seat","chair","house_chair","school_chair",
    "side_chair","cafe_chair","trade_chair","patio_chair","dining_chair"})
model("arcade_end","Game Corner end machine","machines.lua",{"arcade_end"})
model("arcade_cabinet","Game Corner cabinet","machines.lua",{"arcade_cabinet"})
model("arcade_stool","Game Corner stool","machines.lua",{"arcade_stool"})
model("recorder_machine","Recorder machine","linkroom.lua",{
    "recorder_machine_red","recorder_machine_green","recorder_machine_yellow","recorder_machine_blue"})
local wide=model("bookshelf","Bookshelf","bookshelves.lua",{"green_shelf","clinic_shelf","office_bookshelf",
    "ransacked_shelf"})
local narrow=model("narrow_bookshelf","Narrow bookshelf","bookshelves.lua",{"blue_shelf"})
model("lab_bookshelf","Library bookshelf","bookshelves.lua",{"lab_bookshelf","bookcase","low_bookcase"})
model("museum_case","Museum display case","museum.lua",{"fossil_case","meteorite_case","specimen_case"})
model("museum_counter","Admission counter","museum.lua",{"museum_counter","museum_crossbar","museum_return"})
model("plant_pot","Plant pot","fixtures.lua",{"plant_pot","wall_plant","floor_plant","house_plant","ship_plant",
    "lab_plant","mart_plant","clinic_plant","club_plant"})
model("book_stack","Stack of books","study.lua",{"book_stack","tabletop_books"})
model("lab_machine","Lab machine","interior.lua",{"lab_machine"})
model("lab_console","Laboratory console","interior.lua",{"lab_console","lab_screen"})
model("topiary","Topiary","interior.lua",{"topiary"})
model("research_shelf","Research bookshelf","interior.lua",{"research_shelf"})
model("cabin_bookcase","Cabin bookshelf","bookshelves.lua",{"cabin_bookcase"})
model("fern","Fern","fixtures.lua",{"fern"})
model("roof_cabin","Rooftop building","roofobjects.lua",{"condo_cabin","store_cabin"})
model("store_bench","Lobby bench","market.lua",{"store_bench_left","store_bench_right"})
model("pay_phone","Pay phone","market.lua",{"pay_phone"})
model("service_island","Department store counter","storecounter.lua",{"service_island","sales_island","sales_counter"})
model("demo_counter","Game demo counter","market.lua",{"demo_counter"})
model("demo_station","Game demo station","market.lua",{"demo_station"})
model("service_pad","Counter pad","market.lua",{"service_pad"})
model("store_directory","Floor directory","market.lua",{"store_directory"})
model("shop_shelves","Shop shelves","market.lua",{"mart_shelves","store_shelves"})
model("display_rack","Display rack","market.lua",{"mart_left","mart_right","store_left","store_right"})
model("mart_box","Stock box","market.lua",{"mart_box"})
model("glass_case","Glass display case","market.lua",{"mart_order","mart_case","mart_short_case","store_case","store_long_case"})
model("pc_terminal","PC terminal","fixtures.lua",{"clinic_pc","club_pc"})
model("club_planter","Indoor planter","nursery.lua",{"club_planter"})
model("nursery_counter","Day Care counter","nursery.lua",{"nursery_counter"})
model("playpen","Playpen","nursery.lua",{"playpen"})
model("healing_unit","Healing unit","clinic.lua",{"healing_unit"})
model("healing_monitor","Healing monitor","clinic.lua",{"healing_monitor"})
model("clinic_vase","Flower vase","bouquet.lua",{"clinic_vase"})
model("club_terminal","Link desk with gate and terminal","clinic.lua",{"club_terminal"})
model("gate_console","Gate console","clinic.lua",{"gate_left","gate_right"})
model("clinic_table","Glass table","fixtures.lua",{"clinic_table","glass_table"})
model("lookout_window","Lookout window","fixtures.lua",{"lookout_window"})
model("binoculars","Binoculars","fixtures.lua",{"binoculars"})
model("stool","Stool","fixtures.lua",{"clinic_stool","clinic_stool_alt"})
model("dining_table","Dining table","domestic.lua",{"dining_table","square_table","cafe_table","pedestal_table","doll_table","club_table"})
model("meal","Plate of food","worktops.lua",{"table_meal","counter_meal","galley_plate","island_plates"})
model("wall_sofa","Upholstered sofa","study.lua",{"wall_sofa","short_wall_sofa"})
model("sofa","Sofa","study.lua",{"sofa","club_sofa","club_side_sofa"})
model("meeting_table","Meeting table","study.lua",{"reading_table","conference_table"})
model("display_desk","Computer display desk","study.lua",{"display_desk","office_desk"})
model("blue_carton","Blue taped carton","seacottage.lua",{"blue_carton","blue_carton_pair"})
model("transporter","Transporter chamber","seacottage.lua",{"transporter"})
model("packing_box","Taped carton","seacottage.lua",{"packing_box"})
model("loose_plans","Loose plans","seacottage.lua",{"loose_plans"})
model("reception_laptop","Counter laptop","deskcomputers.lua",{"reception_laptop"})
model("rocket_computer_desk","Computer desk","rocketdesk.lua",{"rocket_computer_desk"})
model("lab_desk","Computer desk","study.lua",{"lab_desk","safari_desk","cottage_desk"})
model("workstation","Computer workstation","study.lua",{"workstation","terminal"})
model("bed","Bed","worktops.lua",{"bed","office_bed","guest_bed"})
model("bunk","Bunk bed","worktops.lua",{"bunk"})
-- Burgled house: reuse intact roots where appropriate. The three closed
-- books share their own binding, distinct from an open diary or wall art.
model("dining_table","Dining table","domestic.lua",{"broken_table"})
model("chair","Chair","seating.lua",{"rotated_chair"})
model("plant_pot","Plant pot","fixtures.lua",{"toppled_plant"})
model("floor_book","Closed book","closedbook.lua",{"blue_book","green_book","fallen_book","desk_book"})
model("loose_plans","Loose plans","seacottage.lua",{"loose_papers"})

function M.bind(obj)
    local root=aliases[obj.key]
    if obj.key=="shelf" then root=obj.w==1 and narrow or wide end
    obj.root=root and root.id or obj.key
    obj.rootLabel=root and root.label or obj.label
    obj.builder=root and root.builder or obj.owner
end

-- Load the mesh builders only when drawing. The offline scanner can
-- resolve the same identities without loading LÖVE or the game.
-- A fitted seat can carry its supporting surface into the shared builder.
function M.draw(m,g,obj,seat)
    if obj.owner=="burglary.lua" then
        module("burglary").draw(m,g,obj)
    elseif obj.root=="chair" then
        module("seating").chair(seat or module("parts").at(m,g,obj.x,obj.z),obj)
    elseif obj.root=="low_stool" then
        module("seating").lowStool(module("parts").at(m,g,obj.x,obj.z),obj.key)
    elseif obj.root=="control_panel" then
        module("motifs").panel(m,g,obj.x,obj.z,obj.art[2])
    elseif obj.builder=="exchanges.lua" then
        module("exchanges").draw(m,g,obj)
    elseif obj.builder=="seacottage.lua" then
        module("seacottage").draw(m,g,obj)
    elseif obj.builder=="linkroom.lua" then
        module("linkroom").draw(m,g,obj)
    elseif obj.builder=="bookshelves.lua" then
        module("bookshelves").draw(m,g,obj)
    else
        error("Missing shared builder for "..obj.root)
    end
end
return M
