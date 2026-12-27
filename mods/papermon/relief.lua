-- Build a closed solid from the ink in a rectangular region of the
-- imported artwork. Merge runs on each face. Retain the source texels
-- on exposed edges and leave interior openings (e.g. wheels) clear.
local _,module=...
local Art=module("art")
local R={}
-- A wall mount restores the backing behind its blank upper margin.
function R.mountMatte(e,mount)
    return mount.art and e.rect and e.l==0 and e.r==16 and e.b==16 and e.t<=mount.art[2]
end

function R.ink(g,x,z)
    local tx,tz=math.floor(x/16),math.floor(z/16)
    local c=g:at(tx,tz)
    local ts=c and g.sources[c.pair]
    local t=Art.tile(ts,c and c.mid)
    return t and Art.pixel(ts,t,x%16,z%16) or -1
end

-- Locate the first row of the front within a known lid region. Vote
-- along columns, even across metatile boundaries. A one-row highlight
-- returns to the previous colour and a vertical strap has no vote.
-- Leave mixed or missing artwork to the motif's fallback.
function R.fold(g,x,z,width,first,last,strict)
    local votes={}
    local stable=strict and 4 or 2
    for i=x,x+width-1 do
        local prev,run=R.ink(g,i,z+first),1
        for j=first+1,last do
            local c=R.ink(g,i,z+j)
            if c==prev then
                run=run+1
            else
                if run>=stable and prev>0 and c>0 then
                    local nextRow=R.ink(g,i,z+j+1)
                    if nextRow>0 and nextRow~=prev then votes[j]=(votes[j] or 0)+1 end
                end
                prev,run=c,1
            end
        end
    end
    local best,count=nil,math.floor(width*(strict and .75 or .5))
    for j=first+stable,last do
        local n=votes[j] or 0
        if n>count then best,count=j,n
        elseif n==count then best=nil end
    end
    return best
end

-- Only trust a generic fold on a full native stamp. Require a longer
-- plateau and agreement across the leading edge of the joined piece.
-- Cache by source tile, never by screen position or lighting.
local function leadingFold(g,queue,pieces,unit)
    local fold
    for _,entry in ipairs(queue) do
        local x,z,c=unpack(entry)
        if pieces[g.key(x,z+1)]~=unit then
            if c.extent.n~=256 or c.artCrop or g.panel[g.key(x,z)] then return end
            local tile=Art.tile(g.sources[c.pair],c.mid)
            if not tile then return end
            if tile.frontFold==nil then
                tile.frontFold=R.fold(g,x*16+1,z*16,14,2,12,true) or false
            end
            if not tile.frontFold or fold and fold~=tile.frontFold then return end
            fold=tile.frontFold
        end
    end
    return fold
end

function R.volume(p,source,bounds,filter)
    local ax,az=p.u*16+source[1],p.v*16+source[2]
    return R.carve(p,source,bounds,function(i,j)
        local color=R.ink(p.g,ax+i,az+j)
        return color>0 and filter(color,i,j)
    end)
end

-- Use the same silhouette builder for floor artwork and for event
-- sprites. The caller supplies the mask in unscaled source pixels.
function R.carve(p,source,bounds,inside,maxInset)
    local u,v,w,h=unpack(source)
    local x,y,z,X,Y,Z=unpack(bounds)
    local dx,dy=(X-x)/w,(Y-y)/h
    local stride=w+2
    local mask={}
    for j=0,h-1 do
        for i=0,w-1 do
            if inside(i,j) then mask[j*stride+i]=true end
        end
    end
    local function run(first,step,n,edge,emit)
        local a
        for i=0,n do
            local cell=first+i*step
            if i<n and mask[cell] and (not edge or not mask[cell+edge]) then
                a=a or i
            elseif a then emit(a,i); a=nil end
        end
    end
    for j=0,h-1 do
        local row=j*stride
        local top,bottom=Y-j*dy,Y-(j+1)*dy
        run(row,1,w,nil,function(a,b)
            local l,r=x+a*dx,x+b*dx
            p:front(l,r,bottom,top,Z,u+a,v+j,b-a,1,1.15,21)
            p:front(r,l,bottom,top,z,u+b,v+j,a-b,1,.95,21)
        end)
        -- Turn the surface colour over the top of the solid while the
        -- one-pixel silhouette stays on its vertical face. Stretching
        -- an outline across the whole cap creates dark patches. Thin
        -- petals use zero inset to keep the flower centre off the rim.
        run(row,1,w,-stride,function(a,b)
            local inset=0
            for k=1,maxInset or 2 do
                local full=true
                for i=a,b-1 do
                    if not mask[row+k*stride+i] then full=false; break end
                end
                if not full then break end
                inset=k
            end
            p:top(x+a*dx,x+b*dx,z,Z,top,u+a,v+j+inset,b-a,1,1.07,21)
        end)
        run(row,1,w,stride,function(a,b)
            p:top(x+a*dx,x+b*dx,Z,z,bottom,u+a,v+j,b-a,1,.85,21)
        end)
    end
    for i=0,w-1 do
        local function rim(a,b,px,back,front)
            local top,bottom=Y-a*dy,Y-b*dy
            p:plane(p:pt(px,top,back),p:pt(px,top,front),p:pt(px,bottom,front),p:pt(px,bottom,back),
                u+i,v+a,1,b-a,.96,21)
        end
        run(i,stride,h,-1,function(a,b) rim(a,b,x+i*dx,z,Z) end)
        run(i,stride,h,1,function(a,b) rim(a,b,x+(i+1)*dx,Z,z) end)
    end
