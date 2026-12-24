-- The stalls have fabric, merchandise and an intact walkable floor
-- painted into the same group of tiles. The two poles delimit the stall.
local _,module=...
local P=module("parts")
local K={}
local ink,edge,gold=0x424a6b,0x8992a2,0xde9c00
function K.canopy(p,w)
    for _,x in ipairs({3.66,w-3.66}) do
        for _,z in ipairs({12.22,38.94}) do
            p:case(x-2.85,.02,z-2.85,x+2.85,3.8,z+2.85,.61,ink,edge)
            p:case(x-2.44,3.5,z-2.44,x+2.44,5.87,z+2.44,.61,0xad6bb5,0xe6b5de)
            p:box(x-1.08,5.8,z-1.13,x+1.08,30.47,z+1.13,ink)
            p:box(x-.68,5.8,z+1.08,x+.36,30.45,z+1.17,0xacbfd4)
            p:foot(x,z,7,7,.6)
        end
        p:box(x-1.13,27.7,10,x+1.13,30.16,42,ink)
    end
    p:box(1.09,28.28,10,w-1.09,30.03,41.79,gold)
    for _,q in ipairs({{8,18,29.8,36,1.4,6.2},{18,25,36,37.14,7.6,4.4},
            {25,31,37.14,36.69,12,4},{31,38,36.69,34.4,16,5.1},{38,44,34.4,30.1,21.1,4.1}}) do
        local a,b,h,H,u,v=unpack(q)
        p:plane(p:pt(.11,h,a),p:pt(w-.11,h,a),p:pt(w-.11,H,b),p:pt(.11,H,b),
            .12,u,w-.24,v,1.04)
        for _,x in ipairs({.13,w-.13}) do
            if x==.13 then p.m:solid(p:pt(x,h,a),p:pt(x,H,b),p:pt(x,28.57,b),p:pt(x,28.57,a),gold)
            else p.m:solid(p:pt(x,H,b),p:pt(x,h,a),p:pt(x,28.57,a),p:pt(x,28.57,b),gold) end
        end
    end
    p:box(.14,28.57,8,w-.14,29.74,10.38,gold)
    p:box(.18,25.15,41.42,w-.18,30.03,43.96,0x996733)
    p:front(.1,w-.1,25.08,30.16,44.01,.14,25,w-.28,5.94,1.15)
    for i=0,w-8,8 do
        p:case(i+.35,24.09,43.01,i+7.61,25.51,44.13,.53,gold,0xefa821)
    end
end
function K.crate(p,double)
    local height=double and 21.7 or 10.96
    p:case(.53,0,.68,15.46,height,15.36,.63,0x888462,0xe6e6bd)
    local n=double and 2 or 1
    for i=0,n-1 do
        p:front(.52,15.48,10.85*i,10.85*(i+1),15.39,.31,double and (1-i)*8 or 8,15.38,7.9,1.12)
        p:box(4.99,i*10.85+6.03,15.37,10.97,i*10.85+7.16,16.18,edge)
    end
    p:top(.54,15.46,.74,15.3,height+.03,.53,double and -7.9 or .08,14.94,7.8,1.06)
    p:foot(8,9,15,14,.67)
end
function K.jar(p)
    local terra=0x946b6b
    p:lathe(8,8,4.21,6.68,0,4.61,0x5a3a42,terra,12,{2.32,8.48,11.36,4.02,1.04})
    p:lathe(8,8,6.68,4.1,4.6,5.22,terra,terra,12,{1.14,5.43,13.69,4.24,1.09})
    p:lathe(8,8,4.11,4.76,9.81,1.89,0x7b4a4a,0xbd948c,12)
    p:lathe(8,8,3.85,3.64,11.7,.1,0x5a3a42,0x21313a,12)
    p:foot(8,8,11,11,.64)
