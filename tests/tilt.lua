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
assert(loadfile("mods/papermon/main.lua"))({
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
local function submenu(count)
    local members
    local main=Rows.group(Rows.build(ctx,skip),function(title,rows)
        assert(title=="PAPERMON")
        members=rows
    end)
    for _,row in ipairs(main) do
        assert(row.id~="pipeline:papermon:hd" and not row.id:match("^papermon_battles:"))
    end
    local group=find(main,"group.papermon")
    group.activate(ctx)
    assert(#members==count)
    return members
end
local schema
assert(loadfile("mods/papermon_battles/main.lua"))({
    hooks=Runtime.hooks,options={define=function(_,rows) schema=rows end},
})
ctx.game.mods={modOptions={},optionSchemas={papermon_battles=schema}}
submenu(1)
active=true
local members=submenu(3)
local sizes=find(members,"papermon_battles:pokedex_sizes")
local scenes=find(members,"papermon_battles:battle_scenes")
assert(sizes.value(ctx)=="ON" and sizes.step(ctx,1))
assert(options.modOptions.papermon_battles.pokedex_sizes==false)
assert(find(submenu(3),"papermon_battles:pokedex_sizes").value(ctx)=="OFF")
assert(scenes.value(ctx)=="ON" and scenes.step(ctx,-1) and scenes.value(ctx)=="OFF")
assert(sizes.step(ctx,1) and sizes.value(ctx)=="ON" and scenes.value(ctx)=="OFF")
local view=find(members,"pipeline:papermon:hd")
assert(view.value(ctx)=="3D")
assert(find(extras,"tilt").step(ctx,1))
Pipelines.applyOptions(options)
assert(view.value(ctx)=="OFF" and Tilt.level>0)
assert(view.step(ctx,1))
assert(options.tilt==0 and Tilt.level==0)
Pipelines.applyOptions(options)
assert(view.value(ctx)=="3D")
assert(view.step(ctx,-1) and view.value(ctx)=="OFF")
print((game=="leafgreen" and "LeafGreen" or "FireRed").." Tilt recovery passed")
