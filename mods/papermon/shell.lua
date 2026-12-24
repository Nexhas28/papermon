-- The map's painted silhouette encodes both room edges and empty space.
-- Recover the usable floor and sweep a joined section along that perimeter.
local _,module=...
local Art=module("art")
local Flooring=module("flooring")
local Mesh=module("mesh")
local Shell={}
local edge=0x64596a
local trims={
    blue={wall=0xf8df87,base=0xb48051,accent=0x65b981,line=0xb7e6ac},
    amber={wall=0xffe6a3,base=0xd78352,accent=0xe98056,line=0xffbd80,rail=0xc19d80},
    neutral={wall=0xf6e9cb,base=0x9c745a,accent=0x96a6b0,line=0xcbd6d6}
}
local function pos(p,h,out)
    return {p[1]+(p[4] or 0)*(out or 0),h,p[2]+(p[5] or 0)*(out or 0)}
end
local plinth={-.40,-.22,-.045,0,.065,.185,.217}
local function strip(m,a,b,loA,loB,hiA,hiB,c,L)
    if loA==hiA then
        if loB~=hiB then m:triangle(pos(a,hiA),pos(b,hiB),pos(b,loB),c,L) end
    elseif loB==hiB then
        m:triangle(pos(a,hiA),pos(b,hiB),pos(a,loA),c,L)
    else
        m:solid(pos(a,hiA),pos(b,hiB),pos(b,loB),pos(a,loA),c,L)
    end
end
local function band(m,a,b,lo,hi,c,L)
    strip(m,a,b,lo,lo,hi,hi,c,L)
