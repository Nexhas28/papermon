-- Poses in between. The Black and White sprites hold each pose for about a
-- tenth of a second. This works out how each part of a pose moves to the next
-- one, so the sprite can move between the original poses.
local mod=...
local G=love.graphics
local T={}
local size,levels=128,4
local shaders,grid
local curShader=false

local function releaseObj(o)
    if o and o.release then o:release() end
end

local function makePass(sh)
    return {
        sh=sh,
        hSize=sh:hasUniform("size"),hHere=sh:hasUniform("here"),hThere=sh:hasUniform("there"),
        hGain=sh:hasUniform("gain"),hStride=sh:hasUniform("stride"),hStill=sh:hasUniform("still"),
        hTogether=sh:hasUniform("together"),hBack=sh:hasUniform("back"),
        hFlow=sh:hasUniform("flow"),hPart=sh:hasUniform("part"),
    }
end

local function setup()
    if shaders then return end
    local code=assert(mod:read("tween.glsl"))
    local set={}
    local ok,err=pcall(function()
        for name,head in pairs({
            look="#define REACH 3\n",search="#define REACH 2\n",refine="#define REACH 1\n",
            spread="#define REACH 1\n#define SPREAD\n",trust="#define TRUST\n",mend="#define MEND\n",move="#define MOVE\n",
        }) do set[name]=makePass(G.newShader(head..code)) end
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
    end)
    if not ok then
        for _,p in pairs(set) do releaseObj(p.sh) end
        releaseObj(grid);grid=nil
        error(err,0)
    end
    shaders=set
    curShader=false
end

function T.dispose()
    if shaders then
        for _,p in pairs(shaders) do releaseObj(p.sh) end
        shaders=nil
    end
    releaseObj(grid);grid=nil
    curShader=false
end

local function useShader(sh)
    if curShader~=sh then
        G.setShader(sh)
        curShader=sh
    end
end

function T.pose(s)
    local c=G.newCanvas(s or size,s or size,{dpiscale=1})
    c:setFilter("linear","linear")
    return c
end

-- A side solves only one move at a time. The smaller copies can live
-- with the solver instead of taking up six extra canvases per saved move.
local function pyramid(own)
    local pose={}
    for i=2,levels do pose[i]=own(T.pose(size/2^(i-1))) end
    return pose
end
local function shrink(pose,image)
    pose[1]=image
    for i=2,levels do
        G.setCanvas(pose[i])
        G.draw(pose[i-1],0,0,0,.5,.5)
    end
end

local function passSeek(p,to,from,here,there,gain,stride,still,together)
    local sh=p.sh
    local w=to:getWidth()
    G.setCanvas(to)
    useShader(sh)
    if p.vSize~=w then if p.hSize then sh:send("size",w) end;p.vSize=w end
    if p.vHere~=here then if p.hHere then sh:send("here",here) end;p.vHere=here end
    if p.vThere~=there then if p.hThere then sh:send("there",there) end;p.vThere=there end
    if p.vGain~=gain then if p.hGain then sh:send("gain",gain) end;p.vGain=gain end
    if p.vStride~=stride then if p.hStride then sh:send("stride",stride) end;p.vStride=stride end
    if p.vStill~=still then if p.hStill then sh:send("still",still) end;p.vStill=still end
    if p.vTogether~=together then if p.hTogether then sh:send("together",together) end;p.vTogether=together end
    local s=w/from:getWidth()
    G.draw(from,0,0,0,s,s)
end

local function passTrust(to,from,here,there,back)
    local p=shaders.trust
    local sh=p.sh
    local w=to:getWidth()
    G.setCanvas(to)
    useShader(sh)
    if p.vSize~=w then if p.hSize then sh:send("size",w) end;p.vSize=w end
    if p.vHere~=here then if p.hHere then sh:send("here",here) end;p.vHere=here end
    if p.vThere~=there then if p.hThere then sh:send("there",there) end;p.vThere=there end
    if p.vBack~=back then if p.hBack then sh:send("back",back) end;p.vBack=back end
    local s=w/from:getWidth()
    G.draw(from,0,0,0,s,s)
end

local function passMend(to,from,stride)
    local p=shaders.mend
    local sh=p.sh
    local w=to:getWidth()
    G.setCanvas(to)
    useShader(sh)
    if p.vSize~=w then if p.hSize then sh:send("size",w) end;p.vSize=w end
    if p.vStride~=stride then if p.hStride then sh:send("stride",stride) end;p.vStride=stride end
    local s=w/from:getWidth()
    G.draw(from,0,0,0,s,s)
end

