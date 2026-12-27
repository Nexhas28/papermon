-- Single-writer patch builder. Keep the current patch visible while a
-- neighboring one is assembled over several frames. Never suspend inside
-- a draw pass or with a modified graphics state. Swaps are atomic.
local mod,module=...
local Grid,Mesh,Terrain=module("grid"),module("mesh"),module("terrain")
local Camera=module("camera")
local Idle=module("idle")
local Instances=module("instances")
local Gates=module("gates")
local Water=module("water")
local Tiles=require("src.core.game3.tileset_native")
local World=require("src.core.game3.map")
local now=love.timer.getTime
local active,resource,spare,pending,lastDef
local room,roomMesh
local officeDepth
local recycled,held,indices
-- Rock this far beyond a streamed patch still supports the ridges in it.
local S={footing=8}
S.standingGrass=not mod or not mod.options or mod.options:get("standing_grass")~=false
-- How far the rock beyond a map follows its edge in the current view, and
-- how much its patches survey for that.
local sight,survey
local Outskirts=module("outskirts")
local margin,desktopStride=7.4,5
-- Limit the padded terrain before Grid adds complete spans, gatehouses
-- and the eight extra columns of material samples.
local routeCells,routeSpan=128*128,160
-- Start a quarter tile past the midpoint and leave another quarter
-- for the final upload before reaching the edge of the old patch.
local approach=margin-desktopStride*.5-.5
local function displacement(delta,padding)
    if not padding then return delta end
    return delta-math.max(-padding,math.min(padding,delta))
end
local function distance(g,x,z)
    return math.max(math.abs(displacement(x-g.cx,g.extraX)),math.abs(displacement(z-g.cz,g.extraZ)))
end

-- A zoomed-out town can use more sheets than the host normally keeps.
-- Reloading an evicted sheet for the next patch invalidates the visible
-- one, forcing a synchronous rebuild. Let the host expire pins once a
-- sheet leaves both patches. Never request an already evicted source.
local function pinSources(g)
    local pins=World.pinnedPairs
    if not pins then return end
    local stamp=now()
    for pair,ts in pairs(g.sources) do
        local host=g.hostPairs and g.hostPairs[pair] or pair
        if Tiles._pairs[host]==ts then pins[host]=stamp end
    end
end

local function intact(g,allowEdit)
    if g.layout~=g.def.midLayout or not allowEdit and g.revision~=g.layout._revision then return false end
    for l,rev in pairs(g.connections) do
        if (l._revision or 0)~=rev then return false end
    end
    if g.fringe then
        for layout,rev in pairs(g.fringe) do
            if (layout._revision or 0)~=rev then return false end
        end
    end
    for pair,ts in pairs(g.sources) do
        local current=Tiles._pairs[g.hostPairs and g.hostPairs[pair] or pair]
        if current and current~=ts then return false end
        -- A prepared batch retains its texture when the host evicts
        -- a distant source. A batch in progress must finish with it live.
        if not ts.image and not g.painted then return false end
    end
    return true
end
local function valid(g,def,rx,rz,world,allowEdit)
    if not g or g.def~=def or g.officeDepth~=officeDepth then return false end
    if not g.whole and (g.rx~=rx or g.rz~=rz) then return false end
    world=world or World.world
    if g.world~=world then
        if not g.connections or not g.offsets then return false end
        local count=0
        for _,entry in ipairs(world or {}) do
            local l=entry.def and entry.def.midLayout
            if l then
                if g.connections[l]==nil or g.offsets[l]~=Grid.key(entry.ox,entry.oy) then return false end
                count=count+1
            end
        end
        for _ in pairs(g.connections) do count=count-1 end
        if count~=0 then return false end
        g.world=world
    end
    return intact(g,allowEdit)
end

-- Keep the existing field through the first frame of a route change.
-- Both layouts must agree on the translation, all captured tile revisions
-- must still match, and the camera must be inside the normal patch margin.
local function crossing(g,def,x,z,rx,rz)
    if not g or not g.outdoor or g.def==def or g.rx~=rx or g.rz~=rz then return end
    local l=def.midLayout
    if not l or not g.offsets[l] or not intact(g) then return end
    for _,n in ipairs(World.world or {}) do
        if n.def==g.def and g.offsets[l]==Grid.key(-n.ox,-n.oy) then
            local dx,dz=-n.ox,-n.oy
            return distance(g,x+dx,z+dz),dx,dz
        end
    end
