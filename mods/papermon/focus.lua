-- Work in projected pixels: the crop moves with the player's actual pose
-- even when the small-room camera is no longer locked to screen centre.
local FieldView=require("src.core.game3.field_view")
local Player=require("src.core.game3.player")
local _,module=...
local Targets=module("targets")
local Camera=module("camera")
local F={}
local crop,outdoorReady
local function behind(g,px,pz)
    if FieldView.hideActors or not Player.isVisible() then return false end
    for z=math.floor(pz),math.floor(pz)+9 do
        for x=math.floor(px-.82),math.floor(px+.82) do
            local t=g:at(x,z)
            if t and not t.void then
                if t.overhead then return true,true end
                if t.obstacle or g.building[g.key(x,z)] then return true end
                if z-pz<3.65 and g:blocked(x,z) then return true end
            end
        end
    end
    return false
end

function F.flashRadius()
    return FieldView.flashRadius() or -1
end

F.behind=behind

local framing={focus={0,0,0,0},near={0,0,0},mid={0,0,0},high={0,0,0},crown={0,0,0}}
local uCutout={0,0,0,0}
local function probe(out,camera,dx,dz,feet,height,w,h)
    local u,v,d=Camera.project(camera,dx,feet+height,dz)
    out[1],out[2],out[3]=.5+u/w,camera.originY+v/h,d
end
function F.project(g,camera,centre,focus,w,h,warm)
    local dx,dz=focus[1]-centre[1],focus[2]-centre[2]
    local feet=g:actorSurface(focus[1]-.5,focus[2]-.78)
    local body=g.outdoor and .72 or .83
    -- The submerged part of a bathing pose is clipped. Testing it
    -- for occlusion cuts a window through the bank in front of it.
    if g.springs then
        local c=g:at(math.floor(focus[1]),math.floor(focus[2]-.28))
        if c and c.beh==0x28 then
            feet=math.max(feet,c.plate or 0)
            dz=dz-.21
            body=.44
        end
    end
    local x,y,depth,unit=Camera.project(camera,dx,feet+body,dz)
    local cx,cy=w*.5+x,h*camera.originY+y
    -- Exact location and expected camera depth at a sample on the
    -- avatar. The post pass uses these probes to detect a blocked view.
    local r=math.ceil(camera[3]*1.98)
    local visible=cx+r>0 and cx-r<w and cy+r>0 and cy-r<h
    local peek,overhead
    if visible then peek,overhead=behind(g,focus[1],focus[2]) end

    -- Some drivers compile the two colour masks on their first draw.
    -- Exercise both once at field load, without opening a window in the
    -- foreground until the player actually walks behind an obstacle.
    -- A crop drawn indoors can use a different shader variant.
    local prepare=peek or (warm and visible and not outdoorReady)
    if prepare then crop=Targets.fit(crop,2*r,2*r,"nearest") end
    if prepare and warm then outdoorReady=true end
    local fc=framing.focus
    fc[1],fc[2],fc[3],fc[4]=cx,cy,unit,depth
    probe(framing.near,camera,dx,dz,feet,.185,w,h)
    probe(framing.mid,camera,dx,dz,feet,.58,w,h)
    probe(framing.high,camera,dx,dz,feet,1.02,w,h)
    probe(framing.crown,camera,dx,dz,feet,body*1.94,w,h)
    framing.target=prepare and crop or nil
    framing.reveal=peek
    framing.overhead=overhead
    framing.left=math.floor(cx)-r
    framing.top=math.floor(cy)-r
    framing.r=r
    return framing
end

function F.send(shader,frame,depth,cam)
    shader:send("subject",frame.focus)
    shader:send("probeFeet",frame.near)
    shader:send("probeMiddle",frame.mid)
    shader:send("probeHead",frame.high)
    shader:send("probeCrown",frame.crown)
    local side=frame.reveal and 2*frame.r or 0
    uCutout[1],uCutout[2],uCutout[3],uCutout[4]=frame.left,frame.top,side,frame.overhead and 1 or 0
    shader:send("cutout",uCutout)
    shader:send("inverseDistance",cam[4])
    shader:send("hasDepth",not not depth)
    shader:send("flashRadius",F.flashRadius())
end
function F.disposeField(release)
    release(crop)
end
return F
