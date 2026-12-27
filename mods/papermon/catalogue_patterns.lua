-- The field and private index share rectangular samples from a
-- reference map in 16px cells. Match it anywhere in the same tileset.
-- art={left,top,width,height,spans} is measured in native pixels. Spans
-- override otherwise full rows and use exclusive right and bottom bounds.
local _,module=...
return function(sample,pattern,decor)
    assert(type(pattern)=="function","The literal pattern collector is required")
    local cut=module("catalogue_cutouts")
    local function room(id)
        return function(key,label,x,z,w,h,options)
            sample(id,key,label,x,z,w,h,options)
        end
    end

    -- Keep real gaps, including the floor between the feet of each desk.
    local function bench(w)
        return {0,0,w,22,{{19,21,1,w-1},{21,22,1,7},{21,22,w-7,w-1}}}
    end
    local lab=room("ELMS_LAB")
    lab("lab_pc","Lab PC desk",2,1,2,2,{builder="lab_models.computer",art=bench(32),
        description="CRT, keyboard, mouse and PC. The drawing to the right lies flat on the desk."})
    lab("healing_machine","Healing machine",0,1,2,2,{builder="lab_models.bed",
        art={0,0,32,32,{{29,31,3,29},{31,32,4,28}}},description="Flat healing bed with raised side rails."})
    lab("lab_workstation","Lab workstation",2,4,2,2,{builder="lab_models.desk",
        art={0,3,32,29,{{0,1,19,29},{1,9,18,30},{9,10,2,30},{10,11,1,31},{26,29,1,31}}}})
    lab("lab_counter","Lab counter",6,3,3,2,{builder="lab_models.counter",art=bench(48)})
    lab("lab_bin","Lab waste bin",9,3,1,1,{builder="lab_models.bin",
        art={0,0,16,16,{{0,1,0,0},{1,2,6,9},{2,3,4,11},{3,4,3,12},{4,11,2,13},
                         {11,13,3,12},{13,14,4,11},{14,15,6,9},{15,16,0,0}}}})
    lab("lab_shelves","Lab bookshelves",6,0,4,2,{builder="lab_models.shelves"})
    room("OAKS_LAB")("lab_shelves","Lab bookshelves",6,0,4,2,{builder="lab_models.shelves"})
    lab("lab_window","Lab window",4,0,1,1,{builder="catalogue_school.window",art=cut.lab_window})
    lab("lab_notice","Lab notice",5,0,1,1,{builder="catalogue_school.notice",art=cut.lab_notice})
    local school=room("EARLS_POKEMON_ACADEMY")
    school("classroom_board","Classroom blackboard",2,0,4,1,{builder="catalogue_school.board",art=cut.classroom_board})
    school("classroom_seat","Classroom chair",2,5,1,1,{builder="catalogue_school.chair",art=cut.classroom_seat})
    school("school_desk","Classroom desk",2,4,2,1,{builder="catalogue_school.desk",art=cut.school_desk})
    school("lectern","Teacher’s lectern",3,2,1,1,{builder="catalogue_school.lectern",art=cut.lectern})
    school("classroom_books","Classroom bookshelf",0,0,2,2,{builder="catalogue_school.books",art=cut.classroom_books})

    local bedroom=room("PLAYERS_HOUSE_2F")
    bedroom("bedroom_pc","Bedroom PC and radio",2,0,2,3,{builder="bedroom.workstation",art=cut.bedroom_pc})
    bedroom("bedroom_tv","Bedroom television",4,0,1,2,{builder="bedroom.television",art=cut.bedroom_tv})
    bedroom("bedroom_books","Bedroom bookcase",5,0,1,2,{builder="bedroom.bookcase",art=cut.bedroom_books})
    bedroom("bedroom_table","Bedroom low table",4,4,2,2,{builder="bedroom.table",art=cut.bedroom_table})
    bedroom("bedroom_stairs","Bedroom stairwell",7,0,1,1,{builder="bedroom.stairs"})

    -- Alternate blocks for the three bedroom slots in Gen 2 Decorations.
    -- These are optional samples. They never occupy a base map location.
    for i,label in ipairs({"Feathery bed","Pink bed","Polkadot bed","Patterned bed"}) do
        decor("bedroom_bed","Bedroom bed",label,0x1a+i,0,4,1,2,"bedroom.bed")
    end
    for i,label in ipairs({"Magna plant","Tropic plant","Jumbo plant"}) do
        decor("bedroom_plant","Bedroom plant",label,0x1f+i,7,4,1,2,"bedroom.plant",cut.bedroom_plant[i])
    end
    for i,id in ipairs({0x1f,0x23,0x24,0x25}) do
        decor("bedroom_poster","Bedroom poster",i==1 and "Town map" or "Poster "..(i-1),id,6,0,1,1,"bedroom.poster",
            i==1 and cut.bedroom_map or cut.bedroom_poster)
    end

    local home=room("PLAYERS_HOUSE_1F")
    home("kitchen","Kitchen and fridge",0,0,3,2,{builder="crystal.kitchen",art=cut.kitchen})
    home("living_room_tv","Television and cabinet",4,0,2,2,{builder="crystal.television",art=cut.living_room_tv})
    home("divider","Room divider",3,0,1,4,{builder="crystal.divider",art=cut.divider})
    home("dining_table","Dining table",5,3,2,3,{builder="crystal.table",art=cut.dining_table})
    home("oak_stool","Wooden stool",4,3,1,1,{builder="catalogue_home.stool",art=cut.oak_stool})
    home("wood_stairs","Wooden staircase",9,0,1,1,{builder="catalogue_home.stairs"})
    local elm=room("ELMS_HOUSE")
    elm("elm_books","Bookcase and drawers",6,0,2,2,{builder="catalogue_home.books"})
    elm("home_pc","Home computer",0,0,1,3,{builder="catalogue_home.computer",art=cut.home_pc})
    elm("wood_window","Window in wood panelling",2,0,1,1,{builder="catalogue_home.window",art={0,0,16,8}})
    local house=room("PLAYERS_NEIGHBORS_HOUSE")
    house("house_tv","House television",2,0,1,2,{builder="catalogue_house.television",art=cut.house_tv})
    house("house_shelf","House bookshelf",0,0,1,2,{builder="catalogue_house.shelf",art=cut.house_shelf})
    house("house_radio","House radio",7,0,1,2,{builder="catalogue_house.radio",art=cut.house_radio,
        description="Aerial, speaker grille, recessed tuner and three buttons on a wooden cabinet."})
    house("house_table","Square table",3,3,2,2,{builder="catalogue_house.table",art=cut.house_table})
    house("house_chair","Red stool",2,3,1,1,{builder="catalogue_house.stool",art=cut.house_chair})
    house("house_plant","Potted palm",0,6,1,2,{builder="catalogue_house.palm",art=cut.house_plant})
    house("house_map","House wall map",3,0,1,1,{builder="catalogue_house.map",art=cut.house_map})
    house("house_window","House window",5,0,1,1,{builder="catalogue_house.window",art=cut.house_window})
    local tatami=room("VIOLET_KYLES_HOUSE")
    tatami("low_table","Low wooden table",3,3,2,3,{builder="catalogue_traditional.table",art=cut.low_table})
    tatami("cushion","Blue cushion",2,3,1,1,{builder="catalogue_traditional.cushion",art=cut.cushion})
    tatami("scroll","Shrine cabinet",0,0,1,2,{builder="catalogue_traditional.shrine",art=cut.scroll})
    tatami("traditional_shelf","Wooden cabinet",6,0,2,2,{
        builder="catalogue_traditional.cabinet",art=cut.traditional_shelf})
    -- This is collision 0x94. Both Ecruteak copies and Kurt's house use
    -- Radio2Script here. The other cabinet has the 0x9f incense interaction.
    tatami("traditional_radio","Traditional house radio",2,1,1,1,{
        builder="catalogue_traditional.radio",art=cut.traditional_radio})

    local center=room("AZALEA_POKECENTER_1F")
    center("centre_bed","Pokémon Center healing bed",0,0,2,2,{builder="catalogue_clinic.bed",art=cut.centre_bed})
    center("centre_terminal","Healing terminal",2,0,1,2,{builder="catalogue_clinic.terminal",art=cut.centre_terminal})
    center("centre_pc","Pokémon Center PC",9,0,1,2,{builder="catalogue_clinic.computer",art={0,8,16,24}})
    center("centre_chair","Pokémon Center seat",7,5,1,1,{builder="catalogue_clinic.seat",art=cut.centre_chair})
    center("centre_counter","Reception counter",0,2,5,1,{builder="catalogue_clinic.counter"})
    center("centre_link","Counter terminal",5,1,1,2,{builder="catalogue_clinic.link",art=cut.centre_link})
    center("centre_stairs","Pokémon Center stairs",0,7,1,1,{builder="catalogue_clinic.stairs",art=cut.centre_stairs})
    local link=room("POKECENTER_2F")
    link("centre_pc","Pokémon Center PC",2,1,1,2,{builder="catalogue_clinic.computer",art={0,8,16,24}})
    link("link_sign","Link club sign",4,0,1,1,{builder="catalogue_clinic.sign",art=cut.link_sign})
    link("link_sign_alt","Battle club sign",8,0,1,1,{builder="catalogue_clinic.sign",art=cut.link_sign_alt})
    link("link_display","Link club door",5,0,1,1,{builder="catalogue_clinic.door"})
    link("time_capsule","Time capsule",12,0,3,3,{builder="catalogue_clinic.capsule"})
    local mart=room("AZALEA_MART")
    mart("mart_shelf","Mart shelves",6,0,2,2,{builder="catalogue_shop.display",art=cut.mart_shelf})
    mart("mart_shelf","Mart shelves",4,4,2,2,{builder="catalogue_shop.display",art=cut.mart_shelf})
    mart("mart_shelves_end","Mart end shelf",0,4,2,2,{builder="catalogue_shop.ends",art=cut.mart_shelves_end})
    mart("mart_counter","Mart counter",2,0,1,5,{builder="catalogue_shop.counter",art={0,8,16,72}})
    mart("mart_cooler","Mart cooler",0,0,2,2,{builder="catalogue_shop.cooler",art=cut.mart_cooler})
    local game=room("GOLDENROD_GAME_CORNER")
    game("game_counter","Game Corner table",11,0,2,2,{builder="catalogue_arcade.table",art=cut.game_counter})
    game("vending_machine","Vending machine",0,0,1,2,{builder="catalogue_arcade.vending",art=cut.vending_machine})
    game("slot_stool","Game Corner and café stool",5,6,1,1,{builder="catalogue_arcade.stool",art=cut.slot_stool})
    game("slot_machine","Game Corner machine bank",6,5,2,7,{builder="catalogue_arcade.machines",art=cut.slot_machine})
    game("game_plant","Game Corner plant",0,6,1,2,{builder="catalogue_arcade.plant",art=cut.game_plant})
    local cafe=room("OLIVINE_CAFE")
    cafe("cafe_table","Café table",2,2,2,2,{builder="catalogue_arcade.cafe",art=cut.cafe_table})
    local gym=room("VERMILION_GYM")
    gym("gym_bin","Gym bin",1,7,1,1,{builder="catalogue_public.bin",art=cut.gym_bin})
    gym("gym_statue","Gym statue",3,14,1,2,{builder="catalogue_public.statue",art=cut.gym_statue})
    local research=room("RUINS_OF_ALPH_RESEARCH_CENTER")
    research("filing_cabinet","Filing cabinet",0,0,1,2,{builder="catalogue_research.cabinet",art=cut.filing_cabinet})
    research("research_pc","Research computer",2,4,2,2,{builder="catalogue_research.computer",art=cut.research_pc})
    research("research_desk","Research desk",4,4,2,2,{builder="catalogue_research.desk",art=cut.research_desk})
    research("research_books","Research bookcase",6,4,1,2,{builder="catalogue_research.books",art=cut.research_books})
    research("research_plant","Office plant",0,6,1,2,{builder="catalogue_research.plant",art=cut.research_plant})
    local gate=room("ROUTE_29_ROUTE_46_GATE")
    gate("gate_counter","Gate reception desk",0,2,2,4,{builder="catalogue_public.desk",art=cut.gate_counter})
    gate("gate_counter_right","Gate side counter",8,2,2,4,{builder="catalogue_public.side",art=cut.gate_counter_right})
    local trade=room("TRADE_CENTER")
    trade("trade_machine","Trade machine",4,4,2,1,{builder="catalogue_public.trade",art=cut.trade_machine})
    trade("trade_chair","Trade Center seat",3,4,1,1,{builder="catalogue_public.seat",art=cut.trade_chair,floor={1,1}})

    local bark=room("NEW_BARK_TOWN")
    local route=room("ROUTE_29")
    bark("johto_tree","Johto tree",0,0,1,2,{builder="route.tree",art=cut.johto_tree})
    bark("headbutt_tree","Headbutt tree",17,10,1,1,{builder="route.tree",art=cut.headbutt_tree})
    bark("johto_sign","Johto sign",3,3,1,1,{builder="route.sign",art=cut.johto_sign})
    bark("flowers","Flower patch",0,13,1,1,{builder="catalogue_field.flowers",art=cut.flowers})
    route("cut_tree","Cut tree",30,9,1,1,{builder="route.sapling",art=cut.cut_tree})
    route("tall_grass","Tall grass",38,2,1,1,{builder="route.grass",art=cut.tall_grass})
    for i,pos in ipairs({{10,5},{8,6},{15,2},{8,9},{15,5}}) do
        route("rock_ledge","Rock ledge",pos[1],pos[2],1,1,{builder="route.ledge",art=cut.rock_ledge[i]})
    end
    for i,pos in ipairs({{18,6},{19,6},{18,7}}) do
        bark("shoreline","Rocky shoreline",pos[1],pos[2],1,1,{builder="route.ledge",art=cut.shoreline[i]})
    end

    -- Buildings require the full facade plus a real doorway. Their actual
    -- destinations stay with the placement even when roof colours vary.
    local function building(id,key,label,x,z,w,h,builder,art)
        local shape=assert(art or cut[key],"Missing facade mask for "..key)
        assert(shape[1]+shape[3]<=w*16 and shape[2]+shape[4]<=h*16,"Oversized facade mask for "..key)
        sample(id,key,label,x,z,w,h,{building=true,builder=builder,art=shape})
    end
    building("NEW_BARK_TOWN","elm_lab","Professor Elm’s Lab",4,0,6,4,"crystal.building")
    building("NEW_BARK_TOWN","johto_house","Johto house",12,2,4,4,"crystal.building")
    building("NEW_BARK_TOWN","johto_cottage","Johto cottage",2,10,4,2,"crystal.building")
    building("ROUTE_29","route_gate","Route gate",26,0,4,2,"route.gate")
    building("CHERRYGROVE_CITY","johto_mart","Johto Mart",22,0,4,4)
    building("CHERRYGROVE_CITY","johto_center","Johto Pokémon Center",28,0,4,4)
    building("BLACKTHORN_CITY","johto_gym","Johto Gym",16,8,6,4)
    building("AZALEA_TOWN","johto_mart","Johto Mart",20,2,4,4,nil,cut.slatted_mart)
    building("AZALEA_TOWN","johto_center","Johto Pokémon Center",14,6,4,4)
    building("AZALEA_TOWN","johto_gym","Johto Gym",8,12,6,4)
    building("AZALEA_TOWN","johto_cottage","Johto cottage",8,4,4,2)
    building("GOLDENROD_CITY","johto_house","Johto house",28,26,4,4)
    building("GOLDENROD_CITY","department_store","Goldenrod Department Store",22,20,6,8)
    building("GOLDENROD_CITY","radio_tower","Radio Tower",4,4,4,12)
    building("GOLDENROD_CITY","station","Johto brick hall",8,10,6,4)
    building("GOLDENROD_CITY","game_corner","Game Corner",12,18,6,4)
    building("PALLET_TOWN","pallet_house","Kanto gabled house",4,3,4,3)
    building("PALLET_TOWN","oak_lab","Kanto brick hall",10,8,6,4)
    building("PEWTER_CITY","kanto_center","Kanto Pokémon Center",12,22,4,4)
    building("PEWTER_CITY","kanto_mart","Kanto Mart",22,14,4,4)
    building("PEWTER_CITY","kanto_cottage","Kanto cottage",6,28,4,2)
    building("PEWTER_CITY","kanto_gym","Kanto Gym",12,14,6,4)

    -- Match the roof and every floor before accepting a shared lower facade.
    building("OLIVINE_CITY","lighthouse","Olivine Lighthouse",28,14,4,14)
    building("OLIVINE_CITY","brick_house","Johto brick house",6,18,4,4)
    building("ROUTE_35","park_gate","National Park gate",2,2,4,4)
    building("ROUTE_43","brick_house","Johto brick house",16,32,4,4)
    building("RUINS_OF_ALPH_OUTSIDE","ruins_gate","Ruins gate",6,2,4,4)
    building("MAHOGANY_TOWN","gate_front","Gate entrance",8,0,4,2)
    building("GOLDENROD_CITY","gate_front","Gate entrance",18,0,4,2)
    building("BATTLE_TOWER_OUTSIDE","battle_tower","Battle Tower",4,0,10,10)
    building("ECRUTEAK_CITY","tin_tower","Tin Tower",36,0,4,8)
    building("ECRUTEAK_CITY","burned_tower","Burned Tower",4,2,4,4)
    building("VIOLET_CITY","sprout_tower","Sprout Tower",22,1,4,5)
    building("VIOLET_CITY","traditional_hall","Traditional hall",28,15,6,3)
    building("VIOLET_CITY","traditional_house","Traditional house",2,13,4,3)
    building("LAKE_OF_RAGE","traditional_house","Traditional house",6,1,4,3)
    building("ECRUTEAK_CITY","traditional_house","Traditional house",22,19,4,3)
    building("DRAGONS_DEN_B1F","traditional_house","Traditional house",18,27,4,3)
    building("ECRUTEAK_CITY","traditional_hall","Traditional hall",16,9,6,3)
    building("CELADON_CITY","celadon_store","Celadon Department Store",2,2,6,8)
    building("CELADON_CITY","celadon_mansion","Celadon Mansion",14,4,6,6)
    building("CELADON_CITY","kanto_house","Kanto brick house",22,16,4,4)
    building("CERULEAN_CITY","terrace","Kanto terrace",6,14,8,2)
    building("CERULEAN_CITY","terrace","Kanto terrace",12,18,6,2,nil,cut.short_terrace)
    building("CERULEAN_CITY","police_station","Cerulean Police Station",26,14,4,4)
    building("CERULEAN_CITY","kanto_gym","Kanto Gym",24,20,8,4,nil,cut.wide_gym)
    building("LAVENDER_TOWN","kanto_brick","Kanto brick building",12,8,6,4)
    building("LAVENDER_TOWN","lavender_tower","Lavender Radio Tower",12,0,6,6)
    building("ROUTE_10_NORTH","center_front","Pokémon Center entrance",10,0,4,2)
    building("ROUTE_10_NORTH","power_plant","Power Plant",2,6,10,4)
    building("ROUTE_2","kanto_brick","Kanto brick building",14,28,6,4)
    building("ROUTE_5","cleanse_tag_house","Cleanse Tag house",8,9,4,3)
    building("ROUTE_6","gate_front_kanto","Saffron gate entrance",4,0,6,2)
    building("ROUTE_23","indigo_plateau","Indigo Plateau",6,0,8,6)
    building("SAFFRON_CITY","kanto_station","Saffron Magnet Train station",4,0,8,4)
    building("SAFFRON_CITY","silph_co","Silph Co.",16,10,8,12)
    building("SAFFRON_CITY","kanto_gym","Kanto Gym",28,0,8,4,nil,cut.wide_gym)

    -- Paste additional pattern(...) calls from the inspector here.
end
