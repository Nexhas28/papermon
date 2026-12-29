-- Local tile sheet. UVs stay in world units, including at a map connection.
local _,module=...
local Catalogue=module("catalogue")
local Art=module("art")
local Deck=module("deck")
local Steps=module("steps")
local Lakes=module("lakes")
local Strata=module("strata")
local G=love.graphics
local min,max,floor,ceil,huge=math.min,math.max,math.floor,math.ceil,math.huge
local okNew,newTable=pcall(require,"table.new")
local allocMap=okNew and function(n) return newTable(0,n) end or function() return {} end
local World=require("src.core.game3.map")
local Tiles=require("src.core.game3.tileset_native")
local Stream=require("src.core.game3.asset_stream")
local Interactions=require("src.core.game3.scripting.interaction_scripts")
-- Every rule in the mod names a tileset by its FireRed header address.
-- Newer hosts label the same headers with their decomp symbols. Translate
-- those labels once, so one identity holds across host versions.
local named={general=true,building=true,pallet_outdoor=true,viridian_outdoor=true,pewter_outdoor=true,
    sevii_outdoor=true,harbor=true,network=true,player_house=true,oak_lab=true,pewter_gym=true,house=true}
local fireRedBase,leafGreenBase=0x082d4a94,0x082d4a74
local headers
local function header(name)
    if named[name] then return name end
    -- Older imports use raw pointers. The two tables start 32 bytes
    -- apart with 24-byte entries, so their header addresses never overlap.
    local address=tonumber(name:match("^rom_(%x%x%x%x%x%x%x%x)$") or "",16)
    if address then
        local offset=address-leafGreenBase
        if offset>=0 and offset<=0x648 and offset%0x18==0 then
            return string.format("rom_%08x",fireRedBase+offset)
        end
        return name
    end
    if headers==nil then
        headers=false
        local ok,symbols=pcall(require,"src.import.gba.frlg_tileset_symbols")
        if ok and type(symbols)=="table" then
            headers={}
            for offset,symbol in pairs(symbols) do
                local label=symbol:gsub("(%l)(%u)","%1_%2"):lower()
                headers[label]=string.format("rom_%08x",fireRedBase+offset)
            end
        end
    end
    return headers and headers[name] or name
end
local canon={}
local function canonical(pair)
    local id=pair and canon[pair]
    if pair and not id then
        local primary,secondary=pair:match("^(.-)__(.+)$")
        id=primary and header(primary).."__"..header(secondary) or header(pair)
        canon[pair]=id
    end
    return id
end
local Grid={}
Grid.__index=Grid
local function index(x,z) return z*8192+x end
Grid.key=index
function Grid:at(x,z) return self.cells[index(x,z)] end
function Grid:pixel(pair,mid,x,y)
    local ts=self.sources[pair]
    return Art.pixel(ts,Art.tile(ts,mid),x,y)
end
function Grid:foreground(pair,mid,x,y)
    local ts=self.sources[pair]
    local t=Art.tile(ts,mid)
    if not t then return false end
    if t.source and t.source.over then return t.source.over:byte(t.start+y*16+x)~=0 end
    return ts.overImageData and select(4,ts.overImageData:getPixel(t.x+x,t.y+y))>.5
end
function Grid:covered(x,z)
    local c=self:at(x,z)
    return c and not c.void
end
function Grid:mid(x,z) local t=self:at(x,z); return t and t.mid or -1 end
function Grid:behavior(x,z) local t=self:at(x,z); return t and t.beh or 0 end
function Grid:stand(x,z,h,approach)
    local c=self:at(x,z)
    if c then c.support,c.approach=h,approach end
end
-- A foot crossing a raised landing approaches both adjacent surfaces.
-- Interpolate only near the edge, so idle poses rest exactly on the tread.
local function surfaceMix(a,b,t)
    local k=max(0,min(1,(t-.21)/.58))
    return a+(b-a)*k*k*(3-2*k)
end
local function surfaceColumn(self,q,j,z)
    local a,b=self:at(q,j),self:at(q,j+1)
    -- The sprite origin trails its feet by .78 cells. Sample the
    -- actual tread under the feet, including on the previous cell.
    local stairs=a and a.approach or b and b.approach
    if stairs and not stairs.dir then
        local depth=(z+.78-stairs.z)*16
        local level=ceil(((stairs.outer or 16)-depth)/stairs.stride)
        return max(0,min(stairs.count,level))*stairs.rise/16
    end
    return surfaceMix(a and a.support or 0,b and b.support or 0,z-j)
end
function Grid:surface(x,z)
    local i,j=floor(x),floor(z)
    local height=self.grade and self.grade(z+.78) or (self.steps or self.high) and Steps.height(self,x,z) or 0
    if self.groundOffset then height=height+self:groundOffset(x+.5,z+.78) end
    -- Side gates rise across a single cell, mirrored at the west wall.
    local col=floor(x+.5)
    local cell=self:at(col,floor(z+.5))
    local side=cell and cell.approach
    if side and side.dir then
        local depth=8+side.dir*(x-col)*16
        local level=ceil((side.outer-depth)/side.stride)
        return height+max(0,min(side.count,level))*side.rise/16
    end
    local tx=x-i
    if tx<=.21 then return surfaceColumn(self,i,j,z)+height end
    if tx>=.79 then return surfaceColumn(self,i+1,j,z)+height end
    return surfaceMix(surfaceColumn(self,i,j,z),surfaceColumn(self,i+1,j,z),tx)+height
end
-- During a connected crossing the live engine has changed its origin
-- while the previous mesh still covers both sides. Translate queries into
-- that mesh's space. Never write temporary positions to game objects.
function Grid:relative(dx,dz)
    local current=self.relativeView
    if current and current.dx==dx and current.dz==dz then return current end
    local g=self
    local view={dx=dx,dz=dz}
    function view.key(x,z) return index(x+dx,z+dz) end
    function view.at(_,x,z) return g:at(x+dx,z+dz) end
    function view.source(_,x,z) return g:source(x+dx,z+dz) end
    function view.surface(_,x,z) return g:surface(x+dx,z+dz) end
    self.relativeView=setmetatable(view,{__index=g})
    return view
end
function Grid:blocked(x,z)
    local t=self:at(x,z)
    return not t or t.coll==7 or t.coll==255
