-- The gyms, the dojo and the rooms of the Elite Four and the Champion.
local _,module=...
local F=module("arenaforms")
local R=module("arenarooms")
local Q=module("arenafittings")
local P=module("arenaprops")
local form,rnd,shrub,boulder,tuft,pebbles=P.form,P.rnd,P.shrub,P.boulder,P.tuft,P.pebbles
local still={cast=false}
local bays={-10.2,-6.8,-3.4,0,3.4,6.8,10.2}
-- The worn path of the outdoor scenes, and a carpet that runs to the wall.
local worn,carpet={.95,2.95,10.4,.80},{2.6,12,1,0}

-- Put the same thing at both sides of the middle of the court.
local function pair(put,shape,x,z,size,options)
    options=options or {}
    local mirrored={}
    for key,value in pairs(options) do mirrored[key]=value end
    if options.turn then mirrored.turn=-options.turn end
    put(shape,.6-x,z,size,options);put(shape,.6+x,z,size,mirrored)
end
local function rocks(put,list,colour) for i,q in ipairs(list) do boulder(put,q[1],q[2],q[3],i,colour) end end
local function along(put,shape,places,z,size,options) for _,x in ipairs(places) do put(shape,x,z,size or 1,options or still) end end

return function(hall,tint)
local function gym(name,accent,spec)
    spec.accent=accent
    spec.wall=spec.wall or tint(accent,.34,.46)
    spec.low=spec.low or tint(accent,.48,.10)
    spec.trim=spec.trim or {.52,.52,.58}
    local place=spec.place
    spec.place=function(put)
        if spec.beacons then
            pair(put,form("beacon"..name,R.beacon,accent),spec.apart or 4.75,spec.beacons,1.15,{contact=.62,y=spec.raised})
        end
        place(put)
    end
    hall(name,spec)
end
local function court(accent,tile,deep)
    return {style=4,base=tile or {.700,.690,.680},deep=deep or {.630,.620,.620},bright={.800,.790,.780},
        path=tint(accent,.66,.16),pathDeep=tint(accent,.62,.02),pathBright={.94,.93,.90},trail={3.9,4.3,0,0}}
end

-- Any gym of another mod: a plain court with benches and banners.
local blue={.38,.52,.76}
gym("gym",blue,{floor=court(blue),banners=bays,beacons=11.9,place=function(put)
    local bench=form("bench",R.stand,6.4,tint(blue,.62,.16))
    put(bench,-6.6,14.6,1);put(bench,7.0,14.6,1)
    pair(put,form("column",R.column,{.80,.80,.84}),8.3,11.4,1,{contact=.6})
    pair(put,form("column",R.column,{.80,.80,.84}),8.9,6.8,1,{contact=.6})
end})

-- Pewter: a quarry under a roof.
gym("gym.rock",{.66,.50,.36},{beacons=11.9,banners={-1.7,1.7},bay=3.4,moss={.60,.50,.38},fog=.4,
    floor={style=1,base={.600,.490,.375},deep={.470,.375,.285},bright={.720,.610,.480},path={.660,.560,.440},trail=worn},
    place=function(put)
        local sandy={1.30,1.12,.94}
        rocks(put,{{-10.4,15.8,7.6},{-7.0,16.6,6.2},{-4.6,16.2,3.4},{5.4,16.2,3.6},{8.0,16.6,6.6},{11.2,15.6,7.8},{-10.6,10.4,5.0},
            {11.6,10.2,5.2},
            {-6.0,12.6,2.0},{7.6,12.4,2.1},{-7.4,8.6,1.8},{8.4,8.6,1.7},{-5.2,9.6,.7},{6.6,9.4,.8},{-2.95,4.1,.8},{3.0,3.9,.7}},sandy)
        for i,q in ipairs({{-7.9,13.6,3.0},{9.3,13.4,3.2},{-9.4,8.0,2.4},{10.2,7.8,2.4}}) do
            put(form("spire"..i%3,F.spire,i%3+1),q[1],q[2],q[3],{turn=i*1.9,contact=.2*q[3],tint={1.02,.90,.76}})
        end
        pebbles(put,26,sandy)
    end})

