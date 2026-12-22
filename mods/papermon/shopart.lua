-- Native pixel bounds relative to the painted footprint, independent of
-- the model's anchor. Each optional span is [top,bottom) × [left,right).
-- Keep the dark soles, not the strip of floor shadow between them.
local function onFeet(top,w,h,inset,mask)
    mask=mask or {}
    mask[#mask+1]={h-1,h,inset,inset+3}
    mask[#mask+1]={h-1,h,w-inset-3,w-inset}
    return {0,top,w,h,mask}
end
local function shelves(top)
    return {0,top,48,26,{{0,1,1,23},{0,1,25,47},{25,26,0,4},{25,26,22,26},{25,26,44,48}}}
end
local function display(top,w)
    return onFeet(top,w,20,2,{{0,1,1,w-1}})
end
local function rack(right)
    local spans={}
    for row=0,6 do
        local left=row==0 and 11 or row<3 and 10 or 7-row
        local edge=row==0 and 15 or 16
        spans[#spans+1]={row,row+1,right and 16-edge or left,right and 16-left or edge}
    end
    return onFeet(10,16,52,0,spans)
end
local console={{0,1,3,13},{1,2,2,14},{2,5,3,13},{5,6,2,14},{6,7,1,15},{30,31,1,15},{31,32,2,14}}
local stool={1,0,14,15,{{0,1,1,13}}}
-- The department store has two lengths of the same L-shaped counter.
local function storeTill(h)
    return {-32,11,48,h,{
        {0,1,37,43},{1,2,35,45},{2,3,34,46},{3,5,33,47},{5,h-21,32,48},
        {h-21,h-20,5,48},{h-20,h-19,3,48},{h-19,h-18,2,48},{h-18,h-17,1,48},
        {h-3,h-2,1,47},{h-2,h-1,2,46},{h-1,h,5,43}
    }}
end
local longTill=storeTill(85)
local function island(width)
    return {0,11,width,69,{
        {0,1,5,width-5},{1,2,3,width-3},{2,3,2,width-2},{3,5,1,width-1},
        {21,48,0,16},{21,48,width-16,width},
        {65,66,1,width-1},{66,67,2,width-2},{67,68,3,width-3},{68,69,5,width-5}
    }}
end
local fullPartition={1,8,15,54,{{52,53,1,14},{53,54,2,13}}}
-- The lit screen moves from the foreground to the base layer. Both
-- terminals keep the same outer silhouette throughout the power cycle.
local terminal={0,8,16,32,{
    {0,1,4,12},{1,2,3,13},{2,3,2,14},{3,4,1,15},{30,31,1,15},{31,32,2,14}
}}
local crops={
    mart_window={0,8,16,22},
    mart_poster={1,10,14,14},
    mart_shelves=shelves(14),
    mart_till=onFeet(-9,16,57,1),
    mart_box={0,0,16,12},
    mart_order=display(-4,48),
    mart_case=display(-4,48),
    mart_short_case=display(12,32),
    mart_left=rack(false),
    mart_right=rack(true),
    shop_till=onFeet(3,16,45,1,{{0,1,0,7},{1,2,0,8},{2,3,0,9},{3,4,0,10},{4,5,0,13}}),
    shop_shelf={0,3,32,29,{{0,1,1,31},{27,28,1,31},{28,29,2,4},{28,29,28,30}}},
    shop_table={0,13,32,19,{{0,1,1,31},{13,15,1,31},{15,18,1,5},{15,18,27,31},{18,19,2,4},{18,19,28,30}}},
    record_desk={0,3,64,45,{{0,1,3,61},{1,2,2,62},{2,3,1,63},{19,26,0,10},
        {19,22,54,64},{22,23,52,64},{23,24,50,64},{24,26,49,64},
        {41,42,1,63},{42,43,2,62},{43,44,3,61},{44,45,4,60}}},
    trade_machine={0,0,32,48,"extend"},
    trade_chair={0,3,16,18,"ink"},
    pay_phone={0,8,16,32,{{0,1,4,13},{1,2,3,14},{2,4,2,15},{4,10,1,15},{30,31,1,15},{31,32,2,6},{31,32,10,14}}},
    service_island=island(112),
    sales_island=island(80),
    sales_counter={0,11,128,53,{
        {0,1,5,123},{1,2,3,125},{2,3,2,126},{3,5,1,127},
        {13,18,1,128},{18,19,2,128},{19,20,3,128},{20,21,5,128},
        {21,45,112,128},{45,50,113,127},{50,51,114,126},{51,52,115,125},{52,53,117,123}
    }},
    store_bench_left={0,0,16,40,{{0,1,1,4},{1,4,0,5},{4,5,0,14},{5,6,0,15}}},
    store_bench_right={0,0,16,40,{{0,1,12,15},{1,4,11,16},{4,5,2,16},{5,6,1,16}}},
    store_left=rack(false),
    store_right=rack(true),
    store_long_case={0,12,16,36,{{0,1,1,15},{35,36,11,14}}},
    store_case=display(12,48),
    store_shelves=shelves(6),
    store_till=storeTill(69),

    healing_unit={0,0,32,28,{{0,1,9,23},{1,2,8,24},{2,4,7,25},{4,5,5,27},{5,6,3,29},{6,7,2,30},{7,9,1,31}}},
    healing_monitor={3,9,24,15,{{0,1,1,23},{14,15,1,23}}},
    -- Include both returns and the medical terminal behind the counter.
    reception={0,-24,112,39,{
        {0,1,1,15},{0,1,86,94},{0,1,97,111},
        {1,20,0,16},{1,5,85,95},{1,20,96,112},
        {5,16,80,96},{16,17,81,96},{17,20,80,96},
        {31,36,1,111},{36,37,2,110},{37,38,3,109},{38,39,4,108}
    }},
    clinic_pc=terminal,
    club_pc=terminal,
    clinic_poster={4,12,23,12},
    clinic_stool=stool,
    clinic_stool_alt=stool,
    clinic_table={1,1,30,30,{
        {0,1,4,26},{1,2,3,27},{2,3,2,28},{3,4,1,29},
        {24,28,1,29},{28,29,1,5},{28,29,25,29},{29,30,2,4},{29,30,26,28}
    }},
    escalator_up={0,0,32,40,{
        {0,1,0,2},{1,2,0,4},{2,3,0,6},{3,4,0,8},{4,5,0,10},{5,6,0,12},
        {6,7,0,14},{7,8,0,16},{8,9,0,28},{9,10,0,30},{10,11,0,31}
    }},
    escalator_down={0,8,32,32,{
        {0,1,14,28},{1,2,12,30},{2,3,10,31},{3,4,8,31},{4,5,6,32},{5,6,4,32},{6,7,2,32}
    }},
    network_machine={0,0,96,80,{
        {0,1,9,87},{1,8,8,88},{8,9,6,90},{9,10,4,92},{10,11,2,94},
        {71,72,1,95},{72,73,2,94},{73,74,3,93},{74,75,4,92},{75,76,5,91},
        {76,77,6,90},{77,78,7,89},{78,79,8,88},{79,80,9,87}
    }},
    club_door={0,11,16,20},
    club_partition={1,8,15,32},
    club_desk={0,-4,47,19,{{18,19,0,46}}},
    club_return={0,12,16,19,{{0,1,0,15},{13,18,0,15},{18,19,0,14}}},
    club_terminal={-16,-29,64,49,{
        {0,1,54,58},{1,10,53,59},{10,20,49,63},{20,25,48,64},
        {25,26,17,64},{26,40,16,64},{29,30,0,14},{30,40,0,15},
        {40,43,17,48},{43,44,18,48},{40,48,50,62},{48,49,51,61}
    }},
    clinic_gate={11,9,26,22},
    gate_left={0,16,16,32,console},
    gate_right={0,16,16,32,console},
    gate_counter={-16,12,32,68,{{0,1,0,29},{1,2,0,30},{2,3,0,31},{16,48,16,32},{66,67,0,30},{67,68,0,29}}},

    -- Exclude the painted drop shadows and the wallpaper between tubes.
    shop_frame={0,20,14,8,{{0,1,3,5},{1,2,2,5},{2,3,2,10},{3,4,1,11},{4,5,1,12},
        {5,6,0,3},{5,6,10,13},{6,7,0,3},{6,7,11,14},{7,8,0,2},{7,8,12,13}}},
    shop_handlebar={1,18,14,5,{{0,1,1,4},{0,1,10,13},{1,2,0,5},{1,2,9,14},{2,3,1,13},{3,4,4,10},{4,5,5,9}}},
    wall_phone={2,10,12,12,{{0,1,2,11},{1,2,1,12},{11,12,1,11}}},
    painting={5,9,22,14}
}
return function(obj,g)
    if obj.key=="arcade_cabinet" then
        local function span(a,b,c)
            if obj.back=="left" then return {a,b,c,16} end
            return {a,b,0,16-c}
        end
        return {0,-14,16,23,{span(0,2,8),span(2,4,7),span(4,6,6),span(6,8,5),span(8,10,2),span(10,11,1)}}
    elseif obj.key=="arcade_stool" then
        local back=obj.back=="left" and 0 or 8
        return {2,0,12,16,{{0,1,back+1,back+3},{1,3,back,back+4},{11,12,1,11},{12,14,2,10},{14,15,3,9},{15,16,4,8}}}
    end
    if obj.key=="glass_table" then return crops.clinic_table end
    if obj.root=="recorder_machine" then return {0,0,16,32,"ink"} end
    if obj.key=="store_till" and g:mid(obj.x,obj.z+2)==0x2dd then return longTill end
    -- One partition disappears behind a PC. Only extend the other one.
    if obj.key=="club_partition" and g:mid(obj.x,obj.z+2)==0x2e7 then return fullPartition end
    return crops[obj.key]
end
