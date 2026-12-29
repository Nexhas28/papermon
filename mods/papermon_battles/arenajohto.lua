-- Johto gyms, Indigo Plateau Elite Four rooms, and Crystal's landmark venues.
local _,module=...
local F=module("arenaforms")
local R=module("arenarooms")
local Q=module("arenafittings")
local P=module("arenaprops")
local form,rnd,shrub,boulder,tuft,pebbles=P.form,P.rnd,P.shrub,P.boulder,P.tuft,P.pebbles
local still={cast=false}
local bays={-10.2,-6.8,-3.4,0,3.4,6.8,10.2}
local worn,carpet={.95,2.95,10.4,.80},{2.6,12,1,0}

-- Mirror a prop on both sides of the centre of the battle court.
local function pair(put,shape,x,z,size,options)
    options=options or {}
    local mirrored={}
    for key,value in pairs(options) do mirrored[key]=value end
    if options.turn then mirrored.turn=-options.turn end
    put(shape,.6-x,z,size,options);put(shape,.6+x,z,size,mirrored)
end
local function rocks(put,list,colour) for i,q in ipairs(list) do boulder(put,q[1],q[2],q[3],i,colour) end end
local function along(put,shape,places,z,size,options) for _,x in ipairs(places) do put(shape,x,z,size or 1,options or still) end end
local function boards(base,deep,bright,path,pathDeep,pathBright)
    return {style=3,base=base,deep=deep,bright=bright,path=path,pathDeep=pathDeep,pathBright=pathBright,trail={3.9,4.1,0,0}}
end

return function(V,hall,tint)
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
local function court(accent,tile,deep,bright)
    return {style=4,base=tile or {.700,.690,.680},deep=deep or {.630,.620,.620},bright=bright or {.800,.790,.780},
        path=tint(accent,.66,.16),pathDeep=tint(accent,.62,.02),pathBright={.94,.93,.90},trail={3.9,4.3,0,0}}
end

-- Violet: Falkner's airy sky-lit sanctuary with pale columns and blue banners.
local skyBlue={.40,.70,.94}
gym("gym.flying",skyBlue,{beacons=11.9,banners={-6.8,0,6.8},wall={.84,.90,.96},low={.56,.72,.86},trim={.78,.74,.66},
    sun={.76,.74,.66},sky={.66,.78,.92},bounce={.36,.40,.46},haze={.56,.70,.86},fog=.24,vignette=.38,
    pools={{-3.6,11.6},{1.4,12.4},{6.4,11.6}},
    floor=court(skyBlue,{.840,.855,.880},{.770,.790,.830},{.940,.950,.970}),
    place=function(put)
        along(put,form("j_flying_panes",Q.panes,3.0,1.2,7.2,3,5,{.78,.74,.66},
            function(t) return .64-.12*t,.84-.06*t,.98 end,true),{-10.2,-3.4,3.4,10.2},16.9)
        local col=form("j_flying_col",R.column,{.90,.88,.82})
        pair(put,col,6.6,13.8,1.05,{contact=.62});pair(put,col,8.2,9.2,1.05,{contact=.62})
    end})

-- Azalea: Bugsy's timber-framed canopy atrium with mossy stones and greenery.
gym("gym.bug",{.52,.72,.28},{beacons=11.9,wall={.72,.78,.60},low={.46,.36,.24},trim={.42,.30,.20},moss={.40,.54,.24},
    sun={.74,.70,.54},sky={.64,.72,.58},bounce={.34,.38,.26},haze={.38,.48,.32},fog=.32,
    pools={{-3.6,11.6},{1.4,12.4},{6.4,11.6}},
    floor={style=0,base={.380,.510,.225},deep={.280,.400,.190},bright={.510,.630,.290},
        path={.530,.450,.285},pathDeep={.445,.375,.235},pathBright={.610,.525,.340},trail=worn},
    place=function(put)
        along(put,form("j_bug_panes",Q.panes,3.0,1.0,7.2,3,5,{.42,.30,.20},
            function(t) return .56-.14*t,.82-.08*t,.64+.14*t end,true),bays,16.9)
        for i,q in ipairs({{-5.4,14.8,1.45},{6.4,14.8,1.45},{-8.4,12.6,1.55},{9.4,12.6,1.55},{0,15.6,1.3}}) do
            put(form("j_bug_pot",R.pot,{.62,.42,.28}),q[1],q[2],q[3],{contact=.42*q[3]})
            shrub(put,q[1],q[2],q[3]*.64,i,nil,q[3]*.46)
        end
        for i,q in ipairs({{-7.2,10.2,1.9},{8.2,10.0,1.9},{-9.2,7.8,1.7},{9.8,7.6,1.7},{-3.6,15.2,1.35},{4.6,15.2,1.35}}) do
            shrub(put,q[1],q[2],q[3],i+1,{.92,1.02,.86})
        end
        rocks(put,{{-6.4,12.0,1.4},{7.4,11.8,1.5},{-8.0,8.8,1.3},{8.8,8.6,1.3},{-2.95,4.1,.85},{3.0,3.9,.8}},{.94,1.04,.86})
        for i=1,36 do
            local z=rnd(i,21,4.6,14)
            local side=i%2==0 and 1 or -1
            tuft(put,.6+side*rnd(i,22,3.6,z*.7+1.2),z,rnd(i,23,.8,1.45),i)
        end
    end})

