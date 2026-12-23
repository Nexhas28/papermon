-- Run from the repository root with luajit tests/cliffedges.lua.
-- Exercise all eight-neighbour configurations of an ordinary dry cliff.
local mesh=dofile("mods/papermon/mesh.lua")
local function noop() end
local modules={contour=dofile("mods/papermon/contour.lua"),art={ground=noop,rim=noop,tile=noop,twin=noop}}
modules.reefart=dofile("mods/papermon/reefart.lua")
local land=assert(loadfile("mods/papermon/landforms.lua"))({},function(name) return modules[name] or {} end)
local tex={getDimensions=function() return 128,128 end}
local g={originX=7,originZ=-6,sources={},contact=noop,blocked=function() return true end,
    sampleOr=function() return 0,0 end,motif=function() return 1,0 end}
function g:at(x,z) return self.cells[z*8+x] end
function g:mid(x,z) local c=self:at(x,z);return c and c.mid or -1 end
local function stone(raised) return {mid=0x71,coll=7,beh=0,upperRock=raised} end
for _,raised in ipairs({false,true}) do
    for mask=0,255 do
        g.cells={[0]=stone(raised)}
        local exposed,bit=4,1
        for z=-1,1 do for x=-1,1 do
            if x~=0 or z~=0 then
                if math.floor(mask/bit)%2==1 then
                    g.cells[z*8+x]=stone(raised)
                    if x==0 or z==0 then exposed=exposed-1 end
                end
                bit=bit*2
            end
        end end
        local m=mesh.new(tex)
        assert(land.raise(m,g,0,0,g.cells[0]))
        local wall,sloped,corner=0,false,false
        local bends=0
        for _,k in ipairs({-1,1}) do
            for _,j in ipairs({-1,1}) do
                if not g:at(k,0) and not g:at(0,j) then bends=bends+1 end
            end
        end
        for _,p in ipairs(m.vertices) do
            local x,y,z=p[1],p[2],p[3]
            assert(x*16%1==0 and z*16%1==0 and y*16%1==0,"off-grid vertex")
            if p[9]==21 then
                assert(x>=0 and x<=1 and z>=0 and z<=1,"wall outside footprint")
                if y==0 or y==.75 then assert(p[10]<p[12] and p[12]<1,"missing cool shade at cliff foot") end
                if y==1 or y==1.75 then assert(p[10]>1,"missing light on bevel") end
                if p[7]>.2 then sloped=true end
                if math.abs(p[6]*p[8])>.01 then corner=true end
                wall=wall+1
            elseif p[7]>0 then
                assert(y==1 or (raised and y==1.75),"uneven crest")
                assert(p[10]==1 and p[12]==1,"face shadow on flat cap")
                assert(math.abs(p[4]*8-x)<1e-6 and math.abs(p[5]*8-z)<1e-6,"stretched cap")
            end
        end
        if bends>0 then assert(sloped and corner,"missing bevel") end
        for i=1,#m.indices,3 do
            local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            local u,v,w=b[1]-a[1],b[2]-a[2],b[3]-a[3]
            local h,j,k=c[1]-a[1],c[2]-a[2],c[3]-a[3]
            assert((v*k-w*j)^2+(w*h-u*k)^2+(u*j-v*h)^2>0,"collapsed face")
        end
        assert(wall==(exposed+2*bends)*(raised and 16 or 8),"missing or internal face")
    end
end
print("512 dry cliff configurations passed")
-- On long banks measure the main front faces separately from the top bevel.
g.cells={}
for x=-1,1 do for z=-1,0 do g.cells[z*8+x]=stone(true) end end
local m=mesh.new(tex)
assert(land.raise(m,g,0,0,g.cells[0]))
local spans={}
for _,p in ipairs(m.vertices) do
    if p[9]==21 and p[8]>0 then spans[p[2]]=p[3] end
end
assert(spans[0]-spans[14/16]==4/16,"lower face slope")
assert(spans[.75]-spans[1.75-2/16]==3/16,"upper face slope")
modules.archway=dofile("mods/papermon/archway.lua")
local withArch=assert(loadfile("mods/papermon/landforms.lua"))({},function(name) return modules[name] or {} end)
g.cells[0].mid=0xa9
g.cells[0].upperRock=false
m=mesh.new(tex)
assert(withArch.raise(m,g,0,0,g.cells[0]))
local count=0
for _,p in ipairs(m.vertices) do
    if p[9]==-1 and p[2]>.1 then
        local offset=p[3]-1+p[2]*4/14
        assert(offset>-.02 and offset<.07,"detached entrance")
        count=count+1
    end
end
assert(count>0)
print("Face setbacks and arch alignment passed")

-- Route 4 has mirrored bends joining a side jump to a south-facing run.
g.swatch=function() return 0,0 end
for _,id in ipairs({0x8d,0x8e,0x9d,0x9e}) do
    local side=id%2==1 and -1 or 1
    g.cells={
        [-8]={mid=side<0 and 0x85 or 0x86,beh=side<0 and 0x39 or 0x38},
        [0]={mid=id,beh=0},
        [-side]={mid=0x87,beh=0x3b}
    }
    local function draw(x,z)
        local part=mesh.new(tex)
        assert(land.raise(part,g,x,z,g:at(x,z)))
        local normals={}
        for _,p in ipairs(part.vertices) do
            if p[9]==5 then
                local key=p[1]..","..p[3]
                local prev=normals[key] or p
                assert(prev[6]==p[6] and prev[7]==p[7] and prev[8]==p[8],"crease across ledge turf")
                normals[key]=p
                assert(math.abs(p[4]*8+x-p[1])<1e-6 and math.abs(p[5]*8+z-p[3])<1e-6,"stretched turf")
            else
                assert(p[9]==28 and p[6]*side+p[8]>0,"inward ledge face")
            end
        end
        return part
    end
    local bend=draw(0,0)
    local function seam(part,axis,pos)
        local high
        for _,p in ipairs(part.vertices) do
            if p[axis]==pos and p[2]>0 then high=p end
        end
        return high
    end
    local function joined(part,axis,pos)
        local a,b=seam(bend,axis,pos),seam(part,axis,pos)
        assert(a and b and a[2]==b[2] and a[4-axis]==b[4-axis],"split ledge bend")
    end
    local vertical,horizontal=draw(0,-1),draw(-side,0)
    joined(vertical,3,0)
    joined(horizontal,1,side<0 and 1 or 0)
    -- Route 7 and Saffron have a bend with no continuing side jump.
    g.cells[-8]=nil
    bend=draw(0,0)
    joined(horizontal,1,side<0 and 1 or 0)
    assert(not seam(bend,3,0),"uncapped side at end of bend")
    assert(not seam(vertical,3,-1) and not seam(horizontal,1,side<0 and 2 or -1),"raised open end")