-- Cerulean: a swimming pool. The battle stands on floating decks.
gym("gym.water",{.27,.57,.82},{water={.20,.56,.74},floor={style=4,base={.8,.86,.9},deep={.74,.80,.85},bright={.9,.93,.95},trail={0,0,0,0}},
    beacons=14.9,apart=6.7,raised=.30,wall={.74,.84,.90},low={.34,.62,.80},trim={.92,.95,.97},sky={.58,.66,.72},bounce={.28,.42,.50},
    place=function(put)
        along(put,form("poolglass",Q.panes,3.0,1.5,6.2,3,4,{.90,.94,.96},function(t) return .60-.10*t,.84-.08*t,.95 end,true),bays,16.9)
        put(form("deck1",Q.deck,4.6,2.3),-1.15,4.55,1)
        put(form("deck2",Q.deck,3.2,2.3),3.15,10.2,1)
        -- The edge of the pool runs along the back wall.
        put(form("rim",Q.deck,23,3.2),0,15.6,1,{y=.22})
        for _,x in ipairs({-7.2,-4.0,7.4,10.6}) do put(form("lane",Q.lane,9.4),x,4.4,1,still) end
        pair(put,form("white",R.column,{.88,.92,.95}),8.6,14.8,1,{y=.3})
        for i,x in ipairs({-3.4,-.9,2.1,4.6}) do
            put(form("water_pot",R.pot,{.90,.92,.94}),x,16.2,.9,{y=.3});shrub(put,x,16.2,.62,i,nil,.72)
        end
    end})

-- Vermilion: generators, and the rows of bins that hide the switches.
local yellow={.92,.74,.24}
gym("gym.electric",yellow,{wall={.38,.40,.47},low={.26,.27,.33},trim={.20,.21,.26},sky={.62,.63,.70},fog=.4,vignette=.52,
    floor={style=4,base={.470,.480,.530},deep={.400,.410,.465},bright={.560,.575,.640},trail={0,0,0,0}},
    place=function(put)
        local coil=form("coil",Q.coil,{1,.86,.36})
        for _,q in ipairs({{-7.6,14.6,1.35},{-2.6,15.2,1.25},{3.8,15.2,1.25},{8.8,14.6,1.35}}) do put(coil,q[1],q[2],q[3],{contact=.9}) end
        put(form("bolt1",Q.bolt,1,5.0),-7.6,14.8,1,{y=3.95,cast=false})
        put(form("bolt2",Q.bolt,4,6.4),-2.6,15.2,1,{y=3.85,cast=false})
        put(form("bolt3",Q.bolt,7,5.0),3.8,14.9,1,{y=3.95,cast=false})
        for i,q in ipairs({{-5.2,15.9},{6.4,15.9}}) do
            put(form("dynamo"..i%3,R.machine,i%3+1,{1,.86,.36}),q[1],q[2],1.25,{contact=1})
        end
        put(form("hazard",Q.hazard,13),.6,13.1,1,still)
        for i,q in ipairs({{-6.4,11.8},{-6.4,9.8},{-6.4,7.8},{7.6,11.8},{7.6,9.8},{7.6,7.8},{-4.3,11.8},{5.5,11.8}}) do
            put(form("drum"..i%2,R.barrel,i%2==0 and {.86,.68,.24} or {.46,.48,.55}),q[1],q[2],.95,{contact=.40})
        end
        put(form("pipes2",R.pipe,24,{.45,.55,.60}),0,16.3,1,{y=6.1})
        put(form("pipes3",R.pipe,24,{.74,.54,.26}),0,16.5,1,{y=1.2})
    end})

