-- Recover floor artwork for raised furniture, cross walls and corners.
-- Painted shadows in the map cannot move with the lighting. Remove one
-- only when its pattern and palette changes agree with an intact
-- floor in this room and a fixture or the room perimeter borders the stamp.
local _,module=...
local Art=module("art")
local F={}

local function ground(ts,id)
    local src=Art.tile(ts,id)
    if not src or Art.extent(ts,id).n~=256 then return end
    if src.floorColors==nil then
        local colors={}
        local n=0
        for j=0,15 do for i=0,15 do
            local c=Art.pixel(ts,src,i,j)
            colors[c]=(colors[c] or 0)+1
            if colors[c]==1 then
                n=n+1
                if n>5 then src.floorColors=false;return end
            end
        end end
        -- A few neutral highlights at grout intersections or board ends
        -- can disappear into the floor palette in the painted shadow.
        if n>=3 then
            for c,count in pairs(colors) do
                if count<=12 and c>0 and c%0x010101==0 then
                    if src.floorAccent then src.floorAccent=nil;break end
                    src.floorAccent=c
                end
            end
        end
        -- Alternating tiles may have a fifth ink at the grout joins.
        -- Require both a neutral accent and a sparse second detail.
        if n==5 then
            local join=false
            for ink,count in pairs(colors) do
                if ink~=src.floorAccent and count<=2 then join=true end
            end
            if not (join and src.floorAccent) then src.floorColors=false;return end
        end
        src.floorColors=n>=2 and colors
    end
    return src.floorColors
end

local function darker(a,b,accent)
    local r=math.floor(a/65536)-math.floor(b/65536)
    local g=math.floor(a/256)%256-math.floor(b/256)%256
    local v=a%256-b%256
    local n=r+g+v
    -- Neutral pinheads can take on the hue of the shadowed boards.
    if accent then return 2*r+4*g+v>0 end
    if n<32 or n>160 then return false end
    -- Orange tiles use a slightly stronger first step. Require the
    -- same corroboration as a tint and only allow a pure darkening.
    if n>150 then return false,r>=0 and g>=0 and v>=0 end
    if r>=0 and g>=0 and v>=0 then return true end
    -- One step on a 5-bit channel expands to eight or nine units.
    -- Report this separately so a tint alone cannot identify a shadow.
    local rises=(r<0 and 1 or 0)+(g<0 and 1 or 0)+(v<0 and 1 or 0)
    return false,rises==1 and math.min(r,g,v)>=-9
end

-- Grates have a one-pixel bevel on the right and bottom. Its last
-- shade is neutral, with more blue than the unshadowed bevel. Require
-- two ordinary steps leading into that ink and an exact shadow edge.
local function grate(ts,src,ref,changes,rim)
    if ref.floorColors[rim]~=29 or changes[rim]%0x010101~=0 or not darker(rim,changes[rim],true) then return false end
    local prior={}
    for u,v in pairs(changes) do prior[v]=u end
    local mid=prior[rim]
    local light=mid and prior[mid]
    if not light or not darker(light,mid) or not darker(mid,rim) then return false end
    local function shifted(i,j) return Art.pixel(ts,ref,i,j)~=Art.pixel(ts,src,i,j) end
    local left,top=shifted(0,8),shifted(8,0)
    local diagonal=not shifted(0,0)
    if not (left or top) or diagonal and left then return false end
    for j=0,15 do for i=0,15 do
        local ink=Art.pixel(ts,ref,i,j)
        local bevel=i==15 and j>0 or j==15 and i>0
        if not changes[ink] or (ink==rim)~=bevel then return false end
        local shaded=left and i<8 or top and j<8 and (not diagonal or i>j)
        if shifted(i,j)~=shaded then return false end
    end end
    return true
end

