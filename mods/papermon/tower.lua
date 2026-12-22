-- Pokémon Tower. The door owns the building; the dome and the first
-- two storeys can be in the layout north of it. Dimensions are pixels.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local ink,shadow,green,mint,white=0x414a6a,0x5a735a,0x8bac8b,0xc5dec5,0xe6f6ee

-- Octagonal courses centred 61 pixels behind the threshold. Faces run
-- from the front left around the right side, looking down from above.
local function ring(y,x,front,corner)
    local l,r=x+corner,112-x-corner
    local rear=122-front
    return {{l,y,-front},{r,y,-front},{112-x,y,-front-14},{112-x,y,14-rear},
        {r,y,-rear},{l,y,-rear},{x,y,14-rear},{x,y,-front-14}}
end

local function moulding(courses)
    local shape,previous=G.new()
    for i,course in ipairs(courses) do
        local row=ring(unpack(course))
        if previous then
            for j=1,8 do
                local k=j%8+1
                shape:face(previous[j],previous[k],row[k],row[j],course[5])
            end
        end
        if i==1 or i==#courses then
            shape:cap(row,{56,course[1],-61},{1,0,0},{0,0,-1},112,112,i==1,i==1 and "ink" or "deck")
        end
        previous=row
    end
    return shape
end

local sill=G.cached(function()
    return moulding({{0,8,14,14},{1.25,8,14,14,"ink"},{6.8,8,14,14,"green"},
        {8,8.5,14.5,14,"mint"},{10.5,9,15,13,"green"},{12,10,16,13,"mint"}})
end)
local cornice=G.cached(function()
    return moulding({{0,15,18,11},{1.5,13,16,12,"shadow"},{5,13,16,12,"green"},
        {6,13,16,12,"mint"},{6,14,17,12,"ink"},{7,14,17,12,"white"},{7,17,20,11,"white"},
        {7,18,21,11,"line"},{7,21,24,10,"white"}})
end)
local trim={ink=ink,shadow=shadow,green=green,mint=mint,white=white,line=0xb4cdb4,deck=mint}

-- Keep the 16-pixel window rhythm across the join. A small inward rake
-- compensates for the field lens widening the upper courses. Only straight
-- samples wrap the returns: the chamfers provide the painted rise themselves.
local function facade(height,upper)
    local shape=G.new()
    local bottom,top=ring(0,10,16,13),ring(height,15,18,11)
    if upper then shape:cap(bottom,{56,0,-61},{1,0,0},{0,0,-1},112,112,true,"reveal") end
    for i=1,8 do
        local j=i%8+1
        local count=i%2==0 and 1 or i%4==1 and 4 or 3
        local span=count*16+4
        local function point(row,u,inset)
            local a,b=row[i],row[j]
            local dx,dz=b[1]-a[1],b[3]-a[3]
            local d=inset/math.sqrt(dx*dx+dz*dz)
            return {a[1]+u/span*dx+dz*d,a[2],a[3]+u/span*dz-dx*d}
        end
        local function panel(l,r,near,far,group)
            shape:face(point(bottom,l,near),point(bottom,r,far),point(top,r,far),point(top,l,near),group)
        end
        for k=0,count-1 do
            local u=k*16
            panel(u,u+4,0,0,count==1 and "mint" or "post")
            panel(u+4,u+5,0,1.3,"reveal")
            panel(u+5,u+15,1.3,1.3,count==1 and "corner" or "window")
            panel(u+15,u+16,1.3,0,"reveal")
        end
        panel(span-4,span,0,0,count==1 and "mint" or "post")
    end
    return shape
end

