-- A battle takes over render.compose, so the host skips its normal present
-- passes. Let Papermon see the arena and the actors before the cards cover
-- them. A disabled shader or an older Papermon draws straight to the target.
local mod=...
local G=love.graphics

local function draw(ctx,paint,...)
    local papermon=mod.find and mod.find("papermon")
    local cathode=papermon and papermon.exports and papermon.exports.cathode
    local canvas=cathode and cathode.api==1 and cathode.begin(ctx)
    if not canvas then return paint(ctx,nil,nil,...) end

    local target=G.getCanvas()
    G.setCanvas(canvas)
    local overlay=paint(ctx,cathode,canvas,...)
    if target then G.setCanvas(target) else G.setCanvas() end
    G.origin()
    G.setScissor()
    G.setShader()
    G.setColor(1,1,1,1)
    G.setBlendMode("replace","premultiplied")
    local output=cathode.present(canvas,ctx,overlay)
    G.draw(output,0,0)
    -- A failed pass returns its input. Restore the cards on top as well.
    if overlay and output==canvas then
        G.setBlendMode("alpha","premultiplied")
        G.draw(overlay,0,0)
    end
end

return function(ctx,paint,...)
    G.push("all")
    local ok,err=pcall(draw,ctx,paint,...)
    G.pop()
    if not ok then error(err,0) end
    return true
end
