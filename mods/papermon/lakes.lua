-- Recover a lake between connected layouts from open water on their
-- edges. Coordinates here are half-open, in the current map's space.
local _,module=...
local Lakes={}
local Outskirts=module("outskirts")
local Interactions=require("src.core.game3.scripting.interaction_scripts")

local function wet(r,x,z)
    local b=r.beh[r.layout:midAt(x,z)]
    return b==0x11 or b==0x15
end

-- Follow an uninterrupted open-water corner to the ends of both arms.
-- A bank, a single wet tile or a patterned border is not an anchor.
local function corner(r,top)
    local l,w,h=r.layout,r.w,r.h
    local z,dz=top and 0 or h-1,top and 1 or -1
    local mid=l:midAt(w-1,z)
    if mid==r.border or not wet(r,w-1,z) then return end
    local a,b=w-1,z
    while a>0 and l:midAt(a-1,z)==mid do a=a-1 end
    while b+dz>=0 and b+dz<h and l:midAt(w-1,b+dz)==mid do b=b+dz end
    if a==w-1 or b==z then return end
    -- Include the shallow fringe along the southern shore.
    if top then
        while b+1<h and wet(r,w-1,b+1) do b=b+1 end
    end
    return {mid=mid,x=r.x+a,z=r.z+b+(top and 1 or 0)}
end

-- A channel just behind the opposite bank sets the width of the
-- outlet. Only open a continuous cliff with water behind the whole
-- face. Use the first interior row so the old bank lip disappears too.
local function channel(r)
    for z=0,math.min(r.h,r.layout.borderHeight+1)-1 do
        local x=0
        while x<r.w and not wet(r,x,z) do x=x+1 end
        local start=x
        while x<r.w and wet(r,x,z) do x=x+1 end
        if x-start>1 and z>0 and z+1<r.h then
            for i=start,x-1 do
                if r.layout:midAt(i,0)~=0x7c or not wet(r,i,z+1) then return end
            end
            return r.x+start,r.x+x,z+1
        end
    end
end

-- The two shores share a wet seam. A third corner on the east side
-- of the upper layout marks the far end of the projecting headland.
local function shores(maps)
    for _,south in ipairs(maps) do
        if south.top then
            local west,north
            for _,r in ipairs(maps) do
                if r.base and r.border==south.border and r.base.mid==south.top.mid
                    and r.bottom==south.z and r.right>south.top.x and r.right<south.right then
                    west=r
                    break
                end
            end
            if west then
                for _,r in ipairs(maps) do
                    if r.base and r.border==south.border and r.base.mid==south.top.mid
                        and r.x==west.right and r.bottom>west.z and r.bottom<=west.base.z then
                        north=r
                        break
                    end
                end
                if north then return south,west,north end
            end
        end
    end
end

-- A coastal layout can have an ocean border even on its inland side.
-- Anchor a run at a connected land border, then follow solid, repeating
-- rows away from the join. Keep the coastal layout's horizontal phase.
local function inland(g,maps)
    local rows,columns={},{}
    local function extend(r,land,vertical,low,start,step)
        local l,border=r.layout,land.layout
        local size=vertical and r.h or r.w
        local edge,dir=low and 0 or size-1,low and 1 or -1
        local offset=vertical and r.x or r.z
        local limit=offset+(vertical and r.w or r.h)
        local function solid(pos,i)
            local u,v=edge+i*dir,pos-offset
            if vertical then u,v=v,u end
            if l:collAt(u,v)==7 and not wet(r,u,v) then return l:midAt(u,v) end
        end
        -- Require a complete alternating pair from the adjoining border.
        local a,b=solid(start,0),solid(start,1)
        if not a or not b or a==b or border.borderWidth~=2 or border.borderHeight~=2 then return end
        if not low then a,b=b,a end
        local ids=border.borderMids
        local stride=vertical and 2 or 1
        local second=vertical and 2 or 3
        if not (a==ids[1] and b==ids[1+stride] or a==ids[second] and b==ids[second+stride]) then return end
        g.fringe=g.fringe or {}
        g.fringe[l],g.fringe[border]=l._revision or 0,border._revision or 0
        local lines=vertical and columns or rows
        local first,last=land.x,land.right
        if vertical then first,last=land.z,land.bottom end
        local pos=start
        while pos>=offset and pos<limit do
            a,b=solid(pos,0),solid(pos,1)
            if not a or not b or a~=solid(pos,2) or a~=b and b~=solid(pos,3) then break end
            lines[pos]=lines[pos] or {}
            table.insert(lines[pos],{first=first,last=last,edge=(vertical and r.z or r.x)+edge,a=a,b=b,pair=r.pair})
            pos=pos+step
        end
    end
    for _,r in ipairs(maps) do
        if r.border and r.w>=4 and r.h>=4 and wet(r,-1,0) then
            for _,land in ipairs(maps) do
                if (land.right==r.x or land.x==r.right) and land.z<r.bottom and land.bottom>r.z then
                    if land.z>r.z then extend(r,land,false,land.right==r.x,land.z-1,-1) end
                    if land.bottom<r.bottom then extend(r,land,false,land.right==r.x,land.bottom,1) end
                elseif (land.bottom==r.z or land.z==r.bottom) and land.x<r.right and land.right>r.x then
                    if land.x>r.x then extend(r,land,true,land.bottom==r.z,land.x-1,-1) end
                    if land.right<r.right then extend(r,land,true,land.bottom==r.z,land.right,1) end
                end
            end
        end
    end
    if not (next(rows) or next(columns)) then return end
    local function sample(lines,pos)
        for _,line in ipairs(lines) do
            if pos>=line.first and pos<line.last then
                return (pos-line.edge)%2==0 and line.a or line.b,line.pair,line.edge
            end
        end
    end
    return function(x,z,mid,pair)
        local id,host,edge
        if rows[z] then id,host,edge=sample(rows[z],x) end
        if id then return id,host,edge,z end
        if columns[x] then id,host,edge=sample(columns[x],z) end
        if id then return id,host,x,edge end
        return mid,pair
    end
