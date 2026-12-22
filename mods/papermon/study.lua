-- Tables and seating can share cells with floors, books and equipment.
-- Match the whole footprint before assigning any ink to a surface.
local _,module=...
local P,W,D=module("parts"),module("worktops"),module("domestic")
local Art=module("art")
local Models=module("models")
local Mesh=module("mesh")
local G=module("geometry")
local S={}
local edge,stone,trim=0x52526b,0x9494a0,0x7b7b7b

-- A side view can be printed over two or three cells. Follow the
-- armrests to their end. Slots identify material fragments, not rooms.
local benches={
    [0x362]={0x36a,nil,0x334,false}, [0x363]={0x36b,nil,0x334,true},
    [0x30f]={0x317,nil,0x2e0,false}, [0x2b0]={0x2b8,0x2c0,0x29e,true},
    [0x2e5]={0x2de,0x2e6,0x082,true}, [0x2e4]={0x2e3,0x2eb,0x081,false},
    [0x2cb]={0x304,0x2d3,0x281,false}
}
-- One long seat with a rolled back. Keep the four stitched marks in
-- their native positions and retain three independent sitting points.
local rolledBack=G.panel(45,11.4,4,3.8,1,4)
local function settee(p)
    local leather,light,shade=0xe69441,0xffcd8b,0xb46218
    p:case(.8,.84,1,47.2,5.08,15,.86,edge,leather)
    for _,x in ipairs({1.93,44}) do
        for _,z in ipairs({1.57,12.55}) do p:case(x,0,z,x+2,1.19,z+2,.22,shade) end
    end
    p:shape(rolledBack,{body=leather,edge=0xe6ac5a,front=shade},{24,3.8,2})
    p:front(6,42,7.36,12.65,4.03,6,-3,36,5,1.1,21)
    for _,x in ipairs({0,43.5}) do
        p:case(x,3.8,3,x+4.5,9.7,16,.9,shade,leather)
        p:case(x+.25,9.6,3.25,x+4.25,10,15.75,.65,leather,0xe6ac5a)
        p:front(x+.5,x+4,4,9.7,16.02,x+.5,9,3.5,4,1.1,21)
    end
    p:case(4.5,4.9,4,43.5,7.32,15.75,.8,shade,light)
    p:top(5.5,42.5,4.3,15,7.34,6,3,36,7,1.09,21)
    p:front(5.5,42.5,4.9,7.32,15.78,6,10,36,2,1.1,21)
    p:foot(24,8,42,10,.63)
    for j=0,2 do P.at(p.m,p.g,p.x+j,p.z):cushion(7.32) end
end

-- One two-seat frame faces the table from three directions. The printed
-- headrest crosses the carpet border, but only the seats carry people.
local clubBack=G.panel(31.8,13.7,5.1,5.9,1,4)
local clubPad=G.panel(22,11.4,2.9,1.8,.85,2)
local clubArm=G.panel(4.95,12,6.6,2.4,.95,3)
local function clubSofa(p,side)
    local gold,mid,shade,welt=0xeeb45a,0xcd9c5a,0xbd835a,0x83735a
    local yaw=side and (side=="left" and 1 or -1)*math.pi/2 or 0
    local w,d=side and 16 or 32,side and 32 or 16
    local function pose(x,y,z,flat)
        local a,b=math.cos(yaw),math.sin(yaw)
        return {w/2+x*a+z*b,y,d/2+z*a-x*b,yaw=yaw,pitch=flat and -math.pi/2 or 0}
    end
    for _,x in ipairs({3,w-3}) do
        for _,z in ipairs({3,d-3}) do
            p:case(x-1.55,0,z-1.55,x+1.55,.83,z+1.55,.6,edge)
            p:case(x-1.1,.72,z-1.1,x+1.1,2.54,z+1.1,.3,0xacac83)
        end
    end
    p:case(.7,1.92,.7,w-.7,4.7,d-.7,.9,edge,welt)
    p:case(.6,2.66,.6,w-.6,4.78,d-.6,.9,shade,welt)
    local front=side and shade or G.art(3,11,26,9,21,1.1)
    p:shape(clubBack,{body=gold,edge=mid,front=front,back=shade},pose(0,3.98,-5.45))
    if side then
        -- Run the dimpled strip along the rolled crest, away from the rug.
        local a=side=="left" and 1 or 11
        p:top(a,a+4,6,26,17.7,a,3,4,22,1.08,21)
    end
    for _,x in ipairs({-13.45,13.45}) do
        p:shape(clubArm,{body=shade,edge=mid,front=gold},pose(x,6.61,7.92,true))
    end
    p:shape(clubPad,{body=shade,edge=mid,front=gold},pose(0,5.87,7.76,true))
    p:foot(w/2,d/2,w-5,d-5,.62)
    p:cushion(7.32)
    P.at(p.m,p.g,p.x+(side and 0 or 1),p.z+(side and 1 or 0)):cushion(7.32)
