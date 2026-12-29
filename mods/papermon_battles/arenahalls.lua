-- Indoor battle scenes: houses, workshops, the tower, gyms and the league.
local _,module=...
local R=module("arenarooms")
local P=module("arenaprops")
local form,rnd,shrub,tuft=P.form,P.rnd,P.shrub,P.tuft
local V={}
local still={cast=false}
local pale={.80,.92,1}

local function tint(c,k,w) w=w or 0;return {c[1]*k+w,c[2]*k+w,c[3]*k+w} end
-- Models with a colour of their own get one shape for each hall.
local function put3(put,name,key,build,x,z,size,options) put(form(key..name,build),x,z,size,options) end

local function hall(name,spec)
    local wall=spec.wall
    V[name]={indoors=true,floor=spec.floor,water=spec.water,stand=spec.water and .1,
        light=spec.light or {-.36,.88,-.31},sun=spec.sun or {.62,.55,.44},
        sky=spec.sky or {.62,.61,.62},bounce=spec.bounce or {.34,.30,.27},moss=spec.moss or {.52,.50,.48},
        hazeColor=spec.haze or tint(wall,.30),haze={spec.fog or .30,10,.09,0},vignette=spec.vignette or .46,
        warmth=spec.warmth,focus={13,40,2.6,4.0},pools=spec.pools,lichen=0,
        place=function(put)
            put3(put,name,"shell",function()
                return R.shell({wall=wall,low=spec.low,trim=spec.trim,bay=spec.bay})
            end,0,0,1,still)
            for _,x in ipairs(spec.windows or {}) do
                put3(put,name,"window",function() return R.window(spec.pane or pale,spec.trim) end,x,16.95,1.18,still)
            end
            for _,x in ipairs(spec.banners or {}) do
                put3(put,name,"banner",function() return R.banner(spec.accent) end,x,16.75,1.25,still)
            end
            spec.place(put)
        end}
end

local boards={style=3,base={.640,.470,.305},deep={.545,.385,.250},bright={.735,.570,.385},
    path={.640,.300,.265},pathDeep={.540,.235,.225},pathBright={.880,.760,.520},trail={3.7,3.6,0,0}}
local light={-.36,.88,-.31}
hall("indoors",{floor=boards,wall={.86,.79,.66},low={.60,.43,.30},trim={.50,.34,.24},windows={-6.8,0,6.8},
    pools={{-3.6,11.6},{1.4,12.4},{6.4,11.6}},light=light,
    place=function(put)
        for i,x in ipairs({-9.6,-4.3,-2.5,2.6,4.4,9.8}) do
            put(form("shelf"..i%2,R.shelf,i%2+1),x,16.2,1.12,{contact=1})
        end
        put(form("table",R.table),-7.6,12.4,1.15,{turn=.12,contact=1.1})
        put(form("table",R.table),8.2,12.0,1.15,{turn=-.15,contact=1.1})
        for i,q in ipairs({{-5.0,14.6,1.5},{6.3,14.4,1.5},{-9.9,9.4,1.6},{10.0,9.0,1.6},{0,15.6,1.2}}) do
            put(form("terracotta_pot",R.pot,{.72,.44,.32}),q[1],q[2],q[3],{contact=.42*q[3]})
            shrub(put,q[1],q[2],q[3]*.62,i,nil,q[3]*.46)
        end
        put(form("crate",R.crate),-8.2,8.4,.95,{turn=.4,contact=.7})
    end})

-- The offices of a company tower.
hall("office",{floor={style=3,base={.720,.740,.775},deep={.630,.655,.705},bright={.820,.840,.870},
        path={.36,.50,.68},pathDeep={.29,.42,.60},pathBright={.82,.88,.95},trail={3.7,3.6,0,0}},
    wall={.86,.88,.91},low={.62,.68,.77},trim={.52,.58,.68},sky={.70,.73,.80},sun={.60,.58,.54},bay=3.4,haze={.44,.50,.62},
    windows={-10.2,-6.8,-3.4,0,3.4,6.8,10.2},pools={{-3.6,11.6},{1.4,12.4},{6.4,11.6}},
    place=function(put)
        for i,q in ipairs({{-8.4,14.0},{-5.4,14.2},{5.2,14.2},{8.2,14.0},{-8.8,10.6},{9.0,10.4}}) do
            put(form("desk"..i%2,R.desk,i%2+1),q[1],q[2],1.16,{turn=rnd(i,2,-.12,.12),contact=1})
        end
        for i,x in ipairs({-10.4,-1.7,1.7,10.4}) do put(form("shelf"..i%2,R.shelf,i%2+1),x,16.2,1.0,{contact=.9}) end
        for i,q in ipairs({{-3.4,15.2,1.35},{3.5,15.4,1.35},{-6.9,8.0,1.3},{7.4,8.0,1.35},{-10.2,12.4,1.5},{10.4,12.4,1.5}}) do
            put(form("white_pot",R.pot,{.90,.91,.93}),q[1],q[2],q[3],{contact=.42*q[3]})
            shrub(put,q[1],q[2],q[3]*.62,i,nil,q[3]*.46)
        end
    end})
