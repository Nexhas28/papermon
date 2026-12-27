local _,module=...
local G,Mesh=module("catalogue_geometry"),module("mesh")
local pixel=G.pixel
local F={}

-- An open book. The two curved stacks of pages meet below the high
-- points of the leaves, with the binding visible under the lower edge.
function F.pokedex(p)
    local g=G.new(p,16)
    local ink,paper=pixel(3,3),pixel(3,12)
    g:box(1,16,0,1,2,10.17,ink)
    local function page(x,side)
        local function profile(d)
            local function pt(u,y) return g:point(x+side*u,y,d) end
            return {pt(0,1.58),pt(1.34,2.77),pt(3.41,3.04),pt(5.55,2.77),
                pt(6.54,1.94),pt(7.5,1.87),pt(7.5,1),pt(0,1)}
        end
        local a,b=profile(2),profile(10.17)
        local art={1,4,15,10}
        local leaf={side==1 and 2 or 10,3,5,10}
        g:fan(a,g:point(x+side*3.71,1.42,2),art,side==-1)
        g:fan(b,g:point(x+side*3.71,1.42,10.17),paper,side==1)
        if side==-1 then a,b=b,a end
        g:join(a,b,{art,leaf,leaf,art,art,ink,ink,ink})
    end
    page(1,1)
    page(16,-1)
end

-- Revolve the two-colour shell about a tilted axis. The little highlight
-- belongs to the upper hemisphere. Use an ink hull to keep the one-pixel
-- outline on the silhouette during an orbit.
function F.poke_ball(p)
    local g=G.new(p,16)
    local ink,red,light=pixel(7,2),pixel(7,3),pixel(7,4)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local function shell(r,tilt,outline)
        local co,si=math.cos(tilt),math.sin(tilt)
        local function pt(x,y,z)
            local up,towards=y*co+z*si,z*co-y*si
            return g:point(8+x,(6+up)*rise,8-6*rise-towards*depth)
        end
        local function ring(i)
            local a,t={},i*math.pi/16
            for j=0,23 do
                local u=j*math.pi/12
                a[j+1]=pt(math.sin(u)*r*math.cos(t),r*math.sin(t),-math.cos(u)*r*math.cos(t))
            end
            return a
        end
        local first=ring(7)
        g:fan(first,pt(0,r,0),outline or red)
        for i=6,-7,-1 do
            local lower=ring(i)
            local art=outline or (i<0 and light or red)
            if not outline and i>=3 and i<=4 then
                art={}
                for j=1,24 do art[j]=(j==12 or j==13) and light or red end
            end
            g:join(first,lower,art)
            first=lower
        end
        g:fan(first,pt(0,-r,0),outline or light,true)
    end
    shell(5.07,math.atan2(depth,rise)-.132)
    local kind=p.m.kind
    p.m.kind=1001
    shell(6,0,ink)
    p.m.kind=kind
end

