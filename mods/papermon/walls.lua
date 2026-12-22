-- Resolve wall ownership before folding trim or grouping loose objects.
-- Empty space clips the floor. Only painted cells can own a surface.
local _,module=...
local A,Partitions=module("architecture"),module("partitions")
local Mesh=module("mesh")
local W={}
local inside=A.inside

function W.profile(rows,divider)
    local height=rows==3 and 2.86 or divider and Partitions.height or rows==2 and 2.45 or 1.38
    return height,divider and Partitions.depth or .51
end

local function upright(g,x,z)
    if not inside(g,x,z) then return false end
    local c=g:at(x,z)
    return c.coll==7 or c.coll>=0x82
end

-- A door sits in the same plane as both jambs. Sign-bearing jambs use
-- an interaction collision code of their own.
function W.supported(g,x,z)
    if not inside(g,x,z) then return false end
    return upright(g,x,z) or g:at(x,z).coll==0x72 and upright(g,x-1,z) and upright(g,x+1,z)
end

-- A panel above stairs can carry the walking flag. Both the front and
-- the side must agree on whether it continues its neighbours' wall.
function W.panel(g,x,z,last)
    if g.primary=="harbor" or z>=last-1 or z<=g.z0 or not inside(g,x,z) then return false end
    return g:blocked(x,z) or z==0 and W.supported(g,x,z+1) or W.supported(g,x-1,z) and W.supported(g,x+1,z)
        and not inside(g,x-1,z-1) and not inside(g,x+1,z-1)
end

local function trace(g,paint,x,z,last)
    local head=g:at(x,z)
    local function free(j,terminal)
        local c=g:at(x,j)
        if inside(g,x,j) and (c.coll==7 or terminal and c.coll==0) and c.pair==head.pair and not c.swept and not c.upright
            and not c.threshold and not c.crossWall and not c.artCrop and not c.elevation
            and paint[g.key(x,j)]==nil and not g.panel[g.key(x,j)] then return c end
    end
    local offset=head.extent.l
    -- dx points out of the room. Demand a back wall on the room side,
    -- so an isolated piece against the edge cannot start a wall.
    if offset~=0 and offset~=8 then return end
    local dx=offset==0 and 1 or -1
    if not free(z) or not A.half(head,offset) or head.extent.b~=16 or inside(g,x+dx,z)
        or inside(g,x-dx,z-1) or not W.panel(g,x-dx,z,last) or paint[g.key(x-dx,z)]~=nil then return end
    local j,cut=z+1,0
    while j<=last do
        -- The last half stamp may have the walking flag and only
        -- eight rows of ink. Require a joined edge and actual map end.
        local terminal=j==last or j<g.z1 and not inside(g,x,j+1)
        local c=free(j,terminal)
        if not c or not A.half(c,offset) or inside(g,x+dx,j) then break end
        if not A.continues(g,x,j,offset) or c.extent.b<16 and not terminal then return end
        cut=1-c.extent.b/16
        j=j+1
    end
    local a,b=free(j),free(j+1)
    local turn=a and b and j<last-1 and a.extent.n==256 and b.extent.n==256 and A.continues(g,x,j,offset)
    -- Normally a return adjoins another two-row panel. At a side exit
    -- it can be a single projecting post above the threshold instead.
    if turn then
        local nextWall=not inside(g,x+dx,j-1) and W.panel(g,x+dx,j,last) and paint[g.key(x+dx,j)]==nil
        local exit=g:at(x,j+2)
        turn=nextWall or (exit and exit.threshold)
    end
    -- A straight run must reach the actual edge. A missing sample,
    -- a claimed tile or the end of the streamed grid is not a wall end.
    if not turn then
        local edge=g:at(x,j)
        if j-z<3 or j<=last and (not edge or edge.fringe or inside(g,x,j)) then return end
    end
    local h,depth=W.profile(2,g.partitions)
    local l=x+offset/16
    local run={x=x,z=z,stop=j,l=l,r=l+.5,height=h,dx=dx,turn=turn and true or false,
        back=z+2-depth,front=turn and j+2-depth or j-cut,cut=cut}
    for k=z,j-1 do g:at(x,k).sideWall=run end
    if turn then
        a.wallTurn=run
        b.wallFoot=run
    end
    return run
end