end

local function lakePlan(g,maps)
    local south,west,north=shores(maps)
    if not south then return end
    local east,neck,stop=north.right,north.right,south.top.z
    local outlet,river
    for _,r in ipairs(maps) do
        if r.x>=north.right and r.z>south.top.z and r.z<south.bottom and r.border==south.border then
            local a,b,row=channel(r)
            if a and (not outlet or a<neck) then neck,east,stop,outlet,river=a,b,r.z,r,row end
        end
    end
    -- Off-camera shores also determine the fill. Rebuild if edited.
    g.fringe=g.fringe or {}
    for _,r in ipairs({south,west,north,outlet}) do
        g.fringe[r.layout]=r.layout._revision or 0
    end
    -- Continue the two courses and shoreline stamps on the adjoining
    -- layouts. Turn the front faces onto the flanks at each inset.
    local function westBank(x,z)
        local dx,dz=north.base.x-1-x,west.base.z-1-z
        if dx==0 and dz==0 then return 0x131 end
        if dx==0 then return 0x12a end
        if dz==0 then return 0x123 end
        if dx==dz and dx<=2 then return 0x7d end
        if dx<=2 and dx<dz then return 0x75 end
        if dz<=2 then return 0x7c end
        return south.border
    end
    return function(x,z,mid,layout,void)
        if not void then
            if outlet and layout==outlet.layout and z>=stop and z<stop+river then
                if x>=neck and x<east then return layout:midAt(x-outlet.x,river) end
                -- Turn the former end caps into continuous side faces.
                if z==stop and (x==neck-1 and mid==0xb2 or x==east and mid==0xb3) then
                    return layout:midAt(x-outlet.x,river)
                end
            end
            return mid
        end
        if mid~=south.border or x<west.right or x>=east+2 then return mid end
        if x<north.base.x and z>=north.bottom and z<west.base.z then return westBank(x,z) end
        if outlet and x>=north.right then
            local dz=north.base.z-z
            if dz>0 and dz<=4 and x<east then
                if dz==1 then return x==east-1 and 0x121 or 0x123 end
                return dz==3 and mid or 0x7c
            end
            if x>=east and z<stop then
                local dx=x-east
                if dz==2+2*dx then return 0xb3 end
                if dz<2+2*dx then return 0x73 end
                return dx==0 and dz==4 and 0x7c or mid
            end
        end
        if x>=south.right and x<neck and z<stop then
            local dx,dz=neck-1-x,z-south.top.z
            if dz==-1 then return 0x12b end
            if dz==0 then return dx==0 and 0x6d or 0x6c end
            if dz>0 and dx==0 then return 0x75 end
            -- The back rim faces away from the camera. Step the shelf
            -- down towards the route to expose the upper course too.
            if dz==1 then return dx==1 and 0x7d or 0x7c end
            if dz>1 and dx==1 then return 0x75 end
        end
        -- Both shores of the river run on up to the turn of the bank.
        if outlet and z<stop and (x==neck and z>=south.top.z or x==east-1 and z>=north.base.z) then
            return outlet.layout:midAt(x-outlet.x,river)
        end
        local top=x<north.base.x and west.base.z or x<north.right and north.bottom or north.base.z
        local bottom=x<neck and south.top.z or stop
        return x<east and z>=top and z<bottom and south.top.mid or mid
    end
end

-- Successive patches of a field overlap, and a border cell keeps its owner
-- for as long as the maps around it stay put. Remember the answers for
-- the last arrangement. A build in progress holds on to its own.
local capacity=32768
local plan
local function remembered(maps,island)
    local last=plan and plan.island==island and #plan.maps==#maps and plan or nil
    for i=1,last and #maps or 0 do
        local a,b=last.maps[i],maps[i]
        -- Harbours are told apart by their tiles, which a script can edit.
        if a.layout~=b.layout or a.x~=b.x or a.z~=b.z or a.w~=b.w or a.h~=b.h or a.pair~=b.pair or a.beh~=b.beh
            or a.border~=b.border or a.first~=b.first or island and a.revision~=b.revision then
            last=nil
            break
        end
    end
    plan=last or {maps=maps,island=island,owners={},crosses={},count=0}
    return plan
