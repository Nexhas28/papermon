-- Both Five Island desks share the left-facing CRT. Only one has laptops on the right.
local _,module=...
local G,Mesh=module("geometry"),module("mesh")
local ink,grey,pearl=0x52526a,0x7b7b7b,0xb4b4a4
local white,ivory=0xffffff,0xe6e6e6
local gold=0xcd9c20
local Computers=module("deskcomputers")
local top=16.9
local pieces={}
local function add(shape,paint,x,y,z)
    pieces[#pieces+1]={shape,paint,{x,y,z}}
end

-- A closed slab with one-pixel alternating bands. Only the ruled insert
-- carries stripes. Keep the legs and front apron clear of the aisle.
local function insert()
    local s=G.new()
    local last
    for i=0,28 do
        local z=-1.24+36.48*i/28
        local row={}
        for j,q in ipairs({{3,0},{29,0},{29,1.3},{3,1.3}}) do
            row[j]=s:vertex({q[1],q[2],z})
        end
        if last then
            for j=1,4 do
                local k=j%4+1
                s:quad(last[j],last[k],row[k],row[j],j==3 and i%2==0 and "line" or "body")
            end
        else
            s:quad(row[4],row[3],row[2],row[1],"edge")
        end
        last=row
    end
    s:quad(last[1],last[2],last[3],last[4],"edge")
    return s
end
add(insert(),{body=ivory,line=white,edge=pearl},0,top-1.3,0)
local rail=G.extrude({{-1.5,0},{1.5,0},{1.5,2,"trim"},{.94,2.4,"stripe"},{-.94,2.4,"trim"},{-1.5,2}},38)
local leg=G.cutBox(3.55,9.96,3.55,{{.62,1.1,2.31,7.9,.18}})
for _,x in ipairs({1.5,30.5}) do
    add(rail,{body=ink,stripe=gold,front=grey,back=grey,trim=ink},x,top-2.34,17)
    for _,z in ipairs({.78,33.15}) do
        add(leg,{body=grey,front=ink,inset=pearl,reveal=grey},x<16 and 3.06 or 28.94,0,z)
    end
end
add(G.cutBox(31.8,1.4,37.88,{}),{body=ink,top=ink},16,top-2.7,17)
add(G.cutBox(30.2,4.52,36.64,{}),{body=grey,front=pearl,base=ink},16,9.68,17)
add(G.cutBox(29.76,.76,36.32,{}),ink,16,9.18,17)

local positions={13.82,29.03}
return function(p,withLaptops)
    p:support(2,2,top)
    p:localDepth(16,Mesh.indoorDepth/Mesh.viewDepth(p.g))
    p:foot(16,17,27,30,.52)
    for _,piece in ipairs(pieces) do p:shape(unpack(piece)) end
    Computers.crt(p,top,26.62)
    if not withLaptops then return end
    for i,z in ipairs(positions) do Computers.laptop(p,16,top,z,22,6+(i-1)*16) end
end
