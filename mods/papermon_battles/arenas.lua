-- The places a battle can be fought. Positions are metres from the camera,
-- composed around the trainer at the left, the player's Pokémon beside them
-- and the foe further back on the right.
local _,module=...
local F=module("arenaforms")
local V={}
local P=module("arenaprops")
local form,rnd,fir,oak,shrub,boulder,tuft=P.form,P.rnd,P.fir,P.oak,P.shrub,P.boulder,P.tuft
local blossoms,hills=P.blossoms,P.hills

local meadow={style=0,base={.420,.545,.245},deep={.310,.440,.215},bright={.545,.660,.315},
    path={.500,.440,.275},pathDeep={.425,.380,.235},pathBright={.575,.510,.325},trail={.95,2.95,10.4,.80}}
local daylight={light={-.40,.86,-.32},sun={.80,.73,.54},sky={.44,.51,.60},bounce={.28,.32,.27}}

V.forest={floor=meadow,light=daylight.light,sun=daylight.sun,sky=daylight.sky,bounce=daylight.bounce,
    hazeColor={.60,.76,.86},haze={.80,12,.050,.02},zenith={.21,.43,.80},cloud={1,1,1},
    place=function(put)
        -- The first rank frames the foe without standing behind its head.
        for i,q in ipairs({{-5.2,12.9,6.3},{-4.0,15.4,6.0},{-1.75,17.6,6.4},{2.05,14.2,6.2},{4.9,17.2,6.2},
            {7.2,14.6,6.5},{10.3,15.6,6.8},{-8.4,13.6,7.0},{-7.3,9.3,6.2},{8.9,10.4,6.6},{-11.4,12.2,7.2},{12.9,12.4,7.2}}) do
            fir(put,q[1],q[2],q[3],i)
        end
        local n=20
        for row=0,4 do
            local z=19.5+row*3.3
            local reach=z*.82+3
            for x=-reach,reach,2.75 do
                n=n+1
                local at=x+rnd(n,1,-.9,.9)
                if math.abs(at-.9-row*.2)>1.25 or row>2 then
                    fir(put,at,z+rnd(n,2,-1.2,1.2),rnd(n,3,5.6,7.4),n,{1-row*.03,1-row*.02,1})
                end
            end
        end
        for i,q in ipairs({{-7.3,11.7,2.3},{-5.75,11.2,1.35},{1.0,16.3,1.5},{1.85,13.5,1.25},{6.2,11.2,1.95},{5.25,12.4,1.1},
            {7.9,10.6,1.3},{-3.6,14.6,1.4},{-2.95,4.15,1.0},{2.85,3.85,.8},{9.6,8.8,1.6},{-9.2,8.4,1.9}}) do
            boulder(put,q[1],q[2],q[3],i)
        end
        for i,q in ipairs({{-3.55,12.6,1.75},{-6.6,13.3,2.1},{-8.6,11.4,2.0},{-1.0,15.2,1.35},{3.45,14.4,1.4},{4.2,13.3,1.2},
            {6.9,12.7,1.8},{8.6,12.0,1.9},{-5.9,8.0,1.35},{6.6,8.7,1.25},{.1,18.4,1.5},{-10.6,10.2,2.2},{11.0,10.8,2.1},
            {-2.4,18.5,1.7},{5.8,15.4,1.6}}) do
            shrub(put,q[1],q[2],q[3],i)
        end
        put(form("log",F.log),-2.05,13.2,1.42,{turn=.32,contact=1.5})
        put(form("mushrooms",F.mushrooms),-.45,12.6,1.5,{contact=.3})
        put(form("mushrooms",F.mushrooms),-3.15,7.3,1.15,{turn=2,contact=.25})
        put(form("mushrooms",F.mushrooms),5.15,10.6,1.35,{turn=4,contact=.3})
        for i,q in ipairs({{2.5,11.3},{1.5,12.3},{-3.7,6.9},{4.5,9.2},{-2.7,9.9},{5.9,7.4},{.6,11.9},{3.9,6.5}}) do
            boulder(put,q[1],q[2],rnd(i,9,.22,.46),i+1,{1.45,1.30,1.05})
        end
        for i=1,64 do
            local z=rnd(i,21,4.4,15.5)
            local x=rnd(i,22,-1,1)*(z*.80+.6)
            if math.abs(x-.5)>3.2-(z>11 and 1.8 or 0) then tuft(put,x,z,rnd(i,23,.75,1.45),i) end
        end
        for i=1,15 do
            local z=rnd(i,31,5.2,13)
            local side=i%2==0 and 1 or -1
            put(form("blossoms",F.blossoms,4),side*rnd(i,32,3.7,z*.72+.8)+.4,z,rnd(i,33,1.0,1.5),{turn=i,sway=.03,contact=.12})
        end
        for i,q in ipairs({{3.35,3.75,2.3},{2.75,3.5,1.7},{-2.9,3.35,1.8}}) do
            tuft(put,q[1],q[2],q[3],i,{.62,.72,.66})
        end
    end}

