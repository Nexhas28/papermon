local _,module=...
local Mesh=module("mesh")
local Rocks=module("crystal_rocks")
local Elevation=module("crystal_elevation")
local Shores=module("crystal_shores")
local Ruins=module("crystal_ruins")
local Objects=module("catalogue_objects_b")
local slope=Mesh.caveDepth/Mesh.caveRise
local Caves={}

local function ground(px) return px end

-- Each 8px tile stores its west edge (north, south), followed by its
-- east edge when different. Water and ordinary floors share both edges.
-- Leave a small crest on the live waterfall as it descends to the pool.
local low=Shores.low/16
local flat,pool,pit={0,0},{low,low},{-4/16,-4/16}
local falls={{low,low+2/16},{low+2/16,low}}
-- A surfable cell may include a dry stone corner or a half-cell shore.
local bankArt={[10]=true,[11]=true,[21]=true,[23]=true,[37]=true,[38]=true,[39]=true}
local function bed(m,beds,g,c,x,z,level,drop)
    local wave=falls
    if drop then
        local mid=low+(level+2)/16
        wave={{low+drop[1]/16,mid},{mid,low+drop[2]/16}}
    end
    for j=0,1 do
        for i=0,1 do
            local tile=c.tiles[1+i+2*j]
            local h=c.pit and pit or c.waterfall and wave[j+1] or bankArt[tile] and flat or pool
            if not drop and level~=0 then h={h[1]+level/16,h[2]+level/16} end
            local u,v=x+i/2,z+j/2
            m:quad({u,h[1],v},{u+.5,h[1],v},{u+.5,h[2],v+.5},{u,h[2],v+.5},u,v,.5,.5,1)
            beds[(z*2+j)*g.w*2+x*2+i]=h
        end
    end
end

-- Split a sloping edge wherever it enters a new eight-pixel band.
-- Otherwise clipping just the endpoints leaves gaps along the slope.
local function crossing(a,b)
    if a==b then return end
    local y=(math.floor(math.min(a,b)*2+1e-7)+1)/2
    if y<math.max(a,b)-1e-7 then return (y-a)/(b-a) end
end

-- Emit each change in height once, facing the lower tile. A waterfall
-- against still water needs a triangle, not a quad with one collapsed end.
-- Map each eight pixels of exposed height to one tile. A partial band
-- takes only the corresponding rows, even along the sides of the stairs.
local function join(m,g,x,z,X,Z,a,b,p,q)
    if a==p and b==q then return end
    if (a-p)*(b-q)<0 then
        local t=(a-p)/(a-p+q-b)
        local u,v,h=x+(X-x)*t,z+(Z-z)*t,a+(b-a)*t
        join(m,g,x,z,u,v,a,h,p,h)
        join(m,g,u,v,X,Z,h,b,h,q)
        return
    end
    local cut=crossing(a,b) or crossing(p,q)
    if cut then
        local u,v=x+(X-x)*cut,z+(Z-z)*cut
        local top,bottom=a+(b-a)*cut,p+(q-p)*cut
        join(m,g,x,z,u,v,a,top,p,bottom)
        join(m,g,u,v,X,Z,top,b,bottom,q)
        return
    end
    if a<p or b<q then
        x,z,X,Z=X,Z,x,z
        a,b,p,q=q,p,b,a
    end
    local du,dv=0,0
    if X==x then du=Z>z and 1 or -1 else dv=x>X and 1 or -1 end
    if x+du*.5<0 or x+du*.5>g.w or z+dv*.5<0 or z+dv*.5>g.h then du,dv=-du,-dv end
    local y=math.floor(math.min(p,q)*2)/2
    while y<math.max(a,b) do
        local A,B=math.max(y,math.min(y+.5,a)),math.max(y,math.min(y+.5,b))
        local D,C=math.min(A,math.max(y,p)),math.min(B,math.max(y,q))
        local nw,se={x,A,z},{X,C,Z}
        local s,t=x+du*(A-y),z+dv*(A-y)
        local S,T=X+du*(C-y),Z+dv*(C-y)
        m:tri(nw,{X,B,Z},se,s,t,X+du*(B-y),Z+dv*(B-y),S,T,.86)
        m:tri(nw,se,{x,D,z},s,t,S,T,x+du*(D-y),z+dv*(D-y),.86)
        y=y+.5
    end
