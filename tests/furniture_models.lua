-- Exercise real placements without the imported atlas or a graphics context.
local instances={}
local module=assert(loadfile("tools/papermon_modules.lua"))({art={},instances=instances})
local Mesh=module("mesh")
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local function noop() end
local function near(a,b) return math.abs(a-b)<.001 end
local function build(name,key,w,h,accessories,back)
    local obj={owner=name..".lua",key=key,w=w,h=h,x=0,z=0,back=back}
    if key=="patio_chair" then obj.root,obj.finish="chair","mint" end
    local g={panel={},propHeights={},ledgeDepth={},contact=noop,glow=noop}
    function g:stand(x,z,y) self.propHeights[self.key(x,z)]=y end
    function g.key(x,z) return z*32+x end
    function g:mid(x,z) return accessories and accessories[self.key(x,z)] or 0 end
    function g:at(x,z) return {coll=0,mid=self:mid(x,z),object=obj} end
    function g:sample() return 1,1 end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    local fit=module(name).fit
    if name=="domestic" then assert(fit(m,g,0,1,obj,{[1]=true},noop))
    elseif name=="roofobjects" or name=="nursery" then
        obj.left,obj.top,obj.mid=0,0,g:mid(0,0)
        fit(m,g,obj,noop)
    elseif name=="market" then assert(fit(m,g,0,0,0,noop))
    elseif name=="study" then assert(fit(m,g,0,0,0,noop,{},obj))
    else assert(fit(m,g,0,0,obj,noop)) end
    local supports,feet=0,{}
    for _,y in pairs(g.propHeights) do
        assert(y>0)
        supports=supports+1
    end
    local lo,hi=math.huge,-math.huge
    for _,v in ipairs(m.vertices) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        assert(y>=-.001 and near(v[6]^2+v[7]^2+v[8]^2,1),key)
        local row=z*depth-y*rise
        lo,hi=math.min(lo,row),math.max(hi,row)
        if near(y,0) and v[9]<0 then feet[x..","..z]=true end
    end
    local corners=0
    for _ in pairs(feet) do corners=corners+1 end
    return m.vertices,hi-lo,supports,corners,g.propHeights,m.indices
end

-- The stock box stands behind the counter, in its own row. Switching
-- the order sheet off must leave the entire box clear of the glass.
do
    local market=module("market")
    local function buildPart(key,z)
        local g={contact=noop,glow=noop,motif=noop}
        function g:at(x,row) return {object={key=key,x=x,z=row,owner="market.lua"}} end
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        market.populate(m,g,0,z)
        return m.vertices
    end
    local bottom,crest,back,front=math.huge,-math.huge,math.huge,-math.huge
    for _,v in ipairs(buildPart("mart_box",0)) do
        assert(v[1]>=0 and v[1]<=1 and v[3]>=0 and v[3]<=1,"stock box outside clerk's row")
        bottom,crest=math.min(bottom,v[2]),math.max(crest,v[2])
        back,front=math.min(back,v[3]),math.max(front,v[3])
    end
    assert(near(bottom,0) and near(crest,1) and (front-back)*16>=11,"incomplete stock box")
    for _,kind in ipairs({"mart_case","mart_order"}) do
        local rear,glass=math.huge,-math.huge
        for _,v in ipairs(buildPart(kind,1)) do
            rear=math.min(rear,v[3])
            if v[7]>.99 and v[9]==21 then glass=math.max(glass,v[2]) end
        end
        assert((rear-front)*16>=1,"stock box intersects display case")
        -- The case hides the lower front. The nine rows of the lid and
        -- three of the face should still project above the rear rim.
        local visible=((rear-back)*depth+(crest-glass)*rise)*16
        assert(math.abs(visible-12)<.5,"stock box silhouette")
    end
end

-- Check the shell alone. Long stretches of the green face split at a
-- different frequency from the rounded corners and the bevel above.
local function checkCounter(key,w,h)
    local g={propHeights={},contact=noop,key=function(x,z) return z*32+x end}
    local m=Mesh.new({getDimensions=function() return 256,128 end},0,0)
    local obj={key=key,w=w,h=h}
    module("storecounter").draw(module("parts").at(m,g,1,1),obj)
    local edges={}
    local function point(v) return ("%.6f %.6f %.6f"):format(v[1],v[2],v[3]) end
    local function edge(a,b)
        local p,q=point(a),point(b)
        assert(p~=q and not edges[p..":"..q],"degenerate or doubled counter edge")
        edges[p..":"..q]=q..":"..p
        if a[9]==21 then
            local length=math.sqrt((a[1]-b[1])^2+(a[3]-b[3])^2)
            assert(near(length,math.abs(a[4]-b[4])/m.su),"stretched panel around bend")
            assert(near(math.abs(a[2]-b[2])*rise,math.abs(a[5]-b[5])/m.sv),"stretched panel height")
        end
    end
    local area=0
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        edge(a,b)
        edge(b,c)
        edge(c,a)
        if near(a[2]*16*rise,8) and a[2]==b[2] and a[2]==c[2] then
            assert(a[7]>.99,"inverted worktop")
            area=area+((b[1]-a[1])*(c[3]-a[3])-(c[1]-a[1])*(b[3]-a[3]))/2
        end
    end
    for _,opposite in pairs(edges) do assert(edges[opposite],"open seam in "..key) end
    local cells=key=="sales_counter" and w+h-2 or 2*(w+h-3)
    -- The bevel uses .55 px on each side of a 16 px span. Allow for
    -- the rounded ends, but catch a missing cap or a filled island.
    assert(area>cells*.90 and area<cells*.94,"lost corner or filled clerk space")
end
checkCounter("sales_counter",8,4)
checkCounter("sales_island",5,5)
checkCounter("service_island",7,5)

