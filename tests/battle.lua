-- Papermon owns the field transition. The host owns battle drawing and HUD.
local function noop() end
local graphics={isActive=function() return true end,getCanvasFormats=function() return {depth24=true} end}
local env=setmetatable({love={graphics=graphics},require=function() return {} end},{__index=_G})
local registered,drawWorld,definition,cathode
local mod={hooks={},content={render_pipelines={register=function(_,name,pipeline)
    if name=="papermon:cathode" then
        assert(not cathode and pipeline.present and not pipeline.drawWorld and not pipeline.hotkey)
        assert(pipeline.defaultLevel==0 and table.concat(pipeline.levels,",")=="OFF,ON")
        cathode=pipeline
        return
    end
    registered,drawWorld,definition=name,pipeline.drawWorld,pipeline
    assert(pipeline.hotkey=="f7" and pipeline.defaultLevel==1)
    assert(table.concat(pipeline.levels,",")=="OFF,3D,Original,HGSS")
end}}}
function mod.hooks.wrap(_,name)
    assert(not name:match("^battle%.") and name~="render.compose","unexpected battle override: "..name)
end
function mod.read(_,name)
    error("unexpected startup module: "..name)
end
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)
assert(registered=="papermon:hd" and cathode.label=="CATHODE")

-- A saved Cathode setting requests a Retina surface only on macOS and
-- before anything can paint a field. Do not change the window size.
do
    local calls=0
    local function boot(os,enabled,dpi)
        local g={isActive=graphics.isActive,getDPIScale=function() return dpi end,
            getCanvasFormats=function() return {depth24=true,rgba16f=true} end,
            getSupported=function() return {glsl3=true} end}
        local win={getMode=function() return 1800,1169,{highdpi=false} end,
            updateMode=function(w,h,flags)
                assert(w==1800 and h==1169 and flags.highdpi and flags.fullscreen==nil)
                calls=calls+1
                return true
            end}
        local host=setmetatable({love={graphics=g,window=win,_os=os}},{__index=env})
        local api={hooks=mod.hooks,content={render_pipelines={register=noop}},
            game={options={pipelines={["papermon:cathode"]=enabled}}}}
        setfenv(assert(loadfile("mods/papermon/main.lua")),host)(api)
    end
    boot("OS X",0,1)
    boot("OS X",1,2)
    boot("Windows",1,1)
    assert(calls==0)
    boot("OS X",1,1)
    assert(calls==1)
end

-- Exercise the registered F7 route, including a return from both old
-- projections. Use the actual camera and mesh modules without a GPU.
function mod.read(_,name)
    if name=="fieldfx.lua" then return [[
        return {finish=function(_,cam) return cam end,native=function(ctx) return ctx.worldCanvas end,
            orient=function(image) return image end}
    ]] end
    if name=="renderer.lua" then return [[
        local _,module=...
        local Camera,Mesh=module("camera"),module("mesh")
        return {render=function(ctx)
            return Camera.new({officeDepth=Camera.officeDepth(Mesh.officePair,ctx.level)},ctx.level,16,10)
        end}
    ]] end
    assert(name=="camera.lua" or name=="mesh.lua")
    local f=assert(io.open("mods/papermon/"..name))
    local code=f:read("*a")
    f:close()
    return code
end
for _,level in ipairs({1,2,3,1}) do
    local cam=drawWorld({generation=3,level=level})
    local depth=level==2 and 1 or level==3 and 14/16 or math.sin(math.rad(48.68))
    local rise=math.cos(math.rad(48.68))
    assert((cam[4]>0)==(level==1),"wrong F7 lens")
    assert(math.abs(cam[1]-depth)<1e-8 and math.abs(cam[2]-rise)<1e-8,"wrong F7 camera")
end

-- The host tests availability every frame, but an enabled owner's
-- missing draw is black. Simulate depth loss while resizing mid-warp.
do
    local ctx={generation=3,level=1,transition=true,worldCanvas={}}
    assert(definition.ownsField and definition.available())
    local formats=graphics.getCanvasFormats
    graphics.getCanvasFormats=function() return {depth24=false} end
    assert(definition.available() and drawWorld(ctx)==ctx.worldCanvas,"depth loss blanked the claimed field")
    local unsupported
    local loader={hooks=mod.hooks,content={render_pipelines={register=function(_,id,def)
        if id=="papermon:hd" then unsupported=def end
    end}}}
    function loader.read() return "return {install=function() end}" end
    setfenv(assert(loadfile("mods/papermon/main.lua")),env)(loader)
    assert(not unsupported.ownsField and not unsupported.available(),"claimed unsupported hardware")
    graphics.getCanvasFormats=formats
    assert(definition.available() and drawWorld(ctx)[4]>0,"depth recovery did not restore the 3D field")
    assert(unsupported.available(),"late depth support ignored")