end

local function upholstery(p,length,back,source)
    local blue,light,shade=0x8cb5de,0xbde6ff,0x5a84b5
    local depth=16*length
    p:case(1.02,.84,.8,14.98,5.08,depth-.8,.86,edge,blue)
    for _,a in ipairs({1.57,12.55}) do
        for _,l in ipairs({1.93,depth-4}) do p:case(a,0,l,a+2,1.19,l+1.97,.22,0x8e7045) end
    end
    local t=back and .38 or 12.21
    p:case(t,3.8,.56,t+3.41,14.39,depth-.56,.82,shade,light)
    p:case(t+.21,13.89,1.06,t+3.2,14.72,depth-1.06,.47,blue,light)
    local a,b=back and 3.71 or .32,back and 15.68 or 12.29
    for _,i in ipairs({.27,depth-3.31}) do
        p:case(a,4.55,i,b,9.61,i+3.04,.71,shade,blue)
        p:case(a+.2,9.52,i+.21,b-.2,10.06,i+2.83,.5,blue,light)
    end
    for j=0,length-1 do
        local l=j==0 and 3.22 or j*16+.035
        local r=j==length-1 and depth-3.22 or (j+1)*16-.035
        p:case(a+.11,4.91,l,b-.11,7.28,r,.6,blue,light)
        local u=back and 6.28 or 3.27
        local v=length==2 and 11.35 or 2.34
        source:top(a+.61,b-.61,l+.46,r-.46,7.32,u,v,5.45,3.61,1.08)
        p:foot(8,j*16+8,10,12,.63)
        P.at(p.m,p.g,p.x,p.z+j):cushion(7.32)
    end
end
local function sofa(m,g,x,z,id,fill)
    local b=benches[id]
    if b and g:mid(x,z+1)==b[1] and (not b[2] or g:mid(x,z+2)==b[2]) then
        local n=b[2] and 3 or 2
        for j=z,z+n-1 do if g:at(x,j).coll~=0 then return end end
        local ts=g.sources[g.primary]
        local tile=Art.tile(ts,b[1])
        local i=b[4] and 7 or 6
        if not tile or Art.pixel(ts,tile,i,2)~=Art.pixel(ts,tile,i+1,2) then return end
        local p=P.at(m,g,x,z)
        fill(x,z,1,n,b[3])
        upholstery(p,n,b[4],n==2 and p or P.at(m,g,x,z,x,z+1))
        return true
    end
end

