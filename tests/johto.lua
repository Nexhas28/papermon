-- Run the real Gen 2 pipeline with a recording graphics backend.
local pipeline,texture,drawn,released,lens
local uploads,draws=0,0
local outdoor,focus,peak,roomHeight
local bedroomUploads=0
local function checkStairs(rows)
    local bands={}
    for _,v in ipairs(rows) do
        if v[1]>7 and v[3]<=1 then
            assert(v[2]<=0,"stairs must not rise above the boards")
            if v[13]==113/128 and v[15]==127/128 then
                assert(v[7]==1,"painted step must face up")
                local row=math.floor(v[14]*96+.5)
                local band=bands[row] or {height=v[2]*16,near=-math.huge,far=math.huge}
                assert(band.height==v[2]*16,"sloping tread")
                band.near=math.max(band.near,v[3]*16)
                band.far=math.min(band.far,v[3]*16)
                bands[row]=band
            end
        end
    end
    for step,row in ipairs({11,7,3,0}) do
        local band=bands[row]
        assert(band.height==-(step-1)*4,"expected four-pixel drops")
        assert(band.near==16-(step-1)*8 and band.far==band.near-7,"missing tread or lip")
    end
end
local function checkTrees(rows,artHeight)
    -- First two trees of the repeating border patch. Check the irregular
    -- edges on both lower and upper tiers, as well as the live needle art.
    local tiers,texels,tips,radii={},{},{},{}
    local shoulders={}
    for _,v in ipairs(rows) do
        if v[1]<2 and v[3]<2 and v[2]>0 then
            local x,y,z=v[1]*16,v[2]*16,v[3]*16
            if y==36 then tips[math.floor(x/16)]=x%16 end
            local radius=math.sqrt((x%16-8)^2+(z-23)^2)
            if y<=5 then assert(radius<=2.25+.001,"fir trunk should be exposed") end
            local tier=math.floor((y+2)/7)
            if tier>=1 and tier<=4 then
                radii[tier]=math.max(radii[tier] or 0,radius)
                if y>=7*tier+3 and y<7*tier+4 then
                    shoulders[tier]=math.max(shoulders[tier] or 0,radius)
                end
                tiers[tier]=tiers[tier] or {}
                tiers[tier][y]=math.max(tiers[tier][y] or 0,radius)
            end
            texels[math.floor(v[5]*artHeight)]=true
        end
    end
    assert(tips[0] and tips[1] and tips[0]~=tips[1],"repeated crown profile")
    assert(radii[1]>=7.9 and radii[4]<radii[1]*.45,"fir crown must taper to a narrow leader")
    for i=1,4 do
        if i>1 then assert(radii[i]<radii[i-1]-1,"fir branches must widen toward the ground") end
        assert(shoulders[i] and shoulders[i]>.78*radii[i],"sparse fir shoulders")
        local heights=0
        for _,radius in pairs(tiers[i]) do
            if radius>radii[i]*.85 then heights=heights+1 end
        end
        assert(heights>1,"branch tips must stagger")
    end
    local samples=0
    for _ in pairs(texels) do samples=samples+1 end
    assert(samples>=23,"missing needle texture")
