-- Visible pixels are independent of tile ownership. Two beds can share
-- a floor tile without sharing a single pixel of their painted outlines.
-- x,y,w,h measured from the footprint's upper left. Optional spans are
-- {first row, past last row, left, right} within that crop. Unlisted rows
-- use the whole width. Multiple spans leave holes between legs or posts.
local _,module=...
local home,shop,desk=module("homeart"),module("shopart"),module("deskart")

local beds={
    guest_bed={12,0,24,32,{
        {0,1,3,21},{1,2,2,22},{2,4,1,23},
        {4,5,1,5},{4,5,7,18},{4,5,19,23},{5,6,1,5},{5,6,6,23},{6,7,1,23},
        {7,8,1,3},{7,9,6,19},{7,8,21,23},{8,10,1,2},{8,10,22,23},
        {9,10,4,20},{10,12,1,23},{29,30,1,23},{30,31,2,6},{30,31,18,22},
        {31,32,3,5},{31,32,19,21}
    }},
    bunk={14,3,20,29,"ink"},
    office_bed={-4,0,24,32,{
        {0,1,3,21},{1,2,2,22},{2,4,1,23},
        {4,5,1,5},{4,5,19,23},{5,6,1,5},{5,6,7,17},{5,6,19,23},
        {6,12,1,23},{29,30,1,23},{30,31,2,6},{30,31,18,22},{31,32,3,5},{31,32,19,21}
    }},
    bed={12,14,24,34,{
        {0,1,3,21},{1,2,2,22},{2,3,1,23},
        {3,5,1,4},{3,5,20,23},{4,5,7,18},
        {5,6,1,4},{5,6,6,19},{5,6,20,23},{6,12,1,23},{31,32,1,23},
        {32,33,2,6},{32,33,18,22},{33,34,3,5},{33,34,19,21}
    }}
}
local street={
    metal_sign={0,0,16,15,{{0,1,2,6},{0,1,10,14},{13,15,2,5},{13,15,11,14}}},
    wooden_sign={1,0,14,15,{{0,1,6,8},{1,2,1,13},{11,12,1,13},{12,14,5,9},{14,15,6,8}}},
    town_sign={0,9,15,21,{{0,1,5,10},{1,2,3,12},{2,3,2,13},{3,5,1,14},
        {18,20,1,5},{18,20,10,14},{20,21,2,4},{20,21,11,13}}},
    mailbox={2,10,12,21,{{0,1,4,8},{1,2,2,10},{2,4,1,11},{18,20,4,8},{20,21,5,7}}}
}
local green={1,11,30,29,{{0,1,0,4},{0,1,26,30},{28,29,0,4},{28,29,26,30}}}
local blue={0,14,16,26,{{0,1,2,14},{1,2,1,15},{25,26,0,4},{25,26,12,16}}}

-- A long run can start or end with an extra half shelf. Each end
-- tile has one dark foot. The rest of the final row is floor shadow.
local function bookcase(first,width,height,mask)
    mask=mask or {}
    mask[#mask+1]={height-1,height,0,3}
    mask[#mask+1]={height-1,height,width-3,width}
    return {0,first,width,height,mask}
end

-- Row insets of the isolated pine, excluding grass around its base.
local pine={0,3,32,45,{}}
for i,l in ipairs({15,14,14,13,11,9,9,9,6,6,5,6,4,4,5,4,2,2,3,2,2,2,1,1,1,1,2,1,1,
    1,2,3,3,4,3,2,2,2,2,2,3,4,6,9,12}) do
    pine[5][i]={i-1,i,l,32-l}
end

-- Identical clipped foliage and planter on wallpaper, shaded floor or
-- sunlit boards. Neither the backing nor its shadow is part of the tree.
local contour={}
for row,inset in ipairs({5,3,2,2,1,1,0,0,0,0,1,1,2,3,4,4,5,6,6,4,3,2,2,2,2,2,3,3,3,4,5}) do
    contour[row]={row-1,row,inset,16-inset}
end
local topiary={0,1,16,31,contour}

-- A fence stamp can carry a roof, a pine or the next post on its
-- upper layer. Isolate the occupied half-cells and omit cast shadows.
local function fenceArt(bits,vertical,wood)
    local row=bits%4
    local left=row==2 and 8 or 0
    local inset=wood and 1 or 2
    if vertical then return {left+inset,0,8-2*inset,16} end
    local edge=wood and 1 or 0
    local top=bits<4 and 2 or 0
    local spans={}
    local function run(a,b,x,d)
        spans[#spans+1]={a-top,b-top,x+d-edge,x+8-d-edge}
    end
    for x=0,row==3 and 8 or 0,8 do
        local turn=bits>=4 and (bits<8 and x+left==0 or bits>=8 and x+left==8)
        if turn then run(0,2,x,inset) end
        if wood then
            run(2,3,x,turn and 1 or 2)
            run(3,13,x,1)
            run(13,14,x,2)
        else
            run(2,3,x,2)
            run(3,6,x,1)
            -- The rail fills the entire width on rows 6 to 9.
            run(10,13,x,1)
        end
    end
    return {left+edge,top,(row==3 and 16 or 8)-2*edge,(wood and 14 or 13)-top,spans}
end
local fences=module("fenceshapes")
local fenceCrops={}
for _,form in pairs(fences) do
    fenceCrops[form]=fenceCrops[form] or fenceArt(unpack(form))
end

local function bounds(obj,g)
    local key=obj.key
    if obj.owner=="fences.lua" then
        local form=fences[obj.mid]
        if form.sample~=obj.mid then obj.underlay={{0,0,form.sample}} end
        return fenceCrops[form]
    end
    if key=="shrub" then return {0,0,16,16,"strip"} end
    if key=="red_flowers" then return {0,0,16,16,"matte"} end
    if street[key] then return street[key] end
    if key=="pine_tree" then return pine end
    if key=="topiary" then return topiary end
    if beds[key] then return beds[key] end
    if key=="shelf" then return obj.w==1 and blue or green end
    if key=="office_bookshelf" or key=="green_shelf" or key=="clinic_shelf" or key=="ransacked_shelf" then return green end
    if key=="blue_shelf" then return blue end
    if key=="lab_bookshelf" then
        local first=g:mid(obj.x,obj.top)==obj.mid-8 and 11 or 9
        local art=bookcase(first,obj.w*16,40-first)
        local mask=art[5]
        local right=g:mid(obj.left+obj.w-1,obj.top+obj.h-1)
        for i=1,obj.w-2 do
            local x=i*16
            if g:mid(obj.left+i,obj.top+obj.h-1)==right then x=x+13 end
            mask[#mask+1]={39-first,40-first,x,x+3}
        end
        return art
    end
    if key=="research_shelf" then return bookcase(0,32,40,{{0,1,8,24}}) end
    if key=="bookcase" or key=="glass_cabinet" then return bookcase(11,32,29) end
    if key=="low_bookcase" then return bookcase(3,32,29) end
    if key=="cabin_bookcase" then return bookcase(3,16,29) end
    return home(obj,g) or shop(obj,g) or desk(obj,g)
end

local silhouette=module("silhouette")
return function(obj,g,area)
    area=area or bounds(obj,g)
    if not area or type(area[5])~="string" then return area end
    return silhouette(g,obj,area)
end
