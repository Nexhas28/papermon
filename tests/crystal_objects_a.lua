-- Shop, facility and rooftop objects. No argument checks shape and coverage.
-- An import root also checks every placement in the real maps. A second
-- directory with native MAP.rgba captures compares the finished colours.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local G,Mask,Mesh,Parts=import("catalogue_geometry"),import("crystal_mask"),import("mesh"),import("parts")
local Set=import("catalogue_objects_a")
local floor,abs,huge=math.floor,math.abs,math.huge

-- Pixels in the cutout that no part draws: baked shadows and corner pixels.
local cleared={fuji_shelf=20,fuji_shelf_right=20,bike=16,flower_box=20,flower_box_long=20,
    roof_table=10,roof_vending=1,skylight_rail=190}
-- Placements over the whole import, by reference cells. The Mart shelf also
-- makes up the 19 end displays, where the existing pair of shelves wins.
local placed={mart_side_shelf=51,gift_shelf=6,bike_shelf=1,bike=5,bike_window=1,flower_box=21,flower_box_long=2,
    fuji_shelf=1,fuji_shelf_right=1,facility_shelf=7,rocket_shelf=2,plant_turbines=1,plant_turbines_front=1,
    rocket_turbines=1,rocket_statue=5,couch=6,binoculars=3,roof_vending=1,roof_table=2,roof_planter=3,skylight_rail=1}

local function build(s,x,z,W,H)
    local art=Set.cutouts[s.key]
    local m=assert(Mask.new({x=x,z=z,w=s.w,h=s.h,art=art}),s.key.." has an invalid cutout")
    local mesh=Mesh.new({getDimensions=function() return W,H end})
    local p=Parts.at(mesh,nil,m.x/16,(m.y+m.h)/16/Mesh.indoorDepth,m.x/16,m.y/16)
    Set.builders[s.key](G.new(p,m.h),m.w,m.h,m)
    return m,mesh
end

-- Each directed edge needs one partner running the other way. Welding equal
-- points across parts keeps this true for touching solids.
local function closed(key,mesh)
    local edges,volume={},0
    local V,I=mesh.vertices,mesh.indices
    local function name(v) return string.format("%d/%d/%d",v[1]*16e4+.5,v[2]*16e4+.5,v[3]*16e4+.5) end
    for t=1,#I,3 do
        local a,b,c=V[I[t]],V[I[t+1]],V[I[t+2]]
        local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
        assert(nx*nx+ny*ny+nz*nz>1e-14,key.." has an empty triangle")
        for _,v in ipairs({a,b,c}) do
            assert(nx*v[6]+ny*v[7]+nz*v[8]<0,key.." has a reversed face")
        end
        volume=volume-(a[1]*nx+a[2]*ny+a[3]*nz)
        local p,q,r=name(a),name(b),name(c)
        for _,e in ipairs({{p,q},{q,r},{r,p}}) do
            local forward,back=e[1]..":"..e[2],e[2]..":"..e[1]
            if (edges[back] or 0)>0 then edges[back]=edges[back]-1
            else edges[forward]=(edges[forward] or 0)+1 end
        end
    end
    for _,n in pairs(edges) do assert(n==0,key.." has an open edge") end
    assert(volume>0,key.." is inside out")
end

-- Sample the nearest surface at every native pixel, seen from the field angle.
local function project(m,mesh)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local near,texel={},{}
    local V,I=mesh.vertices,mesh.indices
    local function view(v)
        return v[1]*16-m.x,(v[3]*depth-v[2]*rise)*16-m.y,v[2]*depth+v[3]*rise
    end
    for t=1,#I,3 do
        local a,b,c=V[I[t]],V[I[t+1]],V[I[t+2]]
        local ax,ay,az=view(a)
        local bx,by,bz=view(b)
        local cx,cy,cz=view(c)
        local area=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay)
        if abs(area)>1e-7 then
            for y=floor(math.min(ay,by,cy)),math.ceil(math.max(ay,by,cy)) do
                for x=floor(math.min(ax,bx,cx)),math.ceil(math.max(ax,bx,cx)) do
                    local p=((x+.5-ax)*(cy-ay)-(cx-ax)*(y+.5-ay))/area
                    local q=((bx-ax)*(y+.5-ay)-(x+.5-ax)*(by-ay))/area
                    if p>=-1e-7 and q>=-1e-7 and p+q<=1+1e-7 then
                        local d=az+(bz-az)*p+(cz-az)*q
                        local key=(y+64)*512+x+64
                        if d>(near[key] or -huge)+1e-7 then
                            local u=a[4]+(b[4]-a[4])*p+(c[4]-a[4])*q
                            local v=a[5]+(b[5]-a[5])*p+(c[5]-a[5])*q
                            u,v=math.max(a[13],math.min(a[15],u)),math.max(a[14],math.min(a[16],v))
                            near[key]=d
                            texel[key]={x,y,floor(u/mesh.su*16+1e-5),floor(v/mesh.sv*16+1e-5)}
                        end
                    end
                end
            end
        end
    end
    return texel
