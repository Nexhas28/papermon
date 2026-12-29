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
local viewCache={}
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

-- Snapshot finalised revision and sheet maps into flat numeric arrays
-- once terrain construction and cropping finish so per-frame checks
-- avoid hash-table walks.
local function freezeChecks(g)
    if not g.batchList then return end
    local conns={}
    for l,rev in pairs(g.connections) do
        local n=#conns
        conns[n+1],conns[n+2]=l,rev
    end
    g._connList=conns
    if g.fringe then
        local fringe={}
        for layout,rev in pairs(g.fringe) do
            local n=#fringe
            fringe[n+1],fringe[n+2]=layout,rev
        end
        g._fringeList=fringe
    else
        g._fringeList=false
    end
    local sources={}
    local hostPairs=g.hostPairs
    for pair,ts in pairs(g.sources) do
        local n=#sources
        sources[n+1],sources[n+2]=hostPairs and hostPairs[pair] or pair,ts
    end
    g._sourceList=sources
end

-- A zoomed-out town can use more sheets than the host normally keeps.
-- Reloading an evicted sheet for the next patch invalidates the visible
-- one, forcing a synchronous rebuild. Let the host expire pins once a
-- sheet leaves both patches. Never request an already evicted source.
local function pinSources(g)
    local pins=World.pinnedPairs
    if not pins then return end
    local stamp=now()
    local pairsMap=Tiles._pairs
    local list=g._sourceList
    if list then
        for i=1,#list,2 do
            local host=list[i]
            if pairsMap[host]==list[i+1] then pins[host]=stamp end
        end
        return
    end
    local hostPairs=g.hostPairs
    for pair,ts in pairs(g.sources) do
        local host=hostPairs and hostPairs[pair] or pair
        if pairsMap[host]==ts then pins[host]=stamp end
    end
end

local function intact(g,allowEdit)
    if g.layout~=g.def.midLayout or not allowEdit and g.revision~=g.layout._revision then return false end
    local conns=g._connList
    if conns then
        for i=1,#conns,2 do
            if (conns[i]._revision or 0)~=conns[i+1] then return false end
        end
        local fringe=g._fringeList
        if fringe then
            for i=1,#fringe,2 do
                if (fringe[i]._revision or 0)~=fringe[i+1] then return false end
            end
        end
        local sources=g._sourceList
        local pairsMap=Tiles._pairs
        local painted=g.painted
        for i=1,#sources,2 do
            local ts=sources[i+1]
            local current=pairsMap[sources[i]]
            if current and current~=ts then return false end
            if not ts.image and not painted then return false end
        end
        return true
    end
    for l,rev in pairs(g.connections) do
        if (l._revision or 0)~=rev then return false end
    end
    if g.fringe then
        for layout,rev in pairs(g.fringe) do
            if (layout._revision or 0)~=rev then return false end
        end
    end
    local pairsMap=Tiles._pairs
    local hostPairs=g.hostPairs
    for pair,ts in pairs(g.sources) do
        local current=pairsMap[hostPairs and hostPairs[pair] or pair]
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
    Terrain.draw(m,g,g.checkpoint and active)
    -- All placements are known now. Build missing prototypes within
    -- the normal geometry slices, before the forced terrain upload yield.
    if g.checkpoint and Instances.stage then Instances.stage(g) end
    if m.hasGlass or #m.indices>768 then m:partition(g,8,S.compact)
    elseif not S.compact then m:reverse() end
    g:prepareContact()
    freezeChecks(g)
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
local function fitsTown(l)
    return math.max(5,math.ceil(l.width/2))+math.max(5,math.ceil(l.height/2))<=50
