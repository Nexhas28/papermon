-- Ships, ruins, graves, towers, gyms, signs and one forest shrine.
-- Every chart is the projection of its own face, so a course that moves
-- back or up still shows the row it covers on the flat map:
-- row = rows - lift - setback. The cutout decides which rows belong to
-- the object. Hidden faces fall back to one swatch of the same sprite.
local _,module=...
local G=module("catalogue_geometry")
local Mask=module("crystal_mask")
local Mesh,Parts=module("mesh"),module("parts")
local M={builders={},cutouts={},samples={}}
local B,cut=M.builders,M.cutouts
local pixel=G.pixel
local floor,max,min=math.floor,math.max,math.min

-- Bands are {top, bottom, left, right, ...}. Omitted rows are full. The
-- finished cutout holds one run per span, like catalogue_cutouts.
local function crop(x,y,w,h,bands)
    local spans
    for _,b in ipairs(bands or {}) do
        spans=spans or {}
        for i=3,#b,2 do spans[#spans+1]={b[1],b[2],b[i],b[i+1]} end
    end
    return {x,y,w,h,spans}
end

local masks={}
local function open(p,key)
    local art=cut[key]
    local g=G.new(p,art[4])
    masks[key]=masks[key] or Mask.new({x=0,z=0,w=math.ceil((art[1]+art[3])/16),
        h=math.ceil((art[2]+art[4])/16),art=art})
    g.mask=masks[key]
    return g
end

-- Same half-texel inset as the shader and Mask.validUV.
local function chart(g,x,y,w,h,body)
    local m=g.mask
    local i,j=min(.5,w/2),min(.5,h/2)
    local function inside(u,v) return Mask.contains(m,u,v) end
    for v=floor(y+j+1e-6),floor(y+h-j+1e-6) do
        for u=floor(x+i+1e-6),floor(x+w-i+1e-6) do
            if not inside(u,v) then return body end
        end
    end
    return {x,y,w,h}
end

-- Columns x..X, lift y..Y, setback d..D.
local function block(g,x,X,y,Y,d,D,body,front)
    g:box(x,X,y,Y,d,D,body,front or chart(g,x,g.rows-Y-d,X-x,Y-y,body),
        chart(g,x,g.rows-Y-D,X-x,D-d,body))
end

