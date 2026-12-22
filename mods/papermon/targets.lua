-- Publish render targets only when the complete replacement exists.
-- If a driver refuses one allocation, the previous set stays valid and
-- the next frame can retry even at precisely the same resolution.
local G=love.graphics
local T={}

local function make(w,h,filter,format,readable)
    local target=G.newCanvas(w,h,{dpiscale=1,format=format,readable=readable})
    if readable==false then return target end
    local ok,err=pcall(target.setFilter,target,filter or "linear",filter or "linear")
    if not ok then target:release();error(err,0) end
    return target
end

function T.erase(x,y,w,h)
    G.origin()
    G.setShader()
    G.setColor(0,0,0,0)
    G.setBlendMode("replace","premultiplied")
    G.rectangle("fill",x,y,w,h)
end

function T.fit(previous,w,h,filter)
    if previous and previous:getWidth()==w and previous:getHeight()==h then return previous end
    local fresh=make(w,h,filter)
    if previous then previous:release() end
    return fresh
end

local function allocate(set,w,h,targets)
    for _,q in ipairs(targets) do
        local key,scale,filter,format,readable=unpack(q)
        scale=scale or 1
        set[key]=make(math.ceil(w/scale),math.ceil(h/scale),filter,format,readable)
    end
end
function T.release(set)
    if set then for _,resource in pairs(set) do resource:release() end end
end
function T.group(previous,w,h,targets)
    if previous and previous.view:getWidth()==w and previous.view:getHeight()==h then return previous end
    local fresh={}
    local ok,err=pcall(allocate,fresh,w,h,targets)
    if not ok then T.release(fresh); error(err,0) end
    T.release(previous)
    return fresh
end
return T
