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
                h.builds,h.time=h.builds+1,h.time+(h.canvasCost or .010)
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
    h.grid,h.scenery,h.terrain=module("grid"),module("scenery"),module("terrain")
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

-- Slide a five-column patch one tile, across a connection and along its
-- decorative border. Only the new column needs to read the layouts.
do
    local h=newHost()
    local town,road=map(2,6,6,"town"),map(3,6,6,"road")
    local entry={id="ROAD",def=road,ox=6,oy=0}
    h.world.world={entry}
    local reads=0
    local function midAt(l,x,z)
        reads=reads+1
        return (l==road.midLayout and 100 or 0)+x+z*6+l._revision
    end
    town.midLayout.midAt,road.midLayout.midAt=midAt,midAt
    function town.midLayout.collAt(_,x) return x==4 and 7 or 0 end
    function town.midLayout.elevAt() return 5 end
    local function build(x,previous,expected,preview)
        reads=0
        local g=h.grid.new(town,x,1,2,2,previous and noop,false,nil,false,nil,nil,nil,previous,preview)
        assert(reads==expected,"unexpected terrain sample count "..reads)
        return g
    end
    local first=build(4,nil,25)
    local cell=first:at(4,1)
    cell.object,cell.support,cell.bankEdges={},1,{}
    local nextGrid=build(5,first,5)
    assert(nextGrid.reusedCells==20 and first.reusedCells==0)
    local fresh=build(5,nil,25)
    for k,c in pairs(fresh.cells) do
        local nextCell=nextGrid.cells[k]
        assert(nextCell~=first.cells[k],"shared mutable terrain cell")
        for field,v in pairs(c) do assert(nextCell[field]==v,"wrong terrain sample "..field) end
        for field,v in pairs(nextCell) do assert(c[field]==v,"carried terrain result "..field) end
    end
    assert(nextGrid.high and nextGrid.sources.road and nextGrid:at(6,-1).edgeZ==0)
    nextGrid:stand(4,1,2)
    assert(cell.support==1 and cell.object and cell.bankEdges,"staging damaged active terrain")
    nextGrid:release()
    assert(not first.released and build(5,nextGrid,25).sampled)

    town.midLayout._revision=2
    local edited=build(5,first,25)
    assert(edited:at(4,1).mid~=cell.mid)
    road.midLayout._revision=2
    local connected=build(5,edited,25)
    assert(connected:at(6,1).mid~=edited:at(6,1).mid)
    entry.ox=7
    local shifted=build(5,connected,25)
    assert(shifted:at(6,1).void and shifted:at(7,1).layout==road.midLayout)
    h.tiles._pairs.road={image={}}
    local rebound=build(5,shifted,25)
    assert(rebound.sources.road==h.tiles._pairs.road)
    local preview={id="NEXT",world={}}
    local projected=build(5,rebound,25,preview)
    assert(projected.mapId=="NEXT" and projected.world==preview.world and projected:at(7,1).void)
    assert(h.world.current=="TOWN" and h.world.world[1]==entry,"preview moved the host")
end

-- No worker is available. While scouting a second map the builder
-- must yield before a blocking load, then resume normally on entry.
do
    local h=newHost()
    local town,road=map(2,6,6,"town"),map(3,6,6,"road")
    local preview={id="NEXT",world={{id="ROAD",def=road,ox=6,oy=0}}}
    local function checkpoint(g,force)
        if force then coroutine.yield(g) end
        return true
    end
    local work=coroutine.create(function()
        return h.grid.new(town,5,2,2,2,checkpoint,false,nil,false,nil,nil,nil,nil,preview)
    end)
    local ok,g=coroutine.resume(work)
    assert(ok and g.predicting and not h.tiles._pairs.road and not g.sampled)
    g.predicting=nil
    local done,complete=coroutine.resume(work)
    assert(done and complete==g and g.sampled and g.sources.road==h.tiles._pairs.road)
end

