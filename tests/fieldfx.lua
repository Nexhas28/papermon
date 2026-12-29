-- Guard paths of the host's field-only effects on the 3D image. The main
-- overlay, wipe, mosaic and mirror cases live in battle.lua and scenery.lua.
local calls={}
local function record(name)
    return function(...) calls[#calls+1]={name,...} end
end
local graphics=setmetatable({},{__index=function(t,k)
    local f=record(k);t[k]=f;return f
end})
local target
function graphics.setCanvas(t) target=t;calls[#calls+1]={"setCanvas",t} end
function graphics.getCanvas() return target end
love={graphics=graphics}

local host={barnDoorWipeActive=function() return false end,W=240,H=160}
for _,name in ipairs({"core.game3.battle_transition","ui.game3.fade","core.game3.field_view",
    "core.game3.field_effects","core.game3.display","core.game3.weather","core.game3.field_weather",
    "render.Pipelines","mods.Runtime"}) do
    package.loaded["src."..name]=host
end
local erased,released,fitted={},nil,{}
local targets={erase=function(...) erased[#erased+1]={...} end,
    fit=function(previous,w,h) local c=previous or {w=w,h=h};fitted[#fitted+1]=c;return c end,
    group=function(previous) return previous or {view={},depth={}} end,
    release=function(t) released=t end}
local fx=assert(loadfile("tools/papermon_modules.lua"))({targets=targets})("fieldfx")
local function count(name)
    local n=0
    for _,c in ipairs(calls) do if c[1]==name then n=n+1 end end
    return n
end

local scene,ui={},{}
local ctx={transition=false,width=960,height=640,vw=240,vh=160,uiCanvas=ui,worldCanvas={},cam={x=0,y=0}}
-- An ordinary frame passes straight through without touching GPU state.
assert(fx.finish(ctx,scene)==scene and #calls==0,"idle frame changed graphics state")
-- A transition flag left over after the effect ends draws nothing.
ctx.transition=true
function host.isActive() return false end
function host.drawWorld() error("drew a finished transition") end
assert(fx.finish(ctx,scene)==scene and #fitted==0,"allocated for a finished transition")
ctx.transition=false

-- Prepare only touches a claimed field on hosts without the flag.
calls={}
fx.prepare({claimed=false})
assert(#calls==0,"cleared an unclaimed field")

-- The UI strips are erased only for the wipe finished this frame, on its
-- own canvas, and only where the doors actually are.
local wiping=true
function host.barnDoorWipeActive() return wiping end
function host.drawWorldWipe() end
host._wipe={lhs=40,rhs=200}
local function wipeUI(canvas)
    fx.finish(ctx,scene)
    target=canvas
    fx.finishUI()
end
wipeUI({})
assert(#erased==0,"erased another canvas")
host._wipe={lhs=0,rhs=240}
wipeUI(ui)
assert(#erased==0,"erased with the doors fully open")
host._wipe={lhs=40,rhs=240}
wipeUI(ui)
assert(#erased==1 and erased[1][1]==0 and erased[1][3]==40,"wrong left strip")
host._wipe={lhs=0,rhs=200}
wipeUI(ui)
assert(#erased==2 and erased[2][1]==200 and erased[2][3]==40,"wrong right strip")
-- A wipe that ended without its UI pass cannot leak into a later frame.
host._wipe={lhs=40,rhs=200}
fx.finish(ctx,scene)
wiping=false
fx.finish(ctx,scene)
target=ui
fx.finishUI()
assert(#erased==2,"stale wipe erased the UI")

-- The native fallback starts from opaque black and fills the output.
calls={}
local drawn
function host.draw(game,vw,vh,opts) drawn={game,vw,vh,opts,target} end
ctx.game="game"
local out=fx.native(ctx)
assert(drawn[1]=="game" and drawn[2]==240 and drawn[3]==160 and not drawn[4],"wrong native view")
assert(drawn[5]==ctx.worldCanvas,"native field drawn off the world canvas")
assert(out.w==960 and out.h==640 and target==out,"wrong fallback canvas")
for _,c in ipairs(calls) do
    if c[1]=="clear" then assert(c[5]==1,"see-through fallback") end
    if c[1]=="draw" then assert(c[2]==ctx.worldCanvas and c[6]==4 and c[7]==4,"fallback not scaled to output") end
end
assert(count("clear")==1 and count("draw")==1,"wrong fallback passes")
assert(fx.native(ctx)==out,"fallback canvas reallocated")

-- Display changes retire every canvas this module owns.
package.loaded["src.render.Renderer"]={mirrorsWorldOverride=function() return true end}
local mirrored=fx.orient({getDimensions=function() return 960,640 end})
local bg=fx.background({getDimensions=function() return 960,640 end})
local freed={}
fx.disposeField(function(...)
    for i=1,select("#",...) do local v=select(i,...);if v then freed[v]=true end end
end)
assert(freed[out] and freed[mirrored],"leaked a canvas")
assert(released and released.view==bg,"leaked the mosaic backdrop")

-- Consecutive mosaic pulses reuse uniform and target tables with exact values.
do
    local sent,bound={},nil
    local shader={send=function(_,k,v) sent[k]=type(v)=="table" and {v[1],v[2]} or v end}
    local draw=graphics.draw
    graphics.draw=function() bound={target[1],target.depthstencil} end
    local v1,d1,v2,d2={},{},{},{}
    fx.mosaic({vw=249,vh=394},2,shader,{},v1,d1)
    assert(sent.gameSize[1]==249 and sent.gameSize[2]==394 and sent.blockSize==3)
    assert(sent.origin[1]==4%3 and sent.origin[2]==117%3 and bound[1]==v1 and bound[2]==d1)
    fx.mosaic({vw=260,vh=180},4,shader,{},v2,d2)
    assert(sent.gameSize[1]==260 and sent.gameSize[2]==180 and sent.blockSize==5)
    assert(sent.origin[1]==10%5 and sent.origin[2]==10%5 and bound[1]==v2 and bound[2]==d2)
    assert(target[1]==nil and target.depthstencil==nil,"mosaic target retained canvases after draw")
    graphics.draw=draw
end
