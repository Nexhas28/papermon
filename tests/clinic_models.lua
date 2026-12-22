-- Build the catalogue variants through the field placement path, with
-- a one-cell texture so that the sample rectangles read in source pixels.
local module=assert(loadfile("tools/papermon_modules.lua"))({art={}})
local Clinic,Mesh=module("clinic"),module("mesh")
local texture={getDimensions=function() return 16,16 end}
local function near(a,b) return math.abs(a-b)<.001 end

local function build(key,x,z,width,height,art)
    local cell={object={key=key,x=x,z=z,owner="clinic.lua",art=art},coll=0}
    local g={at=function() return cell end,contact=function() end,glow=function() end}
    function g:stand(i,j,h)
        assert(x==i and z==j and cell.seat)
        self.seat=h*16
    end
    local m=Mesh.new(texture)
    Clinic.populate(m,g,x,z)
    local left,right,top,bottom=math.huge,-math.huge,math.huge,-math.huge
    for _,v in ipairs(m.vertices) do
        assert(near(v[6]^2+v[7]^2+v[8]^2,1),key.." normal")
        v[1],v[2],v[3]=16*v[1],16*v[2],16*v[3]
        local row=v[3]*Mesh.indoorDepth-v[2]*Mesh.indoorRise
        left,right=math.min(left,v[1]),math.max(right,v[1])
        top,bottom=math.min(top,row),math.max(bottom,row)
        if v[9]>=0 then
            assert(v[4]>=v[13]-.001 and v[4]<=v[15]+.001 and v[5]>=v[14]-.001 and v[5]<=v[16]+.001,key.." UV")
            for i=13,16 do v[i]=16*v[i] end
        end
    end
    assert(near(right-left,width) and math.abs(bottom-top-height)<.9,key.." projected size")
    -- Check each triangle independently. A collapsed lip or a bent
    -- four-corner control pad can still report a unit vertex normal.
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        local dx,dy,dz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        local u,v,w=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local nx,ny,nz=dy*w-dz*v,dz*u-dx*w,dx*v-dy*u
        local len=math.sqrt(nx*nx+ny*ny+nz*nz)
        assert(len>1e-6 and near((nx*a[6]+ny*a[7]+nz*a[8])/len,1),key.." collapsed or bent face")
    end
    return m,g
end