V.route={floor=meadow,light=daylight.light,sun=daylight.sun,sky=daylight.sky,bounce=daylight.bounce,
    hazeColor={.66,.80,.90},haze={.72,14,.032,.02},zenith={.23,.47,.84},cloud={1,1,1},
    place=function(put)
        hills(put,"route_hills1",52,1.2,110,7.6,{.33,.47,.34},{.40,.55,.40})
        hills(put,"route_hills2",42,4.1,92,4.4,{.33,.49,.27},{.45,.60,.32})
        hills(put,"hills3",33,2.2,76,2.2,{.36,.52,.25},{.48,.62,.30})
        for i,q in ipairs({{-6.4,13.8,4.6},{7.6,15.4,5.0},{-10.2,15.8,5.2},{11.6,14.2,5.2},{-3.6,23.5,4.6},{4.4,25,4.8},
            {-8.8,8.6,4.7},{12.5,20,5.2},{-13,21,5}}) do
            oak(put,q[1],q[2],q[3],i)
        end
        for i=1,13 do
            local side=i%2==0 and 1 or -1
            fir(put,side*rnd(i,51,6,25),rnd(i,52,25,33),rnd(i,53,4.4,5.8),i)
        end
        for i=0,4 do put(form("fence",F.fence),-9.6+i*1.8,12.9+.10*i,1,{contact=.0,turn=-.05}) end
        for i=0,4 do put(form("fence",F.fence),2.75+i*1.8,13.5-.12*i,1,{turn=.06}) end
        put(form("sign",F.sign),2.15,12.9,1.12,{turn=-.12,contact=.4})
        for i,q in ipairs({{-7.8,12.2,1.5},{5.9,12.0,1.35},{9.1,12.6,1.9},{-4.6,15.8,1.5},{-6.2,8.3,1.15},{7.2,9.0,1.2},
            {1.2,20,1.5},{-1.8,21,1.7},{-11.4,11.4,2}}) do
            shrub(put,q[1],q[2],q[3],i)
        end
        for i,q in ipairs({{-5.6,11.4,1.2},{7.4,11.0,1.45},{-2.95,4.1,.8},{3.0,3.9,.85},{6.4,11.7,.7},{-9.8,9.6,1.5}}) do
            boulder(put,q[1],q[2],q[3],i)
        end
        for i,q in ipairs({{2.9,10.9},{-3.7,6.9},{4.5,9.2},{-2.7,10.6},{5.9,7.4}}) do
            boulder(put,q[1],q[2],rnd(i,9,.20,.40),i+1,{1.45,1.30,1.05})
        end
        for i=1,84 do
            local z=rnd(i,21,4.4,17)
            local x=rnd(i,22,-1,1)*(z*.80+.6)
            if math.abs(x-.5)>3.2-(z>11 and 1.8 or 0) then tuft(put,x,z,rnd(i,23,.75,1.6),i) end
        end
        blossoms(put,26,5.2,15,3.6)
    end}

-- Tall grass on every side of a trodden clearing.
local pasture={style=0,base={.300,.445,.215},deep={.215,.350,.180},bright={.420,.560,.265},
    path={.395,.500,.250},pathDeep={.330,.430,.215},pathBright={.470,.570,.290},trail={.95,2.95,10.4,.80}}