end
-- On Route 22 and Route 4 the rock is wider at the lip than at ground
-- level. Check both ends of a single tile in each jump direction.
for _,beh in ipairs({0x3b,0x39,0x38}) do
    local axis=beh==0x3b and 1 or 3
    g.cells={[0]={mid=beh==0x3b and 0x87 or beh==0x39 and 0x85 or 0x86,beh=beh}}
    local part=mesh.new(tex)
    assert(land.raise(part,g,0,0,g.cells[0]))
    -- A stamp crossing either side of the lip must follow the actual
    -- triangles, and sample the same ellipse on the adjoining flat floor.
    local shadow=mesh.new(tex)
    shadow:contactShadow(g,.5,.5,1,0,12)
    assert(#shadow.vertices==0,"airborne actor casts a second shadow")
    shadow:contactShadow(g,.5,.5,1,0,3)
    for _,p in ipairs(shadow.vertices) do assert(p[10]==.5,"contact failed to fade across ledge") end
    shadow=mesh.new(tex)
    shadow:contactShadow(g,.5,.5,1,0)
    local surface=g:at(0,0).ledgeSurface
    assert(#surface>0 and #shadow.vertices==#surface+4,"missing ledge shadow")
    for i,p in ipairs(shadow.vertices) do
        local q=surface[i]
        if q then
            assert(p[1]==q[1] and p[2]==q[2]+.013 and p[3]==q[3],"detached shadow")
        end
        assert(p[9]==7 and math.abs(p[4]*.5425+.5-p[1])<1e-6 and math.abs(p[5]*.2945+.5-p[3])<1e-6,
            "split shadow coordinates")
    end
    for _,p in ipairs(part.vertices) do
        if p[9]==5 then
            assert(p[10]==1 and p[12]==1,"rock shade leaked onto turf")
            assert(p[7]>.98 and (p[2]>0 or p[7]==1),"hard lighting seam on turf")
            -- Screen-space contact uses real elevation, independent of
            -- the softened lighting normals. Check the full cross-section
            -- against the lower occlusion threshold in air.glsl.
            if p[2]>0 and p[axis]==.5 then
                local run=beh==0x39 and 1-p[1] or p[4-axis]
                local elevation=p[2]/math.sqrt(run*run+p[2]*p[2])
                assert(elevation<.42,"turf rise casts a false contact line at the heel")
            end
        end
    end
    local lip,foot={1,0},{1,0}
    for _,p in ipairs(part.vertices) do
        if p[9]==28 then
            if p[2]==0 then assert(p[10]<1,"unshaded ledge foot") end
            -- A full-height lip one pixel from the boundary stretches
            -- grass up the side and casts a spike into the adjacent gap.
            local inset=math.min(p[axis],1-p[axis])
            assert(p[2]<=inset,"steep turf at open ledge tip")
            local edge=p[2]>0 and lip or foot
            edge[1]=math.min(edge[1],p[axis])
            edge[2]=math.max(edge[2],p[axis])
        end
    end
    assert(lip[1]<foot[1] and foot[1]<foot[2] and foot[2]<lip[2],"reversed ledge taper")
    -- Simulate writing the next terrain buffer while these shadows are
    -- still on screen. Every triangle referenced by the cell must survive.
    local pool,live=part:recycle()
    local protected={}
    for _,v in ipairs(live) do protected[v]=true end
    for _,v in pairs(pool) do assert(not protected[v],"live ledge vertex offered for reuse") end
    for _,v in ipairs(surface) do assert(protected[v],"lost ledge triangle during streaming") end
end
print("Jump ledge bends, turf scale and tapered ends passed")

-- Route 4's staggered bank has an inside turn directly above an outside one.
g.cells={[-1]={mid=0x87,beh=0x3b},[0]={mid=0x6f,beh=0},
    [8]={mid=0x8d,beh=0},[9]={mid=0x87,beh=0x3b}}
local function crestAt(x,z,axis,pos)
    local part=mesh.new(tex)
    assert(land.raise(part,g,x,z,g:at(x,z)))
    for _,p in ipairs(part.vertices) do
        if p[9]==28 and p[axis]==pos and p[2]>0 then return p end
    end
    error("missing inside ledge rim")
end
for _,edge in ipairs({{-1,0,1,0},{0,1,3,1}}) do
    local a=crestAt(unpack(edge))
    local b=crestAt(0,0,edge[3],edge[4])
    assert(b[6]<0 and b[8]>0,"reversed inside face")
    for j=1,3 do assert(a[j]==b[j],"detached inside ledge") end
end
g.cells[-1]=nil
assert(not land.raise(mesh.new(tex),g,0,0,g.cells[0]),"unrelated tile treated as a bend")
print("Inside ledge turn passed")

-- One continuous face between two raised paths, including the end
-- beside a stair and the part backed by a second course of rock.
local source=assert(loadfile("mods/papermon/plateau.lua"))
local function interactions() return {behaviors={test={[0x91]=0x2a,[0x99]=0x3b}}} end
modules.gates=dofile("mods/papermon/gates.lua")
modules.routelevels=dofile("mods/papermon/routelevels.lua")
local function grid(w,h)
    local q=setmetatable({high=true,x0=0,z0=0,x1=w-1,z1=h-1,width=w,height=h,cells={}},{__index=g})
    function q.key(x,z) return z*64+x end
    function q:at(x,z) return self.cells[self.key(x,z)] end
    for z=0,h-1 do for x=0,w-1 do q.cells[q.key(x,z)]=stone(false) end end
    return q
end
modules.mesh=mesh
modules.ridgewall=dofile("mods/papermon/ridgewall.lua")
modules.tiers=dofile("mods/papermon/tiers.lua")
modules.outskirts=assert(loadfile("mods/papermon/outskirts.lua"))({},function(name) return modules[name] end)
modules.water={wet=function(behavior) return behavior==0x11 end}
modules.strata=assert(loadfile("mods/papermon/strata.lua"))({},function(name) return modules[name] end)
local banks=assert(loadfile("mods/papermon/banks.lua"))({},function(name) return modules[name] end)
modules.banks=banks
modules.craters=dofile("mods/papermon/craters.lua")
modules.caveforms=assert(loadfile("mods/papermon/caveforms.lua"))({},function(name) return modules[name] or {} end)
modules.outcrops=assert(loadfile("mods/papermon/outcrops.lua"))({},function(name) return modules[name] or {} end)
local plateau=setfenv(source,setmetatable({require=interactions},{__index=_G}))({},function(name) return modules[name] end)
local valley="general__rom_082d507c"
local field=grid(7,7)
field.outdoor=true
field.bankHeight=banks.rise(field)
-- Give clean source tiles distinct positions in the synthetic sheet.
local samples={[8]=0,[0x71]=1,[0x73]=2,[0x75]=3,[0x7c]=4,[0x79]=5}
function field.sampleOr(_,id) return assert(samples[id]),6 end
local low=field.bankHeight
local high=2*low
-- A single dense course must give the streamer back control while
-- tracing the ridge and while interpolating the exposed top.
do
    local patch=grid(12,48)
    patch.outdoor,patch.bankHeight=true,low
    patch.checkpoint=coroutine.yield
    local job=coroutine.create(function() banks.plan(patch,land.ridge) end)
    local tracing,interpolating=false,false
    while coroutine.status(job)~="dead" do
        local ok,step=coroutine.resume(job)
        assert(ok,step)
        if step then
            assert(step==patch)
            local start,finish=patch:at(0,0),patch:at(11,47)
            if start.course and not finish.course then tracing=true end
            if start.capCorners and not finish.capCorners then interpolating=true end
        end
    end
    assert(tracing and interpolating,"uninterrupted bank preparation")
    for _,c in pairs(patch.cells) do
        assert(c.bankBase==0 and not c.course and #c.capCorners==4)
        for _,h in ipairs(c.capCorners) do assert(h==low,"interrupted ridge changed height") end
    end
end
-- A distant break in the lower row enters the patch as the camera
-- scrolls. Its exposed floor cannot pull the upper course off its support.
for _,width in ipairs({3,6}) do
    local patch=grid(width,3)
    patch.outdoor,patch.bankHeight=true,low
    for x=0,width-1 do
        patch:at(x,0).mid=0x7c
        patch:at(x,1).mid=x==4 and 8 or 0x79
        patch:at(x,2).mid=8
    end
    banks.plan(patch,land.ridge)
    assert(patch:at(1,0).bankBase==low and patch:at(1,1).bankBase==0,"stack changed with patch width")
end
assert(math.abs(mesh.outdoorDepth+math.sqrt(1-mesh.outdoorDepth^2)*low-1)<.025,"outdoor slope projection")
-- A freestanding rock sits on a path above a second face. There
-- is no sandy strip between the two drops. The back is at grade.
for z=0,6 do for x=0,6 do
    local c=field:at(x,z)
    c.pair,c.mid,c.coll=valley,8,0
    if z>0 and z<4 then c.plate=high elseif z>=5 then c.plate=low end
end end
local function row(z,ids)
    for x,id in ipairs(ids) do
        local c=field:at(x,z)
        c.mid,c.coll,c.plate=id,7,nil
    end
end
row(1,{0x68,0x69,0x69,0x6a})
row(2,{0x88,0x71,0x71,0x8a})
row(3,{0x90,0x7c,0x7c,0x7a})
row(4,{0x79,0x79,0x79,0x79})
field:at(5,4).steps={flight=true,low=low,high=high}
local rubble=assert(loadfile("mods/papermon/rubble.lua"))({},function(name) return modules[name] end)
-- The silhouette survives palette changes and replacement of the
-- surrounding path. A different shape in the same slot must fail.
function modules.art.tile(ts,id) return ts and ts[id] end
function modules.art.pixel(_,t,x,z) return t.read(x,z) end
-- Only the valley sheet paints recognised grass around its stamps.
-- The corners of a nested tier are surrounded by the rock below it.
local nested={[0x6b]=true,[0x6c]=true,[0x6d]=true,[0x7b]=true,[0x7c]=true,[0x7d]=true}
function modules.art.margin(_,c) return c.pair==valley and not nested[c.mid] and 1 end
function modules.art.groundSample() return 7,6 end
local function stoneSample(offset,soil)
    return {read=function(x,z)
        if x<2 or x>13 or z<2 then return soil end
        return offset+(x+z)%5
    end}
end
field.sources[valley]={[0x9f]=stoneSample(10,1),[0x30d]=stoneSample(20,3),
    [0x207]={read=function() return 3 end},[0x399]=stoneSample(40,2)}
assert(rubble.loose(field.sources[valley],0x399) and not rubble.loose(field.sources[valley],0x207))
do
    -- Alternate floors keep the cave stone's silhouette. A wall
    -- using the same colours with a different centre must not match.
    local sheet={[0x281]={read=function() return 1 end},[0x282]=stoneSample(10,1),
        [0x308]=stoneSample(10,3),[0x309]=stoneSample(10,3)}
    local sample=sheet[0x309].read
    sheet[0x309].read=function(x,z) return x==8 and z==8 and 10 or sample(x,z) end
    assert(rubble.caveSkin(sheet,0x308)==0x282 and not rubble.caveSkin(sheet,0x309),"misclassified cave stone")
end
local stoneCell=field:at(5,1)
stoneCell.plate,stoneCell.coll,stoneCell.mid=nil,7,0x30d
rubble.outdoors(field,5,1,stoneCell)
plateau.join(field,land.ridge)
assert(stoneCell.plate==high and stoneCell.infill==0x207 and stoneCell.gardenRock,"missing sand beneath edge boulder")
banks.plan(field,land.ridge)
for z=1,4 do for x=1,4 do
    local c=field:at(x,z)
    assert(c.bankBase==(z==4 and low or high),"broken stacked bank")
    local part=mesh.new(tex)
    assert(banks.draw(part,field,x,z,c))
    local area,turn,turf=0,false,false
    for i=1,#part.indices,3 do
        local first,second,third=unpack(part.indices,i,i+2)
        local a,b,d=part.vertices[first],part.vertices[second],part.vertices[third]
        if a[7]>0 then
            local size=(b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1])
            area=area+size/2
            local u,v=a[4]*8-a[1]+x,a[5]*8-a[3]+z
            -- The painted toe meets open ground. It takes the ground
            -- material instead of the tile's native grass, but never
            -- on the shelf of a lower course.
            if a[9]==5 and z~=1 then
                assert(u==7 and v==6 and a[2]==c.bankBase and b[2]==c.bankBase and d[2]==c.bankBase,"raised or native toe")
                turf=true
            elseif z==1 and (x==2 or x==3) then
                assert(u==x and v==z and a[9]==0,"straight rear rim lost its painted crest")
            elseif z==1 then
                assert(v==6 and u>=0 and u<=3,"mixed grass and rock on back edge")
                if u==0 then
                    assert(a[2]==high and b[2]==high and d[2]==high,"grass lifted onto crest")
                    assert(a[9]==5,"turf behind a raised corner lit as rock")
                elseif u==2 or u==3 then
                    assert(u==(x==1 and 2 or 3),"wrong slope orientation")
                end
            else
                assert(u==x and v==z,"outdoor cliff lost native texture")
            end
            for j=i,i+2 do
                local point=part.vertices[part.indices[j]]
                assert(point[4]*8-u==point[1]-x and point[5]*8-v==point[3]-z,"stretched outdoor tile")
                if z==1 and point[3]==z and point[2]>high and point[2]<high+low then turn=true end
                if z>=3 and (x==2 or x==3) then
                    local depth=point[3]-z
                    assert(depth==0 or depth==2/16 or depth==15/16 or depth==1,"extra shelf on front")
                    assert(point[2]==c.bankBase+(depth<.5 and low or 0),"detached course")
                    if point[9]==21 and point[7]<.99 then
                        assert(depth<.5 and point[10]>1 or depth>.5 and point[10]<1,"shade ignores course height")
                    end
                end
            end
        end
    end
    assert(area==1,"outdoor cliff missing or doubled")
    assert(turf==(z==4 or z==2 and (x==1 or x==4)),"native grass on an open toe")
    if z==1 and (x==1 or x==4) then assert(turn,"pointed rear corner") end
end end
print("Stacked outdoor slopes and native pixel scale passed")

-- Look across the pool at the three tiles where the inner ridge
-- rises from the first course. Each cut must meet the row behind it.
for _,id in ipairs({0x330,0x338,0x32f,0x6b,0x6c,0x6d}) do
    local pool=grid(1,2)
    pool.outdoor,pool.bankHeight,pool.sampleOr=true,low,field.sampleOr
    for z=0,1 do
        local c=pool:at(0,z)
        c.mid=z==0 and (id<0x200 and 0x69 or 0x2dc) or id
        c.pair,c.weld,c.buttress=id<0x200 and "other" or valley,true,id>=0x200
    end
    banks.plan(pool,land.ridge)
    pool:at(0,1).bankBase=low
    local function edge(z)
        local part=mesh.new(tex)
        assert(banks.draw(part,pool,0,z,pool:at(0,z)))
        local points={}
        for _,p in ipairs(part.vertices) do
            if p[3]==1 then
                assert(p[7]>0 and (not points[p[1]] or points[p[1]]==p[2]),"vertical split at pool ridge")
                points[p[1]]=p[2]
            end
        end
        return points
    end
    local upper,lower=edge(1),edge(0)
    assert(upper[(id==0x32f or id==0x6d) and 0 or 1]==1.5*low,"abrupt rise on inner bank")
    for x,h in pairs(upper) do assert(lower[x]==h,"unmatched upper ridge") end
    for x,h in pairs(lower) do assert(upper[x]==h,"unmatched lower ridge") end
end
print("Pool ridge joins passed")

-- A walkable mouth shares the front course, including beneath a second tier.
do
    local q=grid(3,3)
    q.outdoor,q.bankHeight,q.sampleOr=true,low,field.sampleOr
    for x=0,2 do
        q:at(x,0).mid=0x7c
        q:at(x,1).mid=0x79
        q:at(x,2).mid=8
    end
    local door=q:at(1,1)
    door.mid,door.beh,door.coll=0xa9,0x60,113
    banks.plan(q,land.ridge)
    assert(door.bankDoor and door.bankEdges==q:at(0,1).bankEdges and door.bankBase==0,"isolated doorway")
    assert(q:at(1,0).bankBase==low,"broken shelf above entrance")
    local part=mesh.new(tex)
    banks.draw(part,q,1,1,door)
    local throat=0
    for _,p in ipairs(part.vertices) do
        assert(p[2]<=low,"entrance projects above the crest")
        if p[9]==-1 and p[2]>.1 then
            local offset=p[3]-1-15/16+p[2]*13/16/low
            assert(offset>-.02 and offset<.07,"detached arch on folded bank")
            throat=throat+1
        end
    end
    assert(throat>0,"missing arch on folded bank")
end

do
    local mound=grid(5,4)
    mound.outdoor,mound.bankHeight,mound.sampleOr=true,low,field.sampleOr
    for z,ids in ipairs({{8,0x6b,0x6c,0x6d,8},{0x68,0x73,0x71,0x75,0x6a},
            {0x70,0x7b,0x7c,0x7d,0x72},{0x78,0x79,0x79,0x79,0x7a}}) do
        for i,id in ipairs(ids) do
            local c=mound:at(i-1,z-1)
            c.mid,c.pair=id,valley
        end
    end
    banks.plan(mound,land.ridge)
    local padded={}
    function modules.art.rockCorner(_,x,z,mirror)
        assert(z==3 and mirror==(x==4),"wrong corner trim")
        padded[x]=true
    end
    for _,x in ipairs({0,4}) do
        local inner=x==0 and 1 or 3
        local part=mesh.new(tex)
        banks.draw(part,mound,inner,0,mound:at(inner,0))
        local back,front
        for _,p in ipairs(part.vertices) do
            if p[7]>0 and p[1]==(x==0 and 1 or 4) then
                if p[3]==0 then back=p[2] elseif p[3]==1 then front=p[2] end
            end
        end
        assert(back==0 and front==low,"exposed shelf did not taper into the lower shoulder")
        banks.draw(part,mound,x,3,mound:at(x,3))
        assert(padded[x],"grass left on rounded rock face")
    end
end

-- A small cave landing shares its movement code with the ground.
-- Its stone border touches a taller path behind the ladder.
local sand="general__rom_082d4bfc"
local cave=grid(5,7)
cave.cave=true
cave.bankHeight=banks.rise(cave)
function cave:source(x,z) return self,x,z end
function cave:midAt(x,z) return self:mid(x,z) end
function cave:collAt(x,z) return self:at(x,z).coll end
function cave:elevAt(x,z) return self:at(x,z).elev end
local function floorCell(x,z,id,elev)
    local cell=cave:at(x,z)
    cell.coll,cell.mid,cell.elev,cell.pair=0,id,elev or 3,"test"
    return cell
end
floorCell(2,0,0x281,4)
floorCell(2,2,0x296).ladder=true
floorCell(1,3,0x390)
floorCell(2,3,0x281)
floorCell(3,3,0x391)
floorCell(2,4,0x91).steps={profile={count=4},depth=1}
floorCell(2,5,0x281)
plateau.plan(cave)
cave:at(2,0).plate=cave.bankHeight
plateau.join(cave,function(q,x,z) return q:collAt(x,z)==7 end)
local flight=cave:at(2,4).steps
assert(flight.flight and flight.low==0 and flight.high==cave:at(2,2).plate,"detached cave steps")
assert(flight.high==cave.bankHeight/2 and cave:at(1,2).lowBank==flight.high,"lost low landing")
assert(not cave:at(2,1).lowBank,"merged the high bank into the ladder landing")
print("Stacked cliff faces and cave landings passed")

-- Only the painted back face comes off. Both UV slices retain their
-- native depth, with the original speckled transition below the cut.
local forms=modules.caveforms
cave.geology={top=0x291,floor=0x281}
function cave:sample(id) assert(id==self.geology.top);return 6,5 end
for _,rows in ipairs({2,3,4}) do
    cave.sources.test={[0x291]={read=function() return 2 end},[0x281]={read=function() return 1 end},
        [0x399]={read=function(_,z) return z<rows and 3 or z<rows*2 and 2 or 1 end}}
    m=mesh.new(tex)
    local c={pair="test",mid=0x399,plate=.96}
    assert(forms.rim(m,cave,1,1,c))
    local cut=1+rows/16
    assert(#m.vertices==8 and m.vertices[3][3]==cut and m.vertices[5][3]==cut)
    for i,p in ipairs(m.vertices) do
        assert(p[4]*8==p[1]+(i<=4 and 5 or 0) and p[5]*8==p[3]+(i<=4 and 4 or 0),"stretched cave trim")
    end
    c.plate=nil
    assert(not forms.rim(m,cave,1,1,c),"unraised floor overwritten")
end
print("Cave border texture scale passed")

-- A crater spans four walking cells. Its four edges join the path,
-- and the interpolated feet follow the actual facets, even across seams.
do
    local q=grid(4,4)
    for z=1,2 do for x=1,2 do
        local c=q:at(x,z)
        c.mid,c.pair,c.beh,c.coll=0x2d5+(z-1)*8+x-1,"general__rom_082d4bfc",8,0x2b
    end end
    local first,last=q:at(1,1),q:at(2,2)
    last.coll=7
    assert(not forms.plan(q,1,1,first),"incomplete bowl")
    last.coll,last.pair=0x2b,"test"
    assert(not forms.plan(q,1,1,first),"mixed tileset bowl")
    last.pair=first.pair
    local bowl=mesh.new(tex)
    for z=1,2 do for x=1,2 do
        local c=q:at(x,z)
        assert(forms.plan(q,x,z,c) and c.form=="crater" and c.coll==0x2b)
        forms.draw(bowl,q,x,z,c,1.09)
    end end
    local area,top,bottom=0,0,0
    for i=1,#bowl.indices,3 do
        local a,b,d=bowl.vertices[bowl.indices[i]],bowl.vertices[bowl.indices[i+1]],bowl.vertices[bowl.indices[i+2]]
        local x,y,z=(a[1]+b[1]+d[1])/3,(a[2]+b[2]+d[2])/3,(a[3]+b[3]+d[3])/3
        assert(math.abs(q:groundOffset(x,z)-y)<1e-6,"feet miss crater facet")
        area=area+((b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1]))/2
        for _,p in ipairs({a,b,d}) do
            assert(p[7]>0 and p[1]==p[4]*8 and p[3]==p[5]*8,"inverted or stretched rim")
            assert(q:groundOffset(p[1],p[3])==p[2],"open seam")
            if p[1]==1 or p[3]==1 or p[1]==3 or p[3]==3 then assert(p[2]==0,"raised path") end
            top,bottom=math.max(top,p[2]),math.min(bottom,p[2])
        end
    end
    assert(area==4 and top==4/16 and bottom==-2/16,"incomplete rim or hollow")
end

-- A painted shelf separates the path from two lower bands. Test both
-- a summit descending from the path and an enclosed, raised formation.
for _,open in ipairs({true,false}) do
    local q=grid(5,5)
    q.high,q.cave,q.bankHeight,q.geology=nil,true,cave.bankHeight,{}
    if open then
        q.geology.sky={pair="test",mid=1,x=1,z=0}
        q:at(1,0).form="sky"
    end
    q:at(2,0).climb=true
    for z=1,4 do for x=0,4 do
        local c=q:at(x,z)
        c.crag,c.cliff,c.pair,c.mid=true,true,"test",2
        if z>=3 then c.rockScale=z==3 and .75 or .5 end
    end end
    q:at(0,2).panel=true
    for z=1,4 do for x=0,4 do
        forms.relief(q,x,z,q:at(x,z))
    end end
    assert(q:at(2,1).layered and q:at(1,2).layered,"lost the lip above a rock band")
    assert(not q:at(0,2).layered and not q:at(1,1).layered,"rock layer swallowed unrelated wall")
    local band=mesh.new(tex,-1,-2)
    local joint=0
    for z=2,4 do for x=1,3 do forms.band(band,q,x,z) end end
    for _,p in ipairs(band.vertices) do
        assert(p[4]*8-1==p[1] and p[5]*8-2==p[3],"rock art replaced or stretched")
        if p[1]==2 and p[3]==4 then
            joint=joint+1
            assert(p[2]==(.625-(open and 1 or 0))*q.bankHeight,"split rock joint")
        elseif p[3]==5 then assert(p[2]==0,"unanchored lower edge") end
    end
    assert(joint==6,"missing adjacent faces")
    if open then
        q.sources={test={[2]={read=function(x,z) return x==0 and z==0 and 5 or 7 end}}}
        function q:pixel(pair,id) assert(pair=="test" and id==1);return 5 end
        local backdrop=mesh.new(tex)
        forms.sky(backdrop,q)
        assert(#q.padding==1 and q.padding[1][6]==0,"retinted sky or erased interior rock")
        for _,p in ipairs(backdrop.vertices) do assert(p[2]<-10.65/16,"sky intersects shaft") end
    end
end
print("Layered rock artwork, elevations and sky passed")

-- A foreground bank at the edge of a room can reach several courses
-- above a shaft. Test both approaches as well as the opening itself.
for _,kind in ipairs({"shaft","pit"}) do
    local q=grid(7,3)
    q.high,q.cave,q.relief,q.bankHeight=nil,true,true,.375
    q.geology={top=0x291,wall=0x299}
    local hole=q:at(3,0)
    if kind=="shaft" then
        hole.shaft=true
        q.climb=true
        q:at(3,2).climb,q:at(3,2).plate=true,3*q.bankHeight
    else hole.form="pit" end
    for z=1,2 do for x=0,6 do
        local c=q:at(x,z)
        c.crag,c.cliff,c.pair,c.mid=not c.climb,not c.climb,"test",z==1 and 0x289 or 0x291
        forms.relief(q,x,z,c)
    end end
    banks.plan(q)
    local cap=q:at(3,1)
    local top=cap.bankBase+q.bankHeight
    local width=kind=="shaft" and 1 or 0
    assert(top==q.bankHeight*(1+2*width),"wrong course at cave opening")
    for x=0,6 do
        local m=mesh.new(tex)
        assert(banks.draw(m,q,x,1,q:at(x,1)))
        for i=1,4 do
            local p=m.vertices[i]
            local low=p[3]==1 and p[1]>=3-width and p[1]<=4+width
            if low then assert(p[2]>0 and p[2]<=2/16,"foreground bank hides opening")
            else assert(p[2]==top,"lowered unrelated corner of cave rim") end
            assert(p[7]==1,"dark square at cave rim shoulder")
        end
    end
end

-- A painted border can span a wide gap between two rock bands and
-- repeat down to the map edge. Its centre and ends must stay at grade.
for _,id in ipairs({0x289,0x2d7}) do
    local q=grid(15,4)
    q.high,q.cave,q.relief,q.bankHeight=nil,true,true,cave.bankHeight
    q.geology={top=0x291,wall=0x299}
    for z=1,2 do for x=0,14 do
        local c=q:at(x,z)
        c.crag,c.cliff,c.pair,c.mid=true,true,x==14 and "other" or "test",id
    end end
    for _,x in ipairs({2,9}) do
        local c=q:at(x,0)
        c.crag,c.cliff,c.pair,c.mid,c.rockScale=true,true,"test",3,.61
    end
    local flat=q:at(0,2)
    flat.coll,flat.crag,flat.cliff=0,nil,nil
    q:at(12,1).plate=q.bankHeight
    q:at(12,2).pair="other"
    for z=0,2 do for x=0,14 do forms.relief(q,x,z,q:at(x,z)) end end
    banks.plan(q)
    local band=mesh.new(tex)
    for z=1,2 do for x=0,11 do
        local c=q:at(x,z)
        assert(c.layered and not c.bankEdges,"painted rim split into a separate bank")
        forms.band(band,q,x,z)
    end end
    assert(flat.coll==0 and not flat.cliff,"changed collision on the rim")
    for _,p in ipairs(band.vertices) do
        assert(p[9]==5 and p[10]==1.09,"material seam against the floor")
        if p[1]<11 then assert(p[2]==0,"raised slab in a flat border") end
    end
    assert(not q:at(12,1).layered and not q:at(12,2).layered,"rim crossed a landing or tileset")
    assert(q:at(13,1).bankEdges and q:at(14,2).bankEdges,"unrelated bank flattened")
    -- Add a sloping end to the smoothing group at the border.
    band:tri({0,q.bankHeight,0},{1,0,1},{0,0,1},0,0,1,1,0,1,1,nil,21)
    banks.collectNormals(band,1)
    banks.smooth(band)
    for _,p in ipairs(band.vertices) do
        if p[3]==1 and p[1]<=1 then assert(p[7]==1,"slope shadow on the level border") end
    end
end
-- A flush rear return puts back-to-back faces on the same points.
-- Their summed normal cancels and must not become NaN.
do
    local pair=mesh.new(tex)
    pair:tri({0,0,0},{1,0,0},{1,1,0},0,0,1,0,1,1,1,nil,21)
    pair:tri({0,0,0},{1,1,0},{1,0,0},0,0,1,1,1,0,1,nil,21)
    banks.collectNormals(pair,1)
    banks.smooth(pair)
    for i,p in ipairs(pair.vertices) do
        assert(p[6]==p[6] and p[7]==p[7] and p[8]==p[8],"NaN normal on a back-to-back face")
        assert(p[8]==(i<=3 and -1 or 1),"back-to-back face lost its facing")
    end
end
-- Both the cap and the toe of a higher flank can start level with a
-- neighbour that tapers away. The exposed edges need a return to grade.
do
    local q=grid(3,2)
    q.high,q.cave,q.bankHeight,q.geology=nil,true,cave.bankHeight,{wall=0x299}
    for x=0,2 do
        local c=q:at(x,0)
        c.crag,c.mid=true,x==2 and 0x290 or 0x291
    end
    banks.plan(q)
    q:at(0,0).bankBase,q:at(1,0).bankBase,q:at(2,0).bankBase=0,0,q.bankHeight
    q:at(1,0).bankEnd=0
    for _,x in ipairs({0,2}) do
        local part=mesh.new(tex)
        banks.draw(part,q,x,0,q:at(x,0))
        local closed=false
        for _,p in ipairs(part.vertices) do
            if p[1]==(x==0 and 1 or 2) and p[2]==0 and p[3]==1 and math.abs(p[6])==1 then closed=true end
        end
        assert(closed,"open flank beside a descending rim")
    end
end
print("Painted rock borders passed")

-- A painted ridge can cross an entirely level mesh. Its orientation
-- comes from the source pixels, including on mirrored and darker art.
do
    local q=grid(3,3)
    q.bankHeight,q.geology,q.sources=cave.bankHeight,{},{test={}}
    for _,c in pairs(q.cells) do c.layered,c.rockScale,c.pair,c.mid=true,.6,"test",1 end
    local function ridge(read)
        q.sources.test[1]={read=read}
        local m=mesh.new(tex)
        forms.band(m,q,1,1)
        assert(#m.vertices==6,"extra geometry for painted shading")
        for _,p in ipairs(m.vertices) do
            assert(p[2]==.6*q.bankHeight and p[4]*8==p[1] and p[5]*8==p[3],"shading displaced a rock stamp")
            assert(p[10]>.5 and p[10]<=p[12] and p[12]<1.3,"rock light out of range")
        end
        local v=m.vertices
        assert(v[1][10]==v[4][10] and v[3][10]==v[5][10],"split light across diagonal")
        return v
    end
    local west=ridge(function(x) return x<8 and 0xababab or 0x656565 end)
    local east=ridge(function(x) return x>=8 and 0xababab or 0x656565 end)
    assert(west[1][10]>1 and west[2][10]<1 and west[1][10]==east[2][10] and west[2][10]==east[1][10],
        "light does not follow mirrored rock")
    local front=ridge(function(_,z) return z<8 and 0x555555 or 0x222222 end)
    assert(front[1][10]>1 and front[3][10]<1 and front[3][10]>west[2][10],"lost detail on a dark face")
    local flat=ridge(function(x,z) return (z<2 or x==0 or x==15) and 0x111111 or 0xcacaca end)
    for _,p in ipairs(flat) do assert(p[10]==1 and p[12]==1,"painted outline shaded the landing") end
    -- Same stone across the turn beside a stair. Keep the high-contrast
    -- break between repeated courses, but join the two matching corners.
    q.sources.test[1]={read=function(x) return x<8 and 0xaaaaaa or 0x555555 end}
    q.sources.test[2]={read=function(x,z)
        if x<4 and z<4 then return 0xaaaaaa end
        return x<8 and 0x555555 or 0xaaaaaa
    end}
    q:at(1,2).mid=2
    local turn=mesh.new(tex)
    forms.band(turn,q,1,1)
    forms.band(turn,q,1,2)
    local v=turn.vertices
    assert(v[6][10]==v[7][10] and v[6][10]<v[1][10],"split shade where the rock turns")
    assert(v[3][10]<1 and v[8][10]>1,"smoothed away a painted ridge")
end
print("Painted wall lighting and flat landings passed")

-- A flank descending into the lower layer shares a sloping edge
-- with a turned front. Check both orientations and the whole toe.
for _,side in ipairs({0,1}) do
    local q=grid(2,2)
    q.high,q.cave,q.bankHeight,q.geology=nil,true,cave.bankHeight,{wall=0x299}
    local flank,face=q:at(side,0),q:at(1-side,0)
    flank.crag,flank.mid=true,0x290+side*2
    face.crag,face.mid=true,0x298+side*2
    q:at(side,1).layered=true
    q:at(1-side,1).coll=0
    banks.plan(q)
    assert(flank.bankEnd==0 and face.raisedToes)
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,1-side,0,face))
    for _,p in ipairs(piece.vertices) do
        if p[7]>0 and p[1]==1 then assert(p[2]==q.bankHeight*(1-p[3]),"open seam beside rock band") end
        if p[3]==1 then assert(p[2]==0,"raised corner over landing") end
    end
end
do
    local ladders=assert(loadfile("mods/papermon/ladders.lua"))({},function(name) return modules[name] end)
    local q=grid(1,2)
    q.sources={test={}}
    local upper,foot=q:at(0,0),q:at(0,1)
    upper.cliff,upper.crag,upper.rockScale=true,true,.5
    foot.beh,foot.coll,foot.pair=0x61,0x72,"test"
    ladders.plan(q,0,1,foot)
    assert(foot.ladder and upper.entry and not (upper.rockScale or upper.cliff or upper.crag),"ladder seeded rock")
    -- The painted border of a raised floor runs on behind the rungs.
    q=grid(3,2)
    q.sources={test={}}
    for x=0,2 do q:at(x,1).mid,q:at(x,1).coll=0x2e1,0x2b end
    foot=q:at(1,1)
    foot.mid,foot.beh,foot.coll,foot.pair=0x2b7,0x61,0x72,"test"
    ladders.plan(q,1,1,foot)
    assert(foot.soil==0x2e1,"ladder interrupts the border behind it")
end

-- Check every joint around a landing in map pixels. A reversed
-- inside turn exposes a triangular hole even with correct UVs.
local rise=cave.bankHeight
assert(math.abs(mesh.caveDepth+mesh.caveRise*rise-1)<.01,"cliff face projects taller than a tile")
for _,id in ipairs({0x2c9,0x319}) do
    local q=grid(3,2)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,cave.geology,rise
    function q:behavior(x,z) return self:at(x,z).beh end
    function q:glow(x,z) self.lit=x==1.5 and z<1 end
    q:at(1,0).beh=0x65
    for x=0,2 do q:at(x,1).mid=id+x-1 end
    local exit=q:at(1,1)
    exit.pair=id==0x319 and "general__rom_082d4e0c" or sand
    assert(forms.plan(q,1,1,exit) and q.lit,"unlit cave exit")
    banks.plan(q)
    local rim=mesh.new(tex)
    assert(banks.draw(rim,q,1,1,exit) and exit.bankEdges[1]=="back","missing exit rim")
    for _,p in ipairs(rim.vertices) do
        assert(p[2]<=rise,"floating exit light")
        if p[7]>0 then assert(p[4]*8==p[1] and p[5]*8==p[3],"stretched exit artwork") end
    end
end
-- A Mt. Moon ridge paints its top as a rear rim and a front lip on
-- separate stamps. Both form one flat top above the two face rows, so
-- the lip is not a third course that leaves the rim standing above it.
do
    local q=grid(3,5)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299},rise
    for x=0,2 do
        for z,id in ipairs({0x2df,0x2c2,0x2e4,0x2e4}) do
            local c=q:at(x,z-1)
            c.mid,c.crag,c.pair=id,true,sand
        end
        q:at(x,4).coll=0
    end
    banks.plan(q)
    local rim,lip,face=q:at(1,0),q:at(1,1),q:at(1,2)
    assert(lip.bankEdges[3]==1 and lip.bankEdges[2]==1,"ridge lip drawn as a face course")
    assert(lip.bankBase+(lip.bankRise or rise)==rim.bankBase+(rim.bankRise or rise),"ridge rim stands above its lip")
    assert(face.bankEdges[2]=="face" and q:at(1,3).bankBase==0,"ridge face lost its two courses")
end
local function bank(id)
    local part=mesh.new(tex)
    local q=grid(1,1)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299},rise
    local stamp=q:at(0,0)
    stamp.mid,stamp.crag,stamp.pair=id,true,sand
    banks.plan(q)
    assert(banks.draw(part,q,0,0,stamp))
    local area,points,faceted=0,{},false
    for i=1,#part.vertices,3 do
        local a,b,c=unpack(part.vertices,i,i+2)
        local d=(b[1]-a[1])*(c[3]-a[3])-(b[3]-a[3])*(c[1]-a[1])
        assert(d>0,"folded cave face")
        if a[2]==rise and b[2]==rise and c[2]==rise then
            assert(a[10]==1,"flat rim brightness differs from cap")
        end
        if math.abs(a[6]*a[8])>.01 then faceted=true end
        area=area+d/2
        for j=i,i+2 do
            local p=part.vertices[j]
            assert(p[4]*8==p[1] and p[5]*8==p[3],"cave edge sampled outside its original pixels")
            local k=p[1]*16+17*p[3]*16
            assert(not points[k] or points[k]==p[2],"split vertex")
            points[k]=p[2]
        end
    end
    assert(area==1,"incomplete cave edge")
    return function(x,z) return points[x+17*z] end,faceted
end
local left,right,front,faceted=bank(0x290),bank(0x292),bank(0x299)
-- The short rear returns occupy a triangle, not a full straight flank.
bank(0x2a3)
bank(0x2a4)
assert(front(0,2)==rise and front(0,15)==0,"oversized front lip")
assert(faceted,"straight cave wall has no lateral relief")
assert(front(0,8)<rise and front(0,8)-front(0,12)>rise/2,"missing steep break below the rock lip")
assert(left(13,0)==rise and left(2,0)==0 and right(3,0)==rise and right(14,0)==0,"oversized side lip")
for _,mirror in ipairs({false,true}) do
    local side=mirror and right or left
    local rear=bank(mirror and 0x28a or 0x288)
    local outer=bank(mirror and 0x29a or 0x298)
    local inner=bank(mirror and 0x29b or 0x29c)
    local x=mirror and 0 or 16
    assert(rear(mirror and 12.75 or 3.25,6)==0,"abrupt rear corner")
    assert(outer(mirror and 5 or 11,5)==rise*3/4,"square front corner")
    for i=0,16 do
        assert(outer(i,0)==side(i,16) and inner(i,16)==side(i,0) and rear(i,16)==side(i,0),"side seam")
        assert(outer(x,i)==front(16-x,i) and inner(16-x,i)==front(x,i),"front seam")
    end
end
print("Cave slope pitch, native UVs and mirrored corners passed")

-- Only bridge complete, matching end rows. A break at the far end
-- must leave even the first corner intact.
do
    local function ridge(change)
        local q=grid(4,4)
        q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299,top=0x291},rise
        for z,first in ipairs({0x290,0x298,0x288,0x290}) do
            for x,offset in ipairs({0,1,1,2}) do
                local c=q:at(x-1,z-1)
                c.mid,c.crag,c.pair=first+offset,true,sand
            end
        end
        if change then change(q:at(3,2)) end
        banks.plan(q)
        return q
    end
    local q=ridge()
    for x=0,3 do
        for z=1,2 do
            local c=q:at(x,z)
            assert(c.bankEdges==q:at(x,0).bankEdges and c.joinStamp==q:at(x,0).mid,"exposed ridge end")
        end
    end
    for _,change in ipairs({
        function(c) c.mid=0x289 end,
        function(c) c.crag=false end,
        function(c) c.lowBank=rise/2 end,
        function(c) c.pair="other" end
    }) do
        local broken=ridge(change)
        assert(not broken:at(0,1).joinStamp and not broken:at(1,2).joinStamp,"bridged unrelated ridges")
    end
end

-- Both a landing and a narrow pillar must cover the exposed cut
-- where the neighbouring flank falls away from their top surface.
do
    local q=grid(1,2)
    q.cave,q.geology,q.bankHeight=true,{wall=0x299},rise
    local flank,cap=q:at(0,0),q:at(0,1)
    flank.weld,flank.bankEdges,flank.bankBase=true,{"west",1,"west",0},0
    local function closed(m)
        for _,v in ipairs(m.vertices) do
            if v[3]==1 and math.abs(v[8])>.99 and v[2]==rise then return true end
        end
    end
    local m=mesh.new(tex)
    cap.plate,m.solids=rise,{}
    plateau.begin(m,q,cap)
    plateau.finish(m,q,cap,0,1)
    assert(closed(m),"open landing above flank")
    cap.plate,cap.crag=nil,true
    m=mesh.new(tex)
    modules.contour.cell(m,q,0,1,{
        terrain=true,pixelRim=true,radius=7/16,inset=6/16,lip=4/16,foot=0,
        bevel=.185,split=.28,shade=1,occupied=function(_,x,z) return x==0 and z==0 end,
        materials=function() return 0,0,1,1,0,0,1,1 end,height=function() return rise end
    },cap)
    assert(closed(m),"open pillar above flank")
end

-- On a vertical return one pixel down the stamp is one pixel of height.
local function checkRearFace(m,z,crest)
    local faces=0
    for k=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[k]],m.vertices[m.indices[k+1]],m.vertices[m.indices[k+2]]
        -- Separate seams below this course use the lower bank's art.
        if a[3]==z and b[3]==z and c[3]==z and math.min(a[2],b[2],c[2])>=crest-rise then
            for _,p in ipairs({a,b,c}) do
                assert(p[4]/m.su==p[1] and p[5]/m.sv==z+crest-p[2],"stretched rear rock texture")
            end
            faces=faces+1
        end
    end
    assert(faces>0,"missing upright rim")
end

