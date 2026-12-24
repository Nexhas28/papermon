-- Each offshore rock straddles the inner corners of four water cells.
-- Keep its isolated sprite independent of the surrounding shore and foam.
local _,module=...
local Art
local function art()
    if Art==nil then Art=module and module("art") or false end
    return Art
end
local R={}
local roles,order={},{}
local function pattern(top,key,label,artData)
    local rule={key=key,label=label,owner="water.lua",art=artData,underlay={}}
    for j=0,1 do
        for i=0,1 do
            local mid=top+i+8*j
            rule.underlay[#rule.underlay+1]={i,j,mid}
            roles[mid]={x=i,z=j,key=key,mid=mid,rule=rule}
            order[#order+1]=roles[mid]
        end
    end
end
pattern(0x110,"split_reef","Split offshore rock",{9,8,14,14,{
    {0,1,7,10},{1,2,4,11},{2,3,3,11},{3,4,2,14},{4,5,1,14},
    {7,8,0,13},{9,10,1,14},{12,13,1,13},{13,14,2,7},{13,14,9,13}}})
pattern(0x1cb,"reef_crag","Offshore crag",{8,8,16,16,{
    {0,1,8,12},{1,2,6,13},{2,3,5,14},{3,4,3,14},{4,5,2,15},{5,6,1,15},{6,7,1,16},
    {8,9,1,15},{10,12,1,15},{12,13,2,14},{13,14,3,13},{14,15,4,12},{15,16,7,9}}})

-- Bank, roof and deep-water composites retain the stone pixels in
-- the inner 8 by 8. Ignore water when comparing with the clean tile.
local function fragment(g,c,role,A,ts,src)
    local ref=A and ts and A.tile(ts,role.mid)
    local x,z=8-8*role.x,8-8*role.z
    local count=0
    for v=z,z+7 do
        for u=x,x+7 do
            local a=ref and A.pixel(ts,ref,u,v) or g:pixel(c.pair,role.mid,u,v)
            if not a then return false end
            local red=math.floor(a/65536)%256
            if a>=0 and red>=80 and a%256-red<50 then
                local b=src and A.pixel(ts,src,u,v) or g:pixel(c.pair,c.mid,u,v)
                if b~=a then return false end
                count=count+1
            end
        end
    end
    return count>30
end

function R.part(g,c)
    if not c or c.void or c.coll~=7 or c.beh~=0x11 and c.beh~=0x15 then return end
    if roles[c.mid] then return roles[c.mid] end
    if not g.pixel then return end
    local ts=g.sources and g.sources[c.pair]
    local A=ts and art() or nil
    local src=A and A.tile(ts,c.mid)
    if src and src.reefPart~=nil then return src.reefPart end
    g.reefParts=g.reefParts or {}
    local cache=g.reefParts[c.pair] or {}
    g.reefParts[c.pair]=cache
    if cache[c.mid]==nil then
        local found=false
        for _,role in ipairs(order) do
            if fragment(g,c,role,A,ts,src) then found=role;break end
        end
        cache[c.mid]=found
        if src then src.reefPart=found end
    end
    return cache[c.mid]
end

-- Catalogue only complete stamps. The renderer can also encounter
-- partial rocks at map boundaries and resolves ownership per patch.
function R.match(g,x,z,c)
    local head=R.part(g,c)
    if not head or head.x~=0 or head.z~=0 then return end
    for i=1,3 do
        local dx,dz=i%2,math.floor(i/2)
        local cell=g:at(x+dx,z+dz)
        local role=R.part(g,cell)
        if not role or role.x~=dx or role.z~=dz or cell.pair~=c.pair or cell.object or cell.underlay then return end
    end
    return head.rule
end
return R