end

local function banks(m,g,beds)
    local wet=g.waterBorder
    local y=(g.caveBorder or 0)/16
    if not wet and y==0 and not next(beds) then return end
    local w,h,border=g.w*2,g.h*2,wet and pool or {y,y}
    local function at(x,z)
        if x<0 or z<0 or x>=w or z>=h then return border end
        return beds[z*w+x] or flat
    end
    for z=0,h do
        for x=0,w do
            local t=at(x,z)
            if x<w then
                local north=at(x,z-1)
                -- A stair already owns its front face. Only close a
                -- remaining drop, such as a shore at the foot of a flight.
                local a=north.dropTo or north[2]
                local b=north[4] or a
                local p,q=t[1],t[3] or t[1]
                if a~=p or b~=q then join(m,g,x/2,z/2,(x+1)/2,z/2,a,b,p,q) end
            end
            if z<h then
                local west=at(x-1,z)
                local p,q=west[3] or west[1],west[4] or west[2]
                if t.dropTo or west.dropTo then
                    local u,v=x/2,z/2
                    local a=t.dropTo and t[1] or (t[1]+t[2])/2
                    local b=west.dropTo and p or (p+q)/2
                    join(m,g,u,v,u,v+.25,t[1],a,p,b)
                    join(m,g,u,v+.25,u,v+.5,t.dropTo and t[2] or a,t[2],west.dropTo and q or b,q)
                elseif t[1]~=p or t[2]~=q then join(m,g,x/2,z/2,x/2,(z+1)/2,t[1],t[2],p,q) end
            end
        end
    end
end

-- The lower half of a steep south face shows two courses of rock. Split
-- it halfway down, including the triangular ends at the corner creases.
-- The side faces keep their original UVs throughout.
local function facet(m,a,b,c)
    local u,v=a[3],c[3]
    if a[2]==b[2] and math.abs(a[2]-c[2])>.5 and (u-v)*(a[2]-c[2])<0 then
        local y,z=(a[2]+c[2])*.5,(u+v)*.5
        local p,q={(a[1]+c[1])*.5,y,z},{(b[1]+c[1])*.5,y,z}
        m:tri(a,b,q,a[1],u,b[1],u,q[1],v,1)
        m:tri(a,q,p,a[1],u,q[1],v,p[1],v,1)
        m:tri(p,q,c,p[1],u,q[1],u,c[1],v,1)
    else
        m:tri(a,b,c,a[1],u,b[1],u,c[1],v,1)
    end
end

local function hillside(m,beds,g,x,z,shape,mirror,top)
    local step=mirror and -1 or 1
    local rise=Elevation.rise/16
    local foot=top-rise
    for j=0,1 do
        for i=0,1 do
            local k=3*j+(mirror and 3-i or 1+i)
            local a,b=foot+rise*shape[k],foot+rise*shape[k+step]
            local d,c=foot+rise*shape[k+3],foot+rise*shape[k+3+step]
            local u,v=x+i/2,z+j/2
            local r,s=u+.5,v+.5
            beds[(2*z+j)*2*g.w+2*x+i]={a,d,b,c}
            local A,B,C,D={u,a,v},{r,b,v},{r,c,s},{u,d,s}
            if a+c==b+d and a-d<=.5 then
                m:quad(A,B,C,D,u,v,.5,.5,1)
            elseif mirror then
                facet(m,A,B,C)
                facet(m,C,D,A)
            else
                facet(m,A,B,D)
                facet(m,C,D,B)
            end
        end
    end
end

local function surface(m,beds,g,x,z,y)
    m:floor(x,z,1,1,y)
    if y==0 then return end
    local h={y,y}
    for j=0,1 do
        local k=(2*z+j)*2*g.w+2*x
        beds[k],beds[k+1]=h,h
    end
end

