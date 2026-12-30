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
local fullScene,plainScene,solidScene
local known={}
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
local function pixelShader(name,variant)
    local source=(variant or "")..assert(mod:read(name..".glsl"))
    if name=="air" or name=="lens" or name=="coverage" or name=="relief" then
        source=language..source
    end
    -- Phones already trade field resolution for frame rate. Keep their lens
    -- as cheap as before and resolve outlines on desktop graphics only.
    if not mobile and name=="lens" then source="#define RESOLVE_EDGES\n"..source end
    return own(G.newShader(source))
end
local light,castLight,blur,lens,air,shadow,coverage,contactMask,scratch,softMask,environment,combined
local fine,coarse,relief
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
local bounded,waterBounded="",""
local casters,moving,receivers,lastSun
local district,localPatch={span=124},{span=48}
local currentSun
local uniformCache=setmetatable({},{__mode="k"})
local optionalCache=setmetatable({},{__mode="k"})
-- The programs for solid art have no use for some of the shared inputs,
-- and each compiler drops a different set of them.
local function send(shader,name,value)
    local inputs=known[shader]
    if inputs then
        if inputs[name]==nil then inputs[name]=shader:hasUniform(name) end
        if not inputs[name] then return end
    end
    -- Instances.draw toggles repeated directly on the shader.
    if name=="repeated" then
        shader:send(name,value)
        return
    end
    local cache=uniformCache[shader]
    if not cache then cache={};uniformCache[shader]=cache end
    if type(value)=="table" then
        local prev=cache[name]
        local a,b,c,d=value[1],value[2],value[3],value[4]
        if prev and prev[1]==a and prev[2]==b and prev[3]==c and prev[4]==d then return end
        shader:send(name,value)
        if prev then prev[1],prev[2],prev[3],prev[4]=a,b,c,d
        else cache[name]={a,b,c,d} end
        return
    end
    if cache[name]==value then return end
    shader:send(name,value)
    cache[name]=value
end
local function sendOptional(shader,name,value)
    local opt=optionalCache[shader]
    if not opt then opt={};optionalCache[shader]=opt end
    local present=opt[name]
    if present==nil then
        present=shader:hasUniform(name)
        opt[name]=present
    end
    if present then send(shader,name,value) end
end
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
    send(coverage,"texel",1/shadow:getWidth())
    send(casters,"heights",shadow)
    send(casters,"closeMask",contactMask)
    send(casters,"softMask",softMask)
end
local function initialize()
    if compact then
        opaque=own(G.newShader(opaqueSource..sceneShader))
        daylight=own(G.newShader(opaqueSource.."#define DAYLIGHT\n"..sceneShader))
    end
    if not compact and formats.rgba16f then
        -- Where these bounds prove a raised surface is fully lit, it skips
        -- the shadow filter. Drivers without them always run the filter.
        fine,coarse=pixelShader("relief"),pixelShader("relief","#define WIDE\n")
        relief=own(G.newCanvas(512,256,{dpiscale=1,format="rgba16f"}))
        relief:setFilter("nearest","nearest")
        fine:send("texel",1/768)
        coarse:send("texel",1/768)
        bounded="#define RELIEF\n"
        -- OpenGL ES 2 promises only eight textures per program. The water
        -- maps already take the last of them, and solid art has no water.
        waterBounded=mobile and language=="" and "" or bounded
    end
    scene=own(G.newShader(compact and "#define COMPACT\n"..sceneShader or language..waterBounded..sceneShader))
    if not compact then
        -- The spray branch slows every fragment on Adreno, even on dry land.
        -- Most of the field is solid and needs neither spray, water nor an
        -- alpha test. Its own program lets the GPU skip hidden pixels.
        fullScene=scene
        plainScene=own(G.newShader(language..waterBounded.."#define NO_SPRAY\n"..sceneShader))
        solidScene=own(G.newShader(language..bounded.."#define NO_SPRAY\n#define SOLID\n"..sceneShader))
        known[solidScene]={}
    end
    light=own(G.newShader(language.."#define SUN_PASS\n"..sceneShader))
    castLight=own(G.newShader(language.."#define SUN_PASS\n#define SOLID\n"..sceneShader))
    known[castLight]={}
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
local U={sheet={0,0},offset={0,0},res={0,0},step={0,0,0},window={0,0,0},
    crop={0,0},gridBounds={0,0,0,0},
    gameSize={0,0},pixel={0,0},viewSize={0,0},origin={0,0},volumeSize={0,0},
    centres={0,0,0,0},pose={0,0,0,0},focus={0,0},walker={0,0},centre={0,0},shadowCentre={0,0},
    mainBounds={minX=0,maxX=0,minZ=0,maxZ=0},shadowBounds={minX=0,maxX=0,minZ=0,maxZ=0},
    cutoutBounds={minX=0,maxX=0,minZ=0,maxZ=0},cam={0,0,0,0},actorBounds={},
    canvasDepth={nil,depth=true},canvasStencil={nil,depthstencil=nil},poseA={},poseB={}}
