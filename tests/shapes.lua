-- Offline regression for the public geometry API and Papermon's real CPU mesh.
local modules={}
local module=assert(loadfile("tools/papermon_modules.lua"))(modules)
local Parts,Mesh,G=module("parts"),module("mesh"),module("geometry")
local texture={getDimensions=function() return 256,128 end}
local function near(a,b) return math.abs(a-b)<1e-6 end
local function finite(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function reject(fn)
    local ok=pcall(fn)
    assert(not ok,"invalid shape accepted")
end

-- Weld only for edge tests, keeping UV islands distinct in the actual mesh.
local function closed(label,s,expected)
    local edges,points,ids,seen={},{},{},{}
    for i,p in ipairs(s.vertices) do
        for j=1,5 do assert(finite(p[j]),label.." nonfinite vertex") end
        for j=4,5 do assert(p[j]>=-1e-6 and p[j]<=1.000001,label.." UV outside island") end
        local function quant(a) return math.floor(a*1e6+.5)+0 end
        local key=quant(p[1])..","..quant(p[2])..","..quant(p[3])
        points[key]=points[key] or i
        ids[i]=points[key]
    end
    local function edge(i,j)
        seen[i]=true
        local a,b=ids[i],ids[j]
        assert(a~=b,label.." collapsed edge")
        local key=math.min(a,b).."/"..math.max(a,b)
        local e=edges[key] or {0,0}
        e[1],e[2]=e[1]+1,e[2]+(a<b and 1 or -1)
        edges[key]=e
    end
    local volume,t=0,s.indices
    assert(#t>0 and #t==3*#s.groups,label.." missing groups")
    for i=1,#t,3 do
        local a,b,c=t[i],t[i+1],t[i+2]
        edge(a,b); edge(b,c); edge(c,a)
        local p,q,r=s.vertices[a],s.vertices[b],s.vertices[c]
        local x,y,z=q[1]-p[1],q[2]-p[2],q[3]-p[3]
        local u,v,w=r[1]-p[1],r[2]-p[2],r[3]-p[3]
        local nx,ny,nz=y*w-z*v,z*u-x*w,x*v-y*u
        assert(nx*nx+ny*ny+nz*nz>1e-12,label.." zero area")
        assert(math.abs((q[4]-p[4])*(r[5]-p[5])-(q[5]-p[5])*(r[4]-p[4]))>1e-12,label.." collapsed UVs")
        volume=volume+(nx*p[1]+ny*p[2]+nz*p[3])/6
    end
    for i=1,#ids do assert(seen[i],label.." unused vertex") end
    for key,e in pairs(edges) do assert(e[1]==2 and e[2]==0,label.." edge "..key) end
    assert(volume>0 and (not expected or near(volume,expected)),label.." volume "..volume)
    local m=Mesh.new(texture)
    local p=Parts.at(m,{},2,3)
    assert(p:shape(s,0x405060)==#t/3,label.." triangles dropped at field scale")
    for _,v in ipairs(m.vertices) do
        assert(#v==16 and v[9]==-2 and near(v[6]^2+v[7]^2+v[8]^2,1),label.." surface")
    end
end

closed("chamfer",G.panel(12,10,3,2,0,3))
closed("rolled rim",G.panel(14,12,4,2,1,6))
closed("roof",G.roof(16,6,8,2),16*(2+6/2)*8)
closed("extrusion",G.extrude({{0,0},{6,0},{2,4}},3),36)
closed("overlapping through cut and recess",G.cutBox(16,12,4,{{2,2,4,6},{4,4,6,6,2}}),616)
closed("edge cut",G.cutBox(10,8,4,{{0,0,3,6}}),248)
closed("arch",G.arch(6,2,9,3,12))
closed("arch without legs",G.arch(6,2,0,4,10))
closed("loft",G.loft({{0,0,0,3,4},{1,4,0,6,5,.25},{1,9,0,4,3}},16))
closed("lathe poles",G.lathe({{0,0,"base"},{4,0},{4,6,"cap"},{0,6}},12),288)
closed("hollow rim",G.lathe({{3,0},{4,0},{4,2},{3,2},{3,0}},16))
closed("leaf",G.leaf(14,6,4,1,1,8))
local path=G.path({{0,0,0,1},{0,3,0,1},{3,5,0,.7},{3,8,0,.6},
    {3,11,0,.6},{0,13,2,.5},{0,16,2,.4}},6)
assert(#path==13 and path[7][2]==8 and path[13][4]==.4)
closed("curved taper",G.sweep(path,8))
local loop={}
for i=0,23 do
    local a=i*math.pi/12
    loop[i+1]={4*math.cos(a),math.sin(3*a),4*math.sin(a),.45}
end
closed("closed sweep",G.sweep(loop,8,true))
local samples=0
local wrapped=G.patch(12,6,function(u,v)
    samples=samples+1
    local a,b=2*math.pi*u,2*math.pi*v
    local r=4+math.cos(b)
    return {r*math.cos(a),math.sin(b),-r*math.sin(a)}
end,true,true)
assert(samples==72 and wrapped.vertices[13][4]==1 and wrapped.vertices[1][4]==0)
closed("wrapped patch",wrapped)
local controls={}
for j=0,3 do
    local row={}
    for i=0,3 do row[i+1]={4*i,4*j,i*j} end
    controls[j+1]=row
end
local patch=G.bezier(controls,4,4)
assert(#patch.indices==96 and near(patch.vertices[13][3],2.25))
local grid=G.patch(1,1,function(u,v) return {u*8,v*4,0} end)
local split=G.subdivide(grid,1,function(x,y,z) return {x,y,z+x*y} end)
assert(#split.vertices==9 and #split.indices==24 and #grid.vertices==4 and grid.vertices[4][3]==0)
closed("subdivided box",G.subdivide(G.cutBox(4,5,6,{}),1),120)

-- Geometry and art use different origins. Mirroring changes winding once.
local m,g=Mesh.new(texture,3,5),{}
local p=Parts.at(m,g,7,9,4,6,.25):localDepth(8,.75)
local before=grid.vertices[1][1]
for _,sign in ipairs({1,-1}) do
    local start=#m.vertices
    assert(p:shape(grid,G.art(2,3,8,4),{8,2,4,scale={sign,1,1}})==2)
    for i=start+1,#m.vertices do
        local v=m.vertices[i]
        assert(near(v[8],1) and v[9]==21 and near(v[3],9+5/16),"mirrored normal or depth")
        assert(near(v[13],18/256) and near(v[14],19/128) and near(v[15],26/256) and near(v[16],23/128))
        assert(near((v[4]-v[13])*256,(v[1]-7.5)*16*sign),"texture pitch or mirrored UV")
        assert(near((v[5]-v[14])*128,(v[2]-.25)*16-2),"support or vertical UV")
    end
end
assert(grid.vertices[1][1]==before)
assert(p:shape(grid,G.solid(0x804020,.5,true),{0,0,0,yaw=math.pi/2})==2)
local last=m.vertices[#m.vertices]
assert(last[9]==-1 and near(last[6],1) and near(last[10],64/255))
local chunks=m:partition(g,8,true)
assert(#chunks==2 and g.chunks.total==18,"expected two passes for six triangles")
assert(chunks[1].pass==true and chunks[1].first==1 and chunks[1].count==6,"solid patch must draw first")
assert(chunks[2].pass==false and chunks[2].first==7 and chunks[2].count==12,"both textured patches must follow")
local box=G.cutBox(4,6,8,{})
assert(p:shape(box,{body=false,front=0})==2 and m.vertices[#m.vertices][12]==0)
assert(p:shape(box,{body=0x202020,front=false})==10)
local builds=0
local cached=G.cached(function(tier)
    builds=builds+1
    return G.panel(8,10,3,2,.5,tier)
end)
assert(cached()==cached(2) and cached(1)~=cached(3) and builds==3)
reject(function() cached(4) end)
reject(function() G.panel(6,6,1,2,.5,3) end)
reject(function() G.sweep({{0,0,0,1},{0,0,0,1}},8) end)
reject(function() G.path({{0,0,0},{1,1,1}},5) end)
reject(function() G.lathe({{1,1},{0,2},{1,3}},8) end)
reject(function() G.cutBox(8,8,3,{{3,4,6,4}}) end)
reject(function() G.extrude({{0,0},{0,2},{2,0}},1) end)
reject(function() p:shape(grid,0,{scale={1,0,1}}) end)

-- Both widths of each row-house frontage. A paired bay can start on
-- the continuation of the previous window, without a separate marker.
do
    local buildings=module("buildings")
    local function verify(foot,blank,bays)
        local w=#foot
        local rows={{0x2a0},{0x2a8,0x2a9},{0x2b0,0x2b1,[w]=0x2b2},foot}
        if not blank then rows[1][1],rows[3][2],rows[3][3]=0x2ab,0x2c3,0x290 end
        local grid={x0=0,z0=0,x1=w-1,z1=3}
        function grid:mid(x,z) return (rows[z+1] or {})[x+1] or 0 end
        function grid:behavior(x,z) return self:mid(x,z)==0x298 and 0x69 or 0 end
        function grid:covered() return true end
        local list=buildings.detect(grid)
        local b=list[1]
        assert(#list==1 and b.ribbed and (not not b.blank)==blank and #b.bays==#bays)
        local mesh=Mesh.new(texture)
        b.support=.25
        buildings.draw(mesh,b)
        local glass,ribs,door=0,{},false
        for _,vertex in ipairs(mesh.vertices) do
            local x,y,z,u,v,nx,ny,nz,kind=unpack(vertex)
            x,y,z=x*16,y*16-4,64-z*16
            assert(x>=0 and x<=16*w and y>=0 and y<=30.25 and z>=0 and z<=41)
            assert(near(nx*nx+ny*ny+nz*nz,1))
            if y>30 then ribs[math.floor(z/5)]=true end
            if kind==14 then
                assert(near(z,3.6) and (y==8 or y==15) and nz>.99)
                assert(near(u*256,x) and near(v*128,64-y))
                glass=glass+1
            elseif kind==10 then
                if near(z,3.1) then door=true end
                if near(z,39.04) then assert(u*256<=16,"entrance copied to rear") end
            end
        end
        for i,x in ipairs(bays) do assert(b.bays[i]==x) end
        for i=1,8 do assert(ribs[i]) end
        assert(door~=blank and glass==8*#bays)
    end
    verify({696,705,664,706,694,695,698},false,{65})
    verify({696,705,664,701,703,698},false,{57})
    verify({696,694,695,702,703,698},true,{17,57})
    verify({696,694,704,703,698},true,{17,41})
end

-- Sea Cottage has a vent above the entrance and a hollow stack on
-- the right roof fold. Neither should be painted onto the roof sheet.
do
    local buildings=module("buildings")
    local rows={{712,713,714,715,716},{720,721,722,723,724},
        {728,729,730,731,732},{736,737,664,739,740}}
    local grid={x0=0,z0=0,x1=4,z1=3}
    function grid:mid(x,z) return (rows[z+1] or {})[x+1] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==664 and 0x69 or 0 end
    function grid:covered() return true end
    local list=buildings.detect(grid)
    assert(#list==1 and list[1].chimney)
    local mesh=Mesh.new(texture)
    list[1].support=.25
    buildings.draw(mesh,list[1])
    local vent,floor,rim,door=0,0,0,0
    for _,vertex in ipairs(mesh.vertices) do
        local x,y,z,u,v,nx,ny,nz,kind=unpack(vertex)
        x,y,z,u,v=x*16,y*16-4,64-z*16,u*256,v*128
        assert(x>=0 and x<=80 and y>=0 and y<=45 and z>=0 and z<=54)
        assert(near(nx*nx+ny*ny+nz*nz,1))
        if kind==10 and near(z,2.95) and y>=23 then
            assert(near(x,u) and (y==23 and v==43 or y==30 and v==37))
            vent=vent+1
        elseif kind==10 and near(z,2.5) then
            assert(x==u and (x==32 or x==48) and (v==48 or v==64))
            door=door+1
        elseif near(y,42) and ny>.99 then
            assert(near(math.abs(x-64),6) and near(math.abs(z-37),6))
            floor=floor+1
        elseif near(y,45) and ny>.99 then
            assert(math.abs(x-64)<=8 and math.abs(z-37)<=8)
            rim=rim+1
        end
    end
    assert(vent==4 and door==4 and floor>0 and rim>floor)
end

-- The tiled row has both inhabited and blind bays. Exercise detection
-- and the same Parts placement used in the field and building catalogue.
do
    local buildings=module("buildings")
    local rows={{0x2ed,0x2ee,0x2df,0x2f5},{0x2e0,0x2e1,0x2e2,0x2e3},
        {0x2e8,0x2e9,0x2eb,0x2ec},{0x314,0x315,0x316,0x2f4},{0x2e5,0x03d,0x2e7,0x2fc}}
    local grid={x0=0,z0=0,x1=3,z1=4}
    function grid:mid(x,z) return (rows[z+1] or {})[x+1] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==0x03d and 0x69 or 0 end
    function grid:covered() return true end
    local function verify(count)
        local list=buildings.detect(grid)
        local b=list[1]
        assert(#list==1 and b.terrace and #b.equipment==1)
        b.support=.25
        local mesh=Mesh.new(texture)
        buildings.draw(mesh,b)
        local glass,opening,lip,foot=0,0,0,0
        for _,vertex in ipairs(mesh.vertices) do
            local x,y,z,u,v,nx,ny,nz,kind=unpack(vertex)
            assert(x>=0 and x<=4 and y>=.25 and y<=.25+47/16 and z>=2 and z<=5)
            assert(near(nx*nx+ny*ny+nz*nz,1))
            -- The cap projects one pixel beyond the shaft on both sides.
            local height=(y-.25)*16-36
            if height>5.5 then
                assert(x>=33/16 and x<=55/16)
                if near(height,11) and ny==1 then
                    assert(kind==10 and near(vertex[13],33/256) and near(vertex[15],55/256))
                    lip=lip+1
                end
            elseif near(height,3) and nz==1 and near(z,5-23/16) then
                foot=foot+1
                assert(x>=34/16 and x<=54/16,"chimney foot wider than its cap")
            end
            if ny==1 and near(height,9.5) then
                assert(kind==10 and near(vertex[13],36/256) and near(vertex[14],14/128))
                assert(near(vertex[15],52/256) and near(vertex[16],22/128))
                opening=opening+1
            end
            if kind==14 then
                assert(nz==1 and near(vertex[15]-vertex[13],9/256))
                glass=glass+1
            end
            if kind>=0 then
                assert((kind==10 or kind==14) and u>=0 and u<=64/256 and v>=0 and v<=80/128)
            end
        end
        assert(lip>0 and foot==2,"missing chimney outline or shaft")
        assert(opening==4,"vent opening must be one uninterrupted sprite quad")
        assert(glass==4*count,"door replaced by a pane")
        for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i]) end
    end
    verify(3)
    rows[4],rows[5]={0x2f0,0x2f1,0x2f3,0x2f4},{0x2f8,0x2f9,0x2fb,0x2fc}
    verify(4)

    -- A foreground roof hides the right bay in the native sprite.
    rows[1],rows[2]={0x2ed,0x2ee,0x2ee,0x2f6},{0x2e0,0x2e1,0x2e1,0x2e4}
    local stacked={{0x2d9,0x2da,0x2da,0x306},rows[2],rows[3],{0x310,0x311,0x312,0x313}}
    grid.x1=7
    function grid:mid(x,z)
        if x>=4 then return (stacked[z] or {})[x-3] or 0 end
        return (rows[z+1] or {})[x+1] or 0
    end
    local list=buildings.detect(grid)
    assert(#list==2 and list[2].d==3)
    local left,right=Mesh.new(texture),Mesh.new(texture)
    buildings.draw(left,list[1])
    buildings.draw(right,list[2])
    assert(#left.vertices==#right.vertices and list[1].envelope.front==list[2].envelope.front)
    for i,a in ipairs(left.vertices) do
        local b=right.vertices[i]
        assert(near(b[1],a[1]+4) and near(b[2],a[2]) and near(b[3],a[3]))
        if a[9]>=0 then assert(near(b[4],a[4]) and near(b[5],a[5])) end
    end
end
-- The tower shares its dome with the streamed upper fragment. The full
-- facade needs six rows of windows, with no cliff samples at the corners.
do
    local buildings=module("buildings")
    local rows={[-8]={[3]=0x2a6},[-7]={[0]=0x2a9,[6]=0x2af},[-6]={[0]=0x2b1,[6]=0x2b7},
        [-1]={[3]=0x2d3},[5]={[3]=0x339},[6]={[2]=0x340,[3]=0x30f}}
    local grid={x0=0,x1=6}
    function grid:covered(x,z) return z>=self.z0 and z<=self.z1 and x>=0 and x<=6 end
    function grid:mid(x,z) return self:covered(x,z) and (rows[z] or {})[x] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==0x30f and 0x60 or 0 end
    function grid:at() return {} end
    local function verify(first,last)
        grid.z0,grid.z1=first,last
        local list=buildings.detect(grid)
        local b=list[1]
        assert(#list==1 and b.model.id=="pokemon_tower")
        local start,finish=buildings.extend(grid,b)
        if first<0 then assert(start==-8 and finish==-1,"missing terrain behind crown")
        else assert(not start and not finish,"lower fragment reached outside streamed rows") end
        b.support=.5
        local mesh=Mesh.new(texture,0,first)
        buildings.draw(mesh,b)
        local panes,posts,peak={},0,0
        for _,vertex in ipairs(mesh.vertices) do
            local x,y,z,u,v,nx,ny,nz,kind=unpack(vertex)
            local h,d=(y-b.support)*16,(last+1-z)*16
            assert(h>=0 and near(nx*nx+ny*ny+nz*nz,1))
            peak=math.max(peak,h)
            if kind==10 then
                assert(v>=0 and v*128<=(last-first+1)*16,"tower read past streamed rows")
                if h>45 and first<0 then assert(u*256>=8 and u*256<=104,"cliff on shaft") end
                if first<0 and last>0 and nz>.99 and near(vertex[14]*128,92) and near(vertex[16]*128,187) then
                    if near(vertex[13]*256,27) then
                        assert(d>17 and (near(h,56) or h>170),"flat or compressed front window")
                        if near(h,56) then panes[math.floor(x*16+.5)]=true end
                    elseif near(vertex[13]*256,22) and near(h,56) then
                        assert(near(d,16),"pilaster behind window")
                        posts=posts+1
                    end
                end
            end
        end
        if first<0 and last>0 then
            local edges=0
            for _ in pairs(panes) do edges=edges+1 end
            assert(edges==8 and posts>0 and peak>220 and peak<230)
        end
        return peak-b.envelope.height*16+b.support*16
    end
    local crown=verify(-8,6)
    assert(near(crown,verify(-8,-1)) and verify(0,6)<crown)
end

-- The department store has a raised terrace, a recessed strip of eight
-- panes and open rails. No surface should repeat the whole painted roof.
do
    local rows={[8]={[2]=0x28c},[9]={[0]=0x2a9,0x2aa,0x294}}
    local grid={x0=0,z0=0,x1=8,z1=10}
    function grid:mid(x,z) return (rows[z] or {})[x] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==0x294 and 0x69 or 0 end
    function grid:covered() return true end
    local store=assert(module("buildings").detect(grid)[1])
    assert(#store.shopfronts==3 and store.d==10 and not store.tail)
    -- Each bay extends into a mixed paving and grass row. Leave the
    -- thresholds, detached marks and the next row of pixels untouched.
    local loadArt=assert(loadfile("mods/papermon/art.lua"))
    setfenv(loadArt,setmetatable({require=function() return {} end},{__index=_G}))
    local art=loadArt()
    function grid:at(x,z) return {pair="street",mid=x} end
    function grid:pixel(pair,mid,x,y)
        local i=mid*16+x
        if y>=8 then return i<72 and 0x73cda4 or 0xdee6e6 end
        if i==12 and y==1 then return 0x73cda4 end
        return ({0xd5ac4a,0x52526a,0x7b7b83})[y+1] or 0x7b7b83
    end
    art.bayFeet(grid,store)
    local columns={}
    for _,point in ipairs(grid.padding) do
        local x=point[1]-.5
        assert(point[2]>=160 and point[2]<165)
        assert(near(point[3],(x<72 and 115 or 222)/255))
        columns[x]=(columns[x] or 0)+1
    end
    assert(columns[12]==1 and columns[20]==5 and columns[72]==5 and columns[124]==5)
    assert(not columns[9] and not columns[40] and not columns[104] and not columns[133])
    store.support=.5
    local mesh=Mesh.new({getDimensions=function() return 256,256 end})
    module("buildings").draw(mesh,store)
    local panes,grates,rail=0,0,0
    local corners={0,0}
    local windows={}
    for _,v in ipairs(mesh.vertices) do
        local x,y,z,u,t,nx,ny,nz,kind=unpack(v)
        local height=(y-store.support)*16-90
        local px,h,d=x*16,height+90,(10-z)*16
        assert(h>=0,"store extends below the street")
        if near(h,0) and nz>0 and math.abs(nx)>.01 and (px<10 or px>133) then
            local side=px<10 and 1 or 2
            local dx=px-(side==1 and 7.7 or 136.3)
            assert(near(dx*dx+(d-9)^2,36) and nx*dx+nz*(9-d)>5.9 and kind<0,"broken pier arc")
            corners[side]=corners[side]+1
        end
        if kind==14 and height<=0 then
            assert(near(d,.5) and nz==1 and ny==0 and h>=7,"tilted or buried glazing")
            assert(near(v[14]*256,84) and near(v[16]*256,93))
            local left=v[13]*256
            assert(near((v[15]-v[13])*256,left==56 and 32 or 8))
            local level=math.floor((h-7)/16)
            assert(h==7+level*16 or h==16+level*16)
            windows[left]=windows[left] or {}
            windows[left][level]=(windows[left][level] or 0)+1
        end
        if near(height,-90) and nz==1 and (x*16<10 or x*16>133) then
            assert(kind<0,"outer pier sampled the sprite shadow at ground level")
        end
        if height>0 then
            assert(x>=0 and x<=9 and z>=4.3 and z<=10)
            assert(near(nx*nx+ny*ny+nz*nz,1))
            if kind==14 then
                assert(nz==1 and near(z,10-17.35/16) and near(v[15]-v[13],6/256))
                panes=panes+1
            elseif kind==10 and ny==1 then
                assert(near(v[16]-v[14],6/256) and u>=0 and u<=144/256 and t<=16/256)
                grates=grates+1
            elseif near(height,27.75) and ny==1 then
                rail=rail+1
            end
        end
    end
    assert(corners[1]==12 and corners[2]==12,"missing curved pier")
    for _,left in ipairs({16,56,120}) do
        for level=0,4 do assert(windows[left][level]==4,"missing bay window") end
    end
    assert(panes==32 and grates==48 and rail==16,"lost rooftop details")
    for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i]) end
end
-- Adjacent halls share a door tile but have distinct skylights and foundations.
do
    local rows={[2]={[8]=0x2c7},[3]={[3]=0x2c9,[7]=0x2c3,[8]=0x15b},[4]={[2]=0x2bd,[3]=0x15b}}
    local grid={x0=0,z0=0,x1=9,z1=5}
    function grid:mid(x,z) return (rows[z] or {})[x] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==0x15b and 0x69 or 0 end
    function grid:covered() return true end
    function grid:at(x,z) return {pair="street",mid=x} end
    function grid:pixel() return 0x73cda4 end
    local loadArt=assert(loadfile("mods/papermon/art.lua"))
    setfenv(loadArt,setmetatable({require=function() return {} end},{__index=_G}))
    local art=loadArt()
    local halls=module("buildings").detect(grid)
    assert(#halls==2)
    for _,b in ipairs(halls) do
        local large=b.w==7
        assert(b.arcade==(large and "Game Corner" or "Prize Exchange"))
        grid.padding={}
        art.cladding(grid,b)
        assert(#grid.padding==(large and 96 or 0))
        for _,pt in ipairs(grid.padding) do
            assert(pt[2]>=80 and pt[2]<86 and math.abs(pt[1]-56)<16 and math.abs(pt[1]-56)>8)
        end
        b.support=.5
        local mesh=Mesh.new(texture)
        module("buildings").draw(mesh,b)
        local glass,door,feet=0,0,{}
        for _,v in ipairs(mesh.vertices) do
            local x,y,d=(v[1]-b.x)*16,(v[2]-b.support)*16,(b.z+b.d-v[3])*16
            assert(y>=0 and d>=(large and -5.31 or 0))
            assert(near(v[6]^2+v[7]^2+v[8]^2,1))
            if v[9]==14 then
                assert(near(y,32.455) and near(v[7],1))
                glass=glass+1
            elseif v[9]==10 and near(d,1.8) then
                assert(v[8]==1 and (y==0 or y==16))
                door=door+1
            end
            if y==0 and near(d,-4.75) then feet[x]=true end
        end
        if large then assert(feet[40] and feet[48] and feet[64] and feet[72]) end
        assert(door==4 and glass==(large and 12 or 2)*6,door.." door and "..glass.." glass vertices")
        for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i]) end
    end
end
-- Two touching roof stamps still need separate walls and approaches.
do
    modules.art={}
    local buildings,portico=module("buildings"),module("portico")
    local grid={x0=0,z0=0,x1=7,z1=11}
    local rows={}
    local function gate(z,d,cap)
        for i=0,d-1 do
            local edge=i==0 and 0x44 or i==d-1 and 0x64 or i==d-2 and 0x5c or 0x4c
            rows[z+i]={edge,0x45,0x45,0x45,0x45,0x46}
        end
        rows[z+d-4][0],rows[z+d-4][7]=cap,cap+1
        for i=0,2 do
            rows[z+d-3+i][0],rows[z+d-3+i][7]=0x138+i*8,0x13c+i*8
        end
    end
    gate(0,5,0x32e)
    gate(5,7,0x18d)
    rows[1][7]=0x227 -- Canopy over a fence end instead of a plain cap.
    rows[3][1],rows[4][1],rows[8][1]=0x4c,0x183,0x183
    function grid:mid(x,z) return (rows[z] or {})[x] or -1 end
    function grid:behavior() return 0 end
    function grid:covered() return true end
    function grid:at() return {} end
    function grid:stand(x,z,_,flight)
        assert(z==3 or z==10)
        assert(x==(flight.dir<0 and 0 or 7) and flight.outer==10)
        assert(flight.count==2 and flight.rise==2 and flight.stride==5)
    end
    local pair=buildings.detect(grid)
    assert(#pair==2 and pair[1].roofOnly and not pair[2].roofOnly)
    local joint,lip,run
    for i,b in ipairs(pair) do
        assert(#b.sideDoors==2 and b.model.id=="route_checkpoint")
        local mesh=Mesh.new({getDimensions=function() return 256,256 end})
        portico.plan(mesh,grid,b)
        buildings.draw(mesh,b)
        local rear,front,high=math.huge,0,0
        local deck
        local h=i==1 and 52 or 48
        local windows={[-1]=0,[1]=0}
        local masonry={[-1]=false,[1]=false}
        local entrances={[-1]={steps=0,hood=0},[1]={steps=0,hood=0}}
        for _,v in ipairs(mesh.vertices) do
            local x,y,z,_,_,nx,ny,nz=unpack(v)
            assert(x>=.125 and x<=7.875 and y>=0 and near(nx*nx+ny*ny+nz*nz,1))
            -- Each long wall uses the five panes from the southern stamp,
            -- including the otherwise hidden front of the northern gate.
            if v[9]==14 then
                assert((x==1.5 or x==6.5) and (y*16==h-12 or y*16==h-4))
                assert(v[13]*256==24 and v[15]*256==104 and v[14]*256==147 and v[16]*256==154)
                windows[nz]=windows[nz]+1
            elseif v[9]==21 and (x==1.125 or x==6.875) and nx~=0 then
                local door=b.sideDoors[nx<0 and 1 or 2]
                local d=(b.z+b.d-z)*16
                assert(y*16>=door.soffit or d<=door.front+1e-6 or d>=door.back-1e-6)
                assert(v[13]*256>=24 and v[15]*256<=104 and v[14]*256>=176 and v[16]*256<=192)
                if y*16==h-1 then masonry[nx]=true end
            end
            -- The two mirrored stair bands and the sloped hood must
            -- stay on clear artwork, including their outermost texels.
            if v[9]==10 and ny>0 and (x<=1.125 or x>=6.875) and y*16<34 then
                local dir=x<=1.125 and -1 or 1
                local side=entrances[dir]
                local reach=dir*(x-(dir<0 and 1 or 7))*16
                local width=(v[15]-v[13])*256
                local top,bottom=v[14]*256,v[16]*256
                local foot=(b.z+b.d)*16
                if ny==1 then
                    assert(near(width,4) and top==foot-28 and bottom==foot-13)
                    local inner=y*16==4
                    assert(inner or y*16==2)
                    assert(reach==(inner and 0 or 10) or reach==5)
                    side.steps=side.steps+1
                else
                    assert(near(width,7) and top==foot-61 and bottom==foot-40)
                    assert(dir*nx>0 and near(y*16,reach==8 and 30.5 or 33.5))
                    side.hood=side.hood+1
                end
            end
            if v[9]==10 and ny==1 and y>2 then
                rear,front=math.min(rear,z),math.max(front,z)
                deck=y
            end
            high=math.max(high,y)
        end
        for dir,panes in pairs(windows) do assert(panes==4 and masonry[dir]) end
        -- The base covers the wall footprint, four projecting corners,
        -- two thresholds and both flights, without extending into the road.
        local area=0
        for j=1,#mesh.indices,3 do
            local function point(k) return mesh.vertices[mesh.indices[j+k]] end
            local a,c,e=point(0),point(1),point(2)
            if a[2]==0 and a[7]==-1 then
                area=area+((c[3]-a[3])*(e[1]-a[1])-(c[1]-a[1])*(e[3]-a[3]))*128
            end
        end
        local env=b.envelope
        assert(near(area,(env.right-env.left)*(env.front-env.rear)*256+4*(7+5)+2*(2*22+10*20)))
        for _,side in pairs(entrances) do assert(side.steps==8 and side.hood==4) end
        assert(near(high*16,h+4.1))
        assert(deck and front>rear)
        if joint then
            assert(near(rear,joint),"gate roofs must touch without overlapping")
            assert(near(run/(front-rear),79/63),"preserve the two painted roof lengths")
            assert(near((lip-deck)*16,4),"keep the four-pixel dark fascia visible")
        end
        joint,lip,run=front,deck,front-rear
    end
    -- A partial strip does not make an entrance. An unloaded neighbour
    -- must not be sampled as wall art.
    rows[3][7],grid.z1=-1,4
    local north=buildings.detect(grid)[1]
    assert(north.roofOnly and #north.sideDoors==1 and north.sideDoors[1].dir==-1)
    local mesh=Mesh.new(texture)
    buildings.draw(mesh,north)
    for _,v in ipairs(mesh.vertices) do
        if v[9]>=0 then assert(v[16]*128<=80) end
    end
end

-- The island lab has four load-bearing arches and a shorter centre vault.
-- Test the detected placement with a raised foundation. The fifth row is
-- for the detached sign, not part of the building's structural depth.
do
    local buildings=module("buildings")
    local map={[2]={[3]=0x2bb},[3]={[2]=0x2ba,[3]=0x2ad},[4]={[5]=0x2a0}}
    local grid={x0=0,z0=0,x1=6,z1=4}
    function grid:mid(x,z) return (map[z] or {})[x] or 0 end
    function grid:behavior(x,z) return self:mid(x,z)==0x2ad and 0x69 or 0 end
    function grid:covered() return true end
    local b=assert(buildings.detect(grid)[1])
    assert(b.landmark=="islandLab" and b.w==7 and b.d==4 and b.doorX==3)
    b.support=.25
    local mesh=Mesh.new(texture)
    mesh.solids={}
    buildings.draw(mesh,b)
    mesh:join()
    local ribs,door,sign,vault={},false,false,false
    local left,right,north,south=112,0,0,-64
    for _,v in ipairs(mesh.vertices) do
        local x,y,z=v[1]*16,(v[2]-b.support)*16,(v[3]-b.d)*16
        local kind=v[9]
        assert(y>=-1e-6 and y<=50.001 and near(v[6]^2+v[7]^2+v[8]^2,1))
        if z<1 then
            left,right=math.min(left,x),math.max(right,x)
            north,south=math.min(north,z),math.max(south,z)
        end
        if kind>=0 then
            local u,t=v[13]*256,v[14]*128
            assert(v[4]>=v[13]-1e-6 and v[4]<=v[15]+1e-6)
            assert(v[5]>=v[14]-1e-6 and v[5]<=v[16]+1e-6)
            if near(u,16) and near(t,0) then
                local centre=20+24*math.floor((x-8)/24)
                assert(near(math.abs(x-centre),4))
                if y>=34 then
                    assert(near(((z+25)/25)^2+((y-34)/16)^2,1),"flat lab rib")
                    if near(y,50) then ribs[centre]=true end
                end
            elseif near(u,48) and near(t,1) then
                assert(y>=33.999,"centre vault obscures entrance")
                if near(z,-25) and near(y,48.9) then vault=true end
            elseif near(u,48) and near(t,47) then
                assert(z<-.864 and x>=48 and x<=64)
                door=true
            elseif near(u,67) and near(t,57) then
                assert(x>=66 and x<=94 and z>0 and z<16)
                sign=true
            end
        end
    end
    for _,x in ipairs({20,44,68,92}) do assert(ribs[x],"missing lab arch") end
    assert(near(left,0) and near(right,112) and near(north,-50) and near(south,0))
    assert(vault and door and sign)
end
print("Verified Papermon shapes, welded edges, volume, UVs, winding, atlas pitch, placements, LOD caching and partitioning")