-- A second bank repeats all nine stamps with rock behind the slopes.
-- The rear turns can resemble flat caps when sampled in isolation.
do
    local q=grid(5,5)
    q.cave,q.bankHeight,q.geology=true,rise,{floor=0x281,top=0x291,wall=0x299}
    local sheet={[0x281]={read=function() return 1 end}}
    q.sources.tiers=sheet
    local function stamp(offset,background)
        return {read=function(i,j)
            if offset==0 then return 2 end
            return i+j<8 and background or 16+offset
        end}
    end
    for z=0,4 do for x=0,4 do
        local c=q:at(x,z)
        local upper=x>0 and x<4 and z>0 and z<4
        local offset=upper and (z-2)*8+x-2 or 0
        c.mid,c.pair,c.crag=(upper and 0x321 or 0x291)+offset,"tiers",true
        sheet[0x291+offset]=stamp(offset,1)
        sheet[0x321+offset]=stamp(offset,2)
    end end
    -- One exposed foot must not pull the whole tier down to ground.
    local gap=q:at(0,2)
    gap.crag,gap.mid,gap.coll=nil,0x281,0
    banks.plan(q)
    for x=1,3 do
        local c=q:at(x,1)
        assert(c.bankBase==rise and c.bankEdges[1]=="back","upper rim lost its shelf")
        local part=mesh.new(tex)
        banks.draw(part,q,x,1,c)
        checkRearFace(part,1,2*rise)
        local area=0
        for k=1,#part.indices,3 do
            local a,b,d=part.vertices[part.indices[k]],part.vertices[part.indices[k+1]],part.vertices[part.indices[k+2]]
            local cross=(b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1])
            assert(cross>=0,"inverted upper rim")
            area=area+cross/2
            if cross>0 then
                for _,p in ipairs({a,b,d}) do
                    -- The outline is painted along the back edge. The
                    -- crest starts there, with the return hidden behind it.
                    if p[1]==2 or p[1]==3 then assert(p[2]==2*rise,"split rim") end
                    if x==2 then assert(p[2]==2*rise,"painted crest lost behind the rim") end
                    if p[3]==1 then assert(p[2]==rise or p[2]==2*rise,"detached rear edge") end
                end
            end
        end
        assert(area==1,"incomplete rear turn")
    end
    assert(q:at(1,2).bankBase==rise and q:at(2,2).bankBase==rise,"sunken upper wall")
end
print("Stacked cave banks and mirrored rear turns passed")

-- A continuous roof crosses a single exposed wall above a landing,
-- a double wall and a two-sided divider. The opposite path is higher.
do
    local q=grid(6,5)
    q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299,top=0x291}
    q.sources.ridge={[0x381]={caveStamp=false,wallBody=true}}
    local function rock(x,z,id)
        local c=q:at(x,z)
        c.crag,c.mid,c.pair=true,id,"ridge"
    end
    for x=0,5 do
        rock(x,0,0x291)
        if x==2 or x==3 then
            for z=1,4 do rock(x,z,0x291) end
        else
            rock(x,1,0x381)
            if x~=0 then rock(x,2,0x381) end
            local foot=q:at(x,x==0 and 2 or 3)
            foot.coll,foot.climb=0,true
            if x~=1 then foot.plate=rise end
        end
    end
    banks.plan(q)
    for x=0,5 do
        local c=q:at(x,1)
        assert(q:at(x,0).bankBase==2*rise,"sunken roof above stacked wall")
        assert(c.bankBase+(c.bankRise or rise)==3*rise,"split ridge")
    end
    local single=q:at(0,1)
    assert(single.bankEdges[3]==0 and single.bankBase==rise,"lost single face above landing")
    for x=2,3 do
        local c=q:at(x,3)
        assert(c.bankBase==2*rise and c.bankEdges[x==2 and 4 or 2]==0,"flat divider shoulder")
        local m=mesh.new(tex)
        banks.draw(m,q,x,3,c)
        for _,p in ipairs(m.vertices) do
            if p[7]>0 and (p[3]==3 or p[3]==4) then
                assert(p[2]==3*rise,"notch where divider meets cap")
            end
        end
    end
end

-- A raised side turns into a two-row front. Check both orientations
-- and ensure the join between rows is not treated as ground.
for _,side in ipairs({-1,1}) do
    local q=grid(5,4)
    q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299}
    for z=0,3 do for x=0,4 do
        local c=q:at(x,z)
        if x>0 and x<4 and z<3 then
            c.crag,c.mid=true,z==0 and 0x291 or 0x299
        else
            c.coll,c.climb=0,true
        end
    end end
    banks.plan(q)
    local x=2+side
    assert(q:at(x,1).bankEdges[1]==q:at(x,0).bankEdges[3],"square end below ridge shoulder")
    local cap=mesh.new(tex)
    banks.draw(cap,q,2,0,q:at(2,0))
    local peak=0
    for _,p in ipairs(cap.vertices) do
        assert(p[7]>=0,"inverted ridge cap")
        peak=math.max(peak,p[2])
    end
    assert(peak>rise*2,"flat ridge cap")
    local contacts=0
    function q:contact() contacts=contacts+1 end
    for z=1,2 do
        local m=mesh.new(tex)
        banks.draw(m,q,2,z,q:at(2,z))
        assert(contacts==z-1,"false contact shadow inside wall")
        for _,p in ipairs(m.vertices) do
            if p[7]>0 and (p[1]==2 or p[1]==3) then
                assert(p[2]==(3-p[3])*rise,"shelf between wall rows")
            end
        end
    end
end

-- A path wraps around a shelf. The same floor touching the foot on
-- one side must not push the middle of the wall up another course.
do
    local q=grid(3,3)
    q.high,q.cave,q.climb,q.bankHeight,q.geology=true,true,true,rise,{wall=0x299}
    for x=0,2 do
        local top,edge=q:at(x,0),q:at(x,1)
        top.climb,top.plate=true,2*rise
        edge.mid,edge.crag=0x299,true
    end
    local foot=q:at(1,2)
    foot.climb,foot.plate=true,2*rise
    banks.plan(q)
    local m=mesh.new(tex)
    for x=0,2 do
        local edge=q:at(x,1)
        assert(edge.bankBase==rise,"raised section of a continuous cave wall")
        banks.draw(m,q,x,1,edge)
    end
    -- Check both sides of the shoulder, including where two tiles
    -- use separate atlas vertices for the same point on the rock.
    banks.smooth(m)
    local lip,count=nil,0
    for _,p in ipairs(m.vertices) do
        if p[1]==1 and p[3]==1.5 and p[7]>0 then
            assert(not lip or lip[6]==p[6] and lip[7]==p[7] and lip[8]==p[8],"hard lighting seam on cave shoulder")
            assert(p[10]>1 and (not lip or lip[10]==p[10]),"split highlight on cave shoulder")
            lip,count=p,count+1
        end
    end
    assert(count>=4 and lip[8]>.1 and lip[7]>.1,"missing transition between cap and face")
end

-- A complete run with the same measured level on both sides has
-- no exposed drop. The rear turn belongs to the same run.
for _,mirror in ipairs({false,true}) do
    local q=grid(3,3)
    q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299}
    for z=0,2 do
        local edge=q:at(1,z)
        edge.crag,edge.mid=true,(z==0 and 0x288 or 0x290)+(mirror and 2 or 0)
        for x=0,2,2 do
            local c=q:at(x,z)
            c.coll,c.climb,c.plate=0x2b,true,rise
        end
    end
    banks.plan(q)
    for z=0,2 do
        local edge=q:at(1,z)
        assert(edge.bankBase==rise and edge.bankRise==0,"divider cut a trench into a level path")
    end
end
do
    local q=grid(3,1)
    q.cave,q.bankHeight,q.geology=true,rise,{wall=0x299}
    for _,c in pairs(q.cells) do c.crag,c.mid=true,0x299 end
    local c=q:at(1,0)
    c.panel,c.mid=true,0x3aa
    banks.plan(q)
    assert(c.joinStamp==q.geology.wall and c.bankEdges==q:at(0,0).bankEdges,"inscription split a wall")
    local cavern=assert(loadfile("mods/papermon/cavern.lua"))({},function(name) return modules[name] end)
    assert(cavern.borderHeight({},rise)==rise)
    assert(cavern.borderHeight({3,1,1,3,2,3},rise)==2,"a high shelf lifted the entire border")
    assert(cavern.borderHeight({3,1,3,1,3},rise)==3)
end
do
    local q=grid(3,2)
    q.outdoor,q.bankHeight,q.building=true,low,{[q.key(2,0)]=true}
    local shoulder,face=q:at(1,0),q:at(1,1)
    shoulder.buttress,shoulder.mid=true,0x384
    face.buttress,face.mid=true,0x385
    q:at(0,1).mid,q:at(2,1).mid=0x79,0x79
    banks.plan(q,land.ridge)
    assert(shoulder.interior and shoulder.bankEdges==q:at(0,0).bankEdges,"building shoulder missed the crest")
    assert(face.bankEdges==q:at(0,1).bankEdges and face.bankBase==q:at(2,1).bankBase,"lost the wall behind scenery")
end
-- Rock behind a projecting roof: a path, rear rim, level stone, then
-- the next tier. Keep the original art available to the building.
do
    local q=grid(5,5)
    q.outdoor,q.bankHeight,q.building=true,low,{}
    function q:blocked(x,z) return self:at(x,z).coll==7 end
    local rows={{0x70,0x71},{0x68,0xbb,0x69},{0x70,0x71,0x71},{0xbb,0x71,0x71},{0x6b,0x6d,0x6c}}
    for j,row in ipairs(rows) do
        local z=j-1
        q:at(0,z).mid,q:at(4,z).mid=row[1],row[2]
        for x=1,3 do
            local c=q:at(x,z)
            c.mid,c.unpaint=0x2d3,true
            q.building[q.key(x,z)]=true
        end
    end
    q:at(2,0).coll=0
    banks.backfill(q,1,3,0,4)
    banks.plan(q,land.ridge)
    for x=1,3 do
        assert(q:at(x,0).unpaint and not q:at(x,0).bankEdges,"blocked a walking lane")
        for z=1,4 do
            local c,stamp=q:at(x,z),rows[z+1][3]
            assert(c.mid==0x2d3 and not c.unpaint and c.eave and c.bankEdges and c.joinStamp==stamp)
            assert(c.bankBase==q:at(0,z).bankBase,"split cliff behind roof")
            local part=mesh.new(tex)
            function q:sampleOr(id)
                if id==stamp then return 6,6 end
                return field:sampleOr(id)
            end
            assert(banks.draw(part,q,x,z,c))
            for _,p in ipairs(part.vertices) do
                if p[7]>.99 then assert(p[4]*8>=6 and p[5]*8>=6,"roof art on rock cap") end
            end
        end
    end
end
print("Level dividers, covered cliffs and cave border heights passed")