end
local function wallRun(m,points,t,u,v)
    local colours={edge,edge,edge,0x655664,t.base,0xf8bd8b}
    for i=1,#points-1 do
        local a,b=points[i],points[i+1]
        local ha,hb=a[3],b[3]
        for j,c in ipairs(colours) do
            band(m,a,b,plinth[j],plinth[j+1],c,j==5 and 1.14 or 1)
        end
        local prevA,prevB=plinth[#plinth],plinth[#plinth]
        local function course(d,c,l)
            local ca=ha-(ha>1.1 and d or math.min(d,.10))
            local cb=hb-(hb>1.1 and d or math.min(d,.10))
            strip(m,a,b,prevA,prevB,ca,cb,c,l)
            prevA,prevB=ca,cb
        end
        -- Repeat the native lower wallpaper around the mitres as well
        -- as the straight runs. Keep the solid plinth below the stripe.
        if u then
            local n=math.max(math.abs(b[1]-a[1]),math.abs(b[2]-a[2]))
            local function point(j,y)
                return {a[1]+(b[1]-a[1])*j/n,y,a[2]+(b[2]-a[2])*j/n}
            end
            local high=prevA+13/16/Mesh.indoorRise
            for j=0,n-1 do
                m:quad(point(j,high),point(j+1,high),point(j+1,prevA),point(j,prevA),u,v,1,13/16,1.12)
            end
            prevA,prevB=high,high
        end
        course(.40,t.wall,1.12)
        course(.365,0x876b63)
        course(.17,t.accent,1.08)
        course(.10,t.line)
        course(.045,0xfff0d7,1.1)
        course(0,0xfff0d7,1.1)
        m:solid(pos(a,ha,1),pos(b,hb,1),pos(b,hb),pos(a,ha),0xf3ddbc)
        m:solid(pos(b,hb,1),pos(a,ha,1),pos(a,plinth[1],1),pos(b,plinth[1],1),edge)
    end
end
-- A warp rug frequently crosses the edge into a black border. Identify
-- the continuation by the dimensions and connectivity of the three
-- visible rectangles, independent of which tileset stores that artwork.
function Shell.scan(g)
    local function extent(x,z)
        local c=g:at(x,z)
        if c and not c.void then
            c.extent=c.extent or Art.extent(g.sources[c.pair],c.mid)
            return c.extent
        end
    end
    local function scan(x,z,dx,dz)
        local ax,az=x+dx,z+dz
        local ux,uz=math.abs(dz),math.abs(dx)
        local a=extent(ax-ux,az-uz)
        local b=extent(ax,az)
        local c=extent(ax+ux,az+uz)
        if not (a and b and c and b.n>0 and b.n<144 and a.n>0 and c.n>0 and
            a.rect and b.rect and c.rect) then return end
        local l,t,r,f
        if dz>0 and a.r==16 and b.r==16 and b.l==0 and c.l==0 and
            b.t==0 and a.b==b.b and b.b==c.b then
            l,r=x-1+a.l/16,x+1+c.r/16
            f=z+1+b.b/16
            t=f-1
        elseif dx~=0 and a.b==16 and b.b==16 and b.t==0 and c.t==0 and
            a.l==b.l and c.l==b.l and a.r==b.r and c.r==b.r then
            t,f=z-1+a.t/16,z+1+c.b/16
            if dx<0 then l=x-1+b.l/16; r=l+18/16
            else r=x+1+b.r/16; l=r-18/16 end
        else return end
        local rug={left=l,right=r,top=t,front=f,dx=dx}
        g:at(x,z).doorRug=rug
        for i=-1,1 do
            g:at(ax+ux*i,az+uz*i).fringe=true
            local inner=g:at(x+ux*i,z+uz*i)
            if inner then inner.threshold=rug end
        end
    end
    local s=g.survey or g
    for z=s.z0,s.z1 do
        for x=s.x0,s.x1 do
            local c=g:at(x,z)
            if not c.void then
                extent(x,z)
                if c.beh==0x65 then scan(x,z,0,1)
                elseif c.beh==0x62 then scan(x,z,1,0)
                elseif c.beh==0x63 then scan(x,z,-1,0) end
            end
        end
    end
end
function Shell.exit(m,g,x,z,level)
    level=level or 0
    local cell=g:at(x,z)
    local rug=cell.doorRug
    if not rug then return end
    local l,r,t,b=rug.left,rug.right,rug.top,rug.front
    -- A full-width continuation is a stone sill extending an existing
    -- floor boundary. A projecting fabric mat has shorter ends. Preserve the
    -- contiguous edge without adding a frame across the walkable floor.
    if rug.dx==0 and r-l>=2.999 then
        for i=x-1,x+1 do Shell.cutFloor(m,g,i,z+1,nil,nil,level) end
        return
    end
    m:box({l-.022,level-.035,t-.02},{r+.022,level+.026,b+.022},0x9c6d57)
    local y=level+.033
    m:quad({l,y,t},{r,y,t},{r,y,b},{l,y,b},l,t,r-l,b-t,1.05)
    g:contact((l+r)*.5,b,1.34,.4,.32,level)
end

-- Clip the floor before it reaches the chamfer. The UV follows the same
-- polygon, so the tiling stays phase matched around all four corners.
local function floorCut(m,x,z,u,v,side,back)
    local function tri(ax,az,bx,bz,cx,cz)
        m:tri({x+ax,0,z+az},{x+bx,0,z+bz},{x+cx,0,z+cz},
            u+ax,v+az,u+bx,v+bz,u+cx,v+cz,1,nil,5)
    end
    if back then
        if side==-1 then tri(1,0,1,1,0,1) else tri(0,0,1,1,0,1) end
    elseif side==-1 then tri(0,0,1,0,1,1)
    else tri(0,0,1,0,0,1) end
end
-- A venue's upper mitres have painted depth. The continuation of
-- the floor below them is flat, including the two clipped corners.
function Shell.venue(m,g,plan)
    local t=trims[plan.style]
    local u,v=plan.floor[1],plan.floor[2]
    local H=2.16
    local trimU,trimV
    if plan.style=="amber" then trimU,trimV=g:sample(0x28c) end
    for _,section in ipairs(plan.sections) do
        local l,r,n=section.left,section.right,section.top
        local z=n+1
        local shoulder=.32
        local pts={{l,z+1,H,-shoulder,-.133},{l+1,z,H,-.133,-shoulder},
            {r-1,z,H,.133,-shoulder},{r,z+1,H,shoulder,-.133}}
        if section.joinZ then pts[#pts+1]={r,section.joinZ,H,shoulder,-.133} end
        if section.joinX then
            local j=section.joinX
            pts[1],pts[2]={j,z-(l-j),H,shoulder,-.133},{l,z,H,.133,-shoulder}
            for ix=j,l-1 do
                local iz=z-(l-ix)
                floorCut(m,ix,iz,u,v,1,true)
                for q=iz+1,z do m:floor(ix,q,1,1,0,u,v) end
            end
        end
        wallRun(m,pts,t,trimU,trimV)
        if not section.openLeft then floorCut(m,l,z,u,v,-1,true) end
        floorCut(m,r-1,z,u,v,1,true)
        for i=l+(section.openLeft and 0 or 1),r-2 do
            m:floor(i,z,1,1,0,u,v)
            g:contact(i+.5,z+.02,1.28,.88,.41)
        end
        local function finish(p,flip)
            if flip then m:solid(pos(p,H,1),pos(p,H),pos(p,0),pos(p,0,1),edge)
            else m:solid(pos(p,H),pos(p,H,1),pos(p,0,1),pos(p,0),edge) end
        end
        if not section.openLeft then finish(pts[1],true) end
        if not section.joinZ then finish(pts[#pts]) end
    end
    for z=plan.z0,plan.z1 do
        for x=plan.x0,plan.x1 do
            local c=plan.cells[g.key(x,z)]
            if c then
                if c.corner then
                    floorCut(m,x,z,u,v,c.corner,false)
                else
                    local a,b=u,v
                    if c.original then a,b=x,z end
                    m:floor(x,z,1,1,0,a,b,1)
                end
                if c.door then Shell.exit(m,g,x,z) end
            end
        end
    end
end
-- A row of ink can contain several separated islands (a broken floor
-- edge, for example). Merge matching runs vertically, including holes.
local function runs(g,x,z)
    local c=g:at(x,z)
    local ts=g.sources[c.pair]
    local tile=Art.tile(ts,c.mid)
    if not tile then return {} end
    if not tile.rows then
        local rows,prev={},{}
        for j=0,15 do
            local line={}
            local i=0
            while i<16 do
                while i<16 and Art.pixel(ts,tile,i,j)<=0 do i=i+1 end
                local a=i
                while i<16 and Art.pixel(ts,tile,i,j)>0 do i=i+1 end
                if i>a then
                    local key=a*17+i
                    local r=prev[key]
                    if r then r[4]=j+1
                    else r={a,i,j,j+1};rows[#rows+1]=r end
                    line[key]=r
                end
            end
            prev=line
        end
        tile.rows=rows
    end
    return tile.rows
end
-- Trace only the painted surface. A missing pixel can clip a
-- floor polygon but cannot introduce thickness or a vertical face.
local full={{0,16,0,16}}
function Shell.cutFloor(m,g,x,z,u,v,level,shade)
    level=level or 0
    u,v=u or x,v or z
    local c=g:at(x,z)
    if not c.extent or c.extent.n==256 then return m:floor(x,z,1,1,level,u,v,shade) end
    -- A lone matte corner in an otherwise opaque stamp is a stitch
    -- between two printed surfaces. Continue the pixel just inside its
    -- edge. Contiguous openings keep their true silhouette.
    local strips
    if c.extent.n==255 and not c.fringe then
        local ts=g.sources[c.pair]
        local tile=Art.tile(ts,c.mid)
        for _,i in ipairs({0,15}) do
            for _,j in ipairs({0,15}) do
                if Art.pixel(ts,tile,i,j)<=0 then
                    local donor=i==0 and 1 or 14
                    -- Keep a single span beside the adjacent rock cap.
                    -- An extra 1/16 edge would split only the floor.
                    if x==u and z==v then
                        Art.extend(g,(x-g.x0)*16+i,(z-g.z0)*16+j,Art.pixel(ts,tile,donor,j))
                    end
                    strips=full
                end
            end
        end
    end
    for _,q in ipairs(strips or runs(g,x,z)) do
        local a,b=x+q[1]/16,x+q[2]/16
        local l,r=z+q[3]/16,z+q[4]/16
        m:floor(a,l,b-a,r-l,level,u+a-x,v+l-z,shade)
        if m.ground then
            m:cut(a,l);m:cut(b,l);m:cut(a,r);m:cut(b,r)
        end
    end
end
-- Use the same recovered contour for a vertical face. The exposed part
-- of the wall's backing is solid trim instead of a printed matte.
function Shell.cutPanel(m,g,x,z,left,right,bottom,top,front)
    local e=g:at(x,z).extent
    for _,q in ipairs(runs(g,x,z)) do
        local function X(i) return left+(right-left)*(i-e.l)/(e.r-e.l) end
        local function Y(j) return top+(bottom-top)*(j-e.t)/(e.b-e.t) end
        local a,b=X(q[1]),X(q[2])
        local t,u=Y(q[3]),Y(q[4])
        m:quad({a,t,front},{b,t,front},{b,u,front},{a,u,front},
            x+q[1]/16,z+q[3]/16,(q[2]-q[1])/16,(q[4]-q[3])/16,1.1)
    end
end
-- Some floor plans have a complete stadium surround with painted left
-- and right rails. Infer the straight body and both chamfers from the
-- first playable row and the alpha bounds of its rails.
function Shell.court(m,g,paint,recover)
    if g.primary~="building__rom_082d4c44" and g.primary~="building__rom_082d50dc" then return false end
    local w,h=g.layout.trueWidth or g.layout.width,g.layout.trueHeight or g.layout.height
    local function present(x,z)
        local c=g:at(x,z)
        return c and c.extent and c.extent.n>0
    end
    local first
    for z=0,h-2 do
        local count=0
        for x=0,w-1 do if present(x,z) and not g:blocked(x,z) then count=count+1 end end
        if count>=w*.45 then first=z; break end
    end
    if not first or first<1 then return false end
    local L,R=0,w
    while L<w and not present(L,first) do L=L+1 end
    while R>L and not present(R-1,first) do R=R-1 end
    if R-L<5 then return false end
    local rail=g:blocked(L,first)
    local x,X=L+(rail and 1 or 0),R-(rail and 1 or 0)
    local start=g:at(math.floor((L+R)/2),0).extent.t/16
    local y=(first-start)*1.02
    -- Anchor the mitres on the same line as the first floor row.
    local z=first
    local margin=rail and 1.5 or 1
    local left,right=L+margin,R-margin
    local hue=rail and 0xace2e2 or 0xe7edf6
    m:box({left,-.34,z-.34},{right,y,z-.01},edge)
    m:box({left-.01,y,z-.34},{right+.01,y+.09,z+.03},hue)
    -- The low handrail and descending end panel share a vertex on
    -- the chamfer. Continue the same course across the back wall.
    local sill,railTop=.33,.26
    local function panel(l,r,a,b,u,t,width,light)
        local d=(first-t)*sill/y
        m:quad({l,y,a},{r,y,b},{r,sill,b},{l,sill,a},u,t,width,first-t-d,light)
        local split=(first-t)*railTop/y
        m:quad({l,sill,a},{r,sill,b},{r,railTop,b},{l,railTop,a},u,first-d,width,d-split,light)
        m:quad({l,railTop,a},{r,railTop,b},{r,0,b},{l,0,a},u,first-split,width,split,light)
    end
    panel(left,right,z,z,left,start,right-left,1.08)
    for _,side in ipairs({-1,1}) do
        local a,inner,source=left,x,L+.5
        if side>0 then a,inner,source=right,X,R-1.5 end
        local back,front=z,z+.77
        local l,r=math.min(a,inner),math.max(a,inner)
        local near,far=side<0 and front or back,side<0 and back or front
        panel(l,r,near,far,source,start+.69,1,1.05)
        m:solid({l,y+.09,near},{r,y+.09,far},{r,y,far},{l,y,near},hue)
        if rail then
            local ol,orr=math.min(inner,inner+side*.21),math.max(inner,inner+side*.21)
            m:box({ol,0,front},{orr,railTop,h-1},edge)
            m:box({ol,railTop,front},{orr,sill,h-1},hue)
            local u=side<0 and L+.58 or R-.83
            if side<0 then
                m:tri({inner,y,front},{inner,sill,front},{inner,sill,front+1},
                    u,start+1,u,start+1.88-sill*.88/y,u+.26,start+1)
            else
                m:tri({inner,y,front},{inner,sill,front+1},{inner,sill,front},
                    u,start+1,u+.26,start+1,u,start+1.88-sill*.88/y)
            end
        end
    end
    for j=first,h-1 do
        for i=x,X-1 do
            if present(i,j) then
                local c=g:at(i,j)
                local floor=paint[g.key(i,j)]
                if c.coll==0 then floor=recover(i,j,c,floor,false,i==x) end
                if c.floorTrim then Flooring.underWall(m,i,j,c,floor,floor)
                else Shell.cutFloor(m,g,i,j,floor and floor[1],floor and floor[2]) end
            end
        end
    end
    return true
end
return Shell
