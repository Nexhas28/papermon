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
    {key="pokedex_sizes",label="POKÉDEX SIZES",type="toggle",default=true},
})

-- F7 Off in Papermon brings back the original battles too.
local function wanted()
    return Pipelines.level("papermon:hd")>0 and mod.options:get("battle_scenes")~=false
        and love.graphics.isActive() and love.graphics.getCanvasFormats().depth24==true
end

-- Battle scenes need the player's Pokémon Black or White import wherever the
-- launcher can make one. iOS, Switch and PS4 can't, so battles there use the
-- game's own sprites. The launcher imports before the game starts, so look once.
local importable={Windows=true,Linux=true,["OS X"]=true,Android=true,UWP=true}
local missing
local function needsImport()
    if missing==nil then
        missing=importable[require("src.core.Platform").detect().os]==true
            and mod.packs:info("gen5_bw","battle_sprites")==nil
    end
    return missing
end

-- Battles stay in 2D without it. The first one says why, for ten seconds.
local notice="Battle Scenes needs Pokémon Black or White. "
    .."Import your own copy under Extra Importers in the Gen1Recomp launcher. Until then, battles stay in 2D."
local noticeStart,noticeFont,noticeSize
mod.hooks:wrap("render.hud",function(nextHud,game,view)
    nextHud(game,view)
    if not noticeStart then return end
    local left=noticeStart+10-love.timer.getTime()
    if left<=0 then
        if noticeFont then noticeFont:release() end
        noticeStart,noticeFont=false,nil
        return
    end
    local G=love.graphics
    local size=math.max(12,math.floor(math.min(view.height/28,view.width/36)))
    if not noticeFont or noticeSize~=size then
        if noticeFont then noticeFont:release() end
        noticeFont,noticeSize=G.newFont(size),size
    end
    local width,lines=noticeFont:getWrap(notice,math.min(view.width*.9,size*34)-size*2)
    local height=#lines*noticeFont:getHeight()
    local x=math.floor((view.width-width)*.5)
    local y=math.max(12,math.floor(view.height*.03))+size
    local alpha=math.min(1,left/.4)
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(.08,.10,.14,.92*alpha)
    G.rectangle("fill",x-size,y-size*.6,width+size*2,height+size*1.2,6,6)
    G.setColor(.96,.98,1,alpha)
    G.setFont(noticeFont)
    G.printf(notice,x,y,width,"center")
    G.pop()
end,-90)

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
    if needsImport() then
        if noticeStart==nil then noticeStart=love.timer.getTime() end
        return visible
    end
    local ok,claimed=pcall(function() return module("battle").prepare(st) end)
    if ok then return not claimed and visible end
    if imports.battle then
        imports.battle.fail(claimed)
        return visible
    end
    failed=true
    print("[papermon_battles] Back to the original battles: "..tostring(claimed))
    return visible
end,1000)

mod.hooks:wrap("core.quit_to_launcher",function(nextQuit)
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
