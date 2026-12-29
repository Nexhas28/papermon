-- Rock beyond the edge of a map. The host only repeats one border block
-- there, which says nothing about the ground around it. Carry every
-- contour that reaches the edge straight on, let it fall away to meet
-- whatever else lies out there, and shape the result with the stamps
-- the tileset draws its own cliffs with.
local _,module=...
local Tiers=module("tiers")
local min,max,abs,floor,ceil,huge=math.min,math.max,math.abs,math.floor,math.ceil,math.huge
local O={}
local cx,cz={0,1,1,0},{0,0,1,1}
local eps=1e-4
local voteH,voteP={},{}
local emptyGround={}
local viewCache={}
local bufs={level={},fixed={},near={},low={},high={},list={},queue={},size=0}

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
    if viewCache.w==width and viewCache.h==height and viewCache.rx==rx and viewCache.rz==rz
        and viewCache.travel==travel and viewCache.margin==margin and viewCache.fixed==fixed then
        return viewCache.sight,viewCache.out
    end
    local x,z=width*.6+1,height*.8+1.3
    local wx,wz=max(sight,ceil(x)),max(sight,ceil(z))
    local out=margin
    if not fixed then
        out=max(out,ceil(x+travel+wx-rx),ceil(z+travel+wz-rz))
    end
    local res={
        x=max(sight,min(wx,floor(rx+out-travel-x+1e-6))),
        z=max(sight,min(wz,floor(rz+out-travel-z+1e-6))),
    }
    viewCache.w,viewCache.h,viewCache.rx,viewCache.rz=width,height,rx,rz
    viewCache.travel,viewCache.margin,viewCache.fixed=travel,margin,fixed
    viewCache.sight,viewCache.out=res,out
    return res,out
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
local function agree(vals,count)
    local best,level=0
    for a=1,count do
        local h,n=vals[a],0
        for b=1,count do if abs(vals[b]-h)<eps then n=n+1 end end
        if n>best or n==best and h<level then best,level=n,h end
    end
    return level
