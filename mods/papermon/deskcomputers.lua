-- Shared equipment for the ruled desks. Positions are relative to
-- the work surface, in world pixels, with an independent atlas origin.
local _,module=...
local G=module("geometry")
local Mesh=module("mesh")
local C={}
local ink,grey,pearl=0x52526a,0x7b7b7b,0xb4b4a4
local silver,white,blue,sky=0xdee6e6,0xffffff,0x5294c5,0x9cd5ff

-- Both halves of the white cabinet have the same rectangular profile.
-- Local +Z points toward the left seat.
local halfHeight=5.84
local function monitor()
    local s=G.new()
    local prev
    local function section(z,w,h,c,side,roof)
        local row={}
        for i,v in ipairs({{c-w,-h},{w-c,-h},{w,c-h},{w,h-c},{w-c,h},{c-w,h},{-w,h-c},{-w,c-h}}) do
            row[i]=s:vertex({v[1],v[2],z})
        end
        if prev then
            for i=1,8 do
                local j=i%8+1
                s:quad(prev[i],prev[j],row[j],row[i],i==5 and roof or side)
            end
        else
            for i=2,7 do s:tri(row[1],row[i+1],row[i],"shell") end
        end
        prev=row
    end
    section(-6.34,7.12,halfHeight-.23,.16)
    section(-6.11,7.35,halfHeight,.24,"edge","edge")
    section(.74,7.35,halfHeight,.24,"shell","lid")
    section(1.54,7.35,halfHeight,.24,"edge","seam")
    section(5.84,7.35,halfHeight,.24,"shell","lid")
    section(6.08,7.11,5.6,.16,"rim","lid")
    -- Recess the rectangular glass just inside the bezel.
    section(6.08,6.04,4.55,.21,"rim")
    section(5.75,5.75,4.24,.18,"edge")
    section(5.93,5.25,3.74,.19,"glass","glint")
    section(6.06,4.22,2.85,.21,"glass")
    section(6.12,2.6,1.79,.16,"glass")
    local middle=s:vertex({0,0,6.14})
    for i=1,8 do s:tri(middle,prev[i],prev[i%8+1],"glass") end
    return s
end
local pedestal=G.cutBox(11.9,2.92,12.76,{{1.03,.6,9.84,1.62,.28}})
local button=G.cutBox(.8,.71,.38,{})
local stand=G.cutBox(10.95,.85,11.86,{})
local shell=monitor()
local slot=G.cutBox(2.61,.14,.68,{})
local paint={shell=pearl,lid=white,edge=ink,seam=grey,rim=silver,glass=ink,glint=blue}
function C.crt(p,top,z)
    local y=top+9.46
    p:shape(pedestal,{body=grey,front=ink,inset=pearl},{8.34,top,z+.18})
    for _,x in ipairs({8.05,11.06}) do p:shape(button,ink,{x,top+.58,z+6.43}) end
    p:shape(stand,ink,{8.35,top+2.86,z+.18})
    p:shape(shell,paint,{8.52,y,z,yaw=-math.pi/2})
    for _,offset in ipairs({-3.02,3.02}) do p:shape(slot,grey,{12.2,y+halfHeight-.07,z+offset}) end
end

-- The lab and office stamps share a 15-pixel CRT and one or two towers.
-- Recess the glass and drive bays along the sightline. Their native UVs
-- then continue across the lip without losing a row of glass or an LED.
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
local function housing(w,rows,cap,cuts)
    local h,d=rows/rise,cap/depth
    local block=G.cutBox(w,h,d,cuts)
    return G.subdivide(block,0,function(x,y,z)
        local inset=d/2-z
        if math.abs(x)<w/2 and y>0 and y<h and inset<1 then
            y=y-inset*depth/rise
        end
        return {x,y,-inset}
    end)
end
local tube=housing(15,9,3,{{2,2/rise,11,6/rise,.65}})
local tower=housing(8,11,7,{{2,6/rise,4,3/rise,.4},{2,1/rise,4,3/rise,.3}})
-- Continue the rear shoulder into a narrower vented tube. The three
-- source rows on top belong to the hood alone.
do
    local prev
    local function section(z,w,b,t,group)
        local row={{-w,b,z},{w,b,z},{w,t,z},{-w,t,z}}
        if prev then
            for i=1,4 do
                local j=i%4+1
                tube:face(prev[i],row[i],row[j],prev[j],group)
            end
        end
        prev=row
    end
    local rear,h=-3/depth,9/rise
    section(rear,7.5,0,h)
    section(rear,6.6,.9,h-.9,"rim")
    section(rear-2.8,4.9,2.4,h-3.1,"shell")
    section(rear-4,4.9,2.4,h-3.1,"shell")
    local z=rear-4
    local y=2.4
    for i,Y in ipairs({5.2,6,6.8,7.6,8.4,9.2,h-3.1}) do
        tube:face({-4.9,y,z},{-4.9,Y,z},{4.9,Y,z},{4.9,y,z},i%2==0 and "rim" or "shell")
        y=Y
    end
end
local foot=G.cutBox(9,1.3,5.6,{})
function C.desktop(p,d,u,v,towers)
    local face=d-2.45
    local x=u+8
    p:shape(foot,{body=ink,top=G.art(u+3,v+12,9,2,21,1.06)},{x,0,face-1.2})
    p:case(x-2.5,1.3,face-3.5,x+2.5,3,face,.32,grey,pearl)
    p:foot(x,face-1,10,6,.37)
    local glass=G.art(u,v+3,15,9,21,1.13)
    p:shape(tube,{body=ink,front=glass,inset=glass,back=false,top=G.art(u,v,15,3,21,1.02),
        shell=grey,rim=ink},{x,3,face})
    local front=d-1.9
    for i=1,towers do
        local left=u+8+i*8
        local drive=G.art(left,v+4,8,11,21,1.13)
        local back=front-7/depth
        p:box(left+.48,0,back+.45,left+7.52,.68,front-.24,grey)
        p:shape(tower,{body=ink,front=drive,inset=drive,top=G.art(left,v-3,8,7),back=grey,
            left=i==1 and ink or false,right=i==towers and ink or false},{left+4,.68,front})
        p:foot(left+4,(back+front)/2,8,front-back,.37)
    end
end

-- The two keyboard patches stop at the hinges. Give each screen its own
-- inset glass and unmarked back so no painted lid appears on the keys.
local base=G.cutBox(8.06,1.18,12.12,{})
local keys=G.cutBox(6,.22,10.64,{})
local lid=G.cutBox(11.9,9.18,1.11,{{1.03,1.05,9.84,7.08,.33}})
local hinge=G.lathe({{0,0},{.78,0},{.78,11.54},{0,11.54}},8)
function C.laptop(p,x,top,z,u,v,mirror)
    local sign=mirror and -1 or 1
    local center=x+8
    p:shape(base,{body=ink,top=grey},{center+sign*.84,top,z})
    p:shape(keys,{body=ink,top=G.art(u,v,6,8)},{center+sign*1.11,top+1.18,z})
    p:shape(hinge,ink,{center-sign*2.72,top+1.23,z-5.77,pitch=math.pi/2})
    p:shape(lid,{body=ink,back=pearl,front=pearl,reveal=blue,inset=sky},
        {center-sign*2.73,top+1.22,z,yaw=sign*math.pi/2,pitch=-.555})
    p:light(center-sign,z,8,7,.035,.067,.09)
end

function C.counter(p)
    C.laptop(p,-.75,0,9.5,4,7,true)
end
return C
