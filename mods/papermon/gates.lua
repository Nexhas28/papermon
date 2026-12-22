-- Two outdoor maps can show the same gatehouse but connect only through
-- its interior. Match both roof corners before extending either approach.
-- The warp alone is ambiguous for double doors and underground passages.
local Gates={}
local opposite={[0x179]=0x191,[0x191]=0x179,[0x140]=0x144,[0x144]=0x140}

local function roof(l,door,mid)
    local x,z=door.x,door.y
    if mid==0x179 or mid==0x191 then
        z=z+(mid==0x179 and 1 or -5)
        while x>0 and l:midAt(x,z)==0x045 do x=x-1 end
    else
        x,z=x+(mid==0x140 and 1 or -6),z-3
    end
    if x<0 or z<0 or x+5>=(l.trueWidth or l.width) or z+3>=(l.trueHeight or l.height) then return end
    if l:midAt(x,z)~=0x044 or l:midAt(x+5,z)~=0x046 or l:midAt(x,z+2)~=0x183 then return end
    for i=1,4 do if l:midAt(x+i,z)~=0x045 then return end end
    return x,z
end

-- Both layouts include scenery behind the closed door. Within their
-- overlap, cut along the roof so the same approach wins on both maps.
local function seam(mid,x,z)
    if mid==0x179 then return function(_,j) return j>=z end end
    if mid==0x191 then return function(_,j) return j<z end end
    if mid==0x140 then return function(i) return i>=x end end
    return function(i) return i<x end
end

local function destination(maps,id,door,mid,exit)
    local other=maps[exit.destMap]
    if not other or exit.destMap==id or (tonumber(other.mapType) or 1)>3 then return end
    local back=other.warps and other.warps[exit.destWarp]
    if not back or back.destMap~=door.destMap then return end
    local r=other.midLayout
    if r and r:midAt(back.x,back.y)==opposite[mid] then return roof(r,back,opposite[mid]) end
end

-- Direct field warps have a row of triggers across the path. Outside
-- them the game paints a solid continuation up to the layout boundary.
local function approach(l,w,dx,dz)
    local x,z=w.x,w.y
    local width,height=l.trueWidth or l.width,l.trueHeight or l.height
    local depth=dx<0 and x or dx>0 and width-1-x or dz<0 and z or height-1-z
    if depth<3 or l:collAt(x,z)~=0x71 then return end
    local edge=l:midAt(x+depth*dx,z+depth*dz)
    local lead=0
    for i=1,depth do
        local u,v=x+i*dx,z+i*dz
        if l:collAt(u,v)~=7 then return end
        if l:midAt(u,v)~=edge then lead=i end
    end
    if depth-lead>=3 then return depth,lead end
end
Gates.approach=approach

local function passage(entries,id,def,other,first)
    local l=def.midLayout
    local function lane(i,j)
        for _,w in ipairs(def.warps) do
            if w.destMap==first.destMap and w.x==first.x+i and w.y==first.y+j
                and l:collAt(w.x,w.y)==0x71 then return w end
        end
    end
    if not lane(0,0) or lane(-1,0) or lane(0,-1) then return end
    local tx,tz=1,0
    if not lane(1,0) then tx,tz=0,1 end
    local count=1
    while lane(count*tx,count*tz) do count=count+1 end
    if count<2 then return end
    local i=math.floor((count-1)/2)
    local w=lane(i*tx,i*tz)
    local back=other.warps and other.warps[w.destWarp]
    if not back or back.destMap~=id then return end
    local dx=tz*(w.x<(l.trueWidth or l.width)/2 and -1 or 1)
    local dz=tx*(w.y<(l.trueHeight or l.height)/2 and -1 or 1)
    local depth,lead=approach(l,w,dx,dz)
    if not depth then return end
    -- Only overlap the repeated ends of the paths. Leave room for
    -- the stair rows beside both warps, whichever side owns the view.
    local reverse,otherLead=approach(other.midLayout,back,-dx,-dz)
    local shift=reverse and math.max(depth+otherLead,reverse+lead)+1 or depth
    entries[#entries+1]={def=other,id=w.destMap,ox=w.x-back.x+shift*dx,oy=w.y-back.y+shift*dz,
        passage={x=w.x+depth*dx,z=w.y+depth*dz,dx=dx,dz=dz}}
end

-- A split gate has uninterrupted roof courses between the two doors.
-- Measure them from the inside out. The first course may include the
-- painted rear steps and the last may include a false front in the trees.
local function strip(l,x,z)
    local w=l.trueWidth or l.width
    if z<0 or z>=(l.trueHeight or l.height) or x<1 or x>=w-1 then return end
    local mid=l:midAt(x,z)
    local a,b=x-1,x+1
    while a>0 and l:midAt(a,z)==mid do a=a-1 end
    while b<w-1 and l:midAt(b,z)==mid do b=b+1 end
    if b-a>=4 and l:midAt(a,z)==mid-1 and l:midAt(b,z)==mid+1 then
        return a,b-a+1,mid
    end
end

-- The landing includes a cheek on either side of the warp lanes. Read
-- matching pairs from the centre so an adjacent clearing cannot widen it.
local function landingWidth(l,x,z,width)
    local span=width%2
    while span+2<=width do
        local i=x+(width-span)/2
        if l:collAt(i-1,z)==7 or l:collAt(i+span,z)==7 then break end
        span=span+2
    end
    return span
