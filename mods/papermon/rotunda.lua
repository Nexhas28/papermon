-- A diagonal painted surround describes a change of wall direction.
-- Sweep one connected wall along both mitres and the central run. Use
-- the undistorted strip for the returns so the outside matte stays out.
local _,module=...
local P,Shell=module("parts"),module("shell")
local R={}
local pewter,ink,gloss=0x9ebfb9,0x44435a,0xdaf6ec
local function column(p,r,h)
    local x,z=8,8
    p:foot(x,z,10,9,.66)
    p:lathe(x,z,r,r,0,1.58,ink,pewter)
    p:lathe(x,z,r*.84,r*.76,1.58,h-3,0x928e92,pewter)
    p:lathe(x,z,r*.97,r,h-1.6,2.4,ink,0xe5ce84)
    p:lathe(x,z,r*.76,r*.76,h+.8,.53,0xab844c,0xf5df92)
    p:lathe(x,z,r*.46,r*.44,h+1.33,.68,0x559d8c,0x93f4e3)
    p:light(x,z,24,20,.14,.196,.1)
end
local function frieze(m,g,x,z,right)
    local seam=2.396
    local W=right-x+1
    local left,far=x+seam-2,right+3-seam
    local h,front=3.12,z+2.58
    local endZ=front+seam-.36
    local a,b=left-seam+.36,far+seam-.36
    local path={{a,endZ,-.32,-.09},{left,front,-.13,-.32},
        {far,front,.13,-.32},{b,endZ,.32,-.09}}
    local function v(q,H,t) return {q[1]+q[3]*t,H,q[2]+q[4]*t} end
    for i=1,3 do
        local p,q=path[i],path[i+1]
        local u,w=x+.5,W-1
        if i~=2 then u,w=x+.76,2.12 end
        local A,B,C,D=v(p,h,0),v(q,h,0),v(q,0,0),v(p,0,0)
        m:quad(A,B,C,D,u,z,w,3.8,1.13)
        m:solid(B,A,v(p,h,1),v(q,h,1),gloss)
        m:solid(v(q,h,1),v(p,h,1),v(p,-.37,1),v(q,-.37,1),ink)
        if i==1 then m:solid(A,v(p,h,1),v(p,-.37,1),D,pewter) end
        if i==3 then m:solid(v(q,h,1),B,C,v(q,-.37,1),pewter) end
    end
    for i=x,right do g:contact(i+.5,front,1.42,.97,.56) end
    return a,b,front,endZ
end
function R.draw(m,g)
    if g.primary~="building__rom_082d50c4" then return false end
    local x,z,right
    for j=g.z0,g.z1 do
        for i=g.x0,g.x1 do
            if g:mid(i,j)==0x380 and g:mid(i-1,j)==0x383 then
                local r=i+1
                while g:mid(r,j)==0x381 do r=r+1 end
                if r-i>=7 and g:mid(r,j)==0x382 and g:mid(r+1,j)==0x384 then x,z,right=i,j,r end
            end
        end
    end
    if not right then return false end
    local a,b,front,back=frieze(m,g,x,z,right)
    local u,v=g:sampleOr(0x38f,x,z+5)
    -- Fit the horizontal landing to the inner face of the mitres.
    local d=back-front
    m:quad({a+d,0,front},{b-d,0,front},{b,0,back},{a,0,back},u,v,1,1,1,nil,5)
    for i=x-2,right+2 do
        local L,Ri=math.max(a,i),math.min(b,i+1)
        if Ri>L then m:floor(L,back,Ri-L,z+5-back,0,u,v) end
        if g:mid(i,z+1)==0x3f2 then
            local p=P.at(m,g,i-1,z)
            p:light(24,43,38,33,.52,.264,.063)
            p:box(8.67,0,40.5,39.33,1.21,65,pewter)
            p:top(9,39,42,64.7,1.3,9.3,51,29.4,12.81,1.21)
            for j=0,3 do
                local y=1.28-j*.32
                p:box(9.56,0,64+4*j,38.44,y-.22,68+4*j,ink)
                p:box(9.56,y-.22,64+4*j,38.44,y+.03,68+4*j,gloss)
            end
            for _,dx in ipairs({7.51,38.5}) do p:box(dx,0,42,dx+2.01,2.07,80,pewter) end
        end
    end
    local stamps={}
    local function clear(i,j)
        stamps[g.key(i,j)]=true
    end
    for j=z+5,g.z1 do
        for i=g.x0,g.x1 do
            local id=g:mid(i,j)
            if id==0x3dd or id==0x3dc then
                local dx=id==0x3dd and -1 or 1
                -- All four quadrants of the original pillar share a
                -- single base. Keep the floor silhouette under them.
                clear(i,j);clear(i+dx,j);clear(i,j-1);clear(i+dx,j-1)
                if j==z+5 then clear(i+2*dx,j) end
                column(P.at(m,g,i+dx*.5,j+.04),6.31,15)
            end
        end
    end
    for j=z+5,g.z1 do
        for i=g.x0,g.x1 do
            local c=g:at(i,j)
            if c.extent and c.extent.n>0 then
                local id=c.mid
                if id==0x3c7 then
                    local p=P.at(m,g,i,j)
                    local side=g:mid(i+1,j)==0x3cc and 1 or -1
                    local l,r=side==1 and 2 or 0,side==1 and 16 or 14
                    -- The bridge has small, separate lights below the
                    -- great pillars. Anchor their plinths to the bridge
                    -- rather than leaving them suspended outside its edge.
                    p:box(side>0 and 8 or -1,-4.8,5.6,side>0 and 17 or 8,-1.7,10.4,ink)
                    p:case(l,-5.7,2,r,0,14,1.52,ink,pewter)
                    column(p,5,8.5)
                elseif stamps[g.key(i,j)] then
                    Shell.cutFloor(m,g,i,j,u,v)
                else
                    Shell.cutFloor(m,g,i,j)
                end
            end
        end
    end
    return true
end
return R
