-- Headless integration test: luajit tests/tilt.lua /path/to/gen1recomp
package.path=assert(arg[1],"expected Gen1Recomp root").."/?.lua;"..package.path
local game=arg[2] or "firered"
local Runtime=require("src.mods.Runtime")
local Pipelines=require("src.render.Pipelines")
local Tilt=require("src.render.Tilt")
local Rows=require("src.ui.game3.option_rows")
local data={render_pipelines={}}
require("src.mods.Schemas").bindGen3(data,game)
Runtime.hooks=require("src.mods.Hooks").new()
local registry={}
function registry:register(id,def) data.render_pipelines[id]=def end
local active=false
local fieldSchema
local events=require("src.mods.Events").new()
assert(loadfile("mods/papermon/main.lua"))({
    events=events,options={define=function(_,rows) fieldSchema=rows end},
    find=function(id) return active and id=="papermon_battles" end,
    generation=3,hooks=Runtime.hooks,content={render_pipelines=registry},
})
Pipelines.install(data)
local options={tilt=0}
local ctx={options=options,game={options=options}}
Pipelines.applyOptions(options)
local function find(rows,id)
    local found
    for _,row in ipairs(rows) do
        if row.id==id then
            assert(not found,"duplicate "..id)
            found=row
        end
    end
    return assert(found,"missing "..id)
