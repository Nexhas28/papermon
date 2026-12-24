-- The name and HP cards, and the command and move buttons, drawn at the
-- window's own resolution in the 1280x720 space of the battle scene.
local mod=...
local G=love.graphics
local Ui=require("src.core.game3.battle.ui")
local Anim=require("src.core.game3.battle.anim")
local State=require("src.core.game3.battle.state")
local Healthbox=require("src.core.game3.battle.healthbox")
local Moves=require("src.core.game3.battle.moves")
local Types=require("src.core.game3.battle.types")
local Pokemon=require("src.core.game3.pokemon")
local Levels=require("src.ui.LevelDisplay")
local GameFont=require("src.ui.game3.frlg_font")
local C={}
local floor,max,min=math.floor,math.max,math.min

local navy,edge={.045,.065,.125,.90},{.80,.87,.97,.85}
-- One colour for each of the game's type numbers.
local types={[0]={.62,.62,.55},{.76,.28,.22},{.52,.60,.88},{.62,.32,.66},{.80,.66,.36},{.68,.58,.32},{.58,.68,.20},{.42,.36,.60},
    {.60,.62,.72},{.40,.56,.52},{.90,.46,.22},{.30,.52,.88},{.36,.68,.34},{.92,.76,.22},{.92,.38,.54},{.46,.78,.82},{.44,.32,.86},
        {.36,.30,.28}}
local ailments={{"PSN",.62,.32,.66},{"PAR",.80,.64,.14},{"SLP",.44,.48,.56},{"FRZ",.30,.62,.78},{"BRN",.84,.36,.20}}

local fonts,fontOrder={},{}
local zoom=1
local maxFonts=24
local outlines={}
for i=0,7 do
    local a=i*math.pi/4
    outlines[i+1]={math.cos(a)*1.6,math.sin(a)*1.6+.5}
end
local function releaseFont(f)
    if f and f.release then f:release() end
end
function C.dispose()
    for _,f in pairs(fonts) do releaseFont(f) end
    fonts,fontOrder={},{}
end
-- Call with the size of one unit in screen pixels before drawing.
function C.begin(scale)
    if scale~=zoom then
        C.dispose()
        zoom=scale
    end
