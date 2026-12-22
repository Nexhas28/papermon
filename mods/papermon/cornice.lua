-- A continuous band of top colour can turn into a divider for several
-- tiles before the same moulding and skirting resume. Follow the top in
-- half-tile lanes. Keep the two vertical courses separate from the lid.
local _,module=...
local A,Relief,Mesh=module("architecture"),module("relief"),module("mesh")
local Walls,Partitions,Openings=module("walls"),module("partitions"),module("openings")
local C={}
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local overhang=.04
local projection=6/16

-- Read the first break in a flat top and the stripe between its two
-- outlines. The same stripe must recur on both sides of a projection.
local function probe(g,x,z,limit)
    local function ink(i) return Relief.ink(g,x,z+i) end
    local top=ink(0)
    if top<=0 then return end
    local n=1
    while n<=limit and ink(n)==top do n=n+1 end
    if n<4 or n>limit then return end
    local edge,band=ink(n),ink(n+1)
    if edge<=0 or band<=0 or edge==band then return end
    -- An inset line followed by a matching outline belongs to the lid.
    -- The next half stamp holds the fascia or the head of a doorway.
    if band==top then
        local face=ink(n+3)
        if n==5 and ink(n+2)==edge and face>0 and face~=top and face~=edge then
            return 8,8,top,edge,band
        end
        return
    end
    local k=2
    while k<8 and ink(n+k)==band do k=k+1 end
    if k<4 or k==8 or ink(n+k)<=0 then return end
    return n,k+1,top,edge,band
end

