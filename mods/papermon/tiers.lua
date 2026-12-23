-- Painted rock is a contour map. A front, a flank and the turns between
-- them continue one edge at one level, however far it winds. Where several
-- edges run together the picture cannot be a real surface. Settle the edges
-- on the strongest evidence, then ease the ground into whatever is left.
local T={}
local dx,dz={0,1,0,-1},{-1,0,1,0}
local opposite={3,4,1,2}

-- A large hillside takes many frames to settle. Rest every few cells.
local function rest(g,i,every)
    if g.checkpoint and i%every==0 then g.checkpoint(g) end
end
-- The four corners of a profile, clockwise from the north-west, as a
-- fraction of its course. A rear rim starts at its foot.
local function west(v)
    if v=="west" then return 0 elseif v=="east" or v=="face" then return 1 end
    return v
end
local function east(v)
    if v=="east" or v=="face" then return 0 elseif v=="west" then return 1 end
    return v
end
local function corners(edges)
    local n,s=edges[1],edges[3]
    if n=="back" then return 0,0,east(s),west(s) end
    return west(n),east(n),east(s),west(s)
end
T.corners=corners

-- Join cells into clusters with a fixed step between their levels. The
-- cluster keeps one offset per cell, so merging two of them is exact.
local function union(parent,step,a,b,h)
    -- h is the level of b above a. Both are cluster roots.
    parent[b],step[b]=a,h
end
local function find(parent,step,a)
    local root,level=a,0
    while parent[root] do level=level+step[root];root=parent[root] end
    local h=level
    while parent[a] do
        local above,rise=parent[a],step[a]
        parent[a],step[a]=root,h
        a,h=above,h-rise
    end
    return root,level
end

-- A rear turn is drawn wherever a flank has to stop. Several flanks can
-- stop along one rim, so what touches a turn counts for less.
local function rear(edges) return edges[1]=="back" or edges[2]=="back" or edges[4]=="back" end
local function certain(c,n)
    return (rear(c.bankEdges) or rear(n.bankEdges)) and .5 or 1
end

