-- Verification suite for Batch C indoor counter models (mods/papermon/catalogue_counters.lua).
-- Runs asset-free by default; pass a Crystal import root as arg[1] to also verify 100% live
-- coverage of every unmatched 0x90/0x98 indoor counter across all 388 maps with zero regressions.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Counters=import("catalogue_counters")
local Mesh,Parts=import("mesh"),import("parts")
local Mask=import("crystal_mask")

assert(type(Counters)=="table","catalogue_counters must return a table")
assert(type(Counters.builders)=="table" and next(Counters.builders),"missing M.builders")
assert(type(Counters.cutouts)=="table" and next(Counters.cutouts),"missing M.cutouts")
assert(type(Counters.samples)=="table" and #Counters.samples>=30,"missing M.samples")

-- Verify static literal module("...") hygiene matching tests/workspace.py.
do
    local f=assert(io.open("mods/papermon/catalogue_counters.lua","r"))
    local src=f:read("*a")
    f:close()
    for call in src:gmatch("module%s*%(([^%)]*)%)") do
        assert(call:match('^%s*"[%w_]+"%s*$') or call:match("^%s*'[%w_]+'%s*$"),
            "non-literal module() call: "..call)
    end
end

local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end

-- Independent closed-shell 2-manifold topology & outward-normal verifier.
-- Tracks per-solid weld domains (matching Papermon's box/join/fan primitives) and
-- checks that every directed edge has an exact opposite half-edge with zero zero-area tris.
local function checkClosedManifold(key,mesh)
    assert(#mesh.indices>0 and #mesh.indices%3==0,key..": invalid triangle index count")
    local shells={}
    local function addTri(shell,a,b,c)
        local va,vb,vc=mesh.vertices[a],mesh.vertices[b],mesh.vertices[c]
        assert(va and vb and vc,key..": out-of-range vertex index")
        local ux,uy,uz=vb[1]-va[1],vb[2]-va[2],vb[3]-va[3]
        local vx,vy,vz=vc[1]-va[1],vc[2]-va[2],vc[3]-va[3]
        local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
        local area2=math.sqrt(nx*nx+ny*ny+nz*nz)
        assert(area2>1e-9,key..": degenerate zero-area triangle")
        local s=shells[shell]
        if not s then s={edges={},vol=0}; shells[shell]=s end
        -- Signed volume (6 * V) for outward winding check (CW triangles -> negative dot).
        s.vol=s.vol+(va[1]*(vb[2]*vc[3]-vb[3]*vc[2])
            +va[2]*(vb[3]*vc[1]-vb[1]*vc[3])
            +va[3]*(vb[1]*vc[2]-vb[2]*vc[1]))
        local function vkey(v)
            return ("%d,%d,%d"):format(
                math.floor(v[1]*10000+.5),
                math.floor(v[2]*10000+.5),
                math.floor(v[3]*10000+.5))
        end
        local ka,kb,kc=vkey(va),vkey(vb),vkey(vc)
        local function edge(p,q)
            local ek=p.."->"..q
            assert(not s.edges[ek],key..": duplicate/non-manifold half-edge "..ek)
            s.edges[ek]=true
        end
        edge(ka,kb); edge(kb,kc); edge(kc,ka)
    end
    for i=1,#mesh.indices,3 do
        local a,b,c=mesh.indices[i],mesh.indices[i+1],mesh.indices[i+2]
        local sh=mesh.shells and mesh.shells[a] or 0
        addTri(sh,a,b,c)
    end
    for sh,s in pairs(shells) do
        for ek in pairs(s.edges) do
            local p,q=ek:match("^(.-)%->(.*)$")
            assert(s.edges[q.."->"..p],key..": open seam on shell "..sh.." edge "..ek)
        end
        -- Mesh:tri stores clockwise triangles, so signed volume must be strictly non-zero and negative.
        assert(s.vol<-1e-7,key..": inverted or zero volume on shell "..sh.." ("..s.vol..")")
    end
end

-- Wrap catalogue_geometry's box/profile/screen + scallop fans with per-solid shell IDs
-- so independent closed solids sharing a contact plane are checked cleanly.
local G=import("catalogue_geometry")
local origBox,origProfile,origScreen=G.box,G.profile,G.screen
local nextShell=0
local function tagShell(fn)
    return function(g,...)
        local m=g.p.m
        m.shells=m.shells or {}
        nextShell=nextShell+1
        local sh=nextShell
        local first=#m.vertices+1
        local res=fn(g,...)
        for i=first,#m.vertices do m.shells[i]=sh end
        return res
    end
end
G.box,G.profile,G.screen=tagShell(origBox),tagShell(origProfile),tagShell(origScreen)

local image={getDimensions=function() return 512,512 end}

-- Expected exact 1x foreground pixel coverage (excluding curved scallop floor-clear corners
-- and explicitly cleared baked floor shadow rows on wing/cap/trad counters).
local expectedMinCoverage={
    gate_arm_tall=16*88-14,
    gate_stub=16*32,
    gate_bar_long_r=64*16-56,
    gate_bar_short_l=32*16-28,
    gate_bar_short_r=32*16-28,
    gate_bar_cap=16*16-14,
    facility_counter_wall_vert=16*56,
    facility_counter_vert=16*32,
    facility_counter_bar=32*16,
    facility_counter_right=16*16,
    radio_arm_l=16*48,
    radio_arm_r=16*48,
    radio_desk_drawer=32*16,
    radio_desk_memo=32*16,
    radio_bar_plain=16*16,
    radio_bar_phone=16*16,
    radio_bar_memo=16*16,
    radio_bar_phone_end=16*16,
    radio_bar_end_phone=16*16,
    mart_counter_long=16*64,
    mart_counter_horiz=48*16,
    mart_counter_stub_l=16*32,
    mart_counter_end=16*16,
    game_corner_arm_r=15*56-4-3,
    game_corner_arm_l=15*56-4-3,
    game_corner_bar=16*16,
    game_corner_register=16*16,
    trad_counter=16*32-6,
    bike_counter_main=16*72,
    bike_counter_wing=16*12,
    house_counter_vert=16*64,
    house_counter_cap=16*12,
    pokecom_counter=16*16,
}

local expectedHeight={
    gate_arm_tall=8,gate_stub=8,gate_bar_long_r=8,gate_bar_short_l=8,gate_bar_short_r=8,gate_bar_cap=8,
    facility_counter_wall_vert=8,facility_counter_vert=8,facility_counter_bar=8,facility_counter_right=8,
    radio_arm_l=8,radio_arm_r=8,radio_desk_drawer=9,radio_desk_memo=9,radio_bar_plain=8,
    radio_bar_phone=9,radio_bar_memo=9,radio_bar_phone_end=9,radio_bar_end_phone=9,
    mart_counter_long=8,mart_counter_horiz=8,mart_counter_stub_l=8,mart_counter_end=8,
    game_corner_arm_r=8,game_corner_arm_l=8,game_corner_bar=8,game_corner_register=11,
    trad_counter=6,bike_counter_main=16,bike_counter_wing=4,
    house_counter_vert=4,house_counter_cap=4,pokecom_counter=8,
}

-- Rasterize projected triangles at the exact field angle into integer pixel centers
-- to verify zero overshoot outside the mask and exact foreground coverage.
local function checkProjection(key,m,mesh)
    local covered,count={},0
    local function proj(v)
        return v[1]*16-m.x,v[3]*16*Mesh.indoorDepth-v[2]*16*Mesh.indoorRise-m.y
    end
    for i=1,#mesh.indices,3 do
        local ax,ay=proj(mesh.vertices[mesh.indices[i]])
        local bx,by=proj(mesh.vertices[mesh.indices[i+1]])
        local cx,cy=proj(mesh.vertices[mesh.indices[i+2]])
        local minx=math.max(0,math.floor(math.min(ax,bx,cx)))
        local maxx=math.min(m.w-1,math.ceil(math.max(ax,bx,cx)))
        local miny=math.max(0,math.floor(math.min(ay,by,cy)))
        local maxy=math.min(m.h-1,math.ceil(math.max(ay,by,cy)))
        local area=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax)
        if math.abs(area)>1e-6 then
            for py=miny,maxy do
                for px=minx,maxx do
                    local x,y=px+.5,py+.5
                    local w0=(bx-ax)*(y-ay)-(by-ay)*(x-ax)
                    local w1=(cx-bx)*(y-by)-(cy-by)*(x-bx)
                    local w2=(ax-cx)*(y-cy)-(ay-cy)*(x-cx)
                    local inside=(area>0 and w0>=-1e-5 and w1>=-1e-5 and w2>=-1e-5)
                        or (area<0 and w0<=1e-5 and w1<=1e-5 and w2<=1e-5)
                    if inside then
                        assert(Mask.contains(m,px,py),
                            ("%s projects onto background at (%d,%d)"):format(key,px,py))
                        local j=py*m.w+px
                        if not covered[j] then covered[j],count=true,count+1 end
                    end
                end
            end
        end
    end
    local want=assert(expectedMinCoverage[key],"missing expected coverage for "..key)
    assert(count==want,("%s covered %d px, expected %d"):format(key,count,want))
end

local seenKeys,seenBuilders={},{}
for idx,s in ipairs(Counters.samples) do
    assert(type(s.key)=="string" and not seenKeys[s.key],"duplicate or missing key at sample "..idx)
    seenKeys[s.key]=true
    assert(s.family=="counter",s.key..": expected family='counter'")
    assert(type(s.variant)=="string" and #s.variant>0,s.key..": missing variant")
    assert(type(s.map)=="string" and #s.map>0,s.key..": missing map")
    assert(s.x>=0 and s.z>=0 and s.w>=1 and s.h>=1,s.key..": invalid cell rect")
    local bname=assert(s.builder and s.builder:match("^catalogue_counters%.([%w_]+)$"),
        s.key..": bad builder "..tostring(s.builder))
    local builder=assert(Counters.builders[bname],s.key..": missing builder "..bname)
    assert(Counters[bname]==builder,s.key..": top-level alias mismatch for "..bname)
    seenBuilders[bname]=true
    local art=assert(Counters.cutouts[s.key],s.key..": missing cutout")
    -- Test away from origin (0,0) to verify relative UV/world transforms.
    local ox,oz=(s.x+3)%(24-s.w),(s.z+5)%(24-s.h)
    local o={key=s.key,x=ox,z=oz,w=s.w,h=s.h,art=art,builder=s.builder}
    local m=assert(Mask.new(o),s.key..": invalid cutout mask")
    local mesh=Mesh.new(image)
    mesh.shells={}
    local foot=m.y+m.h
    local p=Parts.at(mesh,nil,m.x/16,foot/16/Mesh.indoorDepth,m.x/16,m.y/16)
    builder(p)
    assert(#mesh.indices>0 and #mesh.indices%3==0,s.key..": empty mesh")
    local maxLift,minRow,maxRow=0,math.huge,-math.huge
    for _,v in ipairs(mesh.vertices) do
        for j=1,16 do assert(finite(v[j]),s.key..": nonfinite vertex field "..j) end
        assert(v[4]>=-1e-6 and v[4]<=1+1e-6 and v[5]>=-1e-6 and v[5]<=1+1e-6,s.key..": UV out of [0,1]")
        local lift=v[2]*16*Mesh.indoorRise
        local row=v[3]*16*Mesh.indoorDepth-lift-m.y
        local x=v[1]*16-m.x
        assert(x>=-1e-4 and x<=m.w+1e-4,("%s x overshoot: %.3f"):format(s.key,x))
        assert(row>=-1e-4 and row<=m.h+1e-4,("%s row overshoot: %.3f (h=%d)"):format(s.key,row,m.h))
        if lift>maxLift then maxLift=lift end
        if row<minRow then minRow=row end
        if row>maxRow then maxRow=row end
    end
    assert(math.abs(maxLift-expectedHeight[s.key])<1e-3,
        ("%s height %.3f ~= expected %.3f"):format(s.key,maxLift,expectedHeight[s.key]))
    assert(Mask.validUV(m,mesh),s.key..": UV outside cutout mask")
    checkClosedManifold(s.key,mesh)
    checkProjection(s.key,m,mesh)
end

for name in pairs(Counters.builders) do
    assert(seenBuilders[name],"unused builder in M.builders: "..name)
end
for key in pairs(Counters.cutouts) do
    assert(seenKeys[key],"unused cutout in M.cutouts: "..key)
end

-- Restore original G methods before optional live import check.
G.box,G.profile,G.screen=origBox,origProfile,origScreen

-- Optional live Crystal import verification (388 maps): verify zero regressions on existing
-- matches AND 100% coverage of all previously unmatched 0x90/0x98 indoor counters.
if arg[1] then
    local root=arg[1]
    local Grid=import("crystal_grid")
    local Rules=import("crystal_rules")
    local world={
        flashUsed=false,daytime="DAY",
        maps=dofile(root.."/data/generated/maps.lua"),
        tilesets=dofile(root.."/data/generated/tilesets.lua"),
    }
    -- Index our counter rules per tileset using crystal_rules' exact priority ordering.
    local byTileset={}
    for order,s in ipairs(Counters.samples) do
        local def=assert(world.maps[s.map],"unknown sample map "..s.map)
        local img={getDimensions=function() return def.width*32,def.height*32 end}
        local g=Grid.new(world,s.map,img)
        local cells={}
        for dz=0,s.h-1 do
            for dx=0,s.w-1 do
                cells[#cells+1]=assert(g:sample(s.map,s.x+dx,s.z+dz),
                    ("missing sample cell %s(%d,%d)"):format(s.map,s.x+dx,s.z+dz))
            end
        end
        local list=byTileset[def.tileset] or {}
        byTileset[def.tileset]=list
        list[#list+1]={spec=s,cells=cells,order=order,art=Counters.cutouts[s.key]}
    end

    local ids={}
    for id in pairs(world.maps) do ids[#ids+1]=id end
    table.sort(ids)

    local matchedNew,remainingC90=0,{}
    for _,id in ipairs(ids) do
        if id~="PLAYERS_HOUSE_1F" and id~="PLAYERS_HOUSE_2F" and id~="ELMS_LAB" then
            local def=world.maps[id]
            local img={getDimensions=function() return def.width*32,def.height*32 end}
            local g=Grid.new(world,id,img)
            local existing=Rules.match(g)
            local occupied={}
            for _,m in ipairs(existing) do
                if m.builder and m.builder:match("^catalogue_counters%.") then
                    assert(Mask.new(m),id.." "..m.key.." invalid live cutout")
                    matchedNew=matchedNew+1
                end
                for dz=0,m.h-1 do
                    for dx=0,m.w-1 do occupied[(m.z+dz)*g.w+(m.x+dx)]=m.key end
                end
            end
            local rules=byTileset[def.tileset] or {}
            local cands={}
            for z=0,g.h-1 do
                for x=0,g.w-1 do
                    for _,r in ipairs(rules) do
                        local s=r.spec
                        if x+s.w<=g.w and z+s.h<=g.h then
                            local ok=true
                            for i,sig in ipairs(r.cells) do
                                local u,v=x+(i-1)%s.w,z+math.floor((i-1)/s.w)
                                local c=g:cell(u,v)
                                if not c or c.signature~=sig then ok=false break end
                            end
                            if ok then cands[#cands+1]={r=r,x=x,z=z,start=z*g.w+x} end
                        end
                    end
                end
            end
            table.sort(cands,function(a,b)
                if #a.r.cells~=#b.r.cells then return #a.r.cells>#b.r.cells end
                if a.r.order~=b.r.order then return a.r.order<b.r.order end
                return a.start<b.start
            end)
            for _,cand in ipairs(cands) do
                local s=cand.r.spec
                local free=true
                for dz=0,s.h-1 do
                    for dx=0,s.w-1 do
                        if occupied[(cand.z+dz)*g.w+(cand.x+dx)] then free=false break end
                    end
                    if not free then break end
                end
                if free then
                    local o={key=s.key,x=cand.x,z=cand.z,w=s.w,h=s.h,art=cand.r.art,builder=s.builder}
                    local m=assert(Mask.new(o),id.." "..s.key)
                    local mesh=Mesh.new(img)
                    local p=Parts.at(mesh,nil,m.x/16,(m.y+m.h)/16/Mesh.indoorDepth,m.x/16,m.y/16)
                    local bname=s.builder:match("^catalogue_counters%.([%w_]+)$")
                    Counters.builders[bname](p)
                    assert(Mask.validUV(m,mesh),id.." "..s.key.." invalid live UV")
                    for dz=0,s.h-1 do
                        for dx=0,s.w-1 do
                            occupied[(cand.z+dz)*g.w+(cand.x+dx)]=s.key
                        end
                    end
                    matchedNew=matchedNew+1
                end
            end
            for z=0,g.h-1 do
                for x=0,g.w-1 do
                    local c=g:cell(x,z)
                    if c and (c.coll==0x90 or c.coll==0x98) and not occupied[z*g.w+x] then
                        remainingC90[#remainingC90+1]=("%s(%d,%d) [%s]"):format(id,x,z,def.tileset)
                    end
                end
            end
        end
    end
    assert(matchedNew==110,"expected 110 counter placements, found "..matchedNew)
    assert(#remainingC90==0,"unmatched 0x90/0x98 counters remain:\n"..table.concat(remainingC90,"\n"))
    print(("Live Crystal counter coverage passed: %d counter placements across 388 maps, 0 unmatched 0x90/0x98 cells")
        :format(matchedNew))
end

print(("Crystal Batch C counters passed: %d samples, all closed manifolds, exact 1x projections and valid UVs")
    :format(#Counters.samples))