end
-- Plan a single field for contiguous towns and routes. The host already
-- supplies their layouts in camera-relative coordinates, including the
-- next town beyond a short route. Favor a nearby exit, otherwise add
-- the cheapest link first. Reserve the remaining space for the next town.
local function district(def,rx,rz,px,pz)
    local l=def.midLayout
    local left,top,right,bottom=0,0,l.width,l.height
    local cx,cz,hx,hz
    for hop=1,2 do
        local best=math.huge
        local a,b,c,d
        for _,n in ipairs(World.world or {}) do
            local other=n.def and n.def.midLayout
            if other and (tonumber(n.def.mapType) or 1)<=3 then
                local x,z=n.ox,n.oy
                local u,v=x+other.width,z+other.height
                local across=(x==right or u==left) and z<bottom and v>top
                local along=(z==bottom or v==top) and x<right and u>left
                if across or along then
                    local x0,z0=math.min(left,x),math.min(top,z)
                    local x1,z1=math.max(right,u),math.max(bottom,v)
                    local w,h=math.ceil((x1-x0)/2),math.ceil((z1-z0)/2)
                    local cells=(2*(rx+w-10)+1)*(2*(rz+h-10)+1)
                    local gap=math.max(x-px,px-u,z-pz,pz-v,0)
                    local score=hop==1 and (gap<margin and gap or cells) or -other.width*other.height
                    if cells<=11700 and score<best and w>=10 and h>=10 then
                        best,a,b,c,d=score,x0,z0,x1,z1
                        cx,cz,hx,hz=x0+w,z0+h,w,h
                    end
                end
            end
        end
        if not a then break end
        left,top,right,bottom=a,b,c,d
    end
    -- Reserve the approaches to the other exits too. Grow all sides
    -- evenly, including the sampling border in the allocation budget.
    local west,east,north,south=0,0,0,0
    for _,n in ipairs(World.world or {}) do
        local other=n.def and n.def.midLayout
        if other and (tonumber(n.def.mapType) or 1)<=3 then
            local x,z=n.ox,n.oy
            local u,v=x+other.width,z+other.height
            if z<bottom and v>top then
                if u==left then west=math.max(west,other.width) end
                if x==right then east=math.max(east,other.width) end
            end
            if x<right and u>left then
                if v==top then north=math.max(north,other.height) end
                if z==bottom then south=math.max(south,other.height) end
            end
        end
    end
    for reach=2,math.min(40,math.max(west,east,north,south)),2 do
        local x0,z0=left-math.min(reach,west),top-math.min(reach,north)
        local x1,z1=right+math.min(reach,east),bottom+math.min(reach,south)
        local w,h=math.ceil((x1-x0)/2),math.ceil((z1-z0)/2)
        if w>70 or h>70 or (2*(rx+w-10)+1)*(2*(rz+h-10)+1)>19500 then break end
        if w<10 or h<10 then break end
        cx,cz,hx,hz=x0+w,z0+h,w,h
    end
    return cx,cz,hx,hz
end
local function geometry(g,interior)
    local m=Mesh.new(g.texture,g.x0,g.z0)
    if not interior then
        m.recycled=recycled
        -- The GPU has copied the index map. Give its array to just this
        -- writer, clearing the tail even if the new patch is smaller.
        if indices then
            m.indices,indices=indices,nil
            for i=1,#m.indices do m.indices[i]=nil end
        end
    end
    Terrain.draw(m,g)
    if m.hasGlass or #m.indices>768 then m:partition(g,8,S.compact)
    elseif not S.compact then m:reverse() end
    g:prepareContact()
    if not S.compact then Water.prepare(g) end
    g.still=Idle.room(g,m)
    return m
end
-- Switch at the midpoint on long routes and short edge shifts. When a
-- town needs about one stride, stay near its centre a little longer.
-- Leave ten cells for the next build plus the normal guard band.
local function threshold(stride,lo,hi)
    if hi-lo<=stride and hi-lo>stride*.5 then return math.max(stride*.5,stride-10) end
    return stride*.5