-- Hideouts and power plants.
hall("works",{floor={style=4,base={.560,.575,.620},deep={.490,.505,.555},bright={.680,.695,.740},
        path={.50,.52,.57},pathDeep={.42,.44,.50},pathBright={.88,.74,.34},trail={3.9,4.3,0,0}},
    wall={.60,.64,.71},low={.42,.46,.54},trim={.36,.39,.47},sky={.62,.66,.74},sun={.52,.52,.52},bay=3.9,
    place=function(put)
        for i,x in ipairs({-9.4,-7.7,-5.8,-1.0,.8,4.9,7.3,9.1}) do
            put(form("machine"..(i%3).."_"..(i%2),R.machine,i%3+1,i%2==0 and {.40,.90,.78} or {.50,.72,1}),x,15.8,1.12,{contact=.9})
        end
        put(form("pipes",R.pipe,24,{.62,.44,.34}),0,16.4,1,{y=4.4})
        put(form("pipes2",R.pipe,24,{.45,.55,.60}),0,16.5,1,{y=4.95})
        for i,q in ipairs({{-6.6,11.4,1.2},{-7.9,11.9,1.1},{-7.1,11.7,.9,1.2},{6.9,11.6,1.2},{8.2,10.9,1.1},{-8.8,8.0,1.1},
            {9.0,7.8,1.2}}) do
            put(form("crate",R.crate),q[1],q[2],q[3],{turn=rnd(i,2,-.4,.4),y=q[4],contact=not q[4] and .72*q[3] or nil})
        end
        for i,q in ipairs({{-5.2,12.4},{5.6,12.6},{-9.4,10.0},{9.9,10.0},{2.9,14.6}}) do
            put(form("barrel"..i%2,R.barrel,i%2==0 and {.74,.42,.26} or {.32,.50,.64}),q[1],q[2],1.12,{contact=.44})
        end
    end})

hall("tower",{floor={style=4,base={.330,.295,.400},deep={.280,.245,.350},bright={.430,.390,.520},
        path={.3,.3,.3},pathDeep={.3,.3,.3},pathBright={.3,.3,.3},trail={0,0,0,0}},
    wall={.34,.29,.44},low={.25,.21,.34},trim={.21,.18,.29},sky={.42,.38,.58},sun={.46,.40,.50},bounce={.24,.20,.30},
    haze={.30,.24,.42},fog=.72,vignette=.60,warmth={.98,.96,1.05},windows={-6.8,6.8},pane={.50,.48,.86},
    place=function(put)
        local n=0
        for row=0,2 do for i=-4,4 do
            local x=i*2.45+.5+row*.5
            if math.abs(x-.4)>2.0+(row==0 and 1.5 or 0) or row==2 then
                n=n+1
                put(form("grave"..n%2,R.grave,n%2+1),x,10.6+row*2.1,rnd(n,3,1.15,1.45),{turn=rnd(n,4,-.12,.12),contact=.6})
            end
        end end
        for i,q in ipairs({{-4.3,9.9},{5.9,9.9},{-6.6,10.0},{8.1,9.6},{-2.0,14.2},{2.6,14.0},{-8.0,7.4},{8.2,7.0}}) do
            put(form("candles"..i%2,R.candles,i%2+1),q[1],q[2],1.35,{turn=i,contact=.32})
        end
        for i,q in ipairs({{-9.2,9.4,2.6},{9.6,9.0,2.6}}) do
            tuft(put,q[1],q[2],q[3],i,{.62,.55,.82})
        end
    end})
module("arenagyms")(hall,tint)
module("arenajohto")(V,hall,tint)
return V
