-- The name and HP cards, command and move buttons, and message box for
-- Pokémon Crystal, drawn at the window's own resolution in the 1280x720 scene.
local _=...
local G=love.graphics
local okAssets,Assets=pcall(require,"src.render.Assets")
if not okAssets or type(Assets)~="table" then Assets=nil end
local okPal,GbcPalette=pcall(require,"src.render.GbcPalette")
if not okPal or type(GbcPalette)~="table" then GbcPalette=nil end
local okTypes,TypeChart=pcall(require,"src.battle.TypeChart")
if not okTypes or type(TypeChart)~="table" then TypeChart=nil end
local okLevels,Levels=pcall(require,"src.ui.LevelDisplay")
if not okLevels or type(Levels)~="table" then Levels=nil end
local okHud,BattleHud=pcall(require,"src.ui.gen2.BattleHud")
if not okHud or type(BattleHud)~="table" then BattleHud=nil end
local C={}
local floor,max,min=math.floor,math.max,math.min

local navy,edge={.045,.065,.125,.90},{.80,.87,.97,.85}
-- One colour for each Gen 2 type identifier.
local types={
    NORMAL={.62,.62,.55},FIGHTING={.76,.28,.22},FLYING={.52,.60,.88},POISON={.62,.32,.66},
    GROUND={.80,.66,.36},ROCK={.68,.58,.32},BUG={.58,.68,.20},GHOST={.42,.36,.60},
    STEEL={.60,.62,.72},CURSE_TYPE={.40,.56,.52},FIRE={.90,.46,.22},WATER={.30,.52,.88},
    GRASS={.36,.68,.34},ELECTRIC={.92,.76,.22},PSYCHIC_TYPE={.92,.38,.54},PSYCHIC={.92,.38,.54},
    ICE={.46,.78,.82},DRAGON={.44,.32,.86},DARK={.36,.30,.28},BIRD={.62,.62,.55},
}
local ailments={
    poison={"PSN",.62,.32,.66},toxic={"PSN",.62,.32,.66},
    paralyze={"PAR",.80,.64,.14},sleep={"SLP",.44,.48,.56},
    freeze={"FRZ",.30,.62,.78},burn={"BRN",.84,.36,.20},
}

local fonts,fontOrder,widths={},{},{}
local iconQuads={}
local zoom=1
local maxFonts=24
local defaultWhite={1,1,1}
local goldColor={1,.86,.42}
local expColor={.62,.90,1}
local caughtColor={1,.9,.6}
local lowPpColor={1,.62,.40}
local selFill,selEdge={.80,.24,.20,.96},{1,.94,.80,1}
local emptyBall={.05,.07,.13,.6}
local cardSubPts={92,64,378,64,360,88,92,88}
local cardMainPts={62,8,392,8,418,36,392,64,62,64}
local cardDiaPts={62,-6,120,52,62,110,4,52}
local scratchPts={0,0,0,0,0,0,0,0}
local scratchCol={0,0,0,1}
local outlines={}
for i=0,7 do
    local a=i*math.pi/4
    outlines[i+1]={math.cos(a)*1.6,math.sin(a)*1.6+.5}
end

local function releaseObj(o)
    if o and o.release then o:release() end
end

function C.dispose()
    for _,f in pairs(fonts) do releaseObj(f) end
    for _,pair in pairs(iconQuads) do
        releaseObj(pair[1])
        releaseObj(pair[2])
    end
    fonts,fontOrder,widths,iconQuads={},{},{},{}
end

function C.begin(scale)
    if scale~=zoom then
        for _,f in pairs(fonts) do releaseObj(f) end
        fonts,fontOrder,widths={},{},{}
        zoom=scale
    end
end