-- Each four-row stripe in Crystal has two light rows on top and two
-- dark rows on the riser. Fold it once, starting flush with the landing.
local function staircase(m,beds,g,x,z,flight,continuation)
    local top,rise=flight.top/16,flight.rise/16
    -- On a double flight the leftmost source columns are the shadow
    -- against the wall. Continue the plain stone across the centre.
    local u,width=x,1
    if continuation then u,width=x+.5,.5 end
    for i=0,3 do
        local v,y=z+i/4,top-i*rise
        local edge=v+.25
        m:quad({x,y,v},{x+1,y,v},{x+1,y,edge},{x,y,edge},u,v,width,.125,1,nil,5)
        m:quad({x,y,edge},{x+1,y,edge},{x+1,y-rise,edge},{x,y-rise,edge},u,v+.125,width,.125,1)
        if i%2==0 then
            local k=(2*z+i/2)*2*g.w+2*x
            local h={y,y-rise,dropTo=y-2*rise}
            beds[k],beds[k+1]=h,h
        end
    end
end

-- The host projects the foot at the bottom of its cell and draws the
-- shoes four screen pixels above it. Locate that contact on the actual
-- tread, easing over each nosing. The camera follows a continuous grade.
local footInset=4/Mesh.caveDepth
local function sample(w,h,levels,steps,actor)
    if not levels or not next(levels) then return end
    local blend=Shores.interpolate(w,h,levels)
    if not steps or not next(steps) then return blend end
    return function(wx,wz)
        local z=math.floor(wz/16)-1
        local k=z*w+math.floor(wx/16)
        if not steps[k] then
            k,z=k+w,z+1
            if not steps[k] then return blend(wx,wz) end
        end
        local flight=steps[k]
        local pos=wz-z*16
        if not actor then
            local t=math.max(0,math.min(1,(pos-8)/16))
            return flight.top+(flight.bottom-flight.top)*t
        end
        local contact=pos-footInset
        local i=math.max(0,math.min(3,math.floor((contact-2)/4)))
        local t=math.max(0,math.min(1,.5+(contact-(i+1)*4)/2.5))
        local y=flight.top-i*flight.rise
        -- The last rise also meets the surf height where the flight
        -- ends in water. All the upper treads remain at stone height.
        local nextY=i==3 and (levels[k+w] or 0) or y-flight.rise
        return y+(nextY-y)*t*t*(3-2*t)
    end
end

local function stone(base,front,beds,g,c,heights)
    local x,z=c.x,c.z
    local strip=Rocks.ledge(g,c)
    if strip then
        -- Only the far eight pixels are raised. The adjacent walkable
        -- takeoff and landing stay level throughout the host's jump arc.
        local ridge={Elevation.lip/16,Elevation.lip/16}
        for i=0,3 do
            local u,v=x+(i%2)/2,z+math.floor(i/2)/2
            local h=strip[i+1] and ridge or flat
            beds[v*4*g.w+u*2]=h
            base:floor(u,v,.5,.5,h[1])
        end
    elseif not Rocks.outcrop(front,g,c) then
        local shape,mirror,top=Rocks.slope(g,c,heights)
        if shape then return hillside(front,beds,g,x,z,shape,mirror,top) end
        -- A wall is the edge of its plateau. Carry the adjacent shelf
        -- out to the face, including corners on the higher landings.
        local k=z*g.w+x
        local y=math.max(Elevation.rise,heights[k-g.w] or 0,heights[k+g.w] or 0,
            x>0 and heights[k-1] or 0,x+1<g.w and heights[k+1] or 0)
        -- Corner drawings include a quadrant of ordinary low floor.
        if g.tilesetId~=29 and (c.tiles[1]==1 or c.tiles[2]==1) then
            for i,tile in ipairs(c.tiles) do
                local u,v=x+((i-1)%2)/2,z+math.floor((i-1)/2)/2
                local h=tile==1 and 0 or y/16
                front:floor(u,v,.5,.5,h)
                beds[v*4*g.w+u*2]={h,h}
            end
        else
            surface(front,beds,g,x,z,y/16)
        end
    end
end