end

-- A claimed frame has already ticked FieldView.prepareFrame. Use the
-- native afterPrepare path when falling back, including in an encounter.
do
    local ticks,transitions=0,0
    local g=setmetatable({},{__index=function() return noop end})
    local host={field_view={draw=function(_,_,_,opts)
        if not (opts and opts.afterPrepare) then ticks=ticks+1 end
    end},fade={barnDoorWipeActive=noop},battle_transition={isActive=function() return true end,
        drawWorld=function() transitions=transitions+1;return true end}}
    local stub={love={graphics=g},require=function(name) return host[name:match("[^.]+$")] end}
    local fx=setfenv(assert(loadfile("mods/papermon/fieldfx.lua")),stub)({},function()
        return {fit=function(previous) return previous or {} end}
    end)
    local ctx={claimed=true,transition=true,width=960,height=640,vw=240,vh=160,worldCanvas={}}
    assert(fx.native(ctx) and ticks==0 and transitions==1,"native fallback advanced a prepared frame")
    ctx.claimed,ctx.transition=false,false
    assert(fx.native(ctx) and ticks==1 and transitions==1,"skipped unprepared native frame")
end

-- Scanline transitions need the live field in game pixels. Plain overlays
-- start transparent and UI-owned effects must leave the field untouched.
do
    local scene,layer={},{}
    local ctx={transition=true,width=960,height=720,vw=240,vh=180}
    local target,copied,composited,scaled,wiped
    local strips={}
    local function erase(x,y,w,h)
        assert(target==ctx.uiCanvas and y==0 and w==60 and h==160)
        strips[#strips+1]=x
    end
    local g=setmetatable({},{__index=function() return noop end})
    function g.setCanvas(t) target=t end
    function g.clear(_,_,_,alpha)
        assert(target==layer and alpha==0)
        copied,composited=false,false
    end
    function g.draw(src,_,_,_,sx,sy)
        if src==scene then
            assert(target==layer and sx==.25 and sy==.25)
            copied=true
        else
            assert(src==layer and target==scene and sx==4 and sy==4)
            composited=true
        end
    end
    local def={redraw=true}
    local battle={_fx={def=def},isActive=function() return true end}
    function battle.drawWorld(canvas,w,h)
        assert(canvas==layer and w==ctx.vw and h==ctx.vh and copied==def.redraw)
        return not def.overUi
    end
    local fade={barnDoorWipeActive=noop}
    local host={battle_transition=battle,fade=fade,display={W=240,H=160}}
    local stub={love={graphics=g},math=math,require=function(name) return host[name:match("[^.]+$")] end}
    local fx=setfenv(assert(loadfile("mods/papermon/fieldfx.lua")),stub)({},function()
        return {fit=function() return layer end,erase=erase}
    end)
    assert(fx.finish(ctx,scene)==scene and composited,"lost remapped scanlines")
    def.redraw=false
    assert(fx.finish(ctx,scene)==scene and composited,"lost battle overlay")
    def.overUi=true
    assert(fx.finish(ctx,scene)==scene and not composited,"drew UI transition twice")
    ctx.transition=false
    function fade.barnDoorWipeActive() return true end
    function g.scale(x,y) scaled=x==ctx.width/240 and y==ctx.height/160 end
    function fade.drawWorldWipe(w,h) wiped=target==scene and scaled and w==240 and h==160 end
    ctx.uiCanvas={}
    fade._wipe={lhs=60,rhs=180}
    function g.getCanvas() return target end
    function g.clear() error("a clear ignores the scissor on Metal") end
    for _,size in ipairs({{800,450,400,225},{450,800,240,426},{720,480,240,160}}) do
        ctx.width,ctx.height,ctx.vw,ctx.vh=unpack(size)
        scaled,wiped,strips=false,false,{}
        assert(fx.finish(ctx,scene)==scene and wiped,"doorway wipe did not fit resized field")
        target=ctx.uiCanvas
        fx.finishUI()
        fx.finishUI()
        assert(#strips==2 and strips[1]==0 and strips[2]==180,"duplicate UI wipe")
    end
    ctx.width,ctx.height=800,450
    ctx.rects={vux=0,vuw=800,uox=160,Ux=2}
    local clip,banner
    function g.setScissor(x,_,w) clip=x and {x,w} end
    host.map_name_popup={isActive=function() return true end,draw=function() banner=clip end}
    fx.finish(ctx,scene)
    target=ctx.uiCanvas
    fx.finishUI()
    assert(banner[1]==20 and banner[2]==200,"map banner clipped to native wipe")
end

-- Metal ignores the scissor when it clears. Erasing the transient strip must
-- leave the poses cached above it alone.
do
    local calls={}
    local g=setmetatable({},{__index=function() return noop end})
    function g.clear() error("a clear ignores the scissor on Metal") end
    function g.setBlendMode(mode) calls.blend=mode end
    function g.setColor(r,green,b,a) calls.alpha=r+green+b+a end
    function g.rectangle(mode,x,y,w,h) calls.rect=table.concat({mode,x,y,w,h},",") end
    local targets=setfenv(assert(loadfile("mods/papermon/targets.lua")),{love={graphics=g}})()
    targets.erase(0,272,512,272)
    assert(calls.blend=="replace" and calls.alpha==0 and calls.rect=="fill,0,272,512,272","strip was not erased")
end

-- A host that mirrors the claimed field gets it turned over first. Every
-- other host, and one without the query, gets the same canvas back.
do
    local flips,mirrors=0,true
    local image,turned={getDimensions=function() return 1206,2622 end},{}
    local g=setmetatable({},{__index=function() return noop end})
    local target
    function g.setCanvas(t) target=t end
    function g.draw(src,x,y,r,sx,sy)
        assert(src==image and target==turned and x==0 and y==2622 and r==0 and sx==1 and sy==-1)
        flips=flips+1
    end
    local host={Renderer={mirrorsWorldOverride=function() return mirrors end}}
    local stub={love={graphics=g},pcall=pcall,type=type,require=function(name) return host[name:match("[^.]+$")] end}
    local fx=setfenv(assert(loadfile("mods/papermon/fieldfx.lua")),stub)({},function()
        return {fit=function(_,w,h) assert(w==1206 and h==2622);return turned end}
    end)
    assert(fx.orient(image)==turned and flips==1,"mirrored host drew the field upside down")
    mirrors=false
    assert(fx.orient(image)==image)
    host.Renderer={}
    assert(fx.orient(image)==image and flips==1,"turned the field for a host that keeps it upright")
end

-- Follow the host's live poison pulse at native-pixel spacing. The same
-- depth attachment must survive the colour copy on compact hardware.
do
    local level,target,depthMode,writing,shader,draws=0,nil,nil,nil,nil,0
    local scene,final,depth={getDimensions=function() return 1248,1972 end},{},{}
    local ctx={vw=249,vh=394}
    local host={display={W=240,H=160},field_view={}}
    local g={}
    local live=0
    function g.newCanvas(w,h,spec)
        assert(w==1248 and h==1972)
        live=live+1
        return {getWidth=function() return w end,getHeight=function() return h end,
            setFilter=function() assert(spec.readable~=false) end,
            release=function() live=live-1 end,format=spec.format}
    end
    function g.setCanvas(t) target=t end
    function g.setDepthMode(mode,write) depthMode,writing=mode,write end
    function g.setShader(s) shader=s end
    function g.draw(src)
        draws=draws+1
        assert(src~=scene and target[1]==scene and target.depthstencil==depth)
        assert(not depthMode and not writing,"mosaic overwrote scenery depth")
        assert(shader.gameSize[1]==249 and shader.gameSize[2]==394 and shader.blockSize==level+1)
        assert(shader.origin[1]==4%(level+1) and shader.origin[2]==117%(level+1))
    end
    local stub=setmetatable({love={graphics=g},require=function(name) return host[name:match("[^.]+$")] end},{__index=_G})
    local targets=setfenv(assert(loadfile("mods/papermon/targets.lua")),stub)()
    local fx=setfenv(assert(loadfile("mods/papermon/fieldfx.lua")),stub)({},function() return targets end)
    assert(fx.mosaicLevel()==0,"legacy host without poison API")
    function host.field_view.bgMosaicLevel() return level end
    local bg,attached=fx.background(scene,final,depth)
    assert(bg==final and attached==depth and live==0,"allocated over a spare full-size field")
    local pulse={send=function(self,key,value) self[key]=value end}
    for _,step in ipairs({1,2,3,4,5,4,3,2,1,0}) do
        level=step
        local current=fx.mosaicLevel()
        if current>0 then
            fx.mosaic(ctx,current,pulse,bg,scene,depth)
            assert(depthMode=="less" and writing,"actor depth test not restored")
        end
    end
    assert(draws==9)
    bg,depth=fx.background(scene)
    assert(depth.format=="depth24" and live==2)
    level=5
    fx.mosaic(ctx,level,pulse,bg,scene,depth)
    assert(fx.background(scene)==bg and live==2,"compact mosaic allocated every frame")
    fx.disposeField(noop)
    assert(live==0)
end

-- Offline virtual guests use the real pose packer and camera. Only the
-- host decides whether to show a name, badge or activity icon.
do
    local mesh=dofile("mods/papermon/mesh.lua")
    mesh.upload=noop
    local modules={mesh=mesh,props={batch=function() return {draws={}} end,upload=noop}}
    local function import(name) return modules[name] end
    modules.camera=assert(loadfile("mods/papermon/camera.lua"))({},import)
    local g=setmetatable({},{__index=function() return noop end})
    function g.newCanvas(w,h)
        return {setFilter=noop,getDimensions=function() return w,h end,getHeight=function() return h end}
    end
    local sheet={width=16,height=32,quads={[0]={}},image={},drawOffY=2}
    local guest={cellX=2,cellY=2,graphicsId=1,virtualId=12}
    local visitor={cellX=3,cellY=2,virtualId=13,foreign={},draw=noop}
    local distant={cellX=20,cellY=2,graphicsId=1,virtualId=14}
    local npc={cellX=0,cellY=2,graphicsId=1}
    local objects={guest,visitor,distant,npc}
    local host={objects={forDraw=function() return objects end,walkPhase=noop,fadeAlpha=noop},
        player={px=16,py=32,isVisible=function() return true end,jumpSpriteY=noop,walkPhase=noop,drawFlip=noop},
        ow_sprites={getDraw=function() return sheet end,pose=function() return 0 end,playerGraphicsId=function() return 1 end},
        warp_arrow={_state={visible=false}},Follower={actor=noop},field_view={},
        field_effects={flyActive=noop,collectActors=noop,_anims={},playerReflectionPose=function() return nil,0,0 end}}
    local stub=setmetatable({love={graphics=g},require=function(name) return host[name:match("[^.]+$")] or {} end},{__index=_G})
    local actors=setfenv(assert(loadfile("mods/papermon/actors.lua")),stub)({},import)
    local grid={dx=17,dz=22,compact=true,outdoor=true,key=noop,at=function() return {} end,
        surface=function() return 0 end,actorSurface=function() return 0 end}
    local ctx={cam={x=0,y=0},width=960,height=640,vw=240,vh=160}
    local cam=modules.camera.new(grid,2,64,10)
    cam.lift=.02
    local centre={18.5,24.78}
    local draws,stack,scale=0,0
    function g.push() stack=stack+1 end
    function g.pop() stack=stack-1 end
    function g.scale(x,y) assert(x==y);scale=x end
    host.link_tags={draw=function(list,over,x,y,w,h,push)
        draws=draws+1
        assert(not over and x==0 and y==0 and w==240 and h==160)
        assert(#list==3 and list[1].eventObject==guest and list[2].eventObject==visitor and list[3].kind=="player")
        assert(list[1].x==128 and math.abs(list[1].y-66)<1e-8,"guest label missed the raised pose")
        assert(list[2].x==144 and math.abs(list[2].y-64)<1e-8,"foreign avatar label missed its feet")
        assert(push(list[1].x,list[1].y) and scale==1 and stack==1)
        g.pop()
    end}
    local function render()
        local _,_,_,_,tags=actors.update(ctx,grid)
        actors.labels(ctx,tags,cam,centre)
    end
    render()
    host.field_view.hideActors=true
    render()
    host.field_view.hideActors=false
    objects={npc}
    render()
    assert(draws==1 and stack==0,"hidden or departed guests left stale labels")
end

-- Returning from a room must preserve the outdoor instance streams.
do
    local function mesh()
        return {join=noop,reverse=noop,vertices={},upload=function() return {setTexture=function(self,t) self.texture=t end} end}
    end
    local parts={mesh={new=mesh,bounds=function() return {-1,0,-1,1,3,1} end}}
    local instances=setfenv(assert(loadfile('mods/papermon/instances.lua')),env)({},function(name) return parts[name] end)
    local function batch(texture,x,isolated)
        local g={x0=0,z0=0,texture=texture}
        instances.place(g,noop,x,0,0,1,1,1)
        instances.upload(g,isolated)
        return g.draws[1][1]
    end
    local field=batch('route',1)
    local chair=batch('room',2,true)
    assert(field~=chair and field.texture=='route' and chair.texture=='room')
    assert(batch('next route',3)==field and chair.texture=='room')
end

-- Leaving the game or changing displays must retire every GPU object
-- the field owns and rebuild it on the next draw.
do
    local pipeline,quit
    local sources={
        ["fieldfx.lua"]="return {finish=function(_,canvas) return canvas end,orient=function(image) return image end}",
        ["renderer.lua"]=[[local _,module=...
            local frame={mesh=module("scenery")}
            local function retire() assert(not frame.released);frame.released=true end
            return {render=function() assert(not frame.released);return frame end,
                disposeField=function(release) release(false,nil,{release=retire}) end}]],
        ["scenery.lua"]=[[local mesh={}
            function mesh.disposeField() assert(not mesh.released);mesh.released=true end
            return mesh]]
    }
    local loader={hooks={},content={render_pipelines={register=function(_,id,p) if id=="papermon:hd" then pipeline=p end end}}}
    function loader.hooks.wrap(_,name,fn) if name=="core.quit_to_launcher" then quit=fn end end
    function loader.read(_,name) return assert(sources[name]) end
    setfenv(assert(loadfile("mods/papermon/main.lua")),env)(loader)
    local function draw() return pipeline.drawWorld({generation=3}) end
    local first=draw()
    assert(draw()==first,"rebuilt a live field")
    pipeline.invalidate()
    assert(first.released and first.mesh.released)
    pipeline.invalidate()
    for _,decision in ipairs({true,false}) do
        local live=draw()
        assert(not live.released)
        assert(quit(function() return decision end)==decision and live.released and live.mesh.released,
            "quit must retire the renderer and preserve the host decision")
    end
end

-- The host retires a pipeline for the session as soon as its drawWorld
-- throws, and an owned field is then black. One bad frame may be skipped,
-- but the next one must draw again.
do
    local pipeline
    local printed={}
    local faults,upright={},{}
    local host=setmetatable({love={graphics=graphics},require=function() return {} end,
        print=function(text) printed[#printed+1]=text end,
        fault=function(name) if faults[name] then error("no memory for "..name,0) end end},{__index=_G})
    local sources={
        ["fieldfx.lua"]=[[fault("fieldfx")
            return {finish=function(_,canvas) return canvas end,
                native=function(ctx) fault("native");return ctx.worldCanvas end,
                orient=function(image) fault("orient");return image end}]],
        ["renderer.lua"]="return {render=function(ctx) fault('scene');return ctx.scene end}"
    }
    local loader={hooks={wrap=noop},content={render_pipelines={register=function(_,id,p) if id=="papermon:hd" then pipeline=p end end}}}
    function loader.read(_,name) return assert(sources[name]) end
    host.load=function(code,name) return setfenv(assert(loadstring(code,name)),host) end
    setfenv(assert(loadfile("mods/papermon/main.lua")),host)(loader)
    local ctx={generation=3,scene=upright,worldCanvas={}}
    local function draw(...)
        faults={}
        for _,name in ipairs({...}) do faults[name]=true end
        local ok,result=pcall(pipeline.drawWorld,ctx)
        assert(ok,"one failed frame retired the pipeline: "..tostring(result))
        return result
    end
    for _,bad in ipairs({{"fieldfx"},{"scene","native"},{"orient"},{"scene","orient"}}) do
        pipeline.invalidate()
        printed={}
        for _=1,2 do assert(draw(unpack(bad))==nil,"handed the host a half-finished field") end
        assert(#printed==(bad[1]=="scene" and 2 or 1),"a repeated failure must be reported once")
        assert(draw()==upright,"the 3D field did not come back after a failed frame")
    end
    assert(draw("scene")==ctx.worldCanvas,"a failed scene must still show the original field")
    local formats=graphics.getCanvasFormats
    graphics.getCanvasFormats=function() return {depth24=false} end
    assert(draw("native")==nil and draw()==ctx.worldCanvas,"depth loss retired the pipeline")
    graphics.getCanvasFormats=formats
    assert(draw()==upright)
end
