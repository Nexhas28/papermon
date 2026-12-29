-- Runs are crop-relative, half-open. An omitted row is opaque, an
-- explicitly empty run removes a row. The same runs drive floor and UV tests.
local Mask={}
local floor,min,max=math.floor,math.min,math.max
local function byLeft(a,b) return a[1]<b[1] end

function Mask.new(o)
    local a=o.art or {}
    local x,y=a.x or a[1] or 0,a.y or a[2] or 0
    local w,h=a.w or a[3] or o.w*16,a.h or a[4] or o.h*16
    if x<0 or y<0 or w<=0 or h<=0 or x+w>o.w*16 or y+h>o.h*16 then return end
    local rows={}
    for _,s in ipairs(a.spans or a[5] or {}) do
        local t,b,l,r=unpack(s)
        if t<0 or t>=b or b>h or l<0 or l>r or r>w then return end
        local run={l,r}
        for v=t,b-1 do
            local row=rows[v] or {}
            row[#row+1]=run
            rows[v]=row
        end
    end
    local full={{0,w}}
    local ink
    for v=0,h-1 do
        local row=rows[v] or full
        if #row>1 then table.sort(row,byLeft) end
        local last=0
        for _,run in ipairs(row) do
            if run[1]<last then return end
            if run[2]>run[1] then ink=true end
            last=run[2]
        end
        rows[v]=row
        -- Share equal consecutive rows so long slabs need just one quad.
        local prev=rows[v-1]
        if prev and #prev==#row then
            local equal=true
            for i,r in ipairs(row) do
                if r[1]~=prev[i][1] or r[2]~=prev[i][2] then equal=false break end
            end
            if equal then rows[v]=prev end
        end
    end
    if ink then return {x=o.x*16+x,y=o.z*16+y,w=w,h=h,rows=rows} end
end

function Mask.contains(m,x,y)
    local row=m.rows[floor(y)]
    if not row then return false end
    for _,r in ipairs(row) do
        if x>=r[1] and x<r[2] then return true end
    end
    return false
end

-- Check every texel permitted by each SampleRect, even on hidden faces.
local function extent(a,b,origin)
    local inset=min(.5,(b-a)*.5)
    return floor(a+inset-origin+1e-6),floor(b-inset-origin+1e-6)
end
-- Bevel triangles at the corner of Elm's bed and desktop span a
-- background texel in their bounding boxes. Pull the exposed edge in.
function Mask.trimEdges(m,mesh)
    local sx,sy=16/mesh.su,16/mesh.sv
    for _,v in ipairs(mesh.vertices) do
        local l,r=extent(v[13]*sx,v[15]*sx,m.x)
        local t,b=extent(v[14]*sy,v[16]*sy,m.y)
        if b>t and not (Mask.contains(m,l,b) and Mask.contains(m,r,b)) then
            v[16]=(m.y+b)/sy
            v[5]=min(v[5],v[16])
            b=b-1
        end
        if r>l and not (Mask.contains(m,l,t) and Mask.contains(m,l,b)) then
            v[13]=(m.x+l+1)/sx
            v[4]=max(v[4],v[13])
        end
        if r>l and not (Mask.contains(m,r,t) and Mask.contains(m,r,b)) then
            v[15]=(m.x+r)/sx
            v[4]=min(v[4],v[15])
        end
    end
end
function Mask.validUV(m,mesh)
    local sx,sy=16/mesh.su,16/mesh.sv
    for _,v in ipairs(mesh.vertices) do
        local l,r=extent(v[13]*sx,v[15]*sx,m.x)
        local t,b=extent(v[14]*sy,v[16]*sy,m.y)
        if l<0 or r>=m.w or t<0 or b>=m.h then return false end
        for y=t,b do
            local start=l
            for _,span in ipairs(m.rows[y]) do
                if span[1]<=start then start=max(start,span[2]) end
            end
            if start<=r then return false end
        end
    end
    return true
end

-- Partition one native cell into non-overlapping rectangles. Draw only the
-- lifted foreground using a donor swatch, leaving gaps and margins intact.
function Mask.partition(m,x,z,emit)
    local u,v=x*16,z*16
    local y=0
    while y<16 do
        local runs=m.rows[v+y-m.y]
        local bottom=y+1
        while bottom<16 and m.rows[v+bottom-m.y]==runs do bottom=bottom+1 end
        local left=0
        if runs then
            for _,r in ipairs(runs) do
                local a,b=max(0,m.x+r[1]-u),min(16,m.x+r[2]-u)
                if b>a then
                    if a>left then emit(left,y,a,bottom,false) end
                    emit(a,y,b,bottom,true)
                    left=b
                end
            end
        end
        if left<16 then emit(left,y,16,bottom,false) end
        y=bottom
    end
end

-- Exact floor quadrants, scoped to the tileset. The same bytes mean
-- different things elsewhere (notably 1 and 17 in gates vs. clinics).
-- Values are the clean repeating tile and optional half-open shadow rows
-- and columns. A terminal can share its solid cell with a patch of floor.
-- Retain machine feet and cabinet faces in the other half of a mixed cell.
local function pack4(t)
    local a,b,c,d=t[1],t[2],t[3],t[4]
    if a and b and c and d then return ((a*256+b)*256+c)*256+d end
end
local function compilePatterns(tbl)
    local out={}
    for set,entries in pairs(tbl) do
        local sub={}
        for k,v in pairs(entries) do
            local a,b,c,d=k:match("^(%d+),(%d+),(%d+),(%d+)$")
            sub[((tonumber(a)*256+tonumber(b))*256+tonumber(c))*256+tonumber(d)]=v
        end
        out[set]=sub
    end
    return out
end
local shadows=compilePatterns({
    [7]={["1,1,17,17"]={17},["1,1,32,33"]={17,0,8}},
    [8]={["17,17,1,1"]={1},["17,17,17,1"]={1},["17,1,17,1"]={1}},
    [13]={["151,151,135,135"]={135},["191,191,197,197"]={197,4,8}},
    [15]={["17,17,1,1"]={1},["81,81,82,82"]={82}},
    [18]={["17,17,32,32"]={32},["17,32,17,32"]={32},["17,17,17,32"]={32}},
    [19]={["35,35,4,4"]={4}},
    [21]={
        ["1,1,17,17"]={17},["17,216,17,17"]={17},["221,17,17,17"]={17},
        ["58,59,1,1"]={17,8,16},["58,59,130,130"]={129,8,16},["214,215,130,130"]={129,8,16},
        ["148,149,130,130"]={129,8,16},["36,36,130,130"]={129,8,16},
    },
    [22]={
        ["1,1,17,17"]={17},["1,17,1,17"]={17},["1,1,1,17"]={17},
        ["80,81,1,1"]={17,8,16},["37,37,48,48"]={48},
    },
})
local terminals=compilePatterns({
    [7]={["1,15,3,37"]={17,0,8,0,8},["15,1,15,17"]={17,0,8,8,16}},
    [21]={
        ["177,1,3,37"]={17,0,8,8,16},["1,177,3,37"]={17,0,8,0,8},
        ["182,1,151,17"]={17,0,8,8,16},["1,1,174,175"]={17,0,8},
    },
})
local matPattern=((27*256+27)*256+1)*256+1

-- Prefer repeated walkable floor on the same scanline. Neither a shadow
-- nor the red mat outside department-store elevators is a floor donor.
function Mask.swatches(g,claimed)
    local counts,choices={},{}
    local gw,gh=g.w,g.h
    local setId=g.tilesetId
    local rules=shadows[setId]
    local term=terminals[setId]
    local plain,marked={},{}
    for z=0,gh-1 do
        local rowKey=z*gw
        for x=0,gw-1 do
            local c=g:cell(x,z)
            if c and not (c.water or c.warp or c.ice or c.stair or c.door or c.caveExit) then
                local tile=c.tiles
                local key=rowKey+x
                local pattern=tile and pack4(tile)
                local wall=c.coll==7 and term
                local walk=c.coll==0 and c.walkable
                local strip=wall and wall[pattern] or walk and rules and rules[pattern]
                if strip then
                    marked[key]=strip
                elseif walk and not claimed[key] and not (setId==12 and pattern==matPattern) then
                    counts[c.signature]=(counts[c.signature] or 0)+1
                    choices[#choices+1]=c
                    if tile and tile[1]==tile[2] and tile[1]==tile[3] and tile[1]==tile[4] then
                        plain[tile[1]]=c
                    end
                end
            end
        end
    end
    local byRow={}
    for i=1,#choices do
        local c=choices[i]
        local row=byRow[c.z]
        if not row then row={};byRow[c.z]=row end
        local n=#row
        row[n+1]=c.x
        row[n+2]=16/counts[c.signature]
        row[n+3]=c
        row[n+4]=i
    end
    local function swatch(x,z)
        local mask=claimed[z*gw+x]
        if type(mask)=="table" and plain[mask.floorTile] then return plain[mask.floorTile] end
        local best,score,bestOrder=nil,math.huge,math.huge
        local maxDz=max(z,gh-1-z)
        for dz=0,maxDz do
            local base=dz*4
            if base>=score then break end
            local r1=byRow[z-dz]
            if r1 then
                for i=1,#r1,4 do
                    local dx=r1[i]-x
                    if dx<0 then dx=-dx end
                    local d=dx+base+r1[i+1]
                    if d<score or (d==score and r1[i+3]<bestOrder) then
                        best,score,bestOrder=r1[i+2],d,r1[i+3]
                    end
                end
            end
            if dz>0 then
                local r2=byRow[z+dz]
                if r2 then
                    for i=1,#r2,4 do
                        local dx=r2[i]-x
                        if dx<0 then dx=-dx end
                        local d=dx+base+r2[i+1]
                        if d<score or (d==score and r2[i+3]<bestOrder) then
                            best,score,bestOrder=r2[i+2],d,r2[i+3]
                        end
                    end
                end
            end
        end
        return best
    end
    local function clean(x,z)
        local strip=marked[z*gw+x]
        if strip then return plain[strip[1]],strip[2] or 0,strip[3] or 16,strip[4] or 0,strip[5] or 16 end
    end
    return swatch,clean
end
-- What the solid cells of each tileset are, by tile number. "void" is the
-- blank space around a room and "flat" is a drop, lava or hidden wall: both
-- stay on the floor. The rest name a solid and its painted face in rows.
-- Tiles after the bar belong to a face. A solid ends at the foot of one.
-- "ends" closes a solid that repeats down the map, such as a planter.
local solids={
    [5]={void="16",wall={13,"| 0 68 69"},shelf={24,"14 15 30 31 48-51"},bed={6,"42 43 84 85",ends="94 95"},
        seat={6,"40 55 56 63 78"},case={18,"32 33 64-67"},
        desk={6,"5 21 34 35 37-39 41 47 53 54 57-60 70 71 82 83 86 87"}},
    [6]={void="68",wall={13,"| 17"},desk={6,"21 28 29 34-37 50-53 64"},case={10,"6 7 22-25"},toy={3,"74 75 90 91"}},
    [7]={void="61",wall={13,"| 2"},booth={8,"13 14 22 23 54-57 70 71"},counter={8,"19 36 52 53"},
        shelf={24,"42 43 92-95"}},
    [8]={void="0",flat="46 47 52 68",wall={13,"| 16 23 53 92 93"},counter={8,"7-9 14 15 24 25 32 33 36 37"},
        bed={5,"5 6 56 57",ends="21 22"},case={18,"74 75 78 79"}},
    [9]={void="15"},
    [10]={flat="40 41 55 72 135-221",wall={13,"| 1 8 9 17 24 25 52"}},
    [11]={wall={13,"| 34"},counter={8,"26 27 64-66 76-78 80 82"},machine={10,"10 11 59 69 70 74 75 85 86 90",ends="91"},
        desk={6,"58 71-73 81 83 84"},seat={7,"35-37 87-89"},shelf={24,"40 41"},case={18,"22 23 94 95"}},
    [12]={flat="129 130 141-146 150 155 156 158 160-162 171 172 192 193 208 209",
        wall={13,"| 10 14 15 17 28 29 44 45 60 61 73"},shelf={24,"12 13 76-81 94 95"},
        rack={8,"38-41 54 55",ends="56 57"},
        seat={5,"34-37 50 51",ends="52 53 139 140"},counter={8,"24-26 30 42 43 46 47 59 62 63"},
        bed={5,"74 75 131-134 137 138",ends="8 9 147-149 167 168"}},
    [13]={wall={13,"41 57 73 84 89 156 157 199 208-215 | 18 69 85"},counter={8,"3 5 12 14 15 19-21 28 30 31"},
        rail={10,"128-134 144-150 192"},hut={16,"55 56 70-72 | 92 93"},desk={8,"42-47 58-61 94 95"},
        case={8,"6 7 22 23 38 39"}},
    [14]={void="45",wall={13,"| 2 6-9 22-24 38-40 81 135 136 151 152 196"},screen={16,"72-76 88-90 | 77 91-95"},
        counter={8,"14 20 21 30 31 61 64 65 132-134 148-150"},case={18,"50 51 180 181"}},
    [15]={void="0",flat="2 14 19 36 52 56 57 80 90-93",wall={16,"37-39 53-55 | 16 26 76 77"},
        block={4,"42 43 58 59"},bed={6,"7 8 62 63",ends="23 24"}},
    [16]={flat="15 80",wall={13,"| 17 71-74 78 79 87-90 94"},rail={8,"64 65"},shelf={24,"24 25 62 63"},
        rack={20,"6 7 22 23 32 33 39 40 48 49 55 56"},desk={6,"12 13 21 28 29 34-36 38 50-52 66 67 81"},
        panel={8,"43-45 59-61 75 91"}},
    [17]={void="49",flat="5 6 9-12 14 15 17 20-22 25-32 36-47",wall={29,"| 48 55 56 78 79 94 95"},rail={13,"8 24"},
        hedge={5,"2 3 18 19 33 61"},bush={6,"76 77 92 93"},bed={5,"80-83",ends="84 85"},
        counter={8,"68-71 128-131"},statue={20,"1 16 72 73 88-91"}},
    [18]={flat="64 66-69 80 82 83 93 128-137 139-146 156-162 210 211",wall={29,"| 176-183 192-198 201-208 221 222"},
        rail={8,"10 11 26 27"},rock={8,"70 71 86 87"},statue={10,"152-155"},block={5,"37-39 88 89"},
        shelf={24,"34-36 50-52 54 55 58"},counter={8,"7-9 23-25 48 49 53"}},
    [19]={void="1",wall={16,"5 6 17 21 22 34 37 38 50 51 74 75 94 95 | 2 3 16 18 32 33 48 49 76-78 90 91"},
        roof="5 6 21 22 37 38",
        desk={8,"9-12 20 25 26 28 44 53 59 60 64 65 68 69 80 81 128-130"},seat={6,"23 24 66 67 72 73 88 89"},
        shelf={24,"43 54"},case={18,"82 83 92 93"}},
    [21]={void="61",wall={29,"| 2 6 7 131 138 139 176 178"},counter={8,"12 19 22 23 36 52 53 148 149 198 199"},
        block={8,"142 143 146 150 151 166 167 182 183"}},
    [22]={flat="17 55 75 76 88-90",wall={13,"| 67-69 72-74 79-81 84 85 95"},
        counter={8,"8-13 22 24-29 40-43 53 56 57 129"},rack={8,"44-47 58-65"}},
    [23]={void="1",flat="3 10 11 26 27 70 71 86 87 94",wall={13,"49 65 | 17 32 33 64 72 73 88 89"},rock={8,"4 5 20 21"},
        statue={20,"18 19 34 35 38 39 50 51 54 55 66 67 76 90-92"}},
    -- 26 and 27 are daylight on the floor below an exit.
    [24]={flat="26 27",rock={8,"12 13 28 29"},block={6,"10 11 21 23 38"}},
    [27]={void="57",wall={13,"| 3 4 16 17 19 20 52 82 83"},glass={24,"32-35 41 42 48-51 64 65"},
        hedge={24,"68-73 128 129",ends="74 75 130 131"},counter={8,"5-9 21-23 36 76 77 86-90 140"},
        case={18,"58 59 62 63"}},
    [28]={void="1",wall={8,"3 5 12 13 | 4 19-21"},shelf={24,"26-29 64 66"},desk={8,"38 39 54 55 78-80 93-95"},
        statue={20,"9 25 48 49 69 70 85 86"}},
    [29]={wall={13,"| 82 83"}},
}
-- Cells that the majority of their tiles would misname, or that hold two
-- things. {name,top,bottom,left,right} is the painted part of the solid.
-- With a top edge there is still wall above and behind it.
local mixed=compilePatterns({
    [5]={["0,0,64,65"]={"case",8}},
    [6]={["17,17,6,7"]={"case",8},["17,17,32,33"]={"case",8},["48,49,12,13"]={"case"}},
    [7]={["2,2,2,15"]={"counter",8,16,8,16},["2,2,15,2"]={"counter",8,16,0,8},
        ["1,15,3,37"]={"counter",0,8,8,16},["15,1,15,17"]={"counter",0,16,0,8}},
    [8]={["92,93,8,9"]={"counter",8},["92,93,72,73"]={"case",8}},
    [11]={["10,11,26,27"]={"machine"},["65,66,81,82"]={"desk"},["64,65,80,81"]={"desk"},
        ["34,34,64,66"]={"counter",8},["34,34,92,93"]={"case",8}},
    [12]={["14,15,42,43"]={"counter",8},["58,58,12,13"]={"counter"},["62,63,12,13"]={"counter"}},
    [13]={["69,85,14,15"]={"counter",8},["92,18,92,18"]={"hut"},["18,93,18,93"]={"hut"},["54,55,70,71"]={"desk"},
        ["71,72,87,88"]={"desk"},["70,71,86,87"]={"desk"}},
    [14]={["2,2,4,5"]={"counter",8},["2,2,149,150"]={"counter",8},["2,2,164,165"]={"case",8}},
    [16]={["17,17,35,36"]={"shelf",8}},
    [19]={["2,3,9,10"]={"desk",8},["16,16,10,12"]={"desk",8},["19,62,54,43"]={"shelf",4},["54,43,59,60"]={"shelf"},
        ["2,3,45,61"]={"case",8},["16,16,84,85"]={"seat",8}},
    [21]={
        -- The arms of the counter around the booth, and its ends by the grille.
        ["177,180,177,150"]={"counter",0,16,0,8},["177,82,177,82"]={"counter",0,16,0,8},
        ["177,82,177,14"]={"counter",0,16,0,8},["135,177,182,177"]={"counter",0,16,8,16},
        ["182,177,151,177"]={"counter",0,16,8,16},["52,183,36,183"]={"counter",0,16,0,8},
        ["182,52,182,36"]={"counter",0,16,8,16},["163,177,3,37"]={"counter",0,8,8,16},
        ["2,2,177,2"]={"counter",8,16,0,8},["177,1,3,37"]={"counter",0,8,0,8},
        ["2,131,2,177"]={"counter",8,16,8,16},["1,177,3,37"]={"counter",0,8,8,16},
        -- The panes behind the desks end halfway down.
        ["176,178,52,52"]={"counter",8}},
    [22]={["64,17,46,65"]={"rack",8},["17,59,58,45"]={"rack",8}},
    [27]={["1,138,1,139"]={"glass",0,16,8,16},["66,138,66,139"]={"glass",0,16,8,16},["17,17,46,47"]={"case",8},
        ["17,17,48,49"]={"glass",8},["32,33,37,38"]={"glass"},["32,33,7,6"]={"glass"}},
    [28]={["4,4,78,79"]={"desk",8},["4,4,64,65"]={"desk",8}},
})

-- Doors drawn upright in an inner wall, whatever their collision says.
local doors=compilePatterns({[13]={["32,33,48,49"]=true},
    [15]={["72,73,74,75"]=true},[18]={["184,185,188,189"]=true,["186,187,190,191"]=true},
    [19]={["14,15,30,31"]=true}})
function Mask.door(set,c)
    return c.door or doors[set] and c.tiles and doors[set][pack4(c.tiles)] or false
end
-- The roof hut and the low table share the tiles of their tops.
function Mask.hut(set,c) return set==13 and c.tiles and (c.tiles[1]==92 or c.tiles[2]==93) or false end

local function each(list,emit)
    local face=false
    for word in (list or ""):gmatch("%S+") do
        if word=="|" then face=true else
            local a,b=word:match("^(%d+)%-?(%d*)$")
            for tile=tonumber(a),tonumber(b~="" and b or a) do emit(tile,face) end
        end
    end
end
local index={}
local function tilesOf(set)
    if index[set] then return index[set] end
    local out={kinds={}}
    for name,spec in pairs(solids[set] or {}) do
        if type(spec)=="string" then
            each(spec,function(tile)
                out[tile]=out[tile] or {name=name}
                if name=="roof" then out[tile].roof=true end
            end)
        end
    end
    for name,spec in pairs(solids[set] or {}) do
        if type(spec)=="table" then
            local kind={name=name,rows=spec[1]}
            out.kinds[name]=kind
            each(spec[2],function(tile,face)
                local roof=out[tile] and out[tile].roof
                out[tile]={name=name,kind=kind,ends=face,roof=roof}
            end)
            each(spec.ends,function(tile) out[tile]={name=name,kind=kind,ends=true} end)
        end
    end
    index[set]=out
    return out
end

local wall,object={name="wall",rows=13},{name="object",rows=4}
local counter={name="counter",rows=8}
local VOID,FLAT={name="void"},{name="flat"}
local votes,voteKeys={},{}
-- Returns the kind, whether a face ends here, and the painted part if it
-- isn't the whole cell. A kind without rows lies on the floor.
function Mask.solid(set,c,edge,hut)
    local tiles=c.tiles
    local known=tilesOf(set)
    if not tiles then return edge and wall or c.counter and counter or object,true end
    local setMixed=mixed[set]
    local part=setMixed and setMixed[pack4(tiles)]
    if part and hut and part[1]=="desk" then part=nil end
    if part then return known.kinds[part[1]],part[1]=="hut" or part[3]==8,part end
    local best,score,nkeys=nil,0,0
    local blank=true
    for i=1,#tiles do
        local entry=known[tiles[i]]
        blank=blank and entry and entry.name=="void"
        if entry and entry.name~="void" then
            local name=entry.name
            -- The lower half holds the face, so it settles a draw.
            local v=votes[name]
            if not v then
                nkeys=nkeys+1
                voteKeys[nkeys]=name
                v=0
            end
            v=v+(i>2 and 1.1 or 1)
            votes[name]=v
            if v>score then best,score=entry,v end
        end
    end
    for i=1,nkeys do votes[voteKeys[i]]=nil end
    if blank then return VOID end
    if not best then return edge and wall or c.counter and counter or object,edge end
    -- The brick course along the top of a pit room is its back wall.
    if best.name=="flat" and not (edge and (set==10 or set==15 and tiles[1]==57)) then return FLAT end
    if best.name=="flat" then return wall,true end
    if set==13 and (best.name=="hut" or best.name=="desk") then
        best=known[hut and 55 or 42]
    end
    local low=known[tiles[3]]
    local roof=false
    for i=1,#tiles do
        local e=known[tiles[i]]
        if e and e.roof then roof=true break end
    end
    return best.kind,low and low.kind==best.kind and low.ends or false,nil,roof
end
return Mask