-- The host spends the entering draw on the map change. The following
-- terrain slice should see just the latest quarter-tile camera step.
do
    local h=newHost()
    local maps={TOWN=map(2,24,20,"p"),ROAD=map(3,24,40,"p")}
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(_,id)
        if id=="TOWN" then return {{id="ROAD",def=maps.ROAD,ox=0,oy=-40}} end
        return {{id="TOWN",def=maps.TOWN,ox=0,oy=40}}
    end
    function h.terrain.draw(_,g)
        for _=1,130 do
            h.time=h.time+.001
            if g.checkpoint then g.checkpoint(g) end
        end
    end
    local function draw(z)
        return h.scenery.acquire(maps[h.world.current],11.5,z,32,24,false,maps,nil,1)
    end
    h.world.world=h.world.computeWorld(maps,"TOWN")
    local town=draw(.75)
    local initial=h.builds
    assert(draw(.5)==town and draw(.25)==town and h.builds>initial,"road preview did not start")
    h.world.current,h.world.world="ROAD",h.world.computeWorld(maps,"ROAD")
    local before,builds=h.time,h.builds
    local active,_,view=draw(40)
    assert(active==town and view.dz==-40 and h.time==before,"terrain ran on the entering draw")
    assert(draw(39.75)==town and h.builds==builds,"unfinished preview was replaced")
    -- The 140 ms field cost spread over 4.4 tiles at .25 tiles/draw
    -- takes eight 1 ms chunks. Counting the skipped step takes sixteen.
    local chunks=math.floor((h.time-before)*1000+.5)
    assert(chunks==8,"unexpected terrain work after a crossing: "..chunks.." ms")
    -- A much larger previous town must not inflate the next draw either.
    town.peak=.350
    before=h.time
    assert(draw(39.5)==town and h.time-before<.010,"carried the town's full build cost onto the road")
end

-- A resident road gives a quarter-tile approach enough draws to build
-- the whole town once. Keep that patch to the end of the street.
do
    local h=newHost()
    local maps={ROAD=map(3,40,20,"p"),TOWN=map(2,56,36,"p")}
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(_,id)
        if id=="ROAD" then return {{id="TOWN",def=maps.TOWN,ox=40,oy=-8}} end
        return {{id="ROAD",def=maps.ROAD,ox=-40,oy=8}}
    end
    local function draw(x,z)
        return h.scenery.acquire(maps[h.world.current],x,z,32,24,false,maps,nil,1)
    end
    h.world.current,h.world.world="ROAD",h.world.computeWorld(maps,"ROAD")
    local road=draw(24.5,10)
    assert(road.resident and not road.window)
    local initial=h.builds
    assert(draw(24.75,10)==road and h.builds==initial)
    assert(draw(25,10)==road and h.builds>initial,"missed the extra lead for a whole town")
    for x=25.25,39.75,.25 do assert(draw(x,10)==road) end
    local ready=h.builds
    h.world.current,h.world.world="TOWN",h.world.computeWorld(maps,"TOWN")
    assert(draw(0,18)==road)
    local town=draw(.25,18)
    assert(town.def==maps.TOWN and town.resident and town.window,"preview covered only the entrance")
    for x=.5,55.75,.25 do assert(draw(x,18)==town) end
    assert(h.builds==ready,"rebuilt a street in the prepared town")
    for x=55.5,10,-.25 do assert(draw(x,18)==town) end
    assert(h.builds==ready,"ignored the overlap on a return toward the entrance")
    for x=9.75,6,-.25 do assert(draw(x,18)==town) end
    assert(h.builds>ready,"missed the return trip")
end

