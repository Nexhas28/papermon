-- Drive the production scheduler with a deterministic clock. A 30 ms
-- build plus a 2.5 ms upload should fit between normal camera advances.
local clock,builds,uploads=0,0,0

do
    local Idle=assert(loadfile("mods/papermon/idle.lua"))()
    local ctx={cam={x=10,y=20},width=1248,height=1972,vw=240,vh=320,level=1}
    local player={px=1,py=2,facing="up"}
    local function intact(def) return def=="ready" end
    local last,draws=nil,0
    for i=0,59 do
        local frame=Idle.frame(last,i/60,ctx,player,intact,"ready")
        if frame~=last then draws=draws+1 end
        last=frame
    end
    assert(draws>=12 and draws<=15,"stationary field redraw budget")
    local fresh,prior=Idle.frame(last,last.time+.001,ctx,player)
    assert(prior==last and fresh~=last,"full-rate pose check throttled")
    last.scaled,last.matched={},true
    fresh,prior=Idle.frame(last,last.time+.001,ctx,player,intact,"edited")
    assert(fresh~=last and not prior and not fresh.scaled and not fresh.matched,"stale scaled field after edit")
    assert(fresh.time==last.time,"edit delayed the next animation tick")
    local function wakes(object,key,value)
        local old=object[key]
        object[key]=value
        assert(Idle.frame(last,last.time+.001,ctx,player,intact,"ready")~=last,"stale field on "..key)
        object[key]=old
    end
    wakes(player,"moving",true)
    wakes(player,"facing","left")
    wakes(player,"px",3)
    wakes(ctx.cam,"y",21)
    wakes(ctx,"transition",true)
    wakes(ctx,"width",1972)
    wakes(ctx,"level",2)
    wakes(ctx,"cathode",{})

    -- Idle rooms still sample the actual actor pack every refresh.
    local function mesh(k)
        return {texture=1,indices={1,2,3},vertices={{0,0,0,1,1,0,0,1,k}}}
    end
    local room={whole=true}
    assert(Idle.room(room,mesh(-4)))
    for _,k in ipairs({1,2,3,11,12,13,17,18,23,24,31,32,33,34,35,36,37,38,39,40,99}) do
        assert(not Idle.room(room,mesh(k)),"time-dependent material cached")
    end
    for _,key in ipairs({"outdoor","cave","overlook","water","instances"}) do
        room[key]=true
        assert(not Idle.room(room,mesh(5)))
        room[key]=nil
    end
    local sun={filtered=true,grid=room}
    local function pose()
        return {body=mesh(4),marks=mesh(30),outline={1,6,6}}
    end
    local base=pose()
    assert(not Idle.unchanged(base,nil,sun,-1))
    local function reuse(f,light,radius)
        f.matched=Idle.poses(f,base)
        return Idle.unchanged(f,base,light or sun,radius or -1)
    end
    assert(reuse(pose()),"stationary room redrawn")
    local a=pose();a.body.vertices[1][4]=2;assert(not reuse(a),"stale actor UV")
    a=pose();a.marks.vertices[1][3]=.1;assert(not reuse(a),"stale footprint")
    a=pose();a.outline[2]=3;assert(not reuse(a),"stale occlusion outline")
    a=pose();a.body.indices[1]=2;assert(not reuse(a),"stale actor triangles")
    a=pose();a.painted=true;assert(not reuse(a),"repainted poses")
    a=pose();a.body=nil;assert(not reuse(a),"transient effect skipped")
    assert(not reuse(pose(),{grid=room,filtered=true}))
    assert(not reuse(pose(),sun,.5))
    room.paintVersion=1
    assert(not reuse(pose()),"edited atlas reused")
    room.paintVersion=nil

    -- Rooms with item balls or boulders rest too, until one of them
    -- moves, changes its sprite, joins, leaves or starts to animate.
    local ball,boulder={},{}
    local function stocked()
        local f=pose()
        f.body.props={draws={{ball,2,{{{1,0,2,1},{1,1,1},{0,272}},{{4,0,2,1},{1,1,1},{16,272}}}},
            {boulder,1,{{{6,0,3,1},{1,1,1},{32,272}}},hideReflection=true}}}
        return f
    end
    assert(not reuse(stocked()),"new prop skipped")
    local empty=base
    base=stocked()
    sun.filtered,sun.props=false,true
    Idle.unchanged(base,nil,sun,-1)
    assert(reuse(stocked()),"room with resting props redrawn")
    assert(not reuse(pose()),"collected item stayed in the room")
    local function changed(why,edit)
        local f=stocked()
        edit(f.body.props.draws)
        assert(not reuse(f),why)
    end
    changed("pushed boulder froze",function(d) d[2][3][1][1][1]=6.1 end)
    changed("stale prop spacing",function(d) d[1][3][1][2][3]=.9 end)
    changed("stale prop texture",function(d) d[1][3][2][3][1]=48 end)
    changed("replaced prop skipped",function(d) d[2][1]=ball end)
    changed("missing prop in a run",function(d) d[1][2]=1 end)
    changed("stale prop reflection",function(d) d[2].hideReflection=nil end)
    changed("animated prop froze",function(d) d[2].live=true end)
    changed("stale prop order",function(d) d[1],d[2]=d[2],d[1] end)
    base,sun.props=empty,nil
    assert(not reuse(pose()),"moving casters ignored")
end
-- Older hosts start the claimed field white; current hosts already provide
-- a transparent overlay, including when the transition flag is false.
do
    local ctx={claimed=true,worldCanvas={},cam={x=12,y=24}}
    local target,alpha,overlays=nil,1,0
    local graphics={}
    function graphics.setCanvas(canvas) target=canvas end
    function graphics.clear(_,_,_,a) alpha=a end
    local function drawOverlay(x,y)
        assert(target==ctx.worldCanvas and alpha==0 and x==12 and y==24)
        overlays=overlays+1
    end
    local loadFX=assert(loadfile("mods/papermon/fieldfx.lua"))
    local wipe,weather,rse,compose,passes=false,0,nil,false,{}
    local host={drawOverlay=drawOverlay,NONE=0,SUNNY=2,barnDoorWipeActive=function() return wipe end,
        rseEngine=function() return rse end,getWeather=function() return weather end,
        wantsHook=function(name) assert(name=="render.compose");return compose end,list=function() return passes end}
    setfenv(loadFX,{love={graphics=graphics},ipairs=ipairs,require=function() return host end})
    local fx=loadFX({},function() return {} end)
    fx.prepare(ctx)
    assert(overlays==1)
    alpha=1
    ctx.transition=false
    fx.prepare(ctx)
    ctx.transition=true
    fx.prepare(ctx)
    assert(alpha==1 and overlays==1,"modern overlay was cleared or replayed")
    ctx.actorMode="mod"
    local queued,draws=0,0
    function graphics.flushBatch() draws,queued=draws+queued,0 end
    function graphics.getStats(t) t.drawcalls=draws;return t end
    assert(not fx.emptyOverlay(ctx),"transition skipped")
    ctx.transition=false
    assert(fx.emptyOverlay(ctx))
    queued=1
    assert(not fx.emptyOverlay(ctx),"queued overlay skipped")
    draws=0
    ctx.actorMode="engine";assert(not fx.emptyOverlay(ctx))
    ctx.actorMode="mod";ctx.transition=nil
    assert(not fx.emptyOverlay(ctx),"legacy overlay skipped")
    assert(fx.canShare())
    weather=2;assert(fx.canShare())
    weather=3;assert(not fx.canShare(),"rain baked into a cached frame")
    weather=0;rse={};assert(not fx.canShare())
    rse=nil;wipe=true;assert(not fx.canShare())
    wipe=false;compose=true;assert(not fx.canShare())
    compose=false;passes={{def={worldPresent=true}}};assert(not fx.canShare())
    passes={{def={present=true}}};assert(not fx.canShare())
    passes={{id="papermon:cathode",def={present=true}}};assert(fx.canShare())
    passes={};host.getWeather=nil
    assert(not fx.canShare(),"legacy weather was assumed clear")
end
-- A failed shadow allocation must retire the partial set, leave the old
-- targets usable and allow a retry at the same size.
do
    local live,fail=0,false
    local function newCanvas(w,h)
        if fail and live==6 then error("out of memory") end
        live=live+1
        return {setFilter=function(_,f) assert(f~="invalid") end,getWidth=function() return w end,getHeight=function() return h end,
            release=function(self)
                assert(not self.released)
                self.released=true
                live=live-1
            end}
    end
    local loadTargets=assert(loadfile("mods/papermon/targets.lua"))
    setfenv(loadTargets,setmetatable({love={graphics={newCanvas=newCanvas}}},{__index=_G}))
    local targets=loadTargets()
    local spec={{"view"},{"contact",3},{"scratch",3},{"soft",3}}
    local old=targets.group(nil,1152,1152,spec)
    fail=true
    assert(not pcall(targets.group,old,2976,2976,spec))
    assert(live==4 and not old.view.released and not old.soft.released)
    fail=false
    assert(not pcall(targets.fit,old.view,2048,2048,"invalid") and live==4 and not old.view.released)
    local fresh=targets.group(old,2976,2976,spec)
    assert(live==4 and old.view.released and fresh.soft:getWidth()==992)
    targets.release(fresh)
    assert(live==0)
end

-- Startup can fail before the module loader has a renderer to dispose.
-- Inject a failure at every allocation and setup call on each shader profile.
do
    local live,calls,fail=0,0
    local function step()
        calls=calls+1
        if calls==fail then error("injected setup failure") end
    end
    local function create()
        step()
        live=live+1
        return {setFilter=step,send=step,getWidth=function() return 768 end,
            release=function(self)
                assert(not self.released)
                self.released=true
                live=live-1
            end}
    end
    local graphics={newCanvas=create,getCanvasFormats=function() return {rgba16f=true} end}
    local env=setmetatable({love={graphics=graphics},require=function() return {measure=step} end},{__index=_G})
    local targets=setfenv(assert(loadfile("mods/papermon/targets.lua")),env)()
    local loadRenderer=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)
    local mod={read=function(_,name) return name end}
    for _,profile in ipairs({{compact=true,glsl3=true},{glsl3=true},{glsl3=false},{desktop=true,glsl3=true}}) do
        local compact=profile.compact or false
        local mobile=not (compact or profile.desktop)
        local shaders={}
        function graphics.getRendererInfo() return profile.desktop and "OpenGL" or "OpenGL ES" end
        function graphics.getSupported() return {glsl3=profile.glsl3} end
        function graphics.newShader(source)
            -- The mock mod returns the filename as the shader body.
            local name=source:match("[^\n]+$")
            local precise=name=="air.glsl" or name=="lens.glsl" or name=="light.glsl" or name=="coverage.glsl" or name=="relief.glsl"
            local glsl3=source:find("#pragma language glsl3",1,true)==1
            assert(glsl3==(mobile and profile.glsl3 and precise),"wrong shader profile for "..name)
            shaders[name]=source
            if name=="light.glsl" and not source:find("SUN_PASS",1,true) then
                local solid,bounded=source:find("#define SOLID",1,true),source:find("#define RELIEF",1,true)
                -- With the water maps this would need a ninth texture, more
                -- than OpenGL ES 2 promises.
                local wanted=not compact and (solid or not mobile or profile.glsl3)
                assert(not bounded==not wanted,"wrong shadow bounds in a scene program")
            end
            return create()
        end
        local parts={targets=targets,scenery={},camera={compact=function() return compact end}}
        local function import(name) return parts[name] or {} end
        calls,fail=0,nil
        local renderer=loadRenderer(mod,import)
        assert(parts.scenery.mobile==mobile,"wrong OpenGL ES terrain policy")
        local prefix=mobile and profile.glsl3 and "#pragma language glsl3\n" or ""
        for _,name in ipairs({"air.glsl","lens.glsl"}) do
            local outlines=profile.desktop and name=="lens.glsl" and "#define RESOLVE_EDGES\n" or ""
            local expected=not compact and outlines..prefix..name or nil
            assert(shaders[name]==expected,"wrong depth shader profile for "..name)
        end
        assert(live>0)
        renderer.disposeField(function(...) targets.release({...}) end)
        assert(live==0)
        for i=1,calls do
            calls,fail=0,i
            local ok,err=pcall(loadRenderer,mod,import)
            assert(not ok and tostring(err):find("injected setup failure") and live==0,"startup leak at step "..i)
        end
    end
end

-- A fast panel can reuse a shadow when poses match. A new pose, removed
-- actor, prop or atlas edit must restore the clean scenery before filtering.
do
    local function noop() end
    local function value(fn,key)
        for i=1,100 do
            local name,v=debug.getupvalue(fn,i)
            if name==key then return v,i end
            if not name then error("missing "..key) end
        end
    end
    local function resource()
        local function setFilter(self,min,mag)
            assert(min==mag)
            self.filter=min
        end
        return {send=noop,setFilter=setFilter,getWidth=function() return 768 end,getHeight=function() return 768 end,
            getDimensions=function() return 768,768 end}
    end
    local g={newCanvas=resource,newShader=resource,getSupported=function() return {glsl3=true} end,
        getRendererInfo=function() return "OpenGL ES","3.2","ARM","Mali-G52" end,getCanvasFormats=function() return {r16f=true} end,
        setShader=noop,setDepthMode=noop,setBlendMode=noop}
    local player={moving=true,cellX=2,cellY=2,targetX=3,targetY=2,px=33,py=32,progress=1,stepFrames=16}
    local cap,rate,clock={current=0},120,{accum=1/120,STEP=1/60}
    local host={["src.core.FrameCap"]=cap,["src.core.RefreshRate"]={hz=function() return rate end},
        ["src.core.FixedStep"]=clock,["src.core.game3.player"]=player}
    local env=setmetatable({love={graphics=g},require=function(name) return host[name] or {} end},{__index=_G})
    local modules={sunmap=dofile("mods/papermon/sunmap.lua"),mesh={drawBounds=noop},instances={draw=noop}}
    modules.timeofday=dofile("mods/papermon/timeofday.lua")
    local function import(name) return modules[name] or {} end
    modules.camera=assert(loadfile("mods/papermon/camera.lua"))({},import)
    local render=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)({read=function() return "" end},import).render
    local pacing=value(render,"pacing")
    local ctx={width=900,height=800}
    local _,motion=pacing(ctx,0)
    assert(motion.x==.5 and motion.y==0 and player.px==33,"display pacing altered the simulation")
    ctx.transition=true
    assert(select(2,pacing(ctx,0)).x==0,"interpolated during warp")
    ctx.transition=false
    cap.current=60
    assert(not select(2,pacing(ctx,0)),"ignored the selected frame limit")
    cap.current,rate=120,60
    assert(not select(2,pacing(ctx,0)),"ignored panel refresh")

    -- A square handheld starts at native size, even though its pixel
    -- count is slightly above the default tier used on dense phones.
    ctx.width,ctx.height=720,720
    local now=0
    local function field(count,hz)
        local budget
        for _=1,count do
            now=now+1/hz
            budget=pacing(ctx,now)
        end
        return modules.camera.fieldSize(ctx.width,ctx.height,"OpenGL ES",false,budget)
    end
    cap.current=30
    assert(field(90,30)==720,"selected 30 FPS cap reduced handheld resolution")
    cap.current=60
    assert(field(60,60)==720 and field(1,5)==720 and field(60,60)==720,"one hitch reduced handheld resolution")
    ctx.transition=true
    assert(field(30,10)==720,"counted a transition against walking")
    ctx.transition=false
    player.moving=false
    assert(field(30,10)==720,"idle frames reduced handheld quality")
    player.moving=true
    assert(field(16,30)==720,"reduced quality before two slow samples")
    player.moving=false
    assert(field(5,30)==720,"resized the field after the player stopped")
    player.moving=true
    assert(field(30,50)==608,"missed frame target did not skip the near-native 704 tier")
    assert(field(12,10)==528,"sustained stalls left the handheld above its minimum tier")
    assert(field(60*47,60)==608 and field(60*47,60)==720,"handheld failed to return to native size")
    for _=1,5 do
        field(2,10)
        player.moving=false
        field(1,10)
        player.moving=true
    end
    assert(field(1,10)==528,"step boundaries hid sustained slow frames")
    assert(field(60*93,60)==720)
    assert(field(30,30)==528,"sustained low rate did not reduce handheld resolution")
    ctx.width,ctx.height=720,480
    local w,h=field(30,30)
    ctx.width,ctx.height=480,720
    local x,y=field(1,60)
    assert(w==y and h==x and math.abs(w*h-528^2)<1024,"rotation lost the learned handheld budget")
    ctx.width,ctx.height=480,320
    w,h=field(60,20)
    assert(w==480 and h==320,"small field upscaled past native")
    ctx.width,ctx.height=1080,1920
    w,h=field(1,60)
    assert(math.abs(w*h-704^2)<2048,"larger target inherited the small display budget")

    local sun=value(render,"sunlight")
    local combined,environment=value(sun,"shadow"),value(sun,"environment")
    local contact=value(value(sun,"floorShadows"),"contactMask")
    local _,slot=value(sun,"grid")
    local grid={outdoor=true,originX=0,originZ=0,texture={getDimensions=function() return 16,16 end}}
    debug.setupvalue(sun,slot,grid)
    local target,blend,filtered
    local clears,copies,actors,masks=0,0,0,0
    local body={}
    function g.setCanvas(t) target=t end
    function g.setBlendMode(mode) blend=mode end
    function g.clear(red,green,blue,alpha)
        if target==combined then
            assert(red==0 and green==0 and blue==0 and alpha==1)
            clears=clears+1
        end
    end
    function g.discard(color) assert(target~=combined or not color,"discarded a floating-point shadow") end
    function g.draw(src)
        if target==combined then
            if src==body then
                assert(blend=="lighten")
                actors=actors+1
            else
                assert(src==environment and src.filter=="nearest" and blend=="replace")
                copies=copies+1
                assert(clears==copies,"shadow copy without clear")
            end
        elseif target==contact then
            assert(src.filter=="linear" and blend=="replace","incorrect floor shadow sampling or blending")
            filtered,masks=src,masks+1
        end
    end
    local function step(i,same,people,props)
        blend="alpha"
        sun({0,0},{-.84,.48},32,i/120,{0,0},{0,0},people,props,28,same)
        assert(value(sun,"shadow")==filtered,"scene and floor sampled different shadows")
    end
    step(0,false,body)
    step(1,true,body)
    assert(copies==1 and actors==1,"rebuilt a matching shadow")
    step(2,false,body)
    step(3,true,body,{})
    step(4,false,body)
    grid.paintVersion=1
    step(5,true,body)
    step(6,false,nil)
    step(7,false,nil)
    assert(copies==5 and actors==5 and masks==6 and filtered==environment,"stale caster or duplicate empty shadow")

    -- Room actors use contact stamps. An extra prop needs its own combined
    -- map, then the clean map must take over again without another copy.
    grid.outdoor,grid.paintVersion=false,2
    step(8,false,body)
    assert(copies==5 and masks==7 and filtered==environment,"copied clean room scenery")
    step(9,false,body,{})
    assert(copies==6 and actors==5 and masks==8 and filtered==combined,"missing room prop shadow")
    step(10,false,body)
    step(11,false,body)
    assert(clears==6 and copies==6 and masks==9 and filtered==environment,"did not restore clean room lighting")
    -- Matching props keep their combined map. Any mismatch replaces it.
    step(12,false,body,{})
    step(13,true,body,{})
    assert(copies==7 and masks==10 and filtered==combined,"rebuilt matching prop shadows")
    step(14,false,body,{})
    assert(copies==8 and masks==11,"kept a moved prop's shadow")
    step(15,true,body)
    assert(copies==8 and masks==12 and filtered==environment,"kept a removed prop's shadow")

    -- A reused shader must lose the outdoor tint on entering a room or cave.
    modules.timeofday.api.register("clock",function() return 22 end)
    modules.timeofday.update(0)
    local material=value(render,"applyMaterial")
    local shader={send=function(self,key,v) self[key]=v end,hasUniform=function() return true end}
    grid.x0,grid.z0,grid.x1,grid.z1=0,0,9,9
    grid.glowMap={}
    for _,cave in ipairs({false,true}) do
        grid.outdoor,grid.cave=true,false
        material(shader,ctx,{},0)
        assert(shader.dusk>0 and shader.timeShade[1]>0 and shader.lampPower>0,"missing outdoor night lighting")
        grid.outdoor,grid.cave=false,cave
        material(shader,ctx,{},0)
        assert(shader.dusk==0 and shader.lampPower==1,"outdoor dusk reached an indoor pool")
        for i=1,3 do assert(shader.timeShade[i]==0,"outdoor shade reached an interior") end
    end
    grid.glowMap=nil
