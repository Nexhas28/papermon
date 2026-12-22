-- Depth runs north from the front tile edge. Both entrances keep the
-- animated door plane just ahead of the wall.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local C={}
local ink,stone,sand,clay=0x52526a,0x7b7b8b,0xdecd9c,0xa46a52
local function placement(m,b)
    return Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
end

-- Turn the recess face up. The inset spans ten rows of chequers and
-- sits two pixels below the continuous rim on all four sides.
local canopy=G.cutBox(32,14,6,{{2,2,28,10,2}})
local canopyPaint={body=ink,front=0xdea48b,reveal=0x8b5239,inset=G.art(40,36,32,14,10,1.08)}
local function portico(parts,p,steps)
    local landing=steps.rise*steps.count
    local back=steps.outer-steps.count*steps.stride
    p.box(40,0,2,72,30,3,ink)
    -- The upper six rows of the door stamp are the canopy's lip.
    -- Sample only the opening below it, leaving the live door plane clear.
    p.front(48,0,1.8,64,16,48,54,16,10,1.12)
    p.box(48,0,-back,64,landing,2,ink)
    for i=1,steps.count do
        local d,y=(i-1)*steps.stride-steps.outer,i*steps.rise
        p.box(48,0,d,64,y,d+steps.stride,ink)
        p.front(48,y-1.3,d-.04,64,y,48,67,16,1,1.05)
        p.roof(48,64,d,d+steps.stride,y+.03,y+.03,48,71-i*3,16,2,1.04)
    end

    for _,x in ipairs({40,64}) do
        -- The patterned plinth is wider than the fluted shaft. Carry
        -- the two brass courses and the capital around all four sides.
        p.box(x,0,-steps.outer,x+8,6,2,ink)
        p.front(x,0,-steps.outer-.05,x+8,6,x,65,8,6,1.12)
        p.box(x+.5,6,-6.5,x+7.5,10,1,0x9c835a)
        for y=6,8,2 do p.box(x+.25,y,-6.75,x+7.75,y+1,1.25,0xdecd9c) end
        p.box(x+1,10,-5,x+7,18,1,ink)
        p.front(x+1,10,-5.05,x+7,18,x+1,57,6,4,1.14)
        p.box(x+.75,18,-5.25,x+7.25,20,1.25,stone)
        p.box(x,20,-5.5,x+8,30,1.5,ink)
        p.box(x+.5,20,-5.6,x+7.5,21,1.6,0xa4a4b4)
    end
    parts:shape(canopy,canopyPaint,{56,33,11,pitch=-math.pi/2})
    p.front(40,30,-11.06,72,36,40,50,32,4,1.12)
end

