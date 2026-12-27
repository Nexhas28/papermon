-- Crystal's lab is one 10 x 12 cell room. Sample the live, palette-resolved
-- map throughout. The three objects on the counter belong to drawPeople.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local Lab={}
local Models=module("lab_models")

-- A background cell already includes the camera's foreshortening. Undo
-- it for floor spacing and actor anchors only. The models themselves
-- have measured physical depths. This leaves 32 clear projected rows
-- between the desk's feet and the near bookcases' feet.
function Lab.ground(z) return z/Mesh.indoorDepth end
local bedZ=Lab.ground(48)-32

function Lab.build(image)
    local rear,front=Mesh.new(image),Mesh.new(image)
    local function at(mesh,x,z) return Parts.at(mesh,nil,x/16,z/16,0,0) end
    local back=at(rear,0,0):localDepth(0,Lab.ground(1))
    -- Column five is clear from the back wall to the entrance. Restore
    -- the boards along their original scanlines. Keep the exit mat intact.
    for z=0,160,16 do
        for x=0,144,16 do
            back:top(x,x+16,z,z+16,0,80,math.max(16,z),16,16,1)
        end
    end
    back:top(0,160,176,192,0,0,176,160,16,1)
    back:front(0,96,0,16/Mesh.indoorRise,16,0,0,96,16,1)
    Models.shelves(at(rear,96,Lab.ground(32)-Models.shelfDepth),96,0)
    Models.bed(at(rear,0,bedZ))
    Models.computer(at(rear,32,Lab.ground(38)-16))

    Models.counter(at(front,96,Lab.ground(70)-16))
    Models.bin(at(front,144,Lab.ground(64)-16))
    local ranges={{60,#front.indices}}
    Models.desk(at(front,32,Lab.ground(96)-16))
    ranges[2]={96,#front.indices}
    Models.shelves(at(front,0,Lab.ground(128)-Models.shelfDepth),0,96)
    Models.shelves(at(front,96,Lab.ground(128)-Models.shelfDepth),96,96)
    ranges[3]={128,#front.indices}
    return rear,front,ranges
end

function Lab.project(point,wx,wz,healing)
    -- OBJ sprites sit four pixels above the cell baseline. Centre the
    -- painted starter items on the counter, leaving nearby NPCs alone.
    if wz==64 and (wx==104 or wx==120 or wx==136) then
        local x,y,scale=point(wx/16,Lab.ground(62)/16,Models.counterHeight/16)
        return x,y+12*scale,scale,scale
    end
    if healing and wx==14 and wz==24 then
        -- The host draws the lamp and all six lights in a single callback.
        -- Fit its vertical axis between the indicator (row 4) and the last
        -- pair (row 20). Its origin is row 8, four pixels below the lamp.
        local x,head,scale=point(wx/16,(bedZ+Models.bedDepth(4,Models.panelHeight))/16,Models.panelHeight/16)
        local _,foot=point(wx/16,(bedZ+Models.bedDepth(20))/16,Models.bedHeight/16)
        local vertical=(foot-head)/16
        return x,head+4*vertical,scale,vertical
    end
    local x,y,scale=point(wx/16,Lab.ground(wz)/16,0)
    return x,y,scale,scale
end

return Lab
