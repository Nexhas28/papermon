-- Gen 2 supplies a palette-resolved map image and a sorted billboard pass.
-- Keep both live so room decorations and sprite changes follow the host.
local mod,module=...
local Camera=module("camera")
local Mesh,Parts=module("mesh"),module("parts")
local Grid,Scene,Anim=module("crystal_grid"),module("crystal_scene"),module("crystal_anim")
local Light=module("crystal_light")
local Playfield=require("src.render.Playfield")
local G=love.graphics
local J={}
local canvas,shader,project,border
-- Uploaded scenes by map id. Neighbours keep theirs, so crossing a
-- connection or stepping back out of a house does not rebuild the town.
local scenes={}
local tick=0
local idle=900
local reported={}
local shift={0,0}
local plainFx,plainFz
-- Where the current map lies among the connected ones walked through, so
-- clouds and shadow texels stay put when a connection is crossed.
local origin,spot={0,0},nil
local layoutProbe,mapsPool,mapSlots={},{},{}
local casterState,geomState={n=-1},{n=-1}
local casterVersion,geomVersion=0,0
local sunReq={}
local castRoom,castMaps,castVoid
local npcX,npcY={},{}
local activeRoom,activeMaps,activeScene,activeWorld,activeShining,activeSx,activeSy,activeNpcCount

local function report(what,err)
    local line="[papermon] "..what..": "..tostring(err)
    if reported[line] then return end
    reported[line]=true
    print(line)
end

local function discard(entry,release)
    release(entry.base,entry.front)
end
local function free(...)
    for _,object in pairs({...}) do object:release() end
end

function J.disposeField(release)
    release(canvas,shader,border and border.mesh)
    for _,entry in pairs(scenes) do discard(entry,release) end
    canvas,shader,project,border,scenes,spot=nil,nil,nil,nil,{},nil
    plainFx,plainFz=nil,nil
    casterState.n,geomState.n=-1,-1
    casterVersion,geomVersion=casterVersion+1,geomVersion+1
end

-- Small rooms fit on the screen whole. Anything larger follows the player.
local function fits(w,h,scene)
    if scene.camera then return scene.camera=="room" end
    return scene.edge=="indoor" and w<=18 and h<=12
end

local function makePoint(cam,focus,w,h)
    return function(x,z,lift)
        local dx,dy,_,unit=Camera.project(cam,x-focus[1],lift or 0,z-focus[2])
        return w/2+dx,h/2+dy,unit/16
    end
end

local function prepare(w,h,width,height,level,dpi,ground)
    if project and project.w==w and project.h==h and project.width==width and project.height==height
        and project.level==level and project.dpi==dpi and project.ground==ground then return project end
    if canvas then canvas:release() end
    -- If the new canvas is refused, returning to the old size must not reuse this one.
    canvas,project=nil,nil
    local span=height
    if ground then
        -- A room with real depths reaches further than its own rows.
        local padding=ground(16)~=16 and level==1 and 2 or .6
        span=math.max(6+padding,height+padding,(width+1.6)*h/w)
    end
    local cam=Camera.new(nil,level==1 and 1 or 3,h/span,span)
    local focus={width/2,ground and ground(height*8)/16 or height/2}
    canvas=G.newCanvas(w,h,{dpiscale=dpi})
    if not shader then
        shader=G.newShader(assert(mod:read("room.glsl")))
        plainFx,plainFz=nil,nil
    end
    shader:send("camera",cam)
    shader:send("centre",{w/2,h/2})
    -- At survey zoom the near and far edges can be more than 55 cells
    -- away in view depth. Keep the usual precision for close views.
    local depthScale=math.min(.018,1/(span*.5+10))
    shader:send("depthScale",depthScale)
    -- A tilted view reaches furthest at its northern corners. Use the
    -- actual canvas aspect, and allow for crowns beyond the southern edge.
    local reachZ,reachX=Camera.reach(cam,span,span*w/h)
    project={focus=focus,cam=cam,span=span,ground=ground,w=w,h=h,width=width,height=height,level=level,dpi=dpi,
        depthScale=depthScale,reachX=reachX+1,reachZ=reachZ+3,
        point=makePoint(cam,focus,w,h)}
    return project