local function chart(m,u,v,w,h)
    local found={}
    for _,p in ipairs(m.vertices) do
        if p[9]>=0 and near(p[13],u) and near(p[14],v) and near(p[15],u+w) and near(p[16],v+h) then
            found[#found+1]=p
        end
    end
    assert(#found>=4,"missing art at "..u..","..v)
    return found[1]
end

do
    local m=build("club_terminal",0,0,64,47)
    local gate=chart(m,-16,0,14,3)
    local leaf=chart(m,-16,3,15,8)
    local screen=chart(m,32,1,16,10)
    local rim=chart(m,32,-3,16,4)
    assert(rim[7]>.99 and near(rim[2],screen[2]+.05))
    for _,x in ipairs({32,48}) do
        for _,z in ipairs({11,17}) do
            local corner=false
            for _,v in ipairs(m.vertices) do
                if v[9]<0 and near(v[1],x) and near(v[2],screen[2]) and near(v[3],z) then corner=true end
            end
            assert(corner,"square terminal housing must support every bezel corner")
        end
    end
    local shoulder=chart(m,34,11,12,3)
    local base=chart(m,34,14,12,5)
    assert(gate[7]>.99 and leaf[8]>.99 and screen[8]>.99)
    assert(near(screen[2]-10/Mesh.indoorRise,shoulder[2]) and near(shoulder[2]-3/Mesh.indoorRise,base[2]))
    assert(near(base[2],6/Mesh.indoorRise) and near(base[3],17.05))
    local contacts={}
    for _,v in ipairs(m.vertices) do
        if near(v[2],0) and near(v[3],17) then contacts[v[1]]=true end
    end
    assert(contacts[35] and contacts[45] and not contacts[34] and not contacts[46],"terminal shadow in foot")
end

for _,down in ipairs({true,false}) do
    local m=build(down and "escalator_down" or "escalator_up",0,0,32,down and 32 or 40)
    local a=chart(m,0,down and 24 or 9,8,down and 11 or 15)
    local b=chart(m,8,down and 20 or 13,8,down and 12 or 15)
    local c=chart(m,16,16,15,16)
    assert(a[7]>.99 and b[7]>.99 and c[7]>.99,"tread art wrapped onto riser")
    local sign=down and 1 or -1
    assert((b[2]-a[2])*sign>4 and (c[2]-b[2])*sign>4,"wrong travel direction")
    if down then
        assert(near(c[2],0) and b[2]<0 and a[2]<b[2],"descending treads must start at floor height")
        local edge=false
        for _,p in ipairs(m.vertices) do
            if p[9]==21 then
                local chartStart=p[13]==0 and a or p[13]==8 and b or c
                assert(p[14]>=chartStart[14] and p[16]<=chartStart[16],"tread repeats include painted rail")
                if p[14]==chartStart[14] then
                    assert(near((p[3]-12)*Mesh.indoorDepth,p[5]*16-p[14]),"stretched tread stripes")
                end
            end
            if p[1]>16 and p[7]>.99 and p[3]>=12 and p[3]<=36 then
                assert(near(p[2],0),"raised lip at the landing")
                if p[1]==32 then edge=true end
            end
        end
        assert(edge,"landing ends before the walkable tile")
    end
    -- Every rail must carry the belt and an intact end cap.
    for _,z in ipairs({down and 8 or 5,down and 36 or 37}) do
        local left,right,belt=false,false,false
        for _,p in ipairs(m.vertices) do
            if p[3]>=z and p[3]<=z+4 then
                left=left or (p[1]==0 and p[6]<-.99)
                right=right or (p[1]==32 and p[6]>.99)
                belt=belt or (p[9]<0 and p[10]>.95 and p[11]<.5 and p[7]>.95)
            end
        end
        assert(left and right and belt,"open handrail or missing belt")
    end
end

-- Exercise the venue floor with a mixed animation frame. Keep the two
-- tiled aprons and the walkable approach, but no floor over the well.
do
    local g={x0=0,z0=0,x1=4,z1=5,primary="network",layout={width=5,height=6},contact=function() end}
    local cells,stamp={},{{0x2db,0x2dc},{0x316,0x2e4},{0x31c,0x2ec}}
    function g.key(x,z) return z*16+x end
    function g:at(x,z) return cells[self.key(x,z)] end
    function g:mid(x,z) return self:at(x,z).mid end
    function g.sample() return 0,0 end
    for z=0,5 do for x=0,4 do
        local row=stamp[z-1]
        cells[g.key(x,z)]={mid=row and row[x] or 0x281,extent={n=256},pair=g.primary}
    end end
    g:at(0,0).mid,g:at(4,0).mid=0x2a0,0x2a6
    assert(module("catalogue").scan(g)[1].key=="escalator_down")
    local m=Mesh.new(texture)
    local strips,approach=0,false
    function m.floor(_,x,z,w,d,y,_,v)
        if x>=1 and x<3 and z>=2 and z<5 then
            assert((z==2 or z==4.5) and d==.5 and w==1 and y==0 and v==z%1,"floor covers a tread")
            strips=strips+1
        elseif x==3 and z==3 then approach=y==0 and d==1 end
    end
    assert(module("venues").draw(m,g))
    assert(strips==4 and approach,"missing floor beside the descending flight")
end

for _,key in ipairs({"clinic_stool","clinic_stool_alt"}) do
    local m,g=build(key,0,0,14,14)
    local plinth,tuft=false,false
    for i,p in ipairs(m.vertices) do
        if p[2]==0 and p[8]>.99 and m.vertices[i+1] and math.abs(m.vertices[i+1][1]-p[1])>10 then plinth=true end
        if p[1]==8 and p[3]==8 and p[9]==21 and p[2]<g.seat then tuft=true end
    end
    assert(plinth and tuft and near(g.seat,7.02))
end

for _,key in ipairs({"clinic_pc","club_pc"}) do
    local m=build(key,0,1,16,32)
    local keys=chart(m,0,28,16,6)
    local glass,back=false,false
    local rear=chart(m,4,8,8,1)
    assert(keys[7]>.99 and rear[7]>.9 and rear[3]<chart(m,0,12,16,5)[3])
    for _,v in ipairs(m.vertices) do
        if v[9]==21 and v[14]==17 then
            assert(v[8]>.99 and v[3]<=keys[3]+.001,"tilted PC glass")
            if v[3]<keys[3]-.5 then glass=true end
        end
        if near(v[3],rear[3]) and near(v[2],keys[2]) and v[8]<-.99 then back=true end
    end
    assert(glass and back,"missing PC recess or detached back")
end

-- The two dividers start at the same wall. The shorter one must stop
-- before the rearmost vent of the actual PC, one cell farther forward.
do
    local pc=build("club_pc",0,3,16,32)
    local rear=math.huge
    for _,v in ipairs(pc.vertices) do rear=math.min(rear,v[3]) end
    for _,h in ipairs({32,54}) do
        local m=build("club_partition",0,0,15,h==32 and 46 or 54,{1,8,15,h})
        local front,low,high=0,math.huge,0
        local sides={}
        for _,v in ipairs(m.vertices) do
            front=math.max(front,v[3])
            low,high=math.min(low,v[2]),math.max(high,v[2])
            if v[7]>.1 and v[8]>.1 then sides.lip=true end
            if math.abs(v[6])>.99 then sides[v[6]>0]=true end
        end
        assert(near(low,0) and near(high*Mesh.indoorRise,20.75),"divider misses floor or coping")
        assert(sides.lip and sides[true] and sides[false],"missing divider return")
        if h==32 then assert(front<=rear and rear-front<.1,"PC and divider do not fit") end
    end
end

local machine=build("network_machine",0,0,96,80)
local glass=chart(machine,34,49,28,15)
local keys=chart(machine,40,66,16,6)
assert(glass[8]>.99 and keys[7]>.99 and keys[3]>glass[3],"console depth")
for _,x in ipairs({24,62}) do assert(chart(machine,x,49,10,15)[3]>glass[3],"flush network screen") end
-- Each cover ends at a riser, followed by the next cover or the controls.
-- Both banks must follow the source rows all the way around the bevel.
for _,x in ipairs({0,96}) do
    local edge={}
    for _,v in ipairs(machine.vertices) do
        local wing=v[14]==8 and v[16]==73
        local bevel=v[14]==43 and v[16]==49 or v[14]==64 and v[16]==72
        if v[9]==21 and (wing or bevel) then
            local row=80-(79-v[3])*Mesh.indoorDepth-v[2]*Mesh.indoorRise
            assert(near(v[4]*16,v[1]) and near(v[5]*16,row),"misaligned control panel art")
            if near(v[1],x) then edge[math.floor(row+.5)]=v end
        end
    end
    for row=12,44,16 do
        local top,lip,step=edge[row],edge[row+13],edge[row+16]
        assert(top and lip and step and top[2]>step[2] and top[3]<lip[3] and near(lip[3],step[3]),"open side cover")
    end
    local turn=edge[63]
    assert(turn and near(turn[3],edge[60][3]) and near((79-turn[3])*Mesh.indoorDepth,9),"detached corner pad")
    local metal=chart(machine,x==0 and 1 or 86,65,9,14)
    assert(near(metal[1],x) and near(metal[3],turn[3]) and near((turn[2]-metal[2])*Mesh.indoorRise,2),
        "silver trim misses the control pad")
    for _,v in ipairs(machine.vertices) do
        if near(v[1],x) and math.abs(v[6])>.99 and v[2]*Mesh.indoorRise<7.001 then
            assert(v[10]<.4,"light stripe interrupts outer edge")
        end
    end
end

local gate=build("gate_counter",1,0,32,56)
local rear,front=math.huge,-math.huge
for _,v in ipairs(gate.vertices) do
    rear,front=math.min(rear,v[3]),math.max(front,v[3])
end
assert(near(rear,16) and near(front,80),"counter lip misses its four occupied rows")
local work=chart(gate,16,24,16,12)
assert(near(work[2]*Mesh.indoorRise,8),"counter height must match the eight-row apron")
assert(near(chart(gate,0,71,29,2)[2],work[2]),"extra lip above the red trim")
assert(near(chart(gate,16,69,16,1)[2],work[2]),"painted turn stretched over the worktop")
assert(near(work[2],chart(gate,0,15,16,8)[2]) and near(work[2],chart(gate,0,60,16,11)[2]))
assert(chart(gate,20,37,8,11)[2]>work[2],"pad embedded in counter")
for i=1,#gate.indices,3 do
    local a,b,c=gate.vertices[gate.indices[i]],gate.vertices[gate.indices[i+1]],gate.vertices[gate.indices[i+2]]
    if math.min(a[1],b[1],c[1])<15 then
        assert(math.min(a[3],b[3],c[3])>=64 or math.max(a[3],b[3],c[3])<=31,"closed attendant recess")
    end
end
print("Clinic models: tread direction, seat supports, live controls and open counter passed")
