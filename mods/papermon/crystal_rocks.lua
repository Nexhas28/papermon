-- Only the wall permission is safe to lift. Blocked movement by itself
-- includes water, one-way ledges, scripted drops and border sentinels.
local _,module=...
local Mesh=module("mesh")
local rise=Mesh.caveRise/Mesh.caveDepth
local Rocks={}
function Rocks.solid(c)
    return c and c.coll==0x07 and not (c.warp or c.walkable or c.water or c.ice
        or c.ledge or c.stair or c.door or c.caveExit)
end

function Rocks.height(g,c,left,right,north,south)
    local t=c.tiles
    -- Single rock outcrops and the lighter, broken ice pillars.
    if not left and not right then return 10/16 end
    if g.tilesetId==29 then return t[1]==196 and 6/16 or 9/16 end
    if t[1]==12 and t[2]==13 then return 11/16 end
    if not north and not south then return 6/16 end
    return south and 12/16 or 9/16
end

-- Two adjacent slopes can cross. Clip the exposed side at their exact
-- intersection, so the two halves meet without overlapping internal faces.
local function side(m,x,z,a,b,other,west)
    local p,q=0,0
    if other then p,q=other.back,other.top end
    local da,db=a-p,b-q
    if da<=0 and db<=0 then return end
    local l,r=0,1
    if da<0 then l=da/(da-db) end
    if db<0 then r=da/(da-db) end
    if not west then l,r=r,l end
    local edge=west and x or x+1
    local u=west and x or x+0.75
    local function point(d,h,k)
        return {edge,h+(k-h)*d,z+d}
    end
    local v1,v2=point(l,a,b),point(r,a,b)
    local v3,v4=point(r,p,q),point(l,p,q)
    m:tri(v1,v2,v3,u,z,u+.25,z,u+.25,z+1,.78)
    m:tri(v1,v3,v4,u,z,u+.25,z+1,u,z+1,.78)
end

-- Each run rises from zero along its north edge. Fold the last part of
-- the live swatch down the south face, reserving its projected pixel height.
function Rocks.draw(m,x,z,row)
    local s=row[x]
    local a,b=s.back,s.top
    local cut=s.drop and 1-b*rise/(1+a*rise) or 1
    m:quad({x,a,z},{x+1,a,z},{x+1,b,z+1},{x,b,z+1},x,z,1,cut,1)
    if s.drop then
        m:quad({x,b,z+1},{x+1,b,z+1},{x+1,0,z+1},{x,0,z+1},x,z+cut,1,1-cut,.88)
    end
    side(m,x,z,a,b,row[x-1],true)
    side(m,x,z,a,b,row[x+1],false)
end
return Rocks