-- Allocate the entire panel, even when fixtures interrupt its trim.
-- The optional cornice pass can refine this profile without deciding
-- which cells belong to the floor, a wall or a piece of furniture.
local function panels(g,paint,last)
    -- Learn plain two-row stamps from exposed walls. The same artwork
    -- can stand across a room with a complete floor behind it. Require
    -- adjoining copies so a single piece of furniture cannot seed a wall.
    local stamps={}
    local function stamp(x,z)
        local a,b=g:at(x,z),g:at(x,z+1)
        if not inside(g,x,z) or not inside(g,x,z+1) or a.coll~=7 or b.coll~=7
            or a.extent.n~=256 or b.extent.n~=256 or a.mid==b.mid or a.pair~=b.pair then return end
        for j=z,z+1 do
            local k,c=g.key(x,j),g:at(x,j)
            if paint[k]~=nil or g.panel[k] or c.swept or c.sideWall or c.artCrop or c.threshold then return end
        end
        return a.mid*4096+b.mid
    end
    local function open(x,z)
        return not inside(g,x,z) or g:at(x,z).coll==0
    end
    -- Leave joined corners and fitted runs to their own planners.
    local function dividerEnd(x,z)
        if not open(x-1,z) or not open(x-1,z+1) then return x end
        local id=stamp(x,z)
        if not id or not stamps[id] then return x end
        local stop=x
        while stop<=g.x1 and stamp(stop,z)==id do
            local behind=g:at(stop,z-1)
            if not inside(g,stop,z-1) or behind.coll~=0 or behind.extent.n~=256
                or g:at(stop,z).pair~=stamps[id] then return x end
            stop=stop+1
        end
        if stop-x>=2 and open(stop,z) and open(stop,z+1) then return stop end
        return x
    end
    local function fit(panel,front,floor)
        panel.wallFront,panel.wallFloor=front,floor
        -- A stair bay closes the void behind the divider. Continue the
        -- adjoining partition's solid lid all the way across the steps.
        if floor then panel.voidCap=nil end
    end
    for z=g.z0+1,math.min(last-2,g.z1-1) do
        local stop=g.x0
        local start,front,floor
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if x>=stop and c and c.coll==7 and inside(g,x,z-1) then stop=dividerEnd(x,z) end
            if inside(g,x,z) and not c.wallOwner and not c.sideWall and not c.swept and not c.threshold
                and paint[g.key(x,z)]==nil and (c.crossWall or c.wallTurn or not inside(g,x,z-1) or x<stop
                    or c.fixtureFloor and g:at(x,z-1) and g:at(x,z-1).upright)
                and W.panel(g,x,z,last) then
                local lower=g:at(x,z+1)
                local tall=inside(g,x,z+1) and not lower.sideWall and not lower.threshold
                    and (W.supported(g,x,z+1) or g.panel[g.key(x,z+1)]~=nil)
                c.wallRows=c.elevation or (tall and 2 or 1)
                if c.wallRows==2 and not inside(g,x,z-1) then
                    local id=stamp(x,z)
                    if id then stamps[id]=c.pair end
                end
                for j=z,z+c.wallRows-1 do g:at(x,j).wallOwner=z end
            end
            -- A fitted run shares one backing plane, including bare
            -- panels and windows. Keep both rows of vertical artwork.
            if c and c.wallRows==2 and not c.wallTurn then
                if not start or g:at(start,z).crossWall~=c.crossWall then
                    start,front,floor=x,nil,nil
                end
                if c.fixtureRow and not front then
                    front,floor=c.fixtureRow,c.fixtureFloor
                    for i=start,x-1 do fit(g:at(i,z),front,floor) end
                end
                fit(c,front,floor)
            else
                start,front,floor=nil,nil,nil
            end
        end
    end
end

local Relief=module("relief")
local ink=Relief.ink

