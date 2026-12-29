-- Animated battle sprites need the player's Pokémon Black or White import, but
-- only where the launcher can make one. Everywhere else, and for players who
-- choose them, the game's own sprites do.
local mod=...
local gen2=mod.generation==2
local B={}

-- Mirrors the Gen1Recomp 0.4.20 launcher, by the name love.system.getOS gives.
-- Linux includes handhelds and UWP is Xbox. On iOS, NX (Switch) and PS4 the
-- launcher can't finish this import. Leave out any platform that isn't certain:
-- a wrong entry here would take 3D battles away until a setting is changed.
local importers={Windows=true,["OS X"]=true,Linux=true,Android=true,UWP=true}
function B.canImport(os) return importers[os]==true end

local ready=false
function B.missing()
    return not ready and B.canImport(require("src.core.Platform").detect().os)
        and mod.packs:info("gen5_bw","battle_sprites")==nil
end

-- Some battles keep the game's own picture, with or without the import.
function B.scenic(st)
    if gen2 then
        return st~=nil and st.battle~=nil and not (st.tutorial or st.link or st.battle.linkBattle or st.captureScreen)
    end
    return st~=nil and not (st.double or st.safari or st.facility or st.ghostBattle or st.oldManTutorial
        or st.pokedude or st.link or st.multi)
end

function B.wanted() return mod.options:get("battle_sprites")~="original" end

-- Each battle keeps the sprites it started with. Look again in each new one
-- until the import is there, unless it uses the game's own sprites. Explain
-- once, in the first battle that would have had a scene.
local asked,animated={},true
local started
function B.animated() return animated end
function B.blocks(st)
    if st~=asked then
        asked,animated=st,B.wanted()
        if animated and not ready then ready=not B.missing() end
    end
    if ready or not animated then return false end
    if started==nil and B.scenic(st) then started=love.timer.getTime() end
    return true
end

local seconds=15
local message="3D battles need Pokémon Black or White: import your untrimmed NDS dump under Extra Importers "
    .."in the launcher. Or set BATTLE SPRITES to ORIGINAL in Options. SELECT or tap to close."
local font,fontSize,box
function B.close()
    if started then started=false end
    if font then font:release() end
    font,box=nil,nil
end

local function battleActive()
    if gen2 then
        local stack=asked and asked.game and asked.game.stack
        local top=stack and stack.top and stack:top()
        if top then return top==asked or top.isBattle==true end
        return false
    end
    return require("src.core.game3.battle").isActive()
end

-- The message belongs to its battle and goes when that ends.
local function showing()
    if not started then return false end
    if not ready and animated and started+seconds>love.timer.getTime() and battleActive() then return true end
    B.close()
    return false
end

-- Runs before the game sees a new press. The SELECT that closes the message
-- stops here, as the move list would use it to swap moves.
function B.step(game)
    local input=game and game.input
    if not box or not input or not input.pressQueue or not showing() then return end
    -- The host may also read controllers directly, after this. Do that first.
    if input.pollPads then input:pollPads() end
    local queue,taken=input.pressQueue,false
    for i=#queue,1,-1 do
        if queue[i]=="select" then
            table.remove(queue,i)
            taken=true
        end
    end
    if taken then B.close() end
end

-- Where the host draws a battle, from top to bottom. In a tall window that isn't
-- where render.hud's viewport puts the game, unless the host has fallen back
-- to its simpler drawing.
local function picture(view)
    if gen2 then return view.gameY or 0,view.gameHeight or view.height or 0 end
    if require("src.core.game3.display").planesBroken then return view.gameY,view.gameHeight end
    local rects=require("src.render.Renderer"):frameRects()
    return rects.uoy,rects.uvph
end

function B.draw(view)
    if not showing() then return end
    local G=love.graphics
    local gameY,gameHeight=picture(view)
    local size=math.max(12,math.floor(math.min(gameHeight/26,view.width/40)))
    if not font or fontSize~=size then
        if font then font:release() end
        font,fontSize=G.newFont(size),size
    end
    local width,lines=font:getWrap(message,math.min(view.width-8,size*40)-size)
    local x=math.floor((view.width-width)*.5)
    local height=#lines*font:getHeight()+size*.4
    -- Sit above the picture if there is room, as on a phone held upright.
    -- Otherwise use the gap between the two status panels, rows 45 to 74 of
    -- 160, so that both names and HP bars and the menu stay readable.
    local top=gameY-height-size
    if top<size then top=gameY+gameHeight*59.5/160-height*.5 end
    local y=math.floor(top+size*.2)
    box={x=x-size*.5,y=top,w=width+size,h=height}
    local alpha=math.min(1,(started+seconds-love.timer.getTime())/.4)
    G.push("all")
    G.origin()
    G.setScissor()
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(.08,.10,.14,.92*alpha)
    G.rectangle("fill",box.x,box.y,box.w,box.h,6,6)
    G.setColor(.96,.98,1,alpha)
    G.setFont(font)
    G.printf(message,x,y,width,"center")
    G.pop()
end

function B.pressed(ev)
    if not box or ev.phase~="pressed" or not showing() then return false end
    local x,y=ev.gameX or ev.x,ev.gameY or ev.y
    if not x or not y or x<box.x or y<box.y or x>box.x+box.w or y>box.y+box.h then return false end
    B.close()
    return true
end

return B
