-- An approach can borrow pixels from the wall above it and the
-- walkable cells below it. Assign those layers before building the floor.
local _,module=...
local Art,Parts=module("art"),module("parts")
local Relief=module("relief")
local Architecture=module("architecture")
local A={}
local Doorstep=module("doorstep")
local ink,edge,stone=0x424a6b,0x7b7b84,0xadbdce
local pillarInset,pillarWidth=7,6
local windowOffsets={24,40,56}
local landing=1.36

-- Follow the painted curve in plan. Each station gives its distance
-- from the centre, projection past the door, and the two rim rows.
local function canopy(p,x,d,sill)
    local v=p.v
    local profile={{0,7.5,72,80},{6,7,71,79},{10,5.6,70,78},{14,3.4,68,76},{17,.8,65,73},{19,-2,62,70}}
    local function section(i)
        local dx,reach,t,b=unpack(profile[math.abs(i)+1])
        local u=x+(i<0 and -dx or dx)
        local z=-reach
        return u,sill-96+t,sill-96+b,v(u,37,d),v(u,32,z),v(u,22,z),v(u,22,d)
    end
    local start=sill-37
    for i=1-#profile,#profile-2 do
        local u,t,b,a,c,e,g=section(i)
        local U,T,B,rear,C,E,G=section(i+1)
        p.tri(a,rear,C,u,start,U,start,U,T)
        p.tri(a,C,c,u,start,U,T,u,t)
        p.tri(c,C,E,u,t,U,T,U,B,1.12)
        p.tri(c,E,e,u,t,U,B,u,b,1.12)
        p.solid(g,e,E,G,0x949452)
        if i==1-#profile then p.solid(a,c,e,g,ink) end
        if i==#profile-2 then p.solid(C,rear,G,E,ink) end
    end
end

