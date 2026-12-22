-- Rotational forms and curved paths. The axis of a vertical section is +Y.
local _,module=...
local D=module("geodata")
local C={}
local sin,cos,pi=math.sin,math.cos,math.pi
local add,sub,mul,dot,cross,unit=D.add,D.sub,D.mul,D.dot,D.cross,D.unit

local function distances(path,closed)
    local s={0}
    for i=2,#path do
        local d=D.length(sub(path[i],path[i-1]))
        assert(d>1e-8,"duplicate path sample")
        s[i]=s[i-1]+d
    end
    if closed then
        local d=D.length(sub(path[1],path[#path]))
        assert(d>1e-8,"omit the repeated endpoint on a closed path")
        s[#path+1]=s[#path]+d
    end
    return s,s[#s]
end

-- Stations {radius,height,groupForNextBand}. Axis endpoints use fans.
function C.lathe(profile,n)
    D.count(n,3)
    local s,points=D.new(),{}
    assert(#profile>=2,"lathe needs two stations")
    for j,p in ipairs(profile) do
        assert(p[1]>=0 and (p[1]>0 or j==1 or j==#profile),"pole inside lathe profile")
        points[j]={p[1],p[2],0}
    end
    local dist,total=distances(points)
    local prev
    for j,p in ipairs(profile) do
        local row={}
        local pole=p[1]==0
        for i=0,pole and n-1 or n do
            local u=(i+(pole and .5 or 0))/n
            local t=u==1 and 0 or u*2*pi
            row[i+1]=s:vertex({p[1]*cos(t),p[2],-p[1]*sin(t)},u,1-dist[j]/total)
        end
        if prev then
            local group=profile[j-1][3]
            if #prev==n then
                assert(not pole,"adjacent lathe poles")
                for i=1,n do s:tri(prev[i],row[i+1],row[i],group) end
            elseif pole then
                for i=1,n do s:tri(prev[i],prev[i+1],row[i],group) end
            else s:strip(prev,row,group) end
        end
        prev=row
    end
    return s
end

-- The two axes span the section with X cross Y along the path.
local function sections(path,frames,n,closed,caps)
    D.count(n,3)
    local s=D.new()
    local dist,total=distances(path,closed)
    local prev
    for j=1,#dist do
        local index=(j-1)%#path+1
        local p,f=path[index],frames[index]
        local row,ring={},{}
        for i=0,n-1 do
            local a=2*pi*i/n
            local q=add(p,add(mul(f.x,f.rx*cos(a)),mul(f.y,f.ry*sin(a))))
            ring[i+1]=q
            row[i+1]=s:vertex(q,i/n,1-dist[j]/total)
        end
        row[n+1]=s:vertex(ring[1],1,1-dist[j]/total)
        if prev then s:strip(prev,row) end
        if caps and (j==1 or j==#path) then
            s:cap(ring,p,f.x,f.y,2*f.rx,2*f.ry,j==1,j==1 and "base" or "cap")
        end
        prev=row
    end
    return s
end

-- {x,y,z,rx,rz,roll} from bottom to top.
function C.loft(path,n,caps)
    assert(#path>=2,"loft needs two sections")
    local frames={}
    for i,p in ipairs(path) do
        assert(p[4]>0 and p[5]>0 and (i==1 or p[2]>path[i-1][2]),"invalid loft station")
        local a=p[6] or 0
        frames[i]={x={cos(a),0,-sin(a)},y={-sin(a),0,-cos(a)},rx=p[4],ry=p[5]}
    end
    return sections(path,frames,n,false,caps~=false)
end

local function reflect(a,n)
    return sub(a,mul(n,2*dot(a,n)/dot(n,n)))
end
-- Double reflection transports the frame without a fixed up vector at each bend.
local function transport(x,prev,current,delta)
    local r=reflect(x,delta)
    local n=sub(current,reflect(prev,delta))
    if dot(n,n)>1e-18 then r=reflect(r,n) end
    return unit(sub(r,mul(current,dot(current,r))))
end
function C.sweep(path,n,closed,caps)
    local count=#path
    D.count(count,closed and 3 or 2)
    assert(not (closed and caps),"a loop has no caps")
    local dist,total=distances(path,closed)
    local axes,tangents,frames={},{},{}
    for i,p in ipairs(path) do
        assert(p[4]>0,"sweep radius must be positive")
        local a,b=path[(i-2)%count+1],path[i%count+1]
        local t
        if i==1 and not closed then t=unit(sub(b,p))
        elseif i==count and not closed then t=unit(sub(p,a))
        else t=unit(add(unit(sub(b,p)),unit(sub(p,a)))) end
        tangents[i]=t
        if i==1 then
            local ref=math.abs(t[1])<.9 and {1,0,0} or {0,0,1}
            axes[i]=unit(sub(ref,mul(t,dot(ref,t))))
        else axes[i]=transport(axes[i-1],tangents[i-1],t,sub(p,a)) end
    end
    local twist=0
    if closed then
        local x=transport(axes[count],tangents[count],tangents[1],sub(path[1],path[count]))
        twist=math.atan2(dot(cross(x,axes[1]),tangents[1]),dot(x,axes[1]))
    end
    for i,x in ipairs(axes) do
        local a=twist*dist[i]/total
        local t=tangents[i]
        local u=add(mul(x,cos(a)),mul(cross(t,x),sin(a)))
        frames[i]={x=u,y=cross(t,u),rx=path[i][4],ry=path[i][4]}
    end
    return sections(path,frames,n,closed,not closed and caps~=false)
end

local function cubic(a,b,c,d,t)
    local u=1-t
    local p={}
    for i=1,#a do
        p[i]=u*u*u*a[i]+3*u*u*t*b[i]+3*u*t*t*c[i]+t*t*t*d[i]
    end
    return p
end
-- Piecewise cubic controls can carry a fourth coordinate for sweep radius.
function C.path(controls,steps)
    D.count(steps,1)
    assert(#controls>=4 and (#controls-1)%3==0,"expected 3n+1 Bezier controls")
    local path={}
    for i=1,#controls-1,3 do
        for j=i==1 and 0 or 1,steps do
            path[#path+1]=cubic(controls[i],controls[i+1],controls[i+2],controls[i+3],j/steps)
        end
    end
    return path
end
function C.bezier(rows,nu,nv)
    assert(#rows==4,"expected four Bezier rows")
    for _,row in ipairs(rows) do assert(#row==4,"expected four controls per row") end
    return D.patch(nu,nv,function(u,v)
        local q={}
        for j,row in ipairs(rows) do q[j]=cubic(row[1],row[2],row[3],row[4],u) end
        return cubic(q[1],q[2],q[3],q[4],v)
    end)
end

-- A folded blade points down -Z from the stem. Outline and colour breaks
-- occupy real strips of the surface, including the two narrow ends.
function C.leaf(length,width,rise,fold,border,steps)
    D.count(steps,4)
    assert(length>0 and border>0 and width>2*border,"invalid leaf dimensions")
    local s=D.new()
    local function rimFace(a,b,c,d)
        local v=s.vertices
        s:face(v[a],v[b],v[c],v[d],"edge")
    end
    local prevTop,prevBottom
    for i=0,steps do
        local v=i/steps
        local wave=sin(pi*v)
        local radius=border*.25+(width*.5-border*.25)*wave
        local inner=math.max(radius-border,radius*.25)
        local top,bottom={},{}
        for k,x in ipairs({-radius,-inner,0,inner,radius}) do
            local y=rise*wave-fold*math.abs(x)/(.5*width)
            local u=.5+x/width
            top[k]=s:vertex({x,y,-length*v},u,v)
            bottom[k]=s:vertex({x,y-border*.5,-length*v},u,v)
        end
        for k=1,4 do
            if prevTop then
                local rim=i==1 or i==steps or k==1 or k==4
                s:quad(prevTop[k],prevTop[k+1],top[k+1],top[k],rim and "edge" or k==2 and "light" or "body")
                s:quad(prevBottom[k],bottom[k],bottom[k+1],prevBottom[k+1],rim and "edge" or "back")
            end
            if i==0 then rimFace(top[k],bottom[k],bottom[k+1],top[k+1]) end
            if i==steps then rimFace(top[k],top[k+1],bottom[k+1],bottom[k]) end
        end
        if prevTop then
            rimFace(prevTop[1],top[1],bottom[1],prevBottom[1])
            rimFace(prevTop[5],prevBottom[5],bottom[5],top[5])
        end
        prevTop,prevBottom=top,bottom
    end
    return s
end
return C