local roof=G.extrude({{-24,0,"base"},{24,0,"edge"},{24,2,"rear"},{0,20,"slope"},{-24,2,"edge"}},110)
local hood=G.extrude({{-8,0,"base"},{8,0,"edge"},{8,2,"right"},{4,5,"top"},{-4,5,"left"},{-8,2,"edge"}},14)
function C.mansion(m,p,b)
    local parts=placement(m,b)
    p.bounds(2,110,3,47,40)
    p.box(2,0,3,110,40,47,sand)
    for _,band in ipairs({{0,2,ink},{17,23,0x9c835a},{18,22,0xcd947b},{39,40,stone}}) do
        local y,h,c=unpack(band)
        local d=y==18 and 2.4 or 2.6
        p.box(1.9,y,d,110.1,h,50-d,c)
    end
    -- Give both floors the same pitch, leaving the belt clear between them.
    for _,x in ipairs({2,72}) do
        for floor=0,1 do
            local base,t=floor*21,49-floor*16
            p.front(x,base,2.3,x+38,base+17,x,t,38,14,1.1)
            for i=0,2 do
                local u=(x==2 and 13 or 75)+10*i
                p.box(u-1,base+4,1.25,u+6,base+5,2.4,0xffeebd)
                p.front(u,base+5,1.9,u+5,base+16,u,t+1,5,7,1.14,14)
            end
        end
    end
    p.box(1,39,1,111,44,49,ink)
    p.front(1,39,.96,111,44,1,26,110,5,1.1)
    parts:shape(roof,{body=ink,slope=clay,rear=0x8b5239,front=clay,back=clay},{56,44,-25,yaw=math.pi/2})
    -- The pale ridge continues past the northern edge of the source map.
    p.box(1,60,21,111,65,29,stone)
    p.box(1.5,65,20.8,110.5,66,29.2,0xffeede)
    p.box(2.5,66,21.8,109.5,66.4,28.2,0xdea48b)
    -- Seat the dormers one pixel up the front slope from the eave.
    -- The sash, flashing and hood move together along the roof pitch.
    local d=2
    local sill=46+(d-1)*18/24
    local head=sill+13
    for x=24,88,32 do
        p.box(x-6,sill-1,d,x+6,head,d+14,ink)
        p.front(x-6,sill,d-.05,x+6,head,18,14,12,9,1.12)
        parts:shape(hood,{body=ink,front=0xcd947b,left=clay,right=clay,top=0xdea48b},{x,head,-d-6})
        p.box(x-7,head-1,d-1.1,x+7,head,d,ink)
        p.box(x-4,head,d-1.15,x+4,head+1,d-1,0xa4a4b4)
    end
    portico(parts,p,b.model.steps)
end

-- Island lab. The 112 x 72 stamp also covers the separate sign and ground
-- shadow. Its roof rim spans 36 projected rows, or 48 model pixels in Z.
local olive,navy=0xacac83,0x414a6a
local wall,light,ochre=0xc5c59c,0xe6e6bd,0x7b7b52
-- One continuous shell with matching loops for the foot, coloured belt,
-- eave, sunken deck and both returns. Round the ends through every course.
local shell=G.new()
local paint={body=olive,foot=navy,belt=0x4a9c7b,lip=0x6abd9c,cap=light,
    rim=0xfffff6,reveal=ochre,deck=wall,side=wall,glint=light}