V.tallgrass={floor=pasture,light=daylight.light,sun=daylight.sun,sky=daylight.sky,bounce=daylight.bounce,
    hazeColor={.66,.80,.90},haze={.72,14,.036,.03},zenith={.23,.47,.84},cloud={1,1,1},
    place=function(put)
        hills(put,"grass_hills1",50,3.4,110,8.4,{.31,.45,.36},{.38,.53,.42})
        hills(put,"grass_hills2",36,6.3,84,3.6,{.30,.46,.27},{.42,.58,.32})
        for i,q in ipairs({{-9.6,14.6,5.6},{9.8,13.2,5.4},{13.4,17.6,6.0},{-14.2,18.4,6.0},{4.6,22.5,4.6}}) do
            oak(put,q[1],q[2],q[3],i+1)
        end
        for i=1,17 do
            local side=i%2==0 and 1 or -1
            fir(put,side*rnd(i,51,1.5,24),rnd(i,52,25,33),rnd(i,53,4.6,6.4),i+2)
        end
        for i,q in ipairs({{-7.4,9.4,1.5},{7.9,9.0,1.7},{-4.9,15.8,1.5},{2.0,18.4,1.4},{6.4,15.6,1.6}}) do
            shrub(put,q[1],q[2],q[3],i,{.86,.95,.86})
        end
        for row=0,17 do
            local z=4.5+row*.86
            local reach=z*.80+2
            for column=-10,10 do
                local i=row*31+column
                local x=column*1.62+row%2*.81+rnd(i,61,-.3,.3)
                -- The clearing reaches from the trainer to the foe.
                local open=((x-.7)/(3.1+z*.06))^2+((z-7.2)/4.9)^2
                if math.abs(x)<reach and open>1 then
                    put(form("thicket"..i%3,F.thicket,i%3+1),x,z+rnd(i,62,-.2,.2),rnd(i,63,.92,1.22),
                        {turn=rnd(i,64,-.35,.35),sway=.06,contact=.55})
                end
            end
        end
        for i=1,26 do
            local z=rnd(i,21,4.6,11.4)
            local x=rnd(i,22,-3,3.6)
            if math.abs(x-.5)>1.7 then tuft(put,x,z,rnd(i,23,.6,1.1),i,{.80,.92,.84}) end
        end
        for i,q in ipairs({{-2.9,4.15,.7},{3.2,4.6,.75},{2.5,11.6,.5}}) do boulder(put,q[1],q[2],q[3],i) end
    end}

-- Stepping stones carry both sides across water.
local function stones(put)
    put(form("slab1",F.slab,1),-1.15,4.55,2.05,{tall=1,turn=.2})
    put(form("slab2",F.slab,3),3.15,10.2,1.55,{tall=1,turn=1.4})
end
-- The same clearing beside a lake, for battles on ponds and rivers.
V.pond={stand=.1,floor=meadow,water={.27,.52,.66},light=daylight.light,sun={.74,.69,.54},sky=daylight.sky,bounce={.27,.34,.36},
    hazeColor={.62,.78,.87},haze={.80,13,.045,.02},zenith={.21,.44,.81},cloud={1,1,1},
    place=function(put)
        put(form("land",F.land,80,18.4,58,.42,.56,.25),0,0,1)
        stones(put)
        for i,q in ipairs({{-6.6,19.9,6.0},{-3.2,20.8,6.3},{.4,21.4,6.0},{3.5,20.2,6.4},{6.9,19.8,6.0},{10.4,19.6,6.6},
            {-10.2,19.8,6.6},{-13.6,19.4,6.8},{13.8,19.6,6.8}}) do
            fir(put,q[1],q[2],q[3],i)
        end
        for i=1,26 do
            local z=rnd(i,61,23,33)
            fir(put,(i/13-1)*(z*.85+2),z,rnd(i,62,5.6,7.2),i,{.96,.98,1})
        end
        for i,q in ipairs({{-7.6,12.4,2.1},{-6.0,13.0,1.2},{7.4,12.0,2.0},{6.1,13.6,1.15},{-3.0,4.15,.95},{3.2,4.0,.9},
            {-1.6,16.6,1.3},{10.3,11,2.3},{-10.6,10.8,2.4},{1.7,17.4,1.0}}) do
            boulder(put,q[1],q[2],q[3],i)
        end
        for i=1,46 do
            local side=i%2==0 and 1 or -1
            local z=rnd(i,63,6,17)
            tuft(put,side*rnd(i,64,z*.42+1.4,z*.72+1),z,rnd(i,65,1.5,3.1),i,{.86,.96,.86})
        end
        for i,q in ipairs({{-4.3,10.2,1.7},{4.8,10.4,1.8},{-5.2,7.3,1.6},{5.3,7.0,1.6},{-2.2,13.4,1.6},{2.8,14.6,1.5},{-3.3,5.6,1.3}}) do
            put(form("lilies"..i%2,F.lilies,i%2),q[1],q[2],q[3],{turn=i})
        end
    end}