-- Leave a resident town westward at normal speed. The old town covers
-- several tiles of the road, so a long build can cross the seam without
-- a burst of work on approach. Odd dimensions must cover both ends.
do
    local h=newHost()
    local maps={TOWN=map(2,48,40,"p"),WEST=map(3,49,25,"p")}
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(_,id)
        if id=="TOWN" then return {{id="WEST",def=maps.WEST,ox=-49,oy=8}} end
        return {{id="TOWN",def=maps.TOWN,ox=49,oy=-8}}
    end
    function h.terrain.draw(_,g)
        if g.def~=maps.WEST then return end
        for _=1,300 do
            h.time=h.time+.001
            g.checkpoint(g)
        end
    end
    local function draw(x)
        local id=h.world.current
        return h.scenery.acquire(maps[id],x,id=="TOWN" and 20 or 12,32,24,false,maps,nil,1)
    end
    h.world.world=h.world.computeWorld(maps,"TOWN")
    for _=1,8 do draw(12.25) end
    local town=draw(12.25)
    assert(town.window and town.resident)
    town.peak=.340
    for x=12,.25,-.25 do
        local before=h.time
        assert(draw(x)==town)
        if x==3.75 then
            assert(h.time>before and h.time-before<.0065,"rushed a covered westward approach")
        end
    end
    local builds=h.builds
    h.world.current,h.world.world="WEST",h.world.computeWorld(maps,"WEST")
    local old,_,view=draw(49)
    assert(old==town and view.dx==-49 and view.dz==8)
    local road
    for x=48.75,0,-.25 do
        local before=h.time
        local g,_,r=draw(x)
        if x==48.75 then
            assert(h.time>before and h.time-before<.0075,"lost the extra coverage at the seam")
        end
        assert(g and not g.released and g.painted)
        if r then assert(g==town and x>=43)
        else
            road=road or g
            assert(g==road and g.def==maps.WEST and math.abs(x-g.cx)<=g.extraX+5)
        end
    end
    assert(road.resident and road.extraX==20 and road.extraZ==8)
    assert(not road:at(-18,-18).distant,"trimmed a visible desktop corner")
    assert(h.builds==builds+1 and town.released,"road restarted instead of finishing the pending field")
end

-- A fast trip down a street with opposing exits can still turn inland.
-- Wait until the player reaches the last 15 tiles to predict the exit.
do
    local h=newHost()
    local maps={WEST=map(3,24,20,"p"),TOWN=map(2,48,32,"p"),EAST=map(3,24,20,"p")}
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(_,id)
        if id=="TOWN" then
            return {{id="WEST",def=maps.WEST,ox=-24,oy=6},{id="EAST",def=maps.EAST,ox=48,oy=6}}
        end
        return {{id="TOWN",def=maps.TOWN,ox=id=="EAST" and -48 or 24,oy=-6}}
    end
    local function draw(x)
        return h.scenery.acquire(maps.TOWN,x,16,32,24,false,maps,nil,4)
    end
    h.world.world=h.world.computeWorld(maps,"TOWN")
    for _=1,6 do draw(24) end
    local town=draw(24)
    assert(town.resident and town.window)
    local before=h.builds
    for x=25,32 do assert(draw(x)==town and h.builds==before,"early preview at gap "..(48-x)) end
    -- Planning a connection can itself consume most of a prediction
    -- slice. Only the time left should be spent on the new geometry.
    h.canvasCost=.001
    local compute=h.world.computeWorld
    function h.world.computeWorld(data,id,hops)
        if id=="EAST" and hops==2 then h.time=h.time+.005 end
        return compute(data,id)
    end
    function h.terrain.draw(_,g)
        for _=1,40 do
            h.time=h.time+.00025
            g.checkpoint(g)
        end
    end
    local began=h.time
    assert(draw(33)==town and h.builds>before,"missed the exit at 15 tiles")
    assert(h.time-began<.0085,"connection planning exceeded the first prediction slice")
end

