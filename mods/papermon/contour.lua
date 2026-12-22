-- A rounded extrusion of a cell union. At a shared corner the four
-- incident cells make the same decision, including inside L bends.
-- The outline runs clockwise in (east,south) space. Only its exposed
-- edges produce walls. Optional bevel and foot loops share their vertices.
local C={}
local sqrt=math.sqrt

-- Keep a little cool fill in the recesses. Multiply the original tint
-- so the same relief works under daylight and the cave lantern.
function C.rockLight(p,gain)
    local blue=gain+.16*math.max(0,1-gain)
    p[10],p[11],p[12]=p[10]*gain,p[11]*gain,p[12]*blue
end

-- The lip catches light and the foot is sheltered by the rock above it.
-- Work in local course heights so raised landings get the same gradient.
-- Apply before normal smoothing and exclude level caps and turf.
function C.shadeFace(m,first,base,rise,kind)
    if rise<=0 then return end
    for i=first,#m.vertices do
        local p=m.vertices[i]
        if (not kind or p[9]==kind) and p[7]<.9999 then
            local level=math.max(0,math.min(1,(p[2]-base)/rise))
            C.rockLight(p,.72+.42*level)
        end
    end
end

local function outline(w,n,e,s,nw,ne,se,sw,round,cut)
    local out={}
    -- sx,sz point from the grid vertex into this cell.
    local function corner(dx,dz,sx,sz,side,other,diag,swap)
        local function add(a,b,nx,nz,edge)
            out[#out+1]={dx+sx*a,dz+sz*b,sx*nx,sz*nz,edge}
        end
        local edge=swap and not other or not swap and not side
        -- A square profile has one shared point at the grid intersection.
        -- Running the arc with a zero radius would emit coincident vertices.
        if round==0 then
            add(0,0,0,0,edge)
        elseif not side and not other then
            local r=round
            if swap then add(r,0,0,1,true) else add(0,r,1,0,true) end
            add(.293*r,.293*r,.707,.707,true)
            if swap then add(0,r,1,0,true) else add(r,0,0,1,true) end
        elseif diag or side and other then
            add(0,0,0,0,edge)
        else
            add(0,0,side and 0 or 1,other and 0 or 1,edge)
        end
    end
    -- With a straight diagonal cut both endpoints still belong to
    -- their dry neighbours. Their bevel and foot must agree exactly.
    if cut~=-1 then corner(0,0, 1, 1,w,n,nw,false) end
    if cut~=1 then corner(1,0,-1, 1,e,n,ne,true) end
    corner(1,1,-1,-1,e,s,se,false)
    corner(0,1, 1,-1,w,s,sw,true)
    return out
end

-- spec.occupied, .height and .materials are shared per terrain class.
-- Heights are functions of the *world* vertex, never the tile owner.
function C.cell(m,g,x,z,spec,cell)
    local has=spec.occupied
    local joins=spec.terrain and g.corners
    if joins then
        has=function(grid,i,j)
            local cell0=grid:at(i,j)
            return cell0 and cell0.lowBank==cell.lowBank and (cell0.weld or cell0.plate~=nil)
        end
    end
    local w,n,e,s=has(g,x-1,z),has(g,x,z-1),has(g,x+1,z),has(g,x,z+1)
    local nw,ne=has(g,x-1,z-1),has(g,x+1,z-1)
    local se,sw=has(g,x+1,z+1),has(g,x-1,z+1)
    local u,v,du,dv,r,t,dr,dt,cap=spec.materials(g,cell,x,z)
    local K=spec.kind or 0
    -- A composite edge can reserve part of the ground for a guard rail.
    -- Only the exposed end is trimmed. The shared edge stays on the grid.
    local us,ue=cell.westInset or 0,1-(cell.eastInset or 0)
    local function height(a,b)
        if joins and (a==0 or a==1) and (b==0 or b==1) then
            local h=joins[g.key(x+a,z+b)]
            if h and (h~=g.lowRise or cell.lowBank) then return h,true end
        end
        local y=joins and cell.lowBank or spec.height(x+a+g.originX,z+b+g.originZ)
        if spec.terrain and cell.crag and g.bankHeight and not (cell.mouth or cell.outlet or cell.panel) then
            y=cell.lowBank or g.bankHeight
        end
        local f=cell.heights
        if not f then return y end
        return y*((1-b)*(f[1]+(f[2]-f[1])*a)+b*(f[4]+(f[3]-f[4])*a))
    end
    local function top(i,j)
        i=us+i*(ue-us)
        return {x+i,height(i,j),z+j}
    end
    if spec.floor then spec.floor(m,g,x,z,cell) end
    if w and n and e and s then
        m:quad(top(0,0),top(1,0),top(1,1),top(0,1),u,v,du,dv,1,nil,K)
        if spec.bottom then
            local y=spec.bottom
            m:solid({x,y,z+1},{x+1,y,z+1},{x+1,y,z},{x,y,z},spec.underside)
        end
        return
    end
    local cut=cell.joinSlope
    if cut and not (s and not n and (cut==1 and w and not e or cut==-1 and e and not w)) then cut=nil end
    local corners=outline(w,n,e,s,nw,ne,se,sw,spec.radius,cut)
    -- The midpoint of a square lies on its diagonal. Use the
    -- triangle centroid to keep the top fan strictly inside the cap.
    local mx,mz=cut and .5-cut/6 or .5,cut and 2/3 or .5
    local middle=top(mx,mz)
    -- A landing may lift all four corners of an exposed cliff. Keep
    -- the fan centre in their plane, including beside stair flights.
    if joins and spec.pixelRim and not cut then
        middle[2]=(height(0,0)+height(1,0)+height(1,1)+height(0,1))*.25
    end
    local bevel=spec.bevel
    local function point(p)
        local a,b=us+p[1]*(ue-us),p[2]
        local h,fixed=height(a,b)
        local function level(inset,y)
            if fixed then return {x+a,y,z+b} end
            local i,j=a+p[3]*inset,b+p[4]*inset
            if spec.pixelRim then
                -- Snap the silhouette only. Preserve bridge cuts and shared
                -- heights fixed by adjacent landings or the waterline.
                if p[3]~=0 then i=math.floor(i*16+.5)/16 end
                if p[4]~=0 then j=math.floor(j*16+.5)/16 end
            end
            return {x+i,y,z+j}
        end
        local rim=level(spec.inset,h)
        local lip=level(spec.lip,math.max(spec.bottom or 0,h-bevel))
        local base=level(spec.foot,spec.bottom or 0)
        -- Clip the artwork with the cap to keep one texel per map pixel.
        if spec.pixelRim then a,b=rim[1]-x,rim[3]-z end
        return rim,lip,base,u+a*du,v+b*dv
    end
    local under=spec.bottom and {x+mx,spec.bottom,z+mz}
    local A,B,D,au,av=point(corners[#corners])
    -- A decorated cap can subdivide the fan without changing the
    -- outline, bevel, or the way it joins the neighbouring cells.
    local triangle=cap or m.tri
    for _,q in ipairs(corners) do
        local a,b,d,bu,bv=point(q)
        triangle(m,middle,A,a,u+du*mx,v+dv*mz,au,av,bu,bv,1,nil,K)
        if under then m:triangle(under,d,D,spec.underside) end
        -- A narrow crag can continue a sloping flank. The two profiles
        -- differ, so close the cut through the bevel at the shared end.
        local endWall=false
        if not q[5] and g.cave and spec.terrain and cell.crag and a[3]==A[3] then
            local north=a[3]==z
            local neighbor=g:at(x,z+(north and -1 or 1))
            local edge=neighbor and neighbor.bankEdges and neighbor.bankEdges[north and 3 or 1]
            endWall=edge=="west" or edge=="east"
        end
        if q[5] or endWall then
            local length=sqrt((d[1]-D[1])^2+(d[3]-D[3])^2)
            local fw=dr*math.min(1,length)
            local split=dt*spec.split
            local first=#m.vertices+1
            m:quad(a,A,B,b,r,t,fw,split,1,nil,spec.wallKind or 21)
            m:quad(b,B,D,d,r,t+split,fw,dt-split,spec.shade,nil,spec.wallKind or 21)
            if spec.rock then
                C.shadeFace(m,first,d[2],math.max(a[2],A[2])-d[2])
            end
        end
        A,B,D,au,av=a,b,d,bu,bv
    end
    if spec.contact then g:contact(x+.5,z+.56,.91,.84,spec.contact) end
end

return C