-- Keep the full-width stitching, both arms and the two painted feet.
-- The back, cushion and rail meet at source rows 19 and 26.
local function wallSofa(p,n,orange)
    local w=n*16
    -- Resolve all joins from the painted feet. One horizontal source
    -- row spans d along the floor and one upright row spans h in height.
    local d,h=1/Mesh.indoorDepth,1/Mesh.indoorRise
    local seam=16-7*d
    local leg,seat,arm,back=2*h,6*h,8*h,13*h
    local rail=orange and 6 or 5
    local shoulder=orange and 2 or 0
    p:box(0,leg,seam,w,seat-.04,15.95,edge)
    if not orange then p:box(0,leg,seam-3*d,w,back-.04,seam-.05,edge) end
    -- Leave ink at the stepped corners instead of sampling wallpaper.
    for i=0,2 do
        local inset=shoulder+2-i
        local z=seam-(3-i)*d
        if orange then p:box(inset,leg,z,w-inset,back-.04,z+d-.05,edge) end
        p:top(inset,w-inset,z,seam-(2-i)*d,back,inset,9+i,w-2*inset,1)
    end
    if orange then
        -- The stitched shoulders reach the full width four rows below
        -- the fold. Each strip keeps the adjacent vent and wall out.
        p:front(2,w-2,10*h,back,seam,2,12,w-4,3)
        p:front(1,w-1,9*h,10*h,seam,1,15,w-2,1)
        p:front(0,w,seat,9*h,seam,0,16,w,3)
    else p:front(0,w,seat,back,seam,0,12,w,7) end
    p:top(rail,w-rail,seam,16,seat,rail,19,w-2*rail,7)
    p:front(rail,w-rail,leg,seat,16,rail,26,w-2*rail,4)
    for _,x in ipairs({0,w-rail}) do
        p:box(x,seat,seam,x+rail,arm-.04,15.95,edge)
        p:top(x,x+rail,seam,16,arm,x,17,rail,7)
        local foot=x==0 and 1 or w-rail
        local r=foot+rail-1
        if orange then
            p:box(foot+1,0,13,r-1,leg,15.95,edge)
            p:front(x,x+rail,3*h,arm,16,x,24,rail,5)
            p:front(foot,r,h,3*h,16,foot,29,rail-1,2)
            p:front(foot+1,r-1,0,h,16,foot+1,31,rail-3,1)
        else
            p:box(foot,0,13,r,leg,15.95,edge)
            p:front(x,x+rail,leg,arm,16,x,24,rail,6)
            p:front(foot,r,0,leg,16,foot,30,rail-1,2)
        end
    end
    for i=0,n-1 do
        p:foot(i*16+8,8,12,10,.63)
        P.at(p.m,p.g,p.x+i,p.z):cushion(seat)
    end
end

-- Lift books out of a printed desktop. Turning the covers into solids
-- leaves the wood grain running under them, without a second copy.
-- Each page block has a low binding, a raised shoulder and a thinner
-- outer edge. Extruding the section closes both ends of the page fan.
local function pages(w)
    return G.extrude({{.35,0},{w,0},{w,1.35,"paper"},{w*.68,2.1,"paper"},{.35,.93}},1)
end
local journalPages,schoolPages=pages(6.6),pages(5.45)
local paper={body=0xb4b4a4,front=0xd5dede,back=0x9494a4,paper=0xffffff}
local function spread(p,x,y,z,school)
    local half,d=school and 6.5 or 7.5,school and 8.3 or 11.6
    local cover=school and 0x5294c5 or 0xcd5241
    p:case(x-half,y,z-d/2,x+half,y+.85,z+d/2,.7,edge,cover)
    p:box(x-half+.2,y+.8,z-d/2+.1,x+half-.2,y+1,z+d/2-.1,cover)
    p:box(x-.42,y+1,z-d/2+.5,x+.42,y+1.84,z+d/2-.5,trim)
    for _,side in ipairs({-1,1}) do
        p:shape(school and schoolPages or journalPages,paper,{x,y+1,z,scale={side,1,d-1.6}})
    end
end
local function openBook(p,x,z)
    spread(p,x,12.01,z,false)
end

-- The same three volumes sit on floors and on several different tables.
-- Rotate covers, binding and pages together about the middle book's centre.
local function bookStack(p,x,z,y)
    local function volume(cx,base,angle,cover,spine)
        local c,s=math.cos(angle),math.sin(angle)
        local function layer(a,b,l,r,depth,colour)
            local u,v=cx-depth*s,z+depth*c
            p:beam(u-l*c,v-l*s,u+l*c,v+l*s,base+a,base+b,r,colour)
        end
        -- Carry the source's one-pixel keyline around each binding,
        -- including the corners exposed by the rotated middle volume.
        layer(0,.55,5.5,9,0,edge)
        layer(.55,3.4,5,7.6,-.25,0xffefcd)
        layer(.55,3.4,5.5,1,4,edge)
        layer(.55,3.4,4.8,1,4.05,spine)
        layer(.55,3.4,.55,1,4.1,0xffdf8b)
        layer(3.4,4,5.5,9,0,edge)
        if cover then layer(4,4.05,4.8,7.6,0,cover) end
    end
    volume(x,y,0,0xf16a58,0xd54738)
    -- The green spine rises to the right from a corner near the centre.
    volume(x+1,y+4,math.rad(-48),0x6ac56a,0x56b654)
    volume(x,y+8,0,nil,0x5294c5)
    -- Include both dark edges and the blue binding in the native cover.
    p:top(x-5.5,x+5.5,z-4.5,z+3.5,y+12.04,2,0,11,8)