-- Goldenrod: Whitney's bright rose-pink and cream polished court.
local rose={.92,.54,.68}
gym("gym.normal",rose,{beacons=11.9,banners={-10.2,-3.4,3.4,10.2},windows={-6.8,0,6.8},pane={1,.92,.95},
    wall={.95,.89,.86},low={.84,.58,.66},trim={.90,.82,.76},sun={.78,.72,.66},sky={.76,.72,.74},bounce={.44,.36,.38},
    haze={.56,.46,.50},fog=.22,vignette=.38,pools={{-3.6,11.6},{1.4,12.4},{6.4,11.6}},
    floor={style=4,base={.920,.880,.850},deep={.850,.800,.780},bright={.980,.950,.930},
        path={.900,.580,.700},pathDeep={.820,.480,.620},pathBright={.980,.950,.920},trail={3.9,4.3,0,0}},
    place=function(put)
        local col=form("j_normal_col",R.column,{.96,.91,.86})
        pair(put,col,6.4,14.0,1.1,{contact=.65});pair(put,col,8.0,9.4,1.1,{contact=.65})
        for i,q in ipairs({{-4.4,15.6,1.3},{5.4,15.6,1.3},{-9.2,11.6,1.4},{9.8,11.6,1.4}}) do
            put(form("j_normal_pot",R.pot,{.94,.82,.86}),q[1],q[2],q[3],{contact=.42*q[3]})
            shrub(put,q[1],q[2],q[3]*.60,i,nil,q[3]*.46)
        end
    end})

-- Ecruteak: Morty's shadowed dark-timber shrine lit by violet lanterns and candles.
gym("gym.ghost",{.54,.36,.78},{beacons=11.9,wall={.24,.20,.30},low={.16,.13,.22},trim={.14,.10,.16},
    sun={.44,.38,.52},sky={.36,.32,.52},bounce={.22,.18,.30},haze={.18,.14,.28},fog=.62,vignette=.60,warmth={.97,.95,1.06},
    floor=boards({.280,.225,.245},{.215,.170,.200},{.360,.295,.320},{.380,.240,.520},{.300,.180,.430},{.740,.640,.860}),
    place=function(put)
        along(put,form("j_ghost_panes",Q.panes,2.9,.35,5.0,4,5,{.14,.10,.16},
            function(t,n) return .46+.06*n,.34+.04*n-.06*t,.68+.08*n end),bays,16.9)
        pair(put,form("j_ghost_col",R.column,{.24,.19,.28}),7.8,12.6,1.05,{contact=.65})
        for i,q in ipairs({{-7.4,13.6},{-3.4,14.8},{4.6,14.8},{8.6,13.6}}) do
            put(form("j_ghost_lantern",Q.lantern,{.72,.44,1.0}),q[1],q[2],1.35,{y=4.4-.3*(i%2),cast=false})
        end
        for i,q in ipairs({{-4.8,10.2},{6.0,10.0},{-6.2,13.0},{7.4,13.0},{-3.0,14.4},{4.0,14.4},{-7.8,7.4},{8.6,7.4}}) do
            put(form("candles"..i%2,R.candles,i%2+1),q[1],q[2],1.4,{turn=i,contact=.34})
        end
    end})