-- Some palettes share a ramp between light and shade. Others give
-- every floor colour its own shadow ink, including the board ends.
-- In that case require a consistent remapping of whole 8x8 quadrants.
-- Cuts exclude wall art, which is drawn separately from the exposed floor.
local function cast(ts,src,ref,cut)
    local changes,accents,quarters={},{},{}
    local n,steps,common,accentPixels=0,0,0,0
    local regular=true
    local extraFrom,extraTo
    for j=0,15 do for i=0,15 do
        local side=i<8 and 1 or 2
        if not cut or j>=(cut[side] or 0)*16 then
            local u,v=Art.pixel(ts,ref,i,j),Art.pixel(ts,src,i,j)
            local quarter=side+(j<8 and 0 or 2)
            if u~=v and u==ref.floorAccent then
                if not darker(u,v,true) then return false end
                accents[v]=true
                accentPixels=accentPixels+1
            else
                if quarters[quarter]~=nil and quarters[quarter]~=(u~=v) then regular=false end
                quarters[quarter]=u~=v
                if u~=v then
                    if v<=0 then return false end
                    local prior=changes[u]
                    if not prior then
                        changes[u]=v
                    elseif prior~=v then
                        -- A single grout intersection may skip one shade.
                        -- Check both inks against the completed ramp below.
                        if extraFrom then return false end
                        extraFrom,extraTo=u,v
                    end
                    n=n+1
                end
            end
        end
    end end
    if n<24 then return false end
    local ramp,exception,rim=false,false
    local inks={}
    for u,v in pairs(changes) do
        if inks[v] then return false end
        inks[v]=true
        if changes[v] then ramp=true end
        -- A dark pinhead can shift to the outline colour, which has
        -- more blue despite being darker overall.
        local dark,partial=darker(u,v)
        if not dark and not (ref.floorColors[u]<=12 and darker(u,v,true)) then
            if exception then return false end
            if not partial then rim=u end
            exception=true
        end
        steps=steps+1
        if ref.floorColors[u]>12 then common=common+1 end
    end
    if steps<2 or common==0 then return false end
    -- Board shadows can end in neutral grey. Require the complete
    -- four-ink chain, including the three ordinary steps into the seam.
    if rim and steps==4 and common==4 and regular and changes[rim]%0x010101==0 and darker(rim,changes[rim],true) then
        for first,second in pairs(changes) do
            local third=changes[second]
            if third and changes[third]==rim and darker(first,second) and darker(second,third) and darker(third,rim) then
                return n
            end
        end
    end
    if rim then
        if cut or extraFrom or common~=3 or steps~=3 or ref.floorAccent then return false end
        return grate(ts,src,ref,changes,rim) and n
    end
    if extraFrom and changes[changes[extraFrom]]~=extraTo then return false end
    for ink in pairs(accents) do
        if not changes[ink] and not inks[ink] then return false end
    end
    -- A complete recolour without a shared ramp may be another floor.
    -- A tinted or high-contrast step needs a second ordinary step,
    -- a shared ramp and a clean pattern outside the shadow.
    if ramp and not exception then return n end
    if exception and not ramp then return false end
    -- Neutral dots do not count towards the pattern match, but they
    -- still change colour when the entire tile has been recoloured.
    if not regular or common<2 or n+accentPixels==256 then return false end
    if cut then
        -- An excluded corner must really contain different artwork.
        -- Never accept a full recolour by hiding one of its quadrants.
        for i=0,15 do
            local side=i<8 and 1 or 2
            for j=0,(cut[side] or 0)*16-1 do
                local u,v=Art.pixel(ts,ref,i,j),Art.pixel(ts,src,i,j)
                if u~=v and changes[u]~=v and not (u==ref.floorAccent and accents[v]) then return n end
            end
        end
        return false
    end
    return n
end

-- A repeated half-tile shadow gives us both the original pattern and its
-- shaded palette. Learn it only from an exact, aligned half of the room's
-- main material. This also covers floors whose darkest ink turns grey.
local function halfShade(ts,ref,src)
    local ramp,changed,exception={},0,false
    local top,left=true,true
    for j=0,15 do for i=0,15 do
        local u,v=Art.pixel(ts,ref,i,j),Art.pixel(ts,src,i,j)
        if u~=v then
            if j>=8 then top=false end
            if i>=8 then left=false end
            if not (top or left) or v<=0 then return end
            if not ramp[u] then
                local dark,tint=darker(u,v)
                if not dark then
                    if exception or not (tint or darker(u,v,true) and ref.floorColors[u]>=32) then return end
                    exception=true
                end
                ramp[u]=v
            elseif ramp[u]~=v then return end
            changed=changed+1
        end
    end end
    if changed<112 then return end
    local steps=0
    for ink,count in pairs(ref.floorColors) do
        if count>12 then
            if not ramp[ink] then return end
            steps=steps+1
        end
    end
    if steps<2 then return end
    if exception and steps==2 then
        local chain=false
        for _,ink in pairs(ramp) do
            if ramp[ink] and ramp[ink]%0x010101==0 then chain=true end
        end
        if not chain then return end
    end
    for j=0,15 do for i=0,15 do
        if top and j<8 or left and i<8 then
            local u=Art.pixel(ts,ref,i,j)
            if (ramp[u] or u)~=Art.pixel(ts,src,i,j) then return end
        end
    end end
    return ramp
