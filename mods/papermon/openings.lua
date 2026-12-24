-- A walk-through warp set into a back wall (MB_CAVE_DOOR) is painted as a
-- dark hole or doorway. Trace the dark ink, cut it out of the wall face and
-- give it depth. Every new surface samples the art row it covers at the
-- reference pitch, so the fixed camera still sees the original pixels.
local _,module=...
local Relief,Mesh=module("relief"),module("mesh")
local A=module("architecture")
local O={}
local ink=Relief.ink
O.behaviour=0x60
-- Measured in the field: the lit face renders at 0.815 of the source ink,
-- a shaded upright back at 0.58 with the face's 1.09. Fill light alone is
-- about nine tenths of that shaded level.
O.backLight=1.55
-- The threshold shares the wall-foot contact shadow with the floor.
O.floorLight=1.08

local function luma(c)
    return math.floor(c/65536)%256*299+math.floor(c/256)%256*587+c%256*114
end

-- Columns of the dark region in each source row, in map pixels. Keep only
-- the solid part grown back by one pixel, so a thin outline or a dithered
-- rubble row never becomes part of the hole. Rows below it to the foot of
-- the warp tile form the floor of the opening.
function O.trace(g,x,z)
    if x<=g.x0 or x>=g.x1 or not A.inside(g,x,z) or not A.inside(g,x,z+1) then return end
    local warp=g:at(x,z+1)
    if warp.beh~=O.behaviour or warp.coll==7 or g.panel[g.key(x,z)] or g.panel[g.key(x,z+1)] then return end
    if warp.doorTrace then return warp.doorTrace end
    local X0,X1,Y0,Y1=(x-1)*16,(x+2)*16-1,z*16,z*16+31
    local dark,best
    for j=16,31 do
        for i=0,15 do
            local c=ink(g,x*16+i,z*16+j)
            if c>0 and (not best or luma(c)<best) then dark,best=c,luma(c) end
        end
    end
    if not dark then return end
    local darkGrid={}
    for py=Y0,Y1 do
        local row=(py-Y0)*48
        for px=X0,X1 do
            if ink(g,px,py)==dark then darkGrid[row+px-X0]=true end
        end
    end
    local function D(px,py)
        return px>=X0 and px<=X1 and py>=Y0 and py<=Y1 and darkGrid[(py-Y0)*48+px-X0]
    end
    local core,seed={},nil
    for py=Y0,Y1 do
        for px=X0,X1 do
            local all=true
            for dy=-1,1 do
                for dx=-1,1 do
                    if not D(px+dx,py+dy) then all=false;break end
                end
                if not all then break end
            end
            if all then
                core[py*8192+px]=true
                if px>=x*16 and px<x*16+16 and py>=Y0+16 then seed=seed or {px,py} end
            end
        end
    end
    if not seed then return end
    -- Keep the one solid region reached from the warp tile.
    local region,stack,count={},{seed},0
    region[seed[2]*8192+seed[1]]=true
    while #stack>0 do
        local p=table.remove(stack)
        count=count+1
        for dy=-1,1 do
            for dx=-1,1 do
                local k=(p[2]+dy)*8192+p[1]+dx
                if core[k] and not region[k] then
                    region[k]=true
                    stack[#stack+1]={p[1]+dx,p[2]+dy}
                end
            end
        end
    end
    if count<36 then return end
    local rows,top,bottom={},nil,nil
    for py=Y0,Y1 do
        local a,b
        for px=X0,X1 do
            if D(px,py) then
                local near=false
                for dy=-1,1 do
                    for dx=-1,1 do
                        if region[(py+dy)*8192+px+dx] then near=true;break end
                    end
                    if near then break end
                end
                if near then a,b=a or px,px end
            end
        end
        if a then
            rows[py-Y0]={a,b+1}
            top,bottom=top or py-Y0,py-Y0
        end
    end
    if not top then return end
    for j=top,bottom do
        if not rows[j] then return end
    end
    -- Two dark corners can reach above the opening on either side of
    -- a painted lintel. Leave that row on the face until the ink joins.
    local function darkPixels(j)
        local n=0
        for px=rows[j][1],rows[j][2]-1 do
            if D(px,Y0+j) then n=n+1 end
        end
        return n
    end
    while top<=bottom and darkPixels(top)<rows[top][2]-rows[top][1] do
        rows[top],top=nil,top+1
    end
    if top>bottom then return end
    -- The body ends at the last mostly dark row below its widest one.
    -- A dithered rubble row or a dark side outline belongs to the floor.
    local widest,wide=top,0
    for j=top,bottom do
        local n=rows[j][2]-rows[j][1]
        if n>wide then widest,wide=j,n end
    end
    local stop=widest
    while stop<bottom and darkPixels(stop+1)>=wide*.75 do stop=stop+1 end
    for j=stop+1,bottom do rows[j]=nil end
    bottom=stop
    -- The hole must stand on the warp tile and leave a floor row.
    if bottom<16 or bottom>=31 then return end
    for j=bottom+1,31 do rows[j]={rows[bottom][1],rows[bottom][2]} end
    local l,r=math.huge,-math.huge
    local area=0
    for j=top,31 do
        l,r=math.min(l,rows[j][1]),math.max(r,rows[j][2])
    end
    for j=top,bottom do area=area+rows[j][2]-rows[j][1] end
    local box=(r-l)*(bottom-top+1)
    warp.doorTrace={x=x,z=z,rows=rows,top=top,bottom=bottom,l=l,r=r,ink=dark,
        irregular=area<box*.95,floor=31-bottom}
    return warp.doorTrace
end

-- Every cell the hole crosses must be the same plain lidded wall face.
-- Trace the bottom two stamps even when the lid occupies an extra row.
local function plainWall(g,i,z,owner,head)
    if not A.inside(g,i,z) or not A.inside(g,i,z+1) or not A.inside(g,i,owner) then return false end
    local c,upper,lower=g:at(i,owner),g:at(i,z),g:at(i,z+1)
    if c.wallRows~=z+2-owner or upper.wallOwner~=owner or lower.wallOwner~=owner then return false end
    if not c.wallCap or c.wallCap~=head.wallCap or c.cornice or c.artCrop or upper.artCrop or lower.artCrop or c.returnFold
        or c.fixtureInset or c.headerInset or c.cornerPost or c.voidCap or c.sideWall then return false end
    if c.wallFront~=head.wallFront then return false end
    return upper.extent.n==256 and lower.extent.n==256
end

-- Called once the wall runs and lids are known.
function O.plan(g)
    g.openings,g.openingCells={},{}
    for z=g.z0,g.z1-1 do
        for x=g.x0+1,g.x1-1 do
            local warp=g:at(x,z+1)
            local owner=warp and warp.beh==O.behaviour and warp.wallOwner
            local head=owner and g:at(x,owner)
            if head and (owner==z or owner==z-1) and plainWall(g,x,z,owner,head) then
                local op=O.trace(g,x,z)
                local cap=head.wallCap
                if op and op.top+(z-owner)*16>=(cap.start+cap.fold)*16 then
                    local ok=true
                    for i=math.floor(op.l/16),math.floor((op.r-1)/16) do
                        if not plainWall(g,i,z,owner,head) then ok=false end
                    end
                    if ok then
                        op.owner=owner
                        g.openings[#g.openings+1]=op
                        head.opening=op
                        for i=math.floor(op.l/16),math.floor((op.r-1)/16) do
                            g.openingCells[g.key(i,z)]=true
                            g.openingCells[g.key(i,z+1)]=true
                        end
                    end
                end
            end
        end
    end
end

-- Columns cut from source row py, as map-pixel intervals.
local function gaps(g,py)
    local list
    for _,op in ipairs(g.openings or {}) do
        local j=py-op.z*16
        local span=op.rows[j]
        if j>=op.top and span then
            list=list or {}
            list[#list+1]=span
        end
    end
    return list
end

-- Draw a wall face quad covering map pixels [l*16,r*16] x [py0,py1),
-- leaving out any traced opening. Positions and texture coordinates
-- are interpolated exactly as on the uncut quad.
function O.front(m,g,l,r,f,bottom,upper,u,v,w,d,light,py0,py1,x,z)
    local cells=g.openingCells
    if not cells or not (cells[g.key(x,z)]) then
        m:quad({l,upper,f},{r,upper,f},{r,bottom,f},{l,bottom,f},u,v,w,d,light)
        return false
    end
    local function Y(py) return upper+(bottom-upper)*(py-py0)/(py1-py0) end
    local function V(py) return v+d*(py-py0)/(py1-py0) end
    local function U(px) return u+w*(px/16-l)/(r-l) end
    local L,R=l*16,r*16
    local function pieces(py)
        local out,a={},L
        local list=gaps(g,py) or {}
        table.sort(list,function(p,q) return p[1]<q[1] end)
        for _,s in ipairs(list) do
            local b=math.min(R,math.max(a,s[1]))
            if b>a then out[#out+1]={a,b} end
            a=math.max(a,math.min(R,s[2]))
        end
        if R>a then out[#out+1]={a,R} end
        return out
    end
    local function same(p,q)
        if #p~=#q then return false end
        for i=1,#p do
            if p[i][1]~=q[i][1] or p[i][2]~=q[i][2] then return false end
        end
        return true
    end
    local first=math.floor(py0+1e-6)
    local last=math.ceil(py1-1e-6)
    local start,prev=py0,pieces(first)
    local function flush(stop)
        local y0,y1,v0,v1=Y(start),Y(stop),V(start),V(stop)
        for _,p in ipairs(prev) do
            local a,b=p[1]/16,p[2]/16
            m:quad({a,y0,f},{b,y0,f},{b,y1,f},{a,y1,f},U(p[1]),v0,U(p[2])-U(p[1]),v1-v0,light)
        end
    end
    for py=first+1,last-1 do
        local now=pieces(py)
        if not same(now,prev) then
            flush(py)
            start,prev=py,now
        end
    end
    flush(py1)
    return true
end

-- Rows the rear closure of a lid must leave open, as x intervals in cells.
function O.rear(g,z,l,r)
    local out={}
    for _,op in ipairs(g.openings or {}) do
        if op.owner==z and op.r/16>l and op.l/16<r then
            out[#out+1]={math.max(l,op.l/16),math.min(r,op.r/16),(32-op.top)/16/Mesh.indoorRise}
        end
    end
    table.sort(out,function(p,q) return p[1]<q[1] end)
    return out
end

-- The tunnel behind the cut: a floor carrying the rubble or threshold
-- rows, stepped reveals coloured from the rim, and a dark back face.
-- f is the face plane and t the rear of the lid.
function O.draw(m,g,op,f,t)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local z0=op.z
    -- Deep enough for the whole threshold and at least the wall itself.
    local rows=math.max(op.floor,math.ceil((f-t)*depth*16-1e-6))
    local D=rows/16/depth
    local back=f-D
    local old=m.kind
    m.kind=Mesh.wallArt
    local function y(j) return (32-j)/16/rise end
    -- Reveals. A left jamb faces +X, a right jamb -X. Each source row
    -- keeps its own step and the rim pixel just outside the hole.
    for j=op.top,31 do
        local s=op.rows[j]
        local yt,yb=y(j),y(j+1)
        local a,b=s[1]/16,s[2]/16
        local v=z0+j/16
        m:quad({a,yt,f},{a,yt,back},{a,yb,back},{a,yb,f},(s[1]-1)/16,v,1/16,1/16,1)
        m:quad({b,yt,back},{b,yt,f},{b,yb,f},{b,yb,back},s[2]/16,v,1/16,1/16,1)
        -- A ledge where the hole narrows towards its foot.
        local below=op.rows[j+1]
        if below then
            local yl=yb
            if below[1]>s[1] then
                local p,q=s[1]/16,below[1]/16
                m:quad({p,yl,back},{q,yl,back},{q,yl,f},{p,yl,f},p,z0+(j+1)/16,q-p,1/16,1)
            end
            if below[2]<s[2] then
                local p,q=below[2]/16,s[2]/16
                m:quad({p,yl,back},{q,yl,back},{q,yl,f},{p,yl,f},p,z0+(j+1)/16,q-p,1/16,1)
            end
        end
    end
    -- The back face uses one texel of the dark ink. Its visible part is
    -- the solid interior above the floor rows at the reference pitch.
    local cu,cv
    for j=op.top,op.bottom do
        local s=op.rows[j]
        for px=s[1],s[2]-1 do
            if ink(g,px,z0*16+j)==op.ink and ink(g,px+1,z0*16+j)==op.ink then
                cu,cv=px,z0*16+j
                break
            end
        end
        if cu then break end
    end
    local a,b=op.l/16,op.r/16
    local h=y(op.top)
    local s=op.rows[31]
    local l,r=s[1]/16,s[2]/16
    -- Sunlight through the aperture would print a bright patch on the
    -- back that the painted interior never has. Shade the dark surfaces
    -- as downward faces, which take the fill light only, and lift the ink
    -- so it reads like the painted interior beside the lit face.
    local function interior(p,q,c,d)
        m:quad(p,q,c,d,cu/16,cv/16,1/16,1/16,O.backLight)
        for i=#m.vertices-3,#m.vertices do
            local v=m.vertices[i]
            v[6],v[7],v[8]=0,-1,0
        end
    end
    interior({a,h,back},{b,h,back},{b,0,back},{a,0,back})
    -- Floor rows still inside the dark ink belong to the interior too,
    -- nudged above the floor already drawn under the wall.
    local edge=f-op.floor/16/depth
    if edge>back+1e-6 then
        interior({l,.003,back},{r,.003,back},{r,.003,edge},{l,.003,edge})
    end
    m.kind=old
    -- The threshold rows lie on the floor at the reference pitch.
    m:quad({l,.003,edge},{r,.003,edge},{r,.003,f},{l,.003,f},l,z0+2-op.floor/16,r-l,op.floor/16,O.floorLight,nil,5)
    return D
end
return O
