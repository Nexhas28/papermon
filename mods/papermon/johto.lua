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
-- Where the current map lies among the connected ones walked through, so
-- clouds and shadow texels stay put when a connection is crossed.
local origin,spot={0,0},nil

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
end

-- Small rooms fit on the screen whole. Anything larger follows the player.
local function fits(g,scene)
    if scene.camera then return scene.camera=="room" end
    return scene.edge=="indoor" and g.w<=18 and g.h<=12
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
    local function point(x,z,lift)
        local dx,dy,_,unit=Camera.project(cam,x-focus[1],lift or 0,z-focus[2])
        return w/2+dx,h/2+dy,unit/16
    end
    canvas=G.newCanvas(w,h,{dpiscale=dpi})
    shader=shader or G.newShader(assert(mod:read("room.glsl")))
    shader:send("camera",cam)
    shader:send("centre",{w/2,h/2})
    project={focus=focus,cam=cam,span=span,ground=ground,w=w,h=h,width=width,height=height,level=level,dpi=dpi,point=point}
    return project
end

local function sameBlocks(a,b)
    if #a~=#b then return false end
    for i=1,#a do if a[i]~=b[i] then return false end end
    return true
end

-- Texture coordinates follow the live picture. Only a change to the layout,
-- or to the light a renderer may shape its trims by, needs new geometry.
local function current(entry,g)
    if entry.flat or entry.w~=g.w or entry.h~=g.h or entry.tileset~=g.tileset or entry.border~=g.border
        or entry.dark~=g.dark or entry.daytime~=g.daytime or entry.warps~=g.def.warps then return false end
    local layout=Scene.layout(g)
    if layout or entry.layout then return layout==entry.layout end
    return sameBlocks(g.blocks,entry.blocks)
end

-- Repeat the raised triangles of a base after the whole of it. The sun map
-- draws only those, so no floor is ever in it.
local serial=0
local function casters(m)
    local V,I=m.vertices,m.indices
    local total=#I
    for i=1,total,3 do
        local a,b,c=V[I[i]],V[I[i+1]],V[I[i+2]]
        if math.max(a[2],b[2],c[2])>.001 then
            local n=#I
            I[n+1],I[n+2],I[n+3]=I[i],I[i+1],I[i+2]
        end
    end
    return total,#I-total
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

local function matches(g,image)
    local w,h=image:getDimensions()
    return w==g.w*16 and h==g.h*16
end

