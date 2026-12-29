-- One shared patch of standing fans. Distinct depth rows keep neighbouring
-- blades apart even where their silhouettes overlap at the edge of a cell.
local _,module=...
local Art,I=module("art"),module("instances")
local Lawn={}
local floor,max=math.floor,math.max
local pow2={}
for i=0,23 do pow2[i]=2^i end
local fans={}
local seed=3011
local function random()
    seed=seed*16807%2147483647
    return seed/2147483647
end
for j=0,15 do
    local k=j==10 and 2 or 1+.8*random()
    local x=(floor(random()*256)+.5)/256
    fans[j+1]={x=x,z=(j+.5)/16,drift=1+floor(random()*13),tone=random(),
        scale=k,height=k==2 and k or k*(.85+.30*random())}
end

-- Flat stems with a triangular point. The outer two blades are shorter
-- and inclined outwards. Height squared controls lateral flex at each vertex.
-- ES spreads one band across a tile. A wider triangular base retains
-- the blade silhouette at small sizes without the two shoulder triangles.
local desktop={bands=3,width=.5,offset=0}
-- Reserve the fourth set of mask phases for the full-tile ES layout.
local mobile={bands=1,width=.75,offset=96}
local function field(m,layout)
    m.fieldOnly=true
    local vs,ix=m.vertices,m.indices
    for i,f in ipairs(fans) do
        local a,b
        local function point(x,y)
            local sway=.012*f.scale*y*y/16
            vs[#vs+1]={f.x+x*f.scale/16,y*f.height/16,f.z/layout.bands,a,b,0,1,0,41,1,1,1,f.x,f.drift,sway,f.tone}
        end
        for side=-1,1 do
            local index=(i-1)*3+side+1
            local bit=2^(-1-index%24)
            a,b=index<24 and bit or 0,index>=24 and bit or 0
            local base=side*2
            local top=side==0 and 3 or 2.4
            local shoulder=top*.70
            local lean=side*1.05
            local n=#vs
            point(base-layout.width,0)
            point(base+layout.width,0)
            if layout==desktop then
                point(base-.5+.70*lean,shoulder)
                point(base+.5+.70*lean,shoulder)
            end
            point(base+lean,top)
            local k=#ix
            ix[k+1],ix[k+2],ix[k+3]=n+1,n+2,n+3
            if layout==desktop then
                ix[k+4],ix[k+5],ix[k+6]=n+3,n+2,n+4
                ix[k+7],ix[k+8],ix[k+9]=n+3,n+4,n+5
            end
        end
    end
end
function desktop.build(m) field(m,desktop) end
function mobile.build(m) field(m,mobile) end

-- Each band carries two 24-bit words. A bit selects an
-- individual blade so narrow verges can support the central stem alone.
local function selection(cache,key,phase,green,band,layout)
    local cached=cache[key]
    if cached then return cached end
    local m1,m2=0,0
    -- On ES, rotate the sixteen rows by whole pixels just as in light.glsl.
    local shift=layout==mobile and floor(phase*16) or 0
    local bands,width=layout.bands,layout.width
    local stemReach=max(width,.58)
    for i=1,#fans do
        local f=fans[i]
        local x=(f.x+phase*f.drift)%1*16
        local row=16*((floor(16*(band+f.z)/bands)+shift)%16)
        local scale=f.scale
        for side=-1,1 do
            local centre=x+side*2*scale
            local reach=(side==0 and stemReach or 1.33)*scale
            local lo,hi=floor(centre-reach),floor(centre+reach)
            local fits=lo>=0 and hi<16
            if fits and green then
                for j=lo,hi do
                    if not green[row+j] then fits=false; break end
                end
            end
            if fits then
                local index=(i-1)*3+side+1
                if index<24 then m1=m1+pow2[index]
                else m2=m2+pow2[index-24] end
            end
        end
    end
    local mask={m1,m2}
    cache[key]=mask
    return mask
end

local open,full={},{16777215,16777215}
local function continuous(c,level)
    return c and Art.lawn[c.mid] and (c.plate or 0)==level and not c.void and c.beh~=0x23 and Art.lawnPair(c.pair)
end
function Lawn.select(g,graphics,small)
    if not graphics or not graphics.drawInstanced or graphics.getSupported().instancing==false then return end
    if g.overlook or g.roofLink or not g.mapId then return end
    if g.mapId:sub(1,3)=="FR_" or g.mapId:sub(1,6)=="SEVII_" then
        g.lawnLayout=small and mobile or desktop
        return Lawn.place
    end
end
-- At the back of a gatehouse only the first few rows of the floor
-- can show above the roof. Both cheeks of the landing project sideways.
local rear,west,east={},{},{}
for y=0,5 do for x=0,15 do
    local i=y*16+x
    rear[i]=true
    if x<4 then west[i]=true elseif x>=12 then east[i]=true end
end end
function Lawn.place(g,x,z,c,under)
    if g.grade or c.void or c.distant or c.submerged or c.groveGate or c.beh==0x23 or not Art.lawnPair(c.pair) then return end
    local b=g.building[g.key(x,z)]
    if b and z<b.z+b.d then
        if z~=(b.back or b).z or g:behavior(x,z-1)==0x65 then return end
        if under==true then
            if g:behavior(x+1,z-1)==0x65 then under=west
            elseif g:behavior(x-1,z-1)==0x65 then under=east
            else under=rear end
        end
    end
    local green
    if type(under)=="table" then green=under
    elseif not under and not Art.lawn[c.mid] then
        green=Art.lawnMask(g,c)
        if not green then return end
    end
    c.planted=true
    local level=c.plate or 0
    local interior=not green and continuous(g:at(x-1,z),level) and continuous(g:at(x+1,z),level)
    local layouts
    if green then
        layouts=green.layouts
        if not layouts then layouts={}; green.layouts=layouts end
    end
    -- Fixed-point phases keep CPU masks and shader positions in sync.
    local u,v=x+g.originX,z+g.originZ
    local base=u*73+v*113+u*v*17+u*u*3+v*v*7
    local layout=g.lawnLayout or desktop
    local bands,build,offset=layout.bands,layout.build,layout.offset
    local x0,z0,place=g.x0,g.z0,I.place
    for band=0,bands-1 do
        local n=floor(((base+band*97)%257)*32/257)
        local phase=n/32
        local mask
        if interior then mask=full
        elseif green then mask=selection(layouts,offset+n+band*32,phase,green,band,layout)
        else mask=selection(open,offset+n,phase,nil,band,layout) end
        if mask[1]+mask[2]>0 then
            place(g,build,x,0,z+band/bands,1,1,1,x0+mask[1],z0+mask[2],phase)
        end
    end
end
return Lawn
