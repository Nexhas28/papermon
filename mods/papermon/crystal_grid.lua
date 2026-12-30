-- Read-only view of a Crystal map in 16-pixel cells. A metatile block holds
-- four cells of four tiles each, with one collision byte per cell.
local _,module=...
local Grid={}
Grid.__index=Grid
local floor=math.floor

-- The land, water and wall classes of the collision byte. The host keeps the
-- same table for its movement rules, but only for the map being played.
local function permission(coll)
    local high,low=floor(coll/16),coll%16
    if coll==255 or high==9 then return "wall" end
    if high==8 then return low%8<5 and "wall" or "land" end
    if high==6 then return low%8==2 and "wall" or "land" end
    if high==1 then return (low%8==2 or low%8==5) and "wall" or "land" end
    if high==0 or high==2 then
        if low%8==7 then return "wall" end
        return high==2 and low%8~=3 and "water" or "land"
    end
    return (high==3 or high==12) and "water" or "land"
end
Grid.permission=permission

-- Crystal's ledge byte describes the takeoff cell. Diagonal entries
-- permit either cardinal jump, and the upper eight values are aliases.
local hops={[0]={1,0},{-1,0},{0,-1},{0,1},{1,1},{-1,1},{1,-1},{-1,-1}}
function Grid.hop(c)
    if c and c.ledge and not c.warp then return hops[c.coll%8] end
end

-- What a collision byte says about a cell beyond how to walk on it. A cell
-- has these fields only where they apply. The second byte of a pair is the
-- alias that the host treats alike.
local tags={
    [0x12]="cutTree",[0x1a]="cutTree",[0x15]="headbuttTree",[0x1d]="headbuttTree",
    [0x24]="whirlpool",[0x2c]="whirlpool",[0x27]="buoy",[0x33]="waterfall",[0x3b]="waterfall",
    [0x60]="pit",[0x68]="pit",[0x72]="ladder",[0x7c]="warpPanel",
    [0x91]="bookshelf",[0x93]="pc",[0x94]="radio",[0x95]="townMap",[0x96]="martShelf",
    [0x97]="tv",[0x9d]="window",[0x9f]="incense",
    [0xb0]="curb",[0xb1]="curb",[0xb2]="curb"}
-- The way out over the edge of a doormat.
local carpets={[0x70]="south",[0x76]="west",[0x78]="north",[0x7e]="east"}

local sigCache,sigBuf={},{0,0,0,0,0}
local function makeSignature(a,b,c,d,coll)
    if a>=0 and a<256 and b>=0 and b<256 and c>=0 and c<256
        and d>=0 and d<256 and coll>=0 and coll<256 then
        local id=(((a*256+b)*256+c)*256+d)*256+coll
        local s=sigCache[id]
        if not s then
            sigBuf[1],sigBuf[2],sigBuf[3],sigBuf[4],sigBuf[5]=a,b,c,d,coll
            s=table.concat(sigBuf,",")
            sigCache[id]=s
        end
        return s
    end
    sigBuf[1],sigBuf[2],sigBuf[3],sigBuf[4],sigBuf[5]=a,b,c,d,coll
    return table.concat(sigBuf,",")
end

-- 0 and nil stand for the header's border block in the art, and for a wall
-- in the collision data.
local function decode(ts,raw,border,x,z)
    local solid=raw==nil or raw==0
    local tiles=ts.blocks and ts.blocks[(solid and border or raw)+1]
    if not tiles then return end
    local quad=not solid and ts.collision and ts.collision[raw+1]
    local i=1+2*(x%2)+8*(z%2)
    return tiles[i] or 0,tiles[i+1] or 0,tiles[i+4] or 0,tiles[i+5] or 0,
        quad and quad[1+x%2+2*(z%2)] or 255
end

function Grid.source(world,id)
    local map=world.map and world.map.id==id and world.map or nil
    local def=map and map.def or world.maps and world.maps[id]
    if not def or not def.width or not def.height or not def.blocks then return end
    local ts=map and map.tileset or world.tilesets and world.tilesets[def.tileset]
    if type(ts)~="table" or not ts.blocks then return end
    return def,map and map.blocks or def.blocks,ts,map
end

function Grid.new(world,id,image)
    local def,blocks,ts,map=Grid.source(world,id)
    if not def then return end
    local w=def.width*2
    local warps={}
    local defWarps=def.warps
    if defWarps then
        for i=1,#defWarps do
            local warp=defWarps[i]
            if warp.x and warp.y then warps[warp.y*w+warp.x]={index=i,def=warp} end
        end
    end
    local g=setmetatable({world=world,id=id,def=def,map=map,ts=ts,image=image,
        tileset=def.tileset,tilesetId=def.tilesetId,environment=def.environment,palette=def.palette,
        w=w,h=def.height*2,blocks=blocks,border=def.borderBlock or 0,
        daytime=world.daytime or "DAY",flashUsed=world.flashUsed and true or false,cells={},warps=warps},Grid)
    -- The header lights a cave, not its tileset. Flash lasts until the player leaves.
    g.dark=g.palette=="PALETTE_DARK" and not g.flashUsed
    return g
end

function Grid:inBounds(x,z) return x>=0 and z>=0 and x<self.w and z<self.h end

function Grid:warp(x,z)
    if x>=0 and z>=0 and x<self.w and z<self.h then return self.warps[z*self.w+x] end
end

