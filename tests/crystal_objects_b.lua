-- luajit tests/crystal_objects_b.lua [CRYSTAL_ROOT]
-- Every model must close each solid, stay inside its cutout and show, at
-- the native field angle, exactly the texel painted at each pixel. That is
-- stricter than comparing colours and holds for every palette.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Mesh,Parts,Mask=import("mesh"),import("parts"),import("crystal_mask")
local G=import("catalogue_geometry")
local M=import("catalogue_objects_b")
local floor,min,max=math.floor,math.min,math.max

local solids={}
local box=G.box
function G:box(...)
    local first=#self.p.m.vertices+1
    box(self,...)
    solids[#solids+1]={first,#self.p.m.vertices}
end
local ledge=M.ledge
function M.ledge(g,...)
    local first=#g.p.m.vertices+1
    ledge(g,...)
    solids[#solids+1]={first,#g.p.m.vertices}
end
for name,f in pairs({profile=G.profile,screen=G.screen,cap=G.cap,join=G.join}) do
    G[name]=function(...) solids.open=true;return f(...) end
end

local function build(o,cellX,cellZ,W,H)
    solids={}
    local mesh=Mesh.new({getDimensions=function() return W,H end})
    local m=assert(Mask.new({x=cellX,z=cellZ,w=o.w,h=o.h,art={unpack(M.cutouts[o.key],1,5)}}),o.key.." cutout")
    local foot=m.y+m.h
    local p=Parts.at(mesh,nil,m.x/16,foot/16/Mesh.indoorDepth,m.x/16,m.y/16)
    M.builders[o.key](p)
    return mesh,m
end

local function topology(key,mesh)
    assert(not solids.open,key.." uses an unlabelled shell")
    local V,I=mesh.vertices,mesh.indices
    assert(#I>0 and #I%3==0,key)
    local owner={}
    for i,s in ipairs(solids) do for v=s[1],s[2] do owner[v]=i end end
    local edges,volume,used={},{},{}
    local function name(v)
        local q=V[v]
        return ("%d:%.5f/%.5f/%.5f"):format(owner[v],q[1],q[2],q[3])
    end
    for t=1,#I,3 do
        local s=assert(owner[I[t]],key.." loose triangle")
        local a,b,c=V[I[t]],V[I[t+1]],V[I[t+2]]
        local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
        assert(nx*nx+ny*ny+nz*nz>1e-14,key.." degenerate face")
        volume[s]=(volume[s] or 0)-(a[1]*nx+a[2]*ny+a[3]*nz)/6
        for i=0,2 do
            local p,q=I[t+i],I[t+(i+1)%3]
            assert(owner[q]==s,key.." face spans two solids")
            used[p]=true
            local l,r=name(p),name(q)
            local forward=l<r
            local e=forward and l.."|"..r or r.."|"..l
            local d=edges[e] or {0,0}
            d[1],d[2]=d[1]+1,d[2]+(forward and 1 or -1)
            edges[e]=d
        end
    end
    for e,d in pairs(edges) do assert(d[1]==2 and d[2]==0,key.." open edge "..e) end
    for _,v in pairs(volume) do assert(v>1e-9,key.." inside out") end
    local low=math.huge
    for i,v in ipairs(V) do
        assert(used[i],key.." unused vertex")
        for j=1,16 do assert(v[j]==v[j] and math.abs(v[j])<1e6,key.." vertex is not finite") end
        assert(v[4]>=0 and v[5]>=0 and v[4]<=1 and v[5]<=1,key.." UV range")
        low=min(low,v[2])
    end
    assert(math.abs(low)<1e-6,key.." does not reach the floor")
end

-- Orthographic projection at the field angle, one sample per pixel centre.
local function project(key,mesh,m,W,H)
    local near,texel={},{}
    local V,I=mesh.vertices,mesh.indices
    local rise,run=Mesh.indoorRise,Mesh.indoorDepth
    for t=1,#I,3 do
        local x,y,d,q={},{},{},{}
        for i=1,3 do
            local v=V[I[t+i-1]]
            q[i]=v
            x[i],y[i]=v[1]*16,(v[3]*run-v[2]*rise)*16
            d[i]=v[2]*run+v[3]*rise
        end
        local area=(x[2]-x[1])*(y[3]-y[1])-(x[3]-x[1])*(y[2]-y[1])
        if area>1e-6 then
            for row=floor(min(y[1],y[2],y[3])),floor(max(y[1],y[2],y[3])) do
                for col=floor(min(x[1],x[2],x[3])),floor(max(x[1],x[2],x[3])) do
                    local X,Y=col+.5,row+.5
                    local b=((x[1]-X)*(y[3]-Y)-(x[3]-X)*(y[1]-Y))/-area
                    local c=((x[2]-X)*(y[1]-Y)-(x[1]-X)*(y[2]-Y))/-area
                    local a=1-b-c
                    if a>=-1e-7 and b>=-1e-7 and c>=-1e-7 then
                        local at=row*W+col
                        local depth=a*d[1]+b*d[2]+c*d[3]
                        if not near[at] or depth>near[at]+1e-7 then
                            near[at]=depth
                            local u=(a*q[1][4]+b*q[2][4]+c*q[3][4])*W
                            local v=(a*q[1][5]+b*q[2][5]+c*q[3][5])*H
                            local l,r=q[1][13]*W,q[1][15]*W
                            local n,s=q[1][14]*H,q[1][16]*H
                            local i,j=min(.5,(r-l)/2),min(.5,(s-n)/2)
                            u,v=max(l+i,min(r-i,u)),max(n+j,min(s-j,v))
                            texel[at]=floor(v+1e-5)*W+floor(u+1e-5)
                        end
                    end
                end
            end
        end
    end
    local shown=0
    for row=0,H-1 do
        for col=0,W-1 do
            local at=row*W+col
            local want=Mask.contains(m,col-m.x,row-m.y)
            if want then
                assert(texel[at],("%s misses pixel %d,%d"):format(key,col-m.x,row-m.y))
                assert(texel[at]==at,("%s shows the wrong texel at %d,%d"):format(key,col-m.x,row-m.y))
                shown=shown+1
            else assert(not texel[at],("%s overshoots at %d,%d"):format(key,col-m.x,row-m.y)) end
            texel[at]=nil
        end
    end
    assert(not next(texel),key.." leaves the sheet")
    return shown
end

local seen,report={},{}
local pixels,triangles=0,0
for _,o in ipairs(M.samples) do
    assert(type(o.key)=="string" and type(o.family)=="string" and type(o.map)=="string")
    assert(not seen[o.key],"duplicate key "..o.key)
    seen[o.key]=true
    for _,k in ipairs({"x","z","w","h"}) do assert(o[k]%1==0 and o[k]>=(k=="w" and 1 or k=="h" and 1 or 0),o.key) end
    assert(o.builder=="catalogue_objects_b."..o.key and type(M.builders[o.key])=="function",o.key)
    if type(o.floor)=="table" then
        local u,v=unpack(o.floor)
        assert(u>=0 and v>=0 and u<o.w*16 and v<o.h*16,o.key)
    else assert(o.floor==nil or o.floor=="clear" or o.floor=="wall" or o.floor=="beside",o.key) end
    assert(o.variant==nil or type(o.variant)=="string",o.key)
    local a=assert(M.cutouts[o.key],o.key)
    assert(#a>=4 and a[1]+a[3]<=o.w*16 and a[2]+a[4]<=o.h*16,o.key)
    -- Away from the source corner, on a sheet that is not square.
    local W,H=(o.w+5)*16,(o.h+4)*16
    local mesh,m=build(o,3,2,W,H)
    topology(o.key,mesh)
    assert(Mask.validUV(m,mesh),o.key.." samples outside its cutout")
    local n=project(o.key,mesh,m,W,H)
    local raised=0
    for _,v in ipairs(mesh.vertices) do raised=max(raised,v[2]*16*Mesh.indoorRise) end
    assert(raised>=2.9 and raised<=31,o.key.." has an unlikely height")
    assert(#mesh.indices/3<=1000,o.key.." is over budget")
    -- The cave and landscape placement keeps the plan and every normal.
    local slope=1.4
    local other=Mesh.new({getDimensions=function() return W,H end})
    M.place(other,o.key,3,2,slope)
    assert(#other.vertices==#mesh.vertices,o.key)
    local foot=(m.y+m.h)/16
    for i,v in ipairs(other.vertices) do
        local q=mesh.vertices[i]
        local row=q[3]*Mesh.indoorDepth-q[2]*Mesh.indoorRise
        assert(math.abs(v[3]-v[2]/slope-row)<1e-6 and v[1]==q[1] and v[4]==q[4] and v[5]==q[5],o.key.." moved a row")
        assert((v[3]<=foot+.06 or o.key=="mobile_grille") and v[2]>=-1e-6,o.key)
        for j=6,8 do assert(math.abs(v[j]-q[j])<1e-9,o.key) end
    end
    pixels,triangles=pixels+n,triangles+#mesh.indices/3
    report[#report+1]=("%-18s %4d px %4d triangles"):format(o.key,n,#mesh.indices/3)
end
for key in pairs(M.builders) do assert(seen[key],"no sample for "..key) end
for key in pairs(M.cutouts) do assert(seen[key],"no sample for cutout "..key) end
if os.getenv("VERBOSE") then print(table.concat(report,"\n")) end

-- With an import, check each sample against the real map and count every
-- placement, larger signatures first as the live matcher does.
local root=arg and arg[1]
if root then
    local d=root.."/data/generated/"
    local world={maps=dofile(d.."maps.lua"),tilesets=dofile(d.."tilesets.lua")}
    local Grid=import("crystal_grid")
    local bySet={}
    for i,o in ipairs(M.samples) do
        local def=assert(world.maps[o.map],o.map)
        local g=Grid.new(world,o.map)
        local cells={}
        for z=0,o.h-1 do
            for x=0,o.w-1 do cells[#cells+1]=assert(g:cell(o.x+x,o.z+z),o.key.." leaves its map").signature end
        end
        assert(not g:warp(o.x,o.z),o.key.." covers a warp")
        local list=bySet[def.tileset] or {}
        bySet[def.tileset]=list
        list[#list+1]={o=o,cells=cells,order=i}
    end
    for _,list in pairs(bySet) do
        table.sort(list,function(a,b)
            if #a.cells~=#b.cells then return #a.cells>#b.cells end
            return a.order<b.order
        end)
    end
    local counts,home={},{}
    for id,def in pairs(world.maps) do
        local list=bySet[def.tileset]
        if list then
            local g=Grid.new(world,id)
            local taken={}
            for _,r in ipairs(list) do
                local o=r.o
                for z=0,g.h-o.h do
                    for x=0,g.w-o.w do
                        local fits=true
                        for i,s in ipairs(r.cells) do
                            local u,v=x+(i-1)%o.w,z+floor((i-1)/o.w)
                            if taken[v*g.w+u] or g:cell(u,v).signature~=s then fits=false break end
                        end
                        if fits then
                            for i=0,#r.cells-1 do taken[(z+floor(i/o.w))*g.w+x+i%o.w]=true end
                            counts[o.key]=(counts[o.key] or 0)+1
                            home[o.key]=home[o.key] or id==o.map and x==o.x and z==o.z
                        end
                    end
                end
            end
        end
    end
    local total=0
    local expected={ship_table=5,ship_table_long=3,ship_table_tall=1,ship_table_small=3,
        lighthouse_window=52,ruins_statue=42,ruins_script=4,ruins_plaques=4,
        pewter_statue=2,sprout_statue=2,dojo_scroll=2,switch_panel=4,gate_notice=3,lift_buttons=12,
        store_directory=12,radio_notice=14,house_notice=6,mansion_sign=3,ship_bin=6,ship_books=2,ilex_shrine=1,
        captain_chair=1,bike_tools=2,office_palm_bare=2,office_palm=2,office_plant=2,office_shrub=4,
        office_notice=1,office_fax=1,mobile_healer=1,mobile_meter=1,mobile_grille=1,booth_side=1,booth_sender=1,
        booth_receiver=1,booth_console=1,booth_cabinet=1}
    for _,o in ipairs(M.samples) do
        local n=counts[o.key] or 0
        assert(home[o.key],o.key.." does not match its own sample")
        assert(not expected[o.key] or n==expected[o.key],("%s matches %d places"):format(o.key,n))
        total=total+n
        if os.getenv("VERBOSE") then print(o.key,n) end
    end
    assert(counts.grave+counts.grave_vase==24,"graves")
    print(("%d placements in the imported maps"):format(total))
end
print(("Crystal objects B: %d models, %d exact pixels, %d triangles passed"):format(#M.samples,pixels,triangles))
