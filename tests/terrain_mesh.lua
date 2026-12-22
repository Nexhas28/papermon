-- Measure the surfaces actually submitted by the field renderer. The
-- terrain audit needs the full layout and its wall profiles. The border
-- audit needs the two rows straddling each edge, including the neighbour.
local import=...
local Mesh=import("mesh")
local M={}

function M.index(m,W,H,border)
    -- Index the finished mesh once for the surface checks.
    local V,I=m.vertices,m.indices
    local tops={}
    local vertical,profile={x={},z={}},{x={},z={}}
    local function onLine(v) return math.abs(v-math.floor(v+.5))<1e-6 end
    local function push(t,k,v)
        local list=t[k]
        if not list then list={};t[k]=list end
        list[#list+1]=v
    end
    local function triangle(a,b,d)
        -- A stitched wall can have a new midpoint. The original
        -- endpoints and apex still identify the surface owner.
        if a.scenery or b.scenery or d.scenery then return end
        local cross=(b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1])
        if math.abs(cross)>1e-9 then
            local x0,x1=math.min(a[1],b[1],d[1]),math.max(a[1],b[1],d[1])
            local z0,z1=math.min(a[3],b[3],d[3]),math.max(a[3],b[3],d[3])
            local tri={a,b,d}
            for j=math.floor(z0),math.ceil(z1)-1 do for k=math.floor(x0),math.ceil(x1)-1 do
                if border then
                    if k>=-1 and j>=-1 and k<=W and j<=H and (k<=0 or k>=W-1 or j<=0 or j>=H-1) then
                        push(tops,j*(W+2)+k,tri)
                    end
                elseif k>=0 and j>=0 and k<W and j<H then
                    push(tops,j*W+k,tri)
                end
            end end
            if border then return end
            local mx,mz=(a[1]+b[1]+d[1])/3,(a[3]+b[3]+d[3])/3
            for e=1,3 do
                local p,q=tri[e],tri[e%3+1]
                if onLine(p[1]) and math.abs(p[1]-q[1])<1e-6 and p[3]~=q[3] then
                    local line=math.floor(p[1]+.5)
                    push(profile.x,line,{p[3],p[2],q[3],q[2],mx<line})
                elseif onLine(p[3]) and math.abs(p[3]-q[3])<1e-6 and p[1]~=q[1] then
                    local line=math.floor(p[3]+.5)
                    push(profile.z,line,{p[1],p[2],q[1],q[2],mz<line})
                end
            end
        elseif not border then
            if onLine(a[1]) and math.abs(a[1]-b[1])<1e-6 and math.abs(a[1]-d[1])<1e-6 then
                push(vertical.x,math.floor(a[1]+.5),{a[3],a[2],b[3],b[2],d[3],d[2]})
            elseif onLine(a[3]) and math.abs(a[3]-b[3])<1e-6 and math.abs(a[3]-d[3])<1e-6 then
                push(vertical.z,math.floor(a[3]+.5),{a[1],a[2],b[1],b[2],d[1],d[2]})
            end
        end
    end
    for i=1,#I,3 do triangle(V[I[i]],V[I[i+1]],V[I[i+2]]) end
    return tops,vertical,profile
end
function M.heightAt(tri,px,pz)
    local a,b,d=tri[1],tri[2],tri[3]
    local det=(b[3]-d[3])*(a[1]-d[1])+(d[1]-b[1])*(a[3]-d[3])
    local u=((b[3]-d[3])*(px-d[1])+(d[1]-b[1])*(pz-d[3]))/det
    local v=((d[3]-a[3])*(px-d[1])+(a[1]-d[1])*(pz-d[3]))/det
    local w=1-u-v
    if u<-1e-6 or v<-1e-6 or w<-1e-6 then return end
    return u*a[2]+v*b[2]+w*d[2]
end

function M.closest(triangles,x,z,want)
    local best
    for _,tri in ipairs(triangles or {}) do
        local y=M.heightAt(tri,x,z)
        if y and (not best or math.abs(y-want)<math.abs(best-want)) then best=y end
    end
    return best
end

-- Repeated boards live in the instance stream. Apply the actual
-- placement, including the scale and elevation, to each prototype.
local prototypes={}
M.unit={getDimensions=function() return 16,16 end}
local function instanceAt(g,px,pz,build)
    local best
    for _,row in ipairs(g.instances and g.instances[build] or {}) do
        local u,v=(px-row[1])/row[5],(pz-row[3])/row[7]
        if u>=0 and u<=1 and v>=0 and v<=1 then
            if not prototypes[build] then
                local boards=Mesh.new(M.unit)
                boards.solids={}
                build(boards)
                boards:join()
                prototypes[build]=M.index(boards,1,1)[0]
            end
            for _,tri in ipairs(prototypes[build]) do
                local h=M.heightAt(tri,u,v)
                if h then best=math.max(best or -math.huge,row[2]+h*row[6]) end
            end
        end
    end
    return best
end

function M.boardAt(g,px,pz,pier)
    local Bridges=import("bridges")
    return instanceAt(g,px,pz,pier and Bridges.pier or Bridges.walkway)
end

-- A ship's deck and the mitred joints of a boardwalk are drawn
-- directly. The straight runs can have either direction of planking.
function M.deck(c)
    return c.water and c.support and c.support>0 and c.beh~=0x13 and c.coll~=0x29
end
function M.deckAt(g,triangles,x,z,want)
    local planks=import("walkways").planking
    return instanceAt(g,x,z,planks[1]) or instanceAt(g,x,z,planks[2])
        or M.closest(triangles,x,z,want)
end

function M.edge(g,tops,w,x,z,dx,dz,t,want)
    -- Avoid taking a triangle from across the seam. A bridge has a thin
    -- gap between planks, so measure the outermost painted pixel centres.
    local c=g:at(x,z)
    local boards=c.plank=="flat" or c.pier
    local edge=boards and .5-.5/16 or M.deck(c) and .5-1.5/16 or .5-1e-5
    local u=x+(dx==0 and t or .5+dx*edge)
    local v=z+(dz==0 and t or .5+dz*edge)
    if boards then return M.boardAt(g,u,v,c.pier) end
    local triangles=tops[z*(w+2)+x]
    if M.deck(c) then return M.deckAt(g,triangles,u,v,want) end
    return M.closest(triangles,u,v,want)
end
return M
