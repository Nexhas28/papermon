-- Run the real Gen 2 pipeline with a recording graphics backend.
local pipeline,texture,drawn,released,lens
local uploads,draws=0,0
local outdoor,focus,peak,wide
local bedroomUploads,borderUpload=0,nil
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
local function checkTrees(rows)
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
            texels[math.floor(v[5]*96)]=true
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
local function checkGeometry(rows,indices)
    assert(#indices%3==0)
    for _,v in ipairs(rows) do
        assert(#v==16)
        if outdoor then
            -- A wide neighbour test lets flat map quads reach past the route.
            assert(v[1]>=-1 and v[1]<=14 and v[2]>=0 and v[2]<=51/16 and v[3]>=0 and v[3]<=6 or wide and v[2]==0)
            peak=math.max(peak,v[2])
        elseif v[1]>=7 and v[3]<=1 then
            assert(v[2]>=-1 and v[3]>=-1)
        else
            assert(v[2]>=-.5 and v[3]>=0)
        end
        if not outdoor then assert(v[1]>=0 and v[1]<=8 and v[2]<=2 and v[3]<=6) end
        assert(v[9]==0 or v[9]==21)
        -- Never spread a second copy of the painted electronics (including
        -- the diagonal aerial) across a housing, key or screen.
        if not outdoor and v[2]>0 and v[13]<80/128 and v[15]>32/128 and v[14]<32/96 then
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
        send=function(_,name,value) if name=="camera" then lens=value[4] elseif name=="focus" then focus=value end end,
        setVertices=function(self,rows) self.rows=rows; uploads=uploads+1 end,
        getVertexCount=function(self) return #self.rows end,
        setVertexMap=function(self,indices)
            self.indexCount,self.indices=#indices,indices
            checkGeometry(self.rows,indices)
            if not outdoor then
                bedroomUploads=bedroomUploads+1
                if bedroomUploads%2==1 then checkStairs(self.rows) end
            elseif uploads==borderUpload-1 then
                checkRouteProps(self.rows)
                -- Short fir in the lower right cell of the fourth block.
                local upper,lower=0,0
                for _,v in ipairs(self.rows) do
                    if v[1]>7 and v[1]<8 and v[3]>=1 and v[3]<2 and v[2]>0 then
                        local radius=math.abs(v[1]*16-120)
                        if v[2]*16>12 then upper=math.max(upper,radius)
                        else lower=math.max(lower,radius) end
                    end
                end
                assert(upper>4.5 and upper<5 and lower>7,"short fir must taper")
            elseif uploads==borderUpload then
                checkTrees(self.rows)
            end
            print(#self.rows.." vertices, "..(#indices/3).." triangles")
        end,
        setDrawRange=function(self,start,count)
            assert(start>0 and count>0 and count%3==0 and start+count-1<=self.indexCount)
            self.range={start,count}
        end,setTexture=function(_,image) texture=image end}
end
local discarded=0
local G={isActive=function() return true end,newCanvas=resource,
    discard=function(color,depth) assert(color==false and depth);discarded=discarded+1 end,
    newMesh=resource,newShader=resource,setDepthMode=noop,
    setCanvas=noop,origin=noop,setShader=noop,setScissor=noop,clear=noop,setColor=noop,
    rectangle=noop,ellipse=noop,draw=function() drawn=texture; draws=draws+1 end,
    push=noop,pop=noop,translate=noop,scale=noop}
local env=setmetatable({love={graphics=G},require=function(name)
    if name=="src.render.Playfield" then return {ratio=function() return 1 end} end
    assert(name=="src.render.Pipelines",name)
    return {}
end},{__index=_G})
env.load=function(src,name) return setfenv(assert(loadstring(src,name)),env) end
local mod={generation=2,hooks={wrap=noop},content={render_pipelines={
    register=function(_,id,def) assert(id=="papermon:hd"); pipeline=def end}}}
function mod:read(name)
    assert(name~="renderer.lua")
    local f=assert(io.open("mods/papermon/"..name))
    local src=f:read("*a")
    f:close()
    return src
end
setfenv(assert(loadfile("mods/papermon/main.lua")),env)(mod)
assert(pipeline.available() and not pipeline.ownsField and table.concat(pipeline.levels,",")=="OFF,3D,HGSS")
local world={map={id="PLAYERS_HOUSE_1F",def={blocks={[4]=31,[9]=27,[12]=5}}},player={px=48,py=48},flyHides=noop,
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
world.mapImage=image()
assert(not render())
world.map.id="PLAYERS_HOUSE_2F"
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
local tiles={}
for i,id in ipairs({30,26,7,5,4,76}) do
    local block={}
    for j=1,16 do block[j]=id end
    tiles[i]=block
end
tiles[1][9],tiles[1][11]=46,46
tiles[6][3],tiles[6][4],tiles[6][7],tiles[6][8]=59,61,75,77
tiles[4][3],tiles[4][9],tiles[4][11]=78,19,30
world.map={id="ROUTE_29",width=6,widthCells=12,heightCells=6,borderBlock=0,
    tileset={blocks=tiles},blocks={0,1,2,3,4,5,0,3,3,4,4,5,0,0,3,4,5,5},
    blockId=function(self,x,z) return self.blocks[z*self.width+x+1] or self.borderBlock end}
world.neighbors={{id="east",image={getDimensions=function() return 32,32 end},ox=192,oy=32}}
world.mapImage={getDimensions=function() return 192,96 end}
world.peopleHidden=false
ctx.vw,ctx.vh,ctx.level=160,144,1
outdoor,peak=true,0
borderUpload=uploads+2
local route=assert(render())
assert(lens>0 and focus[1]==5 and peak==51/16)
local count=uploads
ctx.cam.x=16
assert(render()==route and focus[1]==6 and uploads==count,"scroll must reuse outdoor meshes")
world.map.blocks[4]=4
assert(render()==route and uploads>count,"block edits must rebuild the route")

-- Border forest cells under a connected map are left out and the map is
-- depth tested, so crowns south of it still overlap it. The west map
-- straddles patch boundaries on both axes.
do
    local east,west=world.neighbors[1],{id="west",image={getDimensions=function() return 64,64 end},ox=-128,oy=64}
    world.neighbors,wide={east,west},true
    local depth,calls
    local cells,kept={},{}
    G.setDepthMode=function(mode) depth=mode end
    G.draw=function(mesh)
        drawn=texture; draws=draws+1
        calls[#calls+1]={mesh=mesh,texture=texture,depth=depth,focus=focus and {focus[1],focus[2]},ref=focus,
            range={mesh.range[1],mesh.range[2]}}
    end
    for _,x in ipairs({-96,96}) do
        ctx.cam.x,calls=x,{}
        assert(render())
        local room=focus
        for _,call in ipairs(calls) do
            if call.texture==east.image or call.texture==west.image then
                assert(call.depth~="always","neighbour map must be depth tested")
            elseif call.ref~=room then
                -- Border patch: place up-facing ground triangles in world cells.
                local i,j=room[1]-call.focus[1],room[2]-call.focus[2]
                local rows,indices=call.mesh.rows,call.mesh.indices
                for k=call.range[1],call.range[1]+call.range[2]-1,3 do
                    local a,b,c=rows[indices[k]],rows[indices[k+1]],rows[indices[k+2]]
                    if a[2]==0 and b[2]==0 and c[2]==0 and a[7]==1 then
                        local cx=math.floor((a[1]+b[1]+c[1])/3)+i
                        local cz=math.floor((a[3]+b[3]+c[3])/3)+j
                        cells[cx..","..cz]=true
                    end
                end
                kept[#kept+1]=call.range[2]
            end
        end
    end
    for key in pairs(cells) do
        local x,z=key:match("(-?%d+),(-?%d+)")
        x,z=tonumber(x),tonumber(z)
        assert(not (x>=12 and x<14 and z>=2 and z<4),"forest drawn under the east map at "..key)
        assert(not (x>=-8 and x<-4 and z>=4 and z<8),"forest drawn under the west map at "..key)
    end
    for _,key in ipairs({"12,4","13,1","14,2","-8,8","-5,8","-8,3","-9,5","-4,6","-7,11","-3,6"}) do
        assert(cells[key],"forest missing beside a neighbour at "..key)
    end
    G.setDepthMode=noop
    G.draw=function() drawn=texture; draws=draws+1 end
    ctx.cam.x,world.neighbors,wide=16,{east},nil
end
world.neighbors={}
ctx.level=2
assert(render()~=route and lens==0)
world.map.id="NEW_BARK_TOWN"
assert(not render())
outdoor=false
world.map={id="PLAYERS_HOUSE_2F",def={blocks=blocks}}
world.mapImage=image()
assert(render() and focus[1]==4 and focus[2]==3)
pipeline.invalidate()
print("Crystal route geometry, scrolling, block edits and map changes passed")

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
