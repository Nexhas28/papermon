-- Power Plant wall corners, their guards, the wall-mounted power boxes and
-- the rubble piles. walls.lua covers the T junction and box depth,
-- furniture_models.lua the closed rubble geometry.
local instances={}
local module=assert(loadfile("tools/papermon_modules.lua"))({instances=instances})
local Mesh,Plant=module("mesh"),module("powerplant")
local height=2*Mesh.indoorDepth/Mesh.indoorRise
local function near(a,b) return math.abs(a-b)<1e-6 end
local atlas={getDimensions=function() return 16,16 end}

local W,H=8,12
local function room()
    local g={primary=Plant.pair,layout={width=W,height=H},x0=0,x1=W-1,z0=0,z1=H-1,panel={},contact=function() end}
    local cells={}
    function g.key(x,z) return z*64+x end
    function g:at(x,z)
        if x>=0 and x<W and z>=0 and z<H then return cells[self.key(x,z)] end
    end
    function g.motif() return 3,3 end
    function g:put(x,z,mid,coll,l,r)
        local c=cells[self.key(x,z)] or {}
        c.mid,c.coll,c.pair,c.extent=mid,coll or 7,Plant.pair,{l=l or 0,r=r or 16}
        cells[self.key(x,z)]=c
        return c
    end
    for z=0,H-1 do for x=0,W-1 do g:put(x,z,0x29f,0x2b) end end
    return g
end
local function build(g,paint)
    local m=Mesh.new(atlas)
    Plant.plan(m,g,paint or {},{base=42,[0x29f]=43})
    return m
end

-- A north wall with braced panels, a proud post and a return at each end.
local function corners()
    local g=room()
    for x,id in pairs({[1]=0x284,[2]=0x285,[3]=0x28b,[4]=0x286}) do
        g:put(x,0,id)
        g:put(x,1,0x28d)
        g:put(x,2,0x295)
    end
    for z=1,4 do
        g:put(1,z,0x297,7,0,8)
        g:put(4,z,0x297,7,8,16)
    end
    for z=5,6 do g:put(1,z,0x28d,7,0,8);g:put(4,z,0x28d,7,8,16) end
    return g
end

-- Lid and faces are accounted for in half tiles.
local function half(x,z) return math.floor(x*2+.5)..","..math.floor(z*2+.5) end
local lid,faces={},{}
local paint={}
local g=corners()
local m=build(g,paint)
for i=1,#m.vertices,4 do
    local x0,x1,z0,z1,y0,y1=math.huge,-math.huge,math.huge,-math.huge,math.huge,-math.huge
    for j=i,i+3 do
        local v=m.vertices[j]
        x0,x1=math.min(x0,v[1]),math.max(x1,v[1])
        y0,y1=math.min(y0,v[2]),math.max(y1,v[2])
        z0,z1=math.min(z0,v[3]),math.max(z1,v[3])
    end
    assert(m.vertices[i][9]==Mesh.wallArt,"unexpected fixture")
    if near(y0,y1) then
        assert(near(y0,height),"lid off its course")
        for x=x0,x1-.25,.5 do for z=z0,z1-.25,.5 do
            assert(not lid[half(x,z)],"overlapping lid at a corner")
            lid[half(x,z)]={x,z}
        end end
    else
        assert(near(y0,0) and near(y1,height),"seam above or below a wall face")
        if near(x0,x1) then
            for z=z0,z1-.25,.5 do
                assert(not faces["x"..half(x0,z)],"doubled side face")
                faces["x"..half(x0,z)]=true
            end
        else
            for x=x0,x1-.25,.5 do
                assert(not faces["z"..half(x,z0)],"doubled face")
                faces["z"..half(x,z0)]=true
            end
        end
    end
end
-- Returns run from the rear lid at row 2 to their last support at row 6.
local expected={}
local function cover(x0,x1,z0,z1)
    for x=x0,x1-.25,.5 do for z=z0,z1-.25,.5 do expected[half(x,z)]=true end end
end
cover(1,1.5,2,7)   -- left end post and its return
cover(1.5,3,2,2.5) -- braced panels sit back
cover(3,4,2,3)     -- the post stands half a tile proud
cover(4,4.5,2,2.5)
cover(4.5,5,2,7)
for k in pairs(expected) do assert(lid[k],"hole in the lid at "..k) end
for k in pairs(lid) do assert(expected[k],"lid spills over at "..k) end
-- Every lid edge has exactly one face, and no face is buried inside.
local edges={}
for _,cell in pairs(lid) do
    local x,z=cell[1],cell[2]
    if not lid[half(x-.5,z)] then edges["x"..half(x,z)]=true end
    if not lid[half(x+.5,z)] then edges["x"..half(x+.5,z)]=true end
    if not lid[half(x,z-.5)] then edges["z"..half(x,z)]=true end
    if not lid[half(x,z+.5)] then edges["z"..half(x,z+.5)]=true end
end
for k in pairs(edges) do assert(faces[k],"open wall seam at "..k) end
for k in pairs(faces) do assert(edges[k],"internal wall face at "..k) end
-- Only the support row is solid, so the lid rows stay free for their art.
assert(g:at(2,2).wall and g:at(2,2).wallOwner==2 and near(g:at(2,2).wallHeight,height),"rear support lost")
assert(not g:at(2,0).wall and g:at(2,0).wallOwner==2,"lid row blocks the walk")
assert(paint[g.key(2,2)]==43 and paint[g.key(3,2)]==false,"recessed panel hides the floor")

