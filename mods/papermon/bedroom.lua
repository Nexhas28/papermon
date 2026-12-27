-- Crystal's bedroom uses a 128 x 96 live map as its texture atlas.
-- Solid colours are swatches from permanent fixtures, so palette swaps
-- affect the sides and trim as well as the painted faces.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local B={}
local ink,iron,silver,cream,oak,honey,rim,blue,indigo=1,2,3,4,5,6,7,8,9
local swatches={{80,0},{81,6},{81,7},{81,1},{65,80},{66,68},{66,65},{67,11},{68,9}}

local function finish(m)
    m:join()
    for _,v in ipairs(m.vertices) do
        if v[9]<0 then
            local sample=swatches[math.floor(v[12]*255+.5)]
            local u,t=(sample[1]+.5)*m.su/16,(sample[2]+.5)*m.sv/16
            v[4],v[5],v[9]=u,t,0
            v[10],v[11],v[12]=1,1,1
            v[13],v[14],v[15],v[16]=u,t,u,t
        end
    end
    return m
end

-- Keep the dark perimeter visible at the ends of the rails.
local function tableFrame(p,h)
    for _,x in ipairs({1,26}) do
        for _,z in ipairs({1,11}) do
            p:box(x,0,z,x+5,h-3,z+4,ink)
            p:box(x+1,.9,z+4,x+4,h-4,z+4.25,oak)
            p:box(x+1,2,z+4.25,x+2,h-5,z+4.5,rim)
        end
    end
    p:box(1,h-5,1,31,h-3,15,oak)
    p:box(0,h-3,0,32,h,16,ink)
    p:box(1,h-2,16,31,h-.5,16.25,honey)
    p:top(0,32,0,16,h+.05,0,0,32,16,1)
end

-- The native equipment art combines lids, controls, highlights and
-- outlines. Build them in separate planes so no detail gets sampled
-- twice (especially the radio aerial) or split across a bevel.
local function computer(p)
    p:box(3,12,2,13,13,10,iron)
    p:box(6,13,3,10,15,8,ink)
    p:case(2,15,1,14,23,7,2,iron,silver)
    for x=5,11,2 do p:box(x,18,.75,x+1,22,1,ink) end
    p:case(1,14,5,15,27,10,1,ink)
    p:box(2,27,5.75,14,27.15,9.5,cream)
    -- Raised bevel around a recessed tube, then the lower drive bay.
    p:box(2,15,10,14,26,10.25,silver)
    p:box(3,18,10.25,13,25,10.5,iron)
    p:box(4,19,10.5,12,24,10.6,ink)
    p:box(5,22,10.6,7,23.5,10.75,cream)
    p:box(7,22,10.6,8,23.5,10.75,iron)
    p:box(3,16,10.25,8,17,10.5,ink)
    p:box(11,16,10.25,13,17,10.5,cream)
    p:box(2,12,11,14,13,15.75,ink)
    for x=3,11,2 do p:box(x,13,11.5,x+1.2,13.3,12.7,cream) end
    for _,x in ipairs({3,11}) do p:box(x,13,13.8,x+1.2,13.3,15,silver) end
    p:box(5,13,13.8,10.25,13.3,15,cream)
end

local function radio(p)
    p:case(16,12,3,31,21,13,1,ink,iron)
    p:box(17,21,4,30,21.25,12,silver)
    p:box(21,21.25,7,29,21.5,9,iron)
    p:box(22,21.5,7,28,21.75,8,cream)
    p:box(17,13,13,30,20,13.25,silver)
    -- Speaker grille, tuning window, two preset keys and volume knob.
    p:box(18,14,13.25,23,19,13.5,iron)
    for x=18,22,2 do p:box(x,14.5,13.5,x+.85,18.5,13.75,ink) end
    p:box(24,16,13.25,29,19,13.5,ink)
    p:box(25,17,13.5,28,18,13.75,cream)
    for x=24,26,2 do p:box(x,14,13.25,x+1,15,13.75,ink) end
    p:box(28,13.5,13.25,29.5,15.5,14,cream)
    p:box(18,21.25,6,20,22,8,iron)
    -- Telescoping aerial, sloping up from the left socket.
    local function endPoints(x,y)
        return {p:pt(x,y,6.5),p:pt(x+1.25,y,6.5),p:pt(x+1.25,y,7.5),p:pt(x,y,7.5)}
    end
    local low,high=endPoints(18,22),endPoints(28,29)
    for i=1,4 do
        local j=i%4+1
        p.m:solid(high[j],high[i],low[i],low[j],i==1 and silver or ink)
    end
    p:box(27.5,28,6,29.5,30,8,silver)
    p:box(27.5,30,6,29.5,30.25,8,cream)
