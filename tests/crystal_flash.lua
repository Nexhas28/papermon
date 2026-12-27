local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Grid,Caves=import("crystal_grid"),import("crystal_caves")
local dark={
    "DARK_CAVE_BLACKTHORN_ENTRANCE","DARK_CAVE_VIOLET_ENTRANCE","ROCK_TUNNEL_1F","ROCK_TUNNEL_B1F",
    "WHIRL_ISLAND_LUGIA_CHAMBER","WHIRL_ISLAND_B1F","WHIRL_ISLAND_B2F","WHIRL_ISLAND_CAVE",
    "WHIRL_ISLAND_NW","WHIRL_ISLAND_NE","WHIRL_ISLAND_SW","WHIRL_ISLAND_SE","SILVER_CAVE_ROOM_1",
}
local ordinary={"MOUNT_MORTAR_1F_INSIDE","MOUNT_MORTAR_1F_OUTSIDE","MOUNT_MORTAR_2F_INSIDE","MOUNT_MORTAR_B1F"}
local ts={blocks={{},{12,13,22,22,28,29,22,22,22,22,22,22,22,22,22,22}},collision={{},{7,0,0,0}}}
local world={maps={},tilesets={TILESET_DARK_CAVE=ts}}
local function check(id,pinned)
    local def={id=id,width=1,height=1,blocks={1},warps={},tileset="TILESET_DARK_CAVE",tilesetId=30,
        environment="CAVE",palette=pinned and "PALETTE_DARK" or "PALETTE_NITE"}
    world.maps[id]=def
    local prev
    for _,flash in ipairs({false,true,false}) do
        local black=pinned and not flash
        world.flashUsed,world.daytime=flash,black and "DARK" or "NITE"
        local image={getDimensions=function() return 32,32 end}
        local g=Grid.new(world,id,image)
        assert(g.dark==black and g.flashUsed==flash and g.daytime==world.daytime,id)
        local scene=Caves.build(g,{})
        assert(scene.edge==(black and "dark" or "cave") and #scene.front.indices>0)
        for _,name in ipairs({"base","front"}) do
            local mesh=scene[name]
            assert(mesh.texture==image)
            for i,v in ipairs(mesh.vertices) do
                assert(v[9]>=0 and v[10]==v[11] and v[10]==v[12] and v[10]<=1)
                if prev then
                    for j=1,5 do assert(prev[name].vertices[i][j]==v[j]) end
                end
            end
        end
        assert(world.flashUsed==flash and world.maps[id]==def)
        prev=scene
    end
end
assert(#dark==13 and #ordinary==4)
for _,id in ipairs(dark) do check(id,true) end
for _,id in ipairs(ordinary) do check(id,false) end
print("Crystal Flash passed on 13 pinned DARK and 4 ordinary DARK_CAVE headers")
