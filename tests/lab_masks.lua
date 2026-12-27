-- Independently traced from the native room. Omit the floor, shadows and
-- event objects. Local columns and rows start at zero and end exclusively.
local masks={
    {"bed",0,16,32,32}, {"computer",32,16,32,22}, {"shelves",96,0,64,32},
    {"counter",96,48,48,22}, {"bin",144,48,16,16}, {"desk",32,67,32,29},
    {"shelves",0,96,64,32}, {"shelves",96,96,64,32}
}
local binWidth={0,3,7,9,11,11,11,11,11,11,11,9,9,7,3,0}
function masks.pixel(crop,x,y)
    local name,w=crop[1],crop[4]
    if x<0 or y<0 or x>=w or y>=crop[5] then return false end
    if name=="bed" then
        local inset=y==31 and 4 or y>=29 and 3 or 0
        return x>=inset and x<w-inset
    elseif name=="computer" or name=="counter" then
        if y<19 then return true end
        return x>=1 and x<w-1 and (y<21 or x<7 or x>=w-7)
    elseif name=="desk" then
        if y==0 then return x>=19 and x<29 end
        if y<9 then return x>=18 and x<30 end
        local inset=y==9 and 2 or (y==10 or y>=26) and 1 or 0
        return x>=inset and x<w-inset
    elseif name=="bin" then
        return 2*math.abs(x-7)<binWidth[y+1]
    end
    return name=="shelves"
end
return masks