-- The fast ride north into a town, then west onto a short side road.
-- The incoming grid must reach far enough past the corner to stage a
-- handoff without losing the opposite town edge or enlarging the window.
do
    local h=newHost()
    local maps={SOUTH=map(3,24,40,"p"),TOWN=map(2,48,40,"p"),WEST=map(3,48,24,"p"),
        NORTH=map(3,24,40,"p"),GATE=map(3,16,12,"p")}
    local function link(id,x,z) return {id=id,def=maps[id],ox=x,oy=z} end
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(data,id)
        assert(data==maps)
        if id=="SOUTH" then return {link("TOWN",-12,-40)} end
        if id=="TOWN" then return {link("SOUTH",12,40),link("NORTH",12,-40),link("WEST",-48,10)} end
        assert(id=="WEST")
        return {link("TOWN",48,-10),link("GATE",8,-12)}
    end
    local function enter(id)
        h.world.current,h.world.world=id,h.world.computeWorld(maps,id)
    end
    local function ride(x,z)
        local g,m,r=h.scenery.acquire(maps[h.world.current],x,z,32,24,false,maps,nil,4)
        assert(g and m and g.painted and not g.released)
        if r then x,z=x+r.dx,z+r.dz end
        assert(math.abs(x-g.cx)<7.4+(g.extraX or 0) and math.abs(z-g.cz)<7.4+(g.extraZ or 0))
        return g,r
    end
    enter("SOUTH")
    local road=ride(11.5,10.75)
    for z=9,0,-1 do assert(ride(11.5,z+.75)==road) end
    enter("TOWN")
    local old,view=ride(23.5,39.75)
    assert(old==road and view.dx==-12 and view.dz==-40)
    local town=ride(23.5,38.75)
    assert(road.released and town.def==maps.TOWN and town.resident)
    assert(town.extraX+town.extraZ<=40 and town.cx-town.extraX==-7 and town.cx+town.extraX>=43)
    for z=37,24,-1 do assert(ride(23.5,z+.75)==town) end
    function h.terrain.draw(_,g)
        if g.def~=maps.WEST then return end
        for _=1,600 do
            h.time=h.time+.00025
            g.checkpoint(g)
        end
    end
    local before=h.builds
    assert(ride(22.5,24.75)==town and h.builds>before,"missed the first turn toward the side exit")
    for x=21,0,-1 do
        local began=h.time
        assert(ride(x+.5,24.75)==town)
        if x==9 then assert(h.time>began and h.time-began<.0085,"rushed the covered side exit") end
    end
    local ready=h.builds
    enter("WEST")
    old,view=ride(47.5,14.75)
    assert(old==town and view.dx==-48 and view.dz==10)
    local west=ride(46.5,14.75)
    assert(west.def==maps.WEST and town.released and h.builds==ready,"rebuilt the prepared road at the seam")
    assert(west.window.sx==24 and west.window.sz==12 and west.resident,"kept padding on the wrong exits")
    assert(west.rx==37 and west.rz==41 and west.originX==-60 and west.originZ==-30)
    for x=45,0,-1 do assert(ride(x+.5,14.75)==west) end
    assert(h.builds==ready,"short road unexpectedly slid")
end

-- Trim the entrance on a short northbound road but retain the forward
-- exit. A long road must use the same bounds on the first and later slides.
for _,length in ipairs({40,160}) do
    local h=newHost()
    local maps={TOWN=map(1,24,20,"p"),ROAD=map(3,24,length,"p"),END=map(1,24,20,"p")}
    h.world.WORLD_HOPS=2
    function h.world.computeWorld(_,id)
        if id=="TOWN" then return {{id="ROAD",def=maps.ROAD,ox=0,oy=-length}} end
        assert(id=="ROAD")
        return {{id="TOWN",def=maps.TOWN,ox=0,oy=length},{id="END",def=maps.END,ox=0,oy=-20}}
    end
    local function draw(z)
        return assert(h.scenery.acquire(maps[h.world.current],11.5,z,32,24,false,maps,nil,4))
    end
    h.world.world=h.world.computeWorld(maps,"TOWN")
    for _=1,6 do draw(10.75) end
    for z=9,0,-1 do draw(z+.75) end
    h.world.current,h.world.world="ROAD",h.world.computeWorld(maps,"ROAD")
    draw(length-.25)
    local road=draw(length-1.25)
    assert(road.def==maps.ROAD)
    local w=road.window
    assert(w.z0-w.sz==-12 and w.z1+w.sz==(length==40 and length or length+12))
    for z=length-2,34,-1 do
        local g=draw(z-.25)
        assert(g.window.z0==w.z0 and g.window.z1==w.z1 and math.abs(g.cz-z+.25)<g.extraZ+7.4)
    end
    if length==40 then assert(road.resident and not road.released,"short road restarted")
    else assert(not road.resident and road.released,"long road never advanced") end
