-- Standalone geometry and UV tests in the same pixel coordinates as ELMS_LAB.
local module=assert(loadfile("tools/papermon_modules.lua"))({})
local M,Mesh,Parts=module("lab_models"),module("mesh"),module("parts")
local Lab=module("elms_lab")
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local atlas={getDimensions=function() return 160,192 end}
local function near(a,b) return math.abs(a-b)<1e-6 end

-- Check oriented edge balance by position. Panel seams can have several
-- coincident pairs and a different set of UVs on each side.
local function verify(name,x,z,width,span,height,dx,dz)
    local mesh=Mesh.new(atlas)
    M[name](Parts.at(mesh,nil,x/16,z/16,0,0),96,0)
    local edges,points={},{}
    local lo,hi={1e5,1e5,1e5},{-1e5,-1e5,-1e5}
    local function edge(i,j)
        local a,b=points[i],points[j]
        assert(a~=b,name.." collapsed edge")
        local k=math.min(a,b)*#mesh.vertices+math.max(a,b)
        edges[k]=(edges[k] or 0)+(a<b and 1 or -1)
    end
    local ids={}
    for i,v in ipairs(mesh.vertices) do
        local key=("%.6f,%.6f,%.6f"):format(v[1],v[2],v[3])
        ids[key]=ids[key] or i
        points[i]=ids[key]
        for j=1,3 do
            lo[j]=math.min(lo[j],v[j]*16)
            hi[j]=math.max(hi[j],v[j]*16)
        end
        assert(v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1 and v[9]==0,name.." detached from map art")
    end
    assert(near(lo[1],x+(dx or 0)) and near(lo[2],0) and near(lo[3],z+(dz or 0)),name.." misplaced")
    assert(near(hi[1]-lo[1],width) and near(hi[2],height) and near(hi[3]-lo[3],span),name.." wrong dimensions")
    local idx=mesh.indices
    for i=1,#idx,3 do
        local a,b,c=idx[i],idx[i+1],idx[i+2]
        edge(a,b);edge(b,c);edge(c,a)
    end
    for _,count in pairs(edges) do assert(count==0,name.." open or reversed seam") end
    return mesh.vertices
end
local bedZ=48/depth-32
local bed=verify("bed",0,bedZ,32,32,12.5)
verify("counter",96,70/depth-16,48,16/depth,6/rise,0,16-16/depth)
verify("shelves",96,24/depth,64,8/depth,24/rise)
verify("bin",144,64/depth-16,10.96,10.96,(10.5-6*depth)/rise,2.02,4.52)
local rear=verify("computer",32,38/depth-16,32,15/depth,15/rise,0,16-15/depth)
local desk=verify("desk",32,96/depth-16,32,15/depth,18.75/rise,0,16-15/depth)
local function hasScreen(vertices,u,v,w,h)
    for _,p in ipairs(vertices) do
        if near(p[13]*160,u) and near(p[14]*192,v) and near(p[15]*160,u+w)
            and near(p[16]*192,v+h) and p[8]>.99 then return true end
    end
end
assert(hasScreen(rear,36,20,8,5) and hasScreen(desk,52,69,8,4),"Both CRT faces must point into the room")

-- A front-view match alone cannot distinguish a mark on the worktop
-- from a tower. Only the four marked regions may stand above this desk.
local devices={
    {"keyboard",2,14,11,15,1,2},
    {"CRT",2,14,0,11,7,9},
    {"PC",15,21,1,10,5,7},
    {"mouse",17,21,11,15,1,2}
}
local right=0
for _,v in ipairs(rear) do
    local x=v[1]*16-32
    local lift=v[2]*16*rise-7
    local row=v[3]*16*depth-v[2]*16*rise-16
    if lift>1e-6 then
        local found=false
        for _,d in ipairs(devices) do
            if x>=d[2]-1e-6 and x<=d[3]+1e-6 and row>=d[4]-1e-6 and row<=d[5]+1e-6 then
                d.peak=math.max(d.peak or 0,lift)
                found=true
                break
            end
        end
        assert(found,("Unexpected raised part on the PC desk at %.1f,%.1f"):format(x,row))
    end
    if near(v[13]*160,53) and near(v[15]*160,64) and near(v[14]*192,16) and near(v[16]*192,31) then
        assert(near(lift,0) and near(v[7],1),"Right-hand graphic must lie flat on the worktop")
        right=right+1
    end