end

-- Some wall runs use solid shade, then a short or diagonal return.
-- Require every changed pixel to belong to the same pattern and ramp.
local function follows(ts,ref,src,ramp)
    local count,detail=0,0
    for j=0,15 do for i=0,15 do
        local u,v=Art.pixel(ts,ref,i,j),Art.pixel(ts,src,i,j)
        if u~=v then
            local shade=ramp[u]
            if not shade then return false end
            if shade~=v then
                -- A board end can skip a step. The highlights along a
                -- bevel may instead stop at an intermediate floor ink.
                if ramp[shade]~=v and not (ref.floorColors[v] and darker(u,v,true) and (darker(v,shade,true) or ramp[v])) then
                    return false
                end
                detail=detail+1
                if detail>20 then return false end
            end
            count=count+1
        end
    end end
    return count>=48 and count>detail*4
end

-- A raised counter may leave its rear lip on the preceding tile.
-- Replace the solid shade only up to the first row of the lip.
local function beforeLip(ts,ref,src,ramp)
    if not src then return end
    for j=0,11 do for i=0,15 do
        local ink=Art.pixel(ts,ref,i,j)
        if (ramp[ink] or ink)~=Art.pixel(ts,src,i,j) then return end
    end end
    -- The outline occupies the first row of the last quarter. Check
    -- for a continuous strip of counter artwork immediately below it.
    for i=0,15 do
        local ink=Art.pixel(ts,src,i,13)
        if ink<=0 or ref.floorColors[ink] then return end
    end
    return {.75,.75}
end

-- A recovered backing may itself contain the bottom of the wall.
-- Replace only those rows, keeping the floor pattern below the joint.
function F.underWall(m,x,z,c,base,donor)
    local u,v=x,z
    if base then u,v=base[1],base[2] end
    -- A post hides part of a shaded floor. Prefer the recovered material
    -- over the adjacent painted half when the floor pattern matched.
    if c.postDonor then donor=base or c.postDonor end
    local a,b=donor[1],donor[2]
    -- Retain any trim still painted on the floor. A modelled wall
    -- already owns its upper pixels, so cover those with clean backing.
    if c.floorTrim then a,b=x,c.floorTrimZ or z end
    for i=1,2 do
        local dx=(i-1)*.5
        local cut=(c.floorTrim or c.wallCut)[i] or 0
        if cut>0 then m:floor(x+dx,z,.5,cut,0,a+dx,b) end
        if cut<1 then m:floor(x+dx,z+cut,.5,1-cut,0,u+dx,v+cut) end
    end
end

