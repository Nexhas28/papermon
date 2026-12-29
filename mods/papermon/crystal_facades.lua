-- Crystal buildings, raised from their own front elevation. Walls are about a
-- pixel tall per row, like the buildings of the FireRed towns, and one roof
-- runs from the front eave to the rear wall. The sprites show no far side, so
-- none is made up. Roofs have straight edges and use the art as a texture.
-- Props folded here keep one projected pixel per row.
local _,module=...
local Mesh=module("mesh")
local F={}
local rise,slope=Mesh.indoorRise,Mesh.indoorDepth

-- The design of each building. `split` is the first row of the walls and `lip`
-- the rows of the roof's front edge.
-- shed: a single pitch, up from the front eave to the top of the rear wall.
-- hip: the same with a cheek falling to either side.
-- gable: a level crown whose chequered ends fall to either side.
-- flat: a level deck.
local function shed(split,lip) return {roof="shed",split=split,lip=lip or 2} end
local function hip(split,lip) return {roof="hip",split=split,lip=lip or 4} end
local function gable(split) return {roof="gable",split=split,lip=3} end
local function flat(split,lip) return {roof="flat",split=split,lip=lip or 3} end
local function with(design,extra)
    for k,v in pairs(extra) do design[k]=v end
    return design
end
-- `above` is the rest of a front on the map to the north, and `depth` fixes
-- both halves of a gate, whose far side is an exit.
local function stub(above,depth,scale) return {roof="walls",split=0,lip=0,above=above,depth=depth,scale=scale} end
local tower=function(name,depth) return {roof=name,split=0,lip=0,depth=depth} end
local designs={
    elm_lab=shed(32),johto_gym=shed(32),game_corner=shed(32),station=shed(32),johto_house=shed(32),
    brick_house=shed(32),johto_center=shed(32),johto_mart=shed(32),johto_cottage=shed(16),
    park_gate=hip(32),ruins_gate=hip(32),traditional_hall=hip(32),traditional_house=hip(32),
    pallet_house=gable(24),kanto_cottage=gable(24),cleanse_tag_house=gable(24),terrace=gable(24),
    kanto_gym=gable(40),police_station=gable(40),
    oak_lab=flat(32),kanto_center=flat(32),kanto_mart=flat(32),
    kanto_house=flat(32),kanto_brick=flat(32),power_plant=flat(32),kanto_station=flat(32),
    celadon_store=with(flat(32),{depth=72}),celadon_mansion=with(flat(32),{depth=64}),
    silph_co=with(flat(32),{depth=80}),department_store=with(flat(32,2),{depth=72,johto=true}),
    indigo_plateau=with(flat(0,0),{depth=72,above=32,paint={ink={5,20},pale={1,90}}}),
    lavender_tower=stub(96,64),center_front=stub(32,48),
    gate_front=stub(32,24,1),gate_front_kanto=stub(32,24,1),route_gate=stub(32,24,1),
    lighthouse=tower("lighthouse",56),tin_tower=tower("pagoda",48),sprout_tower=with(tower("pagoda",48),{cap=32}),
    burned_tower=tower("ruin",40),radio_tower=tower("radio",44),battle_tower=tower("battle",72)
}
designs.sprout_tower.split=32
local function designOf(item) return item.design or designs[item.key] or designs.johto_house end

local EMPTY={}
-- Runs of ink on each row, from the crop's half-open bands.
local function rows(art,w,h)
    local out={}
    local full={{0,w}}
    for y=0,h-1 do out[y]=full end
    local touched={}
    for _,s in ipairs(art.spans or art[5] or EMPTY) do
        for y=math.max(0,s[1]),math.min(h,s[2])-1 do
            if not touched[y] then out[y],touched[y]={},true end
            if s[4]>s[3] then table.insert(out[y],{math.max(0,s[3]),math.min(w,s[4])}) end
        end
    end
    for y in pairs(touched) do table.sort(out[y],function(a,b) return a[1]<b[1] end) end
    return out