-- Collect the connected maps in view. Build at most one of them per frame.
local function neighbours(world,room,out)
    local x,z=room.focus[1],room.focus[2]
    local dx,dz=room.width*.65,room.height*.8+2
    local built
    for _,nb in ipairs(world.neighbors or {}) do
        local ox,oz=nb.ox/16,nb.oy/16
        local w,h
        if nb.image then w,h=nb.image:getDimensions() end
        if w and ox<x+dx and oz<z+dz+2 and ox+w/16>x-dx and oz+h/16>z-dz then
            local entry=scenes[nb.id]
            if not (entry and entry.retry and entry.retry>tick) then
                local ok,err=pcall(function()
                    local g=assert(Grid.new(world,nb.id,nb.image),"no map data")
                    assert(matches(g,nb.image),"unexpected picture size")
                    if entry and current(entry,g) then return end
                    if not entry then entry=placeholder(g)
                    elseif not built then
                        built=true
                        entry=build(g)
                    end
                end)
                if not ok then
                    -- Leave the frame to the maps that do work and try later.
                    report("Connected map "..tostring(nb.id),err)
                    entry=scenes[nb.id]
                    if entry then entry.retry=tick+120 end
                end
            end
            if entry then
                entry.used=tick
                out[#out+1]={entry=entry,id=nb.id,image=nb.image,x=ox,z=oz,drawn=0,next=1}
            end
        end
    end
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
local function draw(mesh,image)
    G.setShader(pen)
    G.setDepthMode("less",true)
    mesh:setTexture(image)
    G.draw(mesh)
    mesh:setTexture()
    G.setDepthMode()
    G.setShader()
end

local function focusOn(room,x,z)
    shift[1],shift[2]=room.focus[1]-x,room.focus[2]-z
    shader:send("focus",shift)
end
local function lit(_,x,z) Light.at(x,z) end

-- Leave out border cells under a map, so the maps need no 'always' depth and
-- crowns south of them still overlap them.
local function drawBorder(room,image,maps)
    local patch,mesh=Scene.patch,border.mesh
    local x,z=room.focus[1],room.focus[2]
    local dx,dz=room.width*.65,room.height*.8+2
    local start,count=0,0
    local function flush()
        if count>0 then
            mesh:setDrawRange(start,count)
            draw(mesh,image)
        end
        count=0
    end
    for j=math.floor((z-dz)/patch)*patch,z+dz,patch do
        for i=math.floor((x-dx)/patch)*patch,x+dx,patch do
            local whole
            for _,map in ipairs(maps) do
                if i>=map.x and j>=map.z and i+patch<=map.x+map.entry.w and j+patch<=map.z+map.entry.h then whole=true break end
            end
            if not whole then
                move(room,i,j)
                -- Cells are consecutive in the index buffer, so kept runs share one draw.
                for _,c in ipairs(border.cells) do
                    local cx,cz,hidden=i+c[1],j+c[2],false
                    for _,map in ipairs(maps) do
                        if cx+1>map.x and cx<map.x+map.entry.w and cz+2>map.z and cz<map.z+map.entry.h then hidden=true break end
                    end
                    if hidden then flush()
                    elseif count==0 then start,count=c[3],c[4]
                    else count=count+c[4] end
                end
                flush()
            end
        end
    end
end

-- Follow a crossing from the last map to one that was connected to it.
local function settle(world,id)
    if spot and spot.id~=id then
        local step=spot.links[id]
        origin[1],origin[2]=step and origin[1]+step[1] or 0,step and origin[2]+step[2] or 0
        spot=nil
    end
    spot=spot or {id=id,links={}}
    for _,nb in ipairs(world.neighbors or {}) do
        local link=spot.links[nb.id] or {}
        link[1],link[2]=nb.ox/16,nb.oy/16
        spot.links[nb.id]=link
    end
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
    local key,datum={border and void and not border.flat and border.tileset..border.block or ""},0
    for i,map in ipairs(maps) do
        key[i+1]=map.entry.serial..":"..map.x..":"..map.z
        datum=math.min(datum,map.entry.datum)
    end
    Light.sun({room=room,x=x,z=z,lift=p and scene.lift and scene.lift(p.px+8,p.py+16)/16 or 0,
        edge=scene.edge,daytime=entry.daytime,origin=origin,datum=datum,windows=entry.windows,key=table.concat(key,"|")},function(program)
        pen,move=program,lit
        if void and not border.flat then drawBorder(room,void,maps) end
        for _,map in ipairs(maps) do
            local e=map.entry
            move(room,map.x,map.z)
            if e.base and e.casters>0 then
                e.base:setDrawRange(e.flatCount+1,e.casters)
                draw(e.base,map.texture)
                e.base:setDrawRange(1,e.flatCount)
            end
            if e.front then
                e.front:setDrawRange(1,e.ranges[#e.ranges].endIndex)
                draw(e.front,map.texture)
            end
        end
    end)
    return true
end

local function render(ctx,world,entry,room,dpi,maps)
    local scene=entry.scene
    -- Animated tiles are painted before the field canvas is bound.
    local reachX,reachZ=room.width*10.4+16,room.height*12.8+64
    for _,map in ipairs(maps) do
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
    if void then
        if shining then Light.sheet(void) end
        drawBorder(room,void,maps)
    end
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
    for i=#maps,1,-1 do
        local map=maps[i]
        if map.entry.base then
            move(room,map.x,map.z)
            if shining then Light.sheet(map.texture) end
            draw(map.entry.base,map.texture)
        end
    end
    -- Interleave scenery with the host's ordered billboards at their feet.
    local function through(z)
        for _,map in ipairs(maps) do
            local ranges,stop=map.entry.ranges,map.drawn
            while ranges[map.next] and (ranges[map.next].footPx+map.z*16<=z or z==math.huge) do
                stop=ranges[map.next].endIndex
                map.next=map.next+1
            end
            if stop>map.drawn then
                move(room,map.x,map.z)
                if shining then Light.sheet(map.texture) end
                map.entry.front:setDrawRange(map.drawn+1,stop-map.drawn)
                draw(map.entry.front,map.texture)
                map.drawn=stop
            end
        end
    end
    local function place(wx,wz)
        if scene.project then return scene.project(room.point,wx,wz,world) end
        local x,y,scale=room.point(wx/16,(scene.ground and scene.ground(wz) or wz)/16,scene.lift and scene.lift(wx,wz)/16 or 0)
        return x,y,scale,scale,1
    end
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
        local sx,sy=math.floor(-ctx.cam.x),math.floor(-ctx.cam.y)
        local feet={}
        if shining then
            for _,npc in ipairs(world.npcs or {}) do
                if npc.px and not npc.hiddenByMovement then feet[(npc.px+8)..","..(npc.py+16)]=true end
            end
        end
        world:drawPeople(1/dpi,function(fx,fy,body)
            local wx,wz=fx-sx,fy-sy
            G.push("all")
            G.origin()
            G.setColor(1,1,1,1)
            through(wz)
            G.pop()
            local x,y,scale,vertical,light=place(wx,wz)
            light=light or 1
            -- Ground everyone else like the player, in the light only.
            if feet[wx..","..wz] then
                feet[wx..","..wz]=nil
                G.push("all")
                G.origin()
                G.setColor(.12,.06,.10,.32*light)
                G.ellipse("fill",x,y-4*scale,6*scale,1.6*scale)
                G.pop()
            end
            G.push("all")
            G.setColor(light,light,light,1)
            G.translate(x,y)
            G.scale(scale,vertical)
            G.translate(-fx,-fy)
            body()
            G.pop()
        end)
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
    local g=Grid.new(world,id,world.mapImage)
    -- The host can still hold the last map's picture for a frame after a warp.
    if not g or not matches(g,world.mapImage) then return end
    local entry=scenes[id]
    if not entry or not current(entry,g) then entry=build(g) end
    entry.used=tick
    local dpi=Playfield.ratio()
    local whole=fits(g,entry.scene)
    local room
    if whole then room=prepare(ctx.width,ctx.height,g.w,g.h,ctx.level,dpi,entry.scene.ground or identity)
    else
        room=prepare(ctx.width,ctx.height,ctx.vw/16,ctx.vh/16,ctx.level,dpi)
        local z=ctx.cam.y+ctx.vh/2
        room.focus[1]=(ctx.cam.x+ctx.vw/2)/16
        room.focus[2]=(entry.scene.ground and entry.scene.ground(z) or z)/16
    end
    local maps={{entry=entry,id=id,image=world.mapImage,x=0,z=0,drawn=0,next=1}}
    if not whole then neighbours(world,room,maps) end
    settle(world,id)
    local ok,err=Anim.protect(render,ctx,world,entry,room,dpi,maps)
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