end
local function redBook(p,x,z)
    module("closedbook")(p,"fallen_book",x,z)
end
local function hasBooks(g,x,z)
    local obj=g:at(x,z).object
    return obj and obj.root=="book_stack"
end
function S.diary(p,surface)
    if surface then spread(p,8.5,surface+.01,10.73,false)
    else openBook(p,7.13,10.73) end
end
local function notebook(p)
    spread(p,8.5,0,8,true)
    -- Separate pencil, with the sharpened tip facing the back of the desk.
    p:case(15.6,0,4.7,17.8,1.36,11.8,.4,edge,0xff8373)
    p:box(15.6,0,10.8,17.8,1.4,11.8,edge)
    p:box(16.1,0,3.8,17.3,1.1,4.7,edge)
end

local function checkedTable(p,w,row)
    local ink=0x52526a
    for _,x in ipairs({1,w-5}) do
        for _,z in ipairs({1,12}) do
            p:box(x,0,z,x+4,9,z+3,ink)
            p:box(x+1,1,z+3,x+3,8,z+3.1,0xac9441)
        end
    end
    p:box(4,6,12,w-4,9,14,ink)
    p:case(0,9,0,w,12,16,1,ink)
    p:front(1,w-1,10.4,12,16.04,1,row+11,w-2,1)
    -- Repeat the clean right-hand checks beneath the stationery.
    p:top(1,w-1,1,2,12.04,1,row+1,w-2,1)
    for x=1,w-2,4 do
        local n=math.min(4,w-1-x)
        p:top(x,x+n,2,15,12.04,w-7,row+2,n,9)
    end
    p:foot(w/2,8,w*.64,14,.58)
end

-- Only the two yellow rows and the outline wrap over the front.
-- The grey field between the four-pixel feet is a floor shadow.
local function schoolTable(p)
    local g,x,z=p.g,p.x,p.z
    local h,back,front=12.5/Mesh.indoorRise,-2,36.5
    local lip=h-3/Mesh.indoorRise
    for _,a in ipairs({1,43}) do
        for _,b in ipairs({1,29}) do
            p:box(a,0,b,a+4,lip,b+4,0x52526a)
            p:box(a+1,1.5,b+4,a+3,4.5,b+4.1,0xa4a494)
        end
    end
    p:box(0,lip,back,48,h,front,0x52526a)
    p:box(1,h-2/Mesh.indoorRise,back,47,h+.04,front+.04,0xb4b4a4)
    for _,a in ipairs({1,45}) do
        p:box(a,h,back+1,a+2,h+.1,front,0xfff6ee)
    end
    local plate=P.at(p.m,g,x,z,x+1,z+1)
    W.pattern(plate,3,45,back+1,front,h+.1,1,0,14,16,true,Mesh.indoorDepth)
    p:front(3,45,h-2/Mesh.indoorRise,h,front+.08,3,32,42,2)
    p:foot(24,16,44,32,.5)
    p:support(3,2,h+.1)
    for i=0,2 do
        local k=g:mid(x+i,z)
        if k>=0x375 and k<=0x377 then
            openBook(W.raised(P.at(p.m,g,x,z,x+i,z),h+.1-12),i*16+7.13,10.73)
        end
    end
