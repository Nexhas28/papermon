-- Foreground masks for the catalogue, in native pixels. Keep these separate
-- from collision footprints and mesh UVs. Tiles often use the same palette
-- index for the object AND the room behind it, even along the outline.
local cut = {}

-- Rows are relative to the cropped rectangle. Each band is
-- {top, bottom, left, right, ...} with exclusive right/bottom bounds.
-- Omitted rows are solid. Several runs keep gaps between legs or leaves.
local function crop(x, y, w, h, bands)
    if not bands then return {x,y,w,h} end
    local spans = {}
    for _,band in ipairs(bands) do
        assert(#band >= 4 and #band % 2 == 0)
        for i=3,#band,2 do
            spans[#spans+1] = {band[1],band[2],band[i],band[i+1]}
        end
    end
    return {x,y,w,h,spans}
end

-- Neighbours' houses. The mast begins nine pixels above the radio face.
-- There is floor visible under both cabinets and in each wooden arch.
local function cabinet(bands)
    bands[#bands+1] = {22,24,0,3,13,16}
    return crop(0,8,16,24,bands)
end
cut.house_radio = cabinet({{0,1,13,14},{1,3,12,15},{3,4,3,15},{4,6,1,15}})
cut.house_tv = cabinet({{0,1,2,14},{1,3,1,15},{15,16,1,15}})
local function arched(w)
    return crop(0,0,w,31,{
        {0,1,1,w-1},{28,29,0,7,w-7,w},{29,30,0,5,w-5,w},{30,31,1,4,w-4,w-1}
    })
end
cut.house_shelf = arched(16)
cut.house_table = arched(32)
cut.house_map = crop(1,1,14,12)
cut.house_window = crop(0,0,16,12,{{9,10,0,7,9,16},{10,11,0,4,12,16},{11,12,0,2,14,16}})
cut.house_chair = crop(2,5,12,11,{
    {0,1,3,9},{1,2,1,11},{7,8,0,1,2,10,11,12},{8,10,0,1,3,9,11,12},{10,11,1,4,8,11}
})

cut.house_plant = crop(0,0,16,31,{
    {0,1,2,4,7,9,12,14},{1,2,1,6,7,8,10,15},{2,3,0,8,9,16},{5,6,1,4,7,10,12,16},
    {6,7,1,15},{10,11,1,15},{15,16,1,3,4,5,6,10,11,16},{16,17,2,3,6,10,12,13,14,15},
    {17,19,6,10},{19,20,4,12},{20,21,3,13},{21,25,2,14},{25,29,3,13},{29,30,4,12},{30,31,5,11}
})

-- Windows and classroom furniture.
cut.lab_window = crop(1,1,14,9)
cut.lab_notice = cut.lab_window
cut.classroom_board = crop(8,0,48,16)
cut.classroom_seat = crop(2,3,12,12,{{0,1,1,11},{10,11,0,3,9,12}})
cut.lectern = crop(0,0,16,16,{{0,1,1,15},{15,16,1,15}})
cut.school_desk = crop(0,0,32,16,{{15,16,0,3,29,32}})
cut.classroom_books = crop(0,0,32,32,{{0,1,1,15,17,31}})

-- The same short wooden legs appear under tables and computer desks.
local function tableTop(w, y, h, bands)
    bands = bands or {}
    bands[#bands+1] = {h-5,h-4,1,w-1}
    bands[#bands+1] = {h-4,h-1,1,6,w-6,w-1}
    bands[#bands+1] = {h-1,h,2,5,w-5,w-2}
    return crop(0,y,w,h,bands)
end
cut.bedroom_table = tableTop(32,0,22)
cut.dining_table = tableTop(32,0,38)
cut.home_pc = tableTop(16,8,30,{{0,1,3,13},{1,6,2,14},{23,24,1,15}})
cut.bedroom_pc = tableTop(32,8,30,{
    {0,1,3,13},{1,6,2,14},{6,8,0,16},{22,23,0,31},{23,24,1,15}
})
cut.bedroom_tv = crop(0,8,16,24,{{15,16,1,15}})
cut.bedroom_books = crop(0,0,16,32,{{31,32,1,15}})
cut.bedroom_poster = crop(1,1,14,14)
cut.bedroom_map = crop(1,1,14,12)

-- Optional bedroom decorations use the substituted block, not the floor
-- underlying the placement. All three plants have the same pot.
local function plant(y, bands)
    bands[#bands+1] = {y,y+2,2,14}
    bands[#bands+1] = {y+2,y+5,3,13}
    bands[#bands+1] = {y+5,y+6,4,12}
    bands[#bands+1] = {y+6,y+7,5,11}
    return crop(0,0,16,y+7,bands)
end
cut.bedroom_plant = {
    plant(16,{
        {0,1,1,4,6,8,9,10,11,14},{1,2,1,7,8,15},{2,3,1,7,8,16},{3,4,2,16},
        {4,5,1,15},{5,6,2,15},{6,7,1,16},{7,8,1,15},{9,11,1,16},{11,12,0,15},
        {12,13,1,15},{13,15,1,16},{15,16,3,16}
    }),
    plant(16,{
        {0,1,1,3,13,16},{1,2,1,5,11,16},{2,3,1,7,9,16},{3,4,0,15},{4,5,1,15},
        {5,6,1,16},{7,8,0,14},{8,10,1,16},{10,11,0,15},{11,12,1,15},{12,13,1,16},{15,16,3,14}
    }),
    plant(24,{
        {0,1,7,9},{1,3,6,10},{3,4,5,11},{4,5,3,13},{5,8,2,14},{8,10,1,15},{10,11,2,14},
        {11,12,1,15},{14,15,1,15},{15,16,2,14},{16,18,1,15},{18,19,2,14},{19,20,1,15},
        {22,23,1,15},{23,24,2,14}
    })
}

-- Kitchen wall units are separated from the cooker and sink by panelling.
cut.kitchen = crop(0,0,48,32,{
    {0,8,0,32},{8,9,35,46},{9,10,34,47},{10,14,33,48},{14,15,34,48},{15,16,33,48},
    {16,21,0,32,33,48},{21,22,0,32,34,48},{22,30,0,32,33,48},{30,31,0,32,34,47},
    {31,32,0,32,34,36,45,47}
})
cut.living_room_tv = crop(0,8,32,24,{{0,8,0,16},{15,16,1,15,16,32}})
cut.divider = crop(0,0,16,48)
cut.oak_stool = crop(2,2,12,12,{
    {0,1,4,8},{1,2,2,10},{2,3,1,11},{8,10,1,11},{10,12,1,4,8,11}
})
cut.low_table = crop(0,0,32,39,{
    {0,1,2,30},{1,2,1,31},{35,38,1,6,26,31},{38,39,2,5,27,30}
})
cut.cushion = crop(0,0,16,16,{{0,1,2,14},{1,2,1,15},{14,15,1,15},{15,16,2,14}})
cut.scroll = crop(0,0,16,32,{{0,1,2,14},{1,2,1,15},{31,32,1,15}})
cut.traditional_shelf = crop(0,0,32,32,{
    {0,1,18,30},{1,2,17,31},{2,8,16,32},{8,9,2,14,16,32},{9,10,1,15,16,32},
    {31,32,1,15,17,31}
})
-- The wood strip at (15,4) continues the wall past the radio lid.
cut.traditional_radio = crop(0,1,16,14,{
    {0,1,9,14},{1,2,7,13},{2,3,5,11},{3,7,0,15},{12,13,0,15},{13,14,1,14}
})

-- Clinic, cable club and shop fittings. The small link terminal sits on
-- an L-shaped counter. Its own outline ends above the lip of the counter.
cut.centre_bed = crop(0,0,32,32,{{29,31,3,29},{31,32,4,28}})
cut.centre_terminal = crop(0,0,16,31,{{30,31,0,15}})
cut.centre_chair = crop(0,0,16,16,{
    {0,1,2,14},{1,2,1,15},{14,15,1,15},{15,16,2,5,11,14}
})
cut.centre_link = crop(3,8,12,14,{
    {0,1,3,6},{1,2,3,8},{2,3,2,10},{3,4,1,11},{10,11,0,11},{11,12,1,10},
    {12,13,3,9},{13,14,5,8}
})
cut.centre_stairs = crop(0,0,16,16,{
    {0,1,0,3},{1,2,0,5},{2,3,0,7},{3,4,0,9},{4,5,0,11},{5,6,0,13},{6,7,0,15}
})
cut.link_sign = crop(1,2,14,9,{{0,1,1,13},{8,9,1,13}})
cut.link_sign_alt = cut.link_sign
cut.mart_shelf = crop(0,0,32,32,{{31,32,1,31}})
cut.mart_shelves_end = crop(0,0,32,32,{{31,32,1,15,17,31}})
cut.mart_cooler = cut.mart_shelves_end
cut.vending_machine = crop(0,0,16,32,{{0,1,1,15},{31,32,1,15}})
cut.slot_machine = crop(0,0,32,112,{{0,1,2,14,18,30},{1,2,1,15,17,31},{106,112,1,31}})
cut.slot_stool = crop(2,3,12,11,{{0,1,1,11},{8,11,0,3,9,12}})
cut.game_counter = crop(0,8,32,23,{
    {18,19,3,12,20,29},{19,20,3,10,22,29},{20,21,3,8,24,29},{21,22,3,7,25,29},{22,23,3,7,25,29}
})
cut.game_plant = crop(0,0,16,31,{
    {0,1,5,11},{1,2,3,13},{2,3,2,14},{3,5,1,15},{9,11,1,15},{11,12,2,15},
    {12,14,1,15},{14,15,1,14},{15,16,2,13},{16,17,3,10},{17,18,6,10},{18,19,4,12},
    {19,20,3,13},{20,24,2,14},{24,29,3,13},{29,30,4,12},{30,31,5,11}
})
local cafe = {{24,25,8,24},{25,26,9,23},{26,27,10,22},{27,28,13,19}}
for y=0,6 do
    cafe[#cafe+1] = {y,y+1,7-y,25+y}
    cafe[#cafe+1] = {17+y,18+y,1+y,31-y}
end
cut.cafe_table = crop(0,0,32,28,cafe)

-- Room props built from their own rows by catalogue_venue. A mask may cover
-- a painted shadow which the model itself leaves out, to clear the floor.
cut.radio_table = crop(0,0,32,55,{{8,55,1,32}})
cut.microphone = {
    {9,10,7,13},{10,11,6,14},{11,12,5,14},{12,13,4,13},{13,15,2,13},{15,16,2,12},{16,17,2,11},{17,18,3,11},
    {18,19,9,11},{19,22,7,13},{22,23,7,12}
}
cut.sprout_pillar = crop(0,0,32,48,{{0,18,0,28}})
cut.house_shelf_alt = crop(0,0,16,32,{{31,32,0,3,13,16}})
cut.kurt_shelf = crop(0,8,16,24,{{23,24,1,15}})
cut.kurt_books = crop(0,0,16,32,{{31,32,1,15}})
cut.kurt_bench = crop(0,0,64,32)
cut.kurt_bench_end = crop(0,0,16,40)
cut.hall_machine = crop(0,8,32,32,{
    {25,27,1,31},{27,28,2,30},{28,29,3,29},{29,31,4,28},{31,32,7,25}
})
cut.hall_rail = crop(0,0,8,40)
cut.hall_rail_right = crop(8,0,8,40)
cut.hall_terminal = crop(0,0,16,23,{
    {0,1,0,0},{1,2,2,14},{2,11,1,15},{11,16,1,15},{16,17,2,14},{17,23,1,15}
})
cut.rocket_plant = crop(0,0,16,24,{
    {16,22,3,13},{22,23,4,12},{23,24,5,11}
})
cut.rocket_chair = crop(2,4,12,12,{{0,1,1,11}})
cut.office_chair = crop(2,2,12,12,{{0,1,1,11}})
-- The chair overlaps the bottom of the desk. Exclude the checkerboard
-- painted into the gap below the rail and around the chair.
cut.mansion_desk = crop(0,0,32,32,{
    {19,20,0,3,18,32},{20,21,0,3,5,15,18,32},{21,22,0,3,4,16,18,32},{22,32,4,16}
})
cut.lance_statue = crop(0,0,16,24,{
    {0,1,1,3,5,8,9,11},{1,2,1,12},{2,3,1,13},{3,4,2,14},{4,5,1,15},
    {14,17,1,15},{22,23,1,15},{23,24,3,13}
})
cut.dance_stage = crop(0,0,192,64)
cut.roulette_table = crop(0,8,32,36,{
    {0,1,7,25},{1,2,6,26},{2,3,5,27},{3,4,4,28},{4,5,3,29},{5,6,2,30},{6,7,1,31},
    {25,26,1,31},{26,27,2,30},{27,28,3,29},{28,29,4,28},{29,30,5,27},{30,31,6,26},
    {31,32,7,25},{32,33,8,24},{33,34,9,23},{34,35,10,22},{35,36,13,19}
})
cut.cafe_bar = crop(1,8,15,88,{{0,1,4,15},{85,87,1,15},{87,88,2,15}})
cut.cafe_bar_end = crop(0,0,48,16)
cut.store_plant = crop(0,0,16,32)
cut.store_table = crop(0,0,16,30,{{0,1,1,15},{29,30,1,15}})
cut.store_rack = crop(0,0,16,32)
cut.store_reception = crop(0,8,64,40,{{0,8,0,16},{8,24,0,16,48,64}})
cut.gate_planter = crop(0,0,16,16)
cut.gate_hedge = crop(0,0,16,32)
cut.gate_seat = crop(2,2,12,12,{{0,1,1,11}})
-- The base desk is printed below a half-cell wall. Exclude the checker
-- floor in the knee space, under the drawer and along the bottom edge.
cut.rocket_pc_desk = crop(0,8,32,23,{{20,22,0,3,18,32},{22,23,0,3,18,21,29,32}})
cut.mobile_desk = crop(0,0,32,24,{{23,24,0,19,28,32}})
local booth = {{0,1,1,15,16,48,49,63},{52,64,0,16,32,64}}
cut.mobile_battle = crop(0,0,64,64,booth)
cut.mobile_trade = cut.mobile_battle
cut.copycat_tv = crop(0,8,16,24,{{15,16,1,15}})
cut.mobile_pad = crop(3,0,9,16,{{0,1,1,8},{14,16,1,9}})
cut.mobile_bank = crop(0,0,64,128)
local west,east = {},{}
for i=1,7 do
    west[i],east[i]={7-i,8-i,i,16},{7-i,8-i,0,16-i}
end
for row=109,126 do
    local inset=row<=115 and row-108 or math.max(7,row-111)
    west[#west+1],east[#east+1]={row,row+1,inset,16},{row,row+1,0,16-inset}
end
cut.mobile_west = crop(0,0,16,127,west)
cut.mobile_east = crop(0,0,16,127,east)
cut.mobile_link = crop(0,8,16,24)
cut.mobile_terminal = crop(0,0,16,32)
cut.mobile_pc = crop(0,8,16,24)
cut.tower_pc = crop(0,0,16,32)
cut.tower_terminal = crop(0,0,16,32,{{0,1,2,14},{1,2,1,15}})
local console = {{0,1,2,14},{1,2,1,15},{23,24,1,15}}
cut.radio_terminal = crop(0,0,16,24,console)
cut.radio_terminal_high = crop(0,8,16,24,console)
cut.gate_pc = crop(0,8,16,24,{{0,1,3,13},{1,6,2,14},{23,24,1,15}})
cut.red_pc,cut.radio_pc,cut.house_pc,cut.ship_pc = cut.gate_pc,cut.gate_pc,cut.gate_pc,cut.gate_pc
cut.dance_screen = crop(0,0,32,24)
cut.station_seat = crop(0,0,16,16,{
    {0,1,4,12},{1,2,2,14},{2,3,1,15},{15,16,0,4,12,16}
})
cut.station_counter = crop(0,0,16,64)
cut.brazier = crop(0,0,16,32,{
    {0,3,6,10},{3,4,4,12},{4,6,5,11},{6,7,3,13},{7,8,4,12},{8,10,5,11},{10,11,6,10},
    {11,13,4,12},{13,15,5,11},{15,16,6,10},{16,17,2,14},{17,29,1,15},{29,30,2,14},{30,31,3,13},{31,32,3,13}
})
cut.oak_notice = crop(1,0,14,14,{{3,11,1,13}})
cut.centre_wing = crop(0,8,16,40,{{0,8,8,16}})
cut.centre_wing_end = crop(0,0,16,32)
cut.centre_divider = crop(0,0,16,64)
cut.hedge_long = crop(0,0,16,64,{
    {0,1,0,2,4,12,14,16},{2,3,0,15},{3,4,1,16},{4,5,0,15},{5,6,1,16},{10,11,0,15},{11,12,1,16},
    {12,13,0,15},{18,19,0,15},{19,20,1,16},{20,22,0,15},{26,27,1,15},{27,28,2,14},{28,29,1,16},
    {29,30,0,15},{34,35,0,15},{35,36,1,16},{36,37,0,15},{37,38,1,16},{42,43,0,15},{43,44,1,16},
    {44,45,0,15},{50,51,0,15},{51,52,1,16},{52,53,0,15},{60,61,1,15},{61,62,1,16},{63,64,0,2,3,16}
})
cut.tv_console = crop(0,0,16,32,{
    {16,17,5,10},{17,18,3,12},{18,22,2,13},{22,25,1,14},{25,26,2,14},{26,27,2,15},{27,28,2,16},
    {28,29,3,16},{29,31,6,16},{31,32,10,12}
})
cut.red_desk = crop(0,16,32,23,{
    {19,22,1,31},{22,23,1,6,26,31}
})
cut.dragon_head = crop(0,0,16,16,{
    {0,1,0,2,6,10,14,16},{1,2,0,3,4,12,13,16},{2,3,1,16},{3,4,1,15},{4,5,2,14},{5,6,2,15},
    {6,7,1,16},{10,11,0,15},{11,12,2,14},{12,13,2,16},{13,14,4,14},{14,15,4,11},{15,16,6,10}
})
cut.train_front = crop(0,0,32,29,{
    {0,1,23,32},{1,2,19,32},{2,3,17,32},{3,4,15,32},{4,5,12,32},{5,6,11,32},{6,7,9,32},{7,8,8,32},
    {8,9,5,32},{9,10,4,32},{10,11,3,32},{11,13,2,32},{13,16,1,32},{21,23,1,28},{23,24,1,29},
    {26,27,0,2,4,32},{27,28,0,3,6,16,17,23,24,32},{28,29,8,16,17,23,24,32}
})
cut.train_back = crop(0,0,32,29,{
    {0,1,0,9},{1,2,0,13},{2,3,0,15},{3,4,0,17},{4,5,0,20},{5,6,0,21},{6,7,0,23},{7,8,0,24},
    {8,9,0,27},{9,10,0,28},{10,11,0,29},{11,13,0,30},{13,16,0,31},{21,23,4,31},{23,24,3,31},
    {26,27,0,28,30,32},{27,28,0,8,9,15,16,26,29,32},{28,29,0,8,9,15,16,24}
})
cut.train_body = crop(0,0,64,29,{
    {0,1,8,57},{21,24,4,61},{27,29,1,7,8,56,57,63}
})
cut.palm_floor = crop(0,0,16,32,{
    {0,1,2,5,6,9,12,15},{1,2,1,16},{5,6,1,16},{6,7,0,15},{10,11,0,15},{15,16,1,10,11,16},
    {16,17,2,3,6,10,12,13,14,15},
    {17,19,6,10},{19,20,4,12},{20,21,3,13},{21,25,2,14},{25,26,3,14},{26,27,3,13},{27,28,3,14},{28,29,3,15},
    {29,30,4,15},{30,31,5,15},{31,32,7,14}
})
cut.hedge = crop(0,0,16,32,{
    {0,1,0,2,4,12,14,16},{2,3,0,15},{3,4,1,16},{4,5,0,15},{5,6,1,16},{10,11,0,15},{11,12,1,16},
    {12,13,0,15},{18,19,0,15},{19,20,1,16},{20,21,0,15},{28,29,1,15},{29,30,1,16},{31,32,0,2,3,16}
})

-- The floor between the scallops of a gate counter is painted in the green
-- of the counter. Take in those corners too, so that none stays behind.
cut.gate_table = crop(0,0,16,48)
cut.gate_arm = crop(0,8,16,56)
cut.gate_corner = crop(0,0,32,64,{{0,48,16,32}})
cut.gate_desk = crop(0,0,32,64,{{16,48,16,32}})
cut.gate_side = crop(0,0,32,64,{{16,48,0,16}})
cut.gate_bar = crop(0,0,64,16)

-- The gym bin uses the same silhouette as the lab bin on a different floor.
cut.gym_bin = crop(2,1,11,14,{
    {0,1,4,7},{1,2,2,9},{2,3,1,10},{10,12,1,10},{12,13,2,9},{13,14,4,7}
})
cut.gym_statue = crop(0,0,16,32,{
    {0,1,6,9},{1,2,2,14},{2,3,1,15},{3,6,2,14},{6,7,1,15},{9,10,1,15},{10,11,2,14},
    {11,12,1,15},{29,30,1,15},{30,31,2,14},{31,32,3,14}
})
cut.filing_cabinet = crop(0,0,16,32,{{0,1,1,15}})
cut.research_books = cut.vending_machine
cut.research_pc = crop(0,0,32,23,{{0,1,1,31},{22,23,0,3,18,32}})
cut.research_desk = cut.research_pc
local office = {}
for _,span in ipairs(cut.bedroom_plant[1][5]) do
    if span[1]<16 then office[#office+1] = span end
end
for _,band in ipairs({{16,17,3,13},{17,19,6,10},{19,20,3,13},{20,29,2,14},{29,31,3,13}}) do
    office[#office+1] = band
end
cut.research_plant = crop(0,0,16,31,office)

-- Side counters have a walkable opening. Scalloped fronts repeat every 16px.
local function counter(wall)
    local bands = {
        {13,14,1,15,17,31},{14,15,2,14,18,30},{15,16,4,12,20,28}
    }
    if wall==0 then
        bands = {{0,1,1,32},{13,14,0,16,17,31},{14,15,0,16,18,30},{15,16,0,16,20,28},{16,48,0,16}}
    elseif wall==16 then
        bands = {{0,1,0,31},{13,14,1,15,16,32},{14,15,2,14,16,32},{15,16,4,12,16,32},{16,48,16,32}}
    else
        bands[#bands+1] = {0,1,1,31}
        return crop(0,0,32,16,bands)
    end
    bands[#bands+1] = {61,62,1,15,17,31}
    bands[#bands+1] = {62,63,2,14,18,30}
    bands[#bands+1] = {63,64,4,12,20,28}
    return crop(0,0,32,64,bands)
end
cut.gate_counter = counter(16)
cut.gate_counter_right = counter(0)
cut.trade_machine = counter()
cut.trade_chair = crop(2,3,12,13,{
    {0,1,4,8},{1,2,2,10},{2,4,1,11},{7,9,1,11},{9,12,2,10},{12,13,3,9}
})

-- Outdoor cells contain complete patches of lawn and water. Select just
-- the part the prop owns. These profiles apply unchanged at every hour.
local function tree(h)
    local bands = {
        {0,1,7,9},{1,3,6,10},{3,4,5,11},{4,5,3,13},{5,8,2,14},
        {h-7,h-6,1,15},{h-6,h-5,2,14},{h-5,h-4,3,13},{h-4,h-3,5,11},
        {h-3,h-2,4,12},{h-2,h-1,5,12},{h-1,h,7,8}
    }
    for y=8,h-16,8 do
        bands[#bands+1] = {y,y+2,1,15}
        bands[#bands+1] = {y+2,y+3,2,14}
        bands[#bands+1] = {y+3,y+4,1,15}
        bands[#bands+1] = {y+6,y+7,1,15}
    end
    return crop(0,0,16,h,bands)
end
cut.johto_tree = tree(32)
cut.headbutt_tree = tree(16)
cut.johto_sign = crop(0,1,16,14,{
    {0,1,1,15},{11,13,0,3,13,16},{13,14,1,2,14,15}
})
cut.flowers = crop(0,0,8,8,{
    {0,1,4,6},{1,2,3,7},{2,3,2,8},{3,4,1,8},{4,5,0,7},{5,6,0,6},{6,7,1,5},{7,8,2,4}
})
cut.cut_tree = crop(0,0,16,16,{
    {0,1,10,11,12,13},{1,2,3,4,5,6,8,14},{2,3,1,3,4,5,6,7,8,15},{3,4,1,6,8,16},
    {4,5,0,7,8,15},{5,6,1,14},{6,7,0,8,9,15},{7,8,1,13},
    {8,9,2,3,4,11},{9,10,3,4,5,10},{10,12,6,10},{12,13,5,11},{13,15,4,12},{15,16,5,11}
})
local grass = {}
for y=0,8,8 do
    grass[#grass+1] = {y,y+1,1,2,5,6,9,10,13,14}
    grass[#grass+1] = {y+1,y+2,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15}
    grass[#grass+1] = {y+2,y+3,0,7,8,15}
    grass[#grass+1] = {y+3,y+5,1,6,9,14}
    grass[#grass+1] = {y+5,y+6,0,7,8,15}
    grass[#grass+1] = {y+6,y+7,1,6,9,14}
end
grass[#grass+1] = {7,8,0,0}
cut.tall_grass = crop(0,1,15,15,grass)
cut.rock_ledge = {
    crop(0,8,16,8),crop(0,0,8,16),crop(8,0,8,16),
    crop(0,0,16,16,{{0,8,0,8}}),crop(0,0,16,16,{{0,8,8,16}})
}
cut.shoreline = {crop(0,0,16,16,{{8,16,0,8}}),crop(0,0,16,8),crop(0,0,8,16)}

-- Exterior art has a roof overhang, a narrower wall and a final row
-- shared by the door threshold, sign feet and ground. Keep the first two.
local function foundation(bands,w,h,door,sign,double)
    local last = {h-1,h,door,door+(double and 32 or 16)}
    if sign then
        last[5],last[6],last[7],last[8] = sign+2,sign+6,sign+10,sign+14
    end
    bands[#bands+1] = last
    return crop(0,0,w,h,bands)
end
local function johto(w,h,door,eaves,roof,sign)
    local bands = {
        {eaves,h-3,3,w-3},{h-3,h-2,4,w-4},{h-2,h-1,5,w-5}
    }
    if roof=="hip" then
        for y=0,2 do
            local x = 6-2*y
            bands[#bands+1] = {y,y+1,x,w-x}
        end
    elseif eaves>0 and roof~="square" then
        bands[#bands+1] = {0,1,1,w-1}
    end
    return foundation(bands,w,h,door,sign)
end
cut.elm_lab = johto(96,64,32,32)
cut.johto_gym = cut.elm_lab
cut.game_corner = cut.elm_lab
cut.station = johto(96,64,16,32)
cut.johto_house = johto(64,64,16,32)
cut.brick_house = cut.johto_house
cut.johto_cottage = johto(64,32,16,16)
cut.route_gate = johto(64,32,16,0)
cut.gate_front = cut.route_gate
cut.johto_center = johto(64,64,16,32,nil,32)
cut.johto_mart = cut.johto_center
cut.slatted_mart = johto(64,64,16,32,"square",32)
cut.department_store = johto(96,128,32,32,nil,64)
cut.park_gate = johto(64,64,16,32,"hip")
cut.ruins_gate = cut.park_gate
cut.traditional_hall = johto(96,48,32,32,"hip")
cut.traditional_house = johto(64,48,16,32,"hip")
cut.lighthouse = johto(64,224,16,60,"hip")
local light = cut.lighthouse[5]
for _,band in ipairs({{36,43,1,63},{43,52,2,62},{52,59,1,63},{59,60,2,62}}) do
    light[#light+1] = band
end

local function kanto(w,h,door,eaves,roof,sign,double)
    local bands = {{eaves,h-2,5,w-5},{h-2,h-1,6,w-6}}
    if roof=="gable" then
        for y=0,7 do
            local x = 15-2*y
            bands[#bands+1] = {y,y+1,x,w-x}
        end
        bands[#bands+1] = {eaves-2,eaves-1,1,w-1}
        bands[#bands+1] = {eaves-1,eaves,4,w-4}
    elseif eaves>0 then
        bands[#bands+1] = {0,1,4,w-4}
        bands[#bands+1] = {1,eaves,3,w-3}
    end
    return foundation(bands,w,h,door,sign,double)
end
cut.pallet_house = kanto(64,48,16,24,"gable")
cut.oak_lab = kanto(96,64,32,32)
cut.kanto_center = kanto(64,64,16,32,nil,32)
cut.kanto_mart = cut.kanto_center
cut.kanto_cottage = kanto(64,32,16,24,"gable")
cut.kanto_gym = kanto(96,64,64,40,"gable")
cut.wide_gym = kanto(128,64,96,40,"gable")
cut.celadon_store = kanto(96,128,32,32,nil,64)
cut.celadon_mansion = kanto(96,96,32,32)
cut.kanto_house = kanto(64,64,16,32)
cut.terrace = kanto(128,32,16,24,"gable")
cut.short_terrace = kanto(96,32,16,24,"gable")
cut.police_station = kanto(64,64,32,40,"gable")
cut.kanto_brick = kanto(96,64,16,32)
cut.lavender_tower = kanto(96,96,32,0)
cut.center_front = kanto(64,32,16,0,nil,32)
cut.power_plant = kanto(160,64,16,32)
cut.cleanse_tag_house = kanto(64,48,32,24,"gable")
cut.gate_front_kanto = kanto(96,32,32,0)
cut.indigo_plateau = kanto(128,96,48,0,nil,nil,true)
cut.kanto_station = kanto(128,64,64,32)
cut.silph_co = kanto(128,192,32,32)

-- The pagodas stand on a ledge. Do not include the stones either side
-- of the door, or the trees occupying the cells above Sprout Tower.
local function pagoda(y,h,roof)
    local bands = {}
    if roof then
        bands = {{0,1,6,58},{1,2,4,60},{2,3,2,62}}
    end
    for top=roof or 0,h-32,16 do
        bands[#bands+1] = {top,top+12,3,61}
    end
    bands[#bands+1] = {h-16,h-3,11,53}
    bands[#bands+1] = {h-3,h-2,12,52}
    bands[#bands+1] = {h-2,h-1,13,51}
    bands[#bands+1] = {h-1,h,16,32}
    return crop(0,y,64,h,bands)
end
cut.tin_tower = pagoda(0,128)
cut.sprout_tower = pagoda(0,80,32)
cut.burned_tower = pagoda(8,56,40)

-- A neighbouring building and the path are visible through the two
-- open sides of the radio mast. Its two feet extend below the doorway.
cut.radio_tower = crop(0,0,64,192,{
    {0,1,1,3,6,26,29,31},{1,96,0,32},{96,97,0,32,33,35,38,58,61,63},
    {184,188,0,16,32,64},{188,189,6,10,38,58},{189,192,5,11,37,59}
})
local tower = {
    {16,137,1,159},{142,145,9,151},{150,151,16,144},{151,152,33,36,47,113,124,127},
    {156,157,52,64,96,108},{157,159,57,62,97,102},{159,160,58,61,98,101}
}
for y=0,4 do
    tower[#tower+1] = {y,y+1,5-y,156+y}
    tower[#tower+1] = {137+y,138+y,2+y,158-y}
    tower[#tower+1] = {145+y,146+y,10+y,150-y}
end
for y=0,3 do tower[#tower+1] = {152+y,153+y,48+y,112-y} end
cut.battle_tower = crop(0,0,160,160,tower)

return cut