local function font(size)
    local px=max(6,floor(size*zoom+.5))
    local f=fonts[px]
    if not f then
        if #fontOrder>=maxFonts then
            local oldest=table.remove(fontOrder,1)
            releaseObj(fonts[oldest])
            fonts[oldest],widths[oldest]=nil,nil
        end
        f=G.newFont(px,"normal",1)
        fonts[px]=f
        fontOrder[#fontOrder+1]=px
    end
    return f,1/zoom,px
end

-- Turn Crystal control tokens into readable characters for the HD font.
local function cleanText(text)
    local s=tostring(text or "")
    s=s:gsub("<PK><MN>","PKMN"):gsub("<PK>","PK"):gsub("<MN>","MN"):gsub("<LV>","Lv"):gsub("#","POKé")
    return s
end
C.cleanText=cleanText

local function width(text,size,f,k,px)
    if not f then f,k,px=font(size) end
    if text=="" then return 0 end
    local known=widths[px]
    if not known or known.count>=256 then known={count=0,texts={}};widths[px]=known end
    local cached=known.texts[text]
    if not cached then
        cached=f:getWidth(text)
        known.texts[text],known.count=cached,known.count+1
    end
    return cached*k+1
end

-- align: 0 starts at x, .5 centres on it, 1 ends there.
local function label(text,x,y,size,align,limit,color)
    text=cleanText(text)
    if text=="" then return end
    local f,k,px=font(size)
    local w=width(text,size,f,k,px)
    local fit=limit and w>0 and min(1,limit/w) or 1
    x=x-w*fit*(align or 0)
    color=color or defaultWhite
    G.setFont(f)
    G.setColor(.02,.03,.07,.85)
    local sx,sy=k*fit,k
    for i=1,8 do
        local o=outlines[i]
        G.print(text,x+o[1],y+o[2],0,sx,sy)
    end
    G.setColor(color[1],color[2],color[3],1)
    G.print(text,x,y,0,sx,sy)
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

function C.typeColor(id)
    if not id then return types.NORMAL end
    return types[id] or types[tostring(id):upper()] or types.NORMAL
end

local function monTypes(st,mon)
    local battle=st.battle
    if battle and battle.battlerTypes then
        local ok,list=pcall(battle.battlerTypes,battle,mon)
        if ok and type(list)=="table" and list[1] then return list end
    end
    local data=st.game and st.game.data
    local def=(st.pokemon or (data and data.pokemon)) and (st.pokemon or data.pokemon)[mon.species]
    return def and def.types or {"NORMAL"}
end

local function drawIcon(st,mon,cx,cy,ratio,time)
    local data=st.game and st.game.data
    local icons=st.icons or (data and data.gen2Icons)
    local iconId=icons and icons.species and mon.species and icons.species[mon.species]
    local entry=iconId and icons.icons and icons.icons[iconId]
    if not (entry and entry.image and Assets and Assets.image) then return end
    local ok,image=pcall(Assets.image,entry.image)
    if not ok or not image then return end
    local iw,ih=image:getDimensions()
    local quads=iconQuads[image]
    if not quads then
        local fh=ih>=32 and 16 or ih
        quads={
            G.newQuad(0,0,min(16,iw),fh,iw,ih),
            G.newQuad(0,ih>=32 and 16 or 0,min(16,iw),fh,iw,ih),
        }
        iconQuads[image]=quads
    end
    local frame=ratio>0 and (floor(time*(ratio>.2 and 3 or 1.5))%2+1) or 1
    local pals=st.palettes and st.palettes.partyMenu
    local colors=pals and pals[1]
    local shaded=colors and GbcPalette and GbcPalette.available and GbcPalette.available()
        and not (entry.trueColor and GbcPalette.mode=="gbc")
    local function paint()
        G.setColor(1,1,1,1)
        G.draw(image,quads[frame],cx-30,cy-30,0,3.75,3.75)
    end
    if shaded then
        GbcPalette.with(colors,paint)
    else
        paint()
    end
end

local function statusInfo(st,mon,side)
    local raw=st.hudStatus and st:hudStatus(mon,side) or (st.shownStatus and st.shownStatus[side])
    if not raw then return nil end
    local info=ailments[raw]
    if info then return info end
    local tag=st.statusTag and st:statusTag(mon,side)
    if tag and tag~="" then return {cleanText(tag),.52,.44,.64} end
    return nil
end

local function levelVisible(st,mon,side)
    if not Levels or not Levels.visible then return true end
    return Levels.visible(mon,"battle."..side,st.game)
end

-- side is "player" or "enemy". The enemy's card mirrors the player's.
function C.card(st,side,edgeX,top,time)
    local mon=st.activeMon and st:activeMon(side) or (st.battle and st.battle[side])
    if not mon then return end
    local player=side=="player"
    local accent=C.typeColor(monTypes(st,mon)[1])
    local maximum=max(1,tonumber(mon.maxHp or (mon.stats and mon.stats.hp)) or 1)
    local hp=st.hudHp and st:hudHp(mon,side) or (st.shownHp and st.shownHp[side]) or mon.hp or 0
    local ratio=max(0,min(1,hp/maximum))
    local status=statusInfo(st,mon,side)
    local caught=not player and not status and st.caughtMarkerVisible and st:caughtMarkerVisible()
    G.push()
    G.translate(edgeX,top)
    G.push()
    if not player then G.scale(-1,1) end
    if player or status or caught then
        scratchCol[1],scratchCol[2],scratchCol[3],scratchCol[4]=accent[1]*.52,accent[2]*.52,accent[3]*.52,.92
        plate(cardSubPts,scratchCol)
    end
    plate(cardMainPts,navy)
    scratchCol[1],scratchCol[2],scratchCol[3],scratchCol[4]=accent[1]*.42+.02,accent[2]*.42+.02,accent[3]*.42+.03,.96
    plate(cardDiaPts,scratchCol)
    G.setColor(1,1,1,.16)
    G.polygon("line",62,3,111,52,62,101,13,52)
    G.pop()
    drawIcon(st,mon,player and 62 or -62,52,ratio,time)
    local x=player and 130 or -384
    local rawName=(not player and st.enemyHudName and st:enemyHudName(mon))
        or (st.name and st:name(mon)) or mon.nickname or mon.name or mon.species or "?"
    local name,limit=cleanText(rawName),164
    label(name,x,13,20,0,limit)
    local gender=mon.gender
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
    if levelVisible(st,mon,side) then
        local lv=player and (st.shownLevel or mon.level) or mon.level or 1
        label("Lv "..tostring(lv),x+254,15,16,1)
    end
    label("HP",x,41,12,0,nil,goldColor)
    local r,g,b=.30,.88,.36
    if ratio<=.2 then r,g,b=.96,.28,.24 elseif ratio<=.5 then r,g,b=.98,.78,.22 end
    meter(x+30,43,146,11,ratio,r,g,b)
    label(max(ratio>0 and 1 or 0,floor(hp+.5)).."/"..floor(maximum+.5),x+254,40,13,1,68)
    if player then
        local expLen=(BattleHud and BattleHud.EXP_LENGTH_PX) or 64
        local expRatio=max(0,min(1,(st.shownExp or 0)/expLen))
        label("EXP",x-6,69,11,0,nil,expColor)
        meter(x+30,72,status and 132 or 186,8,expRatio,.26,.80,.98)
    end
    if status then
        local s=player and x+180 or x+30
        scratchPts[1],scratchPts[2],scratchPts[3],scratchPts[4]=s+6,66,s+48,66
        scratchPts[5],scratchPts[6],scratchPts[7],scratchPts[8]=s+42,86,s,86
        scratchCol[1],scratchCol[2],scratchCol[3],scratchCol[4]=status[2],status[3],status[4],1
        plate(scratchPts,scratchCol)
        label(status[1],s+24,68.5,12,.5)
    elseif caught then
        label("CAUGHT",x+104,69,12,.5,nil,caughtColor)
    end
    G.pop()
end

-- The balls of a trainer's team, while the game shows them.
local balls={ok={.92,.30,.26},status={.94,.74,.24},faint={.34,.36,.42}}
local function ballKind(mon)
    if not mon then return nil end
    if (mon.hp or 0)<=0 then return "faint" end
    if mon.status then return "status" end
    return "ok"
end
local teamPlatePts={12,-16,212,-16,198,16,4,16}
function C.team(party,visible,edgeX,top,player)
    if not visible then return end
    G.push()
    G.translate(edgeX,top)
    if not player then G.scale(-1,1) end
    plate(teamPlatePts,navy)
    for i=1,6 do
        local color=balls[ballKind(party and party[i]) or "empty"]
        local x=36+(i-1)*28
        scratchPts[1],scratchPts[2],scratchPts[3],scratchPts[4]=x,-8,x+8,0
        scratchPts[5],scratchPts[6],scratchPts[7],scratchPts[8]=x,8,x-8,0
        if color then
            scratchCol[1],scratchCol[2],scratchCol[3],scratchCol[4]=color[1],color[2],color[3],1
            plate(scratchPts,scratchCol)
        else
            plate(scratchPts,emptyBall)
        end
    end
    G.pop()
end

-- Two rows of two buttons that end at x,y. Returns their left edge.
local function grid(x,y,w,h,index,draw)
    for i=1,4 do
        local l=x-(w+8)*(2-(i-1)%2)+8
        local t=y-(h+8)*(2-floor((i-1)/2))+8
        local on=i==index
        scratchPts[1],scratchPts[2],scratchPts[3],scratchPts[4]=l+12,t,l+w,t
        scratchPts[5],scratchPts[6],scratchPts[7],scratchPts[8]=l+w-12,t+h,l,t+h
        plate(scratchPts,on and selFill or navy,on and selEdge or edge)
        draw(i,l,t,on)
    end
    return x-(w+8)*2+8
end

function C.message(x,y,w,h)
    scratchPts[1],scratchPts[2],scratchPts[3],scratchPts[4]=x-w-2,y-h,x,y-h
    scratchPts[5],scratchPts[6],scratchPts[7],scratchPts[8]=x-14,y,x-w-16,y
    plate(scratchPts,navy)
end

-- Crisp HD battle text inside the message plate.
function C.messageText(st,x,y,w,h)
    if st.syncTyper then st:syncTyper() end
    local lines=st.messageLines and st:messageLines() or (st.message and {st.message} or {})
    local left,top=x-w+16,y-h+22
    for i=1,min(#lines,2) do
        label(lines[i],left,top+(i-1)*44,24,0,w-52)
    end
    if st.messageArrowVisible and st:messageArrowVisible() then
        local ax,ay=x-34,y-22
        G.setColor(1,.86,.42,1)
        G.polygon("fill",ax-7,ay-5,ax+7,ay-5,ax,ay+5)
    end
end

local defaultActions={"FIGHT","PKMN","PACK","RUN"}
function C.commands(st,x,y)
    local labels=st.menuLabels and st:menuLabels() or defaultActions
    local w=st.contest and 214 or 178
    grid(x,y,w,46,st.menuIndex or 1,function(i,l,t)
        label(labels[i] or defaultActions[i] or "",l+w*.5,t+11,20,.5,w-24)
    end)
end

local function moveTypeName(kind,data)
    if TypeChart and TypeChart.displayName then
        local ok,name=pcall(TypeChart.displayName,kind,data)
        if ok and name and name~="" then return name end
    end
    local s=tostring(kind or "NORMAL")
    if s=="PSYCHIC_TYPE" then return "PSYCHIC" end
    if s=="CURSE_TYPE" then return "???" end
    return s
end

function C.moves(st,x,y)
    local moves=st.playerMoves and st:playerMoves() or {}
    local data=st.game and st.game.data
    local moveTable=data and data.moves
    local slot=st.moveIndex or 1
    local left=grid(x,y,218,46,slot,function(i,l,t)
        local move=moves[i]
        if not move or not move.id or move.id=="" then return label("-",l+109,t+11,19,.5) end
        local def=moveTable and moveTable[move.id]
        local color=C.typeColor(def and def.type)
        G.setColor(color[1],color[2],color[3],1)
        G.polygon("fill",l+13.5,t+2,l+25,t+2,l+13,t+44,l+1.5,t+44)
        label((def and def.name) or move.id,l+116,t+12,18,.5,176)
    end)
    local move=moves[slot]
    if not move or not move.id or move.id=="" then return end
    local def=moveTable and moveTable[move.id]
    local disabled=st.battle and st.battle.moveDisabled and st.battle.player
        and st.battle:moveDisabled(st.battle.player,move.id)
    local w=126
    scratchPts[1],scratchPts[2],scratchPts[3],scratchPts[4]=left-w+4,y-100,left-4,y-100
    scratchPts[5],scratchPts[6],scratchPts[7],scratchPts[8]=left-30,y,left-w-22,y
    plate(scratchPts,navy)
    if disabled then
        label("DISABLED",left-w*.5-8,y-62,15,.5,104,lowPpColor)
        return
    end
    local kind=def and def.type or "NORMAL"
    local color=C.typeColor(kind)
    local pp=tonumber(move.pp) or 0
    local most=tonumber(move.maxPp) or (def and tonumber(def.pp)) or pp
    G.setColor(color[1],color[2],color[3],1)
    G.polygon("fill",left-w+10,y-86,left-20,y-86,left-28,y-56,left-w+2,y-56)
    label(moveTypeName(kind,data),left-w+48,y-82,17,.5,88)
    label("PP "..pp.."/"..most,left-w+40,y-40,17,.5,100,most>0 and pp<=most/4 and lowPpColor or nil)
end

return C
