-- Shop, facility and rooftop furniture. Builders take the same arguments as
-- the venue set: geometry, cutout width, cutout height and mask. A painted
-- row is always height - lift - setback, so each plane keeps its own rows.
local _,module=...
local pixel=module("catalogue_geometry").pixel
local B,cut,samples={},{},{}
local M={builders=B,cutouts=cut,samples=samples}

-- Same band format as catalogue_cutouts. Bands may take in a shadow or a
-- corner in the wrong palette, which no part uses. That only clears the floor.
local function crop(x,y,w,h,bands)
    if not bands then return {x,y,w,h} end
    local spans={}
    for _,b in ipairs(bands) do
        for i=3,#b,2 do spans[#spans+1]={b[1],b[2],b[i],b[i+1]} end
    end
    return {x,y,w,h,spans}
end
-- A floor of "keep" leaves the painted rail beside the cutout alone. "open"
-- means the terrace has no wall behind the object.
local function add(key,family,variant,map,x,z,w,h,floor)
    samples[#samples+1]={key=key,family=family,variant=variant,map=map,x=x,z=z,w=w,h=h,
        builder="venue."..key,floor=floor}
end

-- Rows top..fold lie flat, rows fold..foot stand up. The front meets the
-- floor, or the surface at the given lift, on row foot.
local function block(g,x,X,top,fold,foot,lift,body)
    lift=lift or 0
    local near=g.rows-foot-lift
    g:box(x,X,lift,lift+foot-fold,near,near+fold-top,body or pixel(x,fold),{x,fold,X-x,foot-fold},
        {x,top,X-x,fold-top},body or {x,fold,1,foot-fold})
end
-- A top strip whose front is covered by the part before it.
local function slab(g,x,X,top,bottom,low,lift)
    local near=g.rows-lift-bottom
    g:box(x,X,low,lift,near,near+bottom-top,pixel(x,top),nil,{x,top,X-x,bottom-top})
end

-- An open cupboard. Every bay is set back by one row, and its last row is
-- the board in front of the goods. Bays are {left, right, top, bottom}.
local function shelf(g,w,h,o)
    local foot,edge=o.foot or h,o.edge or 0
    local ink,body=pixel(0,o.top+1),pixel(o.body[1],o.body[2])
    local row=o.top
    local function board(b)
        if row==b then return end
        g:box(0,w,h-b,h-row,0,1,body,{0,row,w,b-row},{0,row-1,w,1},{0,row,1,b-row})
        -- Leave the carcass one course lower when only the rim is drawn.
        if row>1 then
            local side={0,row,1,b-row}
            if row==o.top then
                g:box(0,w,h-b,h-row,1,o.depth-1,body,nil,{0,1,w,o.top-2},side)
                g:box(edge,w-edge,h-b,h-row,o.depth-1,o.depth,body,nil,{edge,0,w-2*edge,1},side)
            else
                g:box(0,w,h-b,h-row,1,o.depth,body,nil,nil,side)
            end
        end
    end
    for _,bay in ipairs(o.bays) do
        local x,X,t,b=unpack(bay)
        board(t)
        for _,p in ipairs({{0,x},{X,w}}) do
            g:box(p[1],p[2],h-b,h-t,0,1,body,{p[1],t,p[2]-p[1],b-t},nil,ink)
        end
        g:box(0,w,h-b,h-t,1,o.depth,body,{0,t-1,w,b-t},nil,ink)
        row=b
    end
    board(foot)
    for _,p in ipairs(o.feet or {}) do
        g:box(p[1],p[2],0,h-foot,0,3,ink,{p[1],foot,p[2]-p[1],h-foot})
        g:box(p[1],p[2],0,h-foot,o.depth-3,o.depth,ink)
    end
end

function B.mart_side_shelf(g,w,h)
    shelf(g,w,h,{top=8,foot=31,depth=8,body={1,1},bays={{2,14,10,14},{2,14,18,22}}})
    g:box(1,15,0,1,0,8,pixel(1,31),{1,31,14,1})
end
cut.mart_side_shelf=crop(0,0,16,32,{{31,32,1,15}})
add("mart_side_shelf","mart_shelf","checkout","AZALEA_MART",3,0,1,2)

-- The gift shop displays have no top. Keep their carcass one step lower.
function B.gift_shelf(g,w,h)
    shelf(g,w,h,{top=1,depth=2,body={0,7},bays={{2,30,2,7},{2,30,10,16},{2,30,17,23},{2,30,24,30}}})
    g:box(0,w,0,h-5,2,5,pixel(0,7))