end
assert(right==4,"Missing uninterrupted right side of the desktop")
for _,d in ipairs(devices) do
    assert(d.peak and d.peak>=d[6]-1e-6 and d.peak<=d[7]+1e-6,d[1].." has the wrong relief")
end
print("Rear desk has a raised CRT, keyboard, PC and mouse with a flat right side")
local tray,rails=0,0
for _,v in ipairs(bed) do
    local x,y,z=v[1]*16,v[2]*16,v[3]*16-bedZ
    if y>0 and z>=M.bedDepth(9) and z<=M.bedDepth(23) then
        if x>=8 and x<=24 then
            assert(near(y,M.bedHeight),"Tilted healing bed")
            assert(near(v[4]*160,x) and near(M.bedDepth(v[5]*192-16),z),"Misaligned tray art")
            tray=tray+1
        elseif y>M.bedHeight+2 then rails=rails+1 end
    end
end
assert(tray>0 and rails>0,"Missing flat tray or raised rails")
local function project(x,z,y) return x*16,z*16*Mesh.indoorDepth-y*16*Mesh.indoorRise,1 end
local _,y,_,vertical=Lab.project(project,14,24,true)
assert(near(y-4*vertical,20) and near(y+12*vertical,36),"Machine lamp or final pair misplaced")
local _,ground=Lab.project(project,14,24,false)
assert(near(ground,24),"Only the active healing effect should follow the tray")
for x=104,136,16 do
    local u,v=Lab.project(project,x,64,false)
    assert(near(u,x) and near(v-12,56),"The painted starter must be centred on the table")
end
print("Crystal lab footprints, closed panels, CRT glass and horizontal healing bed passed")

-- Rasterize the actual placed triangles at native pixel centres. This
-- catches whole-room occlusion and anchor mistakes that local sizes miss.
local masks=assert(loadfile("tests/lab_masks.lua"))()
local expected,actual={},{}
for _,crop in ipairs(masks) do
    for v=0,crop[5]-1 do
        for u=0,crop[4]-1 do
            if masks.pixel(crop,u,v) then
                local k=(crop[3]+v)*160+crop[2]+u
                assert(not expected[k],"Overlapping reference silhouettes")
                expected[k]=crop[1]
            end
        end
    end
end
local function silhouette(mesh)
    local function point(j)
        local a=mesh.vertices[mesh.indices[j]]
        return a[1]*16,(a[3]*depth-a[2]*rise)*16,a
    end
    for i=1,#mesh.indices,3 do
        local x,y,a=point(i)
        local u,v,b=point(i+1)
        local s,t,c=point(i+2)
        -- Omit the floor and the north wall.
        if a[2]+b[2]+c[2]>0 and math.max(a[3],b[3],c[3])>1/depth+1e-6 then
            local function edge(x1,y1,x2,y2,px,py)
                return (x2-x1)*(py-y1)-(y2-y1)*(px-x1)
            end
            if edge(x,y,u,v,s,t)>1e-7 then
                for j=math.floor(math.min(y,v,t)),math.ceil(math.max(y,v,t))-1 do
                    for k=math.floor(math.min(x,u,s)),math.ceil(math.max(x,u,s))-1 do
                        local px,py=k+.5,j+.5
                        if edge(x,y,u,v,px,py)>=-1e-6 and edge(u,v,s,t,px,py)>=-1e-6
                            and edge(s,t,x,y,px,py)>=-1e-6 then
                            assert(k>=0 and k<160 and j>=0 and j<192,"Outside room")
                            actual[j*160+k]=true
                        end
                    end
                end
            end
        end
    end
end
local back,front=Lab.build(atlas)
silhouette(back)
silhouette(front)
local matched=0
for k=0,160*192-1 do
    assert((expected[k]~=nil)==(actual[k]~=nil),
        ("Lab projection mismatch at %d,%d, expected %s"):format(k%160,math.floor(k/160),expected[k] or "background"))
    if expected[k] then matched=matched+1 end
end
assert(matched==9702)
print("Crystal lab projected furniture matches all eight native silhouettes")