local function projection(shader,target,centre,slope,extent,time,shadowCentre,walker)
    local sun=shader==light or shader==castLight
    if not compact or sun then
        if not sun then send(shader,"centre",centre) end
        send(shader,"shadowCentre",shadowCentre)
        -- The moving mask has no swaying foliage or grass deformation.
        if target~=moving then
            send(shader,"walkAt",walker)
            send(shader,"moment",time)
        end
    end
    if compact then
        local state=grid.projected
        if not state then state={};grid.projected=state end
        local last=state[shader]
        if last and last.target==target and last.extent==extent and last.x==slope[1] and last.z==slope[2] then return end
        state[shader]={target=target,extent=extent,x=slope[1],z=slope[2]}
    end
    send(shader,"repeated",false)
    send(shader,"extent",extent)
    if not compact or shader==scene or sun then
        U.sheet[1],U.sheet[2]=grid.texture:getDimensions()
        send(shader,"sheetSize",U.sheet)
    end
    U.offset[1],U.offset[2]=grid.originX,grid.originZ
    send(shader,"worldOffset",U.offset)
    send(shader,"datum",grid.datum or 0)
    U.res[1],U.res[2]=target:getDimensions()
    send(shader,"resolution",U.res)
    send(shader,"sunSlope",slope)
end
local function pass(shader,target,centre,slope,extent,time,shadowCentre,walker,depth)
    if depth then
        U.canvasStencil[1],U.canvasStencil.depthstencil=target,depth
        G.setCanvas(U.canvasStencil)
    else
        U.canvasDepth[1]=target
        G.setCanvas(U.canvasDepth)
    end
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
    local bounds,rest=U.shadowBounds
    if grid.chunks and not grid.manual then
        -- Solid art needs no texture or alpha test to cast its shadow.
        G.setShader(castLight)
        projection(castLight,environment,centre,slope,extent,now%7200,shadowCentre,walker)
        Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,true,"casters")
        Instances.draw(grid,castLight,false,true,bounds,true)
        G.setShader(light)
        rest=false
    end
    Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,rest,"casters")
    Instances.draw(grid,light,false,true,bounds,rest)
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
    send(blur,"stepSize",U.step)
    G.draw(src,0,0,0,dst:getWidth()/src:getWidth(),dst:getHeight()/src:getHeight())
end
local function floorShadows(slope,extent)
    G.setDepthMode()
    overwrite(contactMask)
    G.setShader(coverage)
    local step,wide,diffusion=Sunmap.floorFilter(grid,extent)
    send(coverage,"sunSlope",slope)
    send(coverage,"datum",grid.datum or 0)
    send(coverage,"diffusion",diffusion)
    G.draw(shadow,0,0,0,1/3,1/3)
    local maskWidth=contactMask:getWidth()
    local side
    step,side=Sunmap.maskFilter(step,maskWidth)
    soften(contactMask,scratch,step,0,side)
    soften(scratch,softMask,0,step,side)
    if wide then
        local wStep,wSide=Sunmap.maskFilter(wide,maskWidth)
        soften(softMask,scratch,wStep,0,wSide)
        soften(scratch,softMask,0,wStep,wSide)
    end
    if relief then
        beginLighting(relief)
        G.setShader(fine)
        G.draw(shadow,0,0,0,1/3,1/3)
        G.setShader(coarse)
        G.draw(shadow,256,0,0,1/3,1/3)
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
        if samePoses and dynamic and lastSun.people==people and lastSun.props==(props and true)
            and lastSun.cam1==U.cam[1] and lastSun.cam2==U.cam[2] then return shadowCentre end
        if dynamic then
            send(light,"moment",now%7200)
            send(light,"walkAt",walker)
        end
    else
        lastSun=scenerySun(centre,slope,extent,now,shadowCentre,walker,across)
    end
    lastSun.filtered,lastSun.people,lastSun.props=nil,nil,nil
    G.setBlendMode("replace","premultiplied")
    if not dynamic then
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
        movingSun(people,props)
    end
    floorShadows(slope,extent)
    lastSun.filtered=not dynamic
    if dynamic then
        lastSun.people,lastSun.props=people,props and true
        lastSun.cam1,lastSun.cam2=U.cam[1],U.cam[2]
    end
    return shadowCentre