-- Match the running game without the catalogue-only pattern list.
local function seating(pair,mid,expected,height)
    local cell={mid=mid,coll=0,pair=pair}
    local g={x0=0,z0=0,x1=0,z1=0,contact=noop}
    function g:at(x,z) if x==0 and z==0 then return cell end end
    function g:mid(x,z) return self:at(x,z) and cell.mid or -1 end
    local obj=module("catalogue").scan(g)[1]
    local ground,seat
    function g:stand(_,_,y) seat=y end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    local function fill(x,z,w,h,tile)
        assert(x==0 and z==0 and w==1 and h==1)
        ground=tile
    end
    if obj.owner=="study.lua" then assert(module("study").fit(m,g,0,0,mid,fill,{},obj))
    else assert(module("worktops").fit(m,g,0,0,obj,fill)) end
    assert(ground==expected and seat==height/16 and cell.seat and cell.coll==0)
    return obj
end
for _,chair in ipairs({{0x303,0x298,"right"},{0x334,0x31c,"right"},{0x33c,0x324,"left"}}) do
    local obj=seating("general__rom_082d4d94",chair[1],chair[2],6.48)
    assert(obj.root=="chair" and obj.finish=="ship" and obj.back==chair[3])
end
for _,row in ipairs({
    {"4f14",0x291,0x290},{"4f14",0x2a0,0x2a2},{"4f14",0x2c2,0x286},
    {"4f74",0x307,0x287},{"4f74",0x309,0x2a3},{"4f74",0x322,0x295},{"4e6c",0x2de,0x2c5,5.75},
}) do
    local obj=seating("building__rom_082d"..row[1],row[2],row[3],row[4] or 6.25)
    assert(obj.root=="low_stool" and obj.art[2]+obj.art[4]==16)
end

-- A rider stands on the seat crown, with a clear neck between the
-- flared foot and cushion. Preserve the museum chair's separate fit.
for _,wide in ipairs({false,true}) do
    local cell={coll=0}
    local g={contact=noop,at=function() return cell end}
    function g:stand(_,_,y) self.seat=y end
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    module("worktops").stool(module("parts").at(m,g,0,0),wide)
    local lo,hi,crown,neck=math.huge,-math.huge,0,0
    for _,v in ipairs(m.vertices) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        local row=z*depth-y*rise
        lo,hi=math.min(lo,row),math.max(hi,row)
        crown=math.max(crown,y)
        if not wide and y<2 then
            assert((x-8)^2+(z-8)^2<=16.001,"pedestal extends into painted shadow")
        end
        if not wide and y>2 and y<9 then
            assert((x-8)^2+(z-8)^2<4)
            neck=neck+1
        end
    end
    assert(cell.seat and near(g.seat*16,crown) and cell.coll==0)
    if wide then assert(near(crown,9.18))
    else assert(neck>0 and math.abs(hi-lo-15)<.15) end
end

for _,back in ipairs({false,"left","right"}) do
    local key=back and "club_side_sofa" or "club_sofa"
    local vs,height,n,feet,seats=build("study",key,back and 1 or 2,2,nil,back)
    assert(n==2 and feet>=16 and height>20)
    for _,i in ipairs(back and {0,32} or {32,33}) do assert(near(seats[i]*16,7.32)) end
    for _,v in ipairs(vs) do
        if v[2]*16>12 then
            if back=="left" then assert(v[1]<.35)
            elseif back=="right" then assert(v[1]>.65)
            else assert(v[3]>=1 and v[3]<1.35) end
        end
    end
end

-- One uninterrupted cushion must still publish all three seat positions.
for _,key in ipairs({"sofa","store_bench_left","store_bench_right"}) do
    local sofa=key=="sofa"
    local vs,_,count,_,levels,indices=build(sofa and "study" or "market",key,sofa and 3 or 1,sofa and 2 or 3)
    local axis=sofa and 1 or 3
    local y=levels[sofa and 32 or 0]
    local continuous=false
    for i=1,#indices,3 do
        local a,b,c=vs[indices[i]],vs[indices[i+1]],vs[indices[i+2]]
        if near(a[2],y) and near(b[2],y) and near(c[2],y) then
            local span=math.max(a[axis],b[axis],c[axis])-math.min(a[axis],b[axis],c[axis])
            if span>2 then continuous=true end
        end
    end
    assert(count==3 and continuous,key.." split cushion")
end

do
    local vs=build("market","store_directory",1,1)
    local left,right,printed=false,false,false
    for _,v in ipairs(vs) do
        if near(v[2],0) then
            assert(v[1]<.45 or v[1]>.55,"solid directory plinth")
            if v[1]<.45 then left=true else right=true end
        elseif v[9]==21 and v[7]>.2 and v[8]>.8 then printed=true end
    end
    assert(printed and left and right,"missing directory sheet or clips")
end

-- Follow the right pedestal posts and preserve the original drawer
-- opening between them, including the row directly above the pull.
do
    local relief=module("relief")
    local original=relief.ink
    function relief.ink(_,x,y)
        if y==17 or x==20 or x==30 then return 0x52526a end
        return 0xc5ac6a
    end
    local vs=build("study","pickup_desk",2,2)
    relief.ink=original
    local drawer=false
    for _,v in ipairs(vs) do
        if v[9]>=0 and near(v[8],1) and near(v[14]*16,18) then
            drawer=near((v[15]-v[13])*16,11)
        end
    end
    assert(drawer,"drawer opening lost to a second border")
end

