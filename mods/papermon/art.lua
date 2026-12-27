-- The composite artwork is also a source of structural information.
-- Read it on the CPU only once per distinct metatile, never from a GPU canvas.
local Tiles=require("src.core.game3.tileset_native")
local Art={}
local samples=setmetatable({},{__mode="k"})
local function packed(r,g,b,a)
    if a<.5 then return nil end
    return math.floor(r*255+.5)*65536+math.floor(g*255+.5)*256+math.floor(b*255+.5)
end

-- Geometry must see the same artwork at every phase of a wave,
-- flower or palette animation. The host pastes frame pixels into
-- imageData, but keeps its original indexed layers in the import.
-- Read texels lazily from those layers. The rendering batches still
-- use the live images, so the water and colours continue to animate.
local function indexLayer(blob,n)
    if type(blob)~="string" or not n or n<1 or n>4096 or #blob<12+258*n then return end
    if blob:byte(7)+256*blob:byte(8)~=n then return end
    return blob
end
local function nativeArt(ts)
    local n=ts.midCount
    local under=indexLayer(ts.idxBlob,n)
    if not under or not ts.bgr then return end
    local over=indexLayer(ts.overBlob,n)
    if ts.overImageData and not over then return end
    local pack=require("src.import.gba.native_pack")
    local rgb=pack.palsToRgb8(ts.bgr)
    local palette={}
    for i=0,255 do
        local c=rgb[math.floor(i/16)][i%16]
        palette[i]=c[1]*65536+c[2]*256+c[3]
    end
    return {start=13+2*n,under=under,over=over,palette=palette}
end

function Art.tile(ts,id)
    if not ts or not ts.imageData then return end
    local slot=Tiles.slotFor(ts,id)
    if not slot then return end
    local bank=samples[ts]
    if not bank then bank={source=nativeArt(ts)}; samples[ts]=bank end
    local t=bank[id]
    if not t then
        t={x=slot%ts.cols*16,y=math.floor(slot/ts.cols)*16,source=bank.source}
        if t.source then t.start=t.source.start+slot*256 end
        bank[id]=t
    end
    return t
end

function Art.pixel(ts,t,x,y)
    if not t then return end
    local index=y*16+x
    if t[index] then return t[index] end
    local src=t.source
    if src and x>=0 and x<16 and y>=0 and y<16 then
        local i=t.start+index
        local b=src.over and src.over:byte(i)
        if not b or b==0 then b=src.under:byte(i) end
        local ink=src.palette[b]
        if ink then t[index]=ink;return ink end
    end
    local px,py=t.x+x,t.y+y
    local top=ts.overImageData
    local q=(top and packed(top:getPixel(px,py))) or packed(ts.imageData:getPixel(px,py)) or -1
    t[index]=q
    return q
end

-- A secondary stamp can change the ground behind a cliff or paint
-- an object over one half. Compare corresponding texels in the local
-- sheet. Choosing the closest intact pattern distinguishes a side
-- from a corner even when both share the same half of the artwork.
function Art.matchRock(ts,t,faces)
    local score,match=31,false
    for _,id in ipairs(faces) do
        local ref=Art.tile(ts,id)
        if ref then
            local same=0
            for j=1,15,2 do
                for i=0,15,2 do
                    local ink=Art.pixel(ts,t,i,j)
                    if ink>=0 and ink==Art.pixel(ts,ref,i,j) then same=same+1 end
                end
                if same+(15-j)*4<=score then break end
            end
            if same>score then score,match=same,id end
            if same==64 then break end
        end
    end
    return match
end

-- A sheet can repeat a stamp under another number, so that a script
-- or a second layout can swap it in. Return the id of the original.
function Art.twin(ts,t,ids)
    if not t then return end
    for _,id in ipairs(ids) do
        local ref=Art.tile(ts,id)
        local same=ref~=nil
        for j=0,15 do
            for i=0,15 do
                if same and Art.pixel(ts,t,i,j)~=Art.pixel(ts,ref,i,j) then same=false end
            end
            if not same then break end
        end
        if same then return id end
    end
end

