-- Fight single battles in Pokémon Crystal inside a 3D scene. The host runs the
-- battle and still draws every sprite, animation and prompt itself; for one
-- frame at a time we capture each layer separately and stand it in the arena.
local mod,module=...
local G=love.graphics
local BattleState=require("src.ui.gen2.BattleState")
local BattleAnimView=require("src.ui.gen2.BattleAnimView")
local Chrome=require("src.ui.gen2.Chrome")
local okPal,GbcPalette=pcall(require,"src.render.GbcPalette")
if not okPal or type(GbcPalette)~="table" then GbcPalette=nil end
local okRt,Runtime=pcall(require,"src.mods.Runtime")
if not okRt or type(Runtime)~="table" then Runtime=nil end
local SafeArea=require("src.core.SafeArea")
local FaithfulRes=require("src.core.FaithfulRes")
local Arena=module("arena")
local composeFrame=module("compose")
local Animated=module("animated")
local Cards=module("crystalcards")
local Size=module("battlesize")
local Venues=module("crystalvenues")
local daylight=module("daylight")
local CB={}
local min,max,floor=math.min,math.max,math.floor

-- Layers hold the 160x144 picture plus margin so sliding intros, trainer
-- throws and tall animated sprites never clip at the edges.
local mx,my,below=120,96,32
local lw,lh=160+2*mx,144+my+below
local fullSheet={lw,lh,mx,my}
-- Where each side's feet stand in 160x144 space (enemy 7x7 box at 96..152,0..56;
-- player 6x6 box at 16..64,48..96) and in the 1280x720 scene.
local rivalSpot={u=124,v=56,x=925,y=430,k=3.6}
local dollSpot={u=40,v=96,x=455,y=622,k=4.2}
local foeSpot={u=124,v=56,x=925,y=430,k=3.6}
local ownSpot={u=40,v=96,x=455,y=622,k=4.2}
local footing=96
local cropSpot={u=40,v=96,x=440,y=720,k=5.6}
local throwSpot={u=40,v=96,x=165,y=720,k=5.6}
local closeUp={w=48,h=48}
local textScale=3.3

local layers,swatch,swatchData,sceneShader,layerShader,spriteShader,shadowShader,unit
local warps={}
local cutouts={[false]={},[true]={}}
local cutoutCount=0
local maxCutouts=256
local pending,target,used,speaking
local usedPool,targetPool={},{}
local current,lost,worked
local failures=0
local unwrap
local origNew,origDrawScene
local externalHudHidden=false
local wantedFn,blocksFn