function F.new(g,plain,counts,paint)
    local ts=g.sources[g.primary]
    local refs,light,full={},{},{}
    for id,n in pairs(counts) do
        if n>=2 and ground(ts,id) then refs[#refs+1]=id end
    end
    table.sort(refs,function(a,b)
        return counts[a]>counts[b] or counts[a]==counts[b] and a<b
    end)
    local main=refs[1]
    local material=main and Art.tile(ts,main)
    -- The room scan keeps the first tile to reach the highest count. In a
    -- small room a rug edge can tie the boards. A mixed stamp backs the
    -- walls and doorways only where it outnumbers every floor material.
    if main and plain.base then
        local id=g:mid(plain.base[1],plain.base[2])
        if id~=main and counts[main]>=(counts[id] or 0) and not ground(ts,id) then plain.base=plain[main] end
    end
    local ramp
    if main and counts[main]>=8 and plain[main]==plain.base then
        -- A partially shaded pattern can have more inks than a donor.
        local best
        for id,count in pairs(counts) do
            if id~=main and count>=2 and (not best or count>counts[best] or count==counts[best] and id<best) then
                local tile=Art.tile(ts,id)
                local shade=tile and halfShade(ts,material,tile)
                if shade then best,ramp=id,shade end
            end
        end
    end
    -- Hidden barriers retain the floor pattern, with only tiny corner
    -- highlights as a clue. Preserve those pixels and the collision flag.
    local masks={}
    local function matches(src,ref)
        local corners={}
        local changed=0
        for j=0,15 do for i=0,15 do
            if Art.pixel(ts,src,i,j)~=Art.pixel(ts,ref,i,j) then
                if i>=4 and i<12 or j>=4 and j<12 then return false end
                corners[math.floor(i/8)+2*math.floor(j/8)]=true
                changed=changed+1
                if changed>12 then return false end
            end
        end end
        return corners[0] and corners[1] and corners[2] and corners[3]
    end
    local function masked(c)
        if c.coll~=7 or c.beh~=0 or c.extent.n~=256 or c.artCrop then return false end
        if masks[c.mid]==nil then
            masks[c.mid]=false
            local src=Art.tile(ts,c.mid)
            for _,id in ipairs(refs) do
                if src and matches(src,Art.tile(ts,id)) then masks[c.mid]=true;break end
            end
        end
        return masks[c.mid]
    end
    local trims={{.5,0},{0,.5},{.5,.5}}
    local mixed={}
    local function clear(id,cut)
        if id<0 then return end
        if cut or light[id]==nil then
            local match,best=false,0
            local tile=Art.tile(ts,id)
            if tile and ramp and not cut and follows(ts,material,tile,ramp) then
                match=plain[main]
            elseif tile then
                for _,other in ipairs(refs) do
                    -- A half-shaded stamp can outnumber clean floor. Prefer
                    -- the most recovered pixels, using frequency for ties.
                    local n=id~=other and cast(ts,tile,Art.tile(ts,other),cut)
                    if n and n>best then
                        match,best=plain[other],n
                        if n==256 then break end
                    end
                end
            end
            if cut then return match or nil end
            light[id]=match
        end
        return light[id] or nil
    end
    -- Doorways and raised props use this backing without another pass.
    if plain.base then plain.base=clear(g:mid(plain.base[1],plain.base[2])) or plain.base end
    -- At the foot of a panel, the top corners may contain the sill.
    -- Keep those quadrants verbatim and match every remaining pixel.
    -- A mat may occupy an entire half of a tile. Keep that half intact
    -- only when the exposed side matches a separate shaded floor stamp
    -- all the way down, including its clean bottom corner.
    local function matEdge(id,side)
        local src=Art.tile(ts,id)
        local start=(side-1)*8
        local function same(t)
            for j=0,15 do for i=start,start+7 do
                if Art.pixel(ts,src,i,j)~=Art.pixel(ts,t,i,j) then return false end
            end end
            return true
        end
        for _,other in ipairs(refs) do
            if other~=id and same(Art.tile(ts,other)) then
                local sample=clear(other)
                if sample then
                    local donor=Art.tile(ts,g:mid(sample[1],sample[2]))
                    if halfShade(ts,donor,Art.tile(ts,other)) and not same(donor) then
                        return {sample,side==1 and {0,1} or {1,0}}
                    end
                end
            end
        end
    end
    -- The outline under a raised step can cross the top of a shaded
    -- strip. Count its full-width rows of a single non-floor ink.
    local function lip(id)
        local src,colors=Art.tile(ts,id),main and ground(ts,main)
        if not src or not colors then return end
        for j=0,3 do
            local ink=Art.pixel(ts,src,0,j)
            local line=not colors[ink]
            for i=1,15 do
                if not line then break end
                line=Art.pixel(ts,src,i,j)==ink
            end
            if not line then return j>0 and j/16 or nil end
        end
    end
    local function trim(id)
        if mixed[id]==nil then
            mixed[id]=false
            for _,cut in ipairs(trims) do
                local sample=clear(id,cut)
                if sample then mixed[id]={sample,cut};break end
            end
            if not mixed[id] and counts[id]==1 and Art.tile(ts,id) then mixed[id]=matEdge(id,1) or matEdge(id,2) or false end
        end
        return mixed[id]
    end
    -- At a corner the bottom half may be divided between the upright
    -- and the map surround. Its entire upper half is still a floor.
    local function continue(c)
        if full[c.mid]~=nil then return full[c.mid] or nil end
        local src=Art.tile(ts,c.mid)
        local e=c.extent
        local stop=e.b
        if e.n==192 and not e.rect and e.t==0 and
                (Art.pixel(ts,src,0,15)<=0 or Art.pixel(ts,src,15,15)<=0) then stop=8 end
        local function same(t)
            for j=e.t,stop-1 do for i=e.l,e.r-1 do
                local col=Art.pixel(ts,src,i,j)
                if col>0 and col~=Art.pixel(ts,t,i,j) then return false end
            end end
            return true
        end
        local best,n=nil,0
        for id,count in pairs(counts) do
            if (count>n or count==n and id<best) and Art.extent(ts,id).n==256 and same(Art.tile(ts,id)) then
                best,n=id,count
            end
        end
        full[c.mid]=plain[best] or false
        return plain[best]
    end
    local function occluder(i,j)
        local q=g:at(i,j)
        return q and not q.void and q.extent and q.extent.n>0 and
            (q.coll==7 or q.coll>=0x82 and q.coll<255 or q.seat or q.stamp or paint[g.key(i,j)])
    end
    -- A fitted run can move the backing a row away from the foot of a
    -- pillar or planter. Move the trim with it only where the artwork
    -- joins across the seam in several places and in more than one ink.
    local function joins(wall,id)
        local a,b=Art.tile(ts,wall.mid),Art.tile(ts,id)
        if not a or not b then return false end
        local first,detail,n=nil,false,0
        for i=0,15 do
            local ink=Art.pixel(ts,a,i,15)
            if ink>0 and ink==Art.pixel(ts,b,i,0) then
                if not first then first=ink elseif first~=ink then detail=true end
                n=n+1
            end
        end
        return detail and n>=4
    end
    local function backing(id)
        local match=trim(id)
        if match then
            if match[2][1]==.5 and match[2][2]==.5 then return match[1] end
            return
        end
        -- An unshaded floor has no palette shift. Require the bottom
        -- eight rows to match a repeated room material pixel for pixel.
        local src=Art.tile(ts,id)
        local function same(ref)
            for j=8,15 do for i=0,15 do
                if Art.pixel(ts,src,i,j)~=Art.pixel(ts,ref,i,j) then return false end
            end end
            return true
        end
        for _,other in ipairs(refs) do
            if same(Art.tile(ts,other)) then return plain[other] end
        end
    end
    -- A fitted fixture can expose the lower wall row as floor. Where a
    -- shadowed border continues into the room, carry its clean material
    -- beneath the fixture instead of extending the room's central rug.
    local function margin(x,z,wall)
        local c,nextRow=g:at(x,z),g:at(x,z+1)
        local base=paint[g.key(x,z)]
        if not c or not nextRow or c.threshold or c.wallCut or c.beh~=0 or nextRow.coll~=0
                or base==false or base and base[3] or c.coll~=0 and not base then return end
        local id=base and g:mid(base[1],base[2]) or c.mid
        local clean=clear(id)
        if not clean and wall and not base and not wall.artCrop and not wall.wallCut
                and c.extent.n==256 and wall.extent.n==256 and not g.panel[g.key(x,z-1)]
                and not ground(ts,id) and joins(wall,id) then
            local sample=backing(id)
            if sample then
                wall.floorTrim,wall.floorTrimZ=trims[3],z
                paint[g.key(x,z)]=sample
                return plain.base
            end
        end
        if not clean then return end
        if plain[nextRow.mid]==clean then return clean end
        -- At a corner the shade continues down one side. The clean
        -- reference must still be present immediately beside that turn.
        if nextRow.mid==id and (plain[g:mid(x-1,z+1)]==clean or plain[g:mid(x+1,z+1)]==clean) then return clean end
    end
    -- Footprints and scuffs can cross a painted shadow band. When the
    -- rest of the stamp is a repeated floor in full shade that recovers,
    -- relight those texels in the patch copy and keep the marks. Marks
    -- use the shaded floor's own inks, so furniture art stays painted,
    -- and they must not follow the shade ramp, so a partial shadow stays.
    local relightRefs,relightCache,lipCache
    local function getRelightRefs()
        if relightRefs then return relightRefs end
        relightRefs={}
        for _,id in ipairs(refs) do
            local clean=clear(id)
            local shaded=clean and Art.tile(ts,id)
            local colors=shaded and ground(ts,id)
            local donor=colors and Art.tile(ts,g:mid(clean[1],clean[2]))
            if donor and donor~=shaded then
                local shade,covered={},0
                for j=0,15 do for i=0,15 do
                    local a,b=Art.pixel(ts,donor,i,j),Art.pixel(ts,shaded,i,j)
                    if a~=b then shade[a],covered=b,covered+1 end
                end end
                if covered>=240 then
                    relightRefs[#relightRefs+1]={id=id,shaded=shaded,donor=donor,colors=colors,shade=shade}
                end
            end
        end
        return relightRefs
    end
    local function relight(x,z,c)
        if c.extent.n~=256 then return end
        local src=Art.tile(ts,c.mid)
        if not src then return end
        relightCache=relightCache or {}
        local hit=relightCache[c.mid]
        if hit==false then return end
        if hit then
            local shaded,donor=hit.shaded,hit.donor
            local px,pz=(x-g.x0)*16,(z-g.z0)*16
            for j=0,15 do for i=0,15 do
                local ink,bright=Art.pixel(ts,src,i,j),Art.pixel(ts,donor,i,j)
                if ink==Art.pixel(ts,shaded,i,j) and ink~=bright then Art.extend(g,px+i,pz+j,bright) end
            end end
            return true
        end
        for _,ref in ipairs(getRelightRefs()) do
            if ref.id~=c.mid then
                local shaded,colors,shade=ref.shaded,ref.colors,ref.shade
                local marks,ramped=0,0
                for j=0,15 do
                    for i=0,15 do
                        local u,v=Art.pixel(ts,shaded,i,j),Art.pixel(ts,src,i,j)
                        if u~=v then
                            marks=marks+(colors[v] and 1 or 257)
                            if marks>96 then break end
                            if shade[u]==v or shade[v]==u then ramped=ramped+1 end
                        end
                    end
                    if marks>96 then break end
                end
                if marks>0 and marks<=96 and ramped*4<=marks then
                    relightCache[c.mid]=ref
                    local donor=ref.donor
                    local px,pz=(x-g.x0)*16,(z-g.z0)*16
                    for j=0,15 do for i=0,15 do
                        local ink,bright=Art.pixel(ts,src,i,j),Art.pixel(ts,donor,i,j)
                        if ink==Art.pixel(ts,shaded,i,j) and ink~=bright then Art.extend(g,px+i,pz+j,bright) end
                    end end
                    return true
                end
            end
        end
        relightCache[c.mid]=false
    end
    lipCache={}
    return function(x,z,c,base,inner,left)
        if base==nil and c.extent.n<256 and inner then base=continue(c) end
        if base==false or c.beh~=0 or c.threshold or base and base[3] then return base end
        local perimeter=left and c.extent.n==256
        if base or perimeter or occluder(x-1,z) or occluder(x,z-1) or occluder(x-1,z-1) then
            local id=base and g:mid(base[1],base[2]) or c.mid
            local sample=clear(id,not base and c.wallCut)
            if not sample and not base and not c.wallCut and c.extent.n==256 then
                -- Keep the painted outline and relight the floor below it,
                -- but only where the same shaded strip continues past the
                -- step. A shadow along the foot of a wall stays painted.
                local cached=lipCache[id]
                if cached==nil then
                    local rows=lip(id)
                    local s=rows and clear(id,{rows,rows})
                    cached=s and {rows=rows,sample=s} or false
                    lipCache[id]=cached
                end
                local below=cached and g:at(x,z+1)
                if cached and below and clear(below.mid)==cached.sample then
                    sample=cached.sample
                    c.wallCut,c.wallDonor={cached.rows,cached.rows},{x,z}
                end
            end
            if not sample and not base and not c.wallCut and c.extent.n==256 and occluder(x,z-1) then
                local counter=g:at(x,z+1)
                if ramp and plain.base==plain[main] and counter and counter.coll==0x90 then
                    c.wallCut=beforeLip(ts,material,Art.tile(ts,id),ramp)
                    if c.wallCut then return end
                end
                local match=trim(id)
                if match then c.floorTrim=match[2];return match[1] end
            end
            if sample then return sample end
            if not base and not c.wallCut and not c.floorTrim and relight(x,z,c) then return end
        elseif ramp and not c.wallCut and occluder(x,z-2) and clear(g:mid(x,z-1))==plain[main] then
            -- A deep wall band can end one row beyond its solid shade.
            if clear(c.mid)==plain[main] then return plain[main] end
        end
        return base
    end,masked,margin,clear
end
return F