-- Cianwood: Chuck's rugged quarry-and-dojo hall with boulders, barrels and iron torches.
gym("gym.fighting",{.78,.42,.24},{banners={-6.8,-1.7,1.7,6.8},bay=3.4,wall={.54,.44,.36},low={.38,.30,.24},trim={.32,.24,.18},
    moss={.54,.46,.36},sun={.76,.62,.46},sky={.56,.52,.48},bounce={.36,.28,.22},haze={.30,.24,.20},fog=.44,vignette=.50,
    floor={style=1,base={.590,.495,.385},deep={.465,.385,.300},bright={.710,.615,.490},path={.650,.560,.445},trail=worn},
    place=function(put)
        local sandy={1.26,1.10,.92}
        rocks(put,{{-10.2,15.6,6.8},{-6.8,16.4,5.4},{7.8,16.4,5.6},{11.0,15.4,7.0},{-10.4,10.2,4.4},{11.2,10.0,4.6},
            {-5.6,13.0,1.7},{7.0,12.8,1.8},{-2.95,4.1,.85},{3.0,3.9,.8}},sandy)
        for i,q in ipairs({{-6.6,12.2},{-7.6,11.2},{7.8,12.0},{8.8,11.0},{-8.4,7.8},{9.4,7.6}}) do
            put(form("j_fighting_barrel",R.barrel,{.66,.46,.30}),q[1],q[2],1.25,{contact=.48,turn=i})
        end
        local fire=form("irontorch",Q.torch,{.34,.30,.32})
        pair(put,fire,5.2,13.8,1.25,{contact=.4});pair(put,fire,7.2,9.6,1.2,{contact=.4})
        pebbles(put,26,sandy)
    end})

-- Olivine: Jasmine's gleaming steel-and-iron hall with overhead pipes and machines.
local steel={.62,.70,.80}
gym("gym.steel",steel,{beacons=11.9,banners={-6.8,0,6.8},bay=3.4,wall={.64,.69,.76},low={.44,.49,.56},trim={.38,.42,.50},
    sun={.64,.68,.74},sky={.66,.72,.82},bounce={.34,.38,.44},haze={.36,.42,.52},fog=.34,vignette=.46,warmth={.98,1.0,1.04},
    floor=court(steel,{.700,.730,.770},{.610,.645,.695},{.860,.885,.920}),
    place=function(put)
        local col=form("j_steel_col",R.column,{.76,.80,.86})
        pair(put,col,6.2,13.8,1.1,{contact=.65});pair(put,col,8.2,9.2,1.1,{contact=.65})
        put(form("j_steel_pipe1",R.pipe,24,{.66,.72,.78}),0,16.4,1,{y=4.8})
        put(form("j_steel_pipe2",R.pipe,24,{.46,.52,.60}),0,16.5,1,{y=5.45})
        for i,x in ipairs({-9.6,-4.2,4.4,9.8}) do
            put(form("j_steel_mach"..i%3,R.machine,i%3+1,{.58,.86,1}),x,15.8,1.16,{contact=.9})
        end
    end})

-- Mahogany: Pryce's frozen indoor ice-rink gym with frost pillars, icicles and drifts.
local glacier={.56,.82,.96}
gym("gym.ice",glacier,{beacons=11.9,wall={.54,.72,.88},low={.40,.60,.78},trim={.72,.86,.96},moss={.86,.93,.98},
    sun={.62,.66,.70},sky={.56,.68,.84},bounce={.38,.52,.66},haze={.48,.66,.82},fog=.44,warmth={.97,1.0,1.04},
    floor={style=4,base={.680,.820,.920},deep={.580,.740,.870},bright={.880,.950,1.00},
        path={.760,.890,.970},pathDeep={.620,.790,.910},pathBright={.960,.990,1.00},trail={3.9,4.3,0,0}},
    place=function(put)
        local frost=P.frost
        put(form("caveRoof",F.caveRoof),0,16,1,{y=7.5,tint=frost,cast=false})
        rocks(put,{{-10.2,16.0,6.6},{-5.6,16.8,4.6},{6.2,16.8,4.8},{10.8,15.8,6.8},{-10.6,9.6,3.8},{11.4,9.4,3.8},
            {-2.95,4.1,.85},{3.0,3.9,.8}},frost)
        for i,q in ipairs({{-7.0,13.2,2.4},{-8.6,10.2,1.8},{8.2,13.0,2.5},{9.4,10.0,1.9},{-4.6,15.4,1.6},{5.8,15.2,1.7}}) do
            P.icePillar(put,q[1],q[2],q[3],i)
        end
        for i=1,11 do
            P.icicle(put,(i-6)*1.65+rnd(i,7,-.3,.3),rnd(i,8,11.6,15.0),rnd(i,9,1.9,2.8),i)
        end
        local snow={2.05,2.08,2}
        for i,q in ipairs({{-6.2,12.2,2.4},{7.4,12.2,2.5},{-7.6,9.4,1.8},{8.6,9.4,1.8}}) do
            put(form("drift",F.boulder,2,2,.14),q[1],q[2],q[3],{y=-.035,turn=i,tint=snow,contact=.48*q[3]})
        end
        pebbles(put,16,frost)
    end})