local clearInk={0,0,0,0}
local shadowInk={.03,.03,.09,0}
local scratch={
    span={0,0,0,0},invSheet={0,0},shake={0,0},ownEnd={0,0,0},foeEnd={0,0,0},
    zeroSpan={0,0,0,0},uiBox={u=160,v=144,x=0,y=0,k=1},foeAim={},ownAim={},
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

local function signed(v)
    v=(tonumber(v) or 0)%256
    return v<128 and v or v-256
end
CB.signed=signed

-- Convert a DMG rBGP byte (0xE4 = identity) into an affine colour transform
-- on the 4x1 sceneShader swatch: black->v3, white->v0.
function CB.bgpRange(palByte)
    if not palByte or palByte==0xE4 then return 0,1,true end
    local s0=palByte%4
    local s3=floor(palByte/64)%4
    return 1-s3/3,1-s0/3,false
end

local function canvas(w,h,filter,grain)
    local c=G.newCanvas(w,h,{dpiscale=grain or 1})
    c:setFilter(filter or "linear",filter or "linear")
    return c
end

local function clearCutouts()
    for _,bucket in pairs(cutouts) do
        for k,img in pairs(bucket) do
            if img then releaseObj(img) end
            bucket[k]=nil
        end
    end
    cutoutCount=0
end

function CB.dispose()
    if layers then
        for _,c in pairs(layers) do releaseObj(c) end
        layers=nil
    end
    for k,m in pairs(warps) do releaseObj(m);warps[k]=nil end
    clearCutouts()
    releaseObj(swatch);releaseObj(swatchData);releaseObj(sceneShader);releaseObj(layerShader)
    releaseObj(spriteShader);releaseObj(shadowShader);releaseObj(unit)
    swatch,swatchData,sceneShader,layerShader,spriteShader,shadowShader,unit=nil,nil,nil,nil,nil,nil,nil
    resetUniforms()
    Arena.dispose()
    Animated.dispose()
    Cards.dispose()
    local Props=module("arenaprops")
    if Props and Props.dispose then Props.dispose() end
end

local windowMode=FaithfulRes.modeSerial
local function setup()
    if windowMode~=FaithfulRes.modeSerial then
        windowMode=FaithfulRes.modeSerial
        CB.dispose()
    end
    if layers then return end
    local code=assert(mod:read("battle.glsl"))
    local set
    local ok,err=pcall(function()
        layerShader=G.newShader(language..code)
        sceneShader=G.newShader(language.."#define SCENE\n"..code)
        spriteShader=G.newShader(language.."#define SPRITE\n"..code)
        shadowShader=G.newShader(language.."#define SHADOW\n"..code)
        swatchData=love.image.newImageData(4,1)
        swatchData:setPixel(0,0,0,0,0,1)
        swatchData:setPixel(1,0,1,0,0,1)
        swatchData:setPixel(2,0,0,1,0,1)
        swatchData:setPixel(3,0,0,0,1,1)
        swatch=G.newImage(swatchData)
        swatch:setFilter("nearest","nearest")
        unit=G.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
        set={}
        for _,name in ipairs({"rival","trainer","fx","panel"}) do
            set[name]=canvas(lw,lh)
        end
        for _,name in ipairs({"foe","own"}) do
            set[name]=canvas(lw,lh,nil,Animated.grain)
        end
        layers=set
        resetUniforms()
    end)
    if not ok then
        if set then for _,c in pairs(set) do releaseObj(c) end end
        CB.dispose()
        error(err,0)
    end
end

local function updateSwatch(v3,v0)
    swatchData:setPixel(0,0,v3,v3,v3,1)
    swatchData:setPixel(1,0,v0,v3,v3,1)
    swatchData:setPixel(2,0,v3,v0,v3,1)
    swatchData:setPixel(3,0,v3,v3,v0,1)
    if swatch.replacePixels then
        swatch:replacePixels(swatchData)
    else
        releaseObj(swatch)
        swatch=G.newImage(swatchData)
        swatch:setFilter("nearest","nearest")
    end
end

-- Keep menus pushed above the battle (Party, Pack, Summary, Pokedex, Naming)
-- in native layout.
local function covered(st)
    if st.captureScreen then return true end
    local stack=st.game and st.game.stack
    if stack and stack.top then
        local top=stack:top()
        if top and top~=st then return true end
    end
    return false
end

local function isSubstitute(st,side,mon)
    local anim=st.animPicState and st:animPicState(side)
    local over=anim and anim.pic
    if over~=nil then return over=="substitute" end
    return mon and mon.volatile and (mon.volatile.substitute or 0)>0
end

local function isHidden(st,side,mon)
    if st.picBoxCleared and st:picBoxCleared(side) then return true end
    if st.isUnderground and st:isUnderground(side,mon)
            and not (st.vanishAnim and st.vanishAnim==st.anim) then
        return true
    end
    return false
end

-- Sample any horizontal scanline shift (SCX) active over a battler's rows.
local function scanlineShift(st,firstRow,lastRow)
    local bg=st.anim and st.anim.bg
    if not bg or bg.lcdc~="SCX" or not bg.lyBackup then return 0 end
    local sum,count=0,0
    for row=firstRow,lastRow do
        if row>bg.lyStart and row<=bg.lyEnd then
            sum=sum-signed(bg.lyBackup[row-1] or 0)
            count=count+1
        end
    end
    return count>0 and sum/count or 0
end

local stats={}
local function getDraws()
    local info=G.getStats and G.getStats(stats)
    return info and info.drawcalls
end

local function beginCapture(layer,alphaMode)
    G.push("all")
    G.setCanvas(layer)
    G.origin()
    G.setScissor()
    if G.setColorMask then G.setColorMask(true,true,true,true) end
    if G.setStencilTest then G.setStencilTest() end
    G.setShader()
    G.clear(0,0,0,0)
    G.setBlendMode("alpha",alphaMode or "alphamultiply")
    G.setColor(1,1,1,1)
end

-- Strip ONLY the exterior shade-0 white background of opaque GBC 2bpp pics via
-- 4-connected border flood-fill so interior white pixels (eyes, teeth, clothes)
-- stay intact and already-transparent / trueColor art is untouched. On backpics
-- the bottom edge is cropped at the waist, so seeding skips the bottom row.
local function cutoutImage(drawable,back,drawFn)
    if not (drawable and drawable.getDimensions) then return nil end
    if drawable.typeOf and drawable:typeOf("Canvas") then return nil end
    local key=back and true or false
    local bucket=cutouts[key]
    local cached=bucket[drawable]
    if cached~=nil then return cached or nil end
    local w,h=drawable:getDimensions()
    if not w or not h or w<=0 or h<=0 then
        bucket[drawable]=false
        return nil
    end
    local prevCanvas=G.getCanvas and G.getCanvas()
    local prevShader=G.getShader and G.getShader()
    local tmp=G.newCanvas(w,h,{dpiscale=1})
    local data
    G.push("all")
    local ok=pcall(function()
        G.setCanvas(tmp)
        G.origin()
        G.setScissor()
        if G.setColorMask then G.setColorMask(true,true,true,true) end
        if G.setStencilTest then G.setStencilTest() end
        G.setShader()
        G.clear(0,0,0,0)
        G.setBlendMode("alpha","alphamultiply")
        G.setColor(1,1,1,1)
        ;(drawFn or G.draw)(drawable,0,0)
        G.setCanvas()
        data=tmp:newImageData()
    end)
    G.pop()
    if prevCanvas~=nil and G.setCanvas then G.setCanvas(prevCanvas) end
    if prevShader~=nil and G.setShader then G.setShader(prevShader) end
    releaseObj(tmp)
    if not ok or not data or not data.getPixel or not data.setPixel then
        releaseObj(data)
        bucket[drawable]=false
        return nil
    end
    local hasAlpha=false
    local bg={}
    for y=0,h-1 do
        local row=y*w
        for x=0,w-1 do
            local r,g,b,a=data:getPixel(x,y)
            if a<.5 then
                hasAlpha=true
                break
            end
            if r>=.92 and g>=.92 and b>=.92 then
                bg[row+x+1]=true
            end
        end
        if hasAlpha then break end
    end
    if hasAlpha then
        releaseObj(data)
        bucket[drawable]=false
        return nil
    end
    local frameH=(not key and h>w and h%w==0) and w or h
    local visited,qx,qy={},{},{}
    local cleared=0
    for y0=0,h-frameH,frameH do
        local y1=y0+frameH-1
        local head,tail=1,0
        local function seed(x,y)
            local idx=y*w+x+1
            if bg[idx] and not visited[idx] then
                visited[idx]=true
                tail=tail+1
                qx[tail],qy[tail]=x,y
            end
        end
        for x=0,w-1 do
            seed(x,y0)
            if not key then seed(x,y1) end
        end
        for y=y0,y1 do
            seed(0,y)
            seed(w-1,y)
        end
        while head<=tail do
            local x,y=qx[head],qy[head]
            head=head+1
            data:setPixel(x,y,1,1,1,0)
            cleared=cleared+1
            if x>0 then seed(x-1,y) end
            if x<w-1 then seed(x+1,y) end
            if y>y0 then seed(x,y-1) end
            if y<y1 then seed(x,y+1) end
        end
    end
    if cleared==0 then
        releaseObj(data)
        bucket[drawable]=false
        return nil
    end
    if cutoutCount>=maxCutouts then clearCutouts() end
    local imgOk,img=pcall(G.newImage,data)
    releaseObj(data)
    if not imgOk or not img then
        bucket[drawable]=false
        return nil
    end
    if img.setFilter then img:setFilter("nearest","nearest") end
    bucket[drawable]=img
    cutoutCount=cutoutCount+1
    return img
end
CB.cutoutImage=cutoutImage

-- Measure an original Crystal frontpic once per species/shiny/Unown form.
local sized={}
local function measureFront(st,mon)
    if not (mon and st.pic) then return nil end
    local image=st:pic(mon,false)
    if not image then return nil end
    local key=tostring(mon.species)..":"..tostring(mon.shiny and 1 or 0)..":"..tostring(mon.unownLetter or "")
    local cached=sized[key]
    if cached~=nil then return cached or nil end
    local cut=cutoutImage(image,false) or image
    local ok,box=pcall(Size.measure,cut,false)
    if not ok then
        print("[papermon_battles] Sprite size: "..tostring(box))
        box=false
    end
    sized[key]=box or false
    return box or nil
end

-- Another mod's back can show the whole body. It tells where the ground is, as a
-- row of the picture, in a fourth result of pic. The game's own backs have none.
local function measureBack(st,mon)
    if not (mon and st.pic) then return nil end
    local image,_,_,feet=st:pic(mon,true)
    if not image or type(feet)~="number" then return nil end
    local key="own:"..tostring(mon.species)..":"..tostring(mon.shiny and 1 or 0)..":"..tostring(mon.unownLetter or "")
    if sized[key]==nil then
        local ok,box=pcall(Size.measure,image,true)
        if not ok then print("[papermon_battles] Sprite size: "..tostring(box)) end
        sized[key]=ok and box or false
    end
    if not sized[key] then return nil end
    return sized[key],footing-image:getHeight()+feet
end

local PIC_RESIZE_TILES={[0]=6,[1]=4,[2]=2,[3]=7,[4]=5,[5]=3}

-- Paint a sharper Black/White animated sprite into its layer, keeping Crystal's
-- intro silhouette, slide, resize, shade and faint sink intact.
local function drawAnimatedLayer(layer,sprite,cx,sunk,scale,dx,shade,grayscale)
    beginCapture(layer,"premultiplied")
    local foot=sprite.box and sprite.box.foot or 0
    local body=64-foot
    local bottomY=my+footing
    if sunk>0 then
        local sy=max(0,floor(bottomY-128))
        G.setScissor(0,sy,lw,max(0,floor(bottomY-sy)))
    end
    if grayscale then
        G.setColor(.12,.12,.14,1)
    elseif shade then
        local v3,v0=CB.bgpRange(shade)
        local k=max(.15,min(1,v0))
        local a=v3>.8 and .5 or 1
        G.setColor(k*a,k*a,k*a,a)
    end
    G.translate(mx+cx+dx,bottomY-body*scale+sunk)
    G.scale(2*scale)
    G.draw(sprite.full.image,-32,-32)
    G.pop()
end

-- Paint a native Crystal sprite (trainer, Pokémon, substitute doll, lifted band)
-- into a transparent capture canvas.
local function drawNativePic(layer,st,mon,back,dx,palByte)
    beginCapture(layer,"alphamultiply")
    G.translate(mx+dx,my)
    local prevBgp=GbcPalette and GbcPalette.setBgp and GbcPalette.setBgp(palByte)
    local prevSliding=st.slidingBackpic
    st.slidingBackpic=nil
    local origDraw=G.draw
    G.draw=function(drawable,...)
        local cut=cutoutImage(drawable,back,origDraw)
        return origDraw(cut or drawable,...)
    end
    local before=getDraws()
    local ok,err=pcall(function()
        st:drawPic(mon,back)
        local anim=st.animPicState and st:animPicState(back and "player" or "enemy")
        if anim and anim.lifted then
            st.liftedPass=true
            st:drawPic(mon,back)
            st.liftedPass=nil
        end
    end)
    G.draw=origDraw
    st.liftedPass=nil
    st.slidingBackpic=prevSliding
    if GbcPalette and GbcPalette.setBgp then GbcPalette.setBgp(prevBgp) end
    local after=getDraws()
    G.pop()
    if not ok then error(err,0) end
    return not after or after==0 or after~=before
end

-- Capture battle animation OBJ sprites, EXP burst and any battle.overlay hook.
local function drawEffectsLayer(layer,st,palByte)
    local hasAnim=st.anim and st.animView and st.animView.drawObjects
    local hasBurst=st.expBurst and st.drawExpBurst
    local hasOverlay=Runtime and Runtime.wantsHook and Runtime.wantsHook("battle.overlay")
    if not (hasAnim or hasBurst or hasOverlay) then return false end
    beginCapture(layer,"alphamultiply")
    G.translate(mx,my)
    local prevBgp=GbcPalette and GbcPalette.setBgp and GbcPalette.setBgp(palByte)
    local before=getDraws()
    local ok,err=pcall(function()
        if hasAnim then st.animView:drawObjects(st.anim,st.battle) end
        if hasBurst then st:drawExpBurst() end
        if hasOverlay then Runtime.call("battle.overlay",function() end,st) end
    end)
    if GbcPalette and GbcPalette.setBgp then GbcPalette.setBgp(prevBgp) end
    local after=getDraws()
    G.pop()
    if not ok then error(err,0) end
    return not after or after==0 or after~=before
end

-- True when Crystal is showing a sub-menu or modal prompt on top of the battle
-- (Yes/No, Forget Move, Stats Box, or move swap) rather than our HD widgets.
local function hasNativePrompt(st)
    local p=st.phase
    if p=="stats-box" and st.statsBoxMon then return true end
    if p=="moves" and st.moveSwapIndex then return true end
    if p=="choose-forget" and (st.messageTimer or 0)<=0 then return true end
    if (p=="ask-nickname" or p=="ask-forget" or p=="stop-learning"
            or p=="ask-shift" or p=="ask-next-mon") and (st.messageTimer or 0)<=0 then
        return true
    end
    return false
end

local function drawPanelLayer(layer,st)
    if not st.drawBottom then return false end
    local fullBox=st.phase=="moves" or st.phase=="choose-forget"
    local savedPaletteBox=Chrome.paletteBox
    if not fullBox and savedPaletteBox then
        Chrome.paletteBox=function(tx,ty,w,h,...)
            if tx==0 and ty==12 and w>=20 and h==6 then return end
            return savedPaletteBox(tx,ty,w,h,...)
        end
    end
    beginCapture(layer,"alphamultiply")
    G.translate(mx,my)
    local savedPrint=st.printMessage
    if not fullBox then st.printMessage=function() end end
    local before=getDraws()
    local ok,err=pcall(st.drawBottom,st,0)
    st.printMessage=savedPrint
    Chrome.paletteBox=savedPaletteBox
    local after=getDraws()
    G.pop()
    if not ok then error(err,0) end
    return not after or after==0 or after~=before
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

local function place(image,spot,sheet,flood,ground)
    sheet=sheet or fullSheet
    local qx,qy,qw,qh=view.x,view.y,view.w,view.h
    local span=scratch.span
    if not flood or flood==0 then
        local u0,v0,u1,v1=-mx,-my,lw-mx,lh-my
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

local slant=love.math.newTransform()
local function shadow(image,spot,strength,ground)
    local flat,lean=.15,.42
    local u0,v0,u1,v1=-mx,-my,lw-mx,lh-my
    if ground and ground<v1 then v1=ground end
    if u1<=u0 or v1<=v0 then return end
    G.push()
    slant:setMatrix(1,-lean,0,lean*spot.y,0,flat,0,(1-flat)*spot.y,0,0,1,0,0,0,0,1)
    G.applyTransform(slant)
    local grain=image and image:getDPIScale() or 1
    shadowInk[4]=strength
    local span=scratch.span
    span[1],span[2],span[3],span[4]=u0,v0,u1-u0,v1-v0
    if shadowShader and grain==1 then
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
    for i=1,9 do
        local rx=r*(.3+i*.08)
        G.ellipse("fill",x,y,rx,rx*.2)
    end
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
end

local function stand(name,spot,dx,wide,sunk,tall,ground,box)
    local x=spot.x+dx*spot.k
    local left=sunk>0 and max(0,1-sunk/max(1,tall)) or 1
    if left<=0 then return end
    pool(x,spot.y-3,wide*left)
    if used[name] then shadow(layers[name],spot,.34*left,ground) end
    if not box or sunk>0 then return end
    useShader(nil)
    G.setBlendMode("alpha")
    G.setColor(.02,.02,.07,.09*left)
    for _,q in ipairs(box.rests) do
        local y=spot.y+(box.sink-q.gap)*spot.k
        local rad=(q.wide*.7+3)*spot.k
        for i=1,4 do
            local r=rad*i/3
            G.ellipse("fill",x+q.x*spot.k,y,r,r*.36)
        end
    end
    G.setColor(1,1,1,1)
    G.setBlendMode("alpha","premultiplied")
end

-- Warp mesh bending Crystal's 160x144 OBJ/effect space between player (40,72)
-- and enemy (124,28).
local function between()
    if warps[1] then return warps[1] end
    local vertices,map={},{}
    local columns,rows=60,40
    local ax,ay,bx,by=40,72,84,-44
    local from,span=.22,.56
    for j=0,rows do for i=0,columns do
        local u,v=80+(i/columns-.5)*960,56+(j/rows-.5)*640
        local t=((u-ax)*bx+(v-ay)*by)/(bx*bx+by*by)
        t=max(0,min(1,(t-from)/span))
        t=t*t*(3-2*t)
        vertices[#vertices+1]={t,0,u,v}
        if i<columns and j<rows then
            local a=j*(columns+1)+i+1
            local b=a+columns+1
            for _,n in ipairs({a,a+1,b+1,a,b+1,b}) do map[#map+1]=n end
        end
    end end
    local mesh=G.newMesh(vertices,"triangles","static")
    mesh:setVertexMap(map)
    warps[1]=mesh
    return mesh
end

local function reach(out,spot,row,rise,low,high)
    local k=max(low,min(high,spot.k))
    out.x,out.y,out.u,out.v,out.k=spot.x,spot.y,spot.u,row+rise*spot.k/k,k
    return out
end

local function drawFx(own,foe)
    if not used.fx then return end
    useShader(layerShader)
    setLayer(nil,nil,nil,0)
    setZoom(foe.k*view.scale)
    layerShader:send("span",scratch.zeroSpan)
    local oe,fe=scratch.ownEnd,scratch.foeEnd
    oe[1],oe[2],oe[3]=own.x-own.u*own.k,own.y-own.v*own.k,own.k
    fe[1],fe[2],fe[3]=foe.x-foe.u*foe.k,foe.y-foe.v*foe.k,foe.k
    layerShader:send("ownEnd",oe)
    layerShader:send("foeEnd",fe)
    local mesh=between()
    mesh:setTexture(layers.fx)
    G.draw(mesh)
end

local function region(ctx)
    if ctx.wh<=ctx.ww*.85 then return 0,0,ctx.ww,ctx.wh end
    local h=min(ctx.wh,ctx.ww*.68)
    local y=max(0,min(ctx.wh-h,ctx.oy+ctx.vph/2-h/2))
    return 0,y,ctx.ww,h
end

local function spoken(st)
    if speaking==st then return true end
    if st.slideFrame and st.slideFrame<BattleAnimView.SLIDE_FRAMES then return false end
    if st.message and st.message~="" then speaking=st;return true end
    return false
end

function CB.leave()
    pending,target,speaking=nil,nil,nil
    if unwrap then unwrap();unwrap=nil end
end

function CB.fail(err)
    lost,worked,failures=true,false,failures+1
    CB.leave()
    CB.dispose()
    print("[papermon_battles] Back to the original battles: "..tostring(err))
end

-- Called from the battle.status_hud_visible hook: records if another mod hid
-- the status HUD, and hides vanilla HUD while our scene owns the frame.
function CB.hudHook(visible,st)
    externalHudHidden=(visible==false)
    if target and pending==st then return false end
    return visible
end

local function ensureCompose()
    if unwrap then return true end
    unwrap=mod.hooks:wrap("render.compose",function(nextFrame,renderer,ctx)
        local ok,drawn=pcall(CB.compose,ctx)
        if ok and drawn then worked=true;return true end
        local result=nextFrame(renderer,ctx)
        if ok then CB.leave() else CB.fail(drawn) end
        return result
    end,-1001)
    return false
end

local function trainerSlideDx(st)
    if st.trainerSlide then return floor(st.trainerSlide/2)*8 end
    if st.winSlide then return (8-min(6,floor(st.winSlide/4)+1))*8 end
    return 0
end

function CB.prepare(st)
    pending,target=nil,nil
    if st~=current then
        if worked then failures=0 end
        current,lost,worked=st,false,false
        sized={}
        if not module("blackwhite").animated() then Animated.dispose() end
    end
    if lost or failures>=3 then return false end
    externalHudHidden=false
    if st and st.statusHUDVisible then
        if st:statusHUDVisible()==false or externalHudHidden then return false end
    end
    if blocksFn and blocksFn(st) then return false end
    if not module("blackwhite").scenic(st) or covered(st) then return false end
    local venueName=Venues.forState(st)
    if not venueName then return false end
    -- Game2 checks wantsHook("render.compose") before drawScene runs. If the
    -- hook was not pre-armed (e.g. toggled on mid-battle), arm it now and let
    -- vanilla draw this single frame so there is never a blank flash.
    if not ensureCompose() then return false end
    G.push("all")
    G.origin()
    G.setScissor()
    if G.setColorMask then G.setColorMask(true,true,true,true) end
    if G.setStencilTest then G.setStencilTest() end
    G.setShader()
    local prepOk,prepRes=pcall(function()
        setup()
        if not Arena.open(venueName) then lost=true;return false end
        Size.setData(st.game and st.game.data)
        for k in pairs(usedPool) do usedPool[k]=nil end
        used=usedPool
        for k in pairs(targetPool) do targetPool[k]=nil end
        local frame=Animated.frame()
        target=targetPool
        target.venue,target.frame=venueName,frame
        pending=st

        -- Compute intro slide offsets if the battle is still sliding in.
        local enemySlideDx,playerSlideDx=0,0
        if st.slideFrame and st.slideFrame<BattleAnimView.SLIDE_FRAMES then
            local top=BattleAnimView.slideOffsets(st.slideFrame)
            enemySlideDx=-top
            playerSlideDx=BattleAnimView.slideBackpicOffset(st.slideFrame)
        end

        -- BG shake and palette flash/fade for the 3D arena backdrop.
        local bg=st.anim and st.anim.bg
        target.shakeX=bg and -signed(bg.scx) or 0
        target.shakeY=bg and -signed(bg.scy) or 0
        local palByte=(st.exitFadeBgp and st:exitFadeBgp()) or (bg and bg.bgp) or nil
        local v3,v0,isId=CB.bgpRange(palByte)
        target.identity=isId and target.shakeX==0 and target.shakeY==0
        if not isId then updateSwatch(v3,v0) end

        local data=st.game and st.game.data
        local animated=module("blackwhite").animated()
        local grayscale=st.introGrayscale and st:introGrayscale()

        -- Capture enemy side (trainer or Pokémon).
        local enemyMon=st.activeMon and st:activeMon("enemy") or (st.battle and st.battle.enemy)
        local enemySub=isSubstitute(st,"enemy",enemyMon)
        local enemyAnim=st.animPicState and st:animPicState("enemy")
        local enemySunk=st.faintSink and st:faintSink("enemy") or 0
        local enemyScanDx=scanlineShift(st,0,55)
        local enemyDx=enemySlideDx+enemyScanDx+(enemyAnim and enemyAnim.slide or 0)
        target.enemyDx,target.enemySunk,target.enemySub=enemyDx,enemySunk,enemySub
        if st.showEnemyTrainer and st.enemyTrainerImage then
            target.enemyDx=enemySlideDx+trainerSlideDx(st)
            used.rival=drawNativePic(layers.rival,st,enemyMon,false,enemySlideDx,palByte)
        elseif enemyMon and not isHidden(st,"enemy",enemyMon) then
            local resized=enemyAnim and enemyAnim.size and PIC_RESIZE_TILES[enemyAnim.size]
            local resizeScale=resized and (resized/7) or 1
            local bwFoe=animated and not enemySub and Animated.foe.update(enemyMon,enemyMon.species,frame,data)
                and Animated.foe or nil
            if bwFoe then
                local sunkScale=bwFoe.box and max(1,(bwFoe.box.h+4)/56) or 1
                local scaledSunk=enemySunk*sunkScale
                target.foe,target.enemySunk=bwFoe,scaledSunk
                drawAnimatedLayer(layers.foe,bwFoe,124,scaledSunk,resizeScale,enemyDx,enemyAnim and enemyAnim.shade,grayscale)
                used.foe=true
            else
                target.front=not enemySub and measureFront(st,enemyMon) or nil
                used.foe=drawNativePic(layers.foe,st,enemyMon,false,enemySlideDx+enemyScanDx,palByte)
            end
        end

        -- Capture player side (trainer back or Pokémon).
        local playerMon=st.activeMon and st:activeMon("player") or (st.battle and st.battle.player)
        local playerSub=isSubstitute(st,"player",playerMon)
        local playerAnim=st.animPicState and st:animPicState("player")
        local playerSunk=st.faintSink and st:faintSink("player") or 0
        local playerScanDx=scanlineShift(st,48,95)
        local playerDx=playerSlideDx+playerScanDx+(playerAnim and playerAnim.slide or 0)
        target.playerDx,target.playerSunk,target.playerSub=playerDx,playerSunk,playerSub
        if st.showPlayerTrainer and st.playerBackImage then
            used.trainer=drawNativePic(layers.trainer,st,playerMon,true,playerSlideDx,palByte)
        elseif playerMon and not isHidden(st,"player",playerMon) then
            local resized=playerAnim and playerAnim.size and PIC_RESIZE_TILES[playerAnim.size]
            local resizeScale=resized and (resized/6) or 1
            local bwOwn=animated and not playerSub and Animated.own.update(playerMon,playerMon.species,frame,data)
                and Animated.own or nil
            if bwOwn then
                local sunkScale=bwOwn.box and max(1,(bwOwn.box.h+4)/48) or 1
                local scaledSunk=playerSunk*sunkScale
                target.own,target.playerSunk=bwOwn,scaledSunk
                drawAnimatedLayer(layers.own,bwOwn,40,scaledSunk,resizeScale,playerDx,playerAnim and playerAnim.shade,grayscale)
                used.own=true
            else
                used.own=drawNativePic(layers.own,st,playerMon,true,playerSlideDx+playerScanDx,palByte)
            end
        end

        -- Measured while the game hides it too, so effects keep their aim.
        if not target.own and not playerSub then target.whole,target.ground=measureBack(st,playerMon) end

        -- Capture OAM battle animation objects, EXP burst and overlays.
        used.fx=drawEffectsLayer(layers.fx,st,palByte)

        -- Capture native sub-prompts when open (Yes/No, Forget Move, Stats Box, Move Swap).
        if hasNativePrompt(st) then
            used.panel=drawPanelLayer(layers.panel,st)
        end
        return true
    end)
    G.pop()
    if not prepOk then error(prepRes,0) end
    return prepRes
end

function CB.compose(ctx)
    local st=pending
    pending=nil
    if not st or not target or covered(st) then return end
    local time=target.frame/Animated.fps
    local rx,ry,rw,rh=region(ctx)
    local fit=min(rw/1280,rh/720)
    local dx,dy=ctx.dpiX or 1,ctx.dpiY or 1
    local left,top=(rw-1280*fit)/2,(rh-720*fit)/2
    local pw,ph=floor(rw*dx+.5),floor(rh*dy+.5)
    local world=st.game and st.game.world
    local picture=Arena.draw(pw,ph,fit*dx,left*dx,top*dy,time,not Arena.indoors() and daylight(world) or nil)
    if not picture then return end
    view.x,view.y,view.w,view.h,view.scale=-left/fit,-top/fit,rw/fit,rh/fit,fit*dx
    foeSpot.y,ownSpot.y=Arena.stand(430),Arena.stand(622)
    rivalSpot.y,dollSpot.y=foeSpot.y,ownSpot.y

    return composeFrame(ctx,function(_,cathode,frame)
        G.origin()
        G.setScissor()
        if G.setColorMask then G.setColorMask(true,true,true,true) end
        if G.setStencilTest then G.setStencilTest() end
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
            sceneShader:send("swatch",swatch)
            scratch.shake[1],scratch.shake[2]=-target.shakeX*4.5*fit/rw,-target.shakeY*4.5*fit/rh
            sceneShader:send("shake",scratch.shake)
            G.draw(picture,rx,ry,0,pw/picture:getWidth()/dx,ph/picture:getHeight()/dy)
        end
        if cathode then cathode.behind(frame,ctx) end
        G.setBlendMode("alpha")
        G.translate(rx+left,ry+top)
        G.scale(fit)
        local bottom=view.y+view.h
        throwSpot.y=bottom
        local hud=ctx.wh>ctx.ww and 1.35 or 1
        local sx,sy,sw,sh=SafeArea.windowRect()
        local cl=max(view.x,(sx-rx-left)/fit)+12
        local cr=min(view.x+view.w,(sx+sw-rx-left)/fit)-12
        local ct=max(view.y,(sy-ry-top)/fit)+14
        local cb=min(bottom,(sy+sh-ry-top)/fit)-14

        local enemyMon=st.activeMon and st:activeMon("enemy") or (st.battle and st.battle.enemy)
        local playerMon=st.activeMon and st:activeMon("player") or (st.battle and st.battle.player)
        local front=target.foe and target.foe.box or target.front
        local back=target.own and target.own.box or target.whole
        foeSpot.k=Size.fit(Size.foe,enemyMon and enemyMon.species,front) or rivalSpot.k
        foeSpot.v=(target.foe and footing or 56)-(front and front.sink or 0)
        ownSpot.k=Size.fit(Size.own,playerMon and playerMon.species,back) or dollSpot.k
        ownSpot.v=target.whole and target.ground or footing
        cropSpot.k=max(3.8,min(7,Size.fit(Size.own,playerMon and playerMon.species,closeUp) or throwSpot.k))
        cropSpot.x,cropSpot.y,cropSpot.v=440,bottom,96

        local far=target.enemySub and rivalSpot or foeSpot
        local own=target.playerSub and dollSpot or back and ownSpot or cropSpot
        local farAim=reach(scratch.foeAim,far,28,front and front.h*.5 or 24,2.8,4.6)
        local ownAim=reach(scratch.ownAim,own,72,own==ownSpot and back and max(30,back.h*.45+20) or 28,3.2,5.6)

        G.setBlendMode("alpha","premultiplied")
        -- Enemy trainer or Pokémon.
        if used.rival then
            stand("rival",rivalSpot,target.enemyDx,74,0,56)
            place(layers.rival,rivalSpot)
        end
        if used.foe then
            local down=target.enemySunk>0 and far.v+2 or nil
            local wide=far==foeSpot and front and max(30,min(140,front.w*far.k*.42)) or 74
            stand("foe",far,target.enemyDx,wide,target.enemySunk,front and front.h or 56,down,far==foeSpot and front)
            place(layers.foe,far,nil,0,down)
        end

        -- Player trainer or Pokémon.
        if used.trainer then
            throwSpot.x=165
            place(layers.trainer,throwSpot)
        end
        if used.own then
            local fallen=own~=cropSpot and target.playerSunk>0 and own.v+2 or nil
            if own~=cropSpot then
                local wide=own==ownSpot and back and max(44,min(170,back.w*own.k*.3)) or 96
                stand("own",own,target.playerDx,wide,target.playerSunk,back and back.h or 48,fallen)
            end
            place(layers.own,own,nil,0,fallen)
        end

        -- Move animations & EXP burst warped between the two spots.
        drawFx(ownAim,farAim)
        local overlay=cathode and cathode.sprites(frame)
        if overlay then G.setCanvas(overlay) end

        -- HD Cards, party balls, command/move buttons, and message box.
        Cards.begin(fit*dx*hud)
        useShader(nil)
        G.setBlendMode("alpha")
        cl,cr,ct,cb=cl/hud,cr/hud,ct/hud,cb/hud
        G.push()
        G.scale(hud)
        local hudClear=st.hudCleared
        local playerCard=st.showPlayerHud and not (hudClear and hudClear(st,"player"))
        local enemyCard=st.showEnemyHud and not (hudClear and hudClear(st,"enemy"))
        if playerCard then
            Cards.card(st,"player",cl,ct,time)
        end
        if enemyCard then
            Cards.card(st,"enemy",cr,ct,time)
        end
        local rows=st.ballRows or {}
        Cards.team(st.battle and st.battle.party,rows.player,cl,playerCard and ct+128 or ct+24,true)
        Cards.team(st.battle and st.battle.enemyParty,rows.enemy,cr,enemyCard and ct+128 or ct+24,false)

        local bottomOk=not st.bottomUIVisible or st:bottomUIVisible()~=false
        local custom=bottomOk and (st.phase=="menu" or (st.phase=="moves" and not st.moveSwapIndex))
        if custom then
            if st.phase=="menu" then Cards.commands(st,cr,cb) else Cards.moves(st,cr,cb) end
        elseif bottomOk and spoken(st) and not (st.phase=="moves" or (st.phase=="choose-forget" and used.panel)) then
            local mw,mh=160*textScale,48*textScale
            Cards.message(cr,cb,mw,mh)
            Cards.messageText(st,cr,cb,mw,mh)
        end
        G.pop()

        -- Native sub-prompts (Yes/No, Forget Move, Stats Box, Move Swap).
        if used.panel then
            local uiBox=scratch.uiBox
            uiBox.x,uiBox.y,uiBox.k=cr*hud,cb*hud,textScale*hud
            G.setColor(1,1,1,1)
            G.setBlendMode("alpha","premultiplied")
            place(layers.panel,uiBox)
        end
        return overlay
    end)
end

function CB.install(wanted,blocks)
    wantedFn,blocksFn=wanted,blocks
    if origDrawScene then return end
    origNew=BattleState.new
    if type(origNew)=="function" then
        BattleState.new=function(...)
            local st=origNew(...)
            if st and wantedFn and wantedFn() and module("blackwhite").scenic(st)
                    and not (blocksFn and blocksFn(st)) then
                ensureCompose()
            end
            return st
        end
    end
    origDrawScene=BattleState.drawScene
    BattleState.drawScene=function(self,bodyFn,...)
        if wantedFn and wantedFn() then
            local ok,claimed=pcall(CB.prepare,self)
            if ok and claimed then return end
            if not ok then CB.fail(claimed)
            elseif not unwrap then CB.leave() end
        else
            CB.leave()
        end
        return origDrawScene(self,bodyFn,...)
    end
end

function CB.uninstall()
    CB.leave()
    if origNew then
        BattleState.new=origNew
        origNew=nil
    end
    if origDrawScene then
        BattleState.drawScene=origDrawScene
        origDrawScene=nil
    end
end

return CB