end

-- Only the imported outdoor borders participate. A single repeated
-- ground tile, a two-cell pine and a forest canopy have different phases.
-- Work in source coordinates so a camera move cannot move the shoreline.
local function coast(g,maps)
    local land,sea={},{}
    local island=false
    for _,r in ipairs(maps) do
        local first=r.layout.borderMids[1]
        r.first,r.revision=first,r.layout._revision or 0
        if r.border==0x276 or r.border==0x12b or r.pair=="sevii_outdoor" then island=true end
        if r.border==0x1d9 or r.border==0x276 or r.border==0x12b then
            sea[#sea+1]=r
        elseif r.border==0x71 or first==0x1c or first==0x298 or first==0x290 then
            land[#land+1]=r
        end
    end
    if #land==0 or #sea==0 then return end
    g.fringe=g.fringe or {}
    for _,r in ipairs(maps) do g.fringe[r.layout]=r.layout._revision or 0 end
    -- Shape each exposed edge before comparing distances. Perturbing
    -- just the winning layout would leave detached slivers at every tie.
    -- The curve depends only on the clamped half-cell. Reuse it across
    -- the rays in this plan, keeping the per-tile harbour test below.
    local bends={}
    local function nearest(group,x,z)
        local best,dist=nil,math.huge
        for _,r in ipairs(group) do
            local u,v=x-r.x,z-r.z
            local a,b=math.max(0,math.min(u,r.w-1)),math.max(0,math.min(v,r.h-1))
            local d=math.sqrt((u-a)^2+(v-b)^2)
            if group==land then
                -- Sample along the edge, never in the outward direction.
                -- A straight run therefore has only one crossing per ray.
                local i,j=math.floor(a/2),math.floor(b/2)
                local key=j*8192+i
                local bend=bends[key]
                if not bend then
                    bend=math.sin(i*.47+j*.21)+math.sin(j*.52-i*.16)+.5*math.sin(i*1.17+j*.83)
                    bends[key]=bend
                end
                d=d-math.min(.28*d,3)*bend
                -- A harbour's surfable perimeter overrides a dry border.
                -- Inland lake corners are handled by the shore plan above.
                if island and wet(r,a,b) then d=math.huge end
            end
            if d<dist or d==dist and best and (r.x<best.x or r.x==best.x and r.z<best.z) then
                best,dist=r,d
            end
        end
        return best,dist
    end
    local owner=Outskirts.owner(land)
    local function settle(x,z)
        local _,d=nearest(land,x,z)
        local ocean,w=nearest(sea,x,z)
        -- Island shelves have finite width even on a side with no
        -- neighbouring ocean map. Mainland bays follow both banks.
        if d>(island and 4 or w*.83) then return ocean end
        return owner(x,z)
    end
    local known=remembered(maps,island)
    return function(x,z)
        local key=z*8192+x
        local r=known.owners[key]
        local cross=r and known.crosses[key]
        if not r then
            r,cross=settle(x,z)
            if known.count>=capacity then known.owners,known.crosses,known.count={},{},0 end
            known.owners[key],known.count=r,known.count+1
            -- Even an empty entry would take up room.
            if cross then known.crosses[key]=cross end
        end
        return r.layout,x-r.x,z-r.z,r.pair,cross
    end
end

-- With no shore between them, the borders only have to part neatly.
local function divide(g,maps)
    if #maps<2 then return end
    g.fringe=g.fringe or {}
    for _,r in ipairs(maps) do g.fringe[r.layout]=r.layout._revision or 0 end
    local owner=Outskirts.owner(maps)
    return function(x,z)
        local r,cross=owner(x,z)
        return r.layout,x-r.x,z-r.z,r.pair,cross
    end
end

function Lakes.plan(g,fringe)
    local maps={}
    local function add(d,x,z)
        local l=d.midLayout
        local border=l and l.borderMids and l.borderMids[1]
        local beh=l and Interactions.behaviors[l.pair or d.pair]
        if not border or not beh then return end
        for _,id in ipairs(l.borderMids) do if id~=border then border=nil;break end end
        local w,h=l.trueWidth or l.width,l.trueHeight or l.height
        local r={layout=l,pair=l.pair or d.pair,beh=beh,border=border,x=x,z=z,w=w,h=h,right=x+w,bottom=z+h}
        if border then r.top,r.base=corner(r,true),corner(r,false) end
        maps[#maps+1]=r
    end
    add(g.def,0,0)
    for _,n in ipairs(fringe) do
        if not n.across and not n.passage then add(n.def,n.ox,n.oy) end
    end
    return lakePlan(g,maps),inland(g,maps),coast(g,maps) or divide(g,maps)
end
return Lakes