-- Blackthorn: Clair's obsidian dragon sanctum with lavafalls, magma pools and statues.
gym("gym.dragon",{.76,.28,.34},{wall={.26,.22,.28},low={.18,.15,.20},trim={.68,.54,.30},moss={.28,.22,.24},
    sun={.80,.56,.42},sky={.44,.34,.42},bounce={.48,.26,.20},haze={.34,.16,.14},fog=.50,vignette=.58,
    floor={style=1,base={.310,.265,.295},deep={.220,.185,.215},bright={.410,.350,.385},path={.370,.310,.330},trail=worn},
    place=function(put)
        local black={.66,.56,.58}
        for i,x in ipairs({-8.8,-3.4,3.4,9.2}) do put(form("lavafall"..i%2,Q.lavafall,i%2+2),x,16.75,1.25,still) end
        local statue=form("j_dragon_statue",Q.dragon,{.38,.34,.44})
        pair(put,statue,5.8,13.0,1.15,{contact=1.1,turn=-.45});pair(put,statue,8.2,8.8,1.1,{contact=1.0,turn=-.70})
        rocks(put,{{-10.8,15.6,5.0},{-6.2,16.6,3.2},{7.0,16.6,3.2},{11.6,15.4,5.2},{-10.2,8.4,3.2},{11.2,8.2,3.2},
            {-2.95,4.1,.85},{3.0,3.9,.8}},black)
        for i,q in ipairs({{-8.6,14.2,1.8},{-3.4,15.4,1.6},{3.4,15.4,1.6},{9.0,14.2,1.8},{-6.4,10.6,1.5},{7.6,10.4,1.6}}) do
            put(form("magma"..i%3,F.magma,i%3+1),q[1],q[2],q[3],{turn=i*1.4,cast=false})
            boulder(put,q[1]-q[3]*1.05,q[2]+.35,q[3]*.40,i,black);boulder(put,q[1]+q[3]*.95,q[2]+.55,q[3]*.32,i+1,black)
        end
        local fire=form("goldtorch",Q.torch,{.72,.58,.32})
        pair(put,fire,4.4,14.8,1.25,{contact=.4});pair(put,fire,6.6,10.8,1.2,{contact=.4})
        pebbles(put,24,black)
    end})

-- Will: a starry magenta-indigo cosmic chamber with floating orbs and lit pads.
gym("league.psychic",{.82,.38,.74},{wall={.22,.16,.36},low={.34,.22,.48},trim={.76,.58,.36},
    sun={.64,.52,.68},sky={.50,.44,.72},bounce={.36,.24,.46},haze={.18,.12,.30},fog=.44,vignette=.58,
    floor={style=4,base={.350,.280,.500},deep={.280,.220,.430},bright={.520,.420,.680},
        path={.520,.240,.580},pathDeep={.420,.180,.480},pathBright={.920,.760,.400},trail=carpet},
    place=function(put)
        put(form("j_psychic_stars",Q.stars,11,22,8),0,16.7,1,still)
        along(put,form("j_psychic_arch",Q.arch,{.56,.42,.72},{.36,.18,.56},{.92,.54,.88}),
            {-10.2,-6.8,-3.4,3.4,6.8,10.2},16.9,1.12)
        for i,q in ipairs({{-5.2,9.2},{-5.0,12.6},{6.2,12.6},{7.2,9.2},{-8.2,11.0},{9.4,11.2}}) do
            put(form("j_psychic_pad"..i%2,Q.pad,i%2==0 and {.96,.48,.82} or {.62,.58,1}),q[1],q[2],.92,still)
        end
        for i,q in ipairs({{-4.6,14.8,.62,3.5},{-1.6,15.6,.44,4.7},{2.6,15.6,.52,4.3},{5.6,14.8,.70,3.4}}) do
            put(form("j_psychic_ball"..i%2,Q.ball,i%2==0 and {.92,.44,.82} or {.52,.58,1}),q[1],q[2],q[3]*1.6,{y=q[4],cast=false})
        end
    end})