end
-- Fast-forward can leave just one draw per bike tile. Keep a bounded
-- stretch of the route ready, including the first few tiles across a seam
-- so the new origin has time to take over. A narrow street can spend its
-- unused width on length. Never multiply the allocation by game speed.
local function travel(def,x,z,pad)
    local l=def.midLayout
    local left,right,top,bottom=0,l.width,0,l.height
    for _,n in ipairs(World.world or {}) do
        local other=n.def and n.def.midLayout
        if other then
            if n.ox+other.width==0 then left=-12 end
            if n.ox==l.width then right=l.width+12 end
            if n.oy+other.height==0 then top=-12 end
            if n.oy==l.height then bottom=l.height+12 end
        end
    end
    -- At most 40 extra cells of radius across the two axes, counting
    -- the phone's existing padding. Leave five cells of the normal margin
    -- for travel, as on compact towns.
    local inset=5+pad
    local hx=math.max(inset,math.ceil((right-left)/2))
    local hz=math.max(inset,math.ceil((bottom-top)/2))
    local sx=math.min(hx,25+math.max(0,25-hz))
    local sz=math.min(hz,25+math.max(0,25-hx))
    local function axis(at,lo,hi,stride)
        local mid=math.floor((lo+hi)/2)
        lo,hi=math.min(mid,lo+stride),math.max(mid,hi-stride)
        -- When expanding the first field, favour the middle of town if
        -- the camera is already close. Never redirect a sliding window.
        if not (active.def==def and active.window) and math.abs(at-mid)<=threshold(stride,lo,hi) then at=mid end
        return math.max(lo,math.min(hi,at)),lo,hi
    end
    local cx,x0,x1=axis(x,left,right,sx)
    local cz,z0,z1=axis(z,top,bottom,sz)
    return {cx=cx,cz=cz,ex=sx-inset,ez=sz-inset,x0=x0,x1=x1,z0=z0,z1=z1,sx=sx,sz=sz}
end
-- Wait for half a full stride even when the last window on a route
-- only shifts a couple of cells. Otherwise a single step can swap it back.
local function nextCentre(at,centre,stride,lo,hi)
    local offset=threshold(stride,lo,hi)
    if at-centre>offset then return math.min(centre+stride,hi) end
    if centre-at>offset then return math.max(centre-stride,lo) end
    return centre
end
-- A route can take several times as long to build as a town patch. At
-- a connected exit, extend the last town patch two strides down the
-- road. Move its centre one stride so the town side stays covered.
local function exitReach(layout,x,z)
    local step=desktopStride
    for _,n in ipairs(World.world or {}) do
        local road=n.def and n.def.midLayout
        if road and tonumber(n.def.mapType)==3 then
            if x>=n.ox and x<n.ox+road.width then
                if n.oy+road.height==0 and math.abs(z)<=step then return 0,-step end
                if n.oy==layout.height and math.abs(z-n.oy)<=step then return 0,step end
            end
            if z>=n.oy and z<n.oy+road.height then
                if n.ox+road.width==0 and math.abs(x)<=step then return -step,0 end
                if n.ox==layout.width and math.abs(x-n.ox)<=step then return step,0 end
            end
        end
    end
    return 0,0
end
-- Use the same padded size to choose a crossing and to build the field.
-- Leave four tiles beyond a desktop route for the return crossing.
local function residentSize(layout,rx,rz,desktop)
    local cx,cz=math.floor(layout.width/2),math.floor(layout.height/2)
    local edge=desktop and 3 or 5
    local padX,padZ=math.max(0,cx-edge),math.max(0,cz-edge)
    local w,h=2*(rx+padX)+1,2*(rz+padZ)+1
    local fits=w*h<=8000
    if desktop then fits=w*h<=routeCells and math.max(w,h)<=routeSpan end
    return fits,cx,cz,padX,padZ
