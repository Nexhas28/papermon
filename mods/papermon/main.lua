-- Copyright (C) 2026 Nexhas28. Licensed under GPLv3 with a required
-- attribution term under Section 7(b). See LICENSE and ATTRIBUTION.md.
-- This notice covers the original Papermon files in this folder.
-- The Cathode port carries its upstream AGPLv3 notice and CATHODE-LICENSE.
local mod = ...
local imports = {}
local function module(name)
    local cached = imports[name]
    if cached then return cached end
    local src = assert(mod:read(name .. ".lua"))
    local exports = assert(load(src, "@papermon/"..name..".lua"))(mod, module)
    imports[name] = exports
    return exports
end

local gen2=mod.generation==2
local field
-- Other mods tell the field the hour (timeofday.lua, loaded on first use). It
-- is kept across field invalidation: a mod registers its clock once.
if not gen2 and type(mod.exports)=="table" then
    mod.exports.timeOfDay={api=1,
        register=function(...) return module("timeofday").api.register(...) end,
        unregister=function(...) if imports.timeofday then imports.timeofday.api.unregister(...) end end,
        hours=function() return imports.timeofday and imports.timeofday.api.hours() or nil end}
end
-- Invalidation can be followed by a full rebuild before the next Lua
-- collection. Retire only objects owned by the discarded modules.
local function release(...)
    for _,object in pairs({...}) do
        if object then object:release() end
    end
end
local function dispose(imported)
    for _,part in pairs(imported) do
        if type(part)=="table" and rawget(part,"disposeField") then
            part.disposeField(release)
        end
    end
end
local failed={}
local function active()
    return love and love.graphics and love.graphics.isActive()
end
local function hasDepth()
    return love.graphics.getCanvasFormats().depth24 == true
end
local ownsField=not gen2 and not not (active() and hasDepth())
local function available()
    -- Ownership outlives a depth buffer loss. The host blanks a claimed
    -- frame if its owner becomes unavailable, bypassing our native draw.
    return active() and (gen2 or ownsField or hasDepth())
end
-- Warp destinations are final by the time the opening animation begins.
-- Only request one if this field is actually drawn during the transition.
local destination
if not gen2 and mod.events then
    mod.events:on("player.warped",function(event) destination=event.toMap end)
    mod.events:on("map.entered",function(event)
        destination=nil
        if imports.grid then imports.grid.arrived(event.mapId) end
    end)
end
local function scene(ctx)
    local fx=module("fieldfx")
    field=field or module("renderer")
    if destination then
        local id=destination
        destination=nil
        module("grid").prefetch(id,ctx.game.data.maps[id])
    end
    local timeOfDay=imports.timeofday
    if timeOfDay then timeOfDay.update() end
    local canvas=field.render(ctx)
    if canvas then return fx.finish(ctx,canvas) end
end
local function report(what,err)
    local line="[papermon] "..what..": "..tostring(err)
    if failed[line] then return end
    failed[line]=true
    print(line)
end
local function draw(ctx)
    local fx=module("fieldfx")
    if ownsField and not hasDepth() then return fx.orient(fx.native(ctx)) end
    local ok,result=pcall(scene,ctx)
    if ok and result then return fx.orient(result) end
    if not ok then report("Native field fallback",result) end
    return fx.orient(fx.native(ctx))
end
-- The host saves the position in this list, not the name.
local levels = gen2 and {"OFF","3D","HGSS"} or {"OFF","3D","Original","HGSS"}
local Pipelines = require("src.render.Pipelines")
local lastLevel, toastText, toastUntil
local cathodeFailed

-- Other mods draw a battle in this field (docs/Battle Views.md). A view
-- keeps the field's last size. The caller picks the spot and may tilt,
-- widen and turn the camera. Only the 3D view takes a battle camera.
local battleCtx={cam={x=0,y=0},battle={}}
local battleProject
local function battleScene()
    field=field or module("renderer")
    if imports.timeofday then imports.timeofday.update() end
    return field.render(battleCtx)
