-- Mesh construction in the coordinate system of the original artwork.
-- All lengths are source pixels. The two origins can differ, for example
-- when a screen is mounted above the flat strip it occupied on the map.
local _,module=...
local P={}
P.__index=P

-- The painted foot of a wall fixture often extends onto walkable
-- floor. Keep the whole model on the last solid row in that case.
function P.wallRow(g,x,z,width)
    for i=x,x+width-1 do
        local c=g:at(i,z+1)
        if c and c.coll==0 then
            for j=x,x+width-1 do
                local head=g:at(j,z-1)
                if head then head.fixtureRow=z end
            end
            return z
        end
    end
    return z+1
end

function P.at(m,g,x,z,u,v,height)
    return setmetatable({m=m,g=g,x=x,z=z,u=u or x,v=v or z,height=height or 0},P)
end
-- World-sized props are measured around a fixed point in their
-- footprint. Convert their local depth to the layout's row units once,
-- leaving the grid, atlas origin and support cells unchanged.
function P:localDepth(centre,unit)
    if unit~=1 then
        self.depthUnit=unit
        self.depthOffset=centre*(1-unit)
    end
    return self
end
function P:pt(x,y,z)
    if self.depthUnit then z=self.depthOffset+z*self.depthUnit end
    return {self.x+x/16,self.height+y/16,self.z+z/16}
end
local Geometry
-- Bind a reusable pixel-space shape to this placement and its art origin.
function P:shape(shape,paint,pose)
    Geometry=Geometry or module("geometry")
    return Geometry.emit(self,shape,paint,pose)
end
function P:box(x,y,z,X,Y,Z,c,l)
    if X<=x or Y<=y or Z<=z then return end
    self.m:box(self:pt(x,y,z),self:pt(X,Y,Z),c,l)
end
function P:plane(a,b,c,d,tx,ty,tw,th,l,kind)
    self.m:quad(a,b,c,d,self.u+tx/16,self.v+ty/16,tw/16,th/16,l,nil,kind)
end
function P:front(x,X,y,Y,z,u,v,w,h,l,kind)
    self:plane(self:pt(x,Y,z),self:pt(X,Y,z),self:pt(X,y,z),self:pt(x,y,z),u,v,w,h,l or 1.10,kind)
end
function P:top(x,X,z,Z,y,u,v,w,h,l,kind)
    self:plane(self:pt(x,y,z),self:pt(X,y,z),self:pt(X,y,Z),self:pt(x,y,Z),u,v,w,h,l,kind)
end

-- Lean a statue cutout back from its feet on the stone cap. Each
-- painted strip shares one plane at exactly one projected pixel per
-- source row. Unmasked rows span the full width between cutouts.
function P:statueFigure(art,rows,y,z)
    local Mesh=module("mesh")
    local lean=.3
    local step=(1-lean*Mesh.indoorDepth)/Mesh.indoorRise
    local function point(x,row)
        return self:pt(x,y+(rows-row)*step,z-(rows-row)*lean)
    end
    local function strip(t,b,l,r)
        self:plane(point(l,t),point(r,t),point(r,b),point(l,b),art[1]+l,art[2]+t,r-l,b-t,1.14,0)
    end
    local first=0
    for _,cut in ipairs(art[5]) do
        if cut[1]>=rows then break end
        if first<cut[1] then strip(first,cut[1],0,art[3]) end
        local b=math.min(cut[2],rows)
        strip(cut[1],b,cut[3],cut[4])
        first=math.max(first,b)
    end
    if first<rows then strip(first,rows,0,art[3]) end
end

-- Leave open floor between the four feet. The grey between their
-- outlines in the source art belongs to the shadow cast on the floor.
function P:feet(x,X,z,Z,w,h,body)
    for _,left in ipairs({x,X-w}) do
        self:box(left,0,z,left+w,h,z+w,body)
        self:box(left,0,Z-w,left+w,h,Z,body)
    end
end

-- A shelf's final source row consists of individual post ends. Give
-- each its own front, with a matching support under the back of the case.
local noFront={[6]=true}
function P:caseFeet(art,z,Z,h,body)
    local x,y,_,rows,mask=unpack(art)
    for _,span in ipairs(mask) do
        if span[2]==rows then
            local l,r=x+span[3],x+span[4]
            local d=math.min(r-l,(Z-z)*.5)
            self:box(l,0,z,r,h,z+d,body)
            self.m:box(self:pt(l,0,Z-d),self:pt(r,h,Z),body,nil,noFront)
            self:front(l,r,0,h,Z,l,y+rows-1,r-l,1,1.12,21)
        end
    end
end

-- A single source rectangle wraps an opaque case. Use the same edge
-- for both planes and give each source row to exactly one of them.
-- Source rows are relative to the art origin, with an exclusive end.
function P:foldedBox(x,z,w,d,h,u,first,fold,stop,body,inset,base)
    local X,Z=x+w,z+d
    base=base or 0
    if inset then
        -- Omit the floor pixels beside the first row of the painted rim.
        local nextZ=z+d/(fold-first)
        self:top(x+inset,X-inset,z,nextZ,h,u+inset,first,w-2*inset,1,1.02,21)
        for _,i in ipairs({x,X-inset}) do
            self.m:solid(self:pt(i,h,z),self:pt(i+inset,h,z),self:pt(i+inset,h,nextZ),self:pt(i,h,nextZ),body,nil,true)
        end
        self:top(x,X,nextZ,Z,h,u,first+1,w,fold-first-1,1.02,21)
    else
        self:top(x,X,z,Z,h,u,first,w,fold-first,1.02,21)
    end
    self:front(x,X,base,h,Z,u,fold,w,stop-fold,1.12,21)
    local a,b,c,d1=self:pt(x,h,z),self:pt(X,h,z),self:pt(X,h,Z),self:pt(x,h,Z)
    local l,r,f,t=self:pt(x,base,z),self:pt(X,base,z),self:pt(X,base,Z),self:pt(x,base,Z)
    self.m:solid(a,d1,t,l,body,nil,true)
    self.m:solid(c,b,r,f,body,nil,true)
    self.m:solid(b,a,l,r,body,nil,true)
    self.m:solid(t,f,r,l,body,nil,true)
