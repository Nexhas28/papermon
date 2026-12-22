-- Two offshore silhouettes. The low ledges step down towards the camera,
-- while the taller crag has a near-vertical cleft between its shoulders.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local paint={ice=0xcddeee,blue=0xacbdcd,grey=0x94a4b4,slate=0x7b7b83,ink=0x5a5a73,deep=0x414a6a}

-- Clockwise in plan, starting on the west side. The first loop follows
-- the waterline. Its fourth field shades the wall to the next point.
-- The remaining points are shared low spots inside the fractures.
local split={
    {-7,3,-.6,"slate"},{-5.3,4,-4.2,"grey"},{-2.6,4.7,-5.7,"slate"},{-.1,5.2,-5.8,"ink"},
    {1,6,-6.6,"slate"},{3.1,5.6,-6.4,"ink"},{4.2,4.2,-4.3,"slate"},{6.5,4,-3.3,"ink"},
    {7,3.3,-.4,"ink"},{6.1,2.1,1.8,"slate"},{6.4,1.6,3.7,"ink"},{4.1,1.3,6,"slate"},
    {1.8,1.5,6.6,"ink"},{.5,.9,5.5,"ink"},{-.8,1.2,6.6,"slate"},{-4,1.3,6.4,"ink"},
    {-6,1.4,5,"slate"},{-6.1,1.5,3.6,"ink"},{-6.9,2.3,2.2,"grey"},
    {-3,2.6,2.3},{.3,1.9,3.5},{1.6,4.6,-3.6},{-1.25,3.55,-.5}
}
local crag={
    {-8,3.2,.3,"slate"},{-6.5,4.6,-2.8,"grey"},{-4.2,6,-4.7,"slate"},{-.7,7,-5.5,"ink"},
    {1,8.3,-6.7,"slate"},{4,8,-6.4,"ink"},{5.9,7.2,-4.8,"slate"},{7.6,6,-3.2,"deep"},
    {8,5,.3,"ink"},{6,4,4.2,"deep"},{3,3.6,6.3,"slate"},{.4,4,6.8,"deep"},
    {-.9,3,4.9,"ink"},{-2.3,2.5,6,"slate"},{-5.4,2.1,5.2,"ink"},{-7.5,2.5,3.3,"grey"},
    {-4.4,4.5,1.1},{-1.6,5.6,2.3},{.8,6.2,2.1}
}

-- Inset each ridge towards a point on its sloping crown. Adjacent
-- bevels meet at a common edge, with no walls inside the stone.
local function ridge(s,loop,x,y,z,slope,inset,colour,edges)
    local top={}
    for i,id in ipairs(loop) do
        local v=s.vertices[id]
        local dx,dz=(v[1]-x)*(1-inset),(v[3]-z)*(1-inset)
        top[i]=s:vertex({x+dx,y-slope*dz,z+dz})
    end
    local mid=s:vertex({x,y,z})
    for i,id in ipairs(loop) do
        local j=i%#loop+1
        s:quad(id,top[i],top[j],loop[j],edges[i])
        s:tri(mid,top[j],top[i],colour)
    end
end

local function stone(points)
    local s=G.new()
    local foot={}
    for i,v in ipairs(points) do
        s:vertex(v)
        if v[4] then foot[i]=v end
    end
    local base=s:vertex({0,-.4,0})
    local bottom,lip={},{}
    for i,v in ipairs(foot) do
        bottom[i]=s:vertex({v[1],-.4,v[3]})
        lip[i]=s:vertex({v[1],.72,v[3]})
    end
    for i,v in ipairs(foot) do
        local j=i%#foot+1
        s:tri(base,bottom[i],bottom[j],"deep")
        s:quad(bottom[i],lip[i],lip[j],bottom[j],"ink")
        s:quad(lip[i],i,j,lip[j],v[4])
    end
    if points==split then
        ridge(s,{1,2,3,4,22,23,20,19},-3.1,5.6,-1.7,.25,.24,"ice",{"blue","blue","slate","grey","ink","ink","blue","grey"})
        ridge(s,{4,5,6,7,22},2,7.2,-5.2,.13,.35,"ice",{"grey","blue","slate","slate","grey"})
        ridge(s,{22,7,8,9,10,21,20,23},2.4,4.7,0,.32,.23,"ice",{"ink","blue","grey","slate","grey","slate","slate","grey"})
        ridge(s,{10,11,12,13,14,21},3.4,2.9,4,.26,.32,"ice",{"blue","grey","blue","ink","ink","slate"})
        ridge(s,{21,14,15,16,17,18,19,20},-3.1,2.9,4.6,.24,.31,"ice",{"ink","slate","blue","grey","blue","grey","slate","grey"})
    else
        ridge(s,{1,2,3,4,17},-4.6,6.6,-2.3,.46,.32,"blue",{"grey","blue","slate","grey","slate"})
        ridge(s,{4,5,6,7,19,18,17},.8,9.3,-1.6,.4,.21,"ice",{"grey","blue","slate","blue","slate","grey","grey"})
        ridge(s,{7,8,9,10,11,12,19},4.1,7.2,1.5,.38,.28,"ice",{"slate","ink","deep","ink","grey","slate","grey"})
        ridge(s,{19,12,13,18},-.3,5.8,3.6,.31,.25,"ink",{"slate","deep","deep","deep"})
        ridge(s,{18,13,14,15,16,1,17},-4.5,4.8,3,.32,.32,"ice",{"ink","deep","slate","grey","blue","grey","blue"})
    end
    -- Follow the same broken outline with a narrow strip of live foam.
    -- An isolated model omits the water effect.
    local function foam(i,r)
        local v=foot[i]
        return {v[1]*r/16,.009,v[3]*r/16}
    end
    return function(m,isolated)
        Parts.at(m,nil,0,0):shape(s,paint)
        if isolated then return end
        for i=1,#foot do
            local j=i%#foot+1
            m:quad(foam(i,.98),foam(i,1.16),foam(j,1.16),foam(j,.98),0,0,1,1,1,nil,13)
        end
    end
end

return {split_reef=stone(split),reef_crag=stone(crag)}
