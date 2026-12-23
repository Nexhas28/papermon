-- Run from the repository root with luajit tests/battleview.lua.
-- Other mods draw a battle in the field through exports.battle. The view
-- keeps the field's own size and lens, and never touches the host's frame.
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
        return {finish=function(_,image) return image end,orient=function(image) return image end}
    ]] end
    assert(name=="renderer.lua","unexpected module: "..name)
    return [[
        return {render=function(ctx)
            BATTLE_VIEWS[#BATTLE_VIEWS+1]=ctx
            if BATTLE_FAIL then error("broken view",0) end
            return ctx.battle and "battle" or "field"
        end,project=function(x,y,lift) return x*2,y*2,lift end}
    ]]
end
BATTLE_VIEWS={}
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)
local api=mod.exports.battle
assert(type(api)=="table" and api.api==1,"no battle export")

-- Nothing to show before the field has drawn once.
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==0,"drew a battle without a field")
assert(api.project(1,2)==nil,"projected without a view")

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
local view=BATTLE_VIEWS[2]
assert(view~=host and view.game==game and view.level==1,"wrong view")
assert(view.width==1280 and view.height==720 and view.vw==240 and view.vh==160,"wrong view size")
assert(view.battle.x==10.5 and view.battle.z==20.78 and view.battle.tall==nil,"wrong spot")
assert(view.worldCanvas==nil and view.claimed==nil and view.transition==nil,"host frame in a battle view")
assert(view.cam.x==0 and view.cam.y==0 and host.cam.x==5,"host camera changed")
api.draw(3,4,8)
assert(BATTLE_VIEWS[3].battle.tall==8,"taller view")
api.draw(3,4,-1)
assert(BATTLE_VIEWS[4].battle.tall==nil,"a bad height is the field's")
assert(api.draw("3",4)==nil and api.draw(3)==nil and #BATTLE_VIEWS==4,"bad cells drew")
local u,v,size=api.project(3,4,.5)
assert(u==6 and v==8 and size==.5,"project goes to the renderer")

-- No depth buffer: no view.
depth=false
assert(api.draw(10,20)==nil and #BATTLE_VIEWS==4,"drew without depth")
depth=true

-- A failing view returns nothing, logs once and restores the graphics state.
BATTLE_FAIL=true
assert(api.draw(10,20)==nil and api.draw(10,20)==nil and pushed==0,"failure leaked")
assert(#printed==1 and printed[1]:find("broken view",1,true),"failure not logged once")
BATTLE_FAIL=nil

-- Invalidation forgets the field until it draws again.
definition.invalidate()
assert(api.draw(10,20)==nil,"drew after invalidation")
definition.drawWorld(host)
assert(api.draw(10,20)=="battle","no view after the field returned")
print("battleview ok")
