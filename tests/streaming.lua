-- Terrain streaming across map boundaries, driving the real grid builder and
-- scheduler against a fake host. Run from the repository root with
-- luajit tests/streaming.lua.
local function noop() end

-- Each call returns an independent host. Canvas allocation costs 10 ms, so it
-- uses up the first build slice by itself.
local function newHost()
    local h={time=0,builds=0,allocating=nil}
    h.world={current="TOWN",world={}}
    function h.world.worldMidAt() return 0 end
    h.tiles={_pairs={}}
    function h.tiles.get(pair)
        h.tiles._pairs[pair]=h.tiles._pairs[pair] or {image={}}
        return h.tiles._pairs[pair]
    end
    function h.tiles.slotFor() return nil end
    local host={
        ["src.core.game3.map"]=h.world,
        ["src.core.game3.tileset_native"]=h.tiles,
        ["src.core.game3.asset_stream"]={},
        ["src.core.game3.scripting.interaction_scripts"]={behaviors={}},
    }
    local love={
        timer={getTime=function() return h.time end},
        graphics={
            newCanvas=function()
                h.builds,h.time=h.builds+1,h.time+.010
                if h.allocating then h.allocating() end
                return {setFilter=noop,release=noop,getDimensions=function() return 64,64 end}
            end,
            setCanvas=noop,clear=noop,setBlendMode=noop,
            getCanvasFormats=function() return {} end,
        },
    }
    local loaded={}
    local function module(name)
        if loaded[name] then return loaded[name] end
        if name=="grid" or name=="scenery" then
            local chunk=assert(loadfile("mods/papermon/"..name..".lua"))
            setfenv(chunk,setmetatable({love=love,require=function(n) return assert(host[n],n) end},{__index=_G}))
            loaded[name]=chunk({},module)
        else
            loaded[name]=setmetatable({
                new=function()
                    return {indices={},vertices={},recycle=noop,reverse=noop,
                        upload=function() return {setTexture=noop,release=noop} end}
                end,
                view=function() return 20,8 end,
                spans=function() return {} end,
                room=function() return false end,
                smallRoom=function() return false end,
            },{__index=function() return noop end})
        end
        return loaded[name]
    end
    h.grid,h.scenery=module("grid"),module("scenery")
    return h
end

local function layout(width,height,pair)
    return {width=width,height=height,pair=pair,_revision=1,
        midAt=function() return 0 end,collAt=function() return 0 end,
        elevAt=function() return 0 end}
end
local function map(mapType,width,height,pair)
    return {mapType=mapType,pair=pair,midLayout=layout(width,height,pair)}
end

