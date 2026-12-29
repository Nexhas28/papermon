-- Animated sprites from the player's own Black and White import. The mod
-- carries no art: without the import, FireRed's sprites are drawn as usual.
local mod,module=...
local G=love.graphics
local gen2=mod.generation==2
local Pokemon,Ui
if not gen2 then
    Pokemon=require("src.core.game3.pokemon")
    Ui=require("src.core.game3.battle.ui")
end
local Size=module("battlesize")
local Tween=module("tween")
local A={}
local importer,pack="gen5_bw","battle_sprites"
local lookup=[[
extern Image inks;
vec4 effect(vec4 color,Image sheet,vec2 uv,vec2 screen) {
    vec4 c=Texel(sheet,uv);
    float ink=floor(c.r*255.+.5);
    if (c.a<.5 || ink<.5) discard;
    return Texel(inks,vec2((ink+.5)/256.,.5));
}
]]
-- Unown, Spinda, Castform and Deoxys: the import has one look of each.
local changing={[201]=true,[327]=true,[351]=true,[386]=true}
local shader

-- Both sides and the scenery share one sample of the clock. The import
-- still runs at 60 ticks per second, even when a display skips a frame.
A.fps=30
function A.frame()
    return math.floor(love.timer.getTime()*A.fps)
end

local function releaseObj(o)
    if o and o.release then o:release() end
end

local function sheet(id,w,h,look)
    local bytes=assert(mod.packs:read(importer,pack,id))
    local file=love.filesystem.newFileData(bytes,"sprite.png")
    local data
    local ok,err=pcall(function()
        data=love.image.newImageData(file)
    end)
    file:release()
    if not ok then error(err,0) end
    local image
    local ok2,res=pcall(function()
        if data.getDimensions then
            local dw,dh=data:getDimensions()
            assert(dw==w and dh==h,"unexpected sheet size")
        end
        if look then look(data) end
        image=G.newImage(data)
        image:setFilter("nearest","nearest")
        if not data.getDimensions then
            assert(image:getWidth()==w and image:getHeight()==h,"unexpected sheet size")
        end
    end)
    releaseObj(data)
    if not ok2 then
        releaseObj(image)
        error(res,0)
    end
    return image
end

-- Where the ground is below a moving sprite, as empty rows under it, from a
-- list of {rows,ticks}. A Pokémon that keeps its feet in one place for half of
-- the time stands there. One that never rests flies, so its lowest point counts.
function A.ground(list)
    local ticks,all,low,high={},0,math.huge,0
    for _,q in ipairs(list) do
        ticks[q[1]]=(ticks[q[1]] or 0)+q[2]
        all,low,high=all+q[2],math.min(low,q[1]),math.max(high,q[1])
    end
    if all==0 then return end
    local best,most=low,0
    for row=low,high do
        local own=ticks[row]
        if own then
            local near=own+(ticks[row-1] or 0)+(ticks[row+1] or 0)
            if near>most or near==most and own>ticks[best] then best,most=row,near end
        end
    end
    return most*2>=all and best or low
end

-- Every second column is enough to find the lowest pixel of a frame.
local function under(data,x,y,w,h)
    for row=0,h-1 do
        for column=0,w-1,2 do
            local _,_,_,a=data:getPixel(x+column,y+h-1-row)
            if a>.5 then return row end
        end
    end
end

local function size(s,density) return math.min(1/density,64/s.width,64/s.height) end
local function topRowOf(s)
    return math.max(0,math.floor(128-s.height*size(s,2)*2)-1)
end

