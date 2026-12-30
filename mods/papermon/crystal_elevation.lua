-- Crystal encodes stairs in the tiles, not in the collision byte. In
-- particular, LADDER changes maps, while these staircases are plain FLOOR.
-- PotatoVoxel's Gen 2 cave profile uses a 16px course and 6px hop lip.
local Elevation={rise=16,lip=6,fall=32}
local function stairs(c,ice)
    if not c or c.coll~=0 then return false end
    local t=c.tiles
    if ice then return t[1]==174 and t[2]==175 and t[3]==190 and t[4]==191 end
    return t[1]==54 and t[2]==55 and t[3]==54 and t[4]==55
end

-- Land and pools share a datum at the shoreline. Link the two ends of
-- each flight and each waterfall before walking the connected surfaces.
-- Walking north across a flight adds a course, south subtracts one. This
-- also handles consecutive flights with identical art on every landing.
function Elevation.map(g)
    local w,ice=g.w,g.tilesetId==29
    local heights,steps,links,falls={},{},{},{}
    local function connect(x,z,last,rise)
        local north,south=g:cell(x,z-1),g:cell(x,last)
        if north and south then
            links[z*w+x]={north=north,south=south,rise=rise}
            links[(last-1)*w+x]=links[z*w+x]
        end
    end
    for z=0,g.h-1 do
        for x=0,w-1 do
            local c,k=g:cell(x,z),z*w+x
            if stairs(c,ice) then
                steps[k]=true
                connect(x,z,z+1,Elevation.rise)
            elseif c and c.waterfall and not falls[k] then
                local last=z
                repeat
                    falls[last*w+x]=true
                    last=last+1
                    c=g:cell(x,last)
                until not c or not c.waterfall
                connect(x,z,last,Elevation.fall)
            end
        end
    end

    local function fill(first)
        local queue,base={first},0
        heights[first.z*w+first.x]=0
        local function visit(c,y,dz)
            if not c then return end
            local k=c.z*w+c.x
            if dz and links[k] then
                local edge=links[k]
                c=dz<0 and edge.north or edge.south
                y=y-dz*edge.rise
                k=c.z*w+c.x
            end
            if heights[k] or steps[k] or falls[k] or c.pit or not (c.walkable or c.water) then return end
            if c.caveExit and dz~=-1 or c.coll==0xb2 and dz==1 then return end
            heights[k]=y
            queue[#queue+1]=c
        end
        local i=1
        while i<=#queue do
            local c=queue[i]
            i=i+1
            local x,z=c.x,c.z
            local y=heights[z*w+x]
            -- UP_WALL only blocks the north edge. A cave entrance opens
            -- onto the path below it. An unbroken header shelf has no rim.
            local shelf=c.coll==0xb2 or z==0 and not c.water and
                (not ice and c.tiles[1]==22 or ice and g.border==9)
            base=math.max(base,(shelf and Elevation.rise or 0)-y)
            if not c.caveExit then
                visit(g:cell(x-1,z),y)
                visit(g:cell(x+1,z),y)
                if c.coll~=0xb2 then visit(g:cell(x,z-1),y,-1) end
            end
            visit(g:cell(x,z+1),y,1)
        end
        for _,c in ipairs(queue) do
            local k=c.z*w+c.x
            heights[k]=heights[k]+base
        end
    end
    for k=0,w*g.h-1 do
        local c=g:cell(k%w,math.floor(k/w))
        if c and not heights[k] and not steps[k] and not falls[k] and not c.pit
            and (c.walkable or c.water) then fill(c) end
    end

    -- Divide the drop over the whole run, keeping shared edges identical.
    for k in pairs(falls) do
        if not falls[k-w] then
            local last=k+w
            while falls[last] do last=last+w end
            local bottom=heights[last] or 0
            local top=heights[k-w] or (heights[last] and bottom+Elevation.fall or bottom)
            local delta=(bottom-top)*w/(last-k)
            for i=k,last-w,w do
                local j=(i-k)/w
                falls[i]={top+delta*j,top+delta*(j+1)}
                heights[i]=top+delta*(j+.5)
            end
        end
    end
    -- Resolve the four steps from the two dry landing heights. A block
    -- edit can leave a stair drawing with no flight behind it.
    for k in pairs(steps) do
        local top,bottom=heights[k-w],heights[k+w]
        if top and bottom and top>bottom then
            steps[k]={top=top,bottom=bottom,rise=(top-bottom)/4}
        else
            steps[k]=nil
            heights[k]=bottom or top or 0
        end
    end
    return heights,steps,falls
end
return Elevation
