-- Rock beyond the edge of a map. The host only repeats one border block
-- there, which says nothing about the ground around it. Carry every
-- contour that reaches the edge straight on, let it fall away to meet
-- whatever else lies out there, and shape the result with the stamps
-- the tileset draws its own cliffs with.
local _,module=...
local Tiers=module("tiers")
local O={}
local cx,cz={0,1,1,0},{0,0,1,1}
local eps=1e-4

-- One bit for every corner above the foot, clockwise from the north-west.
-- Each form has an outdoor, a volcanic and a cave stamp. The cave sheets
-- only paint a rear corner over open floor, so there it keeps the stamp
-- of the flank it turns out of.
local forms={
    [15]={0x71,0x351,0x291},[12]={0x6c,0x34c,0x289},[3]={0x7c,0x35c,0x299},
    [6]={0x73,0x353,0x290},[9]={0x75,0x355,0x292},
    [4]={0x6b,0x34b,0x290},[8]={0x6d,0x34d,0x292},[2]={0x7b,0x35b,0x298},[1]={0x7d,0x35d,0x29a},
    [7]={0xb3,0x335,0x29c},[11]={0xb2,0x334,0x29b},[14]={0xbb,0x33d,0x2a4},[13]={0xba,0x33c,0x2a3}
}
-- Two corners that only touch diagonally have no stamp. Fill the turn
-- at the back, where the rock in front covers it.
forms[5],forms[10]=forms[7],forms[11]

-- Which map's border fills each cell between them. The nearest edge
-- alone cuts a wood and a hillside apart along a jagged diagonal. A cell
-- belongs to an edge it lies straight out from, so the two part along one
-- line, in step with the rock on the edge itself. Where a column and a
-- row both reach it, rock runs on past the end of a wood. Out past every
-- corner the nearest map takes the rest.
local reach=40
-- How far out every patch that shows a cell outdoors agrees on its edge.
-- Rock in the outermost columns of a patch lacks the neighbours that settle
-- its level, so the edge has to lie well inside.
local sight=14
-- How far it may follow that edge to either side. Every patch surveys
-- eight cells beyond those that it draws, and a corner needs the cells on
-- both of its sides.
local along=7
-- A view zoomed out shows more than that beyond the edge. Takes its size,
-- the radii of its patches, how far the player gets from the middle of one,
-- and the margin that a patch surveys. A wider margin can be out of the
-- question, and the edge then counts for as far as the patches allow.
function O.view(width,height,rx,rz,travel,margin,fixed)
    local x,z=width*.6+1,height*.8+1.3
    local function wanted(n) return math.max(sight,math.ceil(n)) end
    if not fixed then
        margin=math.max(margin,math.ceil(x+travel+wanted(x)-rx),math.ceil(z+travel+wanted(z)-rz))
    end
    local function held(n,r)
        return math.max(sight,math.min(wanted(n),math.floor(r+margin-travel-n+1e-6)))
    end
    return {x=held(x,rx),z=held(z,rz)},margin
end
local sea={[0x1d9]=true,[0x276]=true,[0x12b]=true}
function O.owner(maps)
    local list={}
    for i,r in ipairs(maps) do
        local l=r.layout
        local first=l.borderMids and l.borderMids[1]
        list[i]={map=r,x=r.x,z=r.z,right=r.x+r.w-1,bottom=r.z+r.h-1,
            rank=(first==0x71 or first==0x351) and 1 or sea[first] and 3 or 2}
    end
    -- The list follows the player about. A tie must not.
    table.sort(list,function(a,b)
        if a.rank~=b.rank then return a.rank<b.rank end
        if a.z~=b.z then return a.z<b.z end
        return a.x<b.x
    end)
    return function(x,z)
        local column,row,near
        local up,across,best=reach+1,reach+1,math.huge
        for i=1,#list do
            local r=list[i]
            local dx=math.max(0,r.x-x,x-r.right)
            local dz=math.max(0,r.z-z,z-r.bottom)
            if dx==0 and dz<up then column,up=i,dz end
            if dz==0 and dx<across then row,across=i,dx end
            local d=dx*dx+dz*dz
            if d<best then near,best=i,d end
        end
        local pick=column and row and math.min(column,row) or column or row or near
        if not pick then return end
        -- Between two hillsides the contours of both count.
        local other=column and row and math.max(column,row)
        if other==pick or other and list[other].rank>1 then other=nil end
        return list[pick].map,other and list[other].map
    end