end

local function coverage(key,m,texel)
    local n,ink=0,0
    for _,p in pairs(texel) do
        assert(Mask.contains(m,p[1],p[2]),key.." draws past its sprite at "..p[1]..","..p[2])
        n=n+1
    end
    for y=0,m.h-1 do for x=0,m.w-1 do if Mask.contains(m,x,y) then ink=ink+1 end end end
    assert(ink-n==(cleared[key] or 0),key.." leaves "..ink-n.." pixels undrawn")
end

local seen,triangles={},0
for _,s in ipairs(Set.samples) do
    assert(not seen[s.key] and s.builder=="venue."..s.key and s.family and s.variant,s.key)
    assert(Set.builders[s.key] and Set.cutouts[s.key] and placed[s.key],s.key.." is incomplete")
    assert((s.floor==nil or s.floor=="keep" or s.floor=="open") and s.w>0 and s.h>0,s.key)
    seen[s.key]=true
    -- Move the object off its source cell to catch absolute charts.
    local m,mesh=build(s,3,2,256,256)
    assert(#mesh.indices>0 and Mask.validUV(m,mesh),s.key.." samples the background")
    local high=0
    for _,v in ipairs(mesh.vertices) do
        for i=1,16 do assert(v[i]==v[i] and abs(v[i])<huge,s.key) end
        assert(v[2]>=-1e-6 and v[4]>=0 and v[4]<=1 and v[5]>=0 and v[5]<=1,s.key)
        high=math.max(high,v[2])
    end
    assert(high>0,s.key.." is flat")
    closed(s.key,mesh)
    coverage(s.key,m,project(m,mesh))
    triangles=triangles+#mesh.indices/3
end
for key in pairs(Set.builders) do assert(seen[key],key.." has no sample") end
for key in pairs(Set.cutouts) do assert(seen[key],key.." has no builder") end

local compared,count=0,0
if arg[1] then
    local dir=arg[1].."/data/generated/"
    local world={maps=dofile(dir.."maps.lua"),tilesets=dofile(dir.."tilesets.lua")}
    local Grid,Scene=import("crystal_grid"),import("crystal_scene")
    local grids={}
    local function grid(id)
        local def=world.maps[id]
        grids[id]=grids[id] or Grid.new(world,id,{getDimensions=function() return def.width*32,def.height*32 end})
        return grids[id]
    end
    for _,s in ipairs(Set.samples) do
        local def=assert(world.maps[s.map],s.map)
        local cells,home={},grid(s.map)
        for z=0,s.h-1 do for x=0,s.w-1 do
            local c=assert(home:cell(s.x+x,s.z+z),s.key.." leaves its map")
            cells[#cells+1]=c.signature
            assert(not c.warp,s.key.." covers a warp")
        end end
        local hits=0
        for id,other in pairs(world.maps) do
            if other.tileset==def.tileset and Scene.profile(other)=="rooms" then
                local g=grid(id)
                for z=0,g.h-s.h do for x=0,g.w-s.w do
                    local same=true
                    for i,signature in ipairs(cells) do
                        local c=g:cell(x+(i-1)%s.w,z+floor((i-1)/s.w))
                        if not c or c.signature~=signature then same=false break end
                    end
                    if same then
                        hits=hits+1
                        local W,H=other.width*32,other.height*32
                        local m,mesh=build(s,x,z,W,H)
                        assert(Mask.validUV(m,mesh),id.." "..s.key)
                        local file=arg[2] and assert(io.open(arg[2].."/"..id..".rgba","rb"))
                        if file then
                            local px=file:read("*a")
                            file:close()
                            assert(#px==W*H*4,id.." capture has another size")
                            local function colour(u,v) return px:sub((v*W+u)*4+1,(v*W+u)*4+4) end
                            for _,p in pairs(project(m,mesh)) do
                                assert(colour(m.x+p[1],m.y+p[2])==colour(p[3],p[4]),
                                    id.." "..s.key.." differs at "..p[1]..","..p[2])
                                compared=compared+1
                            end
                        end
                    end
                end end
            end
        end
        assert(hits==placed[s.key],s.key.." has "..hits.." placements")
        count=count+hits
    end
end
print(string.format("Crystal objects A: %d closed models, %d triangles, %d real placements, %d native pixels matched",
    #Set.samples,triangles,count,compared))