end
local function construct(def,x,z,rx,rz,checkpoint,interior,maps,window)
    -- A paced build must not mix two views.
    local far,ring=sight,survey
    local started=not checkpoint and now()
    -- Budget the actual padded grid. A 48x40 town on the Brick needs
    -- 87x81 cells; larger layouts still stream as the camera moves.
    local extraX,extraZ=0,0
    local inset,resident=0,false
    local mapType=tonumber(def.mapType) or 1
    local outdoor=mapType<=3
    -- Keep a bounded desktop route in one field. On a narrow road even
    -- a turn across its width can otherwise discard a nearly built patch.
    local desktop=not S.compact and not S.mobile
    if window then
        x,z,extraX,extraZ=window.cx,window.cz,window.ex,window.ez
        resident=window.x0==window.x1 and window.z0==window.z1
    elseif (desktop and mapType==3) or (S.compact and outdoor) then
        local layout=def.midLayout
        local fits,cx,cz,padX,padZ=residentSize(layout,rx,rz,desktop)
        local inside=math.abs(x-cx)<=cx and math.abs(z-cz)<=cz
        if desktop then
            -- A seamless step changes maps before the player lands.
            -- The rounded camera can still be one tile past the edge.
            inside=x>=-1 and x<=layout.width+1 and z>=-1 and z<=layout.height+1
        end
        if fits and inside then
            local mx,mz,hx,hz
            if S.compact and not checkpoint then mx,mz,hx,hz=district(def,rx,rz,x,z) end
            if mx then
                -- Leave 14/15 cells beyond the playable area at Brick scale.
                x,z,extraX,extraZ,inset=mx,mz,hx-5,hz-5,5
            else
                extraX,extraZ=padX,padZ
                x,z=cx,cz
            end
            resident=extraX+extraZ>0
        end
    elseif desktop and outdoor then
        local dx,dz=exitReach(def.midLayout,x,z)
        x,z=x+dx,z+dz
        extraX,extraZ=math.abs(dx),math.abs(dz)
    end
    -- Keep the survey beyond a route's ends so its hills match the
    -- connected towns. Only the compact resident field skips that ring.
    local wide=outdoor and (not S.compact or not resident) and ring or nil
    -- Use the same connection reach for initial and streamed patches.
    -- Short routes can put several more layouts inside the camera bounds.
    local fringe
    if maps and World.computeWorld and outdoor then
        local l=def.midLayout
        local reachX=rx+extraX-inset+(wide or 0)-math.min(x,l.width-1-x)
        local reachZ=rz+extraZ-inset+(wide or 0)-math.min(z,l.height-1-z)
        -- The two far shores of a lake can be four connections apart.
        fringe=World.computeWorld(maps,World.current,4,math.max(0,reachX),math.max(0,reachZ))
        Gates.extend(fringe,maps,World.current,def)
    end
    if checkpoint and (window or extraX+extraZ>0) then
        -- The first checkpoint publishes the grid to pending checks, which
        -- need the camera reach and padding rather than the padded build.
        local inner=checkpoint
        checkpoint=function(g,force)
            if not g.extraX then g.rx,g.rz,g.extraX,g.extraZ,g.resident=rx,rz,extraX,extraZ,resident end
            return inner(g,force)
        end
    end
    local g=Grid.new(def,x,z,rx+extraX-inset,rz+extraZ-inset,checkpoint,S.compact,fringe,inset>0,maps,nil,wide)
    if not g then return end
    if S.standingGrass and desktop and not interior and g.outdoor and love.graphics and love.graphics.drawInstanced then
        g.sward=module("lawn").select(g,love.graphics)
    end
    g.officeDepth=officeDepth
    g.sight=far
    g.window=window
    if window or extraX+extraZ>0 then
        g.rx,g.rz,g.extraX,g.extraZ=rx,rz,extraX,extraZ
        g.resident=resident
    end
    -- All procedural variation follows the connected world, not the
    -- changing local map origin underneath a seamless scroll.
    g.originX,g.originZ=0,0
    if active and active.outdoor and g.outdoor then
        if active.def==def then
            g.originX,g.originZ=active.originX,active.originZ
        else
            for _,entry in ipairs(active.world or {}) do
                if entry.def==def then
                    g.originX=active.originX+entry.ox
                    g.originZ=active.originZ+entry.oy
                    break
                end
            end
        end
    end

    -- Streaming errors are handled by cancel(). Synchronous builds have
    -- no pending job to retire their grid if a generator fails.
    local m
    if checkpoint then
        m=geometry(g,interior)
    else
        local ok,result=pcall(geometry,g,interior)
        if not ok then g:release();error(result,0) end
        m=result
    end
    -- Only the inactive buffer may be written across checkpoints.
    if checkpoint then
        checkpoint(g)
        m.prepared=assert(m:upload(spare,g),"empty field mesh")
        if Instances.stage then Instances.stage(g) end
        if g.stage then g:stage() end
    else
        g.buildTime=now()-started
    end
    g.checkpoint=nil
    return g,m