-- A plateau moves the ground under a prop once. Building a second
-- bank here would lift the rock through the prop.
do
    local q=grid(1,1)
    local c=q:at(0,0)
    c.mid,c.buttress,c.plate=0x384,true,3*low
    local ground,draws=modules.art.ground,0
    modules.art.ground=function() draws=draws+1 end
    local part=mesh.new(tex)
    assert(land.raise(part,q,0,0,c))
    modules.art.ground=ground
    assert(draws==1 and #part.vertices==0,"raised support added a second cliff")
end
do
    local bridges=assert(loadfile("mods/papermon/bridges.lua"))({},function(name)
        if name=="instances" then return {place=noop} end
        return modules[name]
    end)
    for _,side in ipairs({-1,1}) do
        local q=grid(1,1)
        local c=q:at(0,0)
        c.guard=side
        local part=mesh.new(tex)
        assert(bridges.tile(part,q,0,0,c))
        local beam,deck=0,0
        for _,p in ipairs(part.vertices) do
            if p[9]==0 then deck=p[2]
            elseif p[2]<.28 then
                assert(p[7]<=0,"duplicate solid face under the edge board")
                beam=math.max(beam,p[2])
            end
        end
        assert(deck>0 and beam==deck,"gap under the bridge edge board")
    end
end
print("Plateau supports and bridge edge boards passed")

-- No elevation codes or known palette names. The same strip continues
-- across a connection and carries another course without any stairs.
local route=grid(5,3)
route.high,route.outdoor,route.bankHeight=nil,true,low
for z=0,2 do for x=0,4 do
    local c=route:at(x,z)
    c.pair=x<2 and "west" or "east"
    c.mid=z==2 and 0x79 or z==1 and 0x7c or 0x71
end end
banks.plan(route,land.ridge)
for z=0,2 do for x=0,4 do
    local c=route:at(x,z)
    assert(c.bankBase==(z<2 and low or 0),"unanchored or mixed palette course")
    assert(banks.draw(mesh.new(tex),route,x,z,c))
end end

-- Reuse an occupied secondary slot on several different kinds of
-- map. Only a resolved terrain cell can inherit that slot's profile.
local mixed=grid(6,1)
mixed.outdoor,mixed.high,mixed.bankHeight=true,nil,low
mixed.building={[mixed.key(4,0)]={}}
for x=0,5 do mixed:at(x,0).pair="other" end
mixed:at(0,0).mid=0x291
mixed:at(1,0).mid=0x35c
mixed:at(2,0).mid,mixed:at(2,0).pair=0x35c,"sevii_outdoor"
mixed:at(3,0).infill=8
mixed:at(5,0).steps={}
banks.plan(mixed,land.ridge)
for x=0,5 do assert((mixed:at(x,0).bankBase~=nil)==(x==2),"unrelated tile treated as cliff") end

-- Unknown cave art with no matching swatch. Infer the exposed side
-- from the surrounding rock and keep the original map-space UVs.
local unlisted=grid(4,3)
unlisted.cave,unlisted.high,unlisted.bankHeight=true,nil,rise
unlisted.geology={wall=0x299,top=0x291}
for z=0,2 do for x=0,3 do
    local c=unlisted:at(x,z)
    c.pair,c.mid="new",0x381
    if x>0 then c.cliff,c.crag=true,true end
end end
local function solid(q,x,z) return q:at(x,z).cliff end
unlisted:at(3,0).mouth=true
unlisted:at(3,1).rockScale=.75
unlisted:at(3,2).outlet=true
banks.plan(unlisted,solid)
for z=0,2 do
    local edge=unlisted:at(1,z)
    assert(edge.bankEdges[4]==0 and edge.bankEdges[2]==1,"unknown cave slope reversed")
    assert(not unlisted:at(3,z).bankEdges,"special rock detail overwritten")
    local part=mesh.new(tex)
    assert(banks.draw(part,unlisted,1,z,edge))
    for _,p in ipairs(part.vertices) do
        if p[7]>0 then assert(p[4]*8==p[1] and p[5]*8==p[3],"unlisted cave texture stretched") end
    end
end
print("Level terrain, mixed sheets and inferred cave slopes passed")

-- Two consecutive sides joined at the same grade must not leave
-- a dark channel between the cap of one and the foot of the next.
local sides=grid(4,3)
sides.high,sides.outdoor,sides.bankHeight=nil,true,low
for z=0,2 do
    for x=0,3 do
        local c=sides:at(x,z)
        c.mid,c.pair=(z==2 or x==3) and 8 or x==0 and 0x71 or z==1 and 0x7b or 0x73,"other"
    end
end
banks.plan(sides,land.ridge)
for x=1,2 do
    local part=mesh.new(tex)
    local c=sides:at(x,0)
    assert(banks.draw(part,sides,x,0,c))
    for _,p in ipairs(part.vertices) do
        if p[1]==2 and p[7]>0 then assert(p[2]==low,"cut through the continuous crest") end
    end
end

-- Walkable ground can start immediately after a cap or side stamp.
-- Both flanks must meet it without a vertical strip, even on a shelf.
for _,level in ipairs({0,low}) do
    local rim=grid(5,3)
    rim.outdoor,rim.high,rim.bankHeight=true,nil,low
    for x,id in ipairs({0x73,0x71,0x75,0x7c,0x71}) do
        rim:at(x-1,1).mid=id
        local floor=rim:at(x-1,2)
        floor.mid,floor.coll,floor.beh,floor.plate=8,x==5 and 7 or 0,level==0 and 12 or 0,level
    end
    banks.plan(rim,land.ridge)
    for x=0,2 do
        local piece=mesh.new(tex)
        local c=rim:at(x,1)
        assert(c.bankEnd==level and banks.draw(piece,rim,x,1,c))
        local contacts=0
        for _,p in ipairs(piece.vertices) do
            if p[3]==2 then
                assert(p[2]==level,"extra face above walking surface")
                contacts=contacts+1
            end
        end
        assert(contacts>=2)
    end
    assert(not rim:at(3,1).bankEnd and not rim:at(4,1).bankEnd,"changed a painted face or blocked edge")
end

-- A high rear drop uses whole repeats followed by a short band.
local drop=grid(1,2)
drop.outdoor,drop.high,drop.bankHeight=true,nil,low
drop:at(0,0).mid=8
drop:at(0,1).mid=0x69
banks.plan(drop,land.ridge)
drop:at(0,1).bankBase=6*low
local part=mesh.new(tex)
assert(banks.draw(part,drop,0,1,drop:at(0,1)))
local full,short=0,0
for i=1,#part.indices,3 do
    local a,b,c=part.vertices[part.indices[i]],part.vertices[part.indices[i+1]],part.vertices[part.indices[i+2]]
    if a[7]==0 then
        local h=math.max(a[2],b[2],c[2])-math.min(a[2],b[2],c[2])
        local v=math.max(a[5],b[5],c[5])-math.min(a[5],b[5],c[5])
        assert(h==v*8 and h<=1,"stretched vertical repeat")
        if h==1 then full=full+1 else short=short+1 end
    end
end
assert(full==4 and short==2,"missing tall cliff band")
-- The last step of a diagonal cave stair drops to grade within one
-- tile. The bands below the first must follow it, not stand as a fin.
do
    local q=grid(2,2)
    q.cave,q.bankHeight,q.geology=true,rise,{wall=0x299,top=0x291}
    for z=0,1 do for x=0,1 do
        local c=q:at(x,z)
        c.pair,c.mid,c.cliff,c.crag,c.layered,c.rockScale="test",0x289,true,true,true,0
    end end
    local c=q:at(0,0)
    c.mid,c.layered,c.rockScale,c.bankEdges,c.bankBase,c.bankEnd=0x2c7,nil,nil,{"east",0,"east",1},5*rise,0
    local step=mesh.new(tex)
    assert(banks.draw(step,q,0,0,c))
    local area=0
    for i=1,#step.indices,3 do
        local a,b,d=step.vertices[step.indices[i]],step.vertices[step.indices[i+1]],step.vertices[step.indices[i+2]]
        if a[9]==21 and a[1]==1 and b[1]==1 and d[1]==1 then
            for _,p in ipairs({a,b,d}) do assert(p[2]<=5*rise*(1-p[3])+1e-9,"wall fin above a steep closing edge") end
            local h=math.max(a[2],b[2],d[2])-math.min(a[2],b[2],d[2])
            local v=math.max(a[5],b[5],d[5])-math.min(a[5],b[5],d[5])
            assert(math.abs(h-v*8)<1e-9 and h<=1,"stretched band on a steep closing edge")
            area=area+math.abs((b[3]-a[3])*(d[2]-a[2])-(d[3]-a[3])*(b[2]-a[2]))/2
        end
    end
    assert(math.abs(area-5*rise/2)<1e-9,"gap below a steep closing edge")
end
print("Repeated slopes and tall cliff texture scale passed")

-- Two flights share a landing. All walking surfaces use elevation 3,
-- and the upper flight is blocked by a script. Both sides of the
-- stairs, the boulder and the avatar still need the same height plan.
local mountain=grid(6,9)
mountain.high,mountain.outdoor,mountain.bankHeight=nil,true,low
mountain.source,mountain.midAt=cave.source,cave.midAt
mountain.collAt,mountain.elevAt=cave.collAt,cave.elevAt
for z=0,8 do for x=0,5 do
    local c=mountain:at(x,z)
    c.pair,c.elev="test",3
    if z==0 or z==4 or z==5 or z==8 then
        c.mid,c.coll=8,0
    elseif x==2 or x==3 then
        c.mid,c.coll=0x91,z<=3 and 7 or 0
        c.steps={profile={count=4,start=0,stride=4},depth=1}
    else c.mid=0x7c end
end end
local boulder=mountain:at(1,4)
boulder.stone,boulder.coll,boulder.mid=true,7,0x357
plateau.plan(mountain,banks.stairEdge)
plateau.join(mountain,land.ridge)
banks.plan(mountain,land.ridge)
assert(mountain.climb and mountain:at(2,0).plate==5*low and boulder.plate==2*low,"incorrect linked landings")
local steps=assert(loadfile("mods/papermon/steps.lua"))({},function(name) return modules[name] end)
for _,z in ipairs({1,2,3,6,7}) do
    local h=(z<4 and 5-z or 7-z)*low
    local run=mountain:at(2,z).steps
    assert(run.low==h and run.high==h+low and run.flight,"stair compressed")
    assert(mountain:at(1,z).bankBase==h and mountain:at(4,z).bankBase==h,"stair side at wrong height")
    assert(steps.height(mountain,2,z-.78)==run.high,"actor detached from stair")
end
-- A camera patch may include one stair row without either landing.
mountain.z0,mountain.z1=2,2
mountain:at(2,2).steps={profile={count=4},depth=1}
plateau.plan(mountain,banks.stairEdge)
assert(mountain:at(2,2).steps.low==3*low,"stair height depends on camera patch")
print("Linked, blocked and cropped mountain stairs passed")

-- A mix of narrow and broad treads shares one slope. Exclude the
-- flat sections of a partial stamp from the distance climbed.
assert(mesh.cellPixels==16 and low*mesh.cellPixels==6,"field course calibration")
for _,reverse in ipairs({false,true}) do
    local q=grid(1,4)
    q.outdoor,q.bankHeight=true,low
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    q.sources={test={
        [0x91]={stepProfile={start=0,count=8,stride=2}},
        [0x92]={stepProfile={start=4,count=2,stride=4}}
    }}
    for z=0,3 do
        local c=q:at(0,z)
        c.pair,c.elev,c.coll="test",3,0
        if z==1 or z==2 then c.beh,c.mid=0x2a,0x90+z
        else c.mid,c.plate=8,(z==0)==reverse and low or low+9/16 end
    end
    steps.plan(q)
    local a,b=q:at(0,1).steps,q:at(0,2).steps
    assert(a.high-a.low==low and b.high-b.low==low/2,"counted flat rows as risers")
    plateau.plan(q)
    assert(a.reversed==reverse and b.reversed==reverse and a.rise*2==b.rise,"unequal grade")
    assert(a.high-a.low==6/16 and b.high-b.low==3/16,"step height followed tread count")
    assert((reverse and a.high or a.low)==(reverse and b.low or b.high),"split flight")
    assert(steps.height(q,0,2.1-.78)==(reverse and b.low or b.high),"lost flat approach")
    assert(steps.height(q,0,2.9-.78)==q:at(0,3).plate,"missed landing")
end
print("XYZ stair pitch, mixed tread depths and flat ends passed")

-- Two layouts share a sealed stair approach. The upper map ends one
-- row earlier. The lower map also has a flight below the path.
do
    local function layout(north)
        local q=grid(4,11)
        q.outdoor,q.bankHeight=true,low
        q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
        local warp=north and 6 or 5
        for z=0,10 do for x=0,3 do
            local c=q:at(x,z)
            c.pair,c.elev="test",3
            if z==(north and 7 or 4) or not north and z==8 then
                if x==0 or x==3 then c.mid=0x79
                else c.mid,c.coll,c.steps=0x91,z==8 and 0 or 7,{profile={count=4},depth=1} end
            elseif north and z<=warp or not north and z>=warp then
                c.mid,c.coll=8,z==warp and 0x71 or 0
            elseif x==1 or x==2 then c.mid=8 end
        end end
        local def={mapType=1,midLayout=q,warps={}}
        for x=1,2 do def.warps[x]={x=x,y=warp,destMap=not north,destWarp=x} end
        return def
    end
    local maps={[true]=layout(true),[false]=layout(false)}
    local function barrier(_,id) return id~=8 end
    for _,north in ipairs({true,false}) do
        local entries={}
        local def=maps[north]
        modules.gates.extend(entries,maps,north,def)
        local n=assert(entries[1])
        assert(math.abs(n.oy)==8,"overlap hid a flight")
        local q=grid(4,11)
        q.outdoor,q.bankHeight,q.def,q.passages=true,low,def,entries
        q.z0,q.z1=math.min(0,n.oy),math.max(0,n.oy)+10
        function q:source(x,z)
            if z>=0 and z<11 then return def.midLayout,x,z end
            return n.def.midLayout,x,z-n.oy
        end
        for z=q.z0,q.z1 do for x=0,3 do
            local l,u,v=q:source(x,z)
            local c=l:at(u,v)
            q.cells[q.key(x,z)]={mid=c.mid,coll=c.coll,pair=c.pair,steps=c.steps and {profile={count=4},depth=1}}
        end end
        plateau.plan(q,banks.stairEdge,nil,barrier)
        local start=q.z0+7
        for x=1,2 do
            assert(q:at(x,start-1).plate==3*low and q:at(x,start).steps.low==high,"lost upper flight")
            for z=start+1,start+4 do assert(q:at(x,z).plate==high,"split shared landing") end
            assert(q:at(x,start+5).steps.high==high and q:at(x,start+6).plate==low,"lost lower flight")
        end
        assert(math.min(q.grounds[def.midLayout],q.grounds[n.def.midLayout])==0
            and math.max(q.grounds[def.midLayout],q.grounds[n.def.midLayout])>0,"lost the lifted ground")
    end
    local q=maps[true].midLayout
    q.z0,q.z1=7,7
    plateau.plan(q,banks.stairEdge,nil,barrier)
    assert(q:at(1,7).steps.low==0 and q:at(1,7).steps.high==low,"patch lift leaked into cache")
    for x=1,2 do
        q:at(x,9).mid=0x79
        q:at(x,7).steps={profile={count=4},depth=1}
    end
    q._revision=1
    plateau.plan(q,banks.stairEdge,nil,barrier)
    assert(not q:at(1,7).steps.flight,"interrupted approach counted as a landing")
end
print("Sealed flights and shared heights on both sides of a warp passed")

-- A door can be the only way up to a coastal shelf. Measure each
-- column to the waterline even when the viewport excludes the sea.
for _,kind in ipairs({"single","double","broken","flank","dry"}) do
    local q=grid(5,5)
    q.high,q.outdoor,q.bankHeight=nil,true,low
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    local rows=kind=="single" and 1 or 2
    for z=0,4 do for x=0,4 do
        local c=q:at(x,z)
        c.pair,c.elev="test",3
        if z==1 then
            if x==0 or x==4 then c.mid=x==0 and 0x73 or 0x75
            else c.mid,c.coll=8,0 end
        elseif z>1 and z<=1+rows then c.mid=0x7c
        elseif z>1+rows then c.coll=0x29 end
    end end
    if kind=="broken" then q:at(2,3).coll=0x29
    elseif kind=="flank" then q:at(4,1).mid=0x73
    elseif kind=="dry" then q:at(3,4).coll=7 end
    q.z1=1
    plateau.plan(q,banks.stairEdge,nil,function() return true end)
    local expected=(kind=="single" or kind=="double") and rows*low or nil
    for x=1,3 do assert(q:at(x,1).plate==expected,"incorrect coastal datum for "..kind) end
end
print("Coastal shelf heights and incomplete evidence passed")

-- A ladder reaches a shelf one or two faces above a measured stair
-- landing. Only the shelf is in the current patch. Missing flanks,
-- a broken front, and an unmeasured lower floor all veto the lift.
for _,kind in ipairs({"one","two","flank","broken","unknown","uneven"}) do
    local depth=kind=="two" and 2 or 1
    local q=grid(5,depth+4)
    q.high,q.cave,q.bankHeight=nil,true,rise
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    for z=0,q.z1 do for x=0,4 do
        local c=q:at(x,z)
        c.pair,c.elev,c.mid="test",3,0x299
        if z==0 and (x==0 or x==4) then c.mid=x==0 and 0x290 or 0x292
        elseif z==0 or z==depth+1 or z==depth+3 then c.mid,c.coll=0x281,0x2b
        elseif z==depth+2 and x==2 and kind~="unknown" then c.mid,c.coll=0x91,0 end
    end end
    if kind=="flank" then q:at(4,0).mid=0x290
    elseif kind=="broken" then q:at(2,1).mid=0x291
    elseif kind=="uneven" then q:at(1,2).coll=7;q:at(1,2).mid=0x299 end
    q.z1=0
    plateau.plan(q,banks.stairEdge)
    local expected=(kind=="one" or kind=="two") and (1+depth)*rise or nil
    for x=1,3 do assert(q:at(x,0).plate==expected,"incorrect cave shelf height for "..kind) end
end
print("Ladder shelves above measured landings passed")

-- An isolated one-row flight can be the only elevation evidence on
-- an entire outdoor map. The two lanes and both floors use code 3.
for _,bounded in ipairs({true,false}) do
    local shore=grid(6,4)
    shore.high,shore.outdoor,shore.bankHeight=nil,true,low
    shore.source,shore.midAt=cave.source,cave.midAt
    shore.collAt,shore.elevAt=cave.collAt,cave.elevAt
    for z=0,3 do for x=0,5 do
        local c=shore:at(x,z)
        c.pair,c.elev="test",3
        if z~=2 then
            c.mid,c.coll=8,0
            if z==1 and (x==1 or x==2) then c.apron=.176 end
        elseif x==1 or x==2 then
            c.mid,c.coll,c.steps=0x91,0,{profile={count=4,start=0,stride=4},depth=1}
        else c.mid=bounded and 0x79 or 0x71 end
    end end
    local sign=shore:at(4,0)
    sign.mid,sign.coll=2,7
    local reef=shore:at(5,0)
    reef.mid,reef.coll=0x110,7
    local function barrier(_,id) return id~=2 end
    plateau.plan(shore,banks.stairEdge,nil,barrier)
    if bounded then
        assert(shore.high and shore.climb and sign.plate==low and not reef.plate,"lost ground under scenery")
        banks.plan(shore,land.ridge)
        for x=1,2 do
            local run=shore:at(x,2).steps
            assert(run.flight and run.high==low and run.low==0 and not shore:at(x,1).apron)
            assert(steps.height(shore,x,1)==low and steps.height(shore,x,3)==0,"incorrect landing height")
        end
        assert(shore:at(5,1).plate==low and shore:at(3,2).bankBase==0,"detached shore")
        shore.z1=0
        sign.plate=nil
        plateau.plan(shore,banks.stairEdge,nil,barrier)
        assert(sign.plate==low,"camera crop lost the upper ground")
    else
        assert(not shore.climb and not sign.plate,"decorative steps raised the map")
    end
end
print("Single-row outdoor landings, scenery and decorative thresholds passed")

-- A jump over the side of the upper shelf does not join the floors.
-- Two one-row stairs on one movement level must still give three tiers.
do
    local q=grid(5,5)
    q.high,q.cave,q.bankHeight,q.geology=nil,true,rise,{wall=0x299}
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    for z=0,4 do for x=0,4 do
        local c=q:at(x,z)
        c.pair,c.elev="test",3
        if z%2==0 then c.mid,c.coll=0x281,0x2b
        elseif x==1 or x==2 then c.mid,c.coll,c.steps=0x91,0,{profile={count=4,start=0,stride=4},depth=1}
        elseif x==4 and z==1 then c.mid,c.coll=0x99,0xa3
        else c.mid,c.crag,c.cliff=0x299,true,true end
    end end
    plateau.plan(q,banks.stairEdge)
    banks.plan(q)
    for z=1,3,2 do
        local top=(5-z)/2*rise
        for x=1,2 do
            local run=q:at(x,z).steps
            assert(run.flight and run.high==top and run.low==top-rise,"lost single-row cave flight")
            assert(steps.height(q,x,z-1)==top and steps.height(q,x,z+1)==top-rise,"detached cave landing")
        end
        assert(q:at(0,z).bankBase==top-rise and q:at(3,z).bankBase==top-rise,"misaligned stair flanks")
    end
end
do
    local q=grid(2,3)
    function q:stand(x,z,h) self:at(x,z).support=h end
    for x=0,1 do
        local c=q:at(x,1)
        c.beh=0x3b
        assert(forms.plan(q,x,1,c))
    end
    q:at(0,0).crag,q:at(0,2).crag=true,true
    forms.join(q)
    local wall,lip=q:at(0,1),q:at(1,1)
    assert(wall.cliff and wall.crag and not wall.form and not wall.support,"ledge split the cliff")
    assert(lip.form=="ledge" and lip.support and not lip.cliff,"free ledge joined the wall")
end
print("Linked cave stairs, jumps and embedded ledges passed")

-- An edge flight has no bottom landing inside the source layout.
-- Blocked stones split movement but the path on both sides is level.
local summit=grid(5,6)
summit.high,summit.cave,summit.bankHeight=nil,true,rise
summit.source,summit.midAt=cave.source,cave.midAt
summit.collAt,summit.elevAt=cave.collAt,cave.elevAt
for z=0,5 do for x=0,4 do
    local c=summit:at(x,z)
    c.pair,c.elev="test",3
    if z<3 then
        if x==0 or x==4 then c.mid,c.crag=x==0 and 0x290 or 0x292,true
        elseif z==1 then c.mid,c.stone=0x399,true
        else c.mid,c.coll=8,0 end
    elseif x==2 then
        c.mid,c.coll,c.steps=0x91,0,{profile={count=4,start=0,stride=4},depth=1}
    else c.mid=0x7c end
end end
summit.geology={wall=0x299}
plateau.plan(summit,banks.stairEdge,function(_,id) return id==0x399 end)
banks.plan(summit)
for z=0,2 do
    for x=1,3 do assert(summit:at(x,z).plate==3*rise,"separated walking level") end
    for _,x in ipairs({0,4}) do
        local c=summit:at(x,z)
        assert(c.bankBase+rise==3*rise,"floor below side crest")
    end
end
assert(summit:at(2,5).steps.low==0 and steps.height(summit,2,0)==3*rise,"actor below landing")
print("Open-ended flight, loose stones and side crests passed")

-- A beach return has the same side profile as the rock above it.
-- The inner bend, long side and front corner must meet across both
-- tile boundaries, with the original sand pixels left at grade.
for _,mirror in ipairs({false,true}) do
    local shore=grid(1,3)
    shore.high,shore.outdoor,shore.bankHeight=nil,true,low
    local ids=mirror and {0x334,0x352,0x35a} or {0x335,0x350,0x358}
    for z=0,2 do
        local c=shore:at(0,z)
        c.mid,c.pair=ids[z+1],"sevii_outdoor"
    end
    banks.plan(shore,land.ridge)
    -- Check the steep return on the next tier as well as the sandy
    -- outside corner. The two rows must have the same cross section.
    local upper=grid(1,2)
    upper.high,upper.outdoor,upper.bankHeight=nil,true,low
    upper:at(0,0).mid=mirror and 0x355 or 0x353
    upper:at(0,1).mid=mirror and 0x35d or 0x35b
    for z=0,1 do upper:at(0,z).pair="sevii_outdoor" end
    banks.plan(upper,land.ridge)
    assert(upper:at(0,0).bankEdges==shore:at(0,1).bankEdges and upper:at(0,1).bankEdges==shore:at(0,2).bankEdges,
        "different profiles on upper and lower volcanic slopes")
    local function section(z,depth)
        local c=shore:at(0,z)
        local piece=mesh.new(tex)
        assert(banks.draw(piece,shore,0,z,c) and not c.water,"beach cliff reverted to a square or water")
        local points={}
        for _,p in ipairs(piece.vertices) do
            if p[7]>0 then
                assert(p[4]*8==p[1] and p[5]*8==p[3],"beach art shifted")
                if p[3]==z+depth then
                    local x=(mirror and 1-p[1] or p[1])*16
                    assert(not points[x] or points[x]==p[2],"split beach slope")
                    points[x]=p[2]
                end
            end
        end
        return points
    end
    for z=0,1 do
        local a,b=section(z,1),section(z+1,0)
        assert(a[0]==0 and a[2]==0 and a[13]==low and a[16]==low,"incorrect beach slope")
        for i=0,16 do assert(a[i]==b[i],"beach cliff edges do not meet") end
    end
end
print("Mirrored volcanic beach slopes and corners passed")

-- A flight can end in open water or on raised boards. Water is the
-- datum for the landing above it. Boards shorten only the last tread.
for _,landing in ipairs({"water","deck"}) do
    local shore=grid(6,4)
    shore.high,shore.outdoor,shore.bankHeight=nil,true,low
    shore.source,shore.midAt=cave.source,cave.midAt
    shore.collAt,shore.elevAt=cave.collAt,cave.elevAt
    for z=0,3 do for x=0,5 do
        local c=shore:at(x,z)
        c.pair,c.elev="test",3
        if z<2 then c.mid,c.coll=8,0
        elseif z==2 then
            if x==1 or x==2 then c.mid,c.coll,c.steps=0x91,0,{profile={count=4,start=0,stride=4},depth=1}
            else c.mid=0x79 end
        elseif landing=="water" then c.mid,c.coll=0x12b,0x29
        else
            c.mid,c.coll=8,0
            if x==1 or x==2 then c.deck=low/2 end
        end
    end end
    plateau.plan(shore,banks.stairEdge)
    assert(shore.climb and shore:at(1,1).plate==low and shore:at(4,0).plate==low,"landing above "..landing.." left at grade")
    banks.plan(shore,land.ridge)
    local foot=landing=="deck" and low/2 or 0
    for x=1,2 do
        local run=shore:at(x,2).steps
        assert(run.flight and run.high==low and run.low==foot and run.base==0,"flight misses the "..landing)
        assert(steps.height(shore,x,1)==low and math.abs(steps.height(shore,x,2.2199)-foot)<1e-3,"actor leaves the last tread")
    end
    assert(shore:at(0,2).bankBase==0 and shore:at(3,2).bankBase==0,"cliff beside the flight lost its course")
    assert(not shore:at(1,3).plate,"raised the lower landing")
end
-- A solved landing keeps its height when another flight reaches water.
do
    local q=grid(3,5)
    q.high,q.outdoor,q.bankHeight=nil,true,low
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    for z=0,4 do for x=0,2 do
        local c=q:at(x,z)
        c.pair,c.elev="test",3
        if z==1 or z==3 then
            if x==1 then c.mid,c.coll,c.steps=0x91,0,{profile={count=4,start=0,stride=4},depth=1} else c.mid=0x79 end
        elseif z==4 then c.mid,c.coll=0x12b,0x29
        else c.mid,c.coll=8,0 end
    end end
    plateau.plan(q,banks.stairEdge)
    assert(q:at(1,0).plate==2*low and q:at(1,2).plate==low,"water flight flattened a linked tier")
    assert(q:at(1,3).steps.low==0 and q:at(1,1).steps.low==low,"tiered flights detached")
end

-- The border repeated beyond the layout touches both tiers of a nested
-- cliff. It meets each of them at its own height without joining them.
do
    local q=grid(4,3)
    q.outdoor,q.high,q.bankHeight=true,nil,low
    local rows={{0x71,0x71,0x71,0x71},{0x71,0x6b,0x6c,0x71},{0x71,0x73,0x71,0x71}}
    for z=0,2 do for x=0,3 do
        local c=q:at(x,z)
        c.mid,c.void=rows[z+1][x+1],x==3 or nil
    end end
    banks.plan(q,land.ridge)
    assert(q:at(0,1).bankBase==0 and q:at(2,0).bankBase==0,"outer course lifted by the border")
    assert(q:at(1,1).bankBase==low and q:at(2,2).bankBase==low,"border joined two tiers")
    local function corners(x,z)
        local c=q:at(x,z)
        return modules.tiers.heights(c,c.bankRise or low)
    end
    for z=0,2 do
        local inside,border=corners(2,z),corners(3,z)
        assert(math.abs(inside[2]-border[1])<1e-6 and math.abs(inside[3]-border[4])<1e-6,"border left the edge of the map")
    end
end

-- A stacked front and a single face of the same course share one seam.
-- Stacked cave rims stay level, so the course between them is closed.
do
    local q=grid(6,4)
    q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299}
    for z=0,3 do for x=0,5 do
        local c=q:at(x,z)
        if x>0 and x<5 and z<3 then
            c.crag,c.mid=true,(z==0 or z==1 and x==4) and 0x291 or 0x299
        else c.coll,c.climb=0,true end
    end end
    banks.plan(q)
    local tall,single=q:at(3,2),q:at(4,2)
    assert(tall.continued and not single.continued and tall.bankBase==single.bankBase,"expected a stack beside one face")
    local function seam(x,cell)
        local part,points=mesh.new(tex),{}
        banks.draw(part,q,x,2,cell)
        for _,p in ipairs(part.vertices) do
            if p[1]==4 then points[p[3]*16]=p[2] end
        end
        return points
    end
    local a,b=seam(3,tall),seam(4,single)
    for j=0,16 do assert(a[j]==b[j],"open seam between stacked and single faces at row "..j) end
    local rims=grid(1,2)
    rims.high,rims.cave,rims.bankHeight,rims.geology=nil,true,rise,{wall=0x299}
    for z=0,1 do
        local c=rims:at(0,z)
        c.crag,c.mid=true,0x289
    end
    banks.plan(rims)
    rims:at(0,0).bankBase,rims:at(0,1).bankBase=0,rise
    local part=mesh.new(tex)
    banks.draw(part,rims,0,1,rims:at(0,1))
    local closed
    for _,p in ipairs(part.vertices) do
        if p[3]==1 and p[2]<=rise then closed=true end
    end
    assert(closed,"open course behind a stacked cave rim")
end
-- An outdoor ramp between nested rims levels out over its last cell. It
-- meets a level cap along their whole edge, with no wedge left to close.
do
    local q=grid(2,2)
    q.outdoor,q.high,q.bankHeight=true,nil,low
    q:at(0,0).mid,q:at(1,0).mid,q:at(0,1).mid,q:at(1,1).mid=0x69,0x69,0x6c,0x71
    banks.plan(q,land.ridge)
    q:at(0,0).bankBase,q:at(1,0).bankBase,q:at(0,1).bankBase,q:at(1,1).bankBase=0,0,low,0
    for z,levels in ipairs({{[0]=1.5*low,[1]=low},{[0]=1.5*low,[1]=2*low}}) do
        local ramp=mesh.new(tex)
        banks.draw(ramp,q,0,z-1,q:at(0,z-1))
        local met={}
        for _,p in ipairs(ramp.vertices) do
            if p[3]==1 and p[2]>=low then
                met[p[1]]=met[p[1]] and math.max(met[p[1]],p[2]) or p[2]
            end
            if z==1 and p[1]==1 then assert(p[2]<=low,"upright wedge beside a nested rim") end
        end
        assert(met[0]==levels[0] and met[1]==levels[1],"nested ramp does not level out")
    end
end
print("Wet and decked landings, border courses and shared seams passed")

-- The two stripes beside a landing share a crest. The outer stripe
-- turns onto a lower shelf one row before the inner one. Exercise
-- both sides, with the top corner beside a path or a rock return.
for _,east in ipairs({false,true}) do
    for _,path in ipairs({false,true}) do
        local q=grid(3,5)
        q.outdoor,q.climb,q.bankHeight=true,true,low
        local outer=east and 2 or 0
        local side=path and (east and 0x75 or 0x73) or (east and 0x355 or 0x353)
        local turn=path and (east and 0xb2 or 0xb3) or (east and 0x334 or 0x335)
        local corner=path and (east and 0x6a or 0x68) or (east and 0x362 or 0x35e)
        for z=0,4 do for x=0,2 do
            local c=q:at(x,z)
            c.pair=path and "test" or "sevii_outdoor"
            if z==0 or x==2-outer or path and z==1 and x==outer then
                c.mid,c.coll,c.climb,c.plate=8,0,true,high
            elseif x==1 and z==1 then c.mid=corner
            elseif x==outer and z==(path and 2 or 1) then c.mid=turn
            elseif x==outer and z==4 then c.mid=path and 0x71 or 0x351
            else c.mid=side end
        end end
        banks.plan(q,land.ridge)
        local part=mesh.new(tex)
        local rear=q:at(1,1)
        assert(rear.bankBase==low and q:at(outer,4).bankBase==0,"incorrect shelf heights")
        banks.draw(part,q,1,1,rear)
        assert(#part.indices==6,"missing or doubled upper corner")
        for _,p in ipairs(part.vertices) do
            assert(p[2]==high,"sunken corner against a raised landing")
            assert(p[9]==5 and p[4]*8==p[1] and p[5]*8==p[3],"lost the painted curve or landing material")
        end
        local bend=mesh.new(tex)
        bend.bankRuns={}
        for z=2,4 do for x=math.min(1,outer),math.max(1,outer) do
            banks.draw(bend,q,x,z,q:at(x,z))
        end end
        local crest,foot=false,false
        for _,p in ipairs(bend.vertices) do
            if p[3]==4 and p[1]>=outer and p[1]<=outer+1 then
                assert(p[2]==low,"exposed wedge over the lower shelf")
            end
            if p[1]==(east and 2 or 1) and p[3]>=3 and p[3]<=4 then
                crest=crest or p[3]==3+2/16 and p[2]==high
                foot=foot or p[3]==3+15/16 and p[2]==low
                assert(p[7]>0,"upright strip between the two turns")
            end
        end
        assert(crest and foot,"missing sloped return between the two flanks")
    end
end
-- With no side support, a rounded shoulder can fall below the walking
-- surface along part of the rear edge. Close just the exposed strip.
for _,id in ipairs({0x68,0x6a}) do
    local q=grid(1,2)
    q.outdoor,q.climb,q.bankHeight=true,true,low
    local landing,rock=q:at(0,0),q:at(0,1)
    landing.mid,landing.coll,landing.climb,landing.plate=8,0,true,high
    rock.mid,rock.weld=id,true
    banks.plan(q,land.ridge)
    rock.bankBase=low
    local part=mesh.new(tex)
    banks.draw(part,q,0,1,rock)
    local area=0
    for i=1,#part.indices,3 do
        local a,b,c=part.vertices[part.indices[i]],part.vertices[part.indices[i+1]],part.vertices[part.indices[i+2]]
        if a[3]==1 and b[3]==1 and c[3]==1 then
            area=area+math.abs((b[1]-a[1])*(c[2]-a[2])-(c[1]-a[1])*(b[2]-a[2]))/2
        end
    end
    -- Six pixels at the base, three up to 3/4 height and five to the crest.
    assert(math.abs(area-low*(6+3*.625+5*.125)/16)<1e-6,"open shoulder behind the stairs")
end

-- An island flank and the cave wall meet toe to toe. The wall beside a
-- raised floor elsewhere still reaches the bottom of that crease.
do
    local q=grid(3,3)
    q.high,q.cave,q.climb,q.bankHeight,q.geology=true,true,true,rise,{wall=0x299}
    for z=0,2 do
        local floor,flank,wall=q:at(0,z),q:at(1,z),q:at(2,z)
        floor.coll,floor.climb,floor.plate=0,true,rise
        if z<2 then flank.crag,flank.mid=true,0x292
        else flank.coll,flank.climb,flank.plate=0,true,rise end
        wall.crag,wall.mid=true,0x290
    end
    banks.plan(q)
    for z=0,1 do
        local flank,wall=q:at(1,z),q:at(2,z)
        assert(flank.bankBase==0 and wall.bankBase==0,"upright strip between two toes")
        assert(wall.bankRise==2*rise,"crease lowered the wall crest")
    end
    assert(q:at(2,2).bankBase==rise and not q:at(2,2).bankRise,"moved a toe off its floor")
end
print("Toe-to-toe creases passed")

-- A front above the roof of a ridge inherits the floor level from the
-- painted wall beside it. It still has to start on that roof.
do
    local q=grid(2,4)
    q.high,q.cave,q.climb,q.bankHeight,q.geology=true,true,true,rise,{wall=0x299}
    for z=0,3 do for x=0,1 do
        local c=q:at(x,z)
        if z==0 or x==0 and z==2 then c.crag,c.mid=true,0x299
        elseif x==0 and z==1 then c.crag,c.mid=true,0x291
        else c.coll,c.climb=0,true end
    end end
    banks.plan(q)
    local cap,front=q:at(0,1),q:at(0,0)
    assert(front.bankBase==cap.bankBase+(cap.bankRise or rise),"front sunk behind the ridge it stands on")
end
-- A taller neighbouring course can also leave the wall suspended.
do
    local q=grid(2,5)
    q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299}
    for x=0,1 do
        for z=0,3 do
            local c=q:at(x,z)
            c.crag,c.mid=true,x==0 and z==1 and 0x291 or 0x299
        end
        q:at(x,4).coll,q:at(x,4).climb=0,true
    end
    local flight=q:at(1,0)
    flight.crag,flight.steps=nil,{flight=true,base=4*rise}
    banks.plan(q)
    local front=q:at(0,0)
    assert(front.bankBase==q:at(0,1).bankBase+rise and front.bankBase+front.bankRise==5*rise,"floating wall above ridge")
end
print("Fronts above ridge roofs passed")

