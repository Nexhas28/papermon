local _,module=...
local Mesh=module("mesh")
local Camera={}
local flatView,orthoView=2,3
local origin=.554
local outdoorHeight,indoorHeight=9.35,9.6

function Camera.compact(renderer,device)
    return renderer=="OpenGL ES" and device and device:find("GE8300",1,true)~=nil
end

-- A high-refresh panel can present between consecutive Game3 ticks.
-- Interpolate only a known, uniform one-cell step. Scripted arcs, warps
-- and custom movement tables keep their authoritative host positions.
function Camera.substep(actor,fraction)
    if not fraction or fraction<=0 or not actor.moving or actor.jumping or actor.jumpArc
        or actor.surfHopping or actor.dismounting or actor.spinning then return 0,0 end
    local frames=actor.stepFrames
    if frames~=16 and frames~=8 and frames~=4 and frames~=2 then return 0,0 end
    local tick=actor.progress
    if not tick or tick<0 or tick>=frames or not actor.cellX or not actor.cellY
        or not actor.targetX or not actor.targetY then return 0,0 end
    local dx,dy=actor.targetX-actor.cellX,actor.targetY-actor.cellY
    if math.abs(dx)+math.abs(dy)~=1 then return 0,0 end
    local speed=16/frames
    if actor.px~=actor.cellX*16+dx*tick*speed or actor.py~=actor.cellY*16+dy*tick*speed then return 0,0 end
    local step=math.min(fraction,1)*speed
    return dx*step,dy*step
end

-- Only scale the field buffers. Keep camera coverage, the UI and the
-- native overlay pass tied to the original viewport. A single slow frame
-- (including a map switch) must not cost a quality step.
local budgets={1024,832,704,608,528}
-- On smaller screens the top tier is native. Skip any step that saves
-- less than 10% of the pixels: changing size also rebuilds field targets.
local function nativeLevel(pixels)
    if not pixels or pixels>budgets[1]^2 then return end
    for i=#budgets,1,-1 do
        if budgets[i]^2>=pixels*.9 then return i end
    end