V.sea={stand=.1,floor=meadow,water={.20,.47,.70},light={-.38,.84,-.39},sun={.74,.70,.58},sky={.46,.55,.64},bounce={.27,.36,.42},
    hazeColor={.70,.85,.93},haze={.82,14,.040,.05},zenith={.18,.45,.86},cloud={1,1,1},
    place=function(put)
        stones(put)
        for i,q in ipairs({{-8.6,17,3.7},{-6.4,18.6,2.4},{8.7,16.4,3.4},{10.8,18.0,4.6},{-12.6,19,5.0},{-6.6,11.6,1.35},
            {6.9,11.0,1.3},{3.1,20,1.5},{-3.05,4.05,.9}}) do
            boulder(put,q[1],q[2],q[3],i,{1.02,.96,.92})
        end
        hills(put,"sea_isle",46,2.7,70,3.6,{.34,.50,.36},{.44,.60,.40})
        for i,q in ipairs({{-9.2,18.4,4.4},{-10.7,19.4,5.0},{10.2,19.2,4.7},{12.4,18.8,5.2}}) do
            put(form("palm"..i%2,F.palm,i%2+1),q[1],q[2],q[3],{turn=i*2.2,y=1.0,sway=.02})
        end
    end}
V.beach={floor={style=2,base={.800,.710,.520},deep={.690,.590,.415},bright={.875,.800,.625},trail={0,0,0,0}},
    light={-.40,.86,-.32},sun={.70,.64,.50},sky={.46,.52,.58},bounce={.38,.35,.30},moss={.62,.58,.45},
    hazeColor={.72,.87,.94},haze={.80,15,.036,.05},zenith={.18,.46,.87},cloud={1,1,1},
    place=function(put)
        put(form("shore",F.shore,64,44,{.24,.56,.70}),0,13.4,1)
        hills(put,"isle",50,2.7,70,3.2,{.34,.50,.36},{.44,.60,.40})
        for i,q in ipairs({{-6.5,12.0,5.4},{-8.8,11.0,6.0},{7.7,12.2,5.6},{10.0,10.6,6.2},{-10.8,13.6,5.8},{12.4,13.0,6}}) do
            put(form("palm"..i%2,F.palm,i%2+1),q[1],q[2],q[3],{turn=i*2.2+1,sway=.02,contact=.75})
        end
        for i,q in ipairs({{-7.4,10.6,1.8},{-5.9,11.3,1.0},{6.6,11.3,1.6},{8.3,10.0,2.0},{-2.95,4.1,.85},{3.0,3.9,.8},
            {-9.5,16.5,2.4},{8.6,17.5,2.8},{5.4,16.0,1.2}}) do
            boulder(put,q[1],q[2],q[3],i,{1.12,1.02,.92})
        end
        put(form("log",F.log),-3.5,11.5,1.05,{turn=-.35,contact=1.1,tint={1.25,1.25,1.2}})
        for i=1,26 do
            local z=rnd(i,21,5,12)
            local side=i%2==0 and 1 or -1
            tuft(put,side*rnd(i,22,3.4,z*.75+.8),z,rnd(i,23,1.0,2.0),i,{1.06,1.0,.84})
        end
        for i=1,18 do
            local z=rnd(i,24,4.4,12)
            boulder(put,rnd(i,25,-1,1)*(z*.7+.5),z,rnd(i,26,.08,.2),i,{1.6,1.45,1.3})
        end
    end}
local rocky={style=1,base={.560,.480,.385},deep={.430,.365,.305},bright={.660,.580,.470},path={.600,.520,.400},trail={.95,2.95,10.4,.80}}
V.mountain={floor=rocky,light={-.42,.84,-.34},sun={.80,.70,.54},sky={.44,.49,.58},bounce={.34,.30,.26},
    hazeColor={.72,.81,.90},haze={.80,15,.030,.03},zenith={.20,.42,.80},cloud={1,1,1},
    place=function(put)
        for i,q in ipairs({{-17,48,15},{-3,54,19},{13,50,16},{27,52,18},{-31,52,18},{5,44,8}}) do
            put(form("peak"..i%2,F.peak,i%2+2,true),q[1],q[2],q[3],{turn=i*1.3,tall=.72})
        end
        for i,q in ipairs({{-7.4,15.2,5.8},{-11.4,13.4,7.4},{8.3,15.6,6.2},{12.2,13.0,7.6},{-3.9,18.2,4.4},{4.6,19.4,4.8},{-14,18,9},
            {15,18,9},{.4,22.5,3.6}}) do
            boulder(put,q[1],q[2],q[3],i,{1.18,1.02,.88})
        end
        for i,q in ipairs({{-6.4,11.2,1.9},{-5.0,12.0,1.1},{6.6,11.2,2.0},{5.4,12.5,1.1},{-2.95,4.1,.95},{3.0,3.9,.9},{-8.5,9.0,2.3},
            {8.9,8.6,2.2},{-1.7,14.4,1.0},{2.3,14.2,1.2}}) do
            boulder(put,q[1],q[2],q[3],i+1,{1.22,1.06,.90})
        end
        P.pebbles(put,30,{1.3,1.14,.98})
        for i=1,26 do
            local z=rnd(i,21,5,13)
            local side=i%2==0 and 1 or -1
            tuft(put,side*rnd(i,22,3.5,z*.75+.8),z,rnd(i,23,.7,1.5),i,{1.12,.98,.76})
        end
    end}