function Grid:cell(x,z)
    local w=self.w
    if x<0 or z<0 or x>=w or z>=self.h then return end
    local key=z*w+x
    local cell=self.cells[key]
    if cell then return cell end
    local raw=self.blocks[floor(z/2)*self.def.width+floor(x/2)+1]
    local a,b,c,d,coll=decode(self.ts,raw,self.border,x,z)
    -- A block missing from the tileset still occupies its place on the map.
    if not a then a,b,c,d,coll=0,0,0,0,255 end
    local kind=permission(coll)
    local low=coll%8
    local warpKind=floor(coll/16)==7
    cell={x=x,z=z,tiles={a,b,c,d},coll=coll,warp=self.warps[key],
        walkable=kind=="land",water=kind=="water",
        grass=coll==0x10 or coll==0x14 or coll==0x18 or coll==0x1c,
        ice=coll==0x23 or coll==0x2b,ledge=floor(coll/16)==10,
        counter=coll==0x90 or coll==0x98,
        door=warpKind and (coll==0x71 or low==1 or low==5),
        stair=coll==0x73 or coll==0x7a,caveExit=coll==0x74 or coll==0x7b,
        warpDir=carpets[coll],furniture=coll>0x90 and coll<0xa0 and coll~=0x98 or nil,
        signature=makeSignature(a,b,c,d,coll)}
    if tags[coll] then cell[tags[coll]]=true end
    self.cells[key]=cell
    return cell
end

-- Raw tile quartet and collision byte of a cell of any map, before live edits.
function Grid:sampleRaw(mapId,x,z)
    local world=self.world
    local def=world.maps and world.maps[mapId]
    if not def and mapId==self.id then def=self.def end
    local ts=def and world.tilesets and world.tilesets[def.tileset]
    if not ts and mapId==self.id then ts=self.ts end
    if not def or not ts or not def.blocks or x<0 or z<0 or x>=def.width*2 or z>=def.height*2 then return end
    local index=floor(z/2)*def.width+floor(x/2)+1
    local edits=world.blockEdits and world.blockEdits[mapId]
    return decode(ts,edits and edits[index] or def.blocks[index],def.borderBlock or 0,x,z)
end

-- Signature of a cell of any map, before Cut or a script changed its blocks.
function Grid:sample(mapId,x,z)
    local a,b,c,d,coll=self:sampleRaw(mapId,x,z)
    return a and makeSignature(a,b,c,d,coll)
end

-- A shoreline or cliff needs the neighbour as it is now. blockEdits holds
-- the original IDs for restoration, which only the catalogue samples need.
-- Record the blocks actually consulted, including offset corner connections.
function Grid:sampleLive(id,x,z)
    local def,blocks,ts=Grid.source(self.world,id)
    if not def or x<0 or z<0 or x>=def.width*2 or z>=def.height*2 then return end
    local index=floor(z/2)*def.width+floor(x/2)+1
    local raw=blocks[index] or 0
    if id~=self.id then
        local reads=self.neighbours
        if not reads then reads={}; self.neighbours=reads end
        local saved=reads[id]
        if not saved then
            saved={w=def.width,h=def.height,ts=ts,border=def.borderBlock,blocks={}}
            reads[id]=saved
        end
        saved.blocks[index]=raw
    end
    return decode(ts,raw,def.borderBlock or 0,x,z)
end

function Grid:neighboursCurrent(world)
    if not self.neighbours then return true end
    for id,saved in pairs(self.neighbours) do
        local def,blocks,ts=Grid.source(world,id)
        if ts~=saved.ts or def.width~=saved.w or def.height~=saved.h or def.borderBlock~=saved.border then return false end
        for index,raw in pairs(saved.blocks) do
            if (blocks[index] or 0)~=raw then return false end
        end
    end
    return true
end

-- Show a map without a renderer of its own as its floor, with solid cells
-- raised a little. Exits, water and counters stay at floor level.
local relief=6
function Grid.fallback(g)
    local Mesh,Parts=module("mesh"),module("parts")
    local base,front=Mesh.new(g.image),Mesh.new(g.image)
    Parts.at(base,nil,0,0):top(0,g.w*16,0,g.h*16,0,0,0,g.w*16,g.h*16,1)
    local function raised(x,z)
        local c=g:cell(x,z)
        return c and not c.warp and not c.walkable and not c.water and not c.counter
    end
    local ranges={}
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            if raised(x,z) then
                local p=Parts.at(front,nil,x,z)
                p:top(0,16,0,16,relief,0,0,16,16,1)
                local function side(dx,dz,a,b,c,d,light)
                    if raised(x+dx,z+dz) then return end
                    p:plane(p:pt(a,relief,b),p:pt(c,relief,d),p:pt(c,0,d),p:pt(a,0,b),
                        dx>0 and 15 or 0,dz>0 and 10 or 0,dx==0 and 16 or 1,dz>0 and relief or dz<0 and 1 or 16,light)
                end
                side(0,1,0,16,16,16,.95)
                side(0,-1,16,0,0,0,.8)
                side(-1,0,0,0,0,16,.86)
                side(1,0,16,16,16,0,.86)
            end
        end
        local count=#front.indices
        if count>(ranges[#ranges] and ranges[#ranges].endIndex or 0) then
            ranges[#ranges+1]={footPx=(z+1)*16,endIndex=count}
        end
    end
    return {base=base,front=front,ranges=ranges}
end
return Grid
