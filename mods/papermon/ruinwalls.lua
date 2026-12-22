-- Interior stone partitions are painted in two projections. Along a
-- horizontal run, the cap lies on the walking row behind the dotted
-- face. Along a return the tile itself is a plan view of the cap.
local _,module=...
local Art=module("art")
local P={}
local floor=math.floor

-- Accept a whole strip of stone, never a corner with exposed floor.
-- Read the ramp from the intact course so recolours and alternate
-- damage stamps can be used without enumerating their IDs.
local function stone(ts,t,side)
    if not t then return end
    local key=side and "uprightStrip" or "crossStrip"
    if t[key]~=nil then return t[key] end
    t[key]=false
    local ref=Art.tile(ts,0x2a1)
    if not ref then return end
    local pale=Art.pixel(ts,ref,8,7)
    local rim,deep=Art.pixel(ts,ref,8,4),Art.pixel(ts,ref,8,13)
    if pale==deep or pale==rim then return end
    local u,v,w,h=0,4,16,9
    if side then
        if Art.pixel(ts,t,8,0)~=pale or Art.pixel(ts,t,8,15)~=pale then return end
        u,v,w,h=1,0,14,16
    end
    local cuts,count={},0
    for j=v,v+h-1 do for i=u,u+w-1 do
        local ink=Art.pixel(ts,t,i,j)
        if ink==pale then count=count+1
        elseif ink~=rim and ink~=deep then return
        elseif side and i>1 and i<14 or not side and j>4 and j<12 then
            cuts[16*j+i]=ink==deep and 1 or .45
        end
    end end
    if count<w*h/2 then return end
    t[key]={u/16,v/16,w/16,h/16,cuts=next(cuts) and cuts}
    return t[key]
end

-- Cut into the original fan only where a chip was painted. All four
-- triangles share a UV clamp and their edge vertices stay on the rim.
local function chipped(x,z,strip)
    local u,v,w,h=unpack(strip)
    local region={x+u,z+v,x+u+w,z+v+h}
    return function(m,a,b,c,au,av,bu,bv,cu,cv)
        local function point(i,j)
            local f,g=i/4,j/4
            local function mix(p,q,r) return p+(q-p)*f+(r-p)*g end
            local tx,ty=mix(au,bu,cu),mix(av,bv,cv)
            local k=floor((tx-x)*16+1e-6)+16*floor((ty-z)*16+1e-6)
            local drop=i+j<4 and strip.cuts[k] or 0
            return {mix(a[1],b[1],c[1]),mix(a[2],b[2],c[2])-drop/16,mix(a[3],b[3],c[3]),tx,ty}
        end
        local function facet(p,q,r)
            m:tri(p,q,r,p[4],p[5],q[4],q[5],r[4],r[5],1,nil,0,region)
        end
        local last={}
        for i=0,4 do
            local row={}
            for j=0,4-i do
                row[j]=point(i,j)
                if i>0 then
                    facet(last[j],row[j],last[j+1])
                    if j>0 then facet(last[j],row[j-1],row[j]) end
                end
            end
            last=row
        end
    end
end

function P.materials(g,c,x,z)
    local ts=g.sources[c.pair]
    local face=Art.tile(ts,c.mid)
    local behind=g:at(x,z-1)
    local strip=stone(ts,face,true)
    local row=z
    if not strip and behind and behind.coll==0x2b and behind.pair==c.pair then
        strip=stone(ts,Art.tile(ts,behind.mid),false)
        row=z-1
    end
    -- A complete dotted course can carry its own weathering. At
    -- turned ends the source contains slivers of the floor and shadow.
    local a,b=x,z
    local plain=Art.tile(ts,0x2b9)
    if not (face and plain and Art.pixel(ts,face,0,0)==Art.pixel(ts,plain,0,0)
        and Art.pixel(ts,face,15,0)==Art.pixel(ts,plain,15,0) and Art.matchRock(ts,face,{0x2b9})) then
        a,b=g:sampleOr(0x2b9,x,z)
    end
    if strip then
        return x+strip[1],row+strip[2],strip[3],strip[4],a,b,1,1,strip.cuts and chipped(x,row,strip)
    end
    local u,v=g:sampleOr(0x2a1,x,z)
    return u,v+4/16,1,9/16,a,b,1,1
end

return P