end

local function television(p)
    p:box(0,0,1,16,9,15,ink)
    for x=1,8,7 do
        p:box(x,1,15,x+6,8,15.5,silver)
        p:box(x,7,15.5,x+6,8,15.75,cream)
        local pull=x==1 and 5 or 9
        p:box(pull,3,15.5,pull+1,6,16,iron)
    end
    p:box(0,9,0,16,10,16,ink)
    p:case(2,10,0,14,21,9,2,ink,indigo)
    p:case(0,10,6,16,24,14,1,ink)
    p:box(1,24,7,15,24.25,13,blue)
    p:box(1,24.25,7,15,24.5,8,indigo)
    p:box(1,13,14,15,23,14.25,indigo)
    p:box(2,14,14.25,14,22,14.5,blue)
    p:box(3,19,14.5,5,21,14.75,cream)
    p:box(11,11,14,13,12,14.25,cream)
    p:box(13,11,14,14,12,14.25,blue)
end

local function bookcase(p)
    p:box(0,0,1,16,29,3,ink)
    for _,x in ipairs({0,14}) do
        p:box(x,0,3,x+2,29,14,ink)
        p:box(x+.5,1,14,x+1.5,29,14.25,silver)
    end
    for _,y in ipairs({0,10,20,29}) do
        p:box(0,y,2,16,y+2,15,ink)
        p:box(1,y+.5,15,15,y+1.5,15.25,y==29 and iron or cream)
    end
    p:top(0,16,2,15,31.05,0,0,16,7,1)
    for i=0,1 do
        local y=12+i*10
        for _,r in ipairs({{2,5,6},{5,8,7},{8,12,5},{12,14,6}}) do
            local x,X,h=unpack(r)
            local z=12+x%3*.45
            p:box(x,y,5,X,y+h,z,iron)
            p:front(x,X,y,y+h,z+.05,x,18-i*8,X-x,5,1)
        end
    end
    p:box(2,2,3,14,10,14,iron)
    p:front(2,14,2,10,14.05,2,24,12,5,1)
end

local function bed(p)
    -- Both end boards retain the square caps. The blanket uses the
    -- installed bed's own art, including alternative patterns.
    for _,z in ipairs({0,28}) do
        for _,x in ipairs({0,12}) do
            p:box(x,0,z,x+4,10,z+4,ink)
            p:box(x+1,10,z+1,x+3,10.5,z+3,cream)
        end
        p:box(4,2,z+.5,12,9,z+3.5,ink)
        p:front(4,12,3,8,z+3.55,4,4,8,4,1)
    end
    p:box(0,2,4,16,6,28,ink)
    p:case(.5,6,4,15.5,8,28,1,silver,cream)
    p:case(2,8,4,14,10,10,1.5,silver,cream)
    p:case(0,6,10,16,9,28,1,iron,silver)
    p:top(.5,15.5,10,28,9.05,1,9,14,15,1)
    p:box(1,9,10,15,10,12,iron)
    p:top(1,15,10,12,10.05,1,9,14,2,1)
end

-- Extend the flight behind the wall so the nearer steps don't hide
-- the lower ones. The host still walks one cell to the warp.
local run,drop=8,4
local stairLight={1,.78,.5,.18}
function B.stairPose(x,z)
    if x<112 or x>=128 or z>=32 then return z,0,1 end
    -- Feet sit five pixels above the billboard anchor.
    local foot=27-math.min(1,(32-z)/16)*(11+3.5*run)
    local step=math.max(0,math.floor((16-foot)/run))
    return foot+5,-step*drop,stairLight[step+1]
end