end
local function font(size)
    local px=max(6,floor(size*zoom+.5))
    local f=fonts[px]
    if not f then
        if #fontOrder>=maxFonts then
            local oldest=table.remove(fontOrder,1)
            releaseFont(fonts[oldest])
            fonts[oldest]=nil
        end
        f=G.newFont(px,"normal",1)
        fonts[px]=f
        fontOrder[#fontOrder+1]=px
    end
    return f,1/zoom
end

local function width(text,size,f,k)
    if not f then f,k=font(size) end
    if text~="" and f:hasGlyphs(text) then return f:getWidth(text)*k+1 end
    return GameFont.measure(text)*size/12
end
-- align: 0 starts at x, .5 centres on it, 1 ends there.
local function label(text,x,y,size,align,limit,color)
    text=tostring(text)
    if text=="" then return end
    local f,k=font(size)
    local w=width(text,size,f,k)
    local fit=limit and min(1,limit/w) or 1
    x=x-w*fit*(align or 0)
    color=color or {1,1,1}
    if not f:hasGlyphs(text) then
        G.setColor(color[1],color[2],color[3],1)
        G.push()
        G.translate(x,y)
        G.scale(size/12*fit,size/12)
        GameFont.draw(text,0,0)
        G.pop()
        return
    end
    G.setFont(f)
    G.setColor(.02,.03,.07,.85)
    local sx,sy=k*fit,k
    for i=1,8 do
        local o=outlines[i]
        G.print(text,x+o[1],y+o[2],0,sx,sy)
    end
    G.setColor(color[1],color[2],color[3],1)
    G.print(text,x,y,0,sx,sy)
    -- A second pass, half a unit over, makes the built-in font bold.
    G.print(text,x+.7,y,0,sx,sy)
end

local function plate(points,color,line)
    G.setColor(color)
    G.polygon("fill",points)
    G.setColor(line or edge)
    G.setLineWidth(1.6)
    G.polygon("line",points)
end
local function meter(x,y,w,h,ratio,r,g,b)
    local s=h*.5
    G.setColor(.01,.015,.04,.95)
    G.polygon("fill",x-2,y-2,x+w+s+2,y-2,x+w+2,y+h+2,x-s-2,y+h+2)
    if ratio<=0 then return end
    local l=w*ratio
    G.setColor(r,g,b)
    G.polygon("fill",x,y,x+l+s,y,x+l,y+h,x-s,y+h)
    G.setColor(1,1,1,.38)
    G.polygon("fill",x,y,x+l+s,y,x+l+s*.6,y+h*.34,x-s*.4,y+h*.34)
end

local function typeColor(id) return types[tonumber(id) or 0] or types[0] end

-- side is "player" or "enemy". The enemy's card mirrors the player's.
function C.card(st,side,edgeX,top,time)
    local mon=Anim.shownBattler(side,st[side])
    if not mon or not mon.mon then return end
    local player=side=="player"
    local pres=Anim.present(side)
    local sp=Ui.picArgs(mon,mon.species)
    local accent=typeColor(Pokemon.types(mon.species)[1])
    local ratio,hp,maximum=Anim.displayHpRatio(side,mon)
    local status=ailments[Healthbox.shownAilment(pres,mon) or 0]
    local caught=not player and not status and Healthbox.shouldShowCaughtMarker(st,mon)
    local bounce=not player and Ui.bounceOffset("hb",1) or 0
    G.push()
    G.translate(edgeX,top+bounce*1.5)
    G.push()
    if not player then G.scale(-1,1) end
    if player or status or caught then
        plate({92,64,378,64,360,88,92,88},{accent[1]*.52,accent[2]*.52,accent[3]*.52,.92})
    end
    plate({62,8,392,8,418,36,392,64,62,64},navy)
    plate({62,-6,120,52,62,110,4,52},{accent[1]*.42+.02,accent[2]*.42+.02,accent[3]*.42+.03,.96})
    G.setColor(1,1,1,.16)
    G.polygon("line",62,3,111,52,62,101,13,52)
    G.pop()
    local icon=Pokemon.icon(sp)
    if icon and icon.image then
        G.setColor(1,1,1)
        local frame=icon.quads[ratio>0 and floor(time*(ratio>.2 and 3 or 1.5))%icon.frames or 0]
        G.draw(icon.image,frame,(player and 62 or -62)-40,4,0,2.5,2.5)
    end
    local x=player and 130 or -384
    local name=State.displayName(mon)
    local limit=164
    label(name,x,13,20,0,limit)
    local gender=mon.mon.gender or Pokemon.gender(mon.species,mon.mon.personality)
    local male=gender=="M" or gender=="male"
    local female=gender=="F" or gender=="female"
    if male or female then
        local after=x+min(limit,width(name,20))+7
        local r,g,b=.42,.68,1
        if female then r,g,b=1,.50,.62 end
        G.setColor(r,g,b)
        G.setLineWidth(2)
        if male then
            G.circle("line",after+5,27,4.6)
            G.line(after+8.4,23.4,after+13,18.6,after+8.6,18.6)
            G.line(after+13,18.6,after+13,23)
        else
            G.circle("line",after+5,22,4.6)
            G.line(after+5,26.6,after+5,33.6)
            G.line(after+1.4,30.2,after+8.6,30.2)
        end
    end
    if Levels.visible(mon.mon,"battle."..side,mod.game) then
        label("Lv "..tostring((pres and pres.displayLevel) or mon.mon.level),x+254,15,16,1)
    end
    label("HP",x,41,12,0,nil,{1,.86,.42})
    local r,g,b=.30,.88,.36
    if ratio<=.2 then r,g,b=.96,.28,.24 elseif ratio<=.5 then r,g,b=.98,.78,.22 end
    meter(x+30,43,146,11,ratio,r,g,b)
    label(max(ratio>0 and 1 or 0,floor(hp+.5)).."/"..floor(maximum+.5),x+254,40,13,1,68)
    if player then
        label("EXP",x-6,69,11,0,nil,{.62,.90,1})
        meter(x+30,72,status and 132 or 186,8,(Anim.displayExpRatio(side,mon)),.26,.80,.98)
    end
    if status then
        local s=player and x+180 or x+30
        plate({s+6,66,s+48,66,s+42,86,s,86},{status[2],status[3],status[4],1})
        label(status[1],s+24,68.5,12,.5)
    elseif caught then
        label("CAUGHT",x+104,69,12,.5,nil,{1,.9,.6})
    end
    G.pop()
end

-- The balls of a trainer's team, while the game shows them.
local balls={ok={.92,.30,.26},status={.94,.74,.24},faint={.34,.36,.42}}
function C.team(bar,edgeX,top,player)
    if not bar or not bar.visible then return end
    for i=1,6 do
        local color=balls[bar.balls and bar.balls[i] or "empty"]
        local x=edgeX+(player and 1 or -1)*(142+(player and i-1 or 6-i)*28)
        local points={x,top-9,x+9,top,x,top+9,x-9,top}
        plate(points,color and {color[1],color[2],color[3],1} or {.05,.07,.13,.6})
    end
end

-- Two rows of two buttons that end at x,y. Returns their left edge.
local function grid(x,y,w,h,index,draw)
    for i=1,4 do
        local l=x-(w+8)*(2-(i-1)%2)+8
        local t=y-(h+8)*(2-floor((i-1)/2))+8
        local on=i==index
        plate({l+12,t,l+w,t,l+w-12,t+h,l,t+h},on and {.80,.24,.20,.96} or navy,on and {1,.94,.80,1} or edge)
        draw(i,l,t,on)
    end
    return x-(w+8)*2+8
end
-- The box for the game's messages. Its own text goes on top.
function C.message(x,y,w,h)
    plate({x-w-2,y-h,x,y-h,x-14,y,x-w-16,y},navy)
end
local actions={"FIGHT","BAG","POKéMON","RUN"}
function C.commands(x,y)
    grid(x,y,178,46,Ui._menuIndex,function(i,l,t) label(actions[i],l+89,t+11,20,.5,150) end)
end
function C.moves(st,x,y)
    local mon=st.player and st.player.mon
    if not mon then return end
    local left=grid(x,y,218,46,Ui._moveIndex,function(i,l,t)
        local move=mon.moves and mon.moves[i]
        if not move or move==0 or move=="" then return label("-",l+109,t+11,19,.5) end
        local color=typeColor(Ui.moveTypeOf(mon,i,Moves.get(move)))
        G.setColor(color[1],color[2],color[3],1)
        G.polygon("fill",l+13.5,t+2,l+25,t+2,l+13,t+44,l+1.5,t+44)
        label(Moves.displayName(move),l+116,t+12,18,.5,176)
    end)
    local slot=Ui._moveIndex
    local move=mon.moves and mon.moves[slot]
    if not move or move==0 or move=="" then return end
    local def=Moves.get(move)
    local kind=Ui.moveTypeOf(mon,slot,def)
    local color=typeColor(kind)
    local pp=mon.pp and mon.pp[slot] or 0
    local most=mon.maxPp and mon.maxPp[slot] or (def and def.pp) or pp
    local w=126
    plate({left-w+4,y-100,left-4,y-100,left-30,y,left-w-22,y},navy)
    G.setColor(color[1],color[2],color[3],1)
    G.polygon("fill",left-w+10,y-86,left-20,y-86,left-28,y-56,left-w+2,y-56)
    label(Types.name(kind),left-w+48,y-82,17,.5,88)
    label("PP "..pp.."/"..most,left-w+40,y-40,17,.5,100,pp<=most/4 and {1,.62,.40} or nil)
end
return C