-- Two outcrops share a patch, and the far one reads better from its slopes.
-- That choice belongs to its own courses. The near outcrop must keep its
-- levels whether or not the other is in range. 0 is floor, 1 a raised path.
for _,stamps in ipairs({
    {0x290,0x288,0x291,0,0x289,1},{0,0x28a,1,0x291,0x288,0x291},{0x291,0x28a,0x291,0x291,1,0x28a}
}) do
    local function plan(far)
        local q=grid(10,5)
        q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299,top=0x291}
        for z=0,4 do for x=0,9 do
            local c,id=q:at(x,z),x<3 and z<2 and stamps[z*3+x+1] or 0
            if far and x>7 and z<4 then id=x==8 and z==1 and 0x291 or 0x299 end
            if id>1 then c.crag,c.mid=true,id
            else c.coll,c.climb,c.plate=0,true,id==1 and rise or nil end
        end end
        if far then
            local flight=q:at(9,0)
            flight.crag,flight.steps=nil,{flight=true,base=4*rise}
        end
        banks.plan(q)
        return q
    end
    local alone,shared=plan(),plan(true)
    for z=0,1 do for x=0,2 do
        local a,b=alone:at(x,z),shared:at(x,z)
        assert(a.bankBase==b.bankBase and a.bankRise==b.bankRise,"distant rock moved another outcrop")
    end end
end
print("Independent outcrops passed")
-- A passage can lift a whole map. Its rock stops at the lifted ground, just
-- as it stops at zero when the next map is out of range.
do
    local home={}
    local function foot(lift)
        local q=grid(1,2)
        q.cave,q.climb,q.bankHeight,q.geology=true,true,rise,{wall=0x299,top=0x291}
        q.grounds=lift>0 and {[home]=lift} or nil
        local path,face=q:at(0,0),q:at(0,1)
        path.coll,path.climb,path.plate,path.layout=0,true,lift>0 and lift or nil,home
        face.crag,face.mid,face.layout=true,0x299,home
        banks.plan(q)
        return face.bankBase
    end
    assert(foot(0)==0 and foot(4*rise)==4*rise,"rock sank below its lifted map")
end

-- A tall field of plain caps has no fronts to lift. Doubling its
-- depth should not retrace every column behind every cap.
do
    local function capReads(h)
        local q=grid(1,h)
        q.cave,q.bankHeight,q.geology=true,rise,{wall=0x299}
        for _,c in pairs(q.cells) do c.crag,c.mid=true,0x291 end
        local reads,at=0,q.at
        function q:at(x,z)
            reads=reads+1
            return at(self,x,z)
        end
        banks.plan(q)
        return reads
    end
    assert(capReads(128)<2.5*capReads(64),"repeated landing scans on plain caps")
end

-- A change of landing can split a continuous field of cap stamps.
-- The two cells must use the same height at both ends of the edge.
do
    local q=grid(4,2)
    q.outdoor,q.climb,q.bankHeight=true,true,low
    for z=0,1 do
        for _,x in ipairs({0,3}) do
            local c=q:at(x,z)
            c.mid,c.coll,c.climb,c.plate=8,0,true,x==0 and low or high
        end
    end
    banks.plan(q,land.ridge)
    local left,right=q:at(1,0),q:at(2,0)
    assert(left.bankBase~=right.bankBase,"fixture needs two different supports")
    assert(left.capCorners[2]==right.capCorners[1] and left.capCorners[3]==right.capCorners[4],"split cap")
    assert(left.capCorners[2]>low and left.capCorners[2]<high,"missing grade across cap")
end

local function seamArea(m,axis,line)
    local sum,j=0,4-axis
    for i=1,#m.indices,3 do
        local a,b,d=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        if a[axis]==line and b[axis]==line and d[axis]==line then
            sum=sum+math.abs((b[j]-a[j])*(d[2]-a[2])-(d[j]-a[j])*(b[2]-a[2]))/2
        end
    end
    return sum
end

-- Joining a raised and a level flank must cover the difference at
-- each break of the slope, even where one end of the gap is zero.
do
    local q=grid(1,2)
    q.outdoor,q.bankHeight=true,low
    for z=0,1 do q:at(0,z).mid=0x75 end
    banks.plan(q,land.ridge)
    local m=mesh.new(tex)
    m.bankRuns={}
    q:at(0,0).bankRise=high
    for z=0,1 do banks.draw(m,q,0,z,q:at(0,z)) end
    assert(math.abs(seamArea(m,3,1)-low*8.5/16)<1e-6,"unsealed or overlapping slope")
    assert(not next(m.bankRuns),"retained a completed edge")
end

-- A path wraps around a rear corner and its immediate inside turn.
-- Both stamps keep their painted curve on the path, with no sunken
-- grass or upright face. A lower path still needs the full shoulder.
for _,mirror in ipairs({false,true}) do
    for _,level in ipairs({0,low}) do
        local q=grid(3,3)
        q.outdoor,q.climb,q.bankHeight=true,true,low
        local side=mirror and 2 or 0
        q:at(1,1).mid=mirror and 0x6a or 0x68
        q:at(1,2).mid=mirror and 0xba or 0xbb
        q:at(side,2).mid=0x69
        local function painted(i,j)
            return (mirror and 15-i or i)<16-j and 42 or 99
        end
        q:at(1,1).pair,q:at(1,0).pair="test","test"
        q.sources={test={[8]={read=function() return 42 end},[q:at(1,1).mid]={read=painted}}}
        for _,path in ipairs({q:at(1,0),q:at(side,0),q:at(side,1)}) do
            path.mid,path.coll,path.climb,path.plate=8,0,true,level>0 and level or nil
        end
        plateau.join(q,land.ridge)
        banks.plan(q,land.ridge)
        local m=mesh.new(tex)
        m.bankRuns={}
        for z=1,2 do
            for x=0,2 do banks.draw(m,q,x,z,q:at(x,z)) end
        end
        local bottom,top,turf=math.huge,-math.huge,0
        for i=1,#m.indices,3 do
            local a,b,d=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            local x=(a[1]+b[1]+d[1])/3
            if x>1 and x<2 then
                local z=(a[3]+b[3]+d[3])/3
                if level>0 and z<2 then
                    local grass=painted(math.floor((x-1)*16),math.floor((z-1)*16))==42
                    assert(a[9]==(grass and 5 or 0),"rear curve uses the wrong ground material")
                    if grass then turf=turf+math.abs((b[1]-a[1])*(d[3]-a[3])-(d[1]-a[1])*(b[3]-a[3]))/2 end
                end
                for _,p in ipairs({a,b,d}) do
                    bottom,top=math.min(bottom,p[2]),math.max(top,p[2])
                    if level>0 then
                        assert(p[4]*8==p[1] and p[5]*8==p[3],"lost painted rear curve")
                    end
                end
            end
        end
        assert(bottom==level and top==low,"recessed rear corner or missing shoulder")
        if level>0 then assert(turf==136/256,"grass boundary moved off its native pixels") end
    end
end

-- A raised path behind a straight flank meets the full north edge.
-- The outer toe only stays high if it joins another crest.
for _,mirror in ipairs({false,true}) do
    for _,raised in ipairs({false,true}) do
        local q=grid(3,3)
        q.outdoor,q.climb,q.bankHeight=true,true,low
        local side=mirror and 2 or 0
        local c,n=q:at(1,1),q:at(1,0)
        c.mid,c.pair=mirror and 0x6a or 0x68,"test"
        n.mid,n.plate,n.pair=0x24,low,"test"
        q:at(1,2).mid=mirror and 0x72 or 0x73
        q:at(side,1).mid=raised and (mirror and 0xb2 or 0xb3) or 8
        q:at(side,2).mid=raised and (mirror and 0x72 or 0x70) or 8
        q.sources={test={[n.mid]={read=function() return 42 end},
            [c.mid]={read=function(i,j) return (mirror and 15-i or i)<16-j and 42 or 99 end}}}
        plateau.join(q,land.ridge)
        banks.plan(q,land.ridge)
        local m=mesh.new(tex)
        m.bankRuns={}
        banks.draw(m,q,1,1,c)
        assert(seamArea(m,3,1)==0,"wall stub against upper path")
        local bottom=low
        for _,p in ipairs(m.vertices) do
            if p[9]~=21 then
                local u=(mirror and 2-p[1] or p[1]-1)*16
                bottom=math.min(bottom,p[2])
                if raised or p[3]==1 then assert(p[2]==low,"recessed grass beside crest") end
                if not raised and p[3]==2 then
                    assert(math.abs(p[2]-low*math.max(0,math.min(1,(u-2)/11)))<1e-6,"lost flank profile")
                end
            end
        end
        assert(bottom==(raised and low or 0),"lost genuine toe height")
        assert(math.abs(seamArea(m,1,mirror and 2 or 1)-(raised and 0 or low/2))<1e-6,"open taper")
    end
end

-- A plateau can meet the low side of a cliff or the sloping end
-- of a flank. The plateau omits its rim against welded rock.
for _,mirror in ipairs({false,true}) do
    local q=grid(3,2)
    q.outdoor,q.bankHeight=true,low
    local c=q:at(1,1)
    c.mid=mirror and 0x72 or 0x70
    local side=mirror and 2 or 0
    for _,floor in ipairs({q:at(side,1),q:at(1,0)}) do
        floor.mid,floor.coll,floor.plate=8,0,low
    end
    plateau.join(q,land.ridge)
    banks.plan(q,land.ridge)
    -- The adjoining course holds the toe one level below the path.
    c.bankBase=0
    local m=mesh.new(tex)
    banks.draw(m,q,1,1,c)
    assert(math.abs(seamArea(m,1,mirror and 2 or 1)-low)<1e-6,"open landing beside a cliff toe")
    assert(math.abs(seamArea(m,3,1)-low*7.5/16)<1e-6,"open landing above a sloping flank")
end

-- Exercise both handednesses of a diagonal shoreline at two different
-- landing heights. The cut must extend to sea level along its full length.
do
    local env=setmetatable({water={tile=noop}},{__index=modules})
    local coast=assert(loadfile("mods/papermon/banks.lua"))({},function(name) return env[name] end)
    for _,dir in ipairs({-1,1}) do
        local q=grid(3,2)
        q.outdoor,q.bankHeight=true,low
        local c,side,south=q:at(1,0),q:at(1-dir,0),q:at(1,1)
        c.mid,c.slant,c.joinSlope=dir<0 and 0x27a or 0x27c,dir,dir
        side.mid,south.mid=dir<0 and 0x73 or 0x75,dir<0 and 0x73 or 0x75
        coast.plan(q,land.ridge)
        side.bankBase,south.bankBase=high,low
        local m=mesh.new(tex)
        assert(coast.diagonal(m,q,1,0,c))
        local floor,area={},0
        for i=1,#m.indices,3 do
            local a,b,d=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            local cross=(b[1]-a[1])*(d[3]-a[3])-(b[3]-a[3])*(d[1]-a[1])
            assert(cross>=0,"inverted coast")
            area=area+cross/2
            for _,p in ipairs({a,b,d}) do if p[2]==0 then floor[p[3]]=p[1] end end
        end
        assert(area==.5 and floor[1]-floor[0]==dir,"diagonal missing its skirt")
    end
end
print("Continuous caps, joined flanks and diagonal shores passed")