end
local loadState={}
local function resolveSun(centre,slope,extent,t,shadowCentre,walker,people,props,samePoses)
    local scale=moving:getWidth()/softMask:getWidth()
    extent=extent*scale
    local dynamic=props or people and grid.outdoor and not grid.cave
    local r=loadState.lastResolved
    if r and r.sun==lastSun and r.extent==extent
        and r.x==shadowCentre[1] and r.z==shadowCentre[2]
        and r.sx==slope[1] and r.sz==slope[2] and r.dynamic==(dynamic and true or false) then
        if not dynamic or (samePoses and r.people==people and r.props==(props and true)
            and r.cam1==U.cam[1] and r.cam2==U.cam[2]) then
            return extent
        end
    end
    loadState.lastResolved=nil
    if dynamic then
        loadState.movingClear=false
        G.setCanvas(moving)
        G.clear(0,0,0,1)
        projection(light,moving,centre,slope,extent,t,shadowCentre,walker)
        movingSun(people,props)
    elseif not loadState.movingClear then
        G.setCanvas(moving)
        G.clear(0,0,0,1)
        loadState.movingClear=true
    end
    overwrite(receivers)
    G.setShader(casters)
    send(casters,"window",Sunmap.window(lastSun,shadowCentre,scale,U.window))
    send(casters,"radius",.076/extent)
    G.draw(moving)
    if not r then r={} end
    r.sun,r.extent=lastSun,extent
    r.x,r.z,r.sx,r.sz=shadowCentre[1],shadowCentre[2],slope[1],slope[2]
    r.dynamic=dynamic and true or false
    r.people,r.props=dynamic and people or nil,dynamic and (props and true) or nil
    r.cam1,r.cam2=U.cam[1],U.cam[2]
    loadState.lastResolved=r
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
    -- A battle view is the bare place: no overlay, labels or weather.
    if ctx.battle then return final end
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
            send(composite,"overlay",ctx.worldCanvas)
            G.setShader(composite)
        end
        G.draw(final,0,0,0,w/final:getWidth(),h/final:getHeight())
        final=output
        if share then frame.scaled=output end
    end
    if mask or not mobile and (not compact or hasOverlay(ctx)) then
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
-- Other mods stand their own figures in a battle view (exports.battle in
-- main.lua). Keep that view's camera so a cell can be placed on it.
local shot={cam={},turn={0,0}}
local function keep(cam,w,h,x,z,dx,dz)
    shot.grid=nil
    if not cam then return end
    local c=shot.cam
    c[1],c[2],c[3],c[4],c.lift,c.originY=cam[1],cam[2],cam[3],cam[4],cam.lift,cam.originY
    if cam.turn then
        shot.turn[1],shot.turn[2]=cam.turn[1],cam.turn[2]
        c.turn=shot.turn
    else c.turn=nil end
    shot.w,shot.h,shot.x,shot.z,shot.dx,shot.dz,shot.grid=w,h,x,z,dx,dz,grid
end
-- Cells count as the host's do (Player.px/16). Feet stand where the
-- player's would, lift tiles above the ground. Fractions of the image.
local function project(x,y,lift)
    if not grid or shot.grid~=grid then return end
    local fx,fz=x+shot.dx,y+shot.dz
    local feet=grid:actorSurface(fx,fz)+(lift or 0)
    local u,v,_,unit=Camera.project(shot.cam,fx+.5-shot.x,feet,fz+.78-shot.z)
    return .5+u/shot.w,shot.cam.originY+v/shot.h,unit/shot.h
end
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
    if not shader then
        if not compact and grid.outdoor and grid.lights and not grid.glowMap and TimeOfDay.lamps()>0 then
            grid:paintGlow()
        end
        return
    end
    send(shader,"dusk",grid.outdoor and TimeOfDay.dusk() or 0)
    send(shader,"timeShade",grid.outdoor and TimeOfDay.shade() or noShade)