-- Koga: a dark plum ninja chamber with paper screens, lanterns and poison vats.
gym("league.poison",{.58,.32,.68},{wall={.32,.24,.36},low={.20,.14,.24},trim={.16,.11,.18},
    sun={.56,.46,.58},sky={.46,.38,.56},bounce={.28,.20,.32},haze={.22,.15,.28},fog=.50,vignette=.60,
    floor={style=4,base={.340,.285,.385},deep={.275,.225,.320},bright={.440,.375,.495},
        path={.460,.220,.500},pathDeep={.380,.170,.420},pathBright={.820,.680,.460},trail=carpet},
    place=function(put)
        along(put,form("j_poison_panes",Q.panes,2.9,.35,4.9,4,5,{.16,.11,.18},
            function(t,n) return .66+.06*n,.46+.04*n-.06*t,.76+.06*n end),bays,16.9)
        for i,q in ipairs({{-7.4,13.6},{-3.4,14.8},{4.6,14.8},{8.6,13.6}}) do
            put(form("j_poison_lantern",Q.lantern,{.82,.42,.98}),q[1],q[2],1.35,{y=4.3-.3*(i%2),cast=false})
        end
        pair(put,form("j_poison_vat",R.basin,2.8,5.2,{.56,.26,.70},7),6.9,10.2,1)
        for i,q in ipairs({{-5.4,13.6},{-6.6,14.2},{6.6,13.6},{7.8,14.2},{-9.0,7.2},{10.0,7.0}}) do
            put(form("j_poison_cask"..i%2,R.barrel,i%2==0 and {.48,.28,.56} or {.38,.48,.34}),q[1],q[2],1.15,{contact=.44})
        end
    end})

-- Karen: a moonlit obsidian-and-indigo sanctum with gothic arches and silver lanterns.
gym("league.dark",{.42,.38,.66},{wall={.20,.20,.30},low={.14,.14,.22},trim={.34,.34,.46},
    sun={.48,.48,.62},sky={.38,.42,.64},bounce={.22,.22,.34},haze={.14,.15,.26},fog=.54,vignette=.62,warmth={.96,.98,1.07},
    floor={style=4,base={.260,.265,.340},deep={.205,.210,.280},bright={.360,.365,.460},
        path={.220,.200,.400},pathDeep={.165,.150,.330},pathBright={.740,.760,.880},trail=carpet},
    place=function(put)
        along(put,form("j_dark_arch",Q.arch,{.22,.22,.32},{.26,.28,.54},{.74,.78,.98}),bays,16.9,1.15)
        local col=form("j_dark_col",R.column,{.30,.30,.40})
        pair(put,col,5.4,15.2,1.15,{contact=.7});pair(put,col,7.2,11.4,1.15,{contact=.7});pair(put,col,8.8,7.6,1.15,{contact=.7})
        for i,q in ipairs({{-6.0,13.6},{-2.4,15.0},{3.6,15.0},{7.2,13.6}}) do
            put(form("j_dark_lantern",Q.lantern,{.76,.74,1.0}),q[1],q[2],1.35,{y=4.6-.3*(i%2),cast=false})
        end
        for i,q in ipairs({{-4.2,11.6},{-4.4,14.2},{5.6,11.6},{5.8,14.2},{-6.2,8.8},{7.4,8.6}}) do
            put(form("candles"..i%2,R.candles,i%2+1),q[1],q[2],1.45,{turn=i,contact=.34})
        end
    end})

