local Ruins={}
-- The twin guardians are two cells tall. Require both halves before
-- lifting the carving as one, since a puzzle script can change the wall.
function Ruins.statue(c,below)
    if not below then return false end
    local a,b=c.tiles,below.tiles
    return a[1]==14 and a[2]==15 and a[3]==30 and a[4]==31
       and b[1]==46 and b[2]==47 and b[3]==62 and b[4]==63
end

function Ruins.height(_,c)
    local tile=c.tiles[1]
    if tile==1 then return 0 end -- uncarved void beyond the chamber
    if tile==6 then return 11/16 end -- inscribed lintel
    if tile==8 then return 12/16 end -- corner pier
    if tile==80 then return 5/16 end -- stone plinth
    return 8/16
end

-- A puzzle edit may leave only one half or replace the lintel above it.
function Ruins.panel(c,east)
    local a,b=c.tiles,east and east.tiles
    if a[1]~=6 or a[2]~=6 then return end
    if a[3]==35 and a[4]==75 then return "script" end
    if a[3]==71 and a[4]==72 and b and b[1]==6 and b[2]==6 and b[3]==73 and b[4]==74 then return "plaques" end
end
return Ruins
