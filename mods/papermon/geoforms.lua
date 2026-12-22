-- Rigid forms stand on Y=0, centred on X/Z. Local +Z faces the viewer.
local _,module=...
local D=module("geodata")
local F={}
local sin,cos,pi=math.sin,math.cos,math.pi
local right,up={1,0,0},{0,1,0}

-- A closed XY perimeter ordered counterclockwise from the front.
local function band(s,points,v)
    local dist={0}
    for i,p in ipairs(points) do
        dist[i+1]=dist[i]+D.length(D.sub(points[i%#points+1],p))
    end
    local ids={}
    for i=1,#points+1 do
        ids[i]=s:vertex(points[(i-1)%#points+1],dist[i]/dist[#dist],v)
    end
    return ids
end
function F.panel(w,h,d,r,b,k)
    D.count(k,1)
    assert(r>0 and 2*r<math.min(w,h) and b>=0 and b<r and 2*b<d,"panel radii overlap")
    local s=D.new()
    local x,y=w/2-r,h/2-r
    local deltas={{x,y},{-x,y},{-x,-y},{x,-y}}
    local prev
    local function row(z,t,group,cap)
        local points={}
        local rad=r-b+b*cos(t)
        for q,o in ipairs(deltas) do
            for i=0,k do
                local a=(q-1+i/k)*pi/2
                points[#points+1]={o[1]+rad*cos(a),h/2+o[2]+rad*sin(a),z}
            end
        end
        local ids=band(s,points,.5-z/d)
        if prev then s:strip(prev,ids,group) end
        if cap then s:cap(points,{0,h/2,z},right,up,w-2*b,h-2*b,cap=="back",cap) end
        prev=ids
    end
    if b==0 then
        row(-d/2,0,nil,"back")
        row(d/2,0,"body","front")
    else
        local steps=math.ceil(k/2)
        for j=steps,0,-1 do
            local t=-pi*j/(2*steps)
            row(-d/2+b+b*sin(t),t,"edge",j==steps and "back")
        end
        for j=0,steps do
            local t=pi*j/(2*steps)
            row(d/2-b+b*sin(t),t,j==0 and "body" or "edge",j==steps and "front")
        end
    end
    return s
end

-- Convex XY polygon with exact planar UVs and side labels per outline edge.
function F.extrude(loop,depth)
    assert(#loop>=3 and depth>0,"invalid extrusion")
    local s=D.new()
    local minX,minY,maxX,maxY=math.huge,math.huge,-math.huge,-math.huge
    local centre={0,0,0}
    local front,back={},{}
    for i,p in ipairs(loop) do
        local x,y=p[1],p[2]
        local q=loop[i%#loop+1]
        assert(q[1]~=x or q[2]~=y,"duplicate outline point")
        local from=i%#loop+1
        for j,r in ipairs(loop) do
            if j~=i and j~=from then
                assert((q[1]-x)*(r[2]-y)>(q[2]-y)*(r[1]-x),"expected a strictly convex CCW outline")
            end
        end
        minX,minY=math.min(minX,x),math.min(minY,y)
        maxX,maxY=math.max(maxX,x),math.max(maxY,y)
        centre[1],centre[2]=centre[1]+x/#loop,centre[2]+y/#loop
        front[i],back[i]={x,y,depth/2},{x,y,-depth/2}
    end
    for i,p in ipairs(loop) do
        local j=i%#loop+1
        s:face(back[i],back[j],front[j],front[i],p[3])
    end
    local u,v=(centre[1]-minX)/(maxX-minX),(maxY-centre[2])/(maxY-minY)
    centre[3]=depth/2
    s:cap(front,centre,right,up,maxX-minX,maxY-minY,false,"front",u,v)
    centre[3]=-depth/2
    s:cap(back,centre,right,up,maxX-minX,maxY-minY,true,"back",u,v)
    return s
end
function F.roof(w,rise,d,eave)
    assert(w>0 and rise>0 and eave>0,"invalid gable dimensions")
    return F.extrude({{-w/2,0,"base"},{w/2,0,"edge"},{w/2,eave,"right"},
        {0,rise+eave,"left"},{-w/2,eave,"edge"}},d)
end

-- Spring height is the straight portion below the semicircle.
function F.arch(radius,thickness,spring,depth,n)
    D.count(n,3)
    assert(radius>0 and thickness>0 and spring>=0 and depth>0,"invalid arch dimensions")
    local s=D.new()
    local outer=radius+thickness
    local prev,inside,outside
    -- Give the reveals continuous length coordinates, independent of subdivision.
    local function station(c,t,y,angle)
        local function corner(r,z)
            local x,h=r*c,y+r*t
            return s:vertex({x,h,z},.5+x/(2*outer),1-h/(spring+outer))
        end
        local a,b=corner(radius,depth/2),corner(outer,depth/2)
        local d,e=corner(radius,-depth/2),corner(outer,-depth/2)
        local function side(r,front,back)
            local length=2*spring+pi*r
            local u=angle and (spring+angle*r)/length or (c>0 and 0 or 1)
            return {s:vertex(s.vertices[front],u,0),s:vertex(s.vertices[back],u,1)}
        end
        local innerRow,outerRow=side(radius,a,d),side(outer,b,e)
        if prev then
            local low,high,backLow,backHigh=unpack(prev)
            s:quad(low,high,b,a,"front")
            s:quad(backLow,d,e,backHigh,"back")
            s:quad(outside[2],outerRow[2],outerRow[1],outside[1],"outer")
            s:quad(inside[2],inside[1],innerRow[1],innerRow[2],"inner")
        else
            s:face(s.vertices[d],s.vertices[e],s.vertices[b],s.vertices[a],"base")
        end
        prev,inside,outside={a,b,d,e},innerRow,outerRow
    end
    if spring>0 then station(1,0,0) end
    for i=0,n do
        local a=pi*i/n
        station(cos(a),sin(a),spring,a)
    end
    if spring>0 then station(-1,0,0) end
    local a,b,d,e=unpack(prev)
    s:face(s.vertices[d],s.vertices[a],s.vertices[b],s.vertices[e],"base")
    return s
end

-- Subtract the union of front-facing rectangular cuts from an axis-aligned box.
-- Split along each unique edge once. Adjacent filled cells emit no internal wall.
local function sorted(set)
    local values={}
    for x in pairs(set) do values[#values+1]=x end
    table.sort(values)
    return values
end
function F.cutBox(w,h,d,cuts)
    assert(w>0 and h>0 and d>0,"invalid box dimensions")
    local xs,ys,zs={[0]=true,[w]=true},{[0]=true,[h]=true},{[0]=true,[d]=true}
    for _,cut in ipairs(cuts) do
        local x,y,a,b,depth=unpack(cut)
        depth=depth or d
        assert(x>=0 and y>=0 and a>0 and b>0 and x+a<=w and y+b<=h and depth>0 and depth<=d,"cut outside box")
        xs[x],xs[x+a],ys[y],ys[y+b],zs[d-depth]=true,true,true,true,true
    end
    xs,ys,zs=sorted(xs),sorted(ys),sorted(zs)
    local nx,ny,nz=#xs-1,#ys-1,#zs-1
    local filled={}
    local function key(i,j,k) return i+(nx+2)*(j+(ny+2)*k) end
    for i=1,nx do
        for j=1,ny do
            local x,y=(xs[i]+xs[i+1])/2,(ys[j]+ys[j+1])/2
            local back=d
            for _,cut in ipairs(cuts) do
                local u,v,a,b,depth=unpack(cut)
                if x>u and x<u+a and y>v and y<v+b then back=math.min(back,d-(depth or d)) end
            end
            for k=1,nz do
                if zs[k+1]<=back then filled[key(i,j,k)]=true end
            end
        end
    end
    local s=D.new()
    local function corner(x,y,z,axis)
        local u=axis==1 and z/d or x/w
        local v=axis==2 and z/d or 1-y/h
        return s:vertex({x-w/2,y,z-d/2},u,v)
    end
    for i=1,nx do
        local x,X=xs[i],xs[i+1]
        for j=1,ny do
            local y,Y=ys[j],ys[j+1]
            for k=1,nz do
                if filled[key(i,j,k)] then
                    local z,Z=zs[k],zs[k+1]
                    if not filled[key(i-1,j,k)] then
                        s:quad(corner(x,y,z,1),corner(x,y,Z,1),corner(x,Y,Z,1),corner(x,Y,z,1),i==1 and "left" or "reveal")
                    end
                    if not filled[key(i+1,j,k)] then
                        s:quad(corner(X,y,z,1),corner(X,Y,z,1),corner(X,Y,Z,1),corner(X,y,Z,1),i==nx and "right" or "reveal")
                    end
                    if not filled[key(i,j-1,k)] then
                        s:quad(corner(x,y,z,2),corner(X,y,z,2),corner(X,y,Z,2),corner(x,y,Z,2),j==1 and "base" or "reveal")
                    end
                    if not filled[key(i,j+1,k)] then
                        s:quad(corner(x,Y,z,2),corner(x,Y,Z,2),corner(X,Y,Z,2),corner(X,Y,z,2),j==ny and "top" or "reveal")
                    end
                    if not filled[key(i,j,k-1)] then
                        s:quad(corner(x,y,z,3),corner(x,Y,z,3),corner(X,Y,z,3),corner(X,y,z,3),"back")
                    end
                    if not filled[key(i,j,k+1)] then
                        s:quad(corner(x,y,Z,3),corner(X,y,Z,3),corner(X,Y,Z,3),corner(x,Y,Z,3),k==nz and "front" or "inset")
                    end
                end
            end
        end
    end
    return s
end
return F