-- The slopes of a volcano, with black rock, lava and a sky full of ash.
V.volcano={floor={style=1,base={.335,.270,.255},deep={.240,.190,.190},bright={.420,.345,.315},path={.395,.325,.295},
        trail={.95,2.95,10.4,.80}},
    light={-.42,.84,-.34},sun={.78,.56,.40},sky={.44,.37,.40},bounce={.42,.25,.18},moss={.30,.24,.24},
    hazeColor={.80,.56,.44},haze={.78,14,.034,.03},zenith={.30,.26,.36},cloud={.86,.66,.58},warmth={1.05,.99,.93},vignette=.44,
    place=function(put)
        put(form("volcano",F.volcano,3),-4.2,46,30,{turn=.35,tall=.66})
        for i,q in ipairs({{15,50,13},{27,48,15},{-28,50,14}}) do
            put(form("bare_peak"..i%2,F.peak,i%2+2),q[1],q[2],q[3],{turn=i*1.3,tall=.62,tint={.58,.46,.46}})
        end
        local black={.72,.60,.58}
        for i,q in ipairs({{-7.6,15.0,5.4},{-11.6,13.2,7.2},{8.5,15.4,5.8},{12.4,12.8,7.4},{5.2,19.6,3.8},{-14.5,18,8},{15.5,18,8}}) do
            boulder(put,q[1],q[2],q[3],i,black)
        end
        for i,q in ipairs({{-6.1,12.6,2.9},{-8.4,10.4,3.6},{7.4,12.2,3.1},{9.4,10.2,3.9},{3.4,17.2,2.4},{-3.4,18.0,2.6}}) do
            put(form("spire"..i%3,F.spire,i%3+1),q[1],q[2],q[3],{turn=i*1.9,contact=.4*q[3]*.5,tint={.66,.54,.52}})
        end
        for i,q in ipairs({{-5.2,8.8,1.25},{5.7,9.0,1.35},{-2.6,14.0,1.5},{3.0,14.6,1.2},{8.4,7.2,1.1},{-7.8,6.7,1.2},{.2,18.4,1.7}}) do
            put(form("magma"..i%3,F.magma,i%3+1),q[1],q[2],q[3],{turn=i*1.4,cast=false})
            boulder(put,q[1]-q[3]*1.05,q[2]+.35,q[3]*.42,i,black)
            boulder(put,q[1]+q[3]*.95,q[2]+.55,q[3]*.34,i+1,black)
        end
        for i,q in ipairs({{-2.95,4.1,.9},{3.0,3.9,.85},{6.7,11.0,1.3},{-6.6,10.8,1.2}}) do boulder(put,q[1],q[2],q[3],i+1,black) end
        P.pebbles(put,30,{.80,.66,.62})
    end}
local function caveWalls(put,tint)
    for i=0,13 do
        local a=(i/13-.5)*2.5
        boulder(put,math.sin(a)*18.5,6+math.cos(a)*16,rnd(i,71,7.0,9.4),i,tint)
    end