end
-- Street lamps and lit windows are already in the glow map. Outdoors they
-- come on with the evening, so daylight still skips the lookup. The compact
-- daylight shader has no glow map, and its sprites must match its ground.
local function lampPower()
    if not grid.glowMap then return 0 end
    if not grid.outdoor then return 1 end
    if compact then return 0 end
    return TimeOfDay.lamps()
end
U.noTurn={0,0}
local function applyMaterial(shader,ctx,cam,flash,radius)
    sendOptional(shader,"viewTurn",cam.turn or U.noTurn)
    sendOptional(shader,"nearCut",cam.nearCut or 0)
    if not compact then
        send(shader,"eyeLevel",cam.lift)
        send(shader,"focus",U.focus)
    else
        send(shader,"fieldCentres",U.centres)
        send(shader,"fieldPose",U.pose)
        local last=grid.projected[shader]
        local stamp=grid.outdoor and TimeOfDay.stamp() or 0
        if last.level==ctx.level and last.scale==cam[3]
            and last.flash==flash and last.radius==radius and last.vw==ctx.vw and last.vh==ctx.vh
            and last.time==stamp then return end
        last.level,last.scale=ctx.level,cam[3]
        last.flash,last.radius,last.vw,last.vh=flash,radius,ctx.vw,ctx.vh
        last.time=stamp
    end
    send(shader,"camera",cam)
    send(shader,"originY",cam.originY)
    send(shader,"cropOrigin",U.crop)
    send(shader,"ao",grid.mask)
    if compact then send(shader,"contactMask",receivers) end
    if shader~=daylight then
        send(shader,"backgroundFlash",flash)
        send(shader,"radiance",grid.glowMap or grid.mask)
        send(shader,"lampPower",lampPower())
        if compact then
            send(shader,"flashRadius",radius)
            U.gameSize[1],U.gameSize[2]=ctx.vw,ctx.vh
            send(shader,"gameSize",U.gameSize)
        end
    end
    U.gridBounds[1],U.gridBounds[2]=grid.x0,grid.z0
    U.gridBounds[3],U.gridBounds[4]=grid.x1-grid.x0+1,grid.z1-grid.z0+1
    send(shader,"gridBounds",U.gridBounds)
    sendTimeOfDay(shader)
    send(shader,"streetDepth",grid.overlook and grid.overlook.depth or 0)
    send(shader,"indoors",grid.outdoor and 0 or 1)
    send(shader,"cave",grid.cave and 1 or 0)
end
local function drawSceneBounds(bounds,ctx,view,centre,slope,extent,t,shadowCentre,walker,flash,radius,
        mosaic,background,fieldDepth,gate,attached,marks,people,props)
    local crop=bounds==U.cutoutBounds
    local solid
    if compact then solid=grid.outdoor and flash==0 and radius<0 and daylight or opaque
    elseif not crop then solid=solidScene end
    if not compact then
        bounds.cam,bounds.centre,bounds.scale=U.cam,centre,U.cam[3]
        bounds.w,bounds.h=view:getDimensions()
        -- Triangles run from near to far. LEQUAL leaves equal depths to the
        -- same one as LESS does in the original order.
        G.setDepthMode("lequal",true)
    end
    local remaining
    if solid then
        G.setShader(solid)
        projection(solid,compact and view or background,centre,slope,extent,t,shadowCentre,walker)
        applyMaterial(solid,ctx,U.cam,flash,radius)
        if compact then Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,true) end
        if not grid.manual then
            Instances.draw(grid,solid,false,false,bounds,true)
            remaining=false
        end
        if not compact then Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,true) end
        G.setShader(scene)
    end
    local plain=not compact and grid.hasSpray and not crop and plainScene
    if plain then
        projection(plain,background,centre,slope,extent,t,shadowCentre,walker)
        applyMaterial(plain,ctx,U.cam,flash,radius)
    end
    if not compact then Instances.draw(grid,scene,false,false,bounds,remaining) end
    -- The cutout draws every chunk here. Its program can hide the foreground.
    local rest
    if not crop then rest=false end
    Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,rest,crop,plain)
    if compact then Instances.draw(grid,scene,false,false,bounds,remaining)
    else G.setDepthMode("less",true) end
    if mosaic>0 and bounds==U.mainBounds then
        FieldFX.mosaic(ctx,mosaic,mosaicShader,background,view,fieldDepth)
        G.setShader(scene)
    end
    G.setBlendMode("alpha")
    if gate then G.draw(gate) end
    if attached then G.draw(attached) end
    -- Only a persistent depth attachment survives the snapshot. Exclude
    -- the small second view used to reveal a player behind a building.
    local tv=not crop and fieldDepth and ctx.cathode
    if tv then tv.behind(view,ctx) end
    if marks then G.draw(marks) end
    if people then G.draw(people) end
    if tv then tv.sprites(view) end
    Instances.draw(props,scene,false,false,bounds)
    if grid.chunks and grid.chunks.hasGlass then
        G.setDepthMode("less",false)
        Mesh.drawBounds(scenery,grid,bounds.minX,bounds.maxX,bounds.minZ,bounds.maxZ,"glass",crop)
        G.setDepthMode("less",true)
    end