end
-- A generic cabinet, divider or workstation may span several cells
-- carrying different collision flags. Join continuous edges first and
-- choose a single elevation per piece. Only the leading edge folds down.
local function joined(ts,a,b,vertical,edge)
    if not edge and a.mid==b.mid then return true end
    local ta,tb=Art.tile(ts,a.mid),Art.tile(ts,b.mid)
    if not ta or not tb then return false end
    local count=0
    for i=0,15 do
        local ca=Art.pixel(ts,ta,vertical and i or 15,vertical and 15 or i)
        local cb=Art.pixel(ts,tb,vertical and i or 0,vertical and 0 or i)
        -- Opposing outlines often share one dark row. At the map edge
        -- require the material itself to continue through the seam.
        if ca>0 and ca==cb and (not edge or
            Art.pixel(ts,ta,i,14)==ca and Art.pixel(ts,tb,i,1)==ca) then
            count=count+1
        end
    end
    return count>=6
end
function R.components(g,paint,last,masked)
    local ts=g.sources[g.primary]
    local pieces,warps={},{}
    -- A playable final row may contain the end of a fixture. Never
    -- start one there, or include solid borders and partial wall feet.
    local playable=false
    if last>=g.z0 and last<=g.z1 then
        for x=g.x0,g.x1 do
            local c=g:at(x,last)
            if c and c.coll==0 and not (c.void or c.fringe or c.threshold) and c.extent and c.extent.n==256 then
                playable=true
                break
            end
        end
    end
    local function can(x,z)
        local tile=g:at(x,z)
        if not tile or tile.wallOwner or tile.sideWall or tile.wallTurn or tile.wallFoot then return end
        if z>last or tile.void or tile.fringe or tile.threshold or tile.coll==255
            or not tile.extent or tile.extent.n==0 or paint[g.key(x,z)]~=nil then return end
        if z==last and (not playable or tile.extent.n~=256) then return end
        if masked and masked(tile) then
            if z<last then paint[g.key(x,z)]={x,z} end
            return
        end
        if tile.coll==7 or tile.coll>=0x82 then return tile end
    end
    local function assemble(x,z,start)
        local q={{x,z,start}}
        local i=1
        local h=.62
        local unit={}
        pieces[g.key(x,z)]=unit
        while i<=#q do
            local a,b,c=unpack(q[i])
            local function visit(s,t)
                local k=g.key(s,t)
                if pieces[k] then return end
                local tile=can(s,t)
                if not tile then return end
                local first,second=c,tile
                if s<a or t<b then first,second=second,first end
                if joined(ts,first,second,t~=b,t~=b and (t==last or b==last)) then
                    pieces[k]=unit
                    q[#q+1]={s,t,tile}
                end
            end
            visit(a-1,b);visit(a+1,b);visit(a,b-1);visit(a,b+1)
            local behind=g:at(a,b-1)
            if behind and behind.beh==0x67 then warps[#warps+1]={a,b} end
            if c.coll==0x90 then h=math.max(h,.72) end
            if b+1<last and pieces[g.key(a,b-1)]==unit and pieces[g.key(a,b+1)]==unit then h=.84 end
            i=i+1
        end
        unit.height=h
        unit.fold=leadingFold(g,q,pieces,unit)
    end
    for z=g.z0,math.min(last-1,g.z1) do
        for x=g.x0,g.x1 do
            local t=can(x,z)
            if t and not pieces[g.key(x,z)] then assemble(x,z,t) end
        end
    end
    -- A divider can span multiple patterns. Lower its entire run so
    -- the warp behind it stays visible without notching the top.
    for _,pad in ipairs(warps) do
        local x,z=unpack(pad)
        while pieces[g.key(x-1,z)] do x=x-1 end
        while pieces[g.key(x,z)] do
            local unit=pieces[g.key(x,z)]
            unit.height,unit.fold=.16,14
            x=x+1
        end
    end
    return pieces
end
return R
