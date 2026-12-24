-- Small fixtures are often the same drawing stamped onto completely
-- different floor and wall art. Match the silhouette in palette space,
-- then expose a clean backing from the current room. Neither the colour
-- values nor a particular bank's tile numbers identify the object.
local _,module=...
local Art,F,P=module("art"),module("fixtures"),module("parts")
local Canopy,Motifs=module("canopy"),module("motifs")
local Worktops=module("worktops")
local D={}

-- Score visible background pixels on both sides of the object. Favour
-- repeated, low-detail tiles on ties, so a nearby piece of furniture
-- never becomes a second copy stamped beneath the model.
local function complexity(ts,t)
    if not t.inkCount then
        local seen,count={},0
        for y=0,15 do for x=0,15 do
            local c=Art.pixel(ts,t,x,y)
            if not seen[c] then
                count=count+1
                seen[c]=true
            end
        end end
        t.inkCount=count
    end
    return t.inkCount
end
local crown,pot={},{}
for _,x in ipairs({0,3,7,11,15}) do
    for _,y in ipairs({0,2,3}) do crown[#crown+1]={x,y} end
end
for _,x in ipairs({0,15}) do
    for _,y in ipairs({4,6,8,9,13,14,15}) do crown[#crown+1]={x,y} end
    for y=0,14,2 do pot[#pot+1]={x,y} end
end
for _,x in ipairs({2,13}) do
    for _,y in ipairs({2,4,5,7,8,12,13,15}) do pot[#pot+1]={x,y} end
end
local function choose(ts,bank,id,edges)
    local byEdge=bank.choice[edges]
    if byEdge and byEdge[id]~=nil then return byEdge[id] end
    local source=Art.tile(ts,id)
    local best,answer=-math.huge,nil
    for mid,info in pairs(bank.tiles) do
        local tile=Art.tile(ts,mid)
        local score=math.min(11,info.n)-math.min(23,2*complexity(ts,tile))
        for _,q in ipairs(edges) do
            if Art.pixel(ts,tile,q[1],q[2])==Art.pixel(ts,source,q[1],q[2]) then score=score+2 end
        end
        if score>best or score==best and mid<answer.mid then best,answer=score,info end
    end
    if not byEdge then byEdge={}; bank.choice[edges]=byEdge end
    byEdge[id]=answer or false
    return answer
end
local function bank() return {tiles={},choice={}} end
local function add(b,mid,x,z)
    local entry=b.tiles[mid]
    if entry then entry.n=entry.n+1
    else b.tiles[mid]={x,z,n=1,mid=mid} end
end

-- Mask the occupied parts of a stamp, score the visible backing against
-- clean material candidates, and keep the replacement tied to that room.
local function edgeRows(x0,x1,y0,y1)
    local r={}
    for y=y0,y1,2 do
        for x=x0,x1,2 do r[#r+1]={x,y} end
    end
    return r
end
local high,low=edgeRows(0,15,0,7),edgeRows(0,15,8,15)
local cushion={}
for i=0,15 do
    for _,j in ipairs({0,1,14,15}) do
        cushion[#cushion+1]={j,i}
    end
end
local rim={}
for i=0,15,2 do
    rim[#rim+1]={i,0}
    rim[#rim+1]={i,15}
    rim[#rim+1]={0,i}
    rim[#rim+1]={15,i}
end

function D.populate(m,g,replace,plain)
    local ts=g.sources[g.primary]
    local spots,floor,solid={},bank(),bank()
    local props={}
    local function collect(x,z,c)
        if c.beh==0x9e and c.coll==7 and Motifs.console(m,g,x,z) then
            c.stamp="console"
            g:at(x,z+1).overlaid=true
        else
            local kind=Motifs.identify(ts,Art.tile(ts,c.mid))
            if not kind or kind=="glassEnd" then return end
            if kind=="glass" then
                local endTile=g:at(x+1,z+1)
                if not endTile or endTile.coll~=7 or not g:blocked(x+1,z) or not g:blocked(x,z+1) or
                    Motifs.identify(ts,Art.tile(ts,endTile.mid))~="glassEnd" then return end
            end
            local free=kind=="blossom" or kind=="stool" or kind=="swivel" or kind=="pad"
            if c.coll~=(free and 0 or 7) then return end
            c.stamp=kind
            if kind=="standard" or kind=="upright" then
                local above=g:at(x,z-1)
                if above and not above.void and above.extent and above.extent.n>0 then
                    above.overlaid=true
                else c.stamp=nil; return end
            end
        end
        props[#props+1]={x,z,c}
    end
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if not c.void and not c.fringe and not c.threshold and c.extent and c.extent.n==256 then
                local tile=Art.tile(ts,c.mid)
                local part=c.plantPart
                if part=="pot" then
                    if c.object and c.object.owner=="decor.lua" then
                        local above=g:at(x,z-1)
                        spots[#spots+1]={x,z,c,above,above.plantPart}
                    end
                elseif c.coll==7 and c.object and c.object.owner=="stonepile.lua" then
                    module("stonepile").place(g,x,z)
                    replace[g.key(x,z)]=plain[0x29f] or plain.base
                elseif tile and not part then
                    if c.mid>=0x280 or c.beh==0x9e then collect(x,z,c) end
                    if not c.stamp then
                        if c.coll==7 then add(solid,c.mid,x,z)
                        elseif c.coll==0 or c.coll==0x2b then add(floor,c.mid,x,z) end
                    end
                end
            end
        end
    end
    -- A lid, leafy crown or panel foot can be stamped onto a walkable
    -- tile. Remove those candidates before solving the backing for any
    -- object, even when the last prop is found at the far end of the row.
    for _,prop in ipairs(props) do
        local x,z,c=unpack(prop)
        local extra=g:at(x,c.stamp=="console" and z+1 or z-1)
        if extra and extra.overlaid and not extra.stamp then
            floor.tiles[extra.mid],solid.tiles[extra.mid]=nil,nil
        end
    end
    local dominant=0
    for _,info in pairs(floor.tiles) do dominant=math.max(dominant,info.n) end
    local threshold=math.min(12,math.max(2,math.floor(math.sqrt(dominant))))
    for _,prop in ipairs(props) do
        local x,z,c=unpack(prop)
        local kind=c.stamp
        local k=g.key(x,z)
        if kind=="console" then
            local foot=g:at(x,z+1)
            local under=choose(ts,floor,foot.mid,low)
            -- A door jamb can match the bottom half exactly but carries
            -- unrelated ink on top. Require a recurring floor pattern
            -- before lifting the hidden half onto an exposed surface.
            if not under or under.n<threshold then under=plain.base end
            replace[k],replace[g.key(x,z+1)]=under,under
        elseif kind=="glass" then
            F.table(P.at(m,g,x,z))
            for j=z,z+1 do for i=x,x+1 do
                local donor=choose(ts,floor,g:mid(i,j),rim)
                replace[g.key(i,j)]=donor or plain.base
            end end
        elseif kind=="pad" then
            local colour=Art.pixel(ts,Art.tile(ts,c.mid),4,2)
            F.stool(P.at(m,g,x,z),colour%256>math.floor(colour/65536)%256)
            replace[k]=choose(ts,floor,c.mid,rim) or plain.base
        elseif kind=="stool" or kind=="swivel" then
            local wide=kind=="swivel"
            Worktops.stool(P.at(m,g,x,z),wide)
            local sample=choose(ts,floor,c.mid,cushion)
            replace[k]=sample or plain.base
        elseif kind=="blossom" then
            Motifs.blossom(m,g,x,z)
            replace[k]=choose(ts,floor,c.mid,rim) or plain.base
        else
            local head=g:at(x,z-1)
            local forest=kind=="standard"
            local base=forest and (choose(ts,floor,c.mid,rim) or plain.base) or plain.base
            if not head.stamp then
                if head.coll==7 then
                    head.artCrop={x,z-1,1,.59}
                else
                    local under=choose(ts,floor,head.mid,high) or base
                    replace[g.key(x,z-1)]=under
                    if forest then base=under end
                end
            end
            replace[k]=base
            if forest then Canopy.compact(g,x,z)
            else Motifs.upright(g,x,z) end
        end
    end
    for _,a in ipairs(spots) do
        local x,z,base,above=unpack(a)
        local fixed=above.coll==7
        local back=choose(ts,fixed and solid or floor,above.mid,crown)
        local under=choose(ts,floor,base.mid,pot)
        local key=g.key(x,z-1)
        if fixed and back then g.panel[key]=back.mid
        else replace[key]=back or plain.base end
        replace[g.key(x,z)]=under or plain.base
        if a[5]=="frond" then F.fern(P.at(m,g,x,z,x,z-1))
        else F.plant(P.at(m,g,x,z),8,8,.95) end
    end
end
return D