end
function K.planter(p)
    p:lathe(8,8,4.65,6.12,0,5.3,ink,edge,10,{2.2,9.29,11.96,4.66,1.06})
    p:lathe(8,8,6.17,6.3,5.27,1.28,edge,0x31a57b,10)
    for i=0,5 do
        local x=8+4.41*math.cos(i*math.pi/3+.21)
        local z=8+4.02*math.sin(i*math.pi/3+.21)
        local y=7.6+.677*math.sin(i*2.15)
        p:lathe(x,z,1.23,2.38,6.31,y-5.7,0x31a57b,0x84e6b5)
        p:box(x-1.84,y+.21,z-.83,x+1.84,y+1.69,z+.83,0x63a5de)
        p:box(x-.81,y+.41,z-1.86,x+.81,y+1.77,z+1.86,0xf7f7d6)
        p:box(x-.67,y+1.76,z-.69,x+.67,y+2.26,z+.69,0xf79c73)
    end
    p:foot(8,8,11,11,.6)
end
-- Each blocked cell has its own open bin. Raise the rear one just
-- enough to keep its handle above the front rim at the field angle.
local G,Mesh=module("geometry"),module("mesh")
local up,back=1/Mesh.indoorRise,1/Mesh.outdoorDepth
local depth=9*back
local riser=16*(1-Mesh.outdoorDepth)*up
local lip=G.cutBox(15,depth,1.32,{{2,back,11,6*back,1.05}})
local drawer=G.cutBox(15,4*up,depth,{{5,up,5,2*up,.9}})
local function bin(p,offset,lift,tint)
    local z=8+offset
    p:case(.1,0,z-depth/2+.1,14.9,lift+up,z+depth/2-.1,.56,ink,edge)
    local face=G.art(0,offset+10,15,4,21,1.1)
    local top=G.art(0,offset+1,15,9,21,1.02)
    p:shape(drawer,{body=tint,front=face,inset=face,reveal=ink},
        {7.5,lift+up,z})
    p:shape(lip,{body=ink,front=top,reveal=tint,inset=top},
        {7.5,lift+5*up+.66,z+depth/2,pitch=-math.pi/2})
    p:foot(7.5,z,15,depth,.65)
end
function K.bins(p)
    bin(p,-16,riser,0x62a4de)
    bin(p,0,0,0xde7362)
end

-- Mark ownership before the terrace pass, but build on the final
-- surface so the poles, goods and their contact shadows share its lift.
function K.plan(g,x,z)
    local w=1
    while w<10 and g:mid(x+w,z)==0x2a9 do w=w+1 end
    if w<2 or g:mid(x+w,z)~=0x2aa or g:mid(x,z+1)~=0x2b0 or g:mid(x+w,z+1)~=0x2b2 then return end
    if g:mid(x,z+2)~=0x2b8 or g:mid(x+w,z+2)~=0x2ba then return end
    for i=0,w do for j=0,2 do
        local a=g:at(x+i,z+j)
        if j<2 or i==0 or i==w then
            a.infill=i==0 and 0xc5 or i==w and 0xc7 or 0xc6
        end
    end end
    local anchor=g:at(x,z)
    anchor.stall,anchor.stallArg=K.canopy,(w+1)*16
    for j=z,z+3 do for i=x-2,x+w+2 do
        local c=g:at(i,j)
        if c and c.pair=="sevii_outdoor" and not c.infill then
            local id=c.mid
            if id==0x2b3 then
                c.stall=K.crate
            elseif id==0x2ab and g:mid(i,j-1)==0x2a3 then
                c.stall,c.stallArg=K.crate,true
                local above=g:at(i,j-1)
                if above then above.infill=1 end
            elseif id==0x2bb then c.stall=K.planter
            elseif id==0x2b9 or id==0x2bc then c.stall=K.jar
            elseif id==0x2a1 and g:mid(i,j-1)==0x2a0 then
                c.stall=K.bins
                g:at(i,j-1).infill=1
            end
            if c.stall then c.infill=1 end
        end
    end end
end
function K.draw(m,g,x,z,c)
    c.stall(P.at(m,g,x,z),c.stallArg)
end
return K
