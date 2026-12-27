-- Exercise the CPU selection and the vertex shader's corresponding lookup.
local modules={}
local function import(name)
    if not modules[name] then
        local chunk=assert(loadfile("mods/papermon/"..name..".lua"))
        setfenv(chunk,setmetatable({love={graphics={}},require=function() return {} end},{__index=_G}))
        modules[name]=chunk({},import)
    end
    return modules[name]
end
local lawn,art=import("lawn"),import("art")
local c={mid=8,pair="general",plate=2}
local gpu={drawInstanced=true,getSupported=function() return {instancing=true} end}
assert(lawn.select({mapId="FR_ROUTE_1"},gpu)==lawn.place)
assert(not lawn.select({mapId="FR_ROUTE_1"},{}))
assert(not lawn.select({mapId="FR_ROUTE_1",overlook=true},gpu))
assert(not lawn.select({mapId="CRYSTAL_ROUTE_1"},gpu))
assert(not lawn.select({mapId="FR_ROUTE_1"},{drawInstanced=true,getSupported=function() return {instancing=false} end}))
local function field(x,z,dx,dz,mask,small)
    local g={building={},key=function() return 1 end,x0=-100,z0=-70,originX=dx,originZ=dz,lift=2,at=function() return c end}
    g.mapId="FR_ROUTE_1"
    local place=assert(lawn.select(g,gpu,small))
    place(g,x,z,c,mask)
    if not g.instances then return end
    local build=g.instanceOrder[1]
    return g.instances[build],build
end
local rows,build=field(-4,6,0,0)
local model={vertices={},indices={}}
build(model)
assert(model.fieldOnly and #model.vertices==240 and #model.indices==432)
assert(#rows==3 and rows[1][2]==2)
local other=field(8,11,-12,-5)
for i,r in ipairs(rows) do
    assert(r[4]==other[i][4] and r[8]==16777215 and r[9]==16777215)
end
assert(not field(0,0,0,0,{}))
local t={}
art.tile=function() return t end
art.pixel=function(_,_,x,y)
    if y==3 then return 0x123456 end -- overprint
    if x==7 then return 0x42b58c end
    return x<11 and 0x73cea5 or 0xa5e6c5
end
local g={sources={}}
assert(not art.lawnMask(g,{pair="building",mid=0x2a5}))
local green=art.lawnMask(g,{pair="general__rom_082d4b3c",mid=0x2a5})
assert(green[7] and not green[11] and not green[48] and not green[39])
-- Exercise both layouts against the same cached mask. A single ES
-- instance replaces three desktop bands without leaking across the path.
local phone,smallBuild=field(-4,6,0,0,nil,true)
local smallModel={vertices={},indices={}}
smallBuild(smallModel)
assert(smallModel.fieldOnly and #smallModel.vertices==144 and #smallModel.indices==144)
assert(#phone==1 and phone[1][2]==2 and phone[1][8]==16777215 and phone[1][9]==16777215)
assert(phone[1][4]==field(8,11,-12,-5,nil,true)[1][4])
assert(not field(0,0,0,0,{},true))
local function checkMask(shape,small)
    local phases={}
    for x=-100,100 do
        local partial=field(x,0,0,0,green,small)
        for _,r in ipairs(partial) do
            phases[r[4]]=true
            for i,v in ipairs(shape.vertices) do
                assert(v[9]==41 and v[2]<.5 and (v[2]>0 or v[15]==0))
                if (v[4]*r[8]+v[5]*r[9])%1>=.5 then
                    local root=(v[13]+v[14]*r[4])%1
                    local depth=v[3]
                    if small then depth=(depth+math.floor(r[4]*16)/16)%1 end
                    local h=math.floor((r[3]+depth)*16)
                    for _,wind in ipairs({-1.25,1.25}) do
                        local col=math.floor(16*(v[1]-v[13]+root+v[15]*wind))
                        assert(col>=0 and col<11 and green[h*16+col],i)
                    end
                end
            end
        end
    end
    local count=0
    for _ in pairs(phases) do count=count+1 end
    assert(count==32)
end
checkMask(model,false)
checkMask(smallModel,true)
print("Standing lawn geometry, world phase, elevation, masks, motion bounds and fallback passed")

-- Exercise the floor path for Viridian Forest. The original metatile
-- is a tree or a roof, but the floor actually uses the plain lawn swatch.
local Mesh=import("mesh")
local function floorTest(mid,beh,building,warp,dx,landing)
    local cell={mid=mid,pair="general__rom_082d4dc4",beh=beh,landing=landing}
    local grid={x0=0,z0=0,x1=40,originX=0,originZ=0,building={[1]=building},sward=lawn.place,
        key=function() return 1 end,behavior=function(_,x,z) return z==62 and x==warp and 0x65 or 0 end,
        at=function(_,x) if x==29 then return cell end end}
    local m=Mesh.new({getDimensions=function() return 800,1200 end})
    m.lawnGrid=grid
    for _=1,2 do m:floor(29,63,1,1,0,41+dx,0) end
    return grid.instances and grid.instances[build]
end
local house={z=69,d=7,back={z=63}}
assert(#floorTest(0x288,0,nil,nil,2)==3)
assert(not floorTest(0x288,0,nil,nil,0))
assert(not floorTest(13,2,nil,nil,2))
assert(not floorTest(0x2f7,0,nil,nil,2,true))
assert(not floorTest(0x45,0,house,29,2))
assert(not floorTest(0x45,0,{z=60,d=7},nil,2))
for _,x in ipairs({27,28,30,31}) do
    local strip=floorTest(0x45,0,house,x,2)
    assert(#strip<=2)
    for _,r in ipairs(strip) do for _,v in ipairs(model.vertices) do
        if (v[4]*r[8]+v[5]*r[9])%1>=.5 then
            local u=16*((v[13]+v[14]*r[4])%1+v[1]-v[13])
            assert(x~=28 or u>=12)
            assert(x~=30 or u<4)
            assert(r[3]+v[3]<63+6/16)
        end
    end end
end
print("Canopy underlay, rear wall and gate landing passed")