end

local function sameBlocks(a,b,count)
    for i=1,count do if (a[i] or 0)~=b[i] then return false end end
    return true
end

-- Texture coordinates follow the live picture. Only a change to the layout,
-- or to the light a renderer may shape its trims by, needs new geometry.
local function entryCurrent(entry,world,id,def,blocks,ts)
    local w,h=def.width*2,def.height*2
    local dark=def.palette=="PALETTE_DARK" and not (world.flashUsed and true or false)
    local daytime=world.daytime or "DAY"
    if entry.flat or entry.w~=w or entry.h~=h or entry.tileset~=def.tileset or entry.g.ts~=ts
        or entry.g.environment~=def.environment or entry.g.tilesetId~=def.tilesetId
        or entry.border~=(def.borderBlock or 0) or entry.dark~=dark
        or entry.daytime~=daytime or entry.warps~=def.warps then return false end
    layoutProbe.id,layoutProbe.w,layoutProbe.h,layoutProbe.blocks=id,w,h,blocks
    local layout=Scene.layout(layoutProbe)
    if layout or entry.layout then return layout==entry.layout end
    return sameBlocks(blocks,entry.blocks,def.width*def.height) and entry.g:neighboursCurrent(world)
end

-- Repeat the raised triangles of a base after the whole of it. The sun map
-- draws only those, so no floor is ever in it.
local serial=0
local function casters(m)
    local V,I=m.vertices,m.indices
    local total=#I
    local n=total
    for i=1,total,3 do
        local i1,i2,i3=I[i],I[i+1],I[i+2]
        if V[i1][2]>.001 or V[i2][2]>.001 or V[i3][2]>.001 then
            I[n+1],I[n+2],I[n+3]=i1,i2,i3
            n=n+3
        end
    end
    return total,n-total
end

