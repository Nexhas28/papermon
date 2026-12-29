-- The host bakes each map once and paints water, flowers, whirlpools, tower
-- pillars and lava over the visible part. Repeat that on a private copy, so
-- the scenery's texture coordinates show the same frame.
local G=love.graphics
local A={}
local copies={}
local proxy,proxyWorld
local margin,snap=64,32
-- Crossing a connection returns to the same maps. Keep their copies a while.
local idle=240

-- An error inside a nested push would otherwise leave the host's stack deeper.
function A.protect(draw,a,b,c,d,e,f)
    local depth=G.getStackDepth and G.getStackDepth()
    G.push("all")
    local ok,result=pcall(draw,a,b,c,d,e,f)
    if depth then
        while G.getStackDepth()>depth do G.pop() end
    else G.pop() end
    return ok,result
end

local function discard(id)
    copies[id].canvas:release()
    copies[id]=nil
end
local function releaseCanvas(canvas) canvas:release() end

function A.disposeField(release)
    for _,copy in pairs(copies) do release(copy.canvas) end
    -- The host makes scroll strips on first use. Any made through the
    -- stand-in belong to it.
    for _,strip in pairs(proxy and rawget(proxy,"scrollStrips") or {}) do
        if strip then release(strip) end
    end
    copies,proxy,proxyWorld={},nil,nil
end

-- drawAnimCells reads its view from the world. Lend it a stand-in with
-- another view, so nothing on the host itself changes.
local function view(x,z,w,h)
    proxy.camera.x,proxy.camera.y=x,z
    proxy.viewW,proxy.viewH=w,h
    return proxy
end

local function paint(id,image,copy,fresh)
    G.origin()
    G.setScissor()
    G.setShader()
    G.setDepthMode()
    G.setColor(1,1,1,1)
    G.setCanvas(copy.canvas)
    if fresh then
        G.setBlendMode("replace","premultiplied")
        G.draw(image,0,0)
    end
    G.setBlendMode("alpha")
    G.translate(copy.x,copy.z)
    view(copy.x,copy.z,copy.X-copy.x,copy.Z-copy.z):drawAnimCells(id,0,0,1)
end

-- Return the picture of a map with this frame's tiles between the given
-- pixels, or the host's own when nothing there moves.
function A.texture(world,id,image,left,top,right,bottom)
    local lists=world.animCells and world.mapCacheKey and world.animCells[world:mapCacheKey(id)]
    if not lists or not next(lists) then return image end
    if proxyWorld~=world then
        A.disposeField(releaseCanvas)
        proxy=setmetatable({camera={}},{__index=world})
        proxyWorld=world
    end
    local w,h=image:getDimensions()
    left,top=math.max(0,left),math.max(0,top)
    right,bottom=math.min(w,right),math.min(h,bottom)
    if left>=right or top>=bottom then return image end
    local copy=copies[id]
    if copy and (copy.w~=w or copy.h~=h) then discard(id);copy=nil end
    if not copy then
        local made,canvas=pcall(G.newCanvas,w,h,{dpiscale=1})
        if not made then return image,canvas end
        copy={canvas=canvas,w=w,h=h,rows={}}
        copy.canvas:setFilter("nearest","nearest")
        copies[id]=copy
    end
    copy.unused=0
    local fresh=copy.image~=image or copy.lists~=lists
    local moved=fresh or left<copy.x or top<copy.z or right>copy.X or bottom>copy.Z
    local rows=copy.rows
    if fresh or copy.timer~=world.animTimer then
        local n=0
        for _,list in pairs(lists) do
            n=n+1
            local known,row=pcall(world.animRow,world,list.layer)
            if not known then return image,row end
            if rows[n]~=row then rows[n],moved=row,true end
        end
        copy.timer=world.animTimer
    end
    if moved then
        copy.x=math.max(0,math.floor((left-margin)/snap)*snap)
        copy.z=math.max(0,math.floor((top-margin)/snap)*snap)
        copy.X=math.min(w,math.ceil((right+margin)/snap)*snap)
        copy.Z=math.min(h,math.ceil((bottom+margin)/snap)*snap)
        local ok,err=A.protect(paint,id,image,copy,fresh)
        if not ok then
            -- Start again from the host's picture instead of a partial copy.
            copy.image=nil
            return image,err
        end
        copy.image,copy.lists=image,lists
    end
    return copy.canvas
end

-- Call once per frame, after the maps in view have asked for their texture.
function A.sweep()
    for id,copy in pairs(copies) do
        copy.unused=copy.unused+1
        if copy.unused>idle then discard(id) end
    end
end
return A
