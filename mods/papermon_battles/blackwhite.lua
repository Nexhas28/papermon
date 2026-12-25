-- Battle Scenes needs the player's Pokémon Black or White import, but only
-- where the launcher can make one. Everywhere else the game's sprites do.
local mod=...
local B={}

-- Mirrors the Gen1Recomp 0.4.20 launcher, by the name love.system.getOS gives.
-- Linux includes handhelds and UWP is Xbox. On iOS, NX (Switch) and PS4 the
-- launcher can't finish this import. Leave out any platform that isn't certain:
-- a wrong entry here would take the 3D battles away for good.
local importers={Windows=true,["OS X"]=true,Linux=true,Android=true,UWP=true}
function B.canImport(os) return importers[os]==true end

function B.missing()
    return B.canImport(require("src.core.Platform").detect().os)
        and mod.packs:info("gen5_bw","battle_sprites")==nil
end

-- Look again in each new battle until the import is there, and explain in the
-- first one only.
local asked,ready={},false
local started
function B.blocks(st)
    if not ready and st~=asked then
        asked=st
        ready=not B.missing()
    end
    if ready then return false end
    if started==nil then started=love.timer.getTime() end
    return true
end

local seconds=15
local message="Battle Scenes needs Pokémon Black or White. In the Gen1Recomp launcher, open Extra Importers "
    .."and import your untrimmed NDS dump. Until then, battles stay in 2D.\nSELECT or tap here to close"
local font,fontSize,box
local held=true
function B.close()
    if started then started=false end
    if font then font:release() end
    font,box=nil,nil
end

function B.draw(game,view)
    if not started then return end
    local left=started+seconds-love.timer.getTime()
    local down=game and game.input and game.input:isDown("select") or false
    if left<=0 or ready or down and not held then return B.close() end
    held=down
    local G=love.graphics
    local size=math.max(12,math.floor(math.min(view.height/28,view.width/36)))
    if not font or fontSize~=size then
        if font then font:release() end
        font,fontSize=G.newFont(size),size
    end
    local width,lines=font:getWrap(message,math.min(view.width*.9,size*34)-size*2)
    local x=math.floor((view.width-width)*.5)
    local y=math.max(12,math.floor(view.height*.03))+size
    box={x=x-size,y=y-size*.6,w=width+size*2,h=#lines*font:getHeight()+size*1.2}
    local alpha=math.min(1,left/.4)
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
    if not box or ev.phase~="pressed" then return false end
    local x,y=ev.gameX or ev.x,ev.gameY or ev.y
    if not x or not y or x<box.x or y<box.y or x>box.x+box.w or y>box.y+box.h then return false end
    B.close()
    return true
end

return B
