-- Fight single battles inside a 3D scene. The host runs the battle and still
-- draws every sprite and effect itself. For one frame at a time its drawing
-- is sorted into see-through layers, which compose() then stands in a scene.
-- Doubles, the Safari Zone, ghosts, Old Man and Poké Dude tutorials and link battles stay native.
local mod,module=...
local G=love.graphics
local Ui=require("src.core.game3.battle.ui")
local Anim=require("src.core.game3.battle.anim")
local AnimPal=require("src.core.game3.battle.anim_pal")
local Bg=require("src.core.game3.battle.bg")
local BallOpen=require("src.core.game3.battle.ball_open")
local Streaks=require("src.core.game3.battle.level_up_streaks")
local Chrome=require("src.ui.game3.battle_chrome")
local okWin,Window=pcall(require,"src.ui.game3.window")
if not okWin or type(Window)~="table" then Window=nil end
local okFont,GameFont=pcall(require,"src.ui.game3.frlg_font")
if not okFont or type(GameFont)~="table" then GameFont=nil end
local Message=require("src.ui.game3.message")
local Stack=require("src.ui.game3.stack")
local World=require("src.core.game3.map")
local SafeArea=require("src.core.SafeArea")
local FaithfulRes=require("src.core.FaithfulRes")
local Arena=module("arena")
local composeFrame=module("compose")
local Animated=module("animated")
local BlackWhite=module("blackwhite")
local Pics=require("src.core.game3.battle.pic_coords")
local Cards=module("battlecards")
local Size=module("battlesize")
local daylight=module("daylight")
local Battle={}
local min,max,floor=math.min,math.max,math.floor

-- Layers hold the 240x160 picture and a margin, because sprites wait and
-- slide in from beyond its sides. A mod that replaces the game's sprites may
-- draw a tall Pokémon up to 96 pixels above its 64 pixel box, and the game
-- lifts a floating one 16 more, so there is more room above than below.
local mx,my,below=160,112,40
local lw,lh=240+2*mx,160+my+below
local bare={240,160,0,0}
-- Where the feet of each side stand: row and column of the native picture,
-- then the place and scale in the 1280x720 scene. The scales suit a trainer
-- or a doll. A Pokémon gets its own from its height in the Pokédex.
local rivalSpot={u=176,v=72,x=925,y=430,k=3.1}
local dollSpot={u=72,v=112,x=455,y=622,k=3.6}
local foeSpot={u=176,v=72,x=925,y=430,k=3.1}
local ownSpot={u=72,v=112,x=455,y=622,k=3.6}
-- Sharper sprites have their feet lower in the layer, to leave more room above.
local footing=112
-- FireRed cuts its own back sprites off at the waist, so the lower edge of
-- the window has to hide the cut.
local cropSpot={u=72,v=112,x=440,y=720,k=4.6}
local throwSpot={u=72,v=112,x=165,y=720,k=4.6}
local closeUp={w=64,h=63}
local textScale=2.2

local layers,wash,swatch,primary,sceneShader,layerShader,spriteShader,shadowShader,unit
local shadows={}
local dirty,dirtyBox={},{}
local saved,savedCount={},0
local pending,target,used,shake,speaking
local targetPool,usedPool,shakePool,posePool={},{},{0,0},{}
local pushed,band,direct=false,0,false
local stockFn,stockOk
local function isHostParticles(fn)
    if fn==stockFn then return stockOk end
    stockFn=fn
    if type(fn)~="function" or not (debug and debug.getinfo) then
        stockOk=false
        return false
    end
    local info=debug.getinfo(fn,"S")
    local src=info and info.source or ""
    stockOk=src:gsub("\\","/"):find("core/game3/battle/anim%.lua$")~=nil
    return stockOk
end
local function vmHasBackdrop(vm)
    if not vm then return false end
    local fade=vm._bgFade
    return (vm._animBgId or -1)>=0 or fade and (fade.y or 0)>0
end
local fullSheet={lw,lh,mx,my}
local clearInk={0,0,0,0}
local shadowInk={.03,.03,.09,0}
local scratch={
    span={0,0,0,0},invSheet={0,0},shake={0,0},ownEnd={0,0,0},foeEnd={0,0,0},
    washSpan={0,0,240,112},zeroSpan={0,0,0,0},uiBox={u=240,v=160,x=0,y=0,k=1},
    foeAim={},ownAim={},foeRect={0,0,0,0},ownRect={0,0,0,0},
    baseBack={x=72,y=80},baseFront={x=176,y=40},backPose={body=0,lift=0,half=0},empty={},
}
local uState={}
local function resetUniforms()
    for k in pairs(uState) do uState[k]=nil end
end
local function useShader(sh)
    if uState.shader~=sh then
        G.setShader(sh)
        uState.shader=sh
    end
end
local language=G.getRendererInfo()=="OpenGL ES" and G.getSupported and G.getSupported().glsl3 and "#pragma language glsl3\n" or ""
local function releaseObj(o)
    if o and o.release then o:release() end
end

-- How far a Pokémon has shrunk on its way into a ball or out of it.
local function shrunk(pres) return max(0,min(1,(1-(pres.scale or 1))/.84)) end
-- The game shrinks a Pokémon toward the middle of its picture. This is what it
-- lacks to stay on the ground, which is so many pixels below that middle.
function Battle.drop(pres,middle)
    local scale=pres.scale or 1
    return scale<1 and middle*(1-scale)-(pres.oy or 0) or 0
end
-- The row for the middle of a sharper sprite, counted from the ground. body is
-- the way from there to its feet, and lift how high it floats. FireRed's own
-- picture is smaller, with `half` in place of body, so moves need care:
-- one that squashes or stretches a Pokémon must not push it into the ground,
-- and one that faints has to sink `sinks` times as far. A ball in the air
-- holds the foe it catches at the height `air`.
function Battle.middle(pres,pose)
    local oy,stretch,rest=pres.oy or 0,pres.sy or 1,pose.body+pose.lift
    if stretch~=1 then return min(0,oy+pose.half*(stretch-1))-pose.lift-pose.body*stretch end
    if pose.sinks and oy>0 then oy=oy*pose.sinks end
    if pose.air then return oy-rest+(rest-pose.air)*shrunk(pres) end
    return oy-rest+Battle.drop(pres,rest)
end
local function held()
    local stage=Anim.stage()
    return stage and stage.ball and stage.ball.visible
end

local function swap(owner,key,value)
    savedCount=savedCount+1
    local slot=saved[savedCount]
    if slot then
        slot[1],slot[2],slot[3]=owner,key,rawget(owner,key)
    else
        saved[savedCount]={owner,key,rawget(owner,key)}
    end
    owner[key]=value
end
local function restore()
    for i=savedCount,1,-1 do
        local q=saved[i]
        q[1][q[2]]=q[3]
        q[1],q[2],q[3]=nil,nil,nil
    end
    savedCount=0
end

local function canvas(w,h,filter,grain)
    local c=G.newCanvas(w,h,{dpiscale=grain or 1})
    c:setFilter(filter or "linear",filter or "linear")
    return c