-- The host can switch the entire void between trees and water on a
-- crossing. Append both sets of exposed banks after the shadow indices.
-- Only the matching range draws, without re-uploading either map.
local function appendRim(base,rim)
    if #rim.indices==0 then return end
    local v,i=#base.vertices,#base.indices
    for k,row in ipairs(rim.vertices) do base.vertices[v+k]=row end
    for k,index in ipairs(rim.indices) do base.indices[i+k]=v+index end
    return {i+1,#rim.indices}
end

local function upload(g,scene)
    local entry={g=g,scene=scene,ranges=scene.ranges,w=g.w,h=g.h,tileset=g.tileset,border=g.border,
        dark=g.dark,daytime=g.daytime,warps=g.def.warps,layout=Scene.layout(g),blocks={}}
    for i=1,g.def.width*g.def.height do entry.blocks[i]=g.blocks[i] or 0 end
    serial=serial+1
    entry.serial,entry.datum=serial,0
    for _,m in pairs({scene.base,scene.front}) do
        for _,v in ipairs(m.vertices) do entry.datum=math.min(entry.datum,v[2]) end
    end
    if scene.base then entry.flatCount,entry.casters=casters(scene.base) end
    if g.edgeMeshes then
        entry.wet=appendRim(scene.base,g.edgeMeshes.wet)
        entry.dry=appendRim(scene.base,g.edgeMeshes.dry)
        g.edgeMeshes=nil
    end
    entry.base=scene.base and #scene.base.indices>0 and scene.base:upload() or nil
    if scene.front and #scene.front.indices>0 then
        local ok,front=pcall(scene.front.upload,scene.front)
        if not ok then
            if entry.base then entry.base:release() end
            error(front,0)
        end
        entry.front=front
    end
    -- The vertices are on the GPU now, and the picture belongs to the host.
    entry.windows=Light.windows(g,scene.edge)
    scene.base,scene.front,g.image,g.cells=nil,nil,nil,{}
    if entry.base then
        entry.base:setTexture()
        if entry.flatCount>0 then entry.base:setDrawRange(1,entry.flatCount) end
    end
    if entry.front then entry.front:setTexture() end
    return entry
end

local function keep(id,entry)
    local old=scenes[id]
    scenes[id]=entry
    if old then discard(old,free) end
    return entry
end

local function build(g)
    if Scene.profile(g)=="land" then g.edgeMeshes={wet=Mesh.new(g.image),dry=Mesh.new(g.image)} end
    local result=Scene.build(g)
    if result.err then report("Crystal scenery of "..g.id,result.err) end
    if result.fallback then g.edgeMeshes=nil end
    return keep(g.id,upload(g,result.scene))
end

-- A connected map can wait for its scenery. Show its picture until then.
local function placeholder(g)
    local base=Mesh.new(g.image)
    Parts.at(base,nil,0,0):top(0,g.w*16,0,g.h*16,0,0,0,g.w*16,g.h*16,1)
    local entry=keep(g.id,upload(g,{base=base,ranges={},edge="outdoor"}))
    entry.flat=true
    return entry
end

local function matchesDims(w,h,image)
    local iw,ih=image:getDimensions()
    return iw==w*16 and ih==h*16
end

local function updateNeighbour(world,nb,entry,built)
    local g=assert(Grid.new(world,nb.id,nb.image),"no map data")
    if not entry then return placeholder(g),built end
    if not built then return build(g),true end
    return entry,built
end

local function pushMap(out,n,entry,id,image,x,z)
    local slot=mapSlots[n]
    if not slot then
        slot={}
        mapSlots[n]=slot
    end
    slot.entry,slot.id,slot.image,slot.x,slot.z,slot.drawn,slot.next,slot.texture=entry,id,image,x,z,0,1,nil
    out[n]=slot
    return n
end

-- Collect the connected maps in view. Build at most one of them per frame.
local function neighbours(world,room,out,n)
    local nbs=world.neighbors
    if not nbs or #nbs==0 then return n end
    local x,z=room.focus[1],room.focus[2]
    local dx,dz=room.reachX,room.reachZ
    local built
    for i=1,#nbs do
        local nb=nbs[i]
        local ox,oz=nb.ox/16,nb.oy/16
        local w,h
        if nb.image then w,h=nb.image:getDimensions() end
        if w and ox<x+dx and oz<z+dz+2 and ox+w/16>x-dx and oz+h/16>z-dz then
            local entry=scenes[nb.id]
            local def,blocks,ts=Grid.source(world,nb.id)
            -- A stale host picture must not hide the border underneath it,
            -- even if an earlier visit left a usable mesh in the cache.
            if not def or w~=def.width*32 or h~=def.height*32 then
                entry=nil
            elseif not (entry and entry.retry and entry.retry>tick) then
                if not (entry and entryCurrent(entry,world,nb.id,def,blocks,ts)) then
                    local ok,nextEntry,nextBuilt=pcall(updateNeighbour,world,nb,entry,built)
                    if ok then
                        entry,built=nextEntry,nextBuilt
                    else
                        -- Leave the frame to the maps that do work and try later.
                        report("Connected map "..tostring(nb.id),nextEntry)
                        entry=scenes[nb.id]
                        if entry then entry.retry=tick+120 end
                    end
                end
            end
            -- A deferred or failed rebuild may still have the old dimensions.
            if entry and entry.w*16==w and entry.h*16==h then
                entry.used=tick
                n=pushMap(out,n+1,entry,nb.id,nb.image,ox,oz)
            end
        end
    end
    return n
end

-- The host picks the block that fills the void, or none for black.
local function fill(world,g)
    if not world.borderCacheKey or not world.borderImageFor then return end
    local key,_,ts,id=world:borderCacheKey(g.id)
    local image=key and world:borderImageFor(g.id)
    local i=(id or 0)+1
    local block=image and ts and ts.blocks[i]
    if not block then return end
    local coll=ts.collision and ts.collision[i]
    local kind,height=Scene.borderKind(g.tileset,block,coll)
    if not border or border.kind~=kind or border.height~=height or border.tileset~=g.tileset then
        local mesh,cells=Scene.border(image,g.tileset,block,coll)
        local draw=mesh:upload()
        if border then border.mesh:release() end
        border={mesh=draw,cells=cells,kind=kind,height=height,tileset=g.tileset,
            casts=height>0 or kind=="fir" or kind=="oak" or kind=="bush" or kind=="rocks" or kind=="iceberg"}
        border.mesh:setTexture()
    end
    return image
end

-- The program in use and how it moves to a map: the plain one, the sun map's
-- or the lit one.
local pen,move
local function drawBound(mesh,image)
    mesh:setTexture(image)
    G.draw(mesh)
    mesh:setTexture()
end

local function focusOn(room,x,z)
    local fx,fz=room.focus[1]-x,room.focus[2]-z
    if plainFx~=fx or plainFz~=fz then
        plainFx,plainFz=fx,fz
        shift[1],shift[2]=fx,fz
        shader:send("focus",shift)
    end
end
local function lit(_,x,z) Light.at(x,z) end

-- Leave out border cells under a map, so the maps need no 'always' depth and
-- crowns south of them still overlap them.
local function drawBorder(room,image,maps,stateBound)
    local patch,mesh=Scene.patch,border.mesh
    local x,z=room.focus[1],room.focus[2]
    local dx,dz=room.reachX,room.reachZ
    local cells,nmaps=border.cells,#maps
    if border.kind=="void" then
        -- Intersect the view rays with the sky below the eaves. Lowering
        -- the plane moves its footprint north and widens it in perspective.
        local cam,drop=room.cam,-border.height/16
        local scale=1+drop*cam[4]/cam[1]
        dx,dz=dx*scale,dz*scale+drop*cam[2]/cam[1]
        nmaps=0
    end
    if not stateBound then G.setShader(pen);G.setDepthMode("less",true) end
    mesh:setTexture(image)
    for j=math.floor((z-dz)/patch)*patch,z+dz,patch do
        for i=math.floor((x-dx)/patch)*patch,x+dx,patch do
            local whole
            for m=1,nmaps do
                local map=maps[m]
                if i>=map.x and j>=map.z and i+patch<=map.x+map.entry.w and j+patch<=map.z+map.entry.h then whole=true break end
            end
            if not whole then
                move(room,i,j)
                local start,count=0,0
                -- Cells are consecutive in the index buffer, so kept runs share one draw.
                for ci=1,#cells do
                    local c=cells[ci]
                    local cx,cz,hidden=i+c[1],j+c[2],false
                    for m=1,nmaps do
                        local map=maps[m]
                        if cx+c[5]>map.x and cx<map.x+map.entry.w and cz+2>map.z and cz<map.z+map.entry.h then hidden=true break end
                    end
                    if hidden then
                        if count>0 then
                            mesh:setDrawRange(start,count)
                            G.draw(mesh)
                            count=0
                        end
                    elseif count==0 then start,count=c[3],c[4]
                    else count=count+c[4] end
                end
                if count>0 then
                    mesh:setDrawRange(start,count)
                    G.draw(mesh)
                end
            end
        end
    end
    mesh:setTexture()
    if not stateBound then G.setDepthMode();G.setShader() end
end

-- Follow a crossing from the last map to one that was connected to it.
local function settle(world,id)
    if spot and spot.id~=id then
        local step=spot.links[id]
        origin[1],origin[2]=step and origin[1]+step[1] or 0,step and origin[2]+step[2] or 0
        spot=nil
    end
    spot=spot or {id=id,links={}}
    local nbs=world.neighbors
    if nbs then
        for i=1,#nbs do
            local nb=nbs[i]
            local link=spot.links[nb.id]
            if not link then link={};spot.links[nb.id]=link end
            link[1],link[2]=nb.ox/16,nb.oy/16
        end
    end
end

local function bumpKey(state,patch,maps)
    local n=#maps
    local same=state.n==n and state.patch==patch
    if same then
        for i=1,n do
            local m,off=maps[i],i*3
            if state[off-2]~=m.entry.serial or state[off-1]~=m.x or state[off]~=m.z then
                same=false
                break
            end
        end
    end
    if not same then
        state.n,state.patch=n,patch
        for i=1,n do
            local m,off=maps[i],i*3
            state[off-2],state[off-1],state[off]=m.entry.serial,m.x,m.z
        end
        return true
    end
    return false
end

local function castCasters(program)
    pen,move=program,lit
    G.setShader(pen)
    G.setDepthMode("less",true)
    if castVoid and border.casts then drawBorder(castRoom,castVoid,castMaps,true) end
    for i=1,#castMaps do
        local map=castMaps[i]
        local e=map.entry
        if (e.base and e.casters>0) or e.front then
            move(castRoom,map.x,map.z)
            if e.base and e.casters>0 then
                e.base:setDrawRange(e.flatCount+1,e.casters)
                drawBound(e.base,map.texture)
                e.base:setDrawRange(1,e.flatCount)
            end
            if e.front then
                e.front:setDrawRange(1,e.ranges[#e.ranges].endIndex)
                drawBound(e.front,map.texture)
            end
        end
    end
    G.setDepthMode()
    G.setShader()
end

-- The host also billboards people from connected maps. Sample the scene
-- under the centre of their cell, using that map's local foot coordinates.
local function liftAt(maps,wx,wz)
    for i=1,#maps do
        local map=maps[i]
        local x,z=wx-map.x*16,wz-map.z*16
        local e=map.entry
        if x>=0 and x<e.w*16 and z>=8 and z<e.h*16+8 then
            return e.scene.lift and e.scene.lift(x,z) or 0
        end
    end
    return 0
end

-- Cast the shadows of everything in view. False keeps the plain shader.
local function lighting(world,entry,room,dpi,maps,void)
    local ready,err=Light.ready(room.w,room.h,dpi,tick)
    if not ready then
        if err then report("Crystal lighting",err) end
        return false
    end
    local scene,p=entry.scene,not world.peopleHidden and world.player
    local x,z=room.focus[1],room.focus[2]
    if p then x,z=(p.px+8)/16,(scene.ground and scene.ground(p.py+16) or p.py+16)/16 end
    local patch=void and border
    if bumpKey(casterState,patch and patch.casts and patch or nil,maps) then
        casterVersion=casterVersion+1
    end
    if bumpKey(geomState,patch,maps) then
        geomVersion=geomVersion+1
    end
    local datum=patch and math.min(0,patch.height/16) or 0
    for i=1,#maps do datum=math.min(datum,maps[i].entry.datum) end
    sunReq.room,sunReq.x,sunReq.z=room,x,z
    sunReq.lift=p and liftAt(maps,p.px+8,p.py+16)/16 or 0
    sunReq.edge,sunReq.daytime,sunReq.origin,sunReq.datum=scene.edge,entry.daytime,origin,datum
    sunReq.windows,sunReq.key,sunReq.geomKey=entry.windows,casterVersion,geomVersion
    castRoom,castMaps,castVoid=room,maps,void
    Light.sun(sunReq,castCasters)
    return true
end

-- Interleave scenery with the host's ordered billboards at their feet.
local function hasRangesThrough(z)
    for i=1,#activeMaps do
        local map=activeMaps[i]
        local nextRange=map.entry.ranges[map.next]
        if nextRange and (nextRange.footPx+map.z*16<=z or z==math.huge) then return true end
    end
    return false
end

local function through(z)
    local bound=false
    for i=1,#activeMaps do
        local map=activeMaps[i]
        local ranges,stop=map.entry.ranges,map.drawn
        while ranges[map.next] and (ranges[map.next].footPx+map.z*16<=z or z==math.huge) do
            stop=ranges[map.next].endIndex
            map.next=map.next+1
        end
        if stop>map.drawn then
            if not bound then
                G.setShader(pen)
                G.setDepthMode("less",true)
                bound=true
            end
            move(activeRoom,map.x,map.z)
            if activeShining then Light.sheet(map.texture) end
            map.entry.front:setDrawRange(map.drawn+1,stop-map.drawn)
            drawBound(map.entry.front,map.texture)
            map.drawn=stop
        end
    end
    if bound then
        G.setDepthMode()
        G.setShader()
    end
end

local function place(wx,wz)
    if activeScene.project then return activeScene.project(activeRoom.point,wx,wz,activeWorld) end
    local ground=activeScene.ground
    local x,y,scale=activeRoom.point(wx/16,(ground and ground(wz) or wz)/16,liftAt(activeMaps,wx,wz)/16)
    return x,y,scale,scale,1
end

local function drawBillboard(fx,fy,body)
    local wx,wz=fx-activeSx,fy-activeSy
    if hasRangesThrough(wz) then
        G.push("all")
        G.origin()
        G.setColor(1,1,1,1)
        through(wz)
        G.pop()
    end
    local x,y,scale,vertical,light=place(wx,wz)
    light=light or 1
    -- Ground everyone else like the player, in the light only.
    if activeNpcCount>0 then
        local hit=false
        for i=1,activeNpcCount do
            if npcX[i]==wx and npcY[i]==wz then
                hit=true
                npcX[i]=nil
            end
        end
        if hit then
            G.push("all")
            G.origin()
            G.setColor(.12,.06,.10,.32*light)
            G.ellipse("fill",x,y-4*scale,6*scale,1.6*scale)
            G.pop()
        end
    end
    G.push("all")
    G.setColor(light,light,light,1)
    G.translate(x,y)
    G.scale(scale,vertical)
    G.translate(-fx,-fy)
    body()
    G.pop()
end

local function render(ctx,world,entry,room,dpi,maps)
    local scene=entry.scene
    -- Animated tiles are painted before the field canvas is bound.
    local reachX,reachZ=room.reachX*16+16,room.reachZ*16+32
    for i=1,#maps do
        local map=maps[i]
        local x,z=(room.focus[1]-map.x)*16,(room.focus[2]-map.z)*16
        local image,err
        if room.ground then image,err=Anim.texture(world,map.id,map.image,0,0,entry.w*16,entry.h*16)
        else image,err=Anim.texture(world,map.id,map.image,x-reachX,z-reachZ,x+reachX,z+reachZ) end
        if err then report("Animated tiles of "..tostring(map.id),err) end
        map.texture=image
    end
    Anim.sweep()
    local void
    if not room.ground and scene.edge~="indoor" then
        local ok,image=pcall(fill,world,entry.g)
        if ok then void=image else report("Border of "..entry.g.id,image) end
    end
    local shining=not entry.dark and lighting(world,entry,room,dpi,maps,void)
    pen,move=shader,focusOn
    local actorView
    if shining then
        pen,actorView=Light.begin(canvas)
        move=lit
    else G.setCanvas({canvas,depth=true}) end
    G.setBlendMode("alpha")
    G.origin()
    G.setShader()
    G.setScissor()
    if entry.dark then G.clear(0,0,0,1,0,1) else G.clear(.055,.047,.085,1,0,1) end
    G.setColor(1,1,1,1)
    if scene.edge=="indoor" and not entry.dark then
        local bottom=(scene.ground and scene.ground(entry.h*16) or entry.h*16)/16
        local left,edge,pixel=room.point(0,bottom)
        local right=room.point(entry.w,bottom)
        G.setColor(.19,.13,.14,1)
        G.rectangle("fill",left,edge-1,right-left,3*pixel+1)
        G.setColor(.35,.25,.19,1)
        G.rectangle("fill",left,edge-1,right-left,pixel+1)
        G.setColor(1,1,1,1)
    end
    local baseBound=false
    if void then
        G.setShader(pen)
        G.setDepthMode("less",true)
        baseBound=true
        if shining then Light.sheet(void) end
        drawBorder(room,void,maps,true)
    end
    for i=#maps,1,-1 do
        local map=maps[i]
        if map.entry.base then
            if not baseBound then
                G.setShader(pen)
                G.setDepthMode("less",true)
                baseBound=true
            end
            move(room,map.x,map.z)
            if shining then Light.sheet(map.texture) end
            if map.entry.flatCount>0 then drawBound(map.entry.base,map.texture) end
            local rim=map.entry[void and border.kind=="water" and "wet" or "dry"]
            if rim then
                map.entry.base:setDrawRange(rim[1],rim[2])
                drawBound(map.entry.base,map.texture)
                if map.entry.flatCount>0 then map.entry.base:setDrawRange(1,map.entry.flatCount) end
            end
        end
    end
    if baseBound then
        G.setDepthMode()
        G.setShader()
    end
    activeRoom,activeMaps,activeScene,activeWorld,activeShining=room,maps,scene,world,shining
    if not world.peopleHidden then
        local tv=actorView and ctx.cathode
        if tv then tv.behind(actorView,ctx,dpi) end
        local p=world.player
        -- A dark cave shows no shadows, only the host's black palette.
        if not entry.dark and not (p.jumping or world.playerHidden or world.playerMasked or world:flyHides()) then
            local x,y,scale,_,light=place(p.px+8,p.py+16)
            G.setColor(.12,.06,.10,.32*(light or 1))
            G.ellipse("fill",x,y-4*scale,6*scale,1.6*scale)
            G.setColor(1,1,1,1)
        end
        -- drawPeople converts its scale to physical pixels before calling
        -- the billboard. Request one physical pixel per source pixel.
        G.scale(dpi,dpi)
        -- The host floors the camera offset at that scale, so undo the same integer offset.
        activeSx,activeSy=math.floor(-ctx.cam.x),math.floor(-ctx.cam.y)
        local n=0
        if shining and world.npcs then
            local npcs=world.npcs
            for i=1,#npcs do
                local npc=npcs[i]
                if npc.px and not (npc.hiddenByMovement or npc.jumping) then
                    n=n+1
                    npcX[n],npcY[n]=npc.px+8,npc.py+16
                end
            end
        end
        activeNpcCount=n
        world:drawPeople(1/dpi,drawBillboard)
        if tv then tv.sprites(actorView) end
    end
    G.origin()
    through(math.huge)
    if not shining then G.discard(false,true)
    else Light.finish() end
end

local function identity(z) return z end

function J.render(ctx)
    local world=ctx.state
    if not world or not world.map or not world:isCrystal()
        or not world.mapImage or world.bgOverlay or world.fade then return end
    tick=tick+1
    local id=world.map.id
    local def,blocks,ts=Grid.source(world,id)
    -- The host can still hold the last map's picture for a frame after a warp.
    if not def then return end
    local w,h=def.width*2,def.height*2
    if not matchesDims(w,h,world.mapImage) then return end
    local entry=scenes[id]
    if not entry or not entryCurrent(entry,world,id,def,blocks,ts) then
        local g=Grid.new(world,id,world.mapImage)
        if not g then return end
        entry=build(g)
    end
    entry.used=tick
    local dpi=Playfield.ratio()
    local whole=fits(w,h,entry.scene)
    local room
    if whole then room=prepare(ctx.width,ctx.height,w,h,ctx.level,dpi,entry.scene.ground or identity)
    else
        room=prepare(ctx.width,ctx.height,ctx.vw/16,ctx.vh/16,ctx.level,dpi)
        local z=ctx.cam.y+ctx.vh/2
        room.focus[1]=(ctx.cam.x+ctx.vw/2)/16
        room.focus[2]=(entry.scene.ground and entry.scene.ground(z) or z)/16
        -- Keep a climbing actor in frame on stacked cave terraces. Move
        -- the projection centre by the floor's apparent screen rise. The
        -- host's jump arc and the small ripple on a waterfall stay local.
        local scene,p=entry.scene,world.player
        if scene.followHeight and p and not world.peopleHidden then
            local y=scene.followHeight(p.px+8,p.py+16)
            room.focus[2]=room.focus[2]-y/16*room.cam[2]/room.cam[1]
        end
    end
    local n=pushMap(mapsPool,1,entry,id,world.mapImage,0,0)
    if not whole then n=neighbours(world,room,mapsPool,n) end
    for i=n+1,#mapsPool do mapsPool[i]=nil end
    settle(world,id)
    local ok,err=Anim.protect(render,ctx,world,entry,room,dpi,mapsPool)
    if not ok then error(err,0) end
    for key,old in pairs(scenes) do
        if tick-old.used>idle then
            scenes[key]=nil
            discard(old,free)
        end
    end
    return canvas
end
return J