-- A puzzle changes collision after loading the map. Render the same
-- currents, puddle and shallows with and without the obstruction.
do
    local env=setmetatable({caveforms=forms,steps={plan=noop},plateau={plan=noop,join=noop},
        rubble={loose=noop,caveSkin=noop}}, {__index=modules})
    local function import(name) return env[name] end
    local loadWater=assert(loadfile("mods/papermon/water.lua"))
    env.water=setfenv(loadWater,setmetatable({love={graphics={}}},{__index=_G}))({},import)
    local cave=assert(loadfile("mods/papermon/cavern.lua"))({},import)
    local behaviors={0x50,0x51,0x52,0x53,0x16,0x17}
    for _,blocked in ipairs({false,true}) do
        local q=grid(#behaviors,1)
        q.primary,q.cave,q.high,q.bankHeight="test",true,false,rise
        q.sample=q.sampleOr
        for i,beh in ipairs(behaviors) do
            local c=q:at(i-1,0)
            c.beh,c.coll,c.elev=beh,blocked and 7 or (beh>=0x50 and 0x29 or 0),blocked and 0 or 1
            c.mid,c.pair,c.extent=0x300+i,q.primary,{n=256}
        end
        local m=mesh.new(tex)
        cave.draw(m,q)
        for i,beh in ipairs(behaviors) do
            local c=q:at(i-1,0)
            assert(c.water and not c.cliff and not c.bankEdges,"water became a cave wall")
            assert(c.beh==beh and c.coll==(blocked and 7 or (beh>=0x50 and 0x29 or 0)),"changed puzzle collision")
        end
        assert(#m.indices==6*#behaviors,"incomplete channel")
        local materials={34,35,36,37,2,2}
        for i,p in ipairs(m.vertices) do
            assert(p[2]==0 and p[7]==1,"raised or tilted current")
            assert(p[9]==materials[math.ceil(i/4)],"changed current direction or animated still water")
        end
    end

    -- One dense row must yield both while drawing and while averaging
    -- normals. Compare with the uninterrupted mesh, including lighting.
    local function wall(checkpoint)
        local q=grid(14,1)
        q.primary,q.cave,q.high,q.bankHeight="test",true,false,rise
        q.sample,q.checkpoint=q.sampleOr,checkpoint
        for _,c in pairs(q.cells) do c.mid,c.pair,c.crag,c.cliff=0x299,q.primary,true,true end
        return q
    end
    local ref,m=mesh.new(tex),mesh.new(tex)
    cave.draw(ref,wall())
    local job=coroutine.create(function() cave.draw(m,wall(coroutine.yield)) end)
    local drawing,smoothing=false,false
    while coroutine.status(job)~="dead" do
        local ok,step=coroutine.resume(job)
        assert(ok,step)
        if #m.vertices>0 and #m.vertices<#ref.vertices then drawing=true end
        if #m.vertices==#ref.vertices and m.rockNormals then smoothing=true end
    end
    assert(drawing and smoothing,"uninterrupted cave wall build")
    assert(#m.vertices==#ref.vertices and #m.indices==#ref.indices and not m.rockNormals)
    for i,p in ipairs(ref.vertices) do
        for j,v in ipairs(p) do assert(m.vertices[i][j]==v,"interrupted cave wall changed vertex") end
    end
    for i,v in ipairs(ref.indices) do assert(m.indices[i]==v,"interrupted cave wall changed face") end
end

-- A dry corner and the adjacent spring share a single painted rim.
-- Both rows of rock must reach the surface across the full width.
do
    local q=grid(4,4)
    q.cave,q.springs,q.bankHeight,q.geology=true,true,rise,{wall=0x299}
    function q:behavior(x,z) local c=self:at(x,z);return c and c.beh or 0 end
    for x=0,3 do
        local back,front=q:at(x,0),q:at(x,3)
        back.crag,back.mid=true,0x291
        front.crag,front.mid=true,0x289
        for z=1,2 do
            local c=q:at(x,z)
            c.coll,c.beh,c.mid=0,(x==1 or x==2) and 0x28 or 0,0x330+math.min(x,2)
        end
    end
    for x=0,3 do
        for z=1,2 do
            local c=q:at(x,z)
            forms.plan(q,x,z,c)
            assert(c.form==(c.beh==0x28 and "pool" or "poolEdge"))
        end
    end
    banks.plan(q)
    for x=0,3 do
        local sheet=mesh.new(tex)
        banks.draw(sheet,q,x,0,q:at(x,0))
        banks.draw(sheet,q,x,3,q:at(x,3))
        local seen={}
        for _,p in ipairs(sheet.vertices) do
            if p[3]==1 or p[3]==3 then
                assert(p[2]==0,"uneven pool rim")
                seen[p[3]]=true
            end
        end
        assert(seen[1] and seen[3],"missing pool rim")
    end
    local water={tile=function(_,_,_,_,c,override) return c.mid==0x331 and override==nil end}
    local pools=assert(loadfile("mods/papermon/caveforms.lua"))({},function(name)
        return name=="water" and water or modules[name] or {}
    end)
    assert(pools.draw(mesh.new(tex),q,1,1,q:at(1,1)),"lost the painted edge on the water tile")
end

-- Probing submerged feet makes the cutaway pass erase the foreground.
do
    local q=grid(2,1)
    q.springs=true
    q:at(0,0).beh=0x28
    function q:actorSurface() return -.78 end
    local camera={project=function(_,x,y,z) return x,y,y,z end}
    local loadFocus=assert(loadfile("mods/papermon/focus.lua"))
    setfenv(loadFocus,setmetatable({require=function() return {hideActors=true} end},{__index=_G}))
    local focus=loadFocus({},function(name) return name=="camera" and camera or {} end)
    local function probes(x)
        return focus.project(q,{[3]=16,originY=.5},{x,.78},{x,.78},256,192)
    end
    assert(probes(.5).near[3]>0 and probes(.5).crown[3]<1,"camera probes outside the bathing pose")
    assert(probes(1.5).near[3]<0,"changed camera on dry land")
end

-- The repeated border lies level with the cap it surrounds, whatever
-- height the map draws its darkness at. No side is left open.
do
    local q=grid(3,3)
    q.cave,q.bankHeight,q.geology,q.fillHeight=true,rise,{wall=0x299,top=0x291},2*rise
    for _,c in pairs(q.cells) do c.fillStamp,c.void,c.mid=0x291,true,0x291 end
    local c=q:at(1,1)
    c.fillStamp,c.void,c.crag=nil,nil,true
    banks.plan(q)
    for z=0,2 do for x=0,2 do
        for _,y in ipairs(modules.tiers.heights(q:at(x,z),rise)) do assert(y==rise,"border left the cap it surrounds") end
    end end
    local m=mesh.new(tex)
    banks.draw(m,q,1,1,c)
    for _,p in ipairs(m.vertices) do assert(p[2]==rise,"wall inside level rock") end
end

-- A walkable return keeps its centre on the sand and joins the cap.
do
    local q=grid(3,3)
    q.outdoor,q.bankHeight=true,low
    function q:blocked(x,z) return self:at(x,z).coll==7 end
    for x=0,2 do q:at(x,2).mid,q:at(x,2).coll=8,0 end
    local c=q:at(1,1)
    q:at(0,1).mid,q:at(2,1).mid=0x79,0xaa
    c.mid,c.coll=0xa1,0
    banks.plan(q,land.ridge)
    local m=mesh.new(tex)
    assert(c.walkToe and banks.draw(m,q,1,1,c))
    local top,foot=false,false
    for _,p in ipairs(m.vertices) do
        if p[3]==1 and p[2]==low then top=true end
        if p[1]==1.5 and p[3]==1.5 then
            assert(p[2]==0 and p[9]==21,"missing rock or buried actor at return")
            foot=true
        end
    end
    assert(top and foot,"missing walkable return")
end

-- Painted rock from the maps, with the height of every foot in courses.
-- A stamp such as 71 is solid rock and 8. is open ground. 8^1 belongs to
-- a path one course up, 2b5_1 to scenery standing there. Letters mark a
-- rear rim (r), boulder (s), cave mouth (m), its threshold (t), water
-- (w), a floor that can meet wild Pokemon (g), a cell of the connected
-- map beyond a seam (@), fill beyond every map (v) and a painted cliff (k).
-- In the solved rows, 1/2 is a face two courses tall from level 1 and =1
-- is raised ground.
do
    local function solve(kind,rows,checkpoint)
        local list,width={},0
        for z,text in ipairs(rows) do
            list[z]={}
            for token in text:gmatch("%S+") do list[z][#list[z]+1]=token end
            width=#list[z]
        end
        local q=grid(width,#rows)
        -- An open summit is drawn with outdoor rock and planned as a cave.
        local summit=kind=="summit"
        local pair=({summit="sevii_outdoor",cave="test"})[kind]
        q.cave,q.outdoor=pair and true,not pair or nil
        q.checkpoint=checkpoint
        q.bankHeight=low
        q.geology=q.cave and (summit and {wall=0x35c,top=0x351} or {wall=0x299,top=0x291,floor=0x281})
        function q:behavior(x,z) local c=self:at(x,z);return c and c.beh or 0 end
        for z,tokens in ipairs(list) do for x,token in ipairs(tokens) do
            local c=q:at(x-1,z-1)
            local id,flags=token:match("^(%x+)(.*)$")
            c.mid,c.pair=tonumber(id,16),pair or kind
            c.coll=flags:find(".",1,true) and 0 or flags:find("g",1,true) and 0x2b or 7
            local level=tonumber(flags:match("[%^_](%d+)"))
            c.climb=flags:find("^",1,true) and true or nil
            c.plate=level and level>0 and level*low or nil
            q.climb=q.climb or c.climb
            c.rearRim,c.stone=flags:find("r",1,true) and true,flags:find("s",1,true) and true
            c.mouth,c.entry=flags:find("m",1,true) and true,flags:find("t",1,true) and true
            if flags:find("w",1,true) then c.beh,c.coll=0x11,0x29 end
            c.cliff=flags:find("k",1,true) and true
            c.layout=flags:find("@",1,true) and "beyond" or "here"
            if flags:find("v",1,true) then c.void,c.coll,c.layout=true,255,nil end
            c.crag=q.cave and c.coll==7 and not (level or c.stone or c.entry or c.cliff)
        end end
        banks.plan(q,land.ridge)
        return q
    end
    local cases={
        {"a rim that turns into a flank at either end","cave",
            {"2c7 2a3 289","2a3 2a3 2a3"},
            {"1 0 0","1 1 1"}},
        {"a wall on the floor beyond a painted rear rim","cave",
            {"299 299 299","283 288 2d0.^1r"},
            {"0 0 0","- 0 -"}},
        {"rock standing on the lintel of a doorway","general__rom_082d507c",
            {"71 71 71","b2 7c 7c","75 b2 a9^1"},
            {"2 2 2","2 2 2","2 1 1"}},
        {"a cave mouth cut through the lower of two rows","cave",
            {"299 299m 299","299 283t 299","281. 281. 281."},
            {"1 0/2 1","0 - 0","- - -"}},
        {"a roof in front of a flank that the path beside it measures","general__rom_082d507c",
            {"71 72 c5.^1","71 72 c5.^1","31a^1 31b^1 c5.^1"},
            {"1 1 -","1 1 -","- - -"}},
        {"two tiers that merge behind a pavilion","general__rom_082d507c",
            {"71 75 71 b2 79 79 2a0^1","71 75 b2 7a 68 71 2a8^1","71 75 72 68 bb 287 2a0^1","71 75 72 70 71 28f 2a8^1"},
            {"2 2 1 1 1 1 -","2 2 1 1 1 0 -","2 2 1 1 1 - -","2 2 1 1 1 - -"}},
        {"a headland whose level caps agree with the path","general__rom_082d5064",
            {"a2 202 12b 12b","ba 10f 11f 12b","134.^2 6d 1f6 10d.^0"},
            {"1 - - -","1 0 0 -","- 1 0 -"}},
        {"a hollow with no stair of its own","sevii_outdoor",
            {"337 357 33e 335","33c 36c d9. 33e","335 33c 36c d9.^1"},
            {"1 - 1 1","1 1 =1 1","1 1 1 -"}},
        {"a long tier beside scattered low ground","other",
            {"69 6a 27","71 75 6a","71 75 72"},
            {"1 1 -","1 1 0","1 1 0"}},
        {"a ring that returns onto its own lower tier","other",
            {"69 69 69 6a 8. 9.","6c 6c 6d 72 10. 11.","71 71 75 72 8. 9.","71 71 ba ba 6a 1.","71 71 71 71 75 6a",
                "b2 7c 7c 7c 7d 72","75 b2 79 a9 79 7a"},
            {"0 0 0 0 - -","1 1 1 0 - -","1 1 1 0 - -","1 1 1 0/2 0/2 -","1 1 1 1 1 0","1 1 1 1 1 0","1 0 0 0 0 0"}},
        {"a tier whose foot rests on the one below it","general__rom_082d4b84",
            {"69 6a 8.","6d 72 10.","75 72 8.","75 72 8.","75 72 10.","ba ba 6a","71 71 75","7c 7c 7d","79 a9 79","11. 9. 11."},
            {"0 0 -","1 0 -","1 0 -","1 0 -","1 0 -","1 0/2 1","1 1 1","1 1 1","0 0 0","- - -"}},
        {"a turn between two tiers below a single rim","general__rom_082d507c",
            {"349.^1 349.^1 349.^1 75 12aw","349.^1 80 81 ba 10f","349.^1 88 71 71 71","349.^1 88 71 71 71"},
            {"- - - 0 -","- 1 1 0/2 1","- 1 1 1 1","- 1 1 1 1"}},
        {"a cap that runs on across the seam of a connected map","other",
            {"8.^0 73 71 71 73 8.^0","8.^0 73 71 71 7b b3","8.^0 73 71 71 71 75","8.^0 73 71 71 71 75",
                "71@ 71@ 71@ 71@ 71@ 71@","b2@ 79@ 79@ 79@ 79@ 79@","72@ 8.^1@ 8.^1@ 8.^1@ 8.^1@ 8.^1@"},
            {"- 0 0 0 0 -","- 0 0 0 0 0","- 0 0 0 0 0","- 0 0 0 0 0","- 1 1 1 1 1","1 1 1 1 1 1","1 - - - - -"}},
        {"a border tier above fill that took its level from the map","other",
            {"6cv 6cv 6cv 6cv","7cv 7cv 7cv 7cv","71v 71v 71v 71v","79 79 79 79","8. 8. 8. 8."},
            {"0 0 0 0","0 0 0 0","0 0 0 0","0 0 0 0","- - - -"}},
        {"a nested corner where the foot of the next tier arrives","cave",
            {"291 29c 290"},
            {"0 1 2"}},
        {"a level cap between a landing and two tiers beside it","cave",
            {"291 291 29c 290","291 29c 290 290","281.^8 290 290 290"},
            {"7 7 9 10","7 8 9 10","- 8 9 10"}},
        {"a cap that meets a flank and the turn above it","cave",
            {"299 29c","291 290","291 290","32c.^2 32c.^2"},
            {"2 2","1 2","1 2","- -"}},
        {"a cap that meets the feet of a tier and the crest of another","cave",
            {"291 292 292 12aw 12bw 12bw","291 292 291 289 28a 12aw","291 292 291 291 292 12aw",
                "291 291 291 291 292 12aw","291 291 291 291 292 12aw","291 291 291 292 292 12aw"},
            {"1 1 0 - - -","1 1 1 1 1 -","1 1 1 1 1 -","1 1 1 1 1 -","1 1 1 1 1 -","1 1 1 2 1 -"}},
        {"a wall between a floor and the boulder in front of it","cave",
            {"2e1.^1 2e1.^1 2e1.^1","299 299 299","2d0.^1 2b5_1s 2d0.^1"},
            {"- - -","1/0 1/0 1/0","- - -"}},
        {"a chamber that narrows between two tiers","cave",
            {"291 29b 2c4 2c4 2c4 2c4 2c4 2c4 2c4 2c4 2c4 2c4 2c4 29c","291 2c7 29b 299 299 299 299 299 299 299 299 299 29c 2c6",
                "291 2c7 292 2d9g 283 283 2d9g 2d9g 2d9g 2d9g 2d9g 2d9g 290 2c6",
                "291 289 2a3 289 28a 2d9g 2d9g 2d9g 2d9g 2d9g 288 289 289 289",
                "291 291 291 291 2c7 28a 2d9g 2d9g 282 288 2c6 291 291 291",
                "291 291 291 291 2c7 292 2d9g 2d9g 2d9g 290 2c6 291 291 291",
                "291 291 291 291 2c7 292 283 2d9g 2d9g 290 2c6 291 291 291",
                "291 291 291 291 2c7 289 2c8 2c9 2ca 289 2c6 291 291 291",
                "291 291 291 291 289 289 289 289 289 289 289 291 291 291"},
            {"1 1 1 1 1 1 1 1 1 1 1 1 1 1","1 1 0 0 0 0 0 0 0 0 0 0 0 1","1 1 0 - - - - - - - - - 0 1","1 1 0/2 1 0/2 - - - - - 0/2 1 1 1",
                "1 1 1 1 1 0 - - - 0 1 1 1 1","1 1 1 1 1 0 - - - 0 1 1 1 1","1 1 1 1 1 0 - - - 0 1 1 1 1",
                "1 1 1 1 1 0 - - - 0 1 1 1 1","1 1 1 1 1 1 1 1 1 1 1 1 1 1"}},
        -- Mt. Ember's summit. The tiers behind the landing climb away from
        -- it one course at a time, and the ones in front fall away.
        {"nested tiers behind a landing","summit",
            {"351 334 35c 35d 355 334 35c 35c 35c 35c","34d 355 334 35c 35d 355 334 35c 35c 35c",
                "355 355 355 334 35c 35d 355 334 35c 35c","355 355 355 355 334 35c 35d 355 351 351",
                "355 355 355 355 355 351 34b 2c1.^6 2c1.^6 2c1.^6","355 355 33c 33c 33c 34c 353 385.^6 385.^6 385.^6",
                "2c1.^6 2c1.^6 34d 351 34b 34c 353 385.^6 385.^6 385.^6",
                "385.^6 385.^6 2c1.^6 2c1.^6 2c1.^6 2c1.^6 2c1.^6 357^6 357^6 385.^6"},
            {"10 10 10 10 9 8 8 8 8 8","11 10 9 9 9 8 7 7 7 7","11 10 9 8 8 8 7 6 6 6","11 10 9 8 7 7 7 6 5 5",
                "11 10 9 8 7 6 5 - - -","11 10 9 8 7 7 5 - - -","- - 6 5 6 6 5 - - -","- - - - - - - - - -"}},
        {"nested tiers in front of a landing","summit",
            {"35c 335 353 385.^6 357^6 385.^6","351 353 35b 335 385.^6 385.^6","335 35b 335 35b 35c 335",
                "35b 335 353 351 351 353","335 353 35b 35c 335 35b"},
            {"4 4 5 - - -","3 4 5 5 - -","3 4 4 5 5 5","3 3 4 4 4 5","2 3 4 4 4 5"}},
        -- Trees stand at the foot of the outer tier. A trench in front of
        -- them would show, while a step between two flanks does not.
        {"nested flanks beside a row of trees","general__rom_082d4b84",
            {"11.^1 11.^1 10.^1 11.^1 72 10.^0 11.^0 10.^0","79 91.^0 89.^0 79 7a 68 69 69","8.^0 9.^0 8.^0 68 69 bb 71 71",
                "10.^0 11.^0 68 73 71 71 6b 6c","26b 26c 73 73 71 71 73 71","273 274 73 73 71 6b bb 71",
                "273 274 73 73 71 73 71 71","26f 274 73 73 71 73 71 6b","276 274 73 73 71 73 71 73"},
            {"- - - - 0 - - -","0 - - 0 0 0 0 0","- - - 0 0 0 0 0","- - 0 0 0 0 1 1","- - 0 0 0 0 1 1","- - 0 0 0 1 1 1",
                "- - 0 0 0 1 1 1","- - 0 0 0 1 1 2","- - 0 0 0 1 1 2"}},
        -- Navel Rock's summit falls away on every side. The cliff painted
        -- around it is no ground that its outer tiers could rest on.
        {"a platform above a painted cliff","cave",
            {"1k 1k 1k 2c6 306.^2 2c7 1k 1k 1k","1k 1k 2c6 2c6 306.^2 2c7 2c7 1k 1k","1k 2c6 2c6 2c3 284.^0 2c5 2c7 2c7 1k",
                "1k 2c6 2c3 299 284.^0 299 2c5 2c7 1k","1k 2c6 2d0g^0 2d3g^0 2d9g^0 2d4g^0 2d2g^0 2c7 1k",
                "1k 2c6 2d8g^0 2d9g^0 2d9g^0 2d9g^0 2dag^0 2c7 1k","1k 2c3 299 299 299 299 299 2c5 1k",
                "1k 291 299 299 299 299 299 291 1k","1k 1k 1k 1k 1k 1k 1k 1k 1k"},
            {"- - - 1 - 1 - - -","- - 0 1 - 1 0 - -","- -1 0 1 - 1 0 -1 -","- -1 0 0 - 0 0 -1 -","- -1 - - - - - -1 -","- -1 - - - - - -1 -",
                "- -1 -1 -1 -1 -1 -1 -1 -","- -2 -2 -2 -2 -2 -2 -2 -","- - - - - - - - -"}},
        {"an enclosed pool below a waterfall","cave",
            {"292 299 12f_0 12f_0 299 292","292 292 339w 339w 290 292","292 292 327w 339w 290 292","292 29b 299 299 299 2c5",
                "2c5 291 320.^2 32d.^2 32d.^2 32d.^2"},
            {"- - - - - -","- - =2 =2 - -","- - =2 =2 - -","- - - - - -","- - - - - -"}}
    }
    for _,case in ipairs(cases) do
        local name,kind,rows,solved=unpack(case)
        local q=solve(kind,rows)
        for z,text in ipairs(solved) do
            local x=0
            for want in text:gmatch("%S+") do
                local c=q:at(x,z-1)
                local foot,tall=want:match("^(%-?%d+)/?(%d*)$")
                local ground=want:match("^=(%d+)$")
                local where=string.format("%s: column %d, row %d is at %g/%g",name,x+1,z,(ground and c.plate or c.bankBase or 0)/low,
                    (c.bankRise or low)/low)
                if ground then assert(c.plate==tonumber(ground)*low,where)
                elseif foot then
                    assert(c.bankBase==tonumber(foot)*low and (c.bankRise or low)==(tonumber(tall) or 1)*low,where)
                end
                x=x+1
            end
        end
    end
    -- A patch is planned over many frames. However much rock it holds, no
    -- step works for long without a pause. Counted in thousands of
    -- instructions, so that the speed of the machine has no say.
    jit.off()
    for _,case in ipairs(cases) do
        local rows,longest,busy={},0
        for z=1,40 do
            local row={}
            for token in case[3][(z-1)%#case[3]+1]:gmatch("%S+") do row[#row+1]=token end
            local n=#row
            for x=n+1,40 do row[x]=row[x-n] end
            rows[z]=table.concat(row," ",1,40)
        end
        debug.sethook(function() if busy then busy=busy+1;longest=math.max(longest,busy) end end,"",1000)
        solve(case[2],rows,function() busy=0 end)
        debug.sethook()
        assert(longest<300,string.format("%s: a large patch works for %d thousand instructions without a pause",case[1],longest))
    end
    jit.on()
    -- Every upright face keeps the scale of its artwork, even where a slope
    -- passes below the ground beside it. The sun map covers all of them.
    for _,case in ipairs(cases) do
        local q=solve(case[2],case[3])
        for z=0,q.height-1 do for x=0,q.width-1 do
            local c=q:at(x,z)
            -- An archway adds its own model, and a shore its own water.
            if c.bankEdges and not (c.bankDoor or c.portal or c.shoreWater or c.wetCorner) then
                local m=mesh.new(tex)
                banks.draw(m,q,x,z,c)
                for i,k in ipairs(m.indices) do
                    local a,b=m.vertices[k],m.vertices[m.indices[i%3==0 and i-2 or i+1]]
                    local where=string.format("%s: column %d, row %d ",case[1],x+1,z+1)
                    if a[1]==b[1] and a[3]==b[3] then
                        local span=math.abs(a[5]-b[5])/m.sv
                        assert(span<1+1e-6 and math.abs(span-math.abs(a[2]-b[2]))<1e-6,where.."stretches its rock")
                    end
                    assert(a[2]>=q.datum-1e-6,where.."lies below the sun map")
                end
            end
        end end
    end
    -- Plain caps share one height per vertex. Beside a rim or a turn that
    -- the average misses, they stay level instead, as long as the cap to
    -- the south is the higher one and hides the step.
    for _,case in ipairs({
        {{"75 71","ba 6c"},1,0,{1,1,1.5,1}},{{"75 71","ba 6c"},1,1,{2,1.5,2,2}},
        {{"8. 71 73","71 bb 73","73 6b 8.^3"},1,0,{2,2,2,1.5}},{{"8. 71 73","71 bb 73","73 6b 8.^3"},0,1,{1,1.5,1,1}}
    }) do
        local rows,x,z,want=unpack(case)
        local got=solve("other",rows):at(x,z).capCorners
        for i,h in ipairs(want) do
            assert(got[i]==h*low,string.format("cap %d,%d of '%s' is at %g, not %g",x,z,table.concat(rows," / "),got[i]/low,h))
        end
    end
    -- The corner of a rear rim stands beside the landing. Its crest runs
    -- on level with the path instead of leaving a spur.
    do
        local q
        for _,case in ipairs(cases) do
            if case[1]=="nested tiers behind a landing" then q=solve(case[2],case[3]) end
        end
        local c=q:at(2,6)
        assert(c.mid==0x34d and q:at(1,6).plate==6*low,"moved the rear corner")
        local m=mesh.new(tex)
        banks.draw(m,q,2,6,c)
        for _,p in ipairs(m.vertices) do
            assert(p[2]<6*low+1e-6,"rear corner stands above the path beside it")
        end
        assert(q.datum==0,"dry land below the paths")
        -- The rim beside the other corner is laid flat, so that corner has
        -- nothing left to lean on either.
        c=q:at(4,6)
        assert(c.mid==0x34b and q:at(5,6).capCorners,"moved the lone corner")
        m=mesh.new(tex)
        banks.draw(m,q,4,6,c)
        for _,p in ipairs(m.vertices) do
            assert(p[2]<6*low+1e-6,"lone corner stands above the rim beside it")
        end
        -- The flanks behind the ledge are round. Their ends flatten out
        -- into it, so no cut face shows.
        for x=2,4 do
            c=q:at(x,4)
            assert(c.warp and q:at(x,5).capCorners,"moved a flank behind the ledge")
            m=mesh.new(tex)
            banks.draw(m,q,x,4,c)
            local h=modules.tiers.heights(c,low)
            for _,p in ipairs(m.vertices) do
                if p[3]==5 then assert(math.abs(p[2]-h[4]-(h[3]-h[4])*(p[1]-x))<1e-6,"flank ends above the ledge") end
            end
        end
        q=solve("cave",{"281.^1 281.^1 281.^1","281.^1 28a 291","281.^1 281.^1 281.^1"})
        m=mesh.new(tex)
        banks.draw(m,q,1,1,q:at(1,1))
        for _,p in ipairs(m.vertices) do
            assert(p[2]<low+1e-6,"lone corner stands above the path beside it")
        end
    end
    -- Tiers in front of a low landing drop below zero. The sun map has to
    -- reach down to the lowest of them.
    do
        local q=solve("summit",{"35c 335 353 385.^1 357^1 385.^1","351 353 35b 335 385.^1 385.^1","335 35b 335 35b 35c 335",
            "35b 335 353 351 351 353","335 353 35b 35c 335 35b"})
        local lowest=0
        for z=0,4 do for x=0,5 do
            local c=q:at(x,z)
            local m=mesh.new(tex)
            if c.bankEdges then banks.draw(m,q,x,z,c) end
            for _,p in ipairs(m.vertices) do lowest=math.min(lowest,p[2]) end
        end end
        assert(lowest<-2*low and math.abs(q.datum-lowest)<1e-6,"sun map stops above the lowest tier")
    end
    -- No level suits rock between two paths three courses apart. It leaves
    -- one and comes down to the other, in the plan and in the mesh.
    do
        local q=solve("other",{"8.^3 71 8.^0","8.^3 71 8.^0","8.^3 71 8.^0"})
        local c=q:at(1,1)
        for i,h in ipairs(modules.tiers.heights(c,low)) do
            assert(math.abs(h-((i==1 or i==4) and 3*low or 0))<1e-6,"slope misses the path at corner "..i)
        end
        local m=mesh.new(tex)
        banks.draw(m,q,1,1,c)
        local left,right=0,0
        for _,p in ipairs(m.vertices) do
            if p[1]==1 then left=math.max(left,p[2]) elseif p[1]==2 then right=math.max(right,p[2]) end
        end
        assert(math.abs(left-3*low)<1e-6 and right<1e-6,"mesh left its eased corners")
    end
    -- Rock is only drawn where its shared normal faces the camera. The
    -- hidden back of a rear rim must not turn the cap beside it away.
    do
        local m={vertices={}}
        for i=1,4 do m.vertices[i]={1,2,3,0,0,0,i==1 and 1 or 0,i==1 and 0 or -1,21} end
        m.vertices[5]={4,2,3,0,0,1,0,0,21}
        m.vertices[6]={4,2,3,0,0,0,1,0,21}
        banks.collectNormals(m,1)
        banks.smooth(m)
        local cap,back,a,b=m.vertices[1],m.vertices[2],m.vertices[5],m.vertices[6]
        assert(cap[7]==1 and cap[8]==0,"cap turned away from the camera")
        assert(back[8]<0,"hidden face turned to the camera")
        assert(a[6]==b[6] and a[7]==b[7] and a[7]>.5,"rounded edge lost its shared light")
    end
    -- A corner beside a lower course keeps its exposed side. One with rock
    -- of its own height there is a detail on that rock.
    local shelf=solve("other",{"bb 6b","6c bb"})
    assert(not (shelf:at(1,0).interior or shelf:at(1,1).interior),"exposed corner flattened into its cap")
    -- The rear corner of a nested tier is painted like a turn into a front.
    for _,mirror in ipairs({false,true}) do
        local q=solve("cave",{mirror and "290 29c 289" or "289 29b 292","281. 281. 281."})
        assert(q:at(1,0).bankEdges[1]=="back","nested corner faces the wrong way")
    end
end
print("Solved courses of painted rock passed")

-- Walking levels found from rims, pools, enclosed ground, waterfalls and
-- flights that face away. Each fixture is a small layout drawn as rows.
do
    local kinds={[0x91]=0x2a,[0x113]=0x13,[0x132]=0x32}
    local loadPlateau=assert(loadfile("mods/papermon/plateau.lua"))
    setfenv(loadPlateau,setmetatable({require=function() return {behaviors={test=kinds}} end},{__index=_G}))
    local planner=loadPlateau({},function(name) return modules[name] end)
    local key={F={0x281,0},R={0x299,7},S={0x91,0},P={0x12b,0x29},W={0x113,0x29},B={0x132,0},
        L={0x399,7},G={8,0},K={0x79,7},D={0x7a,7},T={0x50,7},M={0x1a0,0},w={0x290,7},e={0x292,7}}
    local function layout(rows,indoor)
        local q=grid(#rows[1],#rows)
        q.high,q.cave,q.outdoor,q.bankHeight=nil,indoor,not indoor,indoor and rise or low
        q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
        for z,line in ipairs(rows) do
            for x=1,#line do
                local c=q:at(x-1,z-1)
                c.pair,c.elev="test",3
                c.mid,c.coll=unpack(key[line:sub(x,x)])
                c.beh=kinds[c.mid] or 0
                if c.mid==0x91 then c.steps={profile={count=4,start=0,stride=4,light=2,dark=0},depth=1} end
            end
        end
        return q
    end
    local function stairEdge(_,id) if id==0x79 or id==0x299 then return true elseif id==0x7a then return -1 end end

    -- A port with two stair rows leads into a level street. That
    -- street turns west to a single flight down to a different beach.
    -- The solution must be the same from either active layout, even
    -- when the other landing is many cells outside the patch.
    do
        local function road(rows)
            local p=layout(rows)
            p.primary,p.pair,p.hostPrimary="test","test","test"
            p.def={midLayout=p}
            return p
        end
        local function at(p,x,z) return {def=p.def,ox=x,oy=z} end
        local function bank(_,id) return id==0x79 end
        local west=road({"GGG","KSK","GGG"})
        local town=road({"GGG"})
        local port=road({"GGG","KSK","KSK","GGG"})
        west.world={at(town,3,0),at(port,3,1)}
        planner.plan(west,stairEdge,nil,bank)
        local run=west:at(1,1).steps
        assert(west:at(0,0).plate==high and not west:at(0,2).plate,"lifted the beach or lost the road")
        assert(run.high==high and run.low==0 and run.rise==low/4,"stretched shore flight")
        west.steps=true
        local tread=mesh.new(tex)
        assert(steps.tile(tread,west,1,1,west:at(1,1)))
        local heights={}
        for _,p in ipairs(tread.vertices) do
            if p[7]>.99 then
                assert(p[5]/tread.sv>=1 and p[5]/tread.sv<=2,"tread sampled neighbouring stamp")
                heights[p[2]]=true
            end
        end
        for i=0,7 do
            local y=high-i*low/4
            assert(heights[y] and math.abs(steps.height(west,1,1+i/8-.78)-y)<1e-6,"missing shore tread")
        end
        banks.plan(west,land.ridge)
        for _,x in ipairs({0,2}) do
            local c=west:at(x,1)
            assert(c.bankBase==0 and c.bankRise==high,"short face beside steep flight")
        end
        town.world={at(port,0,1),at(west,-3,0)}
        planner.plan(town,stairEdge,nil,bank)
        assert(town:at(1,0).plate==high,"turn lost its level at the crossing")

        local hill=road({"GGG","KSK","GGG"})
        hill.world={at(port,0,3)}
        planner.plan(hill,stairEdge,nil,bank)
        assert(hill:at(0,0).plate==3*low and hill:at(1,2).plate==high,"road did not carry uphill")
        assert(hill:at(1,1).steps.low==high and hill:at(1,1).steps.high==3*low,"upper flight left at grade")
        -- A script can close a crossing. Recompute the local plan
        -- without retaining a lift from a previous neighbour.
        for x=0,2 do port:at(x,0).coll=7 end
        port._revision=1
        local street=road({"GGG"})
        street.world={at(port,0,1)}
        planner.plan(street,stairEdge,nil,bank)
        assert(not street:at(1,0).plate,"closed edge transmitted height")
        for x=0,2 do port:at(x,0).coll,port:at(x,0).elev=0,4 end
        port._revision=2
        planner.plan(street,stairEdge,nil,bank)
        assert(not street:at(1,0).plate,"movement layers joined")
        for x=0,2 do port:at(x,0).elev=0 end
        port._revision=3
        planner.plan(street,stairEdge,nil,bank)
        assert(street:at(1,0).plate==high,"reopened edge is stale")

        -- A single neighbour touching both ends of a flight at the
        -- same height is contradictory. Keep the local levels.
        local flight=road({"GGG","KSK","GGG"})
        flight.world={at(road({"GGG","GGG","GGG"}),3,0)}
        planner.plan(flight,stairEdge,nil,bank)
        local stairs=flight:at(1,1).steps
        assert(stairs.low==0 and stairs.high==low,"contradictory crossing raised the flight")
    end

    -- A cave floor whose back row paints the foot of the cliff above it
    -- shares a movement code with the floor up there. The rim separates
    -- them, and a stone behind the rim rests on the upper floor.
    local q=layout({"FFFFL","RSRBB","FFFFF"},true)
    planner.plan(q,stairEdge,function(_,id) return id==0x399 end)
    assert(q:at(0,0).plate==rise and not q:at(3,1).plate,"rear rim joined the floor above")
    assert(q:at(1,1).steps.low==0 and q:at(1,1).steps.high==rise,"flight beside a rear rim")
    assert(q:at(4,0).plate==rise,"stone behind a rear rim lost its floor")
    -- The last course of a ladder shelf starts behind that rim.
    q=layout({"wFFFe","RRRRR","RRRRR","BBBBB","RRSRR","FFFFF"},true)
    q.z1=0
    planner.plan(q,stairEdge)
    for x=1,3 do assert(q:at(x,0).plate==2*rise,"shelf counted the rear rim as a face") end

    -- A waterfall is the only way between two cave floors. Each row
    -- with rock on both sides climbs one course, and the upper pool
    -- takes the level of the floor around it.
    q=layout({"FFFFF","FPPPF","RRWRR","RRWRR","FPPPF","FFFFF"},true)
    planner.plan(q,stairEdge)
    assert(q:at(0,0).plate==2*rise and not q:at(0,5).plate,"waterfall did not link its floors")
    for x=1,3 do assert(q:at(x,1).plate==2*rise and not q:at(x,4).plate,"raised pool left at grade") end
    -- The sheet leaves the raised pool, or the foot of a bank, and ends on the lower pool.
    local loadWater=assert(loadfile("mods/papermon/water.lua"))
    local water=setfenv(loadWater,setmetatable({love={graphics={}}},{__index=_G}))({},function(name)
        return modules[name] or {}
    end)
    function q:behavior(x,z) local c=self:at(x,z);return c and c.beh or 0 end
    q.stand=noop
    local lip,pool=q:at(2,1),q:at(2,4)
    lip.water=true
    for _,case in ipairs({{0},{rise},{0,rise},{0,3*rise}}) do
        pool.plate=case[1]>0 and case[1] or nil
        lip.bankBase,lip.bankEdges=case[2],case[2] and {1,1,0,1}
        local sheet=mesh.new(tex)
        for z=2,3 do assert(water.tile(sheet,q,2,z,q:at(2,z))) end
        local top,bottom,foam,drops=-1,math.huge,0,0
        for _,p in ipairs(sheet.vertices) do
            if p[9]==17 then
                top,bottom=math.max(top,p[2]),math.min(bottom,p[2])
                assert(p[4]==p[3]-2 and p[5]==2,"flow restarts on a tile or a side face")
                assert(p[15]==1 and p[13]+p[14]==1,"missing feeder pool or banks")
            elseif p[9]==33 then
                foam=foam+1
                assert(p[2]>case[1] and p[2]<case[1]+.04 and p[3]<4.5,"foam detached from the lower pool")
            elseif p[9]==32 then
                drops=drops+1
                assert(p[15]==1,"fall spray is timed like a fountain")
                assert(p[13]+p[10]>2 and p[13]+p[10]<3 and p[14]+p[12]>4,"spray lands outside the channel")
            end
        end
        assert(foam==4 and drops>0,"expected one landing at the foot of the whole fall")
        assert(math.abs(top-(case[2] or 2*rise))<1e-9,"waterfall leaves its source at the wrong level")
        assert(math.abs(bottom-case[1])<1e-9,"waterfall misses the lower pool")
    end
    pool.coll,pool.beh=7,0x32
    local dry=mesh.new(tex)
    assert(water.tile(dry,q,2,3,q:at(2,3)))
    for _,p in ipairs(dry.vertices) do assert(p[9]~=32 and p[9]~=33,"spray on a dry ledge") end
    -- Add a second lane. The common edge is water on both sides.
    for z=2,3 do q:at(3,z).beh=0x13 end
    local wide=mesh.new(tex)
    for x=2,3 do assert(water.tile(wide,q,x,2,q:at(x,2))) end
    for _,p in ipairs(wide.vertices) do
        if p[9]==17 and p[1]==3 then assert(p[13]==1 and p[14]==1,"bank between waterfall lanes") end
    end

    -- Ground closed in by trees continues the level beside it. A painted
    -- rim in front, or an opening to the next map, leaves it alone, and
    -- trees behind the rim do not take the height of the ground before it.
    for _,kind in ipairs({"closed","rim","edge"}) do
        q=layout({kind=="edge" and "KKGKKK" or "KKKKKK","KTGTKK","KTTTTK",
            kind=="rim" and "GMMMGG" or "GGGGGG","KSKKKK","GGGGGG"})
        local ink={read=function() return 9 end}
        q.sources={test={[0x71]=ink,[0x7c]=ink,[0x1a0]={read=function(_,z) return z<2 and 9 or 1 end}}}
        planner.plan(q,stairEdge,nil,function(_,id) return id==0x79 end)
        assert(q:at(0,3).plate==low and not q:at(0,5).plate,"flight beside enclosed ground")
        assert(q:at(2,1).plate==(kind=="closed" and low or nil),"enclosed ground at the wrong level for "..kind)
        if kind~="edge" then assert(q:at(1,2).plate==(kind=="closed" and low or nil),"tree behind a rim lifted") end
    end

    -- Flanks with their feet at the opening hold a flight descending away
    -- from the landing in front. Its treads carry the whole painted stripe.
    -- Flanks that turn between rows give the flight no single direction.
    q=layout({"GGG","DSD","KSK","GGG"})
    planner.plan(q,stairEdge)
    assert(not (q:at(1,0).plate or q:at(1,3).plate),"flight with turning flanks measured")
    q=layout({"GGG","DSD","DSD","GGG"})
    planner.plan(q,stairEdge)
    assert(not q:at(1,0).plate and q:at(1,3).plate==2*low,"descending flight climbs the wrong way")
    q.steps=true
    for z=1,2 do
        local run=q:at(1,z).steps
        assert(run.flight and run.reversed and run.low==(z-1)*low and run.high==z*low,"descending flight rows")
        local surface,treads=mesh.new(tex),0
        assert(steps.tile(surface,q,1,z,q:at(1,z)))
        for _,p in ipairs(surface.vertices) do
            if p[7]>.99 then
                assert(p[5]*8==p[3],"half stripe on a descending tread")
                treads=treads+1
            end
        end
        assert(treads>0,"descending flight drew no treads")
    end
end
-- The terraced staircase climbs whole courses of the rock beside it, even
-- when a map holds part of the flight. Level ground beside it stays flat
-- at its shelf, and props drawn there still receive the lift.
do
    local terrace=assert(loadfile("mods/papermon/terrace.lua"))({},function(name) return modules[name] or {} end)
    local pair="general__rom_082d4b84"
    local function rock(_,x) return x==2 end
    for _,entry in ipairs({{{0x2d3,0x2d3,0x2d3,0x2d3,0x2d3,0x2d3,0x2cd},4},{{0x2d3},1}}) do
        local ids,courses=unpack(entry)
        local q=grid(3,#ids+2)
        q.high,q.outdoor,q.bankHeight,q.sources=nil,true,low,{[pair]={}}
        for _,c in pairs(q.cells) do c.pair,c.mid,c.coll=pair,8,0 end
        for z,id in ipairs(ids) do q:at(1,z).mid=id end
        terrace.plan(q)
        assert(math.abs(q.grade(0)-courses*low)<1e-9,"stair height is not a whole number of courses")
        terrace.shelve(q,rock)
        assert(q:at(0,0).plate==courses*low and not q:at(2,0).plate,"no shelf beside the stairs")
        assert(not q:at(0,#ids+1).plate,"ground below the stairs raised")
        local surface,ranges=mesh.new(tex),{}
        for z=0,#ids+1 do
            local c=q:at(0,z)
            local lift=c.plate or 0
            assert(lift%low==0,"shelf between courses")
            local first=#surface.vertices+1
            terrace.level(surface,q,c,z,function()
                assert(not q.grade and q.lift==lift,"prop lost its lift")
                surface:floor(0,z,1,1,0,0,z)
            end)
            ranges[#ranges+1]={first,#surface.vertices,lift}
        end
        terrace.finish(surface,q)
        for _,span in ipairs(ranges) do
            for i=span[1],span[2] do
                local p=surface.vertices[i]
                assert(math.abs(p[2]-span[3])<1e-9 and math.abs(p[8])<1e-9,"level ground follows the stair slope")
            end
        end
    end
end
print("Rear rims, enclosed ground, pools, waterfalls, descending flights and terraced stairs passed")

-- A cave mouth set into a raised bank keeps its whole outline,
-- throat and sill on that bank instead of sinking to the floor.
do
    local function mouth(level)
        local shape=mesh.new(tex)
        modules.archway(shape,g,0,0,0x7c,"test",rise,1/rise,1,level)
        return shape.vertices
    end
    local ground,raised=mouth(nil),mouth(low)
    assert(#ground==#raised and #ground>0)
    for i,p in ipairs(ground) do
        local q=raised[i]
        assert(q[1]==p[1] and q[3]==p[3] and math.abs(q[2]-p[2]-low)<1e-9,"cave mouth below its bank")
    end
end

-- A pine crown painted over a cliff face is still part of the bank.
-- The face continues behind the tree at the level of its neighbours.
do
    local q=grid(3,2)
    q.outdoor,q.bankHeight=true,low
    for x=0,2 do
        q:at(x,0).mid=x==1 and 0xb5 or 0x79
        q:at(x,1).mid,q:at(x,1).coll=8,0
    end
    function q:blocked(x,z) return self:at(x,z).coll==7 end
    banks.plan(q,land.ridge)
    for id=0xb4,0xb6 do
        q:at(1,0).mid=id
        assert(land.ridge(q,1,0),"pine over the face split the bank")
    end
    local pine=q:at(1,0)
    assert(pine.bankEdges and pine.joinStamp==0x79 and pine.bankBase==q:at(0,0).bankBase,"no face behind the pine")
end

-- The last diagonal of a sea bank can climb to raised ground instead
-- of rock. It still cuts into the shared terrain. Flat ground does not.
for _,d in ipairs({-1,1}) do
    for _,plate in ipairs({low,false}) do
        local q=grid(3,2)
        local c,side,other=q:at(1,0),q:at(1-d,0),q:at(1+d,0)
        c.mid,c.slant=d<0 and 0x27a or 0x27c,d
        side.mid,side.coll,side.plate=8,0,plate or nil
        other.mid,other.coll=8,0
        q.slants={{1,0,c}}
        land.connect(q)
        assert((c.joinSlope==d and c.buttress or false)==(plate~=false),"sea bank detached from raised ground")
    end
end

-- A side ledge rises half a tile in, low enough that the face never
-- shows from the south, and its face keeps the pixels it covers in the
-- stamp. Where its run meets rock it ends square, at full width and
-- down to grade, instead of tapering open.
for _,beh in ipairs({0x39,0x38}) do
    for _,rock in ipairs({true,false}) do
        local q=grid(1,3)
        local c=q:at(0,1)
        c.mid,c.beh,c.coll=beh==0x39 and 0x85 or 0x86,beh,0
        for _,z in ipairs({0,2}) do
            if not rock then q:at(0,z).mid,q:at(0,z).coll=8,0 end
        end
        local shape=mesh.new(tex)
        assert(land.raise(shape,q,0,1,c))
        local reach,crest,rim=math.huge,-math.huge,false
        for _,p in ipairs(shape.vertices) do
            if p[3]==1.5 and p[2]>0 then
                assert(p[2]==3/16 and p[1]==.5,"steep side ledge")
                rim=true
            end
            if p[9]==28 then
                assert(p[4]*8==p[1] and p[5]*8==p[3],"side ledge face stretched from the rock swatch")
                reach,crest=math.min(reach,p[3]),math.max(crest,p[3])
            end
            if rock and (p[3]==1 or p[3]==2) then assert(p[2]==0,"raised lip against rock") end
        end
        assert(rim and (reach==1 and crest==2)==rock,"side ledge tapers into rock")
    end
end

-- A south-facing ledge that runs into rock closes the gap at its end
-- with a face of its own. An open end still tapers into the grass.
for _,side in ipairs({0,1}) do
    local q=grid(3,1)
    local c=q:at(1,0)
    c.mid,c.beh,c.coll=0x87,0x3b,0
    q:at(2-2*side,0).mid,q:at(2-2*side,0).coll=8,0
    local shape=mesh.new(tex)
    assert(land.raise(shape,q,1,0,c))
    assert(seamArea(shape,1,1+side)>0 and seamArea(shape,1,2-side)==0,"open end beside rock")
end

-- A roof can be painted over the cliff behind a house. Rock rows that
-- repeat a face stamp above the eave keep the cliff down to the back
-- wall. Lower roof rows, and roofs over water, stay part of the house.
do
    local outcrops=modules.outcrops
    local function paint(f) return {read=f} end
    local function face(i,j) return (i+j)%2==0 and 2 or 3 end
    local sheet={[0x71]=paint(function() return 2 end),[0x7c]=paint(function() return 3 end),[0x79]=paint(face),
        [0x2a0]=paint(function(i,j) return j<8 and face(i,j) or 9 end),
        [0x2a1]=paint(function(i,j) return j<4 and face(i,j) or 9 end)}
    for _,case in ipairs({{0x2a0,0,false,0x79},{0x2a0,1,false},{0x2a0,0,true},{0x2a1,0,false}}) do
        local id,line,onWater,stamp=unpack(case)
        local q=grid(1,2)
        q.sources,q.building={test=sheet},{}
        local c=q:at(0,line)
        c.mid,c.pair,c.plate=id,"test",low
        q.building[q.key(0,line)]={z=0,onWater=onWater}
        outcrops.plan(q,0,line,c)
        assert(c.rockStamp==stamp and (c.eave or false)==(stamp~=nil),"cliff lost behind a roof or roof turned to rock")
        assert(stamp and c.buttress and not c.plate or not stamp and c.plate==low,"eave rock kept the roof level")
    end
    -- Ground edged along its back by two full rows of rock drops away behind.
    local function rim(f) sheet[0x2b0]=paint(f);return outcrops.rearRim(sheet,0x2b0) end
    assert(rim(function(_,j) return j<2 and 2 or 9 end),"missing rear rim")
    assert(not rim(function(i,j) return (j<1 or j==1 and i>0) and 2 or 9 end),"broken rim treated as a drop")
    assert(not rim(function(_,j) return (j<2 or j==9) and 2 or 9 end),"rock below the rim treated as a drop")
end

-- The cap of a built partition is on the walking row behind the face.
-- Recess the damaged stone, keeping every shared edge at wall height.
do
    local art=setmetatable({matchRock=function(_,t) return t.dotted end},{__index=modules.art})
    local ruins=assert(loadfile("mods/papermon/ruinwalls.lua"))({},function() return art end)
    local function course(_,j) return (j==4 or j==12) and 2 or j>12 and 3 or 1 end
    local function chip(i,j) return i<8 and j>=5 and j<=7 and 3 or course(i,j) end
    local dot={read=function() return 4 end,dotted=true}
    local sheet={[0x2a1]={read=course},[0x2b9]=dot,[0x380]={read=chip},
        [0x381]={read=function(i,j) return i==0 and j==6 and 9 or chip(i,j) end},
        [0x382]={read=function(i,j) return chip(j,i) end}}
    local q=grid(3,3)
    q.sources={test=sheet}
    local c,back=q:at(1,1),q:at(1,0)
    c.pair,c.mid,back.pair,back.mid,back.coll="test",0x2b9,"test",0x380,0x2b
    local profile={occupied=function(_,_,z) return z==1 end,height=function() return .84 end,
        materials=ruins.materials,foot=.002,lip=.005,inset=.035,radius=.078,bevel=.063,split=.205,shade=1.07}
    local part,deepest=mesh.new(tex),.84
    modules.contour.cell(part,q,1,1,profile,c)
    for _,p in ipairs(part.vertices) do
        if p[9]==0 then
            assert(p[7]>0 and p[4]*8>=1 and p[4]*8<=2 and p[5]*8>=4/16 and p[5]*8<=13/16,
                "partition cap sampled the floor")
            if p[1]==1 or p[1]==2 then assert(p[2]==.84,"chip opened a seam") end
            deepest=math.min(deepest,p[2])
        else
            assert(p[4]*8>=1 and p[5]*8>=1,"lost original dotted face")
        end
    end
    assert(deepest==.84-1/16,"lost carved chip")
    local function cap() return select(9,ruins.materials(q,c,1,1)) end
    for _,id in ipairs({0x2a1,0x381}) do
        back.mid=id
        assert(not cap(),"carved intact or partial stone")
    end
    back.mid,back.coll=0x380,0
    assert(not cap(),"carved unrelated floor")
    c.mid=0x382
    local u,v,_,_,a,b=ruins.materials(q,c,1,1)
    assert(cap() and u==1+1/16 and v==1 and a==0 and b==0,"lost return or projected its crack onto the face")
end

-- A painted rear border on a raised cave floor marks the drop behind
-- it, so the wall to the north can stand on the ground beyond. Plain
-- floor and borders at floor level are not marked.
do
    local env=setmetatable({steps={plan=noop},plateau={plan=noop,join=noop,begin=noop,finish=noop},
        rubble={loose=noop,caveSkin=noop},water={wet=noop,tile=noop},
        art=setmetatable({matchRock=function() return false end},{__index=modules.art})},{__index=modules})
    local cavern=assert(loadfile("mods/papermon/cavern.lua"))({},function(name) return env[name] end)
    local sheet={[0x291]={read=function() return 2 end},[0x281]={read=function() return 1 end},
        [0x399]={read=function(_,j) return j<2 and 3 or j<4 and 2 or 1 end}}
    assert(forms.rearRim(sheet,0x399)==2/16 and not forms.rearRim(sheet,0x281),"rear border depth")
    -- Island sheets have another cap. Asking about one does not answer for the other.
    sheet[0x351]={read=function() return 4 end}
    assert(not forms.rearRim(sheet,0x399,0x351) and forms.rearRim(sheet,0x399,0x291),"rear border measured against another cap")
    local q=grid(2,4)
    q.cave,q.bankHeight,q.sources=true,rise,{test=sheet}
    q.primary,q.sample="test",q.sampleOr
    for x=0,1 do
        for z=1,3 do
            local c=q:at(x,z)
            c.mid,c.pair,c.coll,c.extent=z==1 and 0x399 or 0x281,"test",0,{n=256}
            c.plate=(x==0 or z>1) and rise or nil
        end
    end
    cavern.draw(mesh.new(tex),q)
    assert(q:at(0,1).rearRim and not q:at(1,1).rearRim and not q:at(0,2).rearRim,"cave floor lost its rear drop")
end
print("Raised cave mouths, pine faces, side ledges, eave rock and rear rims passed")

-- A flight between two flanks whose feet face the opening descends
-- away from the landing in front. It is not a face climbing up to it.
do
    for _,pair in ipairs({{0x70,4},{0x72,2}}) do
        local id,side=unpack(pair)
        assert(banks.stairEdge("test",id,side)==-1,"descending flight read as a climb")
        assert(not banks.stairEdge("test",id,6-side),"flank read as a flight")
        assert(not banks.stairEdge("test",id+0x220,side,true),"cave flank read as a flight")
    end
    assert(banks.stairEdge("test",0x79,2)==true,"lost the climbing face")
end

-- A diagonal shore beside a raised landing rises to that landing at its
-- tip and still reaches the water along its full length.
do
    local env=setmetatable({water={tile=noop}},{__index=modules})
    local coast=assert(loadfile("mods/papermon/banks.lua"))({},function(name) return env[name] end)
    for _,dir in ipairs({-1,1}) do
        local q=grid(3,2)
        q.outdoor,q.bankHeight=true,low
        local c,side,south=q:at(1,0),q:at(1-dir,0),q:at(1,1)
        c.mid,c.slant,c.joinSlope=dir<0 and 0x27a or 0x27c,dir,dir
        side.mid,side.coll,side.plate=8,0,high
        south.mid=dir<0 and 0x73 or 0x75
        coast.plan(q,land.ridge)
        local piece=mesh.new(tex)
        assert(coast.diagonal(piece,q,1,0,c),"no shore beside a landing")
        local tip,skirt=false,false
        for _,p in ipairs(piece.vertices) do
            assert(p[2]<=high,"shore above the landing")
            if p[3]==0 and p[1]==(dir<0 and 2 or 1) and p[2]==high then tip=true end
            if p[2]==0 then skirt=true end
        end
        assert(tip and skirt,"shore tip detached from the landing")
    end
end

-- The crown of a tall ridge is lit as a cap. The face gradient would
-- brighten its sloping ring against the level rock beside it.
do
    local q=grid(2,2)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299},rise
    for _,c in pairs(q.cells) do c.crag,c.mid,c.pair=true,0x291,sand end
    banks.plan(q)
    for _,c in pairs(q.cells) do c.ridgeCap=true end
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,0,0,q:at(0,0)))
    local sloped=false
    for _,p in ipairs(piece.vertices) do
        assert(p[9]==0 and p[10]==1,"ridge crown lit as a face")
        if p[7]<.9999 then sloped=true end
    end
    assert(sloped,"flat ridge crown")
end
-- Level rock can carry a crown on past the edge of the map. The crown still
-- meets it at the measured height, but no slope is lit along that edge. Rock
-- out there at another height, or on a slope, ends the crown as before.
do
    local function rim(out)
        local q=grid(4,3)
        q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299},rise
        for _,c in pairs(q.cells) do c.crag,c.mid,c.pair=true,0x291,sand end
        banks.plan(q)
        for _,c in pairs(q.cells) do c.ridgeCap=true end
        local top=q:at(2,1).bankBase+rise
        for z=0,2 do
            local c=q:at(3,z)
            -- Padding inside the layout belongs to the void as well.
            c.ridgeCap,c.outer,c.capCorners=nil,true,{}
            for i=1,4 do c.capCorners[i]=top+out[i] end
        end
        local piece=mesh.new(tex)
        assert(banks.draw(piece,q,2,1,q:at(2,1)))
        local lit,shared=0,0
        for _,p in ipairs(piece.vertices) do
            if p[1]==3 then
                shared=shared+1
                assert(math.abs(p[2]-top)<1e-6,"crown tore off the edge of the map")
                if p[6]>.01 then lit=lit+1 end
            elseif p[1]==2 or p[1]==2.5 then assert(p[2]>top+.1,"crown sank inside the map") end
        end
        assert(shared>0,"crown without a rim")
        return lit
    end
    assert(rim({0,0,0,0})==0,"slope lit along the edge of the map")
    for _,out in ipairs({{rise,rise,rise,rise},{0,-rise,-rise,0},{-rise,-rise,-rise,-rise}}) do
        assert(rim(out)>0,"crown lit level above lower rock")
    end
end

-- The bank of a lake between maps is part of the void, even where its stamps
-- are slopes. Two courses beside each other stood on the same foot, unless a
-- patch also held their far corner. One course now meets the edge of the map.
do
    local q=grid(6,5)
    q.outdoor,q.bankHeight,q.sampleOr=true,low,field.sampleOr
    for z=0,4 do for x=0,5 do
        local c=q:at(x,z)
        c.mid=x==0 and 0x1d9 or (x==1 or x==2 and z<4) and 0x73 or 0x71
        if x==0 then c.beh,c.coll=0x15,0x29 end
        if z<4 then c.void,c.edgeX,c.edgeZ=true,x,4 end
    end end
    banks.plan(q,land.ridge)
    for z=0,3 do for x=1,5 do
        local c=q:at(x,z)
        assert(c.outer,"bank planned apart from the void")
        local h=modules.tiers.heights(c,c.bankRise or low)
        local west=x==1 and 0 or low
        assert(h[1]==west and h[4]==west and h[2]==low and h[3]==low,"groove beside the bank at "..x..","..z)
    end end
end

-- Level strips along the crest of an outdoor front share the light of
-- the cap behind it, and an interpolated cap keeps its own painted tile.
do
    local q=grid(1,2)
    q.outdoor,q.bankHeight,q.sampleOr=true,low,field.sampleOr
    q:at(0,1).mid=0x79
    banks.plan(q,land.ridge)
    local c=q:at(0,1)
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,0,1,c))
    local crest=false
    for _,p in ipairs(piece.vertices) do
        if p[7]==1 and p[2]==c.bankBase+low then
            assert(p[10]==1,"crest strip brighter than the cap")
            crest=true
        end
    end
    assert(crest,"missing crest strip")
    local cap=q:at(0,0)
    cap.capCorners,cap.interior={low,low,low,low},true
    piece=mesh.new(tex)
    assert(banks.draw(piece,q,0,0,cap))
    for _,p in ipairs(piece.vertices) do assert(p[4]*8==p[1] and p[5]*8==p[3],"cap lost its painted tile") end
end

-- A cave return beside a straight rim rises at the back edge, where
-- the rim paints its outline, instead of three pixels inside it.
for _,mirror in ipairs({false,true}) do
    local q=grid(2,1)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299},rise
    local x=mirror and 0 or 1
    local c,rim=q:at(x,0),q:at(1-x,0)
    c.mid,c.crag,c.pair=mirror and 0x2a3 or 0x2a4,true,sand
    rim.mid,rim.crag,rim.pair=0x289,true,sand
    banks.plan(q)
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,x,0,c))
    checkRearFace(piece,0,c.bankBase+rise)
    local crest=0
    for _,p in ipairs(piece.vertices) do
        if p[2]==c.bankBase+rise then
            assert(p[3]==0 or p[3]==1,"return crest set back from the painted rim")
            crest=crest+1
        end
    end
    assert(crest>0,"missing return crest")
end

-- A rear shoulder stands on the ground its stamp paints around it, so
-- a sandy apron is lit as ground. A nested corner inside a cap that is
-- already as high stays level with that cap.
for _,mirror in ipairs({false,true}) do
    local q=grid(3,2)
    q.outdoor,q.bankHeight=true,low
    for _,c in pairs(q.cells) do c.mid,c.coll=8,0 end
    local c=q:at(1,1)
    c.mid,c.coll=mirror and 0x82 or 0x80,7
    banks.plan(q,land.ridge)
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,1,1,c))
    local apron=false
    for _,p in ipairs(piece.vertices) do
        if p[2]==0 and p[7]>.999 then
            assert(p[9]==5,"sandy apron lit as rock")
            apron=true
        end
    end
    assert(apron,"missing apron")
    q=grid(2,2)
    q.outdoor,q.bankHeight=true,low
    local x=mirror and 0 or 1
    c=q:at(x,1)
    c.mid=mirror and 0x6a or 0x68
    banks.plan(q,land.ridge)
    for _,n in pairs(q.cells) do n.bankBase=low end
    piece=mesh.new(tex)
    assert(banks.draw(piece,q,x,1,c))
    for _,p in ipairs(piece.vertices) do
        if p[7]>.999 then assert(p[2]==high,"nested corner sunk into the cap around it") end
    end
end

-- A raised grove can reach the sea around a bend. Its front and
-- flank have the same crest, even where the shore turns from dry
-- sand to ocean and the cells under the trees are impassable.
do
    local q=grid(5,5)
    q.outdoor,q.climb,q.bankHeight=true,true,low
    for z=0,4 do for x=0,4 do
        local c=q:at(x,z)
        if x>1 and z<3 then
            c.mid,c.climb,c.plate=8,true,high
        elseif x==1 and z<=3 then
            c.mid=z==3 and 0x78 or 0x70
        elseif x>1 and z==3 then
            c.mid=0x79
        elseif z==4 or x==0 and z<2 then
            c.mid,c.coll,c.beh,c.water=0x12b,0x29,0x15,true
        else
            c.mid,c.coll=8,0
        end
    end end
    banks.plan(q,land.ridge)
    for _,c in pairs(q.cells) do
        if c.bankEdges then
            assert(c.bankBase==0 and c.bankRise==high,"short cliff between grove and beach")
        end
    end
end

-- The shoulder above a channel can be several tiles above the water.
-- Keep the rock at one texel per native pixel all the way to the waves.
for _,mirror in ipairs({false,true}) do
    local q=grid(1,1)
    q.outdoor,q.bankHeight=true,low
    local c=q:at(0,0)
    c.mid,c.bankFace,c.bankBase=mirror and 0x27c or 0x27a,0x7c,5*low
    c.rockStamp=c.mid
    c.bankEdges=mirror and {"back",0,"east",1} or {"back",1,"west",0}
    local tile=modules.water.tile
    modules.water.tile=noop
    local m=mesh.new(tex)
    assert(banks.draw(m,q,0,0,c))
    modules.water.tile=tile
    local bottom,top=c.bankBase,0
    for i,k in ipairs(m.indices) do
        local a,b=m.vertices[k],m.vertices[m.indices[i%3==0 and i-2 or i+1]]
        if a[1]==b[1] and a[3]==b[3] then
            local height=math.abs(a[2]-b[2])
            assert(height<=1 and math.abs(math.abs(a[5]-b[5])/m.sv-height)<1e-6,"stretched rock below the shoulder")
            bottom,top=math.min(bottom,a[2],b[2]),math.max(top,a[2],b[2])
        end
    end
    assert(bottom==0 and top>=c.bankBase,"shoulder does not reach the water")
end

-- A two-by-two boulder sits on the beach behind a raised path. Only
-- the path supplies the narrow band of rock along its rear edge.
do
    local q=grid(4,6)
    q.outdoor,q.bankHeight=true,low
    q.source,q.midAt,q.collAt,q.elevAt=cave.source,cave.midAt,cave.collAt,cave.elevAt
    q.sources={test={[0x71]={read=function() return 2 end},
        [0x207]={read=function(_,j) return j<2 and 2 or 9 end}}}
    for z=0,5 do for x=0,3 do
        local c=q:at(x,z)
        c.pair,c.mid,c.coll,c.elev="test",8,0,3
        if z>0 and z<3 and x>0 and x<3 then
            c.mid,c.coll=0x98+(z-1)*16+(x-1)*2,7
        elseif z==3 then c.mid,c.elev=0x207,4
        elseif z==4 then
            if x==1 then c.mid,c.steps=0x91,{profile={count=4},depth=1}
            else c.mid,c.coll=0x79,7 end
        end
    end end
    plateau.plan(q,banks.stairEdge,nil,function(_,id) return id~=8 end)
    assert(q:at(1,3).plate==low and q:at(1,3).rearRim,"lost the raised rear rim")
    banks.plan(q,land.ridge)
    for z=1,2 do for x=1,2 do
        local c=q:at(x,z)
        assert(c.bankBase==0 and (c.bankRise or low)==low,"rear rim split the beach rock")
    end end
end

-- Inspect both orientations. A double turn over an unbroken landing
-- has no peak. A shoulder between paths one level apart keeps its
-- exposed slope even when the next bank rises two more courses.
for _,mirror in ipairs({false,true}) do
    local function build(rows)
        local w=#rows[1]
        local q=grid(w,#rows)
        q.outdoor,q.climb,q.bankHeight=true,true,low
        for z,row in ipairs(rows) do for x,id in ipairs(row) do
            local c=q:at(mirror and w-x or x-1,z-1)
            if id<=4 then
                c.mid,c.coll,c.climb,c.plate=8,0,true,id*low
            else
                local reverse={[0x68]=0x6a,[0x6a]=0x68,[0x6b]=0x6d,[0x6d]=0x6b,[0x72]=0x70,[0xbb]=0xba}
                c.mid=mirror and reverse[id] or id
                c.upperRock=id==0x6d or nil
            end
        end end
        banks.plan(q,land.ridge)
        return q,q:at(mirror and w-2 or 1,1)
    end
    local q,c=build({{0x69,0x69,0x69,0x69},{0x71,0x6b,4,4},{4,4,4,4},{4,4,4,4}})
    local m=mesh.new(tex)
    assert(banks.draw(m,q,mirror and 2 or 1,1,c))
    for _,p in ipairs(m.vertices) do
        if p[7]>.99 then assert(p[2]==4*low,"peak on a level return") end
    end
    q,c=build({{1,1,1,1},{1,0x68,2,2},{0x69,0xbb,0x69,0x69},{4,4,4,4}})
    assert(c.bankBase==low and (c.bankRise or low)==low,"shoulder borrowed a taller course")
    local front=q:at(mirror and 2 or 1,2)
    assert(front.bankBase+(front.bankRise or low)==4*low,"lowered the separate bank")

    q=build({{1,1,1,1,1},{1,0x68,2,2,2},{0x69,0xbb,0x69,0x6a,2},{4,4,0x6d,0x72,2}})
    -- The exposed lower corner and the high rim above it share both
    -- their joins. Neither can appear in front of feet on the trail.
    local surface=assert(loadfile("tests/terrain_mesh.lua"))(function(name) return modules[name] end)
    local function drawn(x,z)
        local tile=mirror and 4-x or x
        local piece=mesh.new(tex)
        assert(banks.draw(piece,q,tile,z,q:at(tile,z)))
        local tops=surface.index(piece,5,4)[z*5+tile]
        return function(i,j)
            local u=tile+(mirror and 16-i or i)/16
            return assert(surface.closest(tops,u,z+j/16,0),"missing reverse slope")
        end
    end
    local point,grass,inside,rim,edge,side=drawn(1,1),drawn(0,2),drawn(1,2),drawn(2,2),drawn(3,2),drawn(2,3)
    assert(point(8,3)==low and point(8,13)>low and point(16,0)==high,"lost diagonal spur")
    for j=0,16 do
        assert(math.abs(grass(16,j)-inside(0,j))<1e-6 and math.abs(inside(16,j)-rim(0,j))<1e-6,
            "step under trail corner")
        assert(math.abs(rim(16,j)-edge(0,j))<1e-6 and math.abs(rim(j,16)-side(j,0))<1e-6,
            "split between two courses")
        local depth=(.22+j/16)*mesh.outdoorDepth
        assert((rim(8,j)-high)*mesh.indoorRise<depth and (grass(8,j)-low)*mesh.indoorRise<depth,
            "rear bank masks adjacent trail")
    end
    assert(grass(8,16)==4*low and rim(0,16)==4*low and rim(16,16)==3*low,"cut into the landing")
end

-- The exposed end of a flank continues the flank's painted side, above
-- a lower course, below a taller run of the same flank or beside a landing.
-- The end of a turn beside a landing keeps the front of the turn.
for _,east in ipairs({false,true}) do
    local art=east and 3 or 2
    local function ends(piece,want)
        local n=0
        local v,k=piece.vertices,piece.indices
        for i=1,#k,3 do
            local a,b,d=v[k[i]],v[k[i+1]],v[k[i+2]]
            if a[3]==1 and b[3]==1 and d[3]==1 then
                local message=want and "turn end painted as a flank" or "exposed flank end painted as a front"
                for _,p in ipairs({a,b,d}) do assert(p[4]*8-p[1]==(want or art),message) end
                n=n+1
            end
        end
        return n
    end
    local function column(id)
        local q=grid(1,2)
        q.outdoor,q.bankHeight,q.sampleOr=true,low,field.sampleOr
        q:at(0,0).mid=id
        return q,q:at(0,0),q:at(0,1)
    end
    local q,c,below=column(east and 0x72 or 0x70)
    banks.plan(q,land.ridge)
    c.bankBase,c.bankEnd,below.bankBase=high,nil,0
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,0,0,c) and ends(piece)>0,"open flank end above the lower course")
    q,c,below=column(east and 0x75 or 0x73)
    below.mid=c.mid
    banks.plan(q,land.ridge)
    c.bankRise=high
    piece=mesh.new(tex)
    piece.bankRuns={}
    for z=0,1 do banks.draw(piece,q,0,z,q:at(0,z)) end
    assert(ends(piece)>0,"open step along the flank")
    for _,id in ipairs({east and 0x72 or 0x70,east and 0x7a or 0x78}) do
        q,c,below=column(id)
        below.mid,below.coll,below.plate=8,0,low
        plateau.join(q,land.ridge)
        banks.plan(q,land.ridge)
        c.bankBase,c.bankEnd=0,nil
        piece=mesh.new(tex)
        assert(banks.draw(piece,q,0,0,c) and ends(piece,id>=0x78 and 4 or nil)>0,"open end below the landing")
    end
