-- Low, walkable stone bowls. Keep the four quadrants of each bowl
-- on the same height field, including at a streaming boundary.
local C={}
local floor=math.floor
local motif={{0x2d5,0x2d6},{0x2dd,0x2de}}

-- Cross sections at two-pixel intervals, read north to south.
-- 2 is the path, 0 the hollow, 6 the broken crest. The dark front
-- stones run further down the bank than the pale rim at the back.
local profile={
    "22222222222222222",
    "22222345554322222",
    "22224566566542222",
    "22245533333554222",
    "22465311111356422",
    "23553110001135532",
    "24652100000125532",
    "23542100000125542",
    "22453100000135432",
    "22463111011136422",
    "23454321112345432",
    "22456543334565422",
    "22344556565544322",
    "22233445554433222",
    "22222342334222222",
    "22222232223222222",
    "22222222222222222",
}
local path=string.byte("2")
local function height(i,j)
    return (profile[j+1]:byte(i+1)-path)/16
end

-- Barycentric interpolation on the very same diagonal as the mesh.
-- The plateau under the bowl is handled by the normal walking surface.
local function offset(g,x,z)
    local c=g:at(floor(x),floor(z))
    if not (c and c.crater) then return 0 end
    local u,v=(x-c.crater.x)*8,(z-c.crater.z)*8
    local i,j=floor(u),floor(v)
    local s,t=u-i,v-j
    local a,b=height(i,j),height(i+1,j+1)
    if s>=t then return (1-s)*a+(s-t)*height(i+1,j)+t*b end
    return (1-t)*a+(t-s)*height(i,j+1)+s*b
end

local quadrants={}
for j,row in ipairs(motif) do for i,id in ipairs(row) do
    quadrants[id]={x=i-1,z=j-1}
end end
function C.plan(g,x,z,c)
    local q=quadrants[c.mid]
    if not q or c.pair~="general__rom_082d4bfc" or c.coll~=0x2b then return end
    local l,t=x-q.x,z-q.z
    for j,row in ipairs(motif) do for i,id in ipairs(row) do
        local u,v=l+i-1,t+j-1
        local n=g:at(u,v)
        if n then
            if n.mid~=id or n.pair~=c.pair or n.void or n.coll~=c.coll or n.beh~=c.beh then return end
        elseif not c.layout or c.layout:midAt(u,v)~=id or c.layout:collAt(u,v)~=c.coll then return end
    end end
    c.crater={x=l,z=t}
    c.form="crater"
    g.groundOffset=offset
    return true
end

function C.draw(m,x,z,c,light)
    local region={x,z,x+1,z+1}
    local u,v=8*(x-c.crater.x),8*(z-c.crater.z)
    local function face(a,b,d)
        m:tri(a,b,d,a[1],a[3],b[1],b[3],d[1],d[3],light,nil,0,region)
    end
    local last={}
    for j=0,8 do
        local row={}
        for i=0,8 do
            row[i]={x+i/8,height(u+i,v+j),z+j/8}
            if i>0 and j>0 then
                face(last[i-1],last[i],row[i])
                face(last[i-1],row[i],row[i-1])
            end
        end
        last=row
    end
end
return C