-- Celadon: a garden in a greenhouse.
gym("gym.grass",{.44,.66,.32},{beacons=11.9,wall={.80,.88,.78},low={.42,.56,.38},trim={.90,.94,.88},pools={{-3.6,11.6},{1.4,12.4},
    {6.4,11.6}},
    floor={style=0,base={.420,.545,.245},deep={.310,.440,.215},bright={.545,.660,.315},
        path={.500,.440,.275},pathDeep={.425,.380,.235},pathBright={.575,.510,.325},trail=worn},
    place=function(put)
        along(put,form("greenhouse",Q.panes,3.1,1.2,7.6,3,5,{.90,.94,.88},function(t) return .62-.16*t,.86-.08*t,.80+.12*t end,true),bays,
            16.9)
        for i,q in ipairs({{-6.0,11.6,1.8},{-7.6,12.6,2.3},{7.3,11.7,1.8},{8.9,12.6,2.3},{-8.6,9.6,2.1},{9.6,9.6,2.1},{-7.0,8.0,1.3},
            {7.6,7.8,1.3},{-1.6,14.8,1.4},{2.6,14.9,1.5}}) do
            shrub(put,q[1],q[2],q[3],i)
        end
        for i,q in ipairs({{-9.6,14.6,5.0},{10.2,14.4,5.0}}) do P.oak(put,q[1],q[2],q[3],i) end
        for i,q in ipairs({{-5.6,15.0,4.2},{6.6,15.0,4.4}}) do
            put(form("palm"..i%2,F.palm,i%2+1),q[1],q[2],q[3],{turn=i*2.2,sway=.01,contact=.4})
        end
        P.blossoms(put,46,5.2,13,3.7)
        for i=1,44 do
            local z=rnd(i,21,4.6,14)
            local side=i%2==0 and 1 or -1
            tuft(put,.6+side*rnd(i,22,3.6,z*.7+1.4),z,rnd(i,23,.8,1.5),i)
        end
    end})

local function boards(base,deep,bright,path,pathDeep,pathBright)
    return {style=3,base=base,deep=deep,bright=bright,path=path,pathDeep=pathDeep,pathBright=pathBright,trail={3.9,4.1,0,0}}
end
-- Fuchsia: a ninja's house with paper screens, lanterns and vats of poison.
gym("gym.poison",{.62,.40,.72},{wall={.40,.33,.42},low={.24,.18,.24},trim={.17,.13,.17},sky={.52,.46,.60},bounce={.30,.24,.32},vignette=.58,
    floor=boards({.420,.315,.300},{.340,.250,.250},{.520,.405,.370},{.470,.300,.560},{.390,.240,.480},{.820,.740,.560}),
    place=function(put)
        along(put,form("darkpaper",Q.panes,2.9,.35,4.7,4,5,{.17,.13,.17},function(t,n) return .74+.05*n,.60+.05*n-.06*t,.80+.05*n end),
            bays,16.9)
        for i,q in ipairs({{-7.2,13.6},{-3.4,14.8},{4.6,14.8},{8.4,13.6}}) do
            put(form("lantern",Q.lantern,{.90,.52,.98}),q[1],q[2],1.35,{y=4.4-.3*(i%2),cast=false})
        end
        pair(put,form("vat",R.basin,3.0,5.4,{.62,.34,.74},7),6.9,10.2,1)
        for i,q in ipairs({{-5.2,13.2},{-6.2,13.9},{6.4,13.2},{7.4,13.9},{-8.9,7.0},{10.0,6.8}}) do
            put(form("cask"..i%2,R.barrel,i%2==0 and {.50,.32,.58} or {.42,.52,.36}),q[1],q[2],1.15,{contact=.44})
        end
    end})

-- Saffron: a dark hall of stars with the lit squares that carry you around.
gym("gym.psychic",{.86,.44,.66},{wall={.27,.20,.40},low={.40,.26,.52},trim={.52,.34,.62},sun={.60,.50,.60},sky={.54,.48,.70},
    bounce={.36,.26,.44},haze={.22,.14,.32},fog=.4,vignette=.58,
    floor={style=4,base={.420,.330,.560},deep={.350,.270,.490},bright={.600,.490,.740},trail={0,0,0,0}},
    place=function(put)
        put(form("stars",Q.stars,5,22,8),0,16.7,1,still)
        for i,q in ipairs({{-4.4,8.0},{-4.6,11.8},{-.9,13.6},{5.7,13.4},{7.0,9.6},{6.4,6.2},{-7.8,9.8},{10.0,12.0}}) do
            put(form("pad"..i%2,Q.pad,i%2==0 and {.98,.50,.82} or {.50,.66,1}),q[1],q[2],.92,still)
        end
        for i,q in ipairs({{-6.6,13.0,2.4,.9},{-9.0,11.4,3.0,1.2},{8.0,13.0,2.4,1.0},{10.4,11.0,3.0,1.3},{-7.2,8.0,1.3,1.2},
            {8.6,7.8,1.4,1.1}}) do
            put(form("mind"..i%2,F.crystals,i%2+3,i%2==0 and {.92,.56,.86} or {.62,.56,.98}),q[1],q[2],q[3],{turn=i,y=q[4],contact=.3*q[3]})
        end
        for i,q in ipairs({{-4.0,15.0,.62,3.6},{-1.4,15.6,.42,4.8},{2.6,15.6,.54,4.2},{5.4,15.0,.72,3.4}}) do
            put(form("ball"..i%2,Q.ball,i%2==0 and {.84,.40,.72} or {.46,.52,.96}),q[1],q[2],q[3]*1.6,{y=q[4],cast=false})
        end
    end})