end

-- Outdoor toes paint turf where they meet open ground. Two toes facing
-- each other across the same strip keep it, and a front keeps its
-- painted outline along the foot.
do
    local function flat(piece,f)
        local v,k=piece.vertices,piece.indices
        for i=1,#k,3 do
            local a,b,d=v[k[i]],v[k[i+1]],v[k[i+2]]
            if a[2]==0 and b[2]==0 and d[2]==0 then f(a,b,d) end
        end
    end
    local function valleyGrid(w,h)
        local q=grid(w,h)
        q.outdoor,q.bankHeight=true,low
        for _,c in pairs(q.cells) do c.pair=valley end
        return q
    end
    local q=valleyGrid(2,1)
    q:at(0,0).mid,q:at(1,0).mid=0x72,0x70
    banks.plan(q,land.ridge)
    for x=0,1 do
        local piece,turf=mesh.new(tex),false
        assert(banks.draw(piece,q,x,0,q:at(x,0)))
        flat(piece,function(a) turf=turf or a[9]==5 and a[4]*8-a[1]+x==7 end)
        assert(turf,"lost the turf between two toes")
    end
    q=valleyGrid(1,3)
    q:at(0,1).mid=0x79
    q:at(0,2).mid,q:at(0,2).coll=8,0
    banks.plan(q,land.ridge)
    local piece,outline=mesh.new(tex),false
    assert(banks.draw(piece,q,0,1,q:at(0,1)))
    flat(piece,function(a,b,d)
        if a[3]+b[3]+d[3]>5.9 then
            assert(a[9]==21 and a[4]*8==a[1] and a[5]*8==a[3],"turf painted over the outline at the foot")
            outline=true
        end
    end)
    assert(outline,"missing foot of the front")