end
local function battleView(x,y,tall,pitch,fov,yaw)
    -- Even an early return before the renderer runs retires the last view.
    battleProject=nil
    if not battleCtx.game or not ownsField or type(x)~="number" or type(y)~="number" then return end
    if battleCtx.level~=1 then return end
    if not hasDepth() or not Pipelines.worldPipeline or Pipelines.worldPipeline()~="papermon:hd" then return end
    local spot=battleCtx.battle
    spot.x,spot.z=x+.5,y+.78
    spot.tall=type(tall)=="number" and tall>0 and tall or nil
    spot.pitch=type(pitch)=="number" and pitch or nil
    spot.fov=type(fov)=="number" and fov>0 and fov or nil
    spot.yaw=type(yaw)=="number" and yaw or nil
    love.graphics.push("all")
    local ok,result=pcall(battleScene)
    love.graphics.pop()
    if ok then
        if result then battleProject=field.project end
        return result
    end
    if not failed[result] then
        failed[result]=true
        print("[papermon] Battle view failed: "..tostring(result))
    end
end
if not gen2 and type(mod.exports)=="table" then
    mod.exports.battle={api=1,tilt=true,turn=true,draw=battleView,
        project=function(x,y,lift)
            if battleProject then return battleProject(x,y,lift) end
        end}
end

local function invalidate()
    cathodeFailed=nil
    destination=nil
    battleCtx.game,battleProject=nil,nil
    local discarded=imports
    field,imports,failed=nil,{timeofday=imports.timeofday},{}
    dispose(discarded)
end

-- ES can instance the smaller grass mesh too. Keep it opt-in on phones.
local function supportsGrass()
    if not active() then return true end
    local graphics=love.graphics
    return graphics.drawInstanced and graphics.getSupported().instancing~=false
end
if not gen2 and mod.options and supportsGrass() then
    local desktop=not active() or love.graphics.getRendererInfo()~="OpenGL ES"
    mod.options:define({
        {key="standing_grass",label="STANDING GRASS",type="toggle",default=desktop},
    })
    -- Profiles also emit this event for unchanged settings. Only discard
    -- scenery built with a different value, including any streaming job.
    if mod.events then
        mod.events:on("mod.options_changed",function(event)
            if event.mod=="papermon" and event.key=="standing_grass" and imports.scenery
                and imports.scenery.standingGrass~=(event.value~=false) then invalidate() end
        end)
    end
end

local function johto(ctx) return module("johto").render(ctx) end
-- An error that reaches the host retires the pipeline for the session.
-- Leave a failed frame to the original view and try again on the next.
local function crystal(ctx)
    local ok,result=pcall(johto,ctx)
    if ok then return result end
    local line="[papermon] Original view for a frame: "..tostring(result)
    if not failed[line] then failed[line]=true;print(line) end
end

-- Some hosts exit or return to the launcher without invalidating pipelines.
mod.hooks:wrap("core.quit_to_launcher",function(nextQuit)
    invalidate()
    return nextQuit()
end)

-- A separate present pipeline keeps the TV on through F7, Tilt, menus and
-- battles. The Battle Scenes add-on owns its own composite, so it can also
-- use this pass directly, with the same history and framebuffer scale.
local function cathodeAvailable()
    if cathodeFailed or not active() then return false end
    local g=love.graphics
    return g.getSupported and g.getSupported().glsl3==true and (g.getCanvasFormats(true).rgba16f==true or g.getRendererInfo()=="OpenGL ES")
end
-- LÖVE opens a 1x window on macOS by default. Request its Retina backing
-- at game startup only. Changing modes during play clears live canvases,
-- including the host's map, even if the window size stays the same.
local function retina()
    if not love or love._os~="OS X" or not love.window then return end
    local options=mod.game and mod.game.options
    if not options or not options.pipelines or options.pipelines["papermon:cathode"]~=1 then return end
    if not cathodeAvailable() or love.graphics.getDPIScale()>1 then return end
    local w,h,flags=love.window.getMode()
    if not flags.highdpi then
        local ok,result=pcall(love.window.updateMode,w,h,{highdpi=true})
        if not ok or not result then report("Retina mode unavailable",result) end
    end
end
retina()
local function cathodeOn()
    return Pipelines.level and Pipelines.level("papermon:cathode")==1 and cathodeAvailable()
