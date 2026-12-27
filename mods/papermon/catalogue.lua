-- FireRed metatiles, in map coordinates. This module
-- needs no host, filesystem or graphics API.
local _,module=...
local C={}
local cutout=module("cutouts")
local Models=module("models")
local Flora=module("fieldflora")
local ReefArt=module("reefart")
local venueKind=module("venuekind")
-- Interaction behaviours describe the cell the player faces. They are
-- useful hints but never authorize a model or the removal of artwork.
C.behaviors={
    [0x80]="Counter", [0x81]="Bookshelf", [0x82]="Mart shelf", [0x83]="PC",
    [0x84]="Signpost", [0x85]="Region map", [0x86]="Television", [0x87]="Pokémon Center sign",
    [0x88]="Mart sign", [0x89]="Cabinet", [0x8a]="Kitchen", [0x8b]="Dresser",
    [0x8c]="Snacks", [0x8d]="Wireless monitor", [0x8e]="Battle records", [0x8f]="Questionnaire",
    [0x90]="Food", [0x93]="Blueprints", [0x94]="Painting", [0x95]="Power plant machine",
    [0x96]="Telephone", [0x97]="Computer", [0x98]="Advertising poster", [0x99]="Food",
    [0x9a]="Trash bin", [0x9b]="Cup", [0x9c]="Window", [0x9d]="Window",
    [0x9e]="Blinking lights", [0x9f]="Tools", [0xa0]="Machine", [0xa1]="Video game"
}

