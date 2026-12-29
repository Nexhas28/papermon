-- Regression tests for Pokémon Crystal (Gen 2) 3D Battle Scenes.
-- Run from the repository root with luajit tests/crystal_battles.lua.
local function noop() end
local function near(a,b,eps) return math.abs(a-b)<(eps or 1e-5) end

-- 1. Manifest declares Crystal alongside FireRed and LeafGreen.
do
    local f=assert(io.open("mods/papermon_battles/manifest.json","r"))
    local raw=f:read("*a")
    f:close()
    assert(raw:find('"crystal"',1,true),"manifest missing crystal game")
    assert(raw:find('"firered"',1,true) and raw:find('"leafgreen"',1,true),"manifest dropped gen3 games")
end

-- Helper to load papermon_battles modules in a Gen 2 sandbox.
local function makeEnv(opts)
    opts=opts or {}
    local resources={live=0,made=0}
    local function track(obj)
        resources.live,resources.made=resources.live+1,resources.made+1
        obj.release=function(self)
            assert(not self._released,"released twice")
            self._released=true
            resources.live=resources.live-1
        end
        return obj
    end
    local draws=0
    local printed={}
    local shadersSent={}
    local g=setmetatable({
        getRendererInfo=function() return opts.renderer or "OpenGL" end,
        getCanvasFormats=function() return {depth24=true,rgba16f=true} end,
        getSupported=function() return {instancing=true,glsl3=true} end,
        isActive=function() return true end,
        getStats=function(t) t=t or {};t.drawcalls=draws;return t end,
        newCanvas=function(w,h,spec)
            return track({
                getWidth=function() return w end,getHeight=function() return h end,
                getDimensions=function() return w,h end,
                getDPIScale=function() return spec and spec.dpiscale or 1 end,
                setFilter=noop,setMipmapFilter=noop,setWrap=noop,generateMipmaps=noop,
                newImageData=function()
                    return track({
                        getDimensions=function() return w,h end,
                        mapPixel=function(_,fn)
                            for y=8,h-4 do for x=8,w-8 do fn(x,y,1,1,1,1) end end
                        end,
                    })
                end,
            })
        end,
        newImage=function(data)
            local w,h=4,1
            if data and data.getDimensions then w,h=data:getDimensions() end
            return track({
                getWidth=function() return w end,getHeight=function() return h end,
                getDimensions=function() return w,h end,
                setFilter=noop,setWrap=noop,replacePixels=noop,
            })
        end,
        newMesh=function() return track({setVertexMap=noop,setTexture=noop,attachAttribute=noop}) end,
        newQuad=function() return track({setViewport=noop}) end,
        newShader=function()
            return track({
                hasUniform=function() return true end,
                send=function(_,k,v) shadersSent[k]=v end,
            })
        end,
        newFont=function(px)
            return track({
                getWidth=function(_,s) return #tostring(s)*px*.55 end,
                getHeight=function() return px end,
                hasGlyphs=function() return true end,
            })
        end,
        draw=function() draws=draws+1 end,
        drawInstanced=function() draws=draws+1 end,
        print=function(text) printed[#printed+1]=tostring(text);draws=draws+1 end,
        polygon=function() draws=draws+1 end,
        rectangle=function() draws=draws+1 end,
        ellipse=function() draws=draws+1 end,
        circle=function() draws=draws+1 end,
        line=function() draws=draws+1 end,
    },{__index=function() return noop end})
    local image={
        newImageData=function(w,h)
            if type(w)~="number" then w,h=64,64 end
            local pixels={}
            return track({
                getDimensions=function() return w,h end,
                setPixel=function(_,x,y,r,gr,b,a) pixels[x..","..y]={r,gr,b,a} end,
                getPixel=function(_,x,y)
                    local p=pixels[x..","..y]
                    if p then return p[1],p[2],p[3],p[4] end
                    return 1,1,1,1
                end,
                mapPixel=function(_,fn)
                    for y=8,h-4 do for x=8,w-8 do fn(x,y,1,1,1,1) end end
                end,
                _pixels=pixels,
            })
        end,
    }
    local host=opts.host or {}
    local env
    env=setmetatable({
        load=function(src,chunk) return setfenv(assert(loadstring(src,chunk)),env) end,
        love={
            graphics=g,image=image,
            filesystem={newFileData=function() return {release=noop} end},
            timer={getTime=function() return opts.time or 1 end},
            math={newTransform=function() return {setMatrix=noop} end},
            system={getOS=function() return "OS X" end},
        },
        require=function(name)
            if name:find("game3",1,true) then error("Gen 2 loaded Gen 3 module: "..name,2) end
            if host[name]~=nil then return host[name] end
            local tail=name:match("[^.]+$")
            if host[tail]~=nil then return host[tail] end
            return {}
        end,
        print=function(msg) if opts.log then opts.log[#opts.log+1]=msg end end,
    },{__index=_G})
    local options=opts.options or {}
    local hooks={}
    local mod={
        generation=2,
        game=opts.game,
        options={
            define=noop,
            get=function(_,k) return options[k] end,
        },
        hooks={
            wrap=function(_,name,fn,prio)
                hooks[name]=hooks[name] or {}
                local rec={fn=fn,prio=prio or 0}
                hooks[name][#hooks[name]+1]=rec
                return function()
                    for i,v in ipairs(hooks[name]) do
                        if v==rec then table.remove(hooks[name],i);break end
                    end
                end
            end,
        },
        packs=opts.packs,
        read=function(_,name)
            local f=assert(io.open("mods/papermon_battles/"..name,"r"))
            local src=f:read("*a")
            f:close()
            return src
        end,
    }
    local loaded={}
    local function module(name)
        if not loaded[name] then
            loaded[name]=setfenv(assert(loadfile("mods/papermon_battles/"..name..".lua")),env)(mod,module)
        end
        return loaded[name]
    end
    return {env=env,mod=mod,module=module,hooks=hooks,options=options,resources=resources,
        printed=printed,shadersSent=shadersSent,incDraws=function() draws=draws+1 end}
end

-- 2. Johto & Kanto Crystal venues exist in arenas.lua and crystalvenues.lua maps every region cleanly.
do
    local ctx=makeEnv()
    local Venues=ctx.module("arenas")
    local CV=ctx.module("crystalvenues")

    local expected={
        -- All 8 Johto Gyms
        {"VIOLET_GYM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.flying"},
        {"AZALEA_GYM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.bug"},
        {"GOLDENROD_GYM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.normal"},
        {"ECRUTEAK_GYM","INDOOR","TILESET_TOWER",nil,"gym.ghost"},
        {"CIANWOOD_GYM","INDOOR","TILESET_TOWER",nil,"gym.fighting"},
        {"OLIVINE_GYM","INDOOR","TILESET_LIGHTHOUSE",nil,"gym.steel"},
        {"MAHOGANY_GYM","INDOOR","TILESET_ICE_PATH",nil,"gym.ice"},
        {"BLACKTHORN_GYM_1F","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.dragon"},
        {"BLACKTHORN_GYM_2F","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.dragon"},
        -- All 8 Kanto Gyms + Dojo
        {"PEWTER_GYM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"gym.rock"},
        {"CERULEAN_GYM","INDOOR","TILESET_PORT",nil,"gym.water"},
        {"VERMILION_GYM","INDOOR","TILESET_GAME_CORNER",nil,"gym.electric"},
        {"CELADON_GYM","INDOOR","TILESET_TRAIN_STATION",nil,"gym.grass"},
        {"FUCHSIA_GYM","INDOOR","TILESET_LAB",nil,"gym.poison"},
        {"SAFFRON_GYM","INDOOR","TILESET_UNDERGROUND",nil,"gym.psychic"},
        {"SEAFOAM_GYM","INDOOR","TILESET_CAVE",nil,"gym.fire"},
        {"VIRIDIAN_GYM","INDOOR","TILESET_TRAIN_STATION",nil,"gym.ground"},
        {"FIGHTING_DOJO","INDOOR","TILESET_TRAIN_STATION",nil,"dojo"},
        -- Elite Four & Champion
        {"WILLS_ROOM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"league.psychic"},
        {"KOGAS_ROOM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"league.poison"},
        {"BRUNOS_ROOM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"league.rock"},
        {"KARENS_ROOM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"league.dark"},
        {"LANCES_ROOM","INDOOR","TILESET_ELITE_FOUR_ROOM",nil,"league.dragon"},
        {"HALL_OF_FAME","INDOOR","TILESET_CHAMPIONS_ROOM",nil,"league.champion"},
        -- Iconic Landmarks & Bosses
        {"SILVER_CAVE_ROOM_3","CAVE","TILESET_CAVE",nil,"summit"},
        {"TIN_TOWER_ROOF","ROUTE","TILESET_TOWER",nil,"tin_roof"},
        {"BURNED_TOWER_1F","DUNGEON","TILESET_TOWER",nil,"burned_tower"},
        {"BURNED_TOWER_B1F","CAVE","TILESET_CAVE",nil,"cave"},
        {"SPROUT_TOWER_2F","DUNGEON","TILESET_TOWER",nil,"pagoda"},
        {"TIN_TOWER_5F","DUNGEON","TILESET_TOWER",nil,"pagoda"},
        {"DANCE_THEATER","INDOOR","TILESET_TRADITIONAL_HOUSE",nil,"pagoda"},
        {"RUINS_OF_ALPH_INNER_CHAMBER","DUNGEON","TILESET_RUINS_OF_ALPH",nil,"ruins"},
        {"RUINS_OF_ALPH_HO_OH_WORD_ROOM","DUNGEON","TILESET_HO_OH_WORD_ROOM",nil,"ruins"},
        {"RUINS_OF_ALPH_RESEARCH_CENTER","INDOOR","TILESET_FACILITY",nil,"office"},
        {"DRAGON_SHRINE","INDOOR","TILESET_LAB",nil,"league.dragon"},
        {"RADIO_TOWER_3F","INDOOR","TILESET_RADIO_TOWER",nil,"office"},
        {"OLIVINE_LIGHTHOUSE_4F","DUNGEON","TILESET_LIGHTHOUSE",nil,"office"},
        {"GOLDENROD_DEPT_STORE_B1F","DUNGEON","TILESET_UNDERGROUND",nil,"works"},
        {"TEAM_ROCKET_BASE_B2F","DUNGEON","TILESET_FACILITY",nil,"works"},
        {"POWER_PLANT","INDOOR","TILESET_FACILITY",nil,"works"},
        {"BATTLE_TOWER_BATTLE_ROOM","INDOOR","TILESET_BATTLE_TOWER_INSIDE",nil,"gym"},
        -- Forests, Ice Caves, Caves, Lakes, Sea, Beaches, Mountains, Volcano
        {"ILEX_FOREST","CAVE","TILESET_FOREST",nil,"forest"},
        {"ICE_PATH_1F","CAVE","TILESET_ICE_PATH",nil,"icecave"},
        {"ICE_PATH_B2F_MAHOGANY_SIDE","CAVE","TILESET_ICE_PATH",{surfing=true},"icecavepool"},
        {"WHIRL_ISLAND_LUGIA_CHAMBER","CAVE","TILESET_DARK_CAVE",nil,"cave"},
        {"WHIRL_ISLAND_LUGIA_CHAMBER","CAVE","TILESET_DARK_CAVE",{surfing=true},"cavepool"},
        {"DARK_CAVE_VIOLET_ENTRANCE","CAVE","TILESET_DARK_CAVE",{fishing=true},"cavepool"},
        {"DRAGONS_DEN_B1F","CAVE","TILESET_JOHTO",{surfing=true},"cavepool"},
        {"LAKE_OF_RAGE","ROUTE","TILESET_JOHTO",{surfing=true},"pond"},
        {"LAKE_OF_RAGE","ROUTE","TILESET_JOHTO",{grass=true},"tallgrass"},
        {"ROUTE_40","ROUTE","TILESET_JOHTO",{surfing=true},"sea"},
        {"ROUTE_41","ROUTE","TILESET_JOHTO",{fishing=true},"sea"},
        {"ROUTE_19","ROUTE","TILESET_KANTO",{surfing=true},"sea"},
        {"CIANWOOD_CITY","TOWN","TILESET_JOHTO",nil,"beach"},
        {"CIANWOOD_CITY","TOWN","TILESET_JOHTO",{surfing=true},"sea"},
        {"CINNABAR_ISLAND","TOWN","TILESET_KANTO",nil,"volcano"},
        {"CINNABAR_ISLAND","TOWN","TILESET_KANTO",{fishing=true},"sea"},
        {"SILVER_CAVE_OUTSIDE","TOWN","TILESET_KANTO",nil,"mountain"},
        {"ROUTE_45","ROUTE","TILESET_JOHTO",nil,"mountain"},
        {"NATIONAL_PARK_BUG_CONTEST","ROUTE","TILESET_PARK",{contest=true},"tallgrass"},
        {"ROUTE_29","ROUTE","TILESET_JOHTO",{grass=true},"tallgrass"},
        {"ROUTE_29","ROUTE","TILESET_JOHTO",nil,"route"},
        {"NEW_BARK_TOWN","TOWN","TILESET_JOHTO",nil,"route"},
        {"PLAYERS_HOUSE_1F","INDOOR","TILESET_PLAYERS_HOUSE",nil,"indoors"},
    }
    for _,q in ipairs(expected) do
        local got=CV.venue(q[1],q[2],q[3],q[4])
        assert(got==q[5],"venue mismatch for "..q[1]..": expected "..q[5]..", got "..tostring(got))
        assert(Venues[got],"missing arena definition for "..got)
    end
    assert(not Venues.tin_roof.indoors,"tin_roof must be outdoor for Crystal time-of-day lighting")
    assert(not Venues.summit.indoors,"summit must be outdoor for Crystal time-of-day lighting")
    assert(Venues["gym.flying"].indoors and Venues.ruins.indoors and Venues.pagoda.indoors and Venues.burned_tower.indoors)

    -- CV.forState extracts map, surfing, fishing, and contest from BattleState.
    local st={
        game={world={map={id="ROUTE_40",def={environment="ROUTE",tileset="TILESET_JOHTO"}},playerState="surf"}},
        battle={battleType=0},
    }
    assert(CV.forState(st)=="sea","forState missed surfing on Route 40")
    st.game.world.playerState="normal"
    st.game.world.map={id="LAKE_OF_RAGE",def={environment="ROUTE",tileset="TILESET_JOHTO"}}
    st.battle.battleType=4 -- BATTLETYPE_FISH
    assert(CV.forState(st)=="pond","forState missed fishing at Lake of Rage")
    st.game.world.map={id="NATIONAL_PARK_BUG_CONTEST",def={environment="ROUTE",tileset="TILESET_PARK"}}
    st.battle.battleType=6
    st.contest=true
    assert(CV.forState(st)=="tallgrass","forState missed Bug Contest tallgrass")
end

-- 3. Crystal time-of-day daylight follows world:hour()/minute() and world.daytime fallback.
do
    local ctx=makeEnv()
    local daylight=ctx.module("daylight")
    local noon=daylight({hour=function() return 12 end,minute=function() return 0 end})
    assert(noon and near(noon[1],0) and near(noon[2],0) and near(noon[3],0),"noon should have no shade")
    local night=daylight({hour=function() return 22 end,minute=function() return 30 end})
    assert(night and night[1]>.55 and night[3]<.2,"night should darken red more than blue")
    local morn=daylight({daytime="MORN"})
    assert(morn and morn[3]>morn[1],"morning fallback should warm light")
    local niteFallback=daylight({daytime="NITE"})
    assert(niteFallback and near(niteFallback[1],night[1]),"NITE fallback mismatch")
end

-- 4. Crystal Pokédex height sizing (US feet*100+inches and metric heightM).
do
    local ctx=makeEnv()
    local Size=ctx.module("battlesize")
    Size.setData({
        gen2Pokedex={entries={
            PIKACHU={height=104},      -- 1'04" = 16 in = 0.4064 m
            ONIX={height=2810},        -- 28'10" = 346 in = 8.7884 m
            METRIC_MON={heightM=12},   -- 1.2 m
        }},
    })
    assert(near(Size.height("PIKACHU"),16*.0254,1e-4),"wrong US Pikachu height")
    assert(near(Size.height("ONIX"),(28*12+10)*.0254,1e-4),"wrong US Onix height")
    assert(near(Size.height("METRIC_MON"),1.2,1e-4),"wrong metric height")
    assert(Size.height("UNKNOWN")==nil)
    local box={w=48,h=48}
    local sPika=Size.fit(Size.foe,"PIKACHU",box)
    local sOnix=Size.fit(Size.foe,"ONIX",box)
    assert(sPika and sOnix and sOnix>sPika,"Onix should scale larger than Pikachu")
    ctx.options.pokedex_sizes=false
    assert(near(Size.fit(Size.foe,"PIKACHU",box),Size.fit(Size.foe,"ONIX",box)),"fixed size should ignore Pokédex height")
end

-- 5. Crystal blackwhite.scenic & animated Gen 2 adapter.
do
    local lookups={}
    local ctx
    ctx=makeEnv({
        packs={
            info=function() return {version="1.0.0"} end,
            entry=function(_,_,_,id)
                lookups[#lookups+1]=id
                return nil
            end,
        },
    })
    local BW=ctx.module("blackwhite")
    assert(BW.scenic({battle={}}),"normal Crystal battle must be scenic")
    assert(BW.scenic({battle={},contest=true}),"Bug Contest must be scenic")
    assert(not BW.scenic({battle={},tutorial=true}),"Dude tutorial must stay native")
    assert(not BW.scenic({battle={},link=true}),"link battle must stay native")
    assert(not BW.scenic({battle={linkBattle=true}}),"battle.linkBattle must stay native")
    assert(not BW.scenic({battle={},captureScreen="naming"}),"naming screen must stay native")

    local Anim=ctx.module("animated")
    local data={pokemon={PIKACHU={dex=25},UNOWN={dex=201}}}
    assert(not Anim.foe.update({species="UNOWN"},"UNOWN",1,data),"Unown must stay on Crystal sprites")
    assert(#lookups==0,"Unown should not query BW pack")
    assert(not Anim.foe.update({species="PIKACHU",shiny=true,gender="female"},"PIKACHU",1,data))
    assert(lookups[1]=="shiny/025/front/female" and lookups[2]=="shiny/025/front",
        "unexpected BW lookup order: "..table.concat(lookups,","))

    -- When optical-flow tweening fails on Gen 2, fallback recursion must keep gameData.
    local fbCtx=makeEnv({
        packs={
            info=function() return {version="1.0.0"} end,
            entry=function(_,_,_,id)
                if id=="normal/025/front" then
                    return {sprite={width=64,height=64,columns=1,frames=1,durations={6},loopStartFrame=0}}
                end
            end,
            read=function() return "png" end,
        },
    })
    local origNewCanvas=fbCtx.env.love.graphics.newCanvas
    local failOnce=true
    fbCtx.env.love.graphics.newCanvas=function(w,h,spec)
        -- Fail Tween.pose() (128x128 rgba16f) once to trigger the smooth=false fallback.
        if failOnce and spec and spec.format=="rgba16f" then
            failOnce=false
            error("simulated rgba16f failure")
        end
        return origNewCanvas(w,h,spec)
    end
    local fbAnim=fbCtx.module("animated")
    assert(fbAnim.foe.update({species="PIKACHU"},"PIKACHU",1,data)==true,
        "Gen 2 animated sprite failed to keep gameData after tween fallback")
    fbAnim.dispose()
end

-- 6. Crystal HD cards render all Gen 2 types, status, EXP, party balls, menus & messages.
do
    local ctx
    ctx=makeEnv({
        host={
            ["src.render.Assets"]={image=function()
                return {getDimensions=function() return 16,32 end}
            end},
            ["src.render.GbcPalette"]={available=function() return false end},
            ["src.battle.TypeChart"]={displayName=function(t) return t=="PSYCHIC_TYPE" and "PSYCHIC" or tostring(t) end},
            ["src.ui.LevelDisplay"]={visible=function() return true end},
            ["src.ui.gen2.BattleHud"]={EXP_LENGTH_PX=64},
        },
    })
    local Cards=ctx.module("crystalcards")
    assert(Cards.cleanText("<PK><MN>")=="PKMN")
    assert(Cards.cleanText("#MON")=="POKéMON")
    assert(Cards.typeColor("STEEL")[1]~=Cards.typeColor("DARK")[1])
    local playerMon={species="STEELIX",name="STEELIX",level=45,hp=110,maxHp=140,gender="male",status="burn"}
    local enemyMon={species="UMBREON",name="UMBREON",level=47,hp=90,maxHp=150,gender="female"}
    local st={
        game={data={
            pokemon={STEELIX={types={"STEEL","GROUND"}},UMBREON={types={"DARK"}}},
            moves={IRON_TAIL={name="IRON TAIL",type="STEEL",pp=15},CRUNCH={name="CRUNCH",type="DARK",pp=15}},
            gen2Icons={species={STEELIX="ICON_SERPENT",UMBREON="ICON_FOX"},
                icons={ICON_SERPENT={image="s.png"},ICON_FOX={image="f.png"}}},
        }},
        battle={player=playerMon,enemy=enemyMon,party={playerMon,{hp=0}},enemyParty={enemyMon},
            moveDisabled=function(_,_,id) return id=="CRUNCH" end},
        shownLevel=45,shownExp=32,menuIndex=1,moveIndex=2,contest=true,
        activeMon=function(_,side) return side=="player" and playerMon or enemyMon end,
        hudHp=function(_,mon) return mon.hp end,
        hudStatus=function(_,mon) return mon.status end,
        caughtMarkerVisible=function() return true end,
        menuLabels=function() return {"FIGHT","<PK><MN>","PARKBALL×20","RUN"} end,
        playerMoves=function() return {{id="IRON_TAIL",pp=12,maxPp=15},{id="CRUNCH",pp=10,maxPp=15}} end,
        messageLines=function() return {"Wild UMBREON","appeared!"} end,
        messageArrowVisible=function() return true end,
    }
    Cards.begin(1)
    Cards.card(st,"player",12,14,1)
    Cards.card(st,"enemy",1268,14,1)
    Cards.team(st.battle.party,true,12,44,true)
    Cards.team(st.battle.enemyParty,true,1268,44,false)
    Cards.commands(st,1268,706)
    Cards.moves(st,1268,706)
    Cards.message(1268,706,528,158)
    Cards.messageText(st,1268,706,528,158)
    local joined=table.concat(ctx.printed,"|")
    assert(joined:find("STEELIX",1,true) and joined:find("UMBREON",1,true),"missing mon names")
    assert(joined:find("BRN",1,true) and joined:find("CAUGHT",1,true),"missing status or caught tag")
    assert(joined:find("PARKBALL×20",1,true),"missing Bug Contest Park Ball label")
    assert(joined:find("DISABLED",1,true),"missing disabled move notice")
    assert(joined:find("Wild UMBREON",1,true),"missing HD message text")
    Cards.dispose()
    assert(ctx.resources.live==0,"crystalcards leaked fonts/quads: "..ctx.resources.live)
end

-- 7. Crystal battle runtime: bgpRange, pre-arm, worldActive battleBg, choose-forget, shake/flash, HUD yield & cleanup.
do
    local origCalls,picDraws,objDraws,burstDraws,bottomDraws=0,0,0,0,0
    local BattleState={
        new=function(st) return st end,
        drawScene=function() origCalls=origCalls+1 end,
    }
    local BattleAnimView={
        SLIDE_FRAMES=72,
        slideOffsets=function(frame) return (0x90-frame*2)%256,(0x70+frame*2)%256 end,
        slideBackpicOffset=function(frame) return (72-frame)*2 end,
    }
    local ctx
    ctx=makeEnv({
        options={battle_scenes=true,battle_sprites="original",pokedex_sizes=true},
        host={
            ["src.ui.gen2.BattleState"]=BattleState,
            ["src.ui.gen2.BattleAnimView"]=BattleAnimView,
            ["src.ui.gen2.Chrome"]={paletteBox=noop},
            ["src.render.GbcPalette"]={available=function() return false end,setBgp=function() return 0xE4 end},
            ["src.mods.Runtime"]={wantsHook=function() return false end},
            ["src.core.SafeArea"]={windowRect=function() return 0,0,1280,720 end},
            ["src.core.FaithfulRes"]={modeSerial=1},
            ["src.core.Platform"]={detect=function() return {os="OS X"} end,isNX=function() return false end},
            ["src.render.Assets"]={image=function() return {getDimensions=function() return 16,32 end} end},
            ["src.battle.TypeChart"]={displayName=function(t) return tostring(t) end},
            ["src.ui.LevelDisplay"]={visible=function() return true end},
            ["src.ui.gen2.BattleHud"]={EXP_LENGTH_PX=64},
        },
    })
    local CB=ctx.module("crystalbattle")
    -- bgpRange exact affine checks.
    local v3,v0,id=CB.bgpRange(0xE4)
    assert(id and near(v3,0) and near(v0,1),"0xE4 must be identity")
    v3,v0,id=CB.bgpRange(0xFF)
    assert(not id and near(v3,0) and near(v0,0),"0xFF must map to black")
    v3,v0,id=CB.bgpRange(0x00)
    assert(not id and near(v3,1) and near(v0,1),"0x00 must map to white")
    v3,v0,id=CB.bgpRange(0x1B)
    assert(not id and near(v3,1) and near(v0,0),"0x1B must invert")

    local externalHide=false
    local wanted=true
    CB.install(function() return wanted end,function() return false end)
    local playerMon={species="TYPHLOSION",name="TYPHLOSION",level=50,hp=150,maxHp=150,gender="male"}
    local enemyMon={species="HO_OH",name="HO-OH",level=60,hp=200,maxHp=200}
    local topState
    local st={
        isBattle=true,
        phase="menu",menuIndex=1,moveIndex=1,slideFrame=72,
        showPlayerHud=true,showEnemyHud=true,
        ballRows={player=false,enemy=false},
        anim={bg={scx=4,scy=254,bgp=0x1B}},
        animView={drawObjects=function() objDraws=objDraws+1;ctx.incDraws() end},
        expBurst=true,
        drawExpBurst=function() burstDraws=burstDraws+1;ctx.incDraws() end,
        drawPic=function() picDraws=picDraws+1;ctx.incDraws() end,
        drawBottom=function() bottomDraws=bottomDraws+1;ctx.incDraws() end,
        statusHUDVisible=function(self)
            local vis=not externalHide
            return CB.hudHook(vis,self)
        end,
        activeMon=function(_,side) return side=="player" and playerMon or enemyMon end,
        hudHp=function(_,mon) return mon.hp end,
        hudStatus=function() return nil end,
        faintSink=function() return 0 end,
        menuLabels=function() return {"FIGHT","PKMN","PACK","RUN"} end,
        message="Which move should be forgotten?",
        messageLines=function(self) return {self.message} end,
        messageArrowVisible=function() return false end,
        battle={player=playerMon,enemy=enemyMon,battleType=0},
        game={
            stack={top=function() return topState end},
            world={map={id="TIN_TOWER_ROOF",def={environment="ROUTE",tileset="TILESET_TOWER"}},
                hour=function() return 18 end,minute=function() return 30 end},
            data={pokemon={TYPHLOSION={dex=157,types={"FIRE"}},HO_OH={dex=250,types={"FIRE","FLYING"}}},
                gen2Pokedex={entries={TYPHLOSION={height=507},HO_OH={height=1206}}}},
        },
    }
    topState=st

    -- If render.compose was not pre-armed yet (e.g. toggled mid-battle), arm it
    -- and let vanilla draw that single frame rather than flashing blank.
    BattleState.drawScene(st)
    assert(origCalls==1,"un-armed frame must fall through to vanilla drawScene")
    assert(ctx.hooks["render.compose"] and #ctx.hooks["render.compose"]==1,"compose hook not armed")
    CB.leave()
    assert(#ctx.hooks["render.compose"]==0)

    -- Normal Crystal entry: BattleState.new pre-arms render.compose before Frame 1.
    assert(BattleState.new(st)==st)
    assert(#ctx.hooks["render.compose"]==1,"BattleState.new must pre-arm render.compose before Frame 1")

    -- Frame 1 is claimed immediately with no blank frame.
    BattleState.drawScene(st)
    assert(origCalls==1,"claimed Frame 1 should not run vanilla drawScene")
    assert(picDraws==2 and objDraws==1 and burstDraws==1,"missing sprite/fx capture")
    local composeFn=ctx.hooks["render.compose"][1].fn
    -- Battle Background = WORLD passes ctx.worldActive=true during battle: must still compose!
    assert(composeFn(function() return false end,nil,
        {worldActive=true,ww=1280,wh=720,ox=0,oy=0,vpw=1280,vph=720,dpiX=1,dpiY=1})==true,
        "battleBg=world (ctx.worldActive=true) must still render 3D battle scene")
    assert(ctx.shadersSent.shake and ctx.shadersSent.shake[1]~=0,"BG shake not forwarded to sceneShader")

    -- choose-forget with messageTimer > 0 must draw HD message text (not blank).
    st.phase="choose-forget";st.messageTimer=20
    local beforePrint=#ctx.printed
    BattleState.drawScene(st)
    assert(bottomDraws==0,"choose-forget should not capture native ForgetMoveList while messageTimer > 0")
    assert(composeFn(function() return false end,nil,{ww=1280,wh=720,ox=0,oy=0,vpw=1280,vph=720,dpiX=1,dpiY=1})==true)
    local forgetMsg=table.concat(ctx.printed,"|",beforePrint+1)
    assert(forgetMsg:find("Which move should be forgotten?",1,true),"choose-forget message hidden while messageTimer > 0")

    -- Once messageTimer reaches 0, choose-forget captures ForgetMoveList onto panel layer.
    st.messageTimer=0
    BattleState.drawScene(st)
    assert(bottomDraws==1,"choose-forget ForgetMoveList was not captured when messageTimer <= 0")
    assert(composeFn(function() return false end,nil,{ww=1280,wh=720,ox=0,oy=0,vpw=1280,vph=720,dpiX=1,dpiY=1})==true)

    -- Native Yes/No prompt captures drawBottom to panel layer.
    st.phase="ask-nickname";st.messageTimer=0
    BattleState.drawScene(st)
    assert(bottomDraws==2,"Yes/No prompt was not captured")
    assert(composeFn(function() return false end,nil,{ww=1280,wh=720,ox=0,oy=0,vpw=1280,vph=720,dpiX=1,dpiY=1})==true)

    -- Enemy trainer slide updates rival layer without errors.
    st.phase="menu";st.showEnemyTrainer=true;st.enemyTrainerImage={};st.trainerSlide=6
    BattleState.drawScene(st)
    assert(composeFn(function() return false end,nil,{ww=1280,wh=720,ox=0,oy=0,vpw=1280,vph=720,dpiX=1,dpiY=1})==true)
    st.showEnemyTrainer=false;st.trainerSlide=nil

    -- External mod hiding status HUD yields cleanly to vanilla drawScene.
    externalHide=true
    st.phase="menu"
    BattleState.drawScene(st)
    assert(origCalls==2,"did not yield when another mod hid status HUD")
    externalHide=false

    -- Covered by Party menu on stack yields cleanly.
    topState={isParty=true}
    BattleState.drawScene(st)
    assert(origCalls==3,"did not yield when another menu covered battle")
    topState=st

    -- Returning to overworld (no BattleState.drawScene on next frame) leaves and unregisters compose hook.
    assert(composeFn(function() return "native" end,nil,{worldActive=true,ww=1280,wh=720})=="native")
    assert(#ctx.hooks["render.compose"]==0,"compose hook not cleaned up after battle ended")

    CB.uninstall()
    CB.dispose()
    assert(ctx.resources.live==0,"crystalbattle leaked GPU objects: "..ctx.resources.live)
end

-- 8. main.lua Gen 2 boot & Crystal Options -> PAPERMON submenu integration.
do
    local setCalls={}
    local pushed
    local BattleState={new=noop,drawScene=noop}
    local ctx
    ctx=makeEnv({
        options={battle_scenes=true,battle_sprites="animated",pokedex_sizes=true},
        packs={info=function() return nil end},
        host={
            ["src.render.Pipelines"]={level=function() return 1 end},
            ["src.ui.gen2.BattleState"]=BattleState,
            ["src.ui.gen2.BattleAnimView"]={SLIDE_FRAMES=72},
            ["src.ui.gen2.Chrome"]={},
            ["src.core.SafeArea"]={windowRect=function() return 0,0,1280,720 end},
            ["src.core.FaithfulRes"]={modeSerial=1},
            ["src.core.Platform"]={detect=function() return {os="OS X"} end,isNX=function() return false end},
            ["src.mods.ManagerState"]={new=function()
                return {setOption=function(_,addon,key,val)
                    ctx.options[key]=val
                    setCalls[#setCalls+1]=addon..":"..key.."="..tostring(val)
                    return true
                end}
            end},
        },
    })
    setfenv(assert(loadfile("mods/papermon_battles/main.lua")),ctx.env)(ctx.mod)
    assert(BattleState.drawScene~=noop,"main.lua did not install Crystal BattleState hook")
    assert(ctx.hooks["ui.options.rows"] and #ctx.hooks["ui.options.rows"]==1)

    local page={
        rows={{id="pipeline:papermon:hd",label="DISPLAY MODE"}},
        view={{id="pipeline:papermon:hd",label="DISPLAY MODE"},{id="cancel",label="BACK",cancel=true}},
        index=1,
    }
    local fakeGame={stack={push=function(_,p) pushed=p end,top=function() return pushed end}}
    local groupRow={id="group.papermon",label="PAPERMON",group=true,activate=function(g) g.stack:push(page) end}
    local rows=ctx.hooks["ui.options.rows"][1].fn(function() return {groupRow} end,fakeGame)
    rows[1].activate(fakeGame)
    local ids={}
    for _,r in ipairs(page.view) do ids[#ids+1]=r.id end
    local joined=table.concat(ids,",")
    assert(joined=="pipeline:papermon:hd,papermon_battles:battle_scenes,papermon_battles:battle_sprites,"
        .."papermon_battles:use_original,papermon_battles:pokedex_sizes,cancel",
        "unexpected Crystal options layout: "..joined)
    assert(page.view[2].value()=="NEEDS IMPORT","expected NEEDS IMPORT when BW pack missing")
    -- Choosing OR USE ORIGINAL SPRITES switches to original and removes hint row.
    assert(page.view[4].step())
    assert(ctx.options.battle_sprites=="original")
    assert(page.view[2].value()=="ON","expected ON after switching to original sprites")
    assert(#page.view==5,"hint row was not removed after switching to original sprites")

    -- Quitting to launcher uninstalls drawScene cleanly.
    local quit=ctx.hooks["core.quit_to_launcher"][1].fn
    assert(quit(function() return "bye" end)=="bye")
    assert(BattleState.drawScene==noop and BattleState.new==noop,"quit_to_launcher did not restore BattleState hooks")
end

print("crystal battle scenes passed")
