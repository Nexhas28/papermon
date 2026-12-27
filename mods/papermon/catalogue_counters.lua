-- Remaining Gen 2 Crystal indoor counters (Batch C): Gate, Facility, Radio Tower,
-- Department Store / Mart, Game Corner, Traditional House, Bike Shop, House & PokeCom.
-- Every model keeps the native pixel scale, closed manifold shells and exact 1x match.
local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel

local function crop(x,y,w,h,bands)
    if not bands then return {x,y,w,h} end
    local spans={}
    for _,band in ipairs(bands) do
        assert(#band>=4 and #band%2==0)
        for i=3,#band,2 do
            spans[#spans+1]={band[1],band[2],band[i],band[i+1]}
        end
    end
    return {x,y,w,h,spans}
end

local B={}
local C={}

-- Continuous multi-bay scalloped front matching catalogue_public's curved green gate
-- counters, emitted as one strictly simple genus-0 closed manifold solid.
local function scallopFront(g,count,d)
    local r=g.rows-16-d
    local ink,mid,dark=pixel(4,r),pixel(12,r+5),pixel(1,r+8)
    local cusp=2.95
    local function course(y)
        local pts={g:point(0,y,d+3)}
        for k=1,count do pts[#pts+1]=g:point(k*16,y,d+3) end
        pts[#pts+1]=g:point(count*16,y,d+cusp)
        for k=count-1,0,-1 do
            local x=k*16
            local function pt(u,v) return g:point(x+u,y,d+v) end
            pts[#pts+1]=pt(15,2.1)
            pts[#pts+1]=pt(14,1.31)
            pts[#pts+1]=pt(12.32,.68)
            pts[#pts+1]=pt(12,.32)
            pts[#pts+1]=pt(4,.32)
            pts[#pts+1]=pt(3.68,.68)
            pts[#pts+1]=pt(2,1.31)
            pts[#pts+1]=pt(1,2.1)
            pts[#pts+1]=pt(0,cusp)
        end
        return pts
    end
    local top,sole=course(8),course(0)
    local sides={}
    for _=1,count do sides[#sides+1]=mid end
    sides[#sides+1]=mid
    for k=count-1,0,-1 do
        local x=k*16
        local a,b,c,e={x,r+5,16,8},{x+1,r+5,14,9},{x+2,r+5,12,10},{x+4,r+5,8,11}
        sides[#sides+1]=a
        sides[#sides+1]=b
        sides[#sides+1]=c
        sides[#sides+1]=c
        sides[#sides+1]=e
        sides[#sides+1]=c
        sides[#sides+1]=c
        sides[#sides+1]=b
        sides[#sides+1]=a
    end
    sides[#sides+1]=mid
    -- Triangulate top and bottom per bay (back strip + convex scallop fan) with matching edges.
    for k=0,count-1 do
        local x=k*16
        local a={x,r+5,16,8}
        local function capBay(y,art,rev)
            local function pt(u,v) return g:point(x+u,y,d+v) end
            local bl,br,fl,fr=pt(0,3),pt(16,3),pt(0,cusp),pt(16,cusp)
            if rev then
                g:triangle(bl,fr,br,art,.86)
                g:triangle(bl,fl,fr,art,.86)
            else
                g:triangle(bl,br,fr,art)
                g:triangle(bl,fr,fl,art)
            end
            local ring={fl,fr,pt(15,2.1),pt(14,1.31),pt(12.32,.68),pt(12,.32),
                pt(4,.32),pt(3.68,.68),pt(2,1.31),pt(1,2.1)}
            g:fan(ring,pt(8,1.94),art,rev)
        end
        capBay(8,a,false)
        capBay(0,ink,true)
    end
    g:join(top,sole,sides)
    for k=0,count-1 do
        local x=k*16
        for i=5,11,2 do
            g:box(x+i,x+i+1,0,6.08,d,d+.32,dark,{x+i,r+10,1,6},ink)
        end
    end
end

-- Straight scalloped horizontal gate bar (1, 2 or 4 cells wide), height 8.
local function gateBar(cells)
    local w=cells*16
    return function(p)
        local g=G.new(p,16)
        local dark,green=pixel(1,8),pixel(8,4)
        scallopFront(g,cells,0)
        g:box(0,w,0,8,3,7,green,nil,{0,1,w,4},dark)
        g:box(0,w,0,8,7,8,dark,nil,{0,0,w,1})
    end
end

-- Tall vertical gate counter arm ending at a scalloped front (6 cells, wall cap cropped).
function B.gate_arm_tall(p)
    local g=G.new(p,88)
    local dark,bright,green=pixel(1,80),pixel(1,1),pixel(8,4)
    scallopFront(g,1,0)
    g:box(0,16,0,8,3,78,green,nil,{0,2,16,75},dark)
    g:box(0,16,0,8,78,79,bright,nil,{0,1,16,1},dark)
    g:box(0,16,0,8,79,80,dark,nil,{0,0,16,1})
end

-- Lower 2-cell gate counter stub running off the south edge of a gate map, height 8.
function B.gate_stub(p)
    local g=G.new(p,32)
    local dark,bright,green=pixel(14,4),pixel(2,1),pixel(8,4)
    g:box(0,16,0,8,0,22,green,{0,24,16,8},{0,2,16,22},dark)
    g:box(0,16,0,8,22,23,bright,nil,{0,1,16,1},dark)
    g:box(0,16,0,8,23,24,dark,nil,{0,0,16,1})
end

B.gate_bar_long_r=gateBar(4)
B.gate_bar_short_l=gateBar(2)
B.gate_bar_short_r=gateBar(2)
B.gate_bar_cap=gateBar(1)

C.gate_arm_tall=crop(0,8,16,88)
C.gate_stub=crop(0,0,16,32)
C.gate_bar_long_r=crop(0,0,64,16)
C.gate_bar_short_l=crop(0,0,32,16)
C.gate_bar_short_r=crop(0,0,32,16)
C.gate_bar_cap=crop(0,0,16,16)

-- Facility tan counters (Silph Co 1F, Rocket Base B2F/B3F, Trainer House B1F).
-- Height 8 matches the adjacent wall-collision barrier segments in crystal_mask.
local function facilityVert(rows,hasRim)
    return function(p)
        local g=G.new(p,rows)
        local tan,dark=pixel(4,4),pixel(14,4)
        local topH=rows-8
        if hasRim then
            g:box(0,16,0,8,0,topH-2,tan,{0,topH,16,8},{0,2,16,topH-2},dark)
            g:box(0,16,0,8,topH-2,topH-1,pixel(2,1),nil,{0,1,16,1},dark)
            g:box(0,16,0,8,topH-1,topH,pixel(2,0),nil,{0,0,16,1},dark)
        else
            g:box(0,16,0,8,0,topH,tan,{0,topH,16,8},{0,0,16,topH},dark)
        end
    end
end

local function facilityHoriz(w)
    return function(p)
        local g=G.new(p,16)
        local tan,dark=pixel(4,4),pixel(4,9)
        g:box(0,w,0,8,0,8,tan,{0,8,w,8},{0,0,w,8},dark)
    end
end

B.facility_counter_wall_vert=facilityVert(56,true)
B.facility_counter_vert=facilityVert(32,false)
B.facility_counter_bar=facilityHoriz(32)
B.facility_counter_right=facilityHoriz(16)

C.facility_counter_wall_vert=crop(0,8,16,56)
C.facility_counter_vert=crop(0,0,16,32)
C.facility_counter_bar=crop(0,0,32,16)
C.facility_counter_right=crop(0,0,16,16)

-- Radio Tower silver counters & desks (1F, 3F, 4F, 5F and Lavender Radio Tower 1F).
-- Height 8 matches the banded front fascia; gold phones and memo pads sit raised on top.
local function radioPhone(g,x)
    local gold,ink=pixel(x+4,6),pixel(x+1,0)
    g:box(x,x+8,8,9,0,7,gold,{x,7,8,1},{x,0,8,7},gold,ink)
end

local function radioMemo(g,x)
    local paper,ink=pixel(x+2,3),pixel(x+2,2)
    g:box(x,x+7,8,9,0,5,paper,{x,7,7,1},{x,2,7,5},paper,ink)
end

function B.radio_arm(p)
    local g=G.new(p,48)
    local silver,shade=pixel(4,4),pixel(14,4)
    g:box(0,16,0,8,0,40,silver,{0,40,16,8},{0,0,16,40},shade)
end

function B.radio_bar_plain(p)
    local g=G.new(p,16)
    local silver,shade=pixel(4,4),pixel(4,10)
    g:box(0,16,0,8,0,8,silver,{0,8,16,8},{0,0,16,8},shade)
end

function B.radio_bar_phone(p)
    local g=G.new(p,16)
    local silver,shade=pixel(4,4),pixel(4,10)
    g:box(0,8,0,8,0,8,silver,{0,8,8,8},{0,0,8,8},shade)
    g:box(8,16,0,8,0,8,silver,{8,8,8,8},silver,shade)
    radioPhone(g,8)
end

function B.radio_bar_phone_end(p)
    local g=G.new(p,16)
    local silver,shade=pixel(10,4),pixel(14,4)
    g:box(0,8,0,8,0,8,silver,{0,8,8,8},silver,shade)
    g:box(8,16,0,8,0,8,silver,{8,8,8,8},{8,0,8,8},shade)
    radioPhone(g,0)
end

function B.radio_bar_memo(p)
    local g=G.new(p,16)
    local silver,shade=pixel(10,4),pixel(10,10)
    g:box(0,7,0,8,0,6,silver,{0,8,7,8},silver,shade)
    g:box(0,7,0,8,6,8,silver,nil,{0,0,7,2},shade)
    g:box(7,16,0,8,0,8,silver,{7,8,9,8},{7,0,9,8},shade)
    radioMemo(g,0)
end

function B.radio_desk_drawer(p)
    local g=G.new(p,16)
    local silver,shade=pixel(4,4),pixel(30,4)
    g:box(0,16,0,8,0,8,silver,{0,8,16,8},{0,0,16,8},shade)
    g:box(16,24,0,8,0,8,silver,{16,8,8,8},silver,shade)
    g:box(24,32,0,8,0,8,silver,{24,8,8,8},{24,0,8,8},shade)
    radioPhone(g,16)
end

function B.radio_desk_memo(p)
    local g=G.new(p,16)
    local silver,shade=pixel(4,4),pixel(4,10)
    g:box(0,16,0,8,0,8,silver,{0,8,16,8},{0,0,16,8},shade)
    g:box(16,23,0,8,0,6,silver,{16,8,7,8},silver,shade)
    g:box(16,23,0,8,6,8,silver,nil,{16,0,7,2},shade)
    g:box(23,24,0,8,0,8,silver,{23,8,1,8},{23,0,1,8},shade)
    g:box(24,32,0,8,0,8,silver,{24,8,8,8},silver,shade)
    radioMemo(g,16)
    radioPhone(g,24)
end

C.radio_arm_l=crop(0,0,16,48)
C.radio_arm_r=crop(0,0,16,48)
C.radio_desk_drawer=crop(0,0,32,16)
C.radio_desk_memo=crop(0,0,32,16)
C.radio_bar_plain=crop(0,0,16,16)
C.radio_bar_phone=crop(0,0,16,16)
C.radio_bar_memo=crop(0,0,16,16)
C.radio_bar_phone_end=crop(0,0,16,16)
C.radio_bar_end_phone=crop(0,0,16,16)

-- Department Store ivory-and-wood counters (Celadon & Goldenrod 2F/4F/5F).
-- Height 8 places the full 8px brown fascia on the vertical front, matching catalogue_shop.
function B.mart_counter_long(p)
    local g=G.new(p,64)
    local wood=pixel(4,60)
    g:box(0,16,0,8,0,56,wood,{0,56,16,8},{0,0,16,56},wood,wood)
end

function B.mart_counter_horiz(p)
    local g=G.new(p,16)
    local wood=pixel(4,12)
    g:box(0,48,0,8,0,8,wood,{0,8,48,8},{0,0,48,8},wood,wood)
end

function B.mart_counter_end(p)
    local g=G.new(p,16)
    local wood=pixel(4,12)
    g:box(0,16,0,8,0,8,wood,{0,8,16,8},{0,0,16,8},wood,wood)
end

local function martStub(p)
    local g=G.new(p,32)
    local cream,edge=pixel(4,4),pixel(14,4)
    g:box(0,16,0,8,0,24,cream,{0,24,16,8},{0,0,16,24},edge)
end
B.mart_counter_stub_l=martStub

C.mart_counter_long=crop(0,0,16,64)
C.mart_counter_horiz=crop(0,0,48,16)
C.mart_counter_end=crop(0,0,16,16)
C.mart_counter_stub_l=crop(0,0,16,32)

-- Game Corner green-baize & gold-rail counters (Celadon, Goldenrod, Olivine Cafe, Safari).
-- Height 8 matches catalogue_venue.cafe_bar and cafe_bar_end with the same 1px base bevel.
function B.game_corner_arm_r(p)
    local g=G.new(p,56)
    local oak=pixel(5,53)
    g:box(0,15,3,8,0,47,oak,{0,48,15,5},{0,1,15,47},{5,48,1,5})
    g:box(0,11,3,8,47,48,oak,nil,{0,0,11,1},{5,48,1,5})
    g:box(0,14,0,3,0,47,oak,{0,53,14,3},nil,{5,53,1,3})
end

function B.game_corner_arm_l(p)
    local g=G.new(p,56)
    local oak=pixel(9,53)
    g:box(0,15,3,8,0,47,oak,{0,48,15,5},{0,1,15,47},{9,48,1,5})
    g:box(4,15,3,8,47,48,oak,nil,{4,0,11,1},{9,48,1,5})
    g:box(1,15,0,3,0,47,oak,{1,53,14,3},nil,{9,53,1,3})
end

function B.game_corner_bar(p)
    local g=G.new(p,16)
    local oak=pixel(4,13)
    g:box(0,16,0,8,0,8,oak,{0,8,16,8},{0,0,16,8},{4,8,1,8})
end

function B.game_corner_register(p)
    local g=G.new(p,16)
    local oak,blue=pixel(4,13),pixel(4,4)
    g:box(0,16,0,8,0,8,oak,{0,8,16,8},oak,{4,8,1,8},oak)
    g:box(0,16,8,11,0,5,blue,{0,5,16,3},{0,0,16,5},blue,blue)
end

C.game_corner_arm_r=crop(0,8,15,56,{{0,1,0,11},{53,56,0,14}})
C.game_corner_arm_l=crop(1,8,15,56,{{0,1,4,15},{53,56,1,15}})
C.game_corner_bar=crop(0,0,16,16)
C.game_corner_register=crop(0,0,16,16)

-- Traditional House shop counter (Mahogany Mart 1F & Mt. Moon Gift Shop).
-- Cutout spans 16x32 to clear the dark GBC corner-fill dots off the green tatami floor;
-- the 3D top rounds cleanly inward on its first two north rows, height 6.
function B.trad_counter(p)
    local g=G.new(p,32)
    local wood,dark=pixel(4,4),pixel(14,4)
    g:box(0,16,0,6,0,24,wood,{0,26,16,6},{0,2,16,24},dark)
    g:box(1,15,0,6,24,25,wood,nil,{1,1,14,1},dark)
    g:box(2,14,0,6,25,26,wood,nil,{2,0,12,1},dark)
end

C.trad_counter=crop(0,0,16,32)

-- Goldenrod Bike Shop counter (1x5 main counter with 3D cash register + 1x1 pass-through leaf).
-- Main counter sits at height 8; the cash register rises cleanly on top with plain grey beneath.
function B.bike_counter_main(p)
    local g=G.new(p,72)
    local grey,dark,ink=pixel(4,34),pixel(14,34),pixel(1,0)
    g:box(0,16,0,8,0,40,grey,{0,64,16,8},{0,24,16,40},dark)
    -- Clean grey tabletop beneath the cash register footprint (crop rows 8..24).
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,0,8,40,56,grey,nil,{x,24,2,16},dark)
    end
    g:box(2,14,0,8,40,56,grey,nil,grey,dark)
    g:box(0,16,0,8,56,64,grey,nil,{0,0,16,8},dark)
    -- Cash drawer, raised keypad and stepped receipt/display tower on top of y=8.
    local regDark=pixel(6,20)
    g:box(3,14,8,12,40,48,regDark,{3,20,11,4},regDark,regDark,ink)
    g:box(8,14,12,14,40,46,regDark,{8,18,6,2},{8,12,6,6},regDark,ink)
    g:box(7,8,12,15,40,48,regDark,{7,17,1,3},{7,9,1,8},regDark,ink)
    g:box(2,3,12,13,46,48,regDark,{2,13,1,1},{2,11,1,2},regDark,ink)
    g:box(3,4,12,14,40,48,regDark,{3,18,1,2},{3,10,1,8},regDark,ink)
    g:box(4,5,12,15,40,48,regDark,{4,17,1,3},{4,9,1,8},regDark,ink)
    g:box(5,7,12,16,40,48,regDark,{5,16,2,4},{5,8,2,8},regDark,ink)
end

-- Side counter wing (rows 0..12 exclude the 4px baked floor shadow on rows 12..15).
function B.bike_counter_wing(p)
    local g=G.new(p,12)
    local grey,dark=pixel(4,4),pixel(4,8)
    g:box(0,16,0,4,0,8,grey,{0,8,16,4},{0,0,16,8},dark)
end

C.bike_counter_main=crop(0,8,16,72)
C.bike_counter_wing=crop(0,0,16,12)

-- House reception counter (Trainer House 1F). Grounded height 4 matches the 4px wood
-- front apron on (0,10); rows 12..15 are floor and drop shadow outside the wood cap.
function B.house_counter_vert(p)
    local g=G.new(p,64)
    local wood,dark=pixel(4,4),pixel(14,4)
    g:box(0,16,0,4,0,60,wood,{0,60,16,4},{0,0,16,60},dark)
end

function B.house_counter_cap(p)
    local g=G.new(p,12)
    local wood,dark=pixel(4,4),pixel(4,9)
    g:box(0,16,0,4,0,8,wood,{0,8,16,4},{0,0,16,8},dark)
end

C.house_counter_vert=crop(0,0,16,64)
C.house_counter_cap=crop(0,0,16,12)

-- PokeCom Center red-and-white counter segment (matches mobile_link at height 8).
function B.pokecom_counter(p)
    local g=G.new(p,16)
    local red=pixel(4,12)
    g:box(0,16,0,8,0,8,red,{0,8,16,8},{0,0,16,8},red,red)
end

C.pokecom_counter=crop(0,0,16,16)

local function spec(key,variant,map,x,z,w,h,builder,floor)
    return {
        key=key,family="counter",variant=variant,map=map,
        x=x,z=z,w=w,h=h,
        builder="catalogue_counters."..(builder or key),
        floor=floor,
    }
end

-- Ordered rule specifications matching crystal_rules.lua's venue sample format.
local S={
    -- TILESET_GATE (87 cells across 15 maps)
    spec("gate_arm_tall","gate","ROUTE_5_UNDERGROUND_PATH_ENTRANCE",0,0,1,6),
    spec("gate_bar_long_r","gate","ROUTE_36_NATIONAL_PARK_GATE",1,3,4,1),
    spec("gate_bar_short_l","gate","ROUTE_5_UNDERGROUND_PATH_ENTRANCE",1,5,2,1),
    spec("gate_bar_short_r","gate","ROUTE_5_UNDERGROUND_PATH_ENTRANCE",5,5,2,1),
    spec("gate_stub","gate","ILEX_FOREST_AZALEA_GATE",2,6,1,2),
    spec("gate_bar_cap","gate","VICTORY_ROAD_GATE",11,11,1,1),
    -- TILESET_FACILITY (33 cells across 4 maps)
    spec("facility_counter_wall_vert","facility","SILPH_CO_1F",5,0,1,4),
    spec("facility_counter_vert","facility","TEAM_ROCKET_BASE_B2F",23,14,1,2),
    spec("facility_counter_bar","facility","TEAM_ROCKET_BASE_B2F",2,8,2,1),
    spec("facility_counter_right","facility","SILPH_CO_1F",4,3,1,1),
    -- TILESET_RADIO_TOWER (37 cells across 5 maps)
    spec("radio_arm_l","radio","RADIO_TOWER_1F",4,5,1,3,"radio_arm"),
    spec("radio_arm_r","radio","RADIO_TOWER_1F",13,5,1,3,"radio_arm"),
    spec("radio_desk_drawer","radio","RADIO_TOWER_3F",3,3,2,1),
    spec("radio_desk_memo","radio","RADIO_TOWER_3F",2,6,2,1),
    spec("radio_bar_plain","radio","RADIO_TOWER_1F",5,5,1,1),
    spec("radio_bar_phone","radio","RADIO_TOWER_1F",12,5,1,1),
    spec("radio_bar_memo","radio","LAV_RADIO_TOWER_1F",6,5,1,1),
    spec("radio_bar_phone_end","radio","LAV_RADIO_TOWER_1F",7,5,1,1),
    spec("radio_bar_end_phone","radio","RADIO_TOWER_5F",5,5,1,1,"radio_bar_phone"),
    -- TILESET_MART (30 cells across 6 maps)
    spec("mart_counter_long","mart","GOLDENROD_DEPT_STORE_2F",12,4,1,4),
    spec("mart_counter_horiz","mart","GOLDENROD_DEPT_STORE_2F",13,7,3,1),
    spec("mart_counter_stub_l","mart","GOLDENROD_DEPT_STORE_4F",12,4,1,2),
    spec("mart_counter_end","mart","GOLDENROD_DEPT_STORE_2F",15,4,1,1),
    -- TILESET_GAME_CORNER (18 cells across 4 maps)
    spec("game_corner_arm_r","game_corner","CELADON_GAME_CORNER",7,0,1,4),
    spec("game_corner_arm_l","game_corner","GOLDENROD_GAME_CORNER",14,0,1,4),
    spec("game_corner_bar","game_corner","CELADON_GAME_CORNER",3,3,1,1),
    spec("game_corner_register","game_corner","CELADON_GAME_CORNER",4,3,1,1),
    -- TILESET_TRADITIONAL_HOUSE (4 cells across 2 maps)
    spec("trad_counter","traditional","MAHOGANY_MART_1F",2,2,1,2),
    -- TILESET_CHAMPIONS_ROOM (5 cells across 1 map)
    spec("bike_counter_main","bike_shop","GOLDENROD_BIKE_SHOP",6,0,1,5),
    spec("bike_counter_wing","bike_shop","GOLDENROD_BIKE_SHOP",7,4,1,1),
    -- TILESET_HOUSE (5 cells across 1 map)
    spec("house_counter_vert","house","TRAINER_HOUSE_1F",1,10,1,4),
    spec("house_counter_cap","house","TRAINER_HOUSE_1F",0,10,1,1),
    -- TILESET_POKECOM_CENTER (4 cells across 1 map)
    spec("pokecom_counter","pokecom","POKECOM_CENTER_ADMIN_OFFICE_MOBILE",7,8,1,1),
}

local M={builders=B,cutouts=C,samples=S}
for name,fn in pairs(B) do M[name]=fn end
return M
