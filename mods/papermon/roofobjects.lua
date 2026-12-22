-- Rooftop fixtures. Keep signs and labels at the original pixel pitch.
local _,module=...
local G,P=module("geometry"),module("parts")
local ink,slate,mint,blue=0x52526a,0x838393,0xe6f6ee,0xbdc5d5
local R={}
local draw={}
local room=G.cutBox(62,30,106,{{14,0,18,24,11}})
local jamb=G.cutBox(24,27,3,{{3,0,18,24}})
local function plaque(p,x,z,y,u,v,w,h)
    p:case(x,y,z,x+w,y+h,z+1.5,.5,ink)
    p:front(x,x+w,y,y+h,z+1.56,u,v,w,h,1.15,21)
end

function draw.condo_cabin(p)
    p:shape(room,{body=0xbdc5c5,reveal=0x737387,inset=0x414055},{32,0,56})
    for _,span in ipairs({{1,12},{36,63}}) do
        local l,r=unpack(span)
        p:box(l,0,109,r,2,110,ink)
        p:box(l,2,109,r,9,110,0x627bb4)
    end
    -- Keep both skirting returns outside the room shell. A flush
    -- overlapping side wall z-fights when the camera orbits the cabin.
    for _,x in ipairs({.5,63}) do
        p:box(x,0,3,x+.5,2,109,ink)
        p:box(x,2,3,x+.5,9,109,0x627bb4)
    end
    p:shape(jamb,{body=slate,front=0xacaca4,reveal=ink},{24,0,110.5})
    p:box(12,26,112,36,27,112.3,0xffffff)
    p:box(15,.02,98,33,.8,112.25,slate)
    plaque(p,40,109,13,40,91,16,10)
    p:box(0,30,1,64,32,111,ink)
    p:box(0,32,1,64,36,111,0xb4b4a4)
    p:box(0,36,1,64,37,111,0x62627b)
    p:box(1,37,2,63,37.25,110,0xeeeeee)
    for x=8,56,16 do p:foot(x,107,19,10,.5) end
end

-- Turn the cut face upward. Its inset is the soil, and the original
-- seven front rows wrap the south wall with no second face beneath.
local Mesh=module("mesh")
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
local rim,span,well=9/rise,13/depth,6
local trough=G.cutBox(28,span,7/rise,{{2.5,3,23,span-6,well}})
local troughPaint={body=0x5294c5,left=ink,right=ink,front=0x9cd5ff,reveal=0x426283,
    inset=0x594a41,base=G.art(2,29,28,-7,21,1.16)}
local blade=G.leaf(8.8,3.8,.85,.58,.25,5)
local fan=G.leaf(7.5,3.3,1,.48,.25,5)
local sprig=G.leaf(6.6,3,.75,.41,.25,5)
local fresh={edge=0x397352,back=0x529452,light=0xa4ffb4,body=0x6ac56a}
local shade={edge=0x396a52,back=0x397352,light=0x6ac56a,body=0x529452}
function draw.roof_planter(p)
    -- Align the rear rim with the last two pixels of the approach.
    -- Keep the UV origin at the painted tile above the blocked row.
    p.z=p.z+(14+span-30)/16
    local rear=30-span
    for _,x in ipairs({5,21}) do p:box(x,0,17,x+6,1/rise,30,ink) end
    p:box(3,1/rise,rear,29,2/rise,30,ink)
    p:shape(trough,troughPaint,{16,5.5/rise,30,pitch=-math.pi/2})
    p:box(2,rim,rear,30,rim+.12,rear+1/depth,ink)
    for _,x in ipairs({2,29}) do p:box(x,rim,rear+1/depth,x+1,rim+.12,30,ink) end
    for _,x in ipairs({9,20}) do
        p:box(x,rim,rear,x+3,rim+1/rise,rear+1.2,ink)
        p:box(x,rim,rear+1.2,x+3,rim+1/rise,rear+2.7,0x9cd5ff)
    end
    -- Three rosettes start below the near lip. Stagger the outer leaves
    -- so the pale folds stay separate at the field camera's pixel pitch.
    for _,x in ipairs({9,16,23}) do
        local y,z=rim-well,x==16 and 21.6 or 21
        p:shape(blade,fresh,{x,y,z,pitch=1.09})
        for _,sign in ipairs({-1,1}) do
            p:shape(fan,fresh,{x,y,z,pitch=1.03,yaw=sign*.98})
            p:shape(sprig,shade,{x,y,z,pitch=.97,yaw=sign*1.95})
        end
        p:shape(sprig,fresh,{x,y,z,pitch=1.04,yaw=math.pi})
    end
    p:foot(16,25,20,11,.52)
end

