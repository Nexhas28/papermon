local mod,module=...
local G=love.graphics
local Camera=module("camera")
local Scenery,Mesh,Actors=module("scenery"),module("mesh"),module("actors")
local Attachments=module("attachments")
local Instances=module("instances")
local Focus=module("focus")
local Water=module("water")
local Grid=module("grid")
local Player=require("src.core.game3.player")
local Runtime=require("src.core.game3.runtime")
local Doors=require("src.core.game3.doors")
local Weather=require("src.core.game3.field_weather")
local Effects=require("src.core.game3.field_effects")
local FieldFX=module("fieldfx")
local TimeOfDay=module("timeofday")
local sceneShader=assert(mod:read("light.glsl"))
local renderer,_,_,device=G.getRendererInfo()
local compact=Camera.compact(renderer,device)
Scenery.compact=compact
local mobile=renderer=="OpenGL ES" and not compact
Scenery.mobile=mobile
-- LÖVE's compatibility Texel overload demotes coordinates and depth
-- samples to mediump. Use native lookups for the scene and its lighting.
local language=mobile and G.getSupported().glsl3 and "#pragma language glsl3\n" or ""
local opaqueSource="#define COMPACT\n#define OPAQUE_PASS\n"
local opaque,daylight,scene,composite,mosaicShader
local fullScene,plainScene
local Heal=compact and require("src.core.game3.pokecenter_heal")
local Itemfinder=compact and require("src.core.game3.itemfinder")
local ShowMon=compact and require("src.core.game3.field_move_show_mon")
-- A failed module load never reaches disposeField. Record each allocation
-- before the next shader, filter or uniform operation can fail.
local startup={}
local function own(resource)
    startup[#startup+1]=resource
    return resource
end
local function pixelShader(name)
    local source=assert(mod:read(name..".glsl"))
    if name=="air" or name=="lens" or name=="coverage" then
        source=language..source
    end
    -- Phones already trade field resolution for frame rate. Keep their lens
    -- as cheap as before and resolve outlines on desktop graphics only.
    if not mobile and name=="lens" then source="#define RESOLVE_EDGES\n"..source end
    return own(G.newShader(source))
end
local light,blur,lens,air,shadow,coverage,contactMask,scratch,softMask,environment,combined
local Targets=module("targets")
local formats=G.getCanvasFormats(true)
-- Keep 24 height samples per tile across the district, including the
-- camera guard band. Moving shadows still resolve in a 32-tile window.
local heightFormat=formats.r16f and "r16f" or "normal"
local maskFormat=formats.rg8 and "rg8" or "normal"
local sunTargets={{"view",1,"linear",heightFormat},{"contact",3,"linear",maskFormat},
    {"scratch",3,"linear",maskFormat},{"soft",3,"linear",maskFormat}}
local function heightMap()
    return own(G.newCanvas(768,768,{dpiscale=1,format=heightFormat}))
end
local function shadowMask()
    local mask=own(G.newCanvas(256,256,{dpiscale=1,format=maskFormat}))
    mask:setFilter("linear","linear")
    return mask
end
local casters,moving,receivers,lastSun
local districtSpan=124
local district,localPatch={span=districtSpan},{span=48}
local currentSun,receiverExtent
local function selectSun(target)
    if currentSun==target then return end
    -- Publish all four canvases together. A failed allocation must not
    -- strand a partial district or mark it as ready on the next frame.
    local size=target.span*24
    local maps=Targets.group(target.maps,size,size,sunTargets)
    target.maps=maps
    if currentSun then currentSun.last=lastSun end
    currentSun,lastSun=target,target.last
    target.last=nil
    shadow,environment=maps.view,maps.view
    contactMask,scratch,softMask=maps.contact,maps.scratch,maps.soft
    coverage:send("texel",1/shadow:getWidth())
    casters:send("heights",shadow)
    casters:send("closeMask",contactMask)
    casters:send("softMask",softMask)
end
local function initialize()
    if compact then
        opaque=own(G.newShader(opaqueSource..sceneShader))
        daylight=own(G.newShader(opaqueSource.."#define DAYLIGHT\n"..sceneShader))
    end
    scene=own(G.newShader(compact and "#define COMPACT\n"..sceneShader or language..sceneShader))
    if mobile then
        -- The spray branch slows every fragment on Adreno, even on dry land.
        fullScene=scene
        plainScene=own(G.newShader(language.."#define NO_SPRAY\n"..sceneShader))
    end
    light=own(G.newShader(language.."#define SUN_PASS\n"..sceneShader))
    blur,coverage=pixelShader("blur"),pixelShader("coverage")
    if compact then
        -- Load the location banner's font before the first seamless crossing.
        require("src.ui.game3.frlg_font").measure("A")
        moving,receivers=shadowMask(),shadowMask()
        casters=pixelShader("casters")
    else
        combined=heightMap()
        shadow=combined
        shadow:setFilter("linear","linear")
        coverage:send("texel",1/shadow:getWidth())
        contactMask,scratch,softMask=shadowMask(),shadowMask(),shadowMask()
        lens,air=pixelShader("lens"),pixelShader("air")
        environment=heightMap()
        environment:setFilter("nearest","nearest")
    end
    mosaicShader=pixelShader("mosaic")
    composite=mobile and pixelShader("present")
    if not compact and Water.warmup then Water.warmup(sceneShader,language) end
    if Attachments.warmup then Attachments.warmup() end
    if Grid.warmup then Grid.warmup() end
    if Actors.warmup then Actors.warmup() end
end
local Sunmap=module("sunmap")

local Idle=module("idle")
local buffers,door,doorMesh,output,cached
local targets={{"view"},{"final"},{"ping",4},{"pong",4}}
if compact then
    targets={{"view"}}
elseif formats.depth24 then
    targets[#targets+1]={"depth",1,"nearest","depth24",true}
    -- lightingAt performs its own interpolation after the depth test.
    -- Desktop coordinates already hit the centres. On ES, preserve the
    -- driver's rounded linear samples before gathering them by index.
    targets[#targets+1]={"volume",4,mobile and "linear" or "nearest",formats.rgba16f and "rgba16f" or "normal"}
    if mobile and formats.rgba16f then targets[#targets+1]={"resolved",4,"nearest","rgba16f"} end
end
local grid,scenery
local unlit={0,0,0,0}
local function entrance(id,dx,dz)
    local a=Doors.getActiveAnim(id)
    if not a then return end
    local x,z=a.x+dx,a.y+dz
    local b=grid.building[grid.key(x,z)]
    if not b then return end
    door=door or Targets.fit(nil,16,32,"nearest")
    G.setCanvas(door)
    G.clear(0,0,0,0)
    -- The host culls against the animation's own map, not the shifted patch.
    Doors.draw(a.x*16,(a.y-1)*16,16,32)
    G.setColor(1,1,1,1)
    local m=Mesh.new(door)
    m.kind=15
    local y,p=b.doorHeight or 1.24,z+.946
    local tall=a.size=="1x2"
    if tall then y=y*2 end
    local base=(b.support or 0)+(grid.grade and grid.grade(p) or 0)
    m:quad({x,base+y,p},{x+1,base+y,p},{x+1,base,p},{x,base,p},0,tall and 0 or 1,1,tall and 2 or 1)
    doorMesh=m:upload(doorMesh)
    return doorMesh
end
local slopes={cave={-1.14,-.69},indoor={-.52,.34},outdoor={-.84,.48}}
local U={sheet={0,0},offset={0,0},res={0,0},step={0,0,0},
    crop={0,0},gridBounds={0,0,0,0},
    gameSize={0,0},pixel={0,0},viewSize={0,0},origin={0,0},volumeSize={0,0},
    centres={0,0,0,0},pose={0,0,0,0},focus={0,0},walker={0,0},centre={0,0},shadowCentre={0,0},
    mainBounds={minX=0,maxX=0,minZ=0,maxZ=0},shadowBounds={minX=0,maxX=0,minZ=0,maxZ=0},
    cutoutBounds={minX=0,maxX=0,minZ=0,maxZ=0},cam={0,0,0,0},actorBounds={}}
local function projection(shader,target,centre,slope,extent,time,shadowCentre,walker)
    if not compact or shader==light then
        if shader~=light then shader:send("centre",centre) end
        shader:send("shadowCentre",shadowCentre)
        -- The moving mask has no swaying foliage or grass deformation.
        if target~=moving then
            shader:send("walkAt",walker)
            shader:send("moment",time)
        end
    end
    if compact then
        local state=grid.projected
        if not state then state={};grid.projected=state end
        local last=state[shader]
        if last and last.target==target and last.extent==extent and last.x==slope[1] and last.z==slope[2] then return end
        state[shader]={target=target,extent=extent,x=slope[1],z=slope[2]}
    end
    shader:send("repeated",false)
    shader:send("extent",extent)
    if shader==scene or shader==plainScene or shader==light then
        U.sheet[1],U.sheet[2]=grid.texture:getDimensions()
        shader:send("sheetSize",U.sheet)
    end
    U.offset[1],U.offset[2]=grid.originX,grid.originZ
    shader:send("worldOffset",U.offset)
    shader:send("datum",grid.datum or 0)
    U.res[1],U.res[2]=target:getDimensions()
    shader:send("resolution",U.res)
    shader:send("sunSlope",slope)
end
local function pass(shader,target,centre,slope,extent,time,shadowCentre,walker,depth)
    if depth then G.setCanvas({target,depthstencil=depth})
    else G.setCanvas({target,depth=true}) end
    if shader==light then G.clear(0,0,0,1,0,1) else G.clear(.047,.06,.098,1,0,1) end
    G.setDepthMode("less",true)
    -- The compact field binds the opaque shader first, then the cutouts.
    if not compact or shader==light then G.setShader(shader) end
    G.setBlendMode("replace","premultiplied")
    projection(shader,target,centre,slope,extent,time,shadowCentre,walker)
end
local function scenerySun(centre,slope,extent,now,shadowCentre,walker,across)
    local halfX,halfZ=(across or extent)*.55,extent*.55
    local padX,padZ=math.abs(slope[1])*6,math.abs(slope[2])*6
    U.shadowBounds.minX,U.shadowBounds.maxX=shadowCentre[1]-halfX-padX,shadowCentre[1]+halfX+padX
    U.shadowBounds.minZ,U.shadowBounds.maxZ=shadowCentre[2]-halfZ-padZ,shadowCentre[2]+halfZ+padZ
    lastSun=nil
    pass(light,environment,centre,slope,extent,now%7200,shadowCentre,walker)
    Mesh.drawBounds(scenery,grid,U.shadowBounds.minX,U.shadowBounds.maxX,U.shadowBounds.minZ,U.shadowBounds.maxZ)
    Instances.draw(grid,light,false,true,U.shadowBounds)
    G.discard(false,true)
    return {grid=grid,time=now,centre={shadowCentre[1],shadowCentre[2]},slope=slope,
        extent=extent,across=across,paintVersion=grid.paintVersion}
end
local function movingSun(people,props)
    G.setShader(light)
    G.setBlendMode("lighten","premultiplied")
    -- Rooms use short floor silhouettes instead of a second sun cast.
    if people and grid.outdoor and not grid.cave then G.draw(people) end
    Instances.draw(props,light)
    G.setBlendMode("replace","premultiplied")
end
-- These passes replace every pixel. A tile GPU can start with empty
-- tiles instead of fetching the previous frame from external memory.
local function overwrite(target)
    G.setCanvas(target)
    if renderer=="OpenGL ES" then G.discard(true,false) end
end
-- Discarded half-float targets can retain NaNs on Adreno. Clear both
-- lighting passes before replacement so filtering cannot spread them.
local function beginLighting(target)
    G.setCanvas(target)
    if mobile then G.clear(0,0,0,1) end
end
local function soften(src,dst,x,y,side)
    overwrite(dst)
    G.setShader(blur)
    U.step[1],U.step[2],U.step[3]=x,y,side or 0
    blur:send("stepSize",U.step)
    G.draw(src,0,0,0,dst:getWidth()/src:getWidth(),dst:getHeight()/src:getHeight())
end
local function floorShadows(slope,extent)
    G.setDepthMode()
    overwrite(contactMask)
    G.setShader(coverage)
    local step,wide,diffusion=Sunmap.floorFilter(grid,extent)
    coverage:send("sunSlope",slope)
    coverage:send("datum",grid.datum or 0)
    coverage:send("diffusion",diffusion)
    G.draw(shadow,0,0,0,1/3,1/3)
    local side
    if mobile then step,side=Sunmap.maskFilter(step,contactMask:getWidth()) end
    soften(contactMask,scratch,step,0,side)
    soften(scratch,softMask,0,step,side)
    if wide then
        soften(softMask,scratch,wide,0)
        soften(scratch,softMask,0,wide)
    end
end
local function sunlight(centre,slope,extent,now,shadowCentre,walker,people,props,across,samePoses)
    local dynamic=props or people and grid.outdoor and not grid.cave
    if Sunmap.reusable(lastSun,grid,now,shadowCentre,slope,extent) and lastSun.across==across then
        if now-lastSun.time>=1/15 then lastSun.time=now end
        shadowCentre=lastSun.centre
        -- Indoor actors only cast contact stamps. Reuse the filtered
        -- masks if the previous frame contained no extra casters either.
        if not dynamic and lastSun.filtered then return shadowCentre end
        -- Reuse the combined map only after comparing the actual packed
        -- vertices and atlas. Water and foliage still draw at display rate.
        if samePoses and dynamic and lastSun.people==people and lastSun.props==(props and true) then return shadowCentre end
        if dynamic then
            light:send("moment",now%7200)
            light:send("walkAt",walker)
        end
    else
        lastSun=scenerySun(centre,slope,extent,now,shadowCentre,walker,across)
    end
    lastSun.filtered,lastSun.people,lastSun.props=nil,nil,nil
    G.setBlendMode("replace","premultiplied")
    if mobile and not dynamic then
        -- With no extra casters, sample the clean scenery directly.
        -- Match the combined map's filter for the floor, scene and air.
        if shadow~=environment then
            environment:setFilter("linear","linear")
            shadow=environment
        end
    else
        -- Copy exact heights before blending the moving casters with MAX.
        if shadow==environment then
            environment:setFilter("nearest","nearest")
            shadow=combined
        end
        beginLighting(shadow)
        G.setDepthMode()
        G.setShader()
        G.draw(environment)
        if dynamic then movingSun(people,props) end
    end
    floorShadows(slope,extent)
    lastSun.filtered=not dynamic
    if dynamic then lastSun.people,lastSun.props=people,props and true end
    return shadowCentre
end
local function resolveSun(centre,slope,extent,t,shadowCentre,walker,people,props)
    local scale=moving:getWidth()/softMask:getWidth()
    extent=extent*scale
    casters:send("window",Sunmap.window(lastSun,shadowCentre,scale))
    G.setCanvas(moving)
    G.clear(0,0,0,1)
    projection(light,moving,centre,slope,extent,t,shadowCentre,walker)
    movingSun(people,props)
    overwrite(receivers)
    G.setShader(casters)
    if receiverExtent~=extent then
        casters:send("radius",.076/extent)
        receiverExtent=extent
    end
    G.draw(moving)
    return extent
end
local function hasOverlay(ctx)
    if ctx.transition or Heal.isActive() or Itemfinder.isActive() or ShowMon.isActive() then return true end
    for _,a in ipairs(Effects._anims) do
        if a.kind=="flash" or a.kind=="sweet_scent" then return true end
    end
    return false
end
local function present(ctx,final,empty,frame,mask,tags,cam,centre)
    local w,h=ctx.width,ctx.height
    local scaled=mobile and (w~=final:getWidth() or h~=final:getHeight())
    local share=frame and (not mobile or empty and FieldFX.canShare())
    if share then
        if not scaled then return final end
        if frame.scaled then return frame.scaled end
    elseif frame then frame.scaled=nil end
    -- At native size a moving field already has a writable target. Keep
    -- the original composite for every overlay, including translucent ones.
    if mobile and (frame or scaled or not empty or mask) then
        output=Targets.fit(output,w,h)
        overwrite(output)
        G.setBlendMode("replace","premultiplied")
        if not mask and not empty then
            composite:send("overlay",ctx.worldCanvas)
            G.setShader(composite)
        end
        G.draw(final,0,0,0,w/final:getWidth(),h/final:getHeight())
        final=output
        if share then frame.scaled=output end
    end
    -- Masked overlays still need their own pass even on an empty field.
    if mask or not mobile and not empty and (not compact or hasOverlay(ctx)) then
        G.setBlendMode("alpha","premultiplied")
        G.setShader(mask)
        G.draw(ctx.worldCanvas,0,0,0,w/ctx.worldCanvas:getWidth(),h/ctx.worldCanvas:getHeight())
    end
    G.setShader()
    G.scale(w/ctx.vw,h/ctx.vh)
    G.setBlendMode("alpha")
    if tags then Actors.labels(ctx,tags,cam,centre) end
    Weather.draw(ctx.cam.x,ctx.cam.y,ctx.vw,ctx.vh)
    return final
end
local loadState={}
local frameCap,refresh,clock
if mobile then
    local function optional(name)
        local ok,api=pcall(require,"src.core."..name)
        if ok then return api end
    end
    frameCap,refresh,clock=optional("FrameCap"),optional("RefreshRate"),optional("FixedStep")
end
local motion={}
local function pacing(ctx,now)
    if not mobile then return end
    local cap=frameCap and frameCap.current
    local budget=Camera.budget(loadState,now,Player.moving,cap,ctx)
    local hz=refresh and refresh.hz and refresh.hz() or cap
    if not hz or hz<90 or cap and cap>0 and cap<90 then return budget end
    local phase=0
    if not ctx.transition and clock and clock.accum and clock.STEP and clock.STEP>0 then
        phase=clock.accum/clock.STEP
    end
    motion.phase=phase
    motion.x,motion.y=Camera.substep(Player,phase)
    return budget,motion
end
-- Pools and glass use dusk directly. Reset both passes when leaving the outdoors.
local noShade={0,0,0}
local function sendTimeOfDay(shader)
    shader:send("dusk",grid.outdoor and TimeOfDay.dusk() or 0)
    shader:send("timeShade",grid.outdoor and TimeOfDay.shade() or noShade)
end
local function applyMaterial(shader,ctx,cam,flash,radius)
    if not compact then
        shader:send("eyeLevel",cam.lift)
        shader:send("focus",U.focus)
    else
        shader:send("fieldCentres",U.centres)
        shader:send("fieldPose",U.pose)
        local last=grid.projected[shader]
        local stamp=grid.outdoor and TimeOfDay.stamp() or 0
        if last.level==ctx.level and last.scale==cam[3]
            and last.flash==flash and last.radius==radius and last.vw==ctx.vw and last.vh==ctx.vh
            and last.time==stamp then return end
        last.level,last.scale=ctx.level,cam[3]
        last.flash,last.radius,last.vw,last.vh=flash,radius,ctx.vw,ctx.vh
        last.time=stamp
    end
    shader:send("camera",cam)
    shader:send("originY",cam.originY)
    shader:send("cropOrigin",U.crop)
    shader:send("ao",grid.mask)
    if compact then shader:send("contactMask",receivers) end
    if shader~=daylight then
        shader:send("backgroundFlash",flash)
        shader:send("radiance",grid.glowMap or grid.mask)
        shader:send("lampPower",grid.glowMap and not grid.outdoor and 1 or 0)
        if compact then
            shader:send("flashRadius",radius)
            U.gameSize[1],U.gameSize[2]=ctx.vw,ctx.vh
            shader:send("gameSize",U.gameSize)
        end
    end
    U.gridBounds[1],U.gridBounds[2]=grid.x0,grid.z0
    U.gridBounds[3],U.gridBounds[4]=grid.x1-grid.x0+1,grid.z1-grid.z0+1
    shader:send("gridBounds",U.gridBounds)
    sendTimeOfDay(shader)
    shader:send("streetDepth",grid.overlook and grid.overlook.depth or 0)
    shader:send("indoors",grid.outdoor and 0 or 1)
    shader:send("cave",grid.cave and 1 or 0)
end
local function drawSceneBounds(bounds,ctx,view,centre,slope,extent,t,shadowCentre,walker,flash,radius,
        mosaic,background,fieldDepth,gate,attached,marks,people,props)
    local remaining
    if compact then
        local solid=grid.outdoor and flash==0 and radius<0 and daylight or opaque
        G.setShader(solid)
        projection(solid,view,centre,slope,extent,t,shadowCentre,walker)
        applyMaterial(solid,ctx,U.cam,flash,radius)
        Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,true)
        if not grid.manual then
            Instances.draw(grid,solid,false,false,bounds,true)
            remaining=false
        end
        G.setShader(scene)
    end
    local crop=bounds==U.cutoutBounds
    local plain=mobile and grid.hasSpray and not crop and plainScene
    if plain then
        projection(plain,background,centre,slope,extent,t,shadowCentre,walker)
        applyMaterial(plain,ctx,U.cam,flash,radius)
    end
    Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,false,crop,plain)
    if not compact then
        bounds.cam,bounds.centre,bounds.scale=U.cam,centre,U.cam[3]
        bounds.w,bounds.h=view:getDimensions()
    end
    Instances.draw(grid,scene,false,false,bounds,remaining)
    if mosaic>0 and bounds==U.mainBounds then
        FieldFX.mosaic(ctx,mosaic,mosaicShader,background,view,fieldDepth)
        G.setShader(scene)
    end
    G.setBlendMode("alpha")
    if gate then G.draw(gate) end
    if attached then G.draw(attached) end
    if marks then G.draw(marks) end
    if people then G.draw(people) end
    Instances.draw(props,scene,false,false,bounds)
    if grid.chunks and grid.chunks.hasGlass then
        G.setDepthMode("less",false)
        Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,"glass",crop)
        G.setDepthMode("less",true)
    end
end
local function sceneMaps(shader,reflected,displayLight,trayLight)
    shader:send("reflections",reflected or grid.mask)
    shader:send("shoreline",grid.water and grid.water.distance or grid.mask)
    shader:send("removeForeground",false)
    shader:send("displayLight",displayLight or unlit)
    shader:send("trayLight",trayLight or unlit)
    shader:send("contactHeight",grid.contactHeight or 2)
    shader:send("shadows",shadow)
    shader:send("coverageTexel",1/contactMask:getWidth())
    shader:send("contactMask",contactMask)
    shader:send("softMask",softMask)
end
local function selectScene(reflected,displayLight,trayLight)
    -- Unpartitioned meshes have no material summary. Keep all effects.
    if mobile then scene=grid.hasSpray==false and plainScene or fullScene end
    sceneMaps(scene,reflected,displayLight,trayLight)
    if mobile and grid.hasSpray then sceneMaps(plainScene,reflected,displayLight,trayLight) end
end
local function render(ctx)
    local sess=Runtime.getSession()
    local def=sess and ctx.game.data.maps[sess.map]
    if not def or not def.midLayout or not Player.px then return end
    local now=love.timer.getTime()
    local flash=Effects.bgFlashAlpha() or 0
    G.origin()
    G.setColor(1,1,1,1)
    G.setShader()
    G.setScissor()
    G.setDepthMode()
    G.setMeshCullMode("none")
    FieldFX.prepare(ctx)
    local empty=mobile and FieldFX.emptyOverlay(ctx)
    local mosaic=FieldFX.mosaicLevel()
    local budget,movement=pacing(ctx,now)
    local frame,prior
    local eligible=flash==0 and mosaic==0 and not Doors.getActiveAnim(sess.map)
    -- On fast panels let water, foliage and moving NPCs animate even
    -- while the player stands still. Static rooms can still reuse poses.
    if mobile and eligible then
        local live=movement or Idle.walking(now,Actors.walking(U.actorView))
        frame,prior=Idle.frame(cached,now,ctx,Player,not live and Scenery.canReuse,def)
        if frame and frame==cached then
            return present(ctx,buffers.final,empty,frame)
        end
    end
    local previousFrame=cached
    cached=nil
    local w,h=Camera.fieldSize(ctx.width,ctx.height,renderer,compact,budget)
    local t=now%7200
    local indoors=tonumber(def.mapType)==8 and not Grid.coastal(def) or tonumber(def.mapType)==9
    local primary=Grid.canonical(def.midLayout.pair or def.pair)
    local officeDepth=indoors and Camera.officeDepth(primary,ctx.level) or nil
    local x,z,width,height=Camera.frame(ctx,def.midLayout,indoors)
    if movement then x,z=x+movement.x/16,z+movement.y/16 end
    -- A display change clears the atlases. Changing just the field scale
    -- leaves tile art, poses and world-space shadows intact. Never reuse
    -- an idle room's final image after replacing the field buffers.
    local resized=loadState.outputWidth~=ctx.width or loadState.outputHeight~=ctx.height
    local nextBuffers=Targets.group(buffers,w,h,targets)
    if nextBuffers~=buffers then prior=nil end
    buffers=nextBuffers
    loadState.outputWidth,loadState.outputHeight=ctx.width,ctx.height
    local view,final,ping,pong=buffers.view,buffers.final,buffers.ping,buffers.pong
    local volume,depth=buffers.volume,buffers.depth
    local previous,relative=grid
    grid,scenery,relative=Scenery.acquire(def,x,z,width,height,resized,ctx.game.data.maps,officeDepth,ctx.game._frameSpeed)
    if not grid or not scenery then return end
    if compact and grid~=previous then grid.projected=nil end
    local dx,dz=relative and relative.dx or 0,relative and relative.dz or 0
    local actorBounds=Camera.actorBounds(grid,x,z,width,height,U.actorBounds)
    U.actorView=actorBounds
    x,z=x+dx,z+dz
    -- Other renderers draw overlays directly on the field. Only retain
    -- a read-only room and check its actual poses every single frame.
    if not mobile and eligible and grid.still and not relative and FieldFX.emptyOverlay(ctx) and FieldFX.canShare() then
        frame,prior=Idle.frame(previousFrame,now,ctx,Player)
    end
    local room=grid.still and not relative and frame
    local poses=not relative and (room or movement and frame)
    local people,marks,outline,props,tags=Actors.update(ctx,relative or grid,actorBounds,resized,poses,prior,movement)
    local gate=entrance(sess.map,dx,dz)
    local attached,mask,displayLight,trayLight=Attachments.prepare(ctx,grid)
    if mask or relative or tags or attached then frame,room=nil,nil end
    U.focus[1],U.focus[2]=Player.px/16+dx+.5,Player.py/16+dz+.78
    if movement then U.focus[1],U.focus[2]=U.focus[1]+movement.x/16,U.focus[2]+movement.y/16 end
    U.walker[1],U.walker[2]=U.focus[1],U.focus[2]-.1
    U.centre[1],U.centre[2]=x,z
    local slope=grid.cave and slopes.cave or indoors and slopes.indoor or slopes.outdoor
    local cam=Camera.new(grid,ctx.level,h/height,height,U.cam)
    local extent,across
    if compact then
        -- A room visit must not overwrite the district's static shadows.
        if resized then district.last,localPatch.last,lastSun=nil,nil,nil end
        if grid.resident then
            -- Twelve tiles around the playable bounds cover the tilted
            -- camera and filter taps. Only grow the cache on larger maps.
            local span=2*math.max(grid.extraX,grid.extraZ)+34
            if not district.maps then district.span=math.max(districtSpan,span)
            elseif span>district.span then
                Targets.release(district.maps)
                district={span=span}
            end
        end
        selectSun(grid.resident and district or localPatch)
        -- Also check when going straight from an interior to a new route.
        -- Both use localPatch, so selectSun can return without a swap.
        Sunmap.prune(grid.resident and localPatch or district,Scenery.retains,Targets.release)
        extent=math.max(currentSun.span,width*1.6,height*2.5)
    else
        extent,across=Camera.sunExtent(cam,width,height)
    end

    if grid.outdoor then light:send("camera",cam) end
    -- Track the same continuous stair height used by the actor and its shadow.
    cam.lift=grid.climb and grid:surface(U.focus[1]-.5,U.focus[2]-.78) or 0
    local framing
    local radius=compact and Focus.flashRadius()
    -- Keep the 3x3 coverage groups world aligned while scrolling.
    local texel=extent/contactMask:getWidth()
    U.shadowCentre[1]=math.floor((x+grid.originX)/texel+.5)*texel-grid.originX
    U.shadowCentre[2]=math.floor((z+grid.originZ)/texel+.5)*texel-grid.originZ
    local shadowCentre=U.shadowCentre
    if compact then
        local margin=extent*.5-math.max(width*.7,height*.9)-1
        if resized or not Sunmap.cached(lastSun,grid,shadowCentre,slope,extent,margin) then
            local origin=Sunmap.origin(grid,shadowCentre,margin,texel,lastSun)
            Instances.prepare(grid,origin,cam,width,height,slope,extent,false)
            local fresh=scenerySun(U.centre,slope,extent,now,origin,U.walker)
            floorShadows(slope,extent)
            fresh.filtered=true
            lastSun=fresh
        end
        if room and Idle.unchanged(room,prior,lastSun,radius) then
            cached=frame
            return view
        end
        Instances.prepare(grid,U.centre,cam,width,height,slope,extent,true)
        extent=resolveSun(U.centre,slope,extent,t,shadowCentre,U.walker,people,props)
    else
        Instances.prepare(grid,U.centre,cam,width,height,slope,extent,false,across)
        if resized then lastSun=nil end
        shadowCentre=sunlight(U.centre,slope,extent,now,shadowCentre,U.walker,people,props,across,poses and poses.matched)
        if room and Idle.unchanged(room,prior,lastSun,Focus.flashRadius()) then
            cached=frame
            frame.scaled=prior.scaled
            return present(ctx,final,empty,frame)
        end
        local reflected=Water.render(grid,scenery,people,gate,cam,U.centre,w,h,t,sceneShader,U.walker,props)
        selectScene(reflected,displayLight,trayLight)
        framing=Focus.project(grid,cam,U.centre,U.focus,w,h,not mobile and grid.outdoor and people and outline)
    end
    Mesh.cull(grid,x,z,cam,width,height)
    local background,fieldDepth=view,depth
    if mosaic>0 then
        mosaicShader=mosaicShader or pixelShader("mosaic")
        background,fieldDepth=FieldFX.background(view,final,depth)
    end
    pass(scene,background,U.centre,slope,extent,t,shadowCentre,U.walker,fieldDepth)
    if compact then
        U.centres[1],U.centres[2],U.centres[3],U.centres[4]=x,z,shadowCentre[1],shadowCentre[2]
        U.pose[1],U.pose[2],U.pose[3],U.pose[4]=U.walker[1],U.walker[2],t,cam.lift
    end
    applyMaterial(scene,ctx,cam,flash,radius)
    local halfW=width*.65+3
    local halfH=height/cam[1]*.65+4
    local drop=grid.overlook and grid.overlook.depth or 0
    U.mainBounds.minX,U.mainBounds.maxX=x-halfW,x+halfW
    U.mainBounds.minZ,U.mainBounds.maxZ=z-halfH-5-drop,z+halfH+5
    drawSceneBounds(U.mainBounds,ctx,view,U.centre,slope,extent,t,shadowCentre,U.walker,flash,radius,
        mosaic,background,fieldDepth,gate,attached,marks,people,props)
    if compact then
        -- Only the occluded pixels of the player need a second draw.
        if people and outline and Focus.behind(grid,U.focus[1],U.focus[2]) then
            G.setDepthMode("greater",false)
            G.setColor(1,1,1,.65)
            people:setDrawRange(outline[1],outline[2])
            G.draw(people)
            people:setDrawRange(1,outline[3])
            G.setColor(1,1,1,1)
        end
        G.setDepthMode()
        G.discard(false,true)
        final=present(ctx,view,false,frame,mask,tags,cam,U.centre)
        cached=frame
        return final
    end
    if not fieldDepth then G.discard(false,true) end
    if framing.target then
        G.setCanvas({framing.target,depth=true})
        G.clear(.047,.06,.098,0,0,1)
        G.setColorMask(true,true,true,false)
        G.setBlendMode("replace","premultiplied")
        scene:send("removeForeground",true)
        U.crop[1],U.crop[2]=framing.left,framing.top
        scene:send("cropOrigin",U.crop)
        U.crop[1],U.crop[2]=0,0
        U.cutoutBounds.crop=framing
        U.cutoutBounds.minX,U.cutoutBounds.maxX=U.focus[1]-4,U.focus[1]+4
        U.cutoutBounds.minZ,U.cutoutBounds.maxZ=U.focus[2]-3,U.focus[2]+7
        drawSceneBounds(U.cutoutBounds,ctx,view,U.centre,slope,extent,t,shadowCentre,U.walker,flash,radius,
            mosaic,background,fieldDepth,gate,attached,marks,people,props)
        -- The alternate view's alpha stores the visible player silhouette.
        -- Reuse the same vertices, animation frame and depth as the colour
        -- pass so turns, jumps and the surf mount stay pixel-aligned.
        if people and outline then
            G.setColorMask(false,false,false,true)
            G.setBlendMode("replace","premultiplied")
            G.setDepthMode("lequal",false)
            people:setDrawRange(outline[1],outline[2])
            G.draw(people)
            people:setDrawRange(1,outline[3])
        end
        G.setColorMask(true,true,true,true)
        G.discard(false,true)
    end
    G.setDepthMode()
    G.setBlendMode("replace","premultiplied")
    local lighting=depth
    if lighting then
        beginLighting(volume)
        G.setShader(air)
        air:send("geometry",depth)
        air:send("outdoors",grid.outdoor and 1 or 0)
        air:send("camera",cam)
        air:send("eyeLevel",cam.lift)
        air:send("originY",cam.originY)
        air:send("centre",U.centre)
        U.viewSize[1],U.viewSize[2]=w,h
        air:send("viewSize",U.viewSize)
        U.origin[1],U.origin[2]=grid.originX,grid.originZ
        air:send("origin",U.origin)
        air:send("sunMap",shadow)
        air:send("datum",grid.datum or 0)
        air:send("shadowCentre",shadowCentre)
        air:send("extent",extent)
        air:send("sunSlope",slope)
        air:send("moment",t)
        G.draw(view,0,0,0,volume:getWidth()/w,volume:getHeight()/h)
        if buffers.resolved then
            beginLighting(buffers.resolved)
            U.viewSize[1],U.viewSize[2]=volume:getDimensions()
            air:send("viewSize",U.viewSize)
            air:send("outdoors",-1)
            G.draw(volume)
            volume=buffers.resolved
        end
    end
    local lensScale=Camera.lensScale(height,indoors)
    local step=.00355*lensScale
    soften(view,ping,step*h/w,0)
    soften(ping,pong,0,step)
    overwrite(final)
    G.setShader(lens)
    lens:send("haze",pong)
    lens:send("revealed",framing.target or view)
    lens:send("geometry",depth or view)
    lens:send("atmosphere",lighting and volume or view)
    if lighting then
        U.volumeSize[1],U.volumeSize[2]=volume:getDimensions()
        lens:send("volumeSize",U.volumeSize)
    end
    lens:send("mist",lighting and 1 or 0)
    Focus.send(lens,framing,depth,cam)
    lens:send("strength",1)
    lens:send("lensScale",lensScale)
    lens:send("outdoors",grid.outdoor and 1 or 0)
    sendTimeOfDay(lens)
    U.pixel[1],U.pixel[2]=1/w,1/h
    lens:send("pixel",U.pixel)
    U.gameSize[1],U.gameSize[2]=ctx.vw,ctx.vh
    lens:send("gameSize",U.gameSize)
    G.draw(view)
    G.setShader()
    cam[3]=ctx.height/height
    final=present(ctx,final,empty,frame,mask,tags,cam,U.centre)
    cached=frame
    return final
end
local function disposeField(release)
    Targets.release(startup)
    release(doorMesh,door,output)
    Targets.release(buffers)
    if compact then
        -- shadow and the filter masks alias the currently selected set.
        Targets.release(district.maps)
        Targets.release(localPatch.maps)
    end
end
local ok,err=pcall(initialize)
if not ok then Targets.release(startup);error(err,0) end
return {render=render,disposeField=disposeField}