end
function O.plan(g,cells,rise,shapes,wet)
    local nCells=#cells
    if nCells==0 then return end
    local s=g.survey or g
    local sx0,sx1,sz0,sz1=s.x0,s.x1,s.z0,s.z1
    local w=sx1-sx0+2
    local gridSize=(sz1-sz0+2)*w
    local checkpoint=g.checkpoint
    local function at(x,z) return (z-sz0)*w+x-sx0+1 end
    -- Snapshot g:at() once into a 1-based dense array so the inner corner,
    -- edge and neighbour scans stay on LuaJIT traces instead of hitting
    -- mixed sparse/dense hash tables on every lookup.
    local cellGrid={}
    local known={}
    for z=sz0,sz1 do
        local base=(z-sz0)*w-sx0+1
        for x=sx0,sx1 do
            cellGrid[base+x]=g:at(x,z)
        end
    end
    local function cellAt(x,z)
        if x>=sx0 and x<=sx1 and z>=sz0 and z<=sz1 then
            return cellGrid[(z-sz0)*w+x-sx0+1]
        end
        return g:at(x,z)
    end
    -- A painted apron lies flat however many rims it repeats, and runs on
    -- flat in front of the map and behind it. It ends at a sheer side
    -- against the tiers next to it, so the two are no single surface.
    local banks,flat,aprons={},{},{}
    for idx=1,nCells do
        if checkpoint and idx%128==0 then checkpoint(g) end
        local q=cells[idx]
        local c,x,z=q[1],q[2],q[3]
        local ex,ez=c.edgeX or x,c.edgeZ or z
        local n=cellAt(ex,ez)
        local apron=n and n.layered and n.rockScale==0
        if apron and z~=ez then aprons[z<ez]=true end
        if apron and x==ex then flat[c]=true else banks[#banks+1]=q end
    end
    -- What the finished ground beside a corner stands at, and whether
    -- any of it is rock. A map speaks before the scenery around it does.
    local function ground(x,z)
        local k=at(x,z)
        local p=known[k]
        if p then return p end
        local nv,rank,apron,real,rock=0,0,false,false,false
        for i=1,4 do
            local n=cellAt(x-cx[i],z-cz[i])
            local under=n and i>2 and n.bankEnd and cellAt(x-cx[i],z)
            if n and n.layered and n.rockScale==0 or under and under.layered then
                -- An apron has no level of its own, and neither does the
                -- end of a flank that drops onto one.
                apron=true
            elseif n and not n.outer then
                local h,r=n.plate or 0,n.void and 1 or 3
                local pressed=0
                if n.bankEdges and n.bankBase then
                    h=Tiers.heights(n,n.bankRise or n.lowBank or rise)[i]
                    -- Easing can press a painted turn flat at the edge.
                    pressed=not n.void and not n.capCorners and n.warp and n.warp[i] or 0
                    -- A rear rim hides what is behind it.
                    r=r+(n.bankEdges[1]=="back" and i<3 and not n.capCorners and 0 or 1)
                    if not n.void then rock=true end
                elseif n.cliff and not n.layered then h,r=h+rise,r+1 end
                if not n.void then real=true end
                if r>rank then rank,nv=r,0 end
                if r==rank then nv=nv+1; voteH[nv],voteP[nv]=h,h-pressed end
            end
        end
        if nv==0 and not apron and not real then
            known[k]=emptyGround
            return emptyGround
        end
        p={}
        if apron then p.apron=true end
        if real then p.real=true end
        if rock then p.rock=true end
        if nv==1 then p.level,p.painted=voteH[1],voteP[1]
        elseif nv>1 then p.level,p.painted=agree(voteH,nv),agree(voteP,nv) end
        known[k]=p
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
                if a<sx0 or a>sx1+1 or b<sz0 or b>sz1+1 then break end
                local n=ground(a,b)
                if not n.real then break end
                if n.rock then
                    found,left=true,left-1
                    crest=max(crest or n.level,n.level)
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
    local all=g.cave and huge or along
    local function hidden(p,x,z,dx,dz,room)
        if room<1 then return 0 end
        local axis=dx==1 and "turnX" or "turnZ"
        local distance=p[axis]
        if distance~=nil then return distance and distance<=room and p.painted-p.level or 0 end
        local d=p.rock and p.painted-p.level or 0
        if abs(abs(d)-rise)>eps then
            p.turnX,p.turnZ=false,false
            return 0
        end
        for sign=-1,1,2 do
            local a,b,last=x,z,p
            for step=1,distance and distance-1 or all do
                a,b=a+sign*dx,b+sign*dz
                if a<sx0 or a>sx1+1 or b<sz0 or b>sz1+1 then break end
                local n=ground(a,b)
                if not n.rock then break end
                local e=n.painted-n.level
                if abs(e)<eps and abs(last.painted-n.painted-d)<eps then distance=step;break end
                if abs(e-d)>eps then break end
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
    local farX,farZ
    if g.cave then farX,farZ=huge,huge
    elseif g.sight then farX,farZ=g.sight.x,g.sight.z
    else farX,farZ=sight,sight end
    -- Tiers that end at an apron come down past their end, a course a row.
    local function fall(p,u,v,b)
        if p.rock then return max(0,p.level-abs(v-b)*rise) end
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
        for i=1,#rims,2 do h=max(h,rims[i+1]-abs(rims[i]-b)*rise) end
        return h
    end
    local function water(x,z)
        if not wet then return false end
        local n=cellAt(x,z)
        return n and n.void and wet(n.beh)
    end
    -- Returns the course won back there too, and along which edge.
    local function facing(ex,ez,x,z,a,b)
        local u=x<ex and ex or x>ex and ex+1 or a
        local v=z<ez and ez or z>ez and ez+1 or b
        local out,off=abs(u-a),abs(v-b)
        if out>farX or off>farZ then return settled,false end
        if u<sx0 or u>sx1+1 or v<sz0 or v>sz1+1 then return end
        -- No contour runs on through water to the rock on its far side.
        if wet then
            local n,m=x<ex and u-1 or u,z<ez and v-1 or v
            if x~=ex and (water(n,v-1) or water(n,v)) or z~=ez and (water(u-1,m) or water(u,m)) then return settled,false end
        end
        local p=ground(u,v)
        if p.apron and not p.rock or z~=ez and aprons[z<ez] then return fall(p,u,v,b),true end
        if not p.real then return end
        local flank=u~=a
        local room=g.cave and sight or max(0,along-(flank and off or out))
        local key=(flank and 1 or -1)*(room+1)
        if not p[key] then p[key]=behind(u,v,flank and 0 or 1,flank and 1 or 0,room) end
        -- Out past a corner of the map, a turn may leave by either edge.
        local lift,axis=v~=b and hidden(p,u,v,1,0,all-out) or 0,"x"
        if lift==0 and flank then lift,axis=hidden(p,u,v,0,1,all-off),"z" end
        return p[key]+lift,p.rock or false,lift~=0 and axis or nil
    end
    local level,fixed,near=bufs.level,bufs.fixed,bufs.near
    local low,high=bufs.low,bufs.high
    local clearTo=max(gridSize,bufs.size)
    for k=1,clearTo do
        level[k],fixed[k],near[k]=nil,nil,nil
    end
    bufs.size=gridSize
    local lifted={}
    local first,last=huge,-huge
    local bits={1,2,4,8}
    local nBanks=#banks
    for idx=1,nBanks do
        if checkpoint and idx%128==0 then checkpoint(g) end
        local q=banks[idx]
        local c,x,z=q[1],q[2],q[3]
        local start=at(x,z)
        if start<first then first=start end
        if start+w+1>last then last=start+w+1 end
        local ex,ez=c.edgeX or x,c.edgeZ or z
        local crossX,crossZ=c.crossX,c.crossZ
        for i=1,4 do
            local a,b=x+cx[i],z+cz[i]
            local k=at(a,b)
            near[k]=(near[k] or 0)+bits[i]
            if level[k]==nil then
                local p=ground(a,b)
                level[k],fixed[k]=p.level or false,p.level
            end
            if not fixed[k] then
                local h,rock,axis=facing(ex,ez,x,z,a,b)
                if crossX then
                    -- Rock on the edge says more than a guess behind a
                    -- lawn. With no more to go on, leave no hollow.
                    local n,solid,by=facing(crossX,crossZ,x,z,a,b)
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
            if floor(mask/bits[i])%2==1 then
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
    local list,queue=bufs.list,bufs.queue
    local nList,nQueue=0,0
    for k=first,last do
        if checkpoint and k%128==0 then checkpoint(g) end
        local mask=near[k]
        if mask then
            local nb=around[mask]
            if not nb then nb=steps(mask); around[mask]=nb end
            near[k]=nb
            nList=nList+1
            list[nList]=k
            if level[k] then nQueue=nQueue+1; queue[nQueue]=k end
        end
    end
    -- Beyond the reach of any edge, the rock keeps the last level it had.
    local head=1
    while nQueue<nList and head<=nQueue do
        if checkpoint and head%128==0 then checkpoint(g) end
        local k=queue[head]
        local lk=level[k]
        local nb=near[k]
        for j=1,#nb do
            local n=k+nb[j][1]
            if not level[n] then level[n]=lk; nQueue=nQueue+1; queue[nQueue]=n end
        end
        head=head+1
    end
    if nQueue<nList then
        for i=1,nList do
            local k=list[i]
            if not level[k] then level[k]=rise end
        end
    end
    -- No more than one course a cell, down from high ground and up from
    -- low. Sweeping both ways settles all but the narrowest pockets.
    -- Sentinel bounds (+/-huge) keep field[k] numeric and step +1 keeps
    -- LuaJIT's FORI direction guard stable on every pass.
    local riseEps,rise2,rise2Eps=rise+eps,2*rise,2*rise+eps
    local function limit(field,sign)
        local step1,step2=sign*rise,sign*rise2
        for pass=1,12 do
            local moved=false
            local forward=pass%2==1
            for i=1,nList do
                if checkpoint and i%128==0 then checkpoint(g) end
                local k=list[forward and i or nList+1-i]
                local h=field[k]
                local nb=near[k]
                for j=1,#nb do
                    local p=nb[j]
                    local f=field[k+p[1]]
                    if (h-f)*sign>riseEps then
                        -- Where the edge of the map is already a sheer wall,
                        -- the slope turning off its end has to be as steep.
                        local p2=p[2]
                        if p2 then
                            local fa,fb=fixed[k+p2],fixed[k+p[3]]
                            if fa and abs(fa-f)>riseEps or fb and abs(fb-f)>riseEps then
                                if (h-f)*sign>rise2Eps then h=f+step2; moved=true end
                            else
                                h=f+step1; moved=true
                            end
                        else
                            h=f+step1; moved=true
                        end
                    end
                end
                field[k]=h
            end
            if not moved then return end
        end
    end
    local bottomLevel,topLevel=huge,-huge
    for idx=1,nList do
        if checkpoint and idx%128==0 then checkpoint(g) end
        local k=list[idx]
        local fk=fixed[k]
        low[k],high[k]=fk or -huge,fk or huge
        local lk=level[k]
        if lk<bottomLevel then bottomLevel=lk end
        if lk>topLevel then topLevel=lk end
    end
    -- Beside the rock of a map that it does not continue, the ground keeps
    -- level for a cell. Climbing at once would leave a slot at the foot of
    -- a slope that comes down along that edge.
    local function solid(a,b)
        for i=1,4 do
            local n=cellAt(a-cx[i],b-cz[i])
            if n and not n.void and not (n.bankEdges and n.bankBase) then return false end
        end
        return true
    end
    local constrain=topLevel-bottomLevel>rise
    for idx=1,nBanks do
        if checkpoint and idx%128==0 then checkpoint(g) end
        local q=banks[idx]
        local c,x,z=q[1],q[2],q[3]
        local k=at(x,z)
        local ex,ez=c.edgeX or x,c.edgeZ or z
        for i=1,4 do
            local a,b=x+(i==2 and 1 or i==4 and -1 or 0),z+(i==1 and -1 or i==3 and 1 or 0)
            local n=cellAt(a,b)
            if n and not n.void and n.bankEdges and n.bankBase and (a~=ex or b~=ez) then
                local j=i%4+1
                local o1,o2=(j+1)%4+1,j%4+1
                local foot1,out1=fixed[k+box[i]],k+box[o1]
                if foot1 and not fixed[out1] and solid(x+cx[i],z+cz[i]) then
                    if foot1<high[out1] then high[out1]=foot1 end
                    constrain=true
                end
                local foot2,out2=fixed[k+box[j]],k+box[o2]
                if foot2 and not fixed[out2] and solid(x+cx[j],z+cz[j]) then
                    if foot2<high[out2] then high[out2]=foot2 end
                    constrain=true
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
        for idx=1,nList do
            if checkpoint and idx%128==0 then checkpoint(g) end
            local k=list[idx]
            local lk=low[k]
            if lk>-huge then
                local cap=min(lk,high[k])
                if cap>level[k] then level[k]=cap end
            end
        end
        limit(level,1)
        for idx=1,nList do
            if checkpoint and idx%128==0 then checkpoint(g) end
            local k=list[idx]
            local a,b=low[k],high[k]
            if fixed[k] then level[k]=fixed[k]
            elseif a>-huge and a>b+eps then level[k]=floor((a+b)/2/rise+.5)*rise
            elseif a>-huge then level[k]=max(a,min(b,level[k])) end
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
    local cave=g.cave
    local caveWall=g.geology and g.geology.wall
    for idx=1,nCells do
        if checkpoint and idx%128==0 then checkpoint(g) end
        local q=cells[idx]
        local c,x,z=q[1],q[2],q[3]
        local k=at(x,z)
        local h1,h2,h3,h4
        if flat[c] then h1,h2,h3,h4=0,0,0,0
        else h1,h2,h3,h4=level[k],level[k+1],level[k+w+1],level[k+w] end
        -- Where a pressed turn runs on, the first cell off the edge takes the
        -- shape of its far side. The climb back is no rim of its own.
        local s1,s2,s3,s4=h1,h2,h3,h4
        local side=resumed(c,x,z,k)
        if side==1 then s3,s4=h2,h1
        elseif side==2 then s1,s4=h2,h3
        elseif side==3 then s1,s2=h4,h3
        elseif side==4 then s2,s3=h1,h4 end
        local bottom=min(s1,s2,s3,s4)
        local top=max(s1,s2,s3,s4)
        local family=c.mid==0x351 and 2 or cave and (c.fillStamp==0x351 and 2 or 3) or 1
        local mask=15
        if top-bottom>eps then
            local mid=(bottom+top)*.5-eps
            mask=(s1>mid and 1 or 0)+(s2>mid and 2 or 0)+(s3>mid and 4 or 0)+(s4>mid and 8 or 0)
        end
        local stamp=forms[mask]
        local edges=shapes[stamp[1]]
        c.bankEdges=edges
        c.joinStamp=stamp[family]
        c.bankFace=family==2 and 0x35c or family==3 and caveWall or 0x7c
        if mask==15 then
            c.bankBase=min(h1,h2,h3,h4)-rise
            c.capCorners={h1,h2,h3,h4}
        else
            c.bankBase=bottom
            local span=top-bottom
            if abs(span-rise)>eps then c.bankRise=span end
            local now=Tiers.heights(c,span)
            local d1,d2,d3,d4=h1-now[1],h2-now[2],h3-now[3],h4-now[4]
            local moved=false
            if abs(d1)<eps then d1=0 else moved=true end
            if abs(d2)<eps then d2=0 else moved=true end
            if abs(d3)<eps then d3=0 else moved=true end
            if abs(d4)<eps then d4=0 else moved=true end
            c.warp=moved and {d1,d2,d3,d4} or nil
            -- A cave paints the foot of a slope to match the ground below
            -- it. The same slope keeps that foot as it runs off the map.
            local ex,ez=c.edgeX or x,c.edgeZ or z
            local n=cave and (x==ex or z==ez) and cellAt(ex,ez)
            if n and n.bankEdges==edges and n.pair==c.pair and not n.bankDoor and not moved then
                c.joinStamp=n.joinStamp or n.mid
            end
        end
    end
end
return O
