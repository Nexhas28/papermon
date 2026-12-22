-- Furniture is usually printed on three substrates at once. Recognize
-- the vertical stack, restore its underlying wall and floor, then hang
-- the same source pixels on the front, work surface and fittings.
local _,module=...
local P,F=module("parts"),module("fixtures")
local G=module("geometry")
local Mesh=module("mesh")
local Models=module("models")
local D={}
local ink,edge,white,steel=0x46465e,0x737186,0xf5f2e7,0xb7bfcd
local oak=0x90674c

-- A hollow enamel wastebasket. Each straight flank joins two half circles.
function D.wastebasket(p,x,z,row)
    p:foot(x,z,7,10,.46)
    local function point(i,r,h)
        local a=math.floor(i/7)*math.pi+(i%7)*math.pi/6
        return p:pt(x+r*math.cos(a),h,z+(i<7 and 1.75 or -1.75)+r*math.sin(a))
    end
    -- The dark edge wraps under the bin. Only the four uninterrupted
    -- enamel rows above it belong on the straight sides.
    local profile={{2.6,0},{3.5,1.4,ink},{3.5,10},{3.5,10.8,edge},{3,11.4,white},
        {2.4,11.4,white},{2.25,10,steel},{2.25,1,edge}}
    for i=0,13 do
        local j=(i+1)%14
        local a,b=point(i,profile[1][1],0),point(j,profile[1][1],0)
        p.m:triangle(p:pt(x,0,z),b,a,ink)
        for k=2,#profile do
            local r,h,color=unpack(profile[k])
            local c,d=point(i,r,h),point(j,r,h)
            if color then p.m:solid(d,c,a,b,color)
            else
                local u,v=a[1]*16-p.x*16,b[1]*16-p.x*16
                if j%7==0 then u,v=x+2.5,x-2.5 end
                p:plane(d,c,a,b,v,row,u-v,4,1.1,21)
            end
            a,b=c,d
        end
        p.m:triangle(p:pt(x,1,z),a,b,ink)
    end
end

-- The two round ship bins have different tapers. Only the uninterrupted
-- body rows wrap the flank. The rim, deep well and foot have their own
-- colours so the opening and the shadow never repeat on the side.
local function shipBin(r,lip,h)
    local s=G.lathe({{0,0},{r-1,0},{r-.5,1,"side"},{r,h-2,"band"},
        {lip,h-1.3,"band"},{lip,h-.6,"rim"},{lip-.62,h,"rim"},{lip-1.45,h,"inside"},
        {lip-1.75,h-1.2,"well"},{r-1.7,1.4},{0,1.4}},16)
    for _,v in ipairs(s.vertices) do
        v[4]=.5+v[1]/(2*r)
        v[5]=(h-2-v[2])/(h-3)
    end
    return s
end
local blueBin=shipBin(5.72,7,8.35)
local steelBin=shipBin(4.86,5,10.6)
local blueEnamel={body=0x42425a,band=0x6262ac,rim=0xa4a4ff,inside=0x8383d5,well=0x52528b,
    side=G.art(3,11,10,2,21,1.1)}
local greyEnamel={body=0x52526a,band=0x9494ac,rim=0xdedee6,inside=0xbdbdcd,well=0x73738b,
    side=G.art(3,9,10,4,21,1.1)}

-- Burgled house: ransacked storage. A drawer pulled two projected rows
-- clear of its case. The front continues the stamp past the foot line
-- and the open top samples the dark well painted above it. A drawer
-- hanging from its runners keeps `lift` rows of floor visible below.
local function pulled(p,x,X,f,row,stop,lift)
    local d=2/Mesh.indoorDepth
    local low=(lift or 0)/Mesh.indoorRise
    local y=low+(stop-row)/Mesh.indoorRise
    p:box(x,low,f,X,y,f+d,ink)
    p:top(x,X,f,f+d,y+.03,x,row-2,X-x,2,1.02,21)
    p:front(x,X,low,y,f+d+.03,x,row,X-x,stop-row,1.12,21)
    return f+d
end

-- The left runner is still attached. Turn the tray opening upwards
-- before rolling it so the right corner rests on the floor.
local projection=2/Mesh.indoorDepth
local tray=G.cutBox(6.6,projection-.42,6.45,{{.7,.64,5.2,projection-1.06,5.7}})
for _,v in ipairs(tray.vertices) do v[2],v[3]=v[3]+6.45/2,-v[2] end
local drawerFace=G.cutBox(6.6,6.45,.42,{{.78,.93,5.04,4.7,.18}})