end

function Gates.span(north,back,south,front)
    local z=back.y+1
    local x,w,mid=strip(north,back.x,z+1)
    if not x then return end
    local top=north:midAt(x,z)
    if north:midAt(x+w-1,z)~=top+2 then return end
    local function course(l,col,row,left,width,body)
        local a,b,c=strip(l,col,row)
        return a==left and b==width and c==body
    end
    local last=z+2
    while course(north,back.x,last,x,w,mid) do last=last+1 end
    if last-z<3 then return end
    for j=front.y-1,1,-1 do
        local u,width,body=strip(south,front.x,j)
        if u and course(south,front.x,j-1,u,width,body) then
            local v=j-1
            while course(south,front.x,v-1,u,width,body) do v=v-1 end
            if course(south,front.x,v-1,u,width,top+1) then v=v-1 end
            local edge=last==(north.trueHeight or north.height)
            if not edge and v>0 then return end
            -- A rear view against solid scenery may repeat the far
            -- fascia and windows. Keep their footprint as roof instead
            -- of putting a second facade halfway through the hall.
            if not edge and j+2<front.y and last+front.y-j-1<=(north.trueHeight or north.height) then
                local function same(i)
                    return north:midAt(x,last+i)==south:midAt(u,j+1+i)
                        and north:midAt(x+w-1,last+i)==south:midAt(u+width-1,j+1+i)
                end
                if same(0) and same(1) then last=last+front.y-j-1 end
            end
            -- A direct border can change tilesets at the seam. Otherwise
            -- require the same roof material on both sides of the room.
            if body~=mid and not (edge and v==0 and w==width) then return end
            local path=landingWidth(north,x,back.y,w)
            if path<3 then return end
            return {x=x,z=z,w=w,d=last-z,path=path},{x=u,z=v,w=width,d=front.y+1-v}
        end
    end
end

local function extension(l,door,other,back,dz)
    local r=other.midLayout
    local a,b
    if dz<0 then b,a=Gates.span(r,back,l,door)
    else a,b=Gates.span(l,door,r,back) end
    if not a then return end
    local ox=a.x+math.floor(a.w/2)-b.x-math.floor(b.w/2)
    local oy=dz<0 and a.z-b.z-b.d or a.z+a.d-b.z
    local edge=dz<0 and a.z or a.z+a.d-1
    -- Store both halves in the local coordinate system, including for
    -- direct connections whose cells are already in the host grid.
    b.x,b.z=b.x+ox,b.z+oy
    local entry={def=other,ox=ox,oy=oy,front=dz<0 and a or b,back=dz<0 and b or a}
    if edge==0 or edge==(l.trueHeight or l.height)-1 then
        -- Both views use the front door's lane. A broad rear stair
        -- can return to a different lane within the same opening.
        entry.passage={x=dz<0 and door.x or back.x+ox,z=edge,dx=0,dz=dz}
    else
        -- A gate inside the layout can end against a solid forest.
        -- Borrow only the missing rectangle, never any local path.
        local x,z=b.x,b.z
        if x<0 or z<0 or x+b.w>(l.trueWidth or l.width) or z+b.d>(l.trueHeight or l.height) then return end
        for j=z,z+b.d-1 do for i=x,x+b.w-1 do
            if l:collAt(i,j)~=7 then return end
        end end
        entry.bounded=true
        entry.across=function(i,j) return i>=x and i<x+b.w and j>=z and j<z+b.d end
    end
    return entry
end

local function edgeGate(entries,maps,id,def,room,door)
    local entrance=room.warps and room.warps[door.destWarp]
    if not entrance or entrance.destMap~=id then return end
    local landing=def.warps[entrance.destWarp]
    if not landing or landing.destMap~=door.destMap then return end
    for _,exit in ipairs(room.warps) do
        local other=maps[exit.destMap]
        if exit.destMap~=id and other and (tonumber(other.mapType) or 8)<=3 and exit.y~=entrance.y then
            local back=other.warps and other.warps[exit.destWarp]
            if back and back.destMap==door.destMap and other.midLayout then
                local entry=extension(def.midLayout,landing,other,back,exit.y<entrance.y and -1 or 1)
                if entry then
                    entry.id=exit.destMap
                    entries[#entries+1]=entry
                    return true
                end
            end
        end
    end
end

function Gates.extend(entries,maps,id,def)
    local l=def.midLayout
    local seen={}
    for _,door in ipairs(def.warps or {}) do
        local room=maps[door.destMap]
        local mid=l:midAt(door.x,door.y)
        local outdoor=room and (tonumber(room.mapType) or 8)<=3
        if outdoor and room~=def and room.midLayout then
            passage(entries,id,def,room,door)
        elseif room and not seen[room] and opposite[mid] then
            local x,z=roof(l,door,mid)
            if x then
                seen[room]=true
                for _,exit in ipairs(room.warps or {}) do
                    local u,v=destination(maps,id,door,mid,exit)
                    if u then
                        entries[#entries+1]={def=maps[exit.destMap],id=exit.destMap,ox=x-u,oy=z-v,across=seam(mid,x,z)}
                        break
                    end
                end
            end
        end
        if room and not outdoor and not seen[room] then
            seen[room]=edgeGate(entries,maps,id,def,room,door)
        end
    end
end
return Gates
