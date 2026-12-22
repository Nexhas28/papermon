local _,module=...
local Art,I=module("art"),module("instances")
local F={}
local Flora=module("fieldflora")
local sin,cos,pi=math.sin,math.cos,math.pi
-- Identify the pollen centres in the original stamp and assign each
-- coloured pixel to its nearest centre. A stepped petal has a shallow
-- cup, a raised centre and a turned edge. Only exposed edges have sides.
local flowers={}
local function blossom(ts,t)
    if not t then return end
    if t.bloom~=nil then return t.bloom end
    local points,centres,inks={},{},{}
    local best=-1
    for j=0,15 do for i=0,15 do
        local c=Art.pixel(ts,t,i,j)
        if c and c>0 then
            local r,g,b=math.floor(c/65536)%256,math.floor(c/256)%256,c%256
            if r>g+36 and r>b+25 then
                local q={x=i,z=j,ink=c,light=r+g*2+b}
                points[#points+1]=q
                best=math.max(best,q.light)
                inks[#inks+1]=tostring(c*256+j*16+i)
            end
        end
    end end
    local leaf,shade=Art.pixel(ts,t,3,10),Art.pixel(ts,t,5,11)
    local key=table.concat(inks,".").."/"..tostring(leaf).."/"..tostring(shade)
    if flowers[key] then t.bloom=flowers[key];return t.bloom end
    for _,q in ipairs(points) do
        if q.light==best then
            local bud
            for _,p in ipairs(centres) do
                if math.abs(p.x-q.x-.5)<2 and math.abs(p.z-q.z-.5)<2 then bud=p;break end
            end
            if not bud then
                bud={x=0,z=0,n=0}
                centres[#centres+1]=bud
            end
            bud.n=bud.n+1
            bud.x=bud.x+(q.x+.5-bud.x)/bud.n
            bud.z=bud.z+(q.z+.5-bud.z)/bud.n
        end
    end
    if #centres<1 or #centres>4 or #points>150 then t.bloom=false;return end
    local function id(x,z) return z*20+x end
    local mask={}
    for _,q in ipairs(points) do
        local near=math.huge
        for _,p in ipairs(centres) do
            local d=(p.x-q.x-.5)^2+(p.z-q.z-.5)^2
            if d<near then near=d;q.bud=p end
        end
        q.core=q.light==best
        mask[id(q.x,q.z)]=q
    end
    local function model(m)
        for i=0,8 do
            local a=i*2.39
            local dx,dz=cos(a),sin(a)
            local function pt(d,h,s) return {dx*d-dz*s,.041+h,dz*d*.76+dx*s} end
            local l,r=pt(.245,.085,-.133),pt(.245,.085,.133)
            local tip,mid=pt(.444,.152+sin(i)*.041,0),pt(.24,.194,0)
            local base=pt(0,.01,0)
            m:triangle(base,l,mid,shade,.96)
            m:triangle(base,mid,r,leaf,.77)
            m:triangle(l,tip,mid,leaf,.86)
            m:triangle(mid,tip,r,leaf,1.12)
        end
        for _,p in ipairs(centres) do
            local x,z=(p.x-8)*.068,(p.z-6)*.089
            m:box({x-.023,.036,z-.059},{x+.024,.65-(p.z-5)*.032,z-.013},shade,1.13)
        end
        for _,q in ipairs(points) do
            local p=q.bud
            local function pt(i,j,d)
                local a,b=q.x+i-p.x,q.z+j-p.z
                local h=d+math.min(.067,.0049*(a*a+b*b))
                return {(p.x-8)*.068+a*.0625,.692-(p.z-5)*.032-b*.035+h*.834,
                    (p.z-6)*.089+b*.053+h*.552}
            end
            local function face(a,b,c,d,light)
                m:quad(a,b,c,d,(q.x+.31)/16,(q.z+.31)/16,.38/16,.38/16,light,q.ink,q.core and 12 or 11)
            end
            local h=q.core and .056 or 0
            local a,b,c,d=pt(0,0,h),pt(1,0,h),pt(1,1,h),pt(0,1,h)
            face(a,b,c,d,1.07)
            local function turn(A,B,i,j,ix,jz,dx,dz)
                local n=mask[id(q.x+dx,q.z+dz)]
                local low=-.054
                if n and n.bud==p then
                    if not q.core or n.core then return end
                    low=0
                end
                face(B,A,pt(i,j,low),pt(ix,jz,low),.78)
            end
            turn(a,b,0,0,1,0,0,-1)
            turn(b,c,1,0,1,1,1,0)
            turn(c,d,1,1,0,1,0,1)
            turn(d,a,0,1,0,0,-1,0)
        end
    end
    t.bloom,flowers[key]=model,model
    return model
end

local function shrub(m)
    local prev
    local start=#m.vertices
    for _,q in ipairs({{.02,.91},{.229,.834},{.39,.68},{.452,.46},{.40,.226},{.303,.092},{.049,.045}}) do
        local points={}
        for i=0,11 do
            local a=i*pi/6
            local r=q[1]*(1+.045*cos(5*a))
            points[i]={r*sin(a),q[2]+r*sin(3*a)*.05,r*cos(a)}
        end
        if prev then
            for i=0,11 do
                local j=(i+1)%12
                m:quad(prev[i],prev[j],points[j],points[i],0,0,0,0,1.04,nil,1)
            end
        end
        prev=points
    end
    for i=start+1,#m.vertices do
        local p=m.vertices[i]
        p[4]=.5+.76*p[1]
        p[5]=.839-.723*p[2]+.377*p[3]
        p[13],p[14],p[15],p[16]=0,0,1,1
    end
end

-- One fan per stamp. Each section is {source row, left, right} in
-- native pixels. The three pairs curl out from the central shoot at
-- different depths, keeping the painted highlights on their own leaves.
local function grass(m)
    local start=#m.vertices
    local function face(a,b,c)
        m:tri(a,b,c,a[4],a[5],b[4],b[5],c[4],c[5],1,nil,3)
    end
    local function blade(height,tip,root,sections)
        local left,spine,right
        for _,section in ipairs(sections) do
            local v,l,r=unpack(section)
            local t=(16-v)/(16-sections[1][1])
            local arch=4*t*(1-t)
            local y=.12+height*t+.5*arch
            local z=root+(tip-root)*t+1.2*arch
            local function point(u,fold)
                return {(u-8)/16,(y+fold*.6)/16,(z+fold)/16,u/16,v/16}
            end
            local a,b,c=point(l,0),point((l+r)*.5,(r-l)*.23),point(r,0)
            if left then
                face(left,spine,b)
                face(left,b,a)
                face(spine,right,c)
                face(spine,c,b)
            end
            left,spine,right=a,b,c
        end
    end
    blade(11.5,-2.5,0,{{0,8,9},{2,6,10},{6,6,10},{10,5,11},{16,7,9}})
    blade(10,-1.5,1,{{2,2,5},{3,1,7},{6,3,8},{10,5,9},{16,6,8}})
    blade(10,-1.5,1,{{2,11,14},{3,9,15},{6,8,14},{10,7,11},{16,8,10}})
    blade(8,1,2,{{6,1,5},{7,0,6},{10,2,9},{12,4,9},{16,6,8}})
    blade(8,1,2,{{6,11,15},{7,10,16},{10,7,15},{12,7,12},{16,8,10}})
    blade(6,4,4,{{11,2,6},{13,1,8},{15,4,9},{16,6,8}})
    blade(6,4,4,{{11,10,14},{13,8,15},{15,7,12},{16,8,10}})
    -- Clamp to the stamp, so folds through half a texel share the same ink.
    for i=start+1,#m.vertices do
        local p=m.vertices[i]
        p[13],p[14],p[15],p[16]=0,0,1,1
    end
end

-- Compare the interior of a bush with the native swatch. Leave its
-- border out of the match since a road or lawn can share the same cell.
local function shrubTile(g,c)
    if c.mid<0x280 or c.coll~=7 then return Flora.shrub(g,c) end
    local t=Art.tile(g.sources[c.pair],c.mid)
    if not t then return false end
    if t.shrub==nil then t.shrub=Flora.shrub(g,c) end
    return t.shrub
end

function F.draw(m,g,x,z,c)
    local id=c.mid
    local bush=shrubTile(g,c)
    if not bush and id~=4 and not Flora.tallGrass(c) then return false end
    local bloom
    if id==4 then
        local ts=g.sources[c.pair]
        bloom=blossom(ts,Art.tile(ts,id))
        if not bloom then return false end
    end
    local floor=Flora.tallGrass(c) and 8 or nil
    if bush and id~=5 then
        local ts=g.sources[c.pair]
        floor=Art.substrate(ts,Art.tile(ts,id))
    end
    Art.ground(m,g,x,z,floor,nil,c.pair)
    local h=(sin((x+(g.originX or 0))*31.09+(z+(g.originZ or 0))*76.54)*28137.18)%1
    if bush then
        local u,v=g:sampleOr(5,x,z,c.pair)
        I.place(g,shrub,x+.5,0,z+.55,1,.941+.10*h,1,u,v)
        g:contact(x+.5,z+.56,.8,.68,.77)
    elseif id==4 then
        I.place(g,bloom,x+.47+h*.064,0,z+.567,1,1,1,x,z)
        g:contact(x+.5,z+.57,.67,.53,.74)
    else
        local u,v=g:sampleOr(0x0d,x,z,c.pair)
        I.place(g,grass,x+.5,0,z+.55+.035*sin(h*19),1,.92+.16*h,1,u,v)
        g:contact(x+.5,z+.65,.85,.66,.29)
    end
    return true
end
return F
