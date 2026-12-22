-- A row of containers can end in a half-height front with part of
-- a carton printed across it. Read the whole run before splitting
-- the artwork into lids and fronts. Fit them to its blocked footprint.
local _,module=...
local P,I,R=module("parts"),module("instances"),module("relief")
local M={}
local dark,metal=0x5c5364,0xc3b9c3

local cartonHeight=12.36
local function crease(g,x,z)
    return R.fold(g,x*16+1,z*16,14,1,11) or 9
end
function M.crate(p,fold)
    -- The dark tail of the strap starts on the front. Its lighter
    -- continuation is already on the lid, including the packing seam.
    p:foldedBox(0,.12,16,15.76,cartonHeight,0,0,fold or crease(p.g,p.u,p.v),16,0x9c813c)
end
local cartons={}
local function carton(fold)
    if not cartons[fold] then
        cartons[fold]=function(m) M.crate(P.at(m,nil,0,0),fold) end
    end
    return cartons[fold]
end

local housing={{0x310,0x311},{0x318,0x319}}
local function container(m)
    local p=P.at(m,nil,0,0)
    p:case(.31,0,.38,31.69,1.86,15.61,.62,dark)
    p:case(.44,1.58,.44,31.56,14.95,15.47,.65,0x905738)
    p:front(.78,31.22,1.76,14.82,15.51,.77,16.33,30.46,14.63,1.12)
    p:case(.15,14.72,.13,31.85,15.87,15.75,.41,0x744431,0xe89c4c)
    p:top(.38,31.62,.29,15.53,15.91,.56,.67,30.88,14.72)
    -- Shallow raised courses use the same alternating pigments as
    -- the original lid. Keep the handle clear of the actual ribs.
    for j=0,7 do
        local x=1.09+4*j
        p:box(x,15.9,.68,x+1.79,16.23,15.19,0xc27c3e)
        p:top(x,x+1.79,.68,15.19,16.26,x,.78,1.79,14.39,1.07)
    end
    p:case(7,5.08,15.53,25,9.78,15.96,.14,dark,metal)
    p:front(7.21,24.79,5.34,9.62,16,7.22,21.02,17.56,3.85,1.1)
end

local function backed(g,x,z)
    local c=g:at(x,z)
    return c and not c.void and c.coll==7 and c.mid or -1
end
local function assign(g,paint,plain,x,z)
    paint[g.key(x,z)]=plain[0x334] or plain[0x281] or plain.base
end
local function housingRun(g,paint,plain,x,z)
    local count=0
    while backed(g,x,z+count)==0x310 and backed(g,x+1,z+count)==0x311 do count=count+1 end
    local left,right=backed(g,x,z+count),backed(g,x+1,z+count)
    if count==0 or (left~=0x318 and left~=0x393) or (right~=0x319 and right~=0x394) then return end
    local u,v=g:motif(g.primary,housing)
    if not u then return end
    local depth=1+((left==0x393 or right==0x394) and .5 or 1)/count
    for j=0,count do
        for i=x,x+1 do
            assign(g,paint,plain,i,z+j)
            g:at(i,z+j).housing=true
        end
    end
    for j=0,count-1 do
        I.place(g,container,x,0,z+depth*j,1,1,depth,u,v)
        g:contact(x+1,z+depth*(j+.53),1.69,depth*.84,.51)
        g:at(x,z+j).stamp="containers"
    end
end
-- 'Tops only' and 'fronts only' swatches encode both overlap and
-- vertical stacking. Keep the top and the label out of adjacent lids.
local function stack(g,paint,plain,x,z,faceId)
    local id=backed(g,x,z)
    local shared=id==0x393 or id==0x394
    local first=shared and z+.5 or z
    local endZ=z+(shared and 1 or 0)
    local lids,fronts=shared and 1 or 0,0
    while backed(g,x,endZ)==0x395 do lids,endZ=lids+2,endZ+1 end
    local fold=9
    if backed(g,x,endZ)==0x99 then
        fold=crease(g,x,endZ)
        lids,endZ,fronts=lids+1,endZ+1,1
    end
    if backed(g,x,endZ)==faceId then endZ,fronts=endZ+1,fronts+2 end
    if not shared and endZ-z==1 and id==0x99 then return end
    if lids==0 then return end
    local u,v=g:sample(0x99)
    if not u then return end
    for j=z,endZ-1 do
        assign(g,paint,plain,x,j)
        g:at(x,j).cartons=true
    end
    -- A continuation containing two fronts increases stack height only.
    local step=math.min(1,(endZ-first)/lids)
    local rows=math.max(1,fronts)
    local scale=rows>1 and .71 or .88
    for i=1,lids do
        local t=endZ-(lids-i+1)*step
        for j=0,(i==lids and rows-1 or 0) do
            I.place(g,carton(fold),x,j*scale*cartonHeight/16,t,1,scale,step,u,v)
        end
        g:contact(x+.5,t+.54*step,.87,step*.86,.52)
    end
    g:at(x,z).boxes=lids+rows-1
end
function M.plan(g,paint,plain)
    local warehouse=g.primary=="building__rom_082d4ecc"
    if not warehouse and g.primary~="building__rom_082d4f8c" then return end
    local faceId=warehouse and 0x392 or 0x2b5
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            local id=backed(g,x,z)
            if warehouse and id==0x310 and not paint[g.key(x,z)] then housingRun(g,paint,plain,x,z) end
            local partial=warehouse and (id==0x395 or id==0x393 or id==0x394)
            if (partial or id==0x99 and backed(g,x,z+1)==faceId) and not g:at(x,z).cartons then
                stack(g,paint,plain,x,z,faceId)
            end
        end
    end
end
return M
