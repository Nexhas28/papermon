-- One local mesh per finish. Instance rows supply the support height and
-- atlas origin, including statues standing above the swimming pool.
local _,module=...
local G,P=module("geometry"),module("parts")
local data=module("guardianmesh")
local shape=G.new()
local paint={
    stone=G.solid(0xb4b4a4,1.08),shade=G.solid(0xb4b4a4,.94),
    shadow=G.solid(0x7b7b7b,.94),ink=G.solid(0x52526a,.82),
    pearl=G.solid(0xdee6e6,1.09),white=G.solid(0xffffff,1.12),
    wall=G.solid(0xb4b4a4),rim=G.solid(0x52526a,.78),
    plaque=G.art(3.86,21.83,8.32,5.34,21,1.26)
}
for i=1,#data.points,3 do
    local x,y,z=data.points[i],data.points[i+1],data.points[i+2]
    -- The eight corners of the chamfered tablet share one sample rectangle.
    shape:vertex({x,y,z},(x+4.95)/9.9,(7.88-y)/4.24)
end
for _,group in ipairs({"stone","shade","shadow","ink","pearl","white","wall","rim","plaque"}) do
    local ids=data[group]
    for i=1,#ids,3 do shape:tri(ids[i],ids[i+1],ids[i+2],group) end
end

-- The carving is already in world pixels with a square, one-cell base.
-- Let the field camera foreshorten it once, including the flush panels.
local function carving(front)
    local style=paint
    if front then
        style={wall=false,rim=false,plaque=false}
        setmetatable(style,{__index=paint})
    end
    return function(m)
        local p=P.at(m,nil,0,0)
        p:shape(shape,style,{8,0,8})
        if front then
            -- A flush stone panel replaces both the tablet and its surround.
            p:front(8-7.06,8+7.06,2.32,9.18,8+7.06,unpack(front))
        end
    end
end
local standard=carving()
return {
    gym_statue=standard,league_statue=standard,
    plain=carving({2,20,12,10,1.15}),
    league_plinth=carving({1.76,21.36,12.48,10.28,1.15})
}