-- Match the background of an overprinted tile to intact ground materials
-- using samples outside the object's silhouette. Works with alternate
-- palettes without hard-coding RGB values from a particular town.
local substrates={1,8,9,16,17,0xc3,0xc4,0xc5,0xc6,0xc7,0xcb,0xcc,0xcd,0xce,0xcf,
    0xd3,0xd4,0xd5,0xdb,0xdc,0xdd,0xe3,0xe4,0xe5,0x132,0x133,0x134,0x16b,0x165,0x1bd}
local probes={{0,0},{1,0},{5,0},{8,0},{11,0},{15,0},{0,1},{7,1},{8,1},{15,1},
    {0,3},{7,3},{8,3},{15,3},{0,11},{7,11},{8,11},{15,11},{0,15},{8,15}}
-- Planters cover the upper eight rows. Match the exposed half, including
-- both edges where a straight strip and its corner differ.
local planterProbes={}
for y=8,15 do
    for x=0,15 do planterProbes[#planterProbes+1]={x,y} end
end
function Art.substrate(ts,t,planter)
    if not t then return end
    local key=planter and "planterFloor" or "floor"
    if t[key] then return t[key] end
    local points=planter and planterProbes or probes
    local score,ground=planter and #points/2 or 8,1
    for _,mid in ipairs(substrates) do
        local base=Art.tile(ts,mid)
        if base then
            local sum=0
            for _,p in ipairs(points) do
                if Art.pixel(ts,t,p[1],p[2])==Art.pixel(ts,base,p[1],p[2]) then sum=sum+1 end
            end
            if sum>score then score,ground=sum,mid end
            if score==#points then break end
        end
    end
    t[key]=ground
    return ground
end

Art.lawn={[1]=true,[8]=true,[9]=true,[16]=true,[17]=true}
local outdoor={general=true,pallet_outdoor=true,viridian_outdoor=true,pewter_outdoor=true,sevii_outdoor=true}
function Art.lawnPair(pair)
    return outdoor[pair] or pair:sub(1,9)=="general__"
end
-- Paths are painted into the same cell as their lawn margins. Only
-- inspect ground tiles, never a sprite, wall, animated tile or sample.
local function set(ids)
    local result={}
    for _,id in ipairs(ids) do result[id]=true end
    return result
end
local paths=set({0xbd,0xbe,0xbf,0xc2,0xc5,0xc7,0xcd,0xce,0xcf,
    0xd0,0xd1,0xd2,0xd3,0xd4,0xd5,0xd8,0xda,0xdb,0xdd,0xe0,0xe1,0xe2,0xe3,0xe4,0xe5,
    0x132,0x133,0x134,0x1d5,0x1d6,0x1d7,0x1dd,0x1df,0x1e5,0x1e6,0x1e7})
-- Static map cells with a lawn margin. Secondary IDs are sheet-specific.
local margins={
    general__rom_082d4af4=set({0xdb,0xdd,0x162,0x163,0x164,0x16a,0x16c,0x172,0x174,0x178,0x17a,0x288,0x289,
        0x291,0x2a0}),
    general__rom_082d4b0c=set({0xdb,0xdd,0x162,0x163,0x164,0x172,0x174,0x284,0x2d0}),
    general__rom_082d4b24=set({0x8,0x10,0xdb,0xdd,0x1b8,0x1b9,0x1ba,0x1c0,0x1c2,0x326,0x327}),
    general__rom_082d4b3c=set({0xdb,0xdd,0x2a5,0x2a6,0x2a7,0x2a8,0x2ae,0x2c3,0x2c5,0x2c6,0x30e,0x30f,0x320,
        0x322,0x323,0x325,0x32b,0x32d,0x330,0x332,0x333,0x334,0x335,0x338,0x33a,0x33e,
        0x33f,0x346,0x347,0x348,0x34e}),
    general__rom_082d4b54=set({0xdb,0xdd,0x2d4,0x2d5,0x32e}),
    general__rom_082d4b84=set({0x281,0x282,0x283,0x289,0x28b,0x291,0x293,0x2e5,0x2e7}),
    general__rom_082d4b9c=set({0xdb,0xdd,0x178,0x17a,0x18d,0x2e1,0x2e8,0x2ea,0x316,0x317}),
    general__rom_082d4dc4=set({0xdb,0xdd,0x282,0x294,0x295,0x29c,0x29d,0x2a8,0x2a9,0x2aa}),
    general__rom_082d5004=set({0xdb,0xdd,0x282}),
    general__rom_082d5064=set({0xdd,0x2fb,0x2fc}),
    general__rom_082d507c=set({0xdb,0xdd,0x306,0x30e,0x30f,0x35f}),
    pallet_outdoor=set({0xdb,0xdd,0x288,0x28d,0x28e,0x28f,0x290,0x295,0x297,0x29d,0x29e,0x29f,0x2a6,
        0x2a7,0x2ae,0x2af,0x2b2,0x2b6,0x2b7,0x2be,0x2bf,0x2c6,0x2c7,0x2ce}),
    pewter_outdoor=set({0xdb,0xdd,0x1b8,0x1b9,0x1ba,0x1c0,0x1c2,0x1c8,0x1c9,0x1ca}),
    sevii_outdoor=set({0xdb,0xdd,0x2d1,0x397,0x39c}),
    viridian_outdoor=set({0xce,0xdb,0xdd,0x162,0x163,0x164,0x16a,0x16c,0x172,0x174,0x178,0x17a}),
}
local function lawnPixel(ts,t,x,y)
    local c=Art.pixel(ts,t,x,y)
    if c==0x73cea5 then return true end
    -- A light pixel can also be the pale lip of a path. Only absorb
    -- flecks in the interior of a patch of native grass.
    if c~=0x42b58c and c~=0x8cdebd then return false end
    for j=math.max(y-1,0),math.min(y+1,15) do
        for i=math.max(x-1,0),math.min(x+1,15) do
            local q=Art.pixel(ts,t,i,j)
            if q~=0x73cea5 and q~=0x42b58c and q~=0x8cdebd then return false end
        end
    end
    return true
end
function Art.lawnMask(g,c)
    local pair,id=c.pair,c.mid
    if not (paths[id] or margins[pair] and margins[pair][id]) then return end
    local ts=g.sources[pair]
    local t=Art.tile(ts,id)
    if not t then return end
    if not t.green then
        local green={}
        for y=0,15 do for x=0,15 do
            if lawnPixel(ts,t,x,y) then green[y*16+x]=true end
        end end
        t.green=green
    end
    if c.sillGreen then
        for i in pairs(t.green) do if type(i)=="number" then c.sillGreen[i]=true end end
        return c.sillGreen
    end
    return t.green
end

function Art.groundSample(g,x,z,id,pair)
    local u,v
    if id and id~=1 then u,v=g:sample(id,pair) end
    if not u then u,v=g:swatch(2+(x+g.originX+(z+g.originZ)*3)%4,0) end
    return u,v
end
function Art.ground(m,g,x,z,id,shade,pair)
    local u,v=Art.groundSample(g,x,z,id,pair)
    m:floor(x,z,1,1,0,u,v,shade)
end

-- Some signs and props occlude every ground pixel. Score continuations
-- along the four visible seams in this specific placement. A single tile
-- number can sit on grass in one location and cobbles or sand in another.
local surfaces={1,0xdc,0xd9,0xc3,0x1bc}
local additional={
    general__rom_082d4b9c={0x2f4,0x2ec,0x2e9},
    general__rom_082d4b3c={0x342},
}
local directions={{-1,0},{1,0},{0,-1},{0,1}}
function Art.underfoot(g,x,z,pair)
    local ts=g.sources[pair]
    local best,floor=2,1
    local function score(mid)
        local tile=Art.tile(ts,mid)
        if not tile then return end
        local n=0
        for _,q in ipairs(directions) do
            local dx,dz=q[1],q[2]
            local c=g:at(x+dx,z+dz)
            local src=c and g.sources[c.pair]
            local adj=c and Art.tile(src,c.mid)
            if adj then
                local votes=0
                for j=0,15 do
                    local i=dx==0 and j or dx>0 and 15 or 0
                    local k=dz==0 and j or dz>0 and 15 or 0
                    local col=Art.pixel(ts,tile,i,k)
                    if col>0 and col==Art.pixel(src,adj,i-15*dx,k-15*dz) then votes=votes+1 end
                end
                n=n+math.max(0,votes-3)
            end
        end
        if n>best then best,floor=n,mid end
    end
    for _,mid in ipairs(surfaces) do score(mid) end
    if additional[pair] then for _,mid in ipairs(additional[pair]) do score(mid) end end
    return floor
end

-- An exterior tile often includes scenery outside a silhouette. Extend
-- only the exposed edge pixels of the building into that space. A colour
-- on a window or an enclosed part of a mint roof is never flood-filled.
function Art.background(ts)
    local bank=samples[ts]
    if bank and bank.matte then return bank.matte end
    local colours={}
    for _,id in ipairs({1,8,0x10,0xc3}) do
        local tile=Art.tile(ts,id)
        if tile then
            for y=0,15 do for x=0,15 do
                colours[Art.pixel(ts,tile,x,y)]=true
            end end
        end
    end
    if samples[ts] then samples[ts].matte=colours end
    return colours
end

local function edgePixels(ts,t,side)
    local mask=Art.background(ts)
    local result={}
    for i=0,15 do
        local x,y,dx,dy
        if side==1 then x,y,dx,dy=0,i,1,0
        elseif side==2 then x,y,dx,dy=15,i,-1,0
        elseif side==3 then x,y,dx,dy=i,0,0,1
        else x,y,dx,dy=i,15,0,-1 end
        local n=0
        while n<16 and mask[Art.pixel(ts,t,x+n*dx,y+n*dy)] do n=n+1 end
        if n>0 and n<16 then
            local inner=math.min(15,n+1)
            local col=Art.pixel(ts,t,x+inner*dx,y+inner*dy)
            if mask[col] or col<0 then col=Art.pixel(ts,t,x+n*dx,y+n*dy) end
            if col>0 then
                for j=0,n-1 do
                    result[#result+1]={x+dx*j,y+dy*j,n-j,col}
                end
            end
        end
    end
    return result
end
-- Extend one source texel in the patch copy. All placements still
-- sample the original atlas, never a modified game texture.
function Art.extend(g,a,b,c)
    g.padding=g.padding or {}
    g.padding[#g.padding+1]={a+.5,b+.5,math.floor(c/65536)%256/255,math.floor(c/256)%256/255,c%256/255,1}
end
local function pad(g,x,z,side)
    local cell=g:at(x,z)
    local ts=cell and g.sources[cell.pair]
    local t=Art.tile(ts,cell and cell.mid)
    if not t then return end
    t.sides=t.sides or {}
    local points=t.sides[side] or edgePixels(ts,t,side)
    t.sides[side]=points
    if not points[1] then return end
    local offsetX,offsetY=(x-g.x0)*16,(z-g.z0)*16
    g.distances=g.distances or {}
    for _,p in ipairs(points) do
        local a,b=offsetX+p[1],offsetY+p[2]
        local key=b*16384+a
        if p[3]<(g.distances[key] or 17) then
            Art.extend(g,a,b,p[4])
            g.distances[key]=p[3]
        end
    end
end
-- A rounded stamp can carry grass past the flat toe onto the slope.
-- Extend rock from the nearest edge without changing the ground swatch.
function Art.rockCorner(g,x,z,mirror)
    pad(g,x,z,mirror and 2 or 1)
    pad(g,x,z,4)
end
-- Identify panes in the elevation by the combination of several shades
-- of glass. A single blue pixel on an awning or sign is not a light.
local glazing={
    [0x9cd6ff]=true,[0x73bdf7]=true,[0x63a5de]=true,[0x9ccef7]=true,
    [0x639cef]=true,[0x3a7bde]=true,[0x4a84c5]=true
}
local function glass(ts,tile)
    if not tile then return false end
    if tile.glass==nil then
        local n,first,layered=0
        for j=0,15,2 do
            for i=0,15,2 do
                local c=Art.pixel(ts,tile,i,j)
                if glazing[c] then
                    first=first or c
                    if c~=first then layered=true end
                    n=n+1
                end
            end
        end
        tile.glass=not not (n>=5 and layered)
    end
    return tile.glass
end
local function lightFacade(g,b)
    local front=b.z+b.d
    local roof=b.split or (b.roofRows or 2)*16
    for x=b.x,b.x+b.w-1 do
        local illuminated=false
        for z=front-1,math.max(b.z+math.floor(roof/16),front-3),-1 do
            local c=g:at(x,z)
            if c then
                local ts=g.sources[c.pair]
                if glass(ts,Art.tile(ts,c.mid)) then illuminated=true; break end
            end
        end
        if illuminated then
            g:glow(x+.5,front+.16,1.97,2.52,.38,.201,.068)
        elseif not b.blank and x==b.doorX then
            g:glow(x+.5,front+.08,1.73,2.2,.26,.136,.045)
        end
    end
end
-- Trace separate panes in the original facade. Diagonal white reflection
-- pixels belong to the same pane, but blank white signs never seed a pane.
-- Work across tile joins. Cache by tileset and the complete row pattern.
local glint={[0xcedeef]=true,[0xf7f7ff]=true,[0xffffff]=true}
local function highlights(ts,t)
    if t.glints then return t.glints end
    local points={}
    for y=0,15 do for x=0,15 do
        local c=Art.pixel(ts,t,x,y)
        if glazing[c] or glint[c] then points[#points+1]={x,y,glazing[c] and c or 0} end
    end end
    t.glints=points
    return points
end
local apertures=setmetatable({},{__mode="k"})
function Art.panes(g,b)
    if not b.split or b.annex and b.annex~="gateway" or b.ribbed or b.code==0x294 or b.code==0x2bc or b.code==0x2b3
        or b.code==0x30f or b.code==0x2cc then return end
    local pair=g:at(b.x,b.z).pair
    local ts=g.sources[pair]
    local first=math.floor(b.split/16)
    local key={b.w,b.d,b.split}
    for j=first,b.d-1 do for i=0,b.w-1 do
        local c=g:at(b.x+i,b.z+j)
        if not c or c.pair~=pair then return end
        key[#key+1]=c.mid
    end end
    local code=table.concat(key,"/")
    local bank=apertures[ts]
    if not bank then bank={}; apertures[ts]=bank end
    if bank[code] then return bank[code] end
    local width,height=b.w*16,b.d*16
    local stride=width+2
    local pixels,seeds={},{}
    for k=4,#key do
        local tile=Art.tile(ts,key[k])
        if tile then
            local x,z=(k-4)%b.w*16,(first+math.floor((k-4)/b.w))*16
            for _,p in ipairs(highlights(ts,tile)) do
                if z+p[2]>=b.split then
                    local n=(z+p[2])*stride+x+p[1]
                    pixels[n]=p[3]
                    if p[3]>0 then seeds[#seeds+1]=n end
                end
            end
        end
    end
    local result={}
    local function trace(start)
        local l,t,r,d=width,height,0,0
        local hue,mixed,count=nil,false,0
        local q={}
        local function visit(i)
            local c=pixels[i]
            if not c then return end
            pixels[i]=nil
            q[#q+1]=i
            if c>0 then
                hue=hue or c
                if hue~=c then mixed=true end
                count=count+1
            end
        end
        visit(start)
        local k=1
        while k<=#q do
            local n=q[k]
            local u,v=n%stride,math.floor(n/stride)
            l,t,r,d=math.min(l,u),math.min(t,v),math.max(r,u+1),math.max(d,v+1)
            visit(n-1);visit(n+1);visit(n-stride);visit(n+stride)
            k=k+1
        end
        local w,h=r-l,d-t
        if mixed and w>=6 and w<=32 and h>=4 and h<=math.min(w,16)
            and l>=3 and r<=width-3 and t>b.split and d<height-2
            and #q>=w*h*.89 and count>=w*h*.57 then result[#result+1]={l,t,w,h} end
    end
    for _,n in ipairs(seeds) do if pixels[n] then trace(n) end end
    bank[code]=result
    return result
end

-- The ground under an object is often absent from its entire footprint.
-- Recognise the dominant inks of bare grass, beach and trail. For a cliff
-- use the exposed rim on its own tile. For an enclosed footprint, vote
-- along the OUTSIDE of every shared edge, excluding the facade itself.
local function natural(ts)
    local bank=samples[ts]
    if bank and bank.soil then return bank.soil end
    local palette={}
    for _,id in ipairs({1,0xdc,0xd9,0xc3}) do
        local t=Art.tile(ts,id)
        if t then
            local col=Art.pixel(ts,t,8,8)
            if col>0 then palette[col]=id end
        end
    end
    if samples[ts] then samples[ts].soil=palette end
    return palette
end
local function edge(ts,t,votes,i,j,dx,dz)
    local soils=natural(ts)
    for k=0,15,2 do
        local id=soils[Art.pixel(ts,t,i+k*dx,j+k*dz)]
        if id then votes[id]=(votes[id] or 0)+1 end
    end
end
local function soil(v,minimum)
    local beach,path=v[0xdc] or 0,v[0xd9] or 0
    local score=math.max(beach,path)
    if score>=minimum and score*3>2*(beach+path+(v[1] or 0)+(v[0xc3] or 0)) then
        return beach>path and 0xdc or 0xd9
    end
end
local function border(g,c)
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    if not t then return end
    if not t.border then
        local v={}
        edge(ts,t,v,0,0,0,1)
        edge(ts,t,v,15,0,0,1)
        edge(ts,t,v,0,0,1,0)
        edge(ts,t,v,0,15,1,0)
        t.border=v
    end
    return t.border
end
function Art.rim(g,c)
    local v=border(g,c)
    return v and soil(v,2)
end
-- The ground painted around a cliff stamp: beach or trail, otherwise
-- grass (1). Margins in an unrecognised palette keep their own art.
function Art.margin(g,c)
    local v=border(g,c)
    return v and (soil(v,2) or v[1] and 1)
end
local function apron(g,b)
    local votes={}
    local function collect(x,z,i,j,dx,dz)
        local c=g:at(x,z)
        if not c then return end
        local ts=g.sources[c.pair]
        local t=Art.tile(ts,c.mid)
        if t then edge(ts,t,votes,i,j,dx,dz) end
    end
    for x=b.x,b.x+b.w-1 do
        collect(x,b.z-1,0,15,1,0)
        collect(x,b.z+b.d,0,0,1,0)
    end
    for z=b.z,b.z+b.d-1 do
        collect(b.x-1,z,15,0,0,1)
        collect(b.x+b.w,z,0,0,0,1)
    end
    return soil(votes,2*(b.w+b.d))
end

-- Painted towers and halls can have a projecting entrance. Find the
-- lower edge of the main wall from the common depth of the ground
-- strip on both sides. A threshold must interrupt that strip.
local function footing(g,b)
    local pair=g:at(b.x,b.z).pair
    local ts=g.sources[pair]
    local city=pair=="general__rom_082d4b9c"
    b.paving=city and 0x2ec or apron(g,b)
    if not b.split or b.blank or b.tail or b.ribbed then return end
    local base=g:at(b.x,b.z+b.d-1)
    if base.pair~=pair or not Art.tile(ts,base.mid) then return end
    local colours=Art.background(ts)
    if city then
        local bank=samples[ts]
        if not bank.sidewalk then
            local palette={}
            for c in pairs(colours) do palette[c]=true end
            for _,id in ipairs({0x2ec,0x2e9}) do
                local tile=Art.tile(ts,id)
                if tile then
                    for y=0,15 do for x=0,15 do palette[Art.pixel(ts,tile,x,y)]=true end end
                end
            end
            bank.sidewalk=palette
        end
        colours=bank.sidewalk
    end
    local widths,votes={},{}
    local best,d=0,0
    for i=0,b.w-1 do
        local c=g:at(b.x+i,b.z+b.d-1)
        if c.pair~=pair then return end
        local tile=Art.tile(ts,c.mid)
        if not tile then return end
        if not tile.skirting then
            tile.skirting={}
            for x=0,15 do
                local n=0
                while n<16 and colours[Art.pixel(ts,tile,x,15-n)] do n=n+1 end
                tile.skirting[x]=n
            end
        end
        for x=0,15 do
            local n=tile.skirting[x]
            widths[i*16+x]=n
            votes[n]=(votes[n] or 0)+1
            if votes[n]>best then best,d=votes[n],n end
        end
    end
    if d<3 or d>12 or best<b.w*6 then return end
    local opening=(b.doorX-b.x)*16+8
    if not widths[opening] or widths[opening]>=d then return end
    local l,r=opening,opening
    while l>0 and widths[l-1]<d do l=l-1 end
    while r<b.w*16 and widths[r]<d do r=r+1 end
    if r-l>=16 and l>1 and r<b.w*16-1 then b.entry={l=l,r=r,setback=d} end
end
-- The bay outline, gold trim and painted shadow continue into the
-- street, sometimes flattened into the base layer. Follow their taper
-- and sample the matching path or grass eight pixels farther down.
local function bayInk(c)
    if not c or c<0 then return false end
    local r,g,b=math.floor(c/65536),math.floor(c/256)%256,c%256
    return (r<140 and g<140 and b<150) or (r>g and g>b+48)
end
function Art.bayFeet(g,b)
    local pair=g:at(b.x,b.z).pair
    local z=b.z+b.d
    for _,span in ipairs(b.shopfronts) do
        for i=span[1],span[2]-1 do
            local c=g:at(b.x+math.floor(i/16),z)
            if c and c.pair==pair then
                local x=i%16
                for y=0,4 do
                    if not bayInk(g:pixel(pair,c.mid,x,y)) then break end
                    -- Carry plain grass up to the sill without duplicating
                    -- tufts. Keep the eight-pixel repeat on paving.
                    local ground=g:pixel(pair,c.mid,x,8)
                    local ink=ground and math.floor(ground/256)%256>math.floor(ground/65536)
                        and ground or g:pixel(pair,c.mid,x,y+8)
                    if ink and ink>=0 and not bayInk(ink) then
                        Art.extend(g,(b.x-g.x0)*16+i,(z-g.z0)*16+y,ink)
                        if g.sward and pair=="general__rom_082d4b3c" and ink==0x73cea5 then
                            c.sillGreen=c.sillGreen or {}
                            c.sillGreen[y*16+x]=true
                        end
                    end
                end
            end
        end
    end
end
function Art.cladding(g,b)
    -- Replace the ground under projecting steps and signs without
    -- changing their source pixels or the collision of the approach.
    if b.model and b.model.apron then
        local l,r=unpack(b.model.apron)
        for i=math.floor(l/16),math.ceil(r/16)-1 do
            local c=g:at(b.x+i,b.z+b.d)
            if c then
                c.unpaint=true
                if g.sward then c.landing=true end
            end
        end
        return
    end
    if b.arcade then
        -- The two pier bases continue six pixels into the lawn. Restore
        -- only those strips, leaving the central approach walkable.
        if b.piers then
            local z=b.z+b.d
            for _,offset in ipairs(b.piers) do
                local start=(offset+8)%16
                local x=b.doorX+math.floor((offset+8)/16)
                local c=g:at(x,z)
                if c and c.pair==g:at(b.x,b.z).pair then
                    for i=start,start+b.piers.width-1 do
                        local grass=g:pixel(c.pair,c.mid,i,8)
                        if grass and grass>=0 then
                            for y=0,b.piers.depth-1 do Art.extend(g,(x-g.x0)*16+i,(z-g.z0)*16+y,grass) end
                        end
                    end
                end
            end
        end
        return
    end
    if b.shopfronts then Art.bayFeet(g,b) end
    footing(g,b)
    b.panes=Art.panes(g,b)
    lightFacade(g,b)
    local X,Z=b.x+b.w-1,b.z+b.d-1
    for z=b.z,Z do pad(g,b.x,z,1); pad(g,X,z,2) end
    for x=b.x,X do
        pad(g,x,b.z,3)
        if not b.tail then pad(g,x,Z,4) end
    end
end
-- Bounds of the visible ink on a tile. Zero and transparent are the
-- native matte outside a map. Interior black details remain in their art.
local full={l=0,t=0,r=16,b=16,n=256,rect=true}
function Art.extent(ts,id)
    local tile=Art.tile(ts,id)
    if not tile then return full end
    if tile.extent then return tile.extent end
    if Art.pixel(ts,tile,0,0)>0 and Art.pixel(ts,tile,0,15)>0 and
       Art.pixel(ts,tile,15,0)>0 and Art.pixel(ts,tile,15,15)>0 then
        tile.extent=full
        return full
    end
    local l,t,r,b,n=16,16,0,0,0
    for z=0,15 do
        for x=0,15 do
            if Art.pixel(ts,tile,x,z)>0 then
                n=n+1
                l,t=math.min(l,x),math.min(t,z)
                r,b=math.max(r,x+1),math.max(b,z+1)
            end
        end
    end
    tile.extent={l=l,t=t,r=r,b=b,n=n,rect=n==(r-l)*(b-t)}
    return tile.extent
end
return Art
