-- Run from the repository root with luajit tests/battleview.lua.
-- Other mods draw a battle in the field through exports.battle. The view
-- keeps the field's own size, takes the caller's camera, and never touches
-- the host's frame.
local depth,owner,pushed=true,"papermon:hd",0
local graphics={isActive=function() return true end,
    getCanvasFormats=function() return {depth24=depth} end,
    push=function(mode) assert(mode=="all") pushed=pushed+1 end,
    pop=function() pushed=pushed-1 end}
local Pipelines={worldPipeline=function() return owner end}
local printed={}
local env=setmetatable({love={graphics=graphics},
    require=function(name) return name=="src.render.Pipelines" and Pipelines or {} end,
    print=function(text) printed[#printed+1]=text end},{__index=_G})
local definition
local mod={exports={},hooks={wrap=function() end},content={render_pipelines={register=function(_,_,def)
    definition=def
end}}}
function mod.read(_,name)
    if name=="fieldfx.lua" then return [[
        return {finish=function(_,image) return image end,orient=function(image) return image end,
            native=function() return "native" end}
    ]] end
    assert(name=="renderer.lua","unexpected module: "..name)
    return [[
        return {render=function(ctx)
            BATTLE_VIEWS[#BATTLE_VIEWS+1]=ctx
            if ctx.battle then ctx.battle.depth="field depth" end
            if BATTLE_FAIL then error("broken view",0) end
            return ctx.battle and "battle" or "field"
        end,project=function(x,y,lift) return x*2,y*2,lift end}
    ]]
end
BATTLE_VIEWS={}
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)
local api=mod.exports.battle
assert(type(api)=="table" and api.api==1 and api.tilt==true and api.turn==true,"no battle export")

-- Nothing to show before the field has drawn once.
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==0,"drew a battle without a field")
assert(api.project(1,2)==nil,"projected without a view")
assert(api.depth()==nil,"depth without a view")

local game={}
local host={generation=3,game=game,level=1,width=1280,height=720,vw=240,vh=160,
    cam={x=5,y=6},worldCanvas={},claimed=true,transition=false}
assert(definition.drawWorld(host)=="field" and BATTLE_VIEWS[1]==host)

-- Another field pipeline is on, or Papermon is switched off.
owner=nil
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==1,"drew while not the field")
owner="papermon:hd"

-- The view is our own context: the field's size and lens, the caller's
-- spot (a cell's feet), and none of the host's frame or overlay.
assert(api.draw(10,20)=="battle" and pushed==0,"graphics state leaked")
local texture,scale=api.depth()
assert(texture=="field depth" and scale==.018,"wrong battle depth or clip scale")
local view=BATTLE_VIEWS[2]
assert(view~=host and view.game==game and view.level==1,"wrong view")
assert(view.width==1280 and view.height==720 and view.vw==240 and view.vh==160,"wrong view size")
assert(view.battle.x==10.5 and view.battle.z==20.78 and view.battle.tall==nil,"wrong spot")
assert(view.battle.pitch==nil and view.battle.fov==nil and view.battle.yaw==nil,"the field's own camera")
assert(view.worldCanvas==nil and view.claimed==nil and view.transition==nil,"host frame in a battle view")
assert(view.cam.x==0 and view.cam.y==0 and host.cam.x==5,"host camera changed")
api.draw(3,4,8)
assert(BATTLE_VIEWS[3].battle.tall==8,"taller view")
api.draw(3,4,-1)
assert(BATTLE_VIEWS[4].battle.tall==nil,"a bad height is the field's")
assert(api.draw("3",4)==nil and api.draw(3)==nil and #BATTLE_VIEWS==4,"bad cells drew")
-- The caller's camera: a pitch, a lens and a turn, in radians.
api.draw(3,4,8,.6,.5,-.2)
local spot=BATTLE_VIEWS[5].battle
assert(spot.tall==8 and spot.pitch==.6 and spot.fov==.5 and spot.yaw==-.2,"the caller's camera")
api.draw(3,4,8,"low",-1,{})
spot=BATTLE_VIEWS[6].battle
assert(spot.pitch==nil and spot.fov==nil and spot.yaw==nil,"a bad camera is the field's")
assert(#BATTLE_VIEWS==6,"views drawn")
local u,v,size=api.project(3,4,.5)
assert(u==6 and v==8 and size==.5,"project goes to the renderer")

-- No depth buffer: no view.
depth=false
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==6,"drew without depth")
assert(api.project(3,4)==nil,"reused a battle camera after losing depth")
assert(api.depth()==nil,"kept depth after a declined view")
depth=true

-- The Original and HGSS views have no battle camera.
host.level=2
definition.drawWorld(host)
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==7,"drew in the Original view")
host.level=1
definition.drawWorld(host)
assert(#BATTLE_VIEWS==8)

-- A failing view returns nothing, logs once and restores the graphics state.
assert(api.draw(10,20)=="battle" and api.project(10,20)==20,"no projection after depth recovered")
BATTLE_FAIL=true
assert(api.draw(10,20)==nil and api.draw(10,20)==nil and pushed==0,"failure leaked")
assert(api.project(10,20)==nil,"reused a battle camera after a draw error")
assert(api.depth()==nil,"kept depth after a draw error")
assert(#printed==1 and printed[1]:find("broken view",1,true),"failure not logged once")
BATTLE_FAIL=nil

-- Invalidation forgets the field until it draws again.
assert(api.draw(10,20)=="battle" and api.project(10,20)==20,"no projection after a draw error cleared")
definition.invalidate()
assert(api.depth()==nil,"kept depth after invalidation")
assert(api.project(10,20)==nil,"reused a battle camera after invalidation")
assert(api.draw(10,20)==nil,"drew after invalidation")
definition.drawWorld(host)
assert(api.project(10,20)==nil,"projected before a new battle view")
assert(api.draw(10,20)=="battle","no view after the field returned")
definition.drawWorld(host)
assert(api.depth()==nil,"kept depth after a field frame")
print("battleview ok")
