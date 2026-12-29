-- How large a Pokémon stands in a battle scene: its height in the Pokédex,
-- measured on the visible part of its sprite.
local mod=...
local G=love.graphics
local gen2=mod.generation==2
local Dex
if not gen2 then
    local ok,m=pcall(require,"src.core.game3.pokedex_data")
    if ok and type(m)=="table" then Dex=m end
end
local S={}
local min,max,floor=math.min,math.max,math.floor
local gen2Data

-- Keep the original 1.65 m targets when Pokédex sizes are off.
local function fixed(base,reach)
    return base*math.exp(reach*math.tanh(math.log(1.65/1.5)/reach))
end

-- Pixels per metre at each spot in the 1280x720 scene. Divide the distance
-- from the horizon to the feet on level ground by the camera's eye height.
S.foe={metre=(430-262)/1.9,cap=315,wide=400,fixed=fixed(160,.68)}
S.own={metre=(622-262)/1.9,cap=450,wide=560,fixed=fixed(290,.44)}

-- Keep a metre at scene scale. Bring smaller Pokémon closer to that height
-- so they stay visible, and leave room for the largest ones above their feet.
function S.tall(side,metres)
    local height=metres<1 and .45+.55*metres or 1+.8*(metres-1)
    return min(side.cap,side.metre*height)
end

-- In metres, or nothing when the Pokédex has no height.
local heights={}
function S.setData(data)
    if data~=gen2Data then
        gen2Data=data
        heights={}
    end
end
function S.height(species)
    if species==nil then return nil end
    local cached=heights[species]
    if cached then return cached end
    local h
    if gen2 or type(species)=="string" then
        local data=gen2Data or (mod.game and mod.game.data)
        local dex=data and data.gen2Pokedex
        local entry=dex and dex.entries and dex.entries[species]
        if entry then
            local metric=tonumber(entry.heightM)
            if metric and metric>0 then
                h=metric/10
            else
                -- US Crystal stores feet*100 + inches (e.g. 104 = 1'04").
                local raw=tonumber(entry.height)
                if raw and raw>0 then
                    raw=floor(raw)
                    h=(floor(raw/100)*12+raw%100)*.0254
                end
            end
        end
    elseif Dex and Dex.getEntry then
        local ok,entry=pcall(Dex.getEntry,species)
        local tenths=ok and entry and tonumber(entry.heightDm)
        h=tenths and tenths>0 and tenths/10 or nil
    end
    if h then heights[species]=h end
    return h
end

-- Pixels of the scene for one pixel of a sprite of this size.
function S.fit(side,species,box)
    if not box then return end
    local height=side.fixed
    if mod.options:get("pokedex_sizes")~=false then
        local metres=S.height(species)
        if not metres then return end
        height=S.tall(side,metres)
    end
    return min(height/box.h,side.wide/box.w)
end

-- The part of a picture that can be seen, and what of it rests on the ground:
-- up to 16 places along its lower edge, as distances from the middle of the
-- picture and from the lowest point. foot is the empty edge below that.
-- The caller owns the readback and releases it after measuring.
local places=16
local function finishBox(w,h,left,right,top,bottom,low)
    if right<0 then return end
    local box={w=right-left+1,h=bottom-top+1,foot=h-1-bottom,rests={},sink=0}
    for i=1,places do
        local from,to=left+floor((i-1)*box.w/places),left+floor(i*box.w/places)-1
        local lowest=-1
        for x=from,to do lowest=max(lowest,low[x] or -1) end
        local gap=bottom-lowest
        if lowest>=0 and gap<=box.h*.22 then
            box.rests[#box.rests+1]={x=(from+to+1)/2-w/2,gap=gap,wide=box.w/places}
            box.sink=box.sink+gap
        end
    end
    -- A foot that reaches toward the viewer is lower in the picture than the
    -- body behind it. The middle of all that rests stands on the spot.
    box.sink=box.sink/#box.rests
    return box
end
function S.box(data)
    local w,h=data:getDimensions()
    local left,right,top,bottom=w,-1,h,-1
    local low={}
    data:mapPixel(function(x,y,r,g,b,a)
        if a>.5 then
            left,right,top,bottom=min(left,x),max(right,x),min(top,y),max(bottom,y)
            low[x]=max(low[x] or -1,y)
        end
        return r,g,b,a
    end)
    return finishBox(w,h,left,right,top,bottom,low)
end
-- Measure a sub-rectangle of an already-decoded ImageData as placed at (ox, oy)
-- inside a cw x ch canvas, avoiding a GPU-to-CPU canvas readback.
function S.boxRegion(data,x0,y0,sw,sh,ox,oy,cw,ch)
    local left,right,top,bottom=cw,-1,ch,-1
    local low={}
    for sy=0,sh-1 do
        local y=oy+sy
        if y>=0 and y<ch then
            for sx=0,sw-1 do
                local x=ox+sx
                if x>=0 and x<cw then
                    local _,_,_,a=data:getPixel(x0+sx,y0+sy)
                    if a>.5 then
                        if x<left then left=x end
                        if x>right then right=x end
                        if y<top then top=y end
                        if y>bottom then bottom=y end
                        low[x]=y
                    end
                end
            end
        end
    end
    return finishBox(cw,ch,left,right,top,bottom,low)
end

-- again: measure a picture measured before. Another mod may draw a new frame
-- into a picture it drew before.
local boxes=setmetatable({},{__mode="k"})
function S.measure(image,again)
    if again or boxes[image]==nil then
        local canvas=G.newCanvas(image:getWidth(),image:getHeight(),{dpiscale=1})
        local data
        G.push("all")
        local ok,err=pcall(function()
            G.setCanvas(canvas)
            G.origin()
            G.setScissor()
            G.setShader()
            G.setBlendMode("alpha")
            G.setColor(1,1,1,1)
            G.clear(0,0,0,0)
            G.draw(image)
            -- LÖVE only allows readback after the draw target is detached.
            G.setCanvas()
            data=canvas:newImageData()
            boxes[image]=S.box(data) or false
        end)
        G.pop()
        if data and data.release then data:release() end
        canvas:release()
        if not ok then error(err,0) end
    end
    return boxes[image] or nil
end
return S
