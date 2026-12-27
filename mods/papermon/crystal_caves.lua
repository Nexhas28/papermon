local _,module=...
local Mesh=module("mesh")
local Rocks=module("crystal_rocks")
local Ruins=module("crystal_ruins")
local Objects=module("catalogue_objects_b")
local slope=Mesh.caveDepth/Mesh.caveRise
local Caves={}

local function ground(px) return px end

-- The grid already resolves Flash and supplies palette-baked art. No
-- second light state, painted shadows or extra highlights on a dark map.
function Caves.build(g)
    local base,front=Mesh.new(g.image),Mesh.new(g.image)
    local id=g.tilesetId
    local ruins=id==26 or (id>=32 and id<=36)
    local height=ruins and Ruins.height or Rocks.height
    local rows,statues,ranges={[-1]={},[g.h]={}},{},{}
    for z=0,g.h-1 do
        local row={}
        rows[z],statues[z]=row,{}
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            if Rocks.solid(c) then row[x]=c end
        end
    end
    local plaques,scripts={},{}
    local plain
    if ruins then
        for z=0,g.h-1 do
            for x=0,g.w-1 do
                local c=g:cell(x,z)
                if c and c.coll==0 and c.walkable and not c.warp then plain=plain or c end
            end
            for x,c in pairs(rows[z]) do
                local t,e=c.tiles,rows[z][x+1]
                if t[3]==71 and t[4]==72 and e and e.tiles[3]==73 and e.tiles[4]==74 then plaques[z*g.w+x]=true end
                if t[3]==35 and t[4]==75 then scripts[z*g.w+x]=true end
            end
        end
        for key in pairs(plaques) do
            local x,z=key%g.w,math.floor(key/g.w)
            rows[z][x],rows[z][x+1]=nil,nil
            statues[z][x],statues[z][x+1]="plaques","blank"
        end
        for z=0,g.h-1 do
            for x,c in pairs(rows[z]) do
                if Ruins.statue(c,rows[z+1][x]) then
                    statues[z][x],statues[z+1][x]="head","foot"
                    rows[z][x],rows[z+1][x]=nil,nil
                elseif height(g,c)==0 then
                    rows[z][x]=nil
                end
            end
        end
    end
    for z=0,g.h-1 do
        local row=rows[z]
        local start=#front.indices
        for x=0,g.w-1 do
            local c=row[x]
            if c then
                local north,south=rows[z-1][x],rows[z+1][x]
                row[x]={back=north and north.top or 0,top=height(g,c,row[x-1],row[x+1],north,south),drop=not south}
            elseif statues[z][x] then
                local kind=statues[z][x]
                if plain then front:quad({x,0,z},{x+1,0,z},{x+1,0,z+1},{x,0,z+1},plain.x,plain.z,1,1,1) end
                if kind=="foot" then Objects.place(front,"ruins_statue",x,z-1,slope)
                elseif kind=="plaques" then Objects.place(front,"ruins_plaques",x,z,slope) end
            else
                -- Includes floors under moving host OBJ boulders.
                base:floor(x,z,1,1,0)
            end
        end
        for x=0,g.w-1 do
            if row[x] then Rocks.draw(front,x,z,row) end
            if scripts[z*g.w+x] then Objects.place(front,"ruins_script",x,z,slope,.5) end
        end
        if #front.indices>start then ranges[#ranges+1]={footPx=(z+1)*16,endIndex=#front.indices} end
    end
    return {base=base,front=front,ranges=ranges,ground=ground,camera="follow",edge=g.dark and "dark" or "cave"}
end
return Caves
