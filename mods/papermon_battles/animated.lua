-- Animated sprites from the player's own Black and White import. The mod
-- carries no art: without the import, FireRed's sprites are drawn as usual.
local mod,module=...
local G=love.graphics
local Pokemon=require("src.core.game3.pokemon")
local Ui=require("src.core.game3.battle.ui")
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

local function sheet(id,w,h,look)
    local bytes=assert(mod.packs:read(importer,pack,id))
    local file=love.filesystem.newFileData(bytes,"sprite.png")
    local data=love.image.newImageData(file)
    file:release()
    local image=G.newImage(data)
    image:setFilter("nearest","nearest")
    assert(image:getWidth()==w and image:getHeight()==h,"unexpected sheet size")
    if look then look(data) end
    data:release()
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

-- An idle too long for one sheet comes as separate moving parts. Every part
-- repeats on its own: runs of {ticks,state}, and nine numbers for each state,
-- which are visible, a clip box, and up to four pieces of the sheet.
local function parts(s)
    local meta=assert(mod.packs:metadata(importer,pack,s.partsEntry))
    assert(meta.format=="gen5-parts" and meta.version==1,"unknown part format")
    local p={kind="parts",width=meta.width,height=meta.height,meta=meta}
    p.image=sheet(s.partsEntry,meta.atlasWidth,meta.atlasHeight)
    p.quad=G.newQuad(0,0,1,1,meta.atlasWidth,meta.atlasHeight)
    local data=love.image.newImageData(256,1)
    local colors=meta.palettes[s.partsPalette]
    for i=1,#colors/4-1 do
        data:setPixel(i,0,colors[i*4+1]/255,colors[i*4+2]/255,colors[i*4+3]/255,colors[i*4+4]/255)
    end
    p.inks=G.newImage(data)
    p.inks:setFilter("nearest","nearest")
    data:release()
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
    return p
end

