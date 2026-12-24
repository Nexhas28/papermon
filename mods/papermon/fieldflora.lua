-- Outdoor metatiles shared by the renderer and the catalogue. Secondary
-- IDs are local to one pair, even when they contain a standard pine.
local _,module=...
local Art
local function art()
    if Art==nil then Art=module and module("art") or false end
    return Art
end
local F={}
F.roots={[20]=true,[22]=true,[36]=true,[38]=true}
function F.isPine(id)
    return id==14 or id==15 or id>=18 and id<=23 or id>=26 and id<=31 or id>=34 and id<=39
        or id==0xfa or id==0xfb or id==0xb4 or id==0xb5 or id==0xb6
end
function F.inForest(pair,id)
    return id>=0x280 and (pair:find("4dc4",1,true) or pair:find("5004",1,true))
end
function F.grove(id)
    return id>=0x288 and id<=0x28a or id>=0x28e and id<=0x292
        or id==0x296 or id>=0x298 and id<=0x29b or id==0x29e or id>=0x2a0 and id<=0x2a5
end
function F.safari(pair,id)
    if id<0x2f5 or not pair:find("4b54",1,true) then return false end
    -- The same crown can start over a road, a rail, or an adjacent
    -- crown. Keep the shoreline variants (31b, 31c, 324) in the water pass.
    return id>=0x2f5 and id<=0x2f7 or id>=0x2fc and id<=0x2ff
        or id>=0x303 and id<=0x307 or id>=0x30b and id<=0x31a
        or id>=0x31d and id<=0x323 or id>=0x325 and id<=0x327
end

-- A secondary stamp can combine another surface with the native pine.
-- Compare painted crown pixels rather than the lawn around the silhouette.
-- Require colour variation and agreement in both axes to reject solid fills.
local references={14,15,28,29,30,31,20,21,22,23,36,37,38,39}
local function recognise(g,pair,id,A,ts,src)
    local best,score=id,0
    for _,ref in ipairs(references) do
        local refTile=A and ts and A.tile(ts,ref)
        local hits,count,first,contrast=0,0,nil,false
        local left,right,top,bottom=16,0,16,0
        for y=0,15,2 do for x=0,15,2 do
            if ref>=20 and ref<28 or ref>=36 or not g.foreground or g:foreground(pair,ref,x,y) then
                local ink=refTile and A.pixel(ts,refTile,x,y) or g:pixel(pair,ref,x,y)
                if ink and ink>0 then
                    count=count+1
                    local other=src and A.pixel(ts,src,x,y) or g:pixel(pair,id,x,y)
                    if ink==other then
                        hits=hits+1
                        first=first or ink
                        contrast=contrast or ink~=first
                        left,right=math.min(left,x),math.max(right,x)
                        top,bottom=math.min(top,y),math.max(bottom,y)
                    end
                end
            end
        end end
        if contrast and hits>=12 and hits>=count*.83 and right-left>=6 and bottom-top>=6 and hits>score then
            best,score=ref,hits
        end
    end
    return best
end
function F.pineId(g,pair,id)
    if id<0x280 or not g.pixel then return id end
    local ts=g.sources and g.sources[pair]
    local A=ts and art() or nil
    local src=A and A.tile(ts,id)
    if src and src.pineId then return src.pineId end
    g.pineParts=g.pineParts or {}
    local bank=g.pineParts[pair] or {}
    g.pineParts[pair]=bank
    if not bank[id] then
        local found=recognise(g,pair,id,A,ts,src)
        bank[id]=found
        if src then src.pineId=found end
    end
    return bank[id]
end

-- A roof can also replace the lower half of one middle panel. Require
-- the opposite panel intact and a full strip of matching, varied pixels.
local function upperPanel(g,c,first)
    if not g.pixel then return false end
    local ts=g.sources and g.sources[c.pair]
    local A=ts and art() or nil
    local src=A and A.tile(ts,c.mid)
    for ref=first,first+2,2 do
        local refTile=A and ts and A.tile(ts,ref)
        local ink,contrast,match=nil,false,true
        for y=0,7 do
            for x=0,15 do
                local v=refTile and A.pixel(ts,refTile,x,y) or g:pixel(c.pair,ref,x,y)
                local other=src and A.pixel(ts,src,x,y) or g:pixel(c.pair,c.mid,x,y)
                if not v or v<0 or v~=other then match=false;break end
                ink=ink or v
                contrast=contrast or ink~=v
            end
            if not match then break end
        end
        if match and contrast then return true end
    end
    return false
end

-- The two blocked middle panels survive when foreground art covers the
-- trunk. Roof tiles themselves can be walkable. Composite roots (including
-- forest arches) already have an owner.
function F.coveredPine(g,x,z,c)
    if c.mid~=28 and c.mid~=30 and c.mid<0x280 or c.void or c.passage or c.coll~=7 then return false end
    local right=g:at(x+1,z)
    if not right or right.void or right.coll~=7 or right.pair~=c.pair or right.passage then return false end
    if c.mid>=0x280 then
        if right.mid~=29 and right.mid~=31 or not upperPanel(g,c,28) then return false end
    elseif right.mid~=29 and right.mid~=31 and (right.mid<0x280 or not upperPanel(g,right,29)) then return false end
    local a,b=g:at(x,z+1),g:at(x+1,z+1)
    return a and b and not a.void and not b.void and a.pair==c.pair and b.pair==c.pair
        and not a.passage and not F.isPine(F.pineId(g,c.pair,a.mid))
end

function F.tallGrass(c)
    return c.beh==2
end
function F.terrain(g,c)
    local pair,id=c.pair,c.mid
    if F.isPine(id) then return "Pine tree section" end
    if F.inForest(pair,id) and F.grove(id) then return "Forest tree section" end
    if F.safari(pair,id) then return "Safari tree section" end
    if F.tallGrass(c) then return "Tall grass" end
    if F.isPine(F.pineId(g,pair,id)) then return "Pine tree section" end
end

-- Ignore the ground and shoreline around the crown. Secondary sets can
-- redraw the whole bush, so compare against the local crown as well.
local function crown(g,c,ref,A,ts,src)
    local refTile=A and ts and A.tile(ts,ref)
    local first,contrast
    for y=3,10,2 do for x=4,11,2 do
        local colour=refTile and A.pixel(ts,refTile,x,y) or g:pixel(c.pair,ref,x,y)
        local other=src and A.pixel(ts,src,x,y) or g:pixel(c.pair,c.mid,x,y)
        if not colour or colour<=0 or colour~=other then return false end
        first=first or colour
        if colour~=first then contrast=true end
    end end
    return contrast or false
end
function F.shrub(g,c)
    if c.mid==5 then return true end
    if c.mid<0x280 or c.coll~=7 then return false end
    local localBush=c.pair:find("4b54",1,true) and 0x2f4
    if c.mid==localBush then return true end
    if not g.pixel then return false end
    local ts=g.sources and g.sources[c.pair]
    local A=ts and art() or nil
    local src=A and A.tile(ts,c.mid)
    if src and src.isShrub~=nil then return src.isShrub end
    local found=(crown(g,c,5,A,ts,src) or localBush and crown(g,c,localBush,A,ts,src)) or false
    if src then src.isShrub=found end
    return found
end
return F