local function measure(g,l,r,z,last)
    local lanes={}
    local fold,trim,top,edge,band
    local count=0
    for i=l*2,r*2-1 do
        -- Corners turn through the outer four pixels of a stamp.
        local n,h,t,e,b=probe(g,i*8+(i%2==0 and 4 or 3),z*16,(last-z-1)*16)
        if not n then return end
        if not trim then trim,top,edge,band=h,t,e,b end
        if h~=trim or t~=top or e~=edge or b~=band then return end
        if n<=8 then
            if fold and n~=fold then return end
            fold,count=n,count+1
        end
        lanes[#lanes+1]={x=i/2,offset=n}
    end
    if count<#lanes*.6 then return end
    for _,q in ipairs(lanes) do
        q.offset=q.offset-fold
        if q.offset%8~=0 then return end
    end
    return lanes,fold,trim,top==band
end

-- The baseboard sometimes ends eight rows into the first walkable
-- cell. Align the votes by the depth of each half stamp. Require the
-- same outlined stripe across several columns, including a return.
-- A clean section can fill in behind shelves and other overprints.
local function footing(g,lanes,z)
    local votes={}
    for _,q in ipairs(lanes) do
        for extra=0,8,8 do
            local x,y=q.x*16+4,z*16+q.offset+28+extra
            local a,b=Relief.ink(g,x,y),Relief.ink(g,x,y+1)
            local c,d=Relief.ink(g,x,y+2),Relief.ink(g,x,y+3)
            if a>0 and b>0 and d>0 and a~=b and b==c and c~=d then
                local key=table.concat({extra,a,b,d},":")
                local vote=votes[key] or {n=0,extra=extra}
                votes[key]=vote
                vote.n=vote.n+1
                vote.corner=vote.corner or q.offset>0
                if q.offset==0 then vote.sample=vote.sample or q end
                if extra>0 then q.stripe=vote end
            end
        end
    end
    local best,tied
    for _,vote in pairs(votes) do
        if not best or vote.n>best.n then best,tied=vote,false
        elseif vote.n==best.n then tied=true end
    end
    if not best or tied or best.extra==0 or not best.corner or not best.sample or best.n<math.max(4,#lanes/4) then return 0 end
    for _,q in ipairs(lanes) do
        local x,row=math.floor(q.x),z+2+math.floor(q.offset/16)
        if not A.inside(g,x,row) or g:at(x,row).threshold then return 0 end
    end
    for _,q in ipairs(lanes) do
        q.foot=q.stripe==best and q or best.sample
    end
    return best.extra
end

-- A post spans the wall and the first few rows of the floor. Look
-- for a vertical rib that continues across the seam and rounds off
-- against the floor. The opposite half of the panel is clean backing.
local function post(g,q,z,paint)
    local x=math.floor(q.x)
    local floor=g:at(x,z+2)
    if not A.inside(g,x,z+2) or floor.coll~=0 or floor.threshold or paint[g.key(x,z+2)]~=nil then return end
    local left=q.x==x
    local function ink(i,j)
        return Relief.ink(g,x*16+(left and i or 15-i),(z+1)*16+j)
    end
    local edge=ink(6,15)
    if edge<=0 or edge==ink(0,15) or edge==ink(5,15) or ink(0,15)==ink(5,15) then return end
    for i=0,6 do
        local c=ink(i,15)
        if c<=0 or ink(i,4)~=c or ink(i,16)~=c or ink(i,19)~=c then return end
    end
    if ink(5,20)~=edge or ink(4,22)~=edge or ink(0,23)~=edge or ink(0,24)==edge then return end
    floor.wallCut=floor.wallCut or {}
    floor.wallCut[left and 1 or 2]=.5
    q.post=left and 1 or -1
end

-- A free-standing back wall can use part of its second blocked row
-- as floor. Keep the entire run straight and leave connected corners,
-- thresholds and landings anchored to their neighbours.
local function setback(g,l,r,z)
    if A.inside(g,l-1,z) or A.inside(g,r,z) then return 0 end
    local space=0
    for x=l,r-1 do
        local c=g:at(x,z+2)
        if g:at(x,z).wallTurn or g:at(x,z+1).coll~=7 or g.panel[g.key(x,z+1)] then return 0 end
        if c then space=math.max(space,c.wallClearance or 0) end
    end
    return math.min(1,space)
end

local function plan(g,paint,l,r,z,last)
    if r==l then return end
    local short=r-l<3
    if short and not (g:at(l,z).wallTurn or g:at(r-1,z).wallTurn) then return end
    local lanes,fold,trim,lined=measure(g,l,r,z,last)
    if not lanes or short and not lined then return end
    -- A half-cell turn can borrow the upper eight pixels of a floor.
    -- A divider can only consume whole additional rows of solid wall.
    for i,q in ipairs(lanes) do
        local x=math.floor(q.x)
        local j=math.floor(q.offset/16)
        if j>0 and lanes[i%2==1 and i+1 or i-1].offset~=q.offset then return end
        for row=z+2,z+1+math.ceil(q.offset/16) do
            local c=g:at(x,row)
            if not A.inside(g,x,row) or c.threshold or c.swept or c.upright or c.artCrop
                or paint[g.key(x,row)]~=nil or g.panel[g.key(x,row)] or (row<=z+1+j and c.coll~=7) then return end
        end
    end

    local extra=lined and 0 or footing(g,lanes,z)
    -- The projecting trim hides a narrow strip at the top of the
    -- lower panel. Add that clearance above the art, never scale it.
    local lift=lined and projection*depth/rise or 0
    local height=(32+extra-fold)/16/rise+lift
    local front=z+2-(lined and setback(g,l,r,z) or 0)
    local lip=lined and projection or overhang
    local run={z=z,fold=fold,trim=trim,height=height,front=front,lip=lip,back=front-fold/16/depth+(lined and projection or 0),
        lanes=lanes,extra=extra,lined=lined,lift=lift}
    for i,q in ipairs(lanes) do
        local x=math.floor(q.x)
        q.front=front+q.offset/16
        local c=g:at(x,z)
        if lined then
            q.door=g:at(x,z+1).coll==0x72
            if not q.door and not g.panel[g.key(x,z+1)] then post(g,q,z,paint) end
        end
        if extra>0 then
            local tile=g:at(x,math.floor(q.front))
            tile.wallCut=tile.wallCut or {}
            tile.wallCut[i%2==1 and 1 or 2]=q.front%1+extra/16
        end
        if i%2==1 then
            c.cornice=run
            c.wallRows=2+math.floor(q.offset/16)
            c.wallHeight=height
            for j=2,c.wallRows-1 do
                paint[g.key(x,z+j)]=false
                g:at(x,z+j).swept=true
                g:at(x,z+j).wallOwner=z
            end
        end
    end
    g.cornices[#g.cornices+1]=run
end

-- Paintings, boards and other fixtures can interrupt an otherwise
-- continuous fascia. Match the top outline and the last four rows of
-- skirting independently. Only move a lane if both shift together.
local function signature(g,u,y)
    local a,b=Relief.ink(g,u,y-4),Relief.ink(g,u,y-3)
    local c,d=Relief.ink(g,u,y-2),Relief.ink(g,u,y-1)
    if a<=0 or b<=0 or c<=0 or d<=0 or a==b and b==c and c==d then return end
    return table.concat({a,b,c,d},",")
end

local function displacement(g,paint,z,q,fold,feet)
    local x=math.floor(q.x)
    local floor=g:at(x,z+2)
    if not A.inside(g,x,z+2) or floor.threshold or floor.wallOwner or floor.elevation
        or floor.sideWall or floor.upright or floor.swept or floor.artCrop or floor.wallCut
        or g.panel[g.key(x,z+2)] then return 0 end
    if not q.exposed and (floor.coll~=0 or paint[g.key(x,z+2)]~=nil) then return 0 end
    local base=z*16+32
    local function agrees(delta)
        local matches=0
        for u=q.x*16+1,q.x*16+6 do
            local foot=signature(g,u,base+delta)
            if foot and (feet[foot] or 0)>=2 and signature(g,u,base)~=foot then matches=matches+1 end
        end
        return matches>=4
    end
    local shift=q.lead-fold
    if agrees(shift) then return shift end
    -- An inset outline can turn two rows before the actual edge.
    -- Only include it in the lid if the skirting confirms that depth.
    if shift>=4 and shift<=6 and Relief.ink(g,q.u,z*16+q.lead+1)==q.top and agrees(shift+2) then return shift+2 end
    return 0
end

local function resolveSteps(g,paint,cap,z,lanes,support)
    if cap.start~=0 or cap.left%1~=0 or cap.right%1~=0 then return end
    local fold,base=cap.fold*16,z*16
    local edges={}
    for _,q in ipairs(lanes) do
        local x=math.floor(q.x)
        local head,lower=g:at(x,z),g:at(x,z+1)
        if g.panel[g.key(x,z)] or head.stairHeader then return end
        q.crop=head.artCrop
        -- A fitted object claims whole tiles. The original wall can still
        -- turn in an uncovered half tile alongside its painted bounds.
        local panel=g.panel[g.key(x,z+1)]
        local obj=lower.object
        if panel and q.lead>fold and obj and obj.art and paint[g.key(x,z+2)]
            and g:at(x,z+2).object==obj then
            local start=(q.x-obj.left)*16
            q.exposed=start+8<=obj.art[1] or start>=obj.art[1]+obj.art[3]
        end
        if not q.crop and not lower.artCrop and (not panel or q.exposed)
            and q.top>0 and q.edge>0 and q.lead>=fold and q.lead<=fold+8 then
            local key=table.concat({q.top,q.edge},",")
            local feet=edges[key] or {}
            edges[key]=feet
            q.feet=feet
            if q.lead==fold then
                -- A striped base can alternate colours within a lane.
                -- Give each distinct sample one vote per donor lane.
                local seen={}
                for u=q.x*16+1,q.x*16+6 do
                    local foot=signature(g,u,base+32)
                    if foot and not seen[foot] then
                        feet[foot]=(feet[foot] or 0)+1
                        seen[foot]=true
                    end
                end
            end
        end
    end
    local moved=0
    for _,q in ipairs(lanes) do
        if q.feet and q.lead>fold then
            q.offset=displacement(g,paint,z,q,fold,q.feet)
            if q.offset>0 then moved=moved+1 end
        end
        q.feet=nil
    end
    if moved==0 or support+moved<=#lanes/2 then return end

    -- Require the same outlined moulding on a projecting part and
    -- a recessed part. Leave fixtures that cover it in one piece.
    local bands,trim={},0
    for _,q in ipairs(lanes) do
        local u=q.u
        local n,h,t,e,b=probe(g,u,base,fold+8)
        if not q.crop and n==fold+q.offset and t~=b and h+fold<=16 then
            local key=table.concat({h,t,e,b,Relief.ink(g,u,base+n+h-1)},",")
            local band=bands[key] or {height=h,count=0}
            bands[key]=band
            band.count=band.count+1
            band[q.offset>0]=true
            q.band=band
        end
    end
    local best,tied
    for _,band in pairs(bands) do
        if band[true] and band[false] and band.count>=3 then
            if not best or band.count>best.count then best,tied=band,false
            elseif band.count==best.count then tied=true end
        end
    end
    if tied then best=nil end
    if best then trim=best.height end
    local lip=math.min(trim/2,4)/16
    local lift=lip*depth/rise
    local run={z=z,fold=fold,trim=trim,front=cap.front,back=cap.back+lip,height=cap.height+lift,
        lip=lip,lift=lift,lanes=lanes,extra=0,stepped=true}
    for i,q in ipairs(lanes) do
        local x=math.floor(q.x)
        q.front=cap.front+q.offset/16/depth
        q.inset=not best or q.band~=best
        q.band,q.u,q.top,q.edge,q.lead=nil,nil,nil,nil,nil
        local c=g:at(x,z)
        c.cornice,c.wallHeight=run,run.height
        if i%2==0 then c.leftFront,c.rightFront=lanes[i-1].front,q.front end
        if q.offset>0 then
            local floor=g:at(x,z+2)
            floor.wallCut=floor.wallCut or {}
            floor.wallCut[i%2==1 and 1 or 2]=q.offset/16
            if not run.reveal or not q.inset then run.reveal=q end
        end
    end
    g.cornices[#g.cornices+1]=run
    return true
end

local function panelStart(c,z)
    local mount=c.underlay or c.object
    if mount and mount.owner=="fixtures.lua" and mount.top==z and Relief.mountMatte(c.extent,mount) then return 0 end
    return c.extent.t
end

-- A fitted cabinet pulls the entire wall back one row. At either end a
-- half-width post can still have its last eight pixels on the floor.
-- Match both the change in lid depth and the displaced skirting. A
-- projecting fixture alone must never turn a floor stamp into a post.
local function fittedEnd(g,paint,z,cap,q,inner,dir)
    if q.lead~=inner.lead+8 or inner.lead~=cap.fold*16 or inner.top~=q.top or inner.edge~=q.edge then return end
    local x=math.floor(q.x)
    local head,foot=g:at(x,z),g:at(x,z+2)
    if not foot or foot.void or foot.coll~=0 or foot.threshold or foot.sideWall or foot.extent.n~=256
        or head.fixtureInset or head.cornerPost or g.panel[g.key(x,z)] or g.panel[g.key(x,z+1)] then return end
    local v=z*16+32
    if not signature(g,q.u,v+8) then return end
    for i=q.u-2,q.u+2 do
        for j=0,7 do
            if Relief.ink(g,i,v+j)~=Relief.ink(g,i-dir*8,v-8+j) then return end
        end
    end
    local nose=cap.front+.5/depth
    head.cornerPost=dir
    head.leftFront,head.rightFront=dir<0 and nose or cap.front,dir>0 and nose or cap.front
    -- Furniture may already have restored the entire stamp, including
    -- the grass in a pen. Otherwise borrow its uncovered half.
    if paint[g.key(x,z+2)]==nil and not foot.wallCut then
        foot.wallCut=dir<0 and {.5,0} or {0,.5}
        foot.postDonor={x-dir*.5,z+2}
    end
end

function C.fittedPost(m,x,z,cap,dir)
    local l=x+(dir<0 and 0 or .5)
    local r,h=l+.5,cap.height
    local f,nose=cap.front,cap.front+.5/depth
    local fold=cap.fold+.5
    m:quad({l,h,cap.back},{r,h,cap.back},{r,h,nose},{l,h,nose},l,z,.5,fold,1.06)
    m:quad({l,h,nose},{r,h,nose},{r,0,nose},{l,0,nose},l,z+fold,.5,2-cap.fold,1.09)
    for _,edge in ipairs({l,r}) do
        local a,b=edge==l and f or nose,edge==l and nose or f
        m:quad({edge,h,a},{edge,h,b},{edge,0,b},{edge,0,a},l+.25,z+fold,1/16,2-cap.fold,1.04)
    end
end

-- A cropped top can leave two whole courses below it. A majority of
-- detailed seams must continue down the wall. A door or a panel
-- restored behind a column can interrupt the pattern locally.
local function thirdCourse(g,paint,l,r,z)
    if r-l<3 then return false end
    local lid=g:mid(l,z)
    local joined=0
    for x=l,r-1 do
        local head,foot=g:at(x,z),g:at(x,z+2)
        local k=g.key(x,z+2)
        if head.mid~=lid or head.wallFront or not A.inside(g,x,z+2) or foot.pair~=head.pair
            or foot.extent.n~=256 or foot.wallOwner or foot.sideWall or foot.upright
            or foot.swept or foot.threshold or foot.artCrop or paint[k]~=nil then return false end
        -- A script can replace the closed door with a walkable hole.
        -- Keep the wall in place, but only solid neighbours vote on its height.
        if foot.coll~=7 then
            if not Openings.trace(g,x,z+1) then return false end
        elseif not g.panel[k] and A.continues(g,x,z+2,0,16) then joined=joined+1 end
    end
    return joined*2>r-l
end

-- Straight walls often have no separate fascia. Find the first
-- sustained band, allowing a one-pixel highlight along its rear edge.
-- Vote across the whole run so windows and fittings cannot change the
-- pitch from one panel to the next. A split vote leaves the wall alone.
local function straight(g,paint,l,r,z)
    if g.officeWall or g.partitionFold then
        local fold=g.officeWall and Partitions.officeFold or g.partitionFold
        -- A stair moves the whole wall back without changing its printed
        -- height. Keep the lid flush with the adjoining partition.
        local front=g:at(l,z).wallFront or z+2
        for x=l,r-1 do
            local c=g:at(x,z)
            if c.cornice or c.extent.n~=256 or (c.wallFront or z+2)~=front then return end
            -- The office profile comes from an intact panel. Doors,
            -- recessed fixtures and end posts interrupt its white strip.
            if not g.officeWall then
                if c.wallTurn or c.artCrop or c.wallFront and not c.wallFloor then return end
                if Relief.fold(g,x*16,z*16,16,0,7,true)~=fold*16 and not c.returnFold then return end
            end
        end
        local cap={left=l,right=r,start=0,fold=fold,front=front,back=front-fold/depth,height=(2-fold)/rise}
        for x=l,r-1 do g:at(x,z).wallCap=cap end
        return
    end
    if r-l<2 then return end
    local votes,lanes,deepest={},{},0
    local first=panelStart(g:at(l,z),z)
    local left,right=l+g:at(l,z).extent.l/16,r-1+g:at(r-1,z).extent.r/16
    for x=l,r-1 do
        local c=g:at(x,z)
        local a,b=c.extent,g:at(x,z+1).extent
        if c.cornice or c.returnFold or c.wallTurn or c.crossWall or not a.rect or not b.rect then return end
        if panelStart(c,z)~=first or a.b~=16 or a.l~=b.l or a.r~=b.r or b.t~=0 or b.b~=16 then return end
        if a.l>0 and (x~=l or A.inside(g,x-1,z)) or a.r<16 and (x~=r-1 or A.inside(g,x+1,z)) then return end
        for i=4,11,7 do
            local u,v=x*16+i,z*16+first
            -- A restored margin supplies no evidence for the fold.
            local ink=a.t==first and Relief.ink(g,u,v+1) or 0
            local n=2
            while n<=16 and Relief.ink(g,u,v+n)==ink do n=n+1 end
            -- A thin moulding has a dark rear outline, a transition
            -- row and two rows of highlight before the wallpaper.
            if n==2 and ink>0 then
                local rear,light,face=Relief.ink(g,u,v),Relief.ink(g,u,v+2),Relief.ink(g,u,v+4)
                if rear>0 and light>0 and rear~=ink and rear~=light and face~=ink and face~=light and face~=rear
                    and Relief.ink(g,u,v+3)==light then
                    ink,n=light,4
                end
            end
            local edge=Relief.ink(g,u,v+n)
            lanes[#lanes+1]={x=x+(i==4 and 0 or .5),u=u,top=ink,edge=edge,lead=n,offset=0}
            if ink>0 and n>=4 and n<=16 and edge>0 then
                if n<=8 and first+n<16 then votes[n]=(votes[n] or 0)+1 end
                deepest=math.max(deepest,n)
            end
        end
    end
    local fold,count,tied=nil,1,false
    for n,v in pairs(votes) do
        if v>count then fold,count,tied=n,v,false
        elseif v==count then tied=true end
    end
    if tied or not fold then return end
    for x=l,r-1 do
        local crop=g:at(x,z).artCrop
        if crop and (first>0 or crop[2]~=z or crop[4]<fold/16) then return end
    end
    local tall=first>0 and left==l and right==r and count>r-l and thirdCourse(g,paint,l,r,z)
    local rows=tall and 3 or 2
    local front=g:at(l,z).wallFront or z+rows
    local cap={left=left,right=right,start=first/16,fold=fold/16,front=front,
        back=front-fold/16/depth,height=(rows-(first+fold)/16)/rise}
    if front==z+2 and deepest>fold and resolveSteps(g,paint,cap,z,lanes,count) then return end
    if count>r-l then
        for x=l,r-1 do
            g:at(x,z).wallCap=cap
            if tall then
                g:at(x,z).wallRows=rows
                g:at(x,z+2).wallOwner=z
            end
        end
        if front==z+1 and first==0 and left==l and right==r then
            fittedEnd(g,paint,z,cap,lanes[1],lanes[2],-1)
            fittedEnd(g,paint,z,cap,lanes[#lanes],lanes[#lanes-1],1)
        end
    end
end

-- A recessed landing shares the rear of its cap with the stairs or
-- the return. Read only the uninterrupted half-stamp in front of it.
local function landing(g,paint,z)
    local bands,skirting,folds={},{},{}
    local function band(x)
        if not Walls.supported(g,x,z) or not Walls.supported(g,x,z+1) or not A.inside(g,x,z+2) then return end
        for j=z,z+1 do
            local c=g:at(x,j)
            if c.cornice or c.sideWall or c.swept or c.crossWall or c.artCrop or c.threshold
                or c.wallOwner and c.wallOwner~=z then return end
        end
        return A.landingBand(g,x,z)
    end
    for x=g.x0,g.x1 do
        local key,fold=band(x)
        if key then
            bands[x],folds[key]=key,fold
            local u,v=x*16+4,z*16+40
            local stripe=signature(g,u,v)
            if g:at(x,z+2).coll==0 and stripe and stripe==signature(g,u+8,v) then
                skirting[key]=true
            end
        end
    end
    local x=g.x0
    while x<=g.x1 do
        local l,key=x,bands[x]
        repeat x=x+1 until not key or bands[x]~=key
        local fold,stairs=folds[key],false
        if key then
            for i=l,x-1 do
                if g:at(i,z).stairFront then stairs=true end
            end
        end
        if x-l>=2 and (fold==13 and skirting[key] or fold==14 and stairs) then
            local front=z+2
            -- Keep the baseboard on the walking surface. Resolve both
            -- ends before assigning the shared cap height to the lanes.
            local start=fold==14 and 3 or 5
            local run={z=z,start=start,fold=fold,trim=1,extra=0,front=front,back=front-(fold-start)/16/depth,
                lip=0,lift=0,height=(32-fold)/16/rise,lanes={},stairs=stairs}
            for i=l,x-1 do Walls.landing(g,paint,i,run) end
            run.start=run.fold-(run.front-run.back)*16*depth
            for i=l,x-1 do
                local head,body,foot=g:at(i,z),g:at(i,z+1),g:at(i,z+2)
                local skin=paint[g.key(i,z+1)]
                head.wallRows,head.wallHeight,head.cornice,head.wallCap=2,run.height,run,nil
                head.wallOwner,body.wallOwner=z,z
                -- The front wall can extend past a narrow side wall.
                -- Behind the turn that outer strip is outside the room.
                local outside=run.leftReturn and i<=run.leftReturn or run.rightReturn and i>=run.rightReturn
                head.stairOpening=outside or paint[g.key(i,z)]==false
                if outside then paint[g.key(i,z+1)]=false end
                paint[g.key(i,z)]=nil
                if foot.coll==0 then foot.floorTrim={.5,.5} end
                for dx=0,.5,.5 do
                    local q={x=i+dx,offset=0,front=run.front,skin=skin}
                    run.lanes[#run.lanes+1]=q
                end
            end
            g.cornices[#g.cornices+1]=run
        end
    end
end

-- A freestanding wall can paint the rear of its cap onto walkable
-- floor. Require the lid to cross the seam and the outline to close
-- down both ends to the skirting before taking either solid row.
local function divider(g,l,r,z)
    if r-l<3 then return end
    local left,right,y=l*16,r*16-1,z*16
    local ink=Relief.ink
    local top=ink(g,left+4,y)
    if top<=0 or ink(g,left+4,y-1)~=top then return end
    local start,fold=-1,1
    while start>-8 and ink(g,left+4,y+start)==top do start=start-1 end
    while fold<=8 and ink(g,left+4,y+fold)==top do fold=fold+1 end
    local edge=ink(g,left+4,y+start)
    if edge<=0 or edge==top or fold<4 or fold>8 then return end
    for j=start+1,31 do
        if ink(g,left,y+j)~=edge or ink(g,right,y+j)~=edge then return end
    end
    for i=left+1,right-1 do
        if ink(g,i,y+start)~=edge or ink(g,i,y+31)~=edge or ink(g,i,y+fold)==top then return end
        for j=start+1,fold-1 do
            if ink(g,i,y+j)~=top then return end
        end
    end
    local cap={left=l,right=r,start=start/16,fold=(fold-start)/16,front=z+2,
        back=z+2-(fold-start)/16/depth,height=(2-fold/16)/rise}
    for x=l,r-1 do
        local head=g:at(x,z)
        head.wallRows,head.wallCap,head.wallOwner=2,cap,z
        g:at(x,z+1).wallOwner=z
        g:at(x,z-1).floorTrim={1+cap.start,1+cap.start}
    end
end

function C.plan(g,paint,last)
    g.cornices={}
    local function free(x,z)
        for j=z-1,z+1 do
            local c=g:at(x,j)
            if not A.inside(g,x,j) or c.extent.n~=256 or c.coll~=(j<z and 0 or 7)
                or c.wallOwner or c.sideWall or c.swept or c.threshold or c.artCrop or c.wallCut or c.floorTrim
                or paint[g.key(x,j)]~=nil or g.panel[g.key(x,j)] then return false end
        end
        return true
    end
    local function available(x,z)
        local head=g:at(x,z)
        if not head or head.wallRows~=2 or head.wallFront then return false end
        for j=z,z+1 do
            local c=g:at(x,j)
            if c.wallOwner~=z or c.extent.n~=256 or c.crossWall or c.artCrop
                or c.swept or c.elevation or paint[g.key(x,j)]~=nil then return false end
        end
        return not g.panel[g.key(x,z)]
    end
    for z=g.z0+1,math.min(last-2,g.z1-1) do
        local x=g.x0
        while x<=g.x1 do
            local l=x
            while x<=g.x1 and available(x,z) do x=x+1 end
            plan(g,paint,l,x,z,last)
            x=x+1
        end
        -- Joined partitions have a shared depth and a separate cap.
        if g.officeWall or not g.partitions or g.partitionFold then
            x=g.x0
            while x<=g.x1 do
                local l=x
                while x<=g.x1 and g:at(x,z) and g:at(x,z).wallRows==2 do
                    if g.officeWall and g:at(x,z).wallFront~=g:at(l,z).wallFront then break end
                    x=x+1
                end
                if x>l then straight(g,paint,l,x,z) else x=x+1 end
            end
        end
        landing(g,paint,z)
        x=g.x0
        while x<=g.x1 do
            local l=x
            while x<=g.x1 and free(x,z) do x=x+1 end
            divider(g,l,x,z)
            x=x+1
        end
    end
    Walls.connect(g)
    Walls.steps(g)
end

local function pillar(m,q,z,h,wall)
    local dx=q.post
    local base=q.x+(dx<0 and .5 or 0)
    local function point(i,y)
        local a=i*math.pi/14
        return {base+dx*math.sin(a)*7/16,y,q.front+projection*math.cos(a)}
    end
    for i=0,6 do
        local a=dx>0 and i or 7-i
        local b=a+dx
        -- Continue the straight rib beneath its upper highlight.
        local u=base+dx*a/16
        local seam=h-4/16/rise
        local lower=wall-4/16/rise
        m:quad(point(a,h),point(b,h),point(b,seam),point(a,seam),u,z+1,1/16,4/16,1.14)
        m:quad(point(a,seam),point(b,seam),point(b,lower),point(a,lower),u,z+1.25,1/16,1/16,1.14)
        m:quad(point(a,lower),point(b,lower),point(b,0),point(a,0),u,z+1.25,1/16,12/16,1.14)
    end
end

-- Narrow ribs interrupt a straight cap without moving the whole half
-- tile. Confirm both outlines through the lower panel and the dark foot.
function C.ribs(m,g,x,z,cap)
    if cap.start~=0 or cap.fold~=4/16 or cap.front~=z+2 then return end
    local f,h=cap.front,cap.height
    local nose=f+2/16/depth
    local function rib(u)
        local function ink(i,j) return Relief.ink(g,u*16+i,z*16+j) end
        local lid,edge,body=ink(3,1),ink(1,5),ink(3,7)
        if lid<=0 or edge<=0 or body<=0 or edge==body or lid==body or lid==edge
            or ink(3,4)~=lid or ink(3,5)~=lid or ink(0,4)==lid or ink(7,4)==lid
            or ink(3,6)~=ink(0,4) or ink(3,30)~=ink(1,29) or ink(3,30)==body then return end
        for j=7,28 do
            if ink(1,j)~=edge or ink(6,j)~=edge or ink(3,j)~=body then return end
        end
        local l,r=u+1/16,u+7/16
        m:quad({l,h,f},{r,h,f},{r,h,nose},{l,h,nose},l,z+cap.fold,6/16,2/16,1.06)
        m:quad({l,h,nose},{r,h,nose},{r,0,nose},{l,0,nose},l,z+6/16,6/16,25/16,1.09)
        local function side(a,b,c)
            m:quad({a,h,b},{a,h,c},{a,0,c},{a,0,b},a==l and l or r-1/16,z+6/16,1/16,25/16,1.04)
        end
        side(l,f,nose)
        side(r,nose,f)
    end
    rib(x)
    rib(x+.5)
end

-- Keep exposed rows at native pitch. Behind furniture extend only
-- the final clean row. A swatch from another stamp is a full fill.
function C.cropped(m,l,r,f,lower,upper,crop,row,skip,dx,width)
    local u,v,w,h=unpack(crop)
    u,w=u+dx*w,width*w
    local function strip(a,b,y,rows)
        if b>a then m:quad({l,b,f},{r,b,f},{r,a,f},{l,a,f},u,y,w,rows,1.09) end
    end
    if row==v and h>=1/16 and h<=1 then
        local stop=math.floor(h*16)/16
        local join=lower+(upper-lower)*(1-stop)/(1-skip)
        strip(join,upper,v+skip,stop-skip)
        strip(lower,join,v+stop-1/16,1/16)
    else
        strip(lower,upper,v,h)
    end
end

local function draw(m,g,run)
    local z,fold,trim,h,t=run.z,run.fold,run.trim,run.height,run.back
    local shoulder=h-trim/16/rise
    local wall=shoulder-run.lift
    local function side(x,a,b,y,Y,v,rows,sample)
        if a~=b and Y>y then
            if run.reveal then v=v+run.reveal.offset/16 end
            m:quad({x,Y,a},{x,Y,b},{x,y,b},{x,y,a},sample or run.sample,v,1/16,rows or (Y-y)*rise,1.04)
        end
    end
    local function endPanel(x,a,b,skin)
        local v=z+(fold+trim)/16
        -- A fixture can cover the entire return. Continue the restored
        -- wallpaper around the corner below the clean header.
        if run.lift>0 then side(x,a,b,wall,shoulder,v,1/16) end
        if skin then
            local cut=1/rise
            side(x,a,b,cut,wall,v)
            side(x,a,b,0,cut,skin[2],1,skin[1]+.25)
            return
        end
        side(x,a,b,0,wall,v)
    end
    local prev,lip=t,t
    for _,q in ipairs(run.lanes) do
        local l,r,f=q.x,q.x+.5,q.body or q.front
        local u=q.source or l
        local y=z+q.offset/16
        local front=q.front+run.lip
        local inset=q.door or q.inset
        local lid=q.crop and q.crop[1]+l%1 or u
        local lidStart=run.start or 0
        m:quad({l,h,t},{r,h,t},{r,h,front},{l,h,front},lid,z+lidStart/16,.5,(fold+q.offset-lidStart)/16,1.06)
        if not inset then
            -- A rising stair can leave its upper rail printed into
            -- the fascia. The landing panel above the warp is clear.
            local header=run.lined and g:at(math.floor(l),z).stairHeader
            local sample=header and header+l%1 or u
            m:quad({l,h,front},{r,h,front},{r,shoulder,front},{l,shoulder,front},sample,y+fold/16,.5,trim/16,1.09)
        end
        if front>f and not inset then
            m:quad({l,shoulder,front},{r,shoulder,front},{r,shoulder,f},{l,shoulder,f},u,y+(fold+trim-1)/16,.5,1/16)
        end
        local function face(x,Y,s,b)
            m:quad({l,Y,f},{r,Y,f},{r,b,f},{l,b,f},x,s,.5,(Y-b)*rise,1.09)
        end
        local base=run.extra/16/rise
        local skin=g.panel[g.key(math.floor(l),z+1)]
        -- Repeat a plain header row above the wallpaper, keeping the
        -- pattern and the fitted furniture at their original heights.
        if run.start and run.lift>0 then
            m:quad({l,shoulder,f},{r,shoulder,f},{r,wall,f},{l,wall,f},u,y+(fold+trim)/16,.5,1/16,1.09)
        end
        if run.stepped then
            local x=math.floor(l)
            local upper=inset and h or shoulder
            local start=y+(inset and fold or fold+trim)/16
            if run.lift>0 then
                m:quad({l,upper,f},{r,upper,f},{r,upper-run.lift,f},{l,upper-run.lift,f},lid,start,.5,1/16,1)
            end
            upper=upper-run.lift
            local crop=g:at(x,z+1).artCrop
            if q.offset==0 and (skin or crop or q.crop) then
                local cut=1/rise
                if q.crop then
                    C.cropped(m,l,r,f,cut,upper,q.crop,z,fold/16,l%1,.5)
                elseif upper>cut then face(u,upper,start,cut) end
                if crop then
                    C.cropped(m,l,r,f,0,cut,crop,z+1,0,l%1,.5)
                elseif skin then
                    local a,b=g:sampleOr(skin,x,z+1)
                    face(a+l%1,cut,b,0)
                else face(u,cut,z+1,0) end
            else face(u,upper,start,0) end
        elseif q.door then
            m:quad({l,h,f},{r,h,f},{r,h-run.lift,f},{l,h-run.lift,f},u,y+fold/16,.5,1/16)
            face(u,h-run.lift,y+fold/16,0)
        elseif run.lined then
            local U,V=u,y+1
            if skin then
                local a,b=g:sampleOr(skin,math.floor(l),z+1)
                U,V=a+l%1,b
            elseif q.post then
                U=u+q.post*.5
                pillar(m,q,z,shoulder,wall)
            end
            m:quad({l,shoulder,f},{r,shoulder,f},{r,wall,f},{l,wall,f},U,V,.5,1/16,1)
            face(U,wall,V,0)
        elseif skin or q.skin then
            local U,V
            if q.skin then U,V=unpack(q.skin) else U,V=g:sampleOr(skin,math.floor(l),z+1) end
            local cut=base+1/rise
            if fold+trim<16 then face(u,wall,y+(fold+trim)/16,cut) end
            face(U+l%1,cut,V,base)
        else face(u,wall,y+(fold+trim)/16,base) end
        if q.foot then face(q.foot.x,base,z+2+q.foot.offset/16,0) end
        local trimFront=inset and f or front
        side(l,lip,trimFront,shoulder,h,z+fold/16)
        endPanel(l,prev,f,q.skin)
        prev,lip=f,trimFront
    end
    local x=run.lanes[#run.lanes].x+.5
    side(x,lip,t,shoulder,h,z+fold/16)
    endPanel(x,prev,t,run.lanes[#run.lanes].skin)
end

function C.draw(m,g)
    for _,run in ipairs(g.cornices) do
        run.sample=run.lanes[1].x+.25
        for _,q in ipairs(run.lanes) do
            if q.offset==0 and q.x%1==0 and A.banded(g,q.x,run.z) then run.sample=q.x+.5; break end
        end
        local kind=m.kind
        if run.reveal then run.sample=run.reveal.x+.25 end
        if run.lined or run.stepped or run.start then m.kind=Mesh.wallArt end
        draw(m,g,run)
        m.kind=kind
    end
end
return C