-- The outer windows can straddle a tile boundary. Wrap clean courses
-- around the building, then place the six window faces only on the front.
local function siding(p,b,left,right,d,D,h,rail)
    local upper,sill=b.eave,b.sill
    local post=b.columns and 8 or 16
    local base=b.columns and 3 or post
    local slats=b.columns and 8 or 32
    -- One clean column immediately inside the outermost window frame.
    local jamb=p.door+8-windowOffsets[#windowOffsets]+5
    local function wall(x,z,dx,dz,length,light)
        local function point(i,y) return p.v(x+dx*i,y,z+dz*i) end
        local function strip(a,c,y,Y,u,t,w,rows)
            p.skin(point(a,Y),point(c,Y),point(c,y),point(a,y),u,t,w,rows,light)
        end
        local function ends(inset,y,Y,t,rows)
            local w=inset-left
            strip(0,w,y,Y,2,t,inset-2,rows)
            strip(length-w,length,y,Y,p.w-inset,t,inset-2,rows)
            return w
        end
        local a=ends(post,rail,h,upper,sill-25-upper)
        strip(a,length-a,rail,h,jamb,upper,1,sill-25-upper)
        ends(post,8,rail,sill-25,17)
        -- Fit whole repeats of an unobstructed bay between the posts.
        local span=length-2*a
        local n=math.max(1,math.floor(span/8+.5))
        for i=0,n-1 do
            strip(a+i*span/n,a+(i+1)*span/n,8,rail,slats,sill-25,8,17)
        end
        local foot=ends(base,0,8,sill-8,8)
        if dx~=1 then strip(foot,length-foot,0,8,4,sill-8,3,8) end
    end
    wall(left,d,1,0,right-left,1.11)
    wall(right,d,0,1,D-d,1)
    wall(right,D,-1,0,right-left,.86)
    wall(left,D,0,-1,D-d,1)
    p.box(base,0,d-.6,p.w-base,8,d,stone)
    p.front(base,0,d-.62,p.w-base,8,4,sill-8,3,8,1.11)
end

local function elevation(p,b,leftEdge,rightEdge,d,D,h)
    local upper,sill=b.eave,b.sill
    local top=h-(sill-b.split-37)
    siding(p,b,leftEdge,rightEdge,d,D,h,top-12)
    for _,side in ipairs({-1,1}) do
        for _,offset in ipairs(windowOffsets) do
            local x=p.door+8+side*offset
            p.box(x-5.01,top-12,d-.56,x+5.01,top,d+.12,ink)
            p.front(x-5,top-12,d-.59,x+5,top,x-5,sill-37,10,12,1.14,14)
            p.box(x-4.68,top-12.14,d-1.32,x+4.68,top-11.34,d-.48,0xdead42)
        end
    end
    local x=p.door
    p.box(x-.4,0,2.1,x+16.4,17.1,d+.2,ink)
    local l=x-16
    if b.columns then
        for _,k in ipairs({pillarInset,48-pillarInset-pillarWidth}) do
            local left,right=l+k,l+k+pillarWidth
            p.box(left,landing,-2.61,right,22,3.8,ink)
            p.front(left,landing,-2.68,right,22,left,sill-18,pillarWidth,18,1.14)
            p.box(left-.32,landing,-3.02,right+.32,landing+2,3.9,edge)
        end
        canopy(p,x+8,d,sill)
    else
        for j=0,46 do
            local a=j<18 and math.max(10,21-2*j) or math.max(0,8-2*(j-18))
            if j==10 or j==11 then a=11 end
            p.box(l+a,46-j,2.37,l+48-a,47-j,d+.07,0x9cad8c)
            p.front(l+a,46-j,2.345,l+48-a,47-j,l+a,upper+j,48-2*a,1,1.11)
        end
        for _,a in ipairs({x-4.98,x+16}) do
            p.box(a,0,1.39,a+4.98,26.8,2.68,edge)
            p.front(a,0,1.35,a+4.98,26.8,a,b.d*16-27,4.98,27,1.16)
        end
    end
end

-- Sweep the threshold's painted outline, including round ends and cut
-- corners. Share a support height with the live sprite and its shadow.
local function threshold(m,g,x,z,w,h,columns)
    local width=w*16
    local ts=g.sources[g:at(x,z).pair]
    local blank=Art.background(ts)
    local p=Parts.at(m,g,x,z,nil,nil,g.lift)
    local function mark(i,j)
        local col=Relief.ink(g,x*16+i,z*16+j)
        return col>0 and not blank[col]
    end
    local rows,last=Doorstep.outline(width,h,mark)
    if not rows then return end
    local level=landing
    for k,row in ipairs(rows) do
        local l,r=unpack(row)
        local front,back=k,k==1 and -3.32 or k-1
        -- The source landing includes both pillar feet and their shadows.
        -- Continue the clean central stone under the freestanding columns.
        if columns and k<=pillarWidth then
            local a,c=pillarInset,width-pillarInset
            p:top(l,a,back,front,level,l,k-1,a-l,1,1.04)
            p:top(a,c,back,front,level,width/2,k-1,1,1,1.04)
            p:top(c,r,back,front,level,c,k-1,r-c,1,1.04)
        else
            p:top(l,r,back,front,level,l,k-1,r-l,1,1.04)
        end
        local function face(a,c)
            if a<c then p:front(a,c,0,level,front,a,k-1,c-a,1,.76) end
        end
        local nextRow=rows[k+1]
        if nextRow then
            face(l,math.min(r,nextRow[1]))
            face(math.max(l,nextRow[2]),r)
        else face(l,r) end
        for _,i in ipairs({l,r}) do
            if i==l then m:solid(p:pt(i,level,back),p:pt(i,level,front),p:pt(i,0,front),p:pt(i,0,back),edge)
            else m:solid(p:pt(i,level,front),p:pt(i,level,back),p:pt(i,0,back),p:pt(i,0,front),edge) end
        end
    end
    for j=0,h-1 do for i=0,w-1 do
        local c=g:at(x+i,z+j)
        c.unpaint=true
        if g.sward then c.landing=true end
        if (last[i] or 0)>=j*16+6 then g:stand(x+i,z+j,level/16) end
    end end
    g:contact(x+width/32,z+#rows*.54/16,width*.96/16,#rows*.91/16,.49)
end

local function avenue(g,b)
    local roots,drop=Doorstep.plantings(g,b)
    if not roots then return end
    local front=b.z+b.d
    b.sill=b.d*16-drop
    b.columns=drop==0
    b.eave=b.columns and b.sill-39 or b.split+2
    b.elevation=elevation
    for _,x in ipairs(roots) do
        module("canopy").topiary(g,x+.5,front-.056,x,front-(drop+27)/16)
        local c=g:at(x,front)
        if c and (c.mid==0x2db or c.mid==0x2c4) then c.unpaint=true end
    end
end

local function approach(g,b,z)
    local x=b.doorX-1
    -- Preserve the known portico profile with missing or ambiguous art.
    local q=Architecture.stairs(g,x,z,48) or {start=8,side=5,stride=4}
    q.z=z
    q.count=(16-q.start)/q.stride
    q.rise=3
    q.landing=q.count*q.rise
    b.approach=q
    -- Feet land on the last tread at 0.78 of the approach tile.
    for i=x,x+2 do g:stand(i,z,q.rise/16,q) end
    g:stand(b.doorX,z-1,q.landing/16)
end

-- The east/west gate paints the canopy two cells north of the steps.
-- Both strips meet the same side door once lifted out of the street.
local sideStride,sideCount,sideRise=5,2,2
local function drawSides(p,b,m)
    local h=b.d*16
    for _,flight in ipairs(b.sideDoors) do
        local dir=flight.dir
        local front,back=flight.front+2,flight.back-2
        local wall=dir<0 and 0 or p.w
        -- Measure outwards from the roof edge. Keep UVs in atlas order
        -- on both ends so the two painted highlights stay distinct.
        local function span(a,c)
            if dir<0 then return wall-c,wall-a end
            return wall+a,wall+c
        end
        local v=p.v
        local function trim(inner,outer,y,Y,d,D,color)
            local x,X=span(inner,outer)
            m:box(v(x,y,D),v(X,Y,d),color,nil,y==0 and {[2]=true} or nil)
        end
        local thresholdHeight=flight.count*flight.rise
        local soffit=flight.soffit
        -- Recess the door behind the brick face. Carry the threshold
        -- and the inside of both jambs all the way to the door.
        trim(-5,-4,thresholdHeight,soffit-2,front,back,0x293149)
        trim(-4,0,0,thresholdHeight,front,back,stone)
        for _,d in ipairs({front-2,back}) do
            trim(-4,0,0,soffit,d,d+2,ink)
            trim(0,1,thresholdHeight,soffit,d,d+2,ink)
            trim(1,2,thresholdHeight,soffit-1,d,d+2,stone)
        end
        trim(-4,2,soffit-2,soffit,front,back,edge)

        -- Each complete four-pixel band contains a highlight and its
        -- own dark nosing. Only the middle rows are clear of both ends.
        for i=1,flight.count do
            local x,X=span((i-1)*flight.stride,i*flight.stride)
            local u,U=span((i-1)*4,i*4)
            local y=(flight.count+1-i)*flight.rise
            m:box(v(x,0,back+1),v(X,y,front-1),ink,nil,{[1]=true,[2]=true,[4]=true,[5]=true})
            local outer=wall+dir*i*flight.stride
            local a,c=dir<0 and back+1 or front-1,dir<0 and front-1 or back+1
            local function riser(top,bottom,colour)
                p.solid(v(outer,top,a),v(outer,top,c),v(outer,bottom,c),v(outer,bottom,a),colour,nil,true)
            end
            riser(y,y-1,edge)
            riser(y-1,y-flight.rise,ink)
            p.roof(x,X,front,back,y,y,u,h-28,U-u,15,1.1)
            for _,d in ipairs({front-1,back}) do
                p.solid(v(x,y,d+1),v(X,y,d+1),v(X,y,d),v(x,y,d),ink)
            end
        end
        local function base(inner,outer,d,D)
            local x,X=span(inner,outer)
            p.solid(v(x,0,d),v(X,0,d),v(X,0,D),v(x,0,D),ink,nil,true)
        end
        base(-2,0,flight.front,flight.back)
        base(0,flight.outer,front-1,back+1)

        -- The last rows of the painted lip already show its slope.
        -- Model that turn once, keeping the bright rim on the outside.
        local x,X=span(-2,8)
        local u,U=span(0,7)
        local y,Y=32+dir*1.5,32-dir*1.5
        local d,D=flight.front,flight.back
        p.solid(v(x,soffit,d),v(X,soffit,d),v(X,soffit,D),v(x,soffit,D),ink)
        p.skin(v(x,y,D),v(X,Y,D),v(X,Y,d),v(x,y,d),u,h-61,U-u,21,1.06)
        p.solid(v(x,y,d),v(X,Y,d),v(X,Y-1.5,d),v(x,y-1.5,d),edge)
        p.solid(v(x,y-1.5,d),v(X,Y-1.5,d),v(X,soffit,d),v(x,soffit,d),ink)
        p.solid(v(X,Y,D),v(x,y,D),v(x,soffit,D),v(X,soffit,D),edge)
        p.solid(v(x,y,D),v(x,y,d),v(x,soffit,d),v(x,soffit,D),ink)
        p.solid(v(X,Y,d),v(X,Y,D),v(X,soffit,D),v(X,soffit,d),ink)
    end
end

local function sideDoor(g,b,dir,first)
    local x=b.x+(dir<0 and -1 or b.w)
    local z=b.z+b.d-4
    -- The canopy can share its tile with a post or tree. Identify the
    -- entrance by the uninterrupted strip below it, including the warp.
    for i=1,3 do
        if g:mid(x,z+i)~=first+(i-1)*8 then return end
    end
    if not g:covered(x,z) then return end
    b.sideDoors=b.sideDoors or {}
    local flight={dir=dir,z=z+2,stride=sideStride,count=sideCount,rise=sideRise,outer=sideCount*sideStride}
    -- Cut the wall and place the hood around the same foot position
    -- used by the actor on the registered entry cell.
    local center=(b.z+b.d-flight.z-.78)*16
    flight.front,flight.back,flight.soffit=center-11,center+11,28
    b.sideDoors[#b.sideDoors+1]=flight
    b.drawSides=drawSides
end

function A.scanSides(g,b)
    sideDoor(g,b,-1,0x138)
    sideDoor(g,b,1,0x13c)
end

local function landingPath(g,b,flight)
    local x=b.x+(flight.dir<0 and -1 or b.w)
    local z=flight.z-2
    for i,id in ipairs({1,0xd4,0xdc,0xe4}) do
        g:at(x,z+i-1).gatePath=id
    end
    -- Blend from ground outside the flight. Inside, sample each tread.
    g:stand(x,flight.z,0,flight)
end

-- Gatehouses have a continuous lintel over one or more warp cells.
-- In the field art the first half of each walkable tile is a stair,
-- sometimes combined with a fence or a pier. Recover the span first.
local function gate(g,b)
    if b.code~=0x044 and b.code~=0x04c then return end
    for _,flight in ipairs(b.sideDoors or {}) do landingPath(g,b,flight) end
    local x,z=b.x,b.z+b.d-1
    local i=1
    while i<b.w and g:mid(x+i,z)~=0x190 do i=i+1 end
    if i>=b.w-2 then return end
    local j=i+1
    while j<b.w and g:mid(x+j,z)==0x191 and g:behavior(x+j,z)==0x60 do j=j+1 end
    local head=g:mid(x+i,z-1)
    if j<=i+1 or j>=b.w or g:mid(x+j,z)~=0x192 or (head~=0x188 and head~=0x2b5) then return end
    b.gate,b.drawGate={i*16,(j+1)*16},A.drawGate
    -- Read the first broad colour break below the pale canopy top
    -- across all the joined header tiles, excluding the piers.
    b.gate.fold=Relief.fold(g,(x+i)*16+12,(z-1)*16,(j-i+1)*16-24,4,12) or 10
    for a=x+i,x+j do
        local c=g:at(a,z+1)
        if c and c.mid>=0x198 and c.mid<=0x19a then c.gatePath=0xdb+(c.mid-0x198)
        elseif c and (c.mid==0x28c or c.mid==0x293) then c.gatePath=c.mid==0x28c and 0xdb or 0xdd end
        if a>x+i and a<x+j then g:stand(a,z,(b.onWater and b.support or 0)+3/16) end
    end
end

function A.drawGate(p,b)
    local l,r=unpack(b.gate)
    local h=b.d*16
    local u,v=l+8,r-8
    -- Set the passage just ahead of the wall at depth 3, behind the
    -- jambs. Carry the upper tread all the way back to the opening.
    local left,right=u+4,v-4
    local recess=2.8
    local soffit,lip=24,27.5
    local nose,wall=-8.25,3.1
    p.front(left,3,recess,right,soffit,left+1,h-17,right-left-2,9,.9)
    p.box(left,0,1,right,3,recess,edge)
    p.roof(left,right,1,recess,3.04,3.04,left,h-4,right-left,2,1.03)

    -- Only the outer strips contain full-height piers. Keep the stair
    -- pixels off the jambs and align their feet with the stair cheeks.
    for _,x in ipairs({l,r-8}) do
        p.box(x,0,.4,x+8,lip,wall,ink)
        p.front(x,0,.35,x+8,lip,x,h-lip,8,lip,1.1)
    end
    for _,x in ipairs({u,right}) do
        p.box(x,0,nose,x+4,3.57,wall,ink)
        p.box(x+.5,3.57,nose+.5,x+3.5,4.07,-.6,stone)
        p.box(x,3.57,-.6,x+4,soffit,wall,ink)
        p.front(x+.5,4.07,-.65,x+3.5,soffit,x==u and l+2 or r-5,h-23,3,17,1.05)
    end

    -- The painted cap steps out twice beyond the stair cheeks. Keep
    -- its outline on the slope and turn the remaining rows down the lip.
    local fold=h-32+b.gate.fold
    local start=h-30
    local function station(row)
        local f=(row-start)/(fold-start)
        return wall+(nose-wall)*f,30+(lip-30)*f
    end
    local function course(top,bottom,over)
        local x,X=u-over,v+over
        local D,Y=station(top)
        local d,y=station(bottom)
        p.roof(x,X,d,D,y,Y,x,top,X-x,bottom-top,1.12)
        p.solid(p.v(x,Y,D),p.v(x,y,d),p.v(x,soffit,d),p.v(x,soffit,D),ink)
        p.solid(p.v(X,y,d),p.v(X,Y,D),p.v(X,soffit,D),p.v(X,soffit,d),ink)
        p.solid(p.v(x,soffit,d),p.v(X,soffit,d),p.v(X,soffit,D),p.v(x,soffit,D),ink)
        if over>0 then
            for _,s in ipairs({x,X-1}) do
                p.solid(p.v(s+1,Y,D),p.v(s,Y,D),p.v(s,soffit,D),p.v(s+1,soffit,D),ink)
            end
        end
    end
    course(start,start+1,0)
    course(start+1,start+3,1)
    course(start+3,fold,2)
    p.front(u-2,soffit,nose,v+2,lip,u-2,fold,v-u+4,h-18-fold,1.08)
    for j=0,2 do
        local t=1-j*3
        local y=3-j
        p.box(left,0,t-3,right,y,t,edge)
        p.roof(left,right,t-3,t,y+.04,y+.04,left,h-4,right-left,3,1.03)
        p.front(left,0,t-3.04,right,y,left,h-6,right-left,2,1.02)
    end
end
function A.plan(m,g,b)
    if b.blank then return gate(g,b) end
    if b.tail then return end
    avenue(g,b)
    local z=b.z+b.d
    local steps=b.model and b.model.steps
    if steps then
        -- A short flight ends partway across the street cell. Leave the
        -- walking surface beyond its outer riser at street level.
        local q={z=z,outer=steps.outer,stride=steps.stride,rise=steps.rise,count=steps.count}
        g:stand(b.doorX,z,0,q)
        g:stand(b.doorX,z-1,q.count*q.rise/16)
        return
    end
    if b.code==0x2b3 then return approach(g,b,z) end
    local x,w,h=Doorstep.find(g,b)
    if not x then return end
    threshold(m,g,x,z,w,h,b.columns)
end
return A