-- The L returns to the wall in the fifth column. Keep the four
-- attendant cells free and give the six counter cells the same top.
do
    local vs,height,supports,feet,levels=build("nursery","nursery_counter",5,3)
    assert(supports==6 and near(height,46.5*depth+9) and feet==5*4)
    for x=0,4 do
        assert(near(levels[64+x]*16*rise,9))
        assert((levels[32+x]~=nil)==(x==4))
    end
    local rail,back=0,false
    for _,v in ipairs(vs) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        assert(x>=0 and x<=80 and z>=0 and z<=48 and (x>=64 or z>=32))
        if y*rise<.99 then
            assert((x<=4 or x>=76 or (x>=65 and x<=68 and z<=4)) and v[9]<0,"solid desk shadow")
        end
        if near(z,0) and near(v[8],-1) then back=true end
        if v[9]==21 then
            assert(near(v[4],v[1]) and near(v[5]*16,48-y*rise) and near(v[8],1))
            rail=rail+1
        end
    end
    assert(rail==6 and back)
end
-- The rounded stops must stay to either side of the open grass lane.
for _,width in ipairs({4,5}) do
    local left=width==4
    local vs,h,count=build("nursery","playpen",width,3,nil,left and "left" or "right")
    assert(count==0 and near(h,37))
    local slots,wall=0,false
    for _,v in ipairs(vs) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        if left then x=width*16-x end
        assert(x>=0 and x<=width*16-8 and (x<=18 or x>=width*16-18))
        if near(z,0) then
            assert(x>=width*16-16)
            wall=true
        end
        if v[9]==21 then
            assert(near(v[4],v[1]) and near(v[5]*16,46-y*rise) and near(v[8],1))
            slots=slots+1
        end
    end
    assert(slots==6 and wall)
end
-- Neither end of the indoor planter may run into its neighbour.
-- Check the recessed bed, each crown and the original grille pitch.
do
    local vs,height,_,feet=build("nursery","club_planter",1,2,{[0]=0x30e})
    assert(near(height,32) and feet==16)
    local crowns,soil,face={},false,0
    for _,v in ipairs(vs) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        assert(x>=0 and x<=16 and z>0 and z<32)
        if v[9]==21 then
            assert(near(z,16+11.5/depth) and near(v[8],1))
            assert(near(v[4],v[1]) and near(v[5]*16,32-y*rise))
            face=face+1
        elseif near(v[10]*255,0xc5) and near(v[11]*255,0xee) and near(x,8) then
            assert(y>9/rise)
            crowns[math.floor(z/8+.5)]=true
        elseif near(v[10]*255,0xc5) and near(v[11]*255,0xac) then
            assert(y<9/rise and near(v[7],1))
            soil=true
        end
    end
    assert(crowns[1] and crowns[2] and crowns[3] and soil and face>0)
end
-- Each rosette is rooted inside the well and unfolds toward both sides.
-- The front wall keeps the blue/red bands at their original pixel pitch.
do
    local vs,height=build("roofobjects","roof_planter",2,2)
    assert(near(height,23),"planter height")
    local soil,rim
    local front=14+13/depth
    for _,v in ipairs(vs) do
        local y=v[2]*16
        assert(v[3]*16>=13.99 and v[3]<=2,"planter in walking lane")
        if v[9]==21 then
            assert(near(v[3]*16,front) and near(v[4],v[1]) and near(v[5]*16,31-y*rise),"planter face")
            rim=math.max(rim or 0,y)
        elseif near(v[7],1) and near(v[10]*255,0x59) then
            soil=y
        end
    end
    assert(rim and soil and rim-soil>4,"shallow planter")
    local plants={}
    for _,v in ipairs(vs) do
        if v[11]>v[10] and v[11]>v[12] then
            local x,y,z=v[1]*16,v[2]*16,v[3]*16
            assert(x>4.5 and x<27.5 and z>17 and z<front-3,"leaf crossed rim")
            local centre=9+7*math.floor((x-5.5)/7)
            local plant=plants[centre] or {}
            plants[centre]=plant
            if math.abs(x-centre)<.25 and y<=soil then plant.root=true end
            if y>rim+1 and z<19 then plant.tip=true end
            if y>rim-1 and x<centre-2 then plant.left=true end
            if y>rim-1 and x>centre+2 then plant.right=true end
        end
    end
    for _,x in ipairs({9,16,23}) do
        local p=plants[x]
        assert(p and p.root and p.tip and p.left and p.right,"missing planter leaves")
    end
end

for _,stock in ipairs({{0x323,0x287},{0x298,0x288}}) do
    local g={mid=function() return stock[1] end,at=function() return {} end}
    local floor
    module("bookshelves").prepare(g,{left=0,top=0,w=2,h=3,key="green_shelf",art={0,10}},
        function(x,z,w,h,mid)
            assert(x==0 and z==2 and w==2 and h==1)
            floor=mid
        end)
    assert(floor==stock[2],"painted shadow left under bookcase")
end

-- The wall chooses the mounting plane after floor recovery.
do
    local gym=module("gym")
    local obj={key="gym_pillar",x=2,z=1}
    local g={panel={},contact=noop,key=function(x,z) return z*16+x end}
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    local floor
    gym.draw(m,g,obj,function(x,z,w,h,mid)
        assert(x==2 and z==3 and w==1 and h==1)
        floor=mid
    end)
    assert(floor==0x289 and not next(g.panel))
    local front=2.75
    gym.mount(m,g,obj,front,27/rise)
    assert(g.panel[g.key(2,1)]==0x287 and g.panel[g.key(2,2)]==0x28f)
    local base,shaft,cap=0,0,0
    for _,v in ipairs(m.vertices) do
        local y,d=v[2]*16*rise,(v[3]-front)*16
        if y<=5 then base=math.max(base,d)
        elseif y>=22 then cap=math.max(cap,d) end
        if v[9]>=0 and near((v[5]-1)*16,12) then shaft=math.max(shaft,d) end
    end
    assert(near(base,5) and near(shaft,4) and near(cap,5),"flat wall pillar")
end