-- Post feet and baked corner shadows give way to the floor.
for _,id in ipairs({0x29b,0x29c,0x29d,0x29e,0x2b2,0x2b3}) do
    local plain=room()
    plain:put(2,3,id)
    local p={}
    assert(#build(plain,p).vertices==0 and p[plain.key(2,3)]==43,"baked shadow kept for "..id)
end
-- No wall without both supports, on a foreign or void cell, off the map
-- bottom, from a fringe cell, or before the wall art is loaded.
local function column(z,change)
    local room_=room()
    room_:put(2,z,0x297)
    room_:put(2,z+1,0x28d)
    room_:put(2,z+2,0x295)
    if change then change(room_) end
    return #build(room_).vertices,room_
end
assert(column(1)>0,"control wall missing")
for label,change in pairs({
    ["open floor below"]=function(r) r:at(2,2).coll=0x2b end,
    ["open support"]=function(r) r:at(2,3).coll=0x2b end,
    ["foreign tile below"]=function(r) r:at(2,2).pair="house" end,
    ["foreign support"]=function(r) r:at(2,3).pair="house" end,
    ["void below"]=function(r) r:at(2,2).void=true end,
    ["void support"]=function(r) r:at(2,3).void=true end,
    ["fringe lid"]=function(r) r:at(2,1).fringe=true end,
    ["foreign lid"]=function(r) r:at(2,1).pair="house" end,
    ["foreign column"]=function(r) for z=1,3 do r:at(2,z).pair="house" end end,
    ["missing art"]=function(r) r.motif=function() end end,
}) do
    assert(column(1,change)==0,"wall built with "..label)
end
assert(column(H-3)==0,"wall folded past the south edge")

-- A post's exposed side casts contact shade along just that step.
local shades={}
local shaded=corners()
function shaded.contact(_,x,z,w,d) shades[#shades+1]={x,z,w,d} end
build(shaded)
local step
for _,c in ipairs(shades) do
    if near(c[1],3) and near(c[2],2.75) and near(c[3],.6) and near(c[4],.78) then step=true end
end
assert(step,"post side lost its contact shade")
-- The cutaway sill keeps a low lip on the bottom row.
local sill=room()
sill:put(2,H-1,0x2aa)
local lip=build(sill).vertices
local low,high=math.huge,-math.huge
for _,v in ipairs(lip) do low,high=math.min(low,v[2]),math.max(high,v[2]) end
assert(#lip>4 and near(low,0) and near(high,.18) and sill:at(2,H-1).swept,"exit sill lost its lip")

-- Each box is drawn once on its own wall cell, over a clean backing.
-- Drawing per half tile would lay a second copy of the box on the first.
local function unrepeated(vertices)
    local seen={}
    for i=1,#vertices,4 do
        local parts={}
        for j=i,i+3 do
            local v=vertices[j]
            parts[#parts+1]=("%.4f %.4f %.4f %.4f %.4f"):format(v[1],v[2],v[3],v[4],v[5])
        end
        local face=table.concat(parts,"/")
        if seen[face] then return false end
        seen[face]=true
    end
    return true
end
local function boxes(list)
    local r=corners()
    local objects={}
    for _,x in ipairs(list) do
        objects[x]={key="power_box"}
        r:at(x,2).object=objects[x]
    end
    local vertices=build(r).vertices
    local extra,behind={},0
    for i=1,#vertices,4 do
        local a,b=vertices[i],vertices[i+2]
        if a[9]~=Mesh.wallArt then
            for j=i,i+3 do extra[#extra+1]=vertices[j] end
        elseif near(a[8],1) and near(a[3],2.5) and math.min(a[1],b[1])>=2 and math.max(a[1],b[1])<=3 then
            assert(math.min(a[4],b[4])==3 and math.max(a[4],b[4])==3.5,"flat box art left behind the case")
            behind=behind+1
        end
    end
    return extra,behind,objects
end
local one,behind,first=boxes({2})
local two,_,both=boxes({2,3})
assert(#one>0 and #two==2*#one,"box missing")
assert(unrepeated(one) and unrepeated(two),"box drawn once per half tile")
assert(first[2].drawn and both[2].drawn and both[3].drawn,"box not claimed")
for _,v in ipairs(one) do assert(v[1]>=2 and v[1]<=3,"box left its wall cell") end
assert(behind==2,"missing backing behind the box")

-- Rubble keeps one orientation and height per cell across rebuilds.
local pile=module("stonepile")
local placed,contacts={},{}
local ground={}
function ground.contact(_,x,z,w,d) contacts[#contacts+1]={x,z,w,d} end
function instances.place(_,draw,x,y,z,sx,sy,sz)
    assert(y==0 and sx==1 and sz==1 and sy>=.86-1e-6 and sy<=1.1+1e-6,"rubble stretched")
    local k=half(x,z)
    local old=placed[k]
    assert(not old or old[1]==draw and old[2]==sy,"rubble moved on rebuild")
    placed[k]={draw,sy}
end
for _=1,2 do
    for z=0,7 do for x=0,7 do pile.place(ground,x,z) end end
end
local shapes,heights={},{}
for _,p in pairs(placed) do shapes[p[1]],heights[p[2]]=true,true end
local n,levels=0,0
for _ in pairs(shapes) do n=n+1 end
for _ in pairs(heights) do levels=levels+1 end
assert(n==4 and levels==5,"rubble lost its variety: "..n.." shapes, "..levels.." heights")
assert(#contacts==128,"missing contact shadow")
for i,c in ipairs(contacts) do
    local x,z=(i-1)%8,math.floor((i-1)/8)%8
    assert(near(c[1],x+.5) and near(c[2],z+.5) and c[3]<=1 and c[4]<=1,"shadow off its pile")
end
