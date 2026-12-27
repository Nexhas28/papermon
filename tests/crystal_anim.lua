-- Animated Crystal tiles are painted into private copies of the map picture.
local stack,state={},{x=0,y=0}
local canvases,log={},{}
local refuse
local function noop() end
local G={setScissor=noop,setDepthMode=noop,setColor=noop}
function G.push() stack[#stack+1]={x=state.x,y=state.y,canvas=state.canvas,shader=state.shader,blend=state.blend} end
function G.pop() state=assert(table.remove(stack)) end
function G.getStackDepth() return #stack end
function G.origin() state.x,state.y=0,0 end
function G.translate(x,y) state.x,state.y=state.x+x,state.y+y end
function G.setCanvas(c) state.canvas=c end
function G.setShader(s) state.shader=s end
function G.setBlendMode(mode) state.blend=mode end
function G.newCanvas(w,h,options)
    if refuse then error("out of graphics memory",0) end
    assert(options.dpiscale==1)
    local c={w=w,h=h,release=function(self) assert(not self.released);self.released=true end,
        setFilter=function(_,a,b) assert(a=="nearest" and b=="nearest") end}
    canvases[#canvases+1]=c
    return c
end
function G.draw(image,x,y)
    assert(state.canvas and not state.canvas.host and state.blend==(image.host and "replace" or "alpha"))
    log[#log+1]={image=image,x=x+state.x,y=y+state.y,canvas=state.canvas}
end
love={graphics=G}
local Anim=assert(loadfile("mods/papermon/crystal_anim.lua"))({},function() error("no imports") end)

local function picture(w,h)
    return {host=true,getDimensions=function() return w,h end,release=function() error("released a picture of the host") end}
end
-- The host's rows for each kind of tile, and its culled draw.
local tower={[0]=1,2,3,4,5,4,3,2}
local World={}
World.__index=World
function World:mapCacheKey(id) return id.."|"..self.daytime.."|"..(self.daytime=="DARK" and self.phase or 1) end
function World:animRow(layer)
    if layer.kind=="broken" then error("no frames",0) end
    if layer.kind=="water" then return math.floor(self.animTimer/2)+1 end
    if layer.kind=="flower" then return self.animTimer%4<2 and 2 or 4 end
    if layer.kind=="tower" then return tower[self.animTimer] end
    return self.animTimer+1
end
local sheet={}
function World:drawAnimCells(id,ox,oy,s)
    self.drawn=(rawget(self,"drawn") or 0)+1
    for _,list in pairs(self.animCells[self:mapCacheKey(id)]) do
        if list.layer.kind=="scroll" then
            self.scrollStrips=self.scrollStrips or {}
            self.scrollStrips.a=self.scrollStrips.a or G.newCanvas(8,64,{dpiscale=1})
        end
        local cam=self.camera
        for i=1,#list.cells,2 do
            local x,y=list.cells[i],list.cells[i+1]
            if x>=cam.x-ox-8 and x<=cam.x-ox+self.viewW+8 and y>=cam.y-oy-8 and y<=cam.y-oy+self.viewH+8 then
                G.draw(sheet,math.floor((x+ox-cam.x)*s),math.floor((y+oy-cam.y)*s))
            end
        end
    end
end
local world=setmetatable({daytime="DAY",phase=1,animTimer=0,camera={x=11.5,y=-3.25},viewW=160,viewH=144,animCells={}},World)
local function lists(kind)
    return {[20]={layer={kind=kind or "water"},cells={0,0,8,16,400,320,1000,900}}}
end
world.animCells["SEA|DAY|1"]=lists()
local sea=picture(1024,960)
local function texture(...)
    log={}
    local image,err=Anim.texture(world,"SEA",sea,...)
    assert(#stack==0 and not state.canvas and not state.shader)
    return image,err
end

-- First use copies the picture and puts each tile at its own map pixel.
local copy=texture(0,0,160,144)
assert(copy==canvases[1] and copy.w==1024 and copy.h==960)
assert(#log==3 and log[1].image==sea and log[2].image==sheet)
local at={}
for i=2,3 do at[log[i].x..","..log[i].y]=true end
assert(at["0,0"] and at["8,16"])
assert(world.camera.x==11.5 and world.viewW==160 and rawget(world,"drawn")==nil,"the host's own view must not change")
-- Walking inside the painted margin costs nothing. Beyond it, only the
-- tiles are repeated, still at their map pixels.
assert(texture(20,10,180,154)==copy and #log==0)
texture(330.5,250.25,490.5,394.25)
assert(#log==1 and log[1].x==400 and log[1].y==320)
-- Water moves every second tick.
for tick=1,7 do
    world.animTimer=tick
    texture(330,250,490,394)
    assert(#log==(tick%2==0 and 1 or 0),"tick "..tick)
end
-- The last tile sits against the edge of the map.
texture(900,850,1100,1000)
assert(#log==1 and log[1].x==1000 and log[1].y==900)

-- A new palette starts from the new picture in the same canvas.
sea=picture(1024,960)
world.daytime="NITE"
assert(texture(0,0,160,144)==sea and #log==0,"a picture without tile lists is used as it is")
world.animCells["SEA|NITE|1"]=lists()
assert(texture(0,0,160,144)==copy and #log==3 and log[1].image==sea and #canvases==1)
-- An edited block replaces both the picture and the lists.
sea=picture(1024,960)
world.animCells["SEA|NITE|1"]=lists("tower")
assert(texture(0,0,160,144)==copy and log[1].image==sea)
-- Darkness blinks between two pictures. Flash leaves them for the night's.
local night,first,second=sea,picture(1024,960),picture(1024,960)
world.animCells["SEA|DARK|1"],world.animCells["SEA|DARK|2"]=lists(),lists()
world.daytime="DARK"
for i=1,4 do
    world.phase=(i-1)%2+1
    sea=world.phase==1 and first or second
    texture(0,0,160,144)
    assert(log[1].image==sea and #canvases==1)
end
world.daytime,sea="NITE",night
texture(0,0,160,144)
assert(log[1].image==night)
world.daytime,world.phase,sea="DARK",1,first
texture(0,0,160,144)
assert(log[1].image==first)
world.daytime,sea="NITE",night

-- Maps out of view, without lists or without memory keep the host's picture.
assert(texture(2000,0,2100,100)==night and #log==0)
local land=picture(64,64)
assert(Anim.texture(world,"LAND",land,0,0,64,64)==land)
refuse=true
world.animCells["LAKE|NITE|1"]=lists()
local image,err=Anim.texture(world,"LAKE",land,0,0,64,64)
assert(image==land and err=="out of graphics memory" and #stack==0)
refuse=false
-- A failed frame is repeated from the start.
texture(0,0,160,144)
local good=World.drawAnimCells
World.drawAnimCells=function() G.push();error("no sheet",0) end
world.animTimer=(world.animTimer+1)%8
image,err=texture(0,0,160,144)
assert(image==night and err=="no sheet")
World.drawAnimCells=good
assert(texture(0,0,160,144)==copy and log[1].image==night)
world.animCells["SEA|NITE|1"]=lists("broken")
image,err=texture(0,0,160,144)
assert(image==night and err=="no frames")
world.animCells["SEA|NITE|1"]=lists("scroll")

-- Unused copies go after a while. Disposal takes the rest, with the strips
-- made for the stand-in, but nothing of the host's.
assert(Anim.texture(world,"LAKE",land,0,0,64,64)==canvases[2])
for _=1,300 do texture(0,0,160,144);Anim.sweep() end
assert(canvases[2].released and not copy.released)
local strip=canvases[#canvases]
assert(strip.w==8 and strip.h==64 and not rawget(world,"scrollStrips"))
Anim.disposeField(function(c) c:release() end)
assert(copy.released and strip.released)
Anim.disposeField(function() error("released twice") end)
print("Crystal animated tiles, palettes, Flash, camera motion and recovery passed")