function D.hutch(p,standalone,open)
    local base,h=1/Mesh.indoorRise,16/Mesh.indoorRise
    p:foot(12.5,40,22,14,.55)
    p:feet(1,24,32.4,47.94,3,base,ink)
    p:top(1,24,32,48,h,1,12,23,12,1.02,21)
    if open then
        -- Leave the pulled drawer's rows to the drawer itself.
        local cut=6/Mesh.indoorRise
        p:front(1,24,cut,h,47.25,1,24,23,10,1.12,21)
        p:front(1,4,base,cut,47.25,1,34,3,5,1.12,21)
        p:front(11,24,base,cut,47.25,11,34,13,5,1.12,21)
        p:box(4,base,47.2,11,cut,47.25,ink)
    else p:front(1,24,base,h,47.25,1,24,23,15,1.12,21) end
    p:box(1.45,base,32.4,23.55,h-1.6,47.2,0xac9441)
    p:case(1,h-1.65,32,24,h-.04,48,.5,ink)
    -- Recess the glazed panels between stiles and a projecting sill.
    for _,x in ipairs({1,12,23}) do
        p:box(x,base,46.8,x+1,h-1.6,47.94,ink)
    end
    p:box(1,9,47.1,24,10.4,48,ink)
    p:box(2,10.4,47.25,23,11,48,0xe7c66c)
    -- A pulled drawer takes its pull with it.
    for _,x in ipairs(open and {14} or {10,14}) do p:box(x,3,47.2,x+1,7,48,0xffe890) end
    if open then
        local f,angle=47.25+projection,.42
        local y=3.3*math.sin(angle)
        p:shape(tray,{body=ink,front=0xd5c56a,reveal=0x796442,base=false},
            {6.1,y,f-.42,roll=-angle})
        p:shape(drawerFace,{body=ink,front=0x94835a,top=0xd5c56a,inset=0xac9441,back=false},
            {6.1,y,f-.21,roll=-angle})
    end
    if not standalone then D.wastebasket(p,27.5,41,33) end
end

function D.sink(p)
    local y=13
    p:foot(16,40,28,12,.59)
    p:case(1,0,32,31,2,45,1,ink)
    p:box(.5,2,32,31.5,10,45,edge)
    for _,x in ipairs({1,16}) do
        p:box(x,1.6,44,x+14.8,10,45.55,ink)
        p:front(x,x+14.8,1.6,10,45.6,x,33,15,6)
    end
    -- Four rails leave an open bowl, with the drain below the counter.
    local function rail(x,z,X,Z)
        p:box(x,10,z,X,y,Z,steel)
        p:top(x,X,z,Z,y+.04,x,19+(z-32)*.85,X-x,(Z-z)*.85,1.08)
    end
    rail(0,32,32,35)
    rail(0,43,32,46)
    rail(0,35,3,43)
    rail(18,35,32,43)
    p:box(3,10,35,18,10.2,43,white)
    -- Start below the painted spout. Only the drain belongs in the well.
    p:top(3,18,35,43,10.25,3,24,15,5,1.09)
    p:box(0,10,46,32,11,46.2,ink)
    p:box(0,11,46,32,13,46.2,white)
    p:lathe(10,33.6,2,1.4,y,1,edge,white)
    p:case(8.7,14,32.5,11.3,19,35,.45,edge,white)
    p:box(9,17.4,34.9,11,19,38,steel)
    p:box(9,16.3,37,11,17.4,38,ink)
    p:box(9.4,18.95,33,10.6,19.1,37.7,white)
end
-- The orange lid ends at row 22. Below it each door has its own dark
-- pull with a lavender upper edge, separated by a one-row gasket.
local up,along=1/Mesh.indoorRise,1/Mesh.indoorDepth
local enamel=G.panel(15,7*up,2,.4,.1,1)
local function fridge(p)
    local f,h=32+9*along,18*up
    local rim,shade=0x52526a,0xbd624a
    p:foot(8.5,38,13,13,.61)
    p:case(1.5,0,32.5,15.5,2*up,f-.42,.5,rim)
    p:case(1,2*up,32,16,h-up,f-2,.45,shade)
    p:case(1,h-up,32,16,h,f,1,rim)
    p:top(2,15,32,32+along,h+.03,2,13,13,1,1,21)
    p:top(1,16,32+along,f,h+.03,1,14,15,8,1,21)
    p:front(2,15,h-up,h,f+.03,2,22,13,1)
    p:box(1,9*up,f-2,16,10*up,f-.24,rim)
    p:front(2,15,0,2*up,f-.39,2,38,13,2)
    for i=0,1 do
        local y=(2+i*8)*up
        local skin=G.art(1,31-i*8,15,7,21,1.15)
        p:shape(enamel,{body=rim,edge=rim,front=skin},{8.5,y,f-1})
        p:box(3,y+2.3*up,f,5,y+4.4*up,f+.75,rim)
        p:box(3,y+4.4*up,f,5,y+5*up,f+.75,0xc5bdd5)
    end
