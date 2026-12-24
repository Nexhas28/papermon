-- Composite cave walls are part of the terrain mesh. Their perimeter
-- vertices feed the same seam builder as the adjoining shelves and stairs.
local inset,drop=4/16,2/16
local Wall={drop=drop}

-- A square of level stone with a mitred shoulder. Shared edges stay high
-- except where a missing diagonal cuts an inside corner into the run.
function Wall.cap(m,g,x,z,top)
    local function connected(i,j)
        local n=g:at(x+i,z+j)
        return n and n.wallTop==top
    end
    local cell=g:at(x,z)
    local lip=cell.wallLip
    local tileU,tileV=x,(lip and lip>=g.z0) and lip or z
    local fill=cell.wallFill
    if not fill and lip and lip<g.z0 then fill=g.geology.top end
    -- A divider's painted side stops where the wider roof meets it.
    if not (fill or lip) and connected(-1,0) and connected(1,0) and connected(0,-1) and connected(0,1) then
        fill=g.geology.top
    end
    if fill then tileU,tileV=g:sampleOr(fill,x,z,cell.pair) end
    local region={tileU,tileV,tileU+1,tileV+1}
    local offsetU,offsetV=tileU-x,tileV-z
    local function facet(a,b,c)
        m:tri(a,b,c,a[1]+offsetU,a[3]+offsetV,b[1]+offsetU,b[3]+offsetV,c[1]+offsetU,c[3]+offsetV,1,nil,0,region)
    end
    local function corner(i,j)
        local u,v=x+(i+1)/2,z+(j+1)/2
        local high=connected(i,0) and connected(0,j) and connected(i,j)
        return {{u,high and top or top-drop,v},{u-i*inset,top,v-j*inset}}
    end
    local function band(a,b,shared)
        local p,q,r,s=a[1],b[1],b[2],a[2]
        if shared then
            local du,dv=(q[1]-p[1])*inset,(q[3]-p[3])*inset
            local l,h={p[1]+du,top,p[3]+dv},{q[1]-du,top,q[3]-dv}
            facet(p,l,s)
            facet(h,q,r)
            p,q=l,h
        end
        facet(p,q,r)
        facet(p,r,s)
    end
    local nw,ne,se,sw=corner(-1,-1),corner(1,-1),corner(1,1),corner(-1,1)
    facet(nw[2],ne[2],se[2])
    facet(nw[2],se[2],sw[2])
    band(nw,ne,connected(0,-1))
    band(ne,se,connected(1,0))
    band(se,sw,connected(0,1))
    band(sw,nw,connected(-1,0))
end

function Wall.course(m,x,z,art,top,foot,depth)
    local region={x,art,x+1,art+1}
    local function point(i,j,relief)
        local u,v=i/16,j/16
        local y=top+(foot-top)*v
        return {x+u,y,z+depth*v+relief/16,x+u,art+v}
    end
    local function facet(a,b,d)
        m:tri(a,b,d,a[4],a[5],b[4],b[5],d[4],d[5],1,nil,21,region)
    end
    local function rock(left,right,i,j)
        local a,b=point(left,0,0),point(right,0,0)
        local d,e=point(right,16,0),point(left,16,0)
        local peak=point(i,j,1)
        facet(a,b,peak)
        facet(b,d,peak)
        facet(d,e,peak)
        facet(e,a,peak)
    end
    rock(0,6,3,5)
    rock(6,16,11,7)
end

function Wall.front(m,g,c,x,z,top,foot)
    local joint=c.wallRows==1 and foot or (top+foot)/2
    Wall.course(m,x,z,math.max(g.z0,c.wallLip+1),top,joint,0)
    if c.wallRows==2 then Wall.course(m,x,z,math.max(g.z0,c.wallLip+2),joint,foot,0) end
end
return Wall
