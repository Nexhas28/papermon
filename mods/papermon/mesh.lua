-- All world coordinates are measured in map cells. Up is Y, south is +Z.
-- Projected length of one unit of floor depth in each camera.
-- Papermon measures tilt from overhead. The forward and vertical
-- axes below are the coefficients of that rotation before projection.
local tilt=math.rad(90-48.68)
local depth=math.cos(tilt)
local Mesh={cellPixels=16,indoorDepth=depth,outdoorDepth=depth,caveDepth=depth}
Mesh.indoorRise=math.sin(tilt)
Mesh.caveRise=Mesh.indoorRise
Mesh.officePair="building__rom_082d4ecc"
function Mesh.viewDepth(grid)
    return grid and grid.officeDepth or depth
end
-- A battle view turns about its centre (cam.turn: sin, 1-cos). The box a
-- world box fills in that turned view, both relative to the view's centre,
-- for the filters written for the untilted axes.
function Mesh.turnBox(cam,left,right,far,near)
    local turn=cam.turn
    if not turn then return left,right,far,near end
    local s,c=turn[1],1-turn[2]
    local x,z=(left+right)*.5,(far+near)*.5
    local hx,hz=(right-left)*.5,(near-far)*.5
    local as,ac=math.abs(s),math.abs(c)
    local tx,tz,ax,az=c*x-s*z,s*x+c*z,ac*hx+as*hz,as*hx+ac*hz
    return tx-ax,tx+ax,tz-az,tz+az
end
-- How far along the world axes a turned view's box of these half sizes reaches.
function Mesh.turnReach(cam,rx,rz)
    local turn=cam.turn
    if not turn then return rx,rz end
    local as,ac=math.abs(turn[1]),math.abs(1-turn[2])
    return ac*rx+as*rz,as*rx+ac*rz
end
-- Both finishes use the same vertical projection in light.glsl.
Mesh.wallArt,Mesh.wallSolid=27,-3
Mesh.glass=-4
-- Textured props standing on the floor, contained within one cell.
-- The field lens keeps their front centred above that cell.
Mesh.uprightArt=29
Mesh.__index = Mesh
local format = {
    {"VertexPosition","float",3}, {"VertexTexCoord","float",2},
    {"Surface","float",4}, {"Pigment","float",3}, {"SampleRect","float",4}
}
local sqrt, floor, min, max, abs = math.sqrt, math.floor, math.min, math.max, math.abs
local EPS = 1e-5
local function quant(v) return floor(v * 2048 + .5) end
function Mesh.new(texture, x, z, unit)
    local w,h = texture:getDimensions()
    return setmetatable({texture=texture, ox=x or 0, oz=z or 0,
        su=(unit or 16)/w, sv=(unit or 16)/h, vertices={}, indices={}, kind=0},Mesh)
end

-- Contact projections keep references to a few triangles after upload.
-- Record disjoint spans while appending them, before elevation and fitting.
function Mesh:pin(first)
    local spans=self.pinned or {}
    self.pinned=spans
    local n=#spans
    spans[n+1],spans[n+2]=first,#self.vertices
end

-- Once the buffer is live, the rest of the CPU rows can be reused
-- immediately. Fill holes with rows released by the previous patch.
function Mesh:recycle(previous)
    local rows,spans=self.vertices,self.pinned
    if not spans then return rows end
    local held={}
    for i=1,#spans,2 do
        for j=spans[i],spans[i+1] do
            local n=#held+1
            held[n],rows[j]=rows[j],previous and previous[n]
        end
    end
    return rows,held
end

local function vertexCoords(self,i,x,y,z,s,t,nx,ny,nz,k,r,g,b,l0,t0,r0,b0)
    local v=self.recycled and self.recycled[i]
    if v then
        v[1],v[2],v[3],v[4],v[5]=x,y,z,s,t
        v[6],v[7],v[8],v[9]=nx,ny,nz,k
        v[10],v[11],v[12]=r,g,b
        v[13],v[14],v[15],v[16]=l0,t0,r0,b0
    else
        v={x,y,z,s,t,nx,ny,nz,k,r,g,b,l0,t0,r0,b0}
    end
    self.vertices[i]=v
end
local function vertex(self,i,p,s,t,nx,ny,nz,k,r,g,b,l0,t0,r0,b0)
    return vertexCoords(self,i,p[1],p[2],p[3],s,t,nx,ny,nz,k,r,g,b,l0,t0,r0,b0)