local function load(id)
    local entry=mod.packs:entry(importer,pack,id)
    local s=entry and entry.sprite
    if not s then return end
    if s.cycleCapped then
        if type(s.partsEntry)~="string" then return end
        return parts(s)
    end
    s.kind="frames"
    s.loopStartFrame=s.loopStartFrame or 0
    s.cycleTicks=0
    for _,ticks in ipairs(s.durations) do s.cycleTicks=s.cycleTicks+ticks end
    s.image=sheet(id,s.columns*s.width,math.ceil(s.frames/s.columns)*s.height,function(data)
        local list={}
        for i=s.loopStartFrame,s.frames-1 do
            local rows=under(data,i%s.columns*s.width,math.floor(i/s.columns)*s.height,s.width,s.height)
            if rows then list[#list+1]={rows,s.durations[i+1]} end
        end
        s.ground=A.ground(list)
    end)
    s.quad=G.newQuad(0,0,s.width,s.height,s.image:getDimensions())
    s.pace=A.steady(s)
    return s
end

-- The frame for a tick: the opening plays once, then the rest repeats. Also
-- returns for how long it has been there, and how long it stays.
function A.index(s,tick)
    local intro=0
    for i=1,s.loopStartFrame do intro=intro+s.durations[i] end
    if tick>=intro then tick=intro+(tick-intro)%(s.cycleTicks-intro) end
    for i,ticks in ipairs(s.durations) do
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

local function drawParts(p,tick)
    local tracks,pieces=p.meta.tracks,p.meta.pieces
    local x,y,X,Y=math.huge,math.huge,-math.huge,-math.huge
    local chosen={}
    for i,track in ipairs(tracks) do
        local at=A.state(track,tick)*9-9
        chosen[i]=at
        local s=track.states
        if s[at+1]==1 then
            x,y=math.min(x,s[at+2]),math.min(y,s[at+3])
            X,Y=math.max(X,s[at+4]),math.max(Y,s[at+5])
        end
    end
    x,y,X,Y=math.max(0,x),math.max(0,y),math.min(p.width,X),math.min(p.height,Y)
    if x>=X or y>=Y then return end
    p.inks:setWrap("clamp")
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

local function size(s,density) return math.min(1/density,64/s.width,64/s.height) end
local function paint(canvas,s,pose,density)
    -- Stand the sprite in the middle of the lower edge.
    local scale=size(s,density)
    G.setCanvas(canvas)
    G.clear(0,0,0,0)
    G.origin()
    G.scale(canvas:getWidth()/64)
    G.translate(32-s.width*scale/2,64-s.height*scale)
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
    local B={}
    local current,lastId
    -- Twice the density of FireRed's 64 pixels, for the host's own effects on
    -- the sprite. small is the same picture for effects that make copies of it.
    local full,small,tick
    -- Moves from one pose to the next. The next one is worked out bit by bit
    -- before its turn. A short cycle keeps them all and then costs nothing.
    local moves,solve,busy,turn={},nil,nil,0

    local function drop()
        if current then
            for _,key in ipairs({"image","inks","quad"}) do if current[key] then current[key]:release() end end
        end
        current,lastId=nil,nil
        for _,move in ipairs(moves) do move.from=nil end
    end

    local function guarded(work,...)
        G.push("all")
        G.setScissor()
        G.setShader()
        G.setColor(1,1,1,1)
        G.setBlendMode("alpha","alphamultiply")
        local ok,err=pcall(work,...)
        G.pop()
        if not ok then print("[papermon_battles] Sprite "..lastId..": "..tostring(err)) end
        return ok
    end
    local function still(entry,density)
        local pose=math.floor(tick)
        if current.kind=="frames" then pose=A.index(current,pose) end
        if guarded(paint,entry.image,current,pose,density) then return true end
        current=nil
    end

    local function advance(move)
        if not move.work then return end
        local ok,err=coroutine.resume(move.work)
        if not ok then error(err,0) end
        if coroutine.status(move.work)=="dead" then move.work,busy=nil,nil end
    end
    local function take(from,to)
        turn=turn+1
        local oldest
        for _,move in ipairs(moves) do
            if move.from==from and move.to==to then
                move.turn=turn
                return move
            end
            if not oldest or move.turn<oldest.turn then oldest=move end
        end
        local keep=not current.pace and current.frames<=40 and current.frames+1 or 3
        local move=oldest
        if #moves<keep then
            move={a=Tween.pose(),b=Tween.pose(),ways=Tween.ways()}
            moves[#moves+1]=move
        end
        if busy then busy.from,busy.work,busy=nil,nil,nil end
        move.from,move.to,move.turn,move.work=from,to,turn,nil
        for i,pose in ipairs({from,to}) do
            if current.kind=="frames" and current.pace then pose=A.index(current,pose) end
            paint((i==1 and move.a or move.b)[1],current,pose,2)
        end
        if from~=to then
            busy,move.work=move,coroutine.create(function()
                Tween.shrink(move.a)
                Tween.shrink(move.b)
                solve(move.a,move.b,move.ways,coroutine.yield)
            end)
        end
        return move
    end
    local function glide()
        solve=solve or Tween.solver()
        local from,to,part=A.between(current,tick)
        local now=take(from,to)
        -- A sprite that keeps its last pose has no way to go.
        if from==to then part=0 end
        if part>0 then while now.work do advance(now) end end
        if now.work then
            advance(now)
        else
            local soon=take(to,A.after(current,to))
            for _=1,2 do advance(soon) end
        end
        G.setCanvas(full.image)
        G.clear(0,0,0,0)
        G.origin()
        G.scale(.5)
        G.setBlendMode("replace","premultiplied")
        Tween.draw(now.a,now.b,now.ways,part)
        if not current.box then current.box=Size.box(now.a[1]:newImageData()) end
    end

    -- Choose the sprite of this Pokémon and paint its frame for this moment.
    -- Returns false when FireRed's own sprite has to do.
    function B.update(battler,species)
        if not mod.packs or not battler or not species then return false end
        local sp,shiny,pid,mon=Ui.picArgs(battler,species)
        local dex=Pokemon.national(sp)
        if not mon or not dex or changing[dex] then return false end
        local gender=mon.gender or Pokemon.gender(sp,pid)
        local id=(shiny and "shiny/" or "normal/")..string.format("%03d/",dex)..name
        if (gender=="F" or gender=="female") and mod.packs:entry(importer,pack,id.."/female") then id=id.."/female" end
        if id~=lastId then
            drop()
            lastId=id
            local ok,result=pcall(load,id)
            if ok then current=result else print("[papermon_battles] Sprite "..id..": "..tostring(result)) end
            if current then current.started=love.timer.getTime() end
        end
        if not current then return false end
        if full and full.glides~=smooth then full.image:release();full=nil end
        if not full then
            full={image=G.newCanvas(64,64,{dpiscale=smooth and 8 or 2}),w=64,h=64,glides=smooth}
            full.image:setFilter("nearest","nearest")
        end
        if not small then
            small={image=G.newCanvas(64,64,{dpiscale=1}),w=64,h=64}
            small.image:setFilter("nearest","nearest")
        end
        tick=(love.timer.getTime()-current.started)*60
        if smooth and not guarded(glide) then
            -- This computer can't do it. Show the poses as they are.
            smooth=false
            return B.update(battler,species)
        end
        if not smooth and not still(full,2) then return false end
        -- How large it stands, in pixels of the native picture.
        local box=current.box or Size.box(full.image:newImageData())
        if not box then return false end
        if box~=current.sized then
            current.box,current.sized=box,box
            if current.ground then box.foot=current.ground*size(current,2)*2 end
        end
        B.full,B.box=full,box
        return true
    end

    function B.copy()
        still(small,1)
        return small
    end
    return B
end
A.own,A.foe=side("back"),side("front")
return A
