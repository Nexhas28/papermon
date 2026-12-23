-- Poses in between. The Black and White sprites hold each pose for about a
-- tenth of a second. This works out how each part of a pose moves to the next
-- one, so the sprite can move between the original poses.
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
        vertices[n+1],vertices[n+2]={x,y,u,v},{x+1,y,u,v}
        vertices[n+3],vertices[n+4]={x+1,y+1,u,v},{x,y+1,u,v}
        local i=#map
        map[i+1],map[i+2],map[i+3]=n+1,n+2,n+3
        map[i+4],map[i+5],map[i+6]=n+1,n+3,n+4
    end end
    grid=G.newMesh(vertices,"triangles","static")
    grid:setVertexMap(map)
    shaders=set
end

local function send(shader,values)
    for key,value in pairs(values) do if shader:hasUniform(key) then shader:send(key,value) end end
end

function T.pose(s)
    local c=G.newCanvas(s or size,s or size,{dpiscale=1})
    c:setFilter("linear","linear")
    return c
end

-- A side solves only one move at a time. The smaller copies can live
-- with the solver instead of taking up six extra canvases per saved move.
local function pyramid()
    local pose={}
    for i=2,levels do pose[i]=T.pose(size/2^(i-1)) end
    return pose
end
local function shrink(pose,image)
    pose[1]=image
    for i=2,levels do
        G.setCanvas(pose[i])
        G.draw(pose[i-1],0,0,0,.5,.5)
    end
end

local function pass(name,to,from,values)
    G.setCanvas(to)
    G.setShader(shaders[name])
    values.size=to:getWidth()
    send(shaders[name],values)
    local s=to:getWidth()/from:getWidth()
    G.draw(from,0,0,0,s,s)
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
            G.setCanvas(a)
            G.clear(0,0,0,0)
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
    G.setShader()
    G.setCanvas(out)
    G.draw(flow)
end

local function canvas(s,filter,format)
    local c=G.newCanvas(s,s,{format=format or "rgba16f",dpiscale=1})
    c:setFilter(filter,filter)
    return c
end
-- Once a move is finished only its X and Y offsets matter. Keep at most
-- 12 MiB of these per side, including the way back.
local compact=G.getCanvasFormats().rg16f
T.capacity=compact and 96 or 48
function T.ways()
    local format=compact and "rg16f" or "rgba16f"
    return {canvas(size,"linear",format),canvas(size,"linear",format)}
end

-- Returns a function that works out the ways between two poses. It calls
-- rest() now and then, where the work can wait for the next picture.
function T.solver()
    setup()
    local a,b=pyramid(),pyramid()
    local raw={canvas(size,"nearest"),canvas(size,"nearest")}
    local work,spare=canvas(size,"linear"),canvas(size,"linear")
    local strides={1,2,4,8,4,2,1,1}
    -- Two flows for each size, to read from one and write to the other.
    local ladder={}
    for i=1,levels do ladder[i]={canvas(size/2^(i-1),"nearest"),canvas(size/2^(i-1),"nearest")} end
    return function(from,to,ways,rest)
        shrink(a,from)
        shrink(b,to)
        seek(ladder,a,b,raw[1],rest)
        seek(ladder,b,a,raw[2],rest)
        for i=1,2 do
            local here,there=i==1 and a or b,i==1 and b or a
            pass("trust",work,raw[i],{here=here[1],there=there[1],back=raw[3-i]})
            for j,stride in ipairs(strides) do
                pass("mend",j==#strides and ways[i] or spare,work,{stride=stride})
                work,spare=spare,work
            end
        end
    end
end

-- Draw the sprite on its way from a to b, in the pixels of the poses. The
-- first half shows the old pose on its way, the second half the new one.
function T.draw(a,b,ways,t)
    local first=t<.5
    local pose=first and a or b
    if t==0 then
        pose:setFilter("nearest","nearest")
        G.draw(pose)
        pose:setFilter("linear","linear")
        return
    end
    G.setShader(shaders.move)
    send(shaders.move,{flow=ways[first and 1 or 2],here=pose,size=size,part=first and t or 1-t})
    grid:setTexture(pose)
    pose:setFilter("nearest","nearest")
    G.draw(grid)
    pose:setFilter("linear","linear")
    G.setShader()
end
return T
