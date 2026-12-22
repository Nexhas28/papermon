-- Gen1Recomp paints field overlays before drawWorld. Reuse its live pixels
-- and timing, including the changing number of balls and the monitor frames.
-- Only the portions owned by a 3D fixture move out of the screen layer.
local _,module=...
local Mesh=module("mesh")
local Heal=require("src.core.game3.pokecenter_heal")
local G=love.graphics
local A={}
local draw,exclude
local mask=[[
extern vec4 trayRect;
extern vec4 screenRect;
bool insideRect(vec2 uv,vec4 rect) {
    return all(greaterThanEqual(uv,rect.xy)) && all(lessThan(uv,rect.zw));
}
vec4 effect(vec4 c,Image src,vec2 uv,vec2 sc) {
    if (insideRect(uv,trayRect) || insideRect(uv,screenRect)) discard;
    return Texel(src,uv)*c;
}
]]
-- The native 8-pixel effects overlap at a four-pixel row spacing.
-- Every socket uses the same pulse. Read the last (unobstructed) copy
-- and project only its opaque runs onto the individual tray positions.
-- This preserves the engine's exact palette, blink and removal timing.
local previous,rows
local function silhouette(indices)
    if previous==indices then return rows end
    previous,rows=indices,{}
    for y=0,7 do
        local x=0
        while x<8 do
            while x<8 and indices[y*8+x+1]==0 do x=x+1 end
            local a=x
            while x<8 and indices[y*8+x+1]~=0 do x=x+1 end
            if a<x then rows[#rows+1]={a,x,y} end
        end
    end
    return rows
end

local function sockets(m,a,ox,oy,fx,indices)
    local n=math.min(6,fx.placed or 0)
    if n==0 then return end
    local x,y=Heal._ballScreenTl(n-1)
    local bx,by=Heal._ballScreenTl(0)
    local ex,ey=Heal._ballScreenTl(5)
    local w,h=ex-bx+8,ey-by+8
    local l,r,b=a[1],a[2],a[4]
    local contour=silhouette(indices)
    for i=0,n-1 do
        local u,v=Heal._ballScreenTl(i)
        local function point(j,k)
            local s=(u-bx+4+(j-4)*.68)/w
            local t=(v-by+4+(k-4)*.574)/h
            return {l[1]+(r[1]-l[1])*s,l[2]+(b[2]-l[2])*t+.009,l[3]+(b[3]-l[3])*t}
        end
        for _,q in ipairs(contour) do
            local j,J,k=q[1],q[2],q[3]
            m:quad(point(j,k),point(J,k),point(J,k+1),point(j,k+1),x+ox+j,y+oy+k,J-j,1,1,nil,9)
        end
    end
end
function A.warmup()
    exclude=exclude or G.newShader(mask)
end
function A.prepare(ctx,grid)
    local anchors=grid.anchors
    if not (anchors and anchors.tray and anchors.monitor and Heal.isActive()) then return end
    local W,H=ctx.worldCanvas:getDimensions()
    local ox,oy=math.floor((ctx.vw-240)/2),math.floor((ctx.vh-160)/2)
    local m=Mesh.new(ctx.worldCanvas,0,0,1)
    exclude=exclude or G.newShader(mask)
    local function attach(a,rect,x,y,w,h,dx,dy,tw,th)
        x,y=x+ox,y+oy
        m:quad(a[1],a[2],a[3],a[4],x+(dx or 0),y+(dy or 0),tw or w,th or h,1,nil,9)
        exclude:send(rect,{x/W,y/H,(x+w)/W,(y+h)/H})
    end
    local bx,by=Heal._ballScreenTl(0)
    local ex,ey=Heal._ballScreenTl(5)
    local mx,my=Heal._monitorScreenTl()
    local fx=Heal._fx
    if fx and Heal._ballIdx then
        sockets(m,anchors.tray,ox,oy,fx,Heal._ballIdx)
        exclude:send("trayRect",{(bx+ox)/W,(by+oy)/H,(ex+ox+8)/W,(ey+oy+8)/H})
    else
        attach(anchors.tray,"trayRect",bx,by,ex-bx+8,ey-by+8)
    end
    -- Only the 24 x 13 inner strip belongs to the lit display. Keep
    -- the original bezel on the mesh while masking the entire OAM cell.
    attach(anchors.monitor,"screenRect",mx,my,32,16,3,1,24,13)
    draw=m:upload(draw)
    local level=fx and (fx.monitorFrame or 0)/3 or 0
    local heat=fx and (fx.placed or 0)>0 and .3+.7*level or 0
    local function centre(a,k)
        local l,r=a[1],a[3]
        return {(l[1]+r[1])*.5,(l[2]+r[2])*.5,(l[3]+r[3])*.5,k}
    end
    return draw,exclude,centre(anchors.monitor,level),centre(anchors.tray,heat)
end
function A.disposeField(release)
    release(draw,exclude)
end
return A
