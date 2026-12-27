-- Signature matching needs neither a ROM nor the host.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Rules=import("crystal_rules")
local function grid(tileset,w,h)
    local g={world={maps={}},tileset=tileset,w=w,h=h,cells={},refs={},reads=0}
    function g:inBounds(x,z) return x>=0 and x<self.w and z>=0 and z<self.h end
    function g:cell(x,z) if self:inBounds(x,z) then return self.cells[z*w+x] end end
    function g:warp(x,z) return self:cell(x,z).warp end
    function g:sample(id,x,z)
        self.reads=self.reads+1
        return self.refs[id][z*100+x]
    end
    function g:add(id,x,z,signature,other)
        self.world.maps[id]={tileset=other or tileset}
        self.refs[id]=self.refs[id] or {}
        self.refs[id][z*100+x]=signature
    end
    function g:paint(x,z,signature)
        self.cells[z*w+x]={x=x,z=z,signature=signature,coll=tonumber(signature:match("%d+$"))}
    end
    return g
end

local chair="1,2,3,4,0"
local tableTop="5,6,7,8,7"
local g=grid("TILESET_HOUSE",7,3)
local house="PLAYERS_NEIGHBORS_HOUSE"
g:add(house,2,3,chair)
g:add(house,3,3,chair)
g:add(house,3,4,tableTop)
g:add(house,4,3,tableTop)
g:add(house,4,4,tableTop)
g:add("ELMS_LAB",4,0,tableTop,"TILESET_LAB")
for _,x in ipairs({0,2,6}) do
    g:paint(x,0,chair)
    g:paint(x,1,tableTop)
    if x<6 then g:paint(x+1,0,tableTop) g:paint(x+1,1,tableTop) end
end
g:paint(4,2,"1,2,3,4,7")
local r=Rules.match(g)
assert(#r==3 and r[1].key=="house_table" and r[2].x==2 and r[3].key=="house_chair")
assert(r[1].art.w==32 and r[1].art.h==31 and r[1].art.spans and r[1].map==house)
assert(r[3].builder=="catalogue_house.stool" and not r[3].building and r[3].x==6)
local reads=g.reads
g:paint(1,1,chair)
assert(#Rules.match(g)==4 and reads==g.reads,"cache accidentally captured placements")
g:add(house,2,3,"0,0,0,0,7")
assert(#Rules.match(g)==4)
Rules.clearCache()
assert(#Rules.match(g)==1 and g.reads>reads)
g.tileset="TILESET_LAB"
local lab=Rules.match(g)
assert(#lab>0)
for _,o in ipairs(lab) do assert(o.key=="lab_window") end

-- Adjacent identical entrances should claim an entire facade once.
local town=grid("TILESET_JOHTO",8,2)
local door="9,9,9,9,113"
for z=0,1 do
    for x=0,3 do
        local sig=z==1 and (x==1 or x==2) and door or tableTop
        town:add("NEW_BARK_TOWN",2+x,10+z,sig)
        town:paint(x,z,sig)
        town:paint(4+x,z,sig)
    end
end
assert(#Rules.match(town)==0)
town:cell(0,0).warp={index=1,def={}}
assert(#Rules.match(town)==0,"a non-door warp admitted the facade")
for _,x in ipairs({1,2,6}) do town:cell(x,1).warp={index=x,def={}} end
local buildings=Rules.match(town)
assert(#buildings==2 and buildings[1].building and buildings[2].x==4)
assert(buildings[1].key=="johto_cottage" and buildings[1].builder=="crystal.building")
town:paint(0,0,"0,0,0,0,7")
assert(#Rules.match(town)==1)
-- Both port passages use the underground plant, including the floor
-- below its pot. A canopy alone or a different collision must not match.
local passage=grid("TILESET_UNDERGROUND",3,2)
local crown,pot="30,31,46,47,7","62,63,16,16,7"
passage:add("TEAM_ROCKET_BASE_B1F",13,12,crown)
passage:add("TEAM_ROCKET_BASE_B1F",13,13,pot)
for x=0,2 do
    passage:paint(x,0,crown)
    passage:paint(x,1,x==2 and "62,63,16,16,0" or pot)
end
local plants=Rules.match(passage)
assert(#plants==2 and plants[1].key=="rocket_plant" and plants[2].x==1)
assert(plants[1].h==2 and plants[1].art.h==24 and plants[1].builder=="venue.rocket_plant")
passage:paint(1,1,chair)
assert(#Rules.match(passage)==1)

-- The B1F event is on an ordinary solid cell, not a COLL_PC. Only the
-- exact four-cell desk, including its half-row of wall, should be lifted.
local base=grid("TILESET_UNDERGROUND",2,2)
for i,sig in ipairs({"4,4,64,65,7","4,4,78,79,7","80,93,38,39,7","94,95,54,55,7"}) do
    local x,z=(i-1)%2,math.floor((i-1)/2)
    base:add("TEAM_ROCKET_BASE_B1F",18+x,10+z,sig)
    base:paint(x,z,sig)
end
local pc=assert(Rules.match(base)[1])
assert(pc.builder=="venue.rocket_pc_desk" and pc.art.y==8 and pc.art.h==23 and pc.art.w==32)
base:paint(1,1,"94,95,54,55,0")
assert(#Rules.match(base)==0,"walkable replacement still owns the computer")

-- A matching chair on a walkable cell has a smaller cutout than the cell.
local facility=grid("TILESET_FACILITY",1,1)
facility:add("SILPH_CO_1F",11,4,chair)
facility:paint(0,0,chair)
local seat=assert(Rules.match(facility)[1])
assert(seat.key=="office_chair" and seat.art.x==2 and seat.art.y==2 and seat.art.w==12 and seat.art.h==12)

local empty=grid("TILESET_MISSING",2,2)
empty.world.maps.EMPTY={objects={{sprite="SPRITE_POKE_BALL",x=0,y=0}}}
assert(#Rules.match(empty)==0)
print("Crystal signatures, cache, overlap order, facade doors and event exclusion passed")