end
-- Join two closed rings of {position,u,v} samples. Share vertices
-- around each ring for smooth lighting, splitting them at tier edges.
function Mesh:artBand(a,b,light,region)
    local n,first,idx=#a,#self.vertices,self.indices
    assert(n>=3 and n==#b,"art band needs matching closed rings")
    local left,top=(region[1]-self.ox)*self.su,(region[2]-self.oz)*self.sv
    local right,bottom=(region[3]-self.ox)*self.su,(region[4]-self.oz)*self.sv
    for i=1,n do
        local prev,j=(i-2)%n+1,i%n+1
        local p,q=a[i][1],b[i][1]
        local x,y,z=q[1]-p[1],q[2]-p[2],q[3]-p[3]
        for side=0,1 do
            local ring=side==0 and a or b
            local l,r=ring[prev][1],ring[j][1]
            local dx,dy,dz=r[1]-l[1],r[2]-l[2],r[3]-l[3]
            local nx,ny,nz=y*dz-z*dy,z*dx-x*dz,x*dy-y*dx
            local len=sqrt(nx*nx+ny*ny+nz*nz)
            assert(len>1e-8,"degenerate art band")
            local v=ring[i]
            vertex(self,first+i+side*n,v[1],(v[2]-self.ox)*self.su,(v[3]-self.oz)*self.sv,
                nx/len,ny/len,nz/len,self.kind,light,light,light,left,top,right,bottom)
        end
        local k,u,v=#idx,first+i,first+j
        idx[k+1],idx[k+2],idx[k+3],idx[k+4],idx[k+5],idx[k+6]=u,v,u+n,v,v+n,u+n
    end
end

local function emitQuad(self,ax,ay,az,bx,by,bz,cx,cy,cz,dx,dy,dz,u,v,w,h,nx,ny,nz,k,r,g,bv)
    local verts,idx = self.vertices,self.indices
    local i,j = #verts,#idx
    local s,t = (u-self.ox)*self.su,(v-self.oz)*self.sv
    local ss,tt = s+w*self.su,t+h*self.sv
    local l0,t0,r0,b0=min(s,ss),min(t,tt),max(s,ss),max(t,tt)
    vertexCoords(self,i+1,ax,ay,az,s,t,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    vertexCoords(self,i+2,bx,by,bz,ss,t,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    vertexCoords(self,i+3,cx,cy,cz,ss,tt,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    vertexCoords(self,i+4,dx,dy,dz,s,tt,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    idx[j+1],idx[j+2],idx[j+3],idx[j+4],idx[j+5],idx[j+6]=i+1,i+2,i+3,i+1,i+3,i+4
end
local function faceCoords(self,ax,ay,az,bx,by,bz,cx,cy,cz,dx,dy,dz,u,v,w,h,l,color,kind)
    local ex,ey,ez = bx-ax,by-ay,bz-az
    local fx,fy,fz = dx-ax,dy-ay,dz-az
    local nx,ny,nz = fy*ez-fz*ey,fz*ex-fx*ez,fx*ey-fy*ex
    local len = sqrt(nx*nx+ny*ny+nz*nz)
    if len<.00001 then nx,ny,nz,len=0,1,0,1 end
    nx,ny,nz = nx/len,ny/len,nz/len
    local l1 = l or 1
    local r,g,bv = l1,l1,l1
    if color then
        r,g,bv = floor(color/65536)%256*l1/255, floor(color/256)%256*l1/255, color%256*l1/255
    end
    local k=kind or self.kind
    local model=self.recording
    if model then
        model[#model+1]={emitQuad,ax,ay,az,bx,by,bz,cx,cy,cz,dx,dy,dz,u,v,w,h,nx,ny,nz,k,r,g,bv}
    end
    emitQuad(self,ax,ay,az,bx,by,bz,cx,cy,cz,dx,dy,dz,u,v,w,h,nx,ny,nz,k,r,g,bv)
end
local function face(self,a,b,c,d,u,v,w,h,l,color,kind)
    return faceCoords(self,a[1],a[2],a[3],b[1],b[2],b[3],c[1],c[2],c[3],d[1],d[2],d[3],u,v,w,h,l,color,kind)
end
Mesh.quad=face

-- Live sprites use nearest sampling with an atlas gutter. Reuse their
-- sample rectangle for the atlas pitch, foot plane and empty bottom rows.
function Mesh:actorQuad(x,y,z,u,v,w,h,sx,sy,kind,gap,support)
    local l,r=x-w*sx/2,x+w*sx/2
    local top=y+h*sy
    faceCoords(self,l,top,z,r,top,z,r,y,z,l,y,z,u,v,w,h,1,nil,kind)
    for i=#self.vertices-3,#self.vertices do
        local p=self.vertices[i]
        -- Upright quads always face +Z. Carry the walking plane separately
        -- from the moving feet so jumps still rise above their reflection.
        p[6]=max(0,support or 0)
        p[13],p[14],p[15],p[16]=-self.su,self.sv,y,gap*sy
    end
end

local function emitTriangle(self,ax,ay,az,bx,by,bz,cx,cy,cz,au,av,bu,bTexV,cu,cv,nx,ny,nz,k,r,g,bv,region)
    local vs,is=self.vertices,self.indices
    local i,j=#vs,#is
    local l0,t0=(min(au,bu,cu)-self.ox)*self.su,(min(av,bTexV,cv)-self.oz)*self.sv
    local r0,b0=(max(au,bu,cu)-self.ox)*self.su,(max(av,bTexV,cv)-self.oz)*self.sv
    -- Connected facets can share a texture region. Clamping each sliver
    -- independently shifts pixels at internal edges by up to half a texel.
    if region then
        l0,t0=(region[1]-self.ox)*self.su,(region[2]-self.oz)*self.sv
        r0,b0=(region[3]-self.ox)*self.su,(region[4]-self.oz)*self.sv
    end
    vertexCoords(self,i+1,ax,ay,az,(au-self.ox)*self.su,(av-self.oz)*self.sv,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    vertexCoords(self,i+2,bx,by,bz,(bu-self.ox)*self.su,(bTexV-self.oz)*self.sv,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    vertexCoords(self,i+3,cx,cy,cz,(cu-self.ox)*self.su,(cv-self.oz)*self.sv,nx,ny,nz,k,r,g,bv,l0,t0,r0,b0)
    is[j+1],is[j+2],is[j+3]=i+1,i+2,i+3
end
-- Use real triangles for mitres, corner tiles and pediments. A collapsed
-- second triangle would otherwise lose its normal and can leave a lit seam.
function Mesh:tri(a,b,c,au,av,bu,bTexV,cu,cv,l,rgb,kind,region)
    local ex,ey,ez=b[1]-a[1],b[2]-a[2],b[3]-a[3]
    local fx,fy,fz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
    local nx,ny,nz=fy*ez-fz*ey,fz*ex-fx*ez,fx*ey-fy*ex
    local len=sqrt(nx*nx+ny*ny+nz*nz)
    if len<.0000001 then return end
    nx,ny,nz=nx/len,ny/len,nz/len
    local r,g,bv=l or 1,l or 1,l or 1
    if rgb then
        r,g,bv=floor(rgb/65536)%256*r/255,floor(rgb/256)%256*g/255,rgb%256*bv/255
    end
    local k=kind or (rgb and -1 or self.kind)
    local model=self.recording
    if model then
        model[#model+1]={emitTriangle,a[1],a[2],a[3],b[1],b[2],b[3],c[1],c[2],c[3],au,av,bu,bTexV,cu,cv,nx,ny,nz,k,r,g,bv,region}
    end
    emitTriangle(self,a[1],a[2],a[3],b[1],b[2],b[3],c[1],c[2],c[3],au,av,bu,bTexV,cu,cv,nx,ny,nz,k,r,g,bv,region)
end
-- Closed surfaces use outward normals. Exclude their hidden back faces
-- from the main camera, while retaining two-sided flags, wall strips and
-- other open geometry. Negative material IDs have solid colour.
-- A single two-sided sheet. The field composites these faces after actors.
function Mesh:pane(a,b,c,rgb)
    self.hasGlass=true
    self:tri(a,b,c,0,0,0,0,0,0,nil,rgb,Mesh.glass)
end
function Mesh:triangle(a,b,c,rgb,light,closed)
    self:tri(a,b,c,0,0,0,0,0,0,light,rgb,closed and -2 or -1)
end
function Mesh:solid(a,b,c,d,rgb,light,closed)
    face(self,a,b,c,d,0,0,0,0,light,rgb,closed and -2 or -1)
end
local empty={}
function Mesh:box(lo,hi,rgb,l,skip)
    local queue=self.solids
    if queue then
        queue[#queue+1]={lo=lo,hi=hi,colour=rgb,light=l,skip=skip}
        return
    end
    skip=skip or empty
    local x,y,z=unpack(lo)
    local X,Y,Z=unpack(hi)
    if not skip[5] then faceCoords(self,x,Y,z,X,Y,z,X,Y,Z,x,Y,Z,0,0,0,0,l,rgb,-2) end
    if not skip[6] then faceCoords(self,x,Y,Z,X,Y,Z,X,y,Z,x,y,Z,0,0,0,0,l,rgb,-2) end
    if not skip[4] then faceCoords(self,X,Y,Z,X,Y,z,X,y,z,X,y,Z,0,0,0,0,l,rgb,-2) end
    if not skip[3] then faceCoords(self,X,Y,z,x,Y,z,x,y,z,X,y,z,0,0,0,0,l,rgb,-2) end
    if not skip[1] then faceCoords(self,x,Y,z,x,Y,Z,x,y,Z,x,y,z,0,0,0,0,l,rgb,-2) end
    if y>.001 and not skip[2] then faceCoords(self,x,y,Z,X,y,Z,X,y,z,x,y,z,0,0,0,0,l,rgb,-2) end
end
-- Retain pre-lit faces in world coordinates before UV projection, fitting
-- and upload recycle the destination rows. Boxes have to rejoin the new
-- patch's queue, with fresh seam flags and no links to the old queue.
function Mesh:recordBuilding(draw,b)
    local model={kind=self.kind,boxes={}}
    local first=#self.solids+1
    self.recording=model
    draw(self,b)
    self.recording=nil
    for i=first,#self.solids do
        local box=self.solids[i]
        model.boxes[#model.boxes+1]={box.lo,box.hi,box.colour,box.light,box.skip}
    end
    return model
end
function Mesh:replayBuilding(model)
    for _,facet in ipairs(model) do
        facet[1](self,unpack(facet,2))
    end
    for _,box in ipairs(model.boxes) do
        self:box(unpack(box,1,5))
    end
end

-- Remove both sides of an internal seam before generating triangles.
-- A closed cuboid has one outward face at each low (1..3) or high
-- (4..6) coordinate, except for omitted undersides at ground level.
-- Match only opposing faces with identical extents on the same plane.
-- A centre hash is just a bucket. Check the five coordinates exactly
-- so concentric trim, nested boxes and very thin layers all survive.
local function match(buckets,row,axis,u,v,upper)
    local side=axis+(upper and 3 or 0)
    local other=axis+(upper and 0 or 3)
    local a,b=row.lo,row.hi
    local pos=upper and b[axis] or a[axis]
    local key=quant(pos)*101+quant(a[u]+b[u])*7+quant(a[v]+b[v])*53
    local p=buckets[other][key]
    while p do
        if not p[other] and abs((upper and p.lo or p.hi)[axis]-pos)<EPS and
                abs(p.lo[u]-a[u])<EPS and abs(p.lo[v]-a[v])<EPS and
                abs(p.hi[u]-b[u])<EPS and abs(p.hi[v]-b[v])<EPS then
            row[side],p[other]=true,true
            return
        end
        p=p[other+6]
    end
    row[side+6]=buckets[side][key]
    buckets[side][key]=row
end
function Mesh:join(g)
    local queue=self.solids
    self.solids=nil
    if not queue or #queue==0 then return end
    local buckets={{},{},{},{},{},{}}
    for i,b in ipairs(queue) do
        if g and g.checkpoint and i%64==0 then g.checkpoint(g) end
        match(buckets,b,1,2,3,false)
        match(buckets,b,1,2,3,true)
        if b.lo[2]>.001 then match(buckets,b,2,3,1,false) end
        match(buckets,b,2,3,1,true)
        match(buckets,b,3,1,2,false)
        match(buckets,b,3,1,2,true)
    end
    for i,b in ipairs(queue) do
        if g and g.checkpoint and i%16==0 then g.checkpoint(g) end
        -- Merge textured face exclusions after matching internal seams.
        if b.skip then
            for side=1,6 do
                if b.skip[side] then b[side]=true end
            end
        end
        self:box(b.lo,b.hi,b.colour,b.light,b)
    end
end
-- Register a point where an upright meets a floor along a grid line.
-- Partial rectangles (a bank under a reef, for example) do this too.
-- Use the same coordinates on both sides, even if the two parts belong
-- to different texture sheets or are built in the opposite order.
local function addCut(self,name,line,p)
    local axis=self[name]
    if not axis then axis={}; self[name]=axis end
    local q=quant(line)
    local points=axis[q]
    if not points then axis[q]={p}; return end
    for i=1,#points do
        if abs(p-points[i])<EPS then return end
        if p<points[i] then table.insert(points,i,p);return end
    end
    points[#points+1]=p
end
function Mesh:joint(x,z)
    local rx,rz=floor(x+.5),floor(z+.5)
    if abs(x-rx)<EPS then
        if abs(z-rz)>=EPS then addCut(self,"northSouth",rx,z) end
    elseif abs(z-rz)<EPS then addCut(self,"eastWest",rz,x) end
end
-- A pixel cut can end inside a cell, away from either grid line.
-- Such a junction needs a split on the adjoining strip as well.
function Mesh:cut(x,z)
    if x~=floor(x) then addCut(self,"eastWest",z,x) end
    if z~=floor(z) then addCut(self,"northSouth",x,z) end
end
-- Replace only the rectangles touched by a split. The new perimeter
-- vertices keep the original UV interpolation, normal and clamp box.
-- Doing this before elevation also makes graded landings meet each step.
function Mesh:align(g)
    local rows,cols=self.eastWest,self.northSouth
    local batch=self.ground
    self.eastWest,self.northSouth,self.ground=nil,nil,nil
    if not (batch and (rows or cols)) then return end
    local V,I=self.vertices,self.indices
    local function between(a,b,t)
        local n=#V+1
        local p=self.recycled and self.recycled[n] or {}
        for i=1,16 do p[i]=a[i]+t*(b[i]-a[i]) end
        V[n]=p
        return n
    end
    local edge={}
    for n,at in ipairs(batch) do
        if g.checkpoint and n%128==0 then g.checkpoint(g) end
        local start=I[at]
        local count=0
        for k=0,3 do
            local a,b=V[start+k],V[start+(k+1)%4]
            count=count+1
            edge[count]=start+k
            local j=k%2==0 and 1 or 3
            local cuts
            if j==1 then cuts=rows and rows[quant(a[3])] else cuts=cols and cols[quant(a[1])] end
            if cuts and abs(b[j]-a[j])>1e-6 then
                local step=k<2 and 1 or -1
                local first,last=k<2 and 1 or #cuts,k<2 and #cuts or 1
                for i=first,last,step do
                    local t=(cuts[i]-a[j])/(b[j]-a[j])
                    if t>.00001 and t<.99999 then
                        count=count+1
                        edge[count]=between(a,b,t)
                    end
                end
            end
        end
        if count>4 then
            local center=between(V[start],V[start+2],.5)
            for i=1,count do
                local j=i<=2 and at+(i-1)*3 or #I+1
                I[j],I[j+1],I[j+2]=center,edge[i],edge[i%count+1]
            end
        end
    end
end
-- When two uprights meet, a bevel or stair can end partway along
-- its neighbour's vertical edge. Rasterising a long edge opposite
-- two short ones can expose background even with identical endpoints.
-- Match their height lists in mesh space before uploading the patch.
local function addLevel(column,h)
    for i=1,#column do
        if abs(column[i]-h)<EPS then return end
        if h<column[i] then table.insert(column,i,h);return end
    end
    column[#column+1]=h
end
local function splitWall(self,V,I,at,levels)
    -- A non-degenerate triangle has at most one vertical edge.
    local first=at-(at-1)%3
    local second,third=first+at%3,first+(at+1)%3
    local left,right,apex=I[at],I[second],I[third]
    local a,b=V[left],V[right]
    local h,H=a[2],b[2]
    local forward=h<H
    local last
    for j=forward and 2 or #levels-1,forward and #levels-1 or 2,forward and 1 or -1 do
        local y=levels[j]
        if y>min(h,H)+.00001 and y<max(h,H)-.00001 and (not last or math.abs(y-last)>.00001) then
            local t=(y-h)/(H-h)
            local n=#V+1
            local p=self.recycled and self.recycled[n] or {}
            p[1],p[2],p[3]=a[1],y,a[3]
            for i=4,16 do p[i]=a[i]+t*(b[i]-a[i]) end
            V[n]=p
            I[second]=n
            second=#I+2
            I[second-1],I[second],I[second+1]=n,right,apex
            last=y
        end
    end
end
function Mesh:stitch(g)
    local V,I=self.vertices,self.indices
    local byX,edges={},{}
    local before=#V
    local function record(slot,a,b)
        local qx,qz=quant(a[1]),quant(a[3])
        local row=byX[qx]
        if not row then row={}; byX[qx]=row end
        local heights=row[qz]
        if not heights then
            heights={min(a[2],b[2]),max(a[2],b[2])}
            row[qz]=heights
        else
            addLevel(heights,a[2]);addLevel(heights,b[2])
        end
        edges[#edges+1]=slot
    end
    for i=1,#I,3 do
        if g and g.checkpoint and i%1536==1 then g.checkpoint(g) end
        local a,b,c=V[I[i]],V[I[i+1]],V[I[i+2]]
        -- Flat terrain triangles cannot contain a vertical seam.
        if a[2]~=b[2] or b[2]~=c[2] then
            if abs(a[1]-b[1])<EPS and abs(a[3]-b[3])<EPS and abs(a[2]-b[2])>EPS then record(i,a,b)
            elseif abs(b[1]-c[1])<EPS and abs(b[3]-c[3])<EPS and abs(b[2]-c[2])>EPS then record(i+1,b,c)
            elseif abs(a[1]-c[1])<EPS and abs(a[3]-c[3])<EPS and abs(a[2]-c[2])>EPS then record(i+2,c,a) end
        end
    end
    for j,at in ipairs(edges) do
        if g and g.checkpoint and j%256==0 then g.checkpoint(g) end
        local a=V[I[at]]
        local heights=byX[quant(a[1])][quant(a[3])]
        if #heights>2 then splitWall(self,V,I,at,heights) end
    end
    return #V-before
end
function Mesh:floor(x,z,w,d,y,u,v,l,kind)
    local g=self.lawnGrid
    if g and y==0 and w==1 and d==1 and x==floor(x) and z==floor(z) and (not kind or kind==5) then
        local c=g:at(x,z)
        if c and not c.basin and not c.landing and c.beh~=2 and not c.planted then
            local col=u and u-g.x1-1
            if not u or (u==x and v==z) then
                g:sward(x,z,c)
            elseif (v==g.z0 and col>=2 and col<=5) or (v==g.z0+1 and col==7)
                or (v==g.z0+3 and (col==0 or col==7))
                or (col>=0 and col<8 and g.lawnSlots and g.lawnSlots[(v-g.z0)*8+col]) then
                g:sward(x,z,c,true)
            end
        end
    end
    if self.ground and y==0 then
        self.ground[#self.ground+1]=#self.indices+1
        if w~=1 or d~=1 or x~=floor(x) or z~=floor(z) then
            self:joint(x,z)
            self:joint(x+w,z)
            self:joint(x+w,z+d)
            self:joint(x,z+d)
        end
    end
    -- A replacement material is a single swatch even when it covers a
    -- large plane. Do not extend its UVs into other slots in the atlas.
    -- Multi-tile patterns have explicit UV extents and use quad directly.
    local du,dv=u and min(1,w) or w,v and min(1,d) or d
    faceCoords(self,x,y,z,x+w,y,z,x+w,y,z+d,x,y,z+d,u or x,v or z,du,dv,l,nil,kind or 5)
end
-- Project the same stamp onto the actual ledge before drawing the flat
-- remainder. Depth testing keeps the two from darkening each other.
function Mesh:contactShadow(grid,x,z,width,support,lift,pose)
    -- Only the directional shadow follows an airborne sprite. Fade
    -- contact over the first six pose pixels, independent of terrain height.
    local contact=1-max(0,lift or 0)/6
    if contact<=0 then return end
    local a,b=width*.5425,width*.2945
    -- Enclose the skewed silhouette, including its far corners. The
    -- inverse mapping below works on both the floor and clipped ledges.
    local lean,run=.12/16,.45/16
    if pose then
        b=pose.h*run*.5
        a=pose.w/32+pose.h*lean*.5
        x,z=x+pose.h*lean*.5,z-b
    end
    local first=#self.vertices+1
    local dx,dz=grid.dx or 0,grid.dz or 0
    local left,right,far,near=x+dx-a,x+dx+a,z+dz-b,z+dz+b
    local function project(p)
        return {p[1]-dx,p[2]+.013,p[3]-dz}
    end
    for j=floor(z-b),floor(z+b) do for i=floor(x-a),floor(x+a) do
        local c=grid:at(i,j)
        local surface=c and c.ledgeSurface
        if surface and math.abs((c.plate or 0)-support)<.05 then
            for k=1,#surface,3 do
                local p,q,r=surface[k],surface[k+1],surface[k+2]
                if not grid.compact then
                    self:tri(project(p),project(q),project(r),0,0,0,0,0,0,contact,nil,7)
                elseif min(p[1],q[1],r[1])<right and max(p[1],q[1],r[1])>left
                    and min(p[3],q[3],r[3])<near and max(p[3],q[3],r[3])>far then
                    -- The compact decal uses only position, ellipse UV and
                    -- opacity. Keep the ramp geometry without rebuilding normals.
                    local n,offset=#self.vertices,#self.indices
                    for t=1,3 do
                        local v=surface[k+t-1]
                        self.vertices[n+t]={v[1]-dx,v[2]+.013,v[3]-dz,0,0,0,1,0,7,contact,contact,contact,0,0,0,0}
                        self.indices[offset+t]=n+t
                    end
                end
            end
        end
    end end
    local y=support+.013
    self:quad({x-a,y,z-b},{x+a,y,z-b},{x+a,y,z+b},{x-a,y,z+b},
        0,0,0,0,contact,nil,7)
    -- Signed ellipse coordinates continue across the triangle boundaries.
    for i=first,#self.vertices do
        local p=self.vertices[i]
        if pose then
            local row=(p[3]-z+b)/run
            local col=(p[1]-x+(row-pose.h*.5)*lean)*16+pose.w*.5
            p[4],p[5]=(pose.u+col)*self.su,(pose.v+row)*self.sv
            p[9]=30
            p[13],p[14]=pose.u*self.su,pose.v*self.sv
            p[15],p[16]=(pose.u+pose.w)*self.su,(pose.v+pose.h)*self.sv
        else
            p[4],p[5]=(p[1]-x)/a,(p[3]-z)/b
        end
    end
end

-- Measure a prototype just once, before the CPU copy is discarded.
function Mesh:bounds()
    local l,t,n,r,h,f=math.huge,math.huge,math.huge,-math.huge,-math.huge,-math.huge
    for _,v in ipairs(self.vertices) do
        l,t,n=math.min(l,v[1]),math.min(t,v[2]),math.min(n,v[3])
        r,h,f=math.max(r,v[1]),math.max(h,v[2]),math.max(f,v[3])
    end
    return {l,t,n,r,h,f}
end
-- Materials handled by flowing() in light.glsl. Currents (34-37)
-- and swimmer rings (18) use the ordinary water path.
local spray={[17]=true,[23]=true,[24]=true,[31]=true,[32]=true,[33]=true,[38]=true,[39]=true,[40]=true}
-- Flip the order of a list of triangles. Each keeps its own winding.
local function flip(t)
    local i,j=1,#t-2
    while i<j do
        t[i],t[i+1],t[i+2],t[j],t[j+1],t[j+2]=t[j],t[j+1],t[j+2],t[i],t[i+1],t[i+2]
        i,j=i+3,j-3
    end
end
-- Models and terrain are built from back to front. In reverse, and drawn
-- with LEQUAL, near surfaces hide far ones before they are lit. Of several
-- equally deep triangles the last one now wins, which is the one that LESS
-- kept in the original order.
function Mesh:reverse() flip(self.indices) end
-- These materials fill their triangles with opaque art. Models made of the
-- second set can use the same shader (instances.lua).
function Mesh.opaque(kind) return kind==5 or kind<0 and kind~=Mesh.glass or kind==10 or kind==14 end
function Mesh.opaqueModel(kind) return kind<0 and kind~=Mesh.glass or kind==1 or kind==3 or kind==11 or kind==12 or kind==41 end
-- Floors and water, which light.glsl clips from shadows and reflections.
local flat={[2]=true,[5]=true,[19]=true,[20]=true,[25]=true}
for kind=31,40 do flat[kind]=true end
-- Split the terrain into chunks of one material group each. The compact
-- renderer keeps the original order. The others draw from near to far and
-- need the ranges of flowing water, which use a separate program.
function Mesh:partition(g,cellSize,compact)
    local V,I=self.vertices,self.indices
    local total=#I
    if total<3 then return end
    cellSize=cellSize or 8
    local buckets,order={},{}
    local hasSpray=false
    for i=1,total,3 do
        if g and g.checkpoint and i%1536==1 then g.checkpoint(g) end
        local i1,i2,i3=I[i],I[i+1],I[i+2]
        local a,b,c=V[i1],V[i2],V[i3]
        local cx=floor((a[1]+b[1]+c[1])/(3*cellSize))
        local cz=floor((a[3]+b[3]+c[3])/(3*cellSize))
        -- Keep opaque materials contiguous. They hide whatever is behind
        -- them before it is lit, and need no alpha test.
        local kind=a[9]
        local pass=Mesh.opaque(kind)
        if kind==Mesh.glass then pass="glass" end
        -- Order: water, everything else with holes, solid floors, solid
        -- walls, glass. The last of several equal depths wins, so a bank
        -- still covers the waterline and a wall its floor. The sun and the
        -- mirror skip floors and water. Compact has one group per program.
        local level=not compact and flat[kind]
        local group=pass=="glass" and 2 or compact and (pass and -1 or 0) or (pass and 0 or -2)+(level and 0 or 1)
        local band=cz+65536*group
        local row=buckets[band]
        if not row then row={}; buckets[band]=row end
        local chunk=row[cx]
        if not chunk then
            chunk={
                minX=min(a[1],b[1],c[1]),maxX=max(a[1],b[1],c[1]),
                minZ=min(a[3],b[3],c[3]),maxZ=max(a[3],b[3],c[3]),
                minY=min(a[2],b[2],c[2]),maxY=max(a[2],b[2],c[2]),
                sortKey=band*65536+cx,band=band,pass=pass,flat=level,
                tris={}
            }
            row[cx]=chunk
            order[#order+1]=chunk
        else
            chunk.minX=min(chunk.minX,a[1],b[1],c[1])
            chunk.maxX=max(chunk.maxX,a[1],b[1],c[1])
            chunk.minY=min(chunk.minY,a[2],b[2],c[2])
            chunk.maxY=max(chunk.maxY,a[2],b[2],c[2])
            chunk.minZ=min(chunk.minZ,a[3],b[3],c[3])
            chunk.maxZ=max(chunk.maxZ,a[3],b[3],c[3])
        end
        local t=chunk.tris
        local m=#t
        if spray[kind] then
            hasSpray=true
            if not compact then
                -- Keep the original depth order. A whole fountain, including
                -- its interleaved stonework, costs at most two extra switches.
                chunk.sprayFirst=chunk.sprayFirst or m+1
                chunk.sprayLast=m+3
            end
        end
        t[m+1],t[m+2],t[m+3]=i1,i2,i3
    end
    if g and g.checkpoint then g.checkpoint(g) end
    if g then g.hasSpray=hasSpray end
    table.sort(order,function(u,v) return u.sortKey<v.sortKey end)
    if not compact then
        -- The bands run away from the camera. Start with the closest one so
        -- hidden terrain fails the depth test instead of being lit first.
        -- Glass sorts last and still blends in its original order.
        local rest=#order
        while rest>0 and order[rest].pass=="glass" do rest=rest-1 end
        for k=1,rest do
            local chunk=order[k]
            local t=chunk.tris
            flip(t)
            if chunk.sprayFirst then
                chunk.sprayFirst,chunk.sprayLast=#t-chunk.sprayLast+1,#t-chunk.sprayFirst+1
            end
        end
        local first=1
        while first<=rest do
            local group,last=order[first],first
            while last<rest and order[last+1].pass==group.pass and order[last+1].flat==group.flat do last=last+1 end
            local i,j=first,last
            while i<j do
                order[i],order[j]=order[j],order[i]
                i,j=i+1,j-1
            end
            first=last+1
        end
    end
    local list,bands={},{}
    local cursor,lastMark=0,0
    for _,chunk in ipairs(order) do
        -- A row can include tall or overhanging geometry. Bound its actual
        -- triangles so the camera can reject the entire row conservatively.
        local row=bands[#bands]
        if not row or row.band~=chunk.band then
            row={band=chunk.band,first=#list+1,minX=chunk.minX,maxX=chunk.maxX,
                minZ=chunk.minZ,maxZ=chunk.maxZ,minY=chunk.minY,maxY=chunk.maxY}
            bands[#bands+1]=row
        else
            row.minX,row.maxX=min(row.minX,chunk.minX),max(row.maxX,chunk.maxX)
            row.minZ,row.maxZ=min(row.minZ,chunk.minZ),max(row.maxZ,chunk.maxZ)
            row.minY,row.maxY=min(row.minY,chunk.minY),max(row.maxY,chunk.maxY)
        end
        row.last=#list+1
        local t=chunk.tris
        local count=#t
        local first=cursor+1
        for k=1,count do
            cursor=cursor+1
            I[cursor]=t[k]
        end
        if g and g.checkpoint and cursor-lastMark>=4096 then
            lastMark=cursor
            g.checkpoint(g)
        end
        list[#list+1]={
            minX=chunk.minX,maxX=chunk.maxX,
            minZ=chunk.minZ,maxZ=chunk.maxZ,minY=chunk.minY,maxY=chunk.maxY,
            first=first,count=count,pass=chunk.pass,flat=chunk.flat,
            sprayFirst=chunk.sprayFirst,sprayLast=chunk.sprayLast
        }
    end
    if g then g.chunks={list=list,total=total,bands=bands,hasGlass=self.hasGlass} end
    return list
end

local function appendRange(list,first,count,flowing)
    if count==0 then return end
    local n=#list
    if n>0 and list[n-1]+list[n]==first and (list.spray and list.spray[n-1])==flowing then
        list[n]=list[n]+count
    else
        list[n+1],list[n+2]=first,count
        if flowing then
            list.spray=list.spray or {}
            list.spray[n+1]=true
        end
    end
end

-- A cell of slack lets both field passes reuse the same runs through a
-- full step. The light camera still traverses the original chunk bounds.
function Mesh.cull(g,x,z,cam,width,height)
    if not g.chunks then return end
    local s,c,inv=cam[1],cam[2],cam[4]
    local turn=cam.turn
    local ts,tc=turn and turn[1] or 0,turn and turn[2] or 0
    local last=g.chunks.view
    if last and abs(x-last.x)<1 and abs(z-last.z)<1 and width==last.w and height==last.h
        and inv==last.inv and cam.lift==last.lift and cam.originY==last.origin
        and s==last.s and c==last.c and ts==last.ts and tc==last.tc then return end
    local ranges={[true]={},[false]={},glass={},x=x,z=z,w=width,h=height,inv=inv,lift=cam.lift,
        s=s,c=c,origin=cam.originY,ts=ts,tc=tc}
    g.chunks.view=ranges
    local top,bottom=height*cam.originY,height*(1-cam.originY)
    local function visible(chunk)
        local left,right,far,near=chunk.minX-x,chunk.maxX-x,chunk.minZ-z-1,chunk.maxZ-z+1
        if turn then left,right,far,near=Mesh.turnBox(cam,left,right,far,near) end
        local low,high=chunk.minY-cam.lift,chunk.maxY-cam.lift
        local k=max(.25,1-inv*(far*c+low*s))
        local half=width*.5*k+1.5
        return left<=half and right>=-half
            and near*s-low*c>=-top*k-.5 and far*s-high*c<=bottom*k+.5
    end
    local chunks=g.chunks.list
    for _,row in ipairs(g.chunks.bands) do
        if visible(row) then
            for i=row.first,row.last do
                local chunk=chunks[i]
                if visible(chunk) then
                    local list=ranges[chunk.pass]
                    if chunk.sprayFirst then
                        local start,stop=chunk.sprayFirst-1,chunk.sprayLast
                        appendRange(list,chunk.first,start)
                        appendRange(list,chunk.first+start,stop-start,true)
                        appendRange(list,chunk.first+stop,chunk.count-stop)
                    else
                        appendRange(list,chunk.first,chunk.count)
                    end
                end
            end
        end
    end
end

-- A crop ignores the runs above, which only fit the main view. Set it to
-- "casters" to leave out the floors and water.
function Mesh.drawBounds(mesh,g,minX,maxX,minZ,maxZ,pass,crop,plain)
    local chunks=g and g.chunks
    if not chunks then
        if not pass then love.graphics.draw(mesh) end
        return
    end
    local list=chunks.list
    local runStart,runCount=nil,0
    local G=love.graphics
    if pass~=nil and not crop and chunks.view then
        local ranges=chunks.view[pass]
        local full=plain and G.getShader()
        local current=full
        for i=1,#ranges,2 do
            if plain then
                local shader=ranges.spray and ranges.spray[i] and full or plain
                if current~=shader then G.setShader(shader) current=shader end
            end
            mesh:setDrawRange(ranges[i],ranges[i+1])
            G.draw(mesh)
        end
        if current~=full then G.setShader(full) end
        mesh:setDrawRange(1,chunks.total)
        return
    end
    for i=1,#list do
        local c=list[i]
        if (pass==nil and c.pass~="glass" or c.pass==pass) and not (c.flat and crop=="casters")
            and c.maxX>=minX and c.minX<=maxX and c.maxZ>=minZ and c.minZ<=maxZ then
            if runStart and c.first==runStart+runCount then
                runCount=runCount+c.count
            else
                if runStart then
                    mesh:setDrawRange(runStart,runCount)
                    G.draw(mesh)
                end
                runStart,runCount=c.first,c.count
            end
        elseif runStart then
            mesh:setDrawRange(runStart,runCount)
            G.draw(mesh)
            runStart,runCount=nil,0
        end
    end
    if runStart then
        mesh:setDrawRange(runStart,runCount)
        G.draw(mesh)
    end
    mesh:setDrawRange(1,chunks.total)
end

local quadMaps=setmetatable({},{__mode="k"})
local function writeMesh(self,draw,grid,stream)
    if grid then
        -- The inactive terrain buffer can take several frames to fill.
        -- Reuse one array of row references, including for the short tail.
        local rows={}
        for first=1,#self.vertices,1024 do
            local count=min(1024,#self.vertices-first+1)
            for i=1,count do rows[i]=self.vertices[first+i-1] end
            for i=count+1,#rows do rows[i]=nil end
            draw:setVertices(rows,first)
            grid.checkpoint(grid)
        end
    else
        draw:setVertices(self.vertices)
    end
    -- Actor streams append independent triangles or quads. Only an all-quad
    -- stream can reuse the previous index prefix (six indices per four vertices).
    local quads=stream and #self.indices*2==#self.vertices*3
    if not quads or (quadMaps[draw] or 0)<#self.indices then
        if grid then grid.checkpoint(grid) end
        draw:setVertexMap(self.indices)
        if stream then quadMaps[draw]=quads and #self.indices or nil end
    end
    draw:setDrawRange(1,#self.indices)
    if grid then grid.checkpoint(grid,true) end
    draw:setTexture(self.texture)
    return draw
end

function Mesh:upload(previous,grid,stream)
    local count=#self.vertices
    if count==0 then return end
    if previous and previous:getVertexCount()>=count then
        return writeMesh(self,previous,grid,stream)
    end
    local usage=stream and "stream" or (previous or grid) and "dynamic" or "static"
    -- Leave room for another actor without growing both buffers every frame.
    if stream then count=max(32,math.ceil(count*1.25)) end
    local draw=love.graphics.newMesh(format,count,"triangles",usage)
    if grid then
        -- A suspended upload can be cancelled at any checkpoint. The grid
        -- owns the replacement until scenery commits the entire patch.
        grid.pendingMesh=draw
        return writeMesh(self,draw,grid,stream)
    end
    local ok,err=pcall(writeMesh,self,draw,nil,stream)
    if not ok then draw:release();error(err,0) end
    if previous then previous:release() end
    return draw
end

return Mesh
