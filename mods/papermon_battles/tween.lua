-- Poses in between. The Black and White sprites hold each pose for about a
-- tenth of a second. This works out how each part of a pose moves to the next
-- one, so that a sprite can move in every picture the screen shows.
local mod=...
local G=love.graphics
local T={}
local size,levels=128,4
local shaders,grid

local function setup()
    if shaders then return end
    local code=assert(mod:read("tween.glsl"))
    local set={}
    for name,head in pairs({
        look="#define REACH 3\n",search="#define REACH 2\n",refine="#define REACH 1\n",
        spread="#define REACH 1\n#define SPREAD\n",trust="#define TRUST\n",mend="#define MEND\n",move="#define MOVE\n",
    }) do set[name]=G.newShader(head..code) end
    local vertices,map={},{}
    for y=0,size-1 do for x=0,size-1 do
        local n,u,v=#vertices,(x+.5)/size,(y+.5)/size
        for _,q in ipairs({{x,y},{x+1,y},{x+1,y+1},{x,y+1}}) do vertices[#vertices+1]={q[1],q[2],u,v} end
        for _,i in ipairs({1,2,3,1,3,4}) do map[#map+1]=n+i end
    end end
    grid=G.newMesh(vertices,"triangles","static")
    grid:setVertexMap(map)
    shaders=set
end

local function send(shader,values)
    for key,value in pairs(values) do if shader:hasUniform(key) then shader:send(key,value) end end
end

-- A pose with smaller copies of itself.
function T.pose()
    local pose={}
    for i=1,levels do
        local s=size/2^(i-1)
        pose[i]=G.newCanvas(s,s,{dpiscale=1})
        pose[i]:setFilter("linear","linear")
    end
    return pose
end
function T.shrink(pose)
    G.push("all")
    G.reset()
    G.setBlendMode("replace","premultiplied")
    for i=2,levels do
        G.setCanvas(pose[i])
        G.draw(pose[i-1],0,0,0,.5,.5)
    end
    G.pop()
end

local function pass(name,to,from,values)
    G.push("all")
    G.reset()
    G.setBlendMode("replace","premultiplied")
    G.setCanvas(to)
    G.setShader(shaders[name])
    values.size=to:getWidth()
    send(shaders[name],values)
    local s=to:getWidth()/from:getWidth()
    G.draw(from,0,0,0,s,s)
    G.pop()
end

-- How much a move costs for its length, and for leaving its neighbours.
local plain,loose=.01,.06
-- The way from every part of `here` to its place in `there`, first for small
-- copies of both and then for larger ones.
local function seek(ladder,here,there,out,rest)
    local flow
    for i=levels,1,-1 do
        local step=ladder[i]
        local a,b=step[1],step[2]
        local function go(name,stride,free)
            pass(name,b,flow or a,{here=here[i],there=there[i],gain=flow and flow~=a and 2 or 1,
                stride=stride,still=plain*2^(i-2),together=free and 0 or loose*2^(i-2)})
            a,b=b,a
            flow=a
        end
        if i==levels then
            G.push("all")
            G.setCanvas(a)
            G.clear(0,0,0,0)
            G.pop()
            go("look",1,true)
        else
            go("search",1)
        end
        go("spread",2)
        go("spread",1)
        go("refine",1)
        go("spread",2)
        go("spread",1)
        if i==1 then go("refine",.5) end
        rest()
    end
    G.push("all")
    G.reset()
    G.setBlendMode("replace","premultiplied")
    G.setCanvas(out)
    G.draw(flow)
    G.pop()
end

local function canvas(s,filter)
    local c=G.newCanvas(s,s,{format="rgba16f",dpiscale=1})
    c:setFilter(filter,filter)
    return c
end
-- Room for the way from one pose to another, and for the way back.
function T.ways() return {canvas(size,"linear"),canvas(size,"linear")} end

-- Returns a function that works out the ways between two poses. It calls
-- rest() now and then, where the work can wait for the next picture.
function T.solver()
    setup()
    local raw={canvas(size,"nearest"),canvas(size,"nearest")}
    local spare=canvas(size,"linear")
    -- Two flows for each size, to read from one and write to the other.
    local ladder={}
    for i=1,levels do ladder[i]={canvas(size/2^(i-1),"nearest"),canvas(size/2^(i-1),"nearest")} end
    return function(a,b,ways,rest)
        seek(ladder,a,b,raw[1],rest)
        seek(ladder,b,a,raw[2],rest)
        for i=1,2 do
            local here,there=i==1 and a or b,i==1 and b or a
            pass("trust",ways[i],raw[i],{here=here[1],there=there[1],back=raw[3-i]})
            for _,stride in ipairs({1,2,4,8,4,2,1,1}) do
                pass("mend",spare,ways[i],{stride=stride})
                ways[i],spare=spare,ways[i]
            end
        end
    end
end

-- Draw the sprite on its way from a to b, in the pixels of the poses. The
-- first half shows the old pose on its way, the second half the new one.
function T.draw(a,b,ways,t)
    local first=t<.5
    local pose=first and a[1] or b[1]
    G.setShader(shaders.move)
    send(shaders.move,{flow=ways[first and 1 or 2],here=pose,size=size,part=first and t or 1-t})
    grid:setTexture(pose)
    pose:setFilter("nearest","nearest")
    G.draw(grid)
    pose:setFilter("linear","linear")
    G.setShader()
end
return T