end
-- Blend the sprite position across both end joints and between lanes.
-- The native movement grid and event coordinates stay unchanged.
local function footColumn(self,u,j,t)
    local a,b=self:at(u,j),self:at(u,j+1)
    local fa,fb=a and a.footOffset or 0,b and b.footOffset or 0
    return fa+(fb-fa)*t
end
function Grid:footOffset(x,z)
    local i,j=math.floor(x),math.floor(z)
    local t=z-j
    local c0,c1=footColumn(self,i,j,t),footColumn(self,i+1,j,t)
    return c0+(c1-c0)*(x-i)
end
-- A patrol can reach the counter itself. Clip the visible step to the
-- aisle, including fractional positions on the way back off the counter.
function Grid:serviceX(x,z)
    local i=math.floor(x)
    local cell=self:at(i,z)
    if cell and cell.serviceEdge then return i+1 end
    return x
end
-- Scripts and warps can put an actor inside a solid footprint. Use
-- the same top as placed props there, leaving walkable approaches and
-- the underlying floor at their normal heights.
function Grid:actorSurface(x,z)
    if self.propHeights then
        local i,j=math.floor(x+.5),math.floor(z+.5)
        local top=self.propHeights[self.key(i,j)]
        if top and self:blocked(i,j) then return top end
    end
    return self:surface(x,z)
end
-- The host repeats the active map's border wherever the connected field
-- ends. During a crossing that can swap a visible cliff for a row of trees.
-- For decorative space only, choose the closest real boundary in connected
-- coordinates. A stable map ID resolves ties whichever side we entered from.
local function edgeDistance(l,u,v,outdoor)
    local w,h=l.width,l.height
    if outdoor then w,h=l.trueWidth or w,l.trueHeight or h end
    local dx=max(0,-u,u-w+1)
    local dz=max(0,-v,v-h+1)
    return dx*dx+dz*dz
end
-- Imported layouts can have an extra row or column for block packing.
-- Keep host connection offsets, but never let padding own a real cell.
function Grid:source(x,z)
    local l=self.def.midLayout
    local u,v=x,z
    local outdoor=self.outdoor
    local best=edgeDistance(l,x,z,outdoor)
    local id=self.mapId or ""
    local pair=l.pair or self.def.pair
    local gates=self.gates
    if gates then
        for i=1,#gates do
            local n=gates[i]
            local other=n.def.midLayout
            local a,b=x-n.ox,z-n.oy
            if (best>0 and not n.bounded or n.across(x,z)) and edgeDistance(other,a,b,true)==0 then
                return other,a,b,other.pair or n.def.pair,0,n.bounded
            end
        end
    end
    if best==0 then return l,u,v,pair,best end
    local entries=self.neighbors or self.world
    if entries then
        for i=1,#entries do
            local n=entries[i]
            local other=n.def and n.def.midLayout
            if other and not n.across and not n.passage then
                local a,b=x-n.ox,z-n.oy
                local d=edgeDistance(other,a,b,outdoor)
                local host=other.pair or n.def.pair or self.hostPrimary
                if d==0 then return other,a,b,host,0 end
                if outdoor and (d<best or d==best and (n.id or "")<id) then
                    l,u,v,pair,best,id=other,a,b,host,d,n.id or ""
                end
            end
        end
    end
    -- A destination can have several distinct offsets along one edge.
    -- Only fill gaps, using the nearest exit in the outward half-plane.
    local cross
    if self.coast and best>0 then l,u,v,pair,cross=self.coast(x,z) end
    local passages=self.passages
    if not passages then return l,u,v,pair,best,nil,cross end
    local nearest=huge
    for i=1,#passages do
        local n=passages[i]
        local p=n.passage
        local dx,dz=x-p.x,z-p.z
        local d=dx*dx+dz*dz
        local other,a,b=n.def.midLayout,x-n.ox,z-n.oy
        if dx*p.dx+dz*p.dz>0 and d<nearest and edgeDistance(other,a,b,true)==0 then
            nearest=d
            l,u,v,pair,best=other,a,b,other.pair or n.def.pair,0
        end
    end
    return l,u,v,pair,best,nil,cross
end
function Grid:swatch(x,z)
    return self.x1+1+x,self.z0+z
end
local function add(g,ts,id,x,z)
    local slot=ts and ts.image and Tiles.slotFor(ts,id)
    if not slot then return end
    local b=g.batches[ts]
    if not b then
        b={under=G.newSpriteBatch(ts.image,512,"static")}
        g.batches[ts]=b
        if ts.overImage then b.over=G.newSpriteBatch(ts.overImage,512,"static") end
        local list=g.batchList
        if list then
            local n=#list
            list[n+1],list[n+2]=ts,b
        end
    end
    local px,pz=(x-g.x0)*16,(z-g.z0+(g.atlasRow or 0))*16
    if g.compact or Tiles.ensureAlt then
        local positions=b.positions
        if not positions then positions={}; b.positions=positions end
        local cells=positions[slot]
        if not cells then cells={}; positions[slot]=cells end
        local n=#cells
        cells[n+1],cells[n+2]=px,pz
    end
    b.under:add(Tiles.quad(ts,slot),px,pz)
    if b.over then b.over:add(Tiles.overQuad(ts,slot),px,pz) end
end
-- Reserve atlas space for unpainted floor, wall and detail samples. These
-- pixels come from the live tileset, so a table can expose the floor under it
-- even when the map author placed furniture on every visible floor cell.
function Grid:sample(mid, pair)
    pair = pair or self.primary
    local bank = self.samples[pair]
    if not bank then bank = {}; self.samples[pair] = bank end
    local src = bank[mid]
    if src then return src[1], src[2] end
    local tile = self.sources[pair]
    if not (tile and tile.image and Tiles.slotFor(tile,mid)) then return nil end
    local slot = self.sampleCount
    local u,v = self:swatch(slot%8,math.floor(slot/8))
    if v>self.z1 then return nil end
    self.sampleCount = slot+1
    bank[mid] = {u,v}
    if self.sward and Art.lawn[mid] then
        self.lawnSlots=self.lawnSlots or {}
        self.lawnSlots[slot]=true
    end
    add(self,tile,mid,u,v)
    return u,v