end
function P:light(x,z,rx,rz,r,g,b)
    if self.depthUnit then z,rz=self.depthOffset+z*self.depthUnit,rz*self.depthUnit end
    self.g:glow(self.x+x/16,self.z+z/16,rx/16,rz/16,r,g,b)
end
function P:foot(x,z,rx,rz,a)
    if self.depthUnit then z,rz=self.depthOffset+z*self.depthUnit,rz*self.depthUnit end
    self.g:contact(self.x+x/16,self.z+z/16,rx/16,rz/16,a,self.height)
end

-- Publish the support of a raised surface in source pixels. Event
-- objects keep their native cell, including the slot they leave when
-- picked up. A narrow surface can move them toward its centre in depth.
function P:support(w,d,y,offset)
    local g=self.g
    for j=0,d-1 do
        for i=0,w-1 do
            local k=g.key(self.x+i,self.z+j)
            g.propHeights[k]=self.height+y/16
            if offset then g.ledgeDepth[k]=offset/16 end
        end
    end
end

-- A walkable seat and a fixed NPC on it share one elevation. The
-- surface interpolator handles the approach, including a player walking
-- onto the seat, without changing the engine's collision grid.
function P:cushion(y)
    local x,z=self.x,self.z
    local c=self.g:at(x,z)
    if c then c.seat=true; self.g.seats=true end
    if c and (c.coll==0 or c.coll==0x2b) then self.g:stand(x,z,self.height+y/16)
    else self:support(1,1,y) end
end

-- Shared closed bevel used by the shop counters, cupboards, rail caps,
-- terminals and roof shells. The chamfer is built into the silhouette.
function P:case(x,y,z,X,Y,Z,corner,body,cap)
    local c=math.min(corner,(X-x)*.49,(Z-z)*.49)
    if c<.02 then return self:box(x,y,z,X,Y,Z,body) end
    local loop={{x+c,z},{X-c,z},{X,z+c},{X,Z-c},{X-c,Z},{x+c,Z},{x,Z-c},{x,z+c}}
    local centre=self:pt((x+X)/2,Y,(z+Z)/2)
    local base=self:pt((x+X)/2,y,(z+Z)/2)
    local l,h=self:pt(x,y,z+c),self:pt(x,Y,z+c)
    for _,q in ipairs(loop) do
        local low,high=self:pt(q[1],y,q[2]),self:pt(q[1],Y,q[2])
        self.m:solid(high,h,l,low,body,nil,true)
        self.m:triangle(centre,h,high,cap or body,nil,true)
        if y>0 then self.m:triangle(base,low,l,body,nil,true) end
        l,h=low,high
    end
end

-- Cylinder with flared sides, e.g. a flowerpot or a pedestal.
function P:lathe(x,z,r0,r1,y,h,body,cap,segments,skin)
    local count=segments or 8
    local o=self:pt(x,y+h,z)
    local base=y>0 and self:pt(x,y,z)
    local p,q=self:pt(x,y,z+r0),self:pt(x,y+h,z+r1)
    for i=1,count do
        local a=2*math.pi*i/count
        local s,c=math.sin(a),math.cos(a)
        local l,t=self:pt(x+s*r0,y,z+c*r0),self:pt(x+s*r1,y+h,z+c*r1)
        -- Project an original side elevation onto the cylindrical faces.
        -- The outline and each rib share the same radius and depth.
        if skin then
            local u,v,w,d,light=unpack(skin)
            local a0=2*math.pi*(i-1)/count
            local U=u+(.5+.5*math.sin(a0))*w
            local V=u+(.5+.5*s)*w
            self:plane(q,t,l,p,U,v,V-U,d,light,21)
        else self.m:solid(q,t,l,p,body,nil,true) end
        self.m:triangle(o,t,q,cap or body,nil,true)
        if base then self.m:triangle(base,p,l,body,nil,true) end
        p,q=l,t
    end
end

-- Oriented beam between two posts. Its side faces have the same
-- thickness around a bend as along a straight section.
function P:beam(x,z,X,Z,y,Y,width,body,cap)
    local dx,dz=X-x,Z-z
    local len=math.sqrt(dx*dx+dz*dz)
    if len<.01 then return end
    local a,b=-dz*.5*width/len,dx*.5*width/len
    local outline={{x-a,z-b},{X-a,Z-b},{X+a,Z+b},{x+a,z+b}}
    local low,high={},{}
    for i,v in ipairs(outline) do
        low[i]=self:pt(v[1],y,v[2])
        high[i]=self:pt(v[1],Y,v[2])
    end
    for i=1,4 do
        local j=i%4+1
        self.m:solid(high[j],high[i],low[i],low[j],body,nil,true)
    end
    self.m:solid(high[1],high[2],high[3],high[4],cap or body,nil,true)
    self.m:solid(low[4],low[3],low[2],low[1],body,nil,true)
end

-- Furniture and frames can publish attachment surfaces for live effects.
-- The placement stays relative to the object, independent of the camera.
function P:anchor(tag,x0,y0,z0,x1,y1,z1)
    self.g.anchors=self.g.anchors or {}
    self.g.anchors[tag]={
        self:pt(x0,y1,z0),self:pt(x1,y1,z0),
        self:pt(x1,y0,z1),self:pt(x0,y0,z1)
    }
end
return P
