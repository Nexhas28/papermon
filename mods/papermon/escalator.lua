-- The mesh samples each rail and tread at its fixed position in the room
-- atlas. The host can advance several of them between draws.
local Tiles=require("src.core.game3.tileset_native")
local Interactions=require("src.core.game3.scripting.interaction_scripts")
local World=require("src.core.game3.map")

local function frame(c,x,z,mid)
    local obj=c.object
    if not (obj and obj.escalator) then return false end
    local ids=obj.escalator[z-obj.top+1][x-obj.left+1]
    return type(ids)=="table" and (mid==ids[1] or mid==ids[2] or mid==ids[3])
end

return function(g)
    local l,ts=g.layout,g.sources.network
    if not g.whole or next(g.connections) or g.overlook or l.width>g.x1 or l.height>g.z1 then return false end
    if not (ts and ts.image) or (l.pair or g.def.pair)~=g.hostPrimary or Tiles._pairs[g.hostPrimary]~=ts then return false end
    local b=g.batches[ts]
    if not (b and b.positions) or (b.over==nil)~=(ts.overImage==nil) then return false end
    local behaviors=Interactions.behaviors[g.hostPrimary]
    local edits={}
    -- Check the entire snapshot before changing even one cached placement.
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            local mid,pair,void=World.worldMidAt(x,z,g.def)
            if (pair or g.hostPrimary)~=g.hostPrimary or void~=c.void or c.coll~=l:collAt(x,z)
                    or c.elev~=l:elevAt(x,z) or c.beh~=(behaviors and behaviors[mid] or 0) then return false end
            if mid~=c.mid then
                if not frame(c,x,z,mid) then return false end
                local old,new=Tiles.slotFor(ts,c.mid),Tiles.slotFor(ts,mid)
                local cells=b.positions[old]
                -- A shared stamp or a missing slot needs the normal builder.
                if not new or edits[new] or b.positions[new] or not cells or #cells~=2
                        or cells[1]~=(x-g.x0)*16 or cells[2]~=(z-g.z0)*16 then return false end
                edits[new]={c=c,mid=mid,old=old,x=x,z=z}
            end
        end
    end
    if not next(edits) then return false end
    for slot,edit in pairs(edits) do
        local obj=edit.c.object
        if obj.x==edit.x and obj.z==edit.z then obj.mid=edit.mid end
        edit.c.mid=edit.mid
        b.positions[slot],b.positions[edit.old]=b.positions[edit.old],nil
    end
    -- Keep both retained layers and the incremental atlas-flip positions
    -- in sync, including the material samples outside the room.
    b.under:clear()
    if b.over then b.over:clear() end
    for slot,cells in pairs(b.positions) do
        local base,over=Tiles.quad(ts,slot),b.over and Tiles.overQuad(ts,slot)
        for i=1,#cells,2 do
            b.under:add(base,cells[i],cells[i+1])
            if b.over then b.over:add(over,cells[i],cells[i+1]) end
        end
    end
    -- Replay the atlas once. The existing occlusion and glow maps still fit.
    g.revision,g.painted=l._revision,nil
    return true
end
