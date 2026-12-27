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

function Ruins.carve(m,x,z)
    -- Recessed crown, upright carving and projecting plinth. Each band
    -- takes consecutive source rows from the same two-cell relief.
    local function band(a,b,y,h,v,d,shade)
        m:quad({x,y,z+a},{x+1,y,z+a},{x+1,h,z+b},{x,h,z+b},x,z+v,1,d,shade)
        for i=0,1 do
            local edge=x+i
            local p,q=a,b
            local top,bottom=y,h
            if i==1 then p,q,top,bottom=b,a,h,y end
            local u=x+i*.75
            m:tri({edge,top,z+p},{edge,bottom,z+q},{edge,0,z+q},u,z+v,u+.25,z+v,u+.25,z+v+d,.8)
            m:tri({edge,top,z+p},{edge,0,z+q},{edge,0,z+p},u,z+v,u+.25,z+v+d,u,z+v+d,.8)
        end
    end
    band(0,1.75,0,1.5,0,.375,1)
    band(1.75,1.875,1.5,.25,.375,1.25,.98)
    band(1.875,2,.25,.25,1.625,.125,1)
    band(2,2,.25,0,1.75,.25,.85)
end
return Ruins
