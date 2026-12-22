-- Bits 1,2 mark the west/east posts at the front. Bits 4,8 add
-- matching posts half a step behind. A straight upright has no cross-rail.
local shapes={}
local function shape(bits,vertical,wood,...)
    -- Use a clean pair for partial rows. For turns the first stamp
    -- shows the joint without the cap of the next post in front.
    local sample=bits<4 and (wood and 0xe6 or 0xe7) or (...)
    local form={bits,vertical,wood,sample=sample}
    for _,id in ipairs({...}) do shapes[id]=form end
end
shape(3,false,false,0xe7,0xec,0xed,0xd6,0xd7,0xdf)
shape(1,false,false,0xef,0x1f0)
shape(2,false,false,0xee,0x227)
shape(5,true,false,0xf4)
shape(10,true,false,0xf5)
shape(10,false,false,0xf6)
shape(5,false,false,0xf7)
shape(7,false,false,0xfc,0x135)
shape(11,false,false,0xfd,0x136)
shape(3,false,true,0xe6,0xe8,0xe9,0xde)
shape(2,false,true,0xea)
shape(1,false,true,0xeb)
shape(5,true,true,0xf0)
shape(10,true,true,0xf1)
shape(10,false,true,0xf2)
shape(5,false,true,0xf3)
shape(7,false,true,0xf8)
shape(11,false,true,0xf9)

return shapes
