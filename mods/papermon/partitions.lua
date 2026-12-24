-- A full-height interior wall can turn through a pair of opposed
-- half-width stamps. Follow both halves as one solid with a single
-- cornice, then connect it to the elevation across the end of the run.
local _,module=...
local Architecture=module("architecture")
local R,Mesh=module("relief"),module("mesh")
local B={height=1.87,depth=.79,lip=.08,back=.02,front=.038,edge=0xe6d7bd,body=0x67637a}
-- A half-tile of missing floor marks a dark separation between rooms.
B.voidEdge=0x090e18
-- Keep both wall rows at the same projected scale as the fitted case.
B.voidHeight=2/Mesh.indoorRise
-- The rear outline and four white rows of the office wall turn
-- onto the top. Only the remaining 27 rows belong on the face.
B.officeFold=5/16
B.officeDepth=B.officeFold/Mesh.indoorDepth
B.officeHeight=(2-B.officeFold)/Mesh.indoorRise
local function ready(c)
    return c and not c.void and c.coll==7 and c.extent and c.extent.n>0 and not c.fringe
end
local half=Architecture.half
-- A full-width elevation may span three rows. Enclosed strips in
-- its artwork can have the walking flag, despite being unreachable
-- behind an uninterrupted solid plinth. Look for both end posts and
-- the complete plinth before combining the rows.
local function elevation(g,paint)
    local w=g.layout.trueWidth or g.layout.width
    if w<4 or g.x0>0 or g.x1<w-1 or g.z0>0 or g.z1<3 then return end
    local enclosed,halfHeader=false,true
    for i=0,w-1 do
        local head,foot=g:at(i,0),g:at(i,2)
        if not ready(head) or not ready(foot) then return end
        local e=head.extent
        halfHeader=halfHeader and e.rect and e.t==8 and e.n==128 and foot.extent.n==256
        local c=g:at(i,1)
        if c and c.coll==0 and i>0 and i<w-1 and c.extent and c.extent.n==256 then
            enclosed=true
        elseif not ready(c) then return end
        for j=0,2 do
            local k=g.key(i,j)
            if paint[k]~=nil or g.panel[k] or g:at(i,j).artCrop then return end
        end
    end
    -- A cropped header above two solid bands is another continuous
    -- elevation. Folding the bottom band forward covers the panel lights.
    if enclosed or halfHeader then
        for i=0,w-1 do
            local head=g:at(i,0)
            head.elevation=3
            if halfHeader then head.headerInset=.5 end
        end
    end
end

