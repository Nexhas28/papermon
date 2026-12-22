-- Cinnabar research room, fitted cabinet 0x31f. Work in the painted
-- rows until the fold. Row 21 is the floor shadow, not another riser.
local _,module=...
local G,Mesh=module("geometry"),module("mesh")
local step,rise=1/Mesh.indoorDepth,1/Mesh.indoorRise
local depth,height=8*step,13*rise
local ink=0x52526a

local function cabinet()
    local s=G.new()
    -- The mask cuts back the two shoulders by one and three rows.
    local xs,back={0,1,2,14,15,16},{3,1,0,0,1,3}
    local function point(i,y,front)
        return {xs[i],y*rise,front and depth or back[i]*step}
    end
    for i=1,5 do
        s:face(point(i,0,false),point(i+1,0,false),point(i+1,0,true),point(i,0,true),"ink")
    end
    -- Split the rear border at the two rail corners. The central pad
    -- stays clear of the pipe pixels in the original oblique artwork.
    local function top(i) return point(i,13,true) end
    local function rear(i) return point(i,13,false) end
    local l,r={2,height,step},{14,height,step}
    s:face(top(1),top(2),rear(2),rear(1),"ink")
    s:face(top(2),top(3),l,rear(2),"cream")
    s:face(top(3),top(4),r,l,"pad")
    s:face(top(4),top(5),rear(5),r,"cream")
    s:face(top(5),top(6),rear(6),rear(5),"ink")
    s:face(l,r,rear(4),rear(3),"back")
    s:tri(s:vertex(rear(2)),s:vertex(l),s:vertex(rear(3)),"ink")
    s:tri(s:vertex(r),s:vertex(rear(5)),s:vertex(rear(4)),"ink")
    -- Wrap the base, stripe and cap. The orange lip faces forward only.
    local function band(a,b,paint)
        for i=1,5 do
            local edge=i==1 or i==5
            local front=paint=="cream" and i==3 and "lip" or paint
            s:face(point(i,a,true),point(i+1,a,true),point(i+1,b,true),point(i,b,true),edge and "ink" or front)
            s:face(point(i+1,a,false),point(i,a,false),point(i,b,false),point(i+1,b,false),(i==2 or i==4) and "ink" or paint)
        end
        s:face(point(1,a,false),point(1,a,true),point(1,b,true),point(1,b,false),paint)
        s:face(point(6,a,true),point(6,a,false),point(6,b,false),point(6,b,true),paint)
    end
    band(0,1,"ink")
    band(1,2,"body")
    band(2,3,"stripe")
    band(3,9,"body")
    band(9,10,"trim")
    band(10,11,"ledge")
    band(11,13,"cream")
    return s
end

-- Leave one facet open for the shank. Its four corners start the stem,
-- so the bore and the tapered mouthpiece share one closed surface.
local function smokingPipe()
    local s=G.new()
    local function ring(r,y)
        local row={}
        for i=1,8 do
            local a=(i-1.5)*math.pi/4
            row[i]=s:vertex({r*math.cos(a),y,-r*math.sin(a)})
        end
        return row
    end
    local foot=ring(1.95,0)
    local low,high=ring(2.65,.65),ring(2.65,2.4)
    local outer=ring(3.28,3.55)
    local rim,opening=ring(2.68,3.55),ring(1.5,3.55)
    local well=ring(1.28,1.35)
    local function join(a,b,group,first)
        for i=first or 1,#a do
            local j=i%#a+1
            s:quad(a[i],a[j],b[j],b[i],group)
        end
    end
    for i=2,7 do
        s:tri(foot[1],foot[i+1],foot[i],"ink")
        s:tri(well[1],well[i],well[i+1],"ink")
    end
    join(foot,low,"ink")
    join(low,high,"ochre",2)
    join(high,outer,"gold")
    join(outer,rim,"ink")
    join(rim,opening,"yellow")
    join(opening,well,"ink")
    local prev={low[1],low[2],high[2],high[1]}
    local function stem(x,y,z,r,group)
        local row={s:vertex({x,y-r,z+r}),s:vertex({x,y-r,z-r}),
                   s:vertex({x,y+r,z-r}),s:vertex({x,y+r,z+r})}
        -- Keep the dark lower edge visible against the orange pad.
        s:quad(prev[1],prev[2],row[2],row[1],"ink")
        s:quad(prev[2],prev[3],row[3],row[2],"ink")
        s:quad(prev[3],prev[4],row[4],row[3],group)
        s:quad(prev[4],prev[1],row[1],row[4],"ink")
        prev=row
    end
    stem(3.55,1.55,-.25,1,"ink")
    stem(4.65,1.65,-.48,1,"gold")
    stem(4.85,1.75,-.53,.92,"ochre")
    stem(8.7,1.95,-.95,.7,"gold")
    stem(9.25,1.98,-1,.7,"ink")
    s:quad(prev[1],prev[2],prev[3],prev[4],"ink")
    return s
end

local case=cabinet()
local plate=G.cutBox(8,3*rise,.32,{})
local pipe=smokingPipe()
local finishes={ink=ink,back=0x8b8394,body=0x9c9c6a,stripe=0xf6ee94,trim=0xc5c594,ledge=0xdedeb4,
    cream=0xdedeb4,lip=0xac5a18,pad=0xe6a462}
local brass={ink=ink,ochre=0x8b7b18,gold=0xaca441,yellow=0xf6ee94}
-- The nameplate is the only decal. Never sample the painted pipe under the real one.
local silver={body=0xbdc5d5,top=0xffffff,front=G.art(4,18+13,8,3,21,1.1)}
return function(p)
    p:shape(case,finishes,{0,0,.08})
    p:shape(plate,silver,{8,5*rise,.08+depth+.16})
    p:shape(pipe,brass,{5.85,height,.08+5.1*step})
    p:foot(8,depth/2,16,depth,.45)
end