end
local function sceneMaps(shader,reflected,displayLight,trayLight)
    send(shader,"reflections",reflected or grid.mask)
    send(shader,"shoreline",grid.water and grid.water.distance or grid.mask)
    send(shader,"removeForeground",false)
    send(shader,"displayLight",displayLight or unlit)
    send(shader,"trayLight",trayLight or unlit)
    send(shader,"contactHeight",grid.contactHeight or 2)
    send(shader,"shadows",shadow)
    send(shader,"coverageTexel",1/contactMask:getWidth())
    send(shader,"contactMask",contactMask)
    send(shader,"softMask",softMask)
    if relief and (shader==solidScene or waterBounded~="") then send(shader,"relief",relief) end
end
local function selectScene(reflected,displayLight,trayLight)
    -- Unpartitioned meshes have no material summary. Keep all effects.
    scene=grid.hasSpray==false and plainScene or fullScene
    sceneMaps(scene,reflected,displayLight,trayLight)
    sceneMaps(solidScene,reflected,displayLight,trayLight)
    if grid.hasSpray then sceneMaps(plainScene,reflected,displayLight,trayLight) end
end
local function drawAir(view,depth,volume,cam,slope,extent,shadowCentre,t,w,h)
    beginLighting(volume)
    G.setShader(air)
    send(air,"geometry",depth)
    send(air,"outdoors",grid.outdoor and 1 or 0)
    send(air,"camera",cam)
    send(air,"eyeLevel",cam.lift)
    send(air,"originY",cam.originY)
    U.viewSize[1],U.viewSize[2]=w,h
    send(air,"viewSize",U.viewSize)
    if grid.outdoor then
        sendOptional(air,"viewTurn",cam.turn or U.noTurn)
        send(air,"centre",U.centre)
        U.origin[1],U.origin[2]=grid.originX,grid.originZ
        send(air,"origin",U.origin)
        send(air,"sunMap",shadow)
        send(air,"datum",grid.datum or 0)
        send(air,"shadowCentre",shadowCentre)
        send(air,"extent",extent)
        send(air,"sunSlope",slope)
        send(air,"moment",t)
    end
    G.draw(view,0,0,0,volume:getWidth()/w,volume:getHeight()/h)
    if buffers.resolved and grid.outdoor then
        beginLighting(buffers.resolved)
        U.viewSize[1],U.viewSize[2]=volume:getDimensions()
        send(air,"viewSize",U.viewSize)
        send(air,"outdoors",-1)
        G.draw(volume)
        return buffers.resolved
    elseif not mobile then
        -- Outdoors reads sixteen nearest centres; indoors averages
        -- 2x2 quads first to skip empty neighbourhoods.
        local mode=grid.outdoor and "nearest" or "linear"
        if loadState.volumeFiltered~=volume or loadState.volumeFilter~=mode then
            volume:setFilter(mode,mode)
            loadState.volumeFiltered,loadState.volumeFilter=volume,mode
        end
    end
    return volume
