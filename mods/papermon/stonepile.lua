-- Three broken slabs share one floor cell. Each of the plant's stamps
-- has the same stone pixels but a different floor or wall shadow.
local _,module=...
local Pile={art={0,0,15,15,{
    {0,1,5,7},{1,2,3,9},{2,3,2,12},{3,4,1,13},{4,5,1,14},{5,8,1,15},
    {11,12,0,14},{12,13,1,13},{13,14,2,12},{14,15,3,7}
}}}

-- Material samples in the live stamp. Keep the dark split down at the
-- foot of a fracture. The exposed tops have their own continuous charts.
local split,slate,dust,sand,stone,light=0x44,0x52,0x76,0x24,0x5b,0x6c
local function build(m,angle,lean)
    local sin,cos=math.sin(angle),math.cos(angle)
    local function point(x,y,z)
        x,z=x-8,z-8
        return {(8+x*cos-z*sin)/16,y/16,(8+x*sin+z*cos)/16}
    end
    local function facet(a,b,c,ink)
        local u,v=(ink%16+.5)/16,(math.floor(ink/16)+.5)/16
        m:tri(a,b,c,u,v,u,v,u,v,1.08)
    end
    -- Clockwise plan in native pixels. Each corner carries its own
    -- fracture height, side material and setback at the broken edge.
    local function slab(x,z,y,chart,ring)
        local base,edge,top={},{},{}
        local floor,peak=point(x,0,z),point(x,y,z)
        local u,v,w,h=unpack(chart)
        local patch={u/16,v/16,(u+w)/16,(v+h)/16}
        for i,q in ipairs(ring) do
            local X,Z,H,_,inset=unpack(q)
            local dx,dz=X-x,Z-z
            base[i]=point(x+dx*.92,0,z+dz*.92)
            edge[i]=point(X,H-math.min(1.25,H*.35),Z)
            top[i]=point(x+dx*inset,H,z+dz*inset)
            top[i].u=(u+w*.5+dx*inset)/16
            top[i].v=(v+h*.5+dz*inset)/16
        end
        for i,q in ipairs(ring) do
            local j=i%#ring+1
            local a,b=top[i],top[j]
            local shade=q[4]
            facet(floor,base[j],base[i],split)
            facet(edge[i],base[i],base[j],shade==slate and split or slate)
            facet(edge[i],base[j],edge[j],shade)
            facet(a,edge[i],edge[j],shade)
            facet(a,edge[j],b,shade==sand and light or stone)
            m:tri(peak,a,b,(u+w*.5)/16,(v+h*.5)/16,a.u,a.v,b.u,b.v,1.06,nil,nil,patch)
        end
    end
    -- A sloping slab, the block beside its high end, and a low wedge.
    slab(10.7,6,6.7+lean*.5,{9,4,4,4},{
        {6.1,2.4,8.6+lean,slate,.79},{8.5,1,9.3+lean,dust,.84},{11.4,2.3,8.1+lean,sand,.73},
        {15.1,6.6,4.4,dust,.9},{14.7,10.8,2.4-lean,sand,.71},{11.6,10.4,3.8-lean,slate,.78},
        {9.9,8.4,4.2,slate,.74},{7.4,7.5,5.9,dust,.92},{6.4,5,7.4,slate,.71}
    })
    slab(4.1,7.1,5.7,{3,2,5,2},{
        {1.1,7,3.2,dust,.74},{2.6,4.2,5.1,sand,.82},{5.9,4,5.9,slate,.77},
        {7.2,8.3,4.5,sand,.68},{4.8,10.4,3.3,dust,.91},{1.6,9.6,3.7,slate,.78}
    })
    slab(7.5,12,3.1,{2,8,5,3},{
        {3.1,13.3,1.3,slate,.83},{7.8,8.4,4.6,dust,.8},{10.9,10.6,3.2,sand,.9},
        {10,13.4,2.1,dust,.71},{6.5,15,1.1,slate,.85},{4.3,14.9,1.4,dust,.76}
    })
    local function chip(x,z,w,d,h)
        local a,b=point(x-w,0,z),point(x-w*.4,0,z-d)
        local c,e=point(x+w,0,z-d*.2),point(x+w*.3,0,z+d)
        local tip=point(x-w*.2,h,z+d*.1)
        facet(tip,a,b,dust)
        facet(tip,b,c,light)
        facet(tip,c,e,sand)
        facet(tip,e,a,slate)
        facet(a,c,b,split)
        facet(a,e,c,split)
    end
    chip(1.6,10.9,1.1,.94,1.45)
    chip(3.2,11.4,.63,.54,.8)
    chip(4.5,2.8,1.15,.85,1.37)
    chip(11.9,13.5,1.4,1.2,1.28)
    chip(13.45,11.9,.78,.62,.92)
    chip(14.55,3.6,.95,1,1.23)
end

-- Share the four rotations across the room. Keep individual piles
-- stable through camera changes and when rebuilding the field.
local function variant(degrees,lean)
    local angle=math.rad(degrees)
    return function(m) build(m,angle,lean) end
end
local variants={variant(0,0),variant(96,-1.7),variant(173,-.6),variant(275,.4)}
function Pile.place(g,x,z)
    local turn=(x+2*z+math.floor(z/2)+math.floor(x/4))%4
    local height=.86+.06*((3*x+z)%5)
    module("instances").place(g,variants[turn+1],x,0,z,1,height,1,x,z)
    g:contact(x+.5,z+.5,.98,.95,.56)
end
return Pile