end
-- Fast-forward can leave just one draw per bike tile. Keep a bounded
-- stretch of the route ready, including the first few tiles across a seam
-- so the new origin has time to take over. A narrow street can spend its
-- unused width on length. Never multiply the allocation by game speed.
local function travel(def,x,z,pad,preview)
    local l=def.midLayout
    local world=preview and preview.world
    local heading=preview and preview.rush and preview
    local left,right,top,bottom=0,l.width,0,l.height
    for _,n in ipairs(world or World.world or {}) do
        local other=n.def and n.def.midLayout
        if other then
            if n.ox+other.width==0 then left=-12 end
            if n.ox==l.width then right=l.width+12 end
            if n.oy+other.height==0 then top=-12 end
            if n.oy==l.height then bottom=l.height+12 end
        end
    end
    -- On a fast approach the previous field already covers the entrance.
    -- Keep the road itself and any onward exit. Long roads that need to
    -- slide must retain the same bounds on every subsequent window.
    if heading and tonumber(def.mapType)==3 then
        local x0,x1=heading.dx<0 and left or 0,heading.dx>0 and right or l.width
        local z0,z1=heading.dz<0 and top or 0,heading.dz>0 and bottom or l.height
        if math.max(5,math.ceil((x1-x0)/2))+math.max(5,math.ceil((z1-z0)/2))<=50 then
            left,right,top,bottom=x0,x1,z0,z1
        end
    end
    -- At most 40 extra cells of radius across the two axes, counting
    -- the phone's existing padding. Leave five cells of the normal margin
    -- for travel, as on compact towns.
    local inset=5+pad
    local side,throughX,throughZ
    -- If the town itself fits, spend the radius on its streets before
    -- extending into neighbouring routes. A return trip should not slide
    -- the field back and forth just to retain two unused exits.
    if not S.mobile and (tonumber(def.mapType) or 1)<=2 then
        local w,h=math.max(inset,math.ceil(l.width/2)),math.max(inset,math.ceil(l.height/2))
        if w+h<=50 then
            throughX=left<0 and right>l.width
            throughZ=top<0 and bottom>l.height
            local remaining=50-w-h
            local reach=math.floor(remaining/2)
            local eastWest,northSouth=reach,reach
            -- A side road after a turn gives far less warning than the
            -- exit straight ahead. Put the spare travel there if unique.
            local lateral=math.min(6,remaining)
            if heading and remaining>0 and heading.dz~=0 and (left<0)~=(right>l.width) then
                eastWest,northSouth,side=lateral*2,remaining-lateral,"x"
            elseif heading and remaining>0 and heading.dx~=0 and (top<0)~=(bottom>l.height) then
                eastWest,northSouth,side=remaining-lateral,lateral*2,"z"
            end
            left,right=math.max(left,-eastWest),math.min(right,l.width+eastWest)
            top,bottom=math.max(top,-northSouth),math.min(bottom,l.height+northSouth)
        end
    end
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
    return {cx=cx,cz=cz,ex=sx-inset,ez=sz-inset,x0=x0,x1=x1,z0=z0,z1=z1,sx=sx,sz=sz,side=side,
        throughX=throughX,throughZ=throughZ,entrance=preview and active.def}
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
local function exitReach(layout,x,z,world)
    local step=desktopStride
    for _,n in ipairs(world or World.world or {}) do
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
local function construct(def,x,z,rx,rz,checkpoint,interior,maps,window,preview,lead)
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
                -- A well-covered town departure can use the same five
                -- tiles of the guard as a short travel window. Round up
                -- on odd layouts so both ends stay within five tiles.
                if preview and preview.roadOverlap and (layout.width>10 or layout.height>10) then
                    extraX=math.max(0,math.ceil(layout.width/2)-5)
                    extraZ=math.max(0,math.ceil(layout.height/2)-5)
                end
                x,z=cx,cz
            end
            resident=extraX+extraZ>0
        end
    elseif desktop and outdoor then
        local dx,dz=exitReach(def.midLayout,x,z,preview and preview.world)
        if lead and dx==0 and dz==0 then dx,dz=lead.x,lead.z end
        extraX,extraZ=math.abs(dx),math.abs(dz)
        if checkpoint then
            x,z=x+dx,z+dz
        elseif not active and mapType<=2 then
            -- On first load at an exit, keep the same reach outside and
            -- allow a second strip for a fast start into town. Later
            -- immediate rebuilds keep the normal allocation.
            x,z=x-dx,z-dz
            extraX,extraZ=extraX*2,extraZ*2
        end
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
        local id=preview and preview.id or World.current
        fringe=World.computeWorld(maps,id,4,math.max(0,reachX),math.max(0,reachZ))
        Gates.extend(fringe,maps,id,def)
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
    local g=Grid.new(def,x,z,rx+extraX-inset,rz+extraZ-inset,checkpoint,S.compact,fringe,inset>0,maps,nil,wide,
        checkpoint and active,preview)
    if not g then return end
    if S.standingGrass and not interior and g.outdoor and love.graphics and love.graphics.drawInstanced then
        g.sward=module("lawn").select(g,love.graphics,not desktop)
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
        -- Resident fields don't recycle CPU vertex or index arrays.
        -- Release them before a prepared neighbour waits at the seam.
        if g.resident then m={prepared=m.prepared} end
        if g.stage then g:stage() end
    else
        g.buildTime=now()-started
    end
    g.checkpoint=nil
    return g,m
