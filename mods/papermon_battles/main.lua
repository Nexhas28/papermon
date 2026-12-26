-- Copyright (C) 2026 Nexhas28. Licensed under GPLv3 with a required
-- attribution term under Section 7(b). See LICENSE and ATTRIBUTION.md.
-- This notice covers every file in this folder.
local mod=...
local imports={}
local function module(name)
    local cached=imports[name]
    if cached then return cached end
    local src=assert(mod:read(name..".lua"))
    local exports=assert(load(src,"@papermon_battles/"..name..".lua"))(mod,module)
    imports[name]=exports
    return exports
end
local Pipelines=require("src.render.Pipelines")

mod.options:define({
    {key="battle_scenes",label="BATTLE SCENES",type="toggle",default=true},
    {key="battle_sprites",label="BATTLE SPRITES",type="choice",default="animated",
        choices={{"ANIMATED","animated"},{"ORIGINAL","original"}}},
    {key="pokedex_sizes",label="POKÉDEX SIZES",type="toggle",default=true},
})

-- F7 Off in Papermon brings back the original battles too.
local function wanted()
    return Pipelines.level("papermon:hd")>0 and mod.options:get("battle_scenes")~=false
        and love.graphics.isActive() and love.graphics.getCanvasFormats().depth24==true
end

-- The host asks this right before it draws a battle. A battle scene brings
-- its own names and HP bars. A mod that already hides them shows battles in
-- its own way, so go last and leave those battles to it.
local failed
mod.hooks:wrap("battle.status_hud_visible",function(nextHud,st)
    local visible=nextHud(st)
    if failed or visible==false or not wanted() then
        if imports.battle then imports.battle.leave() end
        return visible
    end
    local ok,claimed=pcall(function()
        return not module("blackwhite").blocks(st) and module("battle").prepare(st)
    end)
    if ok then return not claimed and visible end
    if imports.battle then
        imports.battle.fail(claimed)
        return visible
    end
    failed=true
    print("[papermon_battles] Back to the original battles: "..tostring(claimed))
    return visible
end,1000)

-- Draw the message last, on top of what other mods add to the screen.
mod.hooks:wrap("render.hud",function(nextHud,game,view)
    nextHud(game,view)
    if imports.blackwhite then imports.blackwhite.draw(view) end
end,1000)
mod.hooks:wrap("input.step",function(nextStep,game,dt)
    nextStep(game,dt)
    if imports.blackwhite then imports.blackwhite.step(game) end
end,1000)
mod.hooks:wrap("input.pointer",function(nextPointer,game,ev)
    if imports.blackwhite and imports.blackwhite.pressed(ev) then return true end
    return nextPointer(game,ev)
end,1000)

-- Papermon lists this add-on's on/off settings under Options. Add the choice of
-- sprites below them, and say there when battles wait for the import.
local addon="papermon_battles"
local scenesId,spritesId,hintId=addon..":battle_scenes",addon..":battle_sprites",addon..":use_original"
mod.hooks:wrap("ui.options.rows",function(nextRows,game,...)
    local rows=nextRows(game,...)
    local at,scenes
    for i,row in ipairs(rows) do
        if row.id==scenesId then at,scenes=i,row end
    end
    if not at then return rows end
    local Sprites=module("blackwhite")
    local shown,flip=scenes.value,scenes.step
    local missing
    local function blocked()
        if shown(game)~="ON" or not Sprites.wanted() then return false end
        if missing==nil then missing=Sprites.missing() end
        return missing
    end
    local manager=require("src.mods.ManagerState").new({mods=game.mods,save={options=game.options}})
    local hint
    -- The host builds a page once, when it opens. Keep the hint on the open
    -- page in step with the settings, and the cursor on the row it was on.
    local function refresh()
        local menu=require("src.ui.game3.option_menu")
        local page=menu._pages and menu._pages[#menu._pages]
        local sprites,hinted
        for i,row in ipairs(page and page.rows or {}) do
            if row.id==spritesId then sprites=i elseif row.id==hintId then hinted=i end
        end
        if not sprites or blocked()==(hinted~=nil) then return end
        if hinted then
            table.remove(page.rows,hinted)
            if page.index>=hinted then page.index=page.index-1 end
        else
            table.insert(page.rows,sprites+1,hint)
            if page.index>sprites then page.index=page.index+1 end
        end
        menu.cursor=page.index
    end
    local function choose(value)
        local ok=manager:setOption(addon,"battle_sprites",value)~=false
        refresh()
        return ok
    end
    hint={id=hintId,label="OR USE ORIGINAL SPRITES",step=function() return choose("original") end}
    scenes.value=function(...) return blocked() and "NEEDS IMPORT" or shown(...) end
    scenes.step=function(...)
        local ok=flip(...)
        refresh()
        return ok
    end
    table.insert(rows,at+1,{
        id=spritesId,label="BATTLE SPRITES",
        value=function() return Sprites.wanted() and "ANIMATED" or "ORIGINAL" end,
        step=function() return choose(Sprites.wanted() and "original" or "animated") end,
    })
    if blocked() then table.insert(rows,at+2,hint) end
    for _,group in ipairs(require("src.ui.game3.option_rows").GROUPS) do
        for _,id in ipairs(group.members) do
            if id==scenesId then
                group.members[#group.members+1]=spritesId
                group.members[#group.members+1]=hintId
                break
            end
        end
    end
    return rows
end,1000)

mod.hooks:wrap("core.quit_to_launcher",function(nextQuit)
    if imports.blackwhite then imports.blackwhite.close() end
    if imports.battle then
        imports.battle.leave()
        imports.battle.dispose()
    else
        for _,name in ipairs({"arena","animated","tween","battlecards","arenaprops"}) do
            if imports[name] and imports[name].dispose then imports[name].dispose() end
        end
    end
    return nextQuit()
end)
