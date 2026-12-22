return function(pattern)
    local condo,store="building__rom_082d4f8c","building__rom_082d4e6c"
    local function add(pair,key,label,rows,art,options)
        local opt=options or {}
        opt.owner,opt.art="roofobjects.lua",art
        pattern(pair,key,label,rows,opt)
    end
    local roof={0x325,0x326,0x326,0x327}
    add(condo,"condo_cabin","Rooftop room",{
        {0x31d,0x31e,0x31e,0x31f},roof,roof,roof,roof,
        {0x330,0x331,0x332,0x333},{0x338,0x339,0x33a,0x33b}
    },{0,0,64,111})
    for _,id in ipairs({0x340,0x342}) do
        add(condo,"roof_planter","Blue planter",{{id,id+1},{id+8,id+9}},
            {2,8,28,23,{{0,1,7,10},{0,1,18,21},{1,2,1,27},{21,22,1,27},{22,23,3,9},{22,23,19,25}}})
    end
    add(condo,"roof_barrier","Slatted barrier",{{0x33c,0x33e,0x33d,0x33e,0x33d,0x33e}},{0,0,96,15})
    add(store,"roof_vending","Drinks machine",{{0x325},{0x32d}},{0,0,16,32})
    add(store,"roof_bin","Wastebasket",{{0x363}})
    add(store,"store_cabin","Rooftop stair house",{
        {0x32e,0x32f,0x32f,0x32f,0x34f},{0x336,0x337,0x337,0x337,0x33f},
        {0x33d,0x33c,0x33e,0x336,0x33f},{0x345,0x344,0x346,0x336,0x33f},
        {false,false,0x34d,0x336,0x33f},{false,false,0x355,0x336,0x33f},
        {false,false,0x34e,0x336,0x33f},{false,false,0x356,0x33d,0x347}
    },{0,8,80,128,{{56,64,48,80},{64,80,40,80},{80,112,32,80},{112,128,48,80}}})
    add(store,"patio_mat","Patio rug",{
        {0x32a,0x32b,0x32b,0x32c},{0x334,0x34b,0x34c,0x335},
        {0x334,0x353,0x354,0x335},{0x332,0x35b,0x35c,0x333}
    },{0,8,64,56},{underlay={}})
    add(store,"patio_table","Patio table",{{0x34b,0x34c},{0x353,0x354},{0x35b,0x35c}},
        {0,0,32,36,{{0,1,4,28},{1,2,3,29},{2,3,2,30},{3,4,1,31},{28,29,1,31},
            {29,30,2,30},{30,31,3,29},{31,32,5,8},{31,32,9,23},{31,32,24,27},
            {32,33,9,23},{33,34,10,22},{34,35,11,21},{35,36,13,19}}},
        {over="patio_mat"})
    for i,side in ipairs({"left","right"}) do
        -- The dark edge of the rug continues straight down behind the
        -- backrest. Follow the stepped seat outline away from that edge.
        local chair={{0,1,0,3},{1,3,0,4},{3,4,0,5},{4,5,0,13},
            {9,11,1,14},{11,12,2,14},{12,13,3,14},{13,14,4,14},
            {14,15,5,7},{14,15,11,13}}
        if side=="right" then
            for _,span in ipairs(chair) do span[3],span[4]=14-span[4],14-span[3] end
        end
        add(store,"patio_chair","Patio chair",{{0x333+i}},
            {i==1 and 0 or 2,1,14,15,chair},{over="patio_mat",back=side,finish="mint"})
    end
end