end
local function start(def,x,z,rx,rz,maps,pad)
    local window=pad and travel(def,x,z,pad)
    local job={elapsed=0,window=window}
    -- At two draws per tile even the first slice matters. Only borrow
    -- a camera sample in the same map's coordinates.
    if not window and not S.mobile and not S.compact and active.def==def then
        job.x,job.z=active.cameraX,active.cameraZ
    end
    local function checkpoint(g,force)
        job.grid=g
        if job.untilTime~=math.huge and (force or now()>=job.untilTime) then
            -- Don't redirect a job after a sheet wait or its final upload.
            if force then
                job.locked=true
                if not g.sampled then job.waited=true end
            end
            pinSources(g)
            coroutine.yield()
        end
        return job.untilTime~=math.huge
    end
    job.thread=coroutine.create(function() return construct(def,x,z,rx,rz,checkpoint,false,maps,window) end)
    pending=job
end
local function cancel()
    if pending and pending.grid then pending.grid:release() end
    pending=nil
end
local function upload(g,m)
    Instances.upload(g)
    if m.prepared then
        resource:setTexture(nil)
        if spare and spare~=m.prepared then spare:release() end
        g.pendingMesh=nil
        spare=resource
        return m.prepared
    end
    return assert(m:upload(resource),"empty field mesh")
end
local function commit(g,m,world)
    if not g then return false end
    -- Epochs can change between the last coroutine checkpoint and
    -- upload. A rejected patch must not disturb any currently bound mesh.
    if not valid(g,g.def,g.rx,g.rz,world) then g:release(); return false end
    -- Instance streams and immediate uploads reuse active allocations.
    -- A failure can leave either half-updated even if the old camera is
    -- requested next. Discard all affected data before the native fallback.
    local ok,mesh=pcall(upload,g,m)
    if not ok then
        local old=active
        if resource then resource:release() end
        if spare then spare:release() end
        active,resource,spare=nil,nil,nil
        recycled,held,indices=nil,nil,nil
        Instances.discard()
        if old then old:release() end
        g:release()
        error(mesh,0)
    end
    if active then active:release() end
    active,resource=g,mesh
    -- Only streaming patches need a pool. A resident town or a room
    -- overlooking a second grid keeps any live triangles via its cells.
    if g.resident or g.whole or g.overlook then
        recycled,held,indices=nil,nil,nil
    else
        recycled,held=m:recycle(held)
        -- Bound the spare array to about 1 MiB of index slots.
        indices=#m.indices<=131072 and m.indices or nil
    end
    return true
end
-- A pending grid staged before a display reset lost its atlas and mask.
local function paint(g,force)
    g:paint(force or g.stale)
    g.stale=nil
    pinSources(g)
end
local function mobileBudget(dist,limit,speed,budget,cost)
    -- Four ticks per tile on a bike can become two draws per tile under
    -- load. Allow longer slices at that pace or after a sheet delay.
    local cap=math.max(.008,math.min(.022,speed*(pending.waited and .064 or .056)))
    local estimate=math.max(.072,active.buildTime)
    -- Around a corner the distance to the old centre can stay constant.
    -- Leave time for the next patch to catch up on the new axis.
    if speed>0 and dist==pending.distance and pending.elapsed+.008>=active.buildTime then
        return cap
    elseif speed>.25 then
        return math.max(budget,math.min(cap,math.max(cost,2*estimate)*speed/4))
    elseif pending.waited then
        return math.max(budget,math.min(cap,math.max(cost,2*active.buildTime)*speed/6))
    end
    -- Aim to finish ordinary builds within four tiles. While the previous
    -- estimate holds, give the CPU another tile and a half on slower devices.
    if pending.elapsed<=active.buildTime then
        cap=math.min(cap,math.max(.010,active.buildTime*speed/5.5))
    end
    local lead=math.max(1,math.min(4,limit-dist-2))
    return math.max(.0015,math.min(cap,math.max(estimate,pending.elapsed+.012)*speed/lead))