end
local function travelCap(window,rx,rz)
    -- At one draw per bike tile a large travel window can exceed the
    -- available overlap. Allow up to 1 ms per thousand cells on desktop,
    -- capped at 12 ms. Small fields keep their ordinary 8 ms cap.
    local cells=(2*(rx+window.ex)+1)*(2*(rz+window.ez)+1)
    return math.min(.012,math.max(.008,cells*1e-6))
end
local function start(def,x,z,rx,rz,maps,pad,preview,lead)
    local window=pad and travel(def,x,z,pad,preview)
    local job={elapsed=0,window=window,preview=preview}
    if preview and preview.rush then
        job.cap=travelCap(window,rx,rz)
        if preview.turning and preview.gap>12 then
            -- Spread the extra work of the final twelve tiles over the
            -- approach and the first few cells of reserved overlap.
            local span=preview.gap+(preview.overlap and 6 or 0)
            if preview.overlap then job.exitCap=job.cap end
            job.cap=.008+(job.cap-.008)*12/span
        end
    end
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
    job.thread=coroutine.create(function()
        local g,m=construct(def,x,z,rx,rz,checkpoint,false,maps,window,preview,lead)
        -- A prepared neighbour still belongs to the spare buffer. Only
        -- the real crossing can validate its world and publish its mesh.
        if g and job.preview then
            job.ready=true
            coroutine.yield()
        end
        return g,m
    end)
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
    -- A directional street starts a tile earlier. Spread its work over
    -- that extra tile as well, retaining the deadline correction below.
    local slice=peak*pace/(pending.street and approach+1 or approach)
    -- A nearly complete prediction may be leaving a much larger town.
    -- Carry the normal preview budget across the seam. The remaining
    -- distance below can still demand a larger slice near the guard.
    if pending.arrived and pace<=.25 then
        -- Crossing the map boundary doesn't consume the full town
        -- overlap. Keep the smaller slices until its last dozen draws.
        local covered=pending.roadOverlap and limit-dist>=12*pace
        slice=math.min(slice,covered and .006 or .008)
    end
    -- A late start or a sheet wait can leave fewer draws. As the edge
    -- approaches, divide the unfinished work (at least 12 ms for the
    -- tail) over those draws. Keep the normal pace on a sideways step.
    if pending.distance and dist>pending.distance then
        local remainingTiles=math.max(.25,pace,limit-dist-.25)
        slice=math.max(slice,math.max(peak-pending.elapsed,.012)*pace/remainingTiles)
    end
    return math.max(budget,math.min(.006,cost*speed/4),math.min(.022,slice))