-- A three-course elevation can continue down both margins. The end
-- posts interrupt the side outline but repeat the rear posts' feet.
local function surroundCap(g,strip,last)
    local l,r=0,(g.layout.trueWidth or g.layout.width)-1
    if r<5 or not g:at(l,0) or g:at(l,0).elevation~=3 then return end
    local fold=Relief.fold(g,16,0,(r-1)*16,0,12)
    if not fold then return end
    local function side(x,offset,post)
        local u=x*16+offset
        for z=0,2 do
            if not A.half(g:at(x,z),offset) then return end
        end
        local stop=3
        while stop<=last and strip(x,stop,offset) do stop=stop+1 end
        if stop<7 or inside(g,x,stop) then return end
        local n=Relief.fold(g,u,(stop-3)*16,8,0,12)
        if not n or math.abs(n-fold)>1 then return end
        local floor=g:at(post,3)
        if not inside(g,post,3) or floor.coll~=0 then return end
        for j=0,7 do
            for i=0,7 do
                if ink(g,u+i,stop*16-8+j)~=ink(g,post*16+8-offset+i,48+j) then return end
            end
        end
        return {x=x,z=3,stop=stop,l=u/16,r=u/16+.5,back=3,front=stop,post=stop-3+n/16,
            height=(3-fold/16)/Mesh.indoorRise}
    end
    local a,b=side(l,8,l+1),side(r,0,r-1)
    if not a or not b or a.stop~=b.stop then return end
    local cap={left=a.l,right=b.r,start=0,fold=fold/16,front=3,back=3-fold/16/Mesh.indoorDepth,height=a.height}
    -- Only wrap uninterrupted wallpaper. A single decorated panel
    -- (light, crest or corner) must never repeat down the aisle.
    local skin
    for x=l+2,r-3 do
        if g:mid(x,0)==g:mid(x+1,0) and g:mid(x,1)==g:mid(x+1,1) and g:mid(x,2)==g:mid(x+1,2)
            and g:at(x,1).coll==7 then
            skin=x
            break
        end
    end
    -- A receding face cannot repeat vertical stripes without shimmering.
    -- Stretch a column pair that keeps every horizontal band, from the
    -- lid down to the skirting. Without one, leave the face plain.
    local sliver
    for i=0,skin and 14 or -1 do
        local banded=true
        for j=fold,47 do
            if ink(g,skin*16+i,j)~=ink(g,skin*16+i+1,j) then banded=false;break end
        end
        if banded then sliver=skin+i/16;break end
    end
    for x=l,r do g:at(x,0).wallCap=cap end
    for _,q in ipairs({a,b}) do
        q.skin,q.fold,q.dx=sliver,cap.fold,q==a and -1 or 1
        for j=q.z,q.stop-1 do g:at(q.x,j).sideWall=q end
        g.sideWalls[#g.sideWalls+1]=q
        -- Replace the printed foot with the other half of the same floor.
        local x=q==a and l+1 or r-1
        g:at(x,0).cornerPost=q.dx
        local floor=g:at(x,3)
        floor.wallCut=q==a and {.5,0} or {0,.5}
        floor.postDonor={q==a and x+.5 or x-.5,3}
    end
end

-- A tiled parapet can continue through a patch without its rear
-- corner. Keep its painted width and height separate from the tall
-- returns above. Require a detailed shared seam, not collision alone.
local function parapets(g,paint,last)
    local function strip(x,z,offset)
        local c=g:at(x,z)
        return inside(g,x,z) and c.coll==7 and not c.sideWall and not c.wallOwner and not c.upright
            and not c.swept and not c.threshold and not c.artCrop and paint[g.key(x,z)]==nil
            and not g.panel[g.key(x,z)] and A.half(c,offset) and c.extent.b==16
            and not inside(g,x+(offset==0 and 1 or -1),z)
    end
    if g.layout then surroundCap(g,strip,last) end
    for x=g.x0+1,g.x1-1 do
        local z=g.z0
        while z<=math.min(last,g.z1) do
            local c=g:at(x,z)
            local offset=c and c.extent and c.extent.l
            if (offset==0 or offset==8) and strip(x,z,offset) then
                local stop=z+1
                while strip(x,stop,offset) and A.continues(g,x,stop,offset) do stop=stop+1 end
                if stop>z+1 then
                    local l=x+offset/16
                    local q={x=x,z=z,stop=stop,l=l,r=l+.5,height=.37,back=z,front=stop,low=true}
                    for j=z,stop-1 do g:at(x,j).sideWall=q end
                    g.sideWalls[#g.sideWalls+1]=q
                end
                z=stop
            else z=z+1 end
        end
    end
end

-- Full-width side caps continue the rear lid. The two diagonal outlines
-- (moulding and skirting) must turn together, eight pixels apart in plan.
function W.surround(m,g,paint)
    local w=g.layout.trueWidth or g.layout.width
    local stop=(g.layout.trueHeight or g.layout.height)-1
    if w<6 or stop<4 or g.x0>0 or g.x1<w-1 or g.z0>0 or g.z1<stop then return end
    local function free(x,z)
        local c=g:at(x,z)
        local k=g.key(x,z)
        return inside(g,x,z) and (c.coll==7 or z==0 and c.coll==0) and not c.swept and paint[k]==nil and not g.panel[k]
    end
    for x=0,w-1 do
        if not free(x,0) or not free(x,1) then return end
    end
    for _,x in ipairs({0,w-1}) do
        for z=2,stop-1 do
            if not free(x,z) then return end
        end
        local function sample(i,j) return ink(g,x==0 and i or w*16-1-i,j) end
        local lid,edge=sample(8,32),sample(24,7)
        if lid<=0 or edge<=0 or lid==edge or sample(24,2)~=lid or sample(24,31)~=edge then return end
        for i=0,7 do
            if sample(23-i,8+i)~=edge or sample(23-i,32+i)~=edge then return end
        end
    end

    local old=m.kind
    m.kind=Mesh.wallArt
    local h=1.5/Mesh.indoorRise
    local back=2-.5/Mesh.indoorDepth
    local function panel(a,b,u,v,width,height,solid)
        m:quad({a[1],h,a[2]},{b[1],h,b[2]},{b[1],0,b[2]},{a[1],0,a[2]},
            u,v,width,height,1.09,solid,solid and Mesh.wallSolid)
    end
    local function lid(l,r,t,f,v,d)
        m:quad({l,h,t},{r,h,t},{r,h,f},{l,h,f},l,v,r-l,d,1.06)
    end
    lid(.5,w-.5,back,2,0,.5)
    panel({1.5,2},{w-1.5,2},1.5,.5,w-3,1.5)
    panel({w-.5,back},{.5,back},0,0,0,0,Partitions.body)
    for x=0,w-1 do
        paint[g.key(x,0)],paint[g.key(x,1)]=false,false
        g:contact(x+.5,2,1.24,.78,.39)
    end
    for _,dir in ipairs({1,-1}) do
        local outer=dir==1 and 0 or w
        local x=math.min(outer,outer+dir)
        local inner,tip,bevel=outer+dir,outer+1.5*dir,outer+.5*dir
        local function triangle(a,b,c)
            if dir<0 then b,c=c,b end
            m:tri({a[1],h,a[2]},{b[1],h,b[2]},{c[1],h,c[2]},a[1],a[3],b[1],b[3],c[1],c[3],1.06)
        end
        triangle({bevel,back,1/16},{bevel,2,.5},{outer,2,9/16})
        triangle({inner,2,.5},{tip,2,.5},{inner,2.5,1})
        lid(x,x+1,2,2.5,.5,.5)
        lid(x,x+1,2.5,stop,1,stop-2)
        local function wall(a,b,closed)
            if dir<0 then a,b=b,a end
            if closed then panel(a,b,0,0,0,0,Partitions.body)
            else panel(a,b,dir==1 and 1.5 or w-2.5,.5,1,1.5) end
        end
        wall({bevel,back},{outer,2},true)
        wall({outer,2},{outer,stop},true)
        wall({inner,2.5},{tip,2})
        for z=2,stop-1 do
            wall({inner,z+1},{inner,math.max(z,2.5)})
            g:contact(inner,z+.5,.6,1.31,.42)
        end
        panel({x,stop},{x+1,stop},x,stop-1,1,1)
        for z=2,stop-1 do paint[g.key(x,z)]=false end
        -- The lower half of the same stamp is clear floor. The room's
        -- most common floor can be a different material near the door.
        local tile=x+dir
        local floor=g:at(tile,2)
        floor.wallDonor={tile,2.5}
        floor.wallCut=dir==1 and {.5,0} or {0,.5}
    end
    m.kind=old
    return true
end

function W.plan(g,paint,last)
    local runs={}
    for z=g.z0+1,math.min(last-2,g.z1) do
        for x=g.x0+1,g.x1-1 do
            local c=g:at(x,z)
            if inside(g,x,z) and c.extent.n==128 and not inside(g,x,z-1) then
                local run=trace(g,paint,x,z,last)
                if run then runs[#runs+1]=run end
            end
        end
    end
    g.sideWalls=runs
    panels(g,paint,last)
    parapets(g,paint,last)
end

-- An outlined return can be one pixel narrower than a half stamp.
-- Follow the ink back from the landing, including the seam across
-- the turn. The front can share a tile with a fitted object.
function W.landing(g,paint,x,run)
    local stop=run.z
    local prev=g:at(x,stop-1)
    if not inside(g,x,stop-1) or prev.sideWall then return end
    local e=prev.extent
    local width=e.r-e.l
    if width<6 or width>8 or e.l~=0 and e.r~=16 then return end
    local dx=e.l==0 and 1 or -1
    local z=stop
    while inside(g,x,z-1) do
        local c=g:at(x,z-1)
        local a=c.extent
        if not a.rect or a.l~=e.l or a.r~=e.r or a.t~=0 or a.b~=16 or c.coll~=7
            or c.swept or c.sideWall or c.crossWall or c.threshold or c.artCrop or c.upright or c.cornice
            or paint[g.key(x,z-1)]~=nil or inside(g,x+dx,z-1)
            or not A.continues(g,x,z,e.l,width) then return end
        z=z-1
    end
    local rear=g:at(x-dx,z)
    if stop-z<2 or not rear or rear.wallRows~=2 then return end
    local cap=rear.cornice or rear.wallCap
    local h,depth=W.profile(2,g.partitions)
    -- Match the rear trim depth so the raised cap leaves the stairwell open.
    local rearFront=cap and cap.front or rear.wallFront or z+2
    local thickness=cap and cap.front-cap.back or depth
    run.back=run.front-math.min(run.front-run.back,thickness)
    local q={x=x,z=z,stop=stop,dx=dx,l=x+e.l/16,r=x+e.r/16,landing=true,
        back=rearFront-thickness,front=run.back,height=cap and cap.height or h}
    -- Keep both corners flush. Beside stairs the front wall must stay
    -- low to leave the steps visible, so join the two levels along the
    -- return, starting beyond the flat lid of the rear wall.
    if dx<0 then run.leftReturn=x else run.rightReturn=x end
    if run.stairs then
        q.bend=rearFront
        q.frontHeight=run.height
    else
        run.lift=run.lift+q.height-run.height
        run.height=q.height
    end
    -- The straight wall pass can include the narrow end strips. Move
    -- its end faces to the joint and give the entire strip to the return.
    if cap and cap==g:at(x,z).wallCap then
        if dx<0 then cap.left=q.r else cap.right=q.l end
    end
    for j=z,stop-1 do
        local c=g:at(x,j)
        c.wallOwner,c.wallRows,c.wallCap,c.wallFront=nil,nil,nil,nil
        c.sideWall=q
    end
    g.sideWalls[#g.sideWalls+1]=q
end

-- A straight run with no return can borrow the trim from a nearby
-- two-row panel. Only repeat a strip with no lateral detail. This
-- keeps pictures, signs and doors off the side of the room.
local function strip(g,q)
    if q.turn then return q.x+.375,q.stop end
    for i=1,5 do
        local x=q.x-i*q.dx
        local c=g:at(x,q.z)
        if not c or c.wallRows~=2 then break end
        local a,b=g.key(x,q.z),g.key(x,q.z+1)
        if not g.panel[a] and not g.panel[b] and not c.artCrop and not g:at(x,q.z+1).artCrop
            and A.banded(g,x,q.z) then return x+.375,q.z end
    end
end

-- Fronts own both corner squares. Resolve the side only once the
-- front profiles are known, so all three share their exact cap edges.
function W.connect(g)
    for _,q in ipairs(g.sideWalls or {}) do
        local rear=not q.low and not q.post and not q.landing and g:at(q.x-q.dx,q.z)
        local first=rear and rear.cornice
        local last=q.turn and g:at(q.x,q.stop).cornice or nil
        if first and first.lined and (not q.turn or last and last.lined) then
            q.profile=first
            q.height,q.back=first.height,first.back
            if last then q.front=last.back end
        elseif rear and rear.wallFront and rear.wallFloor then
            -- A stair shifts the whole rear run. Its return must begin
            -- at the same outer edge, even if the front wall stays put.
            local cap=rear.wallCap
            local _,depth=W.profile(2,g.partitions)
            q.back=cap and cap.back or rear.wallFront-depth
            if cap then
                q.profile={fold=cap.fold*16,lift=0}
                q.height=cap.height
                local turn=g.officeWall and q.turn and g:at(q.x,q.stop).wallCap
                if turn then q.front=turn.back end
            end
        end
    end
end

local function lined(m,q,u,v)
    local l,r,t,f,h=q.l,q.r,q.back,q.front,q.height
    local fold=q.profile.fold/16
    local old=m.kind
    m.kind=Mesh.wallArt
    -- The printed return already contains the mitre. Read the visible
    -- half only, including the lines that wrap around the far corner.
    m:quad({l,h,t},{r,h,t},{r,h,f},{l,h,f},l,q.z,.5,q.stop-q.z-q.cut,1.06)
    local function panel(a,b,skin)
        local function face(y,Y,s,d)
            local left,right={a[1],Y,a[2]},{b[1],Y,b[2]}
            local C,D={b[1],y,b[2]},{a[1],y,a[2]}
            if skin then m:quad(left,right,C,D,u,s,.25,d,1.09)
            else m:quad(left,right,C,D,0,0,0,0,1,Partitions.body,Mesh.wallSolid) end
        end
        if skin then
            local split=1/Mesh.indoorRise
            local shoulder=split+q.profile.lift
            face(shoulder,h,v+fold,1-fold)
            face(split,shoulder,v+1,1/16)
            face(0,split,v+1,1)
        else face(0,h) end
    end
    panel({l,t},{l,f},u and q.dx>0)
    panel({r,f},{r,t},u and q.dx<0)
    panel({r,t},{l,t})
    if not q.turn then panel({l,f},{r,f},u) end
    m.kind=old
end

local function plain(m,q,u,v)
    local h,l,r,t,f=q.height,q.l,q.r,q.back,q.front
    local endCap=q.turn and f-Partitions.back or f+Partitions.front
    m:box({l,-.4,t},{r,h,f},Partitions.body)
    m:box({l,h,t-Partitions.back},{r,h+Partitions.lip,endCap},Partitions.edge)
    if u then
        local x=q.dx<0 and r+.002 or l-.002
        local a,b=t,f
        if q.dx<0 then a,b=b,a end
        m:quad({x,h,a},{x,h,b},{x,0,b},{x,0,a},u,v,.25,2,1.09)
        if not q.turn then
            local z=f+.002
            m:quad({l,h,z},{r,h,z},{r,0,z},{l,0,z},u,v,.25,2,1.09)
        end
    end
end

-- The half stamp beside the return is shifted down by the same
-- eight rows that spill onto the floor. Turn that shift into depth.
local function postWall(m,q)
    local l,r,t,f,h=q.l,q.r,q.back,q.front,q.height
    local left=q.dx<0
    local u=left and r or l-.5
    local edge=left and u+.5 or u
    local fold=q.fold+.5
    local back=t-q.fold/Mesh.indoorDepth
    local front=t+.5/Mesh.indoorDepth
    -- Continue the rear lid over the post and turn the outline at its nose.
    m:quad({u,h,back},{u+.5,h,back},{u+.5,h,front},{u,h,front},u,0,.5,fold,1.06,nil,Mesh.wallArt)
    m:quad({l,h,t},{r,h,t},{r,h,front},{l,h,front},l,q.fold,.5,.5,1.06,nil,Mesh.wallArt)
    m:quad({l,h,front},{r,h,front},{r,h,f},{l,h,f},l,t,.5,q.post-t,1.06,nil,Mesh.wallArt)
    m:quad({l,h,f},{r,h,f},{r,0,f},{l,0,f},l,q.post,.5,q.stop-q.post,1.09,nil,Mesh.wallArt)
    local function panel(x,z,X,Z,s,v,w)
        m:quad({x,h,z},{X,h,Z},{X,0,Z},{x,0,z},s,v,w,3-q.fold,1.09,nil,Mesh.wallArt)
    end
    panel(u,front,u+.5,front,u,fold,.5)
    local a,b=left and front or t,left and t or front
    panel(edge,a,edge,b,u,fold,.5)
    local outside=left and l or r
    a,b=left and t or f,left and f or t
    m:quad({outside,h,a},{outside,h,b},{outside,0,b},{outside,0,a},0,0,0,0,1,Partitions.body,Mesh.wallSolid)
    local insideEdge=left and r or l
    a,b=left and f or front,left and front or f
    if q.skin then
        panel(insideEdge,a,insideEdge,b,q.skin,q.fold,2/16)
    else
        m:quad({insideEdge,h,a},{insideEdge,h,b},{insideEdge,0,b},{insideEdge,0,a},0,0,0,0,1,Partitions.body,Mesh.wallSolid)
    end
end

-- A room can step forward beside open space with no side wall in the
-- artwork. Two matching runs then stop at the same edge, several rows
-- apart. Close the step just outside the floor with their own trim.
local function ends(g)
    local list,seen={},{}
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            local run=c and (c.cornice or c.wallCap)
            if run and not seen[run] then
                seen[run]=true
                local lanes=run.lanes
                local q={z=z,back=run.back,height=run.height}
                if lanes then
                    local a,b=lanes[1],lanes[#lanes]
                    q.left,q.right,q.leftFront,q.rightFront=a.x,b.x+.5,a.front,b.front
                    q.leftLane,q.rightLane=a,b
                    q.fold,q.trim,q.lift=run.fold,run.trim,run.lift
                    q.plain=run.stepped and run.extra==0
                else
                    q.left,q.right,q.leftFront,q.rightFront=run.left,run.right,run.front,run.front
                    q.fold,q.trim,q.lift=run.fold*16,0,0
                    q.plain=run.start==0
                end
                if q.plain then list[#list+1]=q end
            end
        end
    end
    return list
end

-- Windows, doors and posts interrupt the run. The most common column
-- is bare wallpaper, with every band from the lid to the skirting.
local function bareColumn(g,q)
    local votes,best,count={},nil,0
    for x=math.ceil(q.left),math.floor(q.right)-1 do
        local a,b=g:at(x,q.z),g:at(x,q.z+1)
        if not a.artCrop and not b.artCrop and not g.panel[g.key(x,q.z)] and not g.panel[g.key(x,q.z+1)] then
            for i=0,15 do
                local column={}
                for j=0,31 do column[j+1]=ink(g,x*16+i,q.z*16+j) end
                local id=table.concat(column,",")
                local vote=votes[id] or {x=x+i/16,n=0}
                votes[id]=vote
                vote.n=vote.n+1
                if vote.n>count then best,count=vote.x,vote.n end
            end
        end
    end
    return best
end

-- A projecting corner draws its moulding inside the edge of the lid.
-- Find that line so it can turn the corner instead of stopping short.
local function moulding(g,q,lane)
    if not lane or lane.offset<=0 or lane.crop then return end
    local u=math.floor(lane.x*16)+4
    local stop=q.fold+lane.offset-1
    local top=ink(g,u,q.z*16+1)
    for row=stop,q.fold,-1 do
        if ink(g,u,q.z*16+row)~=top then return {u=u/16,row=row,inset=stop-row} end
    end
end

function W.steps(g)
    g.stepWalls={}
    local runs=ends(g)
    local function open(q,r,x,dx)
        local floor,void=dx>0 and x-1 or x,dx>0 and x or x-1
        for z=q.z,r.z-1 do
            local c=g:at(void,z)
            if not c or inside(g,void,z) then return false end
        end
        for z=q.z+2,r.z+1 do
            local c=g:at(floor,z)
            if not inside(g,floor,z) or c.sideWall or c.wallOwner or c.upright or c.swept then return false end
        end
        return true
    end
    for _,q in ipairs(runs) do
        for _,dx in ipairs({1,-1}) do
            local x=dx>0 and q.right or q.left
            local near
            for _,r in ipairs(runs) do
                if x%1==0 and (dx>0 and r.left or r.right)==x and r.z>=q.z+2 and (not near or r.z<near.z)
                    and r.fold==q.fold and r.trim==q.trim and math.abs(r.height-q.height)<1e-6 then near=r end
            end
            local u=near and open(q,near,x,dx) and bareColumn(g,q)
            if u then
                g.stepWalls[#g.stepWalls+1]={x=x,dx=dx,z=q.z,stop=near.z,u=u,back=q.back,
                    start=dx>0 and q.rightFront or q.leftFront,join=near.back,
                    front=dx>0 and near.leftFront or near.rightFront,
                    height=q.height,fold=q.fold,trim=q.trim,lift=q.lift,
                    line=moulding(g,q,dx>0 and q.rightLane or q.leftLane)}
            end
        end
    end
end

local function stepWall(m,q)
    local h,dx,pixel=q.height,q.dx,1/16/Mesh.indoorDepth
    local outer=q.x+dx*q.fold/16
    local kind=m.kind
    m.kind=Mesh.wallArt
    -- Turn the rear outline down the outer edge. The lid is as wide in
    -- plan as the rows it shows on the front walls. Carry it across the
    -- outline of the nearer wall so both tops read as one surface.
    local l,r=math.min(q.x,outer),math.max(q.x,outer)
    m:quad({l,h,q.back},{r,h,q.back},{r,h,q.back+pixel},{l,h,q.back+pixel},q.u,q.z,1/16,1/16,1.06)
    local a,b=q.back+pixel,q.join+pixel
    if dx<0 then a,b=b,a end
    local x,y=q.x-dx*.002,h+.002
    m:quad({outer,y,a},{outer,y,b},{x,y,b},{x,y,a},q.u,q.z,1/16,q.fold/16,1.06)
    -- Cover the top of the side face as far as the front of that wall.
    local e=q.x+dx/16
    l,r=math.min(x,e),math.max(x,e)
    m:quad({l,y,q.join+pixel},{r,y,q.join+pixel},{r,y,q.join+q.fold*pixel},{l,y,q.join+q.fold*pixel},
        q.u,q.z+(q.fold-1)/16,1/16,1/16,1.06)
    local line=q.line
    if line then
        local s=q.x+dx*line.inset/16
        local v=q.z+line.row/16
        e=s+dx/16
        local t=q.back+line.row*pixel
        local function band(from,to,back,front)
            from,to=math.min(from,to),math.max(from,to)
            m:quad({from,y+.002,back},{to,y+.002,back},{to,y+.002,front},{from,y+.002,front},line.u,v,1/16,1/16,1.06)
        end
        band(x,e,t,t+pixel)
        band(s,e,t+pixel,q.join+q.fold*pixel)
    end
    -- One column keeps the bands level without repeating the stripes.
    local c,d=q.start,q.front
    if dx<0 then c,d=d,c end
    local function face(Y,bottom,row,rows)
        if Y>bottom then
            m:quad({x,Y,c},{x,Y,d},{x,bottom,d},{x,bottom,c},q.u,q.z+row/16,1/16,rows/16,1.04)
        end
    end
    local shoulder=h-q.trim/16/Mesh.indoorRise
    local wall=shoulder-q.lift
    face(y,shoulder,q.fold,q.trim)
    face(shoulder,wall,q.fold+q.trim,1)
    face(wall,0,q.fold+q.trim,32-q.fold-q.trim)
    m.kind=kind
    local t,f=q.back,q.join
    if dx<0 then t,f=f,t end
    m:solid({outer,y,f},{outer,y,t},{outer,0,t},{outer,0,f},Partitions.body)
    l,r=math.min(q.x,outer),math.max(q.x,outer)
    m:solid({r,h,q.back},{l,h,q.back},{l,0,q.back},{r,0,q.back},Partitions.body)
end

function W.draw(m,g)
    for _,q in ipairs(g.stepWalls or {}) do
        stepWall(m,q)
        for j=q.z+2,q.stop-1 do g:contact(q.x,j+.5,.6,1.31,.42) end
    end
    for _,q in ipairs(g.sideWalls) do
        if q.landing then
            local l,r,t,f,h=q.l,q.r,q.back,q.front,q.height
            local a,b,u={l,h,t},{r,h,t},q.z
            local function section(z,y,v)
                local c,d={r,y,z},{l,y,z}
                m:quad(a,b,c,d,l,u,r-l,v-u,1.06,nil,Mesh.wallArt)
                m:solid(a,d,{l,0,z},{l,0,t},Partitions.body,nil,true)
                m:solid(c,b,{r,0,t},{r,0,z},Partitions.body,nil,true)
                a,b,t,u=d,c,z,v
            end
            m:solid(b,a,{l,0,t},{r,0,t},Partitions.body,nil,true)
            if q.bend and q.bend>t and q.bend<f then
                section(q.bend,h,q.z+(q.bend-t)*Mesh.indoorDepth)
            end
            section(f,q.frontHeight or h,q.stop)
        elseif q.post then
            postWall(m,q)
        elseif q.low then
            local l,r,t,f,h=q.l,q.r,q.back,q.front,q.height
            m:box({l,0,t},{r,h,f},Partitions.body,nil,{[5]=true})
            m:quad({l,h,t},{r,h,t},{r,h,f},{l,h,f},l,t,r-l,f-t)
        else
            local u,v=strip(g,q)
            if q.profile then lined(m,q,u,v) else plain(m,q,u,v) end
        end
        for j=q.z+(q.low and 0 or 2),q.stop-1 do g:contact((q.l+q.r)*.5,j+.5,.6,1.31,.42) end
    end
end
return W
