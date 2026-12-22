local mesh=assert(loadfile("mods/papermon/mesh.lua"))()
local Camera=assert(loadfile("mods/papermon/camera.lua"))({},function(name)
    assert(name=="mesh")
    return mesh
end)
local function near(a,b) return math.abs(a-b)<1e-8 end

-- Even at the far end of the perspective cone an actor casting light
-- or reflected at the edge needs its pose loaded before it is on screen.
do
    local grid={outdoor=true}
    for level=1,3 do
        for _,span in ipairs({{15,10},{18,9.35},{15,20},{32,18}}) do
            local w,h=unpack(span)
            local b=Camera.actorBounds(grid,0,0,w,h)
            local cam=Camera.new(grid,level,1,h)
            for x=-math.ceil(w),math.ceil(w) do
                for z=-math.ceil(h*2),math.ceil(h*2) do
                    if x<b.minX or x>b.maxX or z<b.minZ or z>b.maxZ then
                        for _,edge in ipairs({-1,1}) do
                            local function outside(px,y,pz)
                                local u,v=Camera.project(cam,px,y,pz)
                                assert(math.abs(u)>w/2 or v< -h*cam.originY or v>h*(1-cam.originY),
                                    "actor culling clipped a pose, reflection or shadow")
                            end
                            local px,pz=x+.5+edge,z+.78
                            outside(px,0,pz)
                            outside(px,3.5,pz)
                            outside(px,-3.5,pz)
                            outside(px+3.5*.84,0,pz-3.5*.48)
                        end
                    end
                end
            end
        end
    end
end
print("Verified actor culling bounds in every camera")