end

-- The height that most of the cells around a corner give it.
local function agree(votes,i)
    local best,level=0
    for _,v in ipairs(votes) do
        local h,n=v[i],0
        for _,q in ipairs(votes) do if math.abs(q[i]-h)<eps then n=n+1 end end
        if n>best or n==best and h<level then best,level=n,h end
    end
    return level
end
function O.plan(g,cells,rise,shapes,wet)
    if #cells==0 then return end
    local s=g.survey or g
    local w=s.x1-s.x0+2
    local function at(x,z) return (z-s.z0)*w+x-s.x0 end
    local function pause(i) if g.checkpoint and i%128==0 then g.checkpoint(g) end end
    -- A painted apron lies flat however many rims it repeats, and runs on
    -- flat in front of the map and behind it. It ends at a sheer side
    -- against the tiers next to it, so the two are no single surface.
    local banks,flat,aprons={},{},{}
    for idx,q in ipairs(cells) do
        pause(idx)
        local c,x,z=unpack(q)
        local ex,ez=c.edgeX or x,c.edgeZ or z
        local n=g:at(ex,ez)
        local apron=n and n.layered and n.rockScale==0
        if apron and z~=ez then aprons[z<ez]=true end
        if apron and x==ex then flat[c]=true else banks[#banks+1]=q end
    end
    -- What the finished ground beside a corner stands at, and whether
    -- any of it is rock. A map speaks before the scenery around it does.
    local known={}
    local function ground(x,z)
        local k=at(x,z)
        local p=known[k]
        if p then return p end
        p={}
        known[k]=p
        local votes,rank=nil,0
        for i=1,4 do
            local n=g:at(x-cx[i],z-cz[i])
            local under=n and i>2 and n.bankEnd and g:at(x-cx[i],z)
            if n and n.layered and n.rockScale==0 or under and under.layered then
                -- An apron has no level of its own, and neither does the
                -- end of a flank that drops onto one.
                p.apron=true
            elseif n and not n.outer then
                local h,r=n.plate or 0,n.void and 1 or 3
                local pressed=0
                if n.bankEdges and n.bankBase then
                    h=Tiers.heights(n,n.bankRise or n.lowBank or rise)[i]
                    -- Easing can press a painted turn flat at the edge.
                    pressed=not n.void and not n.capCorners and n.warp and n.warp[i] or 0
                    -- A rear rim hides what is behind it.
                    r=r+(n.bankEdges[1]=="back" and i<3 and not n.capCorners and 0 or 1)
                    if not n.void then p.rock=true end
                elseif n.cliff and not n.layered then h,r=h+rise,r+1 end
                if not n.void then p.real=true end
                if r>rank then rank,votes=r,{} end
                if r==rank then votes[#votes+1]={h,h-pressed} end
            end
        end
        if votes then
            if #votes==1 then p.level,p.painted=votes[1][1],votes[1][2]
            else p.level,p.painted=agree(votes,1),agree(votes,2) end
        end
        return p
    end
    -- Rock closes in behind a wood or a beach that runs off the map, as
    -- it does everywhere else along that edge. An opening between two low
    -- toes, like the bottom of a flight, stays open.
    -- Look no further along the edge than every patch can see.
    local function behind(x,z,dx,dz,room)
        local p=ground(x,z)
        if p.rock then return p.level end
        local found,crest
        for sign=-1,1,2 do
            local a,b,left=x,z,4
            for _=1,room do
                if left<=0 then break end
                a,b=a+sign*dx,b+sign*dz
                if a<s.x0 or a>s.x1+1 or b<s.z0 or b>s.z1+1 then break end
                local n=ground(a,b)
                if not n.real then break end
                if n.rock then
                    found,left=true,left-1
                    crest=math.max(crest or n.level,n.level)
                elseif found and left<4 then left=0 end
            end
        end
        return p.level+((not found or crest>p.level+eps) and rise or 0)
    end
    -- Easing can press a turn flat just where it leaves the map, and its
    -- contour would stop dead there. Along the rock pressed down with it,
    -- this is the course that the ground beyond has to win back.
    -- Many corners project onto the same edge with different sight limits.
    -- Remember the nearest turn on each axis, not the result at one limit.
    local all=g.cave and math.huge or along
    local function hidden(p,x,z,dx,dz,room)
        if room<1 then return 0 end
        local axis=dx==1 and "turnX" or "turnZ"
        local distance=p[axis]
        if distance~=nil then return distance and distance<=room and p.painted-p.level or 0 end
        local d=p.rock and p.painted-p.level or 0
        if math.abs(math.abs(d)-rise)>eps then
            p.turnX,p.turnZ=false,false
            return 0
        end
        for sign=-1,1,2 do
            local a,b,last=x,z,p
            for step=1,distance and distance-1 or all do
                a,b=a+sign*dx,b+sign*dz
                if a<s.x0 or a>s.x1+1 or b<s.z0 or b>s.z1+1 then break end
                local n=ground(a,b)
                if not n.rock then break end
                local e=n.painted-n.level
                if math.abs(e)<eps and math.abs(last.painted-n.painted-d)<eps then distance=step;break end
                if math.abs(e-d)>eps then break end
                last=n
            end
        end
        p[axis]=distance or false
        return distance and distance<=room and d or 0
    end
    -- The level at the point of the edge a corner lies straight out from.
    -- The patch follows the player. An edge it could lose sight of while
    -- the corner is still in view has no say, or the rock would jump. A
    -- cave is always read whole.
    local settled=(g.grounds and g.grounds[g.layout] or 0)+rise
    local far=g.cave and {x=math.huge,z=math.huge} or g.sight or {x=sight,z=sight}
    -- Tiers that end at an apron come down past their end, a course a row.
    local function fall(p,u,v,b)
        if p.rock then return math.max(0,p.level-math.abs(v-b)*rise) end
        if not (p.real or p.apron) then return 0 end
        -- The two rims are fixed for this column. Only the distance from
        -- the target row changes as the apron continues beyond the edge.
        if not p.rims then
            local rims={}
            for sign=-1,1,2 do
                local row,n=v
                repeat
                    row=row+sign
                    n=ground(u,row)
                until n.rock or not (n.real or n.apron)
                if n.rock then rims[#rims+1],rims[#rims+2]=row,n.level end
            end
            p.rims=rims
        end
        local h,rims=0,p.rims
        for i=1,#rims,2 do h=math.max(h,rims[i+1]-math.abs(rims[i]-b)*rise) end
        return h
    end
    local function water(x,z)
        local n=g:at(x,z)
        return wet and n and n.void and wet(n.beh)
    end
    -- Returns the course won back there too, and along which edge.
    local function facing(ex,ez,x,z,a,b)
        local u=x<ex and ex or x>ex and ex+1 or a
        local v=z<ez and ez or z>ez and ez+1 or b
        local out,off=math.abs(u-a),math.abs(v-b)
        if out>far.x or off>far.z then return settled,false end
        if u<s.x0 or u>s.x1+1 or v<s.z0 or v>s.z1+1 then return end
        -- No contour runs on through water to the rock on its far side.
        local n,m=x<ex and u-1 or u,z<ez and v-1 or v
        if x~=ex and (water(n,v-1) or water(n,v)) or z~=ez and (water(u-1,m) or water(u,m)) then return settled,false end
        local p=ground(u,v)
        if p.apron and not p.rock or z~=ez and aprons[z<ez] then return fall(p,u,v,b),true end
        if not p.real then return end
        local flank=u~=a
        local room=g.cave and sight or math.max(0,along-(flank and off or out))
        local key=(flank and 1 or -1)*(room+1)
        if not p[key] then p[key]=behind(u,v,flank and 0 or 1,flank and 1 or 0,room) end
        -- Out past a corner of the map, a turn may leave by either edge.
        local lift,axis=v~=b and hidden(p,u,v,1,0,all-out) or 0,"x"
        if lift==0 and flank then lift,axis=hidden(p,u,v,0,1,all-off),"z" end
        return p[key]+lift,p.rock or false,lift~=0 and axis or nil
    end
    local level,fixed,near,lifted={},{},{},{}
    local first,last=math.huge,-math.huge
    local bits={1,2,4,8}
    for idx,q in ipairs(banks) do
        pause(idx)
        local c,x,z=q[1],q[2],q[3]
        local start=at(x,z)
        first,last=math.min(first,start),math.max(last,start+w+1)
        for i=1,4 do
            local a,b=x+cx[i],z+cz[i]
            local k=at(a,b)
            near[k]=(near[k] or 0)+bits[i]
            if level[k]==nil then
                local p=ground(a,b)
                level[k],fixed[k]=p.level or false,p.level
            end
            if not fixed[k] then
                local h,rock,axis=facing(c.edgeX or x,c.edgeZ or z,x,z,a,b)
                if c.crossX then
                    -- Rock on the edge says more than a guess behind a
                    -- lawn. With no more to go on, leave no hollow.
                    local n,solid,by=facing(c.crossX,c.crossZ,x,z,a,b)
                    if n and (not h or solid and not rock or solid==rock and n>h) then h,axis=n,by end
                end
                if h and (not level[k] or h<level[k]) then level[k],lifted[k]=h,axis end
            end
        end
    end
    -- Corners of the same cell are neighbours. Everything else is apart.
    -- Two that face each other also know the pair between them. Which of
    -- the four cells around a corner are there says all of that, so every
    -- corner with the same ones shares a list of the steps to take.
    local box,around={0,1,w+1,w},{}
    local function steps(mask)
        local found,l={},{}
        for i=1,4 do
            if math.floor(mask/2^(i-1))%2==1 then
                local here=box[i]
                local a,b,c=box[i%4+1]-here,box[(i+1)%4+1]-here,box[(i+2)%4+1]-here
                found[a]=found[a] or {a}
                found[c]=found[c] or {c}
                found[b]={b,a,c}
            end
        end
        for _,p in pairs(found) do l[#l+1]=p end
        table.sort(l,function(p,q) return p[1]<q[1] end)
        return l
    end
    -- Reading order, row by row.
    local list,queue={},{}
    for k=first,last do
        pause(k)
        local mask=near[k]
        if mask then
            around[mask]=around[mask] or steps(mask)
            near[k]=around[mask]
            list[#list+1]=k
            if level[k] then queue[#queue+1]=k end
        end
    end
    -- Beyond the reach of any edge, the rock keeps the last level it had.
    local head=1
    while #queue<#list and head<=#queue do
        pause(head)
        local k=queue[head]
        for _,p in ipairs(near[k]) do
            local n=k+p[1]
            if not level[n] then level[n]=level[k];queue[#queue+1]=n end
        end
        head=head+1
    end
    if #queue<#list then
        for _,k in ipairs(list) do
            if not level[k] then level[k]=rise end
        end
    end
    -- Where the edge of the map is already a sheer wall, the slope turning
    -- off its end has to be as steep.
    local function step(k,p,f)
        for i=2,#p do
            local h=fixed[k+p[i]]
            if h and math.abs(h-f)>rise+eps then return 2*rise end
        end
        return rise
    end
    -- No more than one course a cell, down from high ground and up from
    -- low. Sweeping both ways settles all but the narrowest pockets.
    local function limit(field,sign)
        for pass=1,12 do
            local moved=false
            for i=1,#list do
                pause(i)
                local k=list[pass%2==1 and i or #list+1-i]
                local h=field[k]
                for _,p in ipairs(near[k]) do
                    local f=field[k+p[1]]
                    if f and (not h or (h-f)*sign>rise+eps) then
                        local most=step(k,p,f)
                        if not h or (h-f)*sign>most+eps then h=f+sign*most;moved=true end
                    end
                end
                field[k]=h
            end
            if not moved then return end
        end
    end
    local low,high={},{}
    local bottomLevel,topLevel=math.huge,-math.huge
    for idx,k in ipairs(list) do
        pause(idx)
        low[k],high[k]=fixed[k],fixed[k]
        bottomLevel,topLevel=math.min(bottomLevel,level[k]),math.max(topLevel,level[k])
    end
    -- Beside the rock of a map that it does not continue, the ground keeps
    -- level for a cell. Climbing at once would leave a slot at the foot of
    -- a slope that comes down along that edge.
    local function solid(a,b)
        for i=1,4 do
            local n=g:at(a-cx[i],b-cz[i])
            if n and not n.void and not (n.bankEdges and n.bankBase) then return false end
        end
        return true
    end
    local constrain=topLevel-bottomLevel>rise
    for idx,q in ipairs(banks) do
        pause(idx)
        local c,x,z=q[1],q[2],q[3]
        local k=at(x,z)
        for i=1,4 do
            local a,b=x+(i==2 and 1 or i==4 and -1 or 0),z+(i==1 and -1 or i==3 and 1 or 0)
            local n=g:at(a,b)
            if n and not n.void and n.bankEdges and n.bankBase and (a~=(c.edgeX or x) or b~=(c.edgeZ or z)) then
                local j=i%4+1
                for m,o in pairs({[i]=(j+1)%4+1,[j]=j%4+1}) do
                    local foot,out=fixed[k+box[m]],k+box[o]
                    if foot and not fixed[out] and solid(x+cx[m],z+cz[m]) then
                        high[out]=math.min(high[out] or foot,foot)
                        constrain=true
                    end
                end
            end
        end
    end
    -- If the entire patch fits within one course, even the steepest
    -- neighbour already meets the limit. A forced flat foot still needs it.
    if constrain then
        limit(high,1)
        limit(low,-1)
        -- The rock on the edge holds up the ground next to it. Without that,
        -- one low corner would draw down everything around it.
        for idx,k in ipairs(list) do
            pause(idx)
            if low[k] then level[k]=math.max(level[k],math.min(low[k],high[k])) end
        end
        limit(level,1)
        for idx,k in ipairs(list) do
            pause(idx)
            local a,b=low[k],high[k]
            if fixed[k] then level[k]=fixed[k]
            elseif a and a>b+eps then level[k]=math.floor((a+b)/2/rise+.5)*rise
            elseif a then level[k]=math.max(a,math.min(b,level[k])) end
        end
    end
    -- The far side of a cell next to an edge that a pressed turn leaves by.
    local function won(k,i,axis) return lifted[k+box[i]]==axis or lifted[k+box[i%4+1]]==axis end
    local function resumed(c,x,z,k)
        if flat[c] then return end
        local ex,ez=c.edgeX or x,c.edgeZ or z
        local i=z==ez-1 and 1 or z==ez+1 and 3
        if i and won(k,i,"x") then return i end
        i=x==ex+1 and 2 or x==ex-1 and 4
        if i and won(k,i,"z") then return i end
    end
    for idx,q in ipairs(cells) do
        pause(idx)
        local c,x,z=unpack(q)
        local k=at(x,z)
        local h=flat[c] and {0,0,0,0} or {level[k],level[k+1],level[k+w+1],level[k+w]}
        -- Where a pressed turn runs on, the first cell off the edge takes the
        -- shape of its far side. The climb back is no rim of its own.
        local shape,side=h,resumed(c,x,z,k)
        if side then
            local n=side%4+1
            shape={}
            shape[side],shape[(side+2)%4+1]=h[side],h[side]
            shape[n],shape[n%4+1]=h[n],h[n]
        end
        local bottom,top=math.min(unpack(shape)),math.max(unpack(shape))
        local family=c.mid==0x351 and 2 or g.cave and (c.fillStamp==0x351 and 2 or 3) or 1
        local mask=15
        if top-bottom>eps then
            mask=0
            for i=1,4 do if shape[i]>(bottom+top)/2-eps then mask=mask+2^(i-1) end end
        end
        local stamp=forms[mask]
        local edges=shapes[stamp[1]]
        c.bankEdges=edges
        c.joinStamp=stamp[family]
        c.bankFace=family==2 and 0x35c or family==3 and (g.geology and g.geology.wall) or 0x7c
        if mask==15 then
            c.bankBase=math.min(unpack(h))-rise
            c.capCorners=h
        else
            c.bankBase=bottom
            if math.abs(top-bottom-rise)>eps then c.bankRise=top-bottom end
            local now=Tiers.heights(c,top-bottom)
            local warp,moved={},false
            for i=1,4 do
                warp[i]=h[i]-now[i]
                if math.abs(warp[i])<eps then warp[i]=0 else moved=true end
            end
            c.warp=moved and warp or nil
            -- A cave paints the foot of a slope to match the ground below
            -- it. The same slope keeps that foot as it runs off the map.
            local ex,ez=c.edgeX or x,c.edgeZ or z
            local n=g.cave and (x==ex or z==ez) and g:at(ex,ez)
            if n and n.bankEdges==edges and n.pair==c.pair and not n.bankDoor and not moved then
                c.joinStamp=n.joinStamp or n.mid
            end
        end
    end
end
return O