end
-- The side posts project one row behind the lid. Set the middle plinth
-- back from the two feet so the grey floor strip stays on the floor.
local function drawers(p,open)
    local f,back,h=32+8*along,32+along,14*up
    local wood,rim=0xac9441,0x52526a
    p:box(4,up,back+.4,12,h-up,f-2,rim)
    p:box(5,2*up,back,11,h-2*up,back+.4,wood)
    p:box(4,h-up,back,12,h,f,wood)
    p:top(4,12,back,f,h+.03,4,19,8,7,1,21)
    for _,x in ipairs({0,12}) do
        p:box(x,0,32,x+4,h,f,rim)
        local side=x==0 and -.02 or .02
        p:box(x+side,up,33,x+4+side,h-up,f-1,wood)
        p:top(x,x+4,32,f,h+.03,x,18,4,8,1,21)
        p:front(x,x+4,0,h,f+.03,x,26,4,14,1.15,21)
    end
    -- Both six-row faces include their own trim. Meet on the gold
    -- strip at row 32 without exposing an extra band of dark backing.
    for i=0,1 do
        local y=(1+i*6)*up
        if i==0 and open then
            -- The emptied well keeps its painted sides above the drawer.
            p:front(4,12,3*up,y+6*up,f-.06,4,33,8,4,1.15,21)
            pulled(p,4,12,f,39,42)
            goto continue
        end
        p:box(4,y,f-2,12,y+6*up,f-.8,rim)
        p:case(4,y,f-.8,12,y+6*up,f-.06,.2,wood)
        p:front(4,12,y,y+6*up,f,4,33-i*6,8,6,1.15,21)
        p:box(7,y+3.35*up,f-.06,8,y+4*up,f+.46,rim)
        ::continue::
    end
    p:foot(8,37,15,10,.55)
end
local function tv(p)
    local base,h=7/Mesh.indoorRise,16/Mesh.indoorRise
    local f=35+7/Mesh.indoorDepth
    p:foot(8,38,14,12,.58)
    p:light(8,f,20,19,.028,.052,.075)
    p:case(.5,0,33,15.5,base-1,f,1,ink)
    p:front(0,16,up,base,f+.05,0,32,16,6)
    p:front(1,15,0,up,f+.05,1,38,14,1)
    p:box(0,base-1.4,33,16,base,f+.5,ink)
    -- The smaller tube housing protrudes behind the full-width bezel.
    p:case(2,base,32,14,h-.5,39,1.5,edge,steel)
    p:top(3,13,32,35,h-.45,3,13,10,3,1.03,21)
    p:case(0,base,35,16,h,f,1,ink)
    p:top(0,16,35,f,h+.04,0,16,16,7,1.02,21)
    p:front(0,16,base,h,f+.06,0,23,16,9,1.12,21)
    for _,x in ipairs({0,15}) do p:box(x,base,f-.95,x+1,h,f+.7,ink) end
    p:box(1,h-1,f,15,h,f+.7,ink)
    for x=6,9,3 do p:box(x,base-1.3,f+.45,x+1,base,f+.75,white) end
end
local deskFrame=G.cutBox(32,8/Mesh.indoorRise,12,{{4,0,24,8}})
-- The eight bezel rows sit above a separate five-row drive. The screen
-- shares the bezel chart so the live power tile changes both together.
local pixelRise=1/Mesh.indoorRise
local monitor=G.cutBox(14,8*pixelRise,4,{{2,2*pixelRise,10,5*pixelRise,.55}})
local drive=G.panel(12,5*pixelRise,10,.75,.22,1)
local function computer(p,h)
    local pitch=1/Mesh.indoorDepth
    local front=32.4+7*pitch
    local base=h+5*pixelRise
    local cap=base+8*pixelRise
    p:shape(drive,{body=0x797985,edge=ink,front=G.art(2,26,12,5,21,1.14)},{8,h,37.7})
    local face=G.art(1,18,14,8,21,1.15)
    p:shape(monitor,{body=ink,left=steel,reveal=0x52526a,front=face,inset=face},{8,base,front-2})
    -- The tube narrows twice at the rear. Only the centre eight pixels
    -- reach the back edge of the lid, clear of the wallpaper on each side.
    local function shell(x,start,stop)
        local z=32.4+(start-11)*pitch
        local Z=32.4+(stop-11)*pitch
        if z<front-4 then p:box(x,base,z,16-x,cap,math.min(Z,front-4),steel) end
        p:top(x,16-x,z,Z,cap+.04,x,start,16-2*x,stop-start,1.04,21)
    end
    shell(4,11,12)
    shell(2,12,13)
    shell(1,13,18)