end
local function striped(p,rows,id)
    local g,x,z=p.g,p.x,p.z
    local d=rows*16
    local apron=id==0x2e8 and 12 or 8
    local lift=apron/Mesh.indoorRise-12
    p=W.raised(p,lift)
    W.frame(p,48,d,stone,trim,lift)
    local plate=P.at(p.m,g,x,z,x+1,z+1,p.height)
    W.pattern(plate,2.42,45.58,1.18,d-1.18,12.02,1,0,14,16,true,Mesh.indoorDepth)
    for _,a in ipairs({.65,45.63}) do
        p:case(a,11.79,.61,a+1.72,12.22,d-.61,.32,0xc0c1c8,0xf9f9ee)
    end
    if g:mid(x+1,z)==0x311 then redBook(W.raised(p,12.02),24,11.5) end
    if hasBooks(g,x+2,z+1) then bookStack(P.at(p.m,g,x,z,x+2,z+1,p.height),38,25,12.02) end
end
-- The maple top turns at the thirteenth column. A diagonal row in
-- plan occupies a full projected pixel, just like a straight edge.
local up,along=1/Mesh.indoorRise,1/Mesh.indoorDepth
local tops={}
local tablePaint={body=0xdecd6a,edge=edge,back=trim,glint=0xf6ee94,groove=0xc5b44a,apron=0x94821c}
local function tableTop(w)
    local s=G.new()
    local function ring(y,inset,bend)
        local x,z=w/2-inset,24-inset*along
        local a,b=x-bend,z-bend*along
        return {{-a,y,z},{a,y,z},{x,y,b},{x,y,-b},{a,y,-z},{-a,y,-z},{-x,y,-b},{-x,y,b}}
    end
    local outer=ring(7*up,0,13)
    s:cap(outer,{0,7*up,0},{1,0,0},{0,0,-1},w,48,true,"edge")
    local function band(inner,front,side,back)
        for i=1,8 do
            local j=i%8+1
            local color=(i==3 or i==7) and side or (i>=4 and i<=6) and back or front
            s:face(outer[i],outer[j],inner[j],inner[i],color)
        end
        outer=inner
    end
    -- A single row below the two gold rows. The stepped highlights and
    -- inlay are on the horizontal surface, at the same height as the books.
    band(ring(8*up,0,13),"edge")
    band(ring(10*up,0,13),"apron","edge","apron")
    band(ring(10*up,1,12),"groove","edge","back")
    band(ring(10*up,2,11),"body","body","glint")
    band(ring(10*up,5,11),"body")
    band(ring(10*up,6,10),"groove")
    s:cap(outer,{0,10*up,0},{1,0,0},{0,0,-1},w,48,false)
    return s
end
-- Centre the two shells on the equator so pitching the clasp cannot
-- push the lower hemisphere through its support.
local globe=G.lathe({{0,-5.5},{2.75,-4.76},{4.76,-2.75},{5.46,-.65,"band"},
    {5.46,.65,"grey"},{4.76,2.75,"grey"},{2.75,4.76,"grey"},{0,5.5}},16)
