local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Caves=import("crystal_caves")
local function grid(set,w,h)
    local g={tilesetId=set,w=w,h=h,image={getDimensions=function() return w*16,h*16 end},cells={}}
    function g:cell(x,z) return self.cells[z*w+x] end
    for i=0,w*h-1 do g.cells[i]={tiles={22,22,22,22},coll=0} end
    return g
end

local function build(g)
    local s=Caves.build(g,{})
    assert(s.ground(23.75)==23.75 and s.camera=="follow" and s.edge=="cave")
    for _,m in ipairs({s.base,s.front}) do
        assert(m.texture==g.image and #m.indices%3==0)
        for _,i in ipairs(m.indices) do assert(m.vertices[i]) end
        for _,v in ipairs(m.vertices) do
            for _,n in ipairs(v) do assert(math.abs(n)<math.huge) end
            assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1)
        end
    end
    local depth,last=0,0
    for _,r in ipairs(s.ranges) do
        assert(r.footPx>depth and r.endIndex>last and r.endIndex%3==0)
        depth,last=r.footPx,r.endIndex
    end
    assert(last==#s.front.indices)
    return s
end

-- L-shaped wall. Both end caps, the inward corner and the step between
-- unequal shoulders must all have side area; no faces in the missing cell.
local corner=grid(24,2,2)
for i=0,2 do corner.cells[i].coll=7 end
local scene=build(corner)
assert(#scene.ranges==2 and #scene.base.indices==6)
local sides={}
for _,v in ipairs(scene.front.vertices) do
    assert(v[1]<=1 or v[3]<=1)
    if math.abs(v[6])>.99 then sides[v[1]]=true end
end
assert(sides[0] and sides[1] and sides[2])
local function floorOnly(g)
    local s=build(g)
    assert(#s.front.indices==0 and #s.base.vertices==4*g.w*g.h)
    for _,v in ipairs(s.base.vertices) do
        assert(v[2]==0 and math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6)
    end
end
for _,id in ipairs({24,29,30}) do
    local codes={0,0x60,0x70,0x71,0x72,0x7a,0x7b,0x23,0x2b,0x29,0x24,0x2c,0x30,0x33,0x3b,0xa0,0xb2,0xff}
    local g=grid(id,#codes+1,1)
    g.def={objects={{x=0,y=0,sprite="BOULDER"}}}
    for i,code in ipairs(codes) do g.cells[i-1].coll=code end
    local exit=g.cells[#codes]
    exit.coll,exit.warp=7,{index=1}
    floorOnly(g)
    exit.warp=nil
    local s=build(g)
    assert(#s.front.indices>0 and #s.base.indices==#codes*6)
    for _,v in ipairs(s.front.vertices) do assert(v[1]>=#codes and v[4]*g.w>=#codes-1e-6) end
end
for _,id in ipairs({26,32,33,34,35,36}) do
    local g=grid(id,3,2)
    g.cells[0]={coll=7,tiles={14,15,30,31}}
    g.cells[3]={coll=7,tiles={46,47,62,63}}
    g.cells[1]={coll=7,tiles={6,6,26,27}}
    g.cells[2]={coll=0,tiles={136,137,152,153}}
    g.cells[4].coll,g.cells[5].coll=0x60,0x7b
    local s=build(g)
    assert(#s.base.indices==18 and #s.ranges==2 and s.ranges[2].footPx==32)
    local peak=0
    for _,v in ipairs(s.front.vertices) do
        peak=math.max(peak,v[2])
        assert(v[1]<=2 and (v[1]<=1 or v[3]<=1))
    end
    assert(peak>1)
    g.cells[3].warp={}
    for _,v in ipairs(build(g).front.vertices) do assert(v[3]<=1) end
end
print("Crystal cave clearance, corners and carvings passed")

-- Stone levels are distinct floor artwork, even when the darker ground
-- starts at a cliff. No baked darkening should be added to either swatch.
for _,id in ipairs({24,30,29,26,34}) do
    local g=grid(id,3,2)
    g.cells[0]={coll=7,tiles={12,13,28,29}}
    g.cells[3].tiles=({[26]={12,17,3,12},[34]={136,137,152,153},[29]={25,155,154,25}})[id] or {1,1,1,1}
    g.cells[4]={coll=0xb2,tiles={36,36,22,22}}
    g.cells[5]={coll=0x72,tiles={40,41,56,57},warp={}}
    local s=build(g)
    assert(#s.base.vertices==20)
    for _,v in ipairs(s.base.vertices) do
        assert(v[2]==0 and v[10]==1 and v[11]==1 and v[12]==1,"baked floor shading")
        assert(math.abs(v[4]*g.w-v[1])<1e-6 and math.abs(v[5]*g.h-v[3])<1e-6,"terrain marking changed")
    end
end
print("Crystal stone, cliff, puzzle and ladder floors receive lighting without baked tints")