end
local stool=G.panel(10,9,2,1.4,.45,2)
local function desk(p)
    local h,d=8/Mesh.indoorRise,11/Mesh.indoorDepth
    local f=32+d
    p:shape(deskFrame,{body=0x91753b,reveal=ink,front=ink},{16,0,f-6})
    for _,x in ipairs({0,28}) do p:front(x,x+4,0,h-2,f+.05,x,34,4,6) end
    p:box(0,h-2,32,32,h,f,ink)
    -- The right edge of the checked cloth is a dark outline. Keep it
    -- at the outer edge only, with the gold mat beneath the drive.
    p:top(1,15,32,f,h+.04,15,21,14,11)
    p:top(15,32,32,f,h+.04,15,21,17,11)
    p:top(1,15,f-1/Mesh.indoorDepth,f,h+.06,1,31,14,1)
    p:foot(16,39,29,12,.48)
    if p.g:mid(p.u+1,p.v+2)==0x291 then
        p:box(20,2,f-5,28,h-2,f,ink)
        p:front(20,28,2,h-2,f+.12,20,34,8,5)
    end
    p:front(0,32,h-2,h,f+.06,0,32,32,2)
    computer(p,h+.06)
    p:light(8,f,25,19,.033,.062,.105)
    for _,x in ipairs({4,10}) do
        for _,z in ipairs({44,50}) do p:box(x,0,z,x+2,4.2,z+2,ink) end
    end
    p:shape(stool,{body=ink,edge=0x558ac4,front=G.art(4,38,8,6)},{8,5,52.5,pitch=-math.pi/2})
    p:foot(8,48,10,9,.42)
end
local fixtures={sink=D.sink,hutch=D.hutch,tv=tv,fridge=fridge,drawers=drawers,desk=desk,clinic_pc=F.terminal,
    wall_plant=function(p) F.plant(p,8,39,.94) end,
    ransacked_hutch=function(p) D.hutch(p,true,true) end,
    ransacked_drawers=function(p) drawers(p,true) end}
-- Cracks around the burgled hole reach into the ransacked hutch's right
-- tile. Restore plain wallpaper behind the model, then lay those stamp
-- columns {first, past last} back over it at the two-row wall pitch.
local wallDamage={ransacked_hutch={24,32}}

local function backing(g,plain,wallpaper)
    if wallpaper then return unpack(wallpaper) end
    if g.wallStock then return unpack(g.wallStock) end
    -- Wallpaper is independent from flooring. Match the rest of the
    -- existing wall before selecting a surface to reveal behind a prop.
    local wallTone=false
    if plain[0x109] or plain[0x12b] then
        for x=g.x0,g.x1 do
            local q=g:mid(x,0)
            if q==0x9b or q==0x161 or q==0xd8 or q==0xb8 or q==0xc2 then wallTone=true; break end
        end
        g.wallStock=wallTone and {0x9b,0xa3,0x111} or {0x108,0x110,0x111}
        return unpack(g.wallStock)
    end
    if plain[1] then return 0x20,0x28,9 end
    if plain[0xa9] then return 0xa8,0xb0,0xb1 end
end
function D.fit(m,g,x,z,obj,plain,fill,isolated)
    local draw=fixtures[obj.key]
    if not draw and obj.key~="shelf" then return end
    local top,lower,floor=backing(g,plain,obj.wallpaper)
    if not top then return end
    if obj.wallpaper and not (g:sample(top) and g:sample(lower) and g:sample(floor)) then return end
    local width=obj.w
    local row=P.wallRow(g,x,z,width)
    for i=x,x+width-1 do
        g.panel[g.key(i,z-1)]=top
        g.panel[g.key(i,z)]=lower
        fill(i,z+1,1,1,floor)
    end
    -- Clinic terminals start one tile into local space, cabinets two.
    -- Both sample their UVs from the upper wallpaper tile.
    local origin=row-(obj.key=="clinic_pc" and 1 or 2)
    if draw then
        local p=P.at(m,g,x,origin,x,z-1)
        draw(p)
        local damage=wallDamage[obj.key]
        if damage and not isolated then
            local a,b=unpack(damage)
            -- The face carries the lower rows at native pitch. The rows
            -- above its top edge belong to the folded wall cap.
            local height=module("walls").profile(2)*16
            local rows=height*Mesh.indoorRise
            p:front(a,b,0,height,32.02,a,32-rows,b-a,rows,1.09)
        end
    else Models.draw(m,g,obj) end
    return true
