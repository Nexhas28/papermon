-- Run from the repository root with luajit tests/battlescene.lua.
local function noop() end
local function near(a,b) return math.abs(a-b)<1e-6 end

local loaded={}
local host=setmetatable({},{__index=function(t,name)
    local part={}
    rawset(t,name,part)
    return part
end})
local g=setmetatable({getRendererInfo=function() return "OpenGL" end,getCanvasFormats=function() return {rgba16f=true} end},{__index=function() return noop end})
local env=setmetatable({love={graphics=g,timer={getTime=function() return 0 end},math={newTransform=noop}},
    require=function(name) return host[name:match("[^.]+$")] end},{__index=_G})
local options={}
local mod={hooks={},options={get=function(_,key) return options[key] end}}
local function module(name)
    if not loaded[name] then
        loaded[name]=setfenv(assert(loadfile("mods/papermon_battles/"..name..".lua")),env)(mod,module)
    end
    return loaded[name]
end
local Venues=module("arenas")

-- Every scene is built from sound models, and keeps clear of the places
-- where both Pokémon stand. On water each place is a stone.
do
    local spots={{-1,4.75},{3.2,10.2}}
    for name,venue in pairs(Venues) do
        local forms,count,triangles,under={},0,0,{0,0}
        venue.place(function(form,x,z,size,options)
            count=count+1
            triangles=triangles+#form.indices/3
            options=options or {}
            assert(x==x and z==z and size>0,name..": bad place")
            if not forms[form] then
                forms[form]=true
                local last=#form.vertices
                assert(last>0 and #form.indices%3==0,name..": empty model")
                for _,i in ipairs(form.indices) do assert(i>=1 and i<=last,name..": index outside its model") end
                local reach=0
                for _,v in ipairs(form.vertices) do
                    for _,n in ipairs(v) do assert(n==n and math.abs(n)<1e4,name..": bad vertex") end
                    reach=math.max(reach,v[1]*v[1]+v[3]*v[3])
                end
                forms[form]=math.sqrt(reach)
            end
            -- Large shells and the land surround the fighters, and pebbles lie underfoot.
            local reach=forms[form]*size
            local high=(options.y or 0)>2 or size<.35
            if reach<4 and not high then
                for i,spot in ipairs(spots) do
                    local apart=math.sqrt((x-spot[1])^2+(z-spot[2])^2)
                    if apart<(venue.stand and reach*.8 or .45) then under[i]=under[i]+1 end
                end
            end
        end)
        for i=1,2 do
            assert(venue.stand and under[i]>0 or not venue.stand and under[i]==0,name..": wrong ground at spot "..i)
        end
        assert(count>0 and triangles<400000,name..": "..triangles.." triangles")
        assert(venue.light and venue.sun and venue.sky and venue.bounce and venue.floor and venue.hazeColor and venue.haze,
            name..": light or floor missing")
    end
end

-- Visiting another venue first must not change a model's shape or colour.
do
    local props=module("arenaprops")
    local function models(venue)
        local list={}
        venue.place(function(shape) list[#list+1]=shape end)
        return list
    end
    local shared={}
    for name,venue in pairs(Venues) do shared[name]=models(venue) end
    for name,venue in pairs(Venues) do
        props.dispose()
        local checked={}
        for i,shape in ipairs(models(venue)) do
            if not checked[shape] then
                local cached=shared[name][i]
                local msg=name..": model "..i.." depends on a previous venue"
                assert(#cached.vertices==#shape.vertices and #cached.indices==#shape.indices,msg)
                for j,v in ipairs(shape.vertices) do
                    for k,n in ipairs(v) do assert(near(n,cached.vertices[j][k]),msg) end
                end
                for j,n in ipairs(shape.indices) do assert(n==cached.indices[j],msg) end
                checked[shape]=true
            end
        end
    end
    props.dispose()
end

-- A tall view can see the open ends of the hanging spires. Check the
-- full rotated models against the rectangular roof.
do
    local arena=module("arena")
    local roof=module("arenaprops").form("caveRoof",module("arenaforms").caveRoof)
    local function bounds(form,x,z,size,o)
        local c,s=math.cos(o.turn or 0),math.sin(o.turn or 0)
        local inf=math.huge
        local b={left=inf,right=-inf,near=inf,far=-inf,low=inf,high=-inf,bottom=-inf}
        for _,v in ipairs(form.vertices) do
            local px=x+size*(v[1]*c+v[3]*s)
            local pz=z+size*(v[3]*c-v[1]*s)
            local py=o.y+size*v[2]*(o.tall or 1)
            b.left,b.right=math.min(b.left,px),math.max(b.right,px)
            b.near,b.far=math.min(b.near,pz),math.max(b.far,pz)
            b.low,b.high=math.min(b.low,py),math.max(b.high,py)
            if pz>0 then
                local _,row=arena.project(px,py,pz)
                b.bottom=math.max(b.bottom,row)
            end
        end
        return b
    end
    for _,name in ipairs({"icecave","icecavepool","league.ice","cave","cavepool"}) do
        local ceiling,spires=nil,{}
        Venues[name].place(function(form,x,z,size,o)
            if form==roof then
                assert(o.cast==false,name..": roof blocks the light")
                ceiling=bounds(form,x,z,size,o)
            elseif o and (o.tall or 1)<0 then
                spires[#spires+1]=bounds(form,x,z,size,o)
            end
        end)
        assert(ceiling and #spires>0,name..": missing hanging spires or roof")
        -- Reach past the top of a full 9:16 view, while staying out of the
        -- 16:9 safe area (and out of the 4:3 view in the icy caves).
        local _,nearRow=arena.project(0,ceiling.low,math.max(1,ceiling.near))
        local top=name:match("^icecave") and (arena.H-arena.W*3/4)/2 or 0
        assert(nearRow<(arena.H-arena.W*16/9)/2 and ceiling.bottom<top,name..": roof outside its frame")
        for _,p in ipairs(spires) do
            assert(ceiling.left<p.left and ceiling.right>p.right and ceiling.far>p.far and ceiling.near<p.near,
                name..": spire outside the roof")
            assert(p.high>ceiling.high and p.low<ceiling.low,name..": exposed root or buried tip")
        end
    end
end

-- Reuse a still backdrop until the view changes. Water in a basin moves
-- even in an indoor venue, and a change of daylight needs only the lens.
do
    local draws,lens,instances=0,nil,0
    local light,shadow,failShadow,warning
    local function arena(renderer,instanced,resolution,nx)
        local objects={made=0,live=0,peak=0}
        local function track(object)
            objects.made,objects.live=objects.made+1,objects.live+1
            objects.peak=math.max(objects.peak,objects.live)
            function object:release()
                assert(not self.released,"released a venue object twice")
                self.released=true
                objects.live=objects.live-1
            end
            return object
        end
        local graphics=setmetatable({
            getRendererInfo=function() return renderer end,
            getSupported=function() return {instancing=instanced} end,
            newCanvas=function(w,h) return track({w=w,h=h,setFilter=noop,setMipmapFilter=noop,setWrap=noop,generateMipmaps=noop}) end,
            newMesh=function() return track({setVertexMap=noop,attachAttribute=noop}) end,
            newShader=function() return {hasUniform=function() return true end,
                send=function(_,name,value)
                    if name=="lens" then lens=value end
                    if name=="toLight" then light=value end
                    if name=="shadowPass" then shadow=value end
                end} end,
            draw=function()
                if failShadow and shadow then error("simulated shadow failure") end
                draws=draws+1
            end,
            drawInstanced=function(_,count) draws,instances=draws+1,instances+count end,
        },{__index=function() return noop end})
        local loader=setmetatable({love={graphics=graphics},print=function(message) warning=message end,
            require=function(name)
                if name=="src.core.Platform" then return {isNX=function() return nx end} end
                assert(name=="src.core.FaithfulRes")
                return assert(resolution)
            end},{__index=_G})
        return setfenv(assert(loadfile("mods/papermon_battles/arena.lua")),loader)({read=function() return "" end},module),objects
    end
    local desktop,resources=arena("OpenGL")
    assert(desktop.open("gym.rock"))
    local image=desktop.draw(1280,720,1,0,0,1)
    assert(image.w==1280 and image.h==720)
    draws=0
    assert(desktop.draw(1280,720,1,0,0,2)==image and draws==0,"redrew a still room")
    desktop.draw(1280,720,1,1,0,2)
    assert(draws>1 and lens[3]==641,"missed a camera change")
    image=desktop.draw(3840,2160,3,0,0,3)
    assert(image.w==1920 and image.h==1080 and lens[1]==1350 and lens[3]==960,"wrong high-density view")
    for _,name in ipairs({"gym.water","gym.poison","gym.fire","icecavepool","forest"}) do
        assert(desktop.open(name),"failed to open "..name)
        desktop.draw(1280,720,1,0,0,1)
        draws=0
        desktop.draw(1280,720,1,0,0,2)
        assert(draws>1,"froze "..name)
    end
    -- A failed shadow pass must not change the previous venue's lighting.
    assert(desktop.open("forest") and light==Venues.forest.light)
    failShadow=true
    local opened=desktop.open("mountain")
    failShadow=false
    assert(not opened and light==Venues.mountain.light and warning:find("simulated shadow failure",1,true))
    local before=resources.made
    assert(desktop.open("forest") and resources.made==before,"lost the active venue on a failed build")
    desktop.draw(1280,720,1,0,0,3)
    assert(light==Venues.forest.light,"kept the failed venue's light")
    -- One error does not rule a venue out. Three in a row do.
    assert(desktop.open("mountain"),"never tried a venue again after one error")
    assert(desktop.open("forest"))
    failShadow=true
    for _=1,3 do warning=nil;assert(not desktop.open("mountain") and warning) end
    warning,failShadow=nil,false
    assert(not desktop.open("mountain") and not warning,"kept building a broken venue")
    assert(desktop.open("cave"))
    before=resources.made
    assert(desktop.open("forest") and resources.made>before,"cached a second venue without a mode serial")

    local resolution={modeSerial=0}
    -- Docking changes the Switch display without changing the mode serial.
    local console,owned=arena("OpenGL ES",false,resolution,true)
    assert(console.open("cave") and console.open("icecave"))
    before=owned.made
    assert(console.open("cave") and owned.made>before,"trusted an unchanged mode serial on Switch")
    console.dispose()

    local phone,objects=arena("OpenGL ES",false,resolution)
    local shade={.1,.2,.3}
    assert(phone.open("forest"))
    phone.draw(1280,720,1,0,0,1,shade)
    draws=0
    phone.draw(1280,720,1,0,0,2,shade)
    assert(draws==0,"redrew the forest on a phone")
    shade[2]=.4
    phone.draw(1280,720,1,0,0,3,shade)
    assert(draws==1,"missed changed daylight or redrew all the models")

    -- Switching back reuses the venue, but the shared picture and lighting
    -- must follow the active scene. A third venue evicts the older one.
    local first=objects.live
    assert(phone.open("cave"))
    phone.draw(1280,720,1,0,0,4)
    assert(light==Venues.cave.light)
    local made=objects.made
    draws=0
    assert(phone.open("forest") and objects.made==made and draws==0,"rebuilt the previous venue")
    phone.draw(1280,720,1,0,0,5,shade)
    assert(draws>1 and light==Venues.forest.light,"kept the cave picture or lighting")
    objects.peak=0
    assert(phone.open("route") and objects.live==first+objects.made-made,"kept a third venue")
    assert(objects.peak==objects.live,"built a third venue before evicting the oldest")
    made=objects.made
    assert(phone.open("forest") and objects.made==made,"evicted the more recent venue")
    assert(phone.open("cave") and objects.made>made,"reused an evicted venue")

    -- Setting the display mode clears canvases even at the same size.
    local old=phone.draw(1280,720,1,0,0,6)
    resolution.modeSerial=1
    assert(phone.open("forest") and old.released,"kept the previous venue or sheet across a display reset")
    old=phone.draw(1280,720,1,0,0,7)
    assert(objects.live==first,"kept a cleared venue after a display reset")
    resolution.modeSerial=2
    assert(phone.open("forest") and old.released,"kept the active venue across a display reset")
    assert(phone.open("cave"))
    made=objects.made
    assert(phone.open("forest") and objects.made==made,"stopped reusing venues after a display reset")
    phone.dispose()
    assert(objects.live==0,"leaked a canvas or mesh on disposal")

    -- Keep a case where only some copies of the same model cast shadows,
    -- even when the real venues use separate models for roof and floor.
    local spire=module("arenaforms").spire(1)
    Venues.mixed=setmetatable({place=function(put)
        for _,x in ipairs({-7,-5,5,7}) do
            put(spire,x,12,2)
            put(spire,x,12,2,{y=7,tall=-1,cast=false})
        end
    end},{__index=Venues["league.ice"]})
    local fast=arena("OpenGL",true)
    for _,name in ipairs({"mixed","league.ice","tallgrass","forest","icecave","icecavepool"}) do
        local count,shadows=1,0 -- the floor has no shadow
        local venue=assert(Venues[name],"missing venue "..name)
        venue.place(function(_,_,_,_,options)
            count=count+1
            if not options or options.cast~=false then shadows=shadows+1 end
        end)
        instances=0
        assert(fast.open(name) and instances==shadows,"wrong shadow count in "..name)
        draws,instances=0,0
        fast.draw(1280,720,1,0,0,1)
        assert(instances==count and draws<count,"missed or unbatched models in "..name)
    end
    Venues.mixed=nil
    assert(not Venues.icecave.water and Venues.icecavepool.water and Venues.icecavepool.stand==Venues.cavepool.stand,
        "only the icy pool needs stepping stones")
end

-- The place decides the scene, then the ground. Water wins over both.
do
    local Battle=module("battle")
    local expect={
        {"FR_VIRIDIAN_FOREST",0,"forest"},{"FR_ROUTE_1",0,"route"},{"FR_ROUTE_1",1,"tallgrass"},{"FR_ROUTE_24",9,"route"},
        {"FR_ROUTE_21_NORTH",4,"sea"},{"FR_ROUTE_25",5,"pond"},{"FR_ROUTE_19",2,"beach"},{"FR_ROUTE_3",6,"mountain"},
        {"FR_SEAFOAM_ISLANDS_1F",7,"icecave"},{"FR_SEAFOAM_ISLANDS_B4F",4,"icecavepool"},{"FR_SEAFOAM_ISLANDS_B3F",5,"icecavepool"},
        {"FR_FOUR_ISLAND_ICEFALL_CAVE_B1F",7,"icecave"},{"FR_FOUR_ISLAND_ICEFALL_CAVE_ENTRANCE",4,"icecavepool"},
        {"FR_FOUR_ISLAND_ICEFALL_CAVE_BACK",5,"icecavepool"},{"FR_CERULEAN_CAVE_1F",5,"cavepool"},
        -- Only cave and water ground turns icy; the buildings there keep their own scene.
        {"FR_SEAFOAM_ISLANDS_1F",8,"indoors"},{"FR_FOUR_ISLAND_ICEFALL_CAVE_ENTRANCE",8,"indoors"},
        {"FR_MT_MOON_1F",7,"cave"},{"FR_MT_MOON_1F",4,"cavepool"},{"FR_MT_MOON_1F",5,"cavepool"},
        {"FR_ROCK_TUNNEL_1F",7,"cave"},{"FR_ROCK_TUNNEL_1F",4,"cavepool"},{"FR_ROCK_TUNNEL_1F",5,"cavepool"},
        {"FR_VICTORY_ROAD_1F",7,"cave"},{"FR_VICTORY_ROAD_1F",4,"cavepool"},{"FR_VICTORY_ROAD_1F",5,"cavepool"},
        {"FR_PEWTER_CITY_GYM",11,"gym.rock"},{"FR_CERULEAN_CITY_GYM",12,"gym.water"},{"FR_VERMILION_CITY_GYM",12,"gym.electric"},
        {"FR_CELADON_CITY_GYM",12,"gym.grass"},{"FR_FUCHSIA_CITY_GYM",12,"gym.poison"},{"FR_SAFFRON_CITY_GYM",12,"gym.psychic"},
        {"FR_CINNABAR_ISLAND_GYM",12,"gym.fire"},{"FR_VIRIDIAN_CITY_GYM",12,"gym.ground"},{"FR_SAFFRON_CITY_DOJO",11,"dojo"},
        {"FR_POKEMON_LEAGUE_LORELEIS_ROOM",15,"league.ice"},{"FR_POKEMON_LEAGUE_BRUNOS_ROOM",16,"league.rock"},
        {"FR_POKEMON_LEAGUE_AGATHAS_ROOM",17,"league.ghost"},{"FR_POKEMON_LEAGUE_LANCES_ROOM",18,"league.dragon"},
        {"FR_POKEMON_LEAGUE_CHAMPIONS_ROOM",19,"league.champion"},{"FR_POKEMON_TOWER_6F",8,"tower"},
        {"FR_SILPH_CO_7F",8,"office"},{"FR_MT_EMBER_EXTERIOR",6,"volcano"},{"FR_ROCKET_HIDEOUT_B2F",8,"works"},{"FR_POWER_PLANT",8,"works"},
        {"FR_POKEMON_MANSION_1F",8,"indoors"},{"FR_SSANNE_1F_ROOM1",13,"indoors"},{"SOME_NEW_PLACE",7,"cave"},
    }
    for _,q in ipairs(expect) do
        local got=Battle.venue(q[1],q[2])
        assert(got==q[3],("%s on ground %d: %s"):format(q[1],q[2],tostring(got)))
    end
    -- Under water and in link rooms the game keeps its own picture.
    assert(not Battle.venue("FR_ROUTE_1",3) and not Battle.venue("FR_UNION_ROOM",10))
    for terrain=0,19 do
        local got=Battle.venue("FR_ROUTE_1",terrain)
        assert(not got or Venues[got],"no scene for ground "..terrain)
    end
end

-- Only the battles a scene can show are taken, and nothing of the host's
-- stays replaced after a frame.
do
    local Battle,Arena=module("battle"),module("arena")
    host.map.current="FR_ROUTE_1"
    host.bg.terrainId=function() return 0 end
    host.ui.voiceoverDim=function() return 0 end
    host.ui.sidePic=noop
    host.ui.bounceOffset=function(_,id) return id==0 and 2 or 1 end
    host.anim.shownBattler=function(_,battler) return battler end
    host.anim.present=function() return {} end
    host.anim.stage=function() return {} end
    host.anim.beginParticleFrame,host.anim.drawParticles=noop,noop
    local bag,help,bottom=false,false,true
    host.bag_menu.isOpen=function() return bag end
    host.help_system.isOpen=function() return help end
    host.ui.bottomUIVisible=function() return bottom end
    local opened
    Arena.open=function(name) opened=name;return true end
    function g.transformPoint() return 0,0 end
    function g.newShader() return {send=noop} end
    function g.newMesh() return {setTexture=noop,setVertexMap=noop} end
    function g.newImage() return {} end
    function g.newCanvas() return {setFilter=noop,getDPIScale=function() return 1 end} end
    env.love.image={newImageData=function() return {setPixel=noop,release=noop} end}
    mod.read=function() return "" end
    local hooked=0
    local present
    mod.hooks.wrap=function(_,name,callback,priority)
        assert(name=="render.compose")
        -- Kanto Gear refreshes its companion UI around next() at -1000.
        assert((priority or 0)<-1000,"the scene would skip Kanto Gear's text and menu updates")
        present=callback
        hooked=hooked+1
        return function() hooked=hooked-1 end
    end
    local keep={}
    for name,part in pairs(host) do
        keep[name]={}
        for key,value in pairs(part) do keep[name][key]=value end
    end
    local function untouched()
        for name,part in pairs(host) do
            for key,value in pairs(part) do assert(not keep[name] or keep[name][key]==value,name.."."..key.." stayed replaced") end
        end
    end
    local fighter={mon={}}
    for _,kind in ipairs({"double","safari","facility","ghostBattle","oldManTutorial","pokedude","link","multi"}) do
        assert(not Battle.prepare({player=fighter,[kind]=true}),"took a battle it cannot show: "..kind)
    end
    assert(hooked==0)
    assert(Battle.prepare({player=fighter}) and opened=="route" and hooked==1)
    assert(host.bg.draw~=keep.bg.draw)
    -- The host adds the menu bounce before it asks for either kind of sprite.
    assert(host.ui.bounceOffset("mon",0)==2,"changed the game's offset outside sprite capture")
    host.anim.beginParticleFrame()
    assert(host.ui.bounceOffset("mon",0)==0,"the menu moved the player's sprite")
    assert(host.ui.bounceOffset("mon",1)==1,"changed the opponent's offset")
    -- The host skipped the rest of that frame. The next one starts clean.
    assert(Battle.prepare({player=fighter}) and hooked==1,"hooked the window twice")
    -- A new window mode empties every canvas, also those painted only once.
    do
        local dispose,drops=Arena.dispose,0
        Arena.dispose=function() drops=drops+1 end
        host.FaithfulRes.modeSerial,keep.FaithfulRes=1,{modeSerial=1}
        assert(Battle.prepare({player=fighter}) and drops==1,"kept empty canvases after a new window mode")
        assert(Battle.prepare({player=fighter}) and drops==1,"rebuilt the scene without a new window mode")
        Arena.dispose=dispose
    end
    bag=true
    assert(not Battle.prepare({player=fighter}),"covered the native bag")
    untouched()
    assert(present(function() return "bag" end,nil,{})=="bag" and hooked==0)
    bottom=false
    assert(Battle.prepare({player=fighter}),"lost the scene with the bag on the companion screen")
    bag=false
    assert(Battle.prepare({player=fighter}) and hooked==1,"lost the scene after cancelling the bag")
    -- Gear moves the party, a summary and the berries as well. An evolution
    -- stays on the game's screen, even while Gear shows its messages.
    local layers={}
    host.stack.drawOrder=function() return layers end
    host.stack.fullscreen=function() return #layers>0 end
    for _,step in ipairs({{true,"party"},{true,"summary"},{true,"berry_pouch"},{false,"evolution_scene"},{false,"pokedex"},
            {false,"evolution_scene","party"}}) do
        layers={}
        for i=2,#step do layers[i-1]={id=step[i],fullscreen=true} end
        bottom=false
        assert(not Battle.prepare({player=fighter})==not step[1],"wrong scene with "..step[2].." and the companion screen")
        bottom=true
        assert(not Battle.prepare({player=fighter}),"covered the game's own "..step[2])
    end
    layers={}
    help,bottom=true,false
    assert(not Battle.prepare({player=fighter}),"covered the help screen")
    help,host.stack.drawOrder,host.stack.fullscreen=false,nil,nil
    assert(Battle.prepare({player=fighter}) and hooked==1,"lost the scene after the menus closed")
    bottom=true
    -- Both sides and the backdrop keep the same sample even if loading
    -- the first sprite takes longer than one animation frame.
    local sprites=module("animated")
    local originalOwn,originalFoe=sprites.own.update,sprites.foe.update
    local timer,draw=env.love.timer.getTime,Arena.draw
    local now,own,foe,scene=1.01
    env.love.timer.getTime=function() return now end
    sprites.own.update=function(_,_,frame) own=frame;now=now+.08 end
    sprites.foe.update=function(_,_,frame) foe=frame end
    Arena.draw=function(_,_,_,_,_,time) scene=time end
    host.ui._st={player=fighter,enemy=fighter}
    assert(Battle.prepare(host.ui._st) and host.bg.draw())
    Battle.compose({ww=1280,wh=720})
    assert(own==30 and foe==own and scene==1,"the battle used different animation clocks")
    assert(host.ui.bounceOffset==keep.ui.bounceOffset,"the scene changed the game's menu animation")
    sprites.own.update,sprites.foe.update=originalOwn,originalFoe
    env.love.timer.getTime,Arena.draw,host.ui._st=timer,draw,nil
    -- Original sprites leave both sides to the game and let go of the import's.
    do
        local gate=module("blackwhite")
        local missing,dispose,had=gate.missing,sprites.dispose,options.battle_sprites
        local drops,looks=0,0
        gate.missing=function() looks=looks+1 return false end
        sprites.dispose=function() drops=drops+1 end
        sprites.own.update=function() own="asked" return false end
        sprites.foe.update=function() foe="asked" return false end
        local function fight(st,choice)
            options.battle_sprites,own,foe=choice,nil,nil
            host.ui._st=st
            assert(not gate.blocks(st) and Battle.prepare(st))
            return own,foe
        end
        local first,second={player=fighter,enemy=fighter},{player=fighter,enemy=fighter}
        local mine,theirs=fight(first,"original")
        assert(not mine and not theirs and looks==0 and drops==1,"original sprites used the import")
        mine=fight(first,"animated")
        assert(not mine and drops==1,"changed sprites in the middle of a battle")
        mine,theirs=fight(second,"animated")
        assert(mine and theirs and drops==1,"lost the animated sprites")
        assert(fight(second,"original"),"changed sprites in the middle of a battle")
        gate.missing,sprites.dispose,options.battle_sprites=missing,dispose,had
        gate.blocks({})
        sprites.own.update,sprites.foe.update=originalOwn,originalFoe
        host.ui._st=nil
    end
    -- A frame without a battle goes to the game, and gives the window back.
    assert(present(function() return "game" end,nil,{worldActive=true})=="game" and hooked==0,"kept the window after the battle")
    untouched()
    keep.bg.terrainId=function() return 3 end
    host.bg.terrainId=keep.bg.terrainId
    assert(not Battle.prepare({player=fighter}))
    untouched()

    -- Oak speaks over the first rival fight. The game paints the dimming
    -- and his framed dialogue on the UI canvas after the battle panel.
    host.map.current="FR_PALLET_TOWN_PROFESSOR_OAKS_LAB"
    host.bg.terrainId=function() return 8 end
    local dim,frame,panels=0,"battle",0
    local st={}
    host.ui._st=st
    host.ui.voiceoverDim=function() return dim end
    host.message.isOpen=function() return true end
    host.message.frameKind=function() return frame end
    host.ui.battlerSpriteCenter=function(_,_,pos) return pos.x,pos.y end
    host.pic_coords.elev={}
    host.SafeArea.windowRect=function() return 0,0,1280,720 end
    host.anim.stage=function() return {healthbox={enemy={visible=true}}} end
    local cards=module("battlecards")
    local begin,card,message=cards.begin,cards.card,cards.message
    cards.begin,cards.card,cards.message=noop,noop,function() panels=panels+1 end
    Arena.draw=function() return {getWidth=function() return 1280 end,getHeight=function() return 720 end} end
    local ctx={ww=1280,wh=720,uiCanvas={getFilter=noop,setFilter=noop,getDPIScale=function() return 1 end}}
    for _,step in ipairs({{0,"battle",1},{.125,"battle",2},{.5,"voiceover",2},{.125,"voiceover",2},{0,"battle",3}}) do
        dim,frame=step[1],step[2]
        assert(Battle.prepare(st) and opened=="indoors" and hooked==1,"lost Oak's lab during dialogue")
        host.bg.draw()
        host.battle_chrome.drawPanel("none")
        assert(host.ui.voiceoverDim()==dim)
        assert(present(noop,nil,ctx),"fell back during Oak's dialogue")
        assert(panels==step[3],"wrong message background during Oak's dialogue")
    end
    Battle.leave()

    -- An error gives the rest of that battle to the game. The next battle
    -- tries again, and only three in a row turn the scenes off.
    local kept=Battle
    loaded.battle=nil
    Battle=module("battle")
    local broken,said=false
    env.print=function(message) said=message end
    Arena.draw=function()
        if broken then error("simulated lost canvas") end
        return {getWidth=function() return 1280 end,getHeight=function() return 720 end}
    end
    local function frame()
        if not Battle.prepare(st) then return "native" end
        host.bg.draw()
        host.ui.voiceoverDim()
        return present(function() return "native" end,nil,ctx)
    end
    local open,dispose,drops=Arena.open,Arena.dispose,0
    Arena.dispose=function() drops=drops+1 end
    local function battle(fails)
        st={}
        host.ui._st,broken,said=st,false,nil
        local first=frame()
        if not fails then return first==true end
        broken=true
        local before=drops
        assert(frame()=="native" and said:find("simulated lost canvas",1,true),"hid an error")
        assert(drops==before+1,"a failed battle kept its graphics objects")
        broken,said=false,nil
        assert(frame()=="native" and not said and hooked==0,"tried a failed battle again")
        assert(host.bg.draw==keep.bg.draw,"a failed battle kept the game's functions")
        return first==true
    end
    assert(battle(true) and battle(true),"one error turned the scenes off for good")
    assert(battle() and battle(true) and battle(true),"a battle without an error did not clear the count")
    -- These two showed the scene before the error, and still count.
    assert(battle(true) and not battle(),"kept trying after three errors in a row")
    -- A venue gets one try in each battle, so one battle can't use up all three.
    loaded.battle=nil
    Battle=module("battle")
    st={}
    host.ui._st,broken=st,false
    local tries=0
    Arena.open=function() tries=tries+1;return false end
    assert(frame()=="native" and frame()=="native" and tries==1,"tried a failed venue again in the same battle")
    Arena.open,st=open,{}
    host.ui._st=st
    assert(frame()==true,"a failed venue outlasted its battle")
    Battle.leave()

    -- Regression tests for scissored DPI clears, neutral-colour shakes and
    -- drivers whose draw-call counter always reports zero.
    do
        local saveNewCanvas,saveSetCanvas,saveGetCanvas=g.newCanvas,g.setCanvas,g.getCanvas
        local saveSetScissor,saveDraw,saveNewMesh=g.setScissor,g.draw,g.newMesh
        local saveGetColor,saveGetShader,saveSetShader=g.getColor,g.getShader,g.setShader
        local saveTransformPoint,saveGetStats=g.transformPoint,g.getStats
        local saveNewTransform=env.love.math.newTransform
        local saveSidePic,savePresent,saveDisplayHp=host.ui.sidePic,host.anim.present,host.anim.displayHpRatio
        local saveStage,saveBallDraw=host.anim.stage,host.ball_open.draw
        local curCanvas,swatchCanvas,foeCanvas,curShader
        local scissors,swatchDraws,drawnTextures,sceneShaderUsed={},0,{},false
        local shiftX,fakeDraws=0,1
        local spriteImg={getDimensions=function() return 64,64 end}
        local uiCanvas={getFilter=noop,setFilter=noop,getDPIScale=function() return 1 end}
        g.newCanvas=function(w,h,opts)
            local dpi=opts and opts.dpiscale or 1
            local c={w=w,h=h,dpi=dpi,setFilter=noop,getDPIScale=function() return dpi end,release=noop}
            if w==4 and h==1 then swatchCanvas=c end
            if dpi>1 and not foeCanvas then foeCanvas=c end
            return c
        end
        g.setCanvas=function(c) curCanvas=c end
        g.getCanvas=function() return curCanvas end
        g.setScissor=function(x,y,w,h)
            if x then scissors[#scissors+1]={canvas=curCanvas,x=x,y=y,w=w,h=h} end
        end
        g.draw=function(obj)
            if curCanvas==swatchCanvas then swatchDraws=swatchDraws+1 end
            if obj and obj._tex then drawnTextures[obj._tex]=true end
            if curShader and curShader._scene then sceneShaderUsed=true end
        end
        local saveNewShader=g.newShader
        g.newShader=function(src)
            return {send=noop,release=noop,_scene=src and src:find("#define SCENE",1,true)~=nil}
        end
        g.newMesh=function()
            local m={}
            function m:setTexture(tex) self._tex=tex end
            function m:setVertexMap() end
            function m:release() end
            return m
        end
        g.getColor=function() return 1,1,1,1 end
        g.getShader=function() return nil end
        g.setShader=function(sh) curShader=sh end
        g.transformPoint=function() return shiftX,0 end
        g.getStats=function(out) out=out or {};out.drawcalls=fakeDraws;return out end
        env.love.math.newTransform=function() return {setMatrix=noop} end
        host.ui.sidePic=function() return {image=spriteImg} end
        host.anim.present=function() return {visible=true} end
        host.anim.displayHpRatio=function() return 1 end
        host.anim.stage=function() return {} end
        host.ball_open.draw=noop
        local battleCtx={ww=1280,wh=720,uiCanvas=uiCanvas}

        loaded.battle=nil
        Battle=module("battle")
        Battle.dispose()
        local bst={player={mon={},species=1},enemy={mon={},species=1}}
        host.ui._st=bst

        local function runBattleFrame(shakeOffset,drawsValue)
            curCanvas,scissors,swatchDraws,drawnTextures,sceneShaderUsed=uiCanvas,{},0,{},false
            fakeDraws=drawsValue
            shiftX=0
            assert(Battle.prepare(bst))
            shiftX=shakeOffset
            host.bg.draw()
            host.anim.beginParticleFrame()
            host.anim.drawParticles(0,99)
            host.ui.sidePic(false,false,1,0,false,0,bst.enemy.mon)
            if drawsValue>0 then fakeDraws=fakeDraws+1 end
            host.anim.drawParticles(101,199)
            host.ui.sidePic(true,false,1,0,false,0,bst.player.mon)
            if drawsValue>0 then fakeDraws=fakeDraws+1 end
            host.anim.drawParticles(201,999)
            host.ball_open.draw()
            host.ui.voiceoverDim()
            assert(present(noop,nil,battleCtx)==true)
        end

        -- 1) DPI-scaled scissor clear on a 4x layer must use unscaled canvas
        -- units and cover the recorded sprite bounds without double-scaling.
        runBattleFrame(0,1)
        runBattleFrame(0,1)
        local foeScissor
        for _,s in ipairs(scissors) do
            if s.canvas==foeCanvas then foeScissor=s;break end
        end
        assert(foeCanvas and foeCanvas.dpi==4,"expected 4x foe layer")
        assert(foeScissor,"expected scissored clear on foe layer")
        assert(foeScissor.x<=304 and foeScissor.x+foeScissor.w>=368
            and foeScissor.y<=120 and foeScissor.y+foeScissor.h>=184
            and foeScissor.x+foeScissor.w<=560 and foeScissor.y+foeScissor.h<=312,
            ("scissor double-scaled by DPI: %d,%d %dx%d"):format(
                foeScissor.x,foeScissor.y,foeScissor.w,foeScissor.h))

        -- 2) Earthquake (shake ~= 0) with neutral colour and no active shader
        -- still uses sceneShader and must refresh swatch.
        runBattleFrame(6,1)
        assert(sceneShaderUsed,"expected sceneShader during shake")
        assert(swatchDraws==1,"shake skipped refreshing swatch")

        -- 3) When getStats().drawcalls always reads 0, both captured layers
        -- and the UI canvas must still be treated as drawn. When the counter
        -- works (even starting from 0 before foe draws), an untouched UI
        -- canvas is still skipped.
        runBattleFrame(0,0)
        assert(drawnTextures[foeCanvas],"zero drawcall counter dropped foe layer")
        assert(drawnTextures[uiCanvas],"zero drawcall counter dropped uiCanvas")
        runBattleFrame(0,1)
        assert(drawnTextures[foeCanvas],"working counter dropped foe layer")
        assert(not drawnTextures[uiCanvas],"untouched uiCanvas was not skipped")

        -- The claimed frame bypasses the engine's present chain. Cathode
        -- gets the shaken arena, then the actors, then the complete picture.
        do
            local paint,start=g.draw,cards.begin
            local source,overlay,output={},{},{}
            local enabled,step=true,0
            local cathode={api=1,
                begin=function(ctx)
                    assert(ctx==battleCtx and curCanvas==uiCanvas and step==0)
                    step=1
                    if enabled then return source end
                end,
                behind=function(c)
                    assert(c==source and curCanvas==c and step==1 and sceneShaderUsed and not drawnTextures[foeCanvas])
                    step=2
                end,
                sprites=function(c)
                    assert(c==source and curCanvas==c and step==2 and drawnTextures[foeCanvas])
                    step=3
                    return overlay
                end,
                present=function(c,ctx,hud)
                    assert(c==source and ctx==battleCtx and curCanvas==uiCanvas and step==4 and hud==overlay)
                    step=5
                    return output
                end}
            mod.find=function(id) assert(id=="papermon");return {exports={cathode=cathode}} end
            cards.begin=function()
                assert(step==(enabled and 3 or 1) and curCanvas==(enabled and overlay or uiCanvas))
                step=4
            end
            g.draw=function(obj,x,y,angle)
                if obj==output then
                    assert(step==5 and curCanvas==uiCanvas and x==0 and y==0 and not angle)
                    step=6
                else paint(obj) end
            end
            runBattleFrame(6,1)
            assert(step==6,"Cathode missed a claimed battle frame")
            enabled,step=false,0
            runBattleFrame(0,1)
            assert(step==4 and curCanvas==uiCanvas,"disabled Cathode redirected a battle")
            mod.find,g.draw,cards.begin=nil,paint,start
        end

        -- 4) Another mod's wrapper installed on Anim.drawParticles BEFORE
        -- battle.lua loads must still run when no move is playing, and a
        -- leftover VM backdrop/fade must still paint when vm.active is false.
        local saveDrawParticles,saveVm=host.anim.drawParticles,host.anim._vm
        local wrapperCalls=0
        host.anim.drawParticles=function() wrapperCalls=wrapperCalls+1 end
        host.anim._vm={active=false}
        Battle.leave()
        Battle.dispose()
        loaded.battle=nil
        Battle=module("battle")
        runBattleFrame(0,1)
        assert(wrapperCalls==3,"pre-loaded drawParticles wrapper was skipped when idle")

        local hostCalls,bgDraws=0,0
        local makeHost=assert(load("return function(cb) return function(lo,hi) cb(lo,hi) end end",
            "@src/core/game3/battle/anim.lua"))()
        host.anim.drawParticles=makeHost(function() hostCalls=hostCalls+1 end)
        host.anim._vm={active=false,_animBgId=2,draw=function(_,lo,hi)
            if lo==0 and hi==-1 then bgDraws=bgDraws+1 end
        end}
        runBattleFrame(0,1)
        assert(bgDraws==1,"inactive VM with _animBgId skipped backdrop")

        hostCalls=0
        host.anim._vm={active=false}
        runBattleFrame(0,1)
        assert(hostCalls==0,"idle host drawParticles was not skipped")

        -- 5) Every pass over a sprite's layer, and the clear before the next
        -- frame, must cover all that the game drew there. It puts pixel
        -- (32,32) of a picture of any size at the sprite's place.
        host.anim._vm=nil
        local layerOf,spans,sent,present,image={},{},nil,{},{}
        local madeCanvas,count=g.newCanvas,0
        g.newCanvas=function(w,h,opts)
            local c=madeCanvas(w,h,opts)
            if c.dpi>1 then count=count+1;layerOf[c]=count==1 and "enemy" or "player" end
            return c
        end
        g.newShader=function() return {release=noop,send=function(_,key,value) if key=="span" then sent=value end end} end
        g.draw=function(obj,x,y,_,w,h)
            local side=layerOf[obj and obj._tex]
            if side then
                spans[#spans+1]={side=side,x=x,y=y,w=w,h=h,sent[1],sent[2],sent[1]+sent[3],sent[2]+sent[4]}
            end
        end
        host.anim.present=function(side) return present[side] or {visible=true} end
        host.ui.sidePic=function(back) return {image=image[back and "player" or "enemy"] or spriteImg} end
        Battle.leave()
        Battle.dispose()
        loaded.battle=nil
        Battle=module("battle")
        local sprites,gate=module("animated"),module("blackwhite")
        local saveOwn,saveFoe,saveAnimated=sprites.own.update,sprites.foe.update,gate.animated
        for _,sprite in ipairs({sprites.own,sprites.foe}) do
            sprite.update=function()
                sprite.box,sprite.spanW,sprite.spanH={foot=0,h=60,w=60,sink=0,rests={}},20,30
                sprite.full={image=spriteImg}
                return true
            end
        end
        -- What the host's drawing covers around the sprite's place, in the
        -- layer's pixels. Sharper sprites are drawn at twice the size.
        local function art(pres,w,h,twice)
            local x0,y0,x1,y1=math.huge,math.huge,-math.huge,-math.huge
            local scale,turn=(pres.scale or 1)*(twice and 2 or 1),pres.rotation or 0
            local sx,sy=scale*(pres.sx or 1)*(pres.hFlip and -1 or 1),scale*(pres.sy or 1)
            local l,t,r,b=-32,-32,w-32,h-32
            -- This one fills 20x30 pixels at the middle of the lower edge.
            if twice then l,t,r,b=-10,2,10+(pres.mosaic or 0),32 end
            for _,q in ipairs({{l,t},{r,t},{l,b},{r,b}}) do
                local x,y=q[1]*sx,q[2]*sy
                x,y=x*math.cos(turn)-y*math.sin(turn),x*math.sin(turn)+y*math.cos(turn)
                x0,y0,x1,y1=math.min(x0,x),math.min(y0,y),math.max(x1,x),math.max(y1,y)
            end
            local far=0
            for _,dx in pairs(pres.hShift or {}) do far=math.max(far,math.abs(dx)*(twice and 2 or 1)) end
            return {x0-far,y0,x1+far,y1}
        end
        local function check(label,pres,w,h,animated)
            gate.animated=function() return animated or false end
            local picture={getDimensions=function() return w,h end}
            present={enemy=pres,player=pres}
            image={enemy=picture,player=picture}
            spans={}
            runBattleFrame(0,1)
            local drew=spans
            spans={}
            -- The next frame has an ordinary sprite somewhere else.
            present,image={enemy={visible=true,ox=-40},player={visible=true,ox=40}},{}
            runBattleFrame(0,1)
            local area={}
            for side,at in pairs({enemy={176,40},player={72,80}}) do
                local box=art(pres,w,h,animated)
                local cy=at[2]
                if animated then
                    local pose=side=="player" and {body=64,lift=0,half=112-at[2]} or {body=64,lift=0,half=72-at[2]}
                    cy=112+Battle.middle(pres,pose)
                end
                local x,y=at[1]+(pres.ox or 0),cy+(pres.oy or 0)*(animated and 0 or 1)
                -- The layer has 160 more columns on each side, 112 rows above and 40 below.
                local left,top=math.max(-160,x+box[1]),math.max(-112,y+box[2])
                local right,bottom=math.min(400,x+box[3]),math.min(200,y+box[4])
                local passes=0
                for _,q in ipairs(drew) do
                    if q.side==side then
                        passes=passes+1
                        assert((q[1]<=left+.01 or q.x<=.01) and (q[3]>=right-.01 or q.x+q.w>=1279.9),label..": cut off the side of the "..side)
                        assert(q[2]<=top+.01 or q.y<=.01,label..": cut off the top of the "..side)
                        -- The bottom of a back view is hidden on purpose.
                        assert(q[4]>=bottom-.01 or q.y+q.h>=719.9 or side=="player",label..": cut off the bottom of the "..side)
                    end
                end
                assert(passes>0,label..": did not show the "..side)
                local wiped
                for _,s in ipairs(scissors) do
                    if layerOf[s.canvas]==side then wiped=s;break end
                end
                if wiped then
                    assert(wiped.x<=left+160 and wiped.y<=top+112 and wiped.x+wiped.w>=right+160 and wiped.y+wiped.h>=bottom+112,
                        label..": left old pixels of the "..side.." behind")
                    area[side]=wiped.w*wiped.h
                end
            end
            return area
        end
        local rows={}
        for y=-32,200 do rows[y]=(y%2==0 and 1 or -1)*30 end
        for _,animated in ipairs({false,true}) do
            local kind=animated and "sharper" or "original"
            local area=check(kind.." at rest",{visible=true},64,64,animated)
            assert(area.enemy and area.player and area.enemy<=92*92 and area.player<=92*92,kind..": cleared a whole layer for an ordinary sprite")
            for label,pres in pairs({
                turned={rotation=math.pi/4},["turned the other way"]={rotation=-math.pi/2,ox=9},["with shifted rows"]={hShift=rows},
                mirrored={hFlip=true},larger={scale=1.5},stretched={sx=1.6,sy=.5},["turned over"]={sx=-1.3,sy=-1.2},["in blocks"]={mosaic=15},moved={ox=-48,oy=-20},
            }) do
                pres.visible=true
                check(kind.." "..label,pres,64,64,animated)
            end
        end
        for _,size in ipairs({{64,128},{128,128},{96,96},{160,64},{32,96}}) do
            for label,pres in pairs({["at rest"]={},mirrored={hFlip=true},turned={rotation=1},["with shifted rows"]={hShift=rows},grown={scale=1.3,ox=-48}}) do
                pres.visible=true
                check(size[1].."x"..size[2].." "..label,pres,size[1],size[2])
            end
        end
        gate.animated=function() return true end
        present,image={},{}
        runBattleFrame(0,1)
        runBattleFrame(0,1)
        for _,s in ipairs(scissors) do
            assert(not layerOf[s.canvas] or s.w*s.h<=62*80,"cleared too much for an ordinary sharper sprite")
        end
        gate.animated=function() return false end

        -- The pictures of Unown's letters have species numbers of their own,
        -- but the game places all of them like the letter A.
        local center,asked=host.ui.battlerSpriteCenter,{}
        host.ui.battlerSpriteCenter=function(side,species,base) asked[species]=true;return center(side,species,base) end
        assert(Battle.prepare(bst))
        host.bg.draw();host.anim.beginParticleFrame();host.anim.drawParticles(0,99)
        host.ui.sidePic(false,false,413,0,false,0,bst.enemy.mon)
        host.ui.battlerSpriteCenter=center
        assert(asked[1] and not asked[413],"placed the clear for a letter of Unown by the wrong species")
        Battle.leave()

        -- A moved picture shifts a sprite within its layer.
        runBattleFrame(6,1)
        runBattleFrame(0,1)
        for _,s in ipairs(scissors) do assert(not layerOf[s.canvas],"trusted the bounds of a shaken sprite") end

        -- The game then swaps in a picture that did not come from sidePic.
        present={enemy={visible=true,monFrame=1},player={visible=true,monFrame=1}}
        runBattleFrame(0,1)
        present={}
        runBattleFrame(0,1)
        for _,s in ipairs(scissors) do assert(not layerOf[s.canvas],"trusted the size of a picture that was swapped") end

        -- A frame that drew nothing must not leave its bounds to a later one.
        local ask=host.ui.sidePic
        runBattleFrame(0,1)
        assert(Battle.prepare(bst))
        curCanvas,fakeDraws=uiCanvas,1
        host.bg.draw();host.anim.beginParticleFrame();host.anim.drawParticles(0,99)
        host.ui.sidePic(false,false,1,0,false,0,bst.enemy.mon)
        host.anim.drawParticles(101,199)
        Battle.leave()
        host.ui.sidePic=noop
        runBattleFrame(0,1)
        runBattleFrame(0,1)
        for _,s in ipairs(scissors) do assert(not layerOf[s.canvas],"cleared a doll with the bounds of an earlier sprite") end
        host.ui.sidePic=ask

        -- Another mod's back can show the whole body and tell where its feet are.
        -- It stands on the ground where a sharper sprite stands, at its own size,
        -- even through a frame the game skips it. FireRed's own back stays a close-up.
        do
            local Size=module("battlesize")
            local measure,asked=Size.measure,0
            local whole={getDimensions=function() return 64,64 end}
            Size.measure=function(image,again)
                if image==whole then asked=asked+1 end
                assert(again,"trusted an earlier measure of a picture another mod draws into")
                return {w=40,h=50,foot=0,rests={},sink=0}
            end
            local function screenRow(row)
                local at
                for _,q in ipairs(spans) do
                    if q.side=="player" then at=q.y+(row-q[2])*q.h/(q[4]-q[2]) end
                end
                return assert(at,"did not show the player's Pokemon")
            end
            present,image={},{}
            gate.animated=function() return true end
            spans={}
            runBattleFrame(0,1)
            local ground=screenRow(112)
            gate.animated=function() return false end
            local feet,back=67,true
            host.ui.sidePic=function(side)
                if side then return back and {image=whole,feet=feet} or nil end
                return {image=spriteImg}
            end
            Battle.leave()
            spans={}
            runBattleFrame(0,1)
            assert(math.abs(screenRow(80-32+feet)-ground)<.01,"a whole body did not stand on the ground")
            assert(asked==1,"did not measure a whole body")
            back=false
            spans={}
            runBattleFrame(0,1)
            assert(math.abs(screenRow(80-32+feet)-ground)<.01,"a whole body left the ground while the game skipped it")
            back,feet=true,nil
            spans={}
            runBattleFrame(0,1)
            assert(math.abs(screenRow(112)-720)<.01,"FireRed's own back was not a close-up")
            Size.measure,host.ui.sidePic=measure,ask
            Battle.leave()
        end

        -- The add-on's own buttons take the place of the game's text in its menu,
        -- but not of what the game writes once the menu is done.
        local saveCursor,saveFrames,saveFont=host.window.cursorPx,host.ui.drawMenuFrames,host.frlg_font.draw
        local wrote=0
        host.window.cursorPx,host.ui.drawMenuFrames=noop,noop
        host.frlg_font.draw=function() wrote=wrote+1 end
        assert(Battle.prepare(bst))
        host.bg.draw()
        host.battle_chrome.drawPanel("menu")
        host.frlg_font.draw("FIGHT",0,0)
        assert(wrote==0,"drew the game's own menu under the buttons")
        host.ui.voiceoverDim()
        host.frlg_font.draw("BAG",0,0)
        assert(wrote==1,"hid what the game wrote after its menu")
        Battle.leave()
        host.window.cursorPx,host.ui.drawMenuFrames,host.frlg_font.draw=saveCursor,saveFrames,saveFont

        sprites.own.update,sprites.foe.update,gate.animated=saveOwn,saveFoe,saveAnimated
        for _,sprite in ipairs({sprites.own,sprites.foe}) do sprite.box,sprite.spanW,sprite.spanH,sprite.full=nil,nil,nil,nil end

        host.anim.drawParticles,host.anim._vm=saveDrawParticles,saveVm
        Battle.leave()
        Battle.dispose()
        g.newCanvas,g.setCanvas,g.getCanvas=saveNewCanvas,saveSetCanvas,saveGetCanvas
        g.setScissor,g.draw,g.newMesh,g.newShader=saveSetScissor,saveDraw,saveNewMesh,saveNewShader
        g.getColor,g.getShader,g.setShader=saveGetColor,saveGetShader,saveSetShader
        g.transformPoint,g.getStats=saveTransformPoint,saveGetStats
        env.love.math.newTransform=saveNewTransform
        host.ui.sidePic,host.anim.present,host.anim.displayHpRatio=saveSidePic,savePresent,saveDisplayHp
        host.anim.stage,host.ball_open.draw=saveStage,saveBallDraw
    end

    Arena.dispose=dispose
    env.print,loaded.battle=nil,kept
    Battle.leave()
    cards.begin,cards.card,cards.message=begin,card,message
    Arena.draw,host.ui._st=draw,nil
end

-- The cards are drawn after the game's own bounce offsets have been restored.
do
    local fighter={mon={gender="M"},species=1}
    local st={player=fighter,enemy=fighter}
    local parts={
        ui={bounceOffset=host.ui.bounceOffset,picArgs=function(mon) return mon.species end},
        anim={shownBattler=host.anim.shownBattler,present=host.anim.present,
            displayHpRatio=function() return 1,10,10 end,displayExpRatio=function() return .5 end},
        pokemon={types=function() return {0} end,icon=noop},
        healthbox={shownAilment=noop,shouldShowCaughtMarker=noop},
        state={displayName=function() return "Test" end},LevelDisplay={visible=noop},
    }
    local top
    local graphics=setmetatable({},{__index=g})
    function graphics.newFont() return {hasGlyphs=function() return true end,getWidth=function() return 20 end} end
    function graphics.translate(_,y) top=y end
    local stub=setmetatable({love={graphics=graphics},require=function(name) return parts[name:match("[^.]+$")] end},{__index=_G})
    local cards=setfenv(assert(loadfile("mods/papermon_battles/battlecards.lua")),stub)(mod)
    cards.card(st,"player",12,14,0)
    assert(top==14,"the menu moved the player's HP card")
    cards.card(st,"enemy",1268,14,0)
    assert(top==15.5,"changed the opponent's HP card offset")
    -- On a small screen several sizes share a font. The game's own letters
    -- still differ in width, even for the same text.
    local name,asked,at="10/10",0,{}
    parts.state.displayName=function() return name end
    parts.frlg_font={measure=function(text) return #text*12 end,draw=function(text) at[#at+1]={text=text,x=top} end}
    function graphics.newFont() return {hasGlyphs=function() asked=asked+1 return false end} end
    function graphics.translate(x) top=x end
    cards=setfenv(assert(loadfile("mods/papermon_battles/battlecards.lua")),stub)(mod)
    cards.begin(.25)
    cards.card(st,"player",12,14,0)
    local drawn={}
    for _,q in ipairs(at) do if q.text==name then drawn[#drawn+1]=q.x end end
    -- The nickname starts at column 130. The HP is as wide as 68 columns at most, and ends at 384.
    assert(#drawn==2 and near(drawn[1],130) and near(drawn[2],384-math.min(68,65)),"a label took its width from another size")
    -- Texts are measured once, but not kept forever.
    local before=asked
    cards.card(st,"player",12,14,0)
    assert(asked==before,"measured the same labels again")
    for i=1,600 do name="N"..i;cards.card(st,"player",12,14,0) end
    name,before="N1",asked
    cards.card(st,"player",12,14,0)
    assert(asked>before,"kept the width of every text")
end

-- The add-on takes a battle only while Papermon draws the field in 3D, and
-- leaves it to a mod that hides the names and HP bars to show it its own way.
do
    local level,option,hud,quit=1,true,nil,nil
    local asked,left,disposed,failed=0,0,0,0
    local parts={["blackwhite.lua"]="return {blocks=function() return false end,close=function() end}",["battle.lua"]="return {prepare=function(st) return st() end,leave=function() LEFT() end,fail=function() FAILED() end,dispose=function() DISPOSE() end}"}
    local entry=setmetatable({love={graphics={isActive=function() return true end,getCanvasFormats=function() return {depth24=true} end}},
        require=function(name)
            assert(name=="src.render.Pipelines")
            return {level=function(id) assert(id=="papermon:hd") return level end}
        end},{__index=_G})
    entry.load=function(source,name)
        return setfenv(assert(load(source,name)),{LEFT=function() left=left+1 end,FAILED=function() failed=failed+1 end,DISPOSE=function() disposed=disposed+1 end})
    end
    setfenv(assert(loadfile("mods/papermon_battles/main.lua")),entry)({
        read=function(_,name) return parts[name] end,
        options={define=function(_,rows)
            for _,row in ipairs(rows) do
                if row.type=="toggle" then options[row.key]=row.default end
            end
            assert(options.pokedex_sizes==true)
        end,get=function() return option end},
        hooks={wrap=function(_,name,callback,priority)
            if name=="battle.status_hud_visible" then
                assert(priority>0,"a mod that loads later would go unheard")
                hud=callback
            elseif name=="core.quit_to_launcher" then
                quit=callback
            elseif name~="render.hud" and name~="input.pointer" and name~="input.step" and name~="ui.options.rows" then
                error("unexpected hook: "..tostring(name))
            end
        end}})
    local function ask() asked=asked+1 return true end
    local function shown() return true end
    assert(hud(shown,ask)==false and asked==1,"left its own battle scene")
    assert(hud(function() return false end,ask)==false and asked==1 and left==1,"took a battle from another mod")
    level=0
    assert(hud(shown,ask) and asked==1 and left==2,"took a battle while Papermon is off")
    level,option=1,false
    assert(hud(shown,ask) and asked==1 and left==3,"ignored its own switch")
    option=true
    entry.print=noop
    assert(hud(shown,error) and failed==1,"did not report an error to the battle")
    assert(hud(shown,ask)==false and asked==2,"one error turned the scenes off for good")
    local beforeLeft,beforeDisposed=left,disposed
    assert(quit and quit(function() return "done" end)=="done","did not delegate quit_to_launcher")
    assert(left==beforeLeft+1 and disposed==beforeDisposed+1,"did not leave and dispose battle on quit_to_launcher")
end

-- Where the launcher can import Black or White, battles stay in 2D without it
-- and the first one says what to import. Elsewhere the game's sprites do.
do
    local function start(os,installed,set)
        set=set or {}
        local h={now=100,sprites=set.sprites,drawn=0,fonts=0,looked=0,taken=0,passed=0,installed=installed,active=true,depth=0,queue={}}
        -- About as wide and tall as LÖVE's own font.
        local size
        local font={getHeight=function() return math.ceil(size*1.17) end,release=function() h.fonts=h.fonts-1 end,
            getWrap=function(_,text,limit)
                local lines={}
                for i=1,math.ceil(#text*size*.56/(limit*.93)) do lines[i]="" end
                return limit,lines
            end}
        local graphics={isActive=function() return true end,getCanvasFormats=function() return {depth24=true} end,
            newFont=function(px) h.fonts,size=h.fonts+1,px return font end,
            rectangle=function(_,x,y,w,height) h.box={x=x,y=y,w=w,h=height} end,
            printf=function(text) h.drawn=h.drawn+1 h.text=text end}
        for _,name in ipairs({"origin","setScissor","setShader","setBlendMode","setColor","setFont"}) do
            graphics[name]=noop
        end
        function graphics.push() h.depth=h.depth+1 end
        function graphics.pop() h.depth=h.depth-1 end
        local entry=setmetatable({love={graphics=graphics,timer={getTime=function() return h.now end}}},{__index=_G})
        entry.require=function(name)
            if name=="src.core.Platform" then return {detect=function() return {os=os} end} end
            if name=="src.core.game3.battle" then return {isActive=function() return h.active end} end
            if name=="src.core.game3.display" then return {planesBroken=set.broken} end
            if name=="src.render.Renderer" then
                assert(not set.broken,"asked a renderer the host has given up on")
                return {frameRects=function() return {uoy=h.place.gameY,uvph=h.place.gameHeight} end}
            end
            if name=="src.mods.ManagerState" then
                return {new=function() return {setOption=function(_,id,key,value)
                    assert(id=="papermon_battles" and key=="battle_sprites")
                    h.sprites=value
                end} end}
            end
            if name=="src.ui.game3.option_rows" then return {GROUPS=h.groups} end
            if name=="src.ui.game3.option_menu" then return h.page and {_pages={h.page}} or {} end
            assert(name=="src.render.Pipelines")
            return {level=function() return set.level or 1 end}
        end
        entry.load=function(source,name)
            if name:find("battle.lua",1,true) then
                return function() return {prepare=function() h.taken=h.taken+1 return true end,leave=noop,dispose=noop} end
            end
            return setfenv(assert(load(source,name)),entry)
        end
        local hooks={}
        setfenv(assert(loadfile("mods/papermon_battles/main.lua")),entry)({
            read=function(_,name)
                local file=assert(io.open("mods/papermon_battles/"..name,"rb"))
                local source=file:read("*a")
                file:close()
                return source
            end,
            -- The host answers nil for a version outside the manifest's range.
            packs={info=function(_,importer,pack)
                assert(importer=="gen5_bw" and pack=="battle_sprites")
                h.looked=h.looked+1
                if h.installed then return {version="1.0.0"} end
                return nil,"missing or out of range"
            end},
            options={define=function(_,rows)
                for _,row in ipairs(rows) do
                    if row.key=="battle_sprites" then h.schema=row end
                end
            end,get=function(_,key)
                if key~="battle_sprites" then return set.option~=false end
                return h.sprites or h.schema.default
            end},
            hooks={wrap=function(_,name,callback,priority)
                hooks[name]=callback
                assert(name~="render.hud" or priority==1000,"another mod could cover the message")
            end}})
        -- The keys and the touch buttons queue a press, and the host may find a
        -- controller's press only when it looks. The game gets what is left.
        function h.press(...)
            h.queue={...}
            local game={input={pressQueue=h.queue,pollPads=function() h.queue[#h.queue+1]=h.pad h.pad=nil end}}
            hooks["input.step"](noop,game,1/60)
            if h.pad then game.input.pollPads() end
            return table.concat(h.queue," ")
        end
        function h.battle(st) return hooks["battle.status_hud_visible"](function() return true end,st or {}) end
        function h.view(width,height)
            local scale=math.min(width/240,height/160)
            return {width=width,height=height,gameX=(width-240*scale)/2,gameY=(height-160*scale)/2,
                gameWidth=240*scale,gameHeight=160*scale,scale=scale}
        end
        function h.hud(width,height)
            local before=h.drawn
            -- The host's own viewport is off by some rows in a tall window.
            local view=h.view(width or 1280,height or 720)
            h.place=h.view(width or 1280,height or 720)
            if not set.broken and view.height>view.width then view.gameY=view.gameY*.6 end
            hooks["render.hud"](function() h.passed=h.passed+1 end,
                {},view)
            assert(h.depth==0,"left the graphics stack changed")
            return h.drawn>before
        end
        function h.tap(x,y,phase)
            return hooks["input.pointer"](function() return "passed" end,nil,{phase=phase or "pressed",x=0,y=0,gameX=x,gameY=y})
        end
        function h.menu(value)
            h.groups={{members={"other"}},{members={"papermon_battles:battle_scenes"}}}
            local rows=hooks["ui.options.rows"](function() return {{id="other",value=function() return "ON" end},
                {id="papermon_battles:battle_scenes",value=function() return value or "ON" end,
                    step=function() value=value=="OFF" and "ON" or "OFF" return true end},{id="last"}} end,{})
            assert(rows[1].value()=="ON" and rows[#rows].id=="last" and #h.groups[1].members==1)
            local members=table.concat(h.groups[2].members," ")
            for i=2,#rows-1 do assert(members:find(rows[i].id,1,true),"a row is outside the PAPERMON group") end
            return rows
        end
        function h.option(value) return h.menu(value)[2].value() end
        h.quit=function() return hooks["core.quit_to_launcher"](noop) end
        return h
    end

    local canImport=setfenv(assert(loadfile("mods/papermon_battles/blackwhite.lua")),_G)({}).canImport
    for _,os in ipairs({"Windows","OS X","Linux","Android","UWP"}) do
        assert(canImport(os),os.." can import")
        local h=start(os,false)
        assert(not h.hud(),"spoke before a battle")
        assert(h.battle()==true and h.taken==0,"took a battle without the import on "..os)
        assert(h.hud() and h.text:find("Black or White",1,true) and h.text:find("Extra Importers",1,true)
            and h.text:find("untrimmed NDS dump",1,true) and h.text:find("BATTLE SPRITES to ORIGINAL",1,true),"no message on "..os)
        assert(h.option("ON")=="NEEDS IMPORT" and h.option("OFF")=="OFF")
        local choices=h.schema.choices
        assert(#choices==2 and choices[1][2]=="animated" and choices[2][2]=="original","the mod list lacks a choice of sprites")
        h=start(os,true)
        assert(h.battle()==false and h.taken==1 and not h.hud(),"ignored the import on "..os)
        assert(h.option("ON")=="ON")
    end
    for _,os in ipairs({"iOS","NX","PS4","Unknown","Something new"}) do
        assert(not canImport(os),os.." can't import")
        for _,installed in ipairs({false,true}) do
            local h=start(os,installed)
            assert(h.battle()==false and h.taken==1 and not h.hud(),"locked out "..os)
            assert(h.option("ON")=="ON")
        end
    end
    assert(not canImport(nil),"an unnamed platform can import")

    -- The message goes away by itself, frees its font and never comes back.
    local h=start("Linux",false)
    local st={}
    h.battle(st)
    h.battle(st)
    assert(h.looked==1,"looks for the import in every frame")
    assert(h.hud() and h.hud(480,320) and h.fonts==1,"leaked a font on a resize")
    h.now=114.9
    assert(h.hud())
    h.now=115.1
    assert(not h.hud() and h.fonts==0,"the message stays")
    assert(h.battle()==true and not h.hud(),"nags in every battle")
    assert(h.passed==5,"swallowed another mod's HUD")

    -- SELECT closes it without reaching the game, where it would swap moves.
    -- Other buttons and later presses of SELECT are the game's.
    for _,pad in ipairs({false,true}) do
        h=start("Linux",false)
        assert(h.press("select")=="select")
        h.battle()
        assert(h.press("select")=="select" and h.hud(),"closed the message before it was there")
        assert(h.press("a","up")=="a up" and h.hud(),"took another button")
        if pad then h.pad="select" end
        assert(h.press("a",not pad and "select" or nil)=="a","SELECT also reached the game")
        assert(not h.hud() and h.fonts==0,"SELECT did not close the message")
        assert(h.press("select")=="select","kept taking SELECT")
        h.battle()
        assert(not h.hud())
    end

    -- It goes when its battle ends, and takes no press or tap after that.
    for _,last in ipairs({"hud","press","tap"}) do
        h=start("Linux",false)
        h.battle()
        assert(h.hud())
        h.active=false
        if last=="press" then assert(h.press("select")=="select","took SELECT outside a battle") end
        if last=="tap" then assert(h.tap(640,268)=="passed","took a tap outside a battle") end
        assert(not h.hud() and h.fonts==0,"the message outlives its battle")
        h.active=true
        h.battle()
        assert(not h.hud(),"the message came back in the next battle")
    end
    h=start("Android",false)
    assert(h.tap(640,268)=="passed")
    h.battle()
    h.hud()
    assert(h.tap(5,700)=="passed" and h.tap(640,268,"moved")=="passed" and h.hud(),"took a tap elsewhere")
    assert(h.tap(640,268)==true and not h.hud() and h.fonts==0,"a tap did not close the message")
    assert(h.tap(640,268)=="passed","kept taking taps")

    -- It stays in the window and clear of both status panels and the menu.
    for _,broken in ipairs({false,true}) do
        h=start("Linux",false,{broken=broken})
        h.battle()
        for _,at in ipairs({{480,320},{640,360},{844,390},{960,640},{1280,720},{1920,1080},{480,640},{390,844},{1080,2340}}) do
            assert(h.hud(at[1],at[2]))
            local view,box=h.view(at[1],at[2]),h.box
            local name=at[1].."x"..at[2]
            assert(box.x>=0 and box.y>=0 and box.x+box.w<=at[1],"the message leaves the window at "..name)
            assert(box.y+box.h<=view.gameY or box.y>=view.gameY+45*view.scale and box.y+box.h<=view.gameY+74*view.scale,
                "the message covers a status panel at "..name)
            if view.gameY>200 then assert(view.gameY-box.y-box.h<at[1]/20,"the message drifts from the picture at "..name) end
        end
    end

    -- Battles that never have a scene don't use it up.
    for _,kind in ipairs({"double","safari","facility","ghostBattle","oldManTutorial","pokedude","link","multi"}) do
        h=start("Linux",false)
        assert(h.battle({[kind]=true})==true and h.taken==0 and not h.hud(),"spoke in a battle without a scene: "..kind)
        h.battle()
        assert(h.hud(),"used the message up in a battle without a scene: "..kind)
    end
    h=start("Linux",false)
    h.battle()
    h.hud()
    h.quit()
    assert(h.fonts==0,"kept the font after quitting")

    -- An import that turns up later brings the scenes back, from the next battle.
    h=start("Linux",false)
    st={}
    h.battle(st)
    h.installed=true
    assert(h.battle(st)==true and h.hud(),"changed the picture in the middle of a battle")
    assert(h.battle()==false and h.taken==1 and not h.hud(),"ignored a later import")
    h.battle()
    assert(h.option("ON")=="ON" and h.looked==2,"keeps looking for an import it has")

    -- The game's own sprites need no import, so nothing asks for it or looks.
    for _,os in ipairs({"Linux","Android","iOS"}) do
        for _,installed in ipairs({false,true}) do
            h=start(os,installed,{sprites="original"})
            assert(h.battle()==false and h.taken==1 and not h.hud(),"original sprites wait for an import on "..os)
            local rows=h.menu()
            assert(#rows==4 and rows[2].value()=="ON" and rows[3].value()=="ORIGINAL")
            assert(h.looked==0,"looked for an import it doesn't use")
            h=start(os,installed)
            assert(h.schema.default=="animated" and h.menu()[3].value()=="ANIMATED")
        end
    end

    -- The menu offers them while battles wait for the import.
    h=start("Linux",false)
    local rows=h.menu()
    assert(#rows==5 and rows[2].value()=="NEEDS IMPORT" and rows[4].label:find("ORIGINAL",1,true) and not rows[4].value)
    assert(#h.menu("OFF")==4,"offered original sprites with the scenes off")
    -- The offer follows both settings on the open page. The cursor stays on its
    -- row, or goes to BATTLE SPRITES when the offer it was on is taken.
    for _,first in ipairs({"animated","original"}) do
        h=start("Linux",false,{sprites=first})
        rows=h.menu()
        h.page={rows=rows,index=3}
        local function is(count,index,state,choice)
            assert(#rows==count and rows[#rows].id=="last" and h.page.index==index and rows[2].value()==state
                and rows[3].value()==choice,"the open page is out of step")
        end
        if first=="original" then
            is(4,3,"ON","ORIGINAL")
            assert(rows[3].step())
        end
        is(5,3,"NEEDS IMPORT","ANIMATED")
        h.page.index=4
        assert(rows[4].step() and h.sprites=="original")
        is(4,3,"ON","ORIGINAL")
        assert(rows[3].step() and h.sprites=="animated")
        is(5,3,"NEEDS IMPORT","ANIMATED")
        assert(rows[3].step())
        is(4,3,"ON","ORIGINAL")
        assert(rows[3].step())
        h.page.index=2
        assert(rows[2].step())
        is(4,2,"OFF","ANIMATED")
        assert(rows[2].step())
        is(5,2,"NEEDS IMPORT","ANIMATED")
    end

    -- A change counts from the next battle, in both directions.
    h=start("Linux",false)
    st={}
    h.battle(st)
    h.sprites="original"
    assert(h.battle(st)==true and h.hud(),"changed the picture in the middle of a battle")
    assert(h.battle()==false and not h.hud(),"ignored the change in the next battle")
    st={}
    h.battle(st)
    h.sprites="animated"
    assert(h.battle(st)==false,"left the scene in the middle of a battle")
    assert(h.battle()==true and not h.hud(),"ignored the change back")

    -- With the scenes or Papermon off, there is nothing to say.
    h=start("Linux",false,{option=false})
    assert(h.battle()==true and not h.hud() and h.looked==0)
    h=start("Linux",false,{level=0})
    assert(h.battle()==true and not h.hud() and h.looked==0)
end

-- The light follows the hour that Papermon draws, and stays full without one.
do
    local hour
    local papermon={exports={timeOfDay={api=1,hours=function() return hour end}}}
    local daylight=setfenv(assert(loadfile("mods/papermon_battles/daylight.lua")),env)({find=function() return papermon end})
    assert(not daylight())
    for at,light in pairs({[12]=1,[18]=.9,[23]=.39,[3]=.39,[6]=.94,[16.5]=.95,[6.75]=.97}) do
        hour=at
        assert(near(daylight()[1],1-light),"wrong light at "..at)
    end
    hour=nil
    assert(not daylight(),"crashed or returned shade for nil hour")
    papermon=nil
    assert(not daylight())
end

-- A Pokémon keeps its feet on the ground while it shrinks into its ball or
-- grows out of it. A jump or a fall at full size stays as the game wants it.
do
    local drop=module("battle").drop
    local function feet(pres) return -32*(pres.scale or 1)+32-(pres.oy or 0)-drop(pres,32) end
    for u=0,1,.1 do
        assert(math.abs(feet({scale=math.max(.01,1-u)}))<1e-9,"a Pokémon that is called back leaves the ground")
        assert(math.abs(feet({scale=.16+.84*u,oy=16*(1-u)}))<1e-9,"a Pokémon leaves the ground beside its ball")
    end
    -- The sharper sprites have a larger picture. A ball in the air pulls the
    -- middle of a foe up to where the game holds it.
    local middle=module("battle").middle
    for u=0,1,.1 do
        local scale=.16+.84*u
        assert(near(middle({scale=scale,oy=16*(1-u)},{body=60,lift=10}),-70*scale),"a sharper sprite leaves the ground")
    end
    assert(middle({oy=-20},{body=60,lift=10})==-90 and middle({oy=64},{body=60,lift=10,sinks=1.5})==26)
    assert(middle({},{body=60,lift=10,air=30})==-70)
    assert(near(middle({scale=.01},{body=60,lift=10,air=30}),-30),"a foe misses the ball that catches it")
    -- A move that squashes a Pokémon makes up for FireRed's smaller picture.
    for _,sy in ipairs({.1,.5,.9}) do
        assert(near(middle({sy=sy,oy=25*(1-sy)},{body=60,lift=0,half=25}),-60*sy),"a squashed Pokémon leaves the ground")
    end
    assert(middle({sy=1.5,oy=24},{body=60,lift=0,half=25})==-90,"a stretched Pokémon sinks into the ground")
    for _,oy in ipairs({-20,0,24}) do assert(drop({scale=1,oy=oy},32)==0 and drop({oy=oy},32)==0,"changed a jump or a fall") end
end

-- The trainer stays in the picture until the ball is thrown, 32 frames into a
-- slide of 50, and then leaves it without turning back.
do
    local Battle=module("battle")
    local function at(frame) return 165+(80-72-120*frame/50+Battle.lean(-120*frame/50,78))*4.6 end
    assert(at(0)==165+8*4.6 and at(32)>at(0)-70,"the throw is out of sight")
    for frame=1,50 do assert(at(frame)<at(frame-1),"stepped back into the picture") end
    assert(at(50)<-32*4.6,"still in the picture after the throw")
    assert(Battle.lean(240,78)==0)
end

-- A mod may animate the game's own sprites. The first picture of a Pokémon
-- sets its size, so it does not grow and shrink with every frame.
do
    local Battle,Size=module("battle"),module("battlesize")
    local measure,sidePic,ground=Size.measure,host.ui.sidePic,host.bg.terrainId
    local measured,frame=0,0
    host.bg.terrainId=function() return 0 end
    Size.measure=function(image) measured=measured+1 return {w=40,h=image,foot=0,rests={},sink=0} end
    host.ui.sidePic=function() frame=frame+1 return {image=40+frame} end
    local enemy={mon={personality=254},species=742}
    local st={player={mon={}},enemy=enemy}
    local function draw(form,shiny,pid)
        assert(Battle.prepare(st))
        host.anim.beginParticleFrame()
        host.ui.sidePic(false,true,enemy.species,form or 0,shiny or false,pid or enemy.mon.personality,enemy.mon)
    end
    for _=1,16 do draw() end
    assert(measured==1,"measured every frame of an animated sprite")
    -- Male and female Meowstic can have different pictures in the same species slot.
    enemy.mon={personality=1}
    draw()
    draw()
    assert(measured==2,"reused the previous opponent's size after a switch")
    draw(0,false,254)
    assert(measured==3,"missed a change of personality during Transform")
    enemy.mon={personality=254}
    draw()
    assert(measured==4,"missed a new opponent with the same personality")
    Battle.leave()
    draw()
    assert(measured==5,"kept the sprite size after leaving battle")
    enemy.species=385
    draw()
    assert(measured==6,"missed a species change")
    draw(1)
    draw(1)
    assert(measured==7,"missed a form change or measured it twice")
    draw(1,true)
    assert(measured==8,"missed a shiny sprite change")
    -- An error in the middle of the game's own drawing must not reach it.
    local said
    env.print=function(message) said=message end
    Size.measure=function() measured=measured+1;error("simulated lost canvas") end
    enemy.species=25
    draw()
    draw()
    assert(measured==9 and said:find("simulated lost canvas",1,true),"measured a broken sprite every frame")
    env.print=nil
    Battle.leave()
    Size.measure,host.ui.sidePic,host.bg.terrainId=measure,sidePic,ground
end

-- At each spot, one metre projects to the distance from the horizon to
-- the ground divided by the camera height. Both sides use the same curve.
do
    local Size,Arena=module("battlesize"),module("arena")
    host.pokedex_data.getEntry=function(species) return {heightDm=species} end
    local box,wide={w=40,h=50},{w=640,h=50}
    local function check(side,row,cap,width,fixed)
        local pixels=(row-Arena.horizon)/Arena.eye
        for _,pair in ipairs({{.2,.56},{.3,.615},{1,1},{1.1,1.08},{1.65,1.52},{2,1.8}}) do
            local metres,height=pair[1],pair[2]*pixels
            assert(near(Size.tall(side,metres),height),"wrong height at "..metres.." m")
            assert(near(Size.fit(side,metres*10,box)*box.h,height),"wrong sprite scale at "..metres.." m")
        end
        local last=0
        for tenths=1,145 do
            local tall=Size.fit(side,tenths,box)*box.h
            assert(tall<=cap and (tall>last or tall==cap),"wrong size at "..tenths/10 .." m")
            last=tall
        end
        for _,metres in ipairs({6.5,8.8}) do
            assert(Size.tall(side,metres)==cap and Size.fit(side,metres*10,box)*box.h==cap)
        end
        assert(Size.fit(side,88,wide)*wide.w==width,"wrong width limit")
        assert(not Size.fit(side,0,box) and not Size.fit(side,nil,box) and not Size.fit(side,17),"invented a size")
        options.pokedex_sizes=false
        for _,species in ipairs({0,2,11,88}) do
            assert(near(Size.fit(side,species,box)*box.h,fixed),"changed the fixed sprite height")
        end
        assert(Size.fit(side,2,wide)*wide.w==width and not Size.fit(side,2))
        options.pokedex_sizes=true
        assert(near(Size.fit(side,3,box)*box.h,.615*pixels))
    end
    check(Size.foe,430,315,400,175.89104230941)
    check(Size.own,622,450,560,318.53356573250)
    assert(near(Size.fit(Size.own,88,{w=96,h=70})*70,560*70/96),"Onix back should be width limited")
    -- A body with one foot toward the viewer rests on all of its lower edge.
    -- An arm high above the ground does not count.
    local data={getDimensions=function() return 64,64 end,release=noop}
    function data.mapPixel(_,visit)
        for y=0,63 do for x=0,63 do
            local solid=y>=20 and y<=47 and x>=10 and x<=25 or y>=48 and y<=51 and x>=14 and x<=17
                or y>=24 and y<=27 and x>=26 and x<=41
            visit(x,y,1,1,1,solid and 1 or 0)
        end end
    end
    -- Native sprites have to be drawn to a temporary canvas before measuring.
    local previous,canvas={},{}
    local active,releases,retired=previous,0,0
    local graphics=setmetatable({
        newCanvas=function() return canvas end,
        setCanvas=function(c) active=c end,
        draw=function() assert(active==canvas) end,
        pop=function() active=previous end,
    },{__index=function() return noop end})
    function canvas:newImageData()
        assert(active~=self,"cannot read an active canvas")
        return setmetatable({release=function() releases=releases+1 end},{__index=data})
    end
    function canvas:release()
        assert(active==previous,"released the sprite target before restoring the scene")
        retired=retired+1
    end
    local loader=setmetatable({love={graphics=graphics}},{__index=env})
    local native=setfenv(assert(loadfile("mods/papermon_battles/battlesize.lua")),loader)(mod,module)
    local image={getWidth=function() return 64 end,getHeight=function() return 64 end}
    local measured=native.measure(image)
    assert(measured.w==32 and native.measure(image)==measured and releases==1 and retired==1)
    local scan=data.mapPixel
    data.mapPixel=function() error("simulated scan failure") end
    local ok,err=pcall(native.measure,{getWidth=image.getWidth,getHeight=image.getHeight})
    data.mapPixel=scan
    assert(not ok and err:find("simulated scan failure",1,true) and releases==2 and retired==2)

    local found=Size.box(data)
    assert(found.w==32 and found.h==32,"measured the empty edge of a sprite")
    assert(#found.rests==8 and found.sink==3 and found.foot==12,"wrong place on the ground")
end

-- An imported sprite plays its opening once, then repeats the rest.
do
    local Animated=module("animated")
    local s={durations={10,20,30},loopStartFrame=1,cycleTicks=60}
    local at={[0]=0,[9]=0,[10]=1,[29]=1,[30]=2,[59]=2,[60]=1,[79]=1,[80]=2,[110]=1}
    for tick,frame in pairs(at) do assert(Animated.index(s,tick)==frame,"frame at "..tick) end
    -- A pose moves on to the next one in its last eight ticks.
    s.kind,s.frames="frames",3
    for _,q in ipairs({{5,0,1,3/8},{10,1,2,0},{24.5,1,2,2.5/8},{59,2,1,7/8},{64,1,2,0}}) do
        local from,to,part=Animated.between(s,q[1])
        assert(from==q[2] and to==q[3] and near(part,q[4]),"in-between pose at "..q[1])
    end
    -- Parts that change at different times share a pace.
    local ticks={4,1,3,2,2,3,1,4,4,1}
    assert(Animated.steady({durations={6,6,1,6}})==nil and Animated.steady({durations=ticks})==5)
    assert(Animated.pace({},100)==6)
    local from,to,part=Animated.between({pace=6},15)
    assert(from==12 and to==18 and near(part,.5))
    local track={intro=5,period=10,runs={5,1,4,2,6,3}}
    at={[0]=1,[4]=1,[5]=2,[8]=2,[9]=3,[14]=3,[15]=2,[19]=3}
    for tick,state in pairs(at) do assert(Animated.state(track,tick)==state,"part at "..tick) end
    -- Feet that stay put stand on the ground, even when a tail hangs lower. A
    -- jump comes back to it. Wings that never rest keep above it.
    assert(Animated.ground({{6,30},{2,6},{5,10}})==6)
    assert(Animated.ground({{0,30},{12,5},{25,5},{12,5}})==0)
    assert(Animated.ground({{27,10},{20,10},{9,10},{0,10}})==0)
    assert(Animated.ground({})==nil)
    -- Without the import FireRed's own sprite is used.
    assert(Animated.own.update({mon={}},6)==false and Animated.foe.update({mon={}},6)==false)
end

-- A pack lookup reparses every entry in the import. Look up a variant only
-- when the requested sprite changes, even when the variant or pack is absent.
do
    local clock,requests,reads,paints=0,{},0,0
    local packs={}
    function packs:entry(_,_,id)
        requests[#requests+1]=id
        if id=="normal/006/back/female" or id:find("/007/") then return end
        return {sprite={width=2,height=2,frames=2,columns=2,durations={6,6}}}
    end
    function packs:read(_,_,id) reads=reads+1;return id end
    local sheetW,sheetH=4,2
    local texture={getWidth=function() return sheetW end,getHeight=function() return sheetH end,
        getDimensions=function() return sheetW,sheetH end,setFilter=noop,setWrap=noop,setViewport=noop,release=noop,newImageData=noop}
    local graphics=setmetatable({
        getRendererInfo=function() return "OpenGL ES" end,
        newImage=function() return texture end,newQuad=function() return texture end,newCanvas=function() return texture end,
        draw=function() paints=paints+1 end,
    },{__index=function() return noop end})
    local stub={graphics=graphics,timer={getTime=function() return clock end},
        filesystem={newFileData=function() return texture end},
        image={newImageData=function() return {getPixel=function() return 1,1,1,1 end,setPixel=noop,release=noop} end}}
    local function requireHost(name)
        if name:match("pokemon$") then return {national=function(sp) return sp end} end
        return {picArgs=function(b,sp) return sp,b.shiny,0,b.mon end}
    end
    local function part(name)
        if name=="battlesize" then return {box=function() return {} end} end
    end
    local loader=setmetatable({love=stub,require=requireHost},{__index=_G})
    local side=setfenv(assert(loadfile("mods/papermon_battles/animated.lua")),loader)({packs=packs},part).own
    local fighter={mon={gender="F"}}
    for i=1,60 do assert(side.update(fighter,25)) end
    assert(#requests==1 and requests[1]=="normal/025/back/female" and reads==1)
    assert(paints==1,"repainted a held pose")
    side.copy()
    side.copy()
    assert(paints==2,"copies must use their own cached pose")
    clock=.11
    assert(side.update(fighter,25) and paints==3,"missed a new pose")
    fighter.mon.gender="M"
    assert(side.update(fighter,25) and requests[2]=="normal/025/back")
    fighter.shiny=true
    assert(side.update(fighter,25) and requests[3]=="shiny/025/back" and paints==5,"reused a previous sprite")
    fighter.shiny,fighter.mon.gender=false,"female"
    for i=1,60 do assert(side.update(fighter,6)) end
    assert(#requests==5 and requests[4]=="normal/006/back/female" and requests[5]=="normal/006/back" and reads==4)
    for i=1,60 do assert(not side.update(fighter,7)) end
    assert(#requests==7 and reads==4,"retried a missing import every frame")

    -- Five adjoining back poses, like Squirtle's sheet. A half-pixel origin
    -- puts every sample between columns, including the previous pose's edge.
    function packs:entry()
        return {sprite={width=39,height=43,frames=5,columns=5,durations={5,5,5,5,5}}}
    end
    side.dispose()
    sheetW,sheetH=195,43
    local left,top,column
    function graphics.translate(x,y) left,top=x,y end
    function texture:setViewport(x) column=x end
    assert(side.update(fighter,7,0) and side.update(fighter,7,5))
    assert(column==78 and left*2==44 and top*2==85,"back pose samples between columns")
    side.copy()
    assert(column==78 and left==12 and top==21,"effect copy samples between columns")
    sheetW,sheetH=4,2

    -- On desktop the two poses repeat forever at different ticks. A move
    -- that was still in progress when we skipped ahead cannot be reused.
    clock=0
    function graphics.getRendererInfo() return "OpenGL" end
    function graphics.getCanvasFormats() return {rgba16f=true} end
    function graphics.newShader() return {send=noop} end
    function packs:entry() return {sprite={cycleCapped=true,partsEntry="parts",partsPalette="normal"}} end
    local track={intro=0,period=12,runs={6,1,6,2},states={1,0,0,2,2,1,0,0,0, 1,0,0,2,2,2,0,0,0}}
    function packs:metadata()
        return {format="gen5-parts",version=1,width=3,height=2,atlasWidth=4,atlasHeight=2,
            palettes={normal={0,0,0,0,255,255,255,255}},tracks={track},pieces={0,0,2,2,0,0,2,0,2,2,2,0}}
    end
    local solves,created,samples=0,0,{}
    local tween={capacity=3,pose=function() return texture end}
    function tween.ways() created=created+1;return {} end
    function tween.solver()
        return function(_,_,ways,rest)
            solves=solves+1
            ways.ready=false
            rest()
            rest()
            ways.ready=true
        end
    end
    function tween.draw(_,_,ways,t)
        assert(t==0 or ways.ready,"drew an unfinished move")
        samples[#samples+1]=t
    end
    local function animated(name) return name=="tween" and tween or part(name) end
    side=setfenv(assert(loadfile("mods/papermon_battles/animated.lua")),loader)({packs=packs},animated).own
    local function step(tick,species)
        clock=tick/60
        assert(side.update(fighter,species) and side.full.glides)
    end
    -- One second at 120 Hz gives 30 pictures. Each six-tick move still
    -- takes a tenth of a second and has two in-between pictures.
    for i=0,119 do step(i/2,25) end
    assert(left*2==62 and top*2==126,"desktop parts sample between columns")
    assert(#samples==30,"did not limit sprite animation to 30 fps")
    for i,t in ipairs(samples) do assert(near(t,(i-1)%3/3),"changed the speed of a move") end
    for tick=60,120 do step(tick,25) end
    assert(solves==2 and created==2,"solved a repeated pair of poses again")
    track.period,track.runs=24,{6,1,6,2,6,3,6,4}
    for i=1,18 do track.states[i+18]=track.states[i] end
    step(121,6)
    for _,tick in ipairs({134,122,128,140,146,153,159}) do step(tick,6) end
    assert(solves>5 and created==tween.capacity,"kept growing the motion cache or reused another sprite")
end
assert(near(module("arena").project(0,1.9,9),640))

-- Distinctly tinted/varied hall props use unique cache keys, and palm coconuts face outward.
do
    local keys={}
    local props={
        form=function(name) keys[name]=true; return name end,
        rnd=function() return 0 end,
        shrub=noop,
        tuft=noop,
    }
    local halls=assert(loadfile("mods/papermon_battles/arenahalls.lua"))({},function(name)
        if name=="arenarooms" then return setmetatable({},{__index=function() return noop end}) end
        if name=="arenaprops" then return props end
        if name=="arenagyms" or name=="arenajohto" then return noop end
    end)
    for _,hallName in ipairs({"indoors","office","works"}) do halls[hallName].place(noop) end
    assert(keys.terracotta_pot and keys.white_pot,"hall pots must not share a cache key")
    assert(keys.machine0_0 and keys.machine0_1,"works machines must distinguish parity variants")

    local forms=module("arenaforms")
    local palm=forms.palm(1)
    local bend=.16+.10*forms.hash(1,1)
    local centres={}
    for i=1,3 do
        local a=i*2.1
        centres[i]={bend+math.sin(a)*.03,.7675,math.cos(a)*.03}
    end
    local count=0
    for i=1,#palm.indices,3 do
        local a,b,c=palm.vertices[palm.indices[i]],palm.vertices[palm.indices[i+1]],palm.vertices[palm.indices[i+2]]
        if a[7]==0 and b[7]==0 and c[7]==0 and a[2]>=.73 and a[2]<=.81 then
            local mx,my,mz=(a[1]+b[1]+c[1])/3,(a[2]+b[2]+c[2])/3,(a[3]+b[3]+c[3])/3
            local best,bestd=nil,1e9
            for _,ct in ipairs(centres) do
                local d=(mx-ct[1])^2+(my-ct[2])^2+(mz-ct[3])^2
                if d<bestd then best,bestd=ct,d end
            end
            local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
            local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
            local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
            assert(nx*(mx-best[1])+ny*(my-best[2])+nz*(mz-best[3])>0,"palm coconut face inverted")
            assert(a[4]*(mx-best[1])+a[5]*(my-best[2])+a[6]*(mz-best[3])>0,"palm coconut smooth normal inverted")
            count=count+1
        end
    end
    assert(count>0,"missing palm coconut triangles")
end

-- Performance & cache-invalidation regression tests for battle scenes.
do
    -- 1. Arena dirty-checks uniforms and caches hasUniform without stale values
    -- on camera move, in-place shade mutation, resize, venue switch, or dispose.
    local sends,hasU={},0
    local function countSend(_,name,value)
        sends[name]=(sends[name] or 0)+1
        if type(value)=="table" then
            sends["last_"..name]={value[1],value[2],value[3],value[4]}
        else
            sends["last_"..name]=value
        end
    end
    local ag=setmetatable({
        getRendererInfo=function() return "OpenGL" end,
        getSupported=function() return {instancing=true} end,
        newCanvas=function(w,h) return {w=w,h=h,setFilter=noop,setMipmapFilter=noop,setWrap=noop,generateMipmaps=noop,release=noop} end,
        newMesh=function() return {setVertexMap=noop,attachAttribute=noop,release=noop} end,
        newShader=function()
            return {hasUniform=function() hasU=hasU+1;return true end,send=countSend,release=noop}
        end,
    },{__index=function() return noop end})
    local aloader=setmetatable({love={graphics=ag},require=function() return {} end},{__index=_G})
    local A=setfenv(assert(loadfile("mods/papermon_battles/arena.lua")),aloader)({read=function() return "" end},module)
    local shade={0,0,0}
    assert(A.open("forest"))
    A.draw(1280,720,1,0,0,1,shade)
    sends,hasU={},0
    -- Animated frame with unchanged camera, resize and daylight only sends moment.
    A.draw(1280,720,1,0,0,2,shade)
    assert(hasU==0,"arena queried hasUniform on steady animated frame")
    assert(sends.moment==1,"arena missed moment update")
    assert(not sends.lens and not sends.stride and not sends.shadowPass,"arena resent unchanged scene uniforms")
    assert(not sends.soft and not sends.warmth and not sends.vignette and not sends.shade,"arena resent unchanged lens uniforms")
    -- In-place shade mutation must re-send shade even with the same table ref.
    shade[1],shade[2],shade[3]=.3,.2,.1
    A.draw(1280,720,1,0,0,2,shade)
    assert(sends.shade==1 and near(sends.last_shade[1],.3),"arena missed in-place shade mutation")
    -- Camera offset invalidates lens; resize invalidates lens, stride and soft.
    sends={}
    A.draw(1280,720,1,5,0,3,shade)
    assert(sends.lens==1 and sends.last_lens[3]==645,"arena missed camera move")
    sends={}
    A.draw(1920,1080,1.5,0,0,4,shade)
    assert(sends.lens==1 and sends.soft==1 and not sends.stride,"arena missed proportional resize uniform invalidation")
    sends={}
    A.draw(1600,1200,1.25,0,0,5,shade)
    assert(sends.lens==1 and sends.stride==1 and sends.soft==1,"arena missed aspect-change stride invalidation")
    -- Venue switch updates warmth/vignette when venue differs.
    assert(A.open("volcano"))
    sends={}
    A.draw(1600,1200,1.25,0,0,6,shade)
    assert(sends.warmth==1 and sends.vignette==1,"arena missed venue lens switch")
    A.dispose()

    -- 2. Tween fast-paths t<=0 and t>=1, applies topRow draw range, and caches uniforms.
    local tSends,tHasU,tShaderCalls,tGridDraws,tPoseDraws,tRange=0,0,0,0,0,nil
    local tCurShader,tCurCanvas,tRawCopies,tCanvases=nil,nil,0,{}
    local aPose,bPose={getWidth=function() return 128 end,setFilter=noop,release=noop},
        {getWidth=function() return 128 end,setFilter=noop,release=noop}
    local gridObj={
        setVertexMap=noop,setTexture=noop,release=noop,
        setDrawRange=function(_,s,c) tRange={s,c} end,
    }
    local tg=setmetatable({
        getCanvasFormats=function() return {rg16f=true,rgba16f=true} end,
        setCanvas=function(c) tCurCanvas=c end,
        setShader=function(sh) tCurShader=sh;tShaderCalls=tShaderCalls+1 end,
        draw=function(obj)
            if obj==gridObj then
                tGridDraws=tGridDraws+1
            else
                tPoseDraws=tPoseDraws+1
                -- raw[1] and raw[2] are the 1st and 2nd 128x128 rgba16f canvases created by T.solver().
                if tCurCanvas and (tCurCanvas==tCanvases[7] or tCurCanvas==tCanvases[8]) then
                    assert(tCurShader==nil,"seek() copied flow to raw output with a shader still bound")
                    tRawCopies=tRawCopies+1
                end
            end
        end,
        newCanvas=function(w)
            local c={getWidth=function() return w end,setFilter=noop,release=noop}
            tCanvases[#tCanvases+1]=c
            return c
        end,
        newMesh=function() return gridObj end,
        newShader=function()
            return {
                hasUniform=function() tHasU=tHasU+1;return true end,
                send=function() tSends=tSends+1 end,
                release=noop,
            }
        end,
    },{__index=function() return noop end})
    local T=setfenv(assert(loadfile("mods/papermon_battles/tween.lua")),setmetatable({love={graphics=tg}},{__index=_G}))({read=function() return "" end})
    local solve,releaseSolve=T.solver()
    local ways=T.ways()
    tHasU,tSends,tShaderCalls,tRawCopies=0,0,0,0
    solve(aPose,bPose,ways,noop)
    assert(tRawCopies==2,"expected 2 plain-copy draws into raw[1]/raw[2], got "..tRawCopies)
    assert(tHasU==0,"tween queried hasUniform during solve")
    assert(tSends<320,"tween did not skip redundant uniforms during solve: "..tSends)
    tGridDraws,tPoseDraws,tShaderCalls=0,0,0
    T.draw(aPose,bPose,ways,0,64)
    T.draw(aPose,bPose,ways,1,64)
    assert(tGridDraws==0 and tPoseDraws==2 and tShaderCalls==0,"tween ran MOVE shader at t=0 or t=1")
    T.draw(aPose,bPose,ways,.5,64)
    assert(tGridDraws==1 and tRange and tRange[1]==64*128*6+1 and tRange[2]==64*128*6,"tween missed topRow draw range")
    T.draw(aPose,bPose,ways,.5,0)
    assert(tRange[1]==1 and tRange[2]==128*128*6,"tween did not restore full draw range")
    releaseSolve()
    T.dispose()

    -- 3. Size.boxRegion matches Size.box bit-for-bit and avoids GPU readback in animated.lua.
    local Size=module("battlesize")
    for _,dim in ipairs({{40,48},{39,43},{64,64},{95,77}}) do
        local sw,sh=dim[1],dim[2]
        local ox,oy=math.floor(64-sw*.5),128-sh
        local function solid(sx,sy)
            return sx>=4 and sx<sw-5 and sy>=3 and sy<sh-2 and ((sx+sy)%7~=0 or sy>sh-8)
        end
        local sheetData={
            getPixel=function(_,x,y)
                local sx,sy=x-sw,y-sh
                return 1,1,1,(sx>=0 and sx<sw and sy>=0 and sy<sh and solid(sx,sy)) and 1 or 0
            end,
        }
        local canvasData={
            getDimensions=function() return 128,128 end,
            mapPixel=function(_,fn)
                for y=0,127 do for x=0,127 do
                    local sx,sy=x-ox,y-oy
                    local a=(sx>=0 and sx<sw and sy>=0 and sy<sh and solid(sx,sy)) and 1 or 0
                    fn(x,y,1,1,1,a)
                end end
            end,
        }
        local bFull=Size.box(canvasData)
        local bReg=Size.boxRegion(sheetData,sw,sh,sw,sh,ox,oy,128,128)
        assert(bFull and bReg and bFull.w==bReg.w and bFull.h==bReg.h and bFull.foot==bReg.foot
            and near(bFull.sink,bReg.sink) and #bFull.rests==#bReg.rests,"boxRegion mismatch for "..sw.."x"..sh)
        for i=1,#bFull.rests do
            assert(near(bFull.rests[i].x,bReg.rests[i].x) and bFull.rests[i].gap==bReg.rests[i].gap
                and near(bFull.rests[i].wide,bReg.rests[i].wide),"boxRegion rest mismatch")
        end
    end
    local readbacks=0
    local animImg={getWidth=function() return 39 end,getHeight=function() return 43 end,
        getDimensions=function() return 39,43 end,setFilter=noop,setWrap=noop,setViewport=noop,release=noop,
        newImageData=function() readbacks=readbacks+1;error("unexpected GPU readback for frame sheet") end}
    local animG=setmetatable({
        getRendererInfo=function() return "OpenGL ES" end,
        newImage=function() return animImg end,newQuad=function() return animImg end,newCanvas=function() return animImg end,
    },{__index=function() return noop end})
    local animLoader=setmetatable({
        love={graphics=animG,timer={getTime=function() return 0 end},
            filesystem={newFileData=function() return {release=noop} end},
            image={newImageData=function() return {
                getDimensions=function() return 39,43 end,
                getPixel=function(_,x,y) return 1,1,1,(x>=4 and x<35 and y>=5 and y<40) and 1 or 0 end,
                release=noop,
            } end}},
        require=function(n)
            if n:match("pokemon$") then return {national=function(sp) return sp end,gender=function() return "M" end} end
            return {picArgs=function(b,sp) return sp,false,0,b.mon end}
        end,
    },{__index=_G})
    local animPacks={
        entry=function() return {sprite={width=39,height=43,frames=1,columns=1,durations={8},loopStartFrame=0}} end,
        read=function() return "png" end,
    }
    local animMod=setfenv(assert(loadfile("mods/papermon_battles/animated.lua")),animLoader)({packs=animPacks},function(n)
        if n=="battlesize" then return Size end
        return {}
    end)
    assert(animMod.own.update({mon={}},25,0) and readbacks==0,"frame sheet still triggered GPU readback")
    local v1=animMod.own.version
    assert(animMod.own.update({mon={}},25,1) and animMod.own.version==v1,"held pose incremented version")
    animMod.dispose()

    -- 4. Battle uses shadowShader on grain=4 desktop layers and batched shadow meshes (0 ellipses).
    local ellipses,shadowDraws,layerShadowDraws,bgDraws=0,0,0,1
    local curSh
    local bg=setmetatable({
        getRendererInfo=function() return "OpenGL" end,
        getCanvasFormats=function() return {depth24=true,rgba16f=true} end,
        getSupported=function() return {instancing=true} end,
        getStats=function(t) t=t or {};t.drawcalls=bgDraws;return t end,
        getColor=function() return 1,1,1,1 end,
        getShader=function() return curSh end,
        setShader=function(s) curSh=s end,
        getBlendMode=function() return "alpha","alphamultiply" end,
        transformPoint=function() return 0,0 end,
        ellipse=function() ellipses=ellipses+1;bgDraws=bgDraws+1 end,
        draw=function()
            bgDraws=bgDraws+1
            if curSh and curSh._shadow then shadowDraws=shadowDraws+1 end
            if curSh and curSh._layer and curSh._inkA and curSh._inkA>0 then layerShadowDraws=layerShadowDraws+1 end
        end,
        newCanvas=function(w,h,o)
            local dpi=o and o.dpiscale or 1
            return {getWidth=function() return w end,getHeight=function() return h end,
                getDPIScale=function() return dpi end,setFilter=noop,getFilter=noop,release=noop}
        end,
        newImage=function() return {release=noop} end,
        newMesh=function() return {setTexture=noop,setVertexMap=noop,release=noop} end,
        newShader=function(src)
            local obj={_shadow=src and src:find("#define SHADOW",1,true)~=nil,
                _layer=src and not src:find("#define ",1,true),release=noop}
            function obj:send(k,v) if k=="ink" and type(v)=="table" then self._inkA=v[4] end end
            return obj
        end,
    },{__index=function() return noop end})
    local bEnv=setmetatable({
        love={graphics=bg,timer={getTime=function() return 0 end},
            image={newImageData=function() return {setPixel=noop,release=noop} end},
            math={newTransform=function() return {setMatrix=noop} end}},
        require=function(n) return host[n:match("[^.]+$")] end,
    },{__index=_G})
    local composeCb
    local bMod={
        options={get=function() return true end},
        hooks={wrap=function(_,_,fn) composeCb=fn;return function() composeCb=nil end end},
        read=function(_,n) local f=assert(io.open("mods/papermon_battles/"..n,"r"));local s=f:read("*a");f:close();return s end,
    }
    local fakeBox={w=48,h=48,foot=0,sink=1,rests={{x=-10,gap=0,wide=8},{x=10,gap=1,wide=8}}}
    local bMods={
        compose=setfenv(assert(loadfile("mods/papermon_battles/compose.lua")),bEnv)(bMod),
        arena={open=function() return true end,draw=function() return {getWidth=function() return 1280 end,getHeight=function() return 720 end} end,
            stand=function(r) return r end,indoors=function() return true end,dispose=noop},
        animated={grain=4,fps=30,frame=function() return 0 end,dispose=noop,
            own={update=function() return false end},foe={update=function() return true end,box=fakeBox,full={image={}}}},
        blackwhite={animated=function() return true end,scenic=function() return true end},
        battlecards={begin=noop,card=noop,team=noop,commands=noop,moves=noop,message=noop,dispose=noop},
        battlesize={foe={},own={},fit=function() return 3.2 end},
        daylight=noop,arenaprops={dispose=noop},
    }
    local B=setfenv(assert(loadfile("mods/papermon_battles/battle.lua")),bEnv)(bMod,function(n) return bMods[n] end)
    local saveMap,saveTerr,saveSt,savePres,saveHp,saveCenter,saveStage,saveElev,saveBallDraw=
        host.map.current,host.bg.terrainId,host.ui._st,host.anim.present,host.anim.displayHpRatio,
        host.ui.battlerSpriteCenter,host.anim.stage,host.pic_coords.elev,host.ball_open.draw
    host.map.current="FR_PEWTER_CITY_GYM"
    host.bg.terrainId=function() return 11 end
    host.ball_open.draw=noop
    local bst={player={mon={},species=25},enemy={mon={},species=25}}
    host.ui._st=bst
    host.anim.present=function() return {visible=true} end
    host.anim.shownBattler=function(_,b) return b end
    host.anim.displayHpRatio=function() return 1 end
    host.ui.battlerSpriteCenter=function(_,_,pos) return pos.x,pos.y end
    host.anim.stage=function() return {} end
    host.pic_coords.elev={}
    host.SafeArea.windowRect=function() return 0,0,1280,720 end
    host.FaithfulRes.modeSerial=1
    assert(B.prepare(bst))
    host.bg.draw();host.anim.beginParticleFrame();host.anim.drawParticles(0,99)
    host.ui.sidePic(false,false,25,0,false,0,bst.enemy.mon);bg.draw()
    host.anim.drawParticles(201,999);host.ball_open.draw();host.ui.voiceoverDim()
    assert(composeCb(noop,nil,{ww=1280,wh=720,uiCanvas={getFilter=noop,setFilter=noop,getDPIScale=function() return 1 end}})==true)
    assert(shadowDraws>=1 and layerShadowDraws==0,"grain=4 desktop shadow fell back to layerShader")
    assert(ellipses==0,"ground shadows still used per-ellipse draw calls: "..ellipses)
    B.leave();B.dispose()
    host.map.current,host.bg.terrainId,host.ui._st,host.anim.present,host.anim.displayHpRatio,
        host.ui.battlerSpriteCenter,host.anim.stage,host.pic_coords.elev,host.ball_open.draw=
        saveMap,saveTerr,saveSt,savePres,saveHp,saveCenter,saveStage,saveElev,saveBallDraw

    -- 5. CrystalVenues.forState caches steady queries and invalidates on any state change.
    local CV=setfenv(assert(loadfile("mods/papermon_battles/crystalvenues.lua")),setmetatable({require=function() return {} end},{__index=_G}))()
    local coll=0x10
    local cvSt={
        game={world={map={id="ROUTE_29",def={environment="ROUTE",tileset="TILESET_JOHTO"}},
            playerState="normal",playerCollision=function() return coll end}},
        battle={battleType=0},
    }
    assert(CV.forState(cvSt)=="tallgrass")
    assert(CV.forState(cvSt)=="tallgrass")
    coll=0x00
    assert(CV.forState(cvSt)=="route","crystalvenues cache missed collision change")
    cvSt.game.world.playerState="surf"
    assert(CV.forState(cvSt)=="pond","crystalvenues cache missed surf state change")
    cvSt.game.world.playerState="normal"
    cvSt.battle.battleType=8
    assert(CV.forState(cvSt)=="forest","crystalvenues cache missed tree battleType change")
    cvSt.battle.battleType=0
    cvSt.game.world.map.id="VIOLET_GYM"
    assert(CV.forState(cvSt)=="gym.flying","crystalvenues cache missed map change")
end

print("battle scenes passed")
