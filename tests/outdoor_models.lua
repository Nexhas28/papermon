-- Build actual instance prototypes and street props without a GPU or imported tiles.
local function noop() end
local modules={banks={},art={ground=noop,tile=function(_,id) return id end}}
local function import(name)
    if not modules[name] then
        local chunk=assert(loadfile("mods/papermon/"..name..".lua"))
        setfenv(chunk,setmetatable({love={graphics={}}},{__index=_G}))
        modules[name]=chunk({},import)
    end
    return modules[name]
end
local F,shapes,Street=import("fences"),import("fenceshapes"),import("streets")
local Mesh=import("mesh")
local unit={getDimensions=function() return 16,16 end}
local function near(a,b) return math.abs(a-b)<1e-5 end
-- The stone must be a closed, faceted solid. Foam belongs to the field
-- only and must not add to the projected size of the catalogue preview.
local function offshore(key,size,faces,sides)
    local build=import("reefs")[key]
    local m=Mesh.new(unit)
    build(m,true)
    assert(#m.indices==3*faces)
    local edges={}
    local left,right,top,bottom=100,-100,100,-100
    for i,k in ipairs(m.indices) do
        local v=m.vertices[k]
        local x,row=16*v[1],16*(v[3]*Mesh.outdoorDepth-v[2]*Mesh.indoorRise)
        left,right=math.min(left,x),math.max(right,x)
        top,bottom=math.min(top,row),math.max(bottom,row)
        assert(v[9]==-2 and v[13]==0 and v[14]==0 and v[15]==0 and v[16]==0,"stone samples water")
        assert(near(v[6]^2+v[7]^2+v[8]^2,1) and (v[7]>=0 or near(v[7],-1) and v[2]<0),"bad rock normal")
        local next=m.vertices[m.indices[i%3==0 and i-2 or i+1]]
        local a,b=table.concat(v,",",1,3),table.concat(next,",",1,3)
        assert(a~=b and not edges[a.."/"..b],"collapsed or repeated rock edge")
        edges[a.."/"..b]=b.."/"..a
    end
    for _,reverse in pairs(edges) do assert(edges[reverse],"open rock seam") end
    assert(near(right-left,size) and math.abs(bottom-top-size)<1,"oversized offshore rock")
    local field=Mesh.new(unit)
    build(field)
    assert(#field.indices==#m.indices+6*sides)
    for i=#m.vertices+1,#field.vertices do
        local v=field.vertices[i]
        assert(v[9]==13 and near(v[2],.009),"foam off the waterline")
    end
end
offshore("split_reef",14,200,19)
offshore("reef_crag",16,170,16)

do
    local Water,Reefs,Art=import("water"),import("reefs"),import("reefart")
    local contacts=0
    local g={x0=0,z0=0,key=function(x,z) return z*4+x end,sampleOr=function() return 0,0 end}
    function g:contact(x,z) assert(x==1 and z==1);contacts=contacts+1 end
    function g:pixel(_,id) return (id==0x110 or id==0x1f8) and 0xacbdcd or 0x417bff end
    local cells={}
    function g:at(x,z) return cells[self.key(x,z)] end
    for i,id in ipairs({0x1f8,0x111,0x118,0x119}) do
        cells[g.key((i-1)%2,math.floor((i-1)/2))]={pair="sea",mid=id,coll=7,beh=0x15}
    end
    local head=g:at(0,0)
    assert(Art.match(g,0,0,head).key=="split_reef")
    head.coll=0
    assert(not Art.part(g,head),"matched unblocked water")
    head.coll=7
    local m=Mesh.new(unit)
    -- Start with the opposite quarter, as at a patch boundary.
    for z=1,0,-1 do for x=1,0,-1 do
        local c=g:at(x,z)
        assert(Water.tile(m,g,x,z,c) and c.water and c.coll==7)
    end end
    assert(#g.instances[Reefs.split_reef]==1 and contacts==1,"duplicate offshore rock")
    assert(#m.indices==5*6,"missing bank or water under rock")
end

-- Use the same pixel-space builders and materials as the quay scanner.
local function quayside(name,w,h)
    local m=Mesh.new(unit)
    import("quay")[name](import("parts").at(m,{contact=noop,glow=noop},0,0))
    local x0,x1,top,bottom=100,0,100,-100
    for _,v in ipairs(m.vertices) do
        local row=16*(v[3]*Mesh.outdoorDepth-v[2]*Mesh.indoorRise)
        top,bottom=math.min(top,row),math.max(bottom,row)
        x0,x1=math.min(x0,v[1]*16),math.max(x1,v[1]*16)
        assert(near(v[6]^2+v[7]^2+v[8]^2,1),"degenerate dock face")
    end
    assert(math.abs(x1-x0-w)<.55 and math.abs(bottom-top-h)<1,
        string.format("%s projects to %.2f x %.2f",name,x1-x0,bottom-top))
    return m.vertices
end
do
    local tops,face,lip={},0,0
    for _,v in ipairs(quayside("crate",15,14)) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        if v[9]>=0 then
            assert(v[9]==21 and v[8]>.99 and near(z,14) and near(v[4]*16,x))
            assert(near(v[5]*16,14-y*Mesh.indoorRise) and near(v[14]*16,9) and near(v[16]*16,14))
            face=face+1
        elseif y>10 and v[7]>.99 then
            tops[x<7.5 and 1 or 2]=true
        elseif near(y*Mesh.indoorRise,5) and v[7]>.99 then lip=lip+1 end
    end
    assert(tops[1] and tops[2] and face==6 and lip==42,"cargo, handle board or rim missing")
end
do
    local contacts,panels,glass={},0,false
    for _,v in ipairs(quayside("truck",45,32)) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        if y<3 then
            assert((z<=8 or z>=24) and math.min(math.abs(x-14),math.abs(x-36))<=4,"solid axle")
            if near(y,0) then contacts[(x>24 and 2 or 0)+(z>16 and 2 or 1)]=true end
        end
        if v[9]>=0 then
            assert(v[9]==21 and v[16]*16<=26 and v[15]*16<=45,"sampled ground shadow")
            if near(v[14]*16,6) then
                assert(v[7]>.99 and y<14 and z>=6 and z<=26)
                panels=panels+1
            elseif near(v[14]*16,21) and x>20 then
                assert(v[8]>.99 and y<=16.3 and z>28)
                panels=panels+1
            end
        elseif v[6]<-.6 and v[7]>.4 and y>14 and y<22 then glass=true end
    end
    assert(#contacts==4 and glass and panels==8,"missing wheel, windscreen, bed or stripe")
end
do
    local folds,roof,fascia={},0,0
    for _,v in ipairs(quayside("canopy",48,34)) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        if y<=22.4 then assert(x<4 or x>44,"blocked pier walkway") end
        if v[9]>=0 then
            assert(v[9]==21 and near(x,v[4]*16))
            if v[7]>.8 then
                assert(near(v[14]*16,-3) and near(v[16]*16,10),"roof samples the fascia")
                roof=roof+1
            else
                assert(v[8]>.99 and near(v[14]*16,10) and near(v[16]*16,16))
                fascia=fascia+1
            end
            if near(v[5]*16,10) then
                local a=folds[x]
                if a then assert(near(a[1],y) and near(a[2],z),"detached corrugation")
                else folds[x]={y,z} end
            end
        end
    end
    assert(roof==25*6 and fascia==roof and folds[1][1]>folds[3][1])
end
do
    local rings,top,board={},0,0
    for _,v in ipairs(quayside("beacon",24,48)) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        top=math.max(top,y)
        if v[9]>=0 then
            assert(v[9]==21 and v[8]>.99 and near(z,28))
            assert(near(v[4]*16,x) and near(v[5]*16,32-y*Mesh.indoorRise))
            board=board+1
        elseif v[10]>.82 and v[11]<.48 then
            assert(near((x-16)^2+(z-16)^2,64),"stripe separated from base")
            rings[y]=true
        end
    end
    assert(board==12 and rings[15.9] and rings[19.5] and near(top,57.8))
end
-- Look along the field camera at the emitted ferry terminal. A sample is
-- the colour and Z of the nearest face, or nil where the water shows through.
do
    local Landings=import("landings")
    local m=Mesh.new(unit)
    Landings.terminal(import("parts").at(m,{contact=noop},0,0),true)
    local rise,depth=Mesh.indoorRise,Mesh.outdoorDepth
    local points,x0,x1,top,bottom={},100,-100,100,-100
    for i,v in ipairs(m.vertices) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        points[i]={x,z*depth-y*rise,z*rise+y*depth}
        x0,x1=math.min(x0,x),math.max(x1,x)
        top,bottom=math.min(top,points[i][2]),math.max(bottom,points[i][2])
        assert(v[9]<0,"terminal samples the map")
        assert(y<46,"ridge above the flat sheet")
        assert(z>=17 and z<=80,"terminal covers the surfable row or open water")
    end
    assert(near(x0,-15) and near(x1,95) and bottom-top>63 and bottom-top<66,"terminal is out of proportion")
    local function seen(x,row)
        local best,colour
        for i=1,#m.indices,3 do
            local a,b,c=points[m.indices[i]],points[m.indices[i+1]],points[m.indices[i+2]]
            local d=(b[1]-a[1])*(c[2]-a[2])-(c[1]-a[1])*(b[2]-a[2])
            if math.abs(d)>1e-9 then
                local u=((x-a[1])*(c[2]-a[2])-(c[1]-a[1])*(row-a[2]))/d
                local w=((b[1]-a[1])*(row-a[2])-(x-a[1])*(b[2]-a[2]))/d
                if u>=0 and w>=0 and u+w<=1 then
                    local k=a[3]+u*(b[3]-a[3])+w*(c[3]-a[3])
                    if not best or k>best then
                        local v=m.vertices[m.indices[i]]
                        best=k
                        colour=math.floor(v[10]*255+.5)*65536+math.floor(v[11]*255+.5)*256+math.floor(v[12]*255+.5)
                    end
                end
            end
        end
        return colour,best and best*rise+row*depth
    end
    -- Every rib runs from the back edge to the gutter without a crease.
    for i=0,9 do
        local x=i*8+4.5
        for row=-2,28,3 do
            assert(seen(x,row)==0xee9473,"broken roof rib")
            if i<9 then assert(seen(x+4,row)==0xde6a62,"broken roof valley") end
        end
    end
    -- The windows, arrow and stripes are painted on one upright front. A
    -- flat deck would bring each lower row closer to the camera.
    for row=39,53 do
        for _,x in ipairs({5,23,31,49,57,75}) do
            local _,z=seen(x,row)
            assert(z and math.abs(z-77.3)<.3,"terminal front is not upright")
        end
    end
    for _,x in ipairs({16,40,64}) do
        local colour,z=seen(x,39.5)
        assert(colour==0x414a6a and z>75 and z<77 and seen(x,40.6)==0xcddeee,"window hidden below the eave")
        assert(seen(x-6.8,39.5)==0xacbdcd,"windows run together")
    end
    -- Water stays visible through the top and front of every lattice.
    for _,x in ipairs({-8.75,-4.25,84.25,88.75}) do
        for _,row in ipairs({9.6,15.6,32.6,38.45}) do assert(not seen(x,row),"solid truss") end
    end
    assert(seen(40,47.5)==0xee9473 and seen(36.5,47.5)==0xcd524a and seen(34.5,47.5)==0xcddeee,"arrow out of place")
    for _,x in ipairs({10,70}) do
        assert(seen(x,47.5)==0x4a83c5 and seen(x,48.5)==0xacbdcd and seen(x,50)==0x4a83c5,"missing wall stripe")
    end
    for x=1,39 do
        for row=2,58,4 do
            assert((seen(x-15.5,row)==nil)==(seen(95.5-x,row)==nil),"lopsided terminal")
        end
    end

    -- The boarding gate finds one terminal and continues the wave pattern
    -- painted beside its trusses, not the deeper channel.
    local Art,tile,pixel=modules.art,modules.art.tile,modules.art.pixel
    local tiles={}
    function Art.tile(_,id)
        tiles[id]=tiles[id] or {id=id}
        return tiles[id]
    end
    function Art.pixel(_,t,x)
        if t.id==0x2e9 then return x%8<4 and 0xee9473 or 0xde6a62 end
        return ({[0x12b]=1,[0x273]=2,[0x276]=3,[0x282]=2})[t.id] or 0
    end
    local ids={{0x282,0x2e8,0x2e9,0x2e9,0x2e9,0x2ea,0x286},{0x290,0x2f0,0x2f1,0x2f1,0x2f1,0x2f2,0x296}}
    local cells={}
    for z=0,5 do for x=0,6 do
        local row=ids[z]
        cells[z*7+x]={mid=row and row[x+1] or 0x2eb,coll=7,beh=0,pair="sea"}
    end end
    for x=2,4 do cells[x]={mid=0x2e1+x,coll=0x71,beh=x==3 and 0x65 or 0,pair="sea"} end
    local g={sources={sea={}},contact=noop}
    function g:at(x,z) return x>=0 and x<7 and z>=0 and z<6 and cells[z*7+x] or nil end
    function g:mid(x,z) local c=self:at(x,z);return c and c.mid or -1 end
    function g:covered(x,z) return self:at(x,z)~=nil end
    local field=Mesh.new(unit)
    for z=0,5 do for x=0,6 do Landings.plan(field,g,x,z,g:at(x,z),.25) end end
    local foam,solid=0,0
    for i=1,#field.indices,3 do
        local v=field.vertices[field.indices[i]]
        if v[9]==13 then foam=foam+1;assert(near(v[2],.009),"foam off the waterline") else solid=solid+1 end
    end
    assert(foam==30 and solid>#m.indices/3 and solid<#m.indices/3+30,"terminal drawn more than once")
    for z=1,5 do for x=0,6 do assert(g:at(x,z).landing==0x273,"wrong water under the terminal") end end
    assert(g:at(3,0).berth and g:at(2,0).boarding and g:at(4,0).deck==.25)
    -- A deep channel must join the graded basin around the terminal. The
    -- plain swatch leaves a dark square where the sea is lighter.
    for wave,material in pairs({[0x276]=19,[0x273]=2,[0x12b]=2}) do
        local sea=Mesh.new(unit)
        local c={mid=0x2f1,coll=7,beh=0,pair="sea",landing=wave}
        local h={sources={sea={}},stand=noop}
        function h:motif(_,rows) return rows[1][1]==0x273 and rows[1][2]==0x276 and 8,4 end
        function h:sampleOr(id) assert(id==wave);return 0,0 end
        assert(import("bridges").tile(sea,h,2,3,c) and c.water and #sea.indices==6)
        assert((c.deep or false)==(wave==0x276),"deep water stops at the terminal")
        for _,v in ipairs(sea.vertices) do assert(v[9]==material,"seam in the water under the terminal") end
    end
    Art.tile,Art.pixel=tile,pixel
end
-- Outdoor bikes straddle two cells. The long handlebar stroke goes
-- across the path, not up the steering post.
do
    local Parks=import("parks")
    local m=Mesh.new(unit)
    local pair="general__rom_082d4af4"
    local cells={{pair=pair,mid=0x2e8},{pair=pair,mid=0x2e9}}
    local g={contact=noop}
    function g:mid(x) return cells[x].mid end
    function g:at(x) return cells[x] end
    Parks.plan(g,2,3,cells[2])
    assert(cells[1].cyclePath and cells[2].cycle)
    Parks.tile(m,g,2,3,cells[2])
    local left,right,north,south=16,0,16,0
    local grip,saddle,contacts=0,0,{}
    for _,v in ipairs(m.vertices) do
        local x,y,z=(v[1]-2)*16,v[2]*16,(v[3]-3)*16
        left,right=math.min(left,x),math.max(right,x)
        north,south=math.min(north,z),math.max(south,z)
        assert(v[9]==-2 and near(v[6]^2+v[7]^2+v[8]^2,1) and y>=-.001)
        if x<2 then grip=math.max(grip,y) else saddle=math.max(saddle,y) end
        if near(y,0) then contacts[math.floor(x+.5)]=true end
    end
    assert(near(left,-4) and near(right,16) and near(south-north,9))
    assert(near(grip,13.7) and near(grip-saddle,2.4),"steering height changed")
    assert(contacts[0] and contacts[12] and contacts[7],"missing tyre or stand contact")
    assert(#m.indices==1244*3,"incomplete bicycle mesh")

    -- Every shop stamp starts with the complete street bike. Only the
    -- red one adds a front basket and a stem bracket.
    local Exhibits=import("exhibits")
    local function shop(lead,id,floor,frame,saddleTop,handle,rim)
        g.primary="building__rom_082d4c5c"
        cells[1],cells[2]={mid=lead},{mid=id,coll=7}
        local fills,bike={},Mesh.new(unit)
        local function fill(x,z,w,h,mid)
            assert(z==3 and w==1 and h==1)
            fills[x]=mid
        end
        assert(Exhibits.fit(bike,g,2,3,id,{},fill,{}))
        assert(fills[1]==floor and fills[2]==0x29e)
        local extra=id==0x284 and 204*3 or 0
        assert(#bike.vertices==#m.vertices+extra and #bike.indices==#m.indices+extra)
        for i,index in ipairs(m.indices) do assert(index==bike.indices[i]) end
        local colours,rimLight,interior={}
        for i,v in ipairs(bike.vertices) do
            local ref=m.vertices[i]
            if ref then
                for j=1,9 do assert(near(v[j],ref[j]),"shop bicycle geometry changed") end
            else
                local x,y,z=(v[1]-2)*16,v[2]*16,(v[3]-3)*16
                assert(x>=-5.001 and x<.4 and y>8.3 and y<grip and z>north and z<south,
                    "basket must clear the tyre and stay inside the handlebars")
            end
            local rgb=0
            for j=10,12 do rgb=rgb*256+math.floor(v[j]*255+.5) end
            colours[rgb]=true
            if not ref and v[7]>.9 then
                local y=v[2]*16
                if rgb==0xffffff and y>12 then rimLight=true end
                if rgb==0xc5c5c5 and y<10 then interior=true end
            end
        end
        if id==0x284 then assert(rimLight and interior,"missing bright rim or recessed basket floor") end
        assert(colours[frame] and colours[saddleTop] and colours[handle] and colours[rim])
        assert(not colours[0x62a4de] and not colours[0xe6dea4],"street finish in the shop")
    end
    shop(0x283,0x284,0x29e,0xcd3129,0xf6c5c5,0x8b8b83,0x94524a)
    shop(0x281,0x282,0x2a3,0xf6f620,0xc5c5c5,0x7b7bf6,0x8b8b83)
    shop(0x2a2,0x282,0x29e,0xf6f620,0xc5c5c5,0x7b7bf6,0x8b8b83)
end

-- Celadon, Cerulean and Fuchsia use different roof art over the same
-- three walkable dirt tiles. Preserve both rounded sides of the path.
do
    local D=import("doorstep")
    local cap={0xd3,0xd4,0xd5}
    local g={}
    function g:mid(x,z) return z==4 and cap[x] or -1 end
    function g:swatch(i,j)
        assert(i==7 and j==1,"expected plain grass")
        return 10,0
    end
    function g:blocked(x,z) return z~=5 or x==self.wall end
    local m=Mesh.new(unit)
    for x=1,3 do
        assert(D.rearPath(m,g,x,5))
        local l=x==1 and x+1/16 or x
        local r=x==3 and x+15/16 or x+1
        if x~=2 then
            local a,c=m.vertices[1],m.vertices[3]
            assert(a[1]==(x==1 and x or r) and c[1]==(x==1 and l or x+1))
            assert(a[3]==5 and c[3]==6 and a[4]==10 and c[4]==10+1/16,"roof trim on grass")
        end
        local nextZ=5
        for i=x==2 and 1 or 5,#m.vertices,4 do
            local a,c=m.vertices[i],m.vertices[i+2]
            assert(a[1]==l and c[1]==r and a[3]==nextZ)
            assert(a[4]==l and c[4]==r and a[5]>=5 and c[5]<=5.5,"roof leaked onto the path")
            if nextZ==5 then assert(a[5]==5 and c[5]==5.5,"missing dirt or sill") end
            nextZ=c[3]
        end
        assert(nextZ==6)
        m=Mesh.new(unit)
    end
    assert(not D.rearPath(m,g,0,5) and not D.rearPath(m,g,4,5))
    g.wall=2
    assert(not D.rearPath(m,g,1,5))
    g.wall=nil
    cap[3]=1
    assert(not D.rearPath(m,g,2,5))

    -- Both warp lanes share a sill with a painted strip of shingles.
    -- The mesh must sample just the dirt and stone on all four tiles.
    local back={x=-1,z=6,w=8}
    local cells={{},{},{},{}}
    function g:at(x,z) return z==5 and cells[x] end
    function g:behavior(x,z) return z==5 and (x==2 or x==3) and 0x65 or 0 end
    cap[3],cap[4]=0xd4,0xd5
    g.wall=1
    D.rearLanding(g,back)
    assert(not cells[2].rearSill,"blocked cheek")
    g.wall=nil
    cap[3]=0xd5
    D.rearLanding(g,back)
    assert(not cells[3].rearSill,"narrower path")
    cap[3]=0xd4
    D.rearLanding(g,back)
    for x,c in ipairs(cells) do
        assert(c.rearSill and c.rearSill[1]==1 and c.rearSill[2]==4)
        m=Mesh.new(unit)
        assert(D.rearPath(m,g,x,5,c.rearSill))
        local area=0
        for i=1,#m.vertices,4 do
            local a,b=m.vertices[i],m.vertices[i+2]
            assert(a[4]==10 or a[5]>=5 and b[5]<=5.5,"shingles on rear step")
            area=area+(b[1]-a[1])*(b[3]-a[3])
        end
        assert(area==1,"gap or overlap in sill")
    end
end

-- Building a cut tree on arrival must read the crown only once.
-- Neighbours share an edge, but the end of a row and the beginning
-- of the next are on opposite sides and each needs its own wall.
do
    local Props=import("props")
    local reads,data=0,{}
    local counts={[0]=20,[1]=20,[31]=24,[32]=24,[167]=24}
    function data:getPixel(x,y)
        if y<=10 then reads=reads+1 end
        return 0,1,0,counts[y*16+x] and 1 or 0
    end
    local quad={getViewport=function() return 0,0,16,16 end}
    local sheet={width=16,height=16,quads={[0]=quad},imageData=data}
    local batch=Props.batch(unit)
    for x=1,2 do assert(Props.place(batch,95,sheet,x,0,0,0,0,{})) end
    assert(reads==16*11 and batch.draws[1][2]==2,"rescanned cut tree")
    for _,v in ipairs(batch.draws[1][1].vertices) do
        if v[9]==22 and v[5]%1==.5 then
            local key=math.floor(v[5])*16+math.floor(v[4])
            counts[key]=assert(counts[key],"unexpected cut tree sample")-1
        end
    end
    for _,n in pairs(counts) do assert(n==0,"missing or doubled crown edge") end
    -- A stationary event lends its placements to every frame's batch. A
    -- moving neighbour must not write its own position into that list.
    local kept=batch.draws[1]
    local lent=Props.batch(unit)
    lent.draws[1]={kept[1],kept[2],kept[3],shared=true}
    assert(Props.place(lent,95,sheet,3,0,0,0,0,{}))
    assert(#lent.draws==2 and #kept[3]==2 and lent.draws[2][3][1][1][1]==3,"changed a stationary prop")
    assert(kept[1].live==false,"field props keep a still room awake")

    -- The adjacent layout is offset into the patch before its actors
    -- appear. A prepared tree must exactly match a normal live build.
    local world={{ox=-7,oy=12,def={objects={{x=8,y=0,graphicsId=92},{x=8,y=2,graphicsId=95}}}}}
    local function patch()
        return {at=function(_,x,z) return x==1 and z==14 end}
    end
    local requests=0
    local sprites={_loaded={},prefetch=function(id,priority)
        assert(id==95 and priority==nil)
        requests=requests+1
    end}
    local function fresh()
        return {width=16,height=16,quads={[0]=quad},imageData=data}
    end
    local function placed(s,id)
        local b=Props.batch(unit)
        assert(Props.place(b,id or 95,s,1,0,0,0,0,{}))
        return b.draws[1][1]
    end
    local function equivalent(a,b)
        assert(#a.vertices==#b.vertices and #a.indices==#b.indices)
        for i,v in ipairs(a.vertices) do
            for j,k in ipairs(v) do assert(k==b.vertices[i][j],"changed staged prop") end
        end
        for i,k in ipairs(a.indices) do assert(k==b.indices[i]) end
    end
    local g=patch()
    Props.prepare(g,world,sprites)
    assert(requests==1 and reads==176,"blocking sprite lookup")
    local nextSheet=fresh()
    sprites._loaded[95]=nextSheet
    Props.prepare(g,world,sprites)
    assert(g.propWork and reads==352,"tree preparation did not yield")
    for _=1,16 do Props.prepare(g,world,sprites) end
    local a,b=placed(nextSheet),batch.draws[1][1]
    assert(not g.propWork and reads==352,"rebuilt a prepared tree")
    equivalent(a,b)
    -- A live request or changed sheet wins over an unfinished prototype.
    g,nextSheet=patch(),fresh()
    sprites._loaded[95]=nextSheet
    Props.prepare(g,world,sprites)
    local live=placed(nextSheet)
    Props.prepare(g,world,sprites)
    assert(not g.propWork and placed(nextSheet)==live,"live prop replaced after upload")
    g,sprites._loaded[95]=patch(),fresh()
    Props.prepare(g,world,sprites)
    sprites._loaded[95]=fresh()
    Props.prepare(g,world,sprites)
    assert(not g.propWork,"stale sheet survived replacement")
    g,sprites._loaded[95],requests=patch(),nil,0
    for _=1,64 do Props.prepare(g,world,sprites) end
    assert(not g.propWork and requests<=12,"retried an evicted sheet indefinitely")
    -- Both items are now in range. After the pickup completes, staging
    -- advances to the next uncached prop (capped at 12 eviction retries).
    g,sprites._loaded[92],requests={at=function() return true end},fresh(),0
    Props.prepare(g,world,sprites)
    assert(g.propWork and g.propWork.id==92 and g.propWork.thread,"pickup did not yield")
    for _=1,24 do Props.prepare(g,world,sprites) end
    assert(not g.propWork and g.propDone[92] and requests<=12,"did not finish advancing staged props")
    equivalent(placed(sprites._loaded[92],92),placed(fresh(),92))
end
-- Both lamp directions replace the north post. Joining the fence must
-- still connect all six half-cells, without drawing a picket in the base.
for _,side in ipairs({1,-1}) do
    local g={x0=0,z0=0,contact=noop,sources={},key=function(x,z) return z*8192+x end}
    local id=side==1 and 0x323 or 0x325
    local c,hood={},{{mid=side==1 and 0x324 or 0x32c},{},{mid=0x334}}
    for z=0,2 do c[z+1]={mid=id+8*z,pair="general__rom_082d4b3c"} end
    function g:at(x,z) return (x==1 and c or hood)[z+1] end
    function g:mid(x,z) return self:at(x,z).mid end
    function g:sampleOr(mid) return mid,0 end
    function g:glow(x,z) self.light={x,z} end
    import("parks").plan(g,1,0,c[1])
    for z=0,2 do assert(F.collect(nil,g,1,z,c[z+1],{z=z})) end
    F.join(g)
    local build=g.instanceOrder[1]
    local lamp=g.instances[build][1]
    assert(near(lamp[1],1.5+.25*side) and near(lamp[3],2.25))
    assert(near(g.light[1],lamp[1]+side*8.5/16) and near(g.light[2],lamp[3]))
    local posts=g.instances[g.instanceOrder[2]]
    assert(#posts==5 and #g.instances[g.instanceOrder[3]]==5)
    for _,p in ipairs(posts) do assert(near(p[1],lamp[1]) and not near(p[3],lamp[3])) end
    local m=Mesh.new(unit)
    build(m)
    local lens,head=false,false
    for _,v in ipairs(m.vertices) do
        local x,y=side*v[1]*16,v[2]*16
        assert(v[9]==-2 and x>=-3.36 and x<12.66,"detached streetlight decal")
        if x>5 and y<40 and near(v[10],1) then lens=true end
        if x>5 and y>47 then head=true end
    end
    assert(lens and head and #m.indices==432*3)
end
local function segment(...)
    local g={x0=0,z0=0,contact=noop,key=function(x,z) return z*8192+x end}
    function g.sampleOr(_,id) return id,0 end
    for _,q in ipairs({...}) do
        g.lift=q[4]
        F.place(g,q[1],q[2],"outdoor",assert(shapes[q[3]]))
    end
    g.lift=nil
    F.join(g)
    local build=g.instanceOrder[1]
    local part=Mesh.new(unit)
    part.solids={}
    build(part)
    part:join()
    return part,g.instances[build],g.instances[g.instanceOrder[2]] or {},g.instanceOrder[2]
end

-- A cap and every side of the shaft must meet at real edges. A square
-- decal on a round post, or a freestanding front skin, leaves open edges.
local function post(m)
    local edges,faces={},{}
    local function point(v)
        if v[9]==21 then
            assert(v[13]>=0 and v[14]>=0 and v[15]<=.5 and v[16]<=13/16,"sample escaped clean half-post")
            for k=6,8 do
                if math.abs(v[k])>(k==7 and .4 or .99) then faces[k*(v[k]>0 and 1 or -1)]=true end
            end
        end
        return string.format("%.6f/%.6f/%.6f",v[1],v[2],v[3])
    end
    for i=1,#m.indices,3 do
        for j=0,2 do
            local a,b=point(m.vertices[m.indices[i+j]]),point(m.vertices[m.indices[i+(j+1)%3]])
            assert(a~=b and not edges[a.." "..b],"degenerate or doubled post edge")
            edges[a.." "..b]=b.." "..a
        end
    end
    for _,reverse in pairs(edges) do assert(edges[reverse],"hole or stray face on post") end
    assert(faces[6] and faces[-6] and faces[8] and faces[-8] and faces[7],"missing cut face or shaft")
end
local picket,white,rails=segment({0,0,0xe7},{1,0,0xe7})
post(picket)
assert(#white==4 and #rails==2 and white[1][8]==0xe7,"white fence joint across tiles")
local function span(r,a,b)
    assert(near(r[1]-r[5]/2,a) and near(r[1]+r[5]/2,b),"rail must include both one-pixel tips")
end
span(rails[1],0,1)
span(rails[2],1,2)
local _,_,halves=segment({0,0,0xee},{1,0,0xef})
assert(#halves==2)
span(halves[1],.5,1)
span(halves[2],1,1.5)
-- The front and back follow one arch down to the ground. Project the
-- visible edge at every station and check the ink *under* each shoulder,
-- where using the rectangular texture alone used to clip the outline.
local rise,depth=Mesh.indoorRise,Mesh.outdoorDepth
local frontPlane=.75/depth
-- Check the actual beam ends at both heights and across a cell seam.
-- White rails butt against a plane, timber ties follow the taper.
for _,id in ipairs({0xf4,0xf0}) do
    local _,posts,joins,build=segment({0,0,id},{0,1,id})
    assert(#posts==4 and #joins==3)
    local beam=Mesh.new(unit)
    beam.solids={}
    build(beam)
    beam:join()
    local reached={}
    for _,r in ipairs(joins) do
        assert(near(r[1],.25))
        reached[r[3]]=true
        local ends={}
        for _,v in ipairs(beam.vertices) do
            if math.abs(v[8])>.99 then
                local depthAtY=id==0xf4 and frontPlane or 2.93-.09*(v[2]*16-1.12)/7.92
                assert(near(math.abs(v[3]*16*r[7])+depthAtY,4),"misfit north/south joint")
                ends[v[3]>0]=true
            end
        end
        assert(ends[true] and ends[false])
    end
    assert(reached[.5] and reached[1] and reached[1.5])
end
local stations={[-1]={},[1]={}}
for _,v in ipairs(picket.vertices) do
    local x,y,z=v[1]*16,v[2]*16,v[3]*16
    if math.abs(v[8])>.99 then
        assert(near(math.abs(z),frontPlane) and near(v[14]*16,4),"separate cap across front")
        assert(near(v[4]*16,x+4) and near(v[5]*16,13-y*rise),"picket face pixel scale")
    elseif v[7]>.01 then
        assert(v[7]<.9999,"flat picket crown")
        local outer=4*math.sqrt(math.max(0,1-(x/3)^2))
        local inner=3*math.sqrt(math.max(0,1-(x/2)^2))
        local width=5+outer+1.25-y*rise+math.abs(z)*depth
        assert(near(width,2*math.abs(z)/frontPlane),"picket arch detached from upright")
        local stroke=math.min(2,outer-inner)
        if math.abs(x)>=2 then stroke=2 end
        if near(v[14]*16,2) then
            assert(near(v[13]*16,2) and near(v[15]*16,6) and near(v[16]*16,3),"crown ink samples highlight")
            local edge=stations[v[8]>0 and 1 or -1]
            edge[x]=math.max(edge[x] or 0,width)
            assert(near(width,0) or near(width,stroke),"uneven picket outline")
        else
            assert(width>=stroke-1e-5 and v[14]*16>=3,"white paint touches the outside edge")
            -- Even away from the screen centre, the far highlight must
            -- face away from the lens. A grazing face leaks white pixels.
            assert(v[7]*rise+.16*math.abs(v[6])<math.abs(v[8])*depth,"exposed far shoulder")
        end
    end
end
for _,side in pairs(stations) do
    local stationCount=0
    for _,width in pairs(side) do
        stationCount=stationCount+1
        assert(width>=1-1e-5,"cut-off picket shoulder")
    end
    assert(stationCount>=9 and side[-3] and side[3],"incomplete arch")
end
local log,wood,gaps=segment({0,0,0xe6},{1,0,0xe6})
post(log)
assert(#wood==4 and #gaps==0 and wood[1][8]==0xe6,"native gaps between wooden stakes")
local _,_,separate=segment({0,0,0xe7},{1,0,0xe7,.375})
assert(#separate==2 and separate[1][2]==0 and separate[2][2]==.375,"rail crossed an elevation change")
for _,id in ipairs({0xfc,0xf8}) do
    local _,posts,joins=segment({0,0,id,.375})
    assert(#posts==3 and #joins==(id==0xfc and 2 or 1),"incorrect corner")
    local vertical=false
    for _,r in ipairs(joins) do
        if near(r[1],.25) and near(r[3],.5) then vertical=true end
        assert(r[2]==.375 and near(r[6],posts[1][6]) and near(r[6],1),"detached rail")
    end
    assert(vertical)
end

local function mailbox(pair,id)
    local m=Mesh.new(unit)
    m.solids={}
    local g={z0=-1,contact=noop,sources={[pair]={}},mapId="test"}
    function g:source(x,z) return self.layout,x,z end
    assert(Street.sign(m,g,0,0,{pair=pair,mid=id}))
    m:join()
    return m,Mesh.bounds(m)
end
-- Shoot a ray at the front. A painted line or a projecting bar in
-- front of a solid door cannot satisfy the recess and raised lip.
local function front(m,x,y)
    local z,hit=-math.huge
    for i=1,#m.indices,3 do
        local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
        if a[8]>.99 then
            local u,v=x/16-a[1],y/16-a[2]
            local dx,dy,ex,ey=b[1]-a[1],b[2]-a[2],c[1]-a[1],c[2]-a[2]
            local area=dx*ey-dy*ex
            local s,t=(u*ey-v*ex)/area,(dx*v-dy*u)/area
            if s>=0 and t>=0 and s+t<=1 and a[3]*16>z then z,hit=a[3]*16,a end
        end
    end
    assert(z>0,"open mailbox")
    return z,hit
end
local mail,box=mailbox("pallet_outdoor",0x2ad)
local function row(n) return 24-(n-18)/Mesh.indoorRise end
local face=front(mail,4.5,row(23.5))
assert(near((box[4]-box[1])*16,12) and near(box[5]*16,24))
assert(near((face-2.4)*Mesh.outdoorDepth,8),"mailbox roof length")
assert(front(mail,8,row(21.5))<face-.8 and front(mail,8,row(22.5))>face+.3,"slot depth or folded lip")
assert(front(mail,8,row(24.5))>face+.3,"address plate")
local function ink(v) return v[9]==-2 and v[10]<.35 and v[11]<.35 end
for _,side in ipairs({-1,1}) do
    -- Check the visible step on each side, including the grey pixels
    -- beside the opening. A dark arch over the seam would hide them.
    for r,offset in ipairs({1.5,3.5,4.5,2.5}) do
        local z,v=front(mail,8+side*offset,row(17.5+r))
        assert(near(z,face) and v[9]==21 and near(v[14]*16,r<=2 and 2 or 4),"painted over mailbox seam")
    end
    for r=21,27 do
        local z,v=front(mail,8+side*5.5,row(r+.5))
        assert(near(z,face) and ink(v),"missing one-pixel side outline")
    end
end
-- At the far end of the barrel the outline must cover the entire
-- upper roll. A dark front reveal alone breaks into isolated pixels.
local crown={}
for _,v in ipairs(mail.vertices) do
    if v[3]*16<2.5 and v[7]>.1 then
        assert(ink(v),"lost rear rim ink")
        crown[math.floor(v[6]*100+.5)]=true
    end
end
local count=0
for _ in pairs(crown) do count=count+1 end
assert(count>=6,"flattened mailbox crown")

-- Each encounter tile grows one textured fan. Composite
-- edges use the same intact grass sample as the middle of a patch.
do
    local cover,mesh=import("groundcover"),import("mesh")
    local tile={getDimensions=function() return 16,16 end}
    local floor
    function modules.art.ground(_,_,_,_,id) floor=id end
    local function sample(_,mid) return mid,0 end
    local function plant(mid)
        local g={x0=0,z0=0,sample=sample,sampleOr=sample,contact=noop}
        assert(cover.draw(mesh.new(tile),g,2,3,{pair="test",mid=mid,beh=2,coll=0}))
        local build=g.instanceOrder[1]
        local rows=g.instances[build]
        assert(#g.instanceOrder==1 and #rows==1 and rows[1][1]==2.5,"off-centre or duplicate grass")
        assert(floor==8 and rows[1][8]==13,"grass art left on ground or mixed with border")
        return build,rows[1][6]
    end
    local build,height=plant(13)
    local edge,same=plant(11)
    assert(edge==build and near(same,height),"edge tile grew different grass")
    local fan=mesh.new(tile)
    build(fan)
    local left,right,tip,base=false,false,false,false
    for _,p in ipairs(fan.vertices) do
        local x,y,z,u,v=unpack(p)
        assert(p[9]==3 and u>=0 and u<=1 and v>=0 and v<=1 and x==u-.5,"lost wind or native grass mapping")
        -- Walking and wind pin the bottom edge of each blade in the shader.
        assert((v==1)==(y<.05),"grass root separated from its shader anchor")
        left=left or x==-.5
        right=right or x==.5
        tip=tip or v==0 and math.abs(x)<.1 and y>.5 and z<0
        base=base or v==1 and math.abs(x)<.15 and y<.05 and z>0
    end
    assert(left and right and tip and base,"missing side leaves, raised shoot or foreground roots")
end

print("Outdoor fence posts, joints, mailbox and grass passed")