local button=G.lathe({{0,0},{2,0},{2,1},{1.15,1,"white"},{1.15,1.35,"white"},{0,1.35}},12)
local enamel={body=0xdee6e6,white=0xf6ffff,band=0x41415a,grey=0x838388}
local function readingTable(p,w,display)
    local g,column,row=p.g,p.x,p.z
    local width=w*16
    local unit=Mesh.indoorDepth/Mesh.viewDepth(g)
    p:localDepth(24,unit)
    local h=10*up
    local function leg(x,z,l)
        p:box(x,0,z,x+l,7*up,z+5,edge)
        p:box(x+1,up,z-.06,x+l-1,7*up,z+5.06,trim)
        p:box(x-.06,up,z+1,x+l+.06,6*up,z+4,0xb4b4a4)
    end
    for _,z0 in ipairs({0,48}) do
        local dir=z0==0 and 1 or -1
        local z=z0+dir*1.35
        for i=16,width-16,16 do
            leg(i==16 and i-2 or i-3,z0==0 and 0 or 43,(i==16 or i==width-16) and 5 or 6)
        end
        local function brace(x1,z1,x2,z2)
            p:beam(x1,z1,x2,z2,5*up,7*up,2,edge)
            p:beam(x1,z1,x2,z2,6*up,7*up,2.2,trim)
        end
        brace(16,z,width-16,z)
        for _,a in ipairs({0,width-4}) do
            local b=z0+dir*18
            leg(a,b-2.5,4)
            brace(a==0 and 16 or width-16,z,a+2,b)
        end
    end
    p:foot(width/2,24,width-12,36,.67)
    tops[w]=tops[w] or tableTop(width)
    p:shape(tops[w],tablePaint,{width/2,0,24})
    p:support(w,3,h)
    p=W.raised(p,h-12.1)
    if display then
        local c=width/2
        p:case(c-8,12.1,15,c+8,17,31,1,edge,stone)
        p:case(c-7,17,16,c+7,18.3,30,.8,0xb4b4a4,0xdee6e6)
        p:front(c-7,c+7,12.2,17,31.04,c-7,15,14,4,1.12,21)
        p:lathe(c,23,3,1.8,18.3,1.6,edge,stone,12)
        local y,angle=19.9+5.5,.61
        p:shape(globe,enamel,{c,y,23,pitch=-angle})
        p:shape(button,{body=enamel.band,white=enamel.white},
            {c,y+5*math.sin(angle),23+5*math.cos(angle),pitch=math.pi/2-angle})
        p:lathe(c-1.7,23.5,1.25,1,y+4.8,.55,0xb4b4a4,enamel.white,8)
        return
    end
    for i=1,w-2 do
        if hasBooks(g,column+i,row) then
            local q=P.at(p.m,g,column,row,column+i,row,p.height)
            bookStack(q,16*i+8,22,12.1)
        end
    end
end

-- Two adjacent stations retain separate rails, legs and opposing cases.
-- Only rows 22 and 23 are free of equipment on the short woven top.
local function workstation(p,paired)
    local w,d=paired and 2 or 1,paired and 48 or 32
    local h=(d+3-d*Mesh.indoorDepth)*up
    p:foot(w*8,d/2,w*13,d*.82,.51)
    p:support(w,d/16,h)
    for x=0,(w-1)*16,16 do
        for _,a in ipairs({x+1,x+11}) do
            for _,b in ipairs({0,d-4}) do
                p:box(a+1,0,b,a+3,up,b+4,edge)
                p:box(a,up,b,a+4,h-2*up,b+4,edge)
                p:box(a+1,up+.04,b-.04,a+3,h-2*up-.04,b+4.04,0xac9441)
            end
        end
        p:box(x,h-2*up,0,x+16,h,d,edge)
        p:box(x+5,h-4*up,d-3,x+11,h-2*up,d,edge)
        p:front(x,x+16,h-2*up,h,d+.06,x,d,16,2,1.1,21)
        p:front(x+1,x+15,h-4*up,h-2*up,d+.06,x+1,d+2,14,2,1.1,21)
        p:box(x+1,h-.1,1,x+15,h+.01,d-1,0xf6ee94)
        for z=1,d-1.01,2*along do
            local rows=math.min(2,(d-1-z)*Mesh.indoorDepth)
            p:top(x+2,x+14,z,z+rows*along,h+.04,2,22,12,rows,1,21)
        end
    end
    local q=W.raised(p,h):localDepth(0,along)
    W.equipment(q,15,0,1,false)
    local pad=paired and 19 or 16.3
    q:box(2,0,pad,11,.35,pad+7,0x5294c5)
    q:case(3,.35,pad+.6,10,2,pad+6,.7,edge,trim)
    q:top(3,10,pad+.6,pad+6,2.03,3,24,7,6,1.03,21)
    q:box(10,.35,pad+2,13,.9,pad+3,edge)
    q:box(12,.35,pad,13,.9,pad+2,edge)
    if paired then
        local right=P.at(p.m,p.g,p.x+1,p.z,p.u+1,p.v,q.height):localDepth(0,along)
        W.equipment(right,33,0,25,true)
        local top=W.raised(p,h)
        W.mug(top,7.5,41,{body=0xb4b4a4,lip=0xffffff,well=edge,handle=0xdee6e6})
    end