end
local function checkRouteProps(rows)
    local panel,rim,corners=0,0,{}
    local peaks={}
    for _,v in ipairs(rows) do
        local x,y,z=v[1]*16,v[2]*16,v[3]*16
        if x>=112 and x<=128 and z<16 and y>=4 then
            if math.abs(v[13]*192-115)<.001 and math.abs(v[15]*192-125)<.001 then
                assert(v[8]==1,"message must face the trail")
                panel=panel+1
                rim=math.max(rim,z)
            end
            if z==9 and (x==112 or x==128) and (y==4 or y==20) then
                corners[x..","..y]=true
            end
        elseif x>=160 and x<192 and z<8 and y>0 then
            local i=math.floor((x-160)/8)
            peaks[i]=math.max(peaks[i] or 0,y)
            assert(v[7]>0,"vertical ledge face")
            assert(math.abs(v[13]*192-164)<.001 and math.abs(v[15]*192-172)<.001,
                "rock highlight must span the seam between tiles")
        end
    end
    assert(panel==4,"missing sign panel")
    for _,x in ipairs({112,128}) do
        assert(corners[x..",4"] and corners[x..",20"],"sign must have four square corners")
    end
    local raised=false
    for _,v in ipairs(rows) do
        if v[1]>7 and v[1]<8 and v[3]<1 and v[3]*16>rim and v[2]*16>6 then raised=true end
    end
    assert(raised,"sign panel must sit inside rim")
    assert(peaks[0] and peaks[1] and peaks[0]~=peaks[1],"repeated ledge profile")