-- The dark rib crosses the dome from east to west. Split each latitude
-- at the same two depths so its width stays constant up to the collar.
local dome=G.cached(function()
    local shape,previous=G.new()
    for _,band in ipairs({{32,0},{33,1.5,"outline"},{33,8,"low"},{32,12,"middle"},
            {29,17,"middle"},{24,22,"high"},{18,26,"high"},{11,28.5,"light"},{5,29,"light"}}) do
        local r,y,colour=unpack(band)
        local row={}
        local gap=math.asin(1.95/r)
        for half=0,1 do
            for i=0,16 do
                local angle=half*math.pi+gap+(math.pi-2*gap)*i/16
                row[#row+1]={r*math.cos(angle),y,-r*math.sin(angle)}
            end
        end
        if previous then
            for i=1,#row do
                local j=i%#row+1
                local rib=i%17==0 and y>=8
                shape:face(previous[i],previous[j],row[j],row[i],rib and "rib" or colour)
            end
        end
        previous=row
    end
    return shape
end)
-- Sample the centre of each native colour step, never the lawn, the
-- white rim or the mast painted across the top of the original dome.
local copper={outline=shadow,rib=ink,low=G.art(48,72,16,6,10),middle=G.art(48,62,16,6,10),
    high=G.art(48,46,16,9,10),light=G.art(48,32,16,7,10)}
local finial=G.cached(function()
    return G.lathe({{0,27,"shadow"},{6,27,"shadow"},{7,28.5,"green"},{7,30,"mint"},
        {6,31,"white"},{5,31,"line"},{5,32.5,"white"},{3,33,"green"},
        {2.3,33,"shaft"},{2.3,46,"white"},{1.5,47,"green"},{0,47}},16)
end)
local enamel={shadow=shadow,green=green,mint=mint,white=0xffffff,line=0xb4cdb4,shaft=G.art(53,2,6,16,10,1.15)}

local function foundation(p,support)
    local v=p.v
    -- Ground-level boxes normally omit their soles. Close the exposed
    -- undersides for low orbit views without doubling raised base faces.
    local function base(x,d,X,Y,D,colour)
        p.box(x,0,d,X,Y,D,colour)
        if support<=.001 then p.solid(v(x,0,d),v(X,0,d),v(X,0,D),v(x,0,D),colour,1,true) end
    end
    base(0,3,112,43,109,0x7b7b83)
    p.box(0,43,3,112,44,109,0x94a4b4)
    for _,x in ipairs({1,110}) do p.box(x,44,3,x+1,45,109,ink) end
    for _,x in ipairs({2,109}) do p.box(x,44,3,x+1,44.7,109,white) end
    -- Continue the narrow chequered skirt around the blank returns.
    local function skirt(x,d,X,D)
        p.skin(v(x,11,d),v(X,11,D),v(X,0,D),v(x,0,d),4,104,36,8,1.12)
    end
    for i=0,2 do
        local x,d=112*i/3,3+106*i/3
        skirt(-.05,d+106/3,-.05,d)
        skirt(112.05,d,112.05,d+106/3)
        skirt(x+112/3,109.05,x,109.05)
    end
    for _,x in ipairs({0,69}) do
        p.front(x,0,2.95,x+43,43,x,81,43,31,1.14)
    end
    -- Leave the animated sixteen-pixel opening between the jambs.
    for _,x in ipairs({43,64}) do
        base(x,1.25,x+5,23,3,ink)
        p.front(x,0,1.2,x+5,23,x,95,5,17,1.15)
    end
    p.box(43,23,1.25,69,30,3,ink)
    p.front(43,23,1.2,69,30,43,90,26,5,1.15)
    p.front(48,0,2.95,64,23,48,95,16,17,1.08)
    p.front(43,30,2.95,69,43,43,81,26,9,1.14)
end

local walls={}
return function(m,p,b)
    local upper=b.annex=="turret"
    local rows=b.crownRows or 0
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z-rows,b.support)
    local start=upper and 0 or 56
    -- Six storeys occupy rows [92,187); the map seam falls at 128.
    local crowned=rows>0 or upper
    local v=crowned and 92 or 0
    local length=upper and 36 or crowned and 95 or 59
    local height=length*1.22
    local eave=start+height
    p.bounds(0,112,3,109,eave)
    if not upper then
        foundation(p,b.support or 0)
        parts:shape(sill(),trim,{0,44,0})
    end
    walls[length]=walls[length] or facade(height,upper)
    parts:shape(walls[length],{post=G.art(22,v+length,4,-length,10,1.14),reveal=shadow,mint=mint,
        window=G.art(27,v+length,10,-length,10,1.16),corner=G.art(16,math.max(0,v-4)+length,1,-length,10,1.16)},{0,start,0})
    parts:shape(cornice(),trim,{0,eave,0})
    if crowned then
        parts:shape(dome(),copper,{56,eave+7,-61,scale={1,1,1.16}})
        parts:shape(finial(),enamel,{56,eave+7,-61})
    end
end