local function ring(rx,rz,y)
    local ids={}
    for q,o in ipairs({{38,7},{-38,7},{-38,-7},{38,-7}}) do
        for i=0,8 do
            local a=(q-1+i/8)*math.pi/2
            ids[#ids+1]=shell:vertex({o[1]+rx*math.cos(a),y,o[2]+rz*math.sin(a)},0,0)
        end
    end
    ids[#ids+1]=ids[1]
    return ids
end
local function close(ids,y,up)
    local mid=shell:vertex({0,y,0},.5,.5)
    for i=1,#ids-1 do
        if up then shell:tri(mid,ids[i+1],ids[i],"deck")
        else shell:tri(mid,ids[i],ids[i+1],"foot") end
    end
end
local last=ring(17,16,0)
close(last,0,false)
local function band(rx,rz,y,group)
    local row=ring(rx,rz,y)
    for i=1,#row-1 do
        local colour=group
        if group=="body" then
            local x=math.abs(shell.vertices[row[i]][1]+shell.vertices[row[i+1]][1])*.5
            if x>52 then colour="glint" elseif x>43 then colour="side" end
        end
        shell:quad(row[i],row[i+1],last[i+1],last[i],colour)
    end
    last=row
end
band(17,16,1.8,"foot")
band(17,16,8.4,"belt")
band(17,16,9.4,"lip")
band(17,16,30,"body")
band(17,16,31,"side")
band(18,17,32,"cap")
band(18,17,35.35,"cap")
band(17.5,16.5,36,"rim")
band(11,11,36,"rim")
band(11,11,31.2,"reveal")
close(last,31.2,true)

-- Rotate the arch into the north-south plane. Reduce rise independently
-- of the legs, preserving the tangent at the spring and a continuous soffit.
local function span(radius,thickness,width,spring,rise,split)
    local shape=G.arch(radius,thickness,spring,width,24)
    local r=radius+thickness
    for _,v in ipairs(shape.vertices) do
        if v[2]>spring then v[2]=spring+(v[2]-spring)*rise/r end
    end
    -- The arch generator uses a separate UV chart along each curved surface.
    -- Map its outer path to the native art, with a solid rear leg.
    local length=math.pi*r
    -- Compensate for the foreshortened colour bands near the back of the
    -- red vault. Keep a little UV space on the hidden return as well.
    local angle=math.rad(48.68)
    local depth,height=r*math.sin(angle),rise*math.cos(angle)
    local peak=math.atan(height/depth)
    local extent=math.sqrt(depth*depth+height*height)
    local mapped={}
    for i,group in ipairs(shape.groups) do
        if group=="outer" then
            local rear=spring>0
            for j=3*i-2,3*i do
                local id=shape.indices[j]
                local v=shape.vertices[id]
                if v[1]<r-.001 then rear=false end
                if not mapped[id] then
                    local t=math.max(0,(v[4]*(length+2*spring)-spring)/length)
                    v[4]=.5+v[3]/width
                    if spring==0 then
                        local a=t*math.pi
                        local projected=extent-depth*math.cos(a)-height*math.sin(a)
                        v[5]=a<peak and .025*a/peak or .025+.975*projected/(extent+depth)
                    elseif t<=1 then v[5]=t*split
                    else v[5]=split+(1-split)*(t-1)*length/spring end
                    mapped[id]=true
                end
            end
            if rear then shape.groups[i]="rear" end
        end
    end
    return shape
end
local arch=span(20.8,4.2,8,34,16,41/64)
local archPaint={body=wall,inner=ochre,outer=G.art(16,0,8,64,21,1.08),rear=olive,base=navy}
-- Only the four ribs have legs. The centre vault terminates on the lintel.
local crown=span(22.25,2.25,16,0,14.9,1)
local crownPaint={body=0xcd524a,inner=0xac2029,outer=G.art(48,1,16,39,21,1.08)}
-- Use the native stamp as the face of each solid, avoiding floating decals.
local entry=G.cutBox(16,24,1,{})
local entryPaint={body=olive,front=G.art(48,47,16,15,10,1.12)}
local pane=G.cutBox(10,7.5,1.1,{})
local panePaint={body=navy,front=G.art(27,42,10,5,14,1.14)}
local sign=G.panel(28,16.7,2,2,.86,3)
local signPaint={body=navy,front=G.art(67,57,26,10,10,1.12)}
local foot=G.cutBox(4,3.8,2,{})
function C.islandLab(m,p,b)
    local parts=placement(m,b)
    p.bounds(1,111,2,48,32)
    parts:shape(shell,paint,{56,0,-25})
    p.box(7,31.2,22.5,105,35.9,27.5,0xfffff6)
    for _,x in ipairs({20,44,68,92}) do
        parts:shape(arch,archPaint,{x,0,-25,yaw=math.pi/2})
    end
    parts:shape(crown,crownPaint,{56,34,-25,yaw=math.pi/2})
    -- The stamped pane, handle and lintel stay behind the moving door.
    parts:shape(entry,entryPaint,{56,0,-2.3})
    p.box(48,24,1.65,64,32.7,3,olive)
    p.box(48,32.7,.62,64,34,2.1,light)
    for _,x in ipairs({32,80}) do
        parts:shape(pane,panePaint,{x,23,-1.65})
        p.box(x-4,21.6,.8,x+4,23,2.1,light)
    end
    -- The two feet share the sign's existing interaction apron.
    for _,x in ipairs({70.5,89.5}) do
        parts:shape(foot,navy,{x,0,7})
        p.box(x-1.4,.8,-8.05,x+1.4,3.5,-8,0xc5ac8b)
    end
    parts:shape(sign,signPaint,{80,3.6,7})
end
return C