-- Turn row bands into runs of equal columns: emit(x, X, top, bottom).
local function columns(bands,emit)
    local cells,left,right={},math.huge,0
    for _,b in ipairs(bands) do
        for i=3,#b,2 do
            left,right=min(left,b[i]),max(right,b[i+1])
            for x=b[i],b[i+1]-1 do
                local runs=cells[x] or {}
                cells[x]=runs
                local last=runs[#runs]
                if last and last[2]==b[1] then last[2]=b[2] else runs[#runs+1]={b[1],b[2]} end
            end
        end
    end
    local function key(x)
        local s={}
        for _,r in ipairs(cells[x] or {}) do s[#s+1]=r[1]..":"..r[2] end
        return table.concat(s,",")
    end
    local x=left
    while x<right do
        local X=x+1
        while X<right and key(X)==key(x) do X=X+1 end
        for _,r in ipairs(cells[x] or {}) do emit(x,X,r[1],r[2]) end
        x=X
    end
end

-- The part of the cutout inside a rectangle, as bands.
local function pick(g,t,b,l,r)
    local out={}
    for v=t,b-1 do
        local band={v,v+1}
        for _,run in ipairs(g.mask.rows[v]) do
            local a,z=max(l or 0,run[1]),min(r or g.mask.w,run[2])
            if a<z then band[#band+1]=a;band[#band+1]=z end
        end
        if #band>2 then out[#out+1]=band end
    end
    return out
end

-- An upright layer from d back to D. Its uppermost rows lie on top, so the
-- outline keeps its height. Nothing goes below the lift it stands on.
local function stand(g,bands,d,D,body,foot)
    foot=foot or 0
    columns(bands,function(x,X,t,b)
        b=min(b,g.rows-foot-d)
        if b<=t then return end
        local deep=min(D-d,(b-t)/2)
        block(g,x,X,g.rows-b-d,g.rows-t-deep-d,d,d+deep,body)
    end)
end
-- A low relief lying on a surface.
local function lay(g,bands,lift,rise,body)
    columns(bands,function(x,X,t,b)
        block(g,x,X,lift,lift+rise,g.rows-lift-b,g.rows-lift-rise-t,body)
    end)
end
-- A low relief on an upright face at setback d.
local function mount(g,bands,d,proud,body)
    columns(bands,function(x,X,t,b)
        block(g,x,X,g.rows-b-d+proud,g.rows-t-d,d-proud,d,body)
    end)
end
-- Plan and height of a solid whose outline is rounded in plan. The foot
-- of each column gives its nearest point and the top row its farthest.
local function drum(g,bands,lift,body)
    columns(bands,function(x,X,t,b)
        block(g,x,X,0,lift,g.rows-b,g.rows-lift-t,body)
    end)
end

-- A picture or notice set into its frame. Rows t..b, setback d..D. Rims are
-- given in pixels: left, right, over and under. Where the sprite paints no
-- rim under the top edge, a lip thinner than half a pixel closes the gap.
local function frame(g,x,X,t,b,d,D,o)
    local ink,back=o.ink,o.recess or .4
    local y,Y=g.rows-b-d,g.rows-t-D
    local l,r=x+o.left,X-o.right
    local over,under=o.over or 0,o.under or 0
    local function post(a,z,edge)
        if edge and (o.clipTop or o.clipFoot) then
            block(g,a,z,y+(o.clipFoot and 1 or 0),Y-(o.clipTop and 1 or 0),d,D,ink)
        else block(g,a,z,y,Y,d,D,ink) end
    end
    post(x,x+1,true)
    if o.left>1 then post(x+1,l) end
    if o.right>1 then post(r,X-1) end
    post(X-1,X,true)
    if under>0 then block(g,l,r,y,y+under,d,D,ink) end
    local lip=max(over,back)
    block(g,l,r,Y-lip,Y,d,D,ink,over==0 and ink or nil)
    block(g,l,r,y+under,Y-lip,d+back,D,o.paper or ink)
end

-- Ship cabins and the lighthouse --------------------------------------

local tableFeet={{0,1,8,24},{4,5,8,22}}
local function tableCut(h)
    local bands={}
    for _,b in ipairs(tableFeet) do bands[#bands+1]={h-5+b[1],h-5+b[2],b[3],b[4]} end
    bands[#bands+1]={h-4,h-1,8,24}
    return crop(0,0,32,h,bands)
end
cut.ship_table=tableCut(48)
cut.ship_table_tall=tableCut(64)
cut.ship_table_long=tableCut(80)
cut.ship_table_small=tableCut(32)

local function cup(g,x,y,china)
    lay(g,{{y,y+1,x+2,x+5},{y+1,y+2,x+1,x+6},{y+2,y+3,x,x+7},{y+3,y+6,x,x+8},{y+6,y+7,x+1,x+7}},8,2,china)
end
-- The mat stays flat on the cloth. Only the plate has a rim.
local function plate(g,y,china)
    lay(g,{{y+1,y+2,14,18},{y+2,y+3,12,20},{y+3,y+4,11,21},{y+4,y+6,10,22},{y+6,y+9,9,23},
        {y+9,y+11,10,22},{y+11,y+12,11,21},{y+12,y+13,12,20},{y+13,y+14,14,18}},8,1,china)
end
local function cabinTable(p,key,plates)
    local g=open(p,key)
    local wood,china=pixel(2,g.rows-7),pixel(10,9)
    -- One pedestal under the middle. The checks beside it are shade.
    block(g,8,22,0,5,0,g.rows-16,wood)
    block(g,22,24,1,5,0,g.rows-16,wood)
    block(g,0,32,5,8,0,g.rows-8,wood)
    for _,c in ipairs(plates) do cup(g,c[1],c[2],china) end
    for _,c in ipairs(plates) do if c[3] then plate(g,c[3],china) end end
end
function B.ship_table(p) cabinTable(p,"ship_table",{{8,8,16}}) end
function B.ship_table_tall(p) cabinTable(p,"ship_table_tall",{{8,8,16},{16,32}}) end
function B.ship_table_long(p) cabinTable(p,"ship_table_long",{{8,8,16},{16,32,48}}) end
function B.ship_table_small(p) cabinTable(p,"ship_table_small",{{8,8}}) end

cut.ship_stool=crop(2,2,12,14,{{0,1,2,10},{1,2,1,11},{7,8,1,11},{10,12,1,11},{12,13,0,5,7,12},{13,14,0,3,9,12}})
function B.ship_stool(p)
    local g=open(p,"ship_stool")
    local ink,red,pink=pixel(4,0),pixel(3,6),pixel(4,2)
    -- Round seat, a pixel shallower at each step towards its sides.
    for _,x in ipairs({0,11}) do block(g,x,x+1,5,8,2,4,red) end
    for _,x in ipairs({1,10}) do block(g,x,x+1,5,8,1,5,red) end
    block(g,2,10,4,8,0,6,red)
    lay(g,{{1,2,3,9},{2,6,2,10}},8,.6,pink)
    -- Two splayed legs in front, and the pair hidden behind them.
    stand(g,{{8,10,0,1,11,12},{12,14,0,1,11,12}},0,1,ink)
    columns({{8,10,1,2,10,11},{10,12,1,11},{12,13,1,5,7,11},{13,14,1,3,9,11}},function(x,X,t,b)
        block(g,x,X,14-b,14-t-(t==8 and 1 or 0),0,1,ink)
    end)
    for _,x in ipairs({1,8}) do block(g,x,x+3,0,4,4,5,ink) end
end

cut.ship_bin=crop(2,1,11,14,{{0,1,4,7},{1,2,2,9},{2,3,1,10},{12,13,1,10},{13,14,2,9}})
function B.ship_bin(p)
    local g=open(p,"ship_bin")
    local red=pixel(4,1)
    drum(g,pick(g,0,14),7,red)
    lay(g,{{1,2,4,7},{2,7,2,9}},7,.6,red)
end

cut.ship_books=crop(0,0,16,32,{{0,1,1,15},{31,32,1,15}})
function B.ship_books(p)
    local g=open(p,"ship_books")
    local wood,dark=pixel(3,4),pixel(1,9)
    for _,x in ipairs({0,15}) do block(g,x,x+1,1,24,0,7,dark) end
    for _,x in ipairs({1,13}) do block(g,x,x+2,0,24,0,8,dark) end
    -- The top, two shelves of books set back, and the drawer.
    block(g,3,13,21,24,0,8,wood)
    block(g,3,13,13,17,0,8,wood)
    block(g,3,13,0,9,0,8,wood)
    for _,y in ipairs({9,17}) do block(g,3,13,y,y+4,2,8,dark) end
    mount(g,{{27,29,5,11}},0,.4,dark)
end

cut.lighthouse_window=crop(0,0,16,16)
function B.lighthouse_window(p)
    local g=open(p,"lighthouse_window")
    local ink,glass=pixel(0,0),pixel(3,3)
    block(g,0,16,0,8,0,1,pixel(4,14))
    for _,x in ipairs({0,8}) do
        frame(g,x,x+8,0,8,0,1,{left=1,right=1,under=0,ink=ink,paper=glass})
    end
end

-- Soul House ----------------------------------------------------------

-- The right-hand strip and the checks behind the stone are floor.
local graveBands={{0,1,4,10},{1,2,3,11},{2,6,2,12},{6,16,0,14}}
local vaseBands={{15,16,10,13},{16,17,8,15},{17,18,8,16},{18,19,9,16},{19,23,8,16},{23,24,9,16}}
cut.grave=crop(0,0,14,16,graveBands)
cut.grave_vase=crop(0,0,16,24,{graveBands[1],graveBands[2],graveBands[3],graveBands[4],
    unpack(vaseBands,2)})
local function grave(g,back)
    local stone,dark=pixel(5,2),pixel(5,3)
    block(g,0,14,0,4,back,back+6,dark)
    stand(g,{{0,1,4,10},{1,2,3,11},{2,12,2,12}},back+1,back+3,stone,4)
    -- The low step in front of the tablet.
    mount(g,{{12,15,4,10}},back,.5,dark)
end
function B.grave(p) grave(open(p,"grave"),0) end
function B.grave_vase(p)
    local g=open(p,"grave_vase")
    grave(g,8)
    local blue,white=pixel(10,20),pixel(10,18)
    block(g,8,9,0,3,1,2,blue)
    block(g,9,16,0,4,0,2,blue)
    -- Flowers. Row 18 leaves a notch on their left.
    stand(g,{vaseBands[1],vaseBands[2],{17,20,9,15}},.5,1.5,white,3)
    stand(g,{{17,18,8,9},{17,20,15,16}},.5,1.5,white,3)
end

-- Statues -------------------------------------------------------------

local guardian={{0,1,6,9},{1,2,2,14},{2,3,1,15},{3,6,2,14},{6,7,1,15},{9,10,1,15},{10,11,2,14},
    {11,12,1,15},{29,30,1,15},{30,31,2,14},{31,32,3,14}}
for _,key in ipairs({"ruins_statue","pewter_statue","dojo_statue"}) do cut[key]=crop(0,0,16,32,guardian) end

local function guard(p,key,plaque)
    local g=open(p,key)
    local stone,metal=pixel(6,6),pixel(5,26)
    -- Octagonal plinth. Its painted corners step back a pixel at a time.
    for _,c in ipairs({{0,1,3,6},{1,2,2,7},{2,3,1,8},{3,14,0,8},{14,15,2,7},{15,16,3,6}}) do
        block(g,c[1],c[2],0,14,c[3],c[4],metal)
    end
    if plaque then mount(g,{{20,24,4,12}},0,.4,metal) end
    -- Scrolls and crest at the back, then body, forelegs, head and muzzle.
    stand(g,pick(g,0,16),5,7,stone,14)
    stand(g,pick(g,9,16,3,13),3,5,stone,14)
    stand(g,pick(g,11,16,0,4),2,3.5,stone,14)
    stand(g,pick(g,11,16,12,16),2,3.5,stone,14)
    stand(g,pick(g,12,16,5,11),2.4,3,stone,14)
    stand(g,pick(g,2,11,2,14),3.6,5,stone,14)
    stand(g,{{4,5,5,11},{5,10,4,12},{10,11,5,11}},2.6,3.6,stone,14)
    stand(g,{{7,8,6,10},{8,10,5,11},{10,11,6,10}},1.8,2.6,stone,14)
end
function B.ruins_statue(p) guard(p,"ruins_statue",true) end
function B.pewter_statue(p) guard(p,"pewter_statue",true) end
function B.dojo_statue(p) guard(p,"dojo_statue") end

cut.sprout_statue=crop(0,0,16,32,{{0,1,6,10},{1,2,4,12},{2,3,3,13},{3,4,2,14},{4,6,1,15},{10,12,1,15},
    {12,13,2,14},{13,14,3,13},{16,17,1,15},{17,18,2,14},{18,19,4,12},{19,20,2,14},{20,21,1,15},
    {29,30,1,15},{30,31,2,14},{31,32,3,14}})
function B.sprout_statue(p)
    local g=open(p,"sprout_statue")
    local wood,metal=pixel(6,7),pixel(5,26)
    for _,x in ipairs({0,15}) do block(g,x,x+1,0,7,3,4,metal) end
    for _,x in ipairs({1,14}) do block(g,x,x+1,0,8,2,4,metal) end
    block(g,2,3,0,8,1,5,metal)
    block(g,3,14,0,8,0,5,metal)
    -- Leaves and stem carry a round head, built up towards its face.
    stand(g,pick(g,13,19),3,5,wood,8)
    stand(g,{{14,24,6,10}},1,3,wood,8)
    stand(g,pick(g,0,14),3,6,wood,8)
    stand(g,{{2,3,5,11},{3,4,4,12},{4,10,3,13},{10,12,4,12}},2,3,wood,8)
    stand(g,{{4,5,6,10},{5,9,5,11},{9,10,6,10}},1.2,2,wood,8)
end

-- Ruins of Alph wall panels -------------------------------------------

-- Only the slab with the script. The frieze around it stays on the wall.
cut.ruins_script=crop(8,8,8,8)
function B.ruins_script(p)
    block(open(p,"ruins_script"),0,8,0,7.5,0,.5,pixel(0,0))
end
cut.ruins_plaques=crop(0,0,32,16)
function B.ruins_plaques(p)
    local g=open(p,"ruins_plaques")
    local gold,orange=pixel(15,8),pixel(2,10)
    block(g,0,32,0,13,0,3,gold)
    mount(g,{{8,9,2,14,18,30},{9,14,1,15,17,31},{14,15,2,14,18,30}},0,.5,orange)
end

-- Pictures and scrolls ------------------------------------------------

cut.sprout_painting=crop(7,0,18,16,{{0,1,1,17},{15,16,1,17}})
function B.sprout_painting(p)
    local g=open(p,"sprout_painting")
    frame(g,0,18,0,16,0,1,{left=2,right=2,under=2,ink=pixel(2,0),paper=pixel(4,1),clipTop=true,clipFoot=true})
end
cut.dojo_scroll=crop(2,0,12,14)
function B.dojo_scroll(p)
    local g=open(p,"dojo_scroll")
    local blue,paper=pixel(4,1),pixel(3,2)
    block(g,0,12,12,13,0,1,blue)
    block(g,0,12,2,12,.6,1,paper)
    block(g,0,12,0,2,0,1,blue)
end
cut.kurt_photo=crop(3,1,26,14)
function B.kurt_photo(p)
    frame(open(p,"kurt_photo"),0,26,0,14,0,1,{left=2,right=2,over=1,under=2,ink=pixel(0,0),paper=pixel(2,2)})
end
cut.house_notice=crop(1,2,14,6)
function B.house_notice(p)
    local g=open(p,"house_notice")
    -- White card. Its shaded right edge is the thickness of the board.
    block(g,0,13,0,5,0,1,pixel(0,0))
    block(g,13,14,0,5,0,1,pixel(13,1))
end

-- Celadon Mansion -----------------------------------------------------

cut.mansion_incense=crop(0,0,16,32,{{0,1,0,15},{31,32,1,15}})
function B.mansion_incense(p)
    local g=open(p,"mansion_incense")
    local wood,dark,gilt=pixel(3,4),pixel(1,12),pixel(7,12)
    block(g,0,1,1,24,0,8,dark)
    block(g,1,2,0,24,0,8,dark)
    block(g,14,15,0,24,0,8,dark)
    block(g,15,16,1,24,0,7,dark)
    block(g,2,14,23,24,0,8,wood)
    block(g,2,14,0,13,0,8,wood)
    -- The burner stands inside the alcove.
    block(g,2,14,13,23,3,8,dark)
    stand(g,{{10,11,7,9},{11,12,6,10},{12,17,5,11},{17,19,4,12}},1,2,gilt,13)
    stand(g,{{16,18,3,5,11,13}},1.4,2,gilt,13)
end
cut.mansion_sign=crop(0,0,16,16)
function B.mansion_sign(p)
    local g=open(p,"mansion_sign")
    block(g,0,16,0,8,0,8,pixel(1,11))
    mount(g,{{8,9,2,14},{9,13,1,15},{13,14,2,14}},0,.5,pixel(1,10))
end
-- Colosseum -----------------------------------------------------------

cut.battle_console=crop(0,8,32,24,{{0,1,12,20},{1,2,11,21},{2,4,10,22},{4,6,9,23},{6,8,8,24},
    {8,9,2,30},{9,10,1,31},{21,22,1,31},{22,24,7,25}})
function B.battle_console(p)
    local g=open(p,"battle_console")
    local green,lit=pixel(12,18),pixel(1,11)
    -- A keyboard wing for each player on either side of the hood.
    for _,c in ipairs({{0,1,3,10},{1,2,2,11},{2,7,2,12},{25,30,2,12},{30,31,2,11},{31,32,3,10}}) do
        block(g,c[1],c[2],0,4,c[3],c[4],green)
    end
    block(g,7,25,0,4,0,12,green)
    lay(g,{{9,17,2,7,25,30}},4,.6,lit)
    -- The hood leans back from the edge of the desk in four courses.
    for i=0,3 do
        columns(pick(g,0,8),function(x,X,t)
            block(g,x,X,4+2*i,6+2*i,1+i,12-t,green)
        end)
    end
end

-- Switches, directories and notices -----------------------------------

cut.switch_panel=crop(0,0,15,8)
function B.switch_panel(p)
    local g=open(p,"switch_panel")
    local blue=pixel(0,0)
    block(g,0,15,0,7,0,1,blue)
    mount(g,{{3,6,1,4}},0,.4,pixel(1,3))
    mount(g,{{2,3,6,13},{3,6,5,14},{6,7,6,13}},0,.4,blue)
end
cut.gate_notice=crop(0,1,15,7,{{0,1,1,14}})
function B.gate_notice(p)
    frame(open(p,"gate_notice"),0,15,0,7,0,1,{left=2,right=2,over=1,under=1,ink=pixel(0,2),paper=pixel(3,2),clipTop=true})
end
cut.lift_buttons=crop(0,0,16,16)
cut.store_directory=crop(0,0,16,16)
local function storeWall(p,key,x,X,b)
    local g=open(p,key)
    block(g,0,16,0,15,0,1,pixel(1,9))
    -- The board keeps its own first row while standing off the wall.
    frame(g,x,X,0,b,-.4,.6,{left=1,right=1,under=1,ink=pixel(x,3),paper=pixel(x+2,1),recess=.2})
end
function B.lift_buttons(p) storeWall(p,"lift_buttons",1,8,8) end
function B.store_directory(p) storeWall(p,"store_directory",2,14,13) end
cut.radio_notice=crop(1,2,14,11)
function B.radio_notice(p)
    frame(open(p,"radio_notice"),0,14,0,11,0,1,{left=1,right=1,under=1,ink=pixel(0,0),paper=pixel(1,1)})
end

-- Ilex Forest ---------------------------------------------------------

cut.ilex_shrine=crop(0,0,16,24,{{0,1,6,10},{1,2,4,12},{2,3,2,14},{20,23,1,15},{23,24,2,14}})
function B.ilex_shrine(p)
    local g=open(p,"ilex_shrine")
    local wood,dark=pixel(3,14),pixel(8,11)
    for _,x in ipairs({1,14}) do block(g,x,x+1,0,4,1,7,wood) end
    for _,x in ipairs({2,11}) do block(g,x,x+3,0,4,0,7,wood) end
    block(g,5,11,0,4,0,7,wood)
    -- Two shelves step up to the arched, slatted housing.
    block(g,0,16,4,10,0,8,wood)
    block(g,0,16,10,13,1,8,wood)
    stand(g,pick(g,0,9),2,6,dark,13)
end

-- Caves and landscapes keep their ground at one unit per pixel and look
-- down more steeply than a room. Draw a model for one of them at cell x, z.
-- `slope` is that camera's depth over its rise. Every row then covers the
-- same strip of the flat map as it does in the sprite. A plaque on a wall
-- comes `proud` pixels forward and up, which keeps its rows as well.
function M.place(mesh,key,x,z,slope,proud)
    proud=(proud or 0)/16
    local a=cut[key]
    local foot=z+(a[2]+a[4])/16
    local first=#mesh.vertices+1
    B[key](Parts.at(mesh,nil,x+a[1]/16,foot,x+a[1]/16,z+a[2]/16))
    for i=first,#mesh.vertices do
        local v=mesh.vertices[i]
        v[2],v[3]=(v[2]*Mesh.indoorRise+proud)*slope,foot+(v[3]-foot)*Mesh.indoorDepth+proud
    end
end

-- The potted plant between the bookcase and the partition. The rows of
-- foliage rise from the back of the pot.
local fronds={{0,1,2,3,13,14},{1,2,1,5,11,15},{2,3,1,7,9,16},{3,4,0,16},{4,5,1,16},{5,6,0,16},{6,7,1,15},{7,8,0,13}}
local pottery={{8,10,2,14},{10,13,3,13},{13,14,4,12},{14,15,5,11}}
local potted={}
for _,bands in ipairs({fronds,pottery}) do for _,b in ipairs(bands) do potted[#potted+1]=b end end
cut.mansion_plant=crop(0,0,16,15,potted)
function B.mansion_plant(p)
    local g=open(p,"mansion_plant")
    local leaf,clay=pixel(3,3),pixel(8,12)
    stand(g,pottery,0,4,clay)
    block(g,4,12,0,4,3.5,7,clay)
    stand(g,fronds,3,7,leaf,4)
end

-- The counter on the fifth floor runs into a row of glass cases. The low
-- rear part continues, unseen, to the back of the cases.
cut.store_island=crop(0,0,64,64,{{0,16,0,64},{16,40,0,16,48,64},{40,64,0,64}})
function B.store_island(p)
    local g=open(p,"store_island")
    local ink,cream=pixel(0,40),pixel(4,20)
    block(g,0,64,0,16,0,8,ink)
    for _,x in ipairs({0,48}) do
        g:box(x,x+16,0,8,8,16,cream)
        block(g,x,x+16,0,8,16,56,cream)
    end
    block(g,16,48,0,8,48,56,pixel(20,14))
end

-- Captain's cabin -------------------------------------------------------

-- The stool of the ship with a square seat and a high back.
cut.captain_chair=crop(2,8,12,24,{{0,11,1,11},{16,17,0,12},{17,18,1,11},{20,22,1,11},{22,23,0,5,7,12},{23,24,0,3,9,12}})
function B.captain_chair(p)
    local g=open(p,"captain_chair")
    local ink,red,blue=pixel(4,10),pixel(3,16),pixel(4,5)
    block(g,1,11,8,16,5,8,blue)
    block(g,0,12,7,8,0,5,red)
    block(g,1,11,6,7,0,5,red)
    block(g,2,10,4,6,0,5,red)
    block(g,1,11,5,8,5,7,red)
    stand(g,{{18,20,0,1,11,12},{22,24,0,1,11,12}},0,1,ink)
    columns({{18,20,1,2,10,11},{20,22,1,11},{22,23,1,5,7,11},{23,24,1,3,9,11}},function(x,X,t,b)
        block(g,x,X,24-b,24-t,0,1,ink)
    end)
    for _,x in ipairs({1,8}) do block(g,x,x+3,0,5,5,6,ink) end
end

-- Bike shop -------------------------------------------------------------

-- A bag of tools with a spanner on either side.
local toolBag={{0,1,13,17},{1,2,12,19},{2,3,12,21},{3,4,13,22},{4,5,14,23},{5,6,12,23},{6,7,11,23},{7,9,10,22},
    {9,10,10,23},{10,11,11,23},{11,12,12,22},{12,13,14,21},{13,14,16,20}}
local spanners={{0,1,5,7},{1,3,4,8},{3,4,1,8},{4,5,0,7},{5,7,0,4},{7,8,1,3},{12,13,9,12},{13,15,8,13},{15,16,9,12}}
local kit={}
for _,bands in ipairs({spanners,toolBag}) do for _,b in ipairs(bands) do kit[#kit+1]=b end end
cut.bike_tools=crop(8,0,23,16,kit)
function B.bike_tools(p)
    local g=open(p,"bike_tools")
    lay(g,spanners,0,.8,pixel(4,4))
    -- Each column of the bag is as high as half its length, up to 5.
    columns(toolBag,function(x,X,t,b)
        local h=max(.4,min(5,floor((b-t)/2)))
        block(g,x,X,0,h,g.rows-b,g.rows-h-t,pixel(15,7))
    end)
end

-- Pokecom Center offices ------------------------------------------------

local pot={{0,3,2,14},{3,6,3,13},{6,7,4,12},{7,8,5,11}}
local function shift(bands,n)
    local out={}
    for i,b in ipairs(bands) do out[i]={b[1]+n,b[2]+n,unpack(b,3)} end
    return out
end
-- Leaves reach down to the rim of the pot. "n" rows of them.
local function shrub(p,key,n)
    local g=open(p,key)
    local clay,leaf=pixel(6,n+1),pixel(1,2)
    stand(g,shift(pot,n),0,4,clay)
    block(g,4,12,0,3.4,3.5,7,clay)
    stand(g,{{0,n,0,16}},4,8,leaf,4)
    stand(g,{{floor(n/3),n,1,15}},2.6,4,leaf,4)
    if n>8 then stand(g,{{floor(n*2/3),n,2,14}},1.2,2.6,leaf,4) end
end
cut.office_shrub=crop(0,0,16,16,shift(pot,8))
cut.office_plant=crop(0,8,16,24,shift(pot,16))
cut.office_palm=crop(0,0,16,32,shift(pot,24))
function B.office_shrub(p) shrub(p,"office_shrub",8) end
function B.office_plant(p) shrub(p,"office_plant",16) end
function B.office_palm(p) shrub(p,"office_palm",24) end

-- The crown of the palm at the end of the row leaves its stem bare.
local bowl={{19,20,4,12},{20,21,3,13},{21,27,2,14},{27,30,3,13},{30,31,4,12},{31,32,5,11}}
cut.office_palm_bare=crop(0,0,16,32,{{16,17,4,5,6,10,12,13},{17,19,6,10},unpack(bowl)})
function B.office_palm_bare(p)
    local g=open(p,"office_palm_bare")
    local clay,leaf=pixel(6,25),pixel(1,2)
    drum(g,bowl,5,clay)
    stand(g,{{12,24,6,10}},3,5,pixel(7,17),5)
    stand(g,{{0,16,0,16},{16,17,4,5,6,10,12,13}},4,8,leaf,5)
    stand(g,{{6,16,1,15}},2.6,4,leaf,5)
end

cut.office_notice=crop(2,1,12,14,{{9,12,6,7},{12,13,4,8},{13,14,2,4,8,10}})
function B.office_notice(p)
    local g=open(p,"office_notice")
    local ink=pixel(0,0)
    stand(g,{{0,9,0,12}},1,2,ink,4)
    block(g,6,7,.4,4,1,1.6,ink)
    block(g,4,8,0,.4,1,1.6,ink)
    for _,x in ipairs({2,8}) do block(g,x,x+2,0,.4,0,.6,ink) end
end

cut.office_fax=crop(0,0,16,16)
function B.office_fax(p)
    local g=open(p,"office_fax")
    block(g,0,16,0,15,0,1,pixel(0,0))
    mount(g,{{2,9,2,14}},0,.4,pixel(3,2))
end

cut.mobile_healer=crop(0,0,32,32)
function B.mobile_healer(p)
    local g=open(p,"mobile_healer")
    local ink,grey=pixel(12,16),pixel(1,16)
    block(g,0,32,0,8,0,16,grey)
    -- Padded rails beside the tray, and the display at its head.
    lay(g,{{10,24,1,6,26,31}},8,1,grey)
    block(g,0,32,8,15,16,17,ink)
    mount(g,{{1,7,9,23}},16,.4,pixel(9,1))
end

-- A flat-topped blue cabinet lines the booth on three sides.
cut.booth_side=crop(8,0,8,80)
function B.booth_side(p) block(open(p,"booth_side"),0,8,0,4,0,76,pixel(4,40)) end
cut.booth_cabinet=crop(0,0,24,64)
function B.booth_cabinet(p) block(open(p,"booth_cabinet"),0,24,0,4,0,60,pixel(4,40)) end
cut.booth_console=crop(0,0,16,40)
function B.booth_console(p)
    local g=open(p,"booth_console")
    block(g,0,16,0,4,24,36,pixel(4,6))
    block(g,0,16,0,8,0,16,pixel(0,33))
end
local function transfer(p,key)
    local g=open(p,key)
    local ink,grey=pixel(8,31),pixel(3,20)
    block(g,0,16,0,4,40,52,pixel(4,14))
    block(g,0,16,0,17,7,23,ink)
    lay(g,{{18,25,2,14}},17,.8,grey)
    mount(g,{{33,39,6,10},{40,47,5,11}},7,.4,ink)
    -- The step with the arrow.
    block(g,0,16,0,1,0,7,pixel(0,55))
end
cut.booth_sender=crop(0,0,16,56)
cut.booth_receiver=crop(0,0,16,56)
function B.booth_sender(p) transfer(p,"booth_sender") end
function B.booth_receiver(p) transfer(p,"booth_receiver") end

cut.mobile_meter=crop(4,0,12,15)
function B.mobile_meter(p) block(open(p,"mobile_meter"),0,12,0,3,0,12,pixel(0,14)) end

-- A lip that reaches forward over the next machine. Its underside runs
-- along the line of sight, so it adds nothing to the flat picture.
function M.ledge(g,x,X,y,Y,reach,body,front,top)
    local function side(u) return g:point(u,Y,0),g:point(u,Y,-reach),g:point(u,y,-reach),g:point(u,y-reach,0) end
    local a,b,c,d=side(x)
    local A,B1,C,D=side(X)
    g:face(a,A,B1,b,top)
    g:face(b,B1,C,c,front)
    g:face(a,b,c,d,body)
    g:face(B1,A,D,C,body)
    g:face(A,a,d,D,body)
    g:face(c,C,D,d,body,.72)
end
-- The big grille behind the mobile rack, with the gauge at its left.
cut.mobile_grille=crop(0,0,88,48,{{0,32,8,88},{45,47,0,3,8,88},{47,48,8,88}})
function B.mobile_grille(p)
    local g=open(p,"mobile_grille")
    local blue=pixel(12,3)
    block(g,8,88,0,16,0,32,blue)
    M.ledge(g,8,88,14,16,14,blue,{8,46,80,2},{8,32,80,14})
    block(g,0,3,0,3,1,13,pixel(0,36))
    block(g,3,8,0,10,3,6,pixel(3,34))
end

-- Same positional data as add() in crystal_rules. "floor" says what lies
-- behind the cutout. Without it the painted cell stays as it is.
-- "clear": the tile brings its own background colours, so repaint the whole
-- claimed cell from the room's floor.
-- "wall": the piece replaces the face of an inner wall. Keep that wall.
-- "beside": as "clear", and an inner wall carries on past its sides.
-- {x, y}: repaint only the cutout's bounding box, from this clean pixel of
-- the claimed area. A third value skips that many rows of cells first.
-- The Colosseum ring crosses the cells of its console.
local function sample(family,key,variant,map,x,z,w,h,clean)
    M.samples[#M.samples+1]={key=key,family=family,variant=variant,map=map,x=x,z=z,w=w,h=h,
        builder="catalogue_objects_b."..key,floor=clean}
end
local cabins="FAST_SHIP_CABINS_SW_SSW_NW"
-- Longer tables come first, because their upper cells are the same.
sample("ship","ship_table_long","two places","FAST_SHIP_B1F",10,9,2,5,"clear")
sample("ship","ship_table_tall","one place, two cups","FAST_SHIP_CABINS_NNW_NNE_NE",2,15,2,4,"clear")
sample("ship","ship_table","one place",cabins,2,3,2,3,"clear")
sample("ship","ship_table_small","cup only","FAST_SHIP_CABINS_NNW_NNE_NE",2,5,2,2,"clear")
sample("ship","ship_stool",nil,cabins,1,3,1,1,"clear")
sample("ship","ship_bin",nil,"FAST_SHIP_B1F",27,9,1,1,"clear")
sample("ship","ship_books",nil,"FAST_SHIP_CABINS_NNW_NNE_NE",7,12,1,2)
sample("lighthouse","lighthouse_window",nil,"OLIVINE_LIGHTHOUSE_1F",4,1,1,1,"wall")
sample("soul_house","grave_vase","flowers","SOUL_HOUSE",0,2,1,2,"clear")
sample("soul_house","grave","plain","SOUL_HOUSE",1,2,1,1,"clear")
sample("statue","ruins_statue","ruins","RUINS_OF_ALPH_AERODACTYL_CHAMBER",2,2,1,2,"clear")
sample("statue","pewter_statue","gym","PEWTER_GYM",2,10,1,2,"clear")
sample("statue","dojo_statue","dojo","FIGHTING_DOJO",2,4,1,2,"clear")
sample("statue","sprout_statue","tower","SPROUT_TOWER_3F",8,0,1,2,"clear")
sample("ruins_wall","ruins_script","frieze","RUINS_OF_ALPH_HO_OH_CHAMBER",3,0,1,1)
sample("ruins_wall","ruins_plaques","puzzle","RUINS_OF_ALPH_HO_OH_CHAMBER",3,2,2,1)
sample("picture","sprout_painting",nil,"SPROUT_TOWER_3F",9,0,2,1)
sample("picture","dojo_scroll",nil,"FIGHTING_DOJO",4,0,1,1)
sample("picture","kurt_photo",nil,"KURTS_HOUSE",8,0,2,1)
sample("picture","house_notice",nil,"POKEMON_FAN_CLUB",7,0,1,1)
sample("mansion","mansion_incense",nil,"CELADON_MANSION_1F",1,2,1,2)
sample("mansion","mansion_sign",nil,"CELADON_MANSION_1F",5,8,1,1)
sample("mansion","mansion_plant",nil,"CELADON_MANSION_1F",3,3,1,1,"clear")
sample("mart","store_island",nil,"GOLDENROD_DEPT_STORE_5F",6,4,4,4,{24,20,1})
sample("colosseum","battle_console",nil,"COLOSSEUM",4,3,2,2,{2,4})
sample("control","switch_panel",nil,"GOLDENROD_UNDERGROUND_SWITCH_ROOM_ENTRANCES",2,1,1,1,"wall")
sample("notice","gate_notice",nil,"ROUTE_35_NATIONAL_PARK_GATE",5,0,1,1)
sample("control","lift_buttons",nil,"CELADON_DEPT_STORE_1F",3,0,1,1)
sample("notice","store_directory",nil,"CELADON_DEPT_STORE_1F",14,0,1,1)
sample("notice","radio_notice",nil,"RADIO_TOWER_1F",3,0,1,1)
sample("shrine","ilex_shrine",nil,"ILEX_FOREST",8,22,1,2)
sample("ship","captain_chair","captain","FAST_SHIP_CABINS_SE_SSE_CAPTAINS_CABIN",3,24,1,2,"clear")
sample("bike_shop","bike_tools",nil,"GOLDENROD_BIKE_SHOP",2,2,2,1)
local office="POKECOM_CENTER_ADMIN_OFFICE_MOBILE"
sample("pokecom","mobile_grille",nil,office,24,1,6,3,"beside")
sample("pokecom","mobile_meter",nil,office,23,3,1,1,"clear")
sample("pokecom","mobile_healer",nil,office,4,6,2,2)
sample("pokecom","booth_side",nil,office,14,3,1,5,"clear")
sample("pokecom","booth_sender","down",office,15,3,1,4,"clear")
sample("pokecom","booth_receiver","up",office,17,3,1,4,"clear")
sample("pokecom","booth_console",nil,office,16,3,1,3,"clear")
sample("pokecom","booth_cabinet",nil,office,18,3,2,4,"clear")
sample("pokecom","office_palm_bare","stem",office,22,14,1,2,"clear")
sample("pokecom","office_palm","tall",office,23,14,1,2,"clear")
sample("pokecom","office_plant","orange pot",office,0,26,1,2,"clear")
sample("pokecom","office_shrub","low",office,24,15,1,1,"clear")
sample("pokecom","office_notice","stand",office,2,9,1,1,"clear")
sample("pokecom","office_fax",nil,office,0,6,1,1,"wall")
return M