end
local function drawLens(ctx,view,final,pong,depth,volume,lighting,framing,lensScale,w,h,cam)
    overwrite(final)
    G.setShader(lens)
    send(lens,"haze",pong)
    send(lens,"revealed",framing.target or view)
    send(lens,"geometry",depth or view)
    send(lens,"atmosphere",lighting and volume or view)
    if lighting then
        U.volumeSize[1],U.volumeSize[2]=volume:getDimensions()
        send(lens,"volumeSize",U.volumeSize)
    end
    send(lens,"mist",lighting and 1 or 0)
    Focus.send(lens,framing,depth,cam)
    send(lens,"strength",1)
    send(lens,"lensScale",lensScale)
    send(lens,"outdoors",grid.outdoor and 1 or 0)
    sendTimeOfDay(lens)
    U.pixel[1],U.pixel[2]=1/w,1/h
    send(lens,"pixel",U.pixel)
    U.gameSize[1],U.gameSize[2]=ctx.vw,ctx.vh
    send(lens,"gameSize",U.gameSize)
    G.draw(view)
    G.setShader()
end
local function render(ctx)
    local battle=ctx.battle
    if battle then
        keep()
        -- The compact path caches its projection per level and scale.
        if compact then return end
    end
    local sess=Runtime.getSession()
    local def=sess and ctx.game.data.maps[sess.map]
    if not def or not def.midLayout or not Player.px then return end
    local now=love.timer.getTime()
    local flash=not battle and Effects.bgFlashAlpha() or 0
    G.origin()
    G.setColor(1,1,1,1)
    G.setShader()
    G.setScissor()
    G.setDepthMode()
    G.setMeshCullMode("none")
    FieldFX.prepare(ctx)
    local empty=mobile and FieldFX.emptyOverlay(ctx)
    local mosaic=battle and 0 or FieldFX.mosaicLevel()
    local budget,movement=pacing(ctx,now)
    if battle then movement=nil end
    local frame,prior
    local eligible=not battle and flash==0 and mosaic==0 and not Doors.getActiveAnim(sess.map)
    -- On fast panels let water, foliage and moving NPCs animate even
    -- while the player stands still. Static rooms can still reuse poses.
    if mobile and eligible then
        local live=movement or Idle.walking(now,Actors.walking(U.actorView))
        frame,prior=Idle.frame(cached,now,ctx,Player,not live and Scenery.canReuse,def)
        if frame and frame==cached then
            if ctx.cathode then ctx.cathode.reuse(buffers.view) end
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
    if battle then
        x,z=battle.x,battle.z
        if battle.tall then width,height=width*battle.tall/height,battle.tall end
    end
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
    sendTimeOfDay()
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
    local priorPose=prior
    local trackPose=not poses and not battle and not relative
        and (not grid.outdoor and not grid.cave or grid.propWork==false)
    if trackPose then
        priorPose=(not resized and grid==previous) and loadState.lastPose or nil
        poses=priorPose==U.poseA and U.poseB or U.poseA
        poses.body,poses.marks,poses.outline,poses.painted,poses.matched=nil,nil,nil,nil,nil
    end
    loadState.lastPose=nil
    -- A battle view shows the place without its people or the host's overlay.
    local people,marks,outline,props,tags,gate,attached,mask,displayLight,trayLight
    if not battle then
        people,marks,outline,props,tags=Actors.update(ctx,relative or grid,actorBounds,resized,poses,priorPose,movement)
        if trackPose and poses.body then loadState.lastPose=poses end
        gate=entrance(sess.map,dx,dz)
        attached,mask,displayLight,trayLight=Attachments.prepare(ctx,grid)
    end
    if mask or relative or tags or attached then frame,room=nil,nil end
    if battle then U.focus[1],U.focus[2]=x,z
    else U.focus[1],U.focus[2]=Player.px/16+dx+.5,Player.py/16+dz+.78 end
    if movement then U.focus[1],U.focus[2]=U.focus[1]+movement.x/16,U.focus[2]+movement.y/16 end
    U.walker[1],U.walker[2]=U.focus[1],U.focus[2]-.1
    U.centre[1],U.centre[2]=x,z
    local slope=grid.cave and slopes.cave or indoors and slopes.indoor or slopes.outdoor
    local cam=Camera.new(grid,ctx.level,h/height,height,U.cam)
    -- A battle view can look down at its own angle, through a wider lens,
    -- and turn about its centre. Leaving one out keeps the field's.
    if battle and battle.pitch then cam[1],cam[2]=math.sin(battle.pitch),math.cos(battle.pitch) end
    if battle and battle.fov and cam[4]>0 then cam[4]=2*math.tan(battle.fov/2)/height end
    if battle and battle.yaw and battle.yaw~=0 then
        U.turn=U.turn or {0,0}
        U.turn[1],U.turn[2]=math.sin(battle.yaw),1-math.cos(battle.yaw)
        cam.turn=U.turn
    else cam.turn=nil end
    -- Seen low, a tuft right under the lens would fill the picture.
    cam.nearCut=battle and battle.pitch and 2.5 or nil
    -- Tilted low, a battle view sees farther north than the field's bounds.
    if battle then cam.reach,cam.across=Camera.reach(cam,height,width)
    else cam.reach,cam.across=nil,nil end
    local extent,across
    if compact then
        -- A room visit must not overwrite the district's static shadows.
        if resized then
            district.last,localPatch.last,lastSun=nil,nil,nil
            loadState.lastResolved,loadState.movingClear=nil,nil
        end
        if grid.resident then
            -- Twelve tiles around the playable bounds cover the tilted
            -- camera and filter taps. Only grow the cache on larger maps.
            local span=2*math.max(grid.extraX,grid.extraZ)+34
            if not district.maps then district.span=math.max(124,span)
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

    if grid.outdoor then send(light,"camera",cam) end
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
        extent=resolveSun(U.centre,slope,extent,t,shadowCentre,U.walker,people,props,poses and poses.matched)
    else
        Instances.prepare(grid,U.centre,cam,width,height,slope,extent,false,across)
        if resized then lastSun=nil end
        shadowCentre=sunlight(U.centre,slope,extent,now,shadowCentre,U.walker,people,props,across,poses and poses.matched)
        if room and Idle.unchanged(room,prior,lastSun,Focus.flashRadius()) then
            cached=frame
            frame.scaled=prior.scaled
            if ctx.cathode then ctx.cathode.reuse(view) end
            return present(ctx,final,empty,frame)
        end
        local reflected=Water.render(grid,scenery,people,gate,cam,U.centre,w,h,t,sceneShader,U.walker,props)
        selectScene(reflected,displayLight,trayLight)
        framing=Focus.project(grid,cam,U.centre,U.focus,w,h,not mobile and grid.outdoor and people and outline)
        -- Nobody stands there to be revealed through the scenery.
        if battle then framing.target,framing.reveal=nil,nil end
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
    local halfH=height/cam[1]*.65+9
    -- A battle view can see farther north, and turned, along both axes.
    if cam.reach then halfW,halfH=math.max(halfW,cam.across+3),math.max(halfH,cam.reach+9) end
    if cam.turn then halfW,halfH=Mesh.turnReach(cam,halfW,halfH) end
    local drop=grid.overlook and grid.overlook.depth or 0
    U.mainBounds.minX,U.mainBounds.maxX=x-halfW,x+halfW
    U.mainBounds.minZ,U.mainBounds.maxZ=z-halfH-drop,z+halfH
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
        U.canvasDepth[1]=framing.target
        G.setCanvas(U.canvasDepth)
        G.clear(.047,.06,.098,0,0,1)
        G.setColorMask(true,true,true,false)
        G.setBlendMode("replace","premultiplied")
        send(scene,"removeForeground",true)
        U.crop[1],U.crop[2]=framing.left,framing.top
        send(scene,"cropOrigin",U.crop)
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
    if lighting then volume=drawAir(view,depth,volume,cam,slope,extent,shadowCentre,t,w,h) end
    local lensScale=Camera.lensScale(height,indoors)
    local step=.00355*lensScale
    soften(view,ping,step*h/w,0)
    local vStep,vSide=Sunmap.maskFilter(step,ping:getHeight())
    soften(ping,pong,0,vStep,vSide)
    drawLens(ctx,view,final,pong,depth,volume,lighting,framing,lensScale,w,h,cam)
    -- Only a finished view places figures for project().
    if battle then keep(cam,w,h,x,z,dx,dz) end
    cam[3]=ctx.height/height
    final=present(ctx,final,empty,frame,mask,tags,cam,U.centre)
    cached=frame
    return final
end
local function disposeField(release)
    shot.grid=nil
    loadState.volumeFiltered,loadState.volumeFilter=nil,nil
    loadState.lastPose,loadState.lastResolved,loadState.movingClear=nil,nil,nil
    U.canvasDepth[1],U.canvasStencil[1],U.canvasStencil.depthstencil=nil,nil,nil
    U.poseA.body,U.poseA.marks,U.poseB.body,U.poseB.marks=nil,nil,nil,nil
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
return {render=render,disposeField=disposeField,project=project}