end
function Camera.budget(state,now,moving,cap,ctx)
    local pixels=ctx and ctx.width*ctx.height
    if state.cap~=cap or state.pixels~=pixels then
        if state.pixels~=pixels then
            state.pixels,state.nativeLevel=pixels,nativeLevel(pixels)
            state.level,state.walk=nil,nil
        end
        state.last,state.fastUntil,state.cap=nil,nil,cap
        state.stable=0
    end
    if state.nativeLevel==#budgets then return budgets[1] end
    -- Dense panels still start at roughly half a megapixel.
    local level=state.level or state.nativeLevel or 3
    if ctx and ctx.transition then state.walk=nil
    elseif moving then state.walk=now end
    -- At low frame rates the single stationary tick between two steps
    -- can take longer than the normal grace period. Keep that one gap.
    local active=state.walk and (now-state.walk<.08 or state.walk==state.last and now-state.walk<.25)
    local dt=state.last and now-state.last
    state.last=active and now or nil
    if not active or not dt or dt<=0 then
        state.time,state.frames,state.slow,state.stalled=0,0,false,false
    elseif moving and dt>.08 and not state.stalled then
        -- Ignore one hitch per window, but keep sampling even when
        -- consecutive frames take longer than 80 ms.
        state.stalled=true
    elseif moving then
        -- A brief stop between steps keeps the sample, but only walking
        -- frames can trigger a resize.
        state.time=state.time+math.min(dt,.08)
        state.frames=state.frames+1
        if state.time>=.24 then
            local rate=state.frames/state.time
            local target=cap and cap>0 and math.min(cap,60) or 60
            -- A fast panel can switch to 60 Hz without a cap change.
            -- Leave some margin while it has headroom, but accept steady 60.
            if rate>70 and (not cap or cap==0 or cap>60) then state.fastUntil=now+2 end
            local fast=state.fastUntil and now<state.fastUntil and math.abs(rate-60)>1
            local minimum=fast and target==60 and 66 or target*.965
            if rate<minimum then
                if state.slow and level<#budgets then
                    level=math.min(#budgets,level+(rate<target*.75 and 2 or 1))
                    -- Measure headroom again at the new resolution.
                    state.last,state.fastUntil=nil,nil
                end
                state.slow=true
                state.stable=0
            else
                state.slow=false
                -- Try a higher tier after sustained headroom. Even a
                -- display locked to the target gets a periodic retry.
                local best=state.nativeLevel or (rate>=90 and 1 or 3)
                if level>best then
                    state.stable=(state.stable or 0)+state.time*(rate>=90 and 3 or 1)
                    if state.stable>=45 then
                        level=level-1
                        state.stable=0
                        state.last=nil
                    end
                else
                    state.stable=0
                end
            end
            state.level=level
            state.time,state.frames,state.stalled=0,0,false
        end
    end
    if level==state.nativeLevel then return budgets[1] end
    return budgets[level]
end

function Camera.fieldSize(w,h,renderer,compact,budget)
    budget=budget or 1024
    if compact or renderer~="OpenGL ES" or w*h<=budget*budget then return w,h end
    local scale=budget/math.sqrt(w*h)
    return math.floor(w*scale+.5),math.floor(h*scale+.5)
end

-- A taller view fits more tiles. Widen the sharp band in world units
-- and reduce the blur step in screen units by the same ratio.
function Camera.lensScale(height,indoors)
    return math.min(1,(indoors and indoorHeight or outdoorHeight)/height)
end
-- The field lens spans 16.18 degrees vertically. Papermon
-- renders directly to the visible viewport, without Tilt's overscan.
local inverseFocal=2*math.tan(math.rad(16.18/2))
local function centreY(level)
    return level==orthoView and origin or .5
end

function Camera.officeDepth(primary,level)
    if primary==Mesh.officePair then
        if level==orthoView then return 14/16 end
        if level==flatView then return 1 end
    end
end

-- Follow the host camera in every room so walking and scripted pans
-- use the same offsets as the outdoor field.
function Camera.frame(ctx,layout,indoors)
    local x=(ctx.cam.x+ctx.vw*.5)/16
    local z=(ctx.cam.y+ctx.vh*.5)/16+.23
    local aspect=ctx.width/ctx.height
    local W,H=layout.trueWidth or layout.width,layout.trueHeight or layout.height
    local compact=indoors and W<=19 and H<=13
    local height=math.max(ctx.vh,ctx.vw/aspect)/16
    -- Preserve the near-edge zoom allowance of small perspective rooms.
    if compact and ctx.level==1 and W<=height*aspect then
        height=math.max(height,(W+.5)/aspect+(H-1)*.5*Mesh.indoorRise*inverseFocal)
    end
    return x,z,height*aspect,height
end

function Camera.new(grid,level,scale,height,out)
    local inverse=level==1 and inverseFocal/height or 0
    local cam=out or {}
    cam[1],cam[2],cam[3],cam[4]=Mesh.viewDepth(grid),Mesh.indoorRise,scale,inverse
    cam.originY=centreY(level)
    return cam
end

function Camera.depthReach(height)
    return height*.9+6
end

-- A desktop terrain patch includes several screens of padding. Packing
-- sprites all the way to its edge can force a synchronous load before
-- the host has even started warming that area. Keep the compact camera's
-- guard band for tall poses, shadows and reflections. Coordinates here
-- are map-local, before a connected view rebases the terrain.
function Camera.actorBounds(grid,x,z,width,height,out)
    if not grid.compact and (not grid.outdoor or grid.overlook or grid.climb) then return end
    local reachX,reachZ=width*.65+4,Camera.depthReach(height)
    local b=out or {}
    b.minX,b.maxX,b.minZ,b.maxZ=x-reachX,x+reachX,z-reachZ,z+reachZ
    return b
end

-- Match light.glsl for the focus probes. Input X/Z
-- and output pixels are relative to the camera's projection centre.
function Camera.project(cam,dx,y,dz)
    local s,c,scale,inverse=unpack(cam)
    local turn=cam.turn
    if turn then
        local ts,tc=turn[1],1-turn[2]
        dx,dz=tc*dx-ts*dz,ts*dx+tc*dz
    end
    y=y-(cam.lift or 0)
    local depth=dz*c+y*s
    local unit=scale/math.max(.25,1-depth*inverse)
    return dx*unit,(dz*s-y*c)*unit,depth,unit
end

function Camera.ground(cam,x,y)
    local s,c,scale,inverse=unpack(cam)
    local q=y/scale
    local slope=s+q*c*inverse
    if slope<=.05 then return end
    local dz=q/slope
    return x/scale*(1-dz*c*inverse),dz
end

-- A portrait field can see much farther north than either side. Keep
-- both projected edges inside light.glsl's .496 cutoff, including the
-- quarter-tile cache tolerance and half a snapped contact texel.
-- How far north of its centre a view sees the ground, and how far to either
-- side at its corners. A battle view tilted low can see past the horizon:
-- then as far as the patch reaches.
function Camera.reach(cam,height,width)
    local top,bottom=-height*cam[3]*cam.originY,height*cam[3]*(1-cam.originY)
    local _,north=Camera.ground(cam,0,top)
    local far=north and -north or Camera.depthReach(height)*2
    if not width then return far end
    local side=width*cam[3]*.5
    local a=Camera.ground(cam,side,top)
    local b=Camera.ground(cam,side,bottom)
    return far,math.max(a or far*width/height,b or width*.5)
end

function Camera.sunExtent(cam,width,height)
    local pixels=height*cam[3]
    local north=-Camera.reach(cam,height)
    local _,south=Camera.ground(cam,0,pixels*(1-cam.originY))
    local across=math.max(28,width*1.6)
    local extent=math.max(across,math.ceil((math.max(-north,south)+.5)/.49))
    if cam.turn then extent=math.ceil(extent*1.3) end
    return extent,across
end
return Camera
