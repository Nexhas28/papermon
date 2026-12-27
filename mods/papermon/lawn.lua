-- One shared patch of standing fans. Distinct depth rows keep neighbouring
-- blades apart even where their silhouettes overlap at the edge of a cell.
local _,module=...
local Art,I=module("art"),module("instances")
local Lawn={}
local floor=math.floor
local fans={}
local seed=3011
local function random()
    seed=seed*16807%2147483647
    return seed/2147483647
end
for j=0,15 do
    local k=j==10 and 2 or 1+.8*random()
    local x=(floor(random()*256)+.5)/256
    fans[j+1]={x=x,z=(j+.5)/48,drift=1+floor(random()*13),tone=random(),
        scale=k,height=k==2 and k or k*(.85+.30*random())}
end

-- Flat stems with a triangular point. The outer two blades are shorter
-- and inclined outwards. Height squared controls lateral flex at each vertex.
local function field(m)
    m.fieldOnly=true
    local vs,ix=m.vertices,m.indices
    for i,f in ipairs(fans) do
        local a,b
        local function point(x,y)
            local sway=.012*f.scale*y*y/16
            vs[#vs+1]={f.x+x*f.scale/16,y*f.height/16,f.z,a,b,0,1,0,41,1,1,1,f.x,f.drift,sway,f.tone}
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
            point(base-.5,0)
            point(base+.5,0)
            point(base-.5+.70*lean,shoulder)
            point(base+.5+.70*lean,shoulder)
            point(base+lean,top)
            local k=#ix
            ix[k+1],ix[k+2],ix[k+3]=n+1,n+2,n+3
            ix[k+4],ix[k+5],ix[k+6]=n+3,n+2,n+4
            ix[k+7],ix[k+8],ix[k+9]=n+3,n+4,n+5
        end
    end
end

-- Each third of a tile carries two 24-bit words. A bit selects an
-- individual blade so narrow verges can support the central stem alone.
local function selection(cache,key,phase,green,band)
    if cache[key] then return cache[key] end
    local mask={0,0}
    for i,f in ipairs(fans) do
        local x=(f.x+phase*f.drift)%1*16
        local row=16*floor((band*16+i-.5)/3)
        for side=-1,1 do
            local centre=x+side*2*f.scale
            local reach=(side==0 and .58 or 1.33)*f.scale
            local lo,hi=floor(centre-reach),floor(centre+reach)
            local fits=lo>=0 and hi<16
            if fits and green then
                for j=lo,hi do
                    if not green[row+j] then fits=false; break end
                end
            end
            if fits then
                local index=(i-1)*3+side+1
                local word=index<24 and 1 or 2
                mask[word]=mask[word]+2^(index%24)
            end
        end
    end
    cache[key]=mask
    return mask
end

local open,full={},{16777215,16777215}
local function continuous(c,level)
    return c and Art.lawn[c.mid] and (c.plate or 0)==level and not c.void and c.beh~=0x23 and Art.lawnPair(c.pair)
end
function Lawn.select(g,graphics)
    if not graphics or not graphics.drawInstanced or graphics.getSupported().instancing==false then return end
    if g.overlook or g.roofLink or not g.mapId then return end
    if g.mapId:sub(1,3)=="FR_" or g.mapId:sub(1,6)=="SEVII_" then return Lawn.place end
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
    if c.void or c.distant or c.submerged or c.groveGate or c.beh==0x23 or not Art.lawnPair(c.pair) or g.grade then return end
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
    if green then green.layouts=green.layouts or {} end
    -- Fixed-point phases keep CPU masks and shader positions in sync.
    local u,v=x+g.originX,z+g.originZ
    for band=0,2 do
        local n=floor(((u*73+v*113+u*v*17+u*u*3+v*v*7+band*97)%257)*32/257)
        local phase=n/32
        local mask
        if interior then mask=full
        elseif green then mask=selection(green.layouts,n+band*32,phase,green,band)
        else mask=selection(open,n,phase,nil,band) end
        if mask[1]+mask[2]>0 then
            I.place(g,field,x,0,z+band/3,1,1,1,g.x0+mask[1],g.z0+mask[2],phase)
        end
    end
end
return Lawn