end
local function windowBudget(x,z,dist)
    -- distance() stays zero through the overlap. Pace these builds
    -- by actual travel per draw, including on low-refresh phones.
    local step=pending.x and math.max(math.abs(x-pending.x),math.abs(z-pending.z)) or 0
    local cost=active.peak or active.buildTime
    local cap=S.mobile and .022 or step>.5 and pending.cap or .008
    if pending.cap and step>.5 then
        if pending.exitCap and dist>0 then
            -- We've left the extra strip. Restore the normal budget
            -- before the guard forces completion.
            cap=pending.exitCap
        elseif not active.window and not pending.arrived then
            -- Keep some frame time free during a cold expansion while
            -- the initial strip still covers several steps ahead. Catch
            -- up at the usual rate after a turn or a decoder delay.
            local dx,dz=x-pending.x,z-pending.z
            if pending.waited then
                -- A decoder delay can consume half the strip. Recover
                -- another millisecond once the camera leaves it.
                cap=math.max(cap,dist>0 and .011 or .010)
            elseif dz==0 and (active.extraX or 0)-math.abs(x-active.cx)>=3
                or dx==0 and (active.extraZ or 0)-math.abs(z-active.cz)>=3 then
                -- A large expansion needs most of the available draws.
                -- Leave 1.5 ms of its cap free for other work while
                -- the strip still fits. Smaller windows keep 9 ms.
                cap=math.min(cap,math.max(.009,cap-.0015))
            end
        end
    end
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
        local lead=(w or pending.warming and not S.mobile) and 12 or 5
        -- Use stationary fast-forward draws to finish the initial
        -- expansion before the first step towards an exit.
        local minimum=pending.cap and .006 or pending.warming and not S.mobile and .005 or .0032
        budget=math.max(minimum,math.min(cap,math.max(cost,pending.elapsed+.020)*step/lead))
    end
    return S.mobile and math.max(.004,budget) or budget
end
local function advance(dist,limit,x,z,world,started)
    -- Keep the normal budget near the centre. Spend a little more on
    -- each approach frame instead of deferring the backlog to the edge.
    local budget=S.compact and .0032 or .00112+math.max(0,dist-3)*.00056
    -- Pace the build at the camera's speed. Reserve at least 20 ms for
    -- stitching and upload, plus time lost waiting for a connected sheet.
    if pending.preview then
        -- Ease off on long approaches, especially for smaller fields.
        -- Retain the full budget after losing draws to a sheet wait.
        local p=pending.preview
        local step=pending.x and math.max(math.abs(x-pending.x),math.abs(z-pending.z))
            or math.max(math.abs(p.dx),math.abs(p.dz))
        budget=(p.turning or p.gap<=12) and pending.cap or .008
        if pending.exitCap and not pending.waited and p.gap<=12 and p.gap>5 then
            -- A long turn has a reserved strip beyond the seam and
            -- a separate catch-up cap there. Use the ordinary approach
            -- slice for the middle of the turn, as on a straight exit.
            budget=math.min(budget,.008)
        elseif p.earlyTown and step>0 and step<=.25 and p.gap>=8*step then
            -- The longer approach covers a short decoder wait as well.
            -- Keep the extra headroom while generating the street mesh.
            budget=p.gap>=30*step and .005 or .006
        elseif not pending.waited and not p.turning and step>0 then
            local remaining=p.gap+(p.roadOverlap or 0)
            if p.overlap and p.gap>5 then
                budget=math.min(budget,.008)
            elseif p.roadOverlap and step<=.25 and remaining>=30*step then
                -- With enough overlap to finish on the other side,
                -- leave headroom during the allocation-heavy floor pass.
                budget=.005
            elseif not pending.cap and remaining>=20*step or pending.cap and pending.cap<=.009 and p.gap>12 then
                budget=.006
            end
        end
    elseif pending.window then
        budget=windowBudget(x,z,dist)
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
    started=started or now()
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

