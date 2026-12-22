-- Meet the walking surfaces of connected outdoor layouts. Each layout
-- solves its stairs relative to its own lowest floor. A route can start
-- at the top of a flight in another layout, well above that local zero.
local L={}

local function adjacent(a,b,join)
    if a.right==b.x or b.right==a.x then
        if b.right==a.x then a,b=b,a end
        for z=math.max(a.z,b.z),math.min(a.bottom,b.bottom)-1 do
            join(a,a.right-1,z,b,b.x,z)
        end
    elseif a.bottom==b.z or b.bottom==a.z then
        if b.bottom==a.z then a,b=b,a end
        for x=math.max(a.x,b.x),math.min(a.right,b.right)-1 do
            join(a,x,a.bottom-1,b,x,b.z)
        end
    end
end

function L.join(g,read)
    local routes=g.routes or g.neighbors or g.world
    if not routes or not routes[1] then return end
    local layouts={}
    local function add(def,x,z)
        local l=def.midLayout
        if not l or (l.pair or def.pair)~=g.hostPrimary then return end
        layouts[#layouts+1]={layout=l,x=x,z=z,right=x+(l.trueWidth or l.width),bottom=z+(l.trueHeight or l.height)}
    end
    add(g.def,0,0)
    for _,n in ipairs(routes) do
        if n.def and not (n.across or n.passage) then add(n.def,n.ox,n.oy) end
    end
    local function at(p,x,z)
        local l=p.layout
        x,z=x-p.x,z-p.z
        local c=l:collAt(x,z)
        if c==7 or c==255 or c==0x29 or c>=0xa0 and c<=0xa7 then return end
        if not p.plan then p.plan=read(l,g.primary) end
        local t=p.plan
        return t.edge and t.edge[z*t.stride+x+1],l:elevAt(x,z)
    end
    local links,owner={},{}
    local function join(a,x,z,b,u,v)
        local left,i=at(a,x,z)
        if not left then return end
        local right,j=at(b,u,v)
        if right and (i==j or i==0 or j==0 or i==15 or j==15) then
            links[left],links[right]=links[left] or {},links[right] or {}
            links[left][right],links[right][left]=true,true
            owner[left],owner[right]=a,b
        end
    end
    for i,a in ipairs(layouts) do
        for j=1,i-1 do adjacent(a,layouts[j],join) end
    end

    -- Lift the lower end of each crossing and follow only uphill
    -- flights. A beach at the foot of a second flight stays at sea level.
    -- No cached region is mutated, even when a patch changes origin.
    local queue,height={},{}
    local function raise(a,h,p,steps)
        if h>(height[a] or a.height) then
            height[a],owner[a]=h,p
            queue[#queue+1]={a,h,steps}
        end
    end
    for a,near in pairs(links) do
        for b in pairs(near) do raise(a,b.height,owner[a],1) end
    end
    if #queue==0 then return end
    -- A valid rising path can visit each connected floor only once.
    -- Reject a contradictory loop instead of raising it indefinitely.
    local counted,limit={},0
    for a in pairs(links) do
        local group=a.tier or a
        if not counted[group] then
            counted[group]=true
            limit=limit+(a.tier and #a.tier or 1)
        end
    end
    local pos=1
    while pos<=#queue do
        local a,h,steps=unpack(queue[pos])
        if steps>=limit then return end
        if h==height[a] then
            for b in pairs(links[a] or {}) do raise(b,h,owner[b],steps+1) end
            for _,exit in ipairs(a.exits or {}) do
                local b,up=exit[1],exit[2]
                if up>0 and a.tier and a.tier==b.tier and b.first then raise(b,h+up,owner[a],steps+1) end
            end
        end
        pos=pos+1
    end
    local changes,joined={},{}
    for a,h in pairs(height) do
        local l=owner[a].layout
        local minimum=changes[l] or {heights={}}
        minimum[#minimum+1],minimum.heights[a.first]=a.first,h
        changes[l]=minimum
    end
    for l,minimum in pairs(changes) do
        table.sort(minimum)
        local key={}
        for i,k in ipairs(minimum) do key[i]=k.."="..minimum.heights[k] end
        minimum.key=table.concat(key,",")
        joined[l]=read(l,g.primary,minimum)
    end
    return joined
end
return L
