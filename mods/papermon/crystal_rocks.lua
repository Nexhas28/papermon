-- Only the wall permission is safe to lift. Blocked movement by itself
-- includes water, one-way ledges, scripted drops and border sentinels.
local _,module=...
local Mesh,Grid=module("mesh"),module("crystal_grid")
local course=module("crystal_elevation").rise
local rise=Mesh.caveRise/Mesh.caveDepth
local Rocks={}
function Rocks.solid(c)
    return c and c.coll==0x07 and not (c.warp or c.walkable or c.water or c.ice
        or c.ledge or c.stair or c.door or c.caveExit)
end

-- The hop byte belongs to the walkable take-off cell. The next cell in
-- each permitted direction is the stone the host jumps over.
local function hop(c,axis,d)
    local dir=Grid.hop(c)
    return dir and dir[axis]==d
end

function Rocks.ledge(g,c)
    local x,z=c.x,c.z
    local right,left=hop(g:cell(x-1,z),1,1),hop(g:cell(x+1,z),1,-1)
    local down,up=hop(g:cell(x,z-1),2,1),hop(g:cell(x,z+1),2,-1)
    if right or left or down or up then
        return {left or up,right or up,left or down,right or down}
    end
    -- The fourth cell of a corner block joins two lips. Neither jump
    -- travels diagonally, so the corner has no cardinal takeoff of its own.
    for dx=-1,1,2 do
        local dir=Grid.hop(g:cell(x-dx,z-1))
        if dir and dir[1]==dx and dir[2]==1 then return {dx==-1,dx==1,true,true} end
    end
end

-- A boulder occupies its own footprint, even in a solid field of rocks.
-- The same rings are used on the repeating border. Keep the dark lower
-- rows on the exposed front and the highlight on the crown.
local foot={{0,0},{8,0},{16,0},{16,8},{16,16},{8,16},{0,16},{0,8}}
local rockShoulder={{3,3},{8,1},{13,3},{15,8},{13,12},{8,14},{3,12},{1,8}}
function Rocks.boulder(m,x,z,u,v,size,height)
    local bottom,ring,rect={},{},{u,v,u+size,v+size}
    local s=size/16
    for i,a in ipairs(foot) do
        local b=rockShoulder[i]
        bottom[i]={{x+a[1]*s,0,z+a[2]*s},u+a[1]*s,v+a[2]*s}
        ring[i]={{x+b[1]*s,height*.7,z+b[2]*s},u+b[1]*s,v+b[2]*s*.65}
    end
    m:artBand(bottom,ring,1,rect)
    local top={x+8*s,height,z+8*s}
    for i,a in ipairs(ring) do
        local b=ring[i%8+1]
        m:tri(a[1],b[1],top,a[2],a[3],b[2],b[3],u+8*s,v+5*s,1,nil,nil,rect)
    end
end

-- Crystal's ice formations span either one cell or an entire metatile.
-- Draw a complete large formation once, at the depth of its southern edge.
local iceStone={[130]=true,[196]=true,[6]=true}
function Rocks.outcrop(m,g,c)
    local x,z,t=c.x,c.z,c.tiles
    if g.tilesetId==29 then
        local block=g.blocks and g.blocks[math.floor(z/2)*g.def.width+math.floor(x/2)+1]
        if block==0 then block=g.border end
        if block==0x19 or block==0x3b or block==0x0b then
            if x%2==1 and z%2==1 then Rocks.boulder(m,x-1,z-1,x-1,z-1,2,18/16) end
            return true
        end
        if not iceStone[t[1]] then return false end
    elseif not (t[1]==12 and t[2]==13 and t[3]==28 and t[4]==29) then return false end
    Rocks.boulder(m,x,z,x,z,1,t[1]==196 and 7/16 or 1)
    return true
end