-- Ruins of Alph: weathered sandstone chamber with ancient masonry and iron torches.
hall("ruins",{wall={.56,.47,.36},low={.46,.38,.29},trim={.40,.32,.24},moss={.58,.52,.36},
    sun={.70,.60,.44},sky={.50,.48,.46},bounce={.36,.30,.24},haze={.28,.22,.17},fog=.48,vignette=.56,
    floor={style=2,base={.670,.575,.415},deep={.565,.475,.335},bright={.760,.670,.510},trail={0,0,0,0}},
    place=function(put)
        for i,x in ipairs(bays) do put(form("j_ruins_wall"..i%3,Q.ruin,i%3+4,3.36),x,16.6,1,still) end
        local col=form("j_ruins_col",R.column,{.76,.66,.48})
        pair(put,col,6.6,13.8,1.3,{contact=.8});pair(put,col,8.4,9.6,1.3,{contact=.8})
        put(form("j_ruins_stump",Q.ruin,8,1.0),-4.8,14.2,.44,{contact=.4})
        put(form("j_ruins_stump",Q.ruin,8,1.0),5.8,14.4,.52,{contact=.4})
        local sandy={1.26,1.10,.88}
        rocks(put,{{-5.8,11.8,1.3},{-6.8,10.6,.8},{7.0,11.8,1.4},{8.2,10.8,.8},{-9.0,6.8,1.6},{10.2,6.6,1.6},{-2.95,4.1,.8}},sandy)
        local fire=form("irontorch",Q.torch,{.34,.30,.32})
        pair(put,fire,5.0,14.8,1.25,{contact=.4});pair(put,fire,7.0,11.4,1.2,{contact=.4})
        pebbles(put,34,sandy)
    end})

-- Sprout Tower and Tin Tower interiors: red-lacquer and cedar pagoda hall.
hall("pagoda",{wall={.74,.58,.40},low={.52,.30,.20},trim={.64,.22,.18},
    sun={.72,.58,.42},sky={.58,.52,.48},bounce={.38,.28,.20},haze={.34,.22,.16},fog=.36,vignette=.48,warmth={1.05,1.0,.94},
    floor=boards({.660,.470,.290},{.560,.385,.235},{.760,.570,.370},{.660,.220,.200},{.540,.170,.165},{.920,.780,.460}),
    place=function(put)
        along(put,form("j_pagoda_panes",Q.panes,2.9,.40,4.9,4,5,{.48,.24,.18},
            function(t,n) return .96+.03*n,.88+.04*n-.04*t,.68+.06*n end),bays,16.9)
        local col=form("j_pagoda_col",R.column,{.74,.24,.20})
        pair(put,col,5.8,14.4,1.15,{contact=.7});pair(put,col,7.8,9.8,1.15,{contact=.7})
        for i,q in ipairs({{-6.8,13.6},{-3.2,14.8},{4.4,14.8},{8.0,13.6}}) do
            put(form("j_pagoda_lantern",Q.lantern,{1.0,.46,.28}),q[1],q[2],1.4,{y=4.5-.25*(i%2),cast=false})
        end
    end})

-- Burned Tower 1F: charred dark-wood pagoda ruin with smoldering embers and ash.
hall("burned_tower",{wall={.26,.22,.22},low={.18,.15,.15},trim={.14,.11,.11},moss={.24,.20,.20},
    sun={.72,.50,.38},sky={.40,.34,.36},bounce={.36,.22,.18},haze={.24,.18,.18},fog=.66,vignette=.62,warmth={1.04,.97,.93},
    floor={style=1,base={.295,.260,.260},deep={.210,.185,.190},bright={.385,.340,.335},path={.345,.300,.295},trail=worn},
    place=function(put)
        local charred={.58,.52,.52}
        local col=form("j_burned_col",R.column,{.20,.17,.18})
        pair(put,col,6.0,14.2,1.12,{contact=.7});pair(put,col,8.2,9.6,1.12,{contact=.7})
        rocks(put,{{-10.4,15.6,5.2},{-6.6,16.6,3.4},{7.4,16.6,3.4},{11.2,15.4,5.4},{-10.0,8.2,3.0},{10.8,8.0,3.0},
            {-2.95,4.1,.85},{3.0,3.9,.8}},charred)
        for i,q in ipairs({{-6.2,11.6,1.25},{7.0,11.4,1.3},{-3.6,14.8,1.35},{4.6,15.0,1.2},{-7.8,7.6,1.0},{8.6,7.4,1.1}}) do
            put(form("magma"..i%3,F.magma,i%3+1),q[1],q[2],q[3],{turn=i*1.4,cast=false})
            boulder(put,q[1]-q[3]*1.05,q[2]+.35,q[3]*.38,i,charred);boulder(put,q[1]+q[3]*.95,q[2]+.55,q[3]*.32,i+1,charred)
        end
        pebbles(put,26,charred)
    end})