end

-- A cold entrance can cover a fast start in town without giving up
-- coverage across the exit. A revision must still rebuild synchronously.
do
    local h=newHost()
    local town=map(2,60,40,"p")
    h.world.world={{def=map(3,24,40,"p"),ox=-24,oy=0}}
    local g=h.scenery.acquire(town,4.5,17.75,32,24,false,nil,nil,1)
    assert(g.cx-g.extraX==0 and g.cx+g.extraX==20 and g.extraZ==0)
    town.midLayout._revision=2
    local edited=h.scenery.acquire(town,4.5,17.75,32,24,false,nil,nil,4)
    assert(g.released and edited.painted and edited.revision==2 and edited.extraX==5)
end

-- A fast initial expansion has room to spread work while still inside
-- the covered street. Resume full slices as that overlap runs out.
do
    local h=newHost()
    local town=map(2,60,40,"p")
    h.world.world={{def=map(3,24,40,"p"),ox=-24,oy=0}}
    function h.terrain.draw(_,g)
        -- With two 10 ms canvas allocations, a 238 ms expansion needs
        -- some of the early headroom to finish before the guard.
        for _=1,872 do
            h.time=h.time+.00025
            if g.checkpoint then g.checkpoint(g) end
        end
    end
    local function draw(x)
        return h.scenery.acquire(town,x,17.75,32,24,false,nil,nil,4)
    end
    local entrance=draw(4.5)
    for x=5.5,17.5 do
        local before=h.time
        assert(draw(x)==entrance)
        if x<17.5 then assert(h.time-before<.011,"spent full budget inside the strip")
        else assert(h.time-before>=.011,"did not catch up near the end of the strip") end
    end
    local last
    for x=18.5,26.5 do
        local before=h.time
        last=draw(x)
        assert(h.time-before<1/60,"left a burst for the last covered tile")
    end
    assert(last.resident and last.window and entrance.released,"missed the town handoff")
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

-- Finalised numeric check lists in Scenery/Grid still catch every edit and
-- tileset swap, and Grid:surface fast-path matches surfaceMix across all tx.
do
    local h=newHost()
    local town=map(2,10,10,"town")
    local road=map(3,10,10,"road")
    h.world.world={{id="ROAD",def=road,ox=10,oy=0}}
    h.world.pinnedPairs={}
    local g=h.scenery.acquire(town,5,5,14,9)
    assert(g and g._connList and g._sourceList,"real grid did not freeze check lists")
    assert(h.scenery.acquire(town,5,5,14,9)==g)
    assert(h.world.pinnedPairs.town==h.time and h.world.pinnedPairs.road==h.time,"frozen pinSources missed sheet")
    road.midLayout._revision=2
    assert(not h.scenery.canReuse(town),"frozen _connList missed neighbor layout revision")
    local g2=h.scenery.acquire(town,5,5,14,9)
    assert(g2~=g and g.released)
    h.tiles._pairs.road={image={}}
    assert(not h.scenery.canReuse(town),"frozen _sourceList missed tileset swap")
    local g3=h.scenery.acquire(town,5,5,14,9)
    assert(g3~=g2 and g2.released)
    -- Verify Grid:surface fast-path (tx <= 0.21 and tx >= 0.79) matches exact smoothstep.
    g3:stand(2,3,1.0)
    g3:stand(3,3,2.0)
    local function refMix(a,b,t)
        local k=math.max(0,math.min(1,(t-.21)/.58))
        return a+(b-a)*k*k*(3-2*k)
    end
    for _,tx in ipairs({0,0.1,0.21,0.22,0.5,0.78,0.79,0.99}) do
        local got=g3:surface(2+tx,3)
        local want=refMix(1.0,2.0,tx)
        assert(math.abs(got-want)<1e-12,"Grid:surface mismatch at tx="..tx)
    end
end

print("Verified terrain streaming, sheet pinning and map origins")