-- Read a level for every edge that some landing anchors. landing returns
-- the base that the ground beside a cell suggests, and how far to trust it.
function T.levels(g,cells,rise,turns,landing)
    -- Clusters go by number. The ground comes first.
    local parent,step={false},{0}
    local ground,count,number=1,1,{}
    local links={}
    local function cluster(c)
        local i=number[c]
        if not i then
            count=count+1
            i=count
            number[c],parent[i],step[i]=i,false,0
        end
        return i
    end
    -- One edge, and one unbroken cap, each keep a single level.
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        local c,x,z=unpack(q)
        if not c.void then
            for i=2,3 do
                local n=g:at(x+dx[i],z+dz[i])
                local a,b=c.bankEdges[i],n and not n.void and n.bankEdges and n.bankEdges[opposite[i]]
                if b then
                    local from,to=cluster(c),cluster(n)
                    if turns(c,n,i) then links[#links+1]={from,to,0,.5}
                    elseif a==b and a~="back" and (type(a)=="string" or a==1 and c.bankEdges==n.bankEdges) then
                        local p,h=find(parent,step,from)
                        local r,k=find(parent,step,to)
                        if p~=r then union(parent,step,p,r,h-k) end
                    elseif a==b and a==1 then links[#links+1]={from,to,0,certain(c,n)}
                    elseif type(a)=="number" and type(b)=="number" and a~=b then
                        links[#links+1]={from,to,(a-b)*rise,certain(c,n)}
                    end
                end
            end
        end
    end
    -- A cluster can touch another all along its length. Let the steps that
    -- most of the shared edge agrees on settle first.
    local function settle()
        repeat
            local votes,list={},{}
            local open=0
            for idx=1,#links do
                rest(g,idx,64)
                local q=links[idx]
                links[idx]=nil
                local p,h=find(parent,step,q[1])
                local r,k=find(parent,step,q[2])
                -- Once both ends are in one cluster they stay there.
                if p~=r then
                    open=open+1
                    links[open]=q
                    local level=h+q[3]-k
                    if r<p then p,r,level=r,p,-level end
                    -- Two clusters can disagree about the step between them.
                    local pair=p*(count+1)+r
                    local vote=votes[pair]
                    while vote and math.abs(vote[3]-level)>1/2048 do vote=vote[5] end
                    if not vote then
                        vote={p,r,level,0,votes[pair]}
                        votes[pair]=vote
                        list[#list+1]=vote
                    end
                    vote[4]=vote[4]+q[4]
                end
            end
            -- The strongest come first, and equals in the order they were met.
            local weights,equals={},{}
            for idx,vote in ipairs(list) do
                rest(g,idx,64)
                local w=vote[4]
                if not equals[w] then equals[w]={};weights[#weights+1]=w end
                table.insert(equals[w],vote)
            end
            table.sort(weights,function(a,b) return a>b end)
            -- A merge changes the votes of both sides. Anything weaker
            -- that touches either one waits for the next count.
            local held,joined={},false
            for _,w in ipairs(weights) do
                for idx,vote in ipairs(equals[w]) do
                    rest(g,idx,64)
                    local a,b=vote[1],vote[2]
                    if not (held[a] or held[b]) then
                        union(parent,step,a,b,vote[3])
                        joined=true
                    end
                    held[b]=true
                    if a~=ground then held[a]=true end
                end
            end
        until not joined
    end
    -- The end of a flank says little about the course it belongs to. The
    -- art often lets a flank run out against a path at any height.
    local landings={{},{},{}}
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        local c,x,z=unpack(q)
        if not c.void then
            local base,weight,certainty=landing(c,x,z)
            local list=base and landings[certainty]
            if list then list[#list+1]={ground,cluster(c),base,weight} end
        end
    end
    for _,list in ipairs(landings) do
        for _,q in ipairs(list) do links[#links+1]=q end
        settle()
    end
    local levels={}
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        if not q[1].void then
            local root,h=find(parent,step,cluster(q[1]))
            if root==ground then levels[q[1]]=math.floor(h/rise*1024+.5)/1024*rise end
        end
    end
    return levels
end

-- The height a cell is drawn at in each corner, clockwise from the
-- north-west. unsloped ignores a south end that already ramps to a path.
local function heights(c,course,unsloped)
    if c.capCorners then return unpack(c.capCorners) end
    local a,b,d,e=corners(c.bankEdges)
    local base=c.bankBase
    local north=c.bankStart or base
    a,b,d,e=north+a*course,north+b*course,base+d*course,base+e*course
    if c.bankEnd and not unsloped then d,e=c.bankEnd,c.bankEnd end
    return a,b,d,e
end
function T.heights(c,course,unsloped)
    local q={heights(c,course,unsloped)}
    if c.warp then for i=1,4 do q[i]=q[i]+c.warp[i] end end
    return q
end

local cx,cz={0,1,1,0},{0,0,1,1}
-- Open ground on a walking level, which the rock beside it answers to.
local function path(n)
    return n.climb and (n.coll==0 or n.coll==0x2b)
        and not (n.bankEdges or n.void or n.steps or n.deck or n.layered or n.form or n.water)
end
-- The high side of a rear corner runs on level beside it. Next to a lower
-- path its crest would stand up alone.
local function proud(g,c,x,z,h)
    local level
    for i=2,4,2 do
        local n=c.bankEdges[i]==1 and g:at(x+dx[i],z+dz[i])
        if n and path(n) and c.bankBase+h>(n.plate or 0)+1e-4 then
            level=level or {}
            level[i==2 and 2 or 1],level[i==2 and 3 or 4]=n.plate or 0,n.plate or 0
        end
    end
    return level
end
-- The cells around a corner in reading order, by which corner of theirs it is.
local around={3,4,2,1}
local span=8192
local function key(x,z) return (z+2048)*span+x+2048 end
-- A tier can run out against a path far above or below it. No single
-- height suits both. Settle that corner on the path, and the torn corners
-- behind it on the level most of their cells agree on. The rock climbs
-- away from there by no more than one course a cell. Nothing else moves.
function T.ease(g,cells,rise,course,fixed)
    -- Most rock is nowhere near a path. Only weigh the corners that touch
    -- one, and those that a tear or a slope leads to from there.
    local member,points,anchors={},{},{}
    local function stands(q)
        if not q.now then
            local c=q[1]
            q.course=course(g,c)
            q.now={heights(c,q.course)}
            q.flat=c.bankEnd and {heights(c,q.course,true)} or q.now
        end
        return q.now
    end
    -- Only a path has a height the rock must answer to. Scenery holds the
    -- corner where it is.
    local function beside(x,z)
        local floors,uneven,held
        for i=1,4 do
            local n=g:at(x-cx[i],z-cz[i])
            if n and not (n.void or n.bankEdges or n.coll==255) then
                if not path(n) then held=true
                else
                    floors=floors or {}
                    floors[#floors+1]={n.plate or 0,i>2}
                    uneven=uneven or math.abs(floors[1][1]-(n.plate or 0))>1e-4
                end
            end
        end
        return floors,uneven,held
    end
    local function weigh(p)
        local first=p.claims[1]
        p.level=first and first[1] or p.foot
        if first and not p.held then
            local floors,uneven,held=beside(p.x,p.z)
            p.held=held
            if p.crest then
                for i=1,#p.claims do
                    if p.claims[i][1]>p.crest+1e-4 then
                        p.claims[#p.claims+1]={p.crest,p.crest}
                        break
                    end
                end
            end
            local torn,sheer
            local count,most={},0
            local bottom,top
            for _,claim in ipairs(p.claims) do
                local h,hidden=claim[1]
                local votes=(count[h] or 0)+1
                count[h]=votes
                if votes>most or votes==most and h<p.level then p.level,most=h,votes end
                if floors then
                    local near=math.huge
                    for _,f in ipairs(floors) do
                        -- A drop on the far side of the rock stays hidden.
                        local d=claim[2]-f[1]
                        if claim[3] and f[2] and d>0 then hidden=true end
                        near=math.min(near,hidden and 0 or math.abs(d))
                    end
                    if near>rise*1.01 then sheer=true end
                end
                if not hidden then
                    bottom,top=math.min(bottom or h,h),math.max(top or h,h)
                end
            end
            bottom,top=bottom or p.level,top or p.level
            torn=top-bottom>rise*1.01 or p.crest and top>p.crest+1e-4
            if not p.held and floors then
                -- Two paths at different levels explain a ledge between them.
                if sheer or torn and not uneven then
                    local best
                    for _,f in ipairs(floors) do
                        if not best or math.abs(f[1]-p.level)<math.abs(best-p.level) then best=f[1] end
                    end
                    p.level,p.eased=best,true
                    anchors[#anchors+1]=p
                else p.held=true end
            elseif not p.held then
                p.torn=torn or top-bottom>1e-4 or p.toe and math.abs(p.toe-p.level)>1e-4
            end
        end
        p.solved=p.level
    end
    local function point(x,z)
        local k=key(x,z)
        local p=points[k]
        if p~=nil then return p end
        p=false
        for _,i in ipairs(around) do
            local q=member[key(x-cx[i],z-cz[i])]
            if q then
                local c,now=q[1],stands(q)
                p=p or {x=x,z=z,claims={}}
                if fixed(c) then p.held=true end
                -- A rear rim hides whatever is behind it, so long as that
                -- stays below its crest. Its foot says nothing more.
                if i<3 and c.bankEdges[1]=="back" and not c.capCorners then
                    -- The toe of a rear corner is open ground again.
                    if c.bankEdges[i==1 and 4 or 2]==0 then p.toe=math.max(p.toe or now[i],now[i]) end
                    p.foot=p.foot or now[i]
                    p.crest=math.min(p.crest or math.huge,now[i]+q.course)
                else p.claims[#p.claims+1]={now[i],q.flat[i],i<3} end
            end
        end
        points[k]=p
        if p then weigh(p) end
        return p
    end
    local alone=false
    for idx,q in ipairs(cells) do
        rest(g,idx,128)
        local c,x,z=unpack(q)
        if not c.void and c.bankBase then
            member[key(x,z)]=q
            if c.bankEdges[1]=="back" and not (c.capCorners or fixed(c)) then
                q.proud=proud(g,c,x,z,course(g,c))
                alone=alone or q.proud~=nil
            end
        end
    end
    local trail,s={},g.survey or g
    for z=s.z0,s.z1 do
        rest(g,z-s.z0+1,2)
        for x=s.x0,s.x1 do
            local n=g:at(x,z)
            if n and path(n) then
                for i=1,4 do trail[key(x+cx[i],z+cz[i])]=true end
            end
        end
    end
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        local x,z=q[2],q[3]
        if member[key(x,z)] then
            for i=1,4 do
                if trail[key(x+cx[i],z+cz[i])] then point(x+cx[i],z+cz[i]) end
            end
        end
    end
    if #anchors==0 and not alone then return end
    -- Follow the tear from the path into the rock behind it.
    local head=1
    while head<=#anchors do
        rest(g,head,64)
        local p=anchors[head]
        for i=1,4 do
            local x,z=p.x-cx[i],p.z-cz[i]
            local c=g:at(x,z)
            for j=1,c and c.bankEdges and 4 or 0 do
                local n=point(x+cx[j],z+cz[j])
                if n and n.torn and not n.eased then n.eased=true;anchors[#anchors+1]=n end
            end
        end
        head=head+1
    end
    -- Both corners must belong to the same piece of rock.
    local function relax(queue,sign)
        local k=1
        while k<=#queue do
            rest(g,k,64)
            local p=queue[k]
            local limit=p.solved+sign*rise
            for i=1,4 do
                local x,z=p.x-cx[i],p.z-cz[i]
                local c=g:at(x,z)
                if c and c.bankEdges and not c.void then
                    for j=1,4 do
                        local n=point(x+cx[j],z+cz[j])
                        if n and n~=p and not n.held and (n.solved-limit)*sign>1e-6 then
                            n.solved,n.eased=limit,true
                            queue[#queue+1]=n
                        end
                    end
                end
            end
            k=k+1
        end
    end
    local low={unpack(anchors)}
    relax(anchors,1)
    relax(low,-1)
    local laid,lone={},{}
    for idx,q in ipairs(cells) do
        rest(g,idx,64)
        local c,x,z,level=q[1],q[2],q[3],q.proud
        if member[key(x,z)]==q and not fixed(c) then
            local n,e,_,w=unpack(c.bankEdges)
            local near={}
            local moved=level~=nil
            for i=1,4 do
                local p=points[key(x+cx[i],z+cz[i])]
                near[i]=p and p.eased and p.solved
                if near[i] and math.abs(near[i]-stands(q)[i])>1e-4 then moved=true end
            end
            if moved then
                local now=stands(q)
                -- A rear rim brought level with the rock behind it has
                -- nothing left to hide. Lay a cap straight over it.
                local rim=(n=="back" or e=="back" or w=="back") and not c.capCorners
                local top=n=="back" and rim and math.max(now[3],now[4])
                local warp={}
                level=level or {}
                for i=1,4 do
                    local from=top and i<3 and top or now[i]
                    level[i]=near[i] or level[i] or from
                    warp[i]=level[i]-from
                    if math.abs(warp[i])<1e-4 then warp[i]=0 end
                end
                if rim then
                    c.capCorners=level
                    laid[c]=true
                else c.warp=warp end
            else
                c.warp=nil
                -- Where a rear corner ends on a path, only its neighbour
                -- still reaches up to its crest.
                if n=="back" and not c.capCorners then
                    local now=stands(q)
                    if math.max(now[3],now[4])<c.bankBase+q.course-1e-4 then lone[#lone+1]={c,x,z,now} end
                end
            end
        end
    end
    -- A lone corner comes down with the rock that it leans on.
    for idx,q in ipairs(lone) do
        rest(g,idx,64)
        local c,x,z,now=unpack(q)
        local crest=c.bankBase+course(g,c)
        for i=2,4,2 do
            local n=c.bankEdges[i]==1 and g:at(x+dx[i],z+dz[i])
            if n and laid[n] then
                local a,b=n.capCorners[i==2 and 1 or 2],n.capCorners[i==2 and 4 or 3]
                if crest>math.max(a,b)+1e-4 then
                    local level=math.max(now[3],now[4])
                    c.capCorners=i==2 and {level,a,b,now[4]} or {a,level,now[3],b}
                end
            end
        end
    end
end
-- Shift finished vertices of one cell onto its eased corners. A stamp is
-- often flat well before its corner. The shift must not press that foot
-- below the lowest corner. Beside a level cap the relief fades out toward
-- the straight edge that the two share.
-- Two cells draw every edge, so what happens there has to follow from its
-- own two corners. The rest of the cell only counts inside.
function T.bend(m,first,x,z,q,level,straight)
    local a,b,c,d=unpack(level)
    local lowest=math.min(a,b,c,d)
    for i=first,#m.vertices do
        local p=m.vertices[i]
        local u,v=math.max(0,math.min(1,p[1]-x)),math.max(0,math.min(1,p[3]-z))
        local y=p[2]+(q[1]*(1-u)+q[2]*u)*(1-v)+(q[4]*(1-u)+q[3]*u)*v
        local out={v,1-u,1-v,u}
        local floor=math.min(p[2],lowest)
        for k=1,4 do
            local n=k%4+1
            if out[k]<1e-6 then
                floor=(q[k]~=0 or q[n]~=0) and math.min(level[k],level[n]) or -math.huge
                break
            end
        end
        y=math.max(y,floor)
        local fade=0
        for k=1,4 do
            if straight[k] then
                -- The edges that meet this one keep their relief.
                local side=math.min(out[k%4+1],out[(k+2)%4+1])
                fade=math.max(fade,(1-out[k])*(side<out[k] and side/out[k] or 1))
            end
        end
        p[2]=y+((a*(1-u)+b*u)*(1-v)+(d*(1-u)+c*u)*v-y)*fade
    end
end
return T