-- Cinnabar: black rock with lava on every side.
gym("gym.fire",{.88,.40,.24},{wall={.30,.21,.20},low={.22,.15,.15},trim={.15,.11,.12},moss={.30,.22,.21},sun={.78,.54,.38},sky={.46,.36,
    .36},
    bounce={.50,.26,.16},haze={.46,.18,.10},fog=.5,vignette=.58,
    floor={style=1,base={.330,.255,.245},deep={.235,.180,.180},bright={.430,.335,.305},path={.390,.310,.285},trail=worn},
    place=function(put)
        local black={.72,.58,.55}
        for i,x in ipairs({-8.6,-3.4,.9,9.8}) do put(form("lavafall"..i%2,Q.lavafall,i%2+2),x,16.75,1.25,still) end
        rocks(put,{{-11.0,15.6,5.4},{-6.0,16.6,3.4},{4.5,16.9,3.6},{7.2,16.6,3.4},{11.8,15.4,5.4},{-10.6,8.6,3.4},{11.8,8.4,3.4},
            {-5.4,13.2,1.1},
            {6.9,13.4,1.2},{-2.95,4.1,.8}},black)
        for i,q in ipairs({{-8.4,14.0,2.0},{-3.4,15.2,1.7},{.9,15.5,1.7},{9.6,14.0,2.0},{-6.4,10.4,1.7},{7.6,10.2,1.8},{-5.3,7.4,1.0},
            {6.2,7.2,1.1}}) do
            put(form("magma"..i%3,F.magma,i%3+1),q[1],q[2],q[3],{turn=i*1.4,cast=false})
            boulder(put,q[1]-q[3]*1.05,q[2]+.35,q[3]*.42,i,black);boulder(put,q[1]+q[3]*.95,q[2]+.55,q[3]*.34,i+1,black)
        end
        pair(put,form("irontorch",Q.torch,{.34,.30,.32}),5.7,13.0,1.2,{contact=.4})
        pebbles(put,24,black)
    end})

-- Viridian: the last gym, a ruin buried in sand.
gym("gym.ground",{.58,.62,.40},{wall={.62,.52,.38},low={.52,.43,.31},trim={.46,.37,.26},moss={.62,.56,.38},bounce={.40,.34,.26},fog=.4,
    haze={.36,.28,.20},vignette=.54,floor={style=2,base={.700,.590,.410},deep={.590,.485,.330},bright={.790,.690,.510},trail={0,0,0,0}},
    place=function(put)
        for i,x in ipairs(bays) do put(form("ruin"..i%3,Q.ruin,i%3+1,3.36),x,16.6,1,still) end
        local block=form("sandstone",R.column,{.80,.70,.52})
        pair(put,block,6.9,13.4,1.35,{contact=.8});pair(put,block,8.6,9.4,1.35,{contact=.8})
        put(form("stump",Q.ruin,7,1.0),-4.6,13.9,.42,{contact=.4});put(form("stump",Q.ruin,7,1.0),5.4,14.2,.5,{contact=.4})
        local sandy={1.30,1.14,.92}
        rocks(put,{{-5.6,11.6,1.3},{-6.6,10.6,.8},{6.9,11.8,1.4},{8.0,11.0,.8},{-9.0,6.8,1.7},{10.2,6.6,1.7},{-2.95,4.1,.8}},sandy)
        pair(put,form("irontorch",Q.torch,{.34,.30,.32}),6.2,15.0,1.25,{contact=.4})
        pebbles(put,34,sandy)
    end})

