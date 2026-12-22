-- CPU shapes use source pixels and outward (b-a) x (c-a) winding.
-- Nothing here stores a map, atlas, GPU object or placement.
local D={}
function D.add(a,b) return {a[1]+b[1],a[2]+b[2],a[3]+b[3]} end
function D.sub(a,b) return {a[1]-b[1],a[2]-b[2],a[3]-b[3]} end
function D.mul(a,s) return {a[1]*s,a[2]*s,a[3]*s} end
function D.dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
function D.cross(a,b)
    return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]}
end
function D.length(a) return math.sqrt(D.dot(a,a)) end
function D.unit(a)
    local n=D.length(a)
    assert(n>1e-9,"duplicate samples, reversal or zero axis")
    return D.mul(a,1/n)
end
function D.count(n,minimum)
    assert(n>=minimum and n%1==0,"invalid sample count")
    return n
end

local Shape={}
Shape.__index=Shape
function D.new()
    return setmetatable({vertices={},indices={},groups={}},Shape)
end
function Shape:vertex(p,u,v)
    local id=#self.vertices+1
    self.vertices[id]={p[1],p[2],p[3],u or 0,v or 0}
    return id
end
function Shape:tri(a,b,c,group)
    local t=self.indices
    local i=#t
    t[i+1],t[i+2],t[i+3]=a,b,c
    self.groups[i/3+1]=group or "body"
end
function Shape:quad(a,b,c,d,group)
    self:tri(a,b,c,group)
    self:tri(a,c,d,group)
end
-- Consecutive rows follow increasing U. Keep a second UV at wrap seams.
function Shape:strip(a,b,group)
    for i=1,#a-1 do
        self:quad(a[i],a[i+1],b[i+1],b[i],group)
    end
end
function Shape:face(a,b,c,d,group)
    self:quad(self:vertex(a,0,0),self:vertex(b,1,0),self:vertex(c,1,1),self:vertex(d,0,1),group)
end
-- A planar convex cap with its own UV island. The perimeter excludes the seam copy.
function Shape:cap(ring,centre,xAxis,yAxis,width,height,reverse,group,u,v)
    local ids={}
    u,v=u or .5,v or .5
    local mid=self:vertex(centre,u,v)
    for i,p in ipairs(ring) do
        local d=D.sub(p,centre)
        ids[i]=self:vertex(p,u+D.dot(d,xAxis)/width,v-D.dot(d,yAxis)/height)
    end
    for i,a in ipairs(ids) do
        local b=ids[i%#ids+1]
        if reverse then self:tri(mid,b,a,group) else self:tri(mid,a,b,group) end
    end
end

function D.patch(nu,nv,sample,wrapU,wrapV)
    D.count(nu,wrapU and 3 or 1)
    D.count(nv,wrapV and 3 or 1)
    local s=D.new()
    local first,prev
    for j=0,nv do
        local row={}
        for i=0,nu do
            local p
            if wrapV and j==nv then p=s.vertices[first[i+1]]
            elseif wrapU and i==nu then p=s.vertices[row[1]]
            else p=sample(i/nu,j/nv,i,j) end
            row[i+1]=s:vertex(p,i/nu,j/nv)
        end
        if prev then s:strip(prev,row) else first=row end
        prev=row
    end
    return s
end

-- Cache each shared edge midpoint once per level. UV splits remain separate.
-- Project the final points once, so different valences receive identical deformation.
function D.subdivide(source,levels,deform)
    D.count(levels,0)
    local s=D.new()
    for _,v in ipairs(source.vertices) do s:vertex(v,v[4],v[5]) end
    local t=source.indices
    for i=1,#t,3 do
        s:tri(t[i],t[i+1],t[i+2],source.groups and source.groups[(i+2)/3])
    end
    for _=1,levels do
        local edges={}
        local ids,groups=s.indices,s.groups
        s.indices,s.groups={},{}
        local function midpoint(a,b)
            if a>b then a,b=b,a end
            local row=edges[a]
            if not row then row={}; edges[a]=row end
            if not row[b] then
                local x,y=s.vertices[a],s.vertices[b]
                row[b]=s:vertex(D.mul(D.add(x,y),.5),(x[4]+y[4])*.5,(x[5]+y[5])*.5)
            end
            return row[b]
        end
        for i=1,#ids,3 do
            local a,b,c=ids[i],ids[i+1],ids[i+2]
            local ab,bc,ca=midpoint(a,b),midpoint(b,c),midpoint(c,a)
            local group=groups[(i+2)/3]
            s:tri(a,ab,ca,group)
            s:tri(ab,b,bc,group)
            s:tri(ca,bc,c,group)
            s:tri(ab,bc,ca,group)
        end
    end
    if deform then
        for _,v in ipairs(s.vertices) do
            local p=deform(v[1],v[2],v[3],v[4],v[5])
            v[1],v[2],v[3]=p[1],p[2],p[3]
        end
    end
    return s
end
return D