-- Each profile is a 3x3 lattice at 8px spacing, ordered north to south.
-- The first coordinate runs from the foot towards the plateau. The outer
-- turn takes the lower of the two slopes, the inside turn the higher.
local shoulder=.75
local sideWall={0,shoulder,1, 0,shoulder,1, 0,shoulder,1}
local back={0,0,1, 0,0,1, 0,shoulder,1}
local outside={0,shoulder,1, 0,shoulder,shoulder, 0,0,0}
local inside={1,1,1, shoulder,shoulder,1, 0,shoulder,1}
local face={1,1,1, shoulder,shoulder,shoulder, 0,0,0}
-- Block $31 has a square 16px cap with an 8px slope on all four sides.
local smallBack={0,0,0, 0,1,1, 0,1,1}
local smallFront={0,1,1, 0,1,1, 0,0,0}
-- The first two tile bytes identify the direction. Ice Path reuses its
-- corner drawings on a single large stone, handled by outcrop above.
local cave={
    [0x1515]={sideWall,1},[0x1717]={sideWall,-1},
    [0x0105]={back,1},[0x0701]={back,-1},
    [0x1525]={outside,1},[0x2717]={outside,-1},
    [0x260b]={inside,1},[0x0a26]={inside,-1},
    [0x2626]={face,0},
    [0x0524]={smallBack,1},[0x2407]={smallBack,-1},
    [0x1516]={smallFront,1},[0x1617]={smallFront,-1}
}
local ice={
    [0xa8a9]={sideWall,1},[0xacad]={sideWall,-1},
    [0x9899]={sideWall,1},[0x9c9d]={sideWall,-1},
    [0x8889]={back,1},[0x8c8d]={back,-1},
    [0xb8b9]={outside,1},[0xbcbd]={outside,-1},
    [0xa2a3]={inside,1},[0xa0a1]={inside,-1},
    [0xbaba]={face,0},[0xbabb]={face,0},[0xb9ba]={face,0},[0x8081]={face,0}
}

function Rocks.slope(g,c,heights)
    local profiles=g.tilesetId==29 and ice or cave
    local spec=profiles[256*c.tiles[1]+c.tiles[2]]
    if not spec then return end
    local shape,dx=spec[1],spec[2]
    if shape==smallBack or shape==smallFront then return shape,dx<0,course/16 end
    -- Sample the landing on the inside, never the taller of the two
    -- neighbours. An outer corner meets its landing on the diagonal.
    local x,z=c.x+dx,c.z
    if shape==outside or shape==face then z=z-1 end
    if x<0 or x>=g.w then return end
    local top=heights[z*g.w+x]
    if not top or top<course then return end
    return shape,dx<0,top/16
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
    -- Stay on the same row of art at each clipped endpoint. The four-pixel
    -- strip runs from the outer edge of the swatch toward its centre.
    local u=edge+(west and .25 or -.25)
    local v1={edge,a+(b-a)*l,z+l}
    local v2={edge,a+(b-a)*r,z+r}
    local v3={edge,p+(q-p)*r,z+r}
    local v4={edge,p+(q-p)*l,z+l}
    -- At a tapered end only the second triangle may survive. Its tip
    -- still belongs to the upper edge of the strip.
    local tip=math.abs(v2[2]-v3[2])<1e-7 and edge or u
    m:tri(v1,v2,v3,edge,z+l,edge,z+r,u,z+r,.78)
    m:tri(v1,v3,v4,edge,z+l,tip,z+r,u,z+l,.78)
end

-- Split the swatch in proportion to the projected heights of the step,
-- top and exposed front. Reserve at least one source row for the top.
function Rocks.draw(m,x,z,row)
    local s=row[x]
    local a,b=s.back,s.top
    local step=s.step or a
    local span=1+(step-(s.drop and 0 or b))*rise
    local start=step>a and (step-a)*rise/span or 0
    local cut=s.drop and math.max(start+1/16,1-b*rise/span) or 1
    if step>a then
        m:quad({x,step,z},{x+1,step,z},{x+1,a,z},{x,a,z},x,z,1,start,.88)
    end
    if z==0 and a>0 then
        m:quad({x+1,a,z},{x,a,z},{x,0,z},{x+1,0,z},x+1,z,-1,1/16,.78)
    end
    m:quad({x,a,z},{x+1,a,z},{x+1,b,z+1},{x,b,z+1},x,z+start,1,cut-start,1)
    if s.drop then
        m:quad({x,b,z+1},{x+1,b,z+1},{x+1,0,z+1},{x,0,z+1},x,z+cut,1,1-cut,.88)
    end
    side(m,x,z,a,b,row[x-1],true)
    side(m,x,z,a,b,row[x+1],false)
end
return Rocks