local function stairs(p)
    local base=-4*drop
    for step,v in ipairs({11,7,3,0}) do
        local z=16-step*run
        local y=-(step-1)*drop
        -- Each riser ends in a dark lip. The side trim follows the
        -- profile all the way down to the unlit fourth tread.
        p:box(0,base,z,16,y,z+1,ink)
        p:box(0,base,z+1,1,y,z+run,ink)
        p:box(15,base,z+1,16,y,z+run,ink)
        p:box(1,base,z+1,15,y-.05,z+run,ink)
        p:top(1,15,z+1,z+run,y,1,v,14,step==4 and 3 or 4,step==4 and .45 or 1)
    end
end

local function plant(p)
    p:lathe(8,9,4,6,0,6,oak,ink,8,{3,17,10,5,1})
    p:lathe(8,9,6.5,6.5,6,2,ink,honey,8)
    p:box(6,8,6,10,17,10,oak)
    -- Separate leaf fans fold over the edge of the pot.
    for i=0,7 do
        local angle=i*math.pi/4
        local dx,dz=math.sin(angle),math.cos(angle)
        local function leaf(r,w,y)
            return p:pt(8+dx*r+dz*w,y,8+dz*r-dx*w)
        end
        local a,b=leaf(7,-2.5,17+i%2),leaf(7,2.5,17+i%2)
        p:plane(leaf(0,-1,21),leaf(0,1,21),b,a,i%4*4,0,4,7,1)
        p:plane(a,b,leaf(8,1,12),leaf(8,-1,12),i%4*4,7,4,6,1)
    end
    p:front(2,14,8,16,13,2,8,12,8,1)
end

-- The room and the offline catalogue use the same placement and swatches.
-- The desk's wood comes from the low table, away from the equipment.
local fixtures={}
function fixtures.poster(m)
    local room=Parts.at(m,nil,0,0)
    room:box(96,4.5,16,111,22.5,17,ink)
    room:front(96,111,4.5,22.5,17.05,96,1,15,12,1)
end
function fixtures.workstation(m)
    tableFrame(Parts.at(m,nil,2,1,4,4),12)
    local equipment=Parts.at(m,nil,2,1,2,0)
    computer(equipment)
    radio(equipment)
end
function fixtures.television(m) television(Parts.at(m,nil,4,1,4,0)) end
function fixtures.bookcase(m) bookcase(Parts.at(m,nil,5,1,5,0)) end
function fixtures.stairs(m) stairs(Parts.at(m,nil,7,0)) end
function fixtures.table(m) tableFrame(Parts.at(m,nil,4,4.25,4,4),9) end
function fixtures.bed(m) bed(Parts.at(m,nil,0,4)) end
function fixtures.plant(m) plant(Parts.at(m,nil,7,4)) end
B.fixtures,B.finish=fixtures,finish

function B.build(image,hasBed,hasPlant,hasPoster)
    local m=Mesh.new(image)
    m.solids={}
    local room=Parts.at(m,nil,0,0)
    -- Recover clean boards from the same horizontal band. Keep the
    -- carpet and untouched floor bands outside the replaced areas.
    room:front(0,32,0,24,16,0,0,32,16,1)
    for x=32,80,16 do room:front(x,x+16,0,24,16,0,0,16,16,1) end
    room:front(96,112,0,24,16,0,0,16,16,1)
    if hasPoster then fixtures.poster(m) end
    local function floor(x,X,z,Z,u)
        room:top(x,X,z,Z,0,u,z,X-x,Z-z,1)
    end
    floor(0,32,16,32,0)
    for x=32,80,16 do floor(x,x+16,16,32,96) end
    floor(96,112,16,32,96)
    floor(112,128,16,32,112)
    floor(0,32,32,64,0)
    floor(32,64,32,40,64)
    floor(32,64,40,64,32)
    floor(64,128,32,64,64)
    floor(0,16,64,96,hasBed and 16 or 0)
    floor(16,64,64,96,16)
    floor(64,96,64,88,32)
    floor(64,96,88,96,64)
    floor(96,112,64,96,96)
    floor(112,128,64,96,hasPlant and 96 or 112)
    fixtures.workstation(m)
    fixtures.television(m)
    fixtures.bookcase(m)
    fixtures.stairs(m)
    local rear=finish(m)
    m=Mesh.new(image)
    m.solids={}
    fixtures.table(m)
    if hasBed then fixtures.bed(m) end
    if hasPlant then fixtures.plant(m) end
    return rear,finish(m)
end
return B
