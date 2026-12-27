-- The palm grows through an open planter. The near side of the rim
-- hides the foot of the stem. UVs are relative to the 16 x 31 cutout.
local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local ink,ochre,pink=pixel(5,30),pixel(4,23),pixel(6,25)
local leaf,shade=pixel(3,2),pixel(1,4)

local pot=module("catalogue_planter")

-- Carry the alternating pink and ochre bands around the trunk. Leave
-- the glint on its front and keep both long dark outlines intact.
local function stem(g)
    local function ring(y)
        return {g:point(7,y,4.6),g:point(9,y,4.6),g:point(9.85,y,3.25),
            g:point(9,y,1.6),g:point(7,y,1.6),g:point(6.15,y,3.25)}
    end
    local a,b,c=ring(18.5),ring(13.4),ring(5.1)
    g:cap(a,shade)
    g:join(a,b,{shade,ink,ink,{7,10,2,6},ink,ink})
    local back={8,16,1,7}
    for i=1,#b do
        local j=i%#b+1
        if i>=3 and i<=5 then
            local stripe={6,14,4,10}
            g:triangle(c[i],c[j],b[j],stripe)
            g:triangle(c[i],b[j],b[i],stripe)
        else
            g:face(b[j],b[i],c[i],c[j],back)
        end
    end
    g:cap(c,ochre,true)
end

-- Sweep a folded blade along an arch. Each station gives its horizontal
-- position, the upper and lower skyline, centre depth and half width.
-- The two far facets carry plain green and shadow around the rib.
local function frond(g,right,stations)
    local prev
    for _,s in ipairs(stations) do
        local x,t,b,d,w,art=unpack(s)
        local function pt(r,z)
            return g:point(right and 16-x or x,31-r-z,z)
        end
        local h=b-t
        local ring={pt(t,d),pt(t+.61*h,d-w),pt(b,d-w*.39),
            pt(t+.77*h,d+w*.65),pt(t+.42*h,d+w),pt(t+.14*h,d+w*.57)}
        if prev then
            local body=x<=1.05 and ink or x>7.5 and shade or leaf
            local paint={art,art,ink,shade,body,x<3 and shade or leaf}
            if right then g:join(ring,prev,paint)
            else g:join(prev,ring,paint) end
        else
            g:cap(ring,ink,right)
        end
        prev=ring
    end
    g:cap(prev,shade,not right)
end

local function crown(g,right)
    local function area(x,y,w,h)
        return {right and 16-x-w or x,y,w,h}
    end
    -- Back fronds reach up and away from the stem.
    frond(g,right,{
        {0,2.1,right and 5.85 or 4.65,6.6,.18},
        {1,1.3,5.92,7.1,.65,area(0,2,1,3)},
        {2,.48,6,7.6,1.1,area(1,1,1,5)},
        {4,.15,5.48,7.3,1.33,area(2,0,2,6)},
        {6,1.88,4.96,6.1,1.1,area(4,1,2,4)},
        {7,2.15,right and 6.4 or 5.3,5.4,.85,area(6,2,1,right and 4 or 3)},
        {8.15,4,9.3,3.3,.57,area(7,3,1,5)}
    })
    local blade=area(1,6,7,9)
    frond(g,right,{
        {0,7.72,9.7,3.4,.2},
        {1.03,6.12,10.64,3.9,.8,area(0,7,1,3)},
        {3.8,5.85,11.38,4,1.65,blade},
        {6,5.94,11.7,3.6,1.45,blade},
        {8.1,6.12,10.8,3.2,.9,blade}
    })
    -- Forward leaves curl down in separate lobes on either side.
    frond(g,right,{
        {0,11.32,right and 15 or 14.28,-.35,.2},
        {1,10.21,right and 16.95 or 15.28,-.82,.64,area(0,11,1,4)},
        {2.35,8.86,right and 16.16 or 17.12,-1.14,1.44,right and area(1,7,1,10) or area(1,7,2,9)},
        {3.55,8.16,right and 16.89 or 14.72,-1.37,1.74,right and area(2,7,3,9) or blade},
        {4.56,7.84,15.85,-1.05,1.67,right and area(2,7,3,9) or blade},
        {5.83,7.35,14.46,-.17,1.51,blade},
        {7.05,7.22,12.41,1.7,1.27,blade},
        {8.12,7.97,10.6,3.28,.6,blade}
    })
end

-- Two shorter leaves bend along the other axis, one spilling over the
-- front and one rising behind the crown. Each has a raised central rib.
local function centre(g)
    local function section(d,row,l,r,h)
        local m=(l+r)/2
        local y=31-row-d
        return {g:point(l,y-h*.51,d),g:point(m,y,d),g:point(r,y-h*.43,d),g:point(m,y-h,d)}
    end
    local green={5,6,6,9}
    local a=section(-2.87,14.18,7,9,1)
    g:cap(a,green)
    for _,s in ipairs({{-2.15,10.2,6.35,9.65,2},{-.55,8.15,5.89,10.1,2.23},
            {1.28,7.23,6.25,9.72,2},{3.29,8.3,7,9,1.77}}) do
        local b=section(unpack(s))
        g:join(a,b,{green,green,shade,shade})
        a=b
    end
    g:cap(a,shade,true)
    a=section(3.21,7.7,7,9,1.72)
    g:cap(a,shade)
    local streak={7,0,1,5}
    for _,s in ipairs({{5.75,3.3,6.65,9.3,1.09},{7.2,2.23,7,8.22,.93},
            {8.56,.84,7,8.04,.74},{9.6,.02,7.08,8.93,.75}}) do
        local b=section(unpack(s))
        g:join(a,b,{streak,ink,shade,shade})
        a=b
    end
    g:cap(a,shade,true)
end

return function(p)
    local g=G.new(p,31)
    pot(g,0,ochre,pink)
    stem(g)
    crown(g,false)
    crown(g,true)
    centre(g)
end
