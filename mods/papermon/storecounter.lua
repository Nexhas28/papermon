-- The white laminate, recessed fascia and plinth follow one continuous
-- plan. The clerk stands inside the two islands or in the open elbow.
local _,module=...
local G=module("geometry")
local rise=module("mesh").indoorRise
local height=8/rise
local paint={
    base=0x52526a,rail=0x737b83,edge=0xd5cde6,top=0xf6ffff,
    -- One plain span beside the left corner carries two green panels.
    panels=G.art(16,12,16,3,21,1.14)
}

-- Each corner keeps its own centre through the whole section. Insetting
-- the rim makes the inside radius larger and the outside radii smaller.
local function loop(w,d,elbow,inside,inset,y)
    local points={}
    local function arc(x,z,r,start,turn)
        r=r-turn*inset
        for i=0,4 do
            local a=(start+turn*i/4)*math.pi/2
            points[#points+1]={x+r*math.cos(a),y/rise,z+r*math.sin(a)}
        end
    end
    if inside then
        local b=17.5
        arc(w-b,b,1.5,-1,1)
        arc(w-b,d-b,1.5,0,1)
        arc(b,d-b,1.5,1,1)
        arc(b,b,1.5,2,1)
    else
        arc(w-6,6,6,-1,1)
        arc(w-6,d-6,6,0,1)
        if elbow then
            arc(w-10,d-6,6,1,1)
            arc(w-18,18,2,0,-1)
        end
        arc(6,elbow and 10 or d-6,6,1,1)
        arc(6,6,6,2,1)
    end
    return points
end

-- Wrap at the tile boundary, not the corner. Measuring along each
-- chord keeps the eight-pixel repeats the same size around the nose.
local function fascia(shape,below,band,above,inside)
    local run=0
    for k=1,#band do
        local i=inside and #band+1-k or k
        local j=inside and (i-2)%#band+1 or i%#band+1
        local p,q=band[i],band[j]
        local dx,dz=q[1]-p[1],q[3]-p[3]
        local length=math.sqrt(dx*dx+dz*dz)
        local function point(s,v,u)
            return shape:vertex({p[1]+dx*s/length,(4-3*v)/rise,p[3]+dz*s/length},u/16,v)
        end
        -- Stitch each repeat to both adjacent bevels. Splitting just
        -- the green face would leave T-junctions at every UV seam.
        local lo,hi=shape:vertex(below[i]),shape:vertex(above[j])
        local s,last=0
        shape:tri(point(0,0,run),shape:vertex(above[i]),hi,"base")
        while s<length do
            local span=math.min(16-run,length-s)
            local t=s+span
            local a,b=point(s,1,run),point(s,0,run)
            local c,d=point(t,0,run+span),point(t,1,run+span)
            shape:tri(lo,a,d,"base")
            shape:quad(a,b,c,d,"panels")
            shape:tri(b,hi,c,"base")
            last=d
            run,s=(run+span)%16,t
        end
        shape:tri(lo,last,shape:vertex(below[j]),"base")
    end
end

local function build(w,d,elbow)
    local shape=G.new()
    local function join(a,b,group)
        for i,p in ipairs(a) do
            local j=i%#a+1
            shape:face(p,b[i],b[j],a[j],group)
        end
    end
    local function shell(inside)
        local function ring(inset,y)
            return loop(w,d,elbow,inside,inside and -inset or inset,y)
        end
        local foot=ring(1.8,0)
        local prev=foot
        local function step(inset,y,group)
            local row=ring(inset,y)
            if group=="panels" then fascia(shape,prev,ring(1.1,1),row,inside)
            elseif inside then join(row,prev,group)
            else join(prev,row,group) end
            prev=row
        end
        step(1.8,.85,"base")
        step(0,4,"panels")
        step(0,5,"base")
        step(0,7.5,"edge")
        step(.55,8,"rail")
        step(1.1,8,"rail")
        return foot,prev
    end
    local foot,lid=shell(false)
    if elbow then
        -- A fan from the bend can see both ends without crossing the
        -- inside corner. There is no diagonal seam or intersecting slab.
        local function cap(points,y,up,group)
            shape:cap(points,{w-8,y,8},{1,0,0},{0,0,1},w,d,up,group)
        end
        cap(foot,0,false,"base")
        cap(lid,height,true,"top")
    else
        local plinth,inner=shell(true)
        join(plinth,foot,"base")
        join(lid,inner,"top")
    end
    return shape
end

local Counter={height=height}
local designs={
    sales_counter=G.cached(function() return build(128,48,true) end),
    sales_island=G.cached(function() return build(80,64) end),
    service_island=G.cached(function() return build(112,64) end)
}
function Counter.draw(p,obj)
    p:shape(designs[obj.key](),paint)
    local island=obj.key~="sales_counter"
    for j=0,obj.h-2 do
        for i=0,obj.w-1 do
            if j==0 or i==obj.w-1 or island and (i==0 or j==obj.h-2) then
                p.g.propHeights[p.g.key(p.x+i,p.z+j)]=height/16
                p:foot(i*16+8,j*16+8,15,12,.44)
            end
        end
    end
    obj.drawn=true
end
return Counter