end
local function desktopBudget(dist,limit,speed,budget,cost)
    -- Smooth repeated draws and skipped ticks. Aim to finish a patch as
    -- expensive as the slowest recent one over a full approach.
    local peak=active.peak or active.buildTime
    -- Include the extra strip on an approaching town patch in the
    -- estimate. A plain patch can otherwise underestimate the last one.
    local g=pending.grid
    if g and g.extraX and not g.resident and not active.extraX then
        peak=peak*(1+g.extraX/g.rx)*(1+g.extraZ/g.rz)
    end
    local pace=pending.speed and (pending.speed+speed)*.5 or speed
    pending.speed=pace
    local slice=peak*pace/approach
    -- A late start or a sheet wait can leave fewer draws. As the edge
    -- approaches, divide the unfinished work (at least 12 ms for the
    -- tail) over those draws. Keep the normal pace on a sideways step.
    if pending.distance and dist>pending.distance then
        local remainingTiles=math.max(.25,pace,limit-dist-.25)
        slice=math.max(slice,math.max(peak-pending.elapsed,.012)*pace/remainingTiles)
    end
    return math.max(budget,math.min(.006,cost*speed/4),math.min(.022,slice))
end
local function windowBudget(x,z)
    -- distance() stays zero through the overlap. Pace these builds
    -- by actual travel per draw, including on low-refresh phones.
    local step=pending.x and math.max(math.abs(x-pending.x),math.abs(z-pending.z)) or 0
    local cost=active.peak or active.buildTime
    local cap=S.mobile and .022 or .008
    local budget
    local w,target=active.window,pending.window
    if w and pending.grid and active.def==pending.grid.def then
        -- Budget only the unfinished work over the actual overlap on
        -- each sliding axis. Time waiting on a sheet consumes overlap,
        -- but a single long frame should not double the next slice.
        local overlap=math.huge
        if w.cx~=target.cx then overlap=w.sx-math.abs(x-w.cx) end
        if w.cz~=target.cz then overlap=math.min(overlap,w.sz-math.abs(z-w.cz)) end
        pending.rate=pending.rate and (pending.rate*3+step)*.25 or step
        local remaining=math.max(.020,cost+.012-pending.elapsed)
        budget=math.max(.002,math.min(cap,remaining*pending.rate/math.max(1,overlap)))
    else
        local lead=w and 12 or 5
        budget=math.max(.0032,math.min(cap,math.max(cost,pending.elapsed+.020)*step/lead))
    end
    return S.mobile and math.max(.004,budget) or budget
end
local function advance(dist,limit,x,z,world)
    -- Keep the normal budget near the centre. Spend a little more on
    -- each approach frame instead of deferring the backlog to the edge.
    local budget=S.compact and .0032 or .00112+math.max(0,dist-3)*.00056
    -- Pace the build at the camera's speed. Reserve at least 20 ms for
    -- stitching and upload, plus time lost waiting for a connected sheet.
    if pending.window then
        budget=windowBudget(x,z)
    elseif not S.compact and pending.x then
        -- Distance from the old centre can hold steady through a turn.
        local speed=math.max(math.abs(x-pending.x),math.abs(z-pending.z))
        -- A camera jump before the first draw is not a sustained speed.
        if not pending.distance and speed>.5 then speed=0 end
        local cost=math.max(active.buildTime,pending.elapsed*2,pending.elapsed+.020)
        if pending.waited then cost=cost+active.buildTime end
        if limit>margin then
            budget=mobileBudget(dist,limit,speed,budget,cost)
        else
            budget=desktopBudget(dist,limit,speed,budget,cost)
        end
    end
    pending.distance,pending.x,pending.z=dist,x,z
    local started=now()
    pending.untilTime=dist>=limit and math.huge or started+budget
    local ok,g,m=coroutine.resume(pending.thread)
    if not ok then cancel(); error(g) end
    pending.elapsed=pending.elapsed+(now()-started)
    if coroutine.status(pending.thread)=="dead" then
        if g then
            g.buildTime=pending.elapsed
            -- The next patch can hold more rock than this one. Keep the
            -- pace of the slowest that the map had lately.
            g.peak=math.max(g.buildTime,active.def==g.def and (active.peak or 0)*.97 or 0)
        end
        pending=nil
        commit(g,m,world)
    end
end
-- A cached interior borrows the local shadow targets while the outdoor
-- field stays resident.
function S.retains(g)
    return g==active or g==room
end
-- Never defer patch streaming or display an image from before a map edit.
function S.canReuse(def)
    if lastDef~=def then return false end
    local g=room and room.def==def and room or active
    return not pending and g and g.def==def and g.world==World.world and intact(g)
end
local function uploadRoom(g,m)
    Instances.upload(g,true)
    return assert(m:upload(),"empty room mesh")
end
local function releaseRoom()
    if not room then return end
    roomMesh:release()
    Instances.releasePrivate(room)
    room:release()
    room,roomMesh=nil,nil