end

local tableFloor={[0x4c]=0x45,[0xc8]=0xcc,[0x128]=0x12c,[0x165]=0x109,[0x172]=0x109}
local seatFloor={[0x4b]=0x45,[0x4e]=0x45,[0xc6]=0xcc,[0xc7]=0xcc,
    [0x126]=0x12c,[0x127]=0x12c,[0x16f]=0x109,[0x167]=0x109,[0x173]=0x109}
local foliage={[0x4f]=1,[0x5f]=1,[0xfe]=0xa9,[0xfd]=0xa9,[0x15d]=0x109,
    [0x15e]=0x109,[0x136]=0x109,[0x103]=0x109}
-- The full-size display table has a metal frame and four small
-- casters. The broad grey strip behind the wheels belongs to the floor.
function D.displayTable(p)
    local frame=0x4a4a5a
    p:support(2,2,13.25)
    p:foot(16,16,30,31,.54)
    for _,x in ipairs({1,27}) do
        for _,z in ipairs({.5,28.5}) do
            p:case(x+1,0,z+.5,x+3,3,z+3.5,.5,frame)
            p:box(x,2,z,x+4,9,z+4,frame)
            p:box(x+.65,2.7,z+.5,x+3.35,9,z+4.05,0x7b7b83)
            p:front(x+1,x+3,2.8,9,z+4.1,x+1,35,2,4,1.1)
        end
        p:box(x,7.5,4.5,x+4,9,28.5,frame)
    end
    p:case(0,9,-1.25,32,13.2,33.25,1,0x5a5a41)
    p:front(1,31,9.7,13.15,33.31,1,32,30,2)
    p:top(1,31,-.4,32.4,13.25,1,2,30,30,1.07)
end

function D.tableSet(p,broken,club,book)
    local w,h=club and club.w*16 or 32,12.27
    local wood,shine=club and 0xacac83 or oak,club and 0xeee6ac or 0xe7c66c
    p:support(w/16,2,h)
    p:foot(w/2,16,w-8,24,.51)
    for _,x in ipairs({2,w-5}) do
        for _,z in ipairs({2,27}) do
            -- Burgled house: a broken set keeps only a short stub of
            -- the front left leg. The burglary owner lays the rest down.
            if broken and x==2 and z==27 then
                p:case(x,6.5,z,x+3,9,z+3,.45,wood)
            else
                p:box(x,0,z,x+3,1.2,z+3,ink)
                p:case(x,1.2,z,x+3,9,z+3,.45,wood)
                p:box(x+1,1.2,z+2.9,x+2,8,z+3.1,shine)
            end
        end
        p:box(x,7,2,x+3,10,30,wood)
    end
    for _,z in ipairs({2,28}) do p:box(5,7,z,w-5,10,z+2,ink) end
    -- The pale tables have one full pixel of grey around the inlay.
    local inset=club and 0 or 1
    p:case(inset,9,inset,w-inset,12.2,32-inset,1,ink,club and 0x838383 or ink)
    p:front(2,w-2,9.1,12.15,32.06-inset,2,25,w-4,2)
    if book then
        -- Both halves have identical inlay. Reflect the untouched half
        -- so the cover and its shadow disappear from the wood.
        p:top(1,16,1,31,h,31,1,-15,24,1.07)
        p:top(16,31,1,31,h,16,1,15,24,1.07)
    else
        p:top(1,w-1,1,31,h,1,1,w-2,24,1.07)
    end
    return h
end

function D.loose(m,g,x,z,obj,fill)
    local id=obj.mid
    if obj.key=="ship_bin" then
        local blue=id==0x289
        fill(x,z,1,1,blue and 0x298 or 0x299)
        local p=P.at(m,g,x,z)
        local d=blue and 11 or 9
        p:foot(8,8,d,d,.54)
        p:shape(blue and blueBin or steelBin,blue and blueEnamel or greyEnamel,{8,0,8})
        obj.drawn=true
    elseif obj.key=="dining_table" then
        fill(x,z,2,2,tableFloor[id])
        D.tableSet(P.at(m,g,x,z))
    elseif obj.key=="chair" then
        fill(x,z,1,1,seatFloor[id])
        Models.draw(m,g,obj)
    elseif obj.key=="floor_plant" then
        fill(x,z-1,1,2,foliage[id])
        F.plant(P.at(m,g,x,z),8,8,.95)
    else return false end
    return true
end
return D