end
local function checkGeometry(rows,indices,overhang)
    assert(#indices%3==0)
    for _,v in ipairs(rows) do
        assert(#v==16)
        if roomHeight then
            local maxZ=roomHeight==12 and 12/math.sin(math.rad(48.68)) or roomHeight
            assert(v[1]>=0 and v[1]<=10 and v[2]>=0 and v[2]<3 and v[3]>=0 and v[3]<=maxZ+1e-6)
        elseif outdoor then
            assert(v[1]>=-1 and v[1]<=14 and v[2]>=0 and v[2]<=59/16 and v[3]>=0 and v[3]<=6+(overhang or 0))
            peak=math.max(peak,v[2])
        elseif v[1]>=7 and v[3]<=1 then
            assert(v[2]>=-1 and v[3]>=-1)
        else
            assert(v[2]>=-.5 and v[3]>=0)
        end
        if not outdoor and not roomHeight then assert(v[1]>=0 and v[1]<=8 and v[2]<=2 and v[3]<=6) end
        assert(v[9]==0 or v[9]==21)
        -- Never spread a second copy of the painted electronics (including
        -- the diagonal aerial) across a housing, key or screen.
        if not outdoor and not roomHeight and v[2]>0 and v[13]<80/128 and v[15]>32/128 and v[14]<32/96 then
            assert(v[13]==v[15] and v[14]==v[16],"device face must use a single palette swatch")
        end
        for i=4,5 do
            assert(0<=v[i+9] and v[i+9]<=v[i] and v[i]<=v[i+11] and v[i+11]<=1)
        end
        assert(math.abs(v[6]^2+v[7]^2+v[8]^2-1)<1e-6)
    end
    for i=1,#indices,3 do
        local a,b,c=rows[indices[i]],rows[indices[i+1]],rows[indices[i+2]]
        local x,y,z=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local X,Y,Z=c[1]-a[1],c[2]-a[2],c[3]-a[3]
        assert((Y*z-Z*y)*a[6]+(Z*x-X*z)*a[7]+(X*y-Y*x)*a[8]>1e-8,"degenerate or reversed face")
    end
end
local function noop() end
local function resource()
    return {release=function() released=released+1 end,
        send=function(_,name,value) if name=="camera" then lens=value[4] elseif name=="focus" then focus={value[1],value[2]} end end,
        setVertices=function(self,rows) self.rows=rows; uploads=uploads+1 end,
        getVertexCount=function(self) return #self.rows end,
        setVertexMap=function(self,indices)
            self.indexCount,self.indices=#indices,indices
            checkGeometry(self.rows,indices)
            if not outdoor and not roomHeight then
                bedroomUploads=bedroomUploads+1
                if bedroomUploads%2==1 then checkStairs(self.rows) end
            end
            print(#self.rows.." vertices, "..(#indices/3).." triangles")
        end,
        setDrawRange=function(self,start,count)
            assert(start>0 and count>0 and count%3==0 and start+count-1<=self.indexCount)
            self.range={start,count}
        end,setTexture=function(_,image) texture=image end}
end
local discarded=0
-- Light is covered by crystal_pipeline. Refuse it here, to test the plain shader.
local G={isActive=function() return true end,newCanvas=resource,
    getRendererInfo=function() error("no light in this test",0) end,
    discard=function(color,depth) assert(color==false and depth);discarded=discarded+1 end,
    newMesh=resource,newShader=resource,setDepthMode=noop,
    setCanvas=noop,origin=noop,setShader=noop,setScissor=noop,clear=noop,setColor=noop,
    rectangle=noop,ellipse=noop,draw=function() drawn=texture; draws=draws+1 end,
    push=noop,pop=noop,translate=noop,scale=noop,setBlendMode=noop}
local env=setmetatable({love={graphics=G},require=function(name)
    if name=="src.render.Playfield" then return {ratio=function() return 1 end} end
    assert(name=="src.render.Pipelines",name)
    return {}
end},{__index=_G})
env.load=function(src,name) return setfenv(assert(loadstring(src,name)),env) end
local mod={generation=2,hooks={wrap=noop},content={render_pipelines={
    register=function(_,id,def) if id=="papermon:hd" then pipeline=def end end}}}
function mod:read(name)
    assert(name~="renderer.lua")
    local f=assert(io.open("mods/papermon/"..name))
    local src=f:read("*a")
    f:close()
    return src
end
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)
assert(pipeline.available() and not pipeline.ownsField and table.concat(pipeline.levels,",")=="OFF,3D,HGSS")
local tileset={blocks={}}
local function room(id,width,height,blocks)
    blocks=blocks or {}
    for i=1,width*height do blocks[i]=blocks[i] or 1 end
    return {id=id,tileset=tileset,blocks=blocks,def={id=id,width=width,height=height,blocks=blocks,
        tileset="TILESET_HOUSE",environment="INDOOR"}}
end
local world={map=room("PLAYERS_HOUSE_2F",4,3,{[4]=31,[9]=27,[12]=5}),player={px=48,py=48},flyHides=noop,
    isCrystal=function(self) return self.crystal end,crystal=true}
local people=0
local Bedroom=assert(loadfile("mods/papermon/bedroom.lua"))(mod,function() return {} end)
for step,z in ipairs({26,23,20,16}) do
    local depth,height=Bedroom.stairPose(120,z)
    local near=16-(step-1)*8
    assert(height==-(step-1)*4 and depth-5<=near and depth-5>=near-7,"feet missed tread")
end
local previous,levels=1,1
for z=32,16,-1 do
    local depth,height,light=Bedroom.stairPose(120,z)
    assert(depth<=z and height<=0 and light<=previous)
    if light<previous then levels=levels+1 end
    previous=light
    local flat,lift,shade=Bedroom.stairPose(104,z)
    assert(flat==z and lift==0 and shade==1)
end
assert(levels==4 and previous<.25)
function world:drawPeople(scale,at)
    assert(scale==1)
    at(56,64,function() people=people+1 end)
end
local ctx={state=world,cam={x=0,y=0},width=1024,height=768,level=1}
local function render() return pipeline.drawWorld(ctx) end
local function image() return {getDimensions=function() return 128,96 end} end
world.mapImage={getDimensions=function() return 160,128 end}
assert(not render(),"reject a picture of another map")
world.mapImage=image()
world.crystal=false
assert(not render())
world.crystal=true
world.fade="white"
assert(not render())
world.fade=nil
released=0
local first=assert(render())
assert(lens>0 and draws==2 and uploads==2 and people==1 and drawn==world.mapImage)
assert(discarded==1)
world.mapImage=image()
world.peopleHidden=true
assert(render()==first and drawn==world.mapImage and people==1 and released==0)
ctx.level=2
assert(render()~=first and released==1 and lens==0 and uploads==2)
local blocks=world.map.def.blocks
blocks[9]=29
render()
assert(uploads==2,"bed skins must reuse the mesh")
blocks[12]=33
render()
assert(uploads==4,"plant installed")
blocks[4],blocks[9],blocks[12]=2,5,5
render()
assert(uploads==6,"removed decorations must release their footprints")
local old=released
pipeline.invalidate()
assert(released==old+4)

-- The host floors the camera offset before handing over each foot, so a
-- fractional camera (SCREEN POS lift) must not move the stair pose or doll lift.
do
    -- Each billboard translates to its projected foot, then back by the host offset.
    local placed,odd
    G.translate=function(x,y)
        odd=not odd
        if placed and odd then placed[#placed+1]=x..","..y end
    end
    world.peopleHidden,world.player=false,{px=112,py=7}
    function world:drawPeople(_,at)
        local sx,sy=math.floor(-ctx.cam.x),math.floor(-ctx.cam.y)
        at(sx+self.player.px+8,sy+self.player.py+16,noop)
        at(sx+72,sy+80,noop)
    end
    local function feet(x,y)
        ctx.cam.x,ctx.cam.y=x,y
        placed,odd={},false
        assert(render())
        return table.concat(placed,";")
    end
    local exact=feet(0,0)
    assert(feet(-3.4,-21.6)==exact,"fractional camera moved the billboard feet")
    ctx.cam.x,ctx.cam.y=0,0
    G.translate,placed=noop,nil
    world.peopleHidden=true
    pipeline.invalidate()
end
print("Crystal room routing, projection, live art and invalidation passed")

-- Miniature Johto block grid with both tree sizes, a two-block gate,
-- a sign, a cuttable sapling, tall grass and a ledge.
local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Route,Scene=import("route"),import("crystal_scene")
local tiles={}
for i,id in ipairs({30,26,7,5,4,76}) do
    local block={}
    for j=1,16 do block[j]=id end
    tiles[i]=block
end
tiles[1][9],tiles[1][11]=46,46
tiles[6][3],tiles[6][4],tiles[6][7],tiles[6][8]=59,61,75,77
tiles[4][3],tiles[4][9],tiles[4][11]=78,19,30
local map={id="ROUTE_29",width=6,widthCells=12,heightCells=6,borderBlock=0,
    tileset={blocks=tiles},blocks={0,1,2,3,4,5,0,3,3,4,4,5,0,0,3,4,5,5},
    blockId=function(self,x,z) return self.blocks[z*self.width+x+1] or self.borderBlock end}
local art={getDimensions=function() return 192,96 end}
outdoor,peak=true,0
do
    local m=Route.build(art,map)
    checkGeometry(m.vertices,m.indices)
    checkRouteProps(m.vertices)
    assert(peak==51/16)
    -- Short fir in the lower right cell of the fourth block.
    local upper,lower=0,0
    for _,v in ipairs(m.vertices) do
        if v[1]>7 and v[1]<8 and v[3]>=1 and v[3]<2 and v[2]>0 then
            local radius=math.abs(v[1]*16-120)
            if v[2]*16>12 then upper=math.max(upper,radius)
            else lower=math.max(lower,radius) end
        end
    end
    assert(upper>4.5 and upper<5 and lower>7,"short fir must taper")
    -- The host's picture of the border block grows the same firs.
    local border,columns=Scene.border({getDimensions=function() return 32,32 end},"TILESET_JOHTO",tiles[1])
    checkGeometry(border.vertices,border.indices)
    checkTrees(border.vertices,32)
    local last=0
    for _,c in ipairs(columns) do
        assert(c[3]==last+1 and c[4]>6)
        last=last+c[4]
    end
    assert(#columns==18 and last==#border.indices)
    -- Check coverage and 1:1 sampling under all three tree silhouettes.
    -- Repeating only the first two columns of grass leaves visible stripes.
    local function lawn(m)
        local area,texels={},{}
        for i=1,#m.indices,3 do
            local a,b,c=m.vertices[m.indices[i]],m.vertices[m.indices[i+1]],m.vertices[m.indices[i+2]]
            if a[2]==0 and b[2]==0 and c[2]==0 and a[7]==1 then
                for _,v in ipairs({b,c}) do
                    assert((v[4]-a[4])*32==(v[1]-a[1])*16 and (v[5]-a[5])*32==(v[3]-a[3])*16,"stretched lawn")
                end
                -- First triangle of each rectangular swatch.
                if b[3]==a[3] then
                    for z=0,(c[3]-a[3])*16-1 do
                        for x=0,(b[1]-a[1])*16-1 do
                            local k=(a[3]*16+z)*96+a[1]*16+x
                            assert(not area[k],"overlapping lawn")
                            area[k]=true
                            if k<8*96 and k%96<8 then texels[(a[5]*32+z)*32+a[4]*32+x]=true end
                        end
                    end
                end
            end
        end
        for i=0,96*96-1 do assert(area[i],"border ground leaves a gap") end
        local count=0
        for _ in pairs(texels) do count=count+1 end
        assert(count>16,"repeated lawn strip")
    end
    lawn(border)
    local stamp={getDimensions=function() return 32,32 end}
    for _,set in ipairs({"KANTO","PARK","FOREST"}) do
        local bush=set=="KANTO"
        local m,ranges=Scene.border(stamp,"TILESET_"..set,bush and {64,65,64,65,80,81,80,81,64,65,64,65,80,81,80,81} or {12,13,14,15})
        peak=0
        -- The southern edge of the canopy projects past the trunk.
        checkGeometry(m.vertices,m.indices,3/16)
        assert(#ranges==(bush and 18 or 9) and peak==(bush and 17.5 or 39.5)/16)
        lawn(m)
    end
    local dirt={}
    for i=1,16 do dirt[i]=60 end
    local cliff=Scene.border(stamp,"TILESET_JOHTO",dirt)
    peak=0
    checkGeometry(cliff.vertices,cliff.indices)
    assert(peak==12/16 and #cliff.indices==9*5*6)
    for _,v in ipairs(cliff.vertices) do
        if v[7]==1 then assert(v[2]==12/16) end
    end
    local sea=Scene.border(stamp,"TILESET_PORT",{20},{41,41,41,41})
    local sky=Scene.border(stamp,"TILESET_TOWER",{1})
    for _,m in ipairs({sea,sky}) do
        for _,v in ipairs(m.vertices) do assert(v[2]==(m==sea and -3 or -58)/16 and v[7]==1) end
    end
    map.id="NEW_BARK_TOWN"
    assert(not Route.build(art,map),"an orphan facade must not produce a route gate")
end

-- Two storeys on the left, a low roof on the right, and clear lawn.
local function cells(a,b,c,d)
    return {a,a,b,b,a,a,b,b,c,c,d,d,c,c,d,d}
end
map={id="NEW_BARK_TOWN",width=6,widthCells=12,heightCells=6,borderBlock=0,
    tileset={blocks={cells(30,30,46,46),cells(16,17,13,14),cells(17,17,14,14),
        cells(26,27,26,55),cells(27,27,27,27),cells(16,17,26,55),cells(17,17,27,27),cells(5,5,5,5)}},
    blocks={1,2,7,5,6,0,3,4,7,7,7,0,7,7,7,7,7,0},blockId=map.blockId}
local town=Route.build(art,map)
checkGeometry(town.vertices,town.indices)
local roofs={}
for _,v in ipairs(town.vertices) do
    if v[7]>0 and v[8]>0 and ((v[2]>1 and math.abs(v[3]-2)<.2) or (v[2]>2 and math.abs(v[3]-4)<.2)) then
        roofs[v[1]]=true
    end
end
assert(roofs[0] and roofs[4] and roofs[6] and roofs[10],"both roof spans must reach their eaves")
world.peopleHidden=false
ctx.vw,ctx.vh,ctx.level=160,144,2

outdoor,roomHeight=false,8
world.map=room("PLAYERS_HOUSE_1F",5,4)
world.mapImage={getDimensions=function() return 160,128 end}
local order={}
G.draw=function() order[#order+1]="mesh"; drawn=texture end
function world:drawPeople(_,at)
    for _,z in ipairs({64,80,96}) do at(72-ctx.cam.x,z,function() order[#order+1]=z end) end
end
assert(render() and focus[1]==5 and focus[2]==4)
assert(table.concat(order,",")=="mesh,64,mesh,80,mesh,96","divider and table must sort separately")
local built=uploads
world.mapImage={getDimensions=function() return 160,128 end}
assert(render() and drawn==world.mapImage and uploads==built)
roomHeight=nil
print("Crystal town roofs, route geometry and downstairs furniture passed")
-- Exercise the host's ordered billboard pass with the lab's actual cell
-- positions. The three starter slots belong to the host, including removal.
do
    world.map=room("ELMS_LAB",5,6)
    assert(not render(),"reject a stale house image during the warp")
    roomHeight=12
    world.mapImage={getDimensions=function() return 160,192 end}
    local anchors,placed,firstTranslation={},{}
    local function drawLab(picked,healing)
        order,placed,firstTranslation={},{},true
        world.healAnim=healing
        G.translate=function(x,y)
            if firstTranslation then placed[#placed+1]={x,y} end
            firstTranslation=not firstTranslation
        end
        function world:drawPeople(_,at)
            local function item(x,y)
                at(x+math.floor(-ctx.cam.x),y+math.floor(-ctx.cam.y),function() order[#order+1]=x end)
            end
            item(88,48)
            item(88,64)
            for x=104,136,16 do if x~=picked then item(x,64) end end
            item(88,96)
            item(88,112)
            item(88,144)
            if healing then item(14,24) end
        end
        return assert(render())
    end
    ctx.level=2
    ctx.cam.x,ctx.cam.y=-3.25,28.5
    local lab=drawLab()
    assert(focus[1]==5 and math.abs(focus[2]*math.sin(math.rad(48.68))-6)<1e-6 and lens==0)
    assert(table.concat(order,",")=="mesh,88,mesh,88,104,120,136,88,mesh,88,mesh,88",
        "lab scenery must interleave with the host at the counter, desk and shelves")
    assert(placed[3][2]==placed[4][2] and placed[4][2]==placed[5][2])
    local pixel=(placed[2][2]-placed[1][2])/16
    assert(math.abs(placed[3][2]-12*pixel-(placed[2][2]-8*pixel))<1e-6,
        "sprite centre should be on the tabletop eight pixels behind the host baseline")
    assert(placed[3][1]<placed[4][1] and placed[4][1]<placed[5][1])
    anchors=placed
    built=uploads
    ctx.cam.x,ctx.cam.y=0,0
    world.mapImage={getDimensions=function() return 160,192 end}
    assert(drawLab(120,true)==lab and uploads==built and drawn==world.mapImage)
    assert(table.concat(order,",")=="mesh,88,mesh,88,104,136,88,mesh,88,mesh,88,14")
    assert(placed[3][1]==anchors[3][1] and placed[4][1]==anchors[5][1] and placed[4][2]==anchors[5][2])
    assert(placed[#placed][2]<placed[1][2],"healing lights must sit above the machine tray")
    ctx.level=1
    assert(drawLab()~=lab and lens>0 and uploads==built)
    world.peopleHidden=true
    order={}
    assert(render() and #order==2,"all foreground furniture must draw without actors")
    G.translate=noop
    roomHeight=nil
end
print("Crystal lab camera, draw order, starter removal and healing effects passed")
world.map=room("PLAYERS_HOUSE_2F",4,3,blocks)
world.mapImage=image()
assert(render() and focus[1]==4 and focus[2]==3)
pipeline.invalidate()
print("Crystal room changes passed")

-- The host retires a pipeline for the session when its drawWorld throws.
-- A refused canvas may cost a frame, but the room must then come back,
-- including at the size it had before the failed resize.
do
    local real,refuse=G.newCanvas,false
    local target
    local printed=0
    G.newCanvas=function()
        if refuse then error("out of graphics memory",0) end
        return {release=function(self) self.released=true end}
    end
    G.setCanvas=function(set) target=set[1] end
    env.print=function() printed=printed+1 end
    local function frame()
        local ok,result=pcall(render)
        assert(ok,"one failed frame retired the Crystal pipeline: "..tostring(result))
        return result
    end
    assert(frame()==target)
    -- The missing light has had its own notice by now.
    assert(printed==1)
    printed=0
    refuse,ctx.width=true,800
    assert(frame()==nil and frame()==nil,"a failed frame must leave the view to the host")
    assert(printed==1,"a repeated failure must be reported once")
    refuse=false
    assert(frame()==target and not target.released,"the room did not come back")
    refuse,ctx.width=true,1024
    assert(frame()==nil)
    refuse,ctx.width=false,800
    assert(frame()==target and not target.released,"drew into a released canvas")
    G.newCanvas,G.setCanvas,env.print=real,noop,nil
    ctx.width=1024
    pipeline.invalidate()
end
print("Crystal recovery after a refused canvas passed")

-- A map change can be refused after an old mesh was overwritten or released.
-- Going back must rebuild the first map, whichever upload failed.
do
    local draw,refuse=G.draw,nil
    local meshes
    G.newMesh=function()
        local mesh=resource()
        local index=mesh.setVertexMap
        mesh.setVertexMap=function(self,indices)
            if refuse then
                refuse=refuse-1
                if refuse==0 then error("out of graphics memory",0) end
            end
            index(self,indices)
        end
        mesh.release=function(self) self.released=true end
        return mesh
    end
    G.draw=function(mesh)
        assert(not mesh.released,"drew a released mesh")
        meshes[#meshes+1]=mesh.rows
    end
    env.print=noop
    local function enter(id)
        meshes={}
        outdoor=false
        roomHeight=id=="PLAYERS_HOUSE_1F" and 8 or id=="ELMS_LAB" and 12 or nil
        local w,h=128,96
        if roomHeight then w,h=160,roomHeight*16 end
        world.map=room(id,w/32,h/32,not roomHeight and blocks or nil)
        world.mapImage={getDimensions=function() return w,h end}
        return render(),meshes
    end
    for _,pair in ipairs({{"PLAYERS_HOUSE_2F","PLAYERS_HOUSE_1F",2},{"ELMS_LAB","PLAYERS_HOUSE_1F",2}}) do
        for way=1,2 do
            local from,to=pair[way],pair[3-way]
            for upload=1,pair[3] do
                pipeline.invalidate()
                local ok,before=enter(from)
                assert(ok and #before>0)
                -- The upload can reuse row tables, so compare a copy.
                local copy={}
                for i,rows in ipairs(before) do
                    copy[i]={}
                    for j,v in ipairs(rows) do copy[i][j]=table.concat(v,",") end
                end
                refuse=upload
                assert(not enter(to) and refuse==0,"the upload was not refused")
                refuse=nil
                local back,after=enter(from)
                assert(back and #after==#copy)
                for i,rows in ipairs(after) do
                    assert(#rows==#copy[i],from.." kept a mesh of "..to)
                    for j,v in ipairs(rows) do assert(table.concat(v,",")==copy[i][j],from.." kept a mesh of "..to) end
                end
            end
        end
    end
    pipeline.invalidate()
    G.newMesh,G.draw,env.print,outdoor,roomHeight=resource,draw,nil,false,nil
end
print("Crystal recovery after a refused upload between maps passed")