end
local function computer(p,d,u,v,towers)
    module("deskcomputers").desktop(W.raised(p,.04),d,u,v,towers)
end

local labFrame={width=32,back=21,edge=32,line=33,floor=40,wall=true,patch={24,23,7,9}}
local freestandingFrame={width=32,back=13,edge=24,line=25,floor=32,patch={24,15,7,9}}
local pickupFrame={width=32,back=21,edge=32,line=33,floor=40,wall=true,patch={2,23,28,9}}
local displayFrame={width=48,back=12,edge=24,line=26,floor=32,striped=true,patch={3,13,5,11}}
local writingFrame={width=48,back=12,edge=32,line=34,floor=40,striped=true,patch={3,13,5,11}}

local function displayDesk(p,booklet)
    local top,d=W.desk(p,booklet and writingFrame or displayFrame)
    computer(top,d,8,9,booklet and 1 or 2)
    if booklet then redBook(W.raised(top,.04),40,8) end
    p:light(16,12,19,12,.028,.064,.071)
end

-- The same upholstery is painted over boards, rugs and the shadow
-- along a counter. Restore the backing before fitting the four feet.
local stoolFloor={
    [0x291]=0x290,[0x2a0]=0x2a2,[0x2c2]=0x286,
    [0x307]=0x287,[0x309]=0x2a3,[0x322]=0x295,[0x2de]=0x2c5,
}