end
local function cave(water)
    return {indoors=true,water=water,stand=water and .1,floor={style=1,base={.450,.375,.360},deep={.330,.275,.285},
        bright={.560,.480,.440},path={.500,.420,.370},trail={.95,2.95,10.4,.80}},
        light={-.34,.90,-.27},sun={.80,.68,.52},sky={.42,.41,.56},bounce={.30,.26,.30},moss={.34,.31,.36},
        hazeColor={.135,.115,.195},haze={.90,11,.075,.0},warmth={1.05,1.0,.98},vignette=.50,focus={13,34,2.6,4.0},
        place=function(put)
            local brown={.98,.84,.80}
            caveWalls(put,brown)
            put(form("caveRoof",F.caveRoof),0,16,1,{y=6.6,tint=brown,cast=false})
            for i,q in ipairs({{-6.9,13.0,3.6},{-5.0,14.6,2.6},{7.0,13.4,3.9},{5.3,15.2,2.5},{-8.8,10.4,4.2},{9.4,10.2,4.4},
                {-2.1,16.2,2.4},{1.9,16.6,2.9},{-10.4,8,5},{11,8,5}}) do
                put(form("spire"..i%3,F.spire,i%3+1),q[1],q[2],q[3],{turn=i*1.3,contact=q[3]*.24,tint=brown,tall=1.05})
            end
            for i,q in ipairs({{-4.4,10.8,3.0},{-2.0,13.4,2.2},{3.7,13.0,2.6},{.7,15.4,2.4},{6.4,11.0,3.3},{-7.0,12.6,3.6},
                {8.6,12.4,3.6},{-5.6,15.4,3},{2.4,11.6,1.7}}) do
                put(form("spire"..i%3,F.spire,i%3+1),q[1],q[2],q[3]*.8,{y=6.6,tall=-1.25,turn=i*2.1,tint=brown})
            end
            for i,q in ipairs({{-5.9,11.0,1.8},{6.2,11.3,1.6},{-2.95,4.1,.95},{3.0,3.9,.9},{7.6,9.4,1.5},{-7.4,8.8,1.7},
                {-3.7,13.6,1.2},{3.4,14.0,1.2}}) do
                boulder(put,q[1],q[2],q[3],i,brown)
            end
            if water then return stones(put) end
            P.pebbles(put,30,brown)
        end}
end
V.cave,V.cavepool=cave(),cave({.13,.27,.40})

local function icecave(water)
    return {indoors=true,water=water,stand=water and .1,floor={style=1,base={.690,.800,.870},deep={.460,.600,.750},
        bright={.880,.940,.990},path={.770,.850,.920},trail={.95,2.95,10.4,.80}},
        light={-.34,.90,-.27},sun={.56,.57,.53},sky={.39,.46,.57},bounce={.25,.33,.43},moss={.86,.93,.98},
        hazeColor={.065,.145,.250},haze={.85,10,.080,0},warmth={.98,1,1.02},vignette=.44,
        place=function(put)
            caveWalls(put,P.frost)
            put(form("caveRoof",F.caveRoof),0,12.7,1,{y=7.5,tint=P.frost,cast=false})
            -- Ice pillars flank the fight. Leave a quiet stretch of wall behind the foe.
            for i,q in ipairs({{-7.8,13.6,3.9},{-5.6,13.2,2.1},{-1.6,15.8,1.8},{-.3,15.2,1.1},{7.7,13.8,2.4},{9.4,13.2,3.7},
                {-8.8,9.6,2.2},{9.2,9.6,2.4}}) do
                P.icePillar(put,q[1],q[2],q[3],i)
            end
            -- Stretch the hanging spires into long, narrow icicles.
            for i,q in ipairs({{-9.8,11.0,3.7},{-7.6,10.6,3.3},{-6.4,11.4,2.7},{-4.4,10.6,3.4},{-3.7,11.7,3.6},
                {-2.0,10.8,2.7},{-.8,11.6,3.0},{.1,11.2,3.8},{.9,10.6,3.3},{5.2,11.4,3.1},{6.6,11.0,3.7},
                {7.3,10.8,3.0},{9.2,11.0,3.7}}) do
                P.icicle(put,q[1],q[2],q[3],i)
            end
            for i,q in ipairs({{-5.9,11.0,1.8},{6.2,11.3,1.6},{-4.1,4.5,.95},{3.0,3.9,.9},{7.6,9.4,1.5},{-7.4,8.8,1.7},
                {-3.7,13.6,1.2},{.5,14.4,1.1}}) do
                boulder(put,q[1],q[2],q[3],i,P.frost)
            end
            -- Low banks of snow at the foot of the ice.
            local snow={2.05,2.08,2}
            for i,q in ipairs({{-5.3,11.0,2.6},{-4.1,11.8,1.4},{-1.6,14.9,2.7},{6.6,11.1,2.9},{7.6,10.4,1.8}}) do
                put(form("drift",F.boulder,2,2,.14),q[1],q[2],q[3],{y=-.035,turn=i,tint=snow,contact=.48*q[3]})
            end
            if water then return stones(put) end
            P.pebbles(put,18,P.frost)
        end}
end
V.icecave,V.icecavepool=icecave(),icecave({.085,.25,.355})
for name,venue in pairs(module("arenahalls")) do V[name]=venue end
return V
