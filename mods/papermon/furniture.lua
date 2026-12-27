-- Match the painted footprint, including overhangs. The anchor is the
-- part used by the generator. Support, wall cuts and floor recovery stay
-- with that generator, since artwork can span several backing materials.
local _,module=...
return function(pattern)
    local gym="building__rom_082d4d7c"
    pattern("building__rom_082d4ca4","gym_pillar","Gym wall pillar",{{0x286},{0x28e},{0x296}},
        {owner="gym.lua",art={3,5,10,31,{{4,22,1,9},{28,29,1,9},{29,30,2,8},{30,31,4,6}}}})
    local machine={owner="gym.lua",az=1,art={0,0,31,32,{
        {0,1,8,16},{1,2,7,17},{2,3,6,18},{3,4,1,23},{4,10,0,24},{10,11,0,24},{10,11,26,30},
        {11,13,0,24},{11,13,25,31},{14,16,0,24},{14,16,25,31},{18,22,0,24},{18,22,25,31},
        {26,27,0,30},{27,28,0,29},{28,32,0,24}}}}
    for _,head in ipairs({0x290,0x2c8}) do
        pattern(gym,"quiz_machine","Quiz machine",{{head,head==0x290 and 0x2a0 or 0x2c9},{0x298,0x2a8}},machine)
    end
    pattern(gym,"gym_shutter","Gym shutter",{{0x29d,0x29e},{0x2a5,0x2a6}},
        {owner="gym.lua",art={0,8,32,23,{{0,1,1,15},{0,1,17,31},{22,23,1,15},{22,23,17,31}}}})
    pattern(gym,"gym_side_shutter","Gym shutter",{{0x297},{0x29f},{0x2a7}},{owner="gym.lua",art={4,0,8,47}})
    pattern(gym,"gym_picture","Framed picture",{{0x2d2},{0x2da}},{owner="gym.lua",art={1,9,14,14}})
    pattern(gym,"gym_badge","Flame emblem",{{0x2b4}},
        {owner="gym.lua",art={2,0,12,16,{{12,13,1,11},{13,14,2,10},{14,15,3,9},{15,16,5,7}}}})
    pattern(gym,"gym_mat","Floor rug",{{0x2a9,0x2aa,0x2ab},{0x2b1,0x2b2,0x2b3},{0x2b9,0x2ba,0x2bb}},
        {owner="interior.lua",art={3,11,42,27,{{0,1,1,41},{26,27,1,41}}}})

    -- The dojo shares Pewter Gym's tileset. Each partition starts on
    -- the wallpaper and ends two pixels above the edge of the mat.
    pattern("pewter_gym","dojo_partition","Wooden partition",{{0x2c5},{0x2cd},{0x2cd},{0x2cd},{0x2d5},{0x2dd}},
        {owner="gym.lua",art={0,8,16,86}})
    pattern("pewter_gym","dojo_scroll","Hanging scroll",{{0x2c7},{0x2cf}},
        {owner="gym.lua",art={1,7,14,19,{{3,19,1,13}}}})
    pattern("pewter_gym","dojo_vase","Flower vase",{{0x2e3},{0x2e4}},
        {owner="gym.lua",art={1,8,12,16,{{0,1,4,6},{1,2,2,7},{2,4,1,7},{4,5,0,11},{6,7,1,11},
            {7,8,3,10},{8,9,2,9},{9,11,1,10},{11,12,1,3},{11,12,5,9},{12,14,4,10},{14,15,5,9},{15,16,6,8}}}})

    -- The plaque also occurs below a different sculpture in the dojo.
    -- Require the matching stone figure as well as the plinth.
    local function statue(pair,head,base,finish,plinth)
        local spans={{0,1,3,5},{0,1,6,10},{0,1,11,13},{1,2,2,14},{2,5,3,13},{5,6,2,14},{6,7,1,15}}
        if not plinth then
            spans[#spans+1]={30,31,1,15}
            spans[#spans+1]={31,32,2,14}
        end
        pattern(pair,"gym_statue","Gym statue",{{head},{base}},{owner="exhibits.lua",az=1,finish=finish,
            underlay=plinth and {{0,1,plinth}},art={0,0,16,plinth and 16 or 32,spans}})
    end
    statue(gym,0x2af,0x2b7)
    statue("pewter_gym",0x2af,0x2b2)
    statue("building__rom_082d4d1c",{0x2d0,0x2d1},0x2d2)
    statue("building__rom_082d4d34",0x2b9,0x2ba)
    statue("building__rom_082d4d4c",0x2b8,0x2b9)
    statue("building__rom_082d4ca4",0x288,0x297)
    statue("building__rom_082d4d64",0x296,0x29e)
    statue("building__rom_082d4cbc",0x2a1,0x2a9)
    statue("network",0x33d,{0x32f,0x362})
    statue("house",{0x32e,0x331},0x32f,"plain")
    local league="building__rom_082d50c4"
    statue(league,{0x240,0x241},0x249)
    -- The foreground rail covers the plaque in the original projection.
    statue(league,0x240,0x290,nil,0x249)

    -- Between the first two columns a single cell carries both a foot
    -- and the next crown. Keep their masks disjoint and anchor each on
    -- its own solid base, away from the shared walkable strip.
    local function column(key,label,rear,foot,shared,cap,shaft,base,spans,side)
        local trim=side and 0 or 1
        local function place(rows,back)
            pattern(league,key,label,rows,{owner="league.lua",az=back and 1 or 2,finish=side,
                underlay={},shareTop=not back,art={0,(back and 0 or 8)+trim,16,40-trim,spans}})
        end
        place({{rear},{foot},{shared}},true)
        place({{{shared,cap}},{shaft},{base}},false)
    end
    column("ice_column","Ice column",{0x343,0x344},0x349,0x341,0x342,0x34a,0x34d,
        {{0,1,3,13},{1,2,2,14},{2,3,1,15},{37,38,1,15},{38,39,2,14}})
    column("stone_column","Stone column",{0x352,0x353},0x34b,0x350,0x351,0x359,0x35b,
        {{0,1,5,11},{1,2,3,13},{2,3,2,14},{3,4,2,15},{4,25,1,15},{36,37,1,15},{37,38,3,13},{38,39,5,11}})
    column("league_arch","Fluted arch",{0x362,0x363},0x356,0x360,0x361,0x354,0x355,
        {{0,1,6,10},{1,2,4,12},{2,3,3,13},{3,4,2,14},{4,6,1,15},{37,38,1,15},{38,39,2,14}})
    local fang={{0,1,13,15},{1,2,12,16},{2,3,11,16},{3,4,10,16},{4,6,9,15},{6,7,8,15},{7,9,7,14},
        {9,11,6,14},{11,12,5,14},{12,13,5,13},{13,16,4,13},{16,19,3,13},{19,20,2,13},
        {20,21,2,14},{21,22,1,15},{38,39,1,15},{39,40,2,14}}
    local mirrored={}
    for i,r in ipairs(fang) do mirrored[i]={r[1],r[2],16-r[4],16-r[3]} end
    column("dragon_fang","Dragon fang",0x34f,0x372,0x36a,0x368,0x370,0x378,fang,"right")
    column("dragon_fang","Dragon fang",0x357,0x373,0x36b,0x369,0x371,0x379,mirrored,"left")

    -- Declare facing and finish once alongside each source pattern.
    -- Both the artwork and the shared mesh use these placement properties.
    local function seats(pair,owner,key,finish,left,right)
        for back,ids in pairs({left=left,right=right}) do
            for _,id in ipairs(ids) do
                pattern(pair,key,"Chair",{{id}},{owner=owner,back=back,finish=finish})
            end
        end
    end
    local function domestic(key,label,rows,az)
        pattern("building",key,label,rows,{owner="domestic.lua",az=az})
    end
    local function fitted(pair,key,label,rows,wallpaper)
        local bin=key=="hutch"
        pattern(pair,key,label,rows,{owner="domestic.lua",az=1,wallpaper=wallpaper,underlay=bin and {},
            beh=key=="clinic_pc" and 0x83})
        if bin then
            pattern(pair,"kitchen_bin","Wastebasket",{{rows[2][2]},{rows[3][2]}},
                {owner="domestic.lua",over=key})
        end
    end
    local function stack(key,label,id,foot,right)
        local rows=right and {{false,false},{id,right},{foot,foot+1}} or {{false},{id},{foot}}
        fitted("building",key,label,rows)
    end
    -- Secondary sets reuse the same furniture ink on different walls
    -- and floor shadows. Match the entire stamp before replacing either.
    local club,cafe="building__rom_082d4f74","building__rom_082d4f14"
    pattern(club,"club_window","Double window",{{0x285,0x285},{0x28d,0x28d}},
        {owner="fixtures.lua",art={0,8,32,16},wallpaper={0x2b3,0x2bb}})
    pattern(club,"club_window","Double window",{{0x282,0x282},{0x28a,0x28a}},
        {owner="fixtures.lua",art={0,8,32,16},wallpaper={0x2b2,0x2ba}})
    pattern(club,"club_planter","Indoor planter",{{{0x30e,0x2e1,0x30f,0x310}},{0x2e9}},
        {owner="nursery.lua",art={0,0,16,32,{{0,1,1,15},{31,32,1,4},{31,32,12,15}}}})
    -- The recess behind the elbow can contain another wall fitting.
    pattern(club,"nursery_counter","Day Care counter",{
        {false,false,false,false,0x31a},{0x318,0x316,0x316,0x316,0x319},{0x320,0x320,0x320,0x320,0x321}},
        {owner="nursery.lua",ax=4,underlay={},art={0,8,80,40,{{0,21,64,80},{39,40,76,79}}}})
    local function pen(rows,left)
        local w=#rows[1]*16-8
        local mask={}
        local function span(a,b,l,r)
            if left then l,r=w-r,w-l end
            mask[#mask+1]={a,b,l,r}
        end
        span(0,1,w-5,w-3)
        span(1,6,w-6,w-2)
        span(6,7,w-7,w-1)
        span(7,25,w-8,w)
        for _,r in ipairs({{25,26,17,0},{26,30,18,0},{30,31,19,0},{31,35,20,0},{35,36,20,1},{36,37,19,2}}) do
            local a,b,n,trim=unpack(r)
            span(a,b,0,n)
            span(a,b,w-n+8,w-trim)
        end
        pattern(club,"playpen","Playpen",rows,{owner="nursery.lua",ax=left and 0 or #rows[1]-1,
            back=left and "left" or "right",underlay={},art={left and 8 or 0,9,w,37,mask}})
    end
    pen({{false,false,false,false,0x302},{0x297,0x2ee,0x2ee,0x2ee,0x304},{0x2fc,0x2fd,0x303,0x2fe,0x2ff}})
    pen({{0x2f7,false,false,false},{0x2f6,0x2ee,0x2ee,0x2f1},{0x2f2,0x2f3,0x2f4,0x2f5}},true)
    local tree={owner="interior.lua",az=1}
    pattern(cafe,"topiary","Topiary",{{0x28e},{0x296}},tree)
    pattern(cafe,"topiary","Topiary",{{0x2b2},{{0x296,0x2bf}}},tree)
    -- Restore clean tiles below fitted furniture. Some layouts have no
    -- repeated half-shadow for floor recovery to infer the lighter ink.
    local gold,blue,grey={0x2b2,0x2ba,0x288},{0x2b3,0x2bb,0x287},{0x108,0x110,0x2d8}
    fitted(club,"drawers","Dresser",{{0x2b2},{0x2b4},{0x2bc}},gold)
    fitted(cafe,"drawers","Dresser",{{0x10b},{0x113},{0x2d0}},grey)
    fitted(club,"hutch","Kitchen cabinet",{{0x2bd,0x2be},{0x2c5,0x2c6},{0x2cd,0x2ce}},gold)
    fitted(cafe,"hutch","Kitchen cabinet",{{0x10c,0x10d},{0x114,0x115},{0x2d1,0x2d2}},grey)
    fitted(club,"tv","Television",{{0x2bf},{0x35},{0x2cf}},gold)
    fitted(club,"tv","Television",{{0x2d7},{0x35},{0x2e7}},blue)
    fitted(club,"sink","Kitchen sink",{{0x2b3,0x2b3},{0x2d3,0x2d4},{0x2db,0x2dc}},blue)
    local pcScreen={0x62,0x63}
    fitted("oak_lab","clinic_pc","Wall PC terminal",{{0x304},{pcScreen},{0x30b}},{0x69,0x71,0x82})
    fitted(club,"clinic_pc","Wall PC terminal",{{0x2e0},{pcScreen},{0x2f0}},blue)
    fitted("building__rom_082d4ecc","clinic_pc","Wall PC terminal",{{0x3ef},{pcScreen},{0x3f7}},{0x330,0x338,0x335})
    fitted("building__rom_082d5094","clinic_pc","Wall PC terminal",{{0x2cb},{pcScreen},{0x2cd}},{0x293,0x29b,0x282})
    fitted("building__rom_082d4cec","clinic_pc","Wall PC terminal",{{0x2fc},{pcScreen},{0x304}},{0x2e6,0x2e7,0x2ef})
    pattern("house","clinic_poster","Region map",{{0x9c,0x9d},{0xa4,0xa5}},
        {owner="fixtures.lua",wallpaper={0x20,0x28}})
    pattern("player_house","clinic_poster","Region map",{{0x170,0x171},{0x178,0x179}},
        {owner="fixtures.lua",wallpaper={0x9b,0xa3}})
    pattern(cafe,"curtained_window","Curtained window",{{0x2c8,0x2c9},{0x2ca,0x2cb}},
        {owner="fixtures.lua",art={8,9,24,14},wallpaper={0x281,0x289}})
    pattern("building","curtained_window","Curtained window",{{0x21,0x22},{0x29,0x2a}},
        {owner="fixtures.lua",art={8,9,24,14}})
    -- Hang the house window in the empty double bay immediately west
    -- of the descending stair. Supply the original cloth and pane tiles.
    pattern("player_house","curtained_window","Curtained window",{{0x20,0x20},{0x28,0x28}},
        {owner="fixtures.lua",art={8,9,24,14},underlay={{0,0,0x21},{1,0,0x22},{0,1,0x29},{1,1,0x2a}},
        measure=function(g,x,z)
            if g:mid(x+2,z+1)==0x15 and g:mid(x+4,z+2)==7 then return 2,2 end
        end})
    pattern("building","notice","Wall notice",{{0x96},{0xa6}},{owner="fixtures.lua",art={0,12,16,12}})
    stack("sink","Kitchen sink",0x31,0x39,0x32)
    stack("sink","Kitchen sink",0xe0,0xe8,0xe1)
    stack("sink","Kitchen sink",0xe0,0x148,0xe1)
    stack("sink","Kitchen sink",0x140,0x148,0x141)
    stack("hutch","Kitchen cabinet",0x36,0x3e,0x37)
    stack("hutch","Kitchen cabinet",0xb4,0xbc,0xb5)
    stack("hutch","Kitchen cabinet",0xb4,0x11c,0xb5)
    stack("hutch","Kitchen cabinet",0x114,0x11c,0x115)
    stack("tv","Television",0x35,{0x3d,0xba,0x11a})
    stack("shelf","Bookshelf",0x33,0x3b,0x34)
    stack("shelf","Bookshelf",0xe5,0x14d,0xe6)
    stack("shelf","Bookshelf",0x145,0x14d,0x146)
    stack("shelf","Bookshelf",0xb6,0xbe)
    stack("shelf","Bookshelf",0x116,0x11e)
    stack("fridge","Refrigerator",0xb7,0xbf)
    stack("fridge","Refrigerator",0x117,0x11f)
    stack("drawers","Dresser",0x30,0x38)
    stack("drawers","Dresser",0xb3,{0xbb,0x11b})
    stack("wall_plant","Plant pot",0xca,{0xd2,0x132})
    stack("wall_plant","Plant pot",0x12a,0x132)
    -- Burgled house: ransacked storage. The same hutch, dresser and green
    -- case outlines carry pulled drawers and fewer books. Use the rules
    -- directly: the hutch has no wastebasket and the cells are not 0x81.
    local burgled="building__rom_082d4fa4"
    local burgledWall={0x9b,0xa3,0x111}
    pattern(burgled,"ransacked_hutch","Kitchen cabinet",{{0x281,0x282},{0x289,0x28a},{0x291,0x292}},
        {owner="domestic.lua",az=1,wallpaper=burgledWall})
    pattern(burgled,"ransacked_drawers","Dresser",{{0x287},{0x28f},{0x297}},
        {owner="domestic.lua",az=1,wallpaper=burgledWall})
    pattern(burgled,"ransacked_shelf","Bookshelf",{{0x285,0x286},{0x28d,0x28e},{0x295,0x296}},
        {owner="bookshelves.lua",az=1})
    local screen={0x28f,0x28a}
    local desk={owner="domestic.lua",az=1}
    pattern("player_house","desk","Computer desk",{{0x287,0x20},{screen,0x86},{0x297,0x5a}},desk)
    pattern("player_house","desk","Computer desk",{{0x100,0x101},{screen,0x289},{0x290,0x291}},desk)
    for _,id in ipairs({0x4c,0xc8,0x128,0x165,0x172}) do
        local right=id==0x172 and 0x166 or id+1
        domestic("dining_table","Dining table",{{id,right},{id+8,right+8}})
    end
    seats("building","domestic.lua","chair","blue",{0x4b,0xc6,0x126},{0x4e,0xc7,0x127})
    seats("building","domestic.lua","chair","red",{0x16f,0x173},{0x167})
    for _,id in ipairs({0x4f,0x5f,0xfe,0xfd,0x15d,0x15e,0x136,0x103}) do
        domestic("floor_plant","Plant pot",{{id-(id==0x103 and 1 or 8)},{id}},1)
    end

    local ship="general__rom_082d4d94"
    local lab="oak_lab"
    -- One case crosses the wallpaper and the first eight floor rows.
    -- The single-width cases have stepped shoulders against two wall colours.
    local function cabinet(pair,key,label,rows,first,wallpaper)
        local art={0,first,#rows[1]*16,40-first}
        if #rows[1]==1 then art[5]={{0,1,2,14},{1,3,1,15}} end
        -- The glass-fronted version shares the double bookcase outline.
        if key=="glass_cabinet" then art=nil end
        pattern(pair,key,label,rows,{owner="interior.lua",az=1,art=art,wallpaper=wallpaper})
    end
    cabinet("building","storage_cabinet","Storage cabinets",
        {{0x17b,0x17c,0x17d},{0x181,0x181,0x181},{0x182,0x182,0x182}},16,{0x108,0x110,0x111})
    cabinet(lab,"glass_cabinet","Glass cabinet",{{0x2f9,0x2fa},{0x301,0x302},{0x309,0x30a}},11,{0x69,0x71,0x79})
    cabinet("building__rom_082d4f8c","glass_cabinet","Glass cabinet",
        {{0x2ba,0x2bb},{0x2c2,0x2c3},{0x2bc,0x2bd}},11,{0x289,0x291,0x282})
    cabinet("building__rom_082d4ecc","glass_cabinet","Glass cabinet",
        {{0x38a,0x38b},{0x38c,0x38d},{0x38e,0x38f}},11,{0x330,0x338,0x334})
    cabinet(lab,"display_cabinet","Display cabinet",{{0x69},{0x31f},{0x327}},18,{0x69,0x71,0x79})
    cabinet(lab,"display_cabinet","Display cabinet",{{0x108},{0x326},{0x32e}},20,{0x108,0x110,0x111})
    -- Panel controls straddle the lower wall and the floor. Keep the
    -- whole silhouette, including the dark border above the white lid.
    local function panel(pair,head,face,foot,first)
        pattern(pair,"control_panel","Control panel",{{head},{face},{foot}},
            {owner="decor.lua",az=1,beh=0x9e,art={0,first,16,40-first}})
    end
    panel(lab,0x29d,0x2ad,0x2b5,12)
    panel(lab,0x06d,0x2a6,0x2b6,18)
    panel(lab,0x313,0x31b,0x323,12)
    pattern(lab,"lab_console","Laboratory console",{{0x318,0x319},{0x320,0x321},{0x328,0x329}},
        {owner="interior.lua",az=1,art={0,12,32,28,{
            {0,1,0,8},{0,1,13,18},{0,1,24,32},{27,28,0,8},{27,28,24,32}}}})
    pattern(lab,"lab_screen","Laboratory console",{{0x31a},{0x322},{0x32a}},
        {owner="interior.lua",az=1,art={0,13,16,26}})
    panel("building__rom_082d4eb4",0x298,0x2a0,0x2a8,12)
    local power=module("powerplant").pair
    pattern(power,"plant_rubble","Rubble",{{{0x2b5,0x2b6,0x2e2}}},{owner="stonepile.lua",art=module("stonepile").art})
    pattern(power,"power_box","Power box",{{0x2b9},{0x2ba}},{owner="powerplant.lua",az=1,art={2,10,12,14}})
    for _,head in ipairs({0x2e8,0x2eb}) do
        local rows={}
        for i=head,head+24,8 do rows[#rows+1]={i,i+1,i+2} end
        pattern(power,"generator","Power generator",rows,
            {owner="interior.lua",az=1,beh=0x95,art=module("generator").art})
    end
    panel(power,0x28d,0x2ee,0x2f6,18)
    panel(power,0x28d,0x2ef,0x2f7,18)
    panel(power,0x308,0x310,0x318,10)
    local industrial="building__rom_082d4ecc"
    pattern(industrial,"pressure_tank","Pressure tank",{{0x2ad,0x2af,0x289},{0x2b5,0x2b6,0x2b7},{0x2bd,0x2be,0x2bf}},
        {owner="interior.lua",az=2,beh=0x95,art=module("pressure").art})
    panel(industrial,0x289,0x305,0x30d,18)
    panel(industrial,0x289,0x306,0x30e,18)
    panel(industrial,0x2ff,0x307,0x30f,12)
    panel(industrial,0x330,0x37b,0x383,18)
    panel(industrial,0x330,0x37c,0x384,18)
    panel(industrial,0x37d,0x385,0x37e,12)
    local mansion="building__rom_082d4f2c"
    panel(mansion,0x2aa,0x31d,{0x325,0x36c},18)
    panel(mansion,0x2aa,0x31e,{0x326,0x36d},18)
    panel(mansion,0x317,0x31f,{0x327,0x36e},12)
    local function room(pair,key,label,rows,az,ax)
        pattern(pair,key,label,rows,{owner="interior.lua",az=az,ax=ax})
    end
    room("house","house_plant","Plant pot",{{0x2e8},{0x2f0}},1)
    room("house","house_plant","Plant pot",{{{0x2e9,0x2ea}},{0x2f1}},1)
    room("house","house_plant","Plant pot",{{0x2ef},{0x2f7}},1)
    -- Each window has one unobstructed half. Reassemble the two clean
    -- panes for the wall and lift the viewer off both glass and floor.
    local pane={{0,1,0x2b0},{1,1,0x2b1},{0,2,0x2b8},{1,2,0x2b9}}
    local viewer={1,0,14,24,{
        {0,1,2,5},{0,1,9,12},{1,2,1,6},{1,2,8,13},{9,15,1,13},
        {15,16,2,5},{15,16,6,8},{15,16,9,12},{16,18,6,8},{18,19,5,9},
        {19,20,3,11},{20,22,2,12},{22,23,3,11},{23,24,4,10}
    }}
    for _,pair in ipairs({{0x2b0,0x2c1},{0x2c0,0x2b1}}) do
        pattern("house","lookout_window","Lookout window",{{0x2a8,0x2a9},pair,{pair[1]+8,pair[2]+8}},
            {owner="fixtures.lua",underlay=pane,art={0,2,32,28}})
    end
    for _,head in ipairs({0x2c0,0x2c1}) do
        pattern("house","binoculars","Binoculars",{{head},{head+8}},
            {owner="interior.lua",over="lookout_window",art=viewer})
    end
    pattern("house","glass_table","Glass table",{{0x2d6,0x2d7},{0x2de,0x2df}},{owner="decor.lua"})
    seats("house","interior.lua","house_chair","house",{0x2e6},{0x2e7})
    local function counterWidth(g,x,z)
        local w=1
        while g:mid(x+w,z)==0x2a5 do w=w+1 end
        return w
    end
    local function counter(g,x,z)
        local w=counterWidth(g,x,z)
        if g:mid(x+w,z)==0x2a6 then return w+1,1 end
    end
    pattern("house","house_counter","Counter",{{0x2a4}},{owner="interior.lua",measure=counter})
    local function corner(g,x,z)
        local w=counterWidth(g,x,z)
        if g:mid(x+w,z)~=0x296 or g:mid(x,z-1)~=0x2eb or g:mid(x+w,z-1)~=0x28e then return end
        for i=1,w-1 do
            if g:mid(x+i,z-1)~=0x29d then return end
        end
        local h=1
        while g:mid(x+w,z+h)==0x28d do h=h+1 end
        if g:mid(x+w,z+h)==0x295 then return w+1,h+1 end
    end
    pattern("house","corner_counter","Corner counter",{{0x2a4}},{owner="interior.lua",measure=corner})
    -- Both wall-mounted variants start at the painted rear rim. Require
    -- the complete run through its own terminal or the adjoining bar.
    local function wallRun(g,x,z)
        if g:mid(x,z-1)~=0x297 then return end
        local h=1
        while g:mid(x,z+h)==0x28d do h=h+1 end
        return h
    end
    local function wallCounter(g,x,z)
        local h=wallRun(g,x,z)
        if h and g:mid(x,z+h)==0x29c and g:mid(x+1,z+h)==0x29f and g:mid(x+2,z+h)==0x28e
            and counter(g,x,z+h+1)==3 and g:mid(x,z+h+1)==0x2a4 then return 3,h+2 end
    end
    pattern("house","wall_counter","Wall counter",{{0x28d}},{owner="interior.lua",measure=wallCounter})
    local function straightCounter(g,x,z)
        local h=wallRun(g,x,z)
        if h and g:mid(x,z+h)==0x295 then return 1,h+1 end
    end
    pattern("house","straight_counter","Straight counter",{{0x28d}},{owner="interior.lua",measure=straightCounter})
    pattern("house","path_left","Left return counter",{
        {0x294,0x2a6},{0x28d,false},{0x29c,0x293},{0x2a4,0x2a6}},{owner="interior.lua"})
    pattern("house","path_right","Right return counter",{
        {0x2a4,0x296},{false,0x28d},{0x28c,0x29e},{0x2a4,0x2a6}},{owner="interior.lua"})
    room("player_house","bed","Bed",{{0x283,0x284,0x285},{0x28b,0x28c,0x28d},{0x293,0x294,0x295}},1,1)
    -- Recover covered fabric only where intact tiles on both sides agree.
    local function fabric(g,left,top,w,h)
        local clean={}
        for z=0,h-1 do
            for x=1,w-2 do
                local a,b=g:mid(left+x-1,top+z),g:mid(left+x+1,top+z)
                if a==b and a~=g:mid(left+x,top+z) then clean[#clean+1]={x,z,a} end
            end
        end
        return clean
    end
    pattern("player_house","rug","Floor rug",{
        {0x043,0x044,0x035,0x044,0x046},
        {0x053,0x045,0x28e,0x045,0x056},
        {0x053,0x045,0x296,0x045,0x056},
        {0x05b,0x05c,0x05c,0x05c,0x05e}
    },{art={3,3,74,58},underlay=fabric})
    room("player_house","console","Game console",{{0x286},{0x35},{0x28e},{0x296}},1)
    room("player_house","console","Game console",{{0xcf},{0x35},{0x281},{0x282}},1)
    room(ship,"ship_plant","Plant pot",{{0x30b},{0x313}},1)
    room(ship,"ship_plant","Plant pot",{{0x30c},{0x314}},1)
    room(lab,"lab_plant","Plant pot",{{0x293},{0x29b}},1)
    room(lab,"lab_plant","Plant pot",{{0x294},{0x29c}},1)
    room(lab,"research_shelf","Bookshelf",{{0x2fb,0x2fc},{0x73,0x74},{0x7b,0x7c}},1)
    room(lab,"lab_table","Lab table",{{0x2a8,0x2a9,0x2aa},{0x2b0,0x2b1,0x2b2}})
    room(lab,"lab_machine","Lab machine",{{0x2a3,0x2a4},{0x2ab,0x2ac},{0x2b3,0x2b4}},1)

    room(lab,"lab_machine","Lab machine",{{0x2b8,0x2b9},{0x2c0,0x2c1},{0x2dc,0x2dd}},1)

    local sea="building__rom_082d4eb4"
    local function labObject(key,label,rows,az,art)
        pattern(sea,key,label,rows,{owner="seacottage.lua",az=az,art=art})
    end
    -- The two chambers have different pipe sockets but share the same door.
    for _,ends in ipairs({{0x289,0x28b,0x291,0x293},{0x286,0x287,0x28e,0x28f}}) do
        labObject("transporter","Transporter chamber",{{ends[1],0x28a,ends[2]},
            {ends[3],0x292,ends[4]},{0x295,0x296,0x297}},1,
            {6,1,36,47,{{0,1,8,28},{1,3,5,31},{3,6,3,33},{6,20,1,35},
                {38,40,1,35},{40,42,3,33},{42,44,5,31},{44,47,8,28}}})
    end
    labObject("transfer_tube","Transfer tube",{{0x285,0x285,0x285,0x285},
        {0x2b4,0x2b4,0x2b4,0x2b4}},1,
        {-8,8,80,13,{{0,1,0,5},{0,1,75,80},{12,13,0,4},{12,13,76,80}}})
    labObject("packing_box","Taped carton",{{{0x99,0x2b2}}},0,{0,0,16,16})
    labObject("blue_carton","Blue taped carton",{{0x28c}},0,{0,0,16,16})
    labObject("blue_carton_pair","Paired blue taped cartons",{{0x29c},{{0x2a4,0x2af}}},0,{0,0,16,28})
    labObject("loose_plans","Loose plans",{{0x2a9,0x2aa},{0x2ab,0x2ac}},0,
        {0,0,20,22,{{0,10,0,16},{10,12,0,17},{12,14,0,18},{14,16,0,19},
            {16,17,8,20},{17,18,9,20},{18,19,9,18},{19,20,10,16},{20,21,10,14},{21,22,11,13}}})

    local function study(pair,key,label,rows,az,contents)
        local shelf=key=="lab_bookshelf" or key=="office_bookshelf"
        pattern(pair,key,label,rows,{owner=shelf and "bookshelves.lua" or "study.lua",az=az,contents=contents})
    end
    local books={key="tabletop_books",label="Stack of books on table",owner="study.lua"}
    local redBook={key="desk_book",label="Red book",owner="study.lua",art={2,0,12,14,{
        {0,1,6,7},{1,2,5,8},{2,3,4,9},{3,4,3,10},{4,5,2,11},{5,6,1,12},
        {8,9,0,11},{9,10,1,10},{10,11,2,9},{11,12,3,8},{12,13,4,7},{13,14,5,6}}}}
    study(lab,"book_stack","Stack of books",{{0x29f}})
    for _,id in ipairs({0x28d,0x2b0,0x2b3}) do study("building__rom_082d4eb4","book_stack","Stack of books",{{id}}) end
    -- Keep the extra end columns on longer runs with their shelves.
    -- Each column still gets its own fold in the renderer.
    study(lab,"lab_bookshelf","Bookshelf",{{0x6b,0x6c},{0x73,0x74},{0x283,0x284}},1)
    study(lab,"lab_bookshelf","Bookshelf",{
        {0x2ba,0x28b,0x28c,0x28b,0x28c},{0x73,0x73,0x74,0x73,0x74},{0x287,0x283,0x284,0x283,0x284}},1)
    study(lab,"lab_bookshelf","Bookshelf",{
        {0x28b,0x28c,0x28b,0x28c,0x28c},{0x73,0x74,0x73,0x74,0x74},{0x283,0x284,0x283,0x284,0x284}},1)
    study(lab,"lab_bookshelf","Bookshelf",{{0x28b,0x28c},{0x73,0x74},{0x283,0x284}},1)
    -- The same models also appear on other wallpaper and floor sets.
    local function bookcase(pair,key,rows)
        pattern(pair,key,"Bookshelf",rows,{az=1,beh=0x81,owner="bookshelves.lua"})
    end
    bookcase(lab,"bookcase",{{0x6b,0x6c},{0x73,0x74},{0x7b,0x7c}})
    bookcase(ship,"cabin_bookcase",{{0x2fa},{0x302}})
    local museum="building__rom_082d4c2c"
    local function exhibit(key,label,rows,art,az,wall)
        pattern(museum,key,label,rows,{owner="museum.lua",art=art,az=az,wallpaper=wall})
    end
    local base={0x288,0x296,0x289,0x28a}
    exhibit("fossil_case","Fossil case",{{0x283,0x284,0x285,0x286},{0x28b,0x28c,0x28d,0x28e},base},
        {0,8,64,32,{{0,1,1,63}}},1)
    exhibit("meteorite_case","Meteorite case",{{0x2d8,0x2d9,0x2da,0x2db},{0x2d0,0x2d1,0x2d2,0x2d3},
        {0x2e0,0x2e1,0x2e2,0x2e3},base},{0,8,64,48,{{0,1,1,63}}},1)
    for _,head in ipairs({0x2e8,0x2f2}) do
        exhibit("specimen_case","Specimen case",{{head,head+1},{head+2,head+3},{0x2ec,0x2ed}},
            {0,8,32,32,{{0,1,1,31},{30,32,0,5},{30,32,27,32}}},1)
    end
    exhibit("museum_divider","Gallery divider",{{0x29f},{0x293},{0x2a7},{0x2af},{0x2b7}},{0,0,16,78},1)
    exhibit("shuttle","Space shuttle",{{0x290,0x291,0x292},{0x298,0x299,0x29a}},
        {0,0,48,32,{{0,1,2,4},{0,1,14,19},{0,1,23,25},{0,1,44,46},{1,2,1,5},{1,2,14,21},{1,2,22,26},{1,2,43,47},
            {30,32,1,7},{30,32,21,27},{30,32,41,47}}})
    exhibit("amber_stand","Amber stand",{{0x2b0},{0x2df}},{0,8,16,16})
    local paper={0x287,0x28f}
    exhibit("museum_pillar","Gold pillar",{{0x2bd},{0x2c5},{{0x2c6,0x2f8}}},{0,0,16,38},0,paper)
    exhibit("wall_plant","Plant pot",{{0x2a5},{0x2ad},{0x2b5}},nil,0,paper)
    exhibit("museum_window","Gallery window",{{0x2bf},{0x2c7}},{0,6,16,21},0,paper)
    exhibit("museum_sign","Gallery sign",{{0x2cf},{0x2d7}},{1,13,14,10},0,paper)
    exhibit("museum_counter","Admission counter",{{0x297},{0x293},{0x293},{0x293},{0x293},{0x29e},{0x2ac}},
        {0,12,16,100},1)
    exhibit("museum_crossbar","Admission counter",{{0x2a6,0x294},{0x29c,0x2a4}},{0,12,32,20},1)
    exhibit("museum_return","Admission counter",{{0x293},{0x29b}},{0,0,16,32})
    bookcase(museum,"bookcase",{{0x2cd,0x2ce},{0x2d5,0x2d6},{0x2dd,0x2de}})
    bookcase(museum,"green_shelf",{{0x300,0x301},{0x33,0x34},{0x14d,0x14e}})
    bookcase(museum,"blue_shelf",{{0xae},{0xb6},{0x11e}})
    bookcase("building__rom_082d4f14","bookcase",{{0x2a8,0x2a9},{0x2b0,0x2b1},{0x2b8,0x2b9}})
    bookcase("building__rom_082d4f14","green_shelf",{{0x2fa,0x2fb},{0x2fc,0x2fd},{0x2fe,0x2ff}})
    local classroom="building__rom_082d4f5c"
    local notebook={key="notebook",label="Notebook and pencil",owner="study.lua",
        art={2,0,16,8,{{0,1,2,6},{0,1,7,11},{1,2,1,12},{1,2,13,16},{2,7,0,13},{2,7,14,16},{7,8,0,13}}}}
    pattern(classroom,"checked_table","Study table",{{0x291,0x292},{0x299,0x29a}},
        {owner="study.lua",contents={[0x299]=notebook},art={0,13,32,19,{{0,1,1,31},{13,15,1,31},{15,18,1,5},
            {15,18,27,31},{18,19,2,4},{18,19,28,30}}}})
    pattern(classroom,"checked_stand","Side table",{{0x2ac},{0x2ad}},
        {owner="study.lua",art={0,5,16,19,{{0,1,1,15},{13,15,1,15},{15,18,1,5},{15,18,11,15},{18,19,2,4},{18,19,12,14}}}})
    pattern(classroom,"checked_seat","Stool",{{0x288},{0x290}},
        {owner="study.lua",art={1,8,14,11,{{0,1,1,13},{9,10,0,4},{9,10,10,14},{10,11,1,3},{10,11,11,13}}}})
    bookcase(classroom,"low_bookcase",{{0x29b,0x29c},{0x2a3,0x2a4}})
    bookcase("building__rom_082d4f74","green_shelf",{{0x298,0x299},{0x2a0,0x2a1},{0x2a8,0x2a9}})
    bookcase("building__rom_082d4f74","green_shelf",{{0x323,0x324},{0x325,0x326},{0x328,0x329}})
    study(sea,"cottage_desk","Computer desk",{{0x288,0x2a7},{0x2a5,0x2a6},{0x2ad,0x2ae}},1)
    study(lab,"lab_desk","Computer desk",{{0x6d,0x6e},{0x75,0x76},{0x285,0x286}})
    study(lab,"lab_desk","Computer desk",{{0x6d,0x6e},{0x75,0x76},{0x7d,0x7e}})
    study(cafe,"safari_desk","Freestanding computer desk",{{0x2c0,0x2c1},{0x2c4,0x2c5}},1)
    study(lab,"pickup_desk","Display desk",{{0x85,0x86},{0x285,0x286}})
    study(lab,"striped_table","Striped table",{{0x2e0,0x2e1,0x2e2},{0x2e8,0x2e9,0x2ea},{0x2f0,0x2f1,0x2f2}})
    study(lab,"striped_table","Striped table",{{0x2e8,0x311,0x2ea},{0x2e8,0x2e9,0x312},{0x2f0,0x2f1,0x2f2}},
        0,{[0x311]=redBook,[0x312]=books})
    study(lab,"workstation","Computer workstation",{{0x6f,0x8f},{0x77,0x300},{0x7f,0x308}})
    study(lab,"display_desk","Computer desk",{{0x305,0x306,0x307},{0x30d,0x30e,0x30f}},1)
    local office="building__rom_082d4f8c"
    study(office,"office_bookshelf","Bookshelf",{{0x2ed,0x2ee},{0x2f5,0x2f6},{0x2ef,0x2f7}})
    study(office,"wall_sofa","Sofa",{{0x2e5,0x2e6,0x2e6,0x2e7},{0x2e0,0x2e1,0x2e1,0x2e2}})
    study(office,"short_wall_sofa","Short sofa",{{0x2e5,0x2e6,0x2e7},{0x2e0,0x2e1,0x2e2}})
    study(office,"reading_table","Reading table",{
        {0x2c5,0x2c6,0x2c6,0x2c7},{0x2cd,{0x2ce,0x2d6},0x2ce,0x2cf},
        {0x2d5,0x2d6,0x2d6,0x2d7},{0x2dd,0x2de,0x2de,0x2df}},1,{[0x2ce]=books})
    study(office,"office_desk","Computer desk",{
        {{0x295,0x2f3},0x296,0x297},{0x29d,0x29e,0x29f},{0x2a5,0x2a6,0x2a7}},1,{[0x29f]=redBook})
    study("building__rom_082d4c2c","terminal","Computer workstation",{{0x2cc},{0x2d4},{0x2dc}})
    pattern(mansion,"estate_shutter","Roller shutter",{{0x2f8,0x2f9,0x2fa},{{0x300,0x354},{0x301,0x355},{0x302,0x356}}},
        {owner="shutters.lua",art={0,0,48,29,{{0,1,1,47}}}})
    pattern(mansion,"estate_side_shutter","Roller shutter",{{0x350},{0x358},{{0x360,0x362}},{{0x368,0x36a}},{{0x370,0x372}}},
        {owner="shutters.lua",art={5,0,6,73}})
    local flight={}
    for i=0,8 do
        flight[#flight+1]={i*2,i*2+2,37-i*4,40}
        flight[#flight+1]={24+i*2,26+i*2,0,40-i*4}
    end
    flight[#flight+1]={18,24,5,40}
    flight[#flight+1]={42,45,0,5}
    pattern(mansion,"estate_stairs","Mansion staircase",{{false,false,0x374},{0x2d5,0x2d6,0x2d7},
        {{0x2dd,0x32f,0x363},0x2de,0x2df},{{0x2e5,0x337,0x36b},0x2e6,0x2e7}},
        {owner="stairs.lua",az=2,art={8,14,40,45,flight}})
    pattern(mansion,"estate_well","Mansion stairwell",{{0x2d0,0x2d1,0x2d2},{0x2d8,0x2d9,0x2da},{0x2e0,0x2e1,0x2e2}},
        {owner="stairs.lua",az=0,ax=2,art={0,0,40,31,{{0,6,0,39},{6,21,0,32},{21,22,0,38},{22,23,0,39},{29,31,0,39}}}})
    local school=mansion
    local diary={key="diary",label="Open diary",owner="study.lua",art={0,3,15,11,{{0,1,2,13},{1,2,1,14}}}}
    study(club,"club_table","Dining table",{{0x2b7,0x2f9},{0x2a5,0x2a7}},1,{[0x2b7]=diary})
    study(club,"club_table","Dining table",{{0x29d,0x29f},{0x2a5,0x2a7}},1)
    study(club,"club_table","Dining table",{{0x29d,0x29e,0x29f},{0x2a5,0x2a6,0x2a7}},1)
    study(school,"school_table","Study table",{{{0x310,0x375},{0x311,0x376},{0x312,0x377}},{0x318,0x319,0x31a}},1,
        {[0x375]=diary,[0x376]=diary,[0x377]=diary})
    pattern(mansion,"arched_window","Arched window",{{0x378,0x379},{0x380,0x381}},
        {owner="mansion.lua",az=1,art={4,0,24,31,{{0,1,8,16},{1,2,6,18},{2,3,4,20},{3,4,3,21},{4,5,2,22},
            {5,24,1,23},{27,31,6,18}}}})
    pattern(mansion,"switch_statue","Switch statue",{{{0x314,0x316}},{{0x31c,0x32c}}},
        {owner="mansion.lua",az=1,art={0,0,16,31,{{0,1,3,4},{0,1,11,12},{1,2,2,5},{1,2,11,14},{2,4,2,14},
            {4,5,3,13},{5,8,2,13},{8,10,3,13},{10,11,2,14},{11,12,1,15},{14,15,1,15},{30,31,1,15}}}})
    for _,rows in ipairs({{{0x2b5},{0x2bd},{0x2cd}},{{0x2b5},{0x2bd},{0x2c5},{0x2cd}}}) do
        pattern(mansion,"estate_column","Panelled column",rows,{owner="mansion.lua",az=#rows-1,
            art={0,8,16,#rows*16-8,{{24,#rows*16-22,1,15}}}})
    end
    seats(school,"study.lua","school_chair","blue",{0x2f0,0x35a},{0x2f1,0x35b})
    local dining="building__rom_082d4f44"
    local function serving(key,label,art)
        return {key=key,label=label,owner="interior.lua",art=art}
    end
    local meals={
        [0x2bb]=serving("drink_mug","Mug",{4,3,10,10,{{0,1,3,8},{1,2,2,9},{2,4,1,10},{7,8,1,10},{8,10,3,10}}}),
        [0x2c3]=serving("table_meal","Plate of food",{0,3,14,10,{{0,1,4,10},{1,2,2,12},{2,3,1,13},{8,9,1,13},{9,10,3,11}}}),
        [0x2e7]=serving("counter_meal","Plate of food",{1,2,14,13,{{0,1,4,8},{1,2,1,11},{11,12,2,12},{12,13,3,10}}})
    }
    -- Anchor below the servings so each prop retains its own cell.
    for _,row in ipairs({{0x2bb,0x2ba},{0x2b9,0x2c3}}) do
        pattern(dining,"pedestal_table","Pedestal table",{row,{0x2c1,0x2c2}},
            {owner="interior.lua",az=1,contents=meals,art={1,1,30,30,{{0,1,5,25},{1,2,4,26},{2,3,3,27},
                {3,4,2,28},{4,5,1,29},{19,20,1,29},{20,21,2,28},{21,22,3,27},{22,23,4,26},{23,25,5,25},
                {25,28,8,22},{28,29,10,20},{29,30,12,18}}}})
    end
    seats(dining,"interior.lua","dining_chair","blue",{0x2cd,0x2e6},{0x2ce})
    for _,id in ipairs({0x2c9,0x2e5}) do
        pattern(dining,"dining_chair","Chair",{{id}},{owner="interior.lua",back="north",finish="blue"})
    end
    pattern(dining,"serving_counter","Serving counter",{{0x2e0},{0x2e0},{0x2e7},{0x2e0},{0x2e0},{0x2d9}},
        {owner="interior.lua",az=5,contents=meals,art={0,0,16,96}})
    pattern(dining,"counter_return","Counter return",{{0x2e1,0x2e2,0x2e3,0x2e3,0x2e4}},
        {owner="interior.lua",art={0,-3,80,19,{{0,3,16,80},{18,19,1,4},{18,19,76,79}}}})
    pattern(dining,"kitchen_sink","Kitchen sink",{{0x2ca,0x2cb},{0x2d2,0x2d3}},
        {owner="interior.lua",az=1})
    pattern(dining,"kitchen_hutch","Kitchen cabinet",{{0x2be,0x2bf},{0x2c6,0x2c7}},
        {owner="interior.lua",az=1})
    study(dining,"square_table","Dining table",{{0x292,0x293},{0x29a,0x29b}})
    study(cafe,"cafe_table","Dining table",{{0x2cc,0x2cd},{0x2ce,0x2cf}})
    study(cafe,"cafe_table","Dining table",{{0x2eb,0x2ec},{0x2f3,0x2f4}})
    pattern(cafe,"doll_table","Doll table",{{0x2ed,0x2ee},{0x2f5,0x2f6},{0x2ef,0x2f7}},
        {owner="study.lua",art={0,1,32,39,{{0,1,1,31},{34,38,1,5},{34,38,27,31},{38,39,2,4},{38,39,28,30}}}})
    seats(cafe,"study.lua","cafe_chair","red",{0x2df},{0x2e3})
    pattern(cafe,"safari_stool","Buttoned stool",{{{0x291,0x2a0,0x2c2}}},
        {owner="study.lua",art={1,3,14,13,{{0,1,3,11},{1,2,2,12},{2,3,1,13},{9,12,1,13},
            {12,13,2,4},{12,13,10,12}}}})
    pattern(club,"table_stool","Square stool",{{{0x307,0x309,0x322}}},
        {owner="study.lua",art={1,3,14,13,{{0,1,1,13},{12,13,1,4},{12,13,10,13}}}})
    pattern("building__rom_082d4e6c","demo_stool","Game station stool",{{0x2de}},
        {owner="study.lua",art={2,5,12,11,{{0,1,1,11},{10,11,1,3},{10,11,9,11}}}})
    local silph="building__rom_082d4ecc"
    pattern(silph,"card_gate","Card-key gate",{{0x3b0,0x3b1},{0x3b8,0x3b9}},
        {owner="shutters.lua",art={0,4,32,26}})
    pattern(silph,"side_card_gate","Card-key gate",{{0x3c0,0x3c1},{0x3c2,0x3c3},{0x3c4,0x3c5}},
        {owner="shutters.lua",art={12,0,8,40}})
    pattern(silph,"reception_laptop","Counter laptop",{{0x374}},
        {owner="deskcomputers.lua",art={3,0,13,16,{{0,1,11,13},{1,2,10,13},{2,3,9,13},{3,4,8,13},{4,5,7,13},
            {11,12,0,12},{12,13,0,11},{13,14,0,10},{14,15,0,9},{15,16,0,8}}}})
    pattern(silph,"rocket_computer_desk","Computer desk",{{0x2bb,0x2c4},{0x2c3,0x2c4},{0x2c0,0x2c2}},
        {owner="worktops.lua",ax=1,az=1})
    pattern(silph,"rocket_computer_desk","Computer desk",{{0x2bb,0x2ba},{0x3f4,0x2ba},{0x2c0,0x2c2}},
        {owner="worktops.lua",ax=1,az=1})
    study(silph,"sofa","Sofa",{{0x39d,0x39e,0x39f},{0x328,0x329,0x32a}})
    study(silph,"sofa","Sofa",{{0x320,0x321,0x322},{0x328,0x329,0x32a}})
    study(club,"club_sofa","Fan club sofa",{{0x2c2,0x2c3},{0x2ca,0x2cb}})
    for i,side in ipairs({"left","right"}) do
        pattern(club,"club_side_sofa","Fan club sofa",{{0x2bf+i},{0x2c7+i}},{owner="study.lua",back=side})
    end
    study(silph,"conference_table","Conference table",{
        {0x3ad,0x3b6,0x3ae,0x3b6,0x3af},{0x3b5,0x3b6,0x3a8,0x3b6,0x3b7},{0x3bd,0x3be,0x3be,0x3be,0x3bf}})

    local function work(pair,key,label,rows,measure,ax)
        pattern(pair,key,label,rows,{owner="worktops.lua",measure=measure,ax=ax})
    end
    work(ship,"bunk","Bed",{{0x328,0x329,0x32a},{0x330,0x331,0x332}},nil,1)
    work(ship,"bunk","Bed",{{0x308,0x309,0x30a},{0x310,0x311,0x312}},nil,1)
    work(ship,"woven","Woven table",{{0x338,0x339},{0x340,0x341},{0x348,0x349}})
    work(ship,"woven","Woven table",{{0x342,0x343,0x344},{0x34a,0x34b,0x34c}})
    seats(ship,"worktops.lua","side_chair","ship",{0x33c},{0x303,0x334})
    for _,id in ipairs({0x289,0x28a}) do
        pattern(ship,"ship_bin","Wastebasket",{{id}},{owner="domestic.lua"})
    end
    for _,id in ipairs({0x39a,0x39c}) do work(silph,"office_bed","Bed",{{id},{id+8}}) end
    -- This bed owns both margins. The shaded carpet and the blanket
    -- share pixels on both layers of the six-cell stamp.
    work(cafe,"guest_bed","Bed",{{0x2e8,0x2e9,0x2ea},{0x2f0,0x2f1,0x2f2}},nil,1)

    -- Variable runs must end in a real cap. The renderer consumes the
    -- measured dimensions directly, without searching for another edge.
    local function island(g,x,z)
        local h=0
        while g:mid(x+1,z+1+h)==0x2d1 or g:mid(x+1,z+1+h)==0x2d3 do h=h+1 end
        local foot=g:mid(x,z+1+h)
        if h>=1 and h<=8 and (foot==0x2da or foot==0x2d8) then return 2,h+2 end
    end
    pattern(ship,"island","Kitchen island",{{0x2c8,0x2c9}},{owner="worktops.lua",measure=island,
        contents={[0x2d4]={key="island_plates",label="Pair of plates",owner="worktops.lua"}}})
    work(ship,"galley_plate","Plate of food",{{0x2f2}})
    for _,id in ipairs({0x2eb,0x2ea}) do work(ship,"galley_fittings","Galley fittings",{{id}}) end
    local sides={[0x2b8]=true,[0x2bb]=true,[0x2c3]=true,[0x32e]=true}
    local function deskSize(g,x,z,id)
        local w=1
        local trim=id==0x2b0 and 0x2b0 or 0x378
        while g:mid(x+w,z)==trim+1 do w=w+1 end
        local cap=g:mid(x+w,z)
        if not (cap==trim+2 or id==0x3b4 and cap==0x3bc) then return end
        local h=id==0x396 and 1 or 0
        while sides[g:mid(x,z+1+h)] do h=h+1 end
        local foot=g:mid(x,z+1+h)
        if h>=1 and h<=8 and (foot==0x380 or foot==0x2c0 or foot==0x2bc) then return w+1,h+2 end
    end
    for _,id in ipairs({0x2b0,0x378,0x396,0x3b4}) do work(silph,"office_table","Office desk",{{id}},deskSize) end
    local function metalSize(g,x,z,id)
        local w=1
        while g:mid(x+w,z)==id+1 do w=w+1 end
        if g:mid(x+w,z)~=id+2 then return end
        for h=1,4 do
            local c=g:at(x,z+h)
            if not c or c.void then return end
            if c.coll~=7 and c.coll~=255 then
                local foot=c.mid
                if h<2 or (foot~=0x375 and foot~=0x32b and foot~=0x3e8) then return end
                if g:mid(x+w,z+h)==(foot==0x375 and 0x377 or 0x32d) then return w+1,h+1 end
                return
            end
        end
    end
    for _,id in ipairs({0x36d,0x313}) do work(silph,"metal_table","Metal workbench",{{id}},metalSize) end

    -- Burgled house: fallen furniture and floor debris. The secondary set
    -- repaints the dining set, a plant and loose contents on the floor.
    -- The paper and cloth share the book's row, so they take the cloth
    -- cell as an underlay anchor beside the book.
    do
        local house="building__rom_082d4fa4"
        local function debris(key,label,rows,options)
            options.owner="burglary.lua"
            pattern(house,key,label,rows,options)
        end
        debris("broken_table","Dining table",{{0x128,0x129},{0x2b0,0x131},{0x2b8,0x134}},{art={0,1,32,35}})
        debris("chair","Chair",{{0x29a}},{back="left",finish="blue"})
        debris("chair","Chair",{{0x2a3}},{back="right",finish="blue"})
        debris("rotated_chair","Chair",{{0x2a2}},{back="left",finish="blue",art={3,-3,13,19}})
        debris("rotated_chair","Chair",{{0x29b}},{back="right",finish="blue",art={1,0,15,20}})
        debris("fallen_book","Red book",{{0x29d}},{art={2,-8,12,15,{{0,1,6,7},{1,2,5,8},{2,3,4,9},
            {3,4,3,10},{4,5,2,11},{5,6,1,12},{9,10,0,11},{10,11,1,10},{11,12,2,8},
            {12,13,3,8},{13,14,4,7},{14,15,5,6}}}})
        debris("loose_papers","Loose paper and cloth",{{0x29d,0x29e}},{ax=1,underlay={},art={10,3,17,7,{
            {0,7,0,6},{1,2,9,14},{2,3,8,15},{3,4,7,16},{4,5,8,17},
            {5,6,9,13},{5,6,14,16},{6,7,10,12}}}})
        debris("green_book","Green book",{{0x2a6}},{art={2,-8,12,15,{{0,1,5,6},{1,2,4,7},{2,3,3,8},
            {3,4,2,9},{4,5,1,10},{5,6,0,11},{9,10,1,12},{10,11,2,11},{11,12,3,10},
            {12,13,4,9},{13,14,5,8},{14,15,6,7}}}})
        debris("toppled_plant","Plant pot",{{0x2ac,0x2ad},{0x2ae,0x2af}},{art={3,11,29,17,{
            {0,1,4,6},{0,1,10,11},{0,1,19,26},{1,2,4,7},{1,2,9,12},{1,2,18,27},
            {2,3,4,12},{3,4,4,14},{2,4,17,28},{4,5,2,15},{4,5,17,29},{5,8,2,29},
            {8,9,2,17},{8,9,19,28},{9,10,1,16},{9,10,17,26},{10,11,0,24},{11,12,1,22},
            {12,13,3,20},{13,14,3,18},{14,15,2,16},{15,16,3,14},{16,17,6,12}}}})
    end
end
