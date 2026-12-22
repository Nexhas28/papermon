-- Evidence from the imported map, independent of how its surfaces are drawn.
local _,module=...
local Relief=module("relief")
local A={}

function A.inside(g,x,z)
    local c=g:at(x,z)
    return c and not c.void and c.coll~=255 and c.extent and c.extent.n>0 and not c.fringe
end

-- The flat lid, narrow outline and face run across a recessed landing.
function A.landingBand(g,x,z)
    local v=z*16
    local top=Relief.ink(g,x*16+4,v+12)
    if top<=0 then return end
    -- A wider lid has an extra row of colour and a highlight
    -- between the rear outline and the solid strip.
    local wide=Relief.ink(g,x*16+4,v+13)==top
    local fold=wide and 14 or 13
    local edge,face=Relief.ink(g,x*16+4,v+fold),Relief.ink(g,x*16+4,v+fold+1)
    if edge<=0 or face<=0 or edge==top or face==edge or face==top then return end
    for u=x*16+4,x*16+12,8 do
        if wide and Relief.ink(g,u,v+3)==Relief.ink(g,u,v+4) then return end
        for y=5,fold-1 do if Relief.ink(g,u,v+y)~=top then return end end
        if Relief.ink(g,u,v+fold)~=edge or Relief.ink(g,u,v+fold+1)~=face or Relief.ink(g,u,v+fold+2)~=face then return end
    end
    return table.concat({fold,top,edge,face},","),fold
end

function A.half(c,l)
    local e=c.extent
    return e.rect and e.l==l and e.r==l+8 and e.t==0 and (e.b==16 or e.b==8)
end

-- Both finishes of the office tileset have the same five-row lid.
-- Sample the plain strip used on a return. Vents interrupt its centre,
-- while stair rails and consoles interrupt the two-colour skirting.
function A.officePanel(g,x,z)
    if not A.inside(g,x,z) or not A.inside(g,x,z+1) then return end
    for j=z,z+1 do
        local c=g:at(x,j)
        if c.coll~=7 or c.extent.n~=256 then return end
    end
    local u,v=x*16,z*16
    local ink=Relief.ink
    local top=ink(g,u+6,v+1)
    if top<=0 or top==ink(g,u+6,v) or top==ink(g,u+6,v+5) then return end
    for j=2,4 do if ink(g,u+6,v+j)~=top then return end end
    local face=ink(g,u+6,v+12)
    for j=13,22 do if ink(g,u+6,v+j)~=face then return end end
    local trim,foot=ink(g,u+6,v+30),ink(g,u+6,v+31)
    if face<=0 or trim<=0 or foot<=0 or trim==foot then return end
    for i=u,u+15,15 do
        if ink(g,i,v+30)~=trim or ink(g,i,v+31)~=foot then return end
    end
    return true
end

-- Check the actual shared edge. A solid strip of the same colour alone
-- cannot tell a wall from the margin of a floor or a piece of furniture.
function A.continues(g,x,z,offset,width)
    local first,detail
    for i=x*16+offset,x*16+offset+(width or 8)-1 do
        local c=Relief.ink(g,i,z*16)
        if c<=0 or c~=Relief.ink(g,i,z*16-1) then return false end
        if not first then first=c elseif c~=first then detail=true end
    end
    return detail
end

function A.banded(g,x,z)
    local changes,last=0
    for j=z*16,z*16+31 do
        local c=Relief.ink(g,x*16+6,j)
        if c<=0 then return false end
        for i=7,9 do
            if Relief.ink(g,x*16+i,j)~=c then return false end
        end
        if last and last~=c then changes=changes+1 end
        last=c
    end
    return changes>=2
end

-- A fitted cabinet can end halfway through a walkable stamp. Require
-- uprights across the seam, a distinct bottom edge, then plain flooring.
-- A horizontal band or painted floor shadow alone cannot be a cabinet.
function A.cabinet(g,x,z,paint)
    if not A.inside(g,x,z+2) then return end
    local floor=g:at(x,z+2)
    if floor.coll~=0 or floor.threshold or floor.wallCut or floor.wallOwner or floor.sideWall then return end
    for j=z,z+2 do
        local c=g:at(x,j)
        if c.extent.n~=256 or c.artCrop or c.swept or c.upright or paint[g.key(x,j)]~=nil or g.panel[g.key(x,j)] then return end
    end
    local function pixel(i,j) return Relief.ink(g,x*16+i,z*16+j) end
    local posts=0
    for i=0,15 do
        local c=pixel(i,31)
        if c>0 and pixel(i,32)==c and pixel(i,37)==c then posts=posts+1 end
    end
    if posts<2 then return end
    local colors,n={},0
    for j=40,47 do for i=0,15 do
        local c=pixel(i,j)
        if c<=0 then return end
        if not colors[c] then colors[c]=true; n=n+1 end
        if n>4 then return end
    end end
    for j=34,39 do
        local overlap=0
        for i=0,15 do
            if colors[pixel(i,j)] then overlap=overlap+1 end
        end
        if overlap>1 and (j<38 or overlap>4) then return end
    end
    -- Find the first broad break below the cap. A narrow outline
    -- at either side may already be present in the wall behind it.
    local outline,quiet=false,false
    for j=9,21 do
        local changed=0
        for i=1,14 do
            if pixel(i,j)~=pixel(i,j-1) then changed=changed+1 end
        end
        if changed>=6 and outline then return j-1 end
        outline=quiet and changed>=6
        quiet=changed<6
    end
end

-- A walkable tile may include the feet of a wall above two or more
-- four-pixel stair bands. Follow the bands across tile seams until the
-- first columns which do not repeat, then check for paired stone sides.
local stride=4
function A.stairs(g,x,z,width)
    local function light(i,j)
        local c=Relief.ink(g,x*16+i,z*16+j)
        if c<0 then return end
        return math.floor(c/65536)%256+2*(math.floor(c/256)%256)+c%256
    end
    local function band(i,j)
        local a,b=light(i,j),light(i,j+1)
        local c,d=light(i,j+2),light(i,j+3)
        return a and b and c and d and math.min(a,b)-math.max(c,d)>160
    end
    local mid=math.floor(width/2)
    local start=16
    while start>=stride and band(mid,start-stride) do start=start-stride end
    if start>16-2*stride then return end
    local function repeats(i)
        for j=start,16-stride,stride do
            if not band(i,j) then return false end
        end
        return true
    end
    local l,r=mid,mid+1
    while l>0 and repeats(l-1) do l=l-1 end
    while r<width and repeats(r) do r=r+1 end
    if l<3 or l~=width-r or r-l<width/2 then return end
    for _,i in ipairs({l-1,r}) do
        -- The inner outline runs down the plinth. The stone beyond
        -- it has a single light cap, not another series of treads.
        local outline=light(i,start)
        if not outline then return end
        for j=start+1,14 do
            if light(i,j)~=outline then return end
        end
        local a=i<mid and i-1 or i+1
        local cap,face=light(a,start),light(a,start+stride)
        if not cap or not face or cap<=face then return end
    end
    return {start=start,side=l,stride=stride}
end

-- A divider can start halfway across the walkable strip behind it.
function A.dividerEdge(c)
    local e=c and c.extent
    return c and c.coll==0 and e and e.t==0 and e.n>0 and
        (e.b==8 or e.n==192 and not e.rect) and not c.threshold
end

return A