end
local function makePoolMesh()
    local verts,map={},{}
    local segs=48
    local step=2*math.pi/segs
    for i=1,9 do
        local r=.3+i*.08
        local c=#verts+1
        verts[c]={0,0,0,0}
        for s=0,segs-1 do
            local a=s*step
            verts[#verts+1]={math.cos(a)*r,math.sin(a)*r,0,0}
        end
        for s=1,segs do
            local k=#map
            map[k+1],map[k+2],map[k+3]=c,c+s,c+(s<segs and s+1 or 1)
        end
    end
    local m=G.newMesh(verts,"triangles","static")
    m:setVertexMap(map)
    return m
end
local function buildRestMesh(box)
    local rests=box.rests
    if not rests or #rests==0 then return nil end
    local verts,map={},{}
    local segs=24
    local step=2*math.pi/segs
    local sink=box.sink
    for idx=1,#rests do
        local q=rests[idx]
        local cx,cy=q.x,sink-q.gap
        local rad=q.wide*.7+3
        for i=1,4 do
            local rx=rad*i/3
            local ry=rx*.36
            local c=#verts+1
            verts[c]={cx,cy,0,0}
            for s=0,segs-1 do
                local a=s*step
                verts[#verts+1]={cx+math.cos(a)*rx,cy+math.sin(a)*ry,0,0}
            end
            for s=1,segs do
                local k=#map
                map[k+1],map[k+2],map[k+3]=c,c+s,c+(s<segs and s+1 or 1)
            end
        end
    end
    local m=G.newMesh(verts,"triangles","static")
    m:setVertexMap(map)
    return m
end
local warps={}
function Battle.dispose()
    if layers then
        for _,c in pairs(layers) do releaseObj(c) end
        layers=nil
    end
    if wash then
        for _,c in ipairs(wash) do releaseObj(c) end
        wash=nil
    end
    for k,m in pairs(warps) do releaseObj(m);warps[k]=nil end
    releaseObj(shadows.pool);releaseObj(shadows.rest)
    shadows.pool,shadows.rest,shadows.restBox=nil,nil,nil
    releaseObj(swatch);releaseObj(primary);releaseObj(sceneShader);releaseObj(layerShader)
    releaseObj(spriteShader);releaseObj(shadowShader);releaseObj(unit)
    swatch,primary,sceneShader,layerShader,spriteShader,shadowShader,unit=nil,nil,nil,nil,nil,nil,nil
    dirty,dirtyBox={},{}
    resetUniforms()
    Arena.dispose()
    Animated.dispose()
    Cards.dispose()
    local Props=module("arenaprops")
    if Props and Props.dispose then Props.dispose() end
end
-- FAITHFUL RATIO sets a new window mode, which empties every canvas. The host
-- counts these. A venue's floor and shadows are painted only once, so without
-- this they would stay black in the next battle there.
local windowMode=FaithfulRes.modeSerial
local function setup()
    if windowMode~=FaithfulRes.modeSerial then
        windowMode=FaithfulRes.modeSerial
        Battle.dispose()
    end
    if layers then return end
    local code=assert(mod:read("battle.glsl"))
    local set,data
    local ok,err=pcall(function()
        layerShader=G.newShader(language..code)
        sceneShader=G.newShader(language.."#define SCENE\n"..code)
        spriteShader=G.newShader(language.."#define SPRITE\n"..code)
        shadowShader=G.newShader(language.."#define SHADOW\n"..code)
        data=love.image.newImageData(4,1)
        data:setPixel(0,0,0,0,0,1)
        data:setPixel(1,0,1,0,0,1)
        data:setPixel(2,0,0,1,0,1)
        data:setPixel(3,0,0,0,1,1)
        primary=G.newImage(data)
        releaseObj(data);data=nil
        swatch=canvas(4,1,"nearest")
        unit=G.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
        shadows.pool=makePoolMesh()
        set={}
        dirty,dirtyBox={},{}
        for _,name in ipairs({"rival","trainer","back","mid","front","ball","panel"}) do
            set[name]=canvas(lw,lh)
            dirty[name]=true
        end
        for _,name in ipairs({"foe","own"}) do
            set[name]=canvas(lw,lh,nil,Animated.grain)
            dirty[name]=true
        end
        wash={canvas(240,160,"nearest"),canvas(240,160,"nearest"),canvas(240,160,"nearest")}
        layers=set
        resetUniforms()
    end)
    releaseObj(data)
    if not ok then
        if set then for _,c in pairs(set) do releaseObj(c) end end
        Battle.dispose()
        error(err,0)
    end
end

-- Which scene a battle belongs in. The place wins over the ground, except on
-- water, where the ground says what everyone floats on.
local places={
    {"PEWTER_CITY_GYM","gym.rock"},{"CERULEAN_CITY_GYM","gym.water"},{"VERMILION_CITY_GYM","gym.electric"},
    {"CELADON_CITY_GYM","gym.grass"},{"FUCHSIA_CITY_GYM","gym.poison"},{"SAFFRON_CITY_GYM","gym.psychic"},
    {"CINNABAR_ISLAND_GYM","gym.fire"},{"VIRIDIAN_CITY_GYM","gym.ground"},{"SAFFRON_CITY_DOJO","dojo"},
    {"LORELEIS_ROOM","league.ice"},{"BRUNOS_ROOM","league.rock"},{"AGATHAS_ROOM","league.ghost"},
    {"LANCES_ROOM","league.dragon"},{"CHAMPIONS_ROOM","league.champion"},
    {"POKEMON_TOWER","tower"},{"SILPH_CO","office"},{"ROCKET","works"},{"POWER_PLANT","works"},
    {"VIRIDIAN_FOREST","forest"},{"BERRY_FOREST","forest"},{"PATTERN_BUSH","forest"},
    {"MT_EMBER_EXTERIOR","volcano"},{"MT_EMBER_SUMMIT$","volcano"},{"SEVAULT_CANYON","mountain"},
}
local grounds={[0]="route","tallgrass","beach",nil,"sea","pond","mountain","cave","indoors","route",nil,"gym","gym","indoors","indoors",
    "league.ice","league.rock","league.ghost","league.dragon","league.champion"}
local venueMap,venueTerrain,venueResult
function Battle.venue(map,terrain)
    if map==venueMap and terrain==venueTerrain and venueMap~=nil then return venueResult end
    venueMap,venueTerrain=map,terrain
    local key=tostring(map or "")
    local ground=grounds[tonumber(terrain) or 8]
    if not ground then venueResult=nil;return end
    local water=ground=="sea" or ground=="pond"
    if (ground=="cave" or water) and (key:find("SEAFOAM_ISLANDS") or key:find("ICEFALL_CAVE")) then
        venueResult=water and "icecavepool" or "icecave"
        return venueResult
    end
    if water then
        for _,name in ipairs({"SEAFOAM","CAVE","ROCK_TUNNEL","VICTORY_ROAD","MT_MOON","MT_EMBER_","DOTTED_HOLE"}) do
            if key:find(name) then venueResult="cavepool";return venueResult end
        end
        venueResult=ground
        return venueResult
    end
    for _,q in ipairs(places) do
        if key:find(q[1]) then venueResult=q[2];return venueResult end
    end
    venueResult=ground
    return venueResult
end

-- A menu that fills the screen keeps the game's own layout, unless Kanto Gear
-- shows it on its companion display. These go there along with the bottom
-- panel. Any other screen stays, even while Gear shows its messages.
local movable={bag=true,berry_pouch=true,party=true,summary=true}
local screensLoaded
local sBag,sBerry,sParty,sSummary,sDex,sHelp
local function loadScreen(name)
    local ok,screen=pcall(require,"src.ui.game3."..name)
    return ok and type(screen)=="table" and screen.isOpen and screen or nil
end
local function covered()
    local full=Stack.fullscreen and Stack.fullscreen()
    local open=full
    if not screensLoaded then
        -- The bag never reports itself as full screen during a battle.
        sBag=loadScreen("bag_menu")
        sBerry=loadScreen("berry_pouch")
        sParty=loadScreen("party_menu")
        sSummary=loadScreen("summary_menu")
        sDex=loadScreen("pokedex")
        sHelp=loadScreen("help_system")
        screensLoaded=true
    end
    if sDex and sDex.isOpen() then return true end
    if sHelp and sHelp.isOpen() then return true end
    if sBag and sBag.isOpen() then open=true end
    if sBerry and sBerry.isOpen() then open=true end
    if sParty and sParty.isOpen() then open=true end
    if sSummary and sSummary.isOpen() then open=true end
    if not open then return false end
    if not Ui.bottomUIVisible or Ui.bottomUIVisible()~=false then return true end
    local order=full and Stack.drawOrder() or scratch.empty
    for i=1,#order do
        local layer=order[i]
        if layer.fullscreen and not movable[layer.id] then return true end
    end
    return false
end

local function aim(to) G.setCanvas(to) end

-- Changing canvases flushes the host's batches. Count submissions across
-- that boundary so an empty layer costs no full-screen pass. Always run
-- the host draw calls, including effects from other mods.
local stats={}
local function getDraws()
    local info=G.getStats and G.getStats(stats)
    return info and info.drawcalls
end
local function ballActive(stage)
    if stage and (stage.ball and stage.ball.visible or stage.balls and next(stage.balls)~=nil) then return true end
    if BallOpen._sprites and #BallOpen._sprites>0 then return true end
    if BallOpen._particles and #BallOpen._particles>0 then return true end
    if BallOpen._fade and BallOpen._fade.active then return true end
    return false
end
local function streaksActive()
    return Streaks._task~=nil or (Streaks.busy and Streaks.busy())
end
local function capture(name)
    aim(name and layers[name] or target.canvas)
    local draws=getDraws()
    if target.layer then
        local drew=not draws or draws==0 or draws~=target.draws
        used[target.layer]=drew
        if drew then dirty[target.layer]=true end
    elseif target.uiActive then
        if not draws or draws~=target.uiDraws then target.uiDirty=true end
        target.uiActive=false
    end
    target.layer,target.draws=name,draws
    if name then
        if dirty[name] then
            local box=dirtyBox[name]
            if box and G.setScissor then
                local sx=max(0,floor(box[1]+mx-2))
                local sy=max(0,floor(box[2]+my-2))
                local ex=min(lw,math.ceil(box[3]+mx+2))
                local ey=min(lh,math.ceil(box[4]+my+2))
                G.setScissor(sx,sy,max(0,ex-sx),max(0,ey-sy))
                G.clear(0,0,0,0)
                G.setScissor()
            else
                G.clear(0,0,0,0)
            end
            dirty[name]=false
        end
        dirtyBox[name]=nil
    else
        target.uiActive=true
        target.uiDraws=draws
    end
end

local function sample()
    -- Record what the current colour and shader do to a flat picture, and
    -- how far an earthquake has moved it.
    local x,y=G.transformPoint(0,0)
    shakePool[1],shakePool[2]=x-target.x,y-target.y
    shake=shakePool
    local r,g,b,a=1,1,1,1
    if G.getColor then r,g,b,a=G.getColor() end
    local identity=(not G.getShader or G.getShader()==nil) and r==1 and g==1 and b==1 and a==1
        and shake[1]==0 and shake[2]==0
    target.identity=identity
    if not identity then
        local to=G.getCanvas()
        local blend,alpha=G.getBlendMode()
        G.push()
        G.origin()
        aim(swatch)
        G.setBlendMode("replace","premultiplied")
        G.draw(primary)
        aim(to)
        G.setBlendMode(blend,alpha)
        G.pop()
    end
    -- The host fills its picture with dark blue first. That would hide the
    -- scene, and only text and menus may stay in this picture.
    G.clear(0,0,0,0)
    target.uiDirty=false
    target.uiActive=true
    target.uiDraws=getDraws()
    return true
end

local function begin(original)
    return function(...)
        target.canvas=G.getCanvas()
        -- The other trainer is drawn before any effect, their Pokémon after.
        local stage=Anim.stage()
        local rival=stage and stage.trainer and stage.trainer.enemy
        if rival and rival.visible then capture("rival") end
        G.push()
        G.translate(mx,my)
        target.open=true
        return original(...)
    end
end

-- Pictures which fill the whole screen go to a layer that covers the window.
local function fill(draw)
    local to=G.getCanvas()
    aim(wash[band])
    if not used[band] then G.clear(0,0,0,0);used[band]=true end
    G.push()
    G.translate(-mx,-my)
    direct=true
    local result=draw()
    direct=false
    G.pop()
    aim(to)
    return result
end

local vmFillRef
local function drawVmBg() vmFillRef:draw(0,-1) end
local function drawParticles(original)
    return function(lo,hi)
        if not target.open then return original(lo,hi) end
        if pushed then G.pop();pushed=false end
        band=lo<=0 and 1 or lo<200 and 2 or 3
        local vm=Anim._vm
        local hasBg=vmHasBackdrop(vm)
        local stage=Anim.stage()
        if (vm and vm.active) or hasBg or not isHostParticles(original) then
            capture(band==1 and "back" or band==2 and "mid" or "front")
            if band==1 and hasBg then
                -- Bands with nothing in them still paint the move's backdrop.
                local fade=vm._bgFade
                vmFillRef=vm
                fill(drawVmBg)
                vmFillRef=nil
                local id=vm._animBgId
                vm._animBgId,vm._bgFade=nil,nil
                original(lo,hi)
                vm._animBgId,vm._bgFade=id,fade
            else
                original(lo,hi)
            end
        elseif band==3 then
            if streaksActive() then
                capture("front")
            elseif ballActive(stage) then
                capture("ball")
            else
                capture(nil)
            end
        end
        if band==1 then
            capture("foe")
        elseif band==2 then
            local trainer=stage and stage.trainer and stage.trainer.player
            local mine=Anim.present("player")
            if trainer and trainer.visible or mine and mine.substitute then
                capture("trainer")
            elseif pending and not pending.safari then
                capture("own")
            else
                capture(nil)
            end
        end
    end
end

-- Measure the first visible frame so a flapping wing never changes the scale.
-- Two foes of the same species can have different art, and Transform can
-- change the personality used to pick a picture without changing the foe.
-- Each side keeps its own. Another mod may draw a new frame into a picture it
-- drew before, so the picture is measured again rather than looked up.
local sized={}
local function measure(side,image,sp,form,shiny,pid,mon)
    local s=sized[side]
    if s and s.mon==mon and s.sp==sp and s.form==form and s.shiny==shiny and s.pid==pid then
        return s.box
    end
    -- An error here would pass through the host's own drawing, which then gives
    -- up its layered picture until the game restarts.
    local ok,box=pcall(Size.measure,image,true)
    if not ok then
        print("[papermon_battles] Sprite size: "..tostring(box))
        box=false
    end
    sized[side]=box~=nil and {mon=mon,sp=sp,form=form,shiny=shiny,pid=pid,box=box}
    return box
end

-- The part of its layer that an upright sprite can reach, `half` pixels to each
-- side of its middle, so that the other passes can skip the rest. Returns nil,
-- which stands for the whole layer, when the game turns the sprite, shifts its
-- rows or shakes the picture.
local function extent(rect,cx,cy,half,pres)
    if (pres.rotation or 0)~=0 or type(pres.hShift)=="table" or not shake or shake[1]~=0 or shake[2]~=0 then return end
    local scale=pres.scale or 1
    local wide=half*math.abs(scale*(pres.sx or 1))+12
    local tall=half*math.abs(scale*(pres.sy or 1))+12
    rect[1],rect[2]=max(-mx,cx-wide),max(-my,cy-tall)
    rect[3],rect[4]=min(lw-mx,cx+wide),min(lh-my,cy+tall)
    return rect
end
-- A sharper sprite stands in the middle of the lower edge of its 128 pixels.
-- The game's coarse blocks can spread it over all of them.
local function animatedBounds(rect,cx,cy,sprite,pres)
    rect=extent(rect,cx,cy,64,pres)
    if rect and sprite.spanW and (pres.sx or 1)==1 and (pres.sy or 1)==1 and (pres.scale or 1)==1
            and (tonumber(pres.mosaic) or 0)==0 then
        local pad=Animated.grain>1 and 8 or 4
        rect[1],rect[2]=max(-mx,cx-sprite.spanW-pad),max(-my,cy+64-sprite.spanH*2-pad)
        rect[3],rect[4]=min(lw-mx,cx+sprite.spanW+pad),min(lh-my,cy+64+pad)
    end
    return rect
end

-- The host asks for a sprite just before it draws it. Give it a sharper one,
-- and make room for its full height above the feet.
local function sidePic(original)
    return function(back,ignore,sp,form,shiny,pid,mon)
        local pres=Anim.present(back and "player" or "enemy") or scratch.empty
        local drawing=target.open and not pushed
        if back then
            drawing=drawing and band==2 and (target.layer=="trainer" or target.layer=="own" or target.layer==nil)
            if drawing and target.layer~="own" then capture("own") end
        else
            drawing=drawing and band==1 and target.layer=="foe"
        end
        local sprite=back and target.own or not back and target.foe
        local vm=Anim._vm
        local activeVm=vm and (vm.active or vmHasBackdrop(vm))
        if not sprite then
            local entry=original(back,ignore,sp,form,shiny,pid,mon)
            if target.open and entry and entry.image then
                if not back then target.front=measure("foe",entry.image,sp,form,shiny,pid,mon) end
                -- Another mod's back can show the whole body. It tells where the
                -- feet are, as a row of the picture counted like the game's 32,32.
                -- That one stands on the ground like a sharper sprite.
                if back and type(entry.feet)=="number" then
                    target.whole=measure("own",entry.image,sp,form,shiny,pid,mon) or false
                    target.feet=entry.feet
                elseif back then
                    target.whole=false
                end
                if drawing and not activeVm and type(entry.image)~="number" and entry.image.getDimensions then
                    local base=back and scratch.baseBack or scratch.baseFront
                    -- sp tells Unown's letters apart. The game places them all alike.
                    local x,y=Ui.battlerSpriteCenter(back and "player" or "enemy",
                        back and target.ownKind or not back and target.foeKind or sp,base,form,false)
                    local bounce=Ui.bounceOffset("mon",back and 0 or 1) or 0
                    -- The game puts pixel (32,32) of a picture of any size there.
                    -- Any other size gets the whole layer.
                    local iw,ih=entry.image:getDimensions()
                    local rect=iw==64 and ih==64 and (tonumber(pres.monFrame) or 0)==0
                        and extent(back and scratch.ownRect or scratch.foeRect,x+(pres.ox or 0),y+(pres.oy or 0)+bounce,32,pres) or nil
                    if back then target.ownRect,dirtyBox.own=rect,rect else target.foeRect,dirtyBox.foe=rect,rect end
                end
            end
            return entry
        end
        if not drawing then return sprite.copy() end
        local base=back and scratch.baseBack or scratch.baseFront
        local bounce=Ui.bounceOffset("mon",back and 0 or 1) or 0
        local x,y=Ui.battlerSpriteCenter(back and "player" or "enemy",sp,base,form,false)
        local pose
        if back then
            local bp=scratch.backPose
            bp.body,bp.lift,bp.half=64-sprite.box.foot,0,112-y
            pose=bp
        else
            pose=target.pose
            pose.half,pose.air=72-y-pose.lift/1.5,held() and 72-y
        end
        local row=Battle.middle(pres,pose)
        local cx,cy=base.x+(pres.ox or 0),footing+row+bounce
        if not activeVm then
            local rect=animatedBounds(back and scratch.ownRect or scratch.foeRect,cx,cy,sprite,pres)
            if back then target.ownRect,dirtyBox.own=rect,rect else target.foeRect,dirtyBox.foe=rect,rect end
        end
        G.push()
        pushed=true
        G.translate(cx,cy)
        G.scale(2)
        G.translate(-x-(pres.ox or 0),-y-(pres.oy or 0)-bounce)
        return sprite.full
    end
end

-- Balls come last. They fly from the trainer's hand to the ground.
local function balls(original)
    return function(...)
        local result=original(...)
        if target.open and target.layer~="ball" and ballActive(Anim.stage()) then
            capture("ball")
        end
        return result
    end
end

local function finish(original)
    return function(...)
        local result=original(...)
        if target.open then
            if pushed then G.pop();pushed=false end
            G.pop()
            if target.layer~=nil then capture(nil) end
            target.open=false
        end
        return result
    end
end

-- The text box and the menus get their own layer, up to the next call the
-- host makes after them.
local function canSkipCustomPanel()
    return Window and Window.cursorPx and GameFont and GameFont.draw
        and Ui.drawMenuFrames and (not Chrome.layout or Chrome.layout()=="frlg")
end
local function drawPanel(original)
    return function(mode)
        target.panel=mode
        target.canvas=G.getCanvas()
        if target.uiActive then
            local draws=getDraws()
            if not draws or draws~=target.uiDraws then target.uiDirty=true end
            target.uiActive=false
        end
        local custom=mode=="menu" or mode=="moves" and Ui._mode=="moves" and not Ui._swap
        if custom and canSkipCustomPanel() then
            target.skipPanel=true
            return
        end
        aim(layers.panel)
        if custom then
            dirty.panel=true
            G.push()
            G.translate(mx,my)
            return
        elseif dirty.panel then
            G.clear(0,0,0,0)
            dirty.panel=false
        end
        G.push()
        G.translate(mx,my)
        -- Messages get a box in the style of the buttons instead.
        if mode~="none" then
            dirty.panel=true
            return original(mode)
        end
    end
end
local function voiceover(original)
    return function(...)
        if not target.closed then
            target.closed=true
            if target.skipPanel then
                target.skipPanel=false
                target.uiActive=true
                target.uiDraws=getDraws()
            elseif target.panel then
                G.pop()
                aim(target.canvas)
                target.uiActive=true
                target.uiDraws=getDraws()
            end
            local stage=Anim.stage()
            if stage then
                target.stage,target.bars=stage,stage.win0
                stage.win0=nil
            end
        end
        return original(...)
    end
end

local function release()
    if target.stage then target.stage.win0=target.bars end
    target.stage=nil
    restore()
    pushed,direct,band=false,false,0
end

-- What a side looks like now, which Transform changes.
local function species(side,battler)
    local shown=battler and Anim.shownBattler(side,battler)
    if not shown then return end
    local copy,pres=shown.expTransform,Anim.present(side) or scratch.empty
    local like=copy and (pres.transformSpecies or not pres.pendingTransform and copy.species)
    return like or shown.species,shown
end

local unwrap
local seen={}
-- An error leaves the rest of its battle to the original picture. The next
-- battle tries again, unless three in a row have failed.
local current,lost,worked
local failures=0
-- Papermon shares its finished field only while nobody composes the window,
-- so the hook goes with the first frame that has no battle in it.
function Battle.leave()
    if target then release() end
    pending,target,speaking=nil,nil,nil
    sized.own,sized.foe=nil,nil
    seen.kind,seen.mon,seen.box=nil,nil,nil
    seen.ownKind,seen.ownMon,seen.whole,seen.feet=nil,nil,nil,nil
    if unwrap then unwrap();unwrap=nil end
end

function Battle.fail(err)
    lost,worked,failures=true,false,failures+1
    Battle.leave()
    Battle.dispose()
    print("[papermon_battles] Back to the original battles: "..tostring(err))
end

local function drawBgWrap(original)
    return function(...)
        if direct or not target.open then return original(...) end
        local n,args=select("#",...),{...}
        return fill(function() return original(unpack(args,1,n)) end)
    end
end
local function bounceWrap(original)
    return function(part,id)
        if target.open and part=="mon" and id==0 then return 0 end
        return original(part,id)
    end
end
local function skipPanelWrap(original)
    return function(...)
        if target and target.skipPanel then return end
        return original(...)
    end
end
local function noop() end
-- Cache hook wrappers per original function to avoid per-frame closures.
local wrapCache={}
local function cachedWrap(tag,original,make)
    local slot=wrapCache[tag]
    if slot and slot.orig==original then return slot.fn end
    local fn=make(original)
    wrapCache[tag]={orig=original,fn=fn}
    return fn
end

-- The host asks this once, right before it draws a battle. Returns true when
-- the scene takes this frame, and with it the names and HP bars.
function Battle.prepare(st)
    if target then release() end
    pending,target=nil,nil
    if st~=current then
        if worked then failures=0 end
        current,lost,worked=st,false,false
        -- Let go of the sprites that a battle before a change of setting used.
        if not BlackWhite.animated() then Animated.dispose() end
    end
    if lost or failures>=3 or not BlackWhite.scenic(st) or covered() then return end
    local name=Battle.venue(World.current,Bg.terrainId())
    if not name then return end
    setup()
    if not Arena.open(name) then lost=true;return end
    if not unwrap then
        -- Run inside Kanto Gear (-1000) so it still updates its menus and
        -- messages when we finish the frame without calling nextFrame.
        unwrap=mod.hooks:wrap("render.compose",function(nextFrame,renderer,ctx)
            local ok,drawn=pcall(Battle.compose,ctx)
            if ok and drawn then worked=true;return true end
            local result=nextFrame(renderer,ctx)
            if ok then Battle.leave() else Battle.fail(drawn) end
            return result
        end,-1001)
    end
    local x,y=G.transformPoint(0,0)
    targetPool.x,targetPool.y,targetPool.venue,targetPool.frame=x,y,name,Animated.frame()
    targetPool.canvas,targetPool.layer,targetPool.draws,targetPool.open=nil,nil,nil,nil
    targetPool.identity,targetPool.uiDirty,targetPool.uiActive,targetPool.uiDraws=nil,nil,nil,nil
    targetPool.panel,targetPool.skipPanel,targetPool.closed,targetPool.stage,targetPool.bars=nil,nil,nil,nil,nil
    targetPool.own,targetPool.foe,targetPool.pose,targetPool.front,targetPool.whole,targetPool.feet=nil,nil,nil,nil,nil,nil
    targetPool.ownKind,targetPool.foeKind,targetPool.ownRect,targetPool.foeRect=nil,nil,nil,nil
    target=targetPool
    usedPool[1],usedPool[2],usedPool[3],usedPool[4]=nil,nil,nil,nil
    usedPool.rival,usedPool.trainer,usedPool.back,usedPool.mid=nil,nil,nil,nil
    usedPool.front,usedPool.ball,usedPool.panel,usedPool.foe,usedPool.own=nil,nil,nil,nil,nil
    used=usedPool
    pending=st
    local animated=BlackWhite.animated()
    local kind,shown=species("player",st.player)
    target.ownKind=kind
    target.own=animated and shown and Animated.own.update(shown,kind,target.frame) and Animated.own or nil
    kind,shown=species("enemy",st.enemy)
    target.foeKind=kind
    if animated and shown and (tonumber(Anim.present("enemy").monFrame) or 0)==0 and Animated.foe.update(shown,kind,target.frame) then
        local box=Animated.foe.box
        local lift=1.5*(Pics.elev[tonumber(kind) or 0] or 0)
        local fallen=Anim.displayHpRatio("enemy",shown)<=0
        posePool.body,posePool.lift,posePool.sinks=64-box.foot,lift,fallen and max(1,(box.h+lift+4)/64) or nil
        posePool.half,posePool.air=nil,nil
        target.foe,target.pose=Animated.foe,posePool
    end
    swap(Bg,"draw",sample)
    swap(Anim,"beginParticleFrame",cachedWrap("begin",Anim.beginParticleFrame,begin))
    swap(Anim,"drawParticles",cachedWrap("particles",Anim.drawParticles,drawParticles))
    swap(AnimPal,"drawBg",cachedWrap("drawBg",AnimPal.drawBg,drawBgWrap))
    swap(Streaks,"draw",cachedWrap("balls",Streaks.draw,balls))
    swap(BallOpen,"draw",cachedWrap("finish",BallOpen.draw,finish))
    -- At scene scale the menu's one-pixel steps look like jumps. The game
    -- adds them before sidePic, separately from the offsets for moves.
    swap(Ui,"bounceOffset",cachedWrap("bounce",Ui.bounceOffset,bounceWrap))
    swap(Ui,"sidePic",cachedWrap("sidePic",Ui.sidePic,sidePic))
    swap(Ui,"voiceoverDim",cachedWrap("voiceover",Ui.voiceoverDim,voiceover))
    swap(Chrome,"drawPanel",cachedWrap("panel",Chrome.drawPanel,drawPanel))
    swap(Chrome,"drawEntry",noop)
    swap(Chrome,"drawPartyBar",noop)
    if canSkipCustomPanel() then
        swap(Ui,"drawMenuFrames",cachedWrap("menuFrames",Ui.drawMenuFrames,skipPanelWrap))
        swap(Window,"cursorPx",cachedWrap("cursorPx",Window.cursorPx,skipPanelWrap))
        swap(GameFont,"draw",cachedWrap("fontDraw",GameFont.draw,skipPanelWrap))
    end
    return true
end

local view={}
local function setLayer(sheet,image,ink,flood,ground)
    sheet=sheet or fullSheet
    if uState.sheet~=sheet then layerShader:send("sheet",sheet);uState.sheet=sheet end
    local grain=image and image:getDPIScale() or 1
    if uState.grain~=grain then layerShader:send("grain",grain);uState.grain=grain end
    ink=ink or clearInk
    if uState.inkR~=ink[1] or uState.inkG~=ink[2] or uState.inkB~=ink[3] or uState.inkA~=ink[4] then
        layerShader:send("ink",ink)
        uState.inkR,uState.inkG,uState.inkB,uState.inkA=ink[1],ink[2],ink[3],ink[4]
    end
    flood=flood or 0
    if uState.flood~=flood then layerShader:send("flood",flood);uState.flood=flood end
    ground=ground or 1000
    if uState.ground~=ground then layerShader:send("ground",ground);uState.ground=ground end
end
local function setZoom(z)
    if uState.zoom~=z then layerShader:send("zoom",z);uState.zoom=z end
end
-- Draw a layer over the view, clamped to valid layer bounds when no screen wash applies.
local function place(image,spot,sheet,flood,ground,bounds)
    sheet=sheet or fullSheet
    local qx,qy,qw,qh=view.x,view.y,view.w,view.h
    local span=scratch.span
    if not flood or flood==0 then
        local u0,v0,u1,v1=-mx,-my,lw-mx,lh-my
        if sheet==bare then u0,v0,u1,v1=0,0,240,160 end
        if bounds then
            if bounds[1]>u0 then u0=bounds[1] end
            if bounds[2]>v0 then v0=bounds[2] end
            if bounds[3]<u1 then u1=bounds[3] end
            if bounds[4]<v1 then v1=bounds[4] end
        end
        if ground and ground<v1 then v1=ground end
        local sx0,sy0=spot.x+(u0-spot.u)*spot.k,spot.y+(v0-spot.v)*spot.k
        local sx1,sy1=spot.x+(u1-spot.u)*spot.k,spot.y+(v1-spot.v)*spot.k
        local rx0,ry0=max(qx,sx0),max(qy,sy0)
        local rx1,ry1=min(qx+qw,sx1),min(qy+qh,sy1)
        if rx1<=rx0 or ry1<=ry0 then return end
        qx,qy,qw,qh=rx0,ry0,rx1-rx0,ry1-ry0
        if spriteShader then
            useShader(spriteShader)
            local grain=image and image:getDPIScale() or 1
            if uState.spSheet~=sheet or uState.spGrain~=grain then
                if uState.spSheet~=sheet then spriteShader:send("sheet",sheet) end
                if uState.spGrain~=grain then spriteShader:send("grain",grain) end
                scratch.invSheet[1],scratch.invSheet[2]=1/(sheet[1]*grain),1/(sheet[2]*grain)
                spriteShader:send("invSheet",scratch.invSheet)
                uState.spSheet,uState.spGrain=sheet,grain
            end
            local wide=max(spot.k*view.scale/grain,1)
            if uState.spWide~=wide then
                spriteShader:send("wide",wide)
                spriteShader:send("rim",.5-.5/wide)
                uState.spWide=wide
            end
            local gnd=ground or 1000
            if uState.spGround~=gnd then spriteShader:send("ground",gnd);uState.spGround=gnd end
            span[1]=spot.u+(qx-spot.x)/spot.k
            span[2]=spot.v+(qy-spot.y)/spot.k
            span[3]=qw/spot.k
            span[4]=qh/spot.k
            spriteShader:send("span",span)
            unit:setTexture(image)
            G.draw(unit,qx,qy,0,qw,qh)
            return
        end
    end
    useShader(layerShader)
    setLayer(sheet,image,nil,flood,ground)
    setZoom(spot.k*view.scale)
    span[1]=spot.u+(qx-spot.x)/spot.k
    span[2]=spot.v+(qy-spot.y)/spot.k
    span[3]=qw/spot.k
    span[4]=qh/spot.k
    layerShader:send("span",span)
    unit:setTexture(image)
    G.draw(unit,qx,qy,0,qw,qh)
end
-- A sprite's shadow: its own outline, laid on the ground away from the sun.
local slant=love.math.newTransform()
local function shadow(image,spot,strength,ground,bounds)
    local flat,lean=.15,.42
    local u0,v0,u1,v1=-mx,-my,lw-mx,lh-my
    if bounds then u0,v0,u1,v1=bounds[1],bounds[2],bounds[3],bounds[4] end
    if ground and ground<v1 then v1=ground end
    if u1<=u0 or v1<=v0 then return end
    G.push()
    slant:setMatrix(1,-lean,0,lean*spot.y,0,flat,0,(1-flat)*spot.y,0,0,1,0,0,0,0,1)
    G.applyTransform(slant)
    local grain=image and image:getDPIScale() or 1
    shadowInk[4]=strength
    local span=scratch.span
    span[1],span[2],span[3],span[4]=u0,v0,u1-u0,v1-v0
    if shadowShader and grain>=1 then
        useShader(shadowShader)
        if uState.shSheet~=fullSheet then shadowShader:send("sheet",fullSheet);uState.shSheet=fullSheet end
        if uState.shInkA~=strength then shadowShader:send("ink",shadowInk);uState.shInkA=strength end
        local gnd=ground or 1000
        if uState.shGround~=gnd then shadowShader:send("ground",gnd);uState.shGround=gnd end
        shadowShader:send("span",span)
    else
        useShader(layerShader)
        setLayer(nil,image,shadowInk,0,ground)
        setZoom(1)
        layerShader:send("span",span)
    end
    unit:setTexture(image)
    G.draw(unit,spot.x+(u0-spot.u)*spot.k,spot.y+(v0-spot.v)*spot.k,0,(u1-u0)*spot.k,(v1-v0)*spot.k)
    G.pop()
end
local function pool(x,y,r)
    useShader(nil)
    G.setBlendMode("alpha")
    G.setColor(.02,.02,.07,.075)
    G.draw(shadows.pool,x,y,0,r,r*.2)
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
end

local function stand(name,spot,pres,wide,tall,ground,box,bounds)
    local x=spot.x+(pres.ox or 0)*spot.k
    -- What has sunk into the ground no longer darkens it.
    local left=ground and max(0,1-(pres.oy or 0)/tall) or 1
    pool(x,spot.y-3,wide*(pres.scale or 1)*left)
    if used[name] then shadow(layers[name],spot,.34,ground,bounds) end
    if not box or (pres.scale or 1)<1 then return end
    if not box.rests or #box.rests==0 then return end
    if shadows.restBox~=box then
        releaseObj(shadows.rest)
        shadows.rest=buildRestMesh(box)
        shadows.restBox=box
    end
    if not shadows.rest then return end
    -- Darken the ground right below everything that rests on it.
    useShader(nil)
    G.setBlendMode("alpha")
    G.setColor(.02,.02,.07,.09*left)
    G.draw(shadows.rest,x,spot.y,0,spot.k,spot.k)
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
end

-- A ball near the ground darkens it.
local function ballShadow(ball)
    if not ball or not ball.visible then return end
    local spot=ball.side=="enemy" and rivalSpot or dollSpot
    local high=spot.v-8-(ball.y or 0)-(ball.oy or 0)
    if high<32 and math.abs((ball.x or 0)-spot.u)<40 then pool(spot.x+((ball.x or 0)-spot.u)*spot.k,spot.y,11*spot.k*(1-max(0,high)/32)) end
end

-- Effects travel between the two sides, which stand at different scales.
-- This mesh bends the native picture from one to the other on the way.
local function between(name)
    -- Balls keep a mesh of their own, because they ignore the Pokémon's size.
    local slot=name=="ball" and 2 or 1
    if warps[slot] then return warps[slot] end
    local vertices,map={},{}
    local columns,rows=60,40
    local ax,ay,bx,by=72,84,104,-40
    -- The turn from one side to the other is short, so that both keep their
    -- effects whole. A ball in flight would look squashed there.
    local from,span=.26,.48
    if slot==2 then from,span=.02,.9 end
    for j=0,rows do for i=0,columns do
        local u,v=120+(i/columns-.5)*1400,70+(j/rows-.5)*900
        local t=((u-ax)*bx+(v-ay)*by)/(bx*bx+by*by)
        t=max(0,min(1,(t-from)/span))
        if slot==1 then t=t*t*(3-2*t) end
        -- Only the endpoints change as a sprite shrinks or grows. Let the
        -- vertex shader place this point at its fixed fraction of the way.
        vertices[#vertices+1]={t,0,u,v}
        if i<columns and j<rows then
            local a=j*(columns+1)+i+1
            local b=a+columns+1
            for _,n in ipairs({a,a+1,b+1,a,b+1,b}) do map[#map+1]=n end
        end
    end end
    local mesh=G.newMesh(vertices,"triangles","static")
    mesh:setVertexMap(map)
    warps[slot]=mesh
    return mesh
end
-- Where effects meet a sprite: the game aims at a row of its own picture, and
-- the body has that part so many pixels above its feet. Effects keep a useful
-- size on the smallest and largest Pokémon.
local function reach(out,spot,row,rise,low,high)
    local k=max(low,min(high,spot.k))
    out.x,out.y,out.u,out.v,out.k=spot.x,spot.y,spot.u,row+rise*spot.k/k,k
    return out
end
local function effects(n,name,own,foe)
    if used[n] then
        -- Rows below 112 sit under the text box and are often left empty.
        useShader(layerShader)
        setLayer(bare)
        setZoom(1)
        layerShader:send("span",scratch.washSpan)
        unit:setTexture(wash[n])
        G.draw(unit,view.x,view.y,0,view.w,view.h)
    end
    if not used[name] then return end
    useShader(layerShader)
    setLayer(nil,nil,nil,112)
    setZoom(foe.k*view.scale)
    layerShader:send("span",scratch.zeroSpan)
    local oe,fe=scratch.ownEnd,scratch.foeEnd
    local ox1,oy1,ok1=own.x-own.u*own.k,own.y-own.v*own.k,own.k
    if uState.ox1~=ox1 or uState.oy1~=oy1 or uState.ok1~=ok1 then
        oe[1],oe[2],oe[3]=ox1,oy1,ok1
        layerShader:send("ownEnd",oe)
        uState.ox1,uState.oy1,uState.ok1=ox1,oy1,ok1
    end
    local fx1,fy1,fk1=foe.x-foe.u*foe.k,foe.y-foe.v*foe.k,foe.k
    if uState.fx1~=fx1 or uState.fy1~=fy1 or uState.fk1~=fk1 then
        fe[1],fe[2],fe[3]=fx1,fy1,fk1
        layerShader:send("foeEnd",fe)
        uState.fx1,uState.fy1,uState.fk1=fx1,fy1,fk1
    end
    local mesh=between(name)
    mesh:setTexture(layers[name])
    G.draw(mesh)
end

-- On the way into a ball or out of it, a Pokémon meets the ball.
local function approach(spot,to,part)
    spot.x=spot.x+(to.x-spot.x)*part
    spot.y=spot.y+(to.y-spot.y)*part
    spot.k=spot.k+(to.k-spot.k)*part
end
-- The game parks a new doll beside its picture, which is inside this one.
local function parked(spot,doll,pres) return spot==doll and spot.u+(pres.ox or 0)-32>=240 end

-- The game slides the trainer out during the whole throw. They stand further
-- left here, so they stay until the ball has left the hand, then hurry off.
-- Returns how far to move the picture against that slide. The way out is
-- given in the same pixels.
function Battle.lean(ox,out)
    if ox>=0 then return 0 end
    local late=max(0,(-ox-72)/48)
    return -ox*.92-out*late*late
end

-- The message box stays away until both sides have slid into place.
local function spoken(st,stage)
    if speaking==st then return true end
    local box,thrower=stage.healthbox and stage.healthbox.enemy,stage.trainer and stage.trainer.player
    if not (box and box.visible or stage.slideDone and thrower and thrower.visible and (thrower.ox or 0)==0) then return false end
    speaking=st
    return true
end

local function region(ctx)
    -- Portrait screens keep the lower part for the buttons of the player's
    -- choice, so the scene takes a band around the game's own picture.
    if ctx.wh<=ctx.ww*.85 then return 0,0,ctx.ww,ctx.wh end
    local h=min(ctx.wh,ctx.ww*.68)
    local y=max(0,min(ctx.wh-h,ctx.oy+ctx.vph/2-h/2))
    return 0,y,ctx.ww,h
end

local function composeInner(ctx,cathode,frame,st,stage,bars,picture)
    local rx,ry,rw,rh,fit=view.rx,view.ry,view.rw,view.rh,view.fit
    local dx,dy,left,top=view.dx,view.dy,view.left,view.top
    local pw,ph,time=view.pw,view.ph,view.time
    G.origin()
    G.setScissor()
    G.setShader()
    uState.shader=nil
    if rx>0 or ry>0 or rw<ctx.ww or rh<ctx.wh then
        G.setBlendMode("alpha")
        G.clear(.02,.025,.04,1)
        G.setScissor(rx,ry,rw,rh)
    end
    G.setBlendMode("replace","premultiplied")
    G.setColor(1,1,1,1)
    if target.identity then
        G.draw(picture,rx,ry,0,pw/picture:getWidth()/dx,ph/picture:getHeight()/dy)
    else
        useShader(sceneShader)
        if uState.scSwatch~=swatch then sceneShader:send("swatch",swatch);uState.scSwatch=swatch end
        scratch.shake[1],scratch.shake[2]=-shake[1]*3.6*fit/rw,-shake[2]*3.6*fit/rh
        sceneShader:send("shake",scratch.shake)
        G.draw(picture,rx,ry,0,pw/picture:getWidth()/dx,ph/picture:getHeight()/dy)
    end
    if cathode then cathode.behind(frame,ctx) end
    G.setBlendMode("alpha")
    G.translate(rx+left,ry+top)
    G.scale(fit)
    local bottom=view.y+view.h
    throwSpot.y=bottom
    -- The cards grow on an upright phone, where the scene itself is small.
    local hud=ctx.wh>ctx.ww and 1.35 or 1
    -- Keep the cards clear of notches and rounded corners.
    local sx,sy,sw,sh=SafeArea.windowRect()
    local cl=max(view.x,(sx-rx-left)/fit)+12
    local cr=min(view.x+view.w,(sx+sw-rx-left)/fit)-12
    local ct=max(view.y,(sy-ry-top)/fit)+14
    local cb=min(bottom,(sy+sh-ry-top)/fit)-14
    local foe,mine=Anim.present("enemy"),Anim.present("player")
    -- A hit makes the foe blink. Its size has to last through those frames.
    local kind,shown=species("enemy",st.enemy)
    local mon=shown and shown.mon
    if target.front or seen.kind~=kind or seen.mon~=mon then seen.kind,seen.mon,seen.box=kind,mon,target.front end
    -- So does a whole body on the player's side.
    local ownKind,shownOwn=species("player",st.player)
    local ownMon=shownOwn and shownOwn.mon
    if target.whole~=nil or seen.ownKind~=ownKind or seen.ownMon~=ownMon then
        seen.ownKind,seen.ownMon,seen.whole,seen.feet=ownKind,ownMon,target.whole or nil,target.feet
    end
    local whole=not target.own and seen.whole
    local front,back=target.foe and target.foe.box or seen.box,target.own and target.own.box or whole or nil
    foeSpot.k=Size.fit(Size.foe,kind,front) or rivalSpot.k
    -- Its feet go on the ground, unless the game lets it float or fly.
    local floats=(Pics.elev[tonumber(kind) or 0] or 0)>0
    foeSpot.v=(target.foe and footing or 72)-(front and not floats and front.sink*(1-shrunk(foe)) or 0)
    approach(foeSpot,rivalSpot,shrunk(foe))
    -- A ball that catches a foe hangs in the air, and the foe rises to it.
    local _,center=Ui.battlerSpriteCenter("enemy",tonumber(kind),scratch.baseFront,0,false)
    if not target.foe and not held() then foeSpot.v=foeSpot.v-Battle.drop(foe,72-center) end
    ownSpot.k=Size.fit(Size.own,ownKind,back) or dollSpot.k
    -- A close-up fills its frame at any height. Its cut has to stay hidden.
    cropSpot.k=max(3.2,min(6,Size.fit(Size.own,ownKind,closeUp) or throwSpot.k))
    approach(ownSpot,dollSpot,shrunk(mine))
    cropSpot.x,cropSpot.y,cropSpot.v=440,bottom,112
    approach(cropSpot,dollSpot,shrunk(mine))
    local _,y=Ui.battlerSpriteCenter("player",tonumber(ownKind),scratch.baseBack,0,false)
    cropSpot.v=cropSpot.v-Battle.drop(mine,112-y)
    -- A whole body from another mod has its feet where it says, and the game
    -- shrinks it toward the middle of its picture like its own.
    ownSpot.v=whole and y-32+seen.feet-Battle.drop(mine,seen.feet-32) or 112
    local far=foe.substitute and Anim.substituteImage("enemy") and rivalSpot or foeSpot
    local own=mine.substitute and Anim.substituteImage("player") and dollSpot
        or (target.own or whole) and ownSpot or cropSpot
    -- FireRed aims at the middle of its sprites. On the player's side that is
    -- a close-up of the back, so aim at the chest of a full body instead.
    local sharp=far==foeSpot and target.foe
    local middle=far==foeSpot and front and front.h/2 or 26
    local farAim=sharp and reach(scratch.foeAim,far,center,target.pose.lift+middle,2.6,4)
        or reach(scratch.foeAim,far,far.v-middle,middle,2.6,4)
    local ownAim=reach(scratch.ownAim,own,80,own==ownSpot and back and max(32,back.h*.45+22) or 32,3,4.6)
    G.setBlendMode("alpha","premultiplied")
    local flat=used[1]
    effects(1,"back",ownAim,farAim)
    -- A fainting Pokémon sinks out of sight at the ground, not through it.
    local down=foe.visible and Anim.displayHpRatio("enemy",shown)<=0 and (sharp and footing or 72)+3 or nil
    if not flat then
        ballShadow(stage.ball)
        if stage.balls then
            for _,ball in pairs(stage.balls) do if ball~=stage.ball then ballShadow(ball) end end
        end
    end
    local rival=stage.trainer and stage.trainer.enemy
    if rival and rival.visible then
        if not flat then stand("rival",rivalSpot,rival,74,56) end
        if used.rival then place(layers.rival,rivalSpot) end
    end
    local gone=parked(far,rivalSpot,foe)
    if foe.visible and not flat and not gone then
        local wide=far==foeSpot and front and max(30,min(140,front.w*far.k*.42)) or 74
        local tall=(front and front.h or 56)/(target.pose and target.pose.sinks or 1)
        stand("foe",far,foe,wide,tall,down,far==foeSpot and not floats and front,target.foeRect)
    end
    if not gone and used.foe then place(layers.foe,far,nil,0,down,target.foeRect) end
    effects(2,"mid",ownAim,farAim)
    if own~=dollSpot and used.trainer then
        local thrower=stage.trainer and stage.trainer.player
        throwSpot.x=165+Battle.lean(thrower and thrower.ox or 0,78-view.x/throwSpot.k)*throwSpot.k
        place(layers.trainer,throwSpot)
    end
    local fallen=own~=cropSpot and mine.visible and Anim.displayHpRatio("player",shownOwn)<=0 and own.v+2 or nil
    local body=own==dollSpot and "trainer" or "own"
    local bodyRect=body=="own" and target.ownRect or nil
    gone=parked(own,dollSpot,mine)
    if own~=cropSpot and mine.visible and not flat and not gone then
        stand(body,own,mine,own==ownSpot and back and max(44,min(170,back.w*own.k*.3)) or 96,
            back and back.h or 56,fallen,nil,bodyRect)
    end
    -- The text box hides what a stretched sprite would push into the ground.
    -- A wing or a tail may still reach below the feet. A whole body from
    -- another mod is not cut, like the foe's picture.
    local lowest=own~=cropSpot and not (own==ownSpot and whole) and shrunk(mine)==0
        and own.v+3+(own==ownSpot and back and back.foot or 0) or nil
    if not gone and used[body] then place(layers[body],own,nil,0,fallen or lowest,bodyRect) end
    effects(3,"front",ownAim,farAim)
    effects(4,"ball",dollSpot,rivalSpot)
    local overlay=cathode and cathode.sprites(frame)
    if overlay then G.setCanvas(overlay) end

    Cards.begin(fit*dx*hud)
    useShader(nil)
    G.setBlendMode("alpha")
    cl,cr,ct,cb=cl/hud,cr/hud,ct/hud,cb/hud
    G.push()
    G.scale(hud)
    local boxes=stage.healthbox or scratch.empty
    if boxes.player and boxes.player.visible~=false then Cards.card(st,"player",cl,ct,time) end
    if boxes.enemy and boxes.enemy.visible~=false then Cards.card(st,"enemy",cr,ct,time) end
    local team=stage.partyBar or scratch.empty
    Cards.team(team.player,cl,ct+30,true)
    Cards.team(team.enemy,cr,ct+30,false)
    G.pop()
    if bars then
        -- The game opens the picture like a pair of curtains.
        G.setColor(0,0,0)
        G.rectangle("fill",view.x,view.y,view.w,view.h*bars[1]/160)
        local lower=view.h*bars[2]/160
        G.rectangle("fill",view.x,view.y+lower,view.w,view.h-lower)
        G.setColor(1,1,1)
    end
    local custom=target.panel=="menu" or target.panel=="moves" and Ui._mode=="moves" and not Ui._swap
    if custom then
        G.push()
        G.scale(hud)
        if target.panel=="menu" then Cards.commands(cr,cb) else Cards.moves(st,cr,cb) end
        G.pop()
    elseif target.panel=="none" and spoken(st,stage) and not (Message.isOpen() and Message.frameKind()=="voiceover") then
        G.push()
        G.scale(hud)
        Cards.message(cr,cb,240*textScale,48*textScale)
        G.pop()
    end
    -- Oak's dialogue comes with its own frame. The UI layer extends its
    -- dimming across the scene just like other full-screen fades.
    if (target.panel and not custom) or target.uiDirty then
        local uiBox=scratch.uiBox
        uiBox.x,uiBox.y,uiBox.k=cr*hud,cb*hud,textScale*hud
        G.setColor(1,1,1,1)
        G.setBlendMode("alpha","premultiplied")
        if target.panel and not custom then place(layers.panel,uiBox) end
        if target.uiDirty then
            local filter,mag=ctx.uiCanvas:getFilter()
            ctx.uiCanvas:setFilter("linear","linear")
            local uok,uerr=pcall(place,ctx.uiCanvas,uiBox,bare,160)
            ctx.uiCanvas:setFilter(filter,mag)
            if not uok then error(uerr,0) end
        end
    end
    return overlay
end

function Battle.compose(ctx)
    local st=pending
    pending=nil
    if not st or not target then return end
    local draws=getDraws()
    if not draws or draws==0 or (target.uiActive and draws~=target.uiDraws) then
        target.uiDirty=true
    end
    target.uiActive=false
    local stage=Anim.stage() or scratch.empty
    local bars=target.bars
    release()
    if ctx.worldActive or Ui._st~=st or not shake then return end
    local time=target.frame/Animated.fps
    local rx,ry,rw,rh=region(ctx)
    local fit=min(rw/1280,rh/720)
    local dx,dy=ctx.dpiX or 1,ctx.dpiY or 1
    local left,top=(rw-1280*fit)/2,(rh-720*fit)/2
    local pw,ph=floor(rw*dx+.5),floor(rh*dy+.5)
    local picture=Arena.draw(pw,ph,fit*dx,left*dx,top*dy,time,not Arena.indoors() and daylight() or nil)
    if not picture then return end
    view.x,view.y,view.w,view.h,view.scale=-left/fit,-top/fit,rw/fit,rh/fit,fit*dx
    view.rx,view.ry,view.rw,view.rh,view.fit=rx,ry,rw,rh,fit
    view.dx,view.dy,view.left,view.top,view.pw,view.ph,view.time=dx,dy,left,top,pw,ph,time
    -- Some places raise everyone onto stones or a platform.
    foeSpot.y,ownSpot.y=Arena.stand(430),Arena.stand(622)
    rivalSpot.y,dollSpot.y=foeSpot.y,ownSpot.y
    return composeFrame(ctx,composeInner,st,stage,bars,picture)
end
return Battle