-- A broad flattened crown, chipped upper rim and dark, nearly square
-- foot. The broken slope on the right starts one row below the left.
function F.boulder(p)
    local g=G.new(p,16)
    local ink=pixel(4,0)
    local function course(y,l,h,back,front,w)
        local function pt(x,d) return g:point(x,y,d) end
        local function a(k) return l+k*(w-l) end
        local function b(k) return h-k*(h+w-16) end
        local function z(k) return front+(back-front)*k end
        return {pt(w,back),pt(16-w,back),pt(b(.7),z(.879)),pt(b(.32),z(.734)),
            pt(h,z(.474)),pt(h,z(.324)),pt(h,z(.21)),pt(b(.32),z(.105)),
            pt(16-w,front),pt(w,front),pt(a(.32),z(.105)),pt(l,z(.21)),pt(l,z(.324)),
            pt(l,z(.59)),pt(a(.32),z(.734)),pt(a(.7),z(.879))}
    end
    local rim=course(7.81,.06,15.92,8.19,1.94,3.21)
    rim[4]=g:point(14.92,7.81,6.15)
    rim[5]=g:point(15.74,7.81,3.8)
    rim[14]=g:point(.06,7.81,5.05)
    rim[15]=g:point(1.07,7.81,6.15)
    rim[16]=g:point(2.27,7.81,7.26)
    local shoulder=course(4.44,.05,15.97,10.38,-.31,4.81)
    local lower=course(1.24,.48,15.52,9.78,.04,3.11)
    local base=course(0,1.04,14.96,7.44,.06,2.27)
    local crown=course(8.61,2.18,13.67,6.56,2.75,4.79)
    local a,b,c={3,0,10,16},{2,1,12,15},{1,2,14,13}
    local d,e={0,3,15,10},{0,4,16,9}
    local edge={a,a,b,c,e,e,e,e,b,e,e,d,d,c,b,a}
    g:fan(crown,g:point(7.2,9.24,4.2),b)
    g:join(crown,rim,edge)
    -- Carry the dither around the far side. Each length along the back
    -- has its own strip, laid in the same order as the front facets.
    local function band(u,v,y,paint)
        for i=1,16 do
            local j=i%16+1
            if i>=7 and i<=11 then
                g:triangle(v[i],v[j],u[j],paint[i-6])
                g:triangle(v[i],u[j],u[i],paint[i-6])
            else
                local x,w=unpack(({[1]={3,10},[2]={2,1},[3]={1,1},[4]={2,2},[5]={4,2},[6]={6,1},
                    [12]={10,1},[13]={11,2},[14]={12,2},[15]={14,1},[16]={13,1}})[i])
                g:face(u[j],u[i],v[i],v[j],{x,y,w,4})
            end
        end
    end
    band(rim,shoulder,4,{e,e,b,e,e})
    band(shoulder,lower,8,{e,c,b,c,e})
    g:join(lower,base,{ink,ink,ink,ink,ink,e,c,c,b,c,c,e,ink,ink,ink,ink})
    g:fan(base,g:point(8,0,4),ink,true)
end

-- Split rock. The high rear ridge, two shoulders and three fragments
-- in front each have an irregular footprint and one fractured peak.
local function shard(g,peak,contour,art)
    local x,r,d,centre,pitch=unpack(peak)
    local rim,foot={},{}
    local top=g:point(x,16-r-d,d)
    for i=1,#contour,2 do
        local u,v=contour[i],contour[i+1]
        local z=centre+pitch*(r-v)
        local k=#rim+1
        local t=math.min(z-.23,15.87-v)
        rim[k]=g:point(u,16-v-t,t)
        foot[k]=g:point(x+.78*(u-x),0,z)
    end
    for i=1,#rim do g:triangle(top,rim[i],rim[i%#rim+1],art[i]) end
    g:join(rim,foot,art)
    g:fan(foot,g:point(x,0,centre),pixel(7,14),true)
end

function F.rock(p)
    local g=G.new(p,16)
    local a,c={5,0,5,14},{1,2,13,12}
    local l,h={0,4,12,4},{1,4,14,10}
    local e={1,5,15,4}
    local m,s,t={2,4,12,11},{4,4,3,12},{9,2,4,14}
    shard(g,{7,3.8,4.27,7.44,.75},
        {5.14,.02,9.68,0,10.06,.81,11.86,1.54,12.64,6,9.24,10.38,4,8.52,3.92,1.49},
        {a,a,{4,1,8,14},c,c,c,c,a})
    shard(g,{3.64,5.25,4.36,8.14,.61},
        {1.19,2.14,5.81,1.85,7.33,5.11,4.99,9.07,1.02,8.1,.21,7.61,.05,4.32,.93,3.74},
        {c,c,c,h,l,l,l,c})
    shard(g,{12.42,5.44,4.91,7.71,.58},
        {9.42,2,13.87,2.07,14,3.71,15.07,4.65,15.92,5.1,15.84,8.77,14.18,9.61,10.02,9.24,8.46,6.51},
        {c,c,h,h,e,e,h,h,c})
    shard(g,{7.28,9.09,1.21,4.87,.69},
        {4.43,6.71,8,4.87,12.01,6.11,15,8.58,14.76,12.81,12.89,14.91,3.11,15.02,1.2,12.58,1.3,8.03},
        {m,m,h,h,h,m,m,h,c})
    local r={0,9,13,3}
    shard(g,{3.13,11.86,.51,2.81,.59},
        {0,9.03,4.71,8.58,7.4,11.39,6.79,15.99,4.06,15.98,3.61,14.98,2,14.93,1.07,13.7,.12,11.56},
        {r,c,s,s,m,m,m,h,r})
    local q={9,10,7,3}
    shard(g,{12.69,12.55,.59,2.51,.58},
        {10.07,9.38,15.98,10.06,15.93,12.74,13.81,14.93,12.99,15.11,12.72,15.91,9.06,16,8.8,13.12},
        {h,q,h,m,t,t,t,m})
