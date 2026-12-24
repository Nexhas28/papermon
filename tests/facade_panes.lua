-- Find windows in painted facades without a host or imported tiles.
local loadArt=assert(loadfile("mods/papermon/art.lua"))
local slots={slotFor=function(_,id) return id end}
setfenv(loadArt,setmetatable({require=function() return slots end},{__index=_G}))
local Art=loadArt()
local LIGHT,DARK,WHITE,WALL=0x9cd6ff,0x73bdf7,0xffffff,0xc08040

-- One roof row stands over one facade row, two tiles wide. The 8 x 6 patch
-- covers the last four columns of tile 2 and the first four of tile 3.
-- The first `blue` columns use the two inks and any others are white.
-- Results are cached by tileset, so each facade needs a fresh one.
local function panes(upper,lower,blue)
    local sheet={cols=4,imageData={getPixel=function(_,x,y)
        local ink=WALL
        if x>=44 and x<52 and y>=4 and y<10 then ink=x>=44+blue and WHITE or y<7 and upper or lower end
        return math.floor(ink/65536)/255,math.floor(ink/256)%256/255,ink%256/255,1
    end}}
    local g={sources={town=sheet}}
    function g:at(x,z) return {pair="town",mid=z*2+x} end
    return assert(Art.panes(g,{x=0,z=0,w=2,d=2,split=16}))
end

local found=panes(LIGHT,DARK,8)
assert(#found==1,"a window across a tile seam must stay in one piece")
assert(table.concat(found[1],",")=="12,20,8,6","the window must keep its painted outline")
assert(#panes(LIGHT,LIGHT,8)==0,"a single shade of blue is not glass")
assert(#panes(LIGHT,DARK,2)==0,"a white sign with a small blue mark is not glass")
print("Verified facade windows across tile seams, flat blue panels and white signs")