end
local function releaseCathode()
    if imports.cathode then
        imports.cathode.disposeField(release)
        imports.cathode=nil
    end
end
local function dropCathode()
    releaseCathode()
    cathodeFailed=nil
end
local function runCathode(method,...)
    return module("cathode")[method](...)
end
local function cathodePass(method,...)
    if cathodeFailed then return end
    local g=love.graphics
    g.push("all")
    local ok,result=pcall(runCathode,method,...)
    g.pop()
    if ok then return result end
    -- Replay once, after restoring the host canvas and graphics state.
    if imports.cathode and imports.cathode.retry(method,result) then
        g.push("all")
        ok,result=pcall(runCathode,method,...)
        g.pop()
        if ok then return result end
    end
    -- Never retire the field or lose a battle when an optional shader
    -- fails. Toggling off or invalidating the display permits another try.
    cathodeFailed=true
    report("Cathode disabled",result)
end
local cathodeApi={
    api=1,
    begin=function(ctx)
        if cathodeOn() then return cathodePass("begin",ctx) end
    end,
    behind=function(canvas,ctx,dpi) cathodePass("behind",canvas,ctx,dpi) end,
    sprites=function(canvas) return cathodePass("sprites",canvas) end,
    reuse=function(canvas) if imports.cathode then imports.cathode.reuse(canvas) end end,
    present=function(canvas,ctx,overlay) return cathodePass("present",canvas,ctx,overlay) or canvas end,
}
if type(mod.exports)=="table" then mod.exports.cathode=cathodeApi end
mod.content.render_pipelines:register("papermon:cathode", {
    label="CATHODE", levels={"OFF","ON"}, defaultLevel=0, priority=34,
    available=cathodeAvailable, present=cathodeApi.present, invalidate=dropCathode,
    update=function(_,level)
        if level==0 then
            if imports.cathode or cathodeFailed then dropCathode() end
        elseif cathodeFailed then
            -- A failed battle pass may still need its input for this frame.
            releaseCathode()
        elseif imports.cathode then imports.cathode.clearLayers() end
    end,
})

mod.content.render_pipelines:register("papermon:hd", {
    label = "PAPERMON", levels = levels,
    priority = 35, hotkey = "f7", defaultLevel = 1,
    gen3 = not gen2, actors = "mod",
    -- The host otherwise switches to a flat field at the start of
    -- every encounter. Only claim ownership on capable hardware.
    ownsField = ownsField, available = available,
    drawWorld = function(ctx)
        ctx.cathode=cathodeOn() and cathodeApi or nil
        if gen2 then return crystal(ctx) end
        if ctx.generation ~= 3 then return end
        battleCtx.game,battleCtx.level,battleCtx.width,battleCtx.height=ctx.game,ctx.level,ctx.width,ctx.height
        battleCtx.vw,battleCtx.vh=ctx.vw,ctx.vh
        -- An error that reaches the host retires the pipeline for the session,
        -- which leaves an owned field black. Skip the frame and try the next.
        local ok,result=pcall(draw,ctx)
        if ok then return result end
        report("Skipped a frame",result)
    end,
    invalidate = invalidate
})

local groupId="group.papermon"

-- Keep the host's own pipeline controls when supplied. Gen 3 builds rows
-- for present passes but some builds omit world-only pipelines.
local function takePipeline(rows,id,label)
    local key="pipeline:"..id
    for i,row in ipairs(rows) do
        if row.id==key then return table.remove(rows,i) end
    end
    return {
        id=key,label=label,
        value=function() return Pipelines.levelLabel(id) end,
        step=function(g,dir)
            Pipelines.cycle(id,dir)
            Pipelines.syncOptions(g.options)
            require("src.render.Tilt").setLevel(g.options.tilt or 0)
            return true
        end,
    }
end