-- The dojo borrows Pewter's atlas. A single partition crosses the
-- two wall courses, four solid floor cells and a metatile seam on its face.
do
    local catalogue,gym,mask=module("catalogue"),module("gym"),module("crystal_mask")
    local g={primary="pewter_gym",x0=0,x1=2,z0=0,z1=5,panel={},contact=noop,cells={}}
    function g.key(x,z) return z*4+x end
    function g:at(x,z) return self.cells[self.key(x,z)] end
    function g:mid(x,z) return self:at(x,z).mid end
    local function column(x,ids)
        for i,mid in ipairs(ids) do
            g.cells[g.key(x,i-1)]={pair=g.primary,mid=mid,coll=(x==0 or i<=2) and 7 or 0,beh=0}
        end
    end
    column(0,{0x2c5,0x2cd,0x2cd,0x2cd,0x2d5,0x2dd})
    column(1,{0x2c7,0x2cf})
    column(2,{0x2c1,0x2e3,0x2e4})
    assert(#catalogue.scan(g)==3)
    local floor={}
    local function draw(x,z,key)
        local obj=assert(catalogue.anchor(g,x,z))
        assert(obj.key==key and obj.owner=="gym.lua")
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        gym.draw(m,g,obj,function(i,j,w,h,mid)
            assert(i==x and w==1 and mid==0x2c0)
            for k=j,j+h-1 do floor[g.key(i,k)]=true end
        end)
        local painted=Mesh.new(m.texture)
        for _,v in ipairs(m.vertices) do
            if v[9]>=0 then painted.vertices[#painted.vertices+1]=v end
        end
        assert(mask.validUV(mask.new(obj),painted),key.." samples outside its artwork")
        return m.vertices
    end
    local lid,face,sides=0,0,0
    for _,v in ipairs(draw(0,0,"dojo_partition")) do
        local y,z=v[2]*16*rise,(v[3]-2)*16
        assert(z>=0 and z<=62 and (near(y,0) or near(y,24)))
        if v[7]>.99 then
            assert(near(y,24) and near(v[5]*16,8+z))
            lid=lid+1
        else
            assert(near(v[5]*16,94-y),"wood or floor wrapped over the end panel")
            if v[8]>.99 then assert(z==62); face=face+1
            elseif math.abs(v[6])>.99 then sides=sides+1 end
        end
    end
    assert(lid==4 and face==4 and sides>0)
    for z=0,5 do assert((floor[g.key(0,z)] or false)==(z>=2)) end
    local bar=false
    for _,v in ipairs(draw(1,0,"dojo_scroll")) do
        assert(v[2]*16*rise>=6 and v[3]>=2,"scroll below the wall")
        if v[7]>.99 and v[9]>=0 then
            assert(v[2]*16*rise>24,"rod below the scroll")
            bar=true
        end
    end
    assert(bar)
    local foot,bloom=false,false
    for _,v in ipairs(draw(2,1,"dojo_vase")) do
        assert(v[1]>=2 and v[1]<=3 and v[3]>2 and v[3]<3)
        foot=foot or v[2]==0
        bloom=bloom or near(v[5],1.5)
    end
    assert(foot and bloom and floor[g.key(2,2)] and not floor[g.key(2,1)])
    for x=0,2 do assert(g.panel[g.key(x,1)]==0x2c9) end
    g:at(0,3).mid=0x2c0
    g:at(1,1).pair="house"
    g:at(2,2).mid=0x2c0
    assert(#catalogue.scan(g)==0,"incomplete dojo fixture")

    -- Above the square cap only the round stone should remain. The
    -- inscription belongs on the front of the plinth exactly once.
    column(0,{0x2d6,0x2de})
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    module("exhibits").statue(module("parts").at(m,g,0,1,0,0))
    local front,side,plaque=false,false,0
    for _,v in ipairs(m.vertices) do
        local x,y,z=v[1]*16-8,v[2]*16*rise,(v[3]-1)*16-8
        if y>18.001 then
            assert(x*x+z*z<=25.001,"square cap repeated on finial")
            front=front or near(z,5)
            side=side or near(x,5)
        elseif v[9]>=0 and near(v[14]*16,22) then
            assert(v[8]>.99 and z>6 and near(v[16]*16,28))
            plaque=plaque+1
        end
    end
    assert(front and side and plaque==4,"dojo pedestal")
end

-- A raised pool deck must translate the whole carving and its contact
-- shadow together. Only the front panel should sample live map artwork.
do
    local builders={}
    local function check(finish,variant)
        local obj={root="gym_statue",finish=finish}
        local g={at=function() return {object=obj} end}
        local contact,placed
        function g:contact(x,z,_,_,_,height)
            assert(x==3.5 and z==5+9/16 and height==.375)
            contact=true
        end
        function instances.place(grid,draw,x,y,z,sx,sy,sz,u,v)
            assert(grid==g and x==3 and y==.375 and z==5 and sx==1 and sy==1 and sz==1 and u==3 and v==4)
            placed=true
            local key=variant=="league_plinth" and variant or finish or "standard"
            if builders[key] then
                assert(builders[key]==draw,"expected a shared statue mesh")
                return
            end
            builders[key]=draw
            local m=Mesh.new({getDimensions=function() return 16,16 end})
            draw(m)
            local back,front,base,panel=false,false,false,false
            local top,halfWidth,halfDepth=0,0,0
            local muzzle,shoulders,haunches=0,0,0
            local sockets={{},{}}
            local tips={}
            for _,p in ipairs(m.vertices) do
                top=math.max(top,p[2]*16)
                halfWidth=math.max(halfWidth,math.abs(p[1]*16-8))
                halfDepth=math.max(halfDepth,math.abs(p[3]*16-8))
                assert(p[1]>=0 and p[1]<=1 and p[3]>=0 and p[3]<=1 and p[2]>=0)
                if near(p[2],0) then base=true end
                local height=p[2]*16-11.65
                if height>0 then
                    local extent=math.abs(p[1]*16-8)
                    if height>9 then muzzle=math.max(muzzle,p[3]*16-8)
                    elseif height>5.5 then shoulders=math.max(shoulders,extent)
                    else haunches=math.max(haunches,extent) end
                    -- Both sockets have a shadowed brow and a matte stone inset.
                    local z=p[3]*16-8
                    if height>11 and height<13.4 and extent>1 and extent<3.5 and z>3.5 and z<5.5 then
                        local eye=sockets[p[1]<.5 and 1 or 2]
                        assert(math.max(p[10],p[11],p[12])<.8,"bright eye highlight")
                        if p[7]<0 and p[10]<.4 then eye.brow=true end
                        if p[7]>.2 and p[7]<.4 and p[10]>.5 then eye.stone=true end
                    end
                    -- The horn and claw tips share the matte stone palette.
                    local tip
                    if height>14 and extent>4 then tip="horn"
                    elseif z>5.8 and height<1 then tip="toe"
                    elseif z>6 and height>3 and height<5 then tip="finger" end
                    if tip then
                        assert(math.max(p[10],p[11],p[12])<.8,"bright "..tip.." tip")
                        tips[tip]=true
                    end
                    assert(p[9]<0,"figure uses a cutout")
                    if p[8]<-.5 and p[3]<.4 then back=true end
                    if p[8]>.5 and p[3]>.65 then front=true end
                end
                if p[9]>=0 then
                    assert(near(p[8],1) and p[14]>=1 and p[16]<=2)
                    assert(near(p[14]*16,finish=="plain" and 20 or variant=="league_plinth" and 21.36 or 21.83))
                    panel=true
                end
            end
            assert(base and panel and back and front,"incomplete Gym carving")
            assert(tips.horn and tips.toe and tips.finger,"missing stone horns or claws")
            for _,eye in ipairs(sockets) do assert(eye.brow and eye.stone,"missing carved eye") end
            -- Keep the raised snout and broad silhouette without stretching the base.
            assert(muzzle>7.4 and shoulders>6.7 and haunches>6.6,"narrow Gym carving")
            -- The reference has a 16 px square base and a 26.97 px horn tip.
            assert(near(halfWidth,8) and near(halfDepth,8) and math.abs(top-26.97)<.01,"stretched Gym carving")
        end
        module("exhibits").statue(module("parts").at(nil,g,3,5,3,4,.375),variant)
        assert(contact and placed)
    end
    module("furniture")(function(_,key,_,_,spec)
        if key=="gym_statue" then check(spec.finish) end
    end)
    assert(builders.standard and builders.plain and builders.standard~=builders.plain)
    check(nil,"league_statue")
    check(nil,"league_plinth")
    -- The clinic floor renderer bypasses the normal exhibits pass.
    -- A gate carving spans two painted rows but only the base owns it.
    local obj={root="gym_statue",owner="exhibits.lua",x=2,z=2,top=1}
    local g={at=function() return {object=obj} end,contact=noop}
    local count=0
    function instances.place(grid,draw,x,y,z,sx,sy,sz,u,v)
        assert(grid==g and draw==builders.standard and x==2 and y==0 and z==2)
        assert(sx==1 and sy==1 and sz==1 and u==2 and v==1)
        count=count+1
    end
    for z=1,2 do module("clinic").populate(nil,g,2,z) end
    assert(count==1,"missing or duplicate carving at the clinic gate")
    instances.place=nil
end

-- A pile consists of separate closed fragments. No rotation can cross
-- a cell boundary, and even the loose chips stay on the stone artwork.
do
    local pile=module("stonepile")
    local g,seen,placed={contact=noop},{},{}
    local mask=pile.art[5]
    local function inside(x,y)
        for _,span in ipairs(mask) do
            if y>=span[1] and y<span[2] then return x>=span[3] and x<span[4] end
        end
        return x>=0 and x<15 and y>=0 and y<15
    end
    function instances.place(grid,draw,x,y,z,sx,sy,sz,u,v)
        assert(grid==g and x==u and z==v and y==0 and sx==1 and sz==1)
        assert(not placed[x] or placed[x]==draw,"rubble moved on rebuild")
        placed[x]=draw
        if seen[draw] then return end
        seen[draw]=true
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        draw(m)
        local edges,feet,high={},0,0
        local function key(a) return ("%.6f %.6f %.6f"):format(a[1],a[2],a[3]) end
        for i,vtx in ipairs(m.vertices) do
            local x0,h,z0=vtx[1],vtx[2]*sy,vtx[3]
            assert(x0>=0 and x0<=1 and z0>=0 and z0<=1 and h>=0 and h<.75,"rubble outside its footprint")
            high=math.max(high,h)
            for row=math.floor(vtx[14]*16),math.ceil(vtx[16]*16)-1 do
                for col=math.floor(vtx[13]*16),math.ceil(vtx[15]*16)-1 do
                    assert(inside(col,row),"floor on broken stone")
                end
            end
            if i%3==1 and vtx[7]<-.99 then
                assert(h==0,"inverted stone face")
                feet=feet+1
            end
        end
        for i,id in ipairs(m.indices) do
            local a,b=key(m.vertices[id]),key(m.vertices[m.indices[i%3==0 and i-2 or i+1]])
            assert(a~=b and not edges[a..":"..b],"doubled rubble edge")
            edges[a..":"..b]=b..":"..a
        end
        for _,reverse in pairs(edges) do assert(edges[reverse],"open stone face") end
        assert(feet>12 and high>.35,"missing rubble fragments")
    end
    for x=0,3 do pile.place(g,x,0) end
    for x=0,3 do
        assert(placed[x] and placed[x]~=placed[x-1],"repeating stone orientation")
        pile.place(g,x,0)
    end
    instances.place=nil
end

-- Check the production masks against the art actually drawn. Every
-- sampled row keeps its native pitch, including the cloth's corner.
do
    local seen,areas={},{gym_badge=170,switch_statue=263}
    module("furniture")(function(_,key,_,_,spec)
        if not areas[key] then return end
        seen[key]=true
        local statue=key~="gym_badge"
        local obj={root=key,key=key,art=spec.art,finish=spec.finish,x=0,z=0}
        local g={contact=noop,at=function() return {object=obj} end,key=function() return 0 end,panel={}}
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        if key=="switch_statue" then
            module("mansion").draw(m,g,obj)
        else
            module("gym").mount(m,g,obj,0,27/rise)
            assert(g.panel[0]==0x283)
        end
        local line,lean,cap,base,area=nil,nil,false,false,0
        for _,v in ipairs(m.vertices) do
            if v[9]>=0 and v[14]<1 then
                local offset=(v[3]*depth-v[2]*rise-v[5])*16
                line=line or offset
                assert(near(offset,line) and near(v[1],v[4]),"distorted "..key)
                -- Four vertices share each strip's source rectangle.
                area=area+((v[15]-v[13])*16)*((v[16]-v[14])*16)/4
                if statue then
                    lean=lean or v[7]
                    assert(lean>.1 and near(lean,v[7]) and v[8]>.9,"figure not on angled billboard")
                elseif near(v[7],1) then cap=true
                elseif near(v[8],1) and near(v[14]*16,5) and near(v[16]*16,12) then base=true end
            elseif statue and near(v[2],0) and v[3]*16>14 then base=true end
        end
        assert(base and (key=="switch_statue" or cap) and near(area,areas[key]),"missing "..key.." artwork or support")
    end)
    for key in pairs(areas) do assert(seen[key],key) end
end

-- A side texture cannot supply the forward windows. Both cabins
-- need a swept windscreen and two glazed corners facing the bow.
do
    local m=Mesh.new({getDimensions=function() return 64,64 end})
    module("vessels").ferry(module("parts").at(m,nil,0,0))
    local glass={{},{}}
    for _,v in ipairs(m.vertices) do
        if v[9]==22 and near(v[14]*64,45) and (v[15]-v[13])*64<11 then
            local cabin=glass[v[2]*16<15.6 and 1 or 2]
            assert(v[6]<-.25,"glass does not face bow")
            if near(v[8],0) then cabin.front=v[7]>.4
            elseif v[8]<0 then cabin.left=true
            else cabin.right=true end
        end
    end
    -- Each fin rises from its own runner and sweeps aft to a narrow crest.
    for _,side in ipairs({-1,1}) do
        local foot,crest,tip,keel,deck=math.huge,math.huge,0,0,0
        local trailing,shoulderTop,shoulderBase=0,0,0
        for _,v in ipairs(m.vertices) do
            local x,y,z=v[1]*16,v[2]*16,side*(v[3]*16-17)
            if z>10 and x>45 then
                if near(y,9.95) then foot,trailing=math.min(foot,x),math.max(trailing,x) end
                if near(y,14.55) then shoulderTop=math.max(shoulderTop,x) end
                if near(y,10) then shoulderBase=math.max(shoulderBase,x) end
                if y>=16 then crest,tip=math.min(crest,x),math.max(tip,x) end
                if y<0 then keel=math.max(keel,x) end
                if near(y,10.17) then deck=math.max(deck,x) end
            end
        end
        assert(crest-foot>3 and tip-crest>=5 and math.abs(trailing-tip)<1,"fin lost its upright back")
        assert(shoulderTop>=tip and shoulderBase-shoulderTop>5 and math.abs(deck-shoulderBase)<.1,
            "missing separate slope behind fin")
        assert(deck>62 and math.abs(deck-keel)<1,"stern should drop straight to the waterline")
    end
    -- Each rear pane spans the cabin between its posts, with a bright sill.
    for _,level in ipairs({{8.85,15.56,15},{15.56,20.44,12}}) do
        local low,high,width=unpack(level)
        local left,right,sill=32,0,false
        for _,v in ipairs(m.vertices) do
            local x,y,z=v[1]*16,v[2]*16,v[3]*16
            if x>52 and y>low and y<high and v[6]>.5 and v[7]>.4 and near(v[8],0) then
                if near(v[10]*255,58) and near(v[12]*255,107) then
                    left,right=math.min(left,z),math.max(right,z)
                elseif v[10]>.85 and y<low+1.5 then sill=true end
            end
        end
        assert(sill and right-left>=width,"missing framed rear glass")
    end
    -- Moving up the cabin pulls the rear edge forward on both levels.
    local function rear(y)
        local x=0
        for _,v in ipairs(m.vertices) do
            if near(v[2]*16,y) and math.abs(v[3]*16-17)<=7 then x=math.max(x,v[1]*16) end
        end
        return x
    end
    assert(rear(20.44)>49 and rear(8.85)>rear(15.56)+3 and rear(15.56)>rear(20.44)+2,"upright cabin back")
    assert(math.abs(rear(8.89)-rear(.2))<1,"transom should follow the runner ends")
    for _,c in ipairs(glass) do assert(c.front and c.left and c.right,"missing ferry window") end
end

-- All four feet must land on the same mat surface, including those
-- on the dark binding. Raise the seat and its occupant together.
do
    local mat=build("roofobjects","patio_mat",4,4)
    local surface=.4
    for _,v in ipairs(mat) do
        assert(near(v[2]*16,0) or near(v[2]*16,surface),"stepped patio mat")
        if math.abs(v[7])>.99 then
            assert(near(v[2]*16,v[7]>0 and surface or 0),"inverted mat surface")
        end
    end
    for _,side in ipairs({"left","right"}) do
        local chair,_,_,_,levels=build("roofobjects","patio_chair",1,1,nil,side)
        local corners,count={},0
        for _,v in ipairs(chair) do
            assert(v[2]*16>=surface-.001,"chair leg through patio mat")
            if near(v[2]*16,surface) then
                local k=v[1]..","..v[3]
                if not corners[k] then corners[k],count=true,count+1 end
            end
        end
        assert(count==16 and near(levels[0]*16,5.71+surface),"patio chair support")
    end
end

-- Match the five drapes, narrow tucks and broad foot of the native
-- 32 x 36 sprite in projection. The old pointed hem fell over two rows.
do
    local vs,height,supports,_,levels=build("roofobjects","patio_table",2,3)
    assert(supports==4 and math.abs(height-36)<1,"patio table")
    for _,y in pairs(levels) do assert(near(y*16,17.4)) end
    local top,hem,foot=false,{},{}
    for _,v in ipairs(vs) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        assert(v[9]==-2 and y>=.4-.001 and y<=17.401,"open or misplaced patio surface")
        if near(y,17.4) and near(v[7],1) and near(v[10],230/255) then top=true end
        if z>36.5 and y<13 and v[10]<.4 then
            local column=math.floor(x+.5)
            local row=(z-3)*depth+(17.3-y)*rise
            hem[column]=math.max(hem[column] or 0,row)
        end
        if near(y,.4) and z>34.5 then foot[math.floor(x+.5)]=true end
    end
    assert(top and foot[14] and foot[16] and foot[18],"missing linen or pointed patio foot")
    for _,x in ipairs({5,10,15,20,25}) do
        assert(math.abs(hem[x]-31)<.25 and near(hem[x],hem[x+2]),"pointed patio fold")
    end
    for _,x in ipairs({4,8,13,18,23,28}) do
        assert(math.abs(hem[x]-30)<.25,"missing patio tuck")
    end
end

-- Each handle should project beyond its own door, with no second
-- handle stretching across the gap between the two doors.
for _,key in ipairs({"drawers","fridge"}) do
    local vs,height=build("domestic",key,1,3)
    assert(math.abs(height-(key=="drawers" and 22 or 27))<.4,key)
    local front=-math.huge
    for _,v in ipairs(vs) do if v[9]>=0 then front=math.max(front,v[3]) end end
    local lower,upper=false,false
    for _,v in ipairs(vs) do
        if (v[3]-front)*16>.3 then
            local x,y=v[1]*16,v[2]*16*rise
            assert((key=="fridge" and x>=3 and x<=5) or (key=="drawers" and x>=7 and x<=8))
            if y<height/3 then lower=true else upper=true end
        end
    end
    assert(lower and upper,key.." missing pull")
end

-- Burgled house: ransacked storage. The ransacked hutch and dresser keep
-- the intact bodies. Each pulled drawer projects two rows past the case
-- front, extending the outline by those rows, and the hutch has no bin.
do
    local function measure(key,w)
        local vs,height=build("domestic",key,w,3)
        local right,front=-math.huge,-math.huge
        local back=math.huge
        for _,v in ipairs(vs) do back=math.min(back,v[3]*16) end
        for _,v in ipairs(vs) do
            -- The wall decal behind the hutch is not part of the case.
            if v[3]*16>back+.1 then right=math.max(right,v[1]*16) end
            if v[9]>=0 or key=="ransacked_hutch" then front=math.max(front,v[3]*16) end
        end
        return height,right,front,vs
    end
    local h,right=measure("hutch",2)
    local oh,oright,ofront,vs=measure("ransacked_hutch",2)
    assert(right>27 and oright<=24.01,"ransacked hutch should have no wastebasket")
    -- The fit origin is one cell above the upper wall row.
    assert(math.abs((ofront-31.25)*depth-2)<.05 and oh>h+1,"hutch drawer should reach row 42")
    local low,high,contact=math.huge,-math.huge,false
    for _,v in ipairs(vs) do
        if v[3]*16>31.3 then
            if v[6]>.35 and v[7]>.85 then
                low,high=math.min(low,v[2]*16),math.max(high,v[2]*16)
            end
            if near(v[2],0) and v[1]*16>8 then contact=true end
        end
    end
    assert(contact and high-low>5,"tilted drawer must have a deep well and touch down on the right")
    local dh,_,dfront=measure("drawers",1)
    local oh2,_,ofront2=measure("ransacked_drawers",1)
    assert(math.abs(dh-22)<.4 and math.abs(oh2-24)<.4,"dresser drawer should reach row 42")
    assert(ofront2-dfront>=2/depth-.1,"dresser drawer projection")
end

-- Both ends of the octagonal top need their own supports. The chamfer
-- runs one projected row per column and continues through all four bends.
for _,key in ipairs({"reading_table","conference_table"}) do
    local w=key=="reading_table" and 4 or 5
    local vs,height,supports,corners,levels=build("study",key,w,4)
    assert(supports==w*3 and corners==4*(2*(w-1)+4),key)
    -- Rows 43 to 52 comprise two gold rows, one outline and seven
    -- exposed leg rows. Books and the display rest on the same plane.
    assert(near(height,48*depth+10),key.." tabletop height")
    for _,y in pairs(levels) do assert(near(y*16*rise,10),key.." support height") end
    local bends,lip,ball,lower={},{},false,false
    for _,v in ipairs(vs) do
        if v[2]>1.5 then
            assert(math.abs(v[10]-v[11])<.08,"display must use grey enamel")
            if v[2]>2 then ball=true end
        end
        if v[2]*16>22 and v[10]>.85 and v[7]<0 and v[8]>.1 then
            assert(v[2]*16>=10/rise-12.1+19.9,"lower shell sinks into display stand")
            lower=true
        end
        local outer=v[1]<=1 or v[1]>=w-1
        if near(v[3]*16,48) and near(v[8],1) and near(v[1]*16,13) then
            lip[math.floor(v[2]*16*rise+.5)]=true
        end
        if outer and near(v[2]*16*rise,10) and near(v[7],0) and math.abs(v[6])>.1 and math.abs(v[8])>.1 then
            assert(near(math.abs(v[8]/v[6]),depth))
            bends[(v[6]>0 and 1 or 2)+(v[8]>0 and 2 or 0)]=true
        end
    end
    assert(lower==ball and ball==(key=="conference_table"),"missing display ball or wrong table")
    assert(lip[7] and lip[8] and lip[10],key.." apron")
    for i=1,4 do assert(bends[i],"missing bend") end
end

-- One or two complete workstations. The blue mouse pad must end before
-- the front rail even on the short museum table.
for _,key in ipairs({"terminal","workstation"}) do
    local w=key=="terminal" and 1 or 2
    local vs,height,supports,corners=build("study",key,w,w+2)
    assert(supports==w*(w+1) and corners==w*16,key)
    assert(math.abs(height-(w*16+23))<.1,key)
    local pad=false
    for _,v in ipairs(vs) do
        if near(v[10]*255,0x52) and near(v[11]*255,0x94) and near(v[12]*255,0xc5) then
            assert(v[3]<w+1,"pad projects past worktop")
            pad=true
        end
    end
    assert(pad)
end

-- The glass on the CRT faces the left stool. Both hinged panels face
-- right and the only atlas samples should be their two keyboard patches.
do
    local g={contact=noop,glow=noop,propHeights={},key=function(x,z) return z*32+x end}
    function g:mid(x,z) return z==-1 and (x==0 and 0x3e3 or 0x3e5) or 0 end
    local function desk(mid,lights)
        local obj={key="rocket_computer_desk",owner="worktops.lua",left=0,top=0,mid=mid}
        local m=Mesh.new({getDimensions=function() return 16,16 end})
        local count=0
        function g:glow() count=count+1 end
        assert(module("worktops").fit(m,g,1,1,obj,noop) and obj.drawn and count==lights)
        return m
    end
    local m,solo=desk(0x2c4,2),desk(0x2ba,0)
    -- Same desk and CRT, with no keyboard texture or laptop geometry on the right.
    assert(#solo.indices==1006*3)
    for i,v in ipairs(solo.vertices) do
        assert(v[9]<0 and (v[1]*16<16 or v[2]*16<17))
        for j,value in ipairs(v) do assert(value==m.vertices[i][j]) end
    end
    local lids,keys={},{}
    local rearLow,rearHigh,rearNear,rearFar=100,-100,-100,100
    local glass,lo,hi=0,100,-100
    for _,v in ipairs(m.vertices) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        assert(x>=0 and x<=32 and y>=0 and z>=-2 and z<=36)
        lo,hi=math.min(lo,z*depth-y*rise),math.max(hi,z*depth-y*rise)
        -- The rear of the CRT must keep the full height and width of the bezel.
        if x>14 and x<15 and y>20 then
            rearLow,rearHigh=math.min(rearLow,y),math.max(rearHigh,y)
            rearNear,rearFar=math.max(rearNear,z),math.min(rearFar,z)
        end
        if v[9]>=0 then
            local row=v[14]*16
            assert(v[9]==21 and v[7]>.99 and v[13]*16==22 and v[15]*16==28 and v[16]*16==row+8)
            keys[row]=true
        elseif near(v[10]*255,0x9c) and near(v[12],1) then
            assert(x>16 and v[6]>.8 and v[7]>.5)
            lids[z<21 and 1 or 2]=true
        elseif x<3 and y>21 and v[6]<-.95 and near(v[10]*255,0x52) then
            glass=glass+1
        end
    end
    assert(rearHigh-rearLow>11.4 and rearNear-rearFar>14.3)
    assert(glass>=24 and keys[6] and keys[22] and lids[1] and lids[2])
    assert(math.abs(hi-lo-40)<1.5 and #m.indices==1302*3)
end

-- Seven Silph monitors use the warehouse cabinet. A stamped screen or
-- two separated halves will not produce the same left-facing glass.
do
    local vs=build("worktops","office_table",3,7,{[32]=0x2bb,[64]=0x2c3,[96]=0x2bb,[128]=0x2c3})
    local monitors={}
    for _,v in ipairs(vs) do
        if v[1]*16<3 and v[2]*16>22 and v[6]<-.95 and near(v[10]*255,0x52) then
            monitors[v[3]<4 and 1 or 2]=true
        end
    end
    assert(monitors[1] and monitors[2],"missing Silph CRT")
    local m=Mesh.new({getDimensions=function() return 16,16 end})
    module("deskcomputers").counter(module("parts").at(m,{glow=noop},0,0))
    local keyboard,glass=false,false
    for _,v in ipairs(m.vertices) do
        assert(v[1]>=0 and v[1]<=1 and v[3]>=0 and v[3]<=1,"laptop outside counter")
        if v[9]>=0 then
            assert(v[13]*16==4 and v[14]*16==7 and v[15]*16==10 and v[16]*16==15)
            keyboard=true
        elseif near(v[10]*255,0x9c) and near(v[12],1) then
            assert(v[6]<-.8 and v[7]>.5,"counter screen facing away from keyboard")
            glass=true
        end
    end
    assert(keyboard and glass)
end

-- Opposite handedness changes the screen normal. Neither the stepped
-- floor of the old screen nor a single vertical slab may return.
for _,key in ipairs({"office_table","metal_table"}) do
    local office=key=="office_table"
    local vs,_,supports,corners=build("worktops",key,3,4,{[32]=office and 0x2c4 or 0x391})
    assert(corners==16 and supports==(office and 6 or 9),key)
    local glass=false
    for _,v in ipairs(vs) do
        if near(v[10]*255,0x9c) and near(v[11]*255,0xd5) and near(v[12],1) then
            assert(v[6]*(office and 1 or -1)>.5 and v[7]>.5 and near(v[8],0),key)
            glass=true
        end
    end
    assert(glass,key.." missing glass")
end
print("Verified furniture supports, planters, tablecloth, statues, banner, ferry glass, pulls, tabletops, pads and screens")