end

-- Scenery shadows can trail the camera by a fraction of a tile. Never
-- reuse the height field for another patch, projection or light direction.
do
    local sun=assert(loadfile("mods/papermon/sunmap.lua"))()
    -- The shadow edge must span the same floor distance on both
    -- renderer paths. Leaving the office restores the original kernel.
    local office={officeWall={0,0}}
    local step,wide,diffusion=sun.floorFilter(office,28)
    assert(wide>step and wide<2*step and diffusion>0 and diffusion<1)
    for _,extent in ipairs({32,48,96}) do
        local a,b,d=sun.floorFilter(office,extent)
        assert(math.abs(a*extent-step*28)<1e-8 and math.abs(b*extent-wide*28)<1e-8 and d==diffusion)
    end
    local g,slope={},{-.84,.48}
    local a,b,d=sun.floorFilter(g,28)
    assert(a==.062/28 and not b and d==0,"office diffusion leaked into ordinary maps")
    -- Compare the entire impulse response, including the outermost
    -- bilinear footprint. Wide office kernels must keep all five taps.
    for _,extent in ipairs({28,31,37,48,64,96}) do
        local stride=sun.floorFilter(g,extent)
        local offset,side=sun.maskFilter(stride,256)
        assert(side and offset*256>=1 and offset*256<=2)
        for i=-3,3 do
            local function tap(x) return math.max(0,1-math.abs(i-x*256)) end
            local function pair(x) return tap(x)+tap(-x) end
            local original=.227027*tap(0)+.316216*pair(stride*1.384615)+.070270*pair(stride*3.230769)
            local packed=(.999999-2*side)*tap(0)+side*pair(offset)
            assert(math.abs(original-packed)<1e-8,"changed contact shadow blur")
        end
    end
    assert(sun.maskFilter(step,256)==step and not select(2,sun.maskFilter(step,256)))
    local last,draws=nil,0
    for tick=0,59 do
        local centre={tick/16,0}
        if not sun.reusable(last,g,tick/60,centre,slope,28) then
            last={grid=g,time=tick/60,centre=centre,slope=slope,extent=28}
            draws=draws+1
        end
    end
    assert(draws<=15,"repeated scenery shadow pass during walking")
    assert(not sun.reusable(last,{},last.time,last.centre,slope,28))
    assert(not sun.reusable(last,g,last.time,last.centre,{-1.25,.62},28))
    assert(not sun.reusable(last,g,last.time,last.centre,slope,32))
    assert(not sun.reusable(last,g,last.time,{8,0},slope,28))
    assert(not sun.reusable(last,g,last.time+.1,last.centre,slope,28))
    g.still=true
    assert(sun.reusable(last,g,last.time+.1,last.centre,slope,28))
    assert(not sun.reusable(last,g,last.time+.1,{last.centre[1]+.1,0},slope,28),"stationary shadow drift")
    g.paintVersion=1
    assert(not sun.reusable(last,g,last.time+1/120,last.centre,slope,28),"atlas flipped inside the shadow interval")
    assert(not sun.reusable(last,g,last.time+.1,last.centre,slope,28),"stale shadow after atlas refresh")

    local cached={grid=g,centre={12,20},slope=slope,extent=48}
    local camera={10,28}
    assert(sun.cached(cached,g,camera,slope,48,10))
    assert(not sun.cached(cached,g,{12,31},slope,48,10))
    assert(not sun.cached(cached,g,camera,{-1.25,.62},48,10))
    assert(not sun.cached(cached,{},camera,slope,48,10))
    g.cx,g.cz=24,20
    for _,start in ipairs({1.5,9.5,38.5,46.5}) do
        local origin=sun.origin(g,{start,20},12.5,.125)
        local patch={grid=g,centre=origin,slope=slope,extent=48}
        local finish=start+(start<24 and 16 or -16)
        assert(sun.cached(patch,g,{start,20},slope,48,12.5))
        assert(sun.cached(patch,g,{finish,20},slope,48,12.5),"shadow refresh on a short city walk")
        assert(origin[1]%.125==0 and origin[2]==20,"shadow origin moved off the texel grid")
    end
    local nextOrigin=sun.origin(g,{37,20},12.5,.125,cached)
    assert(nextOrigin[1]==37,"scrolling toward a gate wasted forward coverage")
    local window=sun.window(cached,camera,256/384)
    for axis=1,2 do
        local point=camera[axis]+.125
        local uv=.5+(point-camera[axis])/32
        local sceneUV=.5+(point-cached.centre[axis])/48
        assert(math.abs(window[axis]+uv*window[3]-sceneUV)<1e-10,"actor shadow slid across scenery")
    end