end

-- A flower tile contains two overlapping flowers. Each has a solid
-- centre and four raised petals, pitched slightly towards the middle.
function F.flowers(p)
    local g=G.new(p,8)
    local red,pink=pixel(4,0),pixel(4,1)
    local function flower(x,r,y)
        local function pt(u,v,h) return g:point(x+u,h,8-r-v-h) end
        local function round(k,h)
            local a={}
            for _,v in ipairs({{-.84,-3},{.84,-3},{3,-.84},{3,.84},{.84,3},{-.84,3},{-3,.84},{-3,-.84}}) do
                a[#a+1]=pt(v[1]*k,v[2]*k,h)
            end
            return a
        end
        local lip,foot=round(1,y),round(.84,0)
        g:fan(lip,pt(0,0,y+.31),red)
        g:join(lip,foot,red)
        g:cap(foot,red,true)
        for i=0,3 do
            local a=i*math.pi/2
            local c,s=math.cos(a),math.sin(a)
            local function petal(h)
                local points={}
                for _,q in ipairs({{-.52,-2.14},{.52,-2.14},{1.04,-1.68},{.83,-1.18},
                         {0,-.8},{-.83,-1.18},{-1.04,-1.68}}) do
                    local u,v=q[1],q[2]
                    points[#points+1]=pt(u*c-v*s,u*s+v*c,h-.13*v)
                end
                return points
            end
            local top,base=petal(y+.32),petal(y-.32)
            g:fan(top,pt(1.5*s,-1.5*c,y+.67),pink)
            g:join(top,base,red)
            g:cap(base,red,true)
        end
    end
    flower(3,5,.62)
    flower(5,3,1.37)
end

local function roots(g)
    local ink,shade=pixel(7,11),pixel(6,12)
    local function trunk(y,k)
        local function pt(x,d) return g:point(8+k*x,y,1.36+(d-1.36)*k) end
        return {pt(-1,2.77),pt(1,2.77),pt(2,1.76),pt(2,.92),
            pt(1,0),pt(-1,0),pt(-2,.92),pt(-2,1.76)}
    end
    local top,waist,foot=trunk(5.2,.62),trunk(2.62,.92),trunk(0,1.02)
    local art={6,11,4,5}
    g:cap(top,shade)
    g:join(top,waist,{ink,shade,ink,art,art,art,art,shade})
    g:join(waist,foot,{ink,shade,ink,art,art,art,art,shade})
    g:cap(foot,ink,true)
    -- Low, broad leaves on the ground, one on either side of the trunk.
    for _,right in ipairs({false,true}) do
        local function blade(y,k)
            local function pt(x,d)
                return g:point(right and 16-x or x,y,d*k)
            end
            return {pt(3.28,2.61),pt(6.32,2.61),pt(7.7,1.34),pt(6.41,0),
                pt(3.19,0),pt(2,1.31),pt(2,1.64)}
        end
        local edge,ground=blade(.39,1),blade(0,.84)
        local a,b={3,13,10,3},{2,14,12,1}
        local centre=g:point(right and 11.48 or 4.52,.88,1.18)
        for i,c in ipairs({a,a,a,a,b,b,b}) do
            local j=i%7+1
            g:triangle(centre,edge[right and j or i],edge[right and i or j],c)
        end
        if right then g:join(ground,edge,{a,a,a,a,b,b,b}) else g:join(edge,ground,{a,a,a,a,b,b,b}) end
        g:cap(ground,shade,not right)
    end
end

-- Leave real openings between clusters. The ridge lies at the widest
-- section of each clump and tapers toward both ends, along the viewing
-- direction. The unseen lobes carry alternating greens around the back.
local function cluster(g,art,outline,shift,radius)
    local x,r=0,0
    local n=#outline/2
    for i=1,#outline,2 do x,r=x+outline[i]/n,r+outline[i+1]/n end
    local function pt(u,v,z)
        -- Fit the clusters to one ellipsoid centred above the trunk.
        -- Short sprigs only take up part of its thickness.
        local dome=math.sqrt(math.max(.1,1-((u-8)/8.6)^2-((v-6.2)/6.7)^2))
        local fill=math.min(1,radius*.46)
        local d=1.34+.42*(7.4-v)+.62*shift+z*(.46*radius+2.35*dome*fill)
        return g:point(u,16-v-d,d)
    end
    local function ring(k,z)
        local pts={}
        for i=1,#outline,2 do
            pts[#pts+1]=pt(x+k*(outline[i]-x),r+k*(outline[i+1]-r),z)
        end
        return pts
    end
    local rim,peak,heel=ring(1,0),ring(.72,-.74),ring(.72,.74)
    local greens,edge={},{}
    local bright,shade=pixel(3,5),pixel(10,6)
    for i=1,n do
        greens[i]=i%3==0 and shade or bright
        edge[i]=art.edge and art.edge[i] or art
    end
    g:fan(peak,pt(x,r,-1),art)
    g:join(peak,rim,edge)
    g:join(rim,heel,greens)
    g:fan(heel,pt(x,r,1),shade,true)
end

function F.fruit_tree(p)
    local g=G.new(p,16)
    roots(g)
    local function bud(art,d,t,...)
        cluster(g,art,{...},d,t)
    end
    -- Lower tier flares out below the small opening at the left.
    bud({4,9,8,3,edge={[6]={3,9,10,2}}},.41,2.84, 3.15,9.12,12.81,9.07,13.63,10.48,11.67,12,4.07,12,2.42,10.52)
    bud({1,5,4,5,edge={[4]={2,8,3,3},[6]={0,6,5,3}}},-.36,2.46, 1.08,5.02,4.92,5.03,5.09,9.6,4.04,10.8,2.11,10.83,.08,8.63,.02,6.12)
    bud({7,4,6,6},.09,3.98, 7.03,4.01,12.53,4.29,13,6.66,12.76,10.72,8,11,7.05,9.45)
    bud({8,7,7,3,edge={[2]={14,6,2,3},[4]={9,7,5,4}}},-.44,2.47, 11,7.05,15.61,6.94,15.9,8.7,14,10.66,10.02,10.94,9.55,9.21)
    bud({14,6,2,3},.64,1.1, 14,5.39,16,6.3,15.86,8.43,14.01,8.3)
    bud({2,5,4,2},1.06,2.19, 1.45,5.43,3.42,3.98,5.65,4.36,6.05,5.92,5.71,6.92,2.97,7.01)
    bud({2,6,10,1},.49,1.65, 4.34,6.06,8,6.01,8.1,6.98,4.22,7)
    -- Middle ring below the four stems.
    bud({2,4,12,1},.09,2.35, 2.12,3.98,14,4,14,5,2.08,5)
    bud({9,4,5,2,edge={[3]={9,5,6,1}}},.64,1.83, 9.03,4.42,12.77,3.96,15,5.16,14.82,5.91,10.33,6.03)
    bud({4,2,2,3},.18,1.86, 4,2.14,5.84,1.98,6,3.14,5.9,4.51,4.3,5.11,3.94,4)
    bud({7,2,3,4},-.13,2.36, 7,2.04,9.67,2.01,10.04,4.53,9.46,5.62,7.98,5.77,7.01,4.71)
    bud({11,2,1,4},.43,1.67, 11.05,2.15,12,2.2,12.34,4.48,11.1,5.06)
    -- Branch tips arch over gaps in the canopy.
    for _,right in ipairs({false,true}) do
        local function sprig(l,h,r,b,art,d)
            local x,X=right and 16-h or l,right and 16-l or h
            local y=right and 16-art[1]-art[3] or art[1]
            bud({y,art[2],art[3],art[4]},d,1.2, x+.27,r,X-.19,r,X,b-.22,X-.78,b,x,b-.17,x,r+.37)
        end
        sprig(1,3,2,4,{1,2,2,2},.36)
        local width=right and 2 or 3
        sprig(2,2+width,1,2.26,{2,1,width,1},.27)
        sprig(2.06,4,3,4.61,{2,3,2,2},-.18)
        sprig(3,8,0,1.03,{3,0,5,1},.43)
        local stalk=right and 5 or 6
        sprig(stalk,stalk+2,0,3,{stalk,0,2,3},.07)
        sprig(4,8,2,3.01,{4,2,4,1},.56)
    end
end

return F