local slots={}
for i=0,6 do slots[#slots+1]={4+i*4,5,2,5} end
local barrier=G.cutBox(31,13,1.5,slots)
function draw.roof_barrier(p)
    for x=0,64,32 do
        p:box(x+.5,0,3,x+31.5,2,13,ink)
        p:shape(barrier,{body=0x944a41,front=0xbd624a,reveal=ink},{x+16,2,10.25})
        p:box(x+.5,15,9,x+31.5,16,11.5,0xe68b62)
        p:box(x+.5,4,11,x+31.5,5,11.3,0xe68b62)
        p:foot(x+16,9,22,9,.5)
    end
end

-- Two independent illuminated shelves above the delivery chute. The
-- cabinet fills one tile, with a one-pixel seam on each outer edge.
local orange,gold,lemon=0xcd734a,0xeeac52,0xeed552
local machine=G.cutBox(16,31,12,{
    {1.5,22,13,7.5,2.5},{1.5,12,13,7.5,2.5},
    {2,2,8,4,3.5},{11,6,3,1.5,1}
})
local can=G.lathe({{0,0},{1,0},{1.18,.4,"label"},{1.18,4.7,"rim"},
    {1,5.1,"rim"},{0,5.1}},8)
local lime,grape,berry=0x83bd39,0x9c8bac,0xd97552
local stock={{lime,grape,berry,grape},{berry,lime,grape,berry}}
function draw.roof_vending(p)
    for _,x in ipairs({1,12}) do p:box(x,0,18,x+3,2,29,ink) end
    p:box(0,1.5,17,16,2,29,ink)
    p:shape(machine,{body=0xb55a39,front=orange,reveal=ink,inset=0x39394a},{8,2,23})
    for _,x in ipairs({0,15}) do p:box(x,2,29,x+1,33,29.3,ink) end
    p:box(0,33,17,16,34,29.3,ink)
    p:box(1,34,18,15,34.2,28.5,lemon)
    p:box(1,31.5,29,15,33,29.3,gold)
    for i,row in ipairs(stock) do
        local y=14+(i-1)*10
        p:box(1.5,y,26.5,14.5,y+7.5,26.7,0xf6ffff)
        for j,label in ipairs(row) do
            local x=3.5+(j-1)*3
            p:shape(can,{body=slate,label=label,rim=0xf6ffff},{x,y,28})
            p:box(x-.65,y+2,29,x+.65,y+2.9,29.22,0xf6ffff)
            p:box(x-.75,y-1.6,29,x+.75,y-.7,29.4,lemon)
        end
        p:box(1.5,y-.5,29,14.5,y+.35,29.45,gold)
    end
    p:box(2,4,25.5,10,5,29.4,slate)
    p:box(3,4,29.4,9,5,29.6,blue)
    p:box(11,6,29,14,7,29.3,0x8b7b52)
    p:foot(8,25,12,11,.52)
end

function draw.roof_bin(p)
    module("domestic").wastebasket(p,11.5,9,9)
end

-- The binding and centre share a single level. The outer chair legs
-- straddle both, so a stepped stack of panels leaves part of each foot
-- unsupported or buried in the mat.
local matHeight=.4
local function patioMat()
    local s=G.new()
    local function border(inset,y,clip)
        local l,r,t,b=inset,64-inset,8+inset,64-inset
        return {{l+clip,y,t},{r-clip,y,t},{r,y,t+3},{r,y,b-3},
                {r-clip,y,b},{l+clip,y,b},{l,y,b-3},{l,y,t+3}}
    end
    local ring=border(0,0,0)
    local function band(nextRing,colour)
        for i=1,#ring do
            local j=i%#ring+1
            s:face(ring[i],nextRing[i],nextRing[j],ring[j],colour)
        end
        ring=nextRing
    end
    s:cap(ring,{32,0,36},{1,0,0},{0,0,-1},64,56,false,"edge")
    band(border(0,matHeight,0),"edge")
    band(border(1,matHeight,0),"edge")
    band(border(3,matHeight,3),"binding")
    s:cap(ring,{32,matHeight,36},{1,0,0},{0,0,-1},64,56,true,"pile")
    return s
end
local mat=patioMat()
local weave={edge=ink,binding=0x9c8bac,pile=0xcdacde}
function draw.patio_mat(p)
    p:shape(mat,weave)
end

-- The plate has a broad toe. Round the corners of its footprint without
-- stretching the neck into a long thin ellipse.
local function tableBase()
    local s=G.lathe({{0,0},{6.7,0},{6.7,1.35,"steel"},{5.6,2.1,"steel"},
        {3.6,3,"shade"},{3.6,12,"shade"},{7,14},{0,14}},20)
    for _,v in ipairs(s.vertices) do
        if v[2]<3 then
            local r=math.sqrt(v[1]^2+v[3]^2)
            local k=r==0 and 1 or 1+.65*(1-math.max(math.abs(v[1]),math.abs(v[3]))/r)
            v[1],v[3]=v[1]*k,v[3]*k*2+1.5
        end
    end
    return s
end

-- The cloth turns down at the lavender welt. Only the narrow tucks
-- lift the hem by one screen pixel. Keep the flats between them wide.
local function tablecloth()
    local s,top,under,rows=G.new(),{},{},{}
    local stations={4,5,7,8,9,10,12,13,14,15,17,18,19,20,22,23,24,25,27,28}
    for side=0,3 do
        local function point(u,r,y)
            local x,z=u,-r
            for _=1,side do x,z=-z,x end
            return {x,y,z*17/16}
        end
        for _,i in ipairs(stations) do
            local x,u=math.min(i,32-i),i-16
            local tuck=x==4 or x==8 or x==9 or x==13 or x==14
            local y,r=tuck and 9.9 or 8.65,tuck and 15.78 or 16
            local cap=point(u*.94,14,17)
            local bottom=point(u*.96,14.7,14)
            top[#top+1],under[#under+1]=cap,bottom
            rows[#rows+1]={cap,point(u*.97,15,17),point(u,16,16.9),
                point(u,(r+16)*.5,13),point(u,r,y+1/rise),point(u,r,y),
                point(u,r-.68,y),bottom,tuck=tuck,side=side}
        end
    end
    s:cap(top,{0,17,0},{1,0,0},{0,0,-1},32,34,true,"linen")
    s:cap(under,{0,14,0},{1,0,0},{0,0,-1},32,34,false,"shade")
    for i,a in ipairs(rows) do
        local b=rows[i%#rows+1]
        local front=a.side==2 or b.side==2
        local crease=a.tuck and b.tuck and a.side==b.side
        local function band(j,colour)
            s:face(a[j],b[j],b[j+1],a[j+1],colour)
        end
        band(1,a.side==2 and b.side==2 and "linen" or "welt")
        band(2,front and "welt" or "ink")
        band(3,"cloth")
        band(4,crease and "pleat" or "cloth")
        band(5,"ink")
        band(6,"ink")
        band(7,"shade")
    end
    return s
end
local pedestal,cloth=tableBase(),tablecloth()
local linen={linen=mint,welt=blue,cloth=G.solid(blue,1.16),
    pleat=slate,ink=ink,shade=slate}
function draw.patio_table(p)
    p:shape(pedestal,{body=ink,steel=0x9cacac,shade=slate},{16,0,20})
    p:shape(cloth,linen,{16,0,20})
    p:foot(16,20,21,21,.48)
    p:support(2,2,17)
end

-- The store entrance faces west. The two wings share one roof line.
local function cornice(p,l,t,r,f)
    p:box(l,31,t,r,33,f,slate)
    p:box(l,33,t,r,36,f,0x9cacac)
    p:box(l,36,t,r,37,f,ink)
end
-- The west wall extends from row 63 to 135. Cut the same 18-pixel
-- opening through the skirting and plaster, centred on the landing.
local storeWall={}
for _,band in ipairs({{0,2,ink},{2,8,0x9cacac},{8,31,blue}}) do
    local y,top,colour=unpack(band)
    storeWall[#storeWall+1]={
        shape=G.cutBox(72,top-y,30,{{32,0,18,math.min(24,top)-y,10}}),
        paint={body=colour,reveal=slate,inset=0x414055},pose={64,y,99,yaw=-math.pi/2}
    }
end
local function storeDoor(p)
    for _,band in ipairs(storeWall) do p:shape(band.shape,band.paint,band.pose) end
    p:shape(jamb,{body=slate,front=ink,reveal=ink},{48.5,0,104,yaw=-math.pi/2,scale={1,1,1/3}})
    p:box(48,0,95,59,.45,113,slate)
    -- Seven narrow ridges cross the orange shade. The red valance
    -- hangs from the south end, leaving the western approach clear.
    local back,front=104-12.5/depth,104+12.5/depth
    local hem=31-5/rise
    p:box(40,27,back,41,31,front,0x625a41)
    p:box(41,27,back,49,30.5,front,gold)
    for i=0,6 do
        local z=back+4*i/depth
        p:box(41,30.5,z,49,31,z+1/depth,lemon)
    end
    p:box(40,hem,front-1,41,27,front,0x625a41)
    p:box(41,hem,front-1,49,27,front,orange)
    p:front(41,48,hem,31,front+.04,41,99,7,5)
end
-- The painted roof starts above the deck. Align the raised model
-- with the outside edge of the rear curb, keeping the entrance fixed.
local deckBack=24
function draw.store_cabin(p)
    p:box(1,0,deckBack+1,79,2,63,ink)
    p:box(1,2,deckBack+1,79,8,63,0x9cacac)
    p:box(1,8,deckBack+1,79,31,63,blue)
    cornice(p,0,deckBack,80,64)
    cornice(p,48,64,80,136)
    p:box(1,37,deckBack+1,79,37.25,63,mint)
    p:box(49,37,63,79,37.25,135,mint)
    plaque(p,17,63,12,17,46,14,10)
    p:box(32,0,88,48,.25,120,ink)
    p:case(33,.25,89,48,.45,119,2,0x9c8bac,0xcdacde)
    storeDoor(p)
    p:foot(24,62,36,10,.48)
    p:foot(50,99,11,44,.48)
    p:foot(64,134,24,10,.48)
end

-- Each tile has a hollow green loop between two uprights. Turn the
-- same casting around the corners, keeping the pitch fixed on every run.
local green,edge,glint=0x299c62,0x396a52,0x5acd73
local loop=G.lathe({{2,-.8},{3.8,-.8,"edge"},{3.8,.8},{2,.8,"edge"},{2,-.8}},8)
local enamel={body=green,edge=edge}
local function rails(p,width,front,house)
    local left,right,back,near=12,width-12,deckBack+8,front-10
    local function run(side,a,b,c,first)
        local function bar(l,y,t,r,Y,f,colour)
            if side then p:box(c+t,y,l,c+f,Y,r,colour)
            else p:box(l,y,c+t,r,Y,c+f,colour) end
        end
        bar(a,6,-1.5,b,8,1.5,edge)
        bar(a,8,-1.5,b,9,1.5,green)
        bar(a,9,-1,b,10,1,glint)
        bar(a,21,-1.75,b,22,1.75,ink)
        bar(a,22,-1.75,b,24,1.75,green)
        bar(a,24,-1.75,b,25,1.75,edge)
        bar(a,25,-1,b,25.25,1,glint)
        for x=first,b-5,16 do
            for _,u in ipairs({x-4.25,x+4.25}) do
                bar(u-1,10,-1,u+1,21,1,edge)
                bar(u-.5,10,-1.05,u+.5,21,1.05,green)
            end
            p:shape(loop,enamel,{side and c or x,15,side and x or c,
                pitch=math.pi/2,yaw=side and math.pi/2 or 0})
        end
    end
    local function curb(l,t,r,f)
        p:box(l,0,t,r,2,f,ink)
        p:box(l,2,t,r,6,f,slate)
        p:box(l,6,t,r,6.5,f,blue)
    end
    p.g.overlook.deckBack=p.z+deckBack/16
    curb(0,deckBack,house,back+8)
    curb(width-16,deckBack,width,back+8)
    curb(0,front-16,width,front)
    for _,x in ipairs({left,right}) do
        local l=x==left and 0 or width-16
        curb(l,back+8,l+16,front-16)
        run(true,back+2,near-2,x,back+10)
        for _,z in ipairs({back,near}) do
            p:box(x-2,6.5,z-2,x+2,25,z+2,edge)
            p:box(x-1,25,z-1,x+1,25.25,z+1,glint)
        end
    end
    run(false,left+2,house,back,24)
    run(false,width-16,right-2,back,width)
    run(false,left+2,right-2,near,24)
end

function R.fit(m,g,obj,fill)
    local x,z,key=obj.x,obj.z,obj.key
    -- Leave the four seats and table available to the furniture pass.
    if key=="patio_mat" then
        fill(x,z,4,1,0x2b8)
        fill(x,z+3,4,1,0x2b8)
    elseif key=="store_cabin" then
        if g.overlook then
            local w,f=g.overlook.width,g.overlook.link.front
            -- Restore bare railing tiles only. A fixture may start in the
            -- second rail row and still needs its own furniture dispatch.
            for row=z+1,z+2 do
                for i=0,x-1 do
                    if not g:at(i,row).object then fill(i,row,1,1,0x2b8) end
                end
            end
            fill(0,f-2,w,2,0x2b8)
            for _,column in ipairs({0,w-1}) do fill(column,z+1,1,f-z-3,0x2b8) end
            rails(P.at(m,g,0,z),w*16,(f-z)*16,x*16)
        end
        fill(x,z,5,4,0x2b8)
        fill(x+2,z+4,3,4,0x2b8)
    elseif key=="patio_table" then
        fill(x,z,2,2,0x2b8)
    else
        local condo=key=="condo_cabin" or key=="roof_barrier" or key=="roof_planter"
        fill(x,z,obj.w,obj.h,condo and 0x306 or 0x2b8)
    end
    local onMat=key=="patio_chair" or key=="patio_table"
    local p=P.at(m,g,x,z,nil,nil,onMat and matHeight/16 or 0)
    if obj.root=="chair" then module("models").draw(m,g,obj,p)
    else draw[key](p,obj) end
end
return R