-- Crystal opens submenus on its screen stack.
local function crystalOptions(rows,cathode)
    for i,view in ipairs(rows) do
        if view.id=="pipeline:papermon:hd" then
            view.label="DISPLAY MODE"
            rows[i]={id=groupId,label="PAPERMON",group=true,activate=function(game)
                local menu=require("src.ui.gen2.OptionsMenu")
                local back={id="cancel",label="BACK",cancel=true}
                game.stack:push(setmetatable({
                    game=game,options=game.stack:top().options,rows={view,cathode},view={view,cathode,back},
                    index=1,scroll=0,sub=true,
                },menu))
            end}
            return rows
        end
    end
    rows[#rows+1]=cathode
    return rows
end

-- Let the native Options screen own navigation, the option count and Back.
local function registerGroup(Rows)
    for _,group in ipairs(Rows.GROUPS) do
        if group.id==groupId then return group end
    end
    local group={id=groupId,label="PAPERMON"}
    Rows.GROUPS[#Rows.GROUPS+1]=group
    Rows.ORDER[#Rows.ORDER+1]=groupId
    return group
end

mod.hooks:wrap("ui.options.rows",function(nextRows,game)
    local rows=nextRows()
    local cathode=takePipeline(rows,"papermon:cathode","CATHODE")
    local key=gen2 and "text" or "value"
    local label=cathode[key]
    if label then
        cathode[key]=function(...)
            if active() and Pipelines.level("papermon:cathode")==1 and not cathodeAvailable() then
                return cathodeFailed and "FAILED" or "N/A"
            end
            return label(...)
        end
    end
    if gen2 then return crystalOptions(rows,cathode) end
    local Rows=require("src.ui.game3.option_rows")
    local group=registerGroup(Rows)
    local view=takePipeline(rows,"papermon:hd","DISPLAY MODE")
    view.label="DISPLAY MODE"
    group.members={view.id,cathode.id}
    rows[#rows+1]=view
    rows[#rows+1]=cathode

    -- Use the same schema and setter as the in-game mod manager. The Options
    -- screen writes game.options after a successful step.
    local schemas=game and game.mods and game.mods.optionSchemas
    if not schemas then return rows end
    local manager=require("src.mods.ManagerState").new({mods=game.mods,save={options=game.options}})
    local function addToggles(addon)
        if not schemas[addon] then return end
        for _,option in ipairs(schemas[addon]) do
            if option.type=="toggle" then
                local id=addon..":"..option.key
                group.members[#group.members+1]=id
                rows[#rows+1]={
                    id=id,label=option.label,
                    value=function() return manager:optionValue(addon,option) and "ON" or "OFF" end,
                    step=function()
                        return manager:setOption(addon,option.key,not manager:optionValue(addon,option))~=false
                    end,
                }
            end
        end
    end
    addToggles("papermon")
    if mod.find and mod.find("papermon_battles") then addToggles("papermon_battles") end
    return rows
end)

if not gen2 then
    -- frameZones runs after the UI pass and before the host blits both layers.
    mod.hooks:wrap("render.zones",function(nextZones)
        if imports.fieldfx then imports.fieldfx.finishUI() end
        return nextZones()
    end)
end

mod.hooks:wrap("render.hud", function(nextHud, _, view)
    nextHud()
    local level = Pipelines.level("papermon:hd")
    if lastLevel == nil then
        lastLevel = level
    elseif level ~= lastLevel then
        lastLevel = level
        toastText = "PAPERMON: " .. (levels[(level or 0) + 1] or tostring(level))
        toastUntil = love.timer.getTime() + 1.8
    end
    if not toastUntil then return end
    local remaining = toastUntil - love.timer.getTime()
    if remaining <= 0 then toastUntil = nil; return end
    local G = love.graphics
    local alpha = math.min(1, remaining / 0.4)
    local font = G.getFont()
    local tw = font:getWidth(toastText)
    local th = font:getHeight()
    local pw, ph = tw + 24, th + 12
    local x = math.floor((view.width - pw) * 0.5)
    local y = math.max(12, math.floor(view.height * 0.03))
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(0.08, 0.10, 0.14, 0.84 * alpha)
    G.rectangle("fill", x, y, pw, ph, 6, 6)
    G.setColor(0.88, 0.92, 0.98, 0.25 * alpha)
    G.rectangle("line", x, y, pw, ph, 6, 6)
    G.setColor(0.96, 0.98, 1.0, alpha)
    G.print(toastText, x + 12, y + 6)
    G.pop()
end, -90)