end
-- Fall back to the original cell if the optional sample is unavailable.
function Grid:sampleOr(mid,x,z,pair)
    local u,v=self:sample(mid,pair)
    if not u and pair and pair~=self.primary then u,v=self:sample(mid) end
    return u or x,v or z
end
-- Reserve a contiguous motif so a curved surface can cross the original
-- tile boundaries without sampling an unrelated neighbour in the sheet.
function Grid:motif(pair,rows)
    local ts=self.sources[pair]
    if not (ts and ts.image) then return end
    local bank=self.samples[pair]
    if not bank then bank={}; self.samples[pair]=bank end
    local cached=bank[rows]
    if cached then return cached[1],cached[2] end
    -- A single row of calibrated materials can share the unused
    -- tail of the previous row. Larger motifs start on a fresh line.
    local width=#rows[1]
    local first=self.sampleCount
    if #rows>1 or first%8+width>8 then first=math.ceil(first/8)*8 end
    local u,v=self:swatch(first%8,math.floor(first/8))
    if v+#rows-1>self.z1 then return end
    for _,row in ipairs(rows) do
        if #row>8 then return end
        for _,id in ipairs(row) do
            if not Tiles.slotFor(ts,id) then return end
        end
    end
    for j,row in ipairs(rows) do
        for i,id in ipairs(row) do add(self,ts,id,u+i-1,v+j-1) end
    end
    self.sampleCount=first+(#rows==1 and width or #rows*8)
    bank[rows]={u,v}
    return u,v
end
-- Trim points replace individual texels in the patch. A transparent
-- point cuts a hole through both the base and the overprint.
local function paintTrim(g)
    if not g.trimMesh then return end
    G.setBlendMode("replace","premultiplied")
    G.setPointSize(1)
    G.draw(g.trimMesh)
    G.setBlendMode("alpha")
end
-- Fast-forward can flip the atlas several times between draws, erasing the
-- previous image's pending slots. Keep one revision per changed slot so
-- active and staged grids can each catch up from their own last paint.
if Tiles.flush and not Tiles._papermonFlush then
    local hostFlush=Tiles.flush
    Tiles._papermonFlush=hostFlush
    local function record(ts,slots,flip)
        if type(slots)~="table" or not next(slots) then
            ts._papermonFull=flip
            return
        end
        local changed=ts._papermonChanged
        if not changed then changed={}; ts._papermonChanged=changed end
        for slot in pairs(slots) do changed[slot]=flip end
    end
    Tiles.flush=function(ts,under,over,...)
        if ts and (under or over) then
            local flip=(ts._papermonFlips or 0)+1
            ts._papermonFlips=flip
            -- The host consumes both sets on flush. Repaint both layers
            -- together whenever either one changes.
            if under then record(ts,ts._dirtyUnder,flip) end
            if over then record(ts,ts._dirtyOver,flip) end
        end
        return hostFlush(ts,under,over,...)
    end
end
-- A host atlas flip leaves the previous image's pending slots describing
-- the delta. Replay only those stamps, including their upper layer. If the
-- host cannot describe the change, fall back to the full batch below.
local refreshDirty={}
local function clearDirty()
    for k in pairs(refreshDirty) do refreshDirty[k]=nil end
end
local function collectDirty(ts,b,old,current)
    if old==current then return true end
    local pending=ts._pend[old]
    if not pending or pending.full or not pending.slots then return false end
    local positions=b.positions
    for slot in pairs(pending.slots) do refreshDirty[slot]=positions[slot] end
    return true
end
local function drawDirty(ts,image,quad)
    for slot,cells in pairs(refreshDirty) do
        local q=quad(ts,slot)
        -- Reuse the placements of common animated tiles across atlas flips.
        local n=#cells
        if n<16 then
            for i=1,n,2 do G.draw(image,q,cells[i],cells[i+1]) end
        else
            local batch=cells[quad]
            if not batch then
                batch=G.newSpriteBatch(image,n/2,"static")
                for i=1,n,2 do batch:add(q,cells[i],cells[i+1]) end
                cells[quad]=batch
            else batch:setTexture(image) end
            G.draw(batch)
        end
    end
end
local function refreshBatch(g,ts,b,painted)
    local flips,last=ts._papermonFlips or 0,b.lastFlips or 0
    local multiple=flips-last>1
    b.lastFlips=flips
    if multiple or ts.image~=b.lastBase or ts.overImage~=b.lastOver then
        if not ts._pend or not ts.image or b.over and not ts.overImage or not b.positions then return false,painted end
        clearDirty()
        if not collectDirty(ts,b,b.lastBase,ts.image) or not collectDirty(ts,b,b.lastOver,ts.overImage) then
            clearDirty()
            return false,painted
        end
        if multiple then
            if not ts._papermonChanged or (ts._papermonFull or 0)>last then
                clearDirty()
                return false,painted
            end
            local positions=b.positions
            for slot,flip in pairs(ts._papermonChanged) do
                if flip>last then refreshDirty[slot]=positions[slot] end
            end
        end
        if next(refreshDirty) then
            if not painted then
                G.setCanvas(g.texture)
                g.paintVersion=(g.paintVersion or 0)+1
                painted=true
            end
            G.setBlendMode("replace","premultiplied")
            drawDirty(ts,ts.image,Tiles.quad)
            G.setBlendMode("alpha")
            if b.over then drawDirty(ts,ts.overImage,Tiles.overQuad) end
            clearDirty()
        end
        if ts.image~=b.lastBase then b.under:setTexture(ts.image) end
        if b.over and ts.overImage~=b.lastOver then b.over:setTexture(ts.overImage) end
        b.lastBase,b.lastOver=ts.image,ts.overImage
    end
    return true,painted
end
local function refresh(g)
    local painted,ok=false
    local list=g.batchList
    if list then
        for i=1,#list,2 do
            ok,painted=refreshBatch(g,list[i],list[i+1],painted)
            if not ok then return false end
        end
    else
        for ts,b in pairs(g.batches) do
            ok,painted=refreshBatch(g,ts,b,painted)
            if not ok then return false end
        end
    end
    if painted then paintTrim(g) end
    return true
end
local upperReady=false
local function contacts(ground,raised,scale)
    if raised then G.setColorMask(true,false,false,false) end
    if ground then G.draw(ground,0,0,0,scale) end
    if raised then
        G.setColorMask(false,true,true,false)
        G.draw(raised,0,0,0,scale)
        G.setColorMask(true,true,true,true)
        upperReady=true
    end
end
local function drawBatch(ts,b)
    b.lastFlips=ts._papermonFlips
    if ts.image and b.lastBase~=ts.image then
        b.under:setTexture(ts.image)
        b.lastBase=ts.image
    end
    G.setBlendMode("replace","premultiplied")
    G.draw(b.under)
    if b.over then
        if ts.overImage and b.lastOver~=ts.overImage then
            b.over:setTexture(ts.overImage)
            b.lastOver=ts.overImage
        end
        G.setBlendMode("alpha")
        G.draw(b.over)
    end
end
-- Retain draw commands, never the contents of a Canvas. A display mode
-- switch can erase render targets without changing dimensions, tile IDs or
-- texture references. Replay the already-batched atlas and illumination
-- before sampling them. It also picks up in-place palette edits.
local function paintAtlas(self,force)
    local changed=false
    local list=self.batchList
    if list then
        for i=1,#list,2 do
            local ts,b=list[i],list[i+1]
            if (ts._papermonFlips or 0)~=(b.lastFlips or 0)
                or ts.image and b.lastBase~=ts.image
                or b.over and ts.overImage and b.lastOver~=ts.overImage then
                changed=true
                break
            end
        end
    else
        for ts,b in pairs(self.batches) do
            if (ts._papermonFlips or 0)~=(b.lastFlips or 0) then changed=true; break end
            if ts.image and b.lastBase~=ts.image then changed=true; break end
            if b.over and ts.overImage and b.lastOver~=ts.overImage then changed=true; break end
        end
    end
    self.paintFrame=(self.paintFrame or 0)+1
    if self.painted and not force then
        if Tiles.ensureAlt then
            if not changed or refresh(self) then return end
        elseif not changed and self.paintFrame%4~=0 then return end
    end
    G.setCanvas(self.texture)
    self.paintVersion=(self.paintVersion or 0)+1
    -- Some drivers compile both colour masks on their first draw. Prime
    -- them once on the initial atlas before its clear, using the existing
    -- batch at a tiny scale so crossing a hill needs no cold draw.
    if not upperReady and self.contactBatch and not self.compact then
        G.setBlendMode("alpha")
        contacts(self.contactBatch,self.contactBatch,.01)
    end
    G.clear(0,0,0,0)
    if list then
        for i=1,#list,2 do drawBatch(list[i],list[i+1]) end
    else
        for ts,b in pairs(self.batches) do drawBatch(ts,b) end
    end
    G.setBlendMode("alpha")
    paintTrim(self)
    self.painted=true
end
function Grid:paint(force)
    -- A staged outdoor atlas can be current before its mask exists.
    -- Always prepare the mask before the atlas cache can return early.
    self:occlusion(force)
    paintAtlas(self,force)
end
-- Marine exteriors are classified by their water and quay tileset.
-- Their indoor script flag controls transitions and music only.
Grid.canonical=canonical
function Grid.coastal(def)
    local pair=canonical(def.midLayout.pair or def.pair)
    return tonumber(def.mapType)==8 and Deck.coastal(def.midLayout,pair)
end

-- A projected patch can reach beyond the host camera's warm rectangle,
-- including when a distant layout supplies only decorative border cells.
-- Reuse an existing load. Otherwise give the patch its own request on the
-- shared decoder and upload queue so native visibility scans don't drop it.
local function requestSheet(native,pair)
    local request=Stream.new(native.kind,native.cache,native.root,native.upload,function(id,ts)
        if Tiles._stream==native and not Tiles._pairs[id] and not native.pending[id] then
            native.publish(id,ts)
            -- Pin only after publication. An earlier pin would also enqueue a
            -- second, low-priority native request outside the warm rectangle.
            if World.pinnedPairs then World.pinnedPairs[id]=love.timer.getTime() end
        end
    end)
    request:prefetch(pair,0)
    Stream.poll()
    return request
end
local function finishSheet(request,pair,native)
    if Tiles._stream==native and not Tiles._pairs[pair] and not native.pending[pair] and request:decoded(pair) then
        request:get(pair)
    end
    request:cancel()
end
-- The native warm rectangle only tracks connected layouts. Use its same
-- worker and upload budget for one confirmed door, stair or warp target.
-- A changed destination or unavailable worker must never delay entry.
local incoming
function Grid.arrived(id)
    local job=incoming
    if not job then return end
    incoming=nil
    if id==job.id and Tiles._stream==job.native then
        Stream.poll()
        finishSheet(job.request,job.pair,job.native)
    else job.request:cancel() end
end
function Grid.prefetch(id,def)
    Grid.arrived()
    local native=Tiles._stream
    local pair=def and (def.midLayout and def.midLayout.pair or def.pair)
    if type(pair)~="string" or not native or not native.pending or not native.publish then return end
    if Stream.workerFailed or Tiles._pairs[pair] or native.pending[pair] then return end
    incoming={id=id,pair=pair,native=native,request=requestSheet(native,pair)}
end
-- A wider field can need several new sheets. Give the worker a head
-- start on up to two known intersections while we sample the near rows.
-- Leave guesses and off-map border choices to the normal demand path.
local function primeSheets(g,s)
    local native=Tiles._stream
    if not native or not native.publish or not native.pending or Stream.workerFailed then return end
    local count=0
    for _,n in ipairs(g.neighbors or g.world) do
        local l=n.def and n.def.midLayout
        local pair=l and (l.pair or n.def.pair)
        if pair and not Tiles._pairs[pair] and not native.pending[pair] and not (g.queued and g.queued[pair]) then
            local x,z=math.max(s.x0,n.ox),math.max(s.z0,n.oy)
            if x<=s.x1 and z<=s.z1 and x<n.ox+l.width and z<n.oy+l.height and g:source(x,z)==l then
                g.queued=g.queued or {}
                g.decoder=native
                g.queued[pair]=requestSheet(native,pair)
                count=count+1
                if count==2 then break end
            end
        end
    end
end
local function cancelQueued(g)
    if g.queued then
        for _,request in pairs(g.queued) do request:cancel() end
        g.queued,g.decoder=nil,nil
    end
end
local function connectedTiles(g,pair)
    local native=Tiles._stream
    if g.queued and native~=g.decoder then cancelQueued(g) end
    if g.queued and g.queued[pair] then
        local request=g.queued[pair]
        g.queued[pair]=nil
        if Tiles._pairs[pair] or native.pending[pair] then request:cancel()
        else g.loading=request end
    end
    if not g.checkpoint or Tiles._pairs[pair] then return Tiles.get(pair) end
    -- Bound the wait even if the player stops and the worker stalls.
    for _=1,16 do
        if not native or Tiles._pairs[pair] or Tiles._stream~=native or Stream.workerFailed then break end
        local job=native.pending[pair]
        if not job then
            g.loading=g.loading or requestSheet(native,pair)
            job=g.loading.pending[pair]
        elseif g.loading then
            g.loading:cancel()
            g.loading=nil
        end
        if not job or not job.spec or job.error or not g.checkpoint(g,true) then break end
    end
    if g.loading then
        -- At the coverage limit, finish any decoded layers before falling
        -- back to the host's blocking load for unavailable workers.
        finishSheet(g.loading,pair,native)
        g.loading=nil
    end
    -- A guess must never force a blocking decode. Wait for the worker,
    -- cancellation or a real crossing before using the fallback.
    while g.predicting and not Tiles._pairs[pair] do
        if not g.checkpoint(g,true) then return end
    end
    return Tiles.get(pair)
end
local function bindSheet(g,pair)
    local source=connectedTiles(g,g.hostPairs[pair])
    -- Never publish a partial patch with whole streets missing.
    if not (source and source.image) then g:release(); return false end
    g.sources[pair]=source
    return true
end

local prepareGrid,fillGrid,populate
-- Link each roof to the street entrance and stop at its parapet.
-- Rows beyond it depict the facade in the original flat map.
local overlooks={
    FR_CELADON_CITY_CONDOMINIUMS_ROOF={door=30,row=11,front=19},
    FR_CELADON_CITY_DEPARTMENT_STORE_ROOF={door=11,row=14,front=10}
}
-- A roof includes a second, street-sized grid. Count only self-contained
-- rooms against the small indoor slot, regardless of screen size.
function Grid.smallRoom(layout)
    return layout.width*layout.height<=512 and not overlooks[World.current]
end
local reach=22
-- About the size of a streamed patch. Every room in the game is smaller.
local roomCells=2500
-- A patch can first see the far end of a roof well before the door
-- enters it. Include the whole footprint and both landings in the tile
-- sheet, without changing the camera's streaming radius.
local function includeGates(g,fringe)
    local x0,x1,z0,z1=g.x0,g.x1,g.z0,g.z1
    for _,n in ipairs(fringe) do
        local a,b=n.front,n.back
        if a and b and b.z<=z1 and a.z+a.d>z0 then
            local left,right=math.min(a.x,b.x),math.max(a.x+a.w,b.x+b.w)-1
            if left<=x1 and right>=x0 then
                g.x0,g.x1=math.min(g.x0,left),math.max(g.x1,right)
                -- The cap behind the rear warp identifies the path
                -- sharing that row with the painted eave.
                g.z0,g.z1=math.min(g.z0,b.z-2),math.max(g.z1,a.z+a.d)
                g.gatehouses=g.gatehouses or {}
                g.gatehouses[index(a.x,a.z)]=n
            end
        end
    end
end
-- A long span keeps both of its ends, even where the patch stops halfway.
local function includeSpans(g,layout,ox,oz)
    for _,s in ipairs(layout and Catalogue.spans(layout) or {}) do
        local left,top=s.x+ox,s.z+oz
        local right,bottom=left+s.w-1,top+s.h-1
        if left<=g.x1 and right>=g.x0 and top<=g.z1 and bottom>=g.z0 then
            g.x0,g.x1=math.min(g.x0,left),math.max(g.x1,right)
            g.z0,g.z1=math.min(g.z0,top),math.max(g.z1,bottom)
        end
    end
end
-- The levels of a ridge can come from a path beyond the patch. Sample more
-- cells than the atlas and the mesh hold, so every patch of a map plans the
-- same rock. A cave is closed. Survey all of it.
local function survey(g,margin)
    local s={x0=g.x0-margin,x1=g.x1+margin,z0=g.z0-margin,z1=g.z1+margin}
    if g.cave then
        s.x0,s.x1=math.min(s.x0,-1),math.max(s.x1,g.layout.width)
        s.z0,s.z1=math.min(s.z0,-1),math.max(s.z1,g.layout.height)
    end
    return s
end
-- The levels are settled. Let go of the cells that will not be drawn, and
-- of their sheets. The host reloading one must not rebuild this patch.
function Grid:crop()
    local s=self.survey
    if not s then return end
    local drawn={[self.primary]=true}
    for z=s.z0,s.z1 do
        local inside=z>=self.z0 and z<=self.z1
        for x=s.x0,s.x1 do
            local k=index(x,z)
            if not inside or x<self.x0 or x>self.x1 then self.cells[k]=nil
            elseif self.cells[k] then drawn[self.cells[k].pair]=true end
        end
    end
    for pair in pairs(self.sources) do
        if not drawn[pair] then self.sources[pair]=nil end
    end
    self.survey=nil
end
function Grid.new(def,cx,cz,rx,rz,checkpoint,compact,fringe,trim,maps,parent,margin,previous,preview)
    local l=def.midLayout
    local hostPrimary=l.pair or def.pair
    local tiles=Tiles.get(hostPrimary)
    if not (tiles and tiles.image) then return end
    local primary=canonical(hostPrimary)
    local mapType=tonumber(def.mapType) or 1
    -- Compact interiors need a single stable plan even as the avatar
    -- walks against an edge. Fit the full layout plus one border cell.
    -- A long hall can stick out of the patch, yet costs no more as a whole.
    local marine=Grid.coastal(def)
    local fits=l.width<=2*rx-1 and l.height<=2*rz-1 or l.width*l.height<=roomCells
    if mapType==8 and not marine and fits then
        rx,rz=math.ceil(l.width/2)+1,math.ceil(l.height/2)+1
        cx,cz=math.floor(l.width/2),math.floor(l.height/2)
    end
    local g=setmetatable({x0=cx-rx,x1=cx+rx,z0=cz-rz,z1=cz+rz,cx=cx,cz=cz,
        mapId=preview and preview.id or World.current,compact=compact,predicting=preview and true,
        cells={},def=def,layout=l,revision=l._revision,batches={},batchList={},primary=primary,checkpoint=checkpoint,
        marine=marine,whole=mapType==8 and not marine and rx>=math.ceil(l.width/2)+1 and rz>=math.ceil(l.height/2)+1,
        outdoor=marine or mapType<=3 or mapType==5 or mapType==6, cave=mapType==4,
        building={},contacts={},rx=rx,rz=rz,samples={},sampleCount=0,
        hostPrimary=hostPrimary,hostPairs={[primary]=hostPrimary},sources={[primary]=tiles},
        world=preview and preview.world or World.world or {},connections={},offsets={}},Grid)
    -- Canvas allocation can exhaust the first frame's budget. Capture the
    -- map origins and revisions before the scheduler can see this grid.
    for _,other in ipairs(g.world) do
        local layout=other.def and other.def.midLayout
        if layout then
            g.connections[layout]=layout._revision or 0
            g.offsets[layout]=index(other.ox,other.oy)
        end
    end
    if fringe then includeGates(g,fringe) end
    if g.outdoor and not parent then
        includeSpans(g,l,0,0)
        for _,n in ipairs(fringe or {}) do includeSpans(g,n.def.midLayout,n.ox,n.oy) end
    end
    if g.cave or margin then g.survey=survey(g,margin or 0) end
    local s=g.survey or g
    g.cells=allocMap((s.x1-s.x0+1)*(s.z1-s.z0+1))
    local width,height=g.x1-g.x0+9,g.z1-g.z0+1
    if parent then
        g.mapId="FR_CELADON_CITY"
        g.texture,g.batches,g.batchList,g.atlasRow=parent.texture,parent.batches,parent.batchList,parent.z1-parent.z0+1
        g.neighbors={}
        g.originX,g.originZ=0,0
    else
        local link=overlooks[g.mapId]
        local city=link and maps and maps.FR_CELADON_CITY
        if city and city.midLayout then
            g.overlook={city=city,link=link}
            width,height=math.max(width,2*reach+9),height+2*reach+1
        end
        g.texture=G.newCanvas(width*16,height*16,{dpiscale=1})
    end
    if parent then return populate(g,tiles) end
    if checkpoint then
        local ok,lake,inland=pcall(prepareGrid,g,fringe)
        if not ok then g:release();error(lake,0) end
        return fillGrid(g,tiles,trim,lake,inland,previous,preview)
    end
    local ok,result=pcall(populate,g,tiles,fringe,trim,previous)
    if not ok then g:release();error(result,0) end
    return result
end
-- At the next camera position, a border cell only keeps its owner if
-- the same layouts still meet in the same order. Capture values now:
-- the host can replace or edit its connection list between builds.
local function samplingPlan(g,fringe)
    if not g.outdoor or g.compact or g.atlasRow or g.overlook or g.gates or g.passages then return end
    local plan={g.mapId or false}
    local function layout(l,pair)
        local i=#plan
        plan[i+1],plan[i+2],plan[i+3]=l,l._revision or 0,pair or false
        plan[i+4],plan[i+5]=l.trueWidth or l.width,l.trueHeight or l.height
        plan[i+6]=Interactions.behaviors[pair] or false
    end
    layout(g.layout,g.hostPrimary)
    local function record(entries)
        plan[#plan+1]=entries and #entries or -1
        for _,n in ipairs(entries or {}) do
            local l=n.def and n.def.midLayout
            if l and not n.across and not n.passage then
                local i=#plan
                plan[i+1],plan[i+2],plan[i+3]=n.id or false,n.ox,n.oy
                layout(l,l.pair or n.def.pair)
            end
        end
    end
    record(g.neighbors or g.world)
    -- Even an off-screen shore can change the lake between layouts.
    record(fringe)
    return plan
end
local function overlap(g,previous)
    if not previous or previous.released or not previous.sampled or previous.def~=g.def then return end
    local a,b=g.samplingPlan,previous.samplingPlan
    if not a or not b or #a~=#b then return end
    for i=1,#a do if a[i]~=b[i] then return end end
    for pair,ts in pairs(previous.sources) do
        if not ts.image or Tiles._pairs[previous.hostPairs[pair]]~=ts then return end
    end
    return previous.cells
end
prepareGrid=function(g,fringe)
    local filter=g.compact and "nearest" or "linear"
    g.texture:setFilter(filter,filter)
    -- Include real cells just past the second connection, where the host
    -- would otherwise supply decorative border until the next crossing.
    local s=g.survey or g
    if fringe then
        for _,n in ipairs(fringe) do
            local other=n.def.midLayout
            if other and not g.connections[other] and n.ox<=s.x1 and n.oy<=s.z1
                and n.ox+other.width>s.x0 and n.oy+other.height>s.z0 then
                if not g.fringe then
                    g.fringe={}
                    g.neighbors={unpack(g.world)}
                end
                g.fringe[other]=other._revision or 0
                g.neighbors[#g.neighbors+1]=n
                if n.passage then
                    g.passages=g.passages or {}
                    g.passages[#g.passages+1]=n
                elseif n.across then
                    g.gates=g.gates or {}
                    g.gates[#g.gates+1]=n
                end
            end
        end
    end
    local lake,inland
    if g.outdoor and fringe then lake,inland,g.coast=Lakes.plan(g,fringe) end
    g.samplingPlan=samplingPlan(g,fringe)
    return lake,inland
end
fillGrid=function(g,tiles,trim,lake,inland,previous,preview)
    local def,compact,checkpoint,sources,hostPrimary=g.def,g.compact,g.checkpoint,g.sources,g.hostPrimary
    local outdoor,cave=g.outdoor,g.cave
    local gx0,gx1,gz0,gz1=g.x0,g.x1,g.z0,g.z1
    local cells=g.cells
    local hostPairs=g.hostPairs
    local allBehaviors=Interactions.behaviors
    local s=g.survey or g
    local prior=not trim and overlap(g,previous)
    local prevHostPairs=prior and previous.hostPairs
    -- On a resident road the destination town can need sheets beyond
    -- the host's warm rectangle. Sample its layout while they decode,
    -- just as for a local expansion. Only queue real intersections.
    local town=preview and preview.rush and previous and previous.resident and (tonumber(def.mapType) or 1)<=2
    if checkpoint and outdoor and not compact and previous and (town or not g.predicting and previous.def==def) then
        checkpoint(g)
        primeSheets(g,s)
    end
    local reused,delayed=0
    for z=s.z0,s.z1 do
        if checkpoint then checkpoint(g) end
        local inZ=z>=gz0 and z<=gz1
        local rowKey=z*8192
        for x=s.x0,s.x1 do
            local key=rowKey+x
            local old=prior and prior[key]
            local L,u,v,pair,distance,visualOnly,cross
            local mid,void,coastX,coastZ,host
            if old then
                reused=reused+1
                mid,pair,void=old.mid,old.pair,old.void
                host=prevHostPairs[pair]
            else
                L,u,v,pair,distance,visualOnly,cross=g:source(x,z)
                if outdoor then
                    mid=L:midAt(u,v)
                    if distance>0 then
                        void=true
                        if inland then mid,pair,coastX,coastZ=inland(x,z,mid,pair) end
                    end
                else
                    mid,pair,void=World.worldMidAt(x,z,def)
                end
                host=pair or hostPrimary
                pair=canonical(host)
                if void and pair=="sevii_outdoor" then mid=Strata.border(L,mid) end
                if lake then mid=lake(x,z,mid,L,void) end
            end
            if not hostPairs[pair] then
                hostPairs[pair]=host
                -- Layout sampling doesn't need the image. Keep doing it
                -- while the worker decodes and the host uploads layers.
                local native=town and Tiles._stream
                if (g.queued or native and native.pending and native.pending[host]) and not Tiles._pairs[host] then
                    delayed=delayed or {}
                    delayed[#delayed+1],delayed[pair]=pair,true
                elseif not bindSheet(g,pair) then return end
            end
            local behaviors=allBehaviors[host]
            -- Only copy the layout sample. Object ownership, banks, height
            -- and every other result of terrain planning belong to this patch.
            local c={mid=mid,pair=pair,void=void,beh=behaviors and behaviors[mid] or 0,
                layout=old and old.layout or not void and L or nil}
            if old then
                c.coll,c.elev=old.coll,old.elev
                if old.edgeX then
                    c.edgeX,c.edgeZ,c.inland=old.edgeX,old.edgeZ,old.inland
                    c.crossX,c.crossZ=old.crossX,old.crossZ
                end
            elseif visualOnly then
                c.coll,c.elev=g.layout:collAt(x,z),g.layout:elevAt(x,z)
            else
                c.coll,c.elev=L:collAt(u,v),L:elevAt(u,v)
            end
            cells[key]=c
            if not old and (void or c.coll==255) then
                -- The real cell this one lies straight out from.
                local w,h=L.trueWidth or L.width,L.trueHeight or L.height
                if not outdoor then u,v=x,z end
                c.edgeX=x-u+max(0,min(u,w-1))
                c.edgeZ=z-v+max(0,min(v,h-1))
                if coastX then
                    -- Rock behind a coast continues the coast, not the border.
                    c.edgeX,c.edgeZ,c.inland=coastX,coastZ,true
                elseif cross then
                    c.crossX=max(cross.x,min(x,cross.x+cross.w-1))
                    c.crossZ=max(cross.z,min(z,cross.z+cross.h-1))
                end
            end
            if trim and void and distance>24*24 then
                c.distant=true
            elseif sources[pair] and (outdoor or not void) and inZ and x>=gx0 and x<=gx1 then
                add(g,sources[pair],mid,x,z)
            end
            if not void and c.beh==0x23 then g.hasPolish=true end
            if c.beh==0x28 then g.springs=true end
            if (outdoor or cave) and not void and not g.high then
                g.high=(c.elev and c.elev>=4 and c.elev<=14) and c.coll~=7 and c.coll~=255 or nil
            end
        end
    end
    if delayed then
        for _,pair in ipairs(delayed) do
            if not bindSheet(g,pair) then return end
        end
        -- Replay just the missing outdoor batches in their original
        -- order, excluding the survey ring and trimmed border.
        for z=g.z0,g.z1 do
            checkpoint(g)
            for x=g.x0,g.x1 do
                local c=g:at(x,z)
                if delayed[c.pair] and not c.distant then add(g,sources[c.pair],c.mid,x,z) end
            end
        end
    end
    -- From here on construction only reads this grid's snapshot, even
    -- if the host changes the world origin at a route boundary.
    local view=g.overlook
    if view then
        local link=view.link
        -- The lower street projects toward the foreground. Include the
        -- border behind the full deck even at the rear parapet.
        local city=Grid.new(view.city,link.door,link.row-link.front,reach,reach,nil,compact,nil,false,nil,g)
        if city then
            view.field=city
            g.fringe=g.fringe or {}
            g.fringe[city.layout]=city.revision or 0
            for pair,sheet in pairs(city.sources) do
                g.sources[pair],g.hostPairs[pair]=sheet,city.hostPairs[pair]
            end
            module("overlook").trim(g)
        else
            g.overlook=nil
        end
    end
    cancelQueued(g)
    g.reusedCells=reused
    g.sampled=true
    Catalogue.scan(g,true)
    -- Material samples are taken from the same imported tile pair as the field.
    if g.outdoor then
        g.sampleCount=32
        local palette={{14,15,8,9,16,17,5,4},{30,31,13,3,2,0xe7,0x296,1},
            {38,39,0x12,0x13,0x23,0x87,0x169,0x168},{1,4,13,0xe1,0x87,0x89,0x74,8}}
        for j,row in ipairs(palette) do
            for i,id in ipairs(row) do add(g,tiles,id,g:swatch(i-1,j-1)) end
        end
    end
    return g
end
populate=function(g,tiles,fringe,trim,previous)
    local lake,inland=prepareGrid(g,fringe)
    return fillGrid(g,tiles,trim,lake,inland,previous)
end
-- The contact and glow stamps live in map space. Build the batches once
-- per patch so the same placements survive display changes.
function Grid:contact(x,z,rx,rz,a,height)
    if self.grade then height=(height or 0)+self.grade(z)
    elseif self.lift then height=(height or 0)+self.lift end
    local list=self.contacts
    if height and height>.024 then
        self.contactHeight=math.max(self.contactHeight or 2,height)
        self.raised=self.raised or {}
        list=self.raised
    end
    list[#list+1]={x,z,rx,rz,a,height}
end
-- Store fixture lighting at scene construction time. Its world-space
-- footprint follows the object through camera pans and map transitions.
function Grid:glow(x,z,rx,rz,r,g,b)
    -- Compact phones never use the outdoor glow map.
    if self.outdoor and self.compact then return end
    local list=self.radiance or {}
    list[#list+1]={x,z,rx,rz,r,g,b}
    self.radiance=list
end
local stamp
local function contactStamp()
    if not stamp then
        local d=love.image.newImageData(48,48)
        d:mapPixel(function(i,j)
            local u,v=(i-23.5)/24,(j-23.5)/24
            local r2=math.min(1,u*u+v*v)
            local a=.82*math.max(0,math.exp(-3.85*r2)-.021)
            return 1,1,1,a
        end)
        stamp=G.newImage(d)
        stamp:setFilter("linear","linear")
        d:release()
    end
    return stamp
end
Grid.warmup=contactStamp

local function brush(grid,list,step,light)
    if not list or #list==0 then return end
    local batch=G.newSpriteBatch(contactStamp(),#list,"static")
    for i,c in ipairs(list) do
        if grid.checkpoint and i%100==0 then grid.checkpoint(grid) end
        local x,y=(c[1]-grid.x0)*step,(c[2]-grid.z0)*step
        if light then batch:setColor(c[5],c[6],c[7],1)
        else batch:setColor(0,0,(c[6] or 0)/(grid.contactHeight or 2),c[5]) end
        batch:add(x,y,0,c[3]*step/24,c[4]*step/24,24,24)
    end
    return batch
end
local trimFormat={{"VertexPosition","float",2},{"VertexColor","byte",4}}
function Grid:prepareContact()
    if self.padding then
        self.trimMesh=G.newMesh(trimFormat,self.padding,"points","static")
        self.padding=nil
        if self.checkpoint then self.checkpoint(self) end
    end
    self.contactBatch=brush(self,self.contacts,12,false)
    if self.checkpoint then self.checkpoint(self) end
    self.upperBatch=brush(self,self.raised,12,false)
    if self.checkpoint then self.checkpoint(self) end
    self.lights=brush(self,self.radiance,6,true)
    if self.checkpoint then self.checkpoint(self) end
    self.contacts,self.raised,self.radiance=nil,nil,nil
end
function Grid:stage()
    if not self.checkpoint then return end
    -- Raised shadows use a full RGBA mask. For resident outdoor fields
    -- keep those batches ready and allocate the mask after commit frees
    -- the previous one. Stage the usual single-channel mask as before.
    if not (self.outdoor and self.resident and self.upperBatch and not self.compact) then
        self:occlusion()
        G.setCanvas()
        G.setBlendMode("alpha")
        self.checkpoint(self)
    end
    paintAtlas(self)
    G.setCanvas()
    G.setBlendMode("alpha")
    self.checkpoint(self)
end
-- Allocate and paint the outdoor lamp map on demand so daytime and
-- clockless play pay no texture memory for night street lights.
function Grid:paintGlow()
    if not self.lights or self.glowMap then return end
    local w,h=(self.x1-self.x0+1)*6,(self.z1-self.z0+1)*6
    self.glowMap=G.newCanvas(w,h,{dpiscale=1})
    self.glowMap:setFilter("linear","linear")
    G.setCanvas(self.glowMap)
    G.clear(0,0,0,1)
    G.setBlendMode("add","alphamultiply")
    G.draw(self.lights)
    G.setBlendMode("alpha")
    G.setCanvas()
end
function Grid:occlusion(force)
    if self.occlusionPainted and not force then return end
    if not self.mask then
        local w,h=(self.x1-self.x0+1)*12,(self.z1-self.z0+1)*12
        local format=not self.upperBatch and G.getCanvasFormats().r8 and "r8" or "normal"
        self.mask=G.newCanvas(w,h,{dpiscale=1,format=format})
        self.mask:setFilter("linear","linear")
    end
    if self.lights and not self.outdoor and not self.glowMap then
        local w,h=self.mask:getDimensions()
        self.glowMap=G.newCanvas(w/2,h/2,{dpiscale=1})
        self.glowMap:setFilter("linear","linear")
    end
    G.setCanvas(self.mask)
    -- Red stores transmission at ground level. Green stores transmission
    -- at an elevated support and blue its normalized, opacity-weighted height.
    -- The common case still needs only an R8 texture and a single pass.
    G.clear(1,1,0,1)
    G.setBlendMode("alpha")
    contacts(self.contactBatch,self.upperBatch,1)
    if self.glowMap then
        G.setCanvas(self.glowMap)
        G.clear(0,0,0,1)
        G.setBlendMode("add","alphamultiply")
        G.draw(self.lights)
        G.setBlendMode("alpha")
    end
    self.occlusionPainted=true
end
function Grid:release()
    if self.released then return end
    self.released=true
    if self.pendingMesh then self.pendingMesh:release() end
    if self.loading then self.loading:cancel() end
    cancelQueued(self)
    if not self.atlasRow then
        for _,batch in pairs(self.batches) do
            for _,cells in pairs(batch.positions or {}) do
                if cells[Tiles.quad] then cells[Tiles.quad]:release() end
                if cells[Tiles.overQuad] then cells[Tiles.overQuad]:release() end
            end
            batch.under:release()
            if batch.over then batch.over:release() end
        end
    end
    if self.water then
        if self.water.src then self.water.src:release(); self.water.src=nil end
        if self.water.distance then self.water.distance:release() end
    end
    if self.contactBatch then self.contactBatch:release() end
    if self.upperBatch then self.upperBatch:release() end
    if self.lights then self.lights:release() end
    if self.trimMesh then self.trimMesh:release() end
    if self.mask then self.mask:release() end
    if self.glowMap then self.glowMap:release() end
    if not self.atlasRow then self.texture:release() end
end
function Grid.disposeField(release)
    Grid.arrived()
    release(stamp)
    stamp,upperReady=nil,false
end
return Grid
