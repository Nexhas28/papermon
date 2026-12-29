-- A world-aligned sun map is valid while the camera remains inside its guard band.
local Sunmap={}

-- Diffuse office lighting softens tall partitions. Two overlapping
-- kernels avoid stripes from sparse taps, without blurring the floor
-- texture or the separate contact stamps. Steps are in map cells.
function Sunmap.floorFilter(grid,extent)
    if grid.officeWall then return .112/extent,.193/extent,.48 end
    return .062/extent,nil,0
end

-- A narrow blur on an equal-size mask only reaches texels 0, 1 and 2
-- on each side. Fold the centre contributions into the middle sample
-- and combine texels 1 and 2 in a single linear lookup per side.
function Sunmap.maskFilter(step,size)
    local inner,outer=step*size*1.384615,step*size*3.230769
    if outer<=0 or outer>2 then return step end
    local side=.316216*inner+.070270*math.min(1,outer)
    local second=.070270*math.max(0,outer-1)
    return (1+second/side)/size,side
end

-- Keep the inactive shadow set only while its geometry can be reused.
-- A room and its outdoor district may both be live at the same time.
function Sunmap.prune(target,retains,release)
    if not target.maps or target.last and retains(target.last.grid) then return end
    release(target.maps)
    target.maps,target.last=nil,nil
end

function Sunmap.cached(last,grid,centre,slope,extent,margin)
    return last and last.grid==grid and last.extent==extent
        and last.slope[1]==slope[1] and last.slope[2]==slope[2]
        and math.abs(last.centre[1]-centre[1])<=margin and math.abs(last.centre[2]-centre[2])<=margin
end
function Sunmap.reusable(last,grid,now,centre,slope,extent)
    if not Sunmap.cached(last,grid,centre,slope,extent,.25) then return false end
    -- An atlas refresh can change caster alpha between the scheduled
    -- scenery updates. Never project the previous silhouette onto new art.
    if last.paintVersion~=grid.paintVersion then return false end
    if now-last.time<1/15 then return true end
    -- At the normal refresh boundary only an exact match is reusable.
    -- A small pan must still settle on the new texel-aligned centre.
    return grid.still and last.centre[1]==centre[1] and last.centre[2]==centre[2]
end

-- Bias the first shadow window toward the patch interior. Centering it
-- on a map entrance wastes half the coverage outside the town.
function Sunmap.origin(grid,centre,margin,texel,last)
    -- Once scrolling, keep a full margin ahead in either direction.
    if last and last.grid==grid then return centre end
    local reach=math.floor(margin*.65/texel)*texel
    local function axis(camera,mid)
        local delta=mid-camera
        if math.abs(delta)<=margin then return mid end
        return camera+(delta<0 and -reach or reach)
    end
    return {axis(centre[1],grid.cx),axis(centre[2],grid.cz)}
end

-- The compact actor pass follows the camera. Map its UVs back to the
-- stationary scenery texture at the same world units per texel.
function Sunmap.window(last,centre,scale,out)
    local offset=.5*(1-scale)
    local x=offset+(centre[1]-last.centre[1])/last.extent
    local y=offset+(centre[2]-last.centre[2])/last.extent
    if out then
        out[1],out[2],out[3]=x,y,scale
        return out
    end
    return {x,y,scale}
end
return Sunmap
