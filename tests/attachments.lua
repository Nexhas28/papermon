-- The healing machine's balls and monitor move from the engine's screen
-- overlay onto the 3D fixtures. Record the quads and the screen mask.
local uploaded,sent={},{}
local function noop() end
love={graphics={
    newShader=function()
        return {send=function(_,name,value) sent[name]=value end}
    end,
    newMesh=function(_,capacity)
        local mesh={getVertexCount=function() return capacity end,setTexture=noop,release=noop}
        function mesh:setVertices(rows) uploaded.vertices=rows end
        function mesh:setVertexMap(indices) uploaded.indices=indices end
        function mesh:setDrawRange(_,count) uploaded.count=count end
        return mesh
    end,
}}

-- Two columns of three sockets, four pixels apart, as in the native effect.
local active=false
local Heal={isActive=function() return active end,
    _ballScreenTl=function(i) return 100+6*(i%2),50+4*math.floor(i/2) end,
    _monitorScreenTl=function() return 80,20 end}
package.loaded["src.core.game3.pokecenter_heal"]=Heal

local modules={}
local import=assert(loadfile("tools/papermon_modules.lua"))(modules)
local Attachments=import("attachments")

local W,H,ox,oy=400,300,40,20
local ctx={vw=320,vh=200,worldCanvas={getDimensions=function() return W,H end}}
local grid={anchors={
    tray={{1,0,1},{3,0,1},{3,0,3},{1,0,3}},
    monitor={{4,2,5},{6,2,5},{6,1,5},{4,1,5}},
}}
local function near(a,b) return math.abs(a-b)<1e-9 end
local function rect(name,x,y,w,h)
    local r=assert(sent[name],name.." was not masked")
    assert(near(r[1],x/W) and near(r[2],y/H) and near(r[3],(x+w)/W) and near(r[4],(y+h)/H),
        "wrong "..name)
end
local function sample(quad,x,y,w,h)
    local a,c=uploaded.vertices[quad*4-3],uploaded.vertices[quad*4-1]
    assert(near(a[4],x/W) and near(a[5],y/H) and near(c[4],(x+w)/W) and near(c[5],(y+h)/H),
        "quad "..quad.." samples the wrong pixels")
end

assert(select("#",Attachments.prepare(ctx,grid))==0,"inactive healing returned attachments")
assert(not uploaded.count and not next(sent),"inactive healing added quads or a mask")

-- One opaque run, five pixels wide, on the third row of the ball.
local ball={}
for i=1,64 do ball[i]=0 end
for x=1,5 do ball[2*8+x+1]=1 end
active,Heal._ballIdx,Heal._fx=true,ball,{placed=2,monitorFrame=0}

local mesh,mask=Attachments.prepare(ctx,grid)
assert(mesh and mask,"active healing returned nothing")
assert(uploaded.count==18 and #uploaded.indices==18,"expected two tray quads and the monitor")

-- Both sockets copy the last ball's run, which no later ball overlaps.
sample(1,106+ox+1,50+oy+2,5,1)
sample(2,106+ox+1,50+oy+2,5,1)
local first,second=uploaded.vertices[1],uploaded.vertices[5]
assert(second[1]>first[1] and near(second[3],first[3]),"balls did not reach separate sockets")

-- The mask covers all six slots even though only two are filled.
rect("trayRect",100+ox,50+oy,14,16)

-- Only the lit 24 x 13 strip moves; the whole 32 x 16 cell is masked.
sample(3,80+ox+3,20+oy+1,24,13)
rect("screenRect",80+ox,20+oy,32,16)
for i,corner in ipairs(grid.anchors.monitor) do
    local v=uploaded.vertices[8+i]
    assert(v[1]==corner[1] and v[2]==corner[2] and v[3]==corner[3],"monitor left its fixture")
end
print("Healing-machine attachments passed")