-- Follow the base of a repeated wall panel. Its printed end cap can
-- start several cells above the next column, especially at a turn.
-- Every segment reuses the same two cross sections as its neighbours.
-- In particular, the wall's returns are real panels, not blocks of the
-- floor that happened to be printed above the bottom of the wall.
local function sweep(m,path,u,v)
    local depth=.38
    local h,lip=2.04,.082
    local frame,cap,stone=0x5b526e,0xefeff7,0xb5b5a5
    for i,p in ipairs(path) do
        local a,b=path[i-1] or p,path[i+1] or p
        -- The joined normals give the exact offset intersection on
        -- axis-aligned turns. The path has one vertex per tile edge.
        local dx,dz=b[1]-a[1],b[2]-a[2]
        p[3]=p[1]+depth*math.max(-1,math.min(1,dz))
        p[4]=p[2]-depth*math.min(1,dx)
    end
    for i=2,#path do
        local p,q=path[i-1],path[i]
        local function a(y) return {p[1],y,p[2]} end
        local function b(y) return {q[1],y,q[2]} end
        local function c(y) return {q[3],y,q[4]} end
        local function d(y) return {p[3],y,p[4]} end
        m:solid(a(0),b(0),b(-.36),a(-.36),frame)
        m:quad(a(h),b(h),b(0),a(0),u,v+5/16,1,27/16,1.14)
        m:solid(a(h+lip),b(h+lip),b(h),a(h),cap)
        m:solid(d(h+lip),c(h+lip),b(h+lip),a(h+lip),cap)
        m:solid(c(h+lip),d(h+lip),d(-.36),c(-.36),stone)
    end
    -- Close the exposed ends on the wall plane itself.
    for _,i in ipairs({1,#path}) do
        local p=path[i]
        local x,t,f=p[1],p[4],p[2]
        if i==#path then t,f=f,t end
        m:solid({x,h,t},{x,h,f},{x,0,f},{x,0,t},stone)
        m:solid({x,h+lip,t},{x,h+lip,f},{x,h,f},{x,h,t},cap)
    end
end

function B.stagger(m,g,paint)
    if g.primary~="building__rom_082d4efc" then return end
    local runs,u,v={}
    local last
    for x=g.x0,g.x1 do
        for z=g.z0,g.z1-1 do
            local c=g:at(x,z)
            if ready(c) then
                local j=z
                if c.mid==0x28c or c.mid==0x28d then
                    j=j+1
                    while g:mid(x,j)==0x28a or g:mid(x,j)==0x28b do j=j+1 end
                end
                local head,foot=g:mid(x,j),g:mid(x,j+1)
                -- The end panel by an ascending stair has part of
                -- the old stringer painted across its lower corner.
                if (head==0x298 or head==0x288 or head==0x290) and (foot==0x2a0 or foot==0x2ce) then
                    if head==0x298 and foot==0x2a0 then u,v=x,j end
                    local f=j+2
                    if not last or x~=last+1 then runs[#runs+1]={{x,f}} end
                    local path=runs[#runs]
                    local prev=path[#path][2]
                    local step=prev<f and 1 or -1
                    for k=prev+step,f,step do path[#path+1]={x,k} end
                    path[#path+1]={x+1,f}
                    last=x
                    path[#path].start=z
                end
                break
            end
        end
    end
    if not u then return end
    for _,path in ipairs(runs) do
        sweep(m,path,u,v)
        for _,p in ipairs(path) do
            if p.start then
                local x,f=p[1]-1,p[2]
                for j=p.start,f-1 do
                    local c=g:at(x,j)
                    paint[g.key(x,j)]=false
                    c.swept=true
                end
                g:contact(x+.5,f,1.24,.84,.42)
            end
        end
    end
end

function B.plan(g,paint,plain)
    elevation(g,paint)
    local key=g.key
    local shafts={}
    local function present(x,z)
        local c=g:at(x,z)
        if ready(c) and paint[key(x,z)]==nil then return c end
    end
    local function pair(x,z)
        local a,b=present(x,z),present(x+1,z)
        return a and b and half(a,0) and half(b,8)
    end
    local function run(x,z,w,d,l,r)
        local q={x,z,z+d,x+w,l,r}
        for j=z,z+d-1 do
            for i=x,x+w-1 do
                paint[key(i,j)]=plain.base
                g:at(i,j).upright=q
            end
        end
        shafts[#shafts+1]=q
    end
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1-1 do
            if pair(x,z) then
                local n=1
                while pair(x,z+n) do n=n+1 end
                run(x,z,2,n,x,x+2)
            end
        end
    end
    -- At an open edge the other half of a column can be absent.
    -- Carry the surviving rail to the next joined pair, including
    -- the half-stamp at an exposed end of the floor.
    if #shafts>0 then
        local function outer(x,z,l)
            local a=present(x,z)
            if not (a and half(a,l)) then return end
            local b=g:at(l==0 and x+1 or x-1,z)
            return not b or b.void or b.extent and b.extent.n==0
        end
        for z=g.z0,g.z1 do
            for x=g.x0,g.x1 do
                local a=present(x,z)
                if a and a.extent then
                    local l=a.extent.l
                    if (l==0 or l==8) and outer(x,z,l) then
                        local n=1
                        while outer(x,z+n,l) do n=n+1 end
                        run(x,z,1,n,x+l/16,x+l/16+.5)
                    end
                end
            end
        end
    end
    -- Cross walls either follow the exposed half of a walkable floor,
    -- or close a pair of rails running towards the camera. The two
    -- situations can meet at the same corner.
    local uses,skin,best={},nil,0
    local function mark(x,z)
        local a=present(x,z)
        local b=g:at(x,z+1)
        if not (a and a.extent.n==256 and b and b.extent and b.extent.n>0 and not b.void and
                (b.coll==7 or b.coll>=0x82 and b.coll<255) and
                (paint[key(x,z+1)]==nil or a.fixtureFloor and paint[key(x,z+1)]==false)) then return end
        a.crossWall=true
        if b.extent.n==256 and not a.artCrop and not b.artCrop and not g.panel[key(x,z)] and not g.panel[key(x,z+1)] then
            local k=a.mid*4096+b.mid
            uses[k]=(uses[k] or 0)+1
            if uses[k]>best then skin,best={x,z},uses[k] end
        end
        return true
    end
    -- The lower course of the nearest bare panel along a divider lid.
    local function bareCourse(x,z)
        local open={[-1]=true,[1]=true}
        for d=1,g.x1-g.x0 do
            for _,step in ipairs({-1,1}) do
                local i=x+step*d
                local a,b=present(i,z),g:at(i,z+1)
                if open[step] and not (a and a.extent.n==256 and Architecture.dividerEdge(g:at(i,z-1))) then
                    open[step]=false
                elseif open[step] and b and not b.housing and b.coll==7 and b.extent and b.extent.n==256
                    and paint[key(i,z+1)]==nil then
                    return g.panel[key(i,z+1)] or b.mid
                end
            end
            if not (open[-1] or open[1]) then return end
        end
    end
    for z=g.z0+1,g.z1-1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z-1)
            local e=c.extent
            -- A fixture on a divider can have a complete floor row behind
            -- it. Carry its wall plane across the adjoining bare panels so
            -- a low fallback slab cannot cover the bottom of the case.
            local head=g:at(x,z)
            if head and head.fixtureRow and g.panel[key(x,z)] and g.panel[key(x,z+1)]
                and e and e.n>0 and not c.void and not head.crossWall and mark(x,z) then
                for _,step in ipairs({-1,1}) do
                    local i=x+step
                    while present(i,z+1) and mark(i,z) do i=i+step end
                end
            end
            if Architecture.dividerEdge(c) then
                -- A console or a stack of cartons can cover the lower
                -- course in the artwork while standing beyond it in 3D.
                local base=g:at(x,z+1)
                if g.officeWall and head and (head.mid==0x330 or head.mid==0x37d)
                    and base and (base.stamp=="console" or base.cartons and base.mid==0x99) then
                    head.artCrop=nil
                    paint[key(x,z+1)]=nil
                    g.panel[key(x,z)],g.panel[key(x,z+1)]=0x330,0x338
                end
                -- A container's lid is printed over the lower course too,
                -- but the wall lid continues across it unbroken.
                if base and base.housing and head and head.extent and head.extent.n==256 and paint[key(x,z+1)]~=nil then
                    local course=bareCourse(x,z)
                    if course then
                        paint[key(x,z+1)]=nil
                        g.panel[key(x,z+1)]=course
                    end
                end
                mark(x,z)
                if head and head.crossWall then head.voidCap=true end
            end
        end
    end
    if #shafts==0 then return end
    for _,q in ipairs(shafts) do
        local z=q[3]
        for i=q[1],q[4]-1 do
            mark(i,z)
            local head=g:at(i,z)
            if head and head.crossWall and not head.artCrop and not g.panel[key(i,z)] then
                -- A return can include the last few rows of the shaft's
                -- painted top. The continuous 3D cornice already covers it.
                local side=g:at(i,z-1).extent.l
                local x=i*16+side
                local same=true
                for u=x,x+7 do
                    if R.ink(g,u,z*16-1)~=R.ink(g,u,z*16) then same=false; break end
                end
                local fold=same and R.fold(g,x+1,z*16,6,0,7)
                if fold then head.returnFold={side/16,fold} end
            end
        end
        -- The two outer strips continue around the end of the gap.
        -- Require the centre panel to turn at the same row as both posts.
        local x,X=q[1],q[4]
        local a,b=g:at(x,z),g:at(X-1,z)
        if X-x==2 and a and b and a.returnFold and b.returnFold then
            local fold=a.returnFold[2]
            if fold==b.returnFold[2] and R.fold(g,x*16+8,z*16,16,0,7,true)==fold then
                q.fold=fold/16
                g.partitionFold=q.fold
            end
        end
    end
    -- Continue the clean backing of a wall mount behind a console
    -- that covers the last panel before the corner. Its cropped top
    -- still contains the original lid, so require a matching fold.
    for _,q in ipairs(shafts) do
        local z=q[2]
        for dx=-1,1,2 do
            local x=dx<0 and q[1]-1 or q[4]
            local head,base=g:at(x,z),g:at(x,z+1)
            local side=g:at(x+dx,z)
            local paper=side and side.object and side.object.wallpaper
            if q.fold and head and head.artCrop and base and base.stamp=="console"
                and paper and paper[2] and side.crossWall and side.pair==head.pair
                and Architecture.dividerEdge(g:at(x,z-1)) and R.fold(g,x*16,z*16,16,0,7,true)==q.fold*16 then
                head.artCrop,head.crossWall=nil,true
                g.panel[key(x,z)],g.panel[key(x,z+1)]=paper[1],paper[2]
            end
        end
    end
    g.partitions=shafts
    -- The most frequent two-row wall sample carries the room trim
    -- without a clock, hanging picture or other unique field object.
    if g.officeWall then g.wallSkin=g.officeWall
    elseif best>=2 then g.wallSkin=skin end
end

function B.draw(m,g)
    if not g.partitions then return end
    local function cross(x,z)
        local c=g:at(x,z)
        return c and (c.crossWall or c.wall or c.shutter)
    end
    local fold=g.officeWall and B.officeFold or 0
    local function band(x,start,finish,right,h)
        if not g.wallSkin then return end
        local u,v=unpack(g.wallSkin)
        local a,b=start,finish
        if not right then a,b=b,a end
        m:quad({x,h,a},{x,h,b},{x,0,b},{x,0,a},u+.42,v+fold,.16,2-fold,1.04)
    end
    local rear=g.officeWall and 2-B.officeDepth or 2-B.depth-B.back
    for _,q in ipairs(g.partitions) do
        local x,z,f,X=unpack(q)
        local t=z
        local head=g:at(x,f)
        local cap=q.fold and head.wallCap
        -- A single outer rail has no opposite strip to vote on the
        -- fold. Use the two joined walls when their profiles agree.
        if X==x+1 and head and head.wallCap then
            local side=g:at(q[5]==x and x-1 or X,z)
            if side and side.wallFloor and side.wallCap and side.wallCap.height==head.wallCap.height then
                cap=head.wallCap
            end
        end
        q.cap=cap
        local back=cap and cap.back-f or rear
        for i=x,X-1 do
            if cross(i,z-2) then t=g.officeWall and z or z+B.front end
        end
        if cross(x-1,z) or cross(X,z) then
            t=z+back
            -- Stair bays and fitted office walls move the whole run.
            -- Meet its back edge even on a half-width partition.
            for _,i in ipairs({x-1,X}) do
                local side=g:at(i,z)
                if side and side.wallFront and (side.wallFloor or g.officeWall) then
                    t=math.min(t,side.wallCap and side.wallCap.back or side.wallFront-B.depth-B.back)
                end
            end
        end
        q.top=t<f and t or z
    end
    for _,q in ipairs(g.partitions) do
        local x,z,f,X,left,right=unpack(q)
        local t=q.top
        local cap=q.cap
        local back=cap and cap.back-f or rear
        local turn,exit,extension=false,true,nil
        local cutoff=0
        for i=x,X-1 do
            local c=g:at(i,f)
            turn=turn or cross(i,f)
            if c and c.upright then extension=c.upright.top end
            if c and not c.void and c.extent and c.extent.n>0 then exit=false end
            cutoff=math.max(cutoff,g:at(i,f-1).extent.b/16)
        end
        if extension then f=extension
        elseif turn then f=f+back
        elseif exit then f=f-1+cutoff end
        if t>=f then t=z end
        -- Break the cap exactly at the front and back edges of any
        -- adjoining wall. The two meshes then share both end vertices.
        local cuts={t}
        local edge,h=B.edge,B.height
        local westJoins,eastJoins={},{}
        if cap then edge,h=B.voidEdge,cap.height end
        local function recordSide(side,gx,joins)
            if not side then return end
            local a,b=gx.a,gx.b
            if cap or g.officeWall then
                -- At a recessed stair the corner ends at the actual
                -- face, half a row before the ordinary trim.
                if side.wallCap then a,b=side.wallCap.back,side.wallCap.front end
                joins[a]=gx.j
            end
            if a>t and a<f then cuts[#cuts+1]=a end
            if b>t and b<f then cuts[#cuts+1]=b end
        end
        for j=z-2,q[3] do
            local westHit,eastHit=cross(x-1,j),cross(X,j)
            if westHit or eastHit then
                local west,east=westHit and g:at(x-1,j),eastHit and g:at(X,j)
                if not cap and (west and west.voidCap or east and east.voidCap) then
                    -- Only a rail between two rooms has the dark gap on top.
                    edge,h=X==x+1 and B.edge or B.voidEdge,B.voidHeight
                end
                local a,b=j+back,j+2+(cap and 0 or B.front)
                if g.officeWall then
                    local wb=west and west.wallFront or j+2
                    local eb=east and east.wallFront or j+2
                    recordSide(west,{a=wb-B.officeDepth,b=wb,j=j},westJoins)
                    recordSide(east,{a=eb-B.officeDepth,b=eb,j=j},eastJoins)
                else
                    recordSide(west,{a=a,b=b,j=j},westJoins)
                    recordSide(east,{a=a,b=b,j=j},eastJoins)
                end
            end
        end
        if g.officeWall then h=B.officeHeight end
        cuts[#cuts+1]=f
        table.sort(cuts)
        local unique={cuts[1]}
        for i=2,#cuts do
            if cuts[i]>unique[#unique] then unique[#unique+1]=cuts[i] end
        end
        cuts=unique
        for i=2,#cuts do
            local a,b=cuts[i-1],cuts[i]
            if b>a and (cap or g.officeWall) then
                -- Sample a straight section of each rail. Only the space
                -- between the inner outlines belongs to the dark gap.
                for _,l in ipairs(X==x+1 and {left} or {left,right-.5}) do
                    -- Keep the painted corner open where a wall meets the rail.
                    local joins=l==x and westJoins or eastJoins
                    local j=joins[a]
                    local side=j and g:at(l==x and x-1 or X,j)
                    local join=side and side.wallCap and side.wallCap.front==b
                    local v,d=q[3]-1,1
                    if g.officeWall then
                        -- Both outer strips are eight pixels wide. Read the
                        -- straight part above a half-height cut or below a turn.
                        local first=g:at(math.floor(l),z)
                        v,d=z+(first.extent.b==8 and .25 or .5),.25
                        if join and j>=z and j<q[3] then v,d=j,fold end
                    elseif join then v,d=j,cap.fold end
                    m:quad({l,h,a},{l+.5,h,a},{l+.5,h,b},{l,h,b},l,v,.5,d,1.06,nil,Mesh.wallArt)
                end
                if X>x+1 and not g.officeWall then
                    m:solid({left+.5,h,a},{right-.5,h,a},{right-.5,h,b},{left+.5,h,b},edge)
                end
            elseif b>a then m:box({left,h,a},{right,h+B.lip,b},edge) end
        end
        local function body(l,r)
            m:box({l==left and l+.012 or l,-.4,t},{r==right and r-.012 or r,h,f},B.body,nil,(cap or g.officeWall) and {[5]=true} or nil)
            if exit and g.wallSkin then
                local u,v=unpack(g.wallSkin)
                m:quad({l,h,f+.01},{r,h,f+.01},{r,0,f+.01},{l,0,f+.01},u+.42,v+fold,.16,2-fold,1.08)
            end
        end
        if g.officeWall and X==x+2 then
            -- Two independent wall bodies border the void. Recess its
            -- dark lining so the inner edges remain visible at an angle.
            body(left,left+.5)
            body(right-.5,right)
            m:box({left+.5,-.4,t},{right-.5,h-.125,f},B.voidEdge,nil,{[1]=true,[4]=true})
        else
            body(left,right)
        end
        band(left,t,f,false,h)
        band(right,t,f,true,h)
        for j=z,q[3]-1 do g:contact((left+right)*.5,j+.5,right-left+.1,1.31,.42) end
    end
end
return B