end
cut.gift_shelf=crop(0,0,32,32)
add("gift_shelf","gift_shelf","wide","MAHOGANY_MART_1F",0,4,2,2)

function B.bike_shelf(g,w,h)
    shelf(g,w,h,{top=10,depth=10,body={2,2},bays={{2,30,11,16},{2,30,17,22},{2,30,23,29}}})
end
cut.bike_shelf=crop(0,0,32,32)
add("bike_shelf","bike_shop","shelf","GOLDENROD_BIKE_SHOP",0,0,2,2)

local fuji={{2,14,9,15},{2,14,17,23}}
function B.fuji_shelf(g,w,h)
    shelf(g,w,h,{top=8,foot=30,edge=1,depth=8,body={1,15},bays=fuji,feet={{0,3},{13,16}}})
end
B.fuji_shelf_right=function(g,w,h)
    shelf(g,w,h,{top=8,foot=30,edge=1,depth=8,body={1,15},bays={fuji[1],{2,10,17,23}},feet={{0,3},{13,16}}})
end
cut.fuji_shelf=crop(0,0,16,32,{{0,1,1,15}})
cut.fuji_shelf_right=cut.fuji_shelf
add("fuji_shelf","house_shelf","cupboard","MR_FUJIS_HOUSE",8,0,1,2)
add("fuji_shelf_right","house_shelf","side_door","MR_FUJIS_HOUSE",9,0,1,2)

function B.facility_shelf(g,w,h)
    shelf(g,w,h,{top=8,edge=1,depth=8,body={1,8},bays={{2,14,9,15},{2,14,17,23},{2,14,25,31}}})
end
cut.facility_shelf=crop(0,0,16,32,{{0,1,1,15}})
add("facility_shelf","facility_shelf","open","POWER_PLANT",1,0,1,2)

function B.rocket_shelf(g,w,h)
    shelf(g,w,h,{top=8,depth=8,body={2,8},bays={{2,14,9,15},{2,14,17,23}}})
end
cut.rocket_shelf=crop(0,0,16,32)
add("rocket_shelf","facility_shelf","drawers","TEAM_ROCKET_BASE_B1F",20,10,1,2)

-- Bicycles are traced per row as {left, right, ...}. The upper pixel of each
-- column faces up, which leaves a frame one row thick with no extra outline.
local function upright(g,rows,x0,y0,foot,ink)
    local columns,first,last={},math.huge,0
    for v,runs in pairs(rows) do
        for i=1,#runs,2 do
            for x=runs[i],runs[i+1]-1 do
                columns[x]=columns[x] or {}
                columns[x][v]=true
            end
        end
        first,last=math.min(first,v),math.max(last,v)
    end
    local open={}
    local near=g.rows-foot-y0
    local function close(key,X)
        local x,t,b=unpack(open[key])
        open[key]=nil
        -- A single pixel on the floor has only a front.
        if t==foot-1 then
            g:box(x0+x,x0+X,0,1,near,near+.4,ink,{x0+x,y0+t,X-x,1})
            return
        end
        local lift=foot-t-1
        local low=b-t>1 and foot-b or lift-.4
        g:box(x0+x,x0+X,low,lift,near,near+1,ink,b-t>1 and {x0+x,y0+t+1,X-x,b-t-1} or nil,{x0+x,y0+t,X-x,1})
    end
    for x=0,65 do
        local now={}
        local v=first
        while v<=last do
            if columns[x] and columns[x][v] then
                local t=v
                while columns[x][v] do v=v+1 end
                now[t*100+v]={x,t,v}
            end
            v=v+1
        end
        for key in pairs(open) do if not now[key] then close(key,x) end end
        for key,run in pairs(now) do if not open[key] then open[key]=run end end
    end
end
local side={[0]={19,21},{19,21},{19,22},{12,16,20,23},{11,17,20,23},{5,9,11,16,19,25},{3,11,12,27},
    {2,12,13,14,18,28},{2,12,14,15,17,28},{2,12,14,28},{2,16,18,28},{2,12,14,15,18,28},
    {3,11,14,15,19,27},{5,9,13,15,20,25}}
local angled={[0]={3,4,7,10,13,14},{2,14},{2,15},{1,16},{2,15},{1,15},{1,11,12,15},{1,6,7,10},{6,13},{5,14},
    {5,14},{4,13},{2,13},{2,13},{2,12},{3,12},{6,12},{7,11}}