-- The grid already resolves Flash and supplies palette-baked art. No
-- second light state, painted shadows or extra highlights on a dark map.
function Caves.build(g)
    local base,front=Mesh.new(g.image),Mesh.new(g.image)
    local id=g.tilesetId
    local ruins=id==26 or (id>=32 and id<=36)
    local heights,steps,drops
    if not ruins then heights,steps,drops=Elevation.map(g) end
    local rows,statues,ranges={[-1]={},[g.h]={}},{},{}
    for z=0,g.h-1 do
        local row={}
        rows[z],statues[z]=row,{}
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            if Rocks.solid(c) then row[x]=c end
        end
    end
    local plaques,scripts={},{}
    local beds,lifts={},{}
    local plain
    if ruins then
        for z=0,g.h-1 do
            for x=0,g.w-1 do
                local c=g:cell(x,z)
                if c and c.coll==0 and c.walkable and not c.warp then plain=plain or c end
            end
            for x,c in pairs(rows[z]) do
                local panel=Ruins.panel(c,rows[z][x+1])
                if panel=="plaques" then plaques[z*g.w+x]=true end
                if panel=="script" then scripts[z*g.w+x]=true end
            end
        end
        for key in pairs(plaques) do
            local x,z=key%g.w,math.floor(key/g.w)
            rows[z][x],rows[z][x+1]=nil,nil
            statues[z][x],statues[z][x+1]="plaques","blank"
        end
        for z=0,g.h-1 do
            for x,c in pairs(rows[z]) do
                if Ruins.statue(c,rows[z+1][x]) then
                    statues[z][x],statues[z+1][x]="head","foot"
                    rows[z][x],rows[z+1][x]=nil,nil
                elseif Ruins.height(g,c)==0 then
                    rows[z][x]=nil
                end
            end
        end
    end
    for z=0,g.h-1 do
        local row=rows[z]
        local start=#front.indices
        for x=0,g.w-1 do
            local c=row[x]
            if c and not ruins then
                stone(base,front,beds,g,c,heights)
            elseif c then
                local north,south=rows[z-1][x],rows[z+1][x]
                local top=Ruins.height(g,c)
                -- Continue the north wall to the map edge. A taller neighbour
                -- ends in a vertical step before the next level begins.
                local back=north and north.top or (z==0 and top or 0)
                row[x]={back=math.min(back,top),top=top,step=back,drop=not south}
            elseif statues[z][x] then
                local kind=statues[z][x]
                if plain then
                    base:floor(x,z,1,1,0,plain.x,plain.z)
                else
                    -- A changed chamber may have no unobstructed floor to
                    -- borrow. Fill the footprint with a single corner pixel.
                    base:quad({x,0,z},{x+1,0,z},{x+1,0,z+1},{x,0,z+1},x+.5/16,z+.5/16,0,0,1)
                end
                if kind=="foot" then Objects.place(front,"ruins_statue",x,z-1,slope)
                elseif kind=="plaques" then Objects.place(front,"ruins_plaques",x,z,slope) end
            else
                local cell,k=g:cell(x,z),z*g.w+x
                local level=heights and heights[k] or 0
                if cell and (cell.pit or cell.water) then
                    bed(base,beds,g,cell,x,z,level,drops and drops[k])
                    if cell.water then lifts[k]=level+Shores.low+(cell.waterfall and 2 or 0) end
                elseif steps and steps[k] then
                    local flight=steps[k]
                    staircase(base,beds,g,x,z,flight,x>0 and steps[k-1])
                    lifts[k]=(flight.top+flight.bottom)/2
                else
                    -- Includes floors under moving host OBJ boulders.
                    if cell and cell.coll==255 and g.caveBorder then level=g.caveBorder end
                    surface(base,beds,g,x,z,level/16)
                    if level~=0 then lifts[k]=level end
                end
            end
        end
        if ruins then
            for x=0,g.w-1 do
                if row[x] then Rocks.draw(front,x,z,row) end
                -- The slab is half a pixel thick. Clear the wall at its back.
                if scripts[z*g.w+x] then Objects.place(front,"ruins_script",x,z,slope,.75) end
            end
        end
        if #front.indices>start then ranges[#ranges+1]={footPx=(z+1)*16,endIndex=#front.indices} end
    end
    banks(base,g,beds)
    return {base=base,front=front,ranges=ranges,ground=ground,camera="follow",
        lift=sample(g.w,g.h,lifts,steps,true),followHeight=sample(g.w,g.h,heights,steps,false),
        edge=g.dark and "dark" or "cave"}
end
return Caves
