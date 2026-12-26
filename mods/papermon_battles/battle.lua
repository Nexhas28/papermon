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
local Message=require("src.ui.game3.message")
local Stack=require("src.ui.game3.stack")
local World=require("src.core.game3.map")
local SafeArea=require("src.core.SafeArea")
local FaithfulRes=require("src.core.FaithfulRes")
local Arena=module("arena")
local Animated=module("animated")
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

local layers,wash,swatch,primary,sceneShader,layerShader,unit
local saved={}
local pending,target,used,shake,speaking
local pushed,band,direct=false,0,false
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
    saved[#saved+1]={owner,key,rawget(owner,key)}
    owner[key]=value
end
local function restore()
    for i=#saved,1,-1 do
        local q=saved[i]
        q[1][q[2]]=q[3]
        saved[i]=nil
    end
end

local function canvas(w,h,filter,grain)
    local c=G.newCanvas(w,h,{dpiscale=grain or 1})
    c:setFilter(filter or "linear",filter or "linear")
    return c
end
function Battle.dispose()
    if layers then
        for _,c in pairs(layers) do releaseObj(c) end
        layers=nil
    end
    if wash then
        for _,c in ipairs(wash) do releaseObj(c) end
        wash=nil
    end
    releaseObj(swatch);releaseObj(primary);releaseObj(sceneShader);releaseObj(layerShader);releaseObj(unit)
    swatch,primary,sceneShader,layerShader,unit=nil,nil,nil,nil,nil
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
        data=love.image.newImageData(4,1)
        data:setPixel(0,0,0,0,0,1)
        data:setPixel(1,0,1,0,0,1)
        data:setPixel(2,0,0,1,0,1)
        data:setPixel(3,0,0,0,1,1)
        primary=G.newImage(data)
        releaseObj(data);data=nil
        swatch=canvas(4,1,"nearest")
        unit=G.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
        set={}
        for _,name in ipairs({"rival","trainer","back","mid","front","ball","panel"}) do set[name]=canvas(lw,lh) end
        for _,name in ipairs({"foe","own"}) do set[name]=canvas(lw,lh,nil,Animated.grain) end
        wash={canvas(240,160,"nearest"),canvas(240,160,"nearest"),canvas(240,160,"nearest")}
        layers=set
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
function Battle.venue(map,terrain)
    map=tostring(map or "")
    local ground=grounds[tonumber(terrain) or 8]
    if not ground then return end
    local water=ground=="sea" or ground=="pond"
    if (ground=="cave" or water) and (map:find("SEAFOAM_ISLANDS") or map:find("ICEFALL_CAVE")) then
        return water and "icecavepool" or "icecave"
    end
    if water then
        for _,name in ipairs({"SEAFOAM","CAVE","ROCK_TUNNEL","VICTORY_ROAD","MT_MOON","MT_EMBER_","DOTTED_HOLE"}) do
            if map:find(name) then return "cavepool" end
        end
        return ground
    end
    for _,q in ipairs(places) do if map:find(q[1]) then return q[2] end end
    return ground
end

-- A menu that fills the screen keeps the game's own layout, unless Kanto Gear
-- shows it on its companion display. These go there along with the bottom
-- panel. Any other screen stays, even while Gear shows its messages.
local movable={bag=true,berry_pouch=true,party=true,summary=true}
local screens
local function covered()
    local full=Stack.fullscreen and Stack.fullscreen()
    local open=full
    if not screens then
        -- The bag never reports itself as full screen during a battle.
        screens={}
        for name,id in pairs({bag_menu="bag",berry_pouch="berry_pouch",party_menu="party",summary_menu="summary",
            pokedex="pokedex",help_system="help"}) do
            local ok,screen=pcall(require,"src.ui.game3."..name)
            if ok and type(screen)=="table" and screen.isOpen then screens[id]=screen end
        end
    end
    for id,screen in pairs(screens) do
        if screen.isOpen() then
            if not movable[id] then return true end
            open=true
        end
    end
    if not open then return false end
    if not Ui.bottomUIVisible or Ui.bottomUIVisible()~=false then return true end
    for _,layer in ipairs(full and Stack.drawOrder() or {}) do
        if layer.fullscreen and not movable[layer.id] then return true end
    end
    return false
end

local function aim(to) G.setCanvas(to) end

-- Changing canvases flushes the host's batches. Count submissions across
-- that boundary so an empty layer costs no full-screen pass. Always run
-- the host draw calls, including effects from other mods.
local stats={}
local function capture(name)
    aim(name and layers[name] or target.canvas)
    local info=G.getStats and G.getStats(stats)
    local draws=info and info.drawcalls
    if target.layer then used[target.layer]=not draws or draws==0 or draws~=target.draws end
    target.layer,target.draws=name,draws
    if name then G.clear(0,0,0,0) end
end

local function sample()
    -- Record what the current colour and shader do to a flat picture, and
    -- how far an earthquake has moved it.
    local x,y=G.transformPoint(0,0)
    shake={x-target.x,y-target.y}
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
    -- The host fills its picture with dark blue first. That would hide the
    -- scene, and only text and menus may stay in this picture.
    G.clear(0,0,0,0)
    return true
end

local function begin(original)
    return function(...)
        target.canvas=G.getCanvas()
        -- The other trainer is drawn before any effect, their Pokémon after.
        capture("rival")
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

local function drawParticles(original)
    return function(lo,hi)
        if not target.open then return original(lo,hi) end
        if pushed then G.pop();pushed=false end
        band=lo<=0 and 1 or lo<200 and 2 or 3
        capture(band==1 and "back" or band==2 and "mid" or "front")
        local vm=band==1 and Anim._vm
        local fade=vm and vm._bgFade
        if vm and ((vm._animBgId or -1)>=0 or fade and (fade.y or 0)>0) then
            -- Bands with nothing in them still paint the move's backdrop.
            fill(function() vm:draw(0,-1) end)
            local id=vm._animBgId
            vm._animBgId,vm._bgFade=nil,nil
            original(lo,hi)
            vm._animBgId,vm._bgFade=id,fade
        else
            original(lo,hi)
        end
        if band==1 then capture("foe") elseif band==2 then capture("trainer") end
    end
end

-- Measure the first visible frame so a flapping wing never changes the scale.
-- Two foes of the same species can have different art, and Transform can
-- change the personality used to pick a picture without changing the foe.
local sized
local function measure(image,sp,form,shiny,pid,mon)
    if sized and sized.mon==mon and sized.sp==sp and sized.form==form and sized.shiny==shiny and sized.pid==pid then
        return sized.box
    end
    -- An error here would pass through the host's own drawing, which then gives
    -- up its layered picture until the game restarts.
    local ok,box=pcall(Size.measure,image)
    if not ok then
        print("[papermon_battles] Sprite size: "..tostring(box))
        box=false
    end
    sized=box~=nil and {mon=mon,sp=sp,form=form,shiny=shiny,pid=pid,box=box}
    return box
end

-- The host asks for a sprite just before it draws it. Give it a sharper one,
-- and make room for its full height above the feet.
local function sidePic(original)
    return function(back,ignore,sp,form,shiny,pid,mon)
        local pres=Anim.present(back and "player" or "enemy")
        local drawing=target.open and not pushed
        if back then
            drawing=drawing and band==2 and G.getCanvas()==layers.trainer
            if drawing then capture("own") end
        else
            drawing=drawing and band==1 and G.getCanvas()==layers.foe
        end
        local sprite=back and target.own or not back and target.foe
        if not sprite then
            local entry=original(back,ignore,sp,form,shiny,pid,mon)
            if not back and target.open and entry and entry.image then
                target.front=measure(entry.image,sp,form,shiny,pid,mon)
            end
            return entry
        end
        if not drawing then return sprite.copy() end
        local base=back and {x=72,y=80} or {x=176,y=40}
        local bounce=Ui.bounceOffset("mon",back and 0 or 1) or 0
        local x,y=Ui.battlerSpriteCenter(back and "player" or "enemy",sp,base,form,false)
        local pose=back and {body=64-sprite.box.foot,lift=0,half=112-y} or target.pose
        if not back then pose.half,pose.air=72-y-pose.lift/1.5,held() and 72-y end
        local row=Battle.middle(pres,pose)
        G.push()
        pushed=true
        G.translate(base.x+(pres.ox or 0),footing+row+bounce)
        G.scale(2)
        G.translate(-x-(pres.ox or 0),-y-(pres.oy or 0)-bounce)
        return sprite.full
    end
end

-- Balls come last. They fly from the trainer's hand to the ground.
local function balls(original)
    return function(...)
        local result=original(...)
        if target.open then capture("ball") end
        return result
    end
end

local function finish(original)
    return function(...)
        local result=original(...)
        if target.open then
            if pushed then G.pop();pushed=false end
            G.pop()
            capture(nil)
            target.open=false
        end
        return result
    end
end

-- The text box and the menus get their own layer, up to the next call the
-- host makes after them.
local function drawPanel(original)
    return function(mode)
        target.panel=mode
        target.canvas=G.getCanvas()
        aim(layers.panel)
        G.clear(0,0,0,0)
        G.push()
        G.translate(mx,my)
        -- Messages get a box in the style of the buttons instead.
        if mode~="none" then return original(mode) end
    end
end
local function voiceover(original)
    return function(...)
        if not target.closed then
            target.closed=true
            if target.panel then
                G.pop()
                aim(target.canvas)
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
    local copy,pres=shown.expTransform,Anim.present(side) or {}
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
    pending,target,sized,speaking=nil,nil,nil,nil
    seen.kind,seen.mon,seen.box=nil,nil,nil
    if unwrap then unwrap();unwrap=nil end
end

function Battle.fail(err)
    lost,worked,failures=true,false,failures+1
    Battle.leave()
    Battle.dispose()
    print("[papermon_battles] Back to the original battles: "..tostring(err))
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
        if not module("blackwhite").animated() then Animated.dispose() end
    end
    if lost or failures>=3 or not module("blackwhite").scenic(st) or covered() then return end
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
    target={x=x,y=y,venue=name,frame=Animated.frame()}
    used={}
    pending=st
    local animated=module("blackwhite").animated()
    local kind,shown=species("player",st.player)
    target.own=animated and shown and Animated.own.update(shown,kind,target.frame) and Animated.own or nil
    kind,shown=species("enemy",st.enemy)
    if animated and shown and (tonumber(Anim.present("enemy").monFrame) or 0)==0 and Animated.foe.update(shown,kind,target.frame) then
        local box=Animated.foe.box
        local lift=1.5*(Pics.elev[tonumber(kind) or 0] or 0)
        local fallen=Anim.displayHpRatio("enemy",shown)<=0
        target.foe,target.pose=Animated.foe,{body=64-box.foot,lift=lift,sinks=fallen and max(1,(box.h+lift+4)/64) or nil}
    end
    swap(Bg,"draw",sample)
    swap(Anim,"beginParticleFrame",begin(Anim.beginParticleFrame))
    swap(Anim,"drawParticles",drawParticles(Anim.drawParticles))
    swap(AnimPal,"drawBg",(function(original)
        return function(...)
            if direct or not target.open then return original(...) end
            local n,args=select("#",...),{...}
            return fill(function() return original(unpack(args,1,n)) end)
        end
    end)(AnimPal.drawBg))
    swap(Streaks,"draw",balls(Streaks.draw))
    swap(BallOpen,"draw",finish(BallOpen.draw))
    -- At scene scale the menu's one-pixel steps look like jumps. The game
    -- adds them before sidePic, separately from the offsets for moves.
    local bounceOffset=Ui.bounceOffset
    swap(Ui,"bounceOffset",function(part,id)
        if target.open and part=="mon" and id==0 then return 0 end
        return bounceOffset(part,id)
    end)
    swap(Ui,"sidePic",sidePic(Ui.sidePic))
    swap(Ui,"voiceoverDim",voiceover(Ui.voiceoverDim))
    swap(Chrome,"drawPanel",drawPanel(Chrome.drawPanel))
    swap(Chrome,"drawEntry",function() end)
    swap(Chrome,"drawPartyBar",function() end)
    return true
end

local view={}
local function layer(options,image)
    options=options or {}
    -- The size of the picture and its margin, where it is not a layer's.
    layerShader:send("sheet",options.sheet or {lw,lh,mx,my})
    layerShader:send("grain",image and image:getDPIScale() or 1)
    layerShader:send("ink",options.ink or {0,0,0,0})
    layerShader:send("flood",options.flood or 0)
    layerShader:send("ground",options.ground or 1000)
end
-- Draw a layer over the whole view, so that a flash reaches every corner.
local function place(image,spot,options)
    layer(options,image)
    layerShader:send("zoom",spot.k*view.scale)
    layerShader:send("span",{spot.u+(view.x-spot.x)/spot.k,spot.v+(view.y-spot.y)/spot.k,view.w/spot.k,view.h/spot.k})
    unit:setTexture(image)
    G.draw(unit,view.x,view.y,0,view.w,view.h)
end
-- A sprite's shadow: its own outline, laid on the ground away from the sun.
local slant=love.math.newTransform()
local function shadow(image,spot,strength,ground)
    local flat,lean=.15,.42
    G.push()
    slant:setMatrix(1,-lean,0,lean*spot.y,0,flat,0,(1-flat)*spot.y,0,0,1,0,0,0,0,1)
    G.applyTransform(slant)
    layer({ink={.03,.03,.09,strength},ground=ground},image)
    layerShader:send("zoom",1)
    layerShader:send("span",{-mx,-my,lw,lh})
    unit:setTexture(image)
    G.draw(unit,spot.x+(-mx-spot.u)*spot.k,spot.y+(-my-spot.v)*spot.k,0,lw*spot.k,lh*spot.k)
    G.pop()
end
local function pool(x,y,r)
    G.setShader()
    G.setBlendMode("alpha")
    for i=1,9 do
        G.setColor(.02,.02,.07,.075)
        G.ellipse("fill",x,y,r*(.3+i*.08),r*(.3+i*.08)*.2)
    end
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
    G.setShader(layerShader)
end

local function stand(name,spot,pres,wide,tall,ground,box)
    local x=spot.x+(pres.ox or 0)*spot.k
    -- What has sunk into the ground no longer darkens it.
    local left=ground and max(0,1-(pres.oy or 0)/tall) or 1
    pool(x,spot.y-3,wide*(pres.scale or 1)*left)
    if used[name] then shadow(layers[name],spot,.34,ground) end
    if not box or (pres.scale or 1)<1 then return end
    -- Darken the ground right below everything that rests on it.
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(.02,.02,.07,.09*left)
    for _,q in ipairs(box.rests) do
        local y=spot.y+(box.sink-q.gap)*spot.k
        for i=1,4 do
            local r=(q.wide*.7+3)*spot.k*i/3
            G.ellipse("fill",x+q.x*spot.k,y,r,r*.36)
        end
    end
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
    G.setShader(layerShader)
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
local warps={}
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
local function reach(spot,row,rise,low,high)
    local k=max(low,min(high,spot.k))
    return {x=spot.x,y=spot.y,u=spot.u,v=row+rise*spot.k/k,k=k}
end
local function effects(n,name,own,foe)
    if used[n] then
        -- Rows below 112 sit under the text box and are often left empty.
        layer({sheet=bare})
        layerShader:send("zoom",1)
        layerShader:send("span",{0,0,240,112})
        unit:setTexture(wash[n])
        G.draw(unit,view.x,view.y,0,view.w,view.h)
    end
    if not used[name] then return end
    layer({flood=112})
    layerShader:send("zoom",foe.k*view.scale)
    layerShader:send("span",{0,0,0,0})
    layerShader:send("ownEnd",{own.x-own.u*own.k,own.y-own.v*own.k,own.k})
    layerShader:send("foeEnd",{foe.x-foe.u*foe.k,foe.y-foe.v*foe.k,foe.k})
    local mesh=between(name)
    mesh:setTexture(layers[name])
    G.draw(mesh)
end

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

function Battle.compose(ctx)
    local st=pending
    pending=nil
    if not st or not target then return end
    local stage=Anim.stage() or {}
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
    -- Some places raise everyone onto stones or a platform.
    foeSpot.y,ownSpot.y=Arena.stand(430),Arena.stand(622)
    rivalSpot.y,dollSpot.y=foeSpot.y,ownSpot.y
    G.push("all")
    local ok,err=pcall(function()
        G.origin()
        G.setScissor()
        G.setShader()
        G.setBlendMode("alpha")
        G.clear(.02,.025,.04,1)
        G.setScissor(rx,ry,rw,rh)
        G.setColor(1,1,1,1)
        G.setShader(sceneShader)
        sceneShader:send("swatch",swatch)
        sceneShader:send("shake",{-shake[1]*3.6*fit/rw,-shake[2]*3.6*fit/rh})
        G.draw(picture,rx,ry,0,pw/picture:getWidth()/dx,ph/picture:getHeight()/dy)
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
        local front,back=target.foe and target.foe.box or seen.box,target.own and target.own.box
        foeSpot.k=Size.fit(Size.foe,kind,front) or rivalSpot.k
        -- Its feet go on the ground, unless the game lets it float or fly.
        local floats=(Pics.elev[tonumber(kind) or 0] or 0)>0
        foeSpot.v=(target.foe and footing or 72)-(front and not floats and front.sink*(1-shrunk(foe)) or 0)
        -- On the way into a ball or out of it, a Pokémon meets the ball.
        local function approach(spot,to,part)
            spot.x=spot.x+(to.x-spot.x)*part
            spot.y=spot.y+(to.y-spot.y)*part
            spot.k=spot.k+(to.k-spot.k)*part
        end
        approach(foeSpot,rivalSpot,shrunk(foe))
        -- A ball that catches a foe hangs in the air, and the foe rises to it.
        local _,center=Ui.battlerSpriteCenter("enemy",tonumber(kind),{x=176,y=40},0,false)
        if not target.foe and not held() then foeSpot.v=foeSpot.v-Battle.drop(foe,72-center) end
        local ownKind,shownOwn=species("player",st.player)
        ownSpot.k=Size.fit(Size.own,ownKind,back) or dollSpot.k
        -- A close-up fills its frame at any height. Its cut has to stay hidden.
        cropSpot.k=max(3.2,min(6,Size.fit(Size.own,ownKind,closeUp) or throwSpot.k))
        approach(ownSpot,dollSpot,shrunk(mine))
        cropSpot.x,cropSpot.y,cropSpot.v=440,bottom,112
        approach(cropSpot,dollSpot,shrunk(mine))
        local _,y=Ui.battlerSpriteCenter("player",tonumber(ownKind),{x=72,y=80},0,false)
        cropSpot.v=cropSpot.v-Battle.drop(mine,112-y)
        local far=foe.substitute and Anim.substituteImage("enemy") and rivalSpot or foeSpot
        local own=mine.substitute and Anim.substituteImage("player") and dollSpot or target.own and ownSpot or cropSpot
        -- FireRed aims at the middle of its sprites. On the player's side that is
        -- a close-up of the back, so aim at the chest of a full body instead.
        local sharp=far==foeSpot and target.foe
        local middle=far==foeSpot and front and front.h/2 or 26
        local farAim=sharp and reach(far,center,target.pose.lift+middle,2.6,4) or reach(far,far.v-middle,middle,2.6,4)
        local ownAim=reach(own,80,own==ownSpot and back and max(32,back.h*.45+22) or 32,3,4.6)
        G.setShader(layerShader)
        G.setBlendMode("alpha","premultiplied")
        local flat=used[1]
        effects(1,"back",ownAim,farAim)
        -- A fainting Pokémon sinks out of sight at the ground, not through it.
        local down=foe.visible and Anim.displayHpRatio("enemy",shown)<=0 and (sharp and footing or 72)+3 or nil
        if not flat then
            ballShadow(stage.ball)
            for _,ball in pairs(stage.balls or {}) do if ball~=stage.ball then ballShadow(ball) end end
        end
        local rival=stage.trainer and stage.trainer.enemy
        if rival and rival.visible then
            if not flat then stand("rival",rivalSpot,rival,74,56) end
            if used.rival then place(layers.rival,rivalSpot) end
        end
        -- The game parks a new doll beside its picture, which is inside this one.
        local function parked(spot,doll,pres) return spot==doll and spot.u+(pres.ox or 0)-32>=240 end
        local gone=parked(far,rivalSpot,foe)
        if foe.visible and not flat and not gone then
            local wide=far==foeSpot and front and max(30,min(140,front.w*far.k*.42)) or 74
            local tall=(front and front.h or 56)/(target.pose and target.pose.sinks or 1)
            stand("foe",far,foe,wide,tall,down,far==foeSpot and not floats and front)
        end
        if not gone and used.foe then place(layers.foe,far,{ground=down}) end
        effects(2,"mid",ownAim,farAim)
        if own~=dollSpot and used.trainer then
            local thrower=stage.trainer and stage.trainer.player
            throwSpot.x=165+Battle.lean(thrower and thrower.ox or 0,78-view.x/throwSpot.k)*throwSpot.k
            place(layers.trainer,throwSpot)
        end
        local fallen=own~=cropSpot and mine.visible and Anim.displayHpRatio("player",shownOwn)<=0 and own.v+2 or nil
        local body=own==dollSpot and "trainer" or "own"
        gone=parked(own,dollSpot,mine)
        if own~=cropSpot and mine.visible and not flat and not gone then
            stand(body,own,mine,own==ownSpot and back and max(44,min(170,back.w*own.k*.3)) or 96,back and back.h or 56,fallen)
        end
        -- The text box hides what a stretched sprite would push into the ground.
        -- A wing or a tail may still reach below the feet.
        local lowest=own~=cropSpot and shrunk(mine)==0 and own.v+3+(own==ownSpot and back and back.foot or 0) or nil
        if not gone and used[body] then place(layers[body],own,{ground=fallen or lowest}) end
        effects(3,"front",ownAim,farAim)
        effects(4,"ball",dollSpot,rivalSpot)

        Cards.begin(fit*dx*hud)
        G.setShader()
        G.setBlendMode("alpha")
        cl,cr,ct,cb=cl/hud,cr/hud,ct/hud,cb/hud
        G.push()
        G.scale(hud)
        local boxes=stage.healthbox or {}
        if boxes.player and boxes.player.visible~=false then Cards.card(st,"player",cl,ct,time) end
        if boxes.enemy and boxes.enemy.visible~=false then Cards.card(st,"enemy",cr,ct,time) end
        local team=stage.partyBar or {}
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
        local box={u=240,v=160,x=cr*hud,y=cb*hud,k=textScale*hud}
        G.setColor(1,1,1,1)
        G.setShader(layerShader)
        G.setBlendMode("alpha","premultiplied")
        if target.panel and not custom then place(layers.panel,box) end
        local filter,mag=ctx.uiCanvas:getFilter()
        ctx.uiCanvas:setFilter("linear","linear")
        local uok,uerr=pcall(place,ctx.uiCanvas,box,{sheet=bare,flood=160})
        ctx.uiCanvas:setFilter(filter,mag)
        if not uok then error(uerr,0) end
    end)
    G.pop()
    if not ok then error(err,0) end
    return true
end
return Battle