-- The room ends across the row of bicycles in the window.
local window={[0]={5,20,21,30},{4,15,18,30},{4,30},{4,14,15,30},{4,14,15,30},{4,14,17,18,20,30},
    {5,14,16,18,20,29},{7,12,22,27}}

function B.bike(g) upright(g,side,-2,0,14,pixel(17,0)) end
-- Rows 11 to 13 also hold the shadow between the wheels.
local function bands(list,rows,x,y)
    for v,runs in pairs(rows) do
        local b={y+v,y+v+1}
        for i,n in ipairs(runs) do b[i+2]=x+n end
        list[#list+1]=b
    end
end
local spans={{12,13,1,25},{13,14,3,23}}
for v=0,11 do bands(spans,{[v]=side[v]},-2,0) end
cut.bike=crop(2,0,26,14,spans)
add("bike","bicycle","side","GOLDENROD_BIKE_SHOP",0,2,2,1)

function B.bike_window(g)
    for _,x in ipairs({-1,31}) do upright(g,window,x,0,8,pixel(x+5,0)) end
    for _,x in ipairs({-1,31,47}) do upright(g,angled,x,14,18,pixel(x+3,14)) end
end
do
    local list={{8,14,0,0}}
    for _,x in ipairs({-1,31}) do bands(list,window,x,0) end
    for _,x in ipairs({-1,31,47}) do bands(list,angled,x,14) end
    -- One band per row, with its runs in order.
    local rows,merged={},{list[1]}
    for i=2,#list do
        local b=list[i]
        rows[b[1]]=rows[b[1]] or {}
        for j=3,#b,2 do table.insert(rows[b[1]],{b[j],b[j+1]}) end
    end
    for v=0,31 do
        if rows[v] then
            table.sort(rows[v],function(a,b) return a[1]<b[1] end)
            local b={v,v+1}
            for _,r in ipairs(rows[v]) do b[#b+1],b[#b+2]=r[1],r[2] end
            merged[#merged+1]=b
        end
    end
    cut.bike_window=crop(1,0,63,32,merged)
end
add("bike_window","bicycle","window","GOLDENROD_BIKE_SHOP",2,0,4,2)

-- Row 0 is a pale seam in the floor, so nothing uses it.
-- Foliage stands two rows above the trough and the blooms one above that.
local function planter(g,h,blooms)
    local fold=h-8
    local wood=pixel(2,fold+1)
    g:box(1,15,0,1,0,fold-1,wood,{1,h-1,14,1})
    g:box(0,16,1,8,0,fold-2,wood,{0,fold,16,7},{0,2,16,fold-2},{0,fold,1,7})
    g:box(1,15,1,8,fold-2,fold-1,wood,nil,{1,1,14,1})
    block(g,1,15,2,fold-2,fold,8,pixel(10,4))
    for _,b in ipairs(blooms) do
        local x,X,t,foot=unpack(b)
        block(g,x,x+1,t+1,foot-2,foot-1,10)
        block(g,x+1,X-1,t,foot-1,foot,10)
        block(g,X-1,X,t+1,foot-2,foot-1,10)
    end
end
function B.flower_box(g,_,h) planter(g,h,{{2,8,2,6}}) end
function B.flower_box_long(g,_,h) planter(g,h,{{2,8,2,7},{9,15,8,15},{9,15,16,22}}) end
cut.flower_box=crop(0,0,16,16)
cut.flower_box_long=crop(0,0,16,32)
add("flower_box","flower_box","single","GOLDENROD_FLOWER_SHOP",0,2,1,1)
add("flower_box_long","flower_box","long","GOLDENROD_FLOWER_SHOP",7,2,1,2)

-- Turbines lie across the hall. Follow the casing round in four flat faces,
-- given as lift and setback at the painted rows below.
local arc={[0]={16,16},[8]={16,8},[16]={13,3},[24]={8,0},[32]={0,0}}
local function around(row)
    local a=math.min(24,math.floor(row/8)*8)
    local p,q,t=arc[a],arc[a+8],(row-a)/8
    return {p[1]+(q[1]-p[1])*t,p[2]+(q[2]-p[2])*t}
end
-- A closed band wrapped on the casing. Pushing it out along the view keeps
-- every row in place. Without a push this is the solid core itself.
local function wrap(g,x,X,top,first,last,push,ink,plain)
    local line={around(first)}
    for row=8,24,8 do if row>first and row<last then line[#line+1]=around(row) end end
    line[#line+1]=around(last)
    local base=g.rows-top-32
    local left,right,paint={},{},{}
    local art=plain and ink or {x,top+first,X-x,last-first}
    local function put(p,by)
        left[#left+1]=g:point(x,p[1]+by,base+p[2]-by)
        right[#right+1]=g:point(X,p[1]+by,base+p[2]-by)
        paint[#paint+1]=ink
    end
    for i,p in ipairs(line) do
        put(p,push)
        if i<#line then paint[i]=art end
    end
    if push==0 then
        put({0,16},0)
        g:cap(left,ink)
        g:cap(right,ink,true)
    else
        -- Bed raised plates into the casing, clear of the belt beside them.
        for i=#line,1,-1 do put(line[i],last<32 and -.2 or 0) end
        local n=#left
        for i=1,#line-1 do
            g:cap({left[i],left[i+1],left[n-i],left[n+1-i]},ink)
            g:cap({right[i],right[i+1],right[n-i],right[n+1-i]},ink,true)
        end
    end
    g:join(left,right,paint)
end
-- One letter per eight columns. a and b are the two plain casing rings, c and
-- d the halves of a control panel, e a panel cut short, g a belt, w a winding.
local function turbines(layout)
    return function(g,w,h)
        local ink=pixel(0,0)
        for top=0,h-32,32 do
            wrap(g,0,w,top,0,32,0,ink,true)
            for i=1,#layout do
                local x,kind=i*8-8,layout:sub(i,i)
                if kind=="g" then wrap(g,x,x+8,top,0,32,.4,ink)
                elseif kind=="w" then wrap(g,x,x+8,top,2,31,.7,ink)
                else
                    local panel=kind=="c" or kind=="d" or kind=="e"
                    wrap(g,x+1,x+7,top,1,panel and 16 or 31,1,ink)
                    if kind=="c" then wrap(g,x+1,x+15,top,16,31,1.6,ink)
                    elseif kind=="e" then wrap(g,x+1,x+8,top,16,31,1.6,ink) end
                end
            end
        end
    end
end
B.plant_turbines=turbines("cdgecdgeagaw")
B.plant_turbines_front=turbines("agawcdgeagaw")
B.rocket_turbines=turbines("cdgcdgcdagaw")
cut.plant_turbines=crop(0,0,96,64)
cut.plant_turbines_front=cut.plant_turbines
cut.rocket_turbines=crop(0,0,96,96)
add("plant_turbines","turbine","plant_north","POWER_PLANT",12,6,6,4)
add("plant_turbines_front","turbine","plant_south","POWER_PLANT",12,12,6,4)
add("rocket_turbines","turbine","rocket","TEAM_ROCKET_BASE_B2F",12,4,6,6)

-- The security cameras. The figure stands at the back of its pedestal.
function B.rocket_statue(g)
    local stone,shade=pixel(6,27),pixel(0,3)
    g:box(2,14,0,1,0,7,stone,{2,31,12,1})
    g:box(1,15,1,2,0,8,stone,{1,30,14,1})
    g:box(0,16,2,13,0,3,stone,{0,19,16,11},{0,16,16,3},{0,19,1,11})
    g:box(0,16,2,13,3,8,stone,nil,nil,{15,19,1,11})
    g:box(0,16,13,28,3,4,shade,{0,1,16,15},{0,0,16,1},{0,1,1,15})
    g:box(0,16,13,25,4,7,shade)
end
cut.rocket_statue=crop(0,0,16,32,{{30,31,1,15},{31,32,2,14}})
add("rocket_statue","rocket_statue","camera","TEAM_ROCKET_BASE_B1F",6,0,1,2)

-- The front steps in under the seat. The back stands behind it, and its
-- corners round off over the last three rows.
function B.couch(g)
    local blue=pixel(8,9)
    g:box(3,29,0,1,0,7,blue,{3,15,26,1})
    g:box(2,30,1,2,0,7,blue,{2,14,28,1})
    g:box(4,28,2,3,0,6,blue,{4,13,24,1},{4,7,24,6})
    for _,x in ipairs({0,28}) do
        local l,r=math.max(x,1),math.min(x+4,31)
        g:box(l,r,2,3,0,6,blue,{l,13,r-l,1})
        g:box(l,r,3,4,5,6,blue)
        g:box(x,x+4,3,5,0,5,blue,{x,11,4,2},{x,6,4,5},{x,11,1,2})
    end
    for _,x in ipairs({1,30}) do g:box(x,x+1,4,7,6,6.4,blue,{x,3,1,3}) end
    g:box(2,30,2,7,6,7,blue,{2,3,28,5},{2,2,28,1})
    g:box(3,29,2,7,7,8,blue,nil,{3,1,26,1})
    g:box(4,28,2,7,8,9,blue,nil,{4,0,24,1})
end
cut.couch=crop(0,0,32,16,{{0,1,4,28},{1,2,3,29},{2,3,2,30},{3,6,1,31},{13,14,1,31},{14,15,2,30},{15,16,3,29}})
add("couch","couch","blue","SILPH_CO_1F",8,2,2,1)

-- Twin tubes with a wide lens, on a post set into the middle of its base.
function B.binoculars(g)
    local ink=pixel(2,1)
    block(g,1,10,9,12,16)
    slab(g,2,9,8,9,0,4)
    g:box(4,8,4,7,2,4,ink,{4,7,4,3})
    g:box(1,8,7,10,2,5,ink,{1,4,7,3},{1,1,7,3})
    g:box(0,1,8,10,2,4,ink,{0,4,1,2},{0,2,1,2})
    g:box(8,12,7,11,2,5,ink,{8,3,4,4},{8,0,4,3})
end
cut.binoculars=crop(0,0,12,16,{{0,1,8,12},{1,2,1,12},{6,7,1,12},{7,8,4,8},{8,9,2,9},{9,16,1,10}})
add("binoculars","binoculars","rail","GOLDENROD_DEPT_STORE_ROOF",15,3,1,1,"keep")

-- Three machines face the terrace. A fourth beside them faces the corner.
function B.roof_vending(g)
    for i=0,2 do
        local x=10+i*10
        block(g,x,i==2 and 41 or x+10,0,5,18)
    end
    block(g,0,10,10,19,30)
    slab(g,1,9,9,10,0,11)
end
-- One stray corner pixel lies between the two rows of machines.
cut.roof_vending=crop(6,2,41,30,{{0,9,10,41},{9,10,1,9,10,41},{18,19,0,11},{19,30,0,10}})
add("roof_vending","rooftop","vending","GOLDENROD_DEPT_STORE_ROOF",1,0,3,2,"open")

-- Keep the rounded corner pixels out. They are painted in the table's own
-- colours, so the cutout still clears them from the paving.
function B.roof_table(g)
    local red,ink=pixel(1,27),pixel(0,2)
    slab(g,1,15,0,1,3,6)
    block(g,0,16,1,26,29,3)
    g:box(1,15,2,3,0,2,ink,{1,29,14,1})
    g:box(2,15,0,2,0,2,ink,{2,30,13,2})
    g:box(1,15,0,3,23,25,red)
end
cut.roof_table=crop(0,0,16,32)
add("roof_table","rooftop","table","GOLDENROD_DEPT_STORE_ROOF",1,2,1,2)

function B.roof_planter(g)
    block(g,0,32,0,8,16)
    block(g,3,29,1,6,8,8)
end
cut.roof_planter=crop(0,0,32,16)
add("roof_planter","rooftop","planter","GOLDENROD_DEPT_STORE_ROOF",4,6,2,1)

-- Only the railing round the skylight is raised. The glass stays level.
-- The spare columns and rows hold its shadow on the paving.
function B.skylight_rail(g)
    local ink=pixel(0,0)
    for _,t in ipairs({0,32}) do
        local near=34-t
        g:box(0,59,2.7,3,near,near+3,ink,nil,{0,t,59,3})
        for x=0,56,4 do g:box(x,x+3,0,2.7,near,near+1,ink,{x,t+3,3,3},nil,{x,t+3,1,3}) end
    end
    for _,x in ipairs({0,56}) do
        g:box(x,x+3,2.7,3,5,34,ink,nil,{x,3,3,29})
        for d=8,28,4 do g:box(x+1,x+2,0,2.7,d,d+1,ink) end
    end
end
do
    local list={{0,3,0,59},{6,32,0,3,56,61},{32,35,0,61},{38,40,1,61}}
    for _,t in ipairs({3,35}) do
        local b={t,t+3}
        for x=0,56,4 do b[#b+1],b[#b+2]=x,x==56 and 61 or x+3 end
        list[#list+1]=b
    end
    cut.skylight_rail=crop(2,0,61,40,list)
end
add("skylight_rail","rooftop","skylight","GOLDENROD_DEPT_STORE_ROOF",6,2,4,3)

return M