-- An idle too long for one sheet comes as separate moving parts. Every part
-- repeats on its own: runs of {ticks,state}, and nine numbers for each state,
-- which are visible, a clip box, and up to four pieces of the sheet.
local function parts(s)
    local meta=assert(mod.packs:metadata(importer,pack,s.partsEntry))
    assert(meta.format=="gen5-parts" and meta.version==1,"unknown part format")
    local p={kind="parts",width=meta.width,height=meta.height,meta=meta}
    local data
    local ok,err=pcall(function()
        p.image=sheet(s.partsEntry,meta.atlasWidth,meta.atlasHeight)
        p.quad=G.newQuad(0,0,1,1,meta.atlasWidth,meta.atlasHeight)
        data=love.image.newImageData(256,1)
        local colors=meta.palettes[s.partsPalette]
        for i=1,#colors/4-1 do
            data:setPixel(i,0,colors[i*4+1]/255,colors[i*4+2]/255,colors[i*4+3]/255,colors[i*4+4]/255)
        end
        p.inks=G.newImage(data)
        p.inks:setFilter("nearest","nearest")
        p.inks:setWrap("clamp")
    end)
    releaseObj(data)
    if not ok then
        releaseObj(p.image);releaseObj(p.quad);releaseObj(p.inks)
        error(err,0)
    end
    local list,last={},0
    for _,track in ipairs(meta.tracks) do last=math.max(last,track.intro) end
    for tick=last,last+596,4 do
        local lowest,edge=0,0
        for _,track in ipairs(meta.tracks) do
            local at,states=A.state(track,tick)*9-9,track.states
            if states[at+1]==1 then edge=math.max(edge,states[at+5]) end
            for i=6,9 do
                local n=states[at+i]
                if n>0 then lowest=math.max(lowest,meta.pieces[n*6-4]+meta.pieces[n*6-2]) end
            end
        end
        lowest=math.min(lowest,edge,p.height)
        if lowest>0 then list[#list+1]={p.height-lowest,4} end
    end
    p.ground=A.ground(list)
    local changes={}
    for _,track in ipairs(meta.tracks) do
        for tick=1,240 do
            if A.state(track,tick)~=A.state(track,tick-1) then changes[tick]=true end
        end
    end
    p.pace=A.pace(changes,240)
    p.topRow=topRowOf(p)
    return p
end

local function load(id,fallback)
    local entry=mod.packs:entry(importer,pack,id)
    if not entry and fallback then
        id=fallback
        entry=mod.packs:entry(importer,pack,id)
    end
    local raw=entry and entry.sprite
    if not raw then return end
    if raw.cycleCapped then
        if type(raw.partsEntry)~="string" then return end
        return parts(raw)
    end
    local s={}
    for k,v in pairs(raw) do s[k]=v end
    s.kind="frames"
    s.loopStartFrame=s.loopStartFrame or 0
    s.cycleTicks=0
    local intro=0
    for i=1,#s.durations do
        local ticks=s.durations[i]
        s.cycleTicks=s.cycleTicks+ticks
        if i<=s.loopStartFrame then intro=intro+ticks end
    end
    s.introTicks=intro
    local ok,err=pcall(function()
        s.image=sheet(id,s.columns*s.width,math.ceil(s.frames/s.columns)*s.height,function(data)
            local list={}
            for i=s.loopStartFrame,s.frames-1 do
                local rows=under(data,i%s.columns*s.width,math.floor(i/s.columns)*s.height,s.width,s.height)
                if rows then list[#list+1]={rows,s.durations[i+1]} end
            end
            s.ground=A.ground(list)
            if Size.boxRegion and s.width<=128 and s.height<=128 then
                local f0=A.index(s,0)
                local ox,oy=math.floor(64-s.width*.5),128-s.height
                s.box=Size.boxRegion(data,f0%s.columns*s.width,math.floor(f0/s.columns)*s.height,s.width,s.height,ox,oy,128,128)
            end
        end)
        s.quad=G.newQuad(0,0,s.width,s.height,s.image:getDimensions())
    end)
    if not ok then
        releaseObj(s.image);releaseObj(s.quad)
        error(err,0)
    end
    s.pace=A.steady(s)
    s.topRow=topRowOf(s)
    return s
end

-- The frame for a tick: the opening plays once, then the rest repeats. Also
-- returns for how long it has been there, and how long it stays.
function A.index(s,tick)
    local durations=s.durations
    local intro=s.introTicks
    if not intro then
        intro=0
        for i=1,s.loopStartFrame do intro=intro+durations[i] end
    end
    if tick>=intro then tick=intro+(tick-intro)%(s.cycleTicks-intro) end
    for i=1,#durations do
        local ticks=durations[i]
        if tick<ticks then return i-1,tick,ticks end
        tick=tick-ticks
    end
    return 0,0,1
end
function A.state(track,tick)
    if tick>=track.intro then tick=track.intro+(tick-track.intro)%track.period end
    for i=1,#track.runs,2 do
        if tick<track.runs[i] then return track.runs[i+1] end
        tick=tick-track.runs[i]
    end
    return 1
end

-- Many sprites move their parts at different times, so that something small
-- changes all the time. Take those at a pace: the number of ticks at which
-- most changes meet. changes[tick] is true where a part changes.
function A.pace(changes,ticks)
    local best,most=6,0
    for _,pace in ipairs({5,6,4,8}) do
        local met,all=0,0
        for tick=pace,ticks,pace do met,all=met+(changes[tick] and 1 or 0),all+1 end
        if all>0 and met/all>most then best,most=pace,met/all end
    end
    return best
end
function A.steady(s)
    local changes,at,brief={},0,0
    for _,ticks in ipairs(s.durations) do
        at=at+ticks
        changes[at]=true
        if ticks<4 then brief=brief+ticks end
    end
    -- Most sprites change as a whole, about ten times in a second.
    return brief*2>at and A.pace(changes,at) or nil
end

-- The poses before and after a moment, and how far the sprite is on its way
-- between them. A pose is a frame, or a tick for sprites with a pace. A frame
-- moves on in its last ticks, so that a rest stays a rest.
local change=8
function A.after(s,pose)
    if s.pace then return pose+s.pace end
    return pose+1<s.frames and pose+1 or s.loopStartFrame
end
function A.between(s,tick)
    if s.pace then
        local pose=math.floor(tick/s.pace)*s.pace
        return pose,pose+s.pace,(tick-pose)/s.pace
    end
    local pose,since,ticks=A.index(s,tick)
    return pose,A.after(s,pose),math.max(0,1-(ticks-since)/math.min(ticks,change))
end

-- The same pose can recur at many ticks. For a sprite made of parts its
-- track states, in order, identify the exact picture we will paint.
local chosenScratch={}
local function poseAt(p,at,byTick)
    if p.kind=="frames" then
        local frame=byTick and A.index(p,at) or at
        return frame,frame
    end
    local tracks=p.meta.tracks
    local n=#tracks
    for i=1,n do chosenScratch[i]=A.state(tracks[i],at)*9-9 end
    for i=n+1,#chosenScratch do chosenScratch[i]=nil end
    return chosenScratch,table.concat(chosenScratch,",",1,n)
end

local function drawParts(p,chosen)
    local tracks,pieces=p.meta.tracks,p.meta.pieces
    local x,y,X,Y=math.huge,math.huge,-math.huge,-math.huge
    for i,track in ipairs(tracks) do
        local at=chosen[i]
        local s=track.states
        if s[at+1]==1 then
            x,y=math.min(x,s[at+2]),math.min(y,s[at+3])
            X,Y=math.max(X,s[at+4]),math.max(Y,s[at+5])
        end
    end
    x,y,X,Y=math.max(0,x),math.max(0,y),math.min(p.width,X),math.min(p.height,Y)
    if x>=X or y>=Y then return end
    shader=shader or G.newShader(lookup)
    G.setShader(shader)
    shader:send("inks",p.inks)
    for layer=4,1,-1 do
        for i=#tracks,1,-1 do
            local n=tracks[i].states[chosen[i]+5+layer]
            if n>0 then
                local px,py,w,h,ax,ay=unpack(pieces,n*6-5,n*6)
                -- Trim the piece to the clip box instead of using a scissor,
                -- which would ignore the scale of the canvas.
                local l,t=math.max(0,x-px),math.max(0,y-py)
                local r,b=math.min(w,X-px),math.min(h,Y-py)
                if l<r and t<b then
                    p.quad:setViewport(ax+l,ay+t,r-l,b-t)
                    G.draw(p.image,p.quad,px+l,py+t)
                end
            end
        end
    end
    G.setShader()
end

local function paint(canvas,s,pose,density)
    -- Stand the sprite in the middle of the lower edge.
    local scale=size(s,density)
    local left=32-s.width*scale/2
    -- At one texel per pixel, centring an odd width puts samples on column
    -- boundaries. Snap to the pose grid so the neighbouring frame can't bleed in.
    if scale==1/density then left=math.floor(left*density)/density end
    G.setCanvas(canvas)
    G.clear(0,0,0,0)
    G.origin()
    G.scale(canvas:getWidth()/64)
    G.translate(left,64-s.height*scale)
    G.scale(scale)
    if s.kind=="parts" then return drawParts(s,pose) end
    s.quad:setViewport(pose%s.columns*s.width,math.floor(pose/s.columns)*s.height,s.width,s.height)
    G.draw(s.image,s.quad)
end

-- Phones show the poses as they are, which saves a lot of work.
local smooth=G.getRendererInfo()~="OpenGL ES" and G.getCanvasFormats().rgba16f==true
-- How many pixels of the screen's layers a pixel of the sprite gets. A sprite
-- that glides needs more than one.
A.grain=smooth and 4 or 1

-- One side of the battle: "back" for the player's Pokémon, "front" for a foe.
local function side(name)
    local B={version=0}
    local sameMove={}
    local current,lastId,lastDex,lastShiny,lastFemale
    -- Twice the density of FireRed's 64 pixels, for the host's own effects on
    -- the sprite. small is the same picture for effects that make copies of it.
    local full,small,tick,drawn
    -- Three pictures cover the current move and the next. Keep the more
    -- expensive motion between pairs of pictures for the rest of the cycle.
    local pictures,moves,solve,releaseSolve,busy,turn={},{},nil,nil,nil,0

    local function releaseTween()
        for _,pic in ipairs(pictures) do
            releaseObj(pic.image)
            pic.image,pic.from,pic.at=nil,nil,nil
        end
        for _,move in ipairs(moves) do
            if move.ways then
                for _,c in ipairs(move.ways) do releaseObj(c) end
                move.ways=nil
            end
            move.from,move.to,move.work=nil,nil,nil
        end
        if releaseSolve then releaseSolve() end
        solve,releaseSolve,busy=nil,nil,nil
    end

    -- Keep a small LRU of decoded sprites so repeat wild encounters skip
    -- PNG decoding, pixel scanning and GPU readbacks.
    local cache,cacheLimit={},4
    local function releaseSprite(s)
        if not s then return end
        for _,key in ipairs({"image","inks","quad"}) do releaseObj(s[key]) end
    end
    local function clearCache()
        for i=1,#cache do releaseSprite(cache[i].data) end
        cache={}
    end
    local function detach()
        current,lastId,lastDex,lastShiny,lastFemale,drawn=nil,nil,nil,nil,nil,nil
        B.version=B.version+1
        if full then full.pose=nil end
        if small then small.pose=nil end
        for _,pic in ipairs(pictures) do pic.from,pic.at=nil,nil end
        for _,move in ipairs(moves) do move.from,move.work=nil,nil end
        busy=nil
    end
    local function evictCurrent()
        if not current then return end
        for i=#cache,1,-1 do
            if cache[i].data==current then table.remove(cache,i);break end
        end
        releaseSprite(current)
        current,drawn=nil,nil
    end
    local function fetch(id,fallback)
        for i=1,#cache do
            if cache[i].id==id then
                local hit=table.remove(cache,i)
                cache[#cache+1]=hit
                return hit.data
            end
        end
        local data=load(id,fallback)
        if data then
            if #cache>=cacheLimit then
                local old=table.remove(cache,1)
                releaseSprite(old.data)
            end
            cache[#cache+1]={id=id,data=data}
        end
        return data
    end

    function B.dispose()
        detach()
        clearCache()
        releaseTween()
        if full then releaseObj(full.image);full=nil end
        if small then releaseObj(small.image);small=nil end
        B.full,B.box=nil,nil
    end

    local function guarded(work,...)
        G.push("all")
        G.setScissor()
        G.setShader()
        G.setColor(1,1,1,1)
        G.setBlendMode("alpha","alphamultiply")
        local ok,err=pcall(work,...)
        G.pop()
        if not ok then print("[papermon_battles] Sprite "..tostring(lastId)..": "..tostring(err)) end
        return ok
    end
    local function still(entry,density)
        local pose,key=poseAt(current,math.floor(tick),true)
        if entry.pose==key then return true end
        if guarded(paint,entry.image,current,pose,density) then
            entry.pose=key
            if entry==full then B.version=B.version+1 end
            return true
        end
        evictCurrent()
    end

    -- Keep consecutive passes on the GPU. Restore the host's target
    -- when the solver yields, not between every pair of small canvases.
    local function advance(move,steps)
        if not move.work then return end
        G.push("all")
        G.reset()
        G.setBlendMode("replace","premultiplied")
        local ok,err
        repeat
            ok,err=coroutine.resume(move.work)
            if coroutine.status(move.work)=="dead" then move.work,busy=nil,nil end
            steps=steps-1
        until not ok or not move.work or steps==0
        G.pop()
        if not ok then error(err,0) end
    end
    local function slot(pool,limit,from,to)
        turn=turn+1
        local oldest,free
        for _,item in ipairs(pool) do
            if item.from==from and item.to==to then
                item.turn=turn
                return item
            end
            if not item.from then free=item end
            if not oldest or item.turn<oldest.turn then oldest=item end
        end
        if free then
            oldest=free
        elseif #pool<limit then
            oldest={}
            pool[#pool+1]=oldest
        end
        -- A skipped frame can displace an unfinished move or one of its
        -- source pictures. Never treat a partial solution as a cache hit.
        if busy and (pool==moves or busy.from==oldest.from or busy.to==oldest.from) then
            busy.from,busy.work,busy=nil,nil,nil
        end
        oldest.from,oldest.to,oldest.turn=from,to,turn
        return oldest,true
    end
    local function picture(at)
        -- Skip looking up the tracks again while a pose is on screen.
        for _,pic in ipairs(pictures) do
            if pic.at==at then
                turn=turn+1
                pic.turn=turn
                return pic
            end
        end
        local pose,key=poseAt(current,at,current.pace)
        local pic,fresh=slot(pictures,3,key)
        pic.at=at
        if fresh then
            pic.image=pic.image or Tween.pose()
            paint(pic.image,current,pose,2)
        end
        return pic
    end
    local function take(a,b)
        if a==b then
            sameMove.from,sameMove.to=a.from,a.from
            return sameMove
        end
        local move,fresh=slot(moves,Tween.capacity,a.from,b.from)
        if fresh then
            if not solve then solve,releaseSolve=Tween.solver() end
            move.ways=move.ways or Tween.ways()
            busy,move.work=move,coroutine.create(function()
                solve(a.image,b.image,move.ways,coroutine.yield)
            end)
        end
        return move
    end
    local function glide()
        local from,to,part=A.between(current,tick)
        local a,b=picture(from),picture(to)
        local now=take(a,b)
        -- A sprite that keeps its last pose has no way to go.
        if now.from==now.to then part=0 end
        advance(now,part>0 and math.huge or 1)
        if not now.work then
            local soon=take(b,picture(A.after(current,to)))
            advance(soon,2)
        end
        if part==0 and full.pose==now.from then return end
        full.pose=part==0 and now.from or nil
        G.setCanvas(full.image)
        G.clear(0,0,0,0)
        G.origin()
        G.scale(.5)
        G.setBlendMode("replace","premultiplied")
        Tween.draw(a.image,b.image,now.ways,part,current.topRow)
        B.version=B.version+1
        if not current.box then
            local data=a.image:newImageData()
            local box=Size.box(data)
            releaseObj(data)
            if not box and b~=a then
                local bdata=b.image:newImageData()
                box=Size.box(bdata)
                releaseObj(bdata)
            end
            current.box=box
        end
    end

    -- Choose the sprite of this Pokémon and paint its frame for this moment.
    -- Returns false when the game's own sprite has to do.
    function B.update(battler,species,frame,gameData)
        if not mod.packs or not battler or not species then return false end
        local dex,isShiny,isFemale
        if gen2 then
            local def=gameData and gameData.pokemon and gameData.pokemon[species]
            dex=def and tonumber(def.dex)
            if not dex or changing[dex] then return false end
            isShiny=battler.shiny and true or false
            local gender=battler.gender
            isFemale=gender=="F" or gender=="female"
        else
            local sp,shiny,pid,mon=Ui.picArgs(battler,species)
            dex=Pokemon.national(sp)
            if not mon or not dex or changing[dex] then return false end
            local gender=mon.gender or Pokemon.gender(sp,pid)
            isShiny=shiny and true or false
            isFemale=gender=="F" or gender=="female"
        end
        if dex~=lastDex or isShiny~=lastShiny or isFemale~=lastFemale then
            -- Each pack lookup reads and validates the whole manifest. Remember
            -- the requested variant even when it falls back to the base sprite.
            local base=(isShiny and "shiny/" or "normal/")..string.format("%03d/",dex)..name
            local id=isFemale and base.."/female" or base
            detach()
            lastId,lastDex,lastShiny,lastFemale=id,dex,isShiny,isFemale
            local ok,result=pcall(fetch,id,id~=base and base or nil)
            if ok then current=result else print("[papermon_battles] Sprite "..id..": "..tostring(result)) end
            if current then current.started=nil end
        end
        if not current then return false end
        -- Check for a switch or a changed form even within a single frame.
        frame=frame or A.frame()
        if drawn==frame and full.glides==smooth then return true end
        if full and full.glides~=smooth then full.image:release();full=nil end
        if not full then
            full={image=G.newCanvas(64,64,{dpiscale=smooth and 8 or 2}),w=64,h=64,glides=smooth}
            full.image:setFilter("nearest","nearest")
        end
        if not small then
            small={image=G.newCanvas(64,64,{dpiscale=1}),w=64,h=64}
            small.image:setFilter("nearest","nearest")
        end
        current.started=current.started or frame
        tick=(frame-current.started)*(60/A.fps)
        if smooth and not guarded(glide) then
            -- This computer can't do it. Show the poses as they are.
            smooth=false
            A.own._releaseTween()
            A.foe._releaseTween()
            return B.update(battler,species,frame,gameData)
        end
        if not smooth and not still(full,2) then return false end
        -- How large it stands, in pixels of the native picture.
        local box=current.box
        if not box and not smooth then
            local data=full.image:newImageData()
            box=Size.box(data)
            releaseObj(data)
        end
        if not box then return false end
        if box~=current.sized then
            current.box,current.sized=box,box
            if current.ground then box.foot=current.ground*size(current,2)*2 end
        end
        local sc=size(current,2)
        B.spanW,B.spanH=current.width*sc,current.height*sc
        B.full,B.box,drawn=full,box,frame
        return true
    end

    B._releaseTween=releaseTween
    function B.copy()
        still(small,1)
        return small
    end
    return B
end
A.own,A.foe=side("back"),side("front")
function A.dispose()
    releaseObj(shader);shader=nil
    A.own.dispose()
    A.foe.dispose()
    if Tween.dispose then Tween.dispose() end
end
return A