end
local extras
-- Skip cartridge labels so the test needs no ROM.
local skip={textSpeed=true,battleScene=true,battleStyle=true,sound=true,buttonMode=true,frameType=true}
local top=Rows.group(Rows.build(ctx,skip),function(_,members) extras=members end)
find(top,"group.extras").activate(ctx)
local cathodeId="pipeline:papermon:cathode"
local function submenu(count)
    local members
    local main=Rows.group(Rows.build(ctx,skip),function(title,rows)
        assert(title=="PAPERMON")
        members=rows
    end)
    for _,row in ipairs(main) do
        assert(not row.id:match("^pipeline:papermon:") and not row.id:match("^papermon[_:]"))
    end
    local group=find(main,"group.papermon")
    group.activate(ctx)
    assert(#members==count and members[1].id=="pipeline:papermon:hd" and members[2].id==cathodeId)
    return members
end
-- Cathode is a separate presentation pass. Its own saved level survives
-- switching worlds, enabling Tilt and reopening the options menu.
local cathode=find(submenu(2),cathodeId)
assert(cathode.label=="CATHODE" and cathode.value(ctx)=="OFF")
assert(cathode.step(ctx,1) and options.pipelines["papermon:cathode"]==1)
Pipelines.reset()
Pipelines.applyOptions(options)
assert(find(submenu(2),cathodeId).value(ctx)=="ON" and Pipelines.level("papermon:hd")==1)
local schema
local function read(_,name)
    local file=assert(io.open("mods/papermon_battles/"..name,"rb"))
    local source=file:read("*a")
    file:close()
    return source
end
-- The engine's own pack reader, with the version range from the manifest.
local importer,pack,range=read(nil,"manifest.json"):match(
    '"optional_assets": %[{ "importer": "([^"]+)", "pack": "([^"]+)", "version": "([^"]+)" }%]')
local installed="1.0.0"
local files={read=function(path)
    assert(path=="asset_packs/gen5_bw/battle_sprites/pack.lua",path)
    return installed and require("src.import.LuaWriter").encode({format=1,importer=importer,pack=pack,kind="sprite",
        version=installed,source={name="test",md5=("a"):rep(32),size=1},entries={}})
end}
require("src.core.Platform").detect().os="Linux"
assert(loadfile("mods/papermon_battles/main.lua"))({
    hooks=Runtime.hooks,options={define=function(_,rows) schema=rows end,get=function(_,key)
        return ctx.game.mods.modOptions.papermon_battles and ctx.game.mods.modOptions.papermon_battles[key]
    end},read=read,
    packs=require("src.mods.AssetPacks").new({optional_assets={{importer=importer,pack=pack,version=range,required=false}}},files),
})
ctx.game.mods={events=events,modOptions={},optionSchemas={papermon=fieldSchema,papermon_battles=schema}}
local grassId="papermon:standing_grass"
-- Load the real schema with a simulated active graphics context, without
-- registering a second set of game hooks or changing the headless runtime.
local function deviceSchema(renderer,instancing,generation)
    local graphics={
        isActive=function() return true end,getCanvasFormats=function() return {depth24=true} end,
        getRendererInfo=function() return renderer end,drawInstanced=function() end,
        getSupported=function() return {instancing=instancing} end,
    }
    local main=assert(loadfile("mods/papermon/main.lua"))
    setfenv(main,setmetatable({love={graphics=graphics}},{__index=_G}))
    local result
    main({generation=generation,hooks=require("src.mods.Hooks").new(),
        content={render_pipelines={register=function() end}},
        options={define=function(_,rows) result=rows end}})
    return result
end
assert(not deviceSchema("OpenGL ES",false,3))
assert(not deviceSchema("OpenGL ES",true,2))
assert(deviceSchema("OpenGL",true,3)[1].default==true)
ctx.game.mods.optionSchemas.papermon=deviceSchema("OpenGL ES",true,3)
local mobile=find(submenu(3),grassId)
assert(mobile.value(ctx)=="OFF" and not options.modOptions)
assert(mobile.step(ctx,1) and options.modOptions.papermon.standing_grass==true)
assert(find(submenu(3),grassId).value(ctx)=="ON")
assert(mobile.step(ctx,-1) and options.modOptions.papermon.standing_grass==false)
ctx.game.mods.optionSchemas.papermon=fieldSchema
ctx.game.mods.modOptions,options.modOptions={},nil
local grass=find(submenu(3),grassId)
assert(grass.label=="STANDING GRASS" and grass.value(ctx)=="ON" and not options.modOptions)
local previous=Runtime.safeMode
Runtime.safeMode=true
assert(not grass.step(ctx,1) and not options.modOptions and grass.value(ctx)=="ON")
Runtime.safeMode=previous
assert(grass.step(ctx,1) and options.modOptions.papermon.standing_grass==false)
assert(find(submenu(3),grassId).value(ctx)=="OFF")
active=true
local members=submenu(6)
assert(members[3].id==grassId and members[3].value(ctx)=="OFF")
assert(members[3].step(ctx,-1) and grass.value(ctx)=="ON" and options.modOptions.papermon.standing_grass)
local sizes=find(members,"papermon_battles:pokedex_sizes")
local scenes=find(members,"papermon_battles:battle_scenes")
assert(sizes.value(ctx)=="ON" and sizes.step(ctx,1))
assert(options.modOptions.papermon_battles.pokedex_sizes==false)
assert(find(submenu(6),"papermon_battles:pokedex_sizes").value(ctx)=="OFF")
assert(scenes.value(ctx)=="ON" and scenes.step(ctx,-1) and scenes.value(ctx)=="OFF")
assert(sizes.step(ctx,1) and sizes.value(ctx)=="ON" and scenes.value(ctx)=="OFF")
assert(scenes.step(ctx,1) and scenes.value(ctx)=="ON")
for _,version in ipairs({false,"0.9.0"}) do
    installed=version
    local rows=submenu(7)
    local blocked=find(rows,"papermon_battles:battle_scenes")
    assert(blocked.value(ctx)=="NEEDS IMPORT" and blocked.step(ctx,1) and blocked.value(ctx)=="OFF")
    assert(blocked.step(ctx,1))
    local hint=find(rows,"papermon_battles:use_original")
    local menu=require("src.ui.game3.option_menu")
    menu._pages={{rows=rows,index=6}}
    assert(hint.step(ctx,1) and blocked.value(ctx)=="ON" and #rows==6 and menu._pages[1].index==5)
    assert(rows[5].id=="papermon_battles:battle_sprites" and rows[5].step(ctx,1) and #rows==7 and rows[6].step(ctx,1))
    menu._pages=nil
    assert(options.modOptions.papermon_battles.battle_sprites=="original")
    local sprites=find(submenu(6),"papermon_battles:battle_sprites")
    assert(sprites.value(ctx)=="ORIGINAL" and sprites.step(ctx,-1) and sprites.value(ctx)=="ANIMATED")
    assert(options.modOptions.papermon_battles.battle_sprites=="animated")
end
installed="1.1.0"
assert(find(submenu(6),"papermon_battles:battle_scenes").value(ctx)=="ON")
assert(scenes.step(ctx,1))
local view=find(members,"pipeline:papermon:hd")
assert(view.value(ctx)=="3D")
assert(find(extras,"tilt").step(ctx,1))
Pipelines.applyOptions(options)
assert(view.value(ctx)=="OFF" and Tilt.level>0 and cathode.value(ctx)=="ON")
assert(cathode.step(ctx,-1) and options.pipelines["papermon:cathode"]==0 and Tilt.level>0)
assert(view.step(ctx,1))
assert(options.tilt==0 and Tilt.level==0)
Pipelines.applyOptions(options)
assert(view.value(ctx)=="3D" and cathode.value(ctx)=="OFF")
assert(view.step(ctx,-1) and view.value(ctx)=="OFF")
print((game=="leafgreen" and "LeafGreen" or "FireRed").." Tilt recovery passed")
