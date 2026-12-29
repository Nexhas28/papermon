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
    project={focus=focus,cam=cam,span=span,ground=ground,w=w,h=h,width=width,height=height,level=level,dpi=dpi,
        point=makePoint(cam,focus,w,h)}
    return project
end

local function sameBlocks(a,b)
    if #a~=#b then return false end
    for i=1,#a do if a[i]~=b[i] then return false end end
    return true
end

local function mapInfo(world,id)
    local map=world.map and world.map.id==id and world.map or nil
    local def=map and map.def or world.maps and world.maps[id]
    if not def or not def.width or not def.height or not def.blocks then return end
    local ts=map and map.tileset or world.tilesets and world.tilesets[def.tileset]
    if type(ts)~="table" or not ts.blocks then return end
    return def,map and map.blocks or def.blocks
end

-- Texture coordinates follow the live picture. Only a change to the layout,
-- or to the light a renderer may shape its trims by, needs new geometry.
local function entryCurrent(entry,world,id,def,blocks)
    local w,h=def.width*2,def.height*2
    local dark=def.palette=="PALETTE_DARK" and not (world.flashUsed and true or false)
    local daytime=world.daytime or "DAY"
    if entry.flat or entry.w~=w or entry.h~=h or entry.tileset~=def.tileset
        or entry.border~=(def.borderBlock or 0) or entry.dark~=dark
        or entry.daytime~=daytime or entry.warps~=def.warps then return false end
    layoutProbe.id,layoutProbe.w,layoutProbe.h,layoutProbe.blocks=id,w,h,blocks
    local layout=Scene.layout(layoutProbe)
    if layout or entry.layout then return layout==entry.layout end
    return sameBlocks(blocks,entry.blocks)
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

local function upload(g,scene)
    local entry={g=g,scene=scene,ranges=scene.ranges,w=g.w,h=g.h,tileset=g.tileset,border=g.border,
        dark=g.dark,daytime=g.daytime,warps=g.def.warps,layout=Scene.layout(g),blocks={}}
    for i,id in ipairs(g.blocks) do entry.blocks[i]=id end
    serial=serial+1
    entry.serial,entry.datum=serial,0
    for _,m in pairs({scene.base,scene.front}) do
        for _,v in ipairs(m.vertices) do entry.datum=math.min(entry.datum,v[2]) end
    end
    if scene.base then entry.flatCount,entry.casters=casters(scene.base) end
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
        entry.base:setDrawRange(1,entry.flatCount)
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
    local result=Scene.build(g)
    if result.err then report("Crystal scenery of "..g.id,result.err) end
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
    local def,blocks=mapInfo(world,nb.id)
    assert(def,"no map data")
    assert(matchesDims(def.width*2,def.height*2,nb.image),"unexpected picture size")
    if entry and entryCurrent(entry,world,nb.id,def,blocks) then return entry,built end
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
    local dx,dz=room.width*.65,room.height*.8+2
    local built
    for i=1,#nbs do
        local nb=nbs[i]
        local ox,oz=nb.ox/16,nb.oy/16
        local w,h
        if nb.image then w,h=nb.image:getDimensions() end
        if w and ox<x+dx and oz<z+dz+2 and ox+w/16>x-dx and oz+h/16>z-dz then
            local entry=scenes[nb.id]
            if not (entry and entry.retry and entry.retry>tick) then
                local def,blocks=mapInfo(world,nb.id)
                if not (entry and def and w==def.width*32 and h==def.height*32
                    and entryCurrent(entry,world,nb.id,def,blocks)) then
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
            if entry then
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
    local block=image and ts and ts.blocks[(id or 0)+1]
    if not block then return end
    if not border or border.tileset~=g.tileset or border.block~=id then
        if border then
            local old=border
            border=nil
            old.mesh:release()
        end
        local mesh,cells=Scene.border(image,g.tileset,block)
        local flat=true
        for _,c in ipairs(cells) do flat=flat and c[4]==6 end
        border={mesh=mesh:upload(),cells=cells,tileset=g.tileset,block=id,flat=flat}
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
    local dx,dz=room.width*.65,room.height*.8+2
    local cells,nmaps=border.cells,#maps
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
                        if cx+1>map.x and cx<map.x+map.entry.w and cz+2>map.z and cz<map.z+map.entry.h then hidden=true break end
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

local function bumpKey(state,hasBorder,bTileset,bBlock,maps)
    local n=#maps
    local same=state.n==n and state.hasBorder==hasBorder
        and state.bTileset==bTileset and state.bBlock==bBlock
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
        state.n,state.hasBorder,state.bTileset,state.bBlock=n,hasBorder,bTileset,bBlock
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
    if castVoid and not border.flat then drawBorder(castRoom,castVoid,castMaps,true) end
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
    local hasBorder=border~=nil and void~=nil
    local hasCasterBorder=hasBorder and not border.flat
    if bumpKey(casterState,hasCasterBorder,hasCasterBorder and border.tileset or nil,
        hasCasterBorder and border.block or nil,maps) then
        casterVersion=casterVersion+1
    end
    if bumpKey(geomState,hasBorder,hasBorder and border.tileset or nil,
        hasBorder and border.block or nil,maps) then
        geomVersion=geomVersion+1
    end
    local datum=0
    for i=1,#maps do datum=math.min(datum,maps[i].entry.datum) end
    sunReq.room,sunReq.x,sunReq.z=room,x,z
    sunReq.lift=p and scene.lift and scene.lift(p.px+8,p.py+16)/16 or 0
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
    local lift=activeScene.lift
    local x,y,scale=activeRoom.point(wx/16,(ground and ground(wz) or wz)/16,lift and lift(wx,wz)/16 or 0)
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
    local reachX,reachZ=room.width*10.4+16,room.height*12.8+64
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
    if shining then pen,move=Light.begin(canvas),lit else G.setCanvas({canvas,depth=true}) end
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
            drawBound(map.entry.base,map.texture)
        end
    end
    if baseBound then
        G.setDepthMode()
        G.setShader()
    end
    activeRoom,activeMaps,activeScene,activeWorld,activeShining=room,maps,scene,world,shining
    if not world.peopleHidden then
        local p=world.player
        -- A dark cave shows no shadows, only the host's black palette.
        if not entry.dark and not (world.playerHidden or world.playerMasked or world:flyHides()) then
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
                if npc.px and not npc.hiddenByMovement then
                    n=n+1
                    npcX[n],npcY[n]=npc.px+8,npc.py+16
                end
            end
        end
        activeNpcCount=n
        world:drawPeople(1/dpi,drawBillboard)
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
    local def,blocks=mapInfo(world,id)
    -- The host can still hold the last map's picture for a frame after a warp.
    if not def then return end
    local w,h=def.width*2,def.height*2
    if not matchesDims(w,h,world.mapImage) then return end
    local entry=scenes[id]
    if not entry or not entryCurrent(entry,world,id,def,blocks) then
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
