-- Include painted shelf tops and shadows in the footprint. The rendering
-- anchor stays on the tile each constructor uses as its texture origin.
local _,module=...
local slotBank=module("slotbank")
return function(pattern)
    local function shop(pair,key,label,rows,az)
        pattern(pair,key,label,rows,{owner="market.lua",az=az})
    end
    local mart="building__rom_082d4bcc"
    shop(mart,"mart_window","Shop window",{{0x287},{0x28f}})
    shop(mart,"mart_poster","Shop poster",{{0x286},{0x28e}})
    shop(mart,"mart_shelves","Shop shelves",{
        {0x292,0x293,0x294},{0x29a,0x29b,0x29c},{0x2a2,0x2a3,0x2a4}})
    shop(mart,"mart_plant","Plant pot",{{0x2b5},{0x2b6}},1)
    shop(mart,"mart_till","Cash register",{{0x29d},{0x2a5},{0x2ad}})
    shop(mart,"mart_box","Stock box",{{0x2a8}})
    -- The order sheet can be removed during play. The separate box sits
    -- on the left end of either version of the glass case.
    shop(mart,"mart_order","Display case with order sheet",{{0x2b0,0x2b1,0x2b2}})
    shop(mart,"mart_case","Glass display case",{{0x2b0,0x2c0,0x2b2}})
    shop(mart,"mart_short_case","Short display case",{{0x2b7,0x2bc},{0x2c1,0x2c2}},1)
    shop(mart,"mart_left","Left display rack",{{0x296},{0x29e},{0x2a6},{0x2ae}},1)
    shop(mart,"mart_right","Right display rack",{{0x297},{0x29f},{0x2a7},{0x2af}},1)

    local shopPair="building__rom_082d4c5c"
    local bikeWall={owner="fixtures.lua",wallpaper={0x286,0x28e}}
    pattern(shopPair,"shop_frame","Wall bicycle frame",{{0x286},{0x29b}},bikeWall)
    pattern(shopPair,"shop_handlebar","Wall bicycle handlebar",{{0x286},{0x2a4}},bikeWall)
    shop(shopPair,"shop_till","Reversed cash register",{{0x290},{0x298},{0x293}})
    shop(shopPair,"shop_shelf","Shop shelf",{{0x2a0,0x2a1},{0x2a8,0x2a9}})
    shop(shopPair,"shop_table","Shop table",{{0x291,0x292},{0x299,0x29a}})

    local link="building__rom_082d4c44"
    local owner="linkroom.lua"
    pattern(link,"trade_machine","Trade machine",{{0x28c,0x28d},{0x294,0x295},{0x29c,0x29d}},{owner=owner})
    pattern(link,"trade_chair","Orange chair",{{0x293},{0x29b}},{owner=owner,back="left",finish="orange"})
    pattern(link,"trade_chair","Orange chair",{{0x296},{0x29e}},{owner=owner,back="right",finish="orange"})
    for i,colour in ipairs({"red","green","yellow","blue"}) do
        local id=0x333+i
        pattern(link,"recorder_machine_"..colour,"Recorder machine ("..colour..")",{{id},{id+8}},{owner=owner})
    end
    pattern(link,"record_desk","Record mixing desk",{
        {0x338,0x339,0x33a,0x33b},{0x340,0x341,0x342,0x343},{0x348,0x349,0x34a,0x34b}
    },{owner=owner})

    local arcade="building__rom_082d4cec"
    local desk="exchanges.lua"
    -- The two wall racks and the writing pads can be selected independently
    -- inside the U. Only claim the complete run, including its painted apron.
    local pads={[0x2a4]={key="exchange_pad",label="Exchange pad",owner=desk,
        art={3,-2,10,6,{{0,1,1,9},{5,6,1,9}}}}}
    for _,row in ipairs({
        {0x29b,0x2a1,0x2a4,0x2a1,0x2a4,0x2a1,0x2a4,0x2a1,0x2a3},
        {0x29b,0x2a1,0x2a2,0x2bc,0x2bd,0x2be,0x2a0,0x2a1,0x2a3}
    }) do
        local glass=row[4]==0x2bc
        local mask={{0,20,0,16},{0,20,128,144},{37,38,1,143},{38,39,2,142}}
        if glass then
            mask[#mask+1]={20,21,0,47}
            mask[#mask+1]={20,21,49,95}
            mask[#mask+1]={20,21,97,144}
            mask[#mask+1]={39,40,50,53}
            mask[#mask+1]={39,40,91,94}
        end
        pattern(arcade,"exchange_counter","Exchange counter",{
            {0x287,0x28d,0x28e,0x28a,0x28b,0x28c,0x28d,0x28e,0x287},
            {0x297,0x2c4,{0x2dc,0x2c7},{0x299,0x2b4},{0x29c,0x2b5},{0x299,0x2b6},{0x2db,0x2c6},0x314,0x28f},
            row,{{0x292,0x2ac},0x290,0x290,0x290,0x290,0x290,0x290,0x290,0x290}
        },{owner=desk,contents=pads,art={0,8,144,glass and 40 or 39,mask}})
    end
    pattern(arcade,"exchange_wall","Wall prize rack",{{0x28d,0x28e},{{0x2c4,0x2db,0x2c6},{0x2dc,0x2c7,0x314}}},
        {owner=desk,over="exchange_counter",art={0,-6,31,30,{{0,1,5,10},{0,1,13,18},{0,1,21,26},
            {1,3,0,3},{1,3,4,11},{1,3,12,19},{1,3,20,27},{1,3,28,31},{29,30,1,7},{29,30,24,30}}}})
    pattern(arcade,"exchange_floor","Freestanding prize rack",{
        {{0x2da,0x2ca},0x2cb},{0x2cc,0x2cd},{{0x295,0x313},0x296}},
        {owner=desk,art={0,2,31,38,{{0,1,6,9},{0,1,21,26},{1,2,5,10},{1,2,20,27},
            {2,3,2,28},{3,4,1,29},{37,38,1,7},{37,38,24,30}}}})
    pattern("building__rom_082d4cec","arcade_end","Game Corner end machine",{{0x2de},{0x2df}},
        {owner="machines.lua",az=1,art={0,2,16,30,{{0,1,5,16},{1,2,4,16},{2,5,5,16},
            {5,7,4,16},{7,8,3,16},{8,9,2,16},{9,10,1,16}}}})

    -- Index each position separately after validating the whole bank.
    for i,side in ipairs({"left","right"}) do
        local cabinet,seat=0x2b7+i,0x2a9+i
        local function position(offset)
            return {owner="machines.lua",back=side,measure=function(g,x,z)
                if slotBank(g,x+offset,z,cabinet) then return 1,1 end
            end}
        end
        local pair="building__rom_082d4cec"
        pattern(pair,"arcade_cabinet","Game Corner cabinet",{{{cabinet,cabinet+8}}},position(0))
        pattern(pair,"arcade_stool","Game Corner stool",{{{seat,seat+8,seat+16}}},position(i==1 and 1 or -1))
    end

    local store="building__rom_082d4e6c"
    -- Claim the whole bench first. The two complete console and screen
    -- pairs can then be picked separately without splitting the worktop.
    pattern(store,"demo_counter","Game demo counter",{
        {0x2f2,0x30b,0x30c,0x2e9,0x30b,0x30c,0x2ea},
        {0x2eb,0x313,0x314,0x2d4,0x313,0x314,0x2ee}
    },{owner="market.lua",underlay={},art={0,8,112,24,{
        {0,1,34,46},{0,1,82,94},{1,3,32,48},{1,3,80,96},
        {1,2,19,29},{1,2,67,77},{2,3,18,30},{2,3,66,78},
        {3,4,5,107},{4,5,3,109},{5,6,2,110},{6,8,1,111},
        {16,21,1,111},{21,22,2,110},{22,23,3,109},{23,24,5,107}}}})
    pattern(store,"demo_station","Game demo station",{{0x30b,0x30c},{0x313,0x314}},
        {owner="market.lua",over="demo_counter",az=1,art={0,8,32,16,{
            {0,1,18,30},{1,16,16,32},{1,2,3,13},{2,11,2,14},
            {11,13,0,14},{13,15,0,8},{15,16,1,7}}}})
    -- The telephone interaction is on the middle tile of the stand.
    shop(store,"pay_phone","Pay phone",{{0x2ef},{0x2f7},{0x2ff}},1)
    shop(store,"store_bench_left","Left lobby bench",{{0x316},{0x31e},{0x326}})
    shop(store,"store_bench_right","Right lobby bench",{{0x312},{0x31a},{0x322}})
    local padArt={0,13,16,10,{{0,1,1,15},{9,10,1,15}}}
    pattern(store,"service_island","Information counter",{
        {0x2cb,0x2cc,0x2cc,0x2cc,0x2cc,0x2cc,0x2cd},
        {0x2d3,0x2d4,0x2d4,0x2d4,0x2d4,0x2d4,0x2d5},
        {0x2db,0x2d9,0x2da,0x2da,0x2da,0x2da,0x2dd},
        {0x2e3,0x2e4,0x2e5,0x2ce,0x2e5,0x2e5,0x2f3},
        {0x2eb,0x2d4,0x2d4,0x2d6,0x2d4,0x2d4,0x2fb}
    },{owner="market.lua",az=1,contents={
        [0x2ce]={key="service_pad",label="Counter pad",owner="market.lua",art=padArt},
        [0x2fb]={key="store_directory",label="Floor directory",owner="market.lua",art={1,-8,14,16,{{0,1,1,13},{15,16,1,13}}}}
    }})
    -- The islands have a clear well for the clerk. The long counter
    -- turns down one side only and ends in a free-standing round nose.
    pattern(store,"sales_island","Sales island",{
        {0x2e8,0x2e9,0x304,0x2e9,0x2ea},
        {0x2d3,0x2d4,0x2d6,0x2d4,0x2d5},
        {0x2db,0x2c2,0x2c5,0x2c5,0x2dd},
        {0x2e3,0x2f1,0x2e9,0x2e9,0x2e6},
        {0x2eb,0x2d4,0x2d4,0x2d4,0x2ee}
    },{owner="market.lua",az=1,underlay={}})
    pattern(store,"sales_counter","L-shaped sales counter",{
        {0x2f2,0x2e9,0x2e9,0x304,0x2e9,0x2e9,0x2e9,0x2ea},
        {0x2eb,0x2d4,0x2d4,0x2d6,0x2d4,0x2d4,0x2d4,0x2d5},
        {0x2c1,0x2c5,0x2c5,0x2c5,0x2c5,0x2c5,0x2c5,0x2dd},
        {0x2c1,0x2c0,0x2c0,0x2c0,0x2c0,0x2c0,0x2c0,0x2e2}
    },{owner="market.lua",az=1,underlay={}})
    -- The same pad also sits on each till. Anchor its two-row cutout
    -- to the worktop so the painted overhang never blocks the aisle.
    for _,over in ipairs({"sales_island","sales_counter",false}) do
        pattern(store,"service_pad","Counter pad",{{0x304},{0x2d6}},{owner="market.lua",az=1,over=over,art=padArt})
    end
    shop(store,"store_left","Left display rack",{{{0x318,0x310}},{0x320},{0x328},{0x330}},1)
    shop(store,"store_right","Right display rack",{{{0x319,0x311}},{0x321},{0x329},{0x331}},1)
    shop(store,"store_long_case","Long glass display case",{{0x317},{0x31f},{0x327}},1)
    shop(store,"store_case","Glass display case",{
        {{0x2f8,0x308},{0x2f9,0x309},{0x2fa,0x303,0x30a}},{0x300,0x301,0x302}},1)
    shop(store,"store_shelves","Department store shelves",{{0x2e0,0x306,0x307},{0x30d,0x30e,0x30f}})
    shop(store,"store_till","Cash register",{{0x2ec},{0x31c},{0x324}},1)

    local function clinic(key,label,rows,az,beh)
        pattern("network",key,label,rows,{owner="clinic.lua",az=az,beh=beh})
    end
    -- The tray, wall screen and counter are independent assemblies.
    clinic("healing_unit","Healing unit",{{0x2aa,0x2ab},{0x2b2,0x2b3}},1)
    clinic("healing_monitor","Healing monitor",{{0x286,0x287},{0x28e,0x28f}})
    -- The tower's clinic is a fitted alcove in an ordinary room.
    local tower="building__rom_082d5094"
    pattern(tower,"healing_unit","Healing unit",{{0x2bd,0x2be},{0x2c5,0x2c6}},
        {owner="clinic.lua",az=1,wallpaper={0x289,0x291,0x282}})
    pattern(tower,"healing_monitor","Healing monitor",{{0x2d0,0x2d1},{0x2d8,0x2d9}},
        {owner="clinic.lua",wallpaper={0x289,0x291}})
    -- Both end stamps include a vase that starts ten rows above the
    -- counter front. Anchor the support on the first clear panel.
    local vase={key="clinic_vase",label="Flower vase",owner="bouquet.lua",art={2,-10,12,14,{
        {0,1,3,5},{0,1,6,9},{1,2,2,10},{2,3,1,11},{3,4,0,10},{4,5,0,11},
        {5,6,1,11},{6,7,1,9},{8,9,2,11},{9,12,1,11},{12,13,2,10},{13,14,3,9}}}}
    local vases={[0x2b9]=vase,[0x2bd]=vase}
    pattern("network","reception","Reception counter",{{0x2b9,0x2bc,0x2bc,0x298,0x2bc,0x2bc,0x2bd}},
        {owner="clinic.lua",ax=1,contents=vases})
    local screen={0x62,0x63}
    clinic("clinic_pc","Wall PC terminal",{{0x285},{screen}},1,0x83)
    clinic("club_pc","Link PC terminal",{{0x326},{screen}},1,0x83)
    clinic("clinic_shelf","Bookcase",{{0x2c9,0x2ca},{0x2cb,0x2cc},{0x2cd,0x2ce}})
    clinic("clinic_poster","Wall poster",{{0x296,0x297},{0x29e,0x29f}})
    clinic("clinic_plant","Plant pot",{{0x2d3},{0x28d},{0x294}},2)
    clinic("club_plant","Plant pot",{{{0x300,0x340}},{0x301}},1)
    clinic("clinic_stool","Stool",{{0x2f5}})
    clinic("clinic_stool_alt","Stool",{{0x2fd}})
    clinic("clinic_table","Waiting room table",{{0x29c,0x29d},{0x2a4,0x2a5}})
    -- The host advances each rail and tread independently.
    clinic("escalator_up","Up escalator",{
        {{0x2d0,0x30a,0x308},{0x2d1,0x30b,0x309}},
        {{0x2d8,0x312,0x310},{0x2d9,0x313,0x311}},
        {0x2e0,0x2e1}})
    clinic("escalator_down","Down escalator",{
        {0x2db,0x2dc},
        {{0x2e3,0x316,0x314},{0x2e4,0x317,0x315}},
        {{0x2eb,0x31e,0x31c},0x2ec}})
    -- The machine's screen and gem sockets change with story progress.
    clinic("network_machine","Network machine",{
        {0x348,0x349,0x360,0x360,0x34a,0x34b},
        {0x350,0x351,0x355,0x355,0x352,0x353},
        {0x34c,0x34d,0x356,0x356,0x34e,0x34f},
        {0x354,{0x35c,0x35d},{0x358,0x35a},{0x359,0x35b},{0x35e,0x35f},0x357},
        {0x341,0x342,0x346,0x347,0x343,0x344}})
    clinic("club_door","Cable Club door",{{0x2d6}})
    clinic("club_partition","Cable Club partition",{{0x2d7},{0x2df}})
    clinic("club_desk","Link desk",{{0x2e9,0x2e9,0x2f8}})
    clinic("club_return","Link desk return",{{0x376},{0x37e}},1)
    clinic("club_terminal","Link desk with terminal",{{0x303,0x2e9,{0x366,0x367}}})
    clinic("clinic_gate","Security gate",{{0x332,0x333,0x334},{0x33a,0x33b,0x33c}})
    clinic("gate_left","Left gate console",{{0x335},{0x33d},{0x362}},2)
    clinic("gate_right","Right gate console",{{0x335},{0x33d},{0x32f}},2)
    pattern("network","gate_counter","Gate counter",{{0x330},{0x338},{0x331},{0x2b5},{0x2bd}},
        {owner="clinic.lua",contents=vases})

    -- Restore the clean wallpaper from the same wall style as the source art.
    local function phone(pair,head,back)
        pattern(pair,"wall_phone","Telephone",{{head},{head+8}},{owner="fixtures.lua",wallpaper={back,back+8}})
    end
    local function painting(pair,head,back)
        pattern(pair,"painting","Framed painting",{{head,head+1},{head+8,head+9}},{owner="fixtures.lua",wallpaper={back,back+8}})
    end
    local wall="building__rom_082d4f8c"
    phone(wall,0x28b,0x289)
    painting(wall,0x2b8,0x289)
    local office="building__rom_082d4ecc"
    phone(office,0x28b,0x289)
    phone(office,0x37f,0x330)
    -- One handset shares its bottom stamp with a sofa. Require the
    -- entire seat before removing any ink from the shared wall panel.
    local seat={{0x3f5,0x3f6},{0x328,0x32a}}
    pattern(office,"wall_phone","Telephone",{{0x28b},{seat[1][2]}},
        {owner="fixtures.lua",wallpaper={0x289,0x291},measure=function(g,x,z)
            for j,row in ipairs(seat) do
                for i,id in ipairs(row) do
                    local c=g:at(x-2+i,z+j)
                    if not c or c.void or c.pair~=office or c.mid~=id or c.object or c.underlay then return end
                end
            end
            return 1,2
        end})
    pattern(office,"short_wall_sofa","Two-seat sofa",seat,
        {owner="study.lua",underlay={},finish="orange",wallpaper={0x292,0x291,0x281},measure=function(g,x,z)
            local c=g:at(x+1,z)
            if c and c.object and c.object.key=="wall_phone" then return 2,2 end
        end})
    painting(office,0x35e,0x330)
    painting("building",0xf0,0xa8)
    painting("building",0x150,0x108)
    painting("building__rom_082d4c2c",0x2fd,0x287)
end
