-- The collision layout contains explicit walking levels. Floors on
-- either side of a cliff can share the same artwork, even when the
-- upper path is reached by a different flight of stairs. Keep the
-- height of each piece with that cell's live geometry and its actors.
local _,module=...
local Gates=module("gates")
local Banks=module("banks")
local Behaviors=require("src.core.game3.scripting.interaction_scripts")
local P={}
local caveRise=.96
local cache=setmetatable({},{__mode="k"})
local function height(c) return c and c.plate or 0 end

-- Solve linked landings in the full layout, including forks where two
-- flights reach the same shelf from different directions. Only adopt a
-- consistent set of differences. The flanking faces establish a
-- full course even for a single row on a shared movement level.
local function climbs(links)
    local function add(a,b,h)
        a.exits=a.exits or {}
        a.exits[#a.exits+1]={b,h}
    end
    for _,link in ipairs(links) do
        local a,b,h=unpack(link)
        if h then add(a,b,-h);add(b,a,h) end
    end
    local found=false
    for _,link in ipairs(links) do
        local start,_,n=unpack(link)
        if n and not start.level then
            start.level=0
            local queue,lo,valid={start},0,true
            local k=1
            while k<=#queue do
                local a=queue[k]
                for _,step in ipairs(a.exits) do
                    local b,h=unpack(step)
                    local target=a.level+h
                    if not b.level then
                        b.level=target
                        lo=math.min(lo,target)
                        queue[#queue+1]=b
                    elseif b.level~=target then valid=false end
                end
                k=k+1
            end
            if valid then
                for _,a in ipairs(queue) do a.height,a.solved,a.tier=a.level-lo,true,queue end
                found=true
            end
        end
    end
    return found
end

-- Water is drawn at one level everywhere. A flight that descends into
-- it fixes its landing above that datum, even with no lower floor.
-- Lift the linked tier as a whole and never lower a solved landing.
local function soak(shores)
    local found=false
    for _,link in ipairs(shores) do
        local a,n=link[1],link[3]
        local tier=a.tier or {a}
        if n and not tier.wet then
            tier.wet=true
            local lift=n-(a.solved and a.height or 0)
            for _,r in ipairs(tier) do
                if lift>0 then r.height=(r.solved and r.height or 0)+lift end
                r.solved,r.tier=true,tier
            end
            found=true
        end
    end
    return found
end

-- A blocked stone does not divide the supporting floor. Link the
-- regions it touches only after solving the stairs. Reject conflicting
-- elevations and landings across the entire connected group.
local function support(g,plan,props,region,code)
    local checkpoint=g.checkpoint
    local offsets={1,-1,plan.stride,-plan.stride}
    -- Stones behind a rear rim rest on the ground beyond it.
    local function floor(k,d)
        return not (d==plan.stride and plan.rear[k+d]) and region[k+d]
    end
    local count=0
    for k in pairs(props) do
        count=count+1
        if checkpoint and count%256==0 then checkpoint(g) end
        for _,d in ipairs(offsets) do
            local a=floor(k,d)
            if a then
                a.props=a.props or {}
                a.props[#a.props+1]=k
            end
        end
    end
    count=0
    for first in pairs(props) do
        count=count+1
        if checkpoint and count%256==0 then checkpoint(g) end
        if props[first] then
            local queue,near={first},{}
            props[first]=false
            local h,e,conflict
            local function visit(k)
                if props[k] then
                    props[k]=false
                    queue[#queue+1]=k
                end
            end
            local pos=1
            while pos<=#queue do
                if checkpoint and pos%256==0 then checkpoint(g) end
                for _,d in ipairs(offsets) do
                    local k=queue[pos]+d
                    local a=floor(queue[pos],d)
                    if not a then visit(k)
                    else
                        if code[k]~=0 then
                            if e and e~=code[k] then conflict=true end
                            e=code[k]
                        end
                        if not near[a] then
                            near[a]=true
                            if a.solved or a.height>0 then
                                if h and h~=a.height then conflict=true end
                                h=a.height
                            end
                            for _,nextProp in ipairs(a.props) do visit(nextProp) end
                        end
                    end
                end
                pos=pos+1
            end
            if h and not conflict then
                for a in pairs(near) do a.solved,a.height=true,h end
                for _,k in ipairs(queue) do plan[k]=h end
            end
        end
    end
end

-- Trees, signs and walls obscure the floor beneath them. Spread the
-- nearest ground through blocked scenery, stopping at rock and water.
-- Seed in layout order so a cropped patch cannot change a tie.
local function scenery(g,plan,region,blocked,size)
    local checkpoint=g.checkpoint
    local queue={}
    local stride=plan.stride
    for k=1,size do
        if checkpoint and k%512==0 then checkpoint(g) end
        if region[k] or plan[k] then queue[#queue+1]=k end
    end
    local offsets={1,-1,stride,-stride}
    local pos=1
    while pos<=#queue do
        if checkpoint and pos%256==0 then checkpoint(g) end
        local k=queue[pos]
        local h=region[k] and region[k].height or plan[k]
        for _,d in ipairs(offsets) do
            local j=k+d
            if blocked[j] and not (d==-stride and plan.rim[k]) then
                blocked[j]=nil
                plan[j]=h
                queue[#queue+1]=j
            end
        end
        pos=pos+1
    end
end

-- Ground closed in by fences and trees has no stair to measure. With no
-- rock between them it continues the one level around it. Leave it alone
-- when a neighbouring map could reach it or its surroundings disagree.
local function pockets(g,region,blocked,rim,stride,W,H,stone)
    local checkpoint=g.checkpoint
    local seen={}
    local dirs={1,-1,stride,-stride}
    local count=0
    for first,start in pairs(region) do
        count=count+1
        if checkpoint and count%256==0 then checkpoint(g) end
        if not (start.solved or start.exits or start.height>0 or seen[first]) then
            local queue,pos,members={first},1,{}
            local level,open
            seen[first]=true
            while pos<=#queue do
                if checkpoint and pos%256==0 then checkpoint(g) end
                local k=queue[pos]
                local x,z=(k-1)%stride,math.floor((k-1)/stride)
                local a=region[k]
                if a then
                    members[a]=true
                    if a.exits or x==0 or z==0 or x==W-1 or z==H-1 or stone(x,z) then open=true end
                end
                for _,d in ipairs(dirs) do
                    local j=k+d
                    local b=region[j]
                    if d==stride and rim[j] or d==-stride and rim[k] then
                        -- The ground behind a painted rim lies lower.
                        open=open or b and true
                    elseif b and (b.solved or b.height>0) then
                        open=open or level and level~=b.height
                        level=b.height
                    elseif (b or blocked[j]) and not seen[j] then
                        seen[j]=true
                        queue[#queue+1]=j
                    end
                end
                pos=pos+1
            end
            if level and level>0 and not open then
                for a in pairs(members) do a.height,a.solved=level,true end
            end
        end
    end
end

-- A pool sunk into a terrace has no walking level of its own. Give it
-- the one level of the ground around it, up to the head of any falls.
-- Water reaching the layout edge, or banks at two levels, stays put.
local function pools(g,plan,region,water,stride,W,H)
    local checkpoint=g.checkpoint
    local seen={}
    local dirs={1,-1,stride,-stride}
    local count=0
    for first,kind in pairs(water) do
        count=count+1
        if checkpoint and count%256==0 then checkpoint(g) end
        if kind~="falls" and not seen[first] then
            local queue,pos={first},1
            local level,open
            seen[first]=true
            while pos<=#queue do
                if checkpoint and pos%256==0 then checkpoint(g) end
                local k=queue[pos]
                local x,z=(k-1)%stride,math.floor((k-1)/stride)
                if x==0 or z==0 or x==W-1 or z==H-1 then open=true end
                for _,d in ipairs(dirs) do
                    local j=k+d
                    if water[j] then
                        if water[j]~="falls" and not seen[j] then
                            seen[j]=true
                            queue[#queue+1]=j
                        end
                    elseif region[j] then
                        local h=plan[j] or region[j].height
                        open=open or level and level~=h
                        level=h
                    end
                end
                pos=pos+1
            end
            if level and level>0 and not open then
                for _,k in ipairs(queue) do plan[k]=level end
            end
        end
    end
end

-- A waterfall can be the only way up in a cave. Read it as a flight
-- between the floors around both pools. Every row with a rock face on
-- either side climbs one course. The foam at its foot can lie level.
local function falls(region,water,stride,face)
    local links={}
    local dirs={1,-1,stride,-stride}
    local function floors(first)
        local queue,seen,found={first},{[first]=true},{}
        local pos=1
        while pos<=#queue do
            for _,d in ipairs(dirs) do
                local j=queue[pos]+d
                if not seen[j] then
                    seen[j]=true
                    if water[j]==true then queue[#queue+1]=j
                    elseif region[j] then
                        if not seen[region[j]] then found[#found+1]=region[j] end
                        seen[region[j]]=true
                    end
                end
            end
            pos=pos+1
        end
        return found
    end
    for k,kind in pairs(water) do
        if kind=="falls" and water[k-1]~="falls" and water[k-stride]==true then
            local right,foot,n=k,k,0
            while water[right]=="falls" do right=right+1 end
            while water[foot]=="falls" do
                if n*stride==foot-k and face(foot-1,2) and face(foot+right-k,4) then n=n+1 end
                foot=foot+stride
            end
            if n>0 and (foot-k)/stride-n<=1 and water[foot]==true then
                for _,a in ipairs(floors(k-stride)) do
                    for _,b in ipairs(floors(foot)) do links[#links+1]={a,b,n,k} end
                end
            end
        end
    end
    return links
end

-- A shelf accessible only through a door or ladder can have no stairs.
-- Measure every column between the side slopes. Require the same depth
-- and the same known lower surface across the entire front. Apply results
-- together so a guessed shelf can never serve as another shelf's datum.
local function shelves(g,region,blocked,water,rear,stride,pair,behavior,indoor,ts)
    local checkpoint=g.checkpoint
    local function shape(k)
        if not indoor and water[k] then return "water" end
        local id=blocked[k]
        if id then return Banks.shelf(pair,id,behavior[id],indoor,ts) end
    end
    local function measure(k,a)
        local drop,foot
        while region[k]==a do
            local j=k+stride
            while shape(j)=="face" do j=j+stride end
            local n=(j-k)/stride-1
            if n==0 then return end
            -- The last course starts behind the rim of the lower floor.
            if rear[j] then n=n-1 end
            if drop and drop~=n then return end
            local b=region[j]
            if indoor then
                if not b or not b.solved or foot and foot~=b then return end
            elseif shape(j)~="water" then return end
            drop,foot=n,b
            k=k+1
        end
        if shape(k)=="east" then return drop+(foot and foot.height or 0) end
    end
    local measured={}
    local count=0
    for k,a in pairs(region) do
        count=count+1
        if checkpoint and count%256==0 then checkpoint(g) end
        if not (a.solved or a.exits) and a.height==0 and blocked[k+stride] and shape(k-1)=="west" then
            local n=measure(k,a)
            if n then measured[a]=measured[a] and measured[a]~=n and 0 or n end
        end
    end
    local found=false
    for a,n in pairs(measured) do
        if n>0 then a.height,a.solved,found=n,true,true end
    end
    return found
end

-- Elevation codes partition movement. They do not measure height.
-- The same code can appear on both sides of a stair. Trace connected
-- floors in the full live layout, and let the direction of each flight
-- decide which foot is higher. An isolated painted rock cap is not a
-- landing. A change to a scripted obstacle invalidates the plan.
local function levels(g,l,pair,stairEdge,loose,bank,minimum)
    local found=cache[l]
    if found and found.revision==l._revision and found.stairEdge==stairEdge and found.loose==loose
        and found.bank==bank and found.pair==pair then
        if not minimum then return found end
        if found.joined and found.joined.key==minimum.key then return found.joined end
    end
    local W,H=l.trueWidth or l.width,l.trueHeight or l.height
    local stride=W+2
    local code,stairs,region,props,water,rear,rims={},{},{},{},{},{},{}
    local behavior=Behaviors.behaviors[g.hostPairs and g.hostPairs[pair] or pair] or {}
    local ts=g.sources[pair]
    local cap=pair=="sevii_outdoor" and 0x351 or 0x291
    local blocked={}
    local checkpoint=g.checkpoint
    local Outcrops=g.outdoor and ts and module("outcrops")
    local CaveForms=g.cave and module("caveforms")
    for z=0,H-1 do
        if checkpoint and z%4==0 then checkpoint(g) end
        for x=0,W-1 do
            local coll=l:collAt(x,z)
            local k=z*stride+x+1
            -- Blocked stair tiles still carry the same visible flight.
            local id=l:midAt(x,z)
            local jump=g.cave and (behavior[id]==0x39 or behavior[id]==0x3b)
            rims[k]=Outcrops and Outcrops.rearRim(ts,id) or nil
            if behavior[id]==0x2a and (stairEdge or coll~=7 and coll~=255 and coll~=0x29) then stairs[k]={x,z}
            elseif coll~=7 and coll~=255 and coll~=0x29 and not jump then
                code[k]=l:elevAt(x,z)
                rear[k]=CaveForms and (behavior[id]==0x32 or CaveForms.rearRim(ts,id,cap)) and true or nil
            -- A line of boulders blocks movement but does not divide
            -- the supporting terrain into separate height regions.
            elseif coll==7 then
                if loose and loose(ts,id) then props[k]=true
                elseif bank or g.cave then blocked[k]=id end
            elseif coll==0x29 then water[k]=behavior[id]==0x13 and "falls" or true end
        end
    end
    local function fill(first)
        local group={height=0,first=first}
        local q={first}
        region[first]=group
        local function add(k,e)
            local n=code[k]
            if n and not region[k] and (n==e or n==0 or e==0) then
                q[#q+1]=k
                region[k]=group
            end
        end
        local index=1
        while index<=#q do
            if checkpoint and index%256==0 then checkpoint(g) end
            local k=q[index]
            local e=code[k]
            if e>=4 and e<=14 then group.raised=true end
            add(k-1,e);add(k+1,e)
            if not rear[k] then add(k-stride,e) end
            if not rear[k+stride] then add(k+stride,e) end
            index=index+1
        end
    end
    local seeds=0
    for k in pairs(code) do
        seeds=seeds+1
        if checkpoint and seeds%256==0 then checkpoint(g) end
        if not region[k] then fill(k) end
    end
    if checkpoint then checkpoint(g) end
    local links,shores,approaches={},{},{}
    local function courses(x,z,n)
        if not stairEdge then return end
        local turn
        for j=z,z+n-1 do
            local left,right=x-1,x+1
            while left>=0 and stairs[j*stride+left+1] do left=left-1 end
            while right<W and stairs[j*stride+right+1] do right=right+1 end
            if left<0 or right>=W then return end
            local a=stairEdge(pair,l:midAt(left,j),2,g.cave,ts)
            local b=stairEdge(pair,l:midAt(right,j),4,g.cave,ts)
            if not a or a~=b then return end
            if type(a)=="number" and (l:collAt(left,j)~=7 or l:collAt(right,j)~=7) then return end
            if turn and turn~=a then return end
            turn=a
        end
        return turn==-1 and -n or n
    end
    -- At a warp the visible landing beyond the stairs is deliberately
    -- impassable. Require a continuous strip of ground to the layout
    -- edge and matching rock on both sides of every stair row.
    local function approach(x,z,d,first)
        if not (g.outdoor and bank and stairEdge and z>=0 and z<H) then return end
        if not Gates.approach(l,{x=x,y=z},0,d) then return end
        local id=blocked[first]
        if not id or bank(pair,id,behavior[id],ts) then return end
        local step,last=d*stride,(d>0 and H-1 or 0)*stride+x+1
        for i=first,last,step do
            if blocked[i]~=id then return end
        end
        local floor={height=0}
        approaches[last]=floor
        for i=first,last,step do
            region[i],blocked[i],code[i]=floor,nil,0
        end
        return floor
    end
    -- A flight ending at the layout boundary has no lower floor
    -- cell. Its last riser still supplies the lower datum.
    for k,step in pairs(stairs) do
        if not stairs[k-stride] then
            local j=k+stride
            while stairs[j] do j=j+stride end
            local a,b=region[k-stride],region[j]
            local x,z,n=step[1],step[2],(j-k)/stride
            local count=courses(x,z,n)
            if count and a and not b then b=approach(x,z-1,1,j)
            elseif count and b and not a then a=approach(x,z+n,-1,k-stride) end
            if j>=H*stride and j-k>stride then b={height=0} end
            if a and a~=b then
                -- A cave landing can use the same movement code as
                -- the floor below. Confirm the top by the painted
                -- south rim either side of the stair opening.
                local function rim(dir)
                    local edge=k+dir
                    while stairs[edge] do edge=edge+dir end
                    local side=x+edge-k
                    return region[edge-stride]==a and not region[edge] and side>=0 and side<W
                        and l:collAt(side,z)==7 and l:midAt(side,z-1)~=l:midAt(x,z-1)
                end
                if a.raised then a.height=1
                elseif g.cave and b and (rim(-1) or rim(1)) then a.height=.5 end
                if b then links[#links+1]={a,b,count,k}
                elseif water[j] then shores[#shores+1]={a,false,count,k} end
            end
        end
    end
    -- A ridge can be reached from a ladder instead of a stair.
    -- The south side of an exposed north rim is the raised side.
    for k,a in pairs(region) do
        local b=region[k-stride]
        if a.raised and b and b~=a and not b.raised and (code[k]>=4 and code[k]<=14) then a.height=1 end
    end
    -- Propagate heights across linked tiers deterministically regardless of
    -- pairs(stairs) iteration order. A bounded loop prevents cyclic escalation.
    for _=1,math.min(#links,8) do
        local changed=false
        for _,link in ipairs(links) do
            local a,b=unpack(link)
            if b.height>=1 and a~=b and a.height<b.height+1 then
                a.height=b.height+1
                changed=true
            end
        end
        if not changed then break end
    end
    local poured=0
    if g.cave and stairEdge and not next(stairs) then
        for _,link in ipairs(falls(region,water,stride,function(k,side)
            local x,z=(k-1)%stride,math.floor((k-1)/stride)
            return x<W and stairEdge(pair,l:midAt(x,z),side,true,ts)==true
        end)) do links[#links+1]=link end
        poured=#links
    end
    local plan={revision=l._revision,stride=stride,stairEdge=stairEdge,loose=loose,bank=bank,pair=pair,rear=rear,rim=rims}
    local solved=stairEdge and climbs(links)
    if checkpoint then checkpoint(g) end
    if stairEdge and soak(shores) then solved=true end
    if (g.outdoor and bank or g.cave and solved)
        and shelves(g,region,blocked,water,rear,stride,pair,behavior,g.cave,ts) then solved=true end
    if minimum then
        -- Rebuild support, scenery and inland pools on the joined levels.
        -- A dry uphill path can move without lifting the sea at its foot.
        for _,k in ipairs(minimum) do
            local a=region[k]
            a.height,a.solved,solved=minimum.heights[k],true,true
        end
    end
    if checkpoint then checkpoint(g) end
    if solved then
        plan.approach={}
        for k,r in pairs(approaches) do
            if r.solved then plan.approach[k]=r.height end
        end
        for _,link in ipairs(shores) do links[#links+1]=link end
        support(g,plan,props,region,code)
        if checkpoint then checkpoint(g) end
        if bank then
            local count=0
            for k,id in pairs(blocked) do
                count=count+1
                if checkpoint and count%512==0 then checkpoint(g) end
                if bank(pair,id,behavior[id],ts) then blocked[k]=nil end
            end
            pockets(g,region,blocked,rims,stride,W,H,function(x,z)
                -- A cliff top can be marked as walkable inside a wall.
                local id=l:midAt(x,z)
                return bank(pair,id,behavior[id],ts)
            end)
            scenery(g,plan,region,blocked,H*stride)
        end
        if bank or poured>0 then pools(g,plan,region,water,stride,W,H) end
        -- Keep the individual row levels even when a patch cuts through
        -- the middle of a flight and neither landing is in view.
        plan.flight,plan.descent={},{}
        for _,link in ipairs(links) do
            local a,b,count,k=unpack(link)
            if count and a.solved then
                -- Distribute extra whole courses over the existing rows.
                -- A two-course row repeats its treads, so the individual
                -- risers remain the same height as on the other flights.
                local pitch=minimum and b and b.solved and math.max(1,(a.height-b.height)/count) or 1
                -- A prop can block the upper landing of one lane.
                -- Carry the solved height across the whole stair row.
                for j=0,math.abs(count)-1 do
                    local start,stop=math.floor(j*pitch+.5),math.floor((j+1)*pitch+.5)
                    local first=k+j*stride
                    while stairs[first-1] do first=first-1 end
                    while stairs[first] do
                        plan.flight[first]=count>0 and a.height-stop or a.height+start
                        if stop-start>1 then
                            plan.courses=plan.courses or {}
                            plan.courses[first]=stop-start
                        end
                        if count<0 then plan.descent[first]=true end
                        first=first+1
                    end
                end
            end
        end
    end
    for k,a in pairs(region) do
        if a.height>0 or a.solved then plan[k]=a.height end
        if g.outdoor and not minimum and code[k] and (k<=W or k>=(H-1)*stride or k%stride==1 or k%stride==W) then
            plan.edge=plan.edge or {}
            plan.edge[k]=a
        end
    end
    if minimum then
        plan.key=minimum.key
        if found and found.revision==l._revision and found.stairEdge==stairEdge
            and found.loose==loose and found.bank==bank and found.pair==pair then
            found.joined=plan
        end
    else cache[l]=plan end
    return plan
end

-- Each layout solves against its own lowest floor. Where two sealed
-- flights share a path, line up their measured ends for this patch
-- without changing the cached plan or lowering terrain below water.
local function align(g,stairEdge,loose,bank)
    local lift,base={},0
    local function endLevel(l,x,z,c)
        if not c then return end
        local plan=levels(g,l,c.pair,stairEdge,loose,bank)
        return plan.approach and plan.approach[z*plan.stride+x+1]
    end
    for _,n in ipairs(g.passages) do
        local p=n.passage
        if p.dz~=0 then
            local l,r=g.def.midLayout,n.def.midLayout
            local a=endLevel(l,p.x,p.z,g:at(p.x,p.z))
            local b=endLevel(r,p.x-n.ox,p.dz>0 and 0 or (r.trueHeight or r.height)-1,g:at(p.x,p.z+p.dz))
            if a and b then
                if lift[r] and lift[r]~=a-b then return end
                lift[r]=a-b
                base=math.min(base,a-b)
            end
        end
    end
    lift[g.def.midLayout]=0
    for l,h in pairs(lift) do lift[l]=h-base end
    return lift
end

-- Treat several consecutive stair cells as a single flight. Its
-- endpoints are the two adjoining walking surfaces. Ignore screen Y
-- when deciding which end is higher, for north-facing descents.
local function connect(g,x,z,c)
    local above=g:at(x,z-1)
    if above and above.steps then return end
    local nextCell,n,total=c,0,0
    repeat
        total=total+nextCell.steps.depth
        n=n+1
        nextCell=g:at(x,z+n)
    until not (nextCell and nextCell.steps)
    local a,b=height(above),height(nextCell)
    if a==0 and b==0 then return end
    if a==b then
        for j=z,z+n-1 do g:at(x,j).plate=a end
        return
    end
    local slope=(b-a)/total
    if above then above.apron=nil end
    local h=a
    for j=z,z+n-1 do
        local run=g:at(x,j).steps
        local to=j==z+n-1 and b or h+slope*run.depth
        run.low,run.high=math.min(h,to),math.max(h,to)
        run.rise,run.reversed,run.flight=(run.high-run.low)/run.profile.count,b>a,true
        h=to
    end
end
function P.plan(g,stairEdge,loose,bank)
    if not (g.high or stairEdge) or g.marine or g.grade then return end
    local rise=g.bankHeight or (g.cave and caveRise or .78)
    local lift=g.passages and align(g,stairEdge,loose,bank)
    -- The lowest ground of each map. Its rock starts from here.
    g.grounds=nil
    for l,courses in pairs(lift or {}) do
        g.grounds=g.grounds or {}
        g.grounds[l]=courses*rise
    end
    local joined=g.outdoor and bank and (g.routes or g.world) and module("routelevels").join(g,function(l,pair,minimum)
        return levels(g,l,pair,stairEdge,loose,bank,minimum)
    end)
    local stairs={}
    local s=g.survey or g
    for z=s.z0,s.z1 do
        if g.checkpoint and z%2==0 then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            local eligible=bank or c.coll~=7 or loose and loose(g.sources[c.pair],c.mid)
            if not c.void and not c.deck and (c.steps or c.coll~=255 and eligible) then
                local l,u,v=g:source(x,z)
                local bands=joined and joined[l] or levels(g,l,c.pair,stairEdge,loose,bank)
                local k=v*bands.stride+u+1
                local offset=lift and lift[l] or 0
                local run=c.steps
                if bands.flight then g.high,g.climb=true,true end
                if run and bands.flight and bands.flight[k] then
                    run.low=(bands.flight[k]+offset)*rise
                    run.courses=bands.courses and bands.courses[k] or 1
                    run.high,run.base=run.low+run.courses*rise,run.low
                    -- The last tread meets raised boards, not the ground
                    -- beneath them. The flanking rock keeps the full course.
                    local landing=g:at(x,z+1)
                    local deck=landing and not landing.steps and landing.deck
                    if deck and deck>run.low and deck<run.high then run.low=deck end
                    run.rise=(run.high-run.low)/(run.profile.count*run.courses)
                    run.reversed,run.flight,c.climb=bands.descent[k] or false,true,true
                    local above=g:at(x,z-1)
                    if above then above.apron=nil end
                elseif run then
                    stairs[#stairs+1]={x,z,c}
                elseif bands[k] and (c.coll~=7 or bands.flight) then
                    c.climb=bands.flight~=nil
                    if bands[k]+offset>0 then c.plate=(bands[k]+offset)*rise end
                    -- The two painted rows at the back of a raised floor
                    -- belong to its own ledge, below any rock behind it.
                    if c.plate and bands.rim[k] then c.rearRim=true end
                end
            end
        end
    end
    for _,step in ipairs(stairs) do connect(g,unpack(step)) end
end

-- A script can close the path with an obstacle covering both stamps.
-- Inherit the neighbouring ground on either side of the obstruction.
function P.barrier(g,x,z,c)
    if c.pair~="general__rom_082d4bfc" then return false end
    local j=c.mid==0x307 and z or c.mid==0x317 and z-1
    if not j or g:mid(x,j)~=0x307 or g:mid(x,j+1)~=0x317 then return false end
    local h=math.max(height(g:at(x-1,z)),height(g:at(x+1,z)))
    if h==0 then return false end
    c.plate=h
    c.stopper=c.mid==0x307 and "head" or "foot"
    local l,r=g:at(x-1,z),g:at(x+1,z)
    if l and r and l.plate==h and r.plate==h and l.mid==r.mid then c.soil=l.mid end
    return true
end
-- A boulder or a plinth can have a solid collision code even though
-- its footprint belongs to the upper path. Infer the support before
-- drawing the model, including its original contact stamp.
local function prop(g,x,z,c)
    if c.plate or c.void or c.coll~=7 or c.steps then return end
    local n=g:at(x,z+1)
    if c.entry and n and n.ladder then c.rest=n.plate;return end
    if not (c.stone or c.infill or c.mid==0xb7 or c.mid==0x9f or c.mid==0xaf) then return end
    local left,right=height(g:at(x-1,z)),height(g:at(x+1,z))
    local above,below=height(g:at(x,z-1)),height(g:at(x,z+1))
    if left+right+above>0 or n and n.ladder or c.elev==4 or c.elev==5 then
        local h=math.max(left,right,above,below)
        if h>0 then c.rest=h end
    end
end
function P.join(g,bank)
    if not g.high or g.marine or g.grade then return end
    local corners={}
    local s=g.survey or g
    local function vertex(i,j,h)
        local k=g.key(i,j)
        if not corners[k] or corners[k]<h then corners[k]=h end
    end
    for z=s.z0,s.z1 do
        if g.checkpoint and z%4==0 then g.checkpoint(g) end
        for x=s.x0,s.x1 do prop(g,x,z,g:at(x,z)) end
    end
    for z=s.z0,s.z1 do
        if g.checkpoint and z%4==0 then g.checkpoint(g) end
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            local h=c.plate or c.rest
            if h then
                c.plate=h
                if g.cave and h<(g.bankHeight or caveRise) then g.lowRise=h end
                vertex(x,z,h);vertex(x+1,z,h);vertex(x,z+1,h);vertex(x+1,z+1,h)
            elseif bank(g,x,z) then c.weld=true end
        end
    end
    if next(corners) then
        g.corners=corners
        if g.lowRise then
            -- Two independent ledges can touch with no intervening
            -- floor. Keep the low landing's surrounding rock separate.
            for z=s.z0,s.z1 do
                if g.checkpoint and z%4==0 then g.checkpoint(g) end
                for x=s.x0,s.x1 do
                local c=g:at(x,z)
                local h=c.plate
                if c.weld then
                    h=math.max(corners[g.key(x,z)] or 0,corners[g.key(x+1,z)] or 0,
                        corners[g.key(x,z+1)] or 0,corners[g.key(x+1,z+1)] or 0)
                end
                if h==g.lowRise then c.lowBank=h end
                end
            end
        end
    end
end

local function rim(m,g,x,z,h,dx,dz,u,v)
    local n=g:at(x+dx,z+dz)
    if n and n.plate==h then return end
    if n and n.weld and n.lowBank==g:at(x,z).lowBank then
        -- Back a low apron or a returning cliff foot with the exposed
        -- landing edge. Neither reaches the top of the adjacent path.
        local edges=g.cave and n.bankEdges
        if not edges or n.bankBase>=h then return end
        -- A flank also exposes part of the landing unless its whole
        -- cross section has already been brought up to path height.
        local edge=edges[dz==1 and 1 or dz==-1 and 3 or dx==1 and 4 or 2]
        local flank=edge=="west" or edge=="east"
        if not (dz~=0 and flank and not (dz==-1 and n.bankEnd==h)
            or dz==1 and edge=="back" or dz<=0 and edge==0) then return end
    end
    local run=n and n.steps
    if dz~=0 and run and run.flight then
        local upper=(dz>0)~=run.reversed
        if math.abs(h-(upper and run.high or run.low))<.00001 then return end
    end
    local l,r=x+.5+(dx-dz)*.5,x+.5+(dx+dz)*.5
    local t,b=z+.5+(dz+dx)*.5,z+.5+(dz-dx)*.5
    local lip=g.cave and .185 or .211
    local low=h-lip
    m:quad({l,h,t},{r,h,b},{r,low,b},{l,low,t},u,v,1,lip,1.04,nil,21)
    m:quad({l,low,t},{r,low,b},{r,0,b},{l,0,t},u,v+lip,1,1-lip,1.08,nil,21)
end
function P.begin(m,g,c)
    g.lift=c.plate
    g.lowVertex,g.lowBox=#m.vertices,#m.solids
end
function P.finish(m,g,c,x,z)
    local h=c.plate
    for i=g.lowVertex+1,#m.vertices do
        local p=m.vertices[i]
        p[2]=p[2]+h
        if g.cave and p[9]==5 then p[9]=0 end
    end
    for i=g.lowBox+1,#m.solids do
        local box=m.solids[i]
        box.lo={box.lo[1],box.lo[2]+h,box.lo[3]}
        box.hi={box.hi[1],box.hi[2]+h,box.hi[3]}
    end
    g.lift=nil
    local u,v=g:sampleOr(g.cave and g.geology.wall or 0x79,x,z,c.pair)
    rim(m,g,x,z,h,0,-1,u,v)
    rim(m,g,x,z,h,1,0,u,v)
    rim(m,g,x,z,h,0,1,u,v)
    rim(m,g,x,z,h,-1,0,u,v)
end
return P