-- Index by the anchor, which may sit below the painted top of an object.
-- Each row contains exact IDs, alternatives {id, ...}, or false for a
-- variable cell. The full rectangle must be present in the same pair.
local rules,custom={},{}
local function pattern(pair,key,label,rows,options)
    local opt=options or {}
    local ax,az=opt.ax or 0,opt.az or 0
    local mid=rows[az+1][ax+1]
    assert(key:match("^[a-z][a-z0-9_]*$"),"Invalid catalogue entry "..key)
    for _,row in ipairs(rows) do assert(#row==#rows[1],"Uneven pattern "..key) end
    local index=opt.owner and rules or custom
    local bank=index[pair] or {}
    index[pair]=bank
    local rule={key=key,label=label,rows=rows,ax=ax,az=az,owner=opt.owner,beh=opt.beh,measure=opt.measure,wallpaper=opt.wallpaper,
        shareTop=opt.shareTop,whole=opt.whole,
        art=opt.art,over=opt.over,underlay=opt.underlay or (opt.contents and {}),contents=opt.contents,back=opt.back,finish=opt.finish}
    -- Animated anchors use the same alternatives as other cells. Index
    -- every frame without replacing the live ID used for texture reads.
    local anchors=type(mid)=="table" and mid or {mid}
    assert(#anchors>0,"Missing anchor "..key)
    for _,id in ipairs(anchors) do
        assert(type(id)=="number","Invalid anchor "..key)
        local list=bank[id] or {}
        bank[id]=list
        list[#list+1]=rule
    end
end

-- General outdoor tiles share the same primary fence shapes across
-- secondary tilesets. Indoor IDs can describe unrelated furniture.
for id,shape in pairs(module("fenceshapes")) do
    local wood=shape[3]
    pattern("outdoor",wood and "wooden_fence" or "white_picket_fence",
        wood and "Wooden fence" or "White picket fence",{{id}},{owner="fences.lua"})
end
local signNames={
    [2]={"metal_sign","Metal sign"},[3]={"wooden_sign","Wooden sign"},
    [0x168]={"town_sign","Town sign"},[0x169]={"mailbox","Mailbox"}
}
for pair,bank in pairs(module("streetsigns")) do
    for mid,reference in pairs(bank) do
        local name=signNames[reference]
        if reference<0x168 then
            pattern(pair,name[1],name[2],{{mid}},{owner="streets.lua"})
        else
            pattern(pair,name[1],name[2],{{false},{mid}},{az=1,owner="streets.lua"})
        end
    end
end
-- The landing and the eight stepped silhouettes form one three-row stamp.
local stairMask={{15,37,2,14},{15,37,16,48},{37,39,16,48}}
for i=0,7 do stairMask[#stairMask+1]={i*2,math.min(15,i*2+2),44-i*4,48} end
for _,mid in ipairs({0x1d,0xf2}) do
    pattern("player_house","house_stairs","House stairs",{
        {false,mid-7,mid-6},{mid,mid+1,mid+2},{mid+8,mid+9,mid+10}
    },{az=1,beh=0x6c,owner="stairs.lua",art={0,1,48,39,stairMask}})
end
-- Descending flights face west. The upper return occupies the lower
-- wallpaper tile, while the landing carpet is wholly on the floor.
for _,row in ipairs({{0x15,0x28,5,6,7,13,14,15},{0xea,0xc0,0xda,0xdb,0xdc,0xe2,0xe3,0xfa}}) do
    local a,b,c,d,e,f,h,i=unpack(row)
    pattern("player_house","stairs_down","Descending stairs",{{a,b,false},{c,d,e},{f,h,i}},
        {ax=2,az=1,beh=0x6f,owner="stairs.lua",art={0,9,46,37,{{0,7,0,5},{7,34,0,32},{8,30,34,46},
            {34,37,2,6},{34,37,10,14},{34,37,18,22},{34,37,26,30}}}})
end
-- The rear rail starts six pixels above the landing stamp. Trace both
-- diagonal caps and the inset between the two projecting posts.
local gateMask={{28,41,3,35},{41,42,2,35}}
for i=0,15 do gateMask[#gateMask+1]={i,i+1,32-2*i,35} end
pattern("house","gate_stairs","Gate stairs",{
    {false,false,0x2a7},{0x2ad,0x2ae,0x2af},{0x2b5,0x2b6,0x2b7},{0x2bd,0x2be,0x2bf}
},{az=2,beh=0x6c,owner="stairs.lua",art={13,10,35,52,gateMask}})
pattern("house","gate_well","Gate stairwell",{
    {0x2aa,0x2ab,0x2ac},{0x2b2,0x2b3,0x2b4},{0x2ba,0x2bb,0x2bc}
},{ax=2,az=1,beh=0x6f,owner="stairs.lua",art={0,8,34,40,{{0,1,1,33},{10,31,0,33}}}})
-- The exposed steps have a stepped outline. A second rail projects
-- above the steps on the two-sided version, into the preceding row.
local function flight(pair,right,rows,top)
    local mask={}
    local count=top and 15 or 7
    for i=0,count-1 do
        local y=top and i or 2*i
        local width=top and 3+2*i or 4+4*i
        mask[#mask+1]={y,y+(top and 1 or 2),right and 32-width or 0,right and 32 or width}
    end
    local start=top or 1
    local facing=right and "east" or "west"
    pattern("building__rom_"..pair,"panel_stairs_"..facing,"Panelled stairs facing "..facing,rows,
        {owner="stairs.lua",az=#rows-2,art={0,start,32,#rows*16-start-3,mask}})
end
flight("082d4f8c",true, {{0x2ae,0x2af},{0x2b6,0x2b7},{0x2be,0x2bf}})
flight("082d4f8c",false,{{0x300,0x301},{0x308,0x309},{0x310,0x311}})
flight("082d4ecc",true, {{0x350,0x351},{0x358,0x359},{0x360,0x361}})
flight("082d4ecc",false,{{0x26a,0x26b},{0x272,0x273},{0x27a,0x27b}})
flight("082d4ecc",true, {{false,0x2c5},{0x2cc,0x2cd},{0x2d4,0x2d5},{0x2dc,0x2dd}},10)
flight("082d4ecc",true, {{false,0x279},{0x251,0x268},{0x259,0x270},{0x261,0x278}},10)
flight("082d4ecc",false,{{0x26c,false},{0x252,0x253},{0x25a,0x25b},{0x262,0x263}},10)
flight("082d5094",true, {{false,0x2d7},{0x2e1,0x2e2},{0x2e4,0x2e5},{0x2e6,0x2e7}},10)
flight("082d5094",false,{{0x308,false},{0x300,0x301},{0x303,0x304},{0x306,0x307}},10)
flight("082d4efc",true, {{false,{0x2ce,0x2bf}},{0x29d,0x29f},{0x296,0x2a4},{0x29e,0x2ac}},9)
flight("082d4efc",false,{{{0x2b3,0x2d6,0x2da},false},{0x2bb,0x2bc},{0x2c3,0x2c4},{0x2d5,0x2cc}},9)
module("furniture")(pattern)
module("shopobjects")(pattern)
module("roofpatterns")(pattern)
rules.building__department_store=rules.building__rom_082d4e6c

-- Newer hosts name these secondary tilesets. Cached layouts use the
-- original pointer names. Keep the live pair untouched for sheet access.
rules.building__sea_cottage=rules.building__rom_082d4eb4
rules.building__condominiums=rules.building__rom_082d4f8c

-- The trunk row can double as the crown of the next pine. Keep the
-- anchor on the base, matching canopy.lua, and restore an isolated pine
-- from the same material tiles used by Grid:swatch.
local pine={{0,0,14},{1,0,15},{0,1,30},{1,1,31},{0,2,38},{1,2,39}}
local covered={key="pine_tree",label="Pine tree",owner="canopy.lua",underlay=pine}
for base in pairs(Flora.roots) do
    pattern("outdoor","pine_tree","Pine tree",{
        {{14,20,22},{15,21,23}},{{28,30},{29,31}},{base,{21,23,37,39}}
    },{az=2,owner="canopy.lua",underlay=pine,shareTop=true})
end
pattern("outdoor","red_flowers","Red flowers",{{4}},{owner="groundcover.lua"})
-- Both abutments and the complete two-sided road section must match.
local span={{},{},{},{},{},{}}
for i=1,14 do
    span[1][i]=i==1 and 0x36d or i==14 and 0x36f or 0x36e
    span[2][i],span[3][i],span[4][i],span[5][i],span[6][i]=0x133,0xd4,0xdc,0xdc,0x366
end
pattern("outdoor","drawbridge","Ocean drawbridge",span,{owner="drawbridge.lua",whole=true,art={0,0,224,96}})
local shrub={key="shrub",label="Bush",owner="groundcover.lua",underlay={{0,0,5}}}
-- Add custom patterns here. A label alone is safe, even without
-- a matching generator. Use a new key for a new object family.

local function accepts(spec,id)
    if spec==false or spec==id then return true end
    if type(spec)=="table" then
        for _,value in ipairs(spec) do if value==id then return true end end
    end
    return false
end

local function claim(g,x,z,c,rule,left,top,w,h,source)
    local underlay=rule.underlay
    if type(underlay)=="function" then underlay=underlay(g,left,top,w,h) end
    local obj={x=x,z=z,left=left,top=top,w=w,h=h,pair=c.pair,mid=c.mid,beh=c.beh or 0,wallpaper=rule.wallpaper,
        key=rule.key,label=rule.label,owner=rule.owner,source=source,underlay=underlay,back=rule.back,finish=rule.finish}
    -- Only a complete flight can change frames without changing its footprint.
    if obj.key=="escalator_up" or obj.key=="escalator_down" then obj.escalator=rule.rows end
    if source=="pattern" then
        Models.bind(obj)
        obj.art=cutout(obj,g,rule.art)
    end
    g.catalogue[#g.catalogue+1]=obj
    local props=rule.contents and {}
    for j=top,top+h-1 do
        for i=left,left+w-1 do
            local part=g:at(i,j)
            if rule.underlay then part.underlay=part.underlay or obj else part.object=obj end
            -- Only a complete support can introduce a one-cell prop. The
            -- support keeps its full footprint and draws the prop in place.
            local item=rule.contents and rule.contents[part.mid]
            if item then props[#props+1]={i,j,part,item} end
        end
    end
    -- Claimed from inside the loops above, a prop now and then took the
    -- next cell too. LuaJIT 2.1 can compile that recursion wrongly.
    if props then
        for _,p in ipairs(props) do claim(g,p[1],p[2],p[3],p[4],p[1],p[2],1,1,"pattern") end
    end
    return obj
end

local function fit(g,x,z,c,rule)
    if rule.beh and rule.beh~=c.beh then return end
    local rows=rule.rows
    local left,top=x-rule.ax,z-rule.az
    local w,h=#rows[1],#rows
    if rule.measure then
        w,h=rule.measure(g,x,z,c.mid)
        if not w then return end
    end
    if left<g.x0 or top<g.z0 or left+w-1>g.x1 or top+h-1>g.z1 then return end
    for j=1,h do
        for i=1,w do
            local part=g:at(left+i-1,top+j-1)
            if not part or part.void or part.pair~=c.pair then return end
            local shared=j==1 and rule.shareTop and part.underlay and part.underlay.key==rule.key
            if rule.over and (not c.underlay or part.underlay~=c.underlay or c.underlay.key~=rule.over) then return end
            if (part.underlay and not shared and not rule.over) or (part.object and (rule.contents or not rule.underlay)) then return end
            if rule.contents and rule.contents[part.mid] and i==rule.ax+1 and j==rule.az+1 then return end
            local id=rule.key=="pine_tree" and Flora.pineId(g,c.pair,part.mid) or part.mid
            if rows[j] and i<=#rows[j] and not accepts(rows[j][i],id) then return end
        end
    end
    return claim(g,x,z,c,rule,left,top,w,h,"pattern")
end

-- Find the spans of a layout that are too long to leave out when only one
-- end is near. The patch grows to hold them, so read the layout itself.
local spans=setmetatable({},{__mode="k"})
function C.spans(l)
    local revision=l._revision or 0
    local known=spans[l]
    if known and known.revision==revision then return known end
    known={revision=revision}
    spans[l]=known
    local anchors={}
    for id,list in pairs(rules.outdoor) do
        for _,rule in ipairs(list) do if rule.whole then anchors[id]=rule end end
    end
    for z=0,l.height-1 do for x=0,l.width-1 do
        local rule=anchors[l:midAt(x,z)]
        local rows=rule and rule.rows
        local left,top=x-(rule and rule.ax or 0),z-(rule and rule.az or 0)
        local complete=rows and left>=0 and top>=0 and left+#rows[1]<=l.width and top+#rows<=l.height
        for j=1,complete and #rows or 0 do
            for i=1,#rows[j] do
                complete=complete and accepts(rows[j][i],l:midAt(left+i-1,top+j-1))
            end
        end
        if complete then known[#known+1]={x=left,z=top,w=#rows[1],h=#rows} end
    end end
    return known
end
local function match(g,x,z,c,bank)
    local list=bank and bank[c.mid]
    if list then
        for _,rule in ipairs(list) do
            if fit(g,x,z,c,rule) then return true end
        end
    end
end

local function building(pair)
    return pair=="house" or pair=="player_house" or pair=="oak_lab" or pair=="network"
        or pair=="pewter_gym" or pair=="building" or pair:sub(1,10)=="building__"
end

local plantPart=module("foliage")
local pot={key="plant_pot",label="Plant pot",owner="decor.lua"}
local fern={key="fern",label="Fern",owner="decor.lua"}
local function foliage(g,cache,x,z,c)
    local bank=cache[c.pair]
    if not bank then bank={};cache[c.pair]=bank end
    local part=bank[c.mid]
    if part==nil then
        part=plantPart(g,c.pair,c.mid) or false
        bank[c.mid]=part
    end
    c.plantPart=part
    if part~="pot" or z==g.z0 then return end
    local head=g:at(x,z-1)
    if not head or head.void or head.object or head.underlay or head.pair~=c.pair then return end
    if head.plantPart=="crown" or head.plantPart=="frond" then
        local rule=head.plantPart=="frond" and fern or pot
        claim(g,x,z,c,rule,x,z-1,1,2,"pattern")
    end
end

-- A fresh grid gets one index. Walk all anchors before assigning behaviour hints
-- so a multi-row object can claim a hint above or beside its anchor.
function C.scan(g,fresh)
    g.catalogue={}
    local cache,hints,shrubs={},{},{}
    local checkpoint=g.checkpoint
    -- A newly sampled outdoor grid contains no object assignments,
    -- even when some layout samples came from the previous patch.
    if not fresh or not g.outdoor then
        for z=g.z0,g.z1 do
            if checkpoint then checkpoint(g) end
            for x=g.x0,g.x1 do
                if checkpoint and (x-g.x0)%16==0 then checkpoint(g) end
                local c=g:at(x,z)
                if c then
                    c.object,c.plantPart,c.underlay=nil,nil,nil
                    if g.pixel and not c.void and not g.outdoor and not g.cave and not venueKind[c.pair] then
                        foliage(g,cache,x,z,c)
                    end
                end
            end
        end
    end
    for z=g.z0,g.z1 do
        if checkpoint then checkpoint(g) end
        for x=g.x0,g.x1 do
            if checkpoint and (x-g.x0)%8==0 then checkpoint(g) end
            local c=g:at(x,z)
            if c and not c.void and not c.object then
                match(g,x,z,c,rules[c.pair])
                local reef=x<g.x1 and z<g.z1 and c.coll==7 and not c.object and not c.underlay and ReefArt.match(g,x,z,c)
                if reef then
                    claim(g,x,z,c,reef,x,z,2,2,"pattern")
                elseif not c.object and c.mid<0x280 and building(c.pair) then
                    match(g,x,z,c,rules.building)
                elseif g.outdoor and not g.marine and not c.object and not c.underlay then
                    if x<g.x1 and Flora.coveredPine(g,x,z,c) and not g:at(x+1,z).underlay then
                        -- Only the middle panels belong exclusively to this tree.
                        claim(g,x,z,c,covered,x,z,2,1,"pattern")
                    elseif not match(g,x,z,c,rules.outdoor) and (c.mid==5 or c.mid>=0x280 and c.coll==7) then
                        local bank=shrubs[c.pair] or {}
                        shrubs[c.pair]=bank
                        if bank[c.mid]==nil then bank[c.mid]=Flora.shrub(g,c) end
                        if bank[c.mid] then claim(g,x,z,c,shrub,x,z,1,1,"pattern") end
                    end
                end
            end
        end
    end
    for z=g.z0,g.z1 do
        if checkpoint then checkpoint(g) end
        for x=g.x0,g.x1 do
            if checkpoint and (x-g.x0)%16==0 then checkpoint(g) end
            local c=g:at(x,z)
            -- A label-only pattern must never displace a model,
            -- even when its top-left cell precedes the model's anchor.
            if c and not c.void and not c.object and not match(g,x,z,c,custom[c.pair]) and C.behaviors[c.beh] then
                hints[#hints+1]={x,z,c}
            end
        end
    end
    for i,hint in ipairs(hints) do
        if checkpoint and i%64==0 then checkpoint(g) end
        local x,z,c=unpack(hint)
        if not c.object and not c.underlay then
            local rule={key=string.format("mb_%02x",c.beh),label=C.behaviors[c.beh]}
            claim(g,x,z,c,rule,x,z,1,1,"behavior")
        end
    end
    return g.catalogue
end

function C.anchor(g,x,z)
    local c=g:at(x,z)
    local obj=c and (c.object or c.underlay)
    if obj and obj.x==x and obj.z==z then return obj end
end
return C
