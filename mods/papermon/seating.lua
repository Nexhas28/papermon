-- The sprite paints the cushion and back separately, with a dark frame
-- around both. Keep the support heights used by props and seated actors.
local _,module=...
local Mesh=module("mesh")
local S={}
local blue={pad=0x9cd5ff,leg=0xac9441}
local red={pad=0xe68b62,leg=0xbd624a}
local orange={pad=0xdeac6a,leg=0xbdcdc5}
local ship={pad=0xffff62,leg=0xdedee6}
local mint={pad=0xe6f6ee,leg=0xbdc5d5}
local paints={mint=mint,blue=blue,red=red,house=blue,ship=ship,orange=orange}

local function stool(p)
    local ink=0x52526a
    for _,x in ipairs({1,11}) do
        for _,z in ipairs({4,9}) do
            p:box(x,0,z,x+4,3,z+3,ink)
            p:box(x+1,.75,z+3,x+3,3,z+3.1,0xac9441)
        end
    end
    p:case(1,3,4,15,6,12,1,ink)
    p:front(2,14,3.8,6,12.05,2,14,12,1)
    p:top(2,14,5,11,6.04,2,9,12,5)
    p:foot(8,8,12,9,.56)
    p:cushion(6)
end

-- Four short legs carry a dark rail and a padded seat. Only the upper
-- face carries the tufting or piping. The last row of grey pixels in
-- the source is the floor shadow, broken by the two front feet.
function S.lowStool(p,key)
    local round,demo=key=="safari_stool",key=="demo_stool"
    local ink=round and 0x5a5a41 or 0x52526a
    local edge=round and 0x949473 or demo and 0xd5cde6 or 0x7b7b62
    local x,z=demo and 2 or 1,demo and 3 or 1.5
    local corner=round and 3 or 1
    local width=key=="table_stool" and 3 or 2
    local y=demo and 5.75 or 6.25
    for _,a in ipairs({5-width,11}) do
        for _,b in ipairs({z+1,13-z}) do
            p:box(a,0,b,a+width,3.55,b+2,ink)
            p:box(a+.4,.85,b+2,a+width-.4,3.5,b+2.08,demo and 0x737b83 or round and edge or 0x9c9c62)
        end
    end
    p:case(x,3.5,z,16-x,4.35,16-z,corner,ink)
    p:case(x+.1,4.35,z+.1,15.9-x,y-.45,15.9-z,corner,edge)
    p:case(x,y-.45,z,16-x,y-.06,16-z,corner,ink)
    if round then
        p:case(2,y-.06,2.5,14,y,13.5,2.5,edge,0xeeee8b)
        for _,u in ipairs({4,11}) do
            for _,v in ipairs({5,10}) do p:box(u,y,v,u+1,y+.06,v+1,0xbdbd83) end
        end
    elseif demo then
        p:top(3,13,4,12,y,3,6,10,6)
        p:front(3,13,4.35,y-.45,12.95,3,12,10,2)
    else
        p:top(2,14,2.5,13.5,y,2,4,12,9)
    end
    p:foot(8,8,13-x,13-z,.55)
    p:cushion(y)
end

function S.chair(p,obj)
    if obj.key=="checked_seat" then return stool(p) end
    if obj.back=="north" then
        local ink=0x52526a
        for _,x in ipairs({3,11}) do
            for _,z in ipairs({3,12}) do p:box(x,0,z,x+2,4,z+2,ink) end
            p:box(x,4,3,x+2,10,5,ink)
        end
        p:case(2,3.8,3,14,5.7,14,.7,ink)
        p:top(2,14,4,14,5.75,2,6,12,7)
        p:case(2,8,2,14,13,5,1,ink,blue.pad)
        p:front(2,14,8,13,5.05,2,1,12,5)
        p:foot(8,9,11,11,.59)
        p:cushion(5.71)
        return
    end
    local left=obj.back=="left"
    local paint=assert(paints[obj.finish],"Unknown chair finish")
    local house=obj.finish=="house"
    local y=paint==ship and 6.48 or house and 5.76 or 5.71
    local ink=paint==orange and 0x414a6a or 0x52526a
    -- The back is wider on the blue and yellow chairs. Keep the
    -- cushion centred under the sitter when the frame changes sides.
    local wide=paint==blue or paint==ship
    local w=wide and 5 or 4
    local x=(wide or paint==mint) and (left and 0 or 4) or paint==orange and (left and 1 or 3) or 2
    local back=left and x or x+12-w
    local seat=left and x+w or x
    local first=paint==orange and 3 or paint==mint and 1 or 0
    local row=first+(paint==red and 5 or 4)
    local edge=paint==orange and 15 or 12
    local depth=(edge-row)/Mesh.indoorDepth
    local z,Z=8-depth/2,8+depth/2
    local Y=y+(row-first)/Mesh.indoorRise
    local inset=wide and 1 or 0
    local l,r=x+(left and inset or 0),x+12-(left and 0 or inset)
    -- Emit the legs now so they turn with the seat instead of joining
    -- the room's axis-aligned boxes at the end of the build.
    local diagonal=obj.key=="rotated_chair"
    local m=p.m
    local start,queue=#m.vertices,m.solids
    if diagonal then m.solids=nil end
    -- Continue the rear legs through the seat to the upholstered rail.
    local post=left and l or r-2.5
    for _,u in ipairs({l,r-2.5}) do
        for _,v in ipairs({z,Z-2.5}) do
            p:box(u,0,v,u+2.5,y-2.25,v+2.5,ink)
            p:box(u+.75,.6,v+2.4,u+1.75,y-2.25,v+2.6,paint.leg)
            if u==post then
                p:box(u+.25,y-.65,v+.4,u+2.25,y+.8,v+2.1,ink)
            end
        end
    end
    p:case(l,y-2.25,z,r,y-.65,Z,.65,ink)
    p:front(l,r,y-2.25,y-.65,Z+.04,l,edge,r-l,paint==orange and 4 or 2)
    p:case(l,y-.65,z+.3,r,y,Z-.3,.65,paint.pad)
    p:top(seat,seat+12-w,z+1,Z,y+.04,seat,row+1,12-w,edge-row-1)
    p:case(back,y+.8,z,back+w,Y,Z,1,ink)
    p:case(back-.15,y+1.6,z+1,back+w+.15,Y-.8,Z-1,.6,paint.pad)
    p:top(back+1,back+w-1,z+1,Z,Y+.04,back+1,first+1,w-2,edge-row-1)
    -- On the wide and mint backs, rows 8–9 are upholstery. The next
    -- rows include a rear leg. Leave one pixel of frame below the pad.
    local framed=wide or paint==mint
    local bottom=y+.8+(framed and 1/Mesh.indoorRise or 0)
    p:front(back+1,back+w-1,bottom,Y,Z+.04,back+1,first+edge-row,w-2,framed and 2 or row-first)

    if diagonal then
        m.solids=queue
        local c=math.sqrt(.5)
        local s=left and c or -c
        local cx,cz=8,left and 9 or 7
        for i=start+1,#m.vertices do
            local v=m.vertices[i]
            local dx,dz=v[1]-p.x-(x+6)/16,v[3]-p.z-8/16
            v[1],v[3]=p.x+cx/16+c*dx-s*dz,p.z+cz/16+s*dx+c*dz
            v[6],v[8]=c*v[6]-s*v[8],s*v[6]+c*v[8]
        end
        p:foot(cx,cz,11,11,.59)
    elseif house then
        p:foot(x+6,8,10.72,10.88,.5)
    else
        p:foot(x+6,8,11,11,paint==ship and .57 or .59)
    end
    p:cushion(y)
end
return S