-- Only predict along an actual shared edge. A turn, a warp or an
-- ambiguous junction must leave the single worker free for the camera.
local function approachMap(x,z,rx,rz,maps,fast)
    if not active.cameraX or not World.computeWorld or not World.WORLD_HOPS
            or (tonumber(active.def.mapType) or 8)>3 then return end
    local dx,dz=x-active.cameraX,z-active.cameraZ
    local step=math.max(math.abs(dx),math.abs(dz))
    if step==0 or step>1 or dx~=0 and dz~=0 then return end
    local l=active.layout
    local ex=dx==0 and x or dx>0 and l.width or 0
    local ez=dz==0 and z or dz>0 and l.height or 0
    local gap=math.abs(ex-x)+math.abs(ez-z)
    -- Reserve the normal guard for a turn. Don't start a second map if
    -- the current one still needs a patch between here and the seam.
    local rush=fast and step>.5
    -- The unique side exit of a town is the only guess that gets a
    -- longer lead. A U-turn back to the entrance keeps the usual lead.
    local w=active.window
    local side=w and w.side
    local turning=rush and (dx~=0 and side=="x" or dz~=0 and side=="z")
    -- On a street with exits at both ends, ordinary trips across town
    -- point straight at a connection even when the player turns inland.
    local through=rush and w and (dx~=0 and w.throughX or dz~=0 and w.throughZ)
    local horizon=tonumber(active.def.mapType)==3 and 30 or turning and 24 or through and 15 or 18
    local early=not fast and active.resident and tonumber(active.def.mapType)==3 and step<=.25
    if gap>math.min(horizon,step*(early and 60 or 48)) or distance(active,ex,ez)>6 then return end
    local link
    for _,n in ipairs(active.world) do
        local other=n.def and n.def.midLayout
        if other and n.id and maps[n.id]==n.def and (tonumber(n.def.mapType) or 8)<=3 then
            local u,v=ex-n.ox,ez-n.oy
            if (dx>0 and u==0 or dx<0 and u==other.width) and v>=0 and v<other.height
                or (dz>0 and v==0 or dz<0 and v==other.height) and u>=0 and u<other.width then
                if link then return end
                link=n
            end
        end
    end
    if not link then return end
    local def=link.def
    -- A resident road has no patches left to schedule. Allow twelve
    -- more draws for the larger town field, including its cold sheets.
    local earlyTown=gap>48*step
    if earlyTown and (tonumber(def.mapType)>2 or not fitsTown(def.midLayout)) then return end
    -- This much of the exit is still covered by the current town. On
    -- a return journey a short reversal needn't allocate another atlas.
    local covered
    if not fast and w and active.resident then
        local overlap=dx~=0 and active.extraX-math.abs(ex-active.cx) or active.extraZ-math.abs(ez-active.cz)
        covered=math.max(0,overlap+margin-.5)
        if w.entrance==def and gap>math.max(24*step,48*step-covered) then return end
    end
    -- Never start a blocking sheet load for a guess.
    local tiles=Tiles._pairs[def.midLayout.pair or def.pair]
    if not tiles or not tiles.image then return end
    local world=World.computeWorld(maps,link.id,World.WORLD_HOPS,World._worldReachW,World._worldReachH)
    for _,back in ipairs(world) do
        if back.def==active.def and back.ox==-link.ox and back.oy==-link.oy then
            local cx,cz=math.floor(ex-link.ox+.5),math.floor(ez-link.oy+.5)
            -- A normal-speed approach along a resident road can give us
            -- a full forty draws. Build a fitting town once in that lead
            -- instead of replacing its streets at every turn.
            local town=active.resident and gap>=40*step and tonumber(def.mapType)<=2 and fitsTown(def.midLayout)
            local wide=fast or town or active.window and not (tonumber(def.mapType)==3 and residentSize(def.midLayout,rx,rz,true))
            local preview={id=link.id,world=world,ox=link.ox,oz=link.oy,dx=dx,dz=dz,rush=rush,gap=gap,turning=turning}
            preview.earlyTown=earlyTown
            -- The old town still covers part of the road after crossing.
            -- Count that time only for a long, steady approach to a
            -- resident road, reserving a draw for the host at the seam.
            if covered and not wide and tonumber(def.mapType)==3 and gap>=40*step and covered>=12*step then
                preview.roadOverlap=covered-step
            end
            -- A town window reaching well down the next road can start
            -- with smaller slices even if we first see the exit up close.
            preview.overlap=rush and w and (turning or gap<=12) and distance(active,ex+dx*10,ez+dz*10)<=6
            if not wide then
                cx=cx+(dx==0 and 0 or dx>0 and 3 or -3)
                cz=cz+(dz==0 and 0 or dz>0 and 3 or -3)
            end
            start(def,cx,cz,rx,rz,maps,wide and 0,preview)
            return preview
        end
    end
end