end
-- Join rows whose edges move by a constant step, giving hips a straight
-- raking edge. Never cross a knot, where the surface bends, or a break in
-- the source rows.
local function strips(runs,first,last,breaks)
    local out={}
    local y=first
    while y<last do
        local a=runs[y]
        local b=y+1
        local step
        while b<last and #runs[b]==#a and not breaks[b] do
            local same,d=true,{}
            for i,r in ipairs(runs[b]) do
                local q=runs[b-1][i]
                d[i]={r[1]-q[1],r[2]-q[2]}
                if math.abs(d[i][1])>3 or math.abs(d[i][2])>3
                    or step and (step[i][1]~=d[i][1] or step[i][2]~=d[i][2]) then same=false end
            end
            if not same then break end
            step=d
            b=b+1
        end
        for i,r in ipairs(a) do
            local e=runs[b-1][i]
            out[#out+1]={y,b,r[1],r[2],e[1],e[2]}
        end
        y=b
    end
    return out
end

-- Heights follow from the rows. A prop spans one pixel of the view with each,
-- so there they depend on the depths too.
local function elevate(knots,scale)
    local n=#knots
    knots[n].y=0
    for i=n-1,1,-1 do
        local a,b=knots[i],knots[i+1]
        a.y=scale and b.y+(b[1]-a[1])*scale or b.y+((b[1]-a[1])-(b[2]-a[2])*slope)/rise
    end
    return knots
end

-- Keep the part of a convex outline on one side of a line, a*z+b*y<=c.
local function clip(poly,a,b,c)
    local n=#poly
    if n==0 then return EMPTY end
    local allIn,allOut=true,true
    for i=1,n do
        local p=poly[i]
        if a*p[1]+b*p[2]-c<=0 then allOut=false else allIn=false end
    end
    if allIn then return poly end
    if allOut then return EMPTY end
    local out={}
    for i=1,n do
        local p=poly[i]
        local q=poly[i%n+1]
        local d,e=a*p[1]+b*p[2]-c,a*q[1]+b*q[2]-c
        if d<=0 then out[#out+1]=p end
        if d<0 and e>0 or d>0 and e<0 then
            local t=d/(d-e)
            out[#out+1]={p[1]+(q[1]-p[1])*t,p[2]+(q[2]-p[2])*t}
        end
    end
    return out
end
-- Pave a side wall with the plain wall tile of each course, so it carries
-- the brickwork round the corner without doors, signs or outlines. `poly`
-- holds convex {z,y} corners, `row` is the source row at height zero, and `scale`
-- the height of a row.
local function side(p,art,skin,x,poly,row,scale,right,light)
    local u,v=art.x or art[1] or 0,art.y or art[2] or 0
    local low,high,near,far=math.huge,-math.huge,-math.huge,math.huge
    for _,q in ipairs(poly) do
        low,high=math.min(low,q[2]),math.max(high,q[2])
        near,far=math.max(near,q[1]),math.min(far,q[1])
    end
    for c=math.floor((row-high/scale)/8+1e-6),math.ceil((row-low/scale)/8-1e-6)-1 do
        local t,e=(row-c*8)*scale,(row-c*8-8)*scale
        local band=clip(clip(poly,0,1,t),0,-1,-e)
        local k=skin[c] and c or skin.fill
        for z=near,far+.01,-8 do
            local q=clip(clip(band,1,0,z),-1,0,8-z)
            local function at(i)
                local g=q[i]
                local s=(g[1]-z+8)/16
                return p:pt(u+x,g[2],g[1]),p.u+(u+skin[k]*8)/16+s,p.v+(v+k*8+(t-g[2])/scale)/16
            end
            for i=2,#q-1 do
                local a,au,av=at(1)
                local b,bu,bv=at(right and i or i+1)
                local d,du,dv=at(right and i+1 or i)
                p.m:tri(a,b,d,au,av,bu,bv,du,dv,light)
            end
        end
    end
end

-- Fold a masked elevation. `front` is the wall plane and `depth` the
-- distance to the back wall, both in pixels. `base` lifts a roof whose walls
-- are drawn on the next map, and `body` leaves the sides to the caller.
-- `cap` tops a masked mast wherever it widens.
function F.fold(p,art,knots,o)
    local u,v=art.x or art[1] or 0,art.y or art[2] or 0
    local w,h=art.w or art[3],art.h or art[4]
    local front,depth,base=o.front or v+h,o.depth or 0,o.base or 0
    local runs=rows(art,w,h)
    elevate(knots,o.scale)
    local m=p.m
    local rear=front-depth
    local function point(x,k,push) return p:pt(u+x,base+k.y,front+k[2]+(push or 0)) end
    local function mix(a,b,row)
        local t=b[1]>a[1] and (row-a[1])/(b[1]-a[1]) or 0
        return {row,a[2]+(b[2]-a[2])*t,y=a.y+(b.y-a.y)*t}
    end
    local function uv(x,row) return p.u+(u+x)/16,p.v+(v+row)/16 end
    local function sheet(a,b,s,light,push)
        local t,e,l,r,L,R=s[1],s[2],s[3],s[4],s[5],s[6]
        local P,Q=mix(a,b,t),mix(a,b,e)
        local A,B,C,D=point(l,P,push),point(r,P,push),point(R,Q,push),point(L,Q,push)
        local x1,y1=uv(l,t)
        local x2=uv(r,t)
        local x3,y3=uv(R,e)
        local x4=uv(L,e)
        local box={math.min(x1,x4),y1,math.max(x2,x3),y3}
        m:tri(A,B,C,x1,y1,x2,y1,x3,y3,light,nil,nil,box)
        m:tri(A,C,D,x1,y1,x3,y3,x4,y3,light,nil,nil,box)
        return P,Q
    end
    -- Close one side back to the rear wall with the strip's edge column.
    local function flank(P,Q,x,X,right,light,push)
        -- Only a ledge on the front of a solid body needs ends.
        if o.body and P[2]+push<=0 and Q[2]+push<=0 then return end
        local a,b=point(x,P,push),point(X,Q,push)
        local ya,yb=base+P.y,base+Q.y
        local function wall(z) return o.body and front or math.min(rear,front+z) end
        local c,d=p:pt(u+X,yb,wall(Q[2])),p:pt(u+x,ya,wall(P[2]))
        local l=math.floor(right and math.min(x,X)-1 or math.max(x,X))
        l=math.max(0,math.min(w-1,l))
        local s,t=uv(l,P[1])
        local S,T=uv(l+1,math.max(Q[1],P[1]+1))
        local box={s,t,S,T}
        if right then
            m:tri(a,d,c,s,t,S,t,S,T,light,nil,nil,box)
            m:tri(a,c,b,s,t,S,T,s,T,light,nil,nil,box)
        else
            m:tri(d,a,b,s,t,S,t,S,T,light,nil,nil,box)
            m:tri(d,b,c,s,t,S,T,s,T,light,nil,nil,box)
        end
    end
    for i=1,#knots-1 do
        local a,b=knots[i],knots[i+1]
        if b[1]>a[1] then
            local lean=(b[2]-a[2])*slope/(b[1]-a[1])
            for _,s in ipairs(strips(runs,a[1],b[1],{})) do
                local bays={{0,w,0}}
                if o.bays and lean<=0 then
                    bays={}
                    local x=0
                    for _,bay in ipairs(o.bays) do
                        bays[#bays+1]={x,bay[1],0}
                        bays[#bays+1]=bay
                        x=bay[2]
                    end
                    bays[#bays+1]={x,w,0}
                end
                for _,bay in ipairs(bays) do
                    local q={s[1],s[2],math.max(s[3],bay[1]),math.min(s[4],bay[2]),
                        math.max(s[5],bay[1]),math.min(s[6],bay[2])}
                    if q[4]>q[3] and q[6]>q[5] then
                        local P,Q=sheet(a,b,q,lean>.5 and 1 or 1.04,bay[3])
                        if q[3]==s[3] or bay[3]>0 then flank(P,Q,q[3],q[5],false,.9,bay[3]) end
                        if q[4]==s[4] or bay[3]>0 then flank(P,Q,q[4],q[6],true,.86,bay[3]) end
                    end
                end
                -- A wider floor below a mast needs its own lid. Aerials stand on
                -- the first row of a capped one.
                local P=mix(a,b,s[1])
                local above=runs[s[1]-(o.cap and 2 or 1)]
                if not o.body and (above or not o.open) then
                    local x=s[3]
                    local y=base+P.y
                    local near,far=front+P[2],math.min(rear,front+P[2])
                    local function lid(l,r)
                        if r<=l or near-far<.01 then return end
                        if o.cap then return r-l>=16 and o.cap(l,r,far,near,y) end
                        local A,B,C,D=point(l,P),point(r,P),p:pt(u+r,y,far),p:pt(u+l,y,far)
                        local x1,y1=uv(l,s[1])
                        local x2,y2=uv(r,s[1]+1)
                        m:tri(D,C,B,x1,y1,x2,y1,x2,y2,.96,nil,nil,{x1,y1,x2,y2})
                        m:tri(D,B,A,x1,y1,x2,y2,x1,y2,.96,nil,nil,{x1,y1,x2,y2})
                    end
                    for _,r in ipairs(above or {}) do
                        if r[2]>x and r[1]<s[4] then
                            lid(x,math.min(s[4],r[1]))
                            x=math.max(x,r[2])
                        end
                    end
                    lid(x,s[4])
                end
            end
        else
            -- The underside of an eave, or the top of a projecting band.
            for _,r in ipairs(runs[math.min(h-1,a[1])]) do
                local row=math.max(0,math.min(h-1,a[1]-(b[2]<a[2] and 1 or 0)))
                local x1,y1=uv(r[1],row)
                local x2,y2=uv(r[2],row+1)
                local A,B,C,D=point(r[1],a),point(r[2],a),point(r[2],b),point(r[1],b)
                local light=b[2]<a[2] and .6 or 1
                m:tri(A,B,C,x1,y1,x2,y1,x2,y2,light,nil,nil,{x1,y1,x2,y2})
                m:tri(A,C,D,x1,y1,x2,y2,x1,y2,light,nil,nil,{x1,y1,x2,y2})
            end
        end
    end
end

-- The plain tile of each course where no map is at hand, as in the tests.
local blank=setmetatable({fill=0},{__index=function() return 1 end})

-- A pen draws in pixels of the source crop: x from its left edge, y up from the
-- ground and z south from the top of the plot. A paint is a pixel {u,v} or a
-- tile {u,v,w,h} that repeats at the scale of the art.
local function pen(p,u,v)
    local d={}
    -- A flat face seen from outside: `o` is a corner, `X` runs right and `Y` down.
    -- `poly` holds clockwise {right,down} corners of a convex outline.
    function d.face(o,X,Y,poly,paint,light)
        local U,V,w,h=paint[1],paint[2],paint[3] or 0,paint[4] or 0
        local function emit(q,a0,b0)
            local function at(i)
                local a,b=q[i][1],q[i][2]
                local P=p:pt(u+o[1]+X[1]*a+Y[1]*b,o[2]+X[2]*a+Y[2]*b,o[3]+X[3]*a+Y[3]*b)
                if w==0 then return P,p.u+(u+U+.5)/16,p.v+(v+V+.5)/16 end
                return P,p.u+(u+U+a-a0)/16,p.v+(v+V+b-b0)/16
            end
            local box=w>0 and {p.u+(u+U)/16,p.v+(v+V)/16,p.u+(u+U+w)/16,p.v+(v+V+h)/16} or nil
            local A,au,av=at(1)
            for i=2,#q-1 do
                local B,bu,bv=at(i)
                local C,cu,cv=at(i+1)
                p.m:tri(A,B,C,au,av,bu,bv,cu,cv,light or 1,nil,nil,box)
            end
        end
        if w==0 then return emit(poly) end
        local l,r,t,e=math.huge,-math.huge,math.huge,-math.huge
        for _,q in ipairs(poly) do
            l,r,t,e=math.min(l,q[1]),math.max(r,q[1]),math.min(t,q[2]),math.max(e,q[2])
        end
        for j=math.floor(t/h+1e-6),math.ceil(e/h-1e-6)-1 do
            local band=clip(clip(poly,0,1,j*h+h),0,-1,-j*h)
            for i=math.floor(l/w+1e-6),math.ceil(r/w-1e-6)-1 do
                local q=clip(clip(band,1,0,i*w+w),-1,0,-i*w)
                if #q>2 then emit(q,i*w,j*h) end
            end
        end
    end
    -- Upright and level rectangles.
    function d.front(x,X,y,Y,z,paint,light) d.face({x,Y,z},{1,0,0},{0,-1,0},{{0,0},{X-x,0},{X-x,Y-y},{0,Y-y}},paint,light) end
    function d.back(x,X,y,Y,z,paint,light) d.face({X,Y,z},{-1,0,0},{0,-1,0},{{0,0},{X-x,0},{X-x,Y-y},{0,Y-y}},paint,light or .8) end
    function d.left(x,z,Z,y,Y,paint,light) d.face({x,Y,z},{0,0,1},{0,-1,0},{{0,0},{Z-z,0},{Z-z,Y-y},{0,Y-y}},paint,light or .92) end
    function d.right(x,z,Z,y,Y,paint,light) d.face({x,Y,Z},{0,0,-1},{0,-1,0},{{0,0},{Z-z,0},{Z-z,Y-y},{0,Y-y}},paint,light or .88) end
    function d.top(x,X,z,Z,y,paint,light) d.face({x,y,z},{1,0,0},{0,0,1},{{0,0},{X-x,0},{X-x,Z-z},{0,Z-z}},paint,light or 1.04) end
    function d.under(x,X,z,Z,y,paint) d.face({x,y,Z},{1,0,0},{0,0,-1},{{0,0},{X-x,0},{X-x,Z-z},{0,Z-z}},paint,.6) end
    function d.box(x,X,y,Y,z,Z,paint,lid)
        d.front(x,X,y,Y,Z,paint,1)
        d.back(x,X,y,Y,z,paint)
        d.left(x,z,Z,y,Y,paint)
        d.right(X,z,Z,y,Y,paint)
        d.top(x,X,z,Z,Y,lid or paint)
    end
    -- A sloping sheet between a level upper edge and a level lower edge, given
    -- as {x1,x2,y,z} seen from the south, or {z1,z2,y,x} from the west or east.
    function d.slope(kind,a,b,paint,light)
        local dy,dz=b[3]-a[3],b[4]-a[4]
        local n=math.sqrt(dy*dy+dz*dz)
        local function poly(sign)
            local l,r=a[1],a[2]
            return {{0,0},{(r-l),0},{(sign>0 and b[2]-l or r-b[1]),n},{(sign>0 and b[1]-l or r-b[2]),n}}
        end
        if kind=="south" then d.face({a[1],a[3],a[4]},{1,0,0},{0,dy/n,dz/n},poly(1),paint,light)
        elseif kind=="north" then d.face({a[2],a[3],a[4]},{-1,0,0},{0,dy/n,dz/n},poly(-1),paint,light)
        elseif kind=="west" then d.face({a[4],a[3],a[1]},{0,0,1},{dz/n,dy/n,0},poly(1),paint,light)
        else d.face({a[4],a[3],a[2]},{0,0,-1},{dz/n,dy/n,0},poly(-1),paint,light) end
    end
    -- A piece of the art, {x,row,w,h}, on the corners NW, NE, SE and SW.
    function d.quad(a,b,c,e,art,light)
        local x1,y1=p.u+(u+art[1])/16,p.v+(v+art[2])/16
        local x2,y2=x1+art[3]/16,y1+art[4]/16
        local box={x1,y1,x2,y2}
        local function at(q) return p:pt(u+q[1],q[2],q[3]) end
        local A,B,C,D=at(a),at(b),at(c),at(e)
        p.m:tri(A,B,C,x1,y1,x2,y1,x2,y2,light,nil,nil,box)
        p.m:tri(A,C,D,x1,y1,x2,y2,x1,y2,light,nil,nil,box)
    end
    -- The same upright, as tall as it needs to be.
    function d.show(x,X,y,Y,z,art,light) d.quad({x,Y,z},{X,Y,z},{X,y,z},{x,y,z},art,light) end
    return d
end

-- The rows of a building's walls, with those that stand on another map, and
-- the height of each. Low walls are a little taller, to suit their doors.
local function walls(item)
    local design=designOf(item)
    local h=item.art.h or item.art[4]
    local count=h+(item.base and item.over or 0)
    if item.open and design.above then count=count+design.above-32 end
    if design.roof=="gable" then count=count-design.split+12 else count=count-math.min(design.split,h) end
    return count,item.scale or design.scale or count<=48 and 1.15 or 1
end
local eaves=2
-- How far up the view a building reaches from its foot, in pixels.
local function height(item,depth)
    local design=designOf(item)
    local count,scale=walls(item)
    local top=count*scale+eaves+(design.roof=="gable" and 0 or design.lip)
    if design.roof=="shed" or design.roof=="hip" then top=top+depth*.22 end
    return top*rise+(depth+2)*slope
end
F.height=height
-- How far back a building goes, in pixels from its front wall.
function F.depth(item)
    if item.depth then return item.depth end
    local design=designOf(item)
    if design.depth and (not item.base) then return design.depth end
    local art=item.art
    local h=(art.h or art[4])+(item.over or 0)
    if h>=160 then return 64 end
    if h>=96 then return (art.w or art[3])<96 and 56 or 64 end
    if h>=64 then return (design.roof=="flat" or design.roof=="gable") and 56 or 48 end
    return h>=48 and 40 or 28
end

-- From the camera a building also covers some ground to its north. Bring the
-- rear wall forward until doors, warps and signs there are in full view.
-- `spots` are {left,right,foot,soft} pixels. A soft one is a wall or a cliff,
-- which may lose its lower half. Neighbours in a row keep one rear edge.
function F.clear(places,spots)
    for _,o in ipairs(places) do
        local design=designOf(o)
        local south=(o.z+o.h)*16+(o.over or 0)
        local least=o.portals and 36 or o.w*o.h<=8 and not o.base and 20 or 24
        local d=F.depth(o)
        local free
        for _,s in ipairs(spots) do
            if s[3]<=o.z*16 and s[1]<(o.x+o.w)*16 and s[2]>o.x*16 then
                local room=(south-s[3])*slope+(s[4] and 8 or 0)
                if not free or room<free then free=room end
            end
        end
        if free and not design.depth then
            -- Beside an exit, walls keep to the scale of the art as well.
            if height(o,least)>free then o.scale=1 end
            while d>least and height(o,d)>free+.5 do d=d-4 end
        elseif free then
            while d>math.max(least,32) and height(o,d)>free+.5 do d=d-8 end
        end
        o.depth=math.max(least,d)
    end
    for _=1,8 do
        for _,a in ipairs(places) do
            for _,b in ipairs(places) do
                if a~=b and a.z+a.h==b.z+b.h and a.h==b.h and (a.x+a.w==b.x or b.x+b.w==a.x)
                    and designOf(a).roof==designOf(b).roof and a.depth>b.depth and a.depth-b.depth<=16 then
                    a.depth=math.max(b.depth,a.portals and 36 or 0)
                end
            end
        end
    end
end

function F.known(key) return designs[key]~=nil end

-- Walls stand on the front of the plot. `y` is the height of the eaves and
-- `profile` the underside of the roof from the front to the rear, as {z,y}.
local function body(p,d,item,b,profile)
    local art,skin=item.art,item.skin or blank
    local h=b.h
    local poly={{b.front,b.base}}
    for _,q in ipairs(profile) do poly[#poly+1]=q end
    poly[#poly+1]={b.rear,b.base}
    side(p,art,skin,b.left,poly,h+b.base/b.scale,b.scale,false,.95)
    side(p,art,skin,b.right,poly,h+b.base/b.scale,b.scale,true,.9)
    local top=profile[#profile][2]
    if top>b.base then d.back(b.left,b.right,b.base,top,b.rear,{skin[skin.fill]*8,skin.fill*8+3}) end
end

-- Relief on the front. Each frame is the art's own, brought forward a little,
-- so that seen from the front nothing is added to the sprite.
local function relief(d,item,b)
    local ink={b.left+(b.kanto and 0 or 4),b.h-6}
    for _,q in ipairs(item.marks or {}) do
        local x,row,w,h=q[2],q[3],q[4],q[5]
        local z,k=b.front,b.scale
        local top=b.base+(b.h-row)*k
        local function piece(a,r,wide,tall,out)
            local X,Y=x+a,top-r*k
            d.box(X,X+wide,Y-tall*k,Y,z,z+out,ink)
            d.show(X,X+wide,Y-tall*k,Y,z+out+.05,{x+a,row+r,wide,tall},1.04)
        end
        if q[1]=="window" then
            piece(0,0,w,1,1.2)
            piece(0,h-1,w,1,1.2)
            piece(0,1,1,h-2,1.2)
            piece(w-1,1,1,h-2,1.2)
        elseif q[1]=="door" then
            piece(0,0,w,2,2)
            piece(0,2,2,h-2,2)
            piece(w-2,2,2,h-2,2)
        else piece(0,0,w,h,1.2) end
    end
end

-- A plain dark doorway in a side wall, where the map has a warp mat against
-- it. The sprite never shows that side, so it gets no frame of its own.
local function portal(d,b,item)
    local ink={b.left+(b.kanto and 0 or 4),b.h-6}
    for _,q in ipairs(item.portals or {}) do
        local z,Z=math.max(q[2],b.rear+3),math.min(q[3],b.front-3)
        local Y=math.min(b.base+18,b.base+(b.h-designOf(item).split)*b.scale-3)
        if Z-z>=10 then
            if q[1]>0 then d.right(b.right+.15,z,Z,b.base,Y,ink,.6) else d.left(b.left-.15,z,Z,b.base,Y,ink,.6) end
        end
    end
end

-- The edge of a roof in the colours of its own front edge.
local function fascia(d,x,X,z,Z,y,lip,paint,row)
    local soffit={paint[1],row+lip-1}
    d.front(x,X,y-lip,y,Z,{paint[1],row,paint[3],lip},1.02)
    d.left(x,z,Z,y-lip,y,{paint[1],row,paint[3],lip},.92)
    d.right(X,z,Z,y-lip,y,{paint[1],row,paint[3],lip},.88)
    d.back(x,X,y-lip,y,z,{paint[1],row,paint[3],lip})
    d.under(x,X,z,Z,y-lip,soffit)
end

local roofs={}
-- The rows of the art that cover a roof `run` pixels deep. The rows before
-- `head` and from `foot` on show once, at the rear and at the front. The plain
-- rows between, `period` rows to a course, repeat to fill the rest.
local function courses(run,cover)
    local head,foot,last,span,period=cover.head,cover.foot,cover.last,cover.span,cover.period or 8
    local plain=math.max(1,math.floor((run-head-last+foot)/period+.5))*period
    local first=cover.from or head
    local out,k=head>0 and {{0,head}} or {},run/(head+plain+last-foot)
    while plain>0 do
        local n=math.min(plain,span)
        out[#out+1]={first,first+n,plain=true}
        plain=plain-n
    end
    out[#out+1]={foot,last}
    local z=0
    for _,q in ipairs(out) do
        q.z,q.Z=z,z+(q[2]-q[1])*k
        z=q.Z
    end
    return out
end
-- One sheet of roof art from the rear wall to the front eave. `up` is how far
-- it climbs to the rear. The columns `from` to `to` of the art lie in it.
local function sheet(d,g,cover,light)
    local run=g.Z-g.z
    for _,q in ipairs(courses(run,cover)) do
        local a,b=g.y+g.up*(1-q.z/run),g.y+g.up*(1-q.Z/run)
        local z,Z=g.z+q.z,g.z+q.Z
        local x,X=g.from,g.to
        if q.plain and cover.tiles then
            -- Small roofs have no plain course. The town's larger ones lend theirs.
            local n=(X-x)/8
            for i=0,n-1 do
                local t=cover.tiles[i==0 and 2 or i==n-1 and 3 or 1] or cover.tiles[1]
                d.quad({x+i*8,a,z},{x+i*8+8,a,z},{x+i*8+8,b,Z},{x+i*8,b,Z},{t[1],t[2],8,q[2]-q[1]},light)
            end
        else d.quad({x,a,z},{X,a,z},{X,b,Z},{x,b,Z},{x,q[1],X-x,q[2]-q[1]},light) end
    end
end

-- Eave to rear wall in one sheet, with the art's own borders.
function roofs.shed(p,d,item,b)
    local design,w=b.design,b.w
    local split,lip=design.split,design.lip
    local y=b.top+lip
    local z,Z=b.rear,b.front+eaves+1
    local up=b.depth*.22
    local run=Z-z
    local cover={head=8,foot=split-8,last=split-lip,span=math.max(8,split-16)}
    if split<=16 then
        cover.tiles={}
        for i,t in ipairs(item.plain or {}) do cover.tiles[i]=t and {t[1]*8-b.u-p.u*16,t[2]*8-b.v-p.v*16} end
        if not cover.tiles[1] then cover={head=5,foot=10,last=split-lip,span=5,period=5} end
    end
    sheet(d,{from=0,to=w,z=z,Z=Z,y=y,up=up},cover,1.03)
    local ink={0,split-6}
    local wall=y-lip
    d.front(0,w,wall,y,Z,{0,split-lip,w,lip},1.02)
    d.under(0,w,b.front,Z,wall,{8,split-1})
    -- The gable ends close down to the level of the eaves.
    for i,x in ipairs({0,w}) do
        local inner={i==1 and 2 or w-3,split-6}
        if i==1 then
            d.face({x,wall,z},{0,0,1},{0,-1,0},{{0,-up-lip},{run,-lip},{run,0},{0,-up}},inner,.92)
        else
            d.face({x,wall,Z},{0,0,-1},{0,-1,0},{{0,-lip},{run,-up-lip},{run,-up},{0,0}},inner,.88)
        end
    end
    d.back(0,w,wall+up,y+up,z,ink)
    body(p,d,item,b,{{b.front,wall+up*(Z-b.front)/run},{b.rear,wall+up}})
end

-- The same sheet, with the verge columns at either side folded down to the
-- eaves. `cut` marks a side that carries on past the edge of the map.
local function hipped(d,g,cover,cut)
    local w,run=g.w,g.Z-g.z
    local l,r=cut and cut[1] and 0 or 8,cut and cut[2] and w or w-8
    sheet(d,{from=l,to=r,z=g.z,Z=g.Z,y=g.y,up=g.up},cover,1.03)
    for _,q in ipairs(courses(run,cover)) do
        local a,b=g.y+g.up*(1-q.z/run),g.y+g.up*(1-q.Z/run)
        local z,Z=g.z+q.z,g.z+q.Z
        -- The top corners of the art show what is behind them. Use a plain course.
        local row=q[1]==0 and cover.head or q[1]
        local n=q[2]-q[1]
        if l>0 then d.quad({0,g.y,z},{8,a,z},{8,b,Z},{0,g.y,Z},{0,row,8,n},1) end
        if r<w then d.quad({r,a,z},{w,g.y,z},{w,g.y,Z},{r,b,Z},{r,row,8,n},.96) end
    end
    d.face({w,g.y,g.z},{-1,0,0},{0,-1,0},{{w-r,-g.up},{w-l,-g.up},{w,0},{0,0}},g.ink,.8)
    return l,r
end
function roofs.hip(p,d,item,b)
    local design,w=b.design,b.w
    local split,lip=design.split,design.lip
    local y=b.top+lip
    local z,Z=b.rear-1,b.front+eaves+1
    fascia(d,0,w,z,Z,y,lip,{0,0,w},split-lip)
    local cover={head=8,foot=split-8,last=split-lip,span=math.max(8,split-16)}
    if split<=16 then cover={head=4,foot=split-8,last=split-lip,span=4,period=4} end
    hipped(d,{w=w,z=z,Z=Z,y=y,up=b.depth*.22,ink={8,split-lip}},cover,item.cut)
    body(p,d,item,b,{{b.front,y-lip},{b.rear,y-lip}})
end

-- A level crown carried straight back, with a chequered end falling either side.
local function crown(d,g,cover)
    local w,z,Z,y=g.w,g.z,g.Z,g.y
    local wide,drop,lip=16,8,3
    local a,c=wide,w-wide
    local ink,edge={0,10},{a,g.lip,8,lip}
    sheet(d,{from=a,to=c,z=z,Z=Z,y=y,up=0},cover,1.02)
    d.front(a,c,y-lip,y,Z,{a,g.lip,c-a,lip},1.02)
    d.back(a,c,y-lip,y,z,edge)
    d.under(a,c,z,Z,y-lip,ink)
    local n=math.sqrt(wide*wide+drop*drop)
    local run=Z-z
    local chequer={2,g.chequer,12,g.lip>13 and 16 or 4}
    for _,east in ipairs({false,true}) do
        local h,s=east and c or a,east and 1 or -1
        local down={s*wide/n,-drop/n,0}
        local poly={{0,0},{run,0},{run,n},{0,n}}
        if east then d.face({h,y,Z},{0,0,-1},down,poly,chequer,1)
        else d.face({h,y,z},{0,0,1},down,poly,chequer,1.02) end
        -- The front edge steps down with the end, a row for every two columns.
        for k=0,lip-1 do
            local paint={a+4,g.lip+k}
            if east then d.face({c,y-k,Z},{1,0,0},{0,-1,0},{{0,0},{wide,drop},{wide,drop+1},{0,1}},paint,1.02)
            else d.face({0,y-k,Z},{1,0,0},{0,-1,0},{{0,drop},{wide,0},{wide,1},{0,drop+1}},paint,1.02) end
        end
        if east then
            d.right(w,z,Z,y-drop-lip,y-drop,edge)
            d.face({w,y,z},{-1,0,0},{0,-1,0},{{0,drop},{wide,0},{wide,lip},{0,drop+lip}},ink,.8)
        else
            d.left(0,z,Z,y-drop-lip,y-drop,edge)
            d.face({a,y,z},{-1,0,0},{0,-1,0},{{0,0},{wide,drop},{wide,drop+lip},{0,lip}},ink,.8)
        end
    end
end

function roofs.gable(p,d,item,b)
    local design,w,h=b.design,b.w,b.h
    local split=design.split
    local T=split-11
    -- The first rows of the wall hide under the eaves.
    local low=b.base+(h-T-3)*b.scale+eaves
    local z,Z=b.rear-1,b.front+eaves
    local cover=T>13 and {head=8,foot=24,last=29,span=16} or {head=5,foot=9,last=13,span=4,period=4}
    if design.tiers then
        -- The upper tier ends in its own edge, one course above the lower one.
        local step=Z-21
        crown(d,{w=w,z=z,Z=step,y=low+6,chequer=9,lip=29},cover)
        crown(d,{w=w,z=step-4,Z=Z,y=low+3,chequer=33,lip=T},{head=0,foot=48,last=53,span=16,from=32})
    else crown(d,{w=w,z=z,Z=Z,y=low+3,chequer=9,lip=T},cover) end
    -- The gable: the wall art up to the underside of the roof.
    local foot=b.base+(h-split)*b.scale
    local cheek=16
    local function fall(x) return math.max(0,(cheek-x)/2,(x-w+cheek)/2) end
    local tall=low-foot
    local poly={}
    for _,x in ipairs({5,cheek,w-cheek,w-5}) do poly[#poly+1]={x,fall(x)/b.scale} end
    local count=tall/b.scale
    poly[#poly+1]={w-5,count}
    poly[#poly+1]={5,count}
    d.face({0,low,b.front},{1,0,0},{0,-b.scale,0},poly,{0,split-count,w,count},1.04)
    if h>split then
        local knots={{split,0},{h,0}}
        -- A narrow roof runs between the two floors of the taller houses.
        if h-split==24 then knots={{split,0},{split+5,3.5},{split+8,3.5},{split+8,0},{h,0}} end
        F.fold(p,item.art,knots,{front=b.front,base=b.base,scale=b.scale,body=true})
    end
    d.back(5,w-5,b.base,low-fall(5),b.rear,{8,h-9})
    body(p,d,item,b,{{b.front,low-fall(5)},{b.rear,low-fall(5)}})
end

-- A level deck, exactly as the art draws it. Nothing stands on it.
function roofs.flat(p,d,item,b)
    local design,w=b.design,b.w
    local split,lip=design.split,design.lip
    local z,Z=b.rear-1,b.front+eaves+1
    local y=b.top+math.max(lip,2)
    if split>0 then
        -- The slate roofs start three columns in from the edge of the plot.
        local x=b.kanto and 3 or 0
        local X=w-x
        fascia(d,x,X,z,Z,y,lip,{x,0,X-x},split-lip)
        sheet(d,{from=x,to=X,z=z,Z=Z,y=y,up=0},{head=8,foot=split-8,last=split-lip,span=split-16},1.03)
    else
        local c=design.paint
        local x,X=math.max(0,b.left-2),math.min(w,b.right+2)
        d.box(x,X,b.top,y,z,Z,c.ink)
        d.under(x,X,z,Z,b.top,c.ink)
        d.top(x+1,X-1,z+1,Z-1,y+.1,c.pale,1.03)
    end
    body(p,d,item,b,{{b.front,b.top},{b.rear,b.top}})
end

-- The lower half of a building whose roof is on the map to the north.
function roofs.walls(p,d,item,b)
    if item.open then return body(p,d,item,b,{{b.front,b.top-eaves},{b.rear,b.top-eaves}}) end
    local c=b.kanto and {ink={5,8},pale={10,b.h-3}} or {ink={7,b.h-5},pale={1,8}}
    local saved=b.design
    b.design={roof="flat",split=0,lip=0,paint=c}
    b.top=b.top-eaves
    roofs.flat(p,d,item,b)
    b.design=saved
end

-- A tower on eaves of its own: ground floor, then a ledge, a short skirt and a
-- wall for every storey, all from the rows that draw them.
function roofs.pagoda(p,d,item,b)
    local h,k=b.h,b.scale
    local first=b.design.cap or 0
    local z,Z=b.rear+4,b.front-3
    local pale={24,h-14}
    F.fold(p,item.art,{{h-16,0},{h,0}},{front=Z,scale=k,body=true})
    local y=16*k
    d.box(11,53,0,y,z,Z-.1,pale)
    local planks={24,h-24,16,4}
    for row=h-32,first,-16 do
        -- The ledge, four rows tall, stands a pixel or so out all round.
        local top=y+4*k
        d.box(0,64,y,top,z-1.5,Z+1.5,{16,row+12,32,4},{24,h-20})
        d.under(0,64,z-1.5,Z+1.5,y,{24,h-20})
        d.show(0,64,y,top,Z+1.55,{0,row+12,64,4},1.03)
        -- The skirt leans back from it to the wall.
        local wall=top+4*k
        d.quad({2,wall,Z},{62,wall,Z},{62,top,Z+1},{2,top,Z+1},{2,row+8,60,4},1.02)
        d.slope("west",{z,Z,wall,2},{z-1,Z+1,top,0},planks,.95)
        d.slope("east",{z,Z,wall,62},{z-1,Z+1,top,64},planks,.9)
        y=wall+8*k
        d.show(2,62,wall,y,Z,{2,row,60,8},1)
        d.back(2,62,top,y,z,pale)
        d.left(2,z,Z,wall,y,{16,row,32,8})
        d.right(62,z,Z,wall,y,{16,row,32,8})
    end
    local up=b.depth*.22
    if first>0 then
        fascia(d,0,64,z-3,Z+3,y+3,3,{0,0,64},29)
        hipped(d,{w=64,z=z-3,Z=Z+3,y=y+3,up=up,ink={8,28}},{head=8,foot=24,last=29,span=16})
    else
        -- This one runs off the top of the map. Its planks and ledge close it.
        fascia(d,0,64,z-3,Z+3,y+4,4,{0,0,64},12)
        local run=Z-z+6
        local n=math.sqrt(run*run+up*up)
        d.face({0,y+4+up,z-3},{1,0,0},{0,-up/n,run/n},{{8,0},{56,0},{56,n},{8,n}},{20,8,24,2},1.03)
        for i,x in ipairs({0,56}) do
            local a,c=i==1 and 0 or up,i==1 and up or 0
            d.quad({x,y+4+a,z-3},{x+8,y+4+c,z-3},{x+8,y+4,Z+3},{x,y+4,Z+3},{i==1 and 0 or 56,5,8,1},.98)
        end
        d.face({64,y+4,z-3},{-1,0,0},{0,-1,0},{{8,-up},{56,-up},{64,0},{0,0}},{24,12},.8)
    end
end

-- The shaft, the lamp gallery on its brown brackets, and the roof.
function roofs.lighthouse(p,d,item,b)
    local x,X=3,61
    local z,Z=b.rear,b.front
    local ink={0,10}
    F.fold(p,item.art,{{64,0},{224,0}},{front=Z,scale=1,body=true})
    local poly={{Z,0},{Z,160},{z,160},{z,0}}
    side(p,item.art,item.skin or blank,x,poly,224,1,false,.95)
    side(p,item.art,item.skin or blank,X,poly,224,1,true,.9)
    d.back(x,X,0,160,z,{9,66})
    d.box(1,63,160,188,z-2,Z+2,{8,36,48,28})
    d.front(1,63,160,188,Z+2.05,{1,36,62,28},1.03)
    d.under(1,63,z-2,Z+2,160,ink)
    fascia(d,0,64,z-4,Z+4,195,7,{0,0,64},29)
    hipped(d,{w=64,z=z-4,Z=Z+4,y=195,up=b.depth*.22,ink={8,28}},{head=8,foot=24,last=29,span=16})
end

-- The burnt pagoda: the charred floor as drawn, on its ledge and ground floor.
function roofs.ruin(p,d,item,b)
    local x,X=6,58
    local z,Z=b.rear,b.front
    local y=16*b.scale
    F.fold(p,item.art,{{40,0},{56,0}},{front=Z-2,scale=b.scale,body=true})
    d.box(11,53,0,y,z+4,Z-2.1,{40,43})
    d.box(x,X,y,y+7,z,Z,{10,33,40,7},{12,33})
    d.front(x,X,y,y+7,Z+.05,{x,33,X-x,7},1.02)
    d.under(x,X,z,Z,y,{12,33})
    d.quad({x,y+7.05,z},{X,y+7.05,z},{X,y+7.05,Z},{x,y+7.05,Z},{x,0,X-x,33},1)
end

-- The flat tops take the dark steel of the girders, the bar across row 17.
function roofs.radio(p,d,item,b)
    F.fold(p,item.art,{{0,0},{b.h,0}},{front=b.front,depth=b.depth,scale=1,cap=function(l,r,z,Z,y)
        d.top(l,r,z,Z,y,{12,17},1)
    end})
end

function roofs.battle(p,d,item,b)
    local z,Z=b.rear,b.front
    local h=b.h
    -- The wings stop at the foot of the pale deck and the bay runs to the top.
    F.fold(p,item.art,{{24,0},{h,0}},{front=Z,depth=b.depth,scale=1,open=true,bays={{54,106,4}}})
    local y=h-24
    -- The deck as drawn at the front, and its plain rows on to the rear.
    for _,x in ipairs({1,106}) do
        d.top(x,x+53,z,Z-20,y+.1,{x,5,53,4},1.03)
        d.top(x,x+53,Z-20,Z,y+.1,{x,4,53,20},1.03)
    end
    d.top(54,106,z,z+14,y+.1,{20,10,8,4},1.03)
    d.back(1,159,y-6,y+.1,z,{20,26})
    local near,far,glass=Z+4,z+14,{100,8}
    d.front(54,106,y,h,near,{54,0,52,24},1.05)
    d.left(54,far,near,y,h,glass)
    d.right(106,far,near,y,h,glass)
    d.back(54,106,y,h,far,glass)
    d.top(54,106,far,near,h,{58,6},1.05)
end

local landmarks={lighthouse=true,pagoda=true,ruin=true,radio=true,battle=true}
function F.draw(p,item)
    local design=designOf(item)
    local art=item.art
    local u,v=art.x or art[1] or 0,art.y or art[2] or 0
    local w,h=art.w or art[3],art.h or art[4]
    local count,scale=walls(item)
    local base=item.base and item.over*scale or 0
    local depth=F.depth(item)
    local front=v+h+(item.over or 0)
    -- From here on z is measured from the top of the crop.
    local b={design=design,u=u,v=v,w=w,h=h,scale=scale,base=base,depth=depth,front=front-v,rear=front-v-depth}
    local offset=setmetatable({},{__index=p})
    offset.pt=function(_,x,y,z) return p:pt(x,y,z+v) end
    local d=pen(offset,u,v)
    if landmarks[design.roof] then return roofs[design.roof](offset,d,item,b) end
    local runs=rows(art,w,h)
    local wall=runs[math.min(h-1,(design.split<h and design.split or 0)+(design.roof=="gable" and h>design.split and 2 or 4))][1]
    b.kanto=design.roof=="flat" and not design.johto or design.roof=="gable" or wall and wall[1]==5
    b.left=design.split<h and wall and wall[1] or b.kanto and 5 or 3
    b.right=design.split<h and wall and wall[2] or w-b.left
    if design.split>=h then b.left,b.right=b.kanto and 5 or 3,w-(b.kanto and 5 or 3) end
    -- Lift the eaves clear of the first row of the wall.
    b.top=(count*scale)+eaves
    roofs[design.roof](offset,d,item,b)
    if design.split<h and design.roof~="gable" then
        F.fold(offset,art,{{design.split,0},{h,0}},{front=b.front,scale=scale,body=true})
        d.front(b.left,b.right,(h-design.split)*scale,(h-design.split)*scale+(item.open and 0 or eaves),b.front,
            {b.left+3,design.split},1.04)
    end
    if design.split<h then
        relief(d,item,b)
        portal(d,b,item)
    end
end

-- Windows, doors and signs are found by their tiles, so repeated houses have
-- the same relief as the listed ones.
local function set(...)
    local s={}
    for _,k in ipairs({...}) do s[k]=true end
    return s
end
local johtoMarks={window=set(38),door={[55]=true,[39]="old"},sign=set(8,9,24,25,35,36)}
local marked={
    TILESET_JOHTO=johtoMarks,TILESET_BATTLE_TOWER_OUTSIDE=johtoMarks,
    TILESET_JOHTO_MODERN={window=set(38),door={[55]=true},sign=set(8,9,24,25,35,36)},
    TILESET_KANTO={window=set(10,50),door={[11]=true},sign=set(66,67,68,69,47,63)}
}
local function marks(f,o)
    local T=marked[f.g.tileset]
    local art=o.art
    local top,left=art.y or art[2] or 0,art.x or art[1] or 0
    if not T or top%8~=0 or left%8~=0 then return end
    local X,Z=o.x*2+left/8,o.z*2+top/8
    local w,h=(art.w or art[3])/8,(art.h or art[4])/8
    local out={}
    for z=0,h-1 do
        local x=0
        while x<w do
            local t=f.tile(X+x,Z+z)
            local kind=T.window[t] and "window" or T.sign[t] and "sign"
            if T.door[t] and z==h-2 then
                out[#out+1]={"door",x*8,z*8,16,16}
                x=x+2
            elseif kind then
                local n=1
                while x+n<w and T[kind][f.tile(X+x+n,Z+z)] and (kind=="window" or n<2) do n=n+1 end
                out[#out+1]={kind,x*8,z*8,n*8,8}
                x=x+n
            else x=x+1 end
        end
    end
    return out
end
-- The plain course of a town's larger roofs: the tiles in the middle and at
-- either edge, in tiles from the corner of the map.
local roofTileIds={[14]=1,[13]=2,[15]=3}
local function roofTile(f)
    if f.roofTile==nil then
        f.roofTile=false
        if marked[f.g.tileset] and f.g.tileset~="TILESET_KANTO" then
            local found,seen={},0
            local tiles,fw=f.tiles,f.w
            for i=0,fw*f.h-1 do
                local n=roofTileIds[tiles[i]]
                if n and not found[n] then
                    found[n]={i%fw,math.floor(i/fw)}
                    seen=seen+1
                    if seen==3 then break end
                end
            end
            if found[1] then f.roofTile={found[1],found[2] or found[1],found[3] or found[1]} end
        end
    end
    return f.roofTile or nil
end
-- A hipped roof at the edge of the map carries on past it.
local function cuts(g,o)
    if designOf(o).roof~="hip" then return end
    local left,right=o.x<=0,o.x+o.w>=g.w
    return (left or right) and {left,right} or nil
end
-- Warps against a side wall open into the building: {side,z,Z} from its top.
local function portals(g,o)
    local out
    for _,s in ipairs({{-1,o.x-1},{1,o.x+o.w}}) do
        local first,last
        for z=o.z,o.z+o.h-1 do
            local c=g:cell(s[2],z)
            if c and c.warp and c.coll~=0x71 and c.coll~=0x79 then
                first=first or z
                last=z
            end
        end
        if first then
            out=out or {}
            local top=o.art.y or o.art[2] or 0
            out[#out+1]={s[1],(first-o.z)*16-top+1,(last-o.z+1)*16-top-1}
        end
    end
    return out
end

-- Windows, doors and signs belong to the front. A door fills two tiles
-- each way from its marked corner.
local function fitting(f,x,z)
    local T=marked[f.g.tileset]
    if not T then return false end
    local t=f.tile(x,z)
    if T.window[t] or T.sign[t] then return true end
    for i=x-1,x do
        for j=z-1,z do if T.door[f.tile(i,j)] then return true end end
    end
    return false
end

-- Choose the commonest plain inner tile of each course to pave the sides
-- with. A course without one takes the commonest of the whole wall.
local function skin(f,o)
    local art=o.art
    local top=art.y or art[2] or 0
    local shape=designOf(o)
    if top%8~=0 or (art.x or art[1] or 0)%8~=0 then return end
    local out,total={fill=0},{}
    local w,h=art.w or art[3],art.h or art[4]
    local first,last=(shape.split or 0)/8,h/8-1
    local runs=rows(art,w,h)
    for pass=1,2 do
        for c=first,last do
            local count,best={},nil
            for x=1,w/8-2 do
                local solid=false
                for _,q in ipairs(runs[c*8+4]) do solid=solid or q[1]<x*8 and q[2]>x*8+8 end
                local X,Z=o.x*2+(art.x or art[1] or 0)/8+x,o.z*2+top/8+c
                local t=solid and not fitting(f,X,Z) and f.tile(X,Z)
                if t then count[t]=(count[t] or 0)+1 end
                if not t then best=best
                elseif pass==1 then total[t]=(total[t] or 0)+1
                elseif not best or count[t]>count[best] or count[t]==count[best] and total[t]>total[best] then
                    best,out[c]=t,x
                end
            end
            if pass==2 and best and (not out.tile or total[best]>total[out.tile]) then out.fill,out.tile=c,best end
        end
    end
    if first>last then return end
    return out
end

local function door(c)
    return c and (c.door or c.coll==0x71 or c.coll==0x79)
end
-- The share of a cell hidden behind the drawn elevation.
local function ink(item,runs,x,z)
    local art=item.art
    local l,t=x*16-(art.x or art[1] or 0),z*16-(art.y or art[2] or 0)
    local count=0
    for y=t,t+15 do
        for _,r in ipairs(runs[y] or {}) do count=count+math.max(0,math.min(l+16,r[2])-math.max(l,r[1])) end
    end
    return count/256
end
local function whole(o)
    return {0,0,o.w*16,o.h*16,x=0,y=0,w=o.w*16,h=o.h*16}
end

-- Accept a facade only over solid cells, with a real door in it.
local function fits(g,o)
    local art=o.art
    local runs=rows(art,art.w or art[3],art.h or art[4])
    local entrance=false
    for z=0,o.h-1 do
        for x=0,o.w-1 do
            local c=g:cell(o.x+x,o.z+z)
            if not c then return false end
            if c.warp and door(c) then entrance=true
            elseif c.warp and ink(o,runs,x,z)>0 then return false
            -- The Battle Tower's front steps lie on its last row of cells.
            elseif (c.walkable or c.water) and ink(o,runs,x,z)>(z==o.h-1 and .75 or .25) then return false end
        end
    end
    return entrance
end

-- Tile corners of the repeated doorless houses. `left` and `right` hold the
-- edge columns of the roof, `eave` its last row and `foot` the last wall row.
-- Bands for the walls alone, or with the raking ends of a Kanto roof.
local function lower(inset)
    return function(w,h,split)
        if split<h then return {{split,h,inset,w-inset}} end
    end
end
local function hips(w,h,split)
    local spans={}
    for y=0,7 do spans[y+1]={y,y+1,15-2*y,w-15+2*y} end
    if split<h then spans[9]={split,h,5,w-5} end
    return spans
end
local pitched={from=16,to=18,over=17,eave=10,foot=1,right={12,22},lip=2,mask=lower(3)}
-- Gatehouses pair the tiled roof with the walls of an ordinary house.
local function gatehouse(over) return {from=49,to=52,over=over,eave=81,foot=1,right={84,22},lip=4,roof="hip",mask=lower(3)} end
local johto={pitched,gatehouse(54),{from=49,to=52,over=83,eave=81,foot=151,lip=4,roof="hip",mask=lower(3)}}
local annexes={
    TILESET_JOHTO=johto,TILESET_JOHTO_MODERN={pitched,gatehouse(50)},TILESET_BATTLE_TOWER_OUTSIDE={pitched},
    TILESET_KANTO={
        {from=76,to=77,over=78,eave=92,foot=29,right={93,60},tall=96,lip=3,roof="flat",mask=function(w,h,split)
            return {{0,split,3,w-3},{split,h,5,w-5}}
        end},
        {from=5,to=9,over=7,eave=37,foot=29,roof="gable",mask=hips}
    },
    TILESET_PARK={{from=16,to=18,over=17,eave=48,foot=80,lip=2,mask=lower(2)}},
    TILESET_FOREST={{from=16,to=18,over=17,eave=48,foot=51,lip=2,mask=lower(2)}}
}

local function outline(f,a,x,z)
    if x%2~=0 or z%2~=0 then return end
    -- A front cut by the west edge is followed down its right side.
    local west=x==0 and a.right and f.tile(0,z)==a.over and f.tile(0,z-1)~=a.over
    if not west and f.tile(x,z)~=a.from then return end
    local right=x+1
    while f.tile(right,z) and f.tile(right,z)~=a.to do
        local t=f.tile(right,z)
        if t==a.from or not (t==a.over or a.from==5 and (t>=6 and t<=8 or t==83)) then return end
        right=right+1
    end
    -- A front cut by the east edge continues on the next map.
    local east=right==f.w and a.roof~="gable"
    if east and west then return end
    if east then right=right-1 end
    if not east and f.tile(right,z)~=a.to or (right-x)%2==0 or right-x<3 then return end
    local eave,foot
    local column,under,base=x,a.eave,a.foot
    if west then column,under,base=right,a.right[1],a.right[2] end
    for row=z,f.h-1 do
        local t=f.tile(column,row)
        if row>z and t==a.from then return end
        if t==under then eave=row+1 end
        if eave and row>=eave and t==base then foot=row+1 break end
    end
    local tall=not foot and eave and f.h-eave>4
    if not eave or tall and not a.tall then return end
    -- A roof cut by the map edge continues in the walls drawn on the next map.
    return right-x+1,(foot or f.h)-z,eave-z,not foot and (tall and a.tall or eave==f.h and 32 or 16),west,east
end

-- Repeated houses and gates that have a whole outline but no rule. Every
-- other cell must be a wall, so roads, water and loose doors stay painted.
local function filler(f,used,out)
    local g=f.g
    for _,a in ipairs(annexes[g.tileset] or {}) do
        for z=0,f.h-1,2 do
            for x=0,f.w-1,2 do
                local w,h,split,missing,west,east=outline(f,a,x,z)
                if w and h%2==0 then
                    local o={key="annex",x=x/2,z=z/2,w=w/2,h=h/2}
                    local clear=true
                    for j=o.z,o.z+o.h-1 do
                        for i=o.x,o.x+o.w-1 do
                            local c=g:cell(i,j)
                            -- Locked houses have a door and no warp. Nobody can
                            -- step on a warp that is inside a wall.
                            local entry=c and door(c) and j==o.z+o.h-1
                            if used[j*g.w+i] or not c or not entry and (c.walkable or c.water or door(c)) then
                                clear=false
                            end
                        end
                    end
                    if clear then
                        o.art=whole(o)
                        o.art.spans=a.mask(w*8,h*8,split*8)
                        for _,s in ipairs(o.art.spans or {}) do
                            if west then s[3]=0 end
                            if east then s[4]=w*8 end
                        end
                        local rule=a.roof=="gable" and gable or a.roof=="hip" and hip or a.roof=="flat" and flat or shed
                        o.design=rule(split*8,a.lip)
                        -- The museum's roof is drawn in two tiers.
                        if a.roof=="gable" and split==8 then o.design.tiers=32 end
                        if missing then
                            o.over,o.base=missing,missing
                        end
                        out[#out+1]=o
                        for j=o.z,o.z+o.h-1 do
                            for i=o.x,o.x+o.w-1 do used[j*g.w+i]=true end
                        end
                    end
                end
            end
        end
    end
end

-- Choose buildings: the largest complete elevation first, then shorter
-- fronts, and finally doorless neighbours. Returns placements in map order.
function F.place(f,matches)
    local g=f.g
    local list,used,out={},{},{}
    for i,o in ipairs(matches or {}) do
        if o.building and o.w and o.h then
            local copy={key=o.key,x=o.x,z=o.z,w=o.w,h=o.h,builder=o.builder,order=i,art=o.art or whole(o)}
            list[#list+1]=copy
        end
    end
    table.sort(list,function(a,b)
        if a.w*a.h~=b.w*b.h then return a.w*a.h>b.w*b.h end
        return a.order<b.order
    end)
    for _,o in ipairs(list) do
        local free=true
        for z=o.z,o.z+o.h-1 do
            for x=o.x,o.x+o.w-1 do free=free and not used[z*g.w+x] end
        end
        if free and fits(g,o) then
            -- The rest of this front stands on the map to the north.
            o.open=o.z==0 and g.def and g.def.connections and g.def.connections.north~=nil or false
            out[#out+1]=o
            for z=o.z,o.z+o.h-1 do
                for x=o.x,o.x+o.w-1 do used[z*g.w+x]=true end
            end
        end
    end
    filler(f,used,out)
    for _,o in ipairs(out) do
        o.skin=skin(f,o)
        o.marks=marks(f,o)
        o.plain=roofTile(f)
        o.portals=portals(g,o)
        o.cut=cuts(g,o)
        o.depth=F.depth(o)
    end
    table.sort(out,function(a,b)
        if a.z+a.h~=b.z+b.h then return a.z+a.h<b.z+b.h end
        return a.x<b.x
    end)
    return out,used
end
return F