-- How much a move costs for its length, and for leaving its neighbours.
local plain,loose=.01,.06
-- The way from every part of `here` to its place in `there`, first for small
-- copies of both and then for larger ones.
local function seek(ladder,here,there,out,rest)
    local flow
    local shLook,shSearch,shSpread,shRefine=shaders.look,shaders.search,shaders.spread,shaders.refine
    for i=levels,1,-1 do
        local step=ladder[i]
        local a,b=step[1],step[2]
        local hi,ti=here[i],there[i]
        local scale=2^(i-2)
        local still,together=plain*scale,loose*scale
        if i==levels then
            G.setCanvas(a)
            G.clear(0,0,0,0)
            passSeek(shLook,b,a,hi,ti,1,1,still,0)
        else
            passSeek(shSearch,b,flow,hi,ti,2,1,still,together)
        end
        a,b=b,a
        passSeek(shSpread,b,a,hi,ti,1,2,still,together); a,b=b,a
        passSeek(shSpread,b,a,hi,ti,1,1,still,together); a,b=b,a
        passSeek(shRefine,b,a,hi,ti,1,1,still,together); a,b=b,a
        passSeek(shSpread,b,a,hi,ti,1,2,still,together); a,b=b,a
        passSeek(shSpread,b,a,hi,ti,1,1,still,together); a,b=b,a
        if i==1 then
            passSeek(shRefine,b,a,hi,ti,1,.5,still,together); a=b
        end
        flow=a
        curShader=false
        rest()
    end
    G.setShader()
    curShader=nil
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
    local a=canvas(size,"linear",format)
    local ok,b=pcall(canvas,size,"linear",format)
    if not ok then releaseObj(a);error(b,0) end
    return {a,b}
end

-- Returns a function that works out the ways between two poses, and a release
-- callback for its working canvases. It calls rest() now and then, where the
-- work can wait for the next picture.
function T.solver()
    setup()
    local owned={}
    local function own(o) owned[#owned+1]=o;return o end
    local function releaseAll()
        for i=#owned,1,-1 do releaseObj(owned[i]);owned[i]=nil end
    end
    local a,b,raw,work,spare,ladder
    local ok,err=pcall(function()
        a,b=pyramid(own),pyramid(own)
        raw={own(canvas(size,"nearest")),own(canvas(size,"nearest"))}
        work,spare=own(canvas(size,"linear")),own(canvas(size,"linear"))
        -- Two flows for each size, to read from one and write to the other.
        ladder={}
        for i=1,levels do
            ladder[i]={own(canvas(size/2^(i-1),"nearest")),own(canvas(size/2^(i-1),"nearest"))}
        end
    end)
    if not ok then releaseAll();error(err,0) end
    local strides={1,2,4,8,4,2,1,1}
    local nStrides=#strides
    local function solve(from,to,ways,rest)
        curShader=false
        shrink(a,from)
        shrink(b,to)
        seek(ladder,a,b,raw[1],rest)
        seek(ladder,b,a,raw[2],rest)
        for i=1,2 do
            local here,there=i==1 and a or b,i==1 and b or a
            passTrust(work,raw[i],here[1],there[1],raw[3-i])
            for j=1,nStrides do
                passMend(j==nStrides and ways[i] or spare,work,strides[j])
                work,spare=spare,work
            end
        end
        curShader=false
    end
    return solve,releaseAll
end

-- Draw the sprite on its way from a to b, in the pixels of the poses. The
-- first half shows the old pose on its way, the second half the new one.
function T.draw(a,b,ways,t,topRow)
    local first=t<.5
    local pose=first and a or b
    if t<=0 or t>=1 then
        pose:setFilter("nearest","nearest")
        G.draw(pose)
        pose:setFilter("linear","linear")
        return
    end
    local p=shaders.move
    local sh=p.sh
    local flow=ways[first and 1 or 2]
    local part=first and t or 1-t
    G.setShader(sh)
    if p.vFlow~=flow then if p.hFlow then sh:send("flow",flow) end;p.vFlow=flow end
    if p.vHere~=pose then if p.hHere then sh:send("here",pose) end;p.vHere=pose end
    if p.vSize~=size then if p.hSize then sh:send("size",size) end;p.vSize=size end
    if p.vPart~=part then if p.hPart then sh:send("part",part) end;p.vPart=part end
    grid:setTexture(pose)
    if grid.setDrawRange then
        local y0=topRow and topRow>0 and topRow<size and topRow or 0
        grid:setDrawRange(y0*size*6+1,(size-y0)*size*6)
    end
    pose:setFilter("nearest","nearest")
    G.draw(grid)
    pose:setFilter("linear","linear")
    G.setShader()
end
return T