local function predict(x,z,rx,rz,maps,fast)
    -- Finding the exit and computing its connected layouts are part
    -- of the first slice, even before the builder coroutine starts.
    local started=now()
    local p=pending and pending.preview
    if p then
        local g=pending.grid
        local dx,dz=x-active.cameraX,z-active.cameraZ
        local still=dx==0 and dz==0
        p.rest=still and (p.rest or 0)+1 or 0
        if p.rest>=4 or not still and (dx*p.dx+dz*p.dz<=0 or dx*dz~=0)
                or not valid(g,maps[p.id],rx,rz,p.world) or distance(active,x,z)>6 then
            cancel()
            return
        end
        if still then pinSources(g); return true end
        p.gap=p.gap-math.abs(dx)-math.abs(dz)
    elseif not pending then
        p=approachMap(x,z,rx,rz,maps,fast)
    end
    if not p then return end
    if not pending.ready then advance(0,margin,x-p.ox,z-p.oz,nil,started) end
    if not pending then return end
    pinSources(pending.grid)
    return true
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
    local fixed=S.mobile or S.compact
    if viewCache.w~=width or viewCache.h~=height or viewCache.rx~=rx or viewCache.rz~=rz
        or viewCache.limit~=limit or viewCache.footing~=S.footing or viewCache.fixed~=fixed then
        sight,survey=Outskirts.view(width,height,rx,rz,limit,S.footing,fixed)
        viewCache.w,viewCache.h,viewCache.rx,viewCache.rz=width,height,rx,rz
        viewCache.limit,viewCache.footing,viewCache.fixed=limit,S.footing,fixed
    end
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
            local p=pending and pending.preview
            if p then
                if dx~=p.ox or dz~=p.oz or p.id~=World.current or not valid(pending.grid,def,rx,rz) then
                    cancel()
                else
                    pending.preview=nil
                    pending.arrived=true
                    pending.roadOverlap=p.roadOverlap
                    pending.grid.predicting=nil
                    -- The host consumes the first draw on the new map.
                    -- Don't charge the following slice for two steps.
                    if entering and dist<=safe then pending.x,pending.z=x,z end
                end
            end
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
        -- An extended street costs more to generate. Start a tile sooner
        -- by placing its near edge three tiles ahead instead of five.
        -- Adding one to the radius preserves the far edge and leaves
        -- four more draws at normal bike speed for the final upload.
        local street=stream and not fast and pad==0 and (tonumber(def.mapType) or 8)<=2
            and not active.window and not active.resident
        local stride=pad>0 and 9 or street and 3 or desktopStride
        local trigger=active.resident and 6 or stride*.5+.25
        local window=active.window
        if pending and pending.preview and (not maps or not frameSpeed) then cancel() end
        if maps and frameSpeed and active.outdoor and not S.mobile and not S.compact
                and predict(x,z,rx,rz,maps,fast) then
            active.cameraX,active.cameraZ=x,z
            paint(active,force)
            return active,resource
        end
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
                -- On a cold entrance the extended strip already covers
                -- both directions. Use its inner half for the same town
                -- warmup as a pause, still cancelling at the street trigger.
                local inside=street and active.extraX and fitsTown(l) and
                    (active.extraX>=2*desktopStride and math.abs(x-active.cx)<=desktopStride or
                     active.extraZ>=2*desktopStride and math.abs(z-active.cz)<=desktopStride)
                if fast or dist<trigger and (active.rest>=3 or inside) then
                    start(def,cx,cz,rx,rz,maps,pad)
                    if not S.mobile and frameSpeed>=4 then
                        pending.cap=travelCap(pending.window,rx,rz)
                        pending.x,pending.z=active.cameraX,active.cameraZ
                    end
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
                -- Extend along the measured heading. Moving the centre by
                -- exactly the added radius keeps the entire near side.
                local lead
                if street and active.cameraX then
                    local u,v=x-active.cameraX,z-active.cameraZ
                    if v==0 and u*dx>0 then lead={x=u>0 and 7 or -7,z=0}
                    elseif u==0 and v*dz>0 then lead={x=0,z=v>0 and 7 or -7} end
                end
                start(def,math.floor(x+dx*ahead+.5),math.floor(z+dz*ahead+.5),rx,rz,maps,nil,nil,lead)
                pending.street=street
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