-- Tin Tower Roof (Ho-Oh): open-air golden pagoda rooftop above distant peaks.
V.tin_roof={floor={style=4,base={.620,.460,.310},deep={.520,.370,.245},bright={.760,.600,.410},
        path={.740,.300,.220},pathDeep={.620,.230,.170},pathBright={.940,.780,.420},trail={3.9,4.3,0,0}},
    light={-.40,.84,-.34},sun={.86,.72,.48},sky={.48,.52,.64},bounce={.36,.30,.24},
    hazeColor={.78,.72,.64},haze={.74,16,.028,.04},zenith={.24,.40,.76},cloud={1,.94,.84},warmth={1.06,1.01,.93},vignette=.38,
    place=function(put)
        for i,q in ipairs({{-22,50,15},{-4,54,18},{14,50,16},{30,52,18},{-34,52,16}}) do
            put(form("j_tin_peak"..i%2,F.peak,i%2+3),q[1],q[2],q[3],{turn=i*1.4,tall=.66,tint={.58,.54,.64}})
        end
        P.hills(put,"j_tin_hills",44,2.6,100,5.2,{.44,.36,.32},{.58,.46,.36})
        local col=form("j_tin_col",R.column,{.78,.22,.18})
        pair(put,col,6.2,13.8,1.15,{contact=.7});pair(put,col,8.6,8.6,1.15,{contact=.7})
        pair(put,form("j_tin_banner",R.banner,{.90,.66,.22}),5.0,15.0,1.25,still)
        local fire=form("goldtorch",Q.torch,{.72,.58,.32})
        pair(put,fire,4.6,14.4,1.25,{contact=.4});pair(put,fire,7.2,10.6,1.2,{contact=.4})
        for i=1,18 do
            local z=rnd(i,31,5.2,13.6)
            local side=i%2==0 and 1 or -1
            local autumn=i%2==0 and {1.08,.82,.48} or {1.08,.56,.46}
            put(form("blossoms",F.blossoms,4),side*rnd(i,32,3.8,z*.70+.8)+.4,z,rnd(i,33,1.0,1.45),
                {turn=i,sway=.03,contact=.12,tint=autumn})
        end
    end}

-- Mt. Silver Summit (Red): high-altitude snowy mountain peak beneath an alpine sky.
V.summit={floor={style=1,base={.760,.820,.880},deep={.560,.640,.740},bright={.920,.955,.990},path={.820,.870,.920},trail=worn},
    light={-.42,.82,-.36},sun={.76,.78,.82},sky={.52,.60,.74},bounce={.38,.44,.52},moss={.86,.92,.98},
    hazeColor={.78,.86,.94},haze={.76,15,.030,.04},zenith={.22,.38,.74},cloud={.98,.99,1},warmth={.98,1.0,1.04},vignette=.40,
    place=function(put)
        for i,q in ipairs({{-19,48,16},{-3,54,21},{14,50,17},{29,52,19},{-33,52,18},{6,44,12}}) do
            put(form("j_summit_peak"..i%2,F.peak,i%2+4,true),q[1],q[2],q[3],{turn=i*1.3,tall=.78})
        end
        local alpine={1.26,1.44,1.66}
        rocks(put,{{-8.2,15.6,6.0},{-12.0,13.6,7.4},{9.0,15.8,6.2},{12.6,13.2,7.6},{-4.4,18.6,4.4},{5.0,19.4,4.8},
            {-14.6,18,8.5},{15.4,18,8.5},{-6.4,11.4,1.9},{6.8,11.4,2.0},{-2.95,4.1,.9},{3.0,3.9,.85},
            {-8.6,9.0,2.2},{9.0,8.6,2.1},{-1.8,14.8,1.1},{2.4,14.6,1.2}},alpine)
        local snow={2.05,2.08,2}
        for i,q in ipairs({{-5.4,11.4,2.5},{-3.8,13.4,1.8},{6.2,11.6,2.7},{7.6,10.2,1.9},{-1.4,15.2,2.4},{2.0,15.4,2.2}}) do
            put(form("drift",F.boulder,2,2,.14),q[1],q[2],q[3],{y=-.035,turn=i,tint=snow,contact=.48*q[3]})
        end
        pebbles(put,18,alpine)
    end}
end