gym("dojo",{.72,.34,.28},{wall={.88,.83,.70},low={.62,.45,.30},trim={.42,.28,.20},banners={-1.7,1.7},
    floor=boards({.700,.530,.340},{.610,.445,.280},{.790,.625,.420},{.560,.590,.350},{.500,.530,.300},{.300,.240,.180}),
    place=function(put)
        along(put,form("paper",Q.panes,2.9,.35,4.7,4,5,{.42,.28,.20},function(t,n) return .95+.03*n,.90+.03*n-.02*t,.76+.04*n end),
            {-10.2,-6.8,6.8,10.2},16.9)
        for i,q in ipairs({{-7.6,13.4},{-6.4,14.2},{8.0,14.2},{9.2,13.4},{-8.8,9.0},{10.0,8.8}}) do
            put(form("barrel3",R.barrel,{.66,.46,.30}),q[1],q[2],1.3,{contact=.5,turn=i})
        end
        pair(put,form("redlantern",Q.lantern,{1,.52,.34}),4.4,14.6,1.4,{y=4.6,cast=false})
    end})

-- Lorelei: a cave of ice.
local ice={.62,.84,.98}
gym("league.ice",ice,{wall={.50,.66,.82},low={.40,.58,.76},trim={.62,.78,.90},moss={.86,.93,.98},sun={.62,.62,.62},sky={.54,.64,.78},
    bounce={.40,.52,.64},haze={.62,.78,.92},fog=.5,
    floor={style=1,base={.530,.660,.780},deep={.430,.580,.730},bright={.680,.790,.880},path={.610,.740,.840},trail=worn},
    place=function(put)
        local frost={1.18,1.56,1.94}
        rocks(put,{{-10.4,16.2,7.4},{-5.6,17.0,5.4},{-.4,17.4,4.6},{5.4,17.0,5.4},{11.0,16.0,7.6},{-11.2,9.4,4.4},{12.2,9.2,4.4},
            {-2.95,4.1,.8}},frost)
        for i,q in ipairs({{-6.4,12.4,2.8},{-8.2,13.4,4.2},{7.6,12.4,2.8},{9.4,13.4,4.2},{-8.4,8.8,2.6},{9.6,8.6,2.6},{-3.0,15.0,2.2},
            {3.6,15.2,2.4}}) do
            put(form("shard"..i%2,F.crystals,i%2+6,ice),q[1],q[2],q[3],{turn=i,contact=.45*q[3]})
        end
        for i=1,13 do
            put(form("shard"..i%2,F.crystals,i%2+6,ice),(i-7)*1.55+rnd(i,3,-.4,.4),rnd(i,4,11.5,15.5),rnd(i,5,1.4,2.6),
                {y=7.0,tall=-1.1,turn=i,cast=false})
        end
        pebbles(put,18,frost)
    end})
-- Bruno: a bare arena in the mountain, lit by fires.
gym("league.rock",{.62,.44,.32},{wall={.34,.26,.23},low={.28,.21,.19},trim={.22,.17,.16},moss={.44,.34,.27},sun={.88,.66,.48},sky={.52,.45,
    .48},
    bounce={.38,.26,.20},haze={.20,.13,.12},fog=.6,vignette=.60,
    floor={style=1,base={.470,.365,.300},deep={.350,.265,.225},bright={.590,.470,.385},path={.560,.450,.360},trail=worn},
    place=function(put)
        local brown={1.02,.80,.68}
        rocks(put,{{-10.6,15.0,8.4},{-6.4,17.2,7.0},{-1.6,17.6,6.4},{3.2,17.6,6.6},{8.0,17.2,7.2},{12.0,14.8,8.4},{-8.8,8.8,2.8},
            {10.2,8.6,2.8},
            {-5.4,10.0,1.1},{6.8,9.8,1.1},{-2.95,4.1,.8}},brown)
        local fire=form("irontorch",Q.torch,{.34,.30,.32})
        pair(put,fire,5.8,12.8,1.35,{contact=.4});pair(put,fire,7.0,10.8,1.35,{contact=.4});pair(put,fire,1.9,14.4,1.35,{contact=.4})
        pebbles(put,30,brown)
    end})