function S.fit(m,g,x,z,id,fill,plain,obj)
    if benches[id] and sofa(m,g,x,z,id,fill) then return true end
    if not obj or obj.owner~="study.lua" then return end
    local kind=obj.key
    if obj.root=="book_stack" then
        -- Standalone previews of tabletop props have no floor to restore.
        if kind=="book_stack" then
            local dark=id==0x28d or id==0x2b3
            fill(x,z,1,1,dark and 0x290 or 0x288)
            g:contact(x+.5,z+.5,.8,.67,.55)
        end
        bookStack(P.at(m,g,x,z),8,8,0)
    elseif kind=="desk_book" then
        redBook(P.at(m,g,x,z),8,8)
    elseif obj.root=="wall_sofa" then
        for j=x,x+obj.w-1 do
            -- The handset will restore its own wall tile when mounted.
            if not obj.underlay or not g:at(j,z).object then
                g.panel[g.key(j,z)]=obj.wallpaper and obj.wallpaper[j-x+1] or 0x291
            end
        end
        fill(x,z+1,obj.w,1,obj.wallpaper and obj.wallpaper[obj.w+1] or 0x282)
        wallSofa(P.at(m,g,x,z+1,x,z),obj.w,obj.finish=="orange")
    elseif kind=="sofa" then
        fill(x,z,3,2,id==0x320 and 0x281 or 0x334)
        settee(P.at(m,g,x,z+1))
    elseif kind=="club_sofa" then
        fill(x,z,2,1,0x29b)
        fill(x,z+1,2,1,0x2a3)
        clubSofa(P.at(m,g,x,z+1,x,z))
    elseif kind=="club_side_sofa" then
        fill(x,z,1,2,0x2a3)
        clubSofa(P.at(m,g,x,z),obj.back)
    elseif kind=="conference_table" then
        fill(x,z-1,5,4,0x334)
        readingTable(P.at(m,g,x,z),5,true)
    elseif kind=="diary" then
        return true
    elseif obj.root=="low_stool" then
        fill(x,z,1,1,stoolFloor[id])
        Models.draw(m,g,obj)
    elseif kind=="checked_seat" then
        fill(x,z,1,2,0x29e)
        Models.draw(m,g,obj)
    elseif kind=="notebook" then
        notebook(P.at(m,g,x,z))
    elseif kind=="checked_table" or kind=="checked_stand" then
        fill(x,z,obj.w,2,0x29e)
        local row=obj.w==1 and z or z+1
        local p=P.at(m,g,x,row,x,z)
        checkedTable(p,obj.w*16,obj.w==1 and 5 or 13)
        if obj.w==1 then
            p:support(1,1,12)
        else
            notebook(P.at(m,g,x,row,x,row,12.08/16))
        end
    elseif kind=="school_table" then
        z=obj.top
        local backing=g:mid(x,z-1)==0x35c and 0x286 or 0x284
        fill(x,z-1,3,4,backing)
        local shadow=g:mid(x+3,z+2)
        if shadow==0x28c or shadow==0x28e then fill(x+3,z+2,1,1,backing) end
        schoolTable(P.at(m,g,x,z))
    elseif kind=="school_chair" then
        fill(x,z,1,1,id>=0x35a and 0x286 or 0x284)
        Models.draw(m,g,obj)
    elseif kind=="lab_desk" or kind=="cottage_desk" then
        local row=z
        if kind=="lab_desk" then
            -- The left panel retains the full cornice and clean plaster.
            g:at(x+1,z).artCrop={x,z,1,1}
            for i=x,x+1 do g:at(i,z+1).artCrop={x,z+13/16,1,2/16} end
            fill(x,z+2,2,1,g:mid(x,z+2)==0x7d and 0x79 or 0x281)
            row=P.wallRow(g,x,z+1,2)
        else
            -- The same stamp is clear of the wall in the cottage.
            fill(x,obj.top,2,obj.h,0x288)
        end
        local top,d=W.desk(P.at(m,g,x,row,x,obj.top),labFrame)
        computer(top,d,0,17,1)
    elseif kind=="safari_desk" then
        -- Same workstation eight rows higher in the stamp, without the
        -- wall behind it. Keep the walking row clear beneath the screen.
        fill(x,z-1,2,2,0x286)
        local top,d=W.desk(P.at(m,g,x,z,x,z-1),freestandingFrame)
        computer(top,d,0,9,1)
    elseif kind=="pickup_desk" then
        -- Centre the live event models without moving interaction cells.
        for i=x,x+1 do g:at(i,z).artCrop={x,z,1,5/16} end
        fill(x,z+1,2,1,0x281)
        local row=P.wallRow(g,x,z,2)
        local top,d=W.desk(P.at(m,g,x,row,x,z-1),pickupFrame)
        P.at(m,g,x,z):support(2,1,top.height*16,(row-z)*16+d/2-.55*16)
    elseif kind=="striped_table" then
        fill(x,z,3,3,id==0x2e0 and 0x2f3 or 0x81)
        if id==0x2e8 then fill(x,z-1,3,1,0x81);fill(x,z+3,3,1,0x81) end
        striped(P.at(m,g,x,z),3,id)
    elseif kind=="workstation" then
        fill(x,z,2,4,0x81)
        workstation(P.at(m,g,x,z),true)
    elseif kind=="display_desk" then
        fill(x,z-1,3,2,0x81)
        displayDesk(P.at(m,g,x,z,x,z-1))
    elseif kind=="terminal" then
        fill(x,z,1,3,0x281)
        workstation(P.at(m,g,x,z),false)
    elseif kind=="reading_table" then
        fill(x,z-1,4,4,0x281)
        readingTable(P.at(m,g,x,z),4)
    elseif kind=="office_desk" then
        fill(x,z-1,3,3,0x281)
        displayDesk(P.at(m,g,x,z,x,z-1),true)
    elseif kind=="doll_table" then
        fill(x,z,obj.w,obj.h,0x286)
        D.displayTable(P.at(m,g,x,z))
    elseif kind=="club_table" then
        local book=g:mid(x,obj.top)==0x2b7
        fill(x,obj.top,obj.w,2,book and 0x287 or 0x2a3)
        local p=P.at(m,g,x,obj.top)
        local surface=D.tableSet(p,false,obj,book)
        if book then S.diary(p,surface) end
    elseif kind=="square_table" or kind=="cafe_table" then
        fill(x,z,2,2,kind=="square_table" and 0x29e or id==0x2cc and 0x290 or 0x2e5)
        D.tableSet(P.at(m,g,x,z))
    elseif kind=="cafe_chair" and plain[0x2e5] then
        fill(x,z,1,1,0x2e5)
        Models.draw(m,g,obj)
    else return end
    return true
end
return S
