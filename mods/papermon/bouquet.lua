-- The two reception vases and the League gate vase use the same stamp.
-- Build in pixels from the surface of the counter, with +Z toward the aisle.
local _,module=...
local G=module("geometry")
local ink,brass,gold=0x52526a,0xac9441,0xd5c56a
local leaf,dark,light=0x6ac56a,0x386047,0x538351
local blue,coral,ivory=0x5294c5,0xff8373,0xffffff

-- A single turned profile includes the foot, shoulder, rolled neck and
-- dark opening. Keep the amber reflection on one facet of the bowl.
local vase=G.lathe({
    {0,0,"ink"},{3.55,0,"ink"},{4.24,.88,"brass"},{5.03,1.92,"gold"},
    {5.14,4.22,"gold"},{3.1,5.67,"brass"},{2.54,5.67,"brass"},
    {2.54,6.51,"ink"},{2.94,6.51,"ink"},{2.94,7.27,"gold"},
    {2.15,7.27,"ink"},{2.15,6.68,"well"},{0,6.68},
},8)
local vessel={ink=ink,well=dark,gold=gold,brass=brass,glint=0xf6ee94}
for i,group in ipairs(vase.groups) do
    local v=vase.vertices[vase.indices[i*3-2]]
    if group=="gold" and v[2]<5 then
        if v[1]<-3 and v[3]>=0 then vase.groups[i]="glint"
        elseif v[1]>0 then vase.groups[i]="brass" end
    end
end

-- A folded blade has a ridge along its length and a shaded underside.
local blade=G.new()
do
    local root=blade:vertex({0,0,0})
    local l=blade:vertex({-1.42,.24,-3})
    local tip=blade:vertex({0,-.46,-6})
    local r=blade:vertex({1.42,.24,-3})
    local ridge=blade:vertex({0,1.15,-3})
    local under=blade:vertex({0,-.65,-3})
    for _,q in ipairs({{root,r},{r,tip},{tip,l},{l,root}}) do
        blade:tri(q[1],q[2],ridge,(q[1]==l or q[2]==l) and "light" or "body")
        blade:tri(q[2],q[1],under,"back")
    end
end
local leaves={body=light,light=leaf,back=dark}

-- Four lobes around a raised white centre. Pinch the outline and dip
-- the surface between adjacent petals so the profile reads from behind.
local bloom=G.new()
do
    local base=bloom:vertex({0,-1.62,0})
    local heart=bloom:vertex({0,.74,0})
    local rim,centre={},{}
    for i=1,12 do
        local a=i*math.pi/6
        local r=i%3==0 and 1.57 or 2.65
        local x,z=math.cos(a),-math.sin(a)
        rim[i]=bloom:vertex({r*x,i%3==0 and -.42 or .2,r*z})
        centre[i]=bloom:vertex({1.28*x,.46,1.28*z})
    end
    for i=1,12 do
        local j=i%12+1
        bloom:tri(base,rim[j],rim[i],"shade")
        bloom:quad(rim[i],rim[j],centre[j],centre[i],i%3==1 and "tip" or "body")
        bloom:tri(centre[i],centre[j],heart,"heart")
    end
end
local sky={body=blue,shade=0x41629c,tip=blue,heart=ivory}
local warm={body=coral,shade=0xcd5241,tip=0xffac73,heart=ivory}
local stems={}
for _,pos in ipairs({
    {-2.17,12.25,-1.15,.42,-.45,sky},{1.63,12.57,-1.18,.56,.47,sky},
    {-3.32,10.36,.64,.94,-.72,warm},{3.42,10.18,.82,1.05,.72,warm},
    {-.34,11.44,1.96,.87,-.19,warm},
}) do
    local x,y,z,pitch,yaw,paint=unpack(pos)
    local stem=G.loft({{x*.3,6.68,z*.3,.43,.43},{x,y-.45,z,.34,.34}},5)
    stems[#stems+1]={stem,x,y,z,pitch,yaw,paint}
end
return function(p,x,y,z)
    p:shape(vase,vessel,{x,y,z})
    for i=0,5 do
        p:shape(blade,leaves,{x,y+7.86,z,yaw=math.pi*(i+.5)/3})
    end
    for _,q in ipairs(stems) do
        local stem,dx,dy,dz,pitch,yaw,paint=unpack(q)
        p:shape(stem,light,{x,y,z})
        p:shape(bloom,paint,{x+dx,y+dy,z+dz,pitch=pitch,yaw=yaw})
    end
end