end

-- Unbroken caps can share a vertex and still sit on different supports.
-- They are lit as level rock. Beside a rim the average misses, each keeps
-- its own crest, but only while the cap to the south hides the step.
do
    local q=grid(2,1)
    q.outdoor,q.bankHeight=true,low
    banks.plan(q,land.ridge)
    local c=q:at(0,0)
    c.capCorners={low,high,high,low}
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,0,0,c))
    for _,p in ipairs(piece.vertices) do
        if p[9]==0 then assert(p[6]==0 and p[7]==1 and p[8]==0,"a joined cap lit as a slope") end
    end
end

-- A rear corner of one course can stand on the cap of the course below.
-- The apron around its foot is that cap and takes the same light.
for _,mirror in ipairs({false,true}) do
    local q=grid(3,2)
    q.high,q.cave,q.geology,q.bankHeight=nil,true,{wall=0x299,top=0x291},rise
    for _,c in pairs(q.cells) do c.crag,c.mid,c.pair=true,0x291,sand end
    local c=q:at(1,1)
    c.mid=mirror and 0x28a or 0x288
    banks.plan(q)
    for _,n in pairs(q.cells) do n.bankBase=0 end
    c.bankBase,c.raisedToes=rise,nil
    q:at(mirror and 0 or 2,1).bankBase=rise
    local piece=mesh.new(tex)
    assert(banks.draw(piece,q,1,1,c))
    banks.smooth(piece,q)
    local apron=0
    for i=1,#piece.indices,3 do
        local a,b,d=piece.vertices[piece.indices[i]],piece.vertices[piece.indices[i+1]],piece.vertices[piece.indices[i+2]]
        if a[2]==rise and b[2]==rise and d[2]==rise then
            for _,v in ipairs({a,b,d}) do assert(v[9]==0 and v[10]==1 and v[7]==1,"apron brighter than the cap around it") end
            apron=apron+1
        end
    end
    assert(apron>0,"missing apron")
end

-- A second layout can swap in copies of the same stamps under other
-- numbers. A dry channel also keeps the behaviour of a puddle.
do
    local FLOOR,ROCK,FACE,WET={190,200,230},{90,100,180},{60,70,120},{40,90,200}
    local function half(x) return x<8 and FLOOR or ROCK end
    local function wall(x) return x>=14 and WET or FACE end
    local function pool(_,y) return y<8 and WET or FLOOR end
    local paint={[0x281]=function() return FLOOR end,[0x291]=function() return ROCK end,[0x299]=function() return FACE end,
        [0x288]=half,[0x2ee]=wall,[0x2ef]=function(x) return x<2 and WET or FACE end,[0x2f6]=pool,[0x2f7]=pool}
    for copy,id in pairs({[0x336]=0x288,[0x32e]=0x2ee,[0x32f]=0x2ef,[0x330]=0x2f6,[0x331]=0x2f7,[0x32d]=0x281}) do paint[copy]=paint[id] end
    paint[0x1a0]=function() return WET end
    paint[0x2f2]=function() end
    local sheet={cols=1024,imageData={getPixel=function(_,x,y)
        local ink=paint[math.floor(x/16)](x%16,y)
        if not ink then return 0,0,0,0 end
        return ink[1]/255,ink[2]/255,ink[3]/255,1
    end}}
    local loadArt=assert(loadfile("mods/papermon/art.lua"))
    local slots={slotFor=function(_,id) return paint[id] and id end}
    setfenv(loadArt,setmetatable({require=function() return slots end},{__index=_G}))
    local env=setmetatable({art=loadArt(),steps={plan=noop},plateau={plan=noop,join=noop},
        rubble={loose=noop,caveSkin=noop}},{__index=modules})
    local function import(name) return env[name] or {} end
    env.water=setfenv(assert(loadfile("mods/papermon/water.lua")),setmetatable({love={graphics={}}},{__index=_G}))({},import)
    for _,name in ipairs({"banks","caveforms","cavern"}) do
        env[name]=assert(loadfile("mods/papermon/"..name..".lua"))({},import)
    end
    local function copied(rows)
        local q=grid(#rows[1],#rows)
        q.primary,q.cave,q.high,q.bankHeight="test",true,false,rise
        q.sources={test=sheet}
        q.sample=q.sampleOr
        function q:behavior(x,z) local c=self:at(x,z);return c and c.beh or 0 end
        function q.pixel(_,_,id,x,y) return env.art.pixel(sheet,env.art.tile(sheet,id),x,y) end
        for z,ids in ipairs(rows) do for x,id in ipairs(ids) do
            local c=q:at(x-1,z-1)
            c.mid,c.pair,c.extent=id,"test",{n=256}
            c.coll=(id==0x281 or id==0x32d) and 0 or 7
        end end
        return q
    end
    local q=copied({{0x281,0x281,0x281},{0x281,0x336,0x291},{0x281,0x336,0x291}})
    env.cavern.draw(mesh.new(tex),q)
    assert(q:at(1,1).crag and q:at(1,1).bankEdges[1]=="back" and q:at(1,1).bankEdges[3]=="west","lost a copied rear corner")
    q=copied({{0x32e,0x32f},{0x330,0x331}})
    env.caveforms.plan(q,0,0,q:at(0,0))
    assert(q:at(0,0).outlet and q:at(1,0).springWall and q:at(0,1).form=="spring","lost a copied waterfall")
    q=copied({{0x32d,0x1a0}})
    for _,c in pairs(q.cells) do c.beh,c.coll=0x16,0 end
    env.cavern.draw(mesh.new(tex),q)
    assert(not q:at(0,0).water and q:at(1,0).water,"a dry channel drawn as water")
    -- Chambers cut straight into the native matte sit in solid darkness.
    -- It rises behind and beside them and stays level in front. Matte
    -- that only meets painted rock keeps the open backdrop.
    local MATTE=0x2f2
    local function dark(rows)
        q=copied(rows)
        q.layout={width=#rows[1],height=#rows,midAt=function(_,x,z) return rows[z+1][x+1] end,
            collAt=function(_,x,z) return q:at(x,z).coll end}
        for _,c in pairs(q.cells) do if c.mid==MATTE then c.extent=env.art.extent(sheet,MATTE) end end
        local m,found=mesh.new(tex),{}
        function m.box(_,lo,hi,rgb) if rgb==0 then found[q.key(lo[1],lo[3])]=hi[2] end end
        local solid=m.solid
        function m.solid(self,a,b,c,d,rgb,...)
            if rgb==0 and a[2]==0 and c[2]==0 then found[q.key(a[1],a[3])]=0 end
            return solid(self,a,b,c,d,rgb,...)
        end
        env.cavern.draw(m,q)
        return found
    end
    local found=dark({{MATTE,MATTE,MATTE},{0x291,0x291,MATTE},{0x281,0x281,MATTE},{MATTE,MATTE,MATTE}})
    assert(found[q.key(0,0)]==q.fillHeight and found[q.key(2,2)]==q.fillHeight and q.fillHeight>0,"chamber floated in the matte")
    assert(found[q.key(0,3)]==0 and found[q.key(1,3)]==0,"darkness hid the front of a chamber")
    found=dark({{MATTE,MATTE,MATTE},{0x291,0x291,0x291},{0x291,0x281,0x291},{0x291,0x291,0x291}})
    assert(not next(found),"matte beyond painted rock filled in")
    -- A narrow painted strip identifies a vertical wall. Its top stays
    -- level through both mirrored turns and above the lower floor.
    local TRIM={150,60,80}
    paint[0x2e6]=function(x) return x<4 and TRIM or ROCK end
    paint[0x2e7]=function(x) return x>=12 and TRIM or ROCK end
    paint[0x2f0]=function(x,y) return (x<6 or y==15) and TRIM or ROCK end
    paint[0x2f1]=function(x) return x>=10 and TRIM or ROCK end
    paint[0x29b],paint[0x29c]=half,function(x) return x>=8 and FLOOR or ROCK end
    q=copied({{0x291,0x291,0x291,0x291},{0x299,0x2e6,0x2e7,0x299},{0x299,0x2f0,0x2f1,0x299},
        {0x29b,0x2e6,0x2e7,0x29c},{0x281,0x2f0,0x2f1,0x281}})
    q.climb,q.geology=true,{wall=0x299,top=0x291}
    for _,c in pairs(q.cells) do
        if c.coll==0 then c.climb=true else c.crag=true end
    end
    env.banks.plan(q)
    for z=3,4 do for x=1,2 do
        local c=q:at(x,z)
        if z==3 then assert(c.flankFace==q:at(x==1 and 0 or 3,z),"divider lost the inside corner") end
        assert(c.wallTop==rise+2/mesh.caveRise+2/16,"divider must stand two projected tiles above the higher landing")
        local m=mesh.new(tex)
        env.banks.draw(m,q,x,z,c)
        local open,top,foot=x==1 and 1 or 3,-1,math.huge
        for _,p in ipairs(m.vertices) do top,foot=math.max(top,p[2]),math.min(foot,p[2]) end
        assert(foot<top,"divider lost its flank")
        for _,p in ipairs(m.vertices) do
            if p[7]>0 then
                assert(p[2]==c.wallTop or p[2]==c.wallTop-2/16,"divider shoulder exceeded the painted rim")
                if p[1]==2 and p[3]<5 then assert(p[2]==c.wallTop,"groove along a shared divider edge") end
                if p[1]==open then assert(p[2]<c.wallTop,"square edge on the exposed flank") end
                assert(p[4]==p[1]*m.su and p[5]==p[3]*m.sv,"divider lost its original rim and corner texture")
            elseif math.abs(p[6])>.01 then assert(p[1]==open,"divider side slopes across the floor") end
        end
    end end
    for x=1,2 do
        local c=q:at(x,2)
        assert(c.flankFace and c.wallTop==rise+2/mesh.caveRise+2/16,"divider stopped at the wall face")
    end
    -- Both painted rows are blocked. The upright front must reach
    -- their far edge without a strip of apparent floor in front.
    local wall=mesh.new(tex)
    wall.bankRuns={}
    for z=0,2 do env.banks.draw(wall,q,0,z,q:at(0,z)) end
    local bands,relief={},false
    for _,p in ipairs(wall.vertices) do
        if p[8]>.8 and p[9]==21 then
            assert(p[3]>=3 and p[3]<=3+1/16,"rock stopped short of the blocked edge")
            if p[3]==3 then bands[p[2]]=true else relief=true end
        end
        if p[7]>.99 and p[3]>1 then assert(p[2]>rise,"blocked wall tile looked walkable") end
        if p[7]>.8 and p[3]>2 then
            assert(p[5]==(p[3]-2)*wall.sv,"front lip stretched across the wall top")
        end
    end
    local lip=rise+2/mesh.caveRise
    assert(relief and bands[rise] and bands[(rise+lip)/2] and bands[lip],"missing fitted rock courses under the lip")
    -- A raised landing interrupts the lower rock row. Its mirrored
    -- flanks must reach the wall without an extra square of level floor.
    paint[0x290],paint[0x292]=half,paint[0x29c]
    q=copied({{0x291,0x291,0x291,0x291,0x291,0x291},
        {0x299,0x299,0x299,0x299,0x299,0x2e7},
        {0x299,0x29c,0x281,0x29b,0x299,0x2e7},
        {0x281,0x290,0x281,0x292,0x281,0x2e7}})
    q.climb,q.geology=true,{wall=0x299,top=0x291,floor=0x281}
    for _,c in pairs(q.cells) do
        if c.coll==0 then c.climb=true else c.crag=true end
    end
    q:at(2,2).plate,q:at(2,3).plate=rise,rise
    env.banks.plan(q)
    -- The joint is the back edge of the landing. An extra strip of the
    -- lower row above it makes the stair platform look recessed.
    for x=0,4 do
        local part=mesh.new(tex)
        part.bankRuns={}
        local c=q:at(x,1)
        env.banks.draw(part,q,x,1,c)
        local foot,lip=math.huge,-math.huge
        for _,p in ipairs(part.vertices) do
            if p[8]>.8 and p[9]==21 then
                assert(p[3]>=2 and p[3]<=2+1/16,"upper row stepped forward beside the landing")
                foot,lip=math.min(foot,p[2]),math.max(lip,p[2])
                assert(p[5]>=part.sv and p[5]<=2*part.sv,"second rock stamp above the landing")
            end
        end
        assert(foot==rise and lip==c.wallTop-modules.ridgewall.drop,"upper row missed the landing")
        local below=q:at(x,2)
        if x==0 or x==4 then
            assert(below.wallApron==foot,"lower row missed the landing joint")
        elseif x~=2 then
            assert(below.bankEdges[1]==1 and not below.wallTop,"wall covered an inside corner")
        end
    end
    -- A ridge can paint a rock edge against plain cap. That cap is a
    -- lower shelf at the foot of the front beside it, not more of the
    -- ridge top, and the painted edge folds down onto it.
    q=copied({{0x291,0x291,0x291,0x291},{0x299,0x299,0x2e6,0x291},{0x299,0x299,0x2e6,0x291},
        {0x291,0x291,0x2e6,0x291},{0x291,0x291,0x299,0x299},{0x299,0x299,0x299,0x299},{0x281,0x281,0x281,0x281}})
    q.climb,q.geology=true,{wall=0x299,top=0x291}
    for _,c in pairs(q.cells) do
        if c.coll==0 then c.climb=true else c.crag=true end
    end
    env.banks.plan(q)
    local function top(c) return c.bankBase+(c.bankRise or rise) end
    local ridge,shelf,edge=q:at(0,0),q:at(1,3),q:at(2,3)
    for x=0,1 do
        assert(top(q:at(x,1))==top(ridge),"front stands above its own ridge top")
        assert(q:at(x,2).bankBase==top(q:at(x,3)),"front left its shelf")
    end
    assert(top(shelf)<top(ridge) and not shelf.ridgeCap,"shelf drawn as part of the ridge top")
    assert(edge.ridgeSide and edge.bankBase==top(shelf) and top(edge)==top(ridge),"painted edge did not fold onto the shelf")
end
print("Rock face materials, flights and shore tips passed")