-- Agatha: a graveyard under tall windows.
gym("league.ghost",{.52,.38,.72},{wall={.30,.25,.40},low={.22,.18,.31},trim={.18,.15,.26},
    floor={style=4,base={.360,.320,.440},deep={.300,.265,.380},bright={.440,.390,.540},path={.400,.200,.440},pathDeep={.340,.160,.390},
        pathBright={.700,.580,.420},trail=carpet},
    sun={.50,.44,.54},sky={.44,.40,.58},bounce={.26,.22,.32},haze={.26,.20,.38},fog=.6,vignette=.60,
    place=function(put)
        along(put,form("darkarch",Q.arch,{.15,.12,.22},{.30,.22,.52},{.66,.56,.92}),{-10.2,-6.8,-3.4,0,3.4,6.8,10.2},16.9,1.12)
        for i,q in ipairs({{-4.4,13.0},{-6.4,13.4},{-8.4,12.8},{7.0,13.0},{9.0,13.4},{11.0,12.8},{-6.6,10.4},{-8.8,9.6},{8.6,10.2},
            {10.4,9.4},{-7.2,7.4}}) do
            put(form("grave"..i%2,R.grave,i%2+1),q[1],q[2],1.5,{contact=.7,turn=rnd(i,1,-.15,.15)})
        end
        for i,q in ipairs({{-3.4,11.4},{-3.4,13.8},{5.6,11.6},{5.6,14.0},{-5.4,9.2},{7.2,8.8},{-5.6,12.0},{8.0,12.0}}) do
            put(form("candles"..i%2,R.candles,i%2+1),q[1],q[2],1.45,{turn=i,contact=.34})
        end
    end})
-- Fires beside the throne. Further out, a flame would seem to sit on the foe.
local function flank(put)
    local fire=form("goldtorch",Q.torch,{.72,.58,.32})
    put(fire,0,15.1,.9,{y=.44});put(fire,2.8,15.1,.9,{y=.44})
end
-- Lance: a dark hall with dragons at both sides of the carpet.
gym("league.dragon",{.70,.26,.28},{wall={.33,.29,.39},low={.26,.22,.31},trim={.72,.58,.32},banners={-6.8,-3.4,3.4,6.8},vignette=.56,fog=.4,
    floor={style=4,base={.400,.370,.450},deep={.330,.305,.385},bright={.500,.460,.550},path={.660,.170,.180},pathDeep={.560,.130,.150},
        pathBright={.860,.690,.360},trail=carpet},
    place=function(put)
        local dragon=form("dragon",Q.dragon,{.46,.42,.54})
        pair(put,dragon,5.4,12.6,1.12,{contact=1.1,turn=-.45});pair(put,dragon,7.6,8.6,1.12,{contact=1.1,turn=-.7})
        pair(put,form("dark",R.column,{.44,.40,.50}),3.9,16.0,1.1,{contact=.7});pair(put,form("dark",R.column,{.44,.40,.50}),8.4,14.4,1.1,
            {contact=.7})
        put(form("redthrone",Q.throne,{.62,.18,.20},{.72,.58,.32}),1.4,16.0,1,{contact=nil})
        flank(put)
    end})
-- The champion's hall is the only one in marble and gold.
gym("league.champion",{.84,.66,.30},{wall={.86,.81,.72},low={.62,.52,.40},trim={.88,.72,.38},pools={{-3.6,11.6},{6.4,11.6}},
    floor={style=4,base={.830,.800,.740},deep={.740,.705,.645},bright={.930,.900,.850},path={.300,.260,.560},pathDeep={.250,.210,.490},
        pathBright={.920,.760,.400},trail=carpet},
    place=function(put)
        along(put,form("lightarch",Q.arch,{.84,.69,.38},{.98,.86,.62},{.62,.82,.98}),{-10.2,-6.8,-3.4,3.4,6.8,10.2},16.9,1.15)
        local marble=form("marble",R.column,{.94,.91,.84})
        pair(put,marble,5.0,15.4,1.15,{contact=.7});pair(put,marble,6.4,12.4,1.15,{contact=.7});pair(put,marble,8.0,9.0,1.15,{contact=.7})
        put(form("bluethrone",Q.throne,{.32,.27,.60},{.88,.72,.38}),1.4,16.0,1,{contact=nil})
        flank(put)
        for i,q in ipairs({{-3.9,16.0,1.3},{5.9,16.0,1.3}}) do
            put(form("white_pot",R.pot,{.90,.91,.93}),q[1],q[2],q[3],{contact=.42*q[3]});shrub(put,q[1],q[2],q[3]*.62,i,nil,q[3]*.46)
        end
    end})
end
