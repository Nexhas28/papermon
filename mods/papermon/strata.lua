-- Match each volcanic rock stamp to the shared cliff profile. A
-- different floor at the foot of the cliff does not change its pitch.
local _,module=...
local archway=module("archway")
local V={}
local walls={
    [0x334]=0xb2,[0x335]=0xb3,[0x336]=0x70,[0x337]=0x72,
    [0x33c]=0xba,[0x33d]=0xbb,[0x33e]=0x78,[0x33f]=0x7a,
    [0x345]=0x78,[0x346]=0x79,[0x347]=0x7a,[0x34e]=0x70,[0x34f]=0x72,
    -- Rear rims, over sand and over the rock behind them.
    [0x348]=0x68,[0x349]=0x69,[0x34a]=0x6a,[0x34b]=0x6b,[0x34c]=0x6c,[0x34d]=0x6d,
    -- Beach sides and front corners include their own sand margin.
    [0x350]=0x70,[0x351]=0x71,[0x352]=0x72,[0x358]=0x78,[0x359]=0x79,[0x35a]=0x7a,
    [0x353]=0x70,[0x354]=0x70,[0x355]=0x72,[0x35b]=0x78,[0x35c]=0x79,[0x35d]=0x7a,
    [0x35e]=0x68,[0x35f]=0x69,[0x360]=0x68,[0x361]=0x69,[0x362]=0x6a,
    [0x36b]=0x69,[0x36c]=0x6a,[0x370]=0x68,[0x371]=0x69,[0x372]=0x6a
}
function V.profile(pair,id)
    return pair=="sevii_outdoor" and walls[id]
end
-- A layout can specify ordinary brown rock as its infinite border
-- despite having a completely different exposed formation. Infer the
-- material from the actual perimeter, independent of the camera crop.
local perimeters=setmetatable({},{__mode="k"})
function V.border(layout,id)
    if id<0x68 or id>0x7d then return id end
    local cached=perimeters[layout]
    if not cached or cached.revision~=layout._revision then
        local w,h=layout.trueWidth or layout.width,layout.trueHeight or layout.height
        local count=0
        local function sample(x,z) if walls[layout:midAt(x,z)] then count=count+1 end end
        for x=0,w-1 do sample(x,0);sample(x,h-1) end
        for z=0,h-1 do sample(0,z);sample(w-1,z) end
        cached={revision=layout._revision,ash=count>w+h}
        perimeters[layout]=cached
    end
    return cached.ash and 0x351 or id
end
function V.wall(g,x,z)
    local c=g:at(x,z)
    return c and V.profile(c.pair,c.mid)
end
-- Walkable openings keep the landing as their local origin. Project
-- the arch over the same thirteen-pixel run as the adjoining faces.
function V.arch(m,g,x,z,c)
    if c.beh==0x60 then archway(m,g,x,z,c.bankFace,c.pair,g.bankHeight,13/16/g.bankHeight,15/16) end
end
return V
