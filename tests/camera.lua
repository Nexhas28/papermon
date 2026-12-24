local mesh=assert(loadfile("mods/papermon/mesh.lua"))()
local Camera=assert(loadfile("mods/papermon/camera.lua"))({},function(name)
    assert(name=="mesh")
    return mesh
end)
local function near(a,b) return math.abs(a-b)<1e-8 end

-- Each 60 Hz simulation tick presents two evenly spaced poses at 120 Hz.
-- Fractional motion must stay local to the render, even across a map edge.
do
    for _,frames in ipairs({2,4,8,16}) do
        for _,delta in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
            local dx,dy=unpack(delta)
            local p={cellX=0,cellY=0,targetX=dx,targetY=dy,stepFrames=frames,moving=true}
            for tick=0,frames-1 do
                p.progress,p.px,p.py=tick,dx*tick*16/frames,dy*tick*16/frames
                for _,phase in ipairs({0,.5,1,1.3}) do
                    local x,y=Camera.substep(p,phase)
                    local travel=(tick+math.min(phase,1))*16/frames
                    assert(p.px+x==dx*travel and p.py+y==dy*travel)
                    assert(p.px==dx*tick*16/frames and p.py==dy*tick*16/frames and p.progress==tick)
                end
            end
        end
    end
    local p={cellX=3,cellY=2,targetX=4,targetY=2,stepFrames=16,moving=true,progress=4,px=52,py=32}
    for key,value in pairs({moving=false,jumping=true,jumpArc={},targetX=6,targetY=3,
        progress=16,stepFrames=11,px=53,surfHopping=true,dismounting=true,spinning=true}) do
        local old=p[key]
        p[key]=value
        local x,y=Camera.substep(p,.5)
        assert(x==0 and y==0,"unexpected interpolation for "..key)
        p[key]=old
    end
end

-- The first outdoor draw can prepare the reveal behind the scenes. The
-- lens must still receive a closed cutout until the player reaches a tree.
do
    local host={isVisible=function() return true end,flashRadius=function() end}
    local source=assert(loadfile("mods/papermon/focus.lua"))
    setfenv(source,setmetatable({require=function() return host end},{__index=_G}))
    local target={}
    local targets={fit=function() return target end}
    local Focus=source({},function(name) return name=="camera" and Camera or targets end)
    local g={outdoor=true,actorSurface=function() return 0 end}
    function g:at(x,z)
        if x==14 and z==70 then return {obstacle=true} end
    end
    local cam=Camera.new(g,1,16,20)
    local side
    local shader={send=function(_,key,v) if key=="cutout" then side=v[3] end end}
    local function step(x,warm)
        local p={x+.5,69.78}
        local frame=Focus.project(g,cam,p,p,480,320,warm)
        Focus.send(shader,frame,true,cam)
        return frame.target
    end
    assert(not step(12.5,false) and side==0,"unexpected reveal on a clear view")
    assert(step(12.5,true)==target and side==0,"warmup revealed the player")
    assert(not step(12.5,true) and side==0,"repeated reveal warmup")
    assert(step(12.75,true)==target and side>0,"missing reveal behind a tree")
    assert(not step(12.5,true) and side==0,"reveal stayed open")
end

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
