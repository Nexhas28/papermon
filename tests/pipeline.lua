-- Run from the repository root with luajit tests/pipeline.lua.
local Mesh = dofile("mods/papermon/mesh.lua")
local tex = {getDimensions = function() return 256, 256 end}

-- A compact stamp tests the district's ledge in world coordinates, then
-- emits the same signed local UVs as the unculled desktop projection.
do
    local surface={{12,.2,40},{13,.2,40},{12,.3,41},{12,0,40},{13,0,40},{12,.2,40.1}}
    local grid={dx=12,dz=40}
    function grid:at(x,z) if x==0 and z==0 then return {ledgeSurface=surface} end end
    local full,compact=Mesh.new(tex),Mesh.new(tex)
    full:contactShadow(grid,.5,.5,1,0,3)
    grid.compact=true
    compact:contactShadow(grid,.5,.5,1,0,3)
    assert(#full.indices==12 and #compact.indices==9,"ledge footprint culling")
    for i,p in ipairs(compact.vertices) do
        local q=full.vertices[i<=3 and i or i+3]
        for _,k in ipairs({1,2,3,4,5,9,10}) do assert(p[k]==q[k],"misaligned ledge contact") end
    end
end

-- The floor silhouette uses the live pose UVs even across ledge facets.
do
    local body=Mesh.new(tex,0,0,1)
    local pixel=1.02/16
    body:actorQuad(2,.02,3,7,9,16,32,pixel,pixel/Mesh.indoorRise,26,2)
    assert(#body.vertices==4 and #body.indices==6,"sprite was subdivided")
    for _,v in ipairs(body.vertices) do
        assert(v[3]==3 and v[9]==26 and v[13]==-1/256 and v[14]==1/256,"pose metadata")
        assert(v[15]==.02 and v[16]==2*pixel/Mesh.indoorRise,"cast shadow foot gap")
    end
    -- The reflected feet keep the jump but shed the height of the span.
    local deck=8/(16*Mesh.indoorRise)
    for _,lift in ipairs({0,.25}) do
        local raised=Mesh.new(tex,0,0,1)
        raised:actorQuad(2,deck+.02+lift,3,7,9,16,32,pixel,pixel/Mesh.indoorRise,4,2,deck)
        for i,v in ipairs(raised.vertices) do
            local flat=body.vertices[i]
            assert(v[6]==deck and flat[6]==0,"missing reflection support")
            assert(math.abs(v[6]-v[2]+flat[2]+lift)<1e-7,"reflected pose shifted by deck height")
            assert(math.abs(v[6]-v[15]+.02+lift)<1e-7,"reflected lens pivot drifted")
        end
    end
    local pose={u=7,v=9,w=16,h=30}
    local surface={{2,0,3},{2.5,0,3},{2+.12*30/16,0,3-.45*30/16}}
    for _,compact in ipairs({true,false}) do
        local floor=Mesh.new(tex,0,0,1)
        local grid={compact=compact,at=function(_,x,z) if x==2 and z==3 then return {ledgeSurface=surface} end end}
        floor:contactShadow(grid,2,3,1,0,0,pose)
        for i,uv in ipairs({{15,39},{23,39},{15,9}}) do
            local v=floor.vertices[i]
            assert(v[9]==30 and math.abs(v[4]*256-uv[1])<1e-7 and math.abs(v[5]*256-uv[2])<1e-7,"shadow UV drift")
            assert(v[13]*256==7 and v[16]*256==39,"shadow escaped pose")
        end
    end
end

-- 1. Watertight Mesh:join, Mesh:align, Mesh:stitch under floating-point noise.
do
    local m = Mesh.new(tex)
    m.solids = {}
    m:box({0, 0, 0}, {1, 1, 1}, 0x808080, 1)
    m:box({1 + 1e-13, 0, 0}, {2, 1 - 1e-13, 1 + 1e-13}, 0x808080, 1)
    m:join()
    -- Two unit boxes at y=0 omit bottom faces (5 each = 10), minus 2 shared internal faces = 8 faces = 16 tris = 48 indices.
    assert(#m.indices == 48, "expected 48 indices after watertight join, got " .. #m.indices)
end

do
    local m = Mesh.new(tex)
    m.ground = {}
    m:floor(0, 0, 1, 1, 0)
    m:joint(1 + 1e-13, 0.5)
    m:align({})
    -- One 4-sided quad with 1 extra edge point becomes 5 fan triangles = 15 indices.
    assert(#m.indices == 15, "expected 15 indices after perturbed align, got " .. #m.indices)
end

do
    local m = Mesh.new(tex)
    -- Tall wall edge from y=0..2 at (1, 1), adjacent short wall edge from y=0..1 at (1+1e-13, 1-1e-13).
    m:quad({1, 2, 1}, {2, 2, 1}, {2, 0, 1}, {1, 0, 1}, 0, 0, 1, 2)
    m:quad({0, 1, 1 - 1e-13}, {1 + 1e-13, 1, 1 - 1e-13}, {1 + 1e-13, 0, 1 - 1e-13}, {0, 0, 1 - 1e-13}, 0, 0, 1, 1)
    local added = m:stitch({})
    assert(added >= 1, "expected perturbed vertical wall edge to stitch, added=" .. added)
end

-- A single spray triangle in a mixed field requires the full scene shader.
do
    for _,kind in ipairs({17,18,23,24,31,32,33,34,35,36,37,38,39,40}) do
        local m,g=Mesh.new(tex),{}
        m:quad({0,0,0},{1,0,0},{1,0,1},{0,0,1},0,0,1,1,1,nil,kind)
        m:floor(1,0,1,1,0)
        m:partition(g,8)
        assert(g.hasSpray==(kind~=18 and (kind<34 or kind>37)), "spray classification "..kind)
    end
end

-- Preserve every triangle and draw order around animated water. A cropped
-- player reveal and the next material both expect the full shader.
do
    local m,g=Mesh.new(tex),{}
    for i,kind in ipairs({2,31,2,32,2,2,2,39,2}) do
        m:floor(i-1,0,1,1,0,nil,nil,nil,kind)
    end
    m:partition(g,4)
    local cam={.75,.66,64,.02,originY=.5,lift=0}
    Mesh.cull(g,4,0,cam,14,10)
    local saved,shader,first,count,seen=love,"full",nil,nil,{}
    local mesh={setDrawRange=function(_,start,n) first,count=start,n end}
    _G.love={graphics={
        getShader=function() return shader end,
        setShader=function(s) shader=s end,
        draw=function() seen[#seen+1]=shader..first.."+"..count end,
    }}
    Mesh.drawBounds(mesh,g,-1,10,-1,2,false,false,"plain")
    assert(table.concat(seen,",")=="plain1+6,full7+6,plain13+18,full31+18,plain49+6","split terrain changed order")
    assert(shader=="full" and first==1 and count==54,"terrain leaked its shader or draw range")
    seen={}
    Mesh.drawBounds(mesh,g,-1,10,-1,2,false,true,"plain")
    assert(table.concat(seen,",")=="full1+54","cropped view lost flowing water")
    Mesh.cull(g,35,0,cam,12,10)
    assert(#g.chunks.view[false]==0,"spray ranges survived a camera change")
    _G.love=saved
end

-- Each group of materials runs from near to far, and so do the triangles in
-- a chunk. With LEQUAL a wall has to come after its floor, and a bank after
-- its water, to win where both are equally deep.
do
    local function build(compact)
        local m,g=Mesh.new(tex),{}
        for _,z in ipairs({0,1,9}) do
            for i,kind in ipairs({0,5,10,2}) do m:floor(i-1,z,1,1,kind==10 and 1 or 0,nil,nil,nil,kind) end
        end
        local function side(first)
            local a,b,c=m.vertices[m.indices[first]],m.vertices[m.indices[first+1]],m.vertices[m.indices[first+2]]
            return (b[3]-a[3])*(c[1]-a[1])>(b[1]-a[1])*(c[3]-a[3])
        end
        local up=side(1)
        m:partition(g,8,compact)
        local seen={}
        for i=1,#m.indices,3 do
            local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            assert(side(i)==up,"reversing the terrain flipped a triangle")
            if i%2==1 then seen[#seen+1]=a[9]..":"..math.min(a[3],b[3],c[3]) end
        end
        return g,table.concat(seen," ")
    end
    local g,order=build()
    assert(order=="2:9 2:1 2:0 0:9 0:1 0:0 5:9 5:1 5:0 10:9 10:1 10:0","terrain is not drawn from near to far: "..order)
    local _,original=build(true)
    -- PowerVR phones use LESS and keep the order in which art was built.
    assert(original=="5:0 10:0 5:1 10:1 5:9 10:9 0:0 2:0 0:1 2:1 0:9 2:9","compact terrain lost its order: "..original)
    -- Floors and water cast no shadow and never show in a reflection.
    local saved,range,seen=love,nil,{}
    local mesh={setDrawRange=function(_,first,count) range=first.."+"..count end}
    _G.love={graphics={draw=function() seen[#seen+1]=range end}}
    Mesh.drawBounds(mesh,g,-1,10,-1,12,nil,"casters")
    Mesh.drawBounds(mesh,g,-1,10,-1,12,true,"casters")
    Mesh.drawBounds(mesh,g,-1,10,-1,12,false,"casters")
    Mesh.drawBounds(mesh,g,-1,10,-1,12)
    _G.love=saved
    assert(table.concat(seen," ")=="19+18 55+18 55+18 19+18 1+72","wrong shadow casters: "..table.concat(seen," "))
end

-- 2. Spatial chunk partitioning & frustum culling conservation.
do
    local m = Mesh.new(tex)
    for z = 0, 47 do
        for x = 0, 47 do
            m:floor(x, z, 1, 1, 0)
        end
    end
    local totalBefore = #m.indices
    assert(totalBefore == 48 * 48 * 6)
    local g = {x0 = 0, z0 = 0, x1 = 47, z1 = 47}
    local chunks = m:partition(g, 8)
    assert(chunks and #chunks == 36, "expected 6x6 = 36 chunks, got " .. tostring(chunks and #chunks))
    local sum = 0
    for _, c in ipairs(chunks) do sum = sum + c.count end
    assert(sum == totalBefore, "partition dropped or duplicated triangles")

    local drawnIndices = 0
    local resetRange
    local fakeMesh = {
        setDrawRange = function(_, first, count)
            resetRange = {first, count}
        end
    }
    local savedLove = _G.love
    _G.love = {
        graphics = {
            draw = function()
                drawnIndices = drawnIndices + resetRange[2]
            end
        }
    }
    Mesh.drawBounds(fakeMesh, g, 17, 31, 19, 28)
    _G.love = savedLove
    assert(resetRange[1] == 1 and resetRange[2] == totalBefore, "drawBounds did not restore full draw range")
    local culledRatio = 1 - drawnIndices / totalBefore
    assert(culledRatio > 0.70, string.format("expected >70%% culled, got %.1f%%", culledRatio * 100))

    local mixed = Mesh.new(tex)
    mixed:floor(0, 0, 1, 1, 0, nil, nil, nil, 25)
    mixed:floor(1, 0, 1, 1, 0)
    mixed:partition(g, 8, true)
    assert(mixed.vertices[mixed.indices[1]][9] == 5, "opaque terrain must come first")
    local starts = {}
    _G.love = {graphics = {draw = function() starts[#starts+1] = resetRange[1] end}}
    Mesh.drawBounds(fakeMesh, g, 0, 2, 0, 1, true)
    Mesh.drawBounds(fakeMesh, g, 0, 2, 0, 1, false)
    _G.love = savedLove
    assert(#starts == 2 and starts[1] == 1 and starts[2] == 7, "overlapping terrain passes")
    assert(resetRange[1] == 1 and resetRange[2] == 12, "partial terrain range left active")
    local cam = {.75, .66, 64, .02, originY=.5, lift=0}
    Mesh.cull(g, 0, 0, cam, 10, 10)
    local view = g.chunks.view
    assert(view[true][1] == 1 and view[false][1] == 7, "cached field lost a material pass")
    Mesh.cull(g, .9, .9, cam, 10, 10)
    assert(g.chunks.view == view, "terrain runs rebuilt within guard band")
    cam.originY=.554
    Mesh.cull(g, .9, .9, cam, 10, 10)
    assert(g.chunks.view ~= view, "stale vertical crop after a camera switch")
    cam.originY=.5
    Mesh.cull(g, 30, 0, cam, 10, 10)
    assert(#g.chunks.view[true] == 0 and #g.chunks.view[false] == 0, "stale terrain runs")
    _G.love = {graphics = {draw = function() assert(resetRange[2] == 12); starts[#starts+1] = "sun" end}}
    Mesh.drawBounds(fakeMesh, g, 0, 2, 0, 1)
    _G.love = savedLove
    assert(starts[3] == "sun", "camera culling clipped offscreen shadow casters")

    -- Glass composites once, outside the terrain and sun passes.
    mixed:pane({0,1,0},{1,1,0},{0,1,1},0x72d9ff)
    mixed:partition(g,8,true)
    local counts={}
    _G.love = {graphics = {draw = function() counts[#counts+1]=resetRange[2] end}}
    Mesh.drawBounds(fakeMesh,g,0,2,0,1)
    Mesh.cull(g,0,0,cam,10,10)
    Mesh.drawBounds(fakeMesh,g,0,2,0,1,true)
    Mesh.drawBounds(fakeMesh,g,0,2,0,1,false)
    Mesh.drawBounds(fakeMesh,g,0,2,0,1,"glass")
    Mesh.cull(g,30,0,cam,10,10)
    Mesh.drawBounds(fakeMesh,g,0,2,0,1,false,true)
    Mesh.drawBounds(fakeMesh,g,0,2,0,1,"glass",true)
    _G.love = savedLove
    assert(table.concat(counts,",")=="12,6,6,3,6,3","incorrect glass, shadow or alternate view crop")

    -- At this depth the ground is offscreen. The far end of the same
    -- chunk row is high enough to remain visible above the screen edge.
    local raised = Mesh.new(tex)
    raised:floor(-9, 16, 1, 1, 0)
    raised:floor(0, 16, 1, 1, 18)
    raised:floor(0, 40, 1, 1, 0)
    raised:partition(g, 8, true)
    Mesh.cull(g, 0, 0, cam, 10, 10)
    local runs = g.chunks.view[true]
    assert(#runs == 2 and runs[1] == 7 and runs[2] == 6, "row bounds lost elevated terrain")
    Mesh.cull(g, 0, 40, cam, 10, 10)
    runs = g.chunks.view[true]
    assert(#runs == 2 and runs[1] == 13 and runs[2] == 6, "last terrain row was skipped")
end

do
    local uploads = 0
    local function noop() end
    local mesh = {getVertexCount=function() return 16 end, setVertices=noop, setDrawRange=noop, setTexture=noop,
        setVertexMap=function() uploads=uploads+1 end}
    local quad = Mesh.new(tex)
    quad:floor(0,0,1,1,0)
    quad:upload(mesh,nil,true)
    quad:upload(mesh,nil,true)
    assert(uploads == 1, "unchanged actor index map uploaded")
    local tri = Mesh.new(tex)
    tri:triangle({0,0,0},{1,0,0},{0,1,0},0)
    tri:upload(mesh,nil,true)
    quad:upload(mesh,nil,true)
    assert(uploads == 3, "mixed actor topology reused stale indices")
end

-- 3. Multi-tier plateau propagation for elev >= 6 and reverse stair order.
do
    local host = {
        ["src.core.game3.scripting.interaction_scripts"] = {behaviors = {test = {[10] = 0x2a}}}
    }
    local loader = assert(loadfile("mods/papermon/plateau.lua"))
    setfenv(loader, setmetatable({
        require = function(name) return assert(host[name], "missing " .. name) end
    }, {__index = _G}))
    local Plateau = loader({}, function() return {} end)

    -- 3x9 layout: z=0..1 elev 6, z=2 stair, z=3..4 elev 5, z=5 stair, z=6..8 elev 4 (with elev 0 below? Wait: elev 4 is raised).
    -- Put z=0..1 elev 6, z=2 stair, z=3..4 elev 5, z=5 stair, z=6..7 elev 4, z=8 elev 0?
    -- Actually, let's put higher tier at the south (z=6..7) and stairs climbing southwards?
    -- In plateau.lua, stairs go from region[k-stride] (north=top) to region[j] (south=bottom).
    -- So z=0..1 (tier 3, elev 6), z=2 stair, z=3..4 (tier 2, elev 5), z=5 stair, z=6..7 (tier 1, elev 4).
    -- Tier 1 has a.raised=true (elev 4) -> height=1. Tier 2 -> height=2. Tier 3 -> height=3.
    local layout = {
        width = 3, height = 8, _revision = 1,
        midAt = function(_, x, z)
            if (z == 2 or z == 5) and x == 1 then return 10 end
            return 1
        end,
        collAt = function(_, x, z)
            if (z == 2 or z == 5) and x ~= 1 then return 7 end
            return 0
        end,
        elevAt = function(_, _, z)
            if z <= 1 then return 6 end
            if z <= 4 then return 5 end
            return 4
        end
    }
    local cells = {}
    local g = {
        x0 = 0, x1 = 2, z0 = 0, z1 = 7, high = true,
        sources = {test = {}},
        key = function(x, z) return z * 8192 + x end,
        at = function(_, x, z) return cells[z * 8192 + x] end,
        source = function(_, x, z) return layout, x, z end
    }
    for z = 0, 7 do
        for x = 0, 2 do
            local id = layout:midAt(x, z)
            local c = {mid = id, pair = "test", coll = layout:collAt(x, z), elev = layout:elevAt(x, z), beh = id == 10 and 0x2a or 0}
            if id == 10 then c.steps = {profile = {count = 4}} end
            cells[g.key(x, z)] = c
        end
    end
    local function stairEdge(_, id) return id == 1 end
    Plateau.plan(g, stairEdge)
    local h1 = g:at(1, 7).plate or 0
    local h2 = g:at(1, 4).plate
    local h3 = g:at(1, 1).plate
    assert(h2 and h3 and h3 > h2 and h2 > h1,
        string.format("expected 3-tier heights h1<h2<h3, got %s, %s, %s", tostring(h1), tostring(h2), tostring(h3)))
end

-- 4. Grid:paint and Grid:occlusion caching & forced repaint.
do
    local occlusionCalls, atlasClears = 0, 0
    local dummyCanvas = {
        setFilter = function() end,
        getDimensions = function() return 64, 64 end,
        release = function() end
    }
    local savedLove = _G.love
    _G.love = {
        graphics = {
            getCanvasFormats = function() return {r8 = true} end,
            newCanvas = function() return dummyCanvas end,
            setCanvas = function(c)
                if c == dummyCanvas then return end
            end,
            clear = function()
                atlasClears = atlasClears + 1
            end,
            setBlendMode = function() end,
            setColorMask = function() end,
            draw = function() end,
            setPointSize = function() end,
            newSpriteBatch = function()
                return {
                    add = function() end,
                    setColor = function() end,
                    setTexture = function() end,
                    release = function() end
                }
            end
        },
        image = {
            newImageData = function()
                return {mapPixel = function() end, release = function() end}
            end
        }
    }
    local host = {
        ["src.core.game3.map"] = {world = {}},
        ["src.core.game3.tileset_native"] = {},
        ["src.core.game3.asset_stream"] = {},
        ["src.core.game3.scripting.interaction_scripts"] = {behaviors = {}}
    }
    local loader = assert(loadfile("mods/papermon/grid.lua"))
    setfenv(loader, setmetatable({
        require = function(name) return assert(host[name], "missing " .. name) end
    }, {__index = _G}))
    local Grid = loader({}, function() return {} end)
    assert(Grid.smallRoom({width=32,height=16}) and not Grid.smallRoom({width=32,height=17}))
    host["src.core.game3.map"].current="FR_CELADON_CITY_DEPARTMENT_STORE_ROOF"
    assert(not Grid.smallRoom({width=19,height=14}), "overlook includes a second field")
    local origOcclusion = Grid.occlusion
    function Grid:occlusion(force)
        if not self.occlusionPainted or force then occlusionCalls = occlusionCalls + 1 end
        return origOcclusion(self, force)
    end
    local g = setmetatable({
        x0 = 0, x1 = 3, z0 = 0, z1 = 3,
        texture = {getDimensions = function() return 64, 64 end},
        batches = {}
    }, Grid)
    -- Frame 1: initial paint + occlusion.
    g:paint()
    assert(occlusionCalls == 1 and atlasClears == 2, "expected initial occlusion + atlas paint")
    -- Frame 2 & 3: both skipped.
    g:paint()
    g:paint()
    assert(occlusionCalls == 1 and atlasClears == 2, "expected frames 2-3 to use cached atlas & occlusion")
    -- Frame 4: throttled atlas repaint, occlusion still cached.
    g:paint()
    assert(occlusionCalls == 1 and atlasClears == 3, "expected frame 4 atlas repaint with cached occlusion")
    -- Forced repaint (e.g. display reset): both run.
    g:paint(true)
    assert(occlusionCalls == 2 and atlasClears == 5, "expected forced repaint to refresh both occlusion and atlas")
    assert(g.paintVersion==3,"unchanged atlas invalidated room lighting")

    local tiles = host["src.core.game3.tileset_native"]
    tiles.ensureAlt = function() end
    tiles.quad = function(_, slot) return slot end
    local old, current = {}, {}
    local ts = {image = current, _pend = {[old] = {slots = {[3] = true}}}}
    g.compact = true
    g.batches[ts] = {under = love.graphics.newSpriteBatch(), lastBase = old, positions = {[3] = {0, 0, 16, 0}, [4] = {32, 0}}}
    local stamps = 0
    love.graphics.draw = function(image, slot)
        if image == current then assert(slot == 3); stamps = stamps + 1 end
    end
    for _ = 1, 5 do g:paint() end
    assert(stamps == 2 and atlasClears == 5, "dirty slot not replayed exactly once at each location")
    assert(g.paintVersion==4,"incremental paint did not invalidate room lighting")
    ts.image, ts._pend[current] = old, {full = true}
    g:paint()
    assert(atlasClears == 6, "full tileset update skipped")
    local positions = g.batches[ts].positions[3]
    for i = 3, 8 do positions[#positions + 1], positions[#positions + 2] = (i - 1) * 16, 0 end
    local builds, draws = 0, 0
    love.graphics.newSpriteBatch = function(image, size)
        assert(size == 8)
        builds = builds + 1
        return {image = image, add = function(_, slot) assert(slot == 3) end,
            setTexture = function(self, texture) self.image = texture end}
    end
    love.graphics.draw = function(batch)
        assert(batch.image == ts.image, "animated batch retained the old atlas")
        draws = draws + 1
    end
    ts._pend[current] = ts._pend[old]
    ts.image = current
    g:paint()
    ts.image = old
    g:paint()
    assert(builds == 1 and draws == 2, "animated placements rebuilt on atlas flip")
    -- Non-compact grids with Tiles.ensureAlt also use incremental refresh
    -- and skip every-4th-frame full atlas repaints.
    g.compact = false
    ts._pend[old] = {slots = {[3] = true}}
    ts.image = current
    local nonCompactClears = atlasClears
    local nonCompactDraws = draws
    g:paint()
    assert(atlasClears == nonCompactClears and draws == nonCompactDraws + 1, "non-compact dirty slot triggered full repaint")
    ts._pend[current] = nil
    for _ = 1, 8 do g:paint() end
    assert(atlasClears == nonCompactClears, "non-compact grid performed periodic full atlas repaint")
    -- Two host flips between draws return the painted image and clear its
    -- pending slots. Emulate the double-buffered host flush, shared by two grids.
    local flipHost = {ensureAlt = function() end, quad = tiles.quad, overQuad = tiles.quad}
    local function swap(fts, base, other, dirty)
        local img, alt = fts[base], fts[other]
        fts._pend[alt] = {}
        fts._pend[img] = {slots = dirty, full = not dirty or not next(dirty)}
        fts[base], fts[other] = alt, img
    end
    function flipHost.flush(fts, under, over)
        if under then swap(fts, "image", "imageAlt", fts._dirtyUnder) end
        if over then swap(fts, "overImage", "overImageAlt", fts._dirtyOver) end
        fts._dirtyUnder, fts._dirtyOver = nil, nil
    end
    host["src.core.game3.tileset_native"] = flipHost
    local FlipGrid = loader({}, function() return {} end)
    -- A mod reload must not stack a second counter.
    FlipGrid = loader({}, function() return {} end)
    host["src.core.game3.tileset_native"] = tiles
    local A, B = {}, {}
    local fts = {image = A, imageAlt = B, overImage = {}, overImageAlt = {}, _pend = {}}
    local function flipGrid()
        local fg = setmetatable({x0 = 0, x1 = 3, z0 = 0, z1 = 3, compact = true, batches = {},
            texture = {getDimensions = function() return 64, 64 end}}, FlipGrid)
        fg.batches[fts] = {under = love.graphics.newSpriteBatch(), over = love.graphics.newSpriteBatch(),
            positions = {[3] = {0, 0}, [4] = {16, 0}}}
        return fg
    end
    love.graphics.newSpriteBatch = function()
        return {add = function() end, setTexture = function() end}
    end
    love.graphics.draw = function() end
    local first, second = flipGrid(), flipGrid()
    first:paint(); second:paint()
    local function flips(...)
        for _, slot in ipairs({...}) do fts._dirtyUnder = {[slot] = true}; flipHost.flush(fts, true, false) end
    end
    local function checkPaint(grid, ...)
        local expected, clears, version = {...}, atlasClears, grid.paintVersion
        local layers, drawn = {[fts.image] = {}, [fts.overImage] = {}}, 0
        love.graphics.draw = function(image, slot)
            local layer = assert(layers[image], "stale atlas texture or full batch")
            assert(not layer[slot], "repeated tile stamp")
            layer[slot] = true
            drawn = drawn + 1
        end
        grid:paint()
        assert(atlasClears == clears, "repainted the whole atlas for known changes")
        assert(drawn == #expected * 2, "unexpected stamp count")
        for _, slot in ipairs(expected) do
            assert(layers[fts.image][slot] and layers[fts.overImage][slot], "missing tile layer")
        end
        assert(grid.paintVersion == version + (drawn > 0 and 1 or 0), "unexpected atlas invalidation")
    end
    flips(3, 4)
    assert(fts.image == A, "flip emulation drifted")
    checkPaint(first, 3, 4)
    checkPaint(first)
    flips(3, 3)
    checkPaint(first, 3)
    checkPaint(second, 3, 4)
    flips(4)
    assert(fts._papermonFlips == 5, "reloaded mod counted each flush more than once")
    checkPaint(first, 4)
    -- The upper and lower layers can flip independently. Stamp each changed
    -- location only once per layer, even across a long burst of logic ticks.
    fts._dirtyUnder, fts._dirtyOver = {[3] = true}, {[4] = true}
    flipHost.flush(fts, true, true)
    fts._dirtyOver = {[5] = true}
    flipHost.flush(fts, false, true)
    for _ = 1, 100 do flips(3, 5) end
    checkPaint(first, 3, 4)
    flips(5, 5)
    checkPaint(first)
    -- Missing dirty metadata on one flip invalidates the whole interval,
    -- including for a grid that missed the frame when the other recovered.
    love.graphics.draw = function() end
    local clears = atlasClears
    flipHost.flush(fts, false, true)
    fts._dirtyOver = {[3] = true}
    flipHost.flush(fts, false, true)
    first:paint()
    flips(4, 4)
    second:paint()
    assert(atlasClears == clears + 2, "full tileset update skipped")
    checkPaint(first, 4)
    _G.love = savedLove
end

-- Grid.new releases its canvas on prepareGrid/populate errors without yielding
-- an uninitialized grid, Grid:release is idempotent and preserves parent-owned
-- texture/batches when atlasRow is set, and sampleOr falls back cleanly.
do
    local savedLove = _G.love
    local released = {}
    local failFilter, checkpointCalled = false, false
    local function track(name)
        return {
            setFilter = function()
                if failFilter then error("filter boom") end
            end,
            release = function() released[name] = (released[name] or 0) + 1 end,
        }
    end
    local host = {
        ["src.core.game3.map"] = {current = "TEST_MAP"},
        ["src.core.game3.world"] = {world = {}},
        ["src.core.game3.tileset_native"] = {
            get = function() return {image = {}} end,
            slotFor = function() return nil end,
        },
        ["src.core.game3.asset_stream"] = {},
        ["src.core.game3.scripting.interaction_scripts"] = {behaviors = {}},
    }
    _G.love = {graphics = {newCanvas = function() return track("canvas") end}}
    local loader = assert(loadfile("mods/papermon/grid.lua"))
    setfenv(loader, setmetatable({
        require = function(name) return assert(host[name], "missing " .. name) end
    }, {__index = _G}))
    local Grid = loader({}, function(name)
        if name == "catalogue" then return {spans = function() return {} end} end
        return {}
    end)
    local def = {mapType = 1, pair = "p", midLayout = {width = 4, height = 4, pair = "p", _revision = 1}}
    failFilter = true
    local ok, err = pcall(Grid.new, def, 2, 2, 2, 2, function() checkpointCalled = true end)
    assert(not ok and tostring(err):find("filter boom", 1, true), "expected streaming prepareGrid error")
    assert(not checkpointCalled, "checkpoint fired before prepareGrid initialized grid")
    assert(released.canvas == 1, "Grid.new did not release canvas when streaming prepareGrid errored")
    local ok2, err2 = pcall(Grid.new, def, 2, 2, 2, 2)
    assert(not ok2 and tostring(err2):find("filter boom", 1, true), "expected sync populate error")
    assert(released.canvas == 2, "Grid.new did not release canvas when sync populate errored")
    failFilter = false
    local shared = setmetatable({
        atlasRow = 4,
        texture = track("parentTex"),
        batches = {one = {under = track("parentBatch")}},
        water = {src = track("waterSrc"), distance = track("waterDist")},
    }, Grid)
    shared:release()
    shared:release()
    assert(not released.parentTex and not released.parentBatch, "child grid released parent-owned atlas")
    assert(released.waterSrc == 1 and released.waterDist == 1 and not shared.water.src, "water resources not released once")
    local sampleGrid = setmetatable({sources = {}, samples = {}, sampleCount = 0, primary = "p", z1 = 10}, Grid)
    local u, v = sampleGrid:sampleOr(0x2ee, 3, 5)
    assert(u == 3 and v == 5, "sampleOr did not fall back to supplied coordinates")
    _G.love = savedLove
end

-- 5. Renderer uniform dirty-checking, pass-skipping, invalidation, and upvalue budget.
do
    local Sunmap = dofile("mods/papermon/sunmap.lua")
    local cached = {centre={12,20},extent=48}
    local out = {0,0,0}
    local alloc = Sunmap.window(cached,{10,28},256/384)
    local reused = Sunmap.window(cached,{10,28},256/384,out)
    assert(reused == out and out[1] == alloc[1] and out[2] == alloc[2] and out[3] == alloc[3],
        "Sunmap.window out-table mismatch")

    local function noop() end
    local function loadRenderer(profile)
        local sends, hasCalls, draws, clears = 0, 0, {}, {}
        local activeCanvas, activeShader
        local function makeCanvas(w, h)
            w, h = w or 256, h or 256
            return {
                w = w, h = h, filter = "linear",
                getWidth = function(self) return self.w end,
                getHeight = function(self) return self.h end,
                getDimensions = function(self) return self.w, self.h end,
                setFilter = function(self, f) self.filter = f end,
                release = noop,
            }
        end
        local shaders = {}
        local function makeShader(src)
            local name = src:match("[^\n]+$") or "shader"
            local s = {
                name = name, sent = {},
                hasUniform = function() hasCalls = hasCalls + 1; return true end,
                send = function(self, k, v)
                    sends = sends + 1
                    if type(v) == "table" then self.sent[k] = {v[1], v[2], v[3], v[4]}
                    else self.sent[k] = v end
                end,
                release = noop,
            }
            shaders[#shaders + 1] = s
            return s
        end
        local G = {
            newCanvas = makeCanvas,
            newShader = makeShader,
            getRendererInfo = function()
                if profile == "compact" then return "OpenGL ES", "3.2", "Imagination", "PowerVR Rogue GE8300" end
                if profile == "mobile" then return "OpenGL ES", "3.2", "ARM", "Mali-G52" end
                return "OpenGL", "4.6", "Test", "Desktop"
            end,
            getSupported = function() return {glsl3 = true} end,
            getCanvasFormats = function() return {r16f = true, rg8 = true, rgba16f = true, depth24 = true} end,
            setCanvas = function(c) activeCanvas = type(c) == "table" and c[1] or c end,
            setShader = function(s) activeShader = s end,
            clear = function()
                if activeCanvas then clears[activeCanvas] = (clears[activeCanvas] or 0) + 1 end
            end,
            draw = function(src)
                local key = activeShader and activeShader.name or (activeCanvas and activeCanvas.w == 768 and "shadowCopy" or "overlay")
                draws[key] = (draws[key] or 0) + 1
                draws._lastSrc = src
                draws._lastCanvas = activeCanvas
            end,
            origin = noop, setColor = noop, setScissor = noop, setDepthMode = noop,
            setMeshCullMode = noop, setBlendMode = noop, setColorMask = noop, discard = noop, scale = noop,
        }
        local now = 10
        local player = {px = 160, py = 160, moving = false, jumping = false, facing = "down", visible = true}
        local session = {map = "route"}
        local todDusk, todShade, todLamps = 0, {0, 0, 0}, 0
        local services = {
            ["src.core.game3.player"] = player,
            ["src.core.game3.runtime"] = {getSession = function() return session end},
            ["src.core.game3.doors"] = {getActiveAnim = noop},
            ["src.core.game3.field_weather"] = {draw = noop},
            ["src.core.game3.field_effects"] = {bgFlashAlpha = function() return 0 end, _anims = {}},
            ["src.core.game3.pokecenter_heal"] = {isActive = function() return false end},
            ["src.core.game3.itemfinder"] = {isActive = function() return false end},
            ["src.core.game3.field_move_show_mon"] = {isActive = function() return false end},
            ["src.ui.game3.frlg_font"] = {measure = noop},
        }
        local env = setmetatable({
            love = {graphics = G, timer = {getTime = function() return now end}},
            require = function(name) return services[name] or {} end,
        }, {__index = _G})
        local grid = {
            outdoor = true, cave = false, still = false, propWork = false,
            originX = 0, originZ = 0, x0 = 0, z0 = 0, x1 = 31, z1 = 31, cx = 16, cz = 16,
            paintVersion = 1, mask = makeCanvas(16, 16), texture = makeCanvas(64, 64),
            building = {}, hasSpray = false, resident = false,
            key = function(x, z) return z * 1024 + x end,
            actorSurface = function() return 0 end, surface = function() return 0 end,
        }
        local peopleMesh = {setDrawRange = noop}
        local poseMatched, activePeople, activeProps = false, peopleMesh, nil
        local framing = {}
        local targets = setfenv(assert(loadfile("mods/papermon/targets.lua")), env)()
        local modules = {
            targets = targets,
            sunmap = Sunmap,
            idle = dofile("mods/papermon/idle.lua"),
            scenery = {
                canReuse = function() return true end,
                retains = function() return true end,
                acquire = function() return grid, {} end,
            },
            mesh = setmetatable({cull = noop, drawBounds = noop}, {__index = Mesh}),
            instances = {prepare = noop, draw = noop},
            actors = {
                update = function(_, _, _, _, poses, prior)
                    if poses then
                        poses.body = true
                        poses.matched = prior ~= nil and poseMatched
                    end
                    return activePeople, nil, nil, activeProps, nil
                end,
                labels = noop,
            },
            attachments = {prepare = noop},
            focus = {
                project = function() return framing end,
                send = noop,
                flashRadius = function() return -1 end,
                behind = function() return false end,
            },
            water = {render = noop},
            grid = {canonical = function(p) return p end, coastal = function() return false end},
            fieldfx = {
                prepare = noop,
                emptyOverlay = function() return true end,
                canShare = function() return false end,
                mosaicLevel = function() return 0 end,
            },
            timeofday = {
                dusk = function() return todDusk end,
                shade = function() return todShade end,
                lamps = function() return todLamps end,
                stamp = function() return 1 end,
            },
        }
        modules.camera = setfenv(assert(loadfile("mods/papermon/camera.lua")), env)({}, function(n) return modules[n] or {} end)
        local api = setfenv(assert(loadfile("mods/papermon/renderer.lua")), env)(
            {read = function(_, n) return n end},
            function(n) return modules[n] or {} end
        )
        local ctx = {
            cam = {x = 0, y = 0}, width = 640, height = 480, vw = 240, vh = 160, level = 1,
            worldCanvas = makeCanvas(240, 160),
            game = {data = {maps = {route = {mapType = 2, midLayout = {width = 32, height = 32, pair = "p"}}}}},
        }
        return {
            api = api, ctx = ctx, grid = grid, player = player,
            setNow = function(t) now = t end,
            setPoses = function(m, p, pr) poseMatched, activePeople, activeProps = m, p, pr end,
            setTod = function(d, s, l) todDusk, todShade, todLamps = d, s, l end,
            setFraming = function(f) framing = f end,
            resetCounters = function() sends, hasCalls, draws, clears = 0, 0, {}, {} end,
            stats = function() return sends, hasCalls, draws, clears end,
            shaders = shaders,
            peopleMesh = peopleMesh,
            makeCanvas = makeCanvas,
        }
    end

    -- Desktop: upvalue budget, uniform dirty-checking, mutable-table invalidation,
    -- pose-matched outdoor shadow skip, clean-scenery bypass, and 3-tap maskFilter.
    local d = loadRenderer("desktop")
    local upvalues = 0
    while debug.getupvalue(d.api.render, upvalues + 1) do upvalues = upvalues + 1 end
    assert(upvalues <= 60, "renderer.render exceeded LuaJIT 60-upvalue limit: " .. upvalues)

    d.api.render(d.ctx)
    local sends1, has1, draws1 = d.stats()
    assert(draws1["coverage.glsl"] == 1 and draws1["relief.glsl"] == 2 and draws1["shadowCopy"] == 1,
        "desktop frame 1 must build combined shadow, coverage and relief")
    assert(draws1["blur.glsl"] == 4, "expected 2 shadow blurs + 2 haze blurs")

    -- Frame 2 inside 1/15s with matching poses: skips all 7 shadow/filter/relief passes
    -- and suppresses >80% of redundant shader:send calls and all repeated hasUniform calls.
    d.setNow(10 + 1 / 60)
    d.setPoses(true, d.peopleMesh, nil)
    d.resetCounters()
    d.api.render(d.ctx)
    local sends2, has2, draws2 = d.stats()
    assert(not draws2["coverage.glsl"] and not draws2["relief.glsl"] and not draws2["shadowCopy"],
        "desktop stationary outdoor frame failed to skip shadow/filter/relief passes")
    assert(draws2["blur.glsl"] == 2, "only the 2 haze blurs should run when shadows are cached")
    assert(has2 == 0, "hasUniform was not cached across frames: " .. has2)
    assert(sends2 * 5 < sends1, string.format("uniform cache did not cut sends enough (%d vs %d)", sends2, sends1))

    -- Pose mismatch invalidates the shadow passes immediately.
    d.setNow(10 + 2 / 60)
    d.setPoses(false, d.peopleMesh, nil)
    d.resetCounters()
    d.api.render(d.ctx)
    local _, _, draws3 = d.stats()
    assert(draws3["coverage.glsl"] == 1 and draws3["relief.glsl"] == 2 and draws3["shadowCopy"] == 1,
        "pose change did not invalidate cached outdoor shadows")

    -- Mutating timeShade in place must still re-upload to shaders.
    local shadeTbl = {0.2, 0.3, 0.4}
    d.setTod(0.8, shadeTbl, 0.5)
    d.setNow(10 + 3 / 60)
    d.setPoses(true, d.peopleMesh, nil)
    d.resetCounters()
    d.api.render(d.ctx)
    shadeTbl[1], shadeTbl[2], shadeTbl[3] = 0.5, 0.4, 0.2
    d.setNow(10 + 4 / 60)
    d.resetCounters()
    d.api.render(d.ctx)
    local updated = false
    for _, s in ipairs(d.shaders) do
        if s.sent.timeShade and s.sent.timeShade[1] == 0.5 and s.sent.timeShade[3] == 0.2 then updated = true end
    end
    assert(updated, "in-place mutated table uniform was not uploaded")
    -- Confirm blur.glsl receives exact 3-tap packed weights (stepSize.z > 0) on desktop.
    local packedBlur = false
    for _, s in ipairs(d.shaders) do
        if s.name == "blur.glsl" and s.sent.stepSize and s.sent.stepSize[3] > 0 then packedBlur = true end
    end
    assert(packedBlur, "desktop blur did not use Sunmap.maskFilter 3-tap packing")

    -- Indoor / non-dynamic desktop path skips copying environment into combined.
    d.grid.outdoor = false
    d.grid.paintVersion = 2
    d.setNow(11)
    d.setPoses(false, d.peopleMesh, nil)
    d.resetCounters()
    d.api.render(d.ctx)
    local sendsIndoor1, _, drawsIndoor1 = d.stats()
    assert(not drawsIndoor1["shadowCopy"] and drawsIndoor1["coverage.glsl"] == 1,
        "desktop indoor pass unnecessarily copied clean scenery to combined")
    -- Next indoor frame skips air's outdoor-only uniforms and shadow filtering.
    d.setNow(11 + 1 / 60)
    d.setPoses(true, d.peopleMesh, nil)
    d.resetCounters()
    d.api.render(d.ctx)
    local sendsIndoor2, _, drawsIndoor2 = d.stats()
    assert(not drawsIndoor2["coverage.glsl"] and sendsIndoor2 < sendsIndoor1,
        "second indoor frame repeated shadow filtering or uniforms")
    d.api.disposeField(noop)

    -- Compact: resolveSun skips both moving and receivers passes when unchanged,
    -- and invalidates immediately on pose change, prop change, or shadowCentre shift.
    local c = loadRenderer("compact")
    c.api.render(c.ctx)
    local _, _, cDraws1 = c.stats()
    assert(cDraws1["casters.glsl"] == 1, "compact frame 1 did not resolve sun")
    c.setNow(10 + 1 / 60)
    c.setPoses(true, c.peopleMesh, nil)
    c.resetCounters()
    c.api.render(c.ctx)
    local _, _, cDraws2 = c.stats()
    assert(not cDraws2["casters.glsl"], "compact stationary frame did not skip resolveSun")
    -- Pose change invalidates resolveSun immediately.
    c.setNow(10 + 2 / 60)
    c.setPoses(false, c.peopleMesh, nil)
    c.resetCounters()
    c.api.render(c.ctx)
    local _, _, cDraws3 = c.stats()
    assert(cDraws3["casters.glsl"] == 1, "pose change did not invalidate compact resolveSun")
    -- Indoor compact walking skips redundant moving canvas clears after the first clean clear.
    c.grid.outdoor = false
    c.ctx.game.data.maps.route.mapType = 8
    c.setNow(11)
    c.setPoses(false, c.peopleMesh, nil)
    c.resetCounters()
    c.api.render(c.ctx)
    local _, _, cDrawsIn1 = c.stats()
    assert(cDrawsIn1["casters.glsl"] == 1, "indoor compact frame 1 did not resolve sun")
    c.setNow(11 + 1 / 60)
    c.resetCounters()
    c.api.render(c.ctx)
    local _, _, cDrawsIn2 = c.stats()
    assert(not cDrawsIn2["casters.glsl"], "indoor compact stationary frame did not skip resolveSun")
    c.api.disposeField(noop)
end

print("Verified watertight mesh tolerances, chunk culling, 3-tier plateaus, atlas/occlusion caching and GPU pass/uniform caching")