end
do
    local loadWater=assert(loadfile("mods/papermon/water.lua"))
    local pixels={}
    local function image()
        return {setPixel=function(_,x,z,...) pixels[z*5+x]={...} end,release=function() end}
    end
    local function texture() return {setFilter=function() end} end
    local love={graphics={newImage=texture},image={newImageData=image}}
    setfenv(loadWater,setmetatable({love=love},{__index=_G}))
    local water=loadWater({},function() end)
    -- Both cascades and the cave trickle must stay put when the
    -- terrain moves to a different atlas origin.
    local import=assert(loadfile("tools/papermon_modules.lua"))({water=water,art={},rubble={}})
    local mesh,fountains,caveforms=import("mesh"),import("fountains"),import("caveforms")
    local sheet={getDimensions=function() return 512,256 end}
    local world={contact=function() end,glow=function() end,at=function() return {plate=.375} end}
    local function spring(m,g,x,z)
        caveforms.detail(m,g,x,z,{outlet=true,springLip={0,.93,.05}})
    end
    for _,draw in ipairs({fountains.garden,fountains.lobby,spring}) do
        local original
        for _,origin in ipairs({-2,1}) do
            local m=mesh.new(sheet,origin,origin)
            draw(m,world,3,5)
            local impacts,ends,drops={},{},0
            local cx,cz=3.5,draw==fountains.garden and 6.01 or 6.85
            local level=draw==fountains.garden and 5.27/16 or 0
            local limit=draw==fountains.garden and 17.92/16 or 1.32
            local cap,sheets,wash=0,0,0
            for i,p in ipairs(m.vertices) do
                if p[9]==23 and math.abs(p[10]-1)<1e-6 then ends[#ends+1]=p end
                if draw==spring and p[9]==23 then
                    assert(p[2]>.375 and math.abs(p[6])>.5,"flat or submerged spring")
                end
                if p[9]>=38 and p[9]<=40 then
                    local u,v=(p[4]-p[13])/(p[15]-p[13]),(p[5]-p[14])/(p[16]-p[14])
                    assert(u>=0 and u<=1 and v>=0 and v<=1,"flow outside its surface")
                    if original then
                        local q=original[i]
                        assert(math.abs((q[4]-q[13])/(q[15]-q[13])-u)<1e-6,"sheet moved with atlas")
                        assert(math.abs((q[5]-q[14])/(q[16]-q[14])-v)<1e-6,"fall moved with atlas")
                    end
                    local dx,dz=p[1]-cx,p[3]-cz
                    assert(dx*dx+dz*dz<limit^2 and p[2]>level,"water beyond basin")
                    if p[9]==38 then
                        assert(p[7]>.99 and p[2]>level+1,"missing flat upper pool")
                        cap=cap+1
                    elseif p[9]==39 then
                        assert(p[6]*dx+p[8]*dz>0,"folded overflow")
                        sheets=sheets+1
                    else
                        assert(p[7]>.99 and p[2]<level+.02,"foam off waterline")
                        wash=wash+1
                    end
                end
                if p[9]==31 or p[9]==32 then
                    if original then
                        for _,j in ipairs({4,5,13,14}) do assert(p[j]==original[i][j],"splash moved with atlas") end
                    end
                    if p[9]==31 and p[4]<0 and p[5]<0 then impacts[#impacts+1]=p end
                    if p[9]==32 then
                        assert(p[15]==0,"jet spray is timed like a waterfall")
                        assert(p[11]>0 and p[10]^2+p[12]^2<.04,"droplet beyond basin")
                        if draw~=spring then
                            local dx,dz=p[13]-cx,p[14]-cz
                            assert(p[2]<level+.08 and dx*p[10]+dz*p[12]>0,"spray above the lip or flowing inward")
                            assert((dx+p[10])^2+(dz+p[12])^2<limit^2,"spray beyond rim")
                        end
                        drops=drops+1
                    end
                end
            end
            if draw==spring then
                assert(#impacts==1 and drops>=4,"missing spring splash")
            else
                assert(#ends==0 and #impacts==0 and drops>=24,"isolated jets or missing spray")
                assert(cap==24*3 and sheets==24*6*6 and wash==24*6,"incomplete fountain")
            end
            for _,p in ipairs(impacts) do
                local found=false
                for _,tip in ipairs(ends) do
                    if (tip[1]-p[13])^2+(tip[3]-p[14])^2<.05^2 and math.abs(tip[2]-p[2])<.06 then found=true end
                end
                assert(found,"impact separated from its jet")
            end
            original=m.vertices
        end
    end
    local swimmer=mesh.new(sheet)
    water.ripple(swimmer,3,0,5,.322,.498,.56,12)
    for _,p in ipairs(swimmer.vertices) do assert(p[9]==18,"swimmer emits fountain spray") end

    local runs={{x=-12,right=-8,z=0},{x=8,right=12,z=0},{x=0,right=1,z=14}}
    local cam={.63,.777,80,0,originY=.554}
    assert(not water.visible(runs,cam,{0,0},800,1200),"dry gap rendered a mirror")
    assert(water.visible(runs,cam,{3,0},800,1200),"pond clipped at screen edge")
    assert(water.visible(runs,cam,{0,4},800,1200),"southern shoreline missed")
    cam[4]=1/42
    assert(water.visible({{x=6.5,right=7.5,z=-12}},cam,{0,0},800,1200),"perspective clipped distant water")
    -- Both a raised shelf at the bottom of the view and a low pool
    -- below a high camera can be visible beyond the flat-water horizon.
    local shelf={{x=0,right=1,z=9}}
    local pool={{x=0,right=1,z=-11}}
    for _,inverse in ipairs({0,1/42}) do
        local eye={.63,.777,80,inverse,originY=.5,lift=0}
        assert(not water.visible(shelf,eye,{0,0},800,640))
        assert(water.visible(shelf,eye,{0,0},800,640,0,4),"raised water clipped")
        eye.lift=4
        assert(water.visible(pool,eye,{0,0},800,640,0,2),"water below stairs clipped")
        assert(not water.visible(pool,eye,{0,30},800,640,0,2),"offscreen reflection drawn")
    end

    -- Every mirror lookup must stay inside the wet bands even on an
    -- odd-sized viewport with lift, perspective and a rippled shoreline.
    for _,inverse in ipairs({0,1/42}) do
        local eye={.63,.777,80,inverse,originY=.554,lift=1.5}
        local view={w=201,h=161,cam=eye,scale=80*161/641}
        for _,run in ipairs({{x=-2,right=2,z=-3},{x=-20,right=-15,z=-20},{x=16,right=18,z=17}}) do
            local bands=water.mirrorBands({run},eye,{0,0},801,641,view.w,view.h)
            for _,x in ipairs({run.x,run.right}) do for _,z in ipairs({run.z,run.z+.5,run.z+1}) do
                local lens=math.max(.25,1-inverse*(z*eye[2]-eye.lift*eye[1]))
                for sign=-1,1,2 do
                    local u=.5+(x/lens+sign*.043)*eye[3]/801
                    local v=eye.originY+((z*eye[1]+eye.lift*eye[2])/lens+sign*.076)*eye[3]/641
                    local dx=(math.max(0,math.min(1,u))-.5)*view.w/view.scale
                    local dy=(math.max(0,math.min(1,v))-eye.originY)*view.h/view.scale
                    assert(bands:reaches(view,dx,dx,dy,dy,1,1),"lost a reflected texel")
                end
            end end
            assert(not bands:reaches(view,0,0,3,3,1,1),"dry mirror band retained a tree")
        end
    end

    -- The reverse sweep meets a dry corner and a different shallow
    -- edge. Check both distance channels, including diagonal steps.
    local g={x0=0,z0=0,x1=4,z1=4,water={deep=true},climb=true,
        chunks={bands={{minY=-.5,maxY=1},{minY=0,maxY=4}}}}
    function g:at(x,z)
        local wet=x~=4 or z~=4
        return {water=wet,deep=wet and x>0,beh=x==0 and 0x13 or 0x16}
    end
    water.prepare(g)
    assert(g.water.low==-.5 and g.water.high==4,"incomplete height range on a slope")
    for z=0,4 do for x=0,4 do
        local p=pixels[z*5+x]
        local distance=math.min(5,math.abs(x-z)+1.414*(4-math.max(x,z)))
        assert(math.abs(5*p[1]-distance)<1e-6 and math.abs(5*p[4]-math.min(x,distance))<1e-6)
        assert(p[2]==(x==0 and 1 or 0) and p[3]==1-p[2])
    end end
    assert(#g.water.runs==5 and g.water.runs[5].right==4)
end
-- A replacement stream takes over all attributes before the next draw.
do
    local live=0
    local function noop() end
    local function stream(_,capacity)
        live=live+1
        return {getVertexCount=function() return capacity end,setVertices=noop,
            release=function(self) assert(not self.released);self.released=true;live=live-1 end}
    end
    local graphics={newMesh=stream,drawInstanced=noop,getSupported=function() return {} end,getRendererInfo=noop}
    local model={attachAttribute=noop,setTexture=noop,release=noop}
    local parts={mesh={new=function() return {join=noop,reverse=noop,vertices={},upload=function() return model end} end,
        bounds=function() return {-1,0,-1,1,1,1} end,opaqueModel=function() return true end}}
    local loadInstances=assert(loadfile("mods/papermon/instances.lua"))
    setfenv(loadInstances,setmetatable({love={graphics=graphics}},{__index=_G}))
    local instances=loadInstances({},function(name) return parts[name] end)
    for _,n in ipairs({1,33,34}) do
        local g={x0=0,z0=0}
        for i=1,n do instances.place(g,noop,i,0,0,1,1,1) end
        instances.upload(g)
        assert(live==1,"replaced placement buffer retained")
    end
    instances.discard()
    assert(live==0)

    -- One grove straddles both edges of the camera. Its southern crowns
    -- reach into the field, its northern ones only into the reflection.
    -- A crop away from screen centre needs a third, much shorter list.
    local grove={x0=0,z0=0,water={},tileSize={1,1}}
    local cast={setTexture=noop}
    function cast:release() assert(not self.released);self.released=true end
    function parts.mesh.new()
        return {join=noop,reverse=noop,vertices={},indices={},upload=function(self)
            if self.canopy or #self.vertices==0 then return model end
            assert(#self.vertices==3 and table.concat(self.indices,",")=="1,2,3,1,3,2",
                "sun mesh merged different atlas samples or changed the triangle order")
            return cast
        end}
    end
    local function pine(shape)
        shape.canopy=true
        local function leaf(u,n) return {1,2,3,u,0,n,0,1,1,n,1,1,0,0,1,1} end
        local a,b,c,d=leaf(0,1),leaf(1,1),leaf(0,1),leaf(0,-1)
        c[16]=2
        shape.vertices,shape.indices={a,b,c,d},{1,2,3,4,3,2}
    end
    local function plant(x,z) instances.place(grove,pine,x,0,z,1,1,1) end
    plant(0,8.5)
    plant(0,-8.5)
    plant(4,0)
    plant(-4,0)
    plant(6.035,0) -- just within reach of the wind
    for i=1,12 do plant(10,i) end
    local drawn,uploads,lastMesh=nil,0
    function model:attachAttribute(_,buffer) self.bound=buffer end
    cast.attachAttribute=model.attachAttribute
    function graphics.newMesh(...)
        local buffer=stream(...)
        function buffer:setVertices(rows)
            uploads=uploads+1
            self.rows={}
            for i,row in ipairs(rows) do self.rows[i]=row end
        end
        return buffer
    end
    parts.mesh.bounds=function() return {-1,0,-1,1,4,1} end
    function graphics.drawInstanced(mesh,count)
        local bound=mesh.bound
        lastMesh=mesh
        drawn={}
        assert(not bound.released)
        for i=1,count do drawn[i]=assert(bound.rows[i]) end
    end
    local planted={}
    for i,row in ipairs(grove.instances[pine]) do planted[i]=row end
    instances.upload(grove)
    local cam={.8,.6,100,0,lift=0,originY=.5}
    local bounds={minX=-20,maxX=20,minZ=-20,maxZ=20,cam=cam,centre={0,0},w=1000,h=1000,scale=100}
    instances.prepare(grove,bounds.centre,cam,10,10,{0,0},32,false)
    local function check(reflect,sun,expected)
        drawn={}
        instances.draw(grove,{send=noop},reflect,sun,bounds)
        assert(#drawn==#expected,"wrong tree count")
        assert(#drawn==0 or lastMesh==(sun and cast or model),"wrong canopy mesh for this pass")
        if sun then
            local seen={}
            for _,row in ipairs(drawn) do seen[row]=true end
            for _,j in ipairs(expected) do assert(seen[planted[j]],"lost a shadow") end
        else
            -- Trees are planted from the back. The nearest must come first.
            for i,j in ipairs(expected) do assert(drawn[#drawn+1-i]==planted[j],"reordered the grove") end
        end
    end
    for pass=1,2 do
        bounds.w,bounds.h,bounds.scale=250,250,25
        check(true,false,{2,3,4,5})
        bounds.w,bounds.h,bounds.scale=1000,1000,100
        check(false,false,{1,3,4,5})
        bounds.crop={left=850,top=450,r=50}
        check(false,false,{3})
        bounds.crop.left=450
        check(false,false,{})
        bounds.crop=nil
        check(false,true,{1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17})
        assert(uploads==4 and live==4,"unchanged placements uploaded again on pass "..pass)
    end
    bounds.wet={reaches=function(_,_,x) return x>0 end}
    check(true,false,{3,5})
    check(false,false,{1,3,4,5})
    instances.discard()
    assert(live==0 and cast.released,"canopy placement resources retained")

    -- On old drivers each placement costs a draw plus three uniforms.
    -- Preserve the shadow-only row and the original per-object parameters.
    graphics.getSupported=function() return {instancing=false} end
    local g={x0=-5,z0=-9,tileSize={1,1}}
    for _,x in ipairs({-36,12,0,45}) do
        instances.place(g,noop,x,1,0,2,3,1,4,5,.75)
    end
    instances.upload(g,true)
    assert(live==0 and g.manual and g.filterInstances and g.draws[1].rows)
    local positions,shader={},{}
    function shader:send(name,p)
        if name=="modelPosition" then
            assert(p[2]==1 and p[3]==0 and p[4]==.75)
            positions[#positions+1]=p[1]
        elseif name=="modelScale" then assert(p[1]==2 and p[2]==3 and p[3]==1)
        elseif name=="modelMaterial" then assert(p[1]==9 and p[2]==14) end
    end
    graphics.draw=function(item) assert(item==model) end
    local cam={1,0,1,0,lift=0,originY=.5}
    instances.prepare(g,{0,0},cam,10,10,{0,0},28,false)
    instances.draw(g,shader)
    assert(#positions==1 and positions[1]==0,"manual draws submitted offscreen rows")
    instances.draw(g,shader,false,true)
    assert(#positions==3 and positions[2]==0 and positions[3]==12,"manual shadow caster missing")
    instances.prepare(g,{45,0},cam,10,10,{0,0},28,true)
    instances.draw(g,shader)
    assert(#positions==4 and positions[4]==45,"manual camera retained an obsolete prefix")
    instances.prepare(g,{80,0},cam,10,10,{0,0},28,true)
    instances.draw(g,shader)
    assert(#positions==4,"an empty view replayed stale uniforms")
    instances.releasePrivate(g)
end

-- A compacted stream must retain tall silhouettes and offscreen casters,
-- but repeated draws within the same camera bucket must not resubmit it.
do
    local uploads,counts={},{}
    local function noop() end
    local graphics={drawInstanced=function(_,n) counts[#counts+1]=n end}
    local loadInstances=assert(loadfile("mods/papermon/instances.lua"))
    setfenv(loadInstances,setmetatable({love={graphics=graphics}},{__index=_G}))
    local instances=loadInstances({},noop)
    local retired=0
    local function retire() retired=retired+1 end
    local private={privateModels={{mesh={release=retire},stream={release=retire}}}}
    instances.releasePrivate(private)
    instances.releasePrivate(private)
    assert(retired==2,"private placement resources leaked or released twice")
    local batch={true,0,bounds={-.5,0,-.5,.5,4,.5},rows={},stream={}}
    function batch.stream:setVertices(rows) uploads[#uploads+1]={unpack(rows)} end
    for _,point in ipairs({{12,0},{0,0},{0,13},{0,-13},{30,0}}) do
        batch.rows[#batch.rows+1]={point[1],0,point[2],1,1,1,1}
    end
    local function size() return 512 end
    local g={draws={batch},filterInstances=true,texture={getWidth=size,getHeight=size}}
    local cam={.63,.777,80,0,originY=.554,lift=0}
    local function prepare(x) instances.prepare(g,{x,0},cam,10,10,{-.84,.48},28) end
    prepare(0)
    prepare(.9)
    assert(#uploads==1 and #uploads[1]==4 and uploads[1][3]==batch.rows[1] and uploads[1][4]==batch.rows[4],
        "lost shadow-only instances behind and beside camera")
    local shader={send=noop}
    instances.draw(g,shader)
    instances.draw(g,shader,true)
    instances.draw(g,shader,false,true)
    assert(counts[1]==2 and counts[2]==2 and counts[3]==4,"incorrect instance pass ranges")
    prepare(34)
    assert(#uploads==2 and #uploads[2]==1 and uploads[2][1]==batch.rows[5],"stale instance selection")
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    assert(#uploads[3]==2 and uploads[3][1]==batch.rows[2] and uploads[3][2]==batch.rows[3],
        "single-pass culling lost a visible crown or retained an offscreen caster")
    instances.prepare(g,{.5,0},cam,10,10,{-.84,.48},28,true)
    assert(#uploads==3,"unchanged visible rows were uploaded again")
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,false)
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    assert(#uploads==4 and #uploads[4]==4 and batch[2]==2,"matching field prefix was uploaded twice")
    batch.opaque=true
    instances.draw(g,shader,false,false,nil,true)
    instances.draw(g,shader,false,false,nil,false)
    assert(#counts==4 and counts[4]==2,"opaque instances skipped or drawn twice")
    local drawn=0
    graphics.draw=function() drawn=drawn+1 end
    local propBatch={manual=true,texture=g.texture,unit=1,draws={{true,2,{{{1,0,1,1},{1,1,1},{0,0}},{{20,0,20,1},{1,1,1},{0,0}}}}}}
    instances.draw(propBatch,shader,false,false,{minX=-2,maxX=4,minZ=-2,maxZ=4})
    assert(drawn==1,"manual prop bounds culling")
    batch.rows[6]={0,0,-29,1,1,1,1}
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},58,false,28)
    assert(#uploads[5]==5 and uploads[5][5]==batch.rows[6],"portrait pass lost a northern caster or packed a distant side row")
    g.water={}
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,false)
    assert(batch[2]==3 and batch.visible[3]==batch.rows[4],"dropped an offscreen tree reflected at the far bank")
    g.water=nil
    local forest={rows={},bounds=batch.bounds,stream=batch.stream}
    for i=1,33 do forest.rows[i]={i<=16 and 100 or i==33 and 0 or -100,0,0,1,1,1,1} end
    g.draws={forest}
    instances.prepare(g,{1,0},cam,10,10,{-.84,.48},28,true)
    assert(forest[2]==1 and forest.visible[1]==forest.rows[33],"partial instance group lost")
    instances.prepare(g,{100,0},cam,10,10,{-.84,.48},28,true)
    assert(forest[2]==16 and forest.visible[16]==forest.rows[16],"cached groups changed instance order")

    local edge={rows={{6.5,0,0,1,1,1,1},{0,0,12,1,1,1,1},{6.9,0,-6,1,1,1,1}},bounds=batch.bounds,stream=batch.stream}
    g.draws={edge}
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    local view=g.instanceView
    instances.prepare(g,{.49,.49},cam,10,10,{-.84,.48},28,true)
    assert(g.instanceView==view and edge[2]==2 and edge.visible[1]==edge.rows[1],"lost edge of rounded camera bucket")
    local groups=edge.groups
    cam.lift=3
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    assert(edge.groups==groups and edge[2]==1 and edge.visible[1]==edge.rows[1],"camera lift used stale visibility")
    cam.lift,cam[4]=0,.025
    instances.prepare(g,{0,0},cam,10,10,{-.84,.48},28,true)
    assert(edge.groups~=groups and edge.visible[edge[2]]==edge.rows[3],"lens change reused orthographic bounds")
    -- Shrinking a prefix changes only the draw count. A new row in the
    -- middle must replace the GPU contents and invalidate the old tail.
    local line={rows={},bounds=batch.bounds,stream=batch.stream}
    for i=1,4 do line.rows[i]={(i-1)*4,0,0,1,1,1,1} end
    cam[4]=0
    g.draws={line}
    local before=#uploads
    local function step(x,n,writes)
        instances.prepare(g,{x,0},cam,10,10,{-.84,.48},28,true)
        assert(line[2]==n and #uploads==before+writes,"incorrect visible prefix upload")
    end
    step(4,3,1)
    step(0,2,1)
    step(-20,0,1)
    step(4,3,1)
    step(12,2,2)
    assert(#line.visible==2 and line.visible[1]==line.rows[3] and line.visible[2]==line.rows[4])
    step(8,3,3)
    assert(line.visible[1]==line.rows[2] and line.visible[3]==line.rows[4])
    local sends=0
    instances.draw(g,{send=function() sends=sends+1 end},false,false,nil,true)
    assert(sends==0,"empty material pass changed shader state")

    -- A failed write must never make the next attempt look like a cache hit.
    local write=line.stream.setVertices
    line.stream.setVertices=function() error("rejected instance upload") end
    assert(not pcall(step,0,2,4))
    line.stream.setVertices=write
    step(0,2,4)
    local current=g.instanceView
    instances.prepare(g,{0,0},cam,10,10,{1,0},60,true)
    assert(current==g.instanceView,"lighting change invalidated camera-only selection")
    instances.prepare(g,{0,0},cam,10,10,{0,1},12,false)
    assert(line.sunCount==3)
    instances.prepare(g,{0,0},cam,10,10,{0,1},30,false)
    assert(line.sunCount==4,"shadow extent change omitted an offscreen caster")
end
local visible,visibleMesh
-- A relative view shifts a door into the patch of the previous map. The
-- host still culls its animation against the door's own map.
do
    local function noop() end
    local function create()
        return {setFilter=noop,send=noop,getWidth=function() return 768 end,release=noop}
    end
    local graphics={newCanvas=create,newShader=create,getCanvasFormats=function() return {} end,
        getRendererInfo=function() return "OpenGL" end,getSupported=function() return {} end,
        setCanvas=noop,clear=noop,setColor=noop}
    local anim,drawn,corner={x=3,y=7,size="1x1"}
    local doors={getActiveAnim=function(id) return id=="Y" and anim end,
        draw=function(x,y,w,h) drawn={x,y,w,h} end}
    local env=setmetatable({love={graphics=graphics},require=function(name)
        return name=="src.core.game3.doors" and doors or {} end},{__index=_G})
    local mesh={new=function() return {quad=function(_,a) corner=a end,upload=function() return "door" end} end}
    local parts={mesh=mesh,targets={fit=create},camera={compact=function() return false end}}
    local renderer=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)(
        {read=function(_,name) return name end},function(name) return parts[name] or {} end)
    local function upvalue(f,name)
        for i=1,math.huge do
            local key,value=debug.getupvalue(f,i)
            if not key then return end
            if key==name then return value,i end
        end
    end
    local entrance=assert(upvalue(renderer.render,"entrance"))
    local _,slot=upvalue(entrance,"grid")
    local key=function(x,z) return z*8192+x end
    debug.setupvalue(entrance,slot,{key=key,building={[key(8,4)]={}}})
    assert(entrance("Y",5,-3)=="door" and corner[1]==8,"door left its shifted building")
    assert(drawn and drawn[1]-anim.x*16==0 and drawn[2]-(anim.y-1)*16==0,"door animation culled under a relative view")
end

local World={world={}}
local Tiles={_pairs={field={image=true}}}
local Grid={}
local Mesh=assert(loadfile("mods/papermon/mesh.lua"))()
local texture={getDimensions=function() return 512,512 end}
local function noop() end
function Grid.key(x,z) return z*8192+x end
do
    -- Cerulean's blue roof replaces the left two bases.
    local rows={{22,21,20,21,20,21,20,21},{30,29,28,29,28,29,28,29},{0x2a3,0x2a4,0x2a5,0x2a6,20,21,20,21}}
    local g={contact=noop,key=Grid.key,building={},texture=texture,swatch=function() return 0,0 end}
    for _,row in ipairs(rows) do
        for i,id in ipairs(row) do row[i]={pair="field",mid=id,coll=7} end
    end
    function g.at(_,x,z) return rows[z+1] and rows[z+1][x+1] end
    local flora=assert(loadfile("mods/papermon/fieldflora.lua"))()
    local trees={}
    local deps={mesh=Mesh,fieldflora=flora,art={ground=noop},water={},instances={},
        masonry={wall=function(c) return c.wall end},}
    function deps.instances.place(_,build,x,_,z,sx,sy,sz)
        local key=Grid.key(math.floor(x+.5),math.floor(z+.5))
        assert(not trees[key],"duplicate pine")
        trees[key]=z
        if g.roof then
            local m=Mesh.new(texture)
            build(m)
            assert(z>1 and sz>0 and sz<=sx)
            local far=0
            for _,v in ipairs(m.vertices) do
                if not g.bankHeight or v[2]*sy<=g.bankHeight then far=math.max(far,z+v[3]*sz) end
            end
            assert(far<g.roof and far>g.roof-.05,"pine intersects obstacle or leaves excess space")
        end
    end
    local canopy=assert(loadfile("mods/papermon/canopy.lua"))({},function(name) return deps[name] end)
    g.building[Grid.key(0,2)]={rear=3.8}
    for z=0,2 do for x=0,7 do canopy.draw(nil,g,x,z,g:at(x,z)) end end
    for x=1,7,2 do
        assert(trees[Grid.key(x,0)]==.41)
        local base=assert(trees[Grid.key(x,2)],"missing second-row pine")
        assert(base==2.41,"unobstructed covered pine moved off its row")
    end
    -- A deeper roof reaches the right panel on Route 16.
    trees={}
    g.roof=2+1/16
    g.building[Grid.key(1,2)]={rear=g.roof}
    canopy.draw(nil,g,0,1,g:at(0,1))
    assert(next(trees))
    -- A visible left root can share its right half with a roof corner
    -- (Route 16 and Three Island). Also check the row before a roof.
    for _,row in ipairs({2,3}) do
        trees,g.roof={},row+1/16
        g.building={[Grid.key(1,row)]={rear=g.roof}}
        canopy.draw(nil,g,0,2,{mid=36,pair="field"})
        assert(next(trees))
    end
    -- Beside the narrow half of a gatehouse, a pine clears the shoulder
    -- of the wide half and stays on its row (Route 2 and Viridian Forest).
    for _,column in ipairs({0,1}) do
        trees,g.roof={},9+1/16
        local gate={rear=3+1/16,back={x=column==0 and 2 or -8,z=3,w=8,d=6}}
        g.building={[Grid.key(column,9)]=gate}
        canopy.draw(nil,g,0,8,{mid=20,pair="field"})
        local z=select(2,next(trees))
        assert(z and z>8 and z<9,"pine moved behind the narrow half of a gatehouse")
    end
    -- In line with that half, the back wall is still the limit.
    trees,g.roof={},3+1/16
    g.building={[Grid.key(0,3)]={rear=g.roof,back={x=0,z=3,w=8,d=6}}}
    canopy.draw(nil,g,0,2,{mid=20,pair="field"})
    assert(next(trees))
    trees,g.building,g.roof={},{},2
    g:at(0,2).wall=true
    canopy.draw(nil,g,0,1,g:at(0,1))
    assert(next(trees))
    -- Low banks let the upper boughs project over the ledge.
    trees,g.bankHeight={},.375
    local bank=g:at(0,2)
    bank.wall,bank.bankEdges,bank.bankBase=nil,{},0
    canopy.draw(nil,g,0,1,g:at(0,1))
    assert(trees[Grid.key(1,2)]>1.5)
end
local maps={}
function World.computeWorld(data,_,_,reachX,reachZ)
    assert(data==maps and reachX>=0 and reachZ>=0)
    return {}
end
local sheetWait,populateRows,stageGrid=0,0
local survey=8
function Grid.new(def,x,z,rx,rz,checkpoint,compact,fringe,_,_,_,margin)
    if not compact and (def.mapType or 1)<=3 then assert(margin==survey,"planned rock from the patch alone") end
    if def==maps.a or def==maps.b then assert(fringe,"lost connection reach during streaming") end
    builds=builds+1
    local g={def=def,layout=def.midLayout,revision=def.midLayout._revision,
        cx=x,cz=z,rx=rx,rz=rz,x0=x-rx,z0=z-rz,outdoor=true,texture=texture,checkpoint=checkpoint,
        world=World.world,connections={},offsets={},sources={field=Tiles._pairs.field},prepareContact=noop}
    for _,n in ipairs(g.world) do
        g.connections[n.def.midLayout]=n.def.midLayout._revision
        g.offsets[n.def.midLayout]=Grid.key(n.ox,n.oy)
    end
    function g:paint(force)
        assert(not self.released)
        self.painted,self.forced=true,force
    end
    function g:release() assert(not self.released); self.released=true end
    function g.relative(_,dx,dz) return {dx=dx,dz=dz} end
    g.stage=stageGrid
    if checkpoint then
        for _=1,sheetWait do checkpoint(g,true) end
        -- populate() checkpoints every row before Grid.new returns.
        for _=1,populateRows do
            clock=clock+.00025
            checkpoint(g)
        end
    end
    g.sampled=true
    return g
end
local function geometry(m)
    local x,z=m.ox,m.oz
    m:floor(x,z,1,1,0)
    m:tri({x,0,z},{x+1,0,z},{x,1,z},1,2,3,4,5,6,.83,0x3784a1,11)
end
local poolReady,retired=false,false
local spareIndices
local buildSteps=120
local function draw(m,g)
    m.resident=g.resident
    assert(#m.indices==0,"recycled stale indices")
    if spareIndices then
        if m.isolated then
            assert(m.indices~=spareIndices,"private room consumed the outdoor index buffer")
        else
            assert(m.indices==spareIndices,"lost index buffer")
            spareIndices=nil -- a cancelled build may drop the array
        end
    end
    geometry(m)
    m:pin(5) -- only the triangle remains in use for ledge shadows
    if visible then
        for i,v in ipairs(visible) do
            assert(v~=m.vertices[i+4] and v[1]==-999,"pending terrain overwrote visible shadow geometry")
        end
    end
    for _=1,buildSteps do
        clock=clock+.00025
        if g.checkpoint then g.checkpoint(g) end
    end
end
local reverse=Mesh.reverse
function Mesh:reverse()
    self.reversed=true
    reverse(self)
end
function Mesh:upload(previous,grid)
    if grid then
        assert(previous~=visibleMesh,"wrote through the visible terrain buffer")
        if uploads>=2 then assert(previous,"lost spare terrain buffer") end
    end
    if grid then grid.checkpoint(grid,true) end
    local ref=Mesh.new(texture,self.ox,self.oz)
    geometry(ref)
    if self.reversed then ref:reverse() end
    assert(#self.indices==#ref.indices)
    for i,index in ipairs(ref.indices) do assert(self.indices[i]==index,"stale mesh index") end
    for i,v in ipairs(ref.vertices) do
        if not self.isolated and (retired and i<=4 or poolReady) then
            assert(self.vertices[i]==self.recycled[i],"lost vertex pool")
        end
        for j=1,16 do
            assert(self.vertices[i][j]==v[j],"stale vertex attribute")
            self.vertices[i][j]=-999 -- simulate later terrain deformation
        end
    end
    if not self.isolated then
        if not retired then assert(not self.recycled,"retained a resident vertex pool") end
        if not self.resident then
            spareIndices=self.indices
            spareIndices[#spareIndices+1]=-999 -- the next patch is shorter
        end
        poolReady,retired=retired and not self.resident,not self.resident
        visible={self.vertices[5],self.vertices[6],self.vertices[7]}
    end
    uploads=uploads+1
    clock=clock+.0025
    local mesh=previous or {setTexture=noop,release=function(self)
        assert(not self.released,"mesh released twice")
        self.released=true
    end}
    mesh.x,mesh.z=self.ox,self.oz
    return mesh
end
local modules={grid=Grid,mesh=Mesh,terrain={draw=draw},instances={upload=noop},water={prepare=noop}}
local function smallGrass() end
modules.lawn={select=function(_,_,small) return small and smallGrass or noop end}
local host={["src.core.game3.tileset_native"]=Tiles,["src.core.game3.map"]=World}
local source=assert(loadfile("mods/papermon/scenery.lua"))
setfenv(source,setmetatable({love={timer={getTime=function() return clock end},graphics={drawInstanced=noop}},
    require=function(name) return assert(host[name]) end},{__index=_G}))
modules.gates=assert(loadfile("mods/papermon/gates.lua"))()
modules.outskirts=assert(loadfile("mods/papermon/outskirts.lua"))({},function() return {} end)
modules.idle=assert(loadfile("mods/papermon/idle.lua"))()
modules.camera=assert(loadfile("mods/papermon/camera.lua"))({},function(name) return assert(modules[name]) end)
local Scenery=source({},function(name) return assert(modules[name]) end)
local a,b={midLayout={_revision=1}},{midLayout={_revision=1}}
maps.a,maps.b=a,b
a.midLayout.width,a.midLayout.height=80,40
b.midLayout.width,b.midLayout.height=80,40
local function frame(def,x,z,immediate,limit)
    local start=clock
    local g,mesh,view=Scenery.acquire(def,x,z,14,9,false,maps)
    visibleMesh=mesh
    assert(g.painted and mesh.x==g.x0 and mesh.z==g.z0,"partial publication")
    if immediate then
        assert(g.def==def and g.cx==x and g.cz==z and not view,"stale field")
    else
        assert(clock-start<(limit or .004),"movement stalled at "..x..","..z)
        if view then x,z=x+view.dx,z+view.dz end
        assert(math.max(math.abs(x-g.cx),math.abs(z-g.cz))<7.4,"camera escaped the visible patch")
    end
    return g
end

World.world={{def=b,ox=6,oy=0}}
local first=frame(a,0,0,true)
assert(first.sward==noop,"desktop grass layout")
assert(Scenery.canReuse(a) and not Scenery.canReuse(b),"idle cache crossed maps")
for i=1,16 do frame(a,i/4,0) end
assert(not Scenery.canReuse(a),"idle cache stalled streaming")
for i=15,0,-1 do assert(frame(a,i/4,0)==first,"published a cancelled patch") end
assert(builds==2 and uploads==1)
-- Cross just before the old patch runs out of coverage. Restarting a
-- sampled build here forces a large catch-up on the next few frames.
for i=1,23 do frame(a,i/4,0) end
World.world={{def=a,ox=-6,oy=0}}
local crossing=clock
assert(frame(b,0,0)==first and clock==crossing,"terrain work collided with the map load")
for i=1,80 do frame(b,i/4,0) end
assert(frame(b,20,0).def==b,"never switched to the new route")
for i=1,160 do frame(b,20-i/8,-i/8) end
for _=1,40 do frame(b,0,-20) end
local settled=builds
for _=1,40 do frame(b,0,-20) end
assert(builds==settled,"stationary camera kept rebuilding")

-- A warp or changed layout still has to publish a complete field immediately.
local old=frame(b,60,30,true)
frame(b,63,30)
b.midLayout._revision=2
assert(not Scenery.canReuse(b),"idle cache obscured map edit")
assert(frame(b,63,30,true).revision==2 and old.released)
Tiles._pairs.field={image=true}
assert(frame(b,63,30,true).sources.field==Tiles._pairs.field)
-- The host may name a source by symbol while the grid uses its ROM ID.
-- Eviction alone is safe for painted patches; a new binding is not.
do
    local g=frame(b,63,30,true)
    local pair="building__rom_082d4ecc"
    g.sources[pair]={image=true}
    g.hostPairs={[pair]="building__office"}
    Tiles._pairs.building__office=g.sources[pair]
    World.pinnedPairs={}
    assert(frame(b,63,30)==g)
    assert(World.pinnedPairs.building__office==clock and not World.pinnedPairs[pair],"pinned the wrong host name")
    assert(Scenery.canReuse(b))
    Tiles._pairs.building__office=nil
    g.sources[pair].image=nil
    World.pinnedPairs={}
    assert(frame(b,63,30)==g and not World.pinnedPairs.building__office,"requested an evicted sheet")
    World.pinnedPairs=nil
    assert(Scenery.canReuse(b),"eviction needlessly retired a painted patch")
    Tiles._pairs.building__office={image=true}
    assert(not Scenery.canReuse(b),"missed replacement under a symbolic tileset name")
    assert(frame(b,63,30,true)~=g and g.released)
    Tiles._pairs.building__office=nil
end

-- Vermilion at survey zoom needs more than the host's four sheets.
-- The stationary expansion must keep both sets live across frame boundaries.
do
    local town={mapType=2,midLayout={width=48,height=40,_revision=1}}
    local pins={}
    World.pinnedPairs,survey=pins,25
    local function sheet(g,key)
        local ts=Tiles._pairs[key] or {image=true}
        Tiles._pairs[key],g.sources[key]=ts,ts
    end
    function modules.terrain.draw(m,g)
        for _,key in ipairs({"north","south","west"}) do sheet(g,key) end
        sheet(g,g.checkpoint and "far" or "near")
        draw(m,g)
    end
    local function visit()
        local g,mesh=Scenery.acquire(town,24,20,60,33.75,false,maps,nil,1)
        visibleMesh=mesh
        return g
    end
    local first=visit()
    local count=builds
    for _=1,40 do
        clock=clock+.1
        -- Model trim between slices, including expiry of unused pins.
        for key,ts in pairs(Tiles._pairs) do
            if not pins[key] or clock-pins[key]>.5 then
                Tiles._pairs[key],ts.image=nil,nil
            end
        end
        visit()
        if not first.released then assert(Tiles._pairs.near,"lost the visible town during expansion") end
    end
    assert(first.released and builds==count+1 and Scenery.canReuse(town),"stationary town kept rebuilding")
    assert(Tiles._pairs.far and not Tiles._pairs.near,"retained the wrong town sheets")
    for _,key in ipairs({"north","south","west","far"}) do Tiles._pairs[key]=nil end
    World.pinnedPairs,survey=nil,8
    modules.terrain.draw=draw
end

-- A mode change between staging and commit clears the pending atlas and
-- mask. The committed patch must repaint them instead of reusing them.
do
    local staged
    function modules.instances.stage(g)
        g.propStart=uploads
        g.checkpoint(g,true)
    end
    function stageGrid(g)
        assert(g.propStart==uploads-1,"cold prop build deferred until after terrain upload")
        g:paint()
        staged=g
        g.checkpoint(g,true)
        g.checkpoint(g,true)
    end
    local start=frame(b,0,-120,true)
    local reset,committed
    for i=1,40 do
        local x=i/4
        local g=frame(b,x,-120)
        if g==staged then
            assert(reset,"patch committed before the mode change")
            assert(g.forced,"committed a pending patch painted before a mode change")
            committed=true
            break
        elseif staged and not reset then
            Scenery.acquire(b,x,-120,14,9,true,maps)
            reset=true
        end
    end
    assert(committed and start.released,"pending patch never committed")
    stageGrid,modules.instances.stage=nil,nil
end

-- A dense patch can take 100 ms. Spread that over a fast approach,
-- including a second streamed patch. Allow one 0.25 ms checkpoint
-- beyond the six millisecond cap.
do
    buildSteps=400
    local start=frame(b,0,20,true)
    local previous=uploads
    for i=1,52 do frame(b,i/4,20,false,.0063) end
    assert(start.released and uploads>=previous+2,"dense field never caught up")
    -- A hillside can take 120 ms. A frame may then spend a little more, but
    -- none has to finish the patch in one go.
    buildSteps=480
    start=frame(b,0,60,true)
    previous=uploads
    for i=1,52 do frame(b,i/4,60,false,.0083) end
    assert(start.released and uploads>=previous+2,"hillside never caught up")
    -- Nor when it follows a patch that held less rock.
    previous=uploads
    for i=53,240 do
        frame(b,i/4,60,false,.0083)
        if uploads>previous then previous,buildSteps=uploads,buildSteps==480 and 320 or 480 end
    end
    buildSteps=120
end

-- Reproduce the Route 2 turn across y=70. Moving east keeps the distance
-- to the old centre at three tiles until the camera passes x=12.
do
    buildSteps=480
    local start=frame(b,9,72,true)
    for i=1,12 do frame(b,9,72-i/4,false,.0083) end
    local g
    for i=1,64 do g=frame(b,9+i/4,69,false,.0083) end
    assert(start.released and g.cx>=19,"terrain did not follow the turn")
    buildSteps=120
end

-- A zoomed-out landscape can cost more than the usual 8 ms per draw
-- allows. Do not leave most of the build to the last frame of a ride.
do
    local function ride(z,steps,ticks,repeatDraw)
        buildSteps=steps
        local start=frame(b,0,z,true)
        local previous=uploads
        for i=1,20*ticks do
            frame(b,i/ticks,z,false,.0223)
            if repeatDraw then frame(b,i/ticks,z,false,.0223) end
        end
        assert(start.released and uploads>=previous+3,"terrain fell behind the bike")
    end
    ride(130,1200,4)
    ride(160,600,2)
    -- Same average speed as the first ride, with uneven camera updates.
    ride(190,1200,2,true)
    buildSteps=120
end

-- A connected sheet can take several movement frames to arrive. Leave
-- enough time for a denser neighbour even after those empty slices.
do
    local function approach(z,previous,steps,wait)
        sheetWait,buildSteps=0,previous
        local start=frame(b,0,z,true)
        sheetWait,buildSteps=wait,steps
        for i=1,60 do frame(b,i/8,z,false,.0063) end
        assert(start.released,"denser neighbour never published")
    end
    approach(-50,280,520,8)
    approach(-80,200,440,0)
    sheetWait,buildSteps=0,120
end

-- A view zoomed out surveys a wider ring, so that the rock beyond a map can
-- follow its edge for as far as the player sees. A phone keeps its survey.
do
    local function sight(width,height,margin)
        survey=margin
        local g=Scenery.acquire(b,40,40,width,height,true,maps)
        survey=8
        return g.sight
    end
    local near,far=sight(14,9,8),sight(40,26,15)
    assert(near.x==14 and near.z==14 and far.x==25 and far.z==23,"view kept the wrong reach")
    Scenery.mobile=true
    local phone=sight(40,26,8)
    assert(phone.x<far.x and phone.z<far.z,"phone reached past its survey")
    Scenery.mobile=false
    sight(14,9,8)
end

-- A portrait phone can spend 320 ms building a dense field, plus several
-- frames waiting for connected sheets. Keep walking beyond the first swap,
-- then reverse and turn while another patch is in progress.
do
    Scenery.mobile=true
    buildSteps,sheetWait=1280,12
    local x,z=14.5,17.75
    local g
    g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
    local function walk(dx,dz,tiles,ticks,limit,midBuild)
        ticks=ticks or 8
        local first=g
        for _=1,tiles*ticks do
            x,z=x+dx/ticks,z+dz/ticks
            local start=clock
            g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
            assert(clock-start<(limit or .0083),"mobile movement stalled at "..x..","..z)
            assert(g.painted and visibleMesh.x==g.x0 and visibleMesh.z==g.z0,"partial mobile patch")
            assert(g.sward==smallGrass,"streamed field lost mobile grass")
            -- The actor and shadow guard must still fit at the furthest
            -- point, with a border for geometry that reads adjoining tiles.
            local bounds=modules.camera.actorBounds(g,x,z,17,36.5)
            assert(math.abs(x-g.cx)+bounds.maxX-x+1<g.rx and math.abs(z-g.cz)+bounds.maxZ-z+1<g.rz,
                "mobile camera lost its terrain margin")
        end
        if midBuild then
            assert(first==g and not Scenery.canReuse(b),"expected a pending patch at the turn")
        else
            assert(first.released and (g.cx-first.cx)*dx+(g.cz-first.cz)*dz>0,"mobile field failed to advance")
        end
    end
    walk(1,0,40)
    walk(-1,0,36)
    -- Turn six tiles into the approach. Distance from the old centre
    -- stays constant for several tiles even though the camera is moving.
    walk(0,1,20)
    -- Accelerate during a delayed build, then traverse warm patches.
    sheetWait,buildSteps=0,1480
    walk(1,0,40,4,.0163)
    -- Replay a sheet delay and the two-tick draws seen at low refresh.
    sheetWait,buildSteps=10,1280
    walk(1,0,40,4,.0163)
    sheetWait=0
    walk(1,0,40,2,.0223)
    -- Turn before the first warm bike patch has finished. The next
    -- patch must catch up even if the old centre is now off the route.
    x,z,buildSteps=14.5,17.75,1480
    g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
    walk(1,0,6,4,.0163,true)
    walk(0,-1,25,4,.0163)
    -- Warm fields should spend less time in each draw. Keep enough lead
    -- for a much denser replacement even after an inexpensive patch.
    x,z,buildSteps=0,100,360
    g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
    walk(1,0,12,8,.0033)
    walk(1,0,9,4,.0063)
    buildSteps=1480
    walk(1,0,14,4,.0163)
    -- Turn before the expensive replacement is ready, including a phone
    -- that only draws every other bike tick.
    for _,ticks in ipairs({4,2}) do
        x,z,buildSteps=0,100*ticks,240
        g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
        buildSteps=1480
        local limit=ticks==2 and .0223 or .0163
        walk(1,0,6,ticks,limit,true)
        local count=builds
        walk(0,1,1,ticks,limit,true)
        assert(builds==count+1,"mobile field did not redirect on the turn")
        walk(0,1,29,ticks,limit)
    end
    -- No late catch-up or oversized early slices on a steady ride.
    x,z,buildSteps=0,1000,800
    g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
    walk(1,0,14,4,.0103)
    -- A turn on the last upload checkpoint should publish the usable
    -- mesh instead of throwing it away and restarting the same work.
    x,z,buildSteps=0,1200,4
    g,visibleMesh=Scenery.acquire(b,x,z,17,36.5,false,maps)
    walk(1,0,5,2,.0223,true)
    local old,count=g,builds
    g,visibleMesh=Scenery.acquire(b,x,z+.5,17,36.5,false,maps)
    assert(old.released and g~=old and builds==count,"discarded a completed upload on a turn")
    Scenery.mobile=false
    sheetWait,buildSteps=0,120
end

-- Revisit a shop with the same atlas handle after a full animation
-- cycle. Neither slot may borrow the other's streams or cached frame.
do
    Scenery.mobile=true
    World.world={}
    local shop={mapType=8,midLayout={width=12,height=10,_revision=1}}
    local house={mapType=8,midLayout={width=8,height=8,_revision=1}}
    Grid.coastal=noop
    function Grid.smallRoom(l) return l==shop.midLayout or l==house.midLayout end
    function modules.instances.upload(g,isolated) g.isolated=isolated end
    function modules.instances.releasePrivate(g) g.freed=true end
    function modules.terrain.draw(m,g)
        m.isolated=g.def==shop or g.def==house
        draw(m,g)
    end
    local city=frame(a,10,10,true)
    local original=visibleMesh
    local room=frame(shop,5,5,true)
    assert(city.sward==smallGrass and not room.sward,"indoor grass isolation")
    local count=builds
    assert(room.isolated and Scenery.canReuse(shop) and not Scenery.canReuse(a))
    for _=1,3 do
        assert(frame(a,10,10)==city and visibleMesh==original and city.forced)
        assert(not Scenery.canReuse(shop) and Scenery.canReuse(a))
        assert(frame(shop,5,5)==room and room.forced)
        assert(frame(shop,5,5)==room and not room.forced)
    end
    assert(builds==count and not city.released)
    local second=frame(house,3,3,true)
    assert(room.freed and room.released and second.isolated,"retained more than one indoor slot")
    a.midLayout._revision=2
    assert(frame(a,10,10,true)~=city and city.released,"used stale city after an indoor visit")
    Scenery.mobile=false
    modules.terrain.draw=draw
    modules.instances.upload=noop
end

-- More logic ticks per draw must not force a new field on every speed
-- change. Drive the same scheduler on desktop and phone, including a
-- speed change at a corner and a bike covering a whole tile per draw.
do
    local function layout(w,h)
        return {mapType=3,midLayout={width=w,height=h,_revision=1}}
    end
    local function visit(def,x,z,speed,immediate)
        local before=clock
        local g,mesh,view=Scenery.acquire(def,x,z,14,9,false,maps,nil,speed)
        visibleMesh=mesh
        assert(g.painted and mesh.x==g.x0 and mesh.z==g.z0,"partial fast field")
        if view then x,z=x+view.dx,z+view.dz end
        if not immediate then
            assert(clock-before<(Scenery.mobile and .0223 or .0083),"fast movement stalled at "..x..","..z)
        end
        local limit=Scenery.mobile and 14.4 or 7.4
        assert(math.abs(x-g.cx)<limit+(g.extraX or 0) and math.abs(z-g.cz)<limit+(g.extraZ or 0),
            "fast camera escaped the visible patch")
        return g
    end
    World.world={}
    local town=layout(48,40)
    town.mapType=2
    local old=visit(town,1,1,1,true)
    local count=builds
    populateRows=40
    assert(visit(town,1,1,2)==old and not Scenery.canReuse(town))
    for i=1,40 do visit(town,1,1,i%2==0 and 4 or 2) end
    local city=visit(town,1,1,1)
    assert(old.released and builds==count+1 and Scenery.canReuse(town),"speed toggle restarted preparation")
    populateRows=0
    for _,speed in ipairs({1,2,3,4,10,200,1}) do
        for i=1,48 do assert(visit(town,i,20,speed)==city) end
    end
    assert(builds==count+1,"rebuilt a covered town")
    town.midLayout._revision=2
    assert(visit(town,2,2,4,true).revision==2 and city.released,"fast field ignored a map edit")
    -- A 150 ms town and two connected exits. After waiting at 1x, start
    -- running and switch to 4x. The whole out-and-back fits the centre.
    local street=layout(60,40)
    street.mapType=2
    World.world={{def=layout(24,40),ox=-24,oy=0},{def=layout(24,40),ox=60,oy=0}}
    buildSteps,sheetWait=600,6
    local first=visit(street,10.5,25.5,1,true)
    count=builds
    local middle
    for _=1,90 do middle=visit(street,10.5,25.5,1) end
    assert(first.released and builds==count+1 and Scenery.canReuse(street),"missed stationary preparation")
    for i=1,148 do
        local x=10.5+math.min(i,148-i)/2
        assert(visit(street,x,25.5,i<=2 and 1 or 4)==middle,"needless shift inside town")
    end
    for i=1,120 do
        local x=math.min(i,120-i)
        assert(visit(street,x,25.5,4)==middle,"spent the town's travel radius on unused exits")
    end
    assert(builds==count+1,"rebuilt on a round trip through town")
    -- On a phone the switch can come partway through preparation. Keep
    -- the work already done and finish before reaching the old edge.
    Scenery.mobile=true
    first=visit(street,10.5,25.5,1,true)
    count=builds
    for _=1,24 do assert(visit(street,10.5,25.5,1)==first) end
    assert(builds==count+1 and not Scenery.canReuse(street))
    for i=1,30 do visit(street,10.5+i,25.5,4) end
    assert(first.released and builds==count+1 and Scenery.canReuse(street),"restarted on mobile speed change")
    Scenery.mobile=false
    -- A bike on a long route at high refresh has more than twelve
    -- cells of overlap. Spread the next build across that distance.
    World.world={}
    buildSteps,sheetWait=340,0
    local road=layout(24,160)
    visit(road,3.5,4.5,1,true)
    for _=1,65 do visit(road,3.5,4.5,1) end
    count=builds
    local slices=0
    for i=1,200 do
        local before=clock
        visit(road,3.5,4.5+i/2,i<=4 and 1 or 4)
        if builds>count and slices<10 then
            assert(clock-before<.0035,"spent the overlap too early")
            slices=slices+1
        end
    end
    assert(builds==count+2,"missed a route window")
    -- Repeated draws of a single tick are not a stop. If we do stop
    -- briefly, normal movement must still have its full loading lead.
    local path=layout(160,40)
    buildSteps=260
    first=visit(path,10,20,1,true)
    count=builds
    for i=1,8 do
        for _=1,2 do visit(path,10+i/4,20,1) end
    end
    assert(builds==count,"started a large build while moving at 1x")
    for _=1,6 do assert(visit(path,12,20,1)==first) end
    assert(builds==count+1,"did not start preparing during the stop")
    for i=1,50 do assert(not visit(path,12+i/4,20,1).window,"forced a large build on resume") end
    assert(first.released,"ordinary streaming did not resume")
    for _,mobile in ipairs({false,true}) do
        Scenery.mobile=mobile
        buildSteps=mobile and 800 or 400
        -- Turn just after work starts. A replacement behind the camera
        -- would need a second build almost immediately.
        local field=layout(160,80)
        visit(field,50,40,4,true)
        local current
        for _=1,60 do current=visit(field,50,40,4) end
        for x=51,63 do visit(field,x,40,4) end
        assert(not Scenery.canReuse(field),"expected a pending window at the turn")
        for x=62,47,-1 do assert(visit(field,x,40,4)==current,"published a window behind the bike") end
        assert(Scenery.canReuse(field),"kept building after a reversal")
        -- Both axes are near the midpoint. The next step goes south
        -- instead of continuing east, so the new patch must cover both.
        visit(field,62,52,4)
        visit(field,63,52,4)
        for z=53,77 do visit(field,63,z,4) end
        assert(current.released and Scenery.canReuse(field),"missed the turn onto the second axis")
        local route=layout(24,160)
        World.world={{def=town,ox=-12,oy=-40}}
        visit(route,12,150,4,true)
        for _=1,60 do visit(route,12,150,4) end
        count=builds
        for z=149,0,-1 do visit(route,12,z,z<75 and 1 or 4) end
        assert(builds-count<=4,"short strides kept rebuilding the fast route")
        World.world={{def=route,ox=12,oy=40}}
        local g
        for i=1,96 do g=visit(town,24,40-i/4,2) end
        assert(g.def==town,"fast crossing failed to change origin")
        World.world={}
        -- Even the first step can skip the entire normal guard band.
        visit(route,12,0,200,true)
        count=builds
        for i=1,10 do visit(route,12,i*15,200,true) end
        assert(builds-count<=5,"extreme fast-forward rebuilt on every draw")
    end
    Scenery.mobile=false
    buildSteps=120
    World.world={}
end

-- Cross Route 2's southern boundary and turn east at y=69. The padded
-- route has to pass validation even while its first rows are being read.
do
    local town={mapType=2,midLayout={width=48,height=40,_revision=1}}
    local road={mapType=3,midLayout={width=24,height=80,_revision=1}}
    local east={mapType=3,midLayout={width=84,height=20,_revision=1}}
    local function visit(def,x,z,width,speed)
        width=width or 28
        survey=width==40 and 15 or width==28 and 10 or 8
        local g,mesh=Scenery.acquire(def,x,z,width,width/1.5,false,maps,nil,speed)
        visibleMesh=mesh
        return g
    end
    World.world={{def=road,ox=12,oy=-80}}
    local approach=visit(town,21,0)
    assert(approach.extraZ==5 and not approach.resident,"town did not overlap the route")
    World.world={{def=town,ox=-12,oy=80}}
    local count=builds
    populateRows=40
    -- The host changes maps one cell before landing. The camera also
    -- includes the player's centre and a vertical framing offset.
    assert(visit(road,9.5,80.73)==approach,"lost the crossing frame")
    for i=1,88 do visit(road,9.5,80.73-i/8) end
    populateRows=0
    local g=visit(road,9,69)
    assert(g.def==road and g.resident and builds==count+1,"restarted the route build")
    for i=1,32 do assert(visit(road,9+i/4,69)==g) end
    for z=0,79 do
        local speed=z<20 and 1 or z<60 and 4 or 1
        assert(visit(road,8,z,28,speed)==g,"speed change replaced the resident route")
    end
    assert(Scenery.canReuse(road) and builds==count+1,"turn or ride started another patch")
    buildSteps=1200
    town.midLayout._revision=2
    assert(visit(road,8,79)~=g and g.released,"resident route missed a neighbour edit")
    -- Leaving the overlap should build the town entrance and one more
    -- patch. Projecting from the shifted centre repeatedly loses work.
    World.world={{def=road,ox=12,oy=-80}}
    count=builds
    for i=0,40 do
        local started=clock
        g=visit(town,20,i/4)
        assert(clock-started<.0223,"stalled on the return to town")
    end
    assert(g.def==town and builds==count+2,"restarted the town patch on departure")
    buildSteps=120
    World.world={{def=east,ox=48,oy=10}}
    approach=visit(town,47.5,20.73)
    assert(approach.extraX==5 and not approach.resident,"lost the eastbound overlap")
    World.world={{def=town,ox=-48,oy=-10}}
    count=builds
    for i=0,44 do g=visit(east,i/4-.5,10.73) end
    assert(g.def==east and builds==count+1,"restarted the eastbound route")
    count=builds
    for x=0,83 do assert(visit(east,x,10)==g) end
    assert(g.resident and builds==count and Scenery.canReuse(east),"route did not cover its full width")
    assert(visit(east,2,10,14)~=g and g.released,"zoom change kept the wrong field")
    -- Waiting in the town at 1x must not disable whole-route coverage
    -- on the far side of the crossing.
    World.world={{def=road,ox=12,oy=-80}}
    for _=1,60 do approach=visit(town,21,0,28,1) end
    assert(approach.window,"town did not expand before the crossing")
    World.world={{def=town,ox=-12,oy=80}}
    count=builds
    for i=0,88 do g=visit(road,9.5,80-i/8,28,1) end
    assert(g.def==road and g.resident and builds==count+1,"lost resident route after warming up")
    for z=69,0,-1 do assert(visit(road,9.5,z,28,z>40 and 1 or 4)==g) end
    World.world={}
    assert(not visit(road,9,69,40).resident,"extreme zoom exceeded the route budget")
    local large={mapType=3,midLayout={width=80,height=80,_revision=1}}
    local long={mapType=3,midLayout={width=112,height=12,_revision=1}}
    assert(not visit(large,8,20).resident and not visit(long,4,4).resident,"oversized route retained")
    Scenery.mobile=true
    assert(not visit(road,9,72,14).resident,"desktop route allocation on mobile")
    Scenery.mobile=false
end

-- A compact city walk must not rebuild terrain, even at the far gates.
do
    Scenery.compact=true
    World.world={}
    local city={mapType=1,midLayout={width=48,height=40,_revision=1}}
    local function visit(def,x,z)
        local g,mesh=Scenery.acquire(def,x,z,14.96,11.22)
        visibleMesh=mesh
        return g
    end
    local town=visit(city,1,19)
    assert(town.sward==smallGrass,"compact grass layout")
    local count=builds
    assert(town.resident and town.cx==24 and town.cz==20)
    for i=0,48*8 do assert(visit(city,i/8,19)==town) end
    assert(visit(city,24,0)==town and visit(city,24,40)==town and builds==count)
    city.midLayout._revision=2
    assert(visit(city,24,20)~=town and town.released,"resident town ignored a tile edit")
    local route={mapType=3,midLayout={width=24,height=40,_revision=1}}
    local village={mapType=1,midLayout={width=24,height=20,_revision=1}}
    local north={mapType=3,midLayout={width=24,height=80,_revision=1}}
    local west={mapType=3,midLayout={width=48,height=24,_revision=1}}
    local function junction()
        World.world={{def=route,ox=12,oy=40},{def=village,ox=12,oy=80},
            {def=north,ox=12,oy=-80},{def=west,ox=-48,oy=10}}
    end
    junction()
    local district=visit(city,24,32)
    count=builds
    assert((2*(district.cx-district.x0)+1)*(2*(district.cz-district.z0)+1)<=19500,"district exceeded cell budget")
    World.world={{def=city,ox=-12,oy=80}}
    for i=0,37*8 do assert(visit(north,9,80-i/8)==district,"rebuilt on northern approach") end
    junction()
    assert(visit(city,21,0)==district)
    World.world={{def=city,ox=48,oy=-10}}
    for i=0,32*8 do assert(visit(west,48-i/8,8)==district,"rebuilt on western approach") end
    junction()
    assert(visit(city,0,18)==district and builds==count)
    World.world={{def=city,ox=-12,oy=-40},{def=village,ox=0,oy=40}}
    for i=0,319 do assert(visit(route,12,i/8)==district) end
    World.world={{def=city,ox=-12,oy=-80},{def=route,ox=0,oy=-40}}
    local same,_,view=Scenery.acquire(village,12,19,14.96,11.22)
    assert(same==district and view.dx==12 and view.dz==80 and builds==count)
    local shop={mapType=8,midLayout={width=12,height=10,_revision=1}}
    Grid.coastal=noop
    local isolated
    function modules.instances.upload(_,private) isolated=private end
    function modules.terrain.draw(m,g)
        m.isolated=g.def==shop
        draw(m,g)
    end
    World.world={}
    local shopGrid=visit(shop,5,5)
    assert(isolated and Scenery.canReuse(shop))
    local sun=dofile("mods/papermon/sunmap.lua")
    local releases=0
    local shadows={maps={},last={grid=district}}
    local function release(maps)
        assert(maps==shadows.maps)
        releases=releases+1
    end
    sun.prune(shadows,Scenery.retains,release)
    assert(releases==0 and shadows.last.grid==district,"indoor visit discarded outdoor shadows")
    junction()
    assert(visit(city,24,20)==district and not district.released)
    World.world={}
    assert(visit(shop,6,5)==shopGrid and builds==count+1)
    modules.instances.releasePrivate=noop
    local flat=Scenery.acquire(shop,6,5,14.96,11.22,false,nil,1)
    assert(flat.officeDepth==1 and shopGrid.released,"2D reused angled furniture")
    assert(Scenery.acquire(shop,6,5,14.96,11.22,false,nil,1)==flat)
    shopGrid=visit(shop,6,5)
    assert(not shopGrid.officeDepth and flat.released,"angled view reused 2D furniture")
    local upload,failedRoom=modules.instances.upload
    function modules.instances.upload(g)
        failedRoom=g
        error("private stream allocation failed")
    end
    local cleaned
    function modules.instances.releasePrivate(g) cleaned=g end
    shop.midLayout._revision=2
    assert(not pcall(visit,shop,6,5))
    assert(failedRoom.released and cleaned==failedRoom and not shopGrid.released and not district.released)
    modules.instances.upload=upload
    local generate=modules.terrain.draw
    function modules.terrain.draw(_,g)
        failedRoom=g
        error("terrain build failed")
    end
    assert(not pcall(visit,shop,6,5))
    assert(failedRoom~=cleaned and failedRoom.released and not shopGrid.released)
    modules.terrain.draw=generate
    shop.midLayout._revision=1
    junction()
    route.midLayout._revision=2
    assert(visit(city,24,20)~=district and district.released)
    sun.prune(shadows,Scenery.retains,release)
    sun.prune(shadows,Scenery.retains,release)
    assert(releases==1 and not shadows.last and not shadows.maps,"retained retired district shadows")
    assert(Scenery.retains(shopGrid),"discarded the cached room")
    -- Walking from a streamed route into a small town on compact builds a
    -- padded patch over several frames. Its first row checkpoint must not
    -- expose the padded reach, which cancels and restarts it every frame.
    do
        local route={mapType=3,midLayout={width=24,height=100,_revision=1}}
        local town={mapType=1,midLayout={width=24,height=20,_revision=1}}
        local function visit(def,x,z)
            local started=clock
            local g,mesh=Scenery.acquire(def,x,z,14.96,11.22)
            visibleMesh=mesh
            return g,clock-started
        end
        World.world={{def=town,ox=0,oy=100}}
        assert(not visit(route,12,90).resident)
        for i=1,9*8 do visit(route,12,90+i/8) end
        populateRows=40
        local count,slowest,g=builds,0
        World.world={{def=route,ox=0,oy=-100}}
        for i=0,12*8 do
            local spent
            g,spent=visit(town,12,i/8)
            slowest=math.max(slowest,spent)
            if g.def==town then break end
        end
        assert(g.def==town and g.resident,"padded town never committed")
        assert(builds==count+1,"padded patch restarted "..builds-count-1 .." times")
        assert(slowest<.008,"padded patch built synchronously at the coverage limit")
        populateRows=0
    end
    World.world={}
    local large={mapType=1,midLayout={width=96,height=80,_revision=1}}
    assert(not visit(large,9,20).resident,"oversized city bypassed streaming")
    Scenery.compact=false
    local last=visit(city,9,20)
    assert(not last.resident,"desktop terrain policy changed")
    local private
    function modules.instances.releasePrivate(g) private=g end
    Scenery.disposeField(function(...)
        for _,mesh in pairs({...}) do mesh:release() end
    end)
    assert(last.released and visibleMesh.released and shopGrid.released and private==shopGrid,"stale field or room on shutdown")
end


-- A small real grid needs a second sheet just outside the active layout.
-- Emulate the host dropping a request when its warm rectangle moves.
local native={pending={}}
local Stream={poll=noop}
local requested
function Stream.new(_,_,_,_,publish)
    requested={pending={},publish=publish,decoded=noop}
    function requested:prefetch(key,priority) self.pending[key]={spec=true,priority=priority} end
    function requested:cancel() self.cancelled=true end
    return requested
end
Tiles._stream=native
function native.publish(key,sheet) Tiles._pairs[key]=sheet end
function Tiles.get(key) return assert(Tiles._pairs[key],"blocking decode of "..key) end
Tiles.slotFor=noop
host["src.core.game3.asset_stream"]=Stream
host["src.core.game3.scripting.interaction_scripts"]={behaviors={}}
local realGrid=assert(loadfile("mods/papermon/grid.lua"))
local graphics={newCanvas=function() return {setFilter=noop,release=noop} end}
local timer={getTime=function() return clock end}
setfenv(realGrid,setmetatable({love={graphics=graphics,timer=timer},require=function(name) return assert(host[name]) end},{__index=_G}))
local lakeSource=assert(loadfile("mods/papermon/lakes.lua"))
setfenv(lakeSource,getfenv(realGrid))
local outskirts=assert(loadfile("mods/papermon/outskirts.lua"))({},function() return dofile("mods/papermon/tiers.lua") end)
local lakes=lakeSource({},function(name) return name=="outskirts" and outskirts or nil end)
local Field=realGrid({},function(name) return name=="lakes" and lakes or {scan=noop,spans=function() return {} end} end)
-- Warm only a confirmed destination. A connection, reset or redirected
-- warp can retire that request before any of its layers have been drawn.
do
    local mart,hall={pair="shop"},{midLayout={pair="hall"}}
    Field.prefetch("mart",nil)
    Field.prefetch("home",{pair="field"})
    Tiles._stream={}
    Field.prefetch("mart",mart)
    Tiles._stream=native
    native.pending.shop={}
    Field.prefetch("mart",mart)
    native.pending.shop=nil
    Stream.workerFailed=true
    Field.prefetch("mart",mart)
    Stream.workerFailed=nil
    assert(not requested,"submitted a duplicate or unavailable job")
    Field.prefetch("mart",mart)
    local first=requested
    assert(first.pending.shop)
    Field.prefetch("hall",hall)
    assert(first.cancelled and requested.pending.hall)
    Field.arrived("elsewhere")
    assert(requested.cancelled and not Tiles._pairs.hall)
    Field.prefetch("hall",hall)
    Field.arrived("hall")
    assert(requested.cancelled and not Tiles._pairs.hall,"waited for an unfinished decode")
    local function decoded()
        Field.prefetch("mart",mart)
        function requested:decoded(key) return key=="shop" end
        function requested:get(key) self.publish(key,"ready") end
    end
    decoded()
    native.pending.shop={}
    Field.arrived("mart")
    native.pending.shop=nil
    assert(requested.cancelled and not Tiles._pairs.shop,"overwrote a native request")
    decoded()
    local old=Tiles._stream
    Tiles._stream={pending={}}
    Field.arrived("mart")
    Tiles._stream=old
    assert(requested.cancelled and not Tiles._pairs.shop,"published after host reset")
    decoded()
    Field.arrived("mart")
    assert(requested.cancelled and Tiles._pairs.shop=="ready","lost decoded sheet at entry")
    Tiles._pairs.shop=nil
    decoded()
    Field.disposeField(noop)
    assert(requested.cancelled and not Tiles._pairs.shop,"pending warp survived shutdown")
    requested=nil
end
-- The first unraised atlas primes both contact variants before its clear.
-- Subsequent elevated patches can use the same variants without replaying
-- the warmup or leaving a partial write mask set for their atlas.
do
    local target,writes,primed=nil,"rgba",0
    function graphics.setCanvas(canvas) target=canvas end
    function graphics.setColorMask(r,g,b,a)
        writes=(r and "r" or "")..(g and "g" or "")..(b and "b" or "")..(a and "a" or "")
    end
    graphics.setBlendMode=noop
    local sequence={}
    function graphics.draw()
        if target=="atlas" then
            primed=primed+1
            assert(primed<=2,"repeated contact warmup")
        end
        sequence[#sequence+1]=writes
    end
    function graphics.clear()
        assert(writes=="rgba","contact channel mask leaked")
        if target=="atlas" then sequence[#sequence+1]="clear" end
    end
    local function paint(upper)
        local g=setmetatable({mask="mask",texture="atlas",batches={},contactBatch=true,upperBatch=upper},Field)
        g:paint()
    end
    paint()
    assert(table.concat(sequence," ")=="rgba r gb clear","missing or visible contact warmup")
    sequence={}
    paint()
    paint(true)
    assert(table.concat(sequence," ")=="rgba clear r gb clear","unexpected contact channels")

    -- A prepared outdoor field must not keep two large raised masks
    -- alive across a crossing. First use still needs both shadow layers,
    -- even when the atlas itself stays current. Outdoor night glow maps
    -- stay unallocated until evening lamps actually turn on.
    local function stage()
        local g=setmetatable({x0=0,x1=7,z0=0,z1=3,outdoor=true,resident=true,checkpoint=noop,
            texture={release=noop},batches={},contactBatch={release=noop},upperBatch={release=noop},
            lights={release=noop}},Field)
        g:glow(1,1,1,1,1,1,1)
        g:stage()
        assert(g.painted and not g.mask and #g.radiance==1 and not g.glowMap)
        return g
    end
    local allocate=graphics.newCanvas
    local live=0
    function graphics.newCanvas(w,h,options)
        assert((w==96 and h==48 and options.format=="normal") or (w==48 and h==24 and options.format==nil))
        live=live+1
        return {setFilter=noop,release=function() live=live-1 end}
    end
    local active=stage()
    sequence={}
    active:paint()
    assert(live==1 and active.occlusionPainted and active.paintVersion==1 and not active.glowMap)
    assert(table.concat(sequence," ")=="r gb","missing first-frame shadows")
    active:paintGlow()
    assert(live==2 and active.glowMap,"missing on-demand outdoor glow map")
    active:paintGlow()
    assert(live==2,"reallocated outdoor glow map")
    local abandoned=stage()
    abandoned:release()
    assert(live==2 and not abandoned.mask and not abandoned.glowMap,"cancelled prediction allocated a shadow mask")
    local nextGrid=stage()
    assert(live==2)
    active:release()
    assert(live==0)
    nextGrid:paint(true)
    assert(live==1 and nextGrid.occlusionPainted and nextGrid.paintVersion==2 and not nextGrid.glowMap)
    nextGrid:release()
    assert(live==0)
    graphics.newCanvas=allocate
    local compactOutdoor=setmetatable({outdoor=true,compact=true},Field)
    compactOutdoor:glow(1,1,1,1,1,1,1)
    assert(not compactOutdoor.radiance,"compact outdoor should skip fixture lighting")
    local room=setmetatable({},Field)
    room:glow(1,1,1,1,1,1,1)
    assert(#room.radiance==1,"lost indoor fixture lighting")
end
local function layout(pair)
    return {width=1,height=1,pair=pair,midAt=function() return 1 end,collAt=noop,elevAt=noop}
end
-- A rooftop inherits the lower street's host binding as well as its sheet.
do
    local symbols="src.import.gba.frlg_tileset_symbols"
    host[symbols]={[24]="CityStreet"}
    local grid=realGrid({},function() return {scan=noop,trim=noop,spans=function() return {} end} end)
    local current,world=World.current,World.world
    World.current,World.world="FR_CELADON_CITY_DEPARTMENT_STORE_ROOF",{}
    local city={midLayout=layout("general__city_street")}
    Tiles._pairs.general__city_street={image=true}
    local roof=grid.new({midLayout=layout("field")},0,0,1,1,nil,false,nil,false,{FR_CELADON_CITY=city})
    local pair=grid.canonical(city.midLayout.pair)
    assert(pair~=city.midLayout.pair and roof.hostPairs[pair]==city.midLayout.pair)
    assert(roof.sources[pair]==Tiles._pairs.general__city_street)
    roof:release()
    World.current,World.world=current,world
    host[symbols],Tiles._pairs.general__city_street=nil,nil
end
-- Ridges can stand on a path beyond the patch. Sample that far without
-- letting the extra cells into the atlas, and survey a closed cave whole.
do
    local spans,drawn={},nil
    local grid=realGrid({},function() return {scan=noop,plan=noop,coastal=noop,spans=function() return spans end} end)
    local world,slotFor,quad,newBatch,at=World.world,Tiles.slotFor,Tiles.quad,graphics.newSpriteBatch,World.worldMidAt
    World.world={}
    Tiles.slotFor=function() return 0 end
    Tiles.quad=noop
    World.worldMidAt=function(x,z,def)
        local l=def.midLayout
        return 1,l.pair,x<0 or z<0 or x>=l.width or z>=l.height
    end
    graphics.newSpriteBatch=function()
        return {add=function(_,_,x,z) drawn[#drawn+1]={x/16,z/16} end,release=noop}
    end
    local function survey(mapType,w,h,x,z,rx,rz,margin)
        drawn={}
        local l=layout("field")
        l.width,l.height=w,h
        return grid.new({mapType=mapType,midLayout=l},x,z,rx,rz,nil,false,nil,false,nil,nil,margin)
    end
    local function check(g,x0,x1,z0,z1)
        local s=g.survey or g
        assert(s.x0==x0 and s.x1==x1 and s.z0==z0 and s.z1==z1,"wrong survey")
        assert(g:at(x0,z0) and g:at(x1,z1) and not g:at(x0-1,z0) and not g:at(x1+1,z1),"unsampled survey")
        local stamps=0
        for _,p in ipairs(drawn) do
            assert(p[1]>=0 and p[2]>=0 and p[2]<=g.z1-g.z0,"survey entered the atlas")
            -- Material swatches follow the patch in the same rows.
            if p[1]<=g.x1-g.x0 then stamps=stamps+1 end
        end
        return stamps
    end
    local route=survey(3,40,40,20,20,6,5,8)
    assert(route.x0==14 and route.x1==26 and check(route,6,34,7,33)==13*11,"wrong route patch")
    -- A sheet seen only in the margin helps to settle the levels. Afterwards
    -- a reload of it must not count as a change to the patch.
    route.sources.far,route.sources.near={},{}
    route:at(8,20).pair,route:at(14,20).pair="far","near"
    route:crop()
    assert(not route.survey and route:at(14,15) and route:at(26,25),"cropped the drawn cells")
    assert(not (route:at(13,20) or route:at(27,20) or route:at(20,14) or route:at(20,26)),"kept the margin")
    assert(route.sources.near and route.sources[route.primary] and not route.sources.far,"kept a sheet that is not drawn")
    local plain=survey(3,40,40,20,20,6,5)
    assert(not plain.survey and check(plain,14,26,15,25)==13*11,"widened a patch without a margin")
    for _,centre in ipairs({{3,4},{30,20}}) do
        local cave=survey(4,40,30,centre[1],centre[2],6,5)
        check(cave,math.min(-1,cave.x0),math.max(40,cave.x1),math.min(-1,cave.z0),math.max(30,cave.z1))
    end
    -- Two columns too long for the patch, yet smaller as a whole room.
    local hall=survey(8,49,40,8,30,24,22)
    assert(hall.whole and hall.x0<0 and hall.x1>48 and hall.z0<0 and hall.z1>39,"streamed a room smaller than its patch")
    assert(not survey(8,80,40,8,20,24,22).whole,"built an oversized room at once")
    -- Keep both ends of a span that reaches into the patch.
    spans={{x=24,z=18,w=14,h=6}}
    local bridge=survey(3,60,40,20,20,6,5,8)
    assert(bridge.x0==14 and bridge.x1==37 and bridge.z0==15 and bridge.z1==25,"cut a span at the patch edge")
    spans={{x=27,z=18,w=14,h=6}}
    assert(survey(3,60,40,20,20,6,5,8).x1==26,"grew towards a span out of range")
    World.world,Tiles.slotFor,Tiles.quad,graphics.newSpriteBatch,World.worldMidAt=world,slotFor,quad,newBatch,at
end
-- A matching two-cell border can extend a solid coast, but a break
-- in the pattern, an opening or real water must stop the run.
do
    local behaviors=host["src.core.game3.scripting.interaction_scripts"].behaviors
    behaviors.sea,behaviors.wood={[90]=0x15},{}
    local sea,wood=layout("sea"),layout("wood")
    sea.width,sea.height,sea.borderMids=6,8,{90,90,90,90}
    wood.width,wood.height,wood.borderMids=4,2,{10,11,12,13}
    wood.borderWidth,wood.borderHeight=2,2
    local opening=false
    function sea:midAt(x,z)
        if x<0 or x>=6 or z==0 then return 90 end
        if z==6 and x==2 then return 42 end
        return z==1 and 30 or 10+x%2
    end
    function sea:collAt(_,z) return opening and z==2 and 0 or 7 end
    local g={def={midLayout=sea}}
    local entries={{def={midLayout=wood},ox=-4,oy=3},{def={midLayout=wood},ox=6,oy=3}}
    local _,fill=lakes.plan(g,entries)
    assert(fill(-1,2,90)==11 and fill(6,2,90)==10 and fill(-4,1,90)==30)
    assert(fill(-5,2,90)==90 and fill(-1,0,90)==90 and fill(6,7,90)==90)
    assert(fill(-1,5,90)==11 and fill(-1,6,90)==90)
    opening=true
    _,fill=lakes.plan(g,entries)
    assert(fill(-1,2,90)==90 and fill(-1,1,90)==90)
    wood.borderMids[2]=15
    _,fill=lakes.plan(g,entries)
    assert(not fill,"partial border match projected inland")
    behaviors.sea,behaviors.wood=nil,nil
end
-- A narrow island shelf must close around dry edges without blocking
-- ports, and must give the same answer from either connected map.
do
    local behaviors=host["src.core.game3.scripting.interaction_scripts"].behaviors
    behaviors.lava,behaviors.port={[0x276]=0x15},{[0x276]=0x15}
    local land,sea=layout("lava"),layout("port")
    land.width,land.height,land.borderMids=24,24,{0x71}
    sea.width,sea.height,sea.borderMids=24,24,{0x276}
    function land:midAt(x,z) return x==0 and z==11 and 0x276 or 0x71 end
    function sea:midAt() return 0x276 end
    local function plan(a,b,offset)
        return select(3,lakes.plan({def={midLayout=a}},{{def={midLayout=b},ox=0,oy=offset}}))
    end
    local above,below=plan(land,sea,24),plan(sea,land,-24)
    assert(above(-1,10)==land and above(-1,11)==sea and above(-1,10)==land,
        "neighbouring dry and wet cells may share a curve but not a shoreline decision")
    assert(above(-1,11)==sea and above(-1,12)==land and above(-20,12)==sea)
    for z=0,23 do
        local water=false
        for x=-1,-30,-1 do
            local l,u,v,pair=above(x,z)
            local other,i,j,hostPair=below(x,z-24)
            assert(l==other and u==i and v==j and pair==hostPair,"shore moved at a connection")
            assert(not water or l==sea,"detached shelf")
            water=l==sea
        end
    end
    behaviors.lava,behaviors.port=nil,nil
end
-- Patches of a field remember who owns the border between them. That must
-- never outlive the arrangement it was worked out for.
do
    local behaviors=host["src.core.game3.scripting.interaction_scripts"].behaviors
    local function modules()
        return lakeSource({},function(name) return name=="outskirts" and outskirts or nil end)
    end
    behaviors.lava,behaviors.port,behaviors.dry={[0x276]=0x15},{[0x276]=0x15},{}
    local reads=0
    local function map(border,w,h)
        local l=layout(border==0x71 and "lava" or "port")
        l.width,l.height,l.borderMids,l.tiles=w,h,{border},{}
        function l:midAt(x,z)
            reads=reads+1
            return self.tiles[z*64+x] or border
        end
        return l
    end
    -- An island tells its harbours apart by their tiles. A mainland does not.
    for _,ocean in ipairs({0x276,0x1d9}) do
        local island=ocean==0x276
        local kept=modules()
        local land,hill,sea=map(0x71,20,16),map(0x71,18,14),map(ocean,24,20)
        local east,south={def={midLayout=hill},ox=20,oy=3},{def={midLayout=sea},ox=-2,oy=17}
        local function plan(source,entries)
            return select(3,source.plan({def={midLayout=land}},entries or {east,south}))
        end
        local function same(what,entries,fill)
            local expected=plan(modules(),entries)
            fill=fill or plan(kept,entries)
            for z=-12,48 do
                for x=-12,48 do
                    local a,b,c,d,e=expected(x,z)
                    local l,u,v,pair,cross=fill(x,z)
                    assert(l==a and u==b and v==c and pair==d,what..": wrong owner")
                    assert((cross and cross.layout)==(e and e.layout),what..": wrong second hillside")
                    assert(not e or cross.x==e.x and cross.z==e.z and cross.w==e.w and cross.h==e.h,what..": moved hillside")
                end
            end
        end
        local first=plan(kept)
        same("first patch",nil,first)
        local again=plan(kept)
        reads=0
        for z=-12,48 do for x=-12,48 do again(x,z) end end
        assert(reads==0,"settled a remembered border again")
        same("next patch",nil,again)
        -- A cut tree or a drained pool can turn a harbour back into a beach.
        land.tiles[10*64],land._revision=0x276,1
        same("edited tile")
        hill.tiles[13*64+5],hill._revision=0x276,1
        same("edited neighbour")
        east.ox=21
        same("moved map")
        south.oy=18
        same("moved sea")
        same("another order",{south,east})
        same("fewer maps",{south})
        same("usual order")
        land.width=9
        same("narrower map")
        land.width=20
        same("full width")
        land.height=7
        same("shorter map")
        land.height=16
        same("full height")
        local reloaded=map(0x71,18,14)
        east.def={midLayout=reloaded}
        same("reloaded map")
        behaviors.dry=behaviors.lava
        reloaded.pair="dry"
        same("another sheet")
        behaviors.dry={[0x71]=0x15}
        same("reloaded behaviours")
        -- Only a border of a single tile makes a hillside. Some others count
        -- by their first tile.
        for _,mids in ipairs({{0x71,2},{0x1c,2},{3,2},{0x71}}) do
            reloaded.borderMids=mids
            same("another border")
        end
        -- One patch can still be under way when another is planned.
        local early=plan(kept)
        early(-3,-3)
        local old=plan(modules())
        east.ox=24
        same("planned between slices")
        for x=-12,48 do
            local a,b,c=old(x,-4)
            local l,u,v=early(x,-4)
            assert(l==a and u==b and v==c,"a new plan changed the patch under way")
        end
        -- Zoomed far out over a long walk, the record starts afresh.
        local long=plan(kept)
        for z=-100,99 do for x=-100,99 do long(x,z) end end
        same("after a long walk",nil,long)
        assert(island or first(0,40)==sea)
    end
    behaviors.lava,behaviors.port,behaviors.dry=nil,nil,nil
end
local home,nextMap={midLayout=layout("field")},{midLayout=layout("road")}
World.world={{def=nextMap,ox=1,oy=0}}

local function build()
    return coroutine.create(function()
        return Field.new(home,0,0,1,0,function(g,wait)
            if wait then coroutine.yield(g) end
            return true
        end)
    end)
end
local function resume(co)
    local ok,g=coroutine.resume(co)
    assert(ok,g)
    return g
end
-- Two real neighbours of an expanding field can decode together. Retire
-- both requests on cancellation, including the one not sampled yet.
do
    local world=World.world
    World.world={{def=nextMap,ox=1,oy=0},{def={midLayout=layout("west")},ox=-1,oy=0},
        {def={midLayout=layout("distant")},ox=10,oy=0}}
    local function expand(previous,preview)
        return coroutine.create(function()
            return Field.new(home,0,0,1,0,function(g,wait)
                if wait then coroutine.yield(g) end
                return true
            end,false,nil,false,nil,nil,nil,previous or {def=home},preview)
        end)
    end
    local g=resume(expand())
    local west,road=g.loading,g.queued.road
    assert(west.pending.west and road.pending.road and not g.queued.distant)
    assert(not g.sampled and g:at(-1,0) and g:at(1,0),"stopped sampling while the sheets decoded")
    g:release()
    assert(west.cancelled and road.cancelled)
    -- A town preview from a resident road can take the same head
    -- start, including when both sheets are already in the host queue.
    local previous={def=nextMap,resident=true}
    local preview={id="TOWN",world=World.world,rush=true}
    g=resume(expand(previous,preview))
    west,road=g.loading,g.queued.road
    assert(g.predicting and g:at(1,0) and not g.sampled and west and road)
    g:release()
    assert(west.cancelled and road.cancelled,"cancelled prediction retained sheet requests")
    native.pending.west,native.pending.road={spec=true},{spec=true}
    requested=nil
    g=resume(expand(previous,preview))
    assert(g:at(1,0) and not g.sampled and not requested,"blocked on or duplicated a native request")
    g:release()
    native.pending.west,native.pending.road=nil,nil
    local oldBatch,oldSlot,oldQuad=graphics.newSpriteBatch,Tiles.slotFor,Tiles.quad
    local stamps={}
    graphics.newSpriteBatch=function(image)
        return {release=noop,add=function(_,_,x)
            if x<=32 then assert(not stamps[x]); stamps[x]=image end
        end}
    end
    Tiles.slotFor,Tiles.quad=function() return 1 end,noop
    local job=expand()
    g=resume(job)
    west,road=g.loading,g.queued.road
    west.publish("west",{image="west"})
    assert(resume(job)==g and g.loading==road and west.cancelled)
    road.publish("road",{image="road"})
    assert(resume(job)==g and g.sampled and road.cancelled and not g.queued and not g.loading)
    assert(stamps[0]=="west" and stamps[16]==Tiles._pairs.field.image and stamps[32]=="road")
    graphics.newSpriteBatch,Tiles.slotFor,Tiles.quad=oldBatch,oldSlot,oldQuad
    g:release()
    Tiles._pairs.west,Tiles._pairs.road,requested,World.world=nil,nil,nil,world
end
-- Cancel a terrain upload after allocation but before the buffer swap.
do
    local function noop() end
    local live,fail=0,false
    function graphics.newMesh(_,n)
        live=live+1
        return {getVertexCount=function() return n end,setTexture=noop,setVertexMap=noop,setDrawRange=noop,
            setVertices=function() if fail then error("rejected vertices") end end,
            release=function(self) assert(not self.released);self.released=true;live=live-1 end}
    end
    local chunk=assert(loadfile("mods/papermon/mesh.lua"))
    setfenv(chunk,setmetatable({love={graphics=graphics}},{__index=_G}))
    local m=chunk().new(texture)
    m:floor(0,0,1,1,0)
    local old=m:upload()
    m:floor(1,0,1,1,0)
    fail=true
    assert(not pcall(m.upload,m,old,nil,true) and not old.released and live==1)
    fail=false
    local g=resume(build())
    g.checkpoint=function() coroutine.yield() end
    local upload=coroutine.create(function() m:upload(old,g) end)
    resume(upload)
    assert(live==2 and coroutine.status(upload)=="suspended")
    g:release()
    assert(live==1 and not old.released)
    local stream=m:upload(old,nil,true)
    assert(old.released and live==1)
    m:floor(2,0,1,1,0)
    assert(m:upload(stream,nil,true)==stream,"extra actor reallocated the stream")
    stream:release()
    assert(live==0)
end
-- A failed overlay allocation must retire the base batch and its canvas.
do
    local retired=0
    local function release() retired=retired+1 end
    local canvas,slot=graphics.newCanvas,Tiles.slotFor
    graphics.newCanvas=function() return {setFilter=noop,release=release} end
    graphics.newSpriteBatch=function(image)
        assert(image~="overlay","simulated allocation failure")
        return {release=release}
    end
    Tiles.slotFor=function() return 1 end
    Tiles._pairs.field.overImage="overlay"
    assert(not pcall(Field.new,home,0,0,1,0) and retired==2)
    Tiles._pairs.field.overImage=nil
    graphics.newCanvas,Tiles.slotFor=canvas,slot
end
local abandoned=resume(build())
abandoned:release()
assert(requested.cancelled,"cancelled patch left a decoder job behind")
requested=nil
-- A distant sheet can be demoted behind nearby actors or rejected by a
-- full native queue. Keep it on the shared worker at terrain priority,
-- then protect the result from trimming before the build resumes.
do
    World.pinnedPairs={}
    Tiles.prefetch=function() error("distant sheet entered the native warm queue") end
    native.pending.road={spec=true}
    local job=build()
    resume(job)
    assert(not requested and not World.pinnedPairs.road,"duplicated or demoted the native request")
    native.pending.road=nil -- The warm rectangle moved.
    resume(job)
    local load=assert(requested)
    assert(load.pending.road.priority==0 and not World.pinnedPairs.road,"duplicated an urgent decode")
    clock=clock+.2
    load.publish("road",{image=true})
    assert(World.pinnedPairs.road==clock,"new sheet could be evicted before the next slice")
    local g=resume(job)
    assert(g.sampled and g.sources.road==Tiles._pairs.road and load.cancelled)
    g:release()
    Tiles._pairs.road,Tiles.prefetch,World.pinnedPairs,requested=nil,nil,nil,nil
end
native.pending.road={spec=true}
local co=build()
resume(co)
assert(not requested,"duplicated an in-flight host load")
native.pending.road=nil
local pending=resume(co)
assert(requested and not pending.sampled,"published unfinished terrain")
local sheet={image=true}
requested.publish("road",sheet)
local ready=resume(co)
assert(ready.sampled and ready.sources.road==sheet and not ready.loading)
World.world={}
assert(ready:source(1,0)==nextMap.midLayout,"sampled patch changed origins")
assert(ready:relative(1,0):source(0,0)==nextMap.midLayout,"incorrect translated source")
ready:release()
-- Only distant decorative corners may skip atlas and surface work. Real
-- cells beyond the usual world reach must still contribute geometry.
function nextMap.midLayout:midAt() return 2 end
local fringe={{def=nextMap,id="road",ox=52,oy=0}}
local border=Field.new(home,26,0,26,0,nil,true,fringe,true)
assert(not border:at(24,0).distant and border:at(25,0).distant and not border:at(28,0).distant)
assert(not border:at(52,0).distant and border:mid(52,0)==2,"missing fringe map")
border:release()

-- A padded last column overlaps a real connection. The real cell wins,
-- including its metadata, while border art repeats in local coordinates.
do
    local l,r=home.midLayout,nextMap.midLayout
    l.width,l.height,l.trueWidth,l.trueHeight=4,4,3,3
    r.width,r.height,r.trueWidth,r.trueHeight=2,2,1,1
    function r:midAt(x,z) return 20+x%2+2*(z%2) end
    function r:collAt(x,z) return x==0 and z==0 and 7 or 255 end
    function r:elevAt() return 4 end
    World.current="town"
    World.world={{id="road",def=nextMap,ox=3,oy=1}}
    local g=Field.new(home,2,1,3,2)
    local c=g:at(3,1)
    assert(not c.void and c.mid==20 and c.pair=="road" and c.coll==7 and c.elev==4)
    assert(g:at(2,3).void and g:at(4,1).void and g:mid(4,1)==21)
    assert(g:at(3,0).void and g:mid(3,0)==22,"border tie or negative phase")
    World.current="road"
    World.world={{id="town",def=home,ox=-3,oy=-1}}
    local reverse=Field.new(nextMap,-1,0,3,2)
    -- An event sign at the first road tile stands in the same place while
    -- the old town mesh still supplies the field.
    local import=assert(loadfile("tools/papermon_modules.lua"))({canopy={},vessels={}})
    local props=import("props")
    local sheet={width=16,height=16}
    local function sign(grid)
        local batch=props.batch(texture,grid.dx,grid.dz,grid)
        assert(props.place(batch,104,sheet,.5,0,.55,0,0,{}))
        return batch.draws[1][3][1]
    end
    local localDraw,patchDraw=sign(reverse),sign(g:relative(3,1))
    assert(patchDraw[2][2]==localDraw[2][2] and patchDraw[1][1]==3.5 and patchDraw[1][3]==1.55)
    for z=-1,3 do for x=-1,5 do
        local a,b=g:at(x,z),reverse:at(x-3,z-1)
        assert(a.mid==b.mid and a.pair==b.pair and a.void==b.void,"fill changed on crossing")
    end end
    reverse:release()
    g:release()
    local strata=assert(loadfile("mods/papermon/strata.lua"))({},function() return noop end)
    function l:midAt(x,z) return x<3 and z<3 and 0x334 or 0x68 end
    assert(strata.border(l,0x68)==0x351)
    l._revision=1
    function l:midAt() return 0x68 end
    assert(strata.border(l,0x68)==0x68,"stale perimeter after edit")
end
-- Two paths can enter the same destination at a different spacing.
-- Ignore enclosed entrances and preserve real connections before filling.
do
    local function area(name,from,to,y)
        local l=layout("field")
        l.width,l.height=20,12
        function l:collAt(x,z) return z==y and 0x71 or 7 end
        local def={mapType=3,midLayout=l,warps={}}
        for _,x in ipairs({from,from+1,to,to+1}) do
            def.warps[#def.warps+1]={x=x,y=y,destMap=name,destWarp=#def.warps+1}
        end
        return def
    end
    local a,b=area("b",2,12,8),area("a",4,10,3)
    local maps={a=a,b=b}
    local entries={}
    modules.gates.extend(entries,maps,"a",a)
    assert(#entries==2)
    World.world={{id="road",def=nextMap,ox=7,oy=12}}
    local g=Field.new(a,8,10,9,4,nil,false,entries)
    for _,x in ipairs({2,3,12,13}) do
        assert(g:source(x,11)==a.midLayout)
        local l,u,v=g:source(x,12)
        assert(l==b.midLayout and u==(x<10 and x+2 or x-2) and v==3,"wrong exit offset")
    end
    assert(g:source(7,12)==nextMap.midLayout)
    g:release()
    b.warps[1].destMap="elsewhere"
    function a.midLayout:midAt(x,z) return z==11 and 9 or 1 end
    entries={}
    modules.gates.extend(entries,maps,"a",a)
    assert(#entries==0,"projected through a closed edge")
    World.world={}
end
-- Two different roof materials meet directly on a map edge. Even if
-- only one corner enters the patch, both doors and the landing fit.
do
    local function area(first,mid,exit)
        local l=layout("field")
        l.width,l.height=12,9
        function l:midAt(x,z)
            if x<2 or x>8 or z<first or z>first+2 then return 1 end
            local body=z==6 and 11 or mid
            return x==2 and body-1 or x==8 and body+1 or body
        end
        function l:collAt(x,z) return z==5 and x>=4 and x<=6 and 0 or 7 end
        return {mapType=3,midLayout=l,warps={{x=5,y=5,destMap="hall",destWarp=exit}}}
    end
    local a,b=area(6,31,1),area(0,51,2)
    local exits={{y=1,destMap="a",destWarp=1},{y=6,destMap="b",destWarp=1}}
    local maps={a=a,b=b,hall={mapType=8,warps=exits}}
    local entries={}
    modules.gates.extend(entries,maps,"a",a)
    local n=assert(entries[1])
    assert(n.front.z==9 and n.front.d==6 and n.back.z==6 and n.back.d==3 and n.back.path==3)
    local g=Field.new(a,1,5,1,1,nil,false,entries)
    assert(g.rx==1 and g.rz==1 and g.x1==8 and g.z1==15 and g.gatehouses[g.key(2,9)]==n)
    assert(g:source(5,8)==a.midLayout and g:source(5,9)==b.midLayout)
    g:release()
    local reverse={}
    modules.gates.extend(reverse,maps,"b",b)
    local fromSouth=Field.new(b,5,6,1,1,nil,false,reverse)
    assert(fromSouth.z0==-5 and fromSouth:source(5,-5)==a.midLayout,"missing path above rear sill")
    fromSouth:release()
    local far=Field.new(a,1,2,1,1,nil,false,entries)
    assert(not far.gatehouses and far.z1==3)
    far:release()
    entries={}
    exits[1].y=6
    modules.gates.extend(entries,maps,"a",a)
    assert(#entries==0,"joined doors on the same side of a room")
    exits[1].y=1
    local original=a.midLayout.midAt
    function a.midLayout:midAt(x,z)
        if x==8 and z==7 then return 0 end
        return original(self,x,z)
    end
    modules.gates.extend(entries,maps,"a",a)
    assert(#entries==0,"incomplete roof extended through a warp")
end
print("Verified paced terrain buffers, route crossings, sheet loading, cancellation, vertex reuse and layout changes")

-- Exercise the actor packer without a GPU. At portrait scale a character
-- sixteen cells north is still on screen, even during a route crossing.
do
    local drawn={}
    local grid={outdoor=true,key=Grid.key,surface=function() return 0 end}
    function grid:at(x,z)
        if math.abs(x)<=20 and math.abs(z)<=22 then return {} end
    end
    local function newCanvas(_,h) return {setFilter=noop,getHeight=function() return h end} end
    local graphics=setmetatable({newCanvas=newCanvas},{__index=function() return noop end})
    local function mesh() return {indices={},quad=noop,upload=noop} end
    local dependencies={mesh={new=mesh},water={},props={batch=noop,upload=noop}}
    local function actor(x,y,id) return {cellX=x,cellY=y,graphicsId=id} end
    local objects={walkPhase=noop,fadeAlpha=noop}
    function objects.forDraw() return {actor(0,-16,1),actor(0,-23,2)} end
    local sprites={getDraw=function(id) drawn[id]=true end}
    local neighbor={forDraw=function() return {actor(3,4,3),actor(30,4,4)} end}
    local services={objects=objects,ow_sprites=sprites,ghosts=neighbor,player={isVisible=noop},
        map={world={{id="north",ox=-3,oy=-20}}},Follower={actor=noop},
        field_effects={surfBlobWorldPos=noop,flyActive=noop,drawFront=noop,collectActors=noop}}
    local loadActors=assert(loadfile("mods/papermon/actors.lua"))
    setfenv(loadActors,setmetatable({love={graphics=graphics},
        require=function(name) return services[name:match("[^.]+$")] or {} end},{__index=_G}))
    local actors=loadActors({},function(name) return dependencies[name] end)
    local camera=assert(loadfile("mods/papermon/camera.lua"))({},function() return dofile("mods/papermon/mesh.lua") end)
    local portrait={cam={x=-120,y=-160},vw=240,vh=320}
    actors.update(portrait,grid,camera.actorBounds(grid,0,0,15,20))
    assert(drawn[1] and drawn[3],"distant local or connected NPC missing from visible terrain")
    assert(not drawn[2] and not drawn[4],"off-patch poses consumed atlas space")

    -- The patch swap exposes rows that a normal camera cannot see yet.
    -- Neither a local nor a rebased neighbour should force a sheet load.
    local normal={cam={x=-120,y=-80},vw=240,vh=160}
    drawn={}
    actors.update(normal,grid,camera.actorBounds(grid,0,0,15,10))
    assert(not next(drawn),"loaded a distant actor on a terrain swap")
    actors.update(normal,grid,camera.actorBounds(grid,0,-2,15,10))
    assert(drawn[1] and drawn[3],"poses missing when the camera approaches")
    assert(not camera.actorBounds({outdoor=true,climb=true},0,0,15,10))
    assert(not camera.actorBounds({outdoor=true,overlook=true},0,0,15,10))
    local original=objects.forDraw
    local raised=actor(0,16,5)
    raised.raiseY=-24
    function objects.forDraw() return {raised,actor(0,-16,108),actor(0,16,151)} end
    drawn={}
    actors.update(normal,grid,camera.actorBounds(grid,0,0,15,10))
    assert(drawn[5] and drawn[108] and drawn[151],"culled a scripted pose or ship by its anchor")
    objects.forDraw=original

    -- Brick's Game3 predates the separate mount and Fly helpers.
    local fx=services.field_effects
    fx.surfBlobWorldPos,fx.flyActive=nil,nil
    fx._anims={}
    local legacy=loadActors({},function(name) return dependencies[name] end)
    local ctx={cam={x=0,y=0},vw=240,vh=160}
    legacy.update(ctx,grid)
    local player=services.player
    player.px,player.py,player.surfing,player.facing=32,48,true,"right"
    function fx.surfBlobY2() return 1 end
    function fx.loadSheet() return {quads={[4]="surf"}} end
    local mount
    function graphics.draw(_,quad,_,_,_,flip) mount=quad=="surf" and flip==-1 end
    legacy.update(ctx,grid)
    assert(mount,"legacy Surf pose missing or facing the wrong way")
    player.surfing=false
    fx._anims={{kind="fly_in"}}
    local flyX
    function fx.drawFront(x) flyX=x end
    legacy.update(ctx,grid)
    assert(flyX==player.px-112-1,"legacy Fly pose not packed with player")
    grid.compact=true
    services.warp_arrow={_state={visible=false}}
    fx._anims,flyX,drawn={},nil,{}
    legacy.update(ctx,grid,{minX=-10,maxX=10,minZ=-10,maxZ=10})
    assert(not flyX and not next(drawn),"empty front plane or distant poses packed")
    services.warp_arrow._state.visible=true
    legacy.update(ctx,grid)
    assert(flyX,"warp arrow omitted from compact atlas")

    services.warp_arrow._state.visible=false
    services.map.world={}
    local npc=actor(1,1,1)
    local sheet={image={},width=16,height=32,quads={[0]={},[1]={}}}
    local frame,mirror,paints,builds=0,false,0,0
    function objects.forDraw() return {npc} end
    function sprites.getDraw() return sheet end
    function sprites.pose() return frame,mirror end
    function graphics.draw() paints=paints+1 end
    function dependencies.mesh.new()
        return {vertices={},indices={},upload=noop,contactShadow=noop,actorQuad=function() builds=builds+1 end}
    end
    function dependencies.props.batch() return {draws={}} end
    local wipes,strips=0,0
    function graphics.clear() wipes=wipes+1 end
    dependencies.targets={erase=function(x,y,w,h)
        assert(x==0 and y==272 and w==512 and h==272,"erased cached poses")
        strips=strips+1
    end}
    local cached=loadActors({},function(name) return dependencies[name] end)
    cached.update(ctx,grid)
    cached.update(ctx,grid)
    assert(paints==1 and builds==1,"stationary pose rebuilt")
    npc.cellX=2
    cached.update(ctx,grid)
    assert(paints==1 and builds==2,"motion did not reuse sprite pixels")
    frame=1
    cached.update(ctx,grid)
    mirror=true
    cached.update(ctx,grid)
    frame,mirror=0,false
    cached.update(ctx,grid)
    assert(paints==3 and builds==5,"animation or mirrored atlas entry lost")
    assert(wipes==1 and strips==2,"a new pose cleared the cached ones")
    sheet.image={}
    cached.update(ctx,grid)
    cached.update(ctx,grid,nil,true)
    assert(paints==5 and builds==7,"palette or display reset reused stale actor data")
    local view=setmetatable({dx=12,dz=40},{__index=grid})
    local uploaded
    function dependencies.mesh.new()
        return {vertices={},indices={},contactShadow=noop,actorQuad=function(self,x,y,z)
            builds=builds+1
            self.vertices[1]={x,y,z}
        end,upload=function(self) if self.vertices[1] then uploaded=self.vertices[1] end end}
    end
    cached.update(ctx,view)
    local x,z=uploaded[1],uploaded[3]
    cached.update(ctx,view)
    assert(paints==5 and builds==8 and uploaded[1]==x and uploaded[3]==z,"connected pose drifted or repainted")
    cached.update(ctx,grid)
    assert(uploaded[1]+12==x and uploaded[3]+40==z,"pose retained the previous map origin")
    -- An escalator redraw keeps the same grid and texture. The actor atlas
    -- must start from the same slot as it would on a fresh room build.
    grid.revision=1
    cached.update(ctx,grid)
    cached.update(ctx,grid)
    assert(paints==6,"layout edit did not repack the pose exactly once")
    -- Mods add upright actors here even when no field effect is running.
    -- They need a contact shadow indoors, and flat grass covers stay out.
    local extra,size,drawn
    dependencies.mesh.indoorDepth=Mesh.indoorDepth
    function fx.collectActors(list) list[1]=extra end
    function dependencies.mesh.new()
        return {vertices={},indices={},upload=noop,contactShadow=function(_,_,_,_,_,_,_,p) drawn.shadow=p.w end,
            actorQuad=function(_,_,_,_,_,_,w,h,sx) size[#size+1]=w.."x"..h;drawn.scale=sx*16 end}
    end
    local surface,outdoor=grid.actorSurface,grid.outdoor
    function grid.actorSurface() return 0 end
    local function packed(a)
        extra,size,drawn=a,{},{}
        cached.update(ctx,grid,nil,true)
        return size[#size]
    end
    local wanted
    local modded={x=16,y=16,facing="down",renderer={draw=function() drawn.mod=true end}}
    for _,open in ipairs({true,false}) do
        grid.outdoor=open
        modded.renderer.drawSize=nil
        assert(packed(modded)=="48x48" and drawn.mod,"mod actor missing")
        function modded.renderer.drawSize() return unpack(wanted) end
        wanted={95,300}
        assert(packed(modded)=="96x128" and (open or drawn.shadow==96),"mod actor box not sized or clamped")
        assert(drawn.scale==1,"scaled an actor that did not ask")
        wanted={48,48,.5}
        assert(packed(modded)=="48x48" and drawn.scale==.5,"mod actor scale lost")
        modded.renderer.drawSize=function() error("broken mod") end
        assert(packed(modded)=="48x48","a failing drawSize lost the actor")
    end
    packed({kind="field_effect_grass",x=16,y=16,draw=function() drawn.grass=true end})
    assert(not drawn.grass,"drew redundant flat grass covers")
    grid.actorSurface,grid.outdoor=surface,outdoor
    extra=nil

    -- A mirrored step shares the source frame's transparent foot rows.
    -- Changing frames must update both the cast and the packed floor UV.
    local scans,drop,foot,rows,plane,depth=0
    sheet.imageData={getPixel=function(_,col,row)
        scans=scans+1
        return 0,0,0,col==3 and (row==29 or row==63) and 1 or 0
    end}
    sheet.quads[0].getViewport=function() return 0,0,16,32 end
    sheet.quads[1].getViewport=function() return 0,32,16,32 end
    dependencies.mesh.indoorDepth=Mesh.indoorDepth
    dependencies.mesh.indoorRise=Mesh.indoorRise
    function dependencies.mesh.new()
        return {vertices={},indices={},upload=noop,
            actorQuad=function(_,_,_,z,_,_,_,_,_,_,_,gap,support) drop,plane,depth=gap,support,z end,
            contactShadow=function(_,_,_,z,_,_,_,pose) foot,rows=z,pose.h end}
    end
    fx._anims={}
    grid.outdoor=false
    cached.update(ctx,grid,nil,true)
    assert(drop==2 and rows==30 and math.abs(foot-(1.78-2/16/Mesh.indoorDepth))<1e-8,"detached indoor shadow")
    local count=scans
    mirror=true
    cached.update(ctx,grid)
    assert(scans==count and rows==30,"mirrored pose rescanned")
    frame=1
    cached.update(ctx,grid)
    assert(drop==0 and rows==32 and foot==1.78,"stale feet on new pose")
    -- A character approaching a fitted wall still moves one full tile.
    local previousAt=grid.at
    function grid:at(_,z) return {coll=z==0 and 7 or 0,object=z==1 and {key="hutch"} or nil} end
    for _,py in ipairs({32,24,16}) do
        npc.py=py
        cached.update(ctx,grid,nil,true)
        assert(depth==py/16+.78 and foot==depth and plane==0,"foot drift on the cabinet approach")
    end
    npc.py,grid.at=nil,previousAt
    grid.outdoor,foot=true,nil
    cached.update(ctx,grid,nil,true)
    assert(not foot,"outdoor sun shadow doubled")

    local deck=8/(16*Mesh.indoorRise)
    function grid:surface() return deck end
    cached.update(ctx,grid,nil,true)
    assert(plane==deck,"stationary trainer reflection lost the walking plane")
    function grid:surface() return 0 end
    local ring
    function dependencies.water.ripple(_,_,_,z) ring=z end
    function grid:at() return {water=true,coll=0x29,beh=0x15} end
    grid.outdoor,frame=false,0
    cached.update(ctx,grid,nil,true)
    local padding=2-.096*Mesh.indoorRise*16
    assert(plane==0 and math.abs(drop-padding)<1e-8,"swimmer reflection includes submerged padding")
    assert(math.abs(ring-(1.78-padding/16/Mesh.indoorDepth))<1e-8,"detached swimmer ripple")
    frame=1
    cached.update(ctx,grid,nil,true)
    assert(drop==0 and ring==1.78,"submerged frame lifted above water")

    -- Non-compact grids share the same actor caching, effect collection, and stream=true uploads.
    local streamFlags,desktopPaints,desktopBuilds,desktopCalls={},0,0,0
    function graphics.draw() desktopPaints=desktopPaints+1 end
    function fx.collectActors() desktopCalls=desktopCalls+1 end
    dependencies.idle=dofile("mods/papermon/idle.lua")
    function dependencies.mesh.new(texture)
        return {vertices={},indices={},texture=texture,contactShadow=function(self,_,x,z)
                self.vertices[1]={x,0,z,0,0,0,1,0,30}
            end,
            actorQuad=function(self,x,y,z)
                self.vertices[1]={x,y,z,0,0,0,0,1,4}
                desktopBuilds=desktopBuilds+1
            end,
            upload=function(_,_,_,stream) streamFlags[#streamFlags+1]=stream and true or false; return {} end}
    end
    local desktop=loadActors({},function(name) return dependencies[name] end)
    grid.at=previousAt
    grid.compact,grid.springs,grid.outdoor=false,false,true
    fx._anims={}
    desktop.update(ctx,grid)
    desktop.update(ctx,grid)
    assert(desktopPaints==1 and desktopBuilds==1 and desktopCalls==2,"non-compact actor cache bypassed")
    assert(#streamFlags>0 and streamFlags[1]==true,"non-compact actor upload omitted stream=true")
    grid.outdoor=false
    local first,second,third={},{},{}
    local people,feet=desktop.update(ctx,grid,nil,true,first)
    local sent=#streamFlags
    local same,marks=desktop.update(ctx,grid,nil,false,second,first)
    assert(second.matched and same==people and marks==feet and #streamFlags==sent,"stationary GPU streams replaced")
    npc.cellX=npc.cellX+1
    desktop.update(ctx,grid,nil,false,third,second)
    assert(not third.matched and #streamFlags==sent+2,"moving NPC did not refresh both streams")
end

-- Props.prepare stages multiple prototypes sequentially on a patch, including cave props.
do
    local function fakeProps()
        local source=assert(loadfile("mods/papermon/props.lua"))
        local deps={mesh={new=function()
            return {vertices={},indices={},kind=0,
                box=noop,quad=noop,actorQuad=noop,
                upload=function() return {setTexture=noop,release=noop} end}
        end},camera={},parts={},vessels={ferry=noop,liner=noop}}
        local stubLove={graphics={newImageData=function() return {getPixel=function() return 0,0,0,0 end} end,
            newImage=function() return {setFilter=noop,setWrap=noop,getDimensions=function() return 16,16 end,release=noop} end,
            newMesh=function() return {setTexture=noop,setVertexMap=noop,release=noop} end},
            timer={getTime=function() return 0 end}}
        setfenv(source,setmetatable({love=stubLove},{__index=_G}))
        return source({},function(name) return deps[name] end)
    end
    local Props=fakeProps()
    local g={cave=true,at=function() return {coll=0} end}
    local world={{def={objects={{graphicsId=96,x=1,y=1},{graphicsId=97,x=2,y=1},{graphicsId=98,x=3,y=1}}},ox=0,oy=0}}
    local sprites={_loaded={
        [96]={width=16,height=16,image={}},
        [97]={width=16,height=16,image={}},
        [98]={width=16,height=16,image={}},
    }}
    for _=1,12 do Props.prepare(g,world,sprites) end
    assert(g.propDone and g.propDone[96] and g.propDone[97] and g.propDone[98],
        "Props.prepare did not advance sequentially through cave prototypes")
    assert(not g.propWork,"Props.prepare left dangling work after staging all cave prototypes")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    m:floor(0,0,1,1,0,0,0,1,1,1,1,1,1,false)
    assert(#m.vertices==4 and #m.indices==6,"Mesh:floor vertex/index count changed")
    m:box({0,0,0},{1,1,1},0xffffff,1)
    assert(#m.vertices>4 and #m.indices>6,"Mesh:box vertex/index count changed")
end

-- Instances.stage precomputes models and batchBounds reused by Instances.upload.
do
    local builds=0
    local function fakeStream() return {setVertices=noop,release=noop} end
    local gfx={newMesh=fakeStream,drawInstanced=noop,getSupported=function() return {} end,getRendererInfo=noop}
    local stubLove={graphics=gfx,timer={getTime=function() return 0 end}}
    local source=assert(loadfile("mods/papermon/instances.lua"))
    setfenv(source,setmetatable({love=stubLove},{__index=_G}))
    local deps={mesh={new=function()
        return {vertices={{0,0,0}},indices={1},join=noop,reverse=noop,upload=function() builds=builds+1; return {attachAttribute=noop,setTexture=noop,release=noop} end}
    end,bounds=function() return {-.5,0,-.5,.5,1,.5} end,opaqueModel=function() return true end},camera={}}
    local Inst=source({},function(name) return deps[name] end)
    local function build(shape)
        builds=builds+1
        shape.canopy=true
        for i=1,300 do shape.vertices[i]={i,0,0} end
    end
    local cpuChecks=0
    local g={instances={[build]={{1,0,1,1,1,1,1},{3,0,2,1,1,1,1}}},instanceOrder={build},
        checkpoint=function()
            if builds==1 then cpuChecks=cpuChecks+1 end
            assert(builds~=2,"yielded with just half a canopy uploaded")
        end,at=function() return {coll=0} end,
        texture={getDimensions=function() return 16,16 end}}
    Inst.stage(g)
    local builtAfterStage=builds
    assert(cpuChecks>=3 and builds==3,"canopy and shadow were not staged incrementally")
    assert(builtAfterStage>0 and g.instances[build].batchBounds,"Instances.stage did not precompute model and batchBounds")
    Inst.upload(g)
    assert(builds==builtAfterStage,"Instances.upload rebuilt staged model")
end

-- Steps apron and riser cheeks face outward (-X west, +X east), and
-- fieldflora/reefart safely skip Art when g.sources is absent and cache when present.
do
    local Mesh=dofile("mods/papermon/mesh.lua")
    local Steps=assert(loadfile("mods/papermon/steps.lua"))({},function(name) return name=="mesh" and Mesh or {} end)
    local tex={getDimensions=function() return 16,16 end}
    local m=Mesh.new(tex)
    local sg={steps=true,at=function() return nil end}
    assert(Steps.tile(m,sg,2,3,{apron=.5}))
    local apronWest,apronEast=false,false
    for i=1,#m.indices,3 do
        local a=m.vertices[m.indices[i]]
        local b=m.vertices[m.indices[i+1]]
        local c=m.vertices[m.indices[i+2]]
        if a[9]<0 and a[1]==b[1] and a[1]==c[1] then
            if a[1]==2 then assert(a[6]<-.9,"apron west cheek inverted"); apronWest=true
            elseif a[1]==3 then assert(a[6]>.9,"apron east cheek inverted"); apronEast=true end
        end
    end
    assert(apronWest and apronEast,"missing apron cheeks")

    local s2=Mesh.new(tex)
    local run={profile={start=0,count=2,stride=8,light=0,dark=4},low=0,high=.5,rise=.25}
    assert(Steps.tile(s2,sg,2,3,{steps=run}))
    local stepWest,stepEast=false,false
    for i=1,#s2.indices,3 do
        local a=s2.vertices[s2.indices[i]]
        local b=s2.vertices[s2.indices[i+1]]
        local c=s2.vertices[s2.indices[i+2]]
        if a[9]<0 and a[1]==b[1] and a[1]==c[1] then
            if a[1]==2 then assert(a[6]<-.9,"step west cheek inverted"); stepWest=true
            elseif a[1]==3 then assert(a[6]>.9,"step east cheek inverted"); stepEast=true end
        end
    end
    assert(stepWest and stepEast,"missing step cheeks")

    local artCalls=0
    local tileData={}
    local mockArt={
        tile=function(_,id)
            artCalls=artCalls+1
            tileData[id]=tileData[id] or {}
            return tileData[id]
        end,
        pixel=function(_,tile,x,y)
            return tile==tileData[0x280] and 0x802020 or ((x+y)%2==0 and 0x802020 or 0x904040)
        end,
    }
    local function fakeMod(name)
        assert(name=="art","unexpected module: "..tostring(name))
        return mockArt
    end
    local Flora=assert(loadfile("mods/papermon/fieldflora.lua"))({},fakeMod)
    local Reef=assert(loadfile("mods/papermon/reefart.lua"))({},fakeMod)
    local noSrc={pixel=function() return nil end}
    assert(Flora.shrub(noSrc,{pair="p",mid=0x280,coll=7})==false)
    assert(not Reef.part(noSrc,{pair="p",mid=0x280,coll=7,beh=0x11}))
    assert(artCalls==0,"loaded Art when g.sources was absent")
    local withSrc={sources={p={}},pixel=function() return 0x802020 end}
    assert(Flora.shrub(withSrc,{pair="p",mid=0x280,coll=7})==false and tileData[0x280].isShrub==false)
    local cachedCalls=artCalls
    assert(Flora.shrub(withSrc,{pair="p",mid=0x280,coll=7})==false and artCalls==cachedCalls+1)
    assert(Reef.part(withSrc,{pair="p",mid=0x280,coll=7,beh=0x11})==false and tileData[0x280].reefPart==false)
end

-- Use the real grid and scheduler together. A 4x travel window can run
-- out of time before sampling even one row and must still pass validation.
do
    local savedLove=_G.love
    local time=0
    local host={
        ["src.core.game3.map"]={current="TOWN_1",world={}},
        ["src.core.game3.tileset_native"]={
            _pairs={},
            get=function() return {image={}} end,
            slotFor=function() return nil end,
        },
        ["src.core.game3.asset_stream"]={},
        ["src.core.game3.scripting.interaction_scripts"]={behaviors={}},
    }
    _G.love={
        timer={getTime=function() return time end},
        graphics={
            newCanvas=function()
                time=time+.010
                return {setFilter=noop,release=noop,getDimensions=function() return 64,64 end}
            end,
            setCanvas=noop,clear=noop,setBlendMode=noop,
            getCanvasFormats=function() return {} end,
        },
    }
    local function makeLayout(w,h)
        return {width=w,height=h,pair="p",_revision=1,
            midAt=function() return 0 end,collAt=function() return 0 end,elevAt=function() return 0 end}
    end
    local def1={mapType=1,pair="p",midLayout=makeLayout(40,40)}
    local def2={mapType=1,pair="p",midLayout=makeLayout(40,40)}
    host["src.core.game3.map"].world={{def=def2,ox=40,oy=0}}
    local mods={}
    local function loadMod(name)
        if mods[name] then return mods[name] end
        if name=="grid" or name=="scenery" then
            local fn=assert(loadfile("mods/papermon/"..name..".lua"))
            setfenv(fn,setmetatable({require=function(n) return assert(host[n],n) end},{__index=_G}))
            mods[name]=fn({},loadMod)
            return mods[name]
        end
        local stub=setmetatable({
            new=function()
                return {indices={},vertices={},recycle=noop,reverse=noop,
                    upload=function() return {setTexture=noop,release=noop} end}
            end,
            view=function() return 20,8 end,
            spans=function() return {} end,
            room=function() return false end,
        },{__index=function() return noop end})
        mods[name]=stub
        return stub
    end
    local Scenery=loadMod("scenery")
    local g1=assert(Scenery.acquire(def1,5,5,16,12,false,nil,nil,1))
    assert(not g1.window)
    local sawWindow=false
    for i=1,80 do
        local x=8+math.min(i,10)*.2
        time=time+.001
        local g,mesh=Scenery.acquire(def1,x,5,16,12,false,nil,nil,4)
        assert(g and mesh,"4x-speed acquire lost the field on frame "..i)
        if g.window then sawWindow=true; break end
    end
    assert(sawWindow,"4x-speed streamed travel window never committed")

    -- Route 4 meets Cerulean ten rows below the city's origin. The 10 ms
    -- canvas allocation above consumes the first slice on either side.
    -- Keep drawing the previous map until the new one is ready, even if
    -- the host refreshes its list of connections between those draws.
    local world=host["src.core.game3.map"]
    for _,speed in ipairs({1,4}) do
        local route={mapType=3,midLayout=makeLayout(108,20)}
        local city={mapType=2,midLayout=makeLayout(48,40)}
        world.current="FR_ROUTE_4"
        world.world={{def=city,ox=108,oy=-10}}
        local current=assert(Scenery.acquire(route,107.5,11.73,16,12,false,nil,nil,speed))
        local function cross(def,x,z,dx,dz)
            local previous=current
            world.current=def==city and "FR_CERULEAN_CITY" or "FR_ROUTE_4"
            for i=0,8 do
                world.world={{def=previous.def,ox=-dx,oy=-dz}}
                local u=x+(dx>0 and 1 or -1)*i*speed/8
                local g,mesh,view=Scenery.acquire(def,u,z,16,12,false,nil,nil,speed)
                assert(g and mesh and g.painted and not g.released,"lost 3D terrain at map boundary")
                if g.def==def then
                    assert(i>=2 and not view and previous.released,"invalid terrain handoff")
                    assert(g.world==world.world and g.offsets[previous.layout]==g.key(-dx,-dz))
                    current=g
                    return
                end
                assert(g==previous and view and view.dx==dx and view.dz==dz,"wrong map origin during crossing")
            end
            error("destination never committed at "..speed.."x")
        end
        cross(city,-.5,21.73,108,-10)
        cross(route,108.5,11.73,-108,10)
        cross(city,-.5,21.73,108,-10)
    end

    -- Drive the real scheduler and grid through a speculative crossing.
    -- Allocation advances the mock clock, so a ready handoff must not
    -- allocate another canvas or draw the destination a second time.
    local route={mapType=3,midLayout=makeLayout(60,20)}
    local town={mapType=2,midLayout=makeLayout(48,40)}
    local maps={ROAD=route,TOWN=town}
    local sheets=host["src.core.game3.tileset_native"]
    sheets._pairs.p={image={}}
    sheets.get=function(pair) return assert(sheets._pairs[pair],"blocking load for a prediction") end
    world.WORLD_HOPS=2
    local offset=-60
    world.computeWorld=function(data,id)
        assert(data==maps)
        if id=="ROAD" then return {{id="TOWN",def=town,ox=60,oy=-10}} end
        assert(id=="TOWN")
        return {{id="ROAD",def=route,ox=offset,oy=10}}
    end
    local prepared
    mods.terrain.draw=function(_,g) if g.predicting then prepared=g end end
    local function ride(x)
        local g,m=Scenery.acquire(route,x,10,16,12,false,maps,nil,1)
        assert(g and m and g.painted and not g.released and g.mapId=="ROAD")
        return g
    end
    world.current,world.world="ROAD",world.computeWorld(maps,"ROAD")
    local original=ride(49)
    offset=-59
    assert(ride(50)==original and Scenery.canReuse(route),"guessed a nonreciprocal exit")
    offset=-60
    local function approach(x)
        prepared=nil
        local before=world.world
        for i=1,5 do assert(ride(x+i*.25)==original) end
        assert(prepared and prepared.mapId=="TOWN" and prepared.painted and not prepared.released)
        assert(world.current=="ROAD" and world.world==before and not Scenery.canReuse(route))
    end
    approach(50)
    assert(ride(51)==original and prepared.released and Scenery.canReuse(route),"kept a reversed prediction")
    approach(51)
    for _=1,5 do assert(ride(52.25)==original) end
    assert(prepared.released and Scenery.canReuse(route),"idle prediction blocked frame reuse")
    approach(52.25)
    local before=time
    world.current,world.world="TOWN",world.computeWorld(maps,"TOWN")
    local held,_,relative=Scenery.acquire(town,0,20,16,12,false,maps,nil,1)
    assert(held==original and relative.dx==60 and relative.dz==-10)
    local landed=Scenery.acquire(town,.25,20,16,12,false,maps,nil,1)
    assert(time==before and landed==prepared and original.released and not landed.predicting)
    assert(landed.originX==60 and landed.originZ==-10 and landed.world==world.world)

    world.current,world.world="ROAD",world.computeWorld(maps,"ROAD")
    route.midLayout._revision=2
    original=ride(51)
    approach(51)
    town.midLayout._revision=2
    local edited=ride(52.5)
    assert(edited~=original and prepared.released and original.released,"used an edited neighbour")

    -- On a long street a short reversal inside the new strip should
    -- leave the field in place. No additional canvases are needed.
    world.current,world.world="TOWN",world.computeWorld(maps,"TOWN")
    town.midLayout._revision=3
    local function street(x)
        return assert(Scenery.acquire(town,x,20,16,12,false,maps,nil,1))
    end
    local start=street(15)
    before=time
    for i=1,6 do assert(street(15+i/4)==start) end
    assert(time==before and street(16.75)==start and time>before,"missed early street preparation")
    for i=8,24 do street(15+i/4) end
    local ahead=street(21.25)
    assert(start.released and ahead.cx+ahead.extraX==32 and ahead.extraZ==0 and not ahead.window)
    before=time
    for i=1,48 do assert(street(21.25+math.min(i,48-i)/4)==ahead) end
    assert(time==before and Scenery.canReuse(town),"discarded the predicted strip on a short reversal")
    _G.love=savedLove
end

-- Chunked selectRows parity (>= 32 rows) and selectCanopy cache invalidation
-- across mutated centres, crops, turns, reflection bands, and prefix changes.
do
    local function noopFn() end
    local meshMod=assert(loadfile("mods/papermon/mesh.lua"))()
    local drawnCount,streamWrites=0,0
    local function makeStream(_,cap)
        return {
            getVertexCount=function() return cap end,
            setVertices=function(self,rows)
                streamWrites=streamWrites+1
                self.rows={}
                for i=1,#rows do self.rows[i]=rows[i] end
            end,
            release=noopFn,
        }
    end
    local model={attachAttribute=function(self,_,buf) self.bound=buf end,setTexture=noopFn,release=noopFn}
    local cast={attachAttribute=model.attachAttribute,setTexture=noopFn,release=noopFn}
    local gapi={
        newMesh=makeStream,
        drawInstanced=function(m,n)
            drawnCount=n
            assert(m.bound and #m.bound.rows>=n)
        end,
        getSupported=function() return {instancing=true} end,
        getRendererInfo=noopFn,
    }
    local fakeMesh=setmetatable({
        new=function()
            return {join=noopFn,reverse=noopFn,vertices={},indices={},
                upload=function(self) return self.canopy and model or cast end}
        end,
        bounds=function() return {-.5,0,-.5,.5,3.5,.5} end,
        opaqueModel=function() return true end,
    },{__index=meshMod})
    local loadI=assert(loadfile("mods/papermon/instances.lua"))
    setfenv(loadI,setmetatable({love={graphics=gapi}},{__index=_G}))
    local I=loadI({},function(name) if name=="mesh" then return fakeMesh end end)

    local function canopyShape(s)
        s.canopy=true
        s.vertices={{0,0,0,0,0,0,1,0,1,1,1,1,0,0,1,1}}
        s.indices={1,1,1}
    end
    local function lawnShape(s) s.fieldOnly=true end
    local grid={x0=-30,z0=-30,water={},texture={getWidth=function() return 512 end,getHeight=function() return 512 end}}
    for z=-20,20,4 do
        for x=-20,20,4 do
            I.place(grid,canopyShape,x,(x+z)%3*.5,z,1,1,1)
            I.place(grid,lawnShape,x,0,z,1,1,1)
        end
    end
    I.upload(grid)
    -- Brute-force reference matching selectRows exact inequalities.
    local function bruteRows(batch,x,z,cam,w,h,slope,extent,across,reflect)
        local vis,cas={},{}
        local b=batch.bounds
        local s,c,inv,lift=cam[1],cam[2],cam[4],cam.lift
        local top,bot,half=h*cam.originY,h*(1-cam.originY),w*.5
        local sx,sz,rx,rz=slope[1],slope[2],across*.5+2,extent*.5+2
        for _,row in ipairs(batch.rows) do
            local left,right=row[1]-x+b[1]*row[5],row[1]-x+b[4]*row[5]
            local far,near=row[3]-z+b[3]*row[7],row[3]-z+b[6]*row[7]
            local vl,vr,vf,vn=left,right,far,near
            if cam.turn then vl,vr,vf,vn=meshMod.turnBox(cam,left,right,far,near) end
            local lo,hi=row[2]+b[2]*row[6],row[2]+b[5]*row[6]
            local low,high=lo-lift,hi-lift
            if reflect then
                local r=math.max(math.abs(lo),math.abs(hi))
                low,high=-r-lift,r-lift
            end
            local k=math.max(.25,1-inv*((vf-1.5)*c+low*s))
            if vl<=half*k+1.5 and vr>=-half*k-1.5 and (vf-1.5)*s-high*c<=bot*k and (vn+1.5)*s-low*c>=-top*k then
                vis[#vis+1]=row
            elseif not batch.fieldOnly and left-math.max(lo*sx,hi*sx)<=rx and right-math.min(lo*sx,hi*sx)>=-rx
                and far-math.max(lo*sz,hi*sz)<=rz and near-math.min(lo*sz,hi*sz)>=-rz then
                cas[#cas+1]=row
            end
        end
        return vis,cas
    end
    for _,case in ipairs({
        {x=0,z=0,inv=0,lift=0,turn=nil,water=false},
        {x=4,z=-6,inv=1/42,lift=1.5,turn=nil,water=true},
        {x=-2,z=3,inv=1/42,lift=0,turn={math.sin(.4),1-math.cos(.4)},water=true},
    }) do
        grid.water=case.water and {} or nil
        local cam={.63,.777,80,case.inv,originY=.554,lift=case.lift,turn=case.turn}
        I.prepare(grid,{case.x,case.z},cam,14,10,{-.84,.48},28,false,24)
        local cx=case.turn and case.x or 2*math.floor(case.x/2+.5)
        local cz=case.turn and case.z or 2*math.floor(case.z/2+.5)
        for _,batch in ipairs(grid.draws) do
            local vis,cas=bruteRows(batch,cx,cz,cam,14,10,{-.84,.48},28,24,grid.water)
            assert(batch[2]==#vis and batch.sunCount==#vis+#cas,"chunked selectRows count mismatch")
            for i=1,#vis do assert(batch.visible[i]==vis[i],"chunked selectRows visible mismatch") end
            for i=1,#cas do assert(batch.visible[#vis+i]==cas[i],"chunked selectRows caster mismatch") end
        end
    end
    -- selectCanopy cache invalidates on every mutated input and preserves pass binding.
    grid.water={}
    local cam={.63,.777,80,1/42,originY=.554,lift=0}
    local centre={0,0}
    I.prepare(grid,centre,cam,14,10,{-.84,.48},28,false,24)
    local shader={send=noopFn}
    local wetChecks,wetAllow=0,true
    local wet={_version=1,reaches=function() wetChecks=wetChecks+1; return wetAllow end}
    local view={minX=-30,maxX=30,minZ=-30,maxZ=30,cam=cam,centre=centre,w=640,h=480,scale=80,wet=wet}
    I.draw(grid,shader,true,false,view)
    local firstMirror,checks1=drawnCount,wetChecks
    assert(firstMirror>0 and checks1>0)
    -- Stationary reflection hits cache without calling wet:reaches again.
    I.draw(grid,shader,true,false,view)
    assert(drawnCount==firstMirror and wetChecks==checks1,"selectCanopy rescanned stationary mirror")
    -- Bumping wet._version invalidates the cached mirror pass.
    wetAllow,wet._version=false,2
    I.draw(grid,shader,true,false,view)
    assert(wetChecks>checks1,"selectCanopy ignored wet._version bump")
    wetAllow,wet._version=true,3
    I.draw(grid,shader,true,false,view)
    local checks2=wetChecks
    -- Mutating centre in-place invalidates the cache.
    centre[1]=2
    I.draw(grid,shader,true,false,view)
    assert(wetChecks>checks2,"selectCanopy ignored in-place centre mutation")
    -- Unversioned wet tables are never falsely cached.
    local unversionedChecks=0
    view.wet={reaches=function() unversionedChecks=unversionedChecks+1; return true end}
    I.draw(grid,shader,true,false,view)
    local u1=unversionedChecks
    I.draw(grid,shader,true,false,view)
    assert(unversionedChecks>u1,"selectCanopy cached unversioned wet band object")
    I.discard()
end

-- Water mirrorBands caching, mirror uniform dirty-checking, ripple vertex parity
-- and reusable Water.prepare scratch buffers across resizing and disposeField.
do
    local function noopFn() end
    local sent={}
    local mockShader={
        send=function(_,name,val) sent[name]=(sent[name] or 0)+1; sent["val_"..name]=val end,
        hasUniform=function() return true end,
        release=noopFn,
    }
    local function mockCanvas(w,h)
        return {getWidth=function() return w end,getHeight=function() return h end,
            getDimensions=function() return w,h end,setFilter=noopFn,release=noopFn}
    end
    local pixels={}
    local lgMock={
        newImage=function() return {setFilter=noopFn,release=noopFn} end,
        newShader=function() return mockShader end,
        setCanvas=noopFn,clear=noopFn,setDepthMode=noopFn,setBlendMode=noopFn,
        setShader=noopFn,draw=noopFn,discard=noopFn,
    }
    local imgMock={newImageData=function() return {setPixel=function(_,x,z,...) pixels[z*10+x]={...} end,release=noopFn} end}
    local meshMod=assert(loadfile("mods/papermon/mesh.lua"))()
    local loadW=assert(loadfile("mods/papermon/water.lua"))
    local savedLove=_G.love
    _G.love={graphics=lgMock,image=imgMock}
    setfenv(loadW,setmetatable({love=_G.love},{__index=_G}))
    local W=loadW({},function(name)
        if name=="mesh" then return meshMod
        elseif name=="targets" then return {fit=function(p,w,h) return p or mockCanvas(w,h) end}
        elseif name=="instances" then return {draw=noopFn}
        else return {} end
    end)
    -- Consecutive Water.prepare runs (large -> small -> dispose -> small) stay exact.
    for _,size in ipairs({6,3}) do
        pixels={}
        local g={x0=0,z0=0,x1=size-1,z1=size-1,water={deep=true}}
        function g:at(x,z)
            local wet=x>0 and z>0
            return {water=wet,deep=wet and x>1,beh=wet and 0x15 or 0}
        end
        W.prepare(g)
        assert(math.abs(pixels[1*10+1][1]-.2)<1e-6 and pixels[0][1]==0,"Water.prepare scratch buffer leaked")
        if size==3 then assert(math.abs(pixels[2*10+2][4]-.2)<1e-6,"Water.prepare deep channel leaked") end
    end
    -- mirrorBands caches on stationary camera and invalidates on any scalar change.
    local runs={{x=-2,right=2,z=-2}}
    local cam={.63,.777,80,0,originY=.554,lift=0}
    local centre,walker={0,0},{0,0}
    local b1=W.mirrorBands(runs,cam,centre,640,480,160,120)
    local v1=b1._version
    local b2=W.mirrorBands(runs,cam,centre,640,480,160,120)
    assert(b1==b2 and b2._version==v1,"mirrorBands recomputed unchanged view")
    centre[1]=1
    local b3=W.mirrorBands(runs,cam,centre,640,480,160,120)
    assert(b3._version==v1+1,"mirrorBands missed in-place centre change")
    cam.lift=1
    assert(W.mirrorBands(runs,cam,centre,640,480,160,120)._version==v1+2,"mirrorBands missed lift change")
    -- Water.render skips unchanged static uniforms and resends on mutation.
    local wg={water={x=-5,X=5,z=-5,Z=5,runs=runs,low=0,high=0},originX=0,originZ=0,
        texture=mockCanvas(256,256),hasCanopy=true}
    W.render(wg,{},nil,nil,cam,centre,640,480,1.0,"",walker,nil)
    local cCentre,cWalk,cMoment=sent.centre,sent.walkAt,sent.moment
    W.render(wg,{},nil,nil,cam,centre,640,480,1.5,"",walker,nil)
    assert(sent.centre==cCentre and sent.walkAt==cWalk and sent.moment==cMoment+1,
        "Water.render re-sent unchanged uniforms")
    centre[2]=0.5
    walker[1]=0.25
    W.render(wg,{},nil,nil,cam,centre,640,480,2.0,"",walker,nil)
    assert(sent.centre==cCentre+1 and sent.walkAt==cWalk+1,"Water.render missed mutated uniforms")
    -- Ripple 12-segment and 8-segment vertex parity.
    for _,segs in ipairs({12,8}) do
        local m=meshMod.new(mockCanvas(128,128))
        W.ripple(m,3,0.5,4,0.2,0.5,0.6,segs)
        assert(#m.vertices==segs*4)
        for i=0,segs-1 do
            local a=2*math.pi*i/segs
            local v=m.vertices[i*4+1]
            assert(math.abs(v[1]-(3+0.2*math.sin(a)))<1e-9 and math.abs(v[3]-(4+0.2*0.6*math.cos(a)))<1e-9,
                "ripple vertex drifted for segs="..segs)
        end
    end
    W.disposeField(noopFn)
    _G.love=savedLove
end
