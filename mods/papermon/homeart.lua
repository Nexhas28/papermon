-- Crop coordinates are relative to the painted footprint. Wall pots reuse
-- the floor pot silhouette eight pixels lower, including on patterned walls.
local pot={{22,25,4,12},{25,26,5,11},{26,27,6,10}}
local plant={
    {0,1,7,9},{1,2,6,10},{2,6,2,14},{6,7,1,15},
    {9,11,2,14},{11,14,1,15},{14,15,4,12},{15,16,5,11},
    {16,17,4,12},{17,22,3,13},unpack(pot)
}
local fern={
    {0,1,10,12},{1,2,9,12},{2,3,1,3},{2,3,8,12},{3,4,1,5},{3,4,8,12},
    {4,5,2,6},{4,5,7,15},{5,6,2,15},{6,7,3,14},{7,9,0,15},{9,10,1,14},
    {10,12,1,13},{12,13,2,14},{13,14,3,15},{14,15,1,16},{15,16,0,15},
    {16,17,0,13},{17,18,4,12},{18,22,3,13},unpack(pot)
}
-- The foreground layer also carries the cast shadow. Stop at the dark
-- outline, including the feet and the bottom of the separate wastebasket.
local cabinetFeet={{27,28,0,3},{27,28,20,23}}
local function basin(y,tap)
    return {0,y,32,23,{{0,2,9,13},{2,3,7,tap},{3,4,1,31},{18,23,1,31}}}
end
local fixtures={
    plant_pot={0,4,16,27,plant},
    wall_plant={0,12,16,27,plant},
    clinic_plant={0,12,16,27,plant},
    mart_plant={0,4,16,27,plant},
    club_plant={0,4,16,27,plant},
    fern={0,4,16,27,fern},
    tv={0,13,16,26,{{0,1,3,13},{1,2,2,14},{25,26,1,15}}},
    fridge={1,13,15,27,{{0,1,1,14},{26,27,1,15}}},
    drawers={0,18,16,22,{{0,1,0,4},{0,1,12,16},{21,22,0,4},{21,22,12,16}}},
    sink=basin(16,15),
    kitchen_sink=basin(8,14),
    kitchen_hutch={1,4,23,28,cabinetFeet},
    hutch={1,12,30,28,{{0,15,0,23},{13,14,25,28},{14,15,24,29},
        {25,27,0,23},{25,26,24,29},{26,27,25,28},unpack(cabinetFeet)}},
    -- Burgled house: pulled drawers drop two rows; the hutch has no bin.
    ransacked_hutch={1,12,23,30,{{27,28,4,10},{28,29,6,10},{29,30,8,10},unpack(cabinetFeet)}},
    ransacked_drawers={0,18,16,24,"ink"}
}

local square={{27,29,1,29},{29,30,1,5},{29,30,25,29},{30,31,2,4},{30,31,26,28}}
local checked={{0,1,1,29},unpack(square)}
local plain={{0,1,1,29},{26,27,1,29},{27,28,1,7},{27,28,23,29},
    {28,30,2,6},{28,30,24,28},{30,31,3,5},{30,31,25,27}}

return function(obj)
    local key,id=obj.key,obj.mid
    if key=="ship_bin" then
        if id==0x289 then
            return {1,1,14,14,{{0,1,4,10},{1,2,2,12},{2,3,1,13},{7,9,1,13},{9,12,2,12},
                {12,13,3,11},{13,14,5,9}}}
        end
        return {3,1,10,14,{{0,1,3,7},{1,3,1,9},{11,13,1,9},{13,14,3,7}}}
    elseif obj.root=="wastebasket" then
        return {8,key=="roof_bin" and 1 or 9,7,14,{{0,1,2,5},{1,2,1,6},{12,13,1,6},{13,14,2,5}}}
    end
    if key=="dining_table" then
        return {1,1,30,31,id==0x4c and checked or plain}
    elseif key=="square_table" or key=="cafe_table" then
        return {1,1,30,31,square}
    end
    return fixtures[key]
end