-- Vermilion at survey zoom: the town and its neighbours need five tile sheets,
-- but the host only keeps four it has not been asked to pin. Reloading one for
-- the next patch used to retire the visible patch and rebuild it at once.
do
    local h=newHost()
    local pins={}
    h.world.pinnedPairs=pins
    local town=map(2,48,40,"town")
    h.world.world={
        {def=map(3,48,20,"north"),ox=0,oy=-20},
        {def=map(3,48,20,"south"),ox=0,oy=40},
        {def=map(3,20,40,"west"),ox=-20,oy=0},
        {def=map(3,20,40,"east"),ox=48,oy=0},
    }
    local used,clock={},0
    local function trim()
        local idle={}
        for pair in pairs(h.tiles._pairs) do
            if not pins[pair] or h.time-pins[pair]>.5 then idle[#idle+1]=pair end
        end
        table.sort(idle,function(a,b) return (used[a] or 0)<(used[b] or 0) end)
        for i=1,#idle-4 do
            h.tiles._pairs[idle[i]].image=nil
            h.tiles._pairs[idle[i]]=nil
        end
    end
    local get=h.tiles.get
    function h.tiles.get(pair)
        clock=clock+1
        used[pair]=clock
        return get(pair)
    end
    -- Ride in from the south gate at one tile every 16 draws, cross the town
    -- and ride back. Every build allocates one canvas.
    local z,last,swaps=38,nil,0
    local function draw()
        h.time=h.time+1/60
        trim()
        local g,mesh=h.scenery.acquire(town,24,z,60,33.75,false,nil,nil,1)
        assert(g and mesh and g.painted and not g.released,"lost the town at row "..z)
        if g~=last then last,swaps=g,swaps+1 end
    end
    for _=1,120 do draw() end
    for _=1,576 do z=z-1/16;draw() end
    for _=1,576 do z=z+1/16;draw() end
    local needed=0
    for _ in pairs(last.sources) do needed=needed+1 end
    assert(needed==5,"expected five sheets in view, got "..needed)
    assert(swaps>1,"the walk never replaced a patch")
    assert(h.builds<=12,"town terrain rebuilt repeatedly: "..h.builds.." builds")
end

-- A room keeps its sheet pinned just as a streamed field does.
do
    local h=newHost()
    local pins={}
    h.world.pinnedPairs=pins
    local shop=map(8,8,6,"shop")
    assert(h.scenery.acquire(shop,4,3,15,11))
    assert(pins.shop==h.time,"room sheet was left unpinned")
    pins.shop=nil
    h.time=h.time+1
    assert(h.scenery.acquire(shop,4,3,15,11))
    assert(pins.shop==h.time,"cached room let its pin expire")
end

-- A grid records the map origins before allocating its canvas, the first step
-- that can use up a build slice. A connection list the host replaces during
-- that step belongs to a later build.
do
    local h=newHost()
    local route,near=layout(20,20,"p"),map(3,20,20,"p")
    local world={{def=near,ox=20,oy=0}}
    h.world.world=world
    h.allocating=function() h.world.world={} end
    local g=h.grid.new({mapType=3,pair="p",midLayout=route},10,10,14,14)
    assert(g.world==world and g.connections[near.midLayout]==1
        and g.offsets[near.midLayout]==h.grid.key(20,0),"map origins captured after the canvas")
end

-- The renderer hands the game speed to the scheduler. Without it, 4x travel
-- never starts the wider streaming window.
do
    local function stub(t) return setmetatable(t or {},{__index=function() return noop end}) end
    local seen
    local parts={
        scenery={acquire=function(...) seen=select("#",...)>=9 and select(9,...) end},
        camera={compact=function() return true end,fieldSize=function() return 64,64 end,
            frame=function() return 5,5,16,12 end,officeDepth=noop},
        targets={group=function() return {} end},
        grid={canonical=function(pair) return pair end,coastal=function() return false end},
        fieldfx={prepare=noop,mosaicLevel=function() return 0 end},
    }
    local def=map(1,40,40,"p")
    local host={
        ["src.core.game3.runtime"]={getSession=function() return {map="TOWN"} end},
        ["src.core.game3.player"]={px=80,py=80},
        ["src.core.game3.field_effects"]={bgFlashAlpha=function() return 0 end},
        ["src.core.game3.doors"]={getActiveAnim=noop},
    }
    local love={timer={getTime=function() return 0 end},graphics=stub({
        getRendererInfo=function() return "OpenGL","4.1","test","test" end,
        getSupported=function() return {glsl3=true} end,
        getCanvasFormats=function() return {} end,
        newShader=function() return stub() end,
        newCanvas=function() return stub() end,
    })}
    local env=setmetatable({love=love,require=function(name) return host[name] or stub() end},{__index=_G})
    local chunk=setfenv(assert(loadfile("mods/papermon/renderer.lua")),env)
    local render=chunk({read=function() return "" end},function(name) return parts[name] or stub() end).render
    for _,speed in ipairs({1,4}) do
        seen=nil
        render({width=640,height=480,level=1,game={_frameSpeed=speed,data={maps={TOWN=def}}}})
        assert(seen==speed,"renderer dropped the "..speed.."x game speed")
    end
end

print("Verified terrain streaming, sheet pinning and map origins")