end
function S.acquire(def,x,z,width,height,force,maps,requestedDepth,frameSpeed)
    -- The camera pitch changes the baked furniture. Key both the room
    -- cache and streamed grids by the requested projection.
    officeDepth=requestedDepth
    local entering=lastDef~=def
    -- An inactive atlas can miss both halves of a host animation swap.
    -- Replay its retained batches once, even if the image handle matches.
    if entering and room and lastDef==room.def then force=true end
    lastDef=def
    local rx=math.ceil(width*.73)+13
    local rz=math.max(22,math.ceil(height*1.22)+11)
    -- Dense phone patches can take hundreds of milliseconds. Give them
    -- seven more tiles of travel. Tall screens already have spare rows, so
    -- keep a full tile past the actor and shadow guard at the deadline.
    local pad=S.mobile and (tonumber(def.mapType) or 1)<=6 and 7 or 0
    local limit,safe=margin+pad,6+pad
    if pad>0 then
        rx=rx+pad
        rz=math.min(rz+pad,math.ceil(Camera.depthReach(height)+limit+1))
    end
    sight,survey=Outskirts.view(width,height,rx,rz,limit,S.footing,S.mobile or S.compact)
    local cx,cz=math.floor(x+.5),math.floor(z+.5)
    local l=def.midLayout
    -- Grow only streamed fields. The first draw after a warp, layout
    -- edit or resize keeps the normal synchronous work and memory bound.
    local stream=frameSpeed and not S.compact and (tonumber(def.mapType) or 1)<=6
        and x>=0 and x<=l.width and z>=0 and z<=l.height and (l.width>10 or l.height>10)
    local fast=stream and frameSpeed>1
    -- Keep the outdoor patch and its instance streams untouched during
    -- a visit indoors. Bound the second slot to a single small room.
    if tonumber(def.mapType)==8 and l.width<2*rx and l.height<2*rz and not Grid.coastal(def)
            and (S.compact or Grid.smallRoom(l)) then
        cancel()
        -- Only a draw can consume an edit. canReuse must still wake the
        -- renderer for every revision, even when the player stands still.
        local keep=valid(room,def,rx,rz,nil,true)
        if keep and room.revision~=l._revision then
            keep=room.primary=="network" and module("escalator")(room)
        end
        if not keep then
            local g,m=construct(def,cx,cz,rx,rz,nil,true,maps)
            if not g then return end
            local ok,mesh=pcall(uploadRoom,g,m)
            if not ok then
                Instances.releasePrivate(g)
                g:release()
                error(mesh,0)
            end
            releaseRoom()
            room,roomMesh=g,mesh
        end
        paint(room,force or entering)
        return room,roomMesh
    end
    if force and pending and pending.grid then pending.grid.stale=true end
    if not valid(active,def,rx,rz) then
        local dist,dx,dz=crossing(active,def,x,z,rx,rz)
        if dist then
            -- The host loads the map and its actors on the crossing frame.
            -- Leave that frame free of patch work when coverage permits.
            if entering and dist<=safe or S.compact and active.resident and dist<safe then
                if S.compact and active.resident then cancel() end
                paint(active,force)
                return active,resource,active:relative(dx,dz)
            end
            -- A sampled patch can finish in the old coordinate space.
            -- Restarting it at the boundary can lose the entire lead.
            local g=pending and pending.grid
            if g and g.sampled and g.def==active.def and g.world==active.world and intact(g)
                    and distance(g,x+dx,z+dz)<=math.min(dist,safe) then
                advance(dist,limit,x+dx,z+dz,active.world)
            else
                if g and (not valid(g,def,rx,rz) or distance(g,x,z)>safe) then cancel() end
                if not pending then
                    -- On departure aim inside the town. A patch centred on
                    -- the seam would already be due for another replacement.
                    if active.resident and not active.window and not S.compact and not S.mobile and not fast then
                        local old=active.layout
                        if dx==old.width then cx=math.max(cx,3)
                        elseif dx==-l.width then cx=math.min(cx,l.width-3) end
                        if dz==old.height then cz=math.max(cz,3)
                        elseif dz==-l.height then cz=math.min(cz,l.height-3) end
                    end
                    -- A wide approach can extend well across the seam. A
                    -- small destination patch may expire before it is ready.
                    local wide=fast or stream and active.window and dist<limit
                        and not (not S.mobile and tonumber(def.mapType)==3 and residentSize(l,rx,rz,true))
                    start(def,cx,cz,rx,rz,maps,wide and pad)
                end
                advance(dist,limit,x,z)
            end
            if active.def~=def then
                if distance(active,x+dx,z+dz)>=limit then return end
                paint(active,force)
                return active,resource,active:relative(dx,dz)
            end
        else
            -- A warp, tile edit, changed palette source or resized viewport
            -- must be reflected in the frame that requested it.
            cancel()
            if not commit(construct(def,cx,cz,rx,rz,nil,false,maps)) then return end
        end
    elseif not active.whole then
        local dist=distance(active,x,z)
        local stride=pad>0 and 9 or desktopStride
        local trigger=active.resident and 6 or stride*.5+.25
        local window=active.window
        local nx,nz
        if window then
            nx=nextCentre(x,window.cx,window.sx,window.x0,window.x1)
            nz=nextCentre(z,window.cz,window.sz,window.z0,window.z1)
        end
        if pending then
            local g=pending.grid
            -- A larger field can be centred farther inside a town while
            -- still covering the player all the way to its last row. Once
            -- expanded, redirect a slide if the player turns or reverses.
            local reach=pending.window and safe or math.min(dist,safe)
            -- A short stop at 1x need not commit us to a larger build.
            -- Give the regular patch its full lead if travel resumes.
            if pending.warming and not fast and dist>=trigger
                    or not valid(g,def,rx,rz) or distance(g,x,z)>reach
                    or window and pending.window and (nx~=g.cx or nz~=g.cz) then
                cancel()
            elseif not S.compact and not pending.window and dist==pending.distance and dist<=stride and not pending.locked then
                -- A sharp turn can leave no time for a second patch.
                -- Redirect once if the target is already behind us.
                -- Allow half a tile for rounding.
                local dx,dz=x-pending.x,z-pending.z
                local speed=math.max(math.abs(dx),math.abs(dz))
                if speed>0 and dx*(g.cx-x)+dz*(g.cz-z)<=0 then
                    local ahead=(dist-.5)/speed
                    cancel()
                    start(def,math.floor(x+dx*ahead+.5),math.floor(z+dz*ahead+.5),rx,rz,maps)
                    pending.locked=true
                end
            end
        end
        if dist>=limit and not pending then
            -- A single draw can skip an entire ordinary patch. If the
            -- camera has already done so, give the next draw more room.
            local replacement=fast and travel(def,cx,cz,pad)
            if not commit(construct(def,cx,cz,rx,rz,nil,false,maps,replacement)) then return end
        else
            if not pending and window then
                if nx~=window.cx or nz~=window.cz then start(def,nx,nz,rx,rz,maps,pad) end
            elseif not pending and stream and not active.resident then
                -- Use stationary draws at 1x to prepare for fast travel.
                -- A high-refresh display can repeat a single logic tick.
                local still=active.cameraX==x and active.cameraZ==z
                active.rest=still and (active.rest or 0)+1 or 0
                if fast or dist<trigger and active.rest>=3 then
                    start(def,cx,cz,rx,rz,maps,pad)
                    pending.warming=not fast
                end
            end
            -- Begin just past the midpoint. A reversal keeps the nearer
            -- patch instead of swapping backwards and rebuilding again.
            if not pending and not window and dist>=trigger then
                local ahead=math.max(0,stride/dist-1)
                -- Project from the nearest point of the covered area.
                -- Measuring from its centre overshoots on leaving a town
                -- exit, and the next frame cancels that distant target.
                local dx=displacement(x-active.cx,active.extraX)
                local dz=displacement(z-active.cz,active.extraZ)
                -- On a long stride, projecting a sideways offset after a
                -- turn can consume half the next patch's lead immediately.
                if pad>0 then
                    if math.abs(dx)<dist then dx=0 end
                    if math.abs(dz)<dist then dz=0 end
                end
                start(def,math.floor(x+dx*ahead+.5),math.floor(z+dz*ahead+.5),rx,rz,maps)
            end
            if pending then advance(dist,limit,x,z) end
        end
    end
    active.cameraX,active.cameraZ=x,z
    paint(active,force)
    return active,resource
end
function S.disposeField(release)
    cancel()
    releaseRoom()
    release(resource,spare)
    if active then active:release() end
    recycled,held,indices=nil,nil,nil
end
return S
