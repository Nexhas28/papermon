-- Interior relief is built in map space. The same furniture can occur on
-- many floor plans. Match the complete motif before unfolding its pixels.
local _,module=...
local Shell,Venues=module("shell"),module("venues")
local P,F=module("parts"),module("fixtures")
local Cavern=module("cavern")
local Stairs=module("stairs")
local Domestic=module("domestic")
local Models=module("models")
local Bookshelves=module("bookshelves")
local Decor=module("decor")
local Exhibits=module("exhibits")
local Market=module("market")
local Worktops=module("worktops")
local Counter=module("countercase")
local Study=module("study")
local Machines=module("machines")
local Fountains=module("fountains")
local Relief=module("relief")
local Partitions=module("partitions")
local Walls=module("walls")
local Mesh=module("mesh")
local Cornice=module("cornice")
local Shutters=module("shutters")
local Cargo=module("cargo")
local Rotunda=module("rotunda")
local Basins=module("basins")
local Catalogue,Gym=module("catalogue"),module("gym")
local Openings=module("openings")
local I={}
local ink,steel=0x414055,0x87869a
local function top(m,x,z,X,Z,y,u,v,w,h,l)
    m:quad({x,y,z},{X,y,z},{X,y,Z},{x,y,Z},u,v,w,h,l)
end
local function front(m,x,X,z,y,Y,u,v,w,h,l)
    m:quad({x,Y,z},{X,Y,z},{X,y,z},{x,y,z},u,v,w,h,l or 1.12)
end
local function slab(m,x,z,X,Z,y,Y,c,u,v,w,h,split,capV)
    m:box({x,y,z},{X,Y,Z},c)
    top(m,x,z,X,Z,Y+.003,u,capV or v,w,split)
    front(m,x,X,Z+.003,y,Y,u,v+split,w,h-split)
end
local function plant(m,g,x,z)
    F.plant(P.at(m,g,x,z),8,8,.95)
end
local G=module("geometry")
local planter=G.lathe({{0,0},{4,0},{4.25,1.3,"white"},{5,4.4},{6,5.1},{6,7,"rim"},
    {4.9,7,"soil"},{4.4,6.1,"moss"},{0,6.1}},12)
local function topiary(p,contour)
    p:foot(8,8,11,9,.54)
    p:shape(planter,{body=0x4a4a5a,white=0xbdc5bd,rim=0xeeeef6,soil=0x5a5a41,moss=0x4a9c41},{8,0,8})
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local height=(32-9.5-4*depth)/rise
    p.m:box(p:pt(6,6,6),p:pt(10,height,10),0x5a5a41,nil,{[6]=true})
    p:front(6,10,6,height,10,6,18,4,8,1.14,21)

    -- Cut the crown perpendicular to the lens. One closed ring per
    -- source row keeps its stepped highlights and dark outer stroke.
    -- Clamp each band to the plant so it can never sample wallpaper.
    local prev
    for row=1,18 do
        local r=0
        if row>1 and row<18 then r=8-(contour[row-1][3]+contour[row][3])/2 end
        local ring={}
        for i=1,12 do
            local angle=i*math.pi/6
            local x,n=8+r*math.sin(angle),.8*r*math.cos(angle)
            local v=row-9.5
            ring[i]={p:pt(x,height-v*rise+n*depth,8+v*depth+n*rise),p.u+x/16,p.v+row/16}
        end
        if prev then
            local cut=contour[row-1]
            local bounds={p.u+cut[3]/16,p.v+(row-1)/16,p.u+cut[4]/16,p.v+row/16}
            local function face(a,b,c)
                p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],1.08,nil,21,bounds)
            end
            for i=1,12 do
                local j=i%12+1
                face(prev[i],prev[j],ring[j])
                face(prev[i],ring[j],ring[i])
            end
        end
        prev=ring
    end
end

-- The cabinets sit in the five-pixel strip between the wall and
-- the walk lane. A recessed equipment rack joins the two side towers.
local function labConsole(p,screen)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local wood=0xac5a18
    local function face(x,X,first,last,z)
        p:front(x,X,(40-last-(5-z)*depth)/rise,(40-first-(5-z)*depth)/rise,
            z,x,first,X-x,last-first,1.12,21)
    end
    if screen then
        local y=22/rise
        p:case(.1,0,.1,15.9,y,4.6,.6,ink)
        p:top(0,16,.1,4.6,y+.02,0,13,16,3,1.06,21)
        face(0,16,16,29,4.65)
        p:box(0,0,.15,16,11/rise,4.96,wood)
        face(0,16,29,39,5)
    else
        for _,x in ipairs({0,24}) do
            p:case(x,0,.1,x+8,25/rise,4.12,.55,wood)
            -- Stand the three blue control keys proud of the casing.
            p:box(x+.6,9/rise,.3,x+7.4,16/rise,4.93,ink)
            p:top(x,x+8,.1,5,25/rise+.02,x,12,8,3,1.05,21)
            face(x,x+8,15,24,4.18)
            face(x,x+8,24,31,5)
            face(x,x+8,31,39,4.18)
            face(x,x+8,39,40,5)
            p:box(x,0,.15,x+8,1/rise,4.96,ink)
        end
        p:box(8,0,.1,24,24/rise,2.6,ink)
        -- Raised drawer lips and a projecting centre column, with the
        -- twin fan grilles recessed below the bottom rail.
        for _,span in ipairs({{8,13,13},{13,18,12},{18,24,13}}) do
            local x,X,first=unpack(span)
            local z=x==13 and 4.5 or 3.5
            local h=(26-(5-z)*depth)/rise
            p:top(x,X,.1,z,h,x,first,X-x,14-first,1.06,21)
            for _,row in ipairs({14,19,24}) do
                local y=(40-row-(5-z)*depth)/rise
                p:box(x+.06,y-5/rise,.15,X-.06,y-.02,z-.06,wood)
                p:box(x+.06,y-2/rise,z-.06,X-.06,y-.05,z+.36,wood)
                face(x,X,row,row+2,z+.42)
                face(x,X,row+2,row+5,z)
            end
        end
        p:box(8,0,.1,24,10.4/rise,4,ink)
        face(8,24,29,31,4.15)
        face(8,24,31,37,4.05)
        face(8,24,37,39,4.15)
    end
    local centre=screen and 8 or 16
    p:foot(centre,3,centre*1.7,6,.46)
end
local stand=6/Mesh.indoorRise
local pedestal=G.cutBox(16,stand,11,{{1,1,6.5,stand-2,1},{8.5,1,6.5,stand-2,1}})
-- Keep the rectangular sprite faces intact, including their ink borders.
local function casing(w,h,d)
    local r=w/2
    return G.extrude({{-r,0},{r,0},{r,h},{-r,h}},d)
end
local tube=casing(16,11/Mesh.indoorRise,7/Mesh.indoorDepth)
local deck=casing(14,8,4)
local cube=G.panel(12,12,4,2,.75,2)
local pad=casing(8,5,1.6)
local function lead(x,z)
    return G.sweep(G.path({{x,.64,z,.53},{x,.64,z+5,.53},{10,.64,z+5,.53},{7,.64,z+5,.53}},7),6)
end
local short,long=lead(12.5,25),lead(10.5,27)
local function console(p,alt)
    local glass=G.art(0,33,16,6,21,1.12)
    p:shape(pedestal,{body=ink,front=glass,inset=glass},{8,0,7})
    local h,d=stand+11/Mesh.indoorRise,7/Mesh.indoorDepth
    p:box(2,stand,1,14,h,4,ink)
    p:top(3,13,1,12-d,h+.05,3,13,10,2)
    p:shape(tube,{body=ink,front=G.art(0,22,16,11,21,1.15)},{8,stand,12-d/2})
    p:top(.6,15.4,12-d+.5,11.5,h+.05,0,15,16,7)
    p:box(7,0,12,8,.75,18,ink)
    if alt then
        p:shape(cube,{body=ink,edge=0xa897bd,front=G.art(3,42,10,9)},{8,2,29,pitch=-math.pi/2})
    else
        p:box(1,0,16,15,4,17,ink)
        p:shape(deck,{body=ink,front=G.art(1,42,14,5)},{8,2,25,pitch=-math.pi/2})
        p:front(2,14,.4,3.6,25.04,2,47,12,3)
    end
    p:shape(alt and long or short,ink)
    local buttons=alt and G.art(0,52,8,3) or G.art(1,51,7,4)
    p:shape(pad,{body=ink,front=buttons},{alt and 4 or 4.5,.8,alt and 34 or 32,pitch=-math.pi/2})
end

-- Keep the rug below the console and rebuild its covered weave from
-- neighbouring cells, just as the catalogue does for the flat cutout.
local binding=G.panel(74,58,.28,.7,.1,1)
local smallMat=G.panel(42,27/Mesh.indoorDepth,.42,1.5,0,1)
local function rug(p,obj)
    p:shape(binding,ink,{40,.15,61,pitch=-math.pi/2})
    local clean={}
    for _,q in ipairs(obj.underlay) do clean[q[2]*obj.w+q[1]]=q[3] end
    for j=0,obj.h-1 do
        for i=0,obj.w-1 do
            local mid=clean[j*obj.w+i]
            local u,v=p.u+i,p.v+j
            if mid then u,v=p.g:sample(mid) end
            if u then
                local x,z=math.max(4,16*i),math.max(4,16*j)
                local X,Z=math.min(76,16*i+16),math.min(60,16*j+16)
                P.at(p.m,p.g,p.x,p.z,u-i,v-j):top(x,X,z,Z,.31,x,z,X-x,Z-z)
            end
        end
    end
end
local function closeCap(m,g,z,cap)
    local l,r,h,f,t=cap.left,cap.right,cap.height,cap.front,cap.back
    local function endFace(a,b)
        m:quad(a,b,{b[1],0,b[3]},{a[1],0,a[3]},0,0,0,0,1,Partitions.body,Mesh.wallSolid)
    end
    endFace({l,h,t},{l,h,f})
    endFace({r,h,f},{r,h,t})
    -- Wall openings: leave the rear open behind each traced hole and
    -- close only the strip above it (see openings.lua).
    local function rear(a,b)
        for _,q in ipairs(Openings.rear(g,z,a,b)) do
            if q[1]>a then endFace({q[1],h,t},{a,h,t}) end
            m:quad({q[2],h,t},{q[1],h,t},{q[1],q[3],t},{q[2],q[3],t},0,0,0,0,1,Partitions.body,Mesh.wallSolid)
            a=q[2]
        end
        if b>a then endFace({b,h,t},{a,h,t}) end
    end
    -- Keep the rear closure out of deep equipment bays.
    local start=l
    for i=math.floor(l),math.ceil(r)-1 do
        if g:at(i,z).fixtureInset then
            if i>start then rear(start,i) end
            start=i+1
        end
    end
    if start<r then rear(start,r) end
end

-- Ink bounds matter on the *vertical* plane as well. A thin black
-- margin above a tunnel wall belongs to the map surround, not its cap.
local function wall(m,g,x,z,rows,builtIn,l,r,divider)
    local h,back=Walls.profile(rows,divider)
    local head=g:at(x,z)
    if head.voidCap then h=Partitions.voidHeight end
    local f=head.wallFront or z+rows
    -- A deep fixture can occupy the lower wall row. Only recess its
    -- backing panels, leaving the shared cornice and adjacent bays intact.
    local backing=f-(head.fixtureInset or 0)
    local cap=head.wallCap
    if head.headerInset then h=(rows-head.headerInset)/Mesh.indoorRise end
    if cap then h=cap.height end
    head.wallHeight=h
    local obj=Catalogue.anchor(g,x,z)
    if obj and obj.owner=="museum.lua" and obj.wallpaper then module("museum").mount(m,g,obj,f,h*16) end
    if obj and (obj.key=="gym_picture" or obj.key=="gym_badge" or obj.key=="gym_pillar") then Gym.mount(m,g,obj,f,h*16) end
    if rows==2 and not builtIn and not head.returnFold and not g.panel[g.key(x,z)] then
        F.wallMount(P.at(m,g,x,f,x,z),cap and rows/Mesh.indoorRise or h)
    end
    local kind=m.kind
    if cap then
        m.kind=Mesh.wallArt
        if l==cap.left then closeCap(m,g,z,cap) end
        if rows==2 and not head.artCrop and not g:at(x,z+1).artCrop and not builtIn then
            Cornice.ribs(m,g,x,z,cap)
        end
    else
        m:box({l,-.4,backing-back},{r,h,backing-.03},Partitions.body)
        local edge=head.voidCap and Partitions.voidEdge or Partitions.edge
        m:box({l,h,backing-back-Partitions.back},{r,h+Partitions.lip,f+Partitions.front},edge)
    end
    local rearHeight=h
    if backing<f then
        -- End the recess underneath the existing cap. A full-height
        -- rear panel would project above the top of the room.
        if cap then
            local overlap=(cap.front-cap.back)/2
            rearHeight=h-(f-backing-overlap)*Mesh.indoorDepth/Mesh.indoorRise
        end
        local function jamb(i,a,b,d,y,Y)
            local neighbour=g:at(i,z)
            if not neighbour or not neighbour.fixtureInset then
                m:quad({a,y,b},{a,Y,d},{a,0,d},{a,0,b},0,0,0,0,1,Partitions.body,Mesh.wallSolid)
            end
        end
        jamb(x-1,l,f,backing,h,rearHeight)
        jamb(x+1,r,backing,f,rearHeight,h)
    end
    -- The projecting post owns its half of both the lid and the face.
    if head.cornerPost and rows==2 then Cornice.fittedPost(m,x,z,cap,head.cornerPost) end
    if head.cornerPost==-1 then l=l+.5 elseif head.cornerPost==1 then r=r-.5 end
    for j=0,rows-1 do
        local c=g:at(x,z+j)
        local skin=g.panel[g.key(x,z+j)]
        local u,v
        if skin then u,v=g:sample(skin) end
        local bounds=c.extent
        local a,t,w,d=bounds.l/16,bounds.t/16,(bounds.r-bounds.l)/16,(bounds.b-bounds.t)/16
        if head.cornerPost then a,w=l-x,r-l end
        local bottom,upper=h*(rows-j-1)/rows,h*(rows-j)/rows
        if cap or head.headerInset then bottom,upper=(rows-j-1)/Mesh.indoorRise,math.min(h,(rows-j)/Mesh.indoorRise) end
        if rearHeight<h then bottom,upper=bottom*rearHeight/h,upper*rearHeight/h end
        if cap and j==0 then
            u,v=u or x,v or z
            if c.artCrop then u,v=c.artCrop[1],c.artCrop[2] end
            local start=cap.start+cap.fold
            top(m,l,cap.back,r,f,h,u+a,v+cap.start,w,cap.fold,1.06)
            if c.artCrop then
                Cornice.cropped(m,l,r,f,bottom,upper,c.artCrop,z,start,a,w)
            else
                -- Wall openings: cut the traced hole out of the face.
                Openings.front(m,g,l,r,backing,bottom,upper,u+a,v+start,w,1-start,1.09,
                    (z+j+start)*16,(z+j+1)*16,x,z+j)
            end
        elseif c.returnFold then
            -- Only the half continuing the partition is a painted lid.
            -- The other half contains the wall cornice and sign.
            local side,fold=unpack(c.returnFold)
            local start=fold/16
            front(m,x+side,x+side+.5,f,bottom,upper,x+side,z+start,.5,1-start,1.09)
            local rest=.5-side
            front(m,x+rest,x+rest+.5,f,bottom,upper,x+rest,z,.5,1,1.09)
        elseif c.artCrop then
            Cornice.cropped(m,l,r,f,bottom,upper,c.artCrop,z+j,0,0,1)
        elseif not u and not bounds.rect then
            Shell.cutPanel(m,g,x,z+j,l,r,bottom,upper,f)
        else
            if u then a,t,w,d=0,0,1,1
            else u,v=x,z+j end
            Openings.front(m,g,l,r,backing,bottom,upper,u+a,v+t,w,d,1.09,(z+j)*16,(z+j+1)*16,x,z+j)
        end
    end
    -- Wall openings: the reveals, floor and back of the traced hole.
    if head.opening and cap then Openings.draw(m,g,head.opening,f,cap.back) end
    m.kind=kind
end

-- Fixtures are independent of the wall profile. At a confirmed seam,
-- fold eight rows onto the lid and keep the remaining artwork upright.
local function cabinet(m,g,x,z,first)
    local f=g:at(x,z).wallFront or z+2
    local edge=f+.5/Mesh.indoorDepth
    local h=(32-first)/16/Mesh.indoorRise
    local kind=m.kind
    m.kind=Mesh.wallArt
    -- Use the same projection as the front. A generic solid uses
    -- perspective height and would poke through the top texture.
    m:quad({x,h,f},{x,h,edge},{x,0,edge},{x,0,f},x,z+(first+8)/16,1/16,(32-first)/16)
    m:quad({x+1,h,edge},{x+1,h,f},{x+1,0,f},{x+1,0,edge},x+15/16,z+(first+8)/16,1/16,(32-first)/16)
    top(m,x,f,x+1,edge,h,x,z+first/16,1,.5,1.06)
    front(m,x,x+1,edge,0,h,x,z+(first+8)/16,1,(32-first)/16,1.09)
    m.kind=kind
    -- Moving the wall back for fitted furniture never moves the source
    -- artwork. Its last eight rows still belong to the first floor stamp.
    g:at(x,z+2).wallCut={.5,.5}
    g:at(x,z).cabinetStart=first
end

local function fittedCabinet(p,obj)
    local art=obj.art
    local _,first,w,rows,mask=unpack(art)
    local step=1/Mesh.indoorDepth
    local h=(rows-8)/Mesh.indoorRise
    local gap=obj.key=="glass_cabinet" and 1 or 0
    local base=gap/Mesh.indoorRise
    -- Both shoulder steps recede towards the wall. Keep the whole
    -- front in one plane and never wrap wallpaper around the corners.
    local function strip(l,r,offset)
        p:foldedBox(l,.08+offset*step,r-l,(8-offset)*step,h,l,first+offset,first+8,first+rows-gap,0x52526a,nil,base)
    end
    if mask and mask[1][1]==0 then
        strip(0,1,3)
        strip(1,2,1)
        strip(2,w-2,0)
        strip(w-2,w-1,1)
        strip(w-1,w,3)
    else strip(0,w,0) end
    if gap>0 then p:caseFeet(art,.08,.08+8*step,base,0x52526a) end
    p:foot(w/2,4*step,w,8*step,.45)
end

-- Both labs use the same chamber. The room provides the wall recess.
local function machine(p)
    local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
    local z=16
    local outline,white,grey=0x52526a,0xf5f5ff,0xbdc5d5
    local rim=(29-13*depth)/rise
    local function ring(y,h,r,R,c,cap,skin)
        p:lathe(16,z,r,R,y,h,c,cap,32,skin)
    end
    ring(0,1.5,12,13,outline)
    ring(1.5,9,13,13,0xaaa6b5)
    ring(10.5,2,13,13,grey,white)
    ring(12.5,1.5,13,12,white,outline)
    local skirt=rim-5
    ring(14,skirt-14,10.5,10.5,0x629cee,nil,{10,32,12,3,1.13})
    -- Struts flank the blue viewing window and meet the lid skirt.
    for _,x in ipairs({4,25}) do
        p:case(x,13,z-2,x+3,skirt+1,z+3,.8,outline,grey)
        p:box(x+.5,14,z+3,x+2.5,skirt,z+3.3,grey)
    end
    ring(skirt,1,11,12.5,outline)
    -- Project the native highlight over a domed red lens and a raised
    -- annular bezel. Sample the same pixel at shared triangle edges.
    local region={p.u,p.v+9/16,p.u+2,p.v+3}
    local function lid(x,y,d)
        local pos=p:pt(x,y,z+d)
        local row=48+(d-13.03)*depth-y*rise
        return {pos,p.u+x/16,p.v+row/16}
    end
    local function tri(a,b,c)
        p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],1.06,nil,nil,region)
    end
    local centre=lid(16,rim+4,0)
    local previous
    for i=0,32 do
        local angle=i*math.pi/16
        local s,c=math.sin(angle),math.cos(angle)
        local function band(r,h)
            return lid(16+r*s,rim+h,r*c)
        end
        local section={band(6,3),band(9,1),band(10,1.4),band(12,1),band(13,0)}
        section.base=p:pt(16+12.5*s,skirt+1,z+12.5*c)
        if previous then
            p.m:solid(previous[5][1],section[5][1],section.base,previous.base,steel,nil,true)
            tri(centre,section[1],previous[1])
            for j=1,#section-1 do
                tri(previous[j],section[j],section[j+1])
                tri(previous[j],section[j+1],previous[j+1])
            end
        end
        previous=section
    end
    p:case(10,0,z+8,22,13,z+12.9,1,outline,grey)
    p:front(11,21,0,12.5,z+13.03,11,39,10,9)

    -- Outriggers with stepped white caps and a dark rubber sole.
    for _,x in ipairs({0,25}) do
        for _,d in ipairs({z-12,z+4}) do
            p:case(x,0,d,x+7,2,d+8,2,outline)
            p:case(x+.4,1.8,d+.3,x+6.6,5,d+7.7,1.7,steel,grey)
            p:case(x+1,4.8,d+1,x+6,6,d+7,1.2,grey,white)
            p:beam(x+3.5,d+4,16,z,3,7,4,steel,white)
        end
    end
end

local Architecture=module("architecture")
local inside=Architecture.inside
-- Each arm samples the same continuous lid. Fold only the final nine
-- rows of an exposed end down onto the case, never at an inside turn.
local function joinedCounter(m,g,obj,fill)
    local x,z,kind=obj.x,obj.z,obj.key
    local p=P.at(m,g,x,z)
    local w,d=obj.w*16,obj.h*16
    local side=(kind=="corner_counter" or kind=="path_right") and w-16 or 0
    Counter.draw(p,kind,w,d)
    local function run(l,r,back,stop,first,last)
        p:top(l,r,back,stop,Counter.hall,l,first,r-l,last-first)
    end
    local rear=kind~="wall_counter" and kind~="straight_counter"
    local bar=kind~="corner_counter" and kind~="straight_counter"
    if rear then
        fill(x,z-1,obj.w,1,0x281)
        run(0,w,.5,16,-3,7)
    else
        -- The first eight rows of the lid are painted on the wall. Move
        -- its dark rim and white highlight to the top and restore the dado.
        g.panel[g.key(x,z-1)]=0x28f
    end
    local stop=bar and d-16 or d
    run(side,side+16,rear and 16 or 0,stop,rear and 7 or -8,bar and stop-3 or d-9)
    if bar then
        fill(x,z+obj.h-2,obj.w,1,0x281)
        run(0,w,stop,d,stop-3,d-9)
    end
    for j=0,obj.h-1 do
        local across=(rear and j==0) or (bar and j==obj.h-1)
        local start,len=across and x or x+side/16,across and obj.w or 1
        fill(start,z+j,len,1,0x281)
        for i=start,start+len-1 do g:contact(i+.5,z+j+.52,1.2,.9,.51) end
    end
end

local tableBase=G.lathe({{0,0},{7,0},{7,1,"wood"},{6,2,"dark"},{4,3,"wood"},{4,8},{7,9},{0,9}},12)
local handle=G.sweep(G.path({{-3,1.1,0,.75},{-6.8,.7,0,.75},{-6.9,5.5,0,.75},{-3,5,0,.75}},6),6)
local function serving(p,kind,y)
    if kind=="drink_mug" then
        -- The yellow decoration is fired into the glaze. Project the
        -- face onto the vessel itself, never a free-standing decal.
        p:lathe(10,10,3.25,3.8,y,6,0xc5bdd5,0xffffff,12,{7,7,6,5,1.1})
        p:lathe(10,10,3.8,3.25,y+6,.6,0xc5bdd5,0xffffff,12)
        p:shape(handle,{body=0x83838b},{10,y,10})
    else
        Worktops.plates(p,kind,y)
    end
end

-- Build a single catalogue placement with the same materials and
-- geometry as the room, without drawing the surrounding floor.
function I.fixture(m,g,obj,fill)
    local x,z,kind,key=obj.x,obj.z,obj.key,g.key
    if kind=="pedestal_table" then
        local p=P.at(m,g,x,obj.top)
        fill(x,obj.top,2,2,0x2d4)
        p:foot(16,17,25,24,.55)
        p:support(2,2,12)
        p:shape(tableBase,{body=ink,wood=0x9c7b41,dark=0x8b6229},{16,0,20})
        p:case(1,9,2,31,10.5,27,6,0x52526a)
        p:case(1.25,10.5,2.25,30.75,11.8,26.75,6,0xb4945a,0xf6d5ac)
        p:case(2,11.8,3,30,12,26,5.5,0xcdac73)
    elseif kind=="drink_mug" or obj.root=="meal" then
        serving(P.at(m,g,x,z),kind,12)
    elseif kind=="dining_chair" then
        fill(x,z,1,1,(obj.mid==0x2e5 or obj.mid==0x2e6) and 0x2c5 or 0x2d4)
        Models.draw(m,g,obj)
    elseif kind=="kitchen_sink" or kind=="kitchen_hutch" then
        g.panel[key(x,z-1)],g.panel[key(x+1,z-1)]=0x2bd,0x2bd
        fill(x,z,2,1,0x2cf)
        -- Both fixtures start eight pixels higher on this short wall.
        local p=P.at(m,g,x,z-2,x,z-1.5)
        if kind=="kitchen_sink" then Domestic.sink(p) else Domestic.hutch(p,true) end
    elseif kind=="serving_counter" or kind=="counter_return" then
        -- The painted return starts on walkable kitchen floor. Keep the
        -- entire solid on the blocked row and restore the tiles behind it.
        local side=kind=="serving_counter"
        local p=P.at(m,g,x,obj.top)
        local w,d=obj.w*16,obj.h*16
        fill(x,obj.top,obj.w,obj.h,0x2d4)
        Counter.draw(p,kind,w,d)
        if side then
            -- One clean stretch of blue between the two white edges.
            -- The plate is a separate model on this same surface.
            p:top(0,w,0,d,Counter.kitchen,0,0,w,16)
            g.panel[key(x,obj.top-1)]=0x2bd
            -- Mark the kitchen edge independently of the worktop support.
            for j=obj.top,z do
                local aisle=g:at(x+1,j)
                if aisle and aisle.coll==0 then
                    g.serviceEdges=true
                    g:at(x,j).serviceEdge=true
                end
            end
        else
            fill(x+1,z-1,obj.w-1,1,0x2cf)
            -- The grey row behind the white rim falls on the kitchen floor.
            p:top(0,16,0,d,Counter.kitchen,0,0,16,7)
            p:top(16,w,0,d,Counter.kitchen,16,-3,w-16,10)
        end
        p:support(obj.w,obj.h,Counter.kitchen)
        p:foot(w/2,d/2,w,d,.5)
    elseif kind=="gym_mat" then
        fill(x,z,3,1,0x295)
        fill(x,z+1,3,2,0x281)
        P.at(m,g,x,z):shape(smallMat,{body=0x624262,front=G.art(3,11,42,27)},
            {24,.23,24.5+13.5/Mesh.indoorDepth,pitch=-math.pi/2})
    elseif kind=="rug" then
        rug(P.at(m,g,x,z),obj)
    elseif kind=="generator" then
        for i=x,x+2 do g.panel[key(i,z-1)]=0x295 end
        fill(x,z,3,3,obj.mid==0x2f0 and 0x2c4 or 0x29f)
        module("generator").draw(P.at(m,g,x,z,x,z-1))
        obj.drawn=true
    elseif kind=="pressure_tank" then
        -- Both wall courses and the floor carry parts of this machine.
        -- Strip the old paint before fitting its valve, tank and pipes.
        for i=x,x+2 do
            g.panel[key(i,z-2)],g.panel[key(i,z-1)]=0x289,0x291
        end
        fill(x,z,3,1,0x282)
        module("pressure").draw(P.at(m,g,x,z,x,z-2))
        obj.drawn=true
    elseif kind=="binoculars" then
        local window=g:at(x,z).underlay
        fill(window.left,z+1,window.w,1,0x281)
        -- The base is painted on the walking lane. Recess the joined
        -- wall and keep the whole stand inside the solid interaction row.
        F.binoculars(P.at(m,g,x,P.wallRow(g,x,z,1)))
    elseif kind=="topiary" then
        if g:mid(x,z-1)==0x28e then g.panel[key(x,z-1)]=0x289
        else fill(x,z-1,1,1,0x298) end
        fill(x,z,1,1,obj.mid==0x296 and 0x298 or 0x290)
        topiary(P.at(m,g,x,z,x,z-1),obj.art[5])
        obj.drawn=true
    elseif kind=="house_plant" then
        local above=g:mid(x,z-1)
        if above==0x2ea or above==0x2ef then
            g.panel[key(x,z-1)]=0x28f
        else fill(x,z-1,1,1,0x281) end
        fill(x,z,1,1,0x281)
        plant(m,g,x,z)
    elseif kind=="house_chair" then
        fill(x,z,1,1,0x281)
        Models.draw(m,g,obj)
    elseif obj.root=="house_counter" and kind~="house_counter" then
        joinedCounter(m,g,obj,fill)
    elseif kind=="house_counter" then
        local len=obj.w
        fill(x,z,len,1,0x281)
        local p=P.at(m,g,x,z)
        local w=len*16
        Counter.draw(p,kind,w,16)
        p:top(0,w,.5,16,Counter.hall,0,-3,w,10)
        for j=0,len-1 do
            if g:mid(x+j,z-1)>=0x2eb and g:mid(x+j,z-1)<=0x2ed then fill(x+j,z-1,1,1,0x281) end
            g:contact(x+j+.5,z+.52,1.2,.9,.51)
        end
    elseif kind=="ship_plant" then
        fill(x,z-1,1,2,0x324)
        plant(m,g,x,z)
    elseif kind=="bed" then
        fill(x-1,z-1,3,3,1)
        Worktops.bed(P.at(m,g,x,z),kind)
    elseif kind=="console" then
        local alt=g:mid(x,z+1)==0x281
        fill(x,z-1,1,1,alt and 0xa9 or 1)
        fill(x,z,1,1,alt and 0xc4 or 0x44)
        fill(x,z+1,1,2,alt and 0xcc or 0x45)
        g:contact(x+.5,z+.43,.93,.8,.65)
        g:contact(x+.5,z+1.48,.76,.61,.41)
        console(P.at(m,g,x,z,x,z-1,alt and 0 or .31/16),alt)
    elseif kind=="lab_plant" then
        fill(x,z-1,1,2,0x289)
        g:contact(x+.5,z+.53,.78,.62,.65)
        plant(m,g,x,z)
    elseif kind=="lab_table" then
        fill(x,z,3,2,0x289)
        g:contact(x+1.5,z+.62,2.1,1.05,.47)
        local p=P.at(m,g,x,z)
        local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
        local back,frontEdge=-1,16/depth-1
        local h=9/rise
        -- A thin, white-trimmed felt slab on four exposed steel legs.
        for _,a in ipairs({1,42}) do
            for _,b in ipairs({back+1,frontEdge-4}) do
                p:box(a,0,b,a+5,1.5,b+4,ink)
                p:box(a,1.5,b,a+5,h-2,b+4,steel)
                p:box(a+1,1.5,b+.1,a+4,h-2,b+4.05,0xbdc5d5)
            end
        end
        p:box(0,h-3/rise,back,48,h,frontEdge,ink)
        p:box(-.04,h-2/rise,back-.04,48.04,h-.5,frontEdge-.04,steel)
        local seam=back+8/depth
        p:top(0,48,back,seam,h+.02,0,3,48,8)
        p:top(0,48,seam,frontEdge,h+.02,0,13,48,8)
        p:front(0,48,h-3/rise,h,frontEdge+.02,0,21,48,3)
        p:support(3,1,h+.02,1)
    elseif obj.root=="fitted_cabinet" then
        local upper,lower,floor=unpack(obj.wallpaper)
        for i=x,x+obj.w-1 do
            -- The framed recess behind the storage cabinets is wall art.
            if obj.art[2]<16 then g.panel[key(i,z-1)]=upper end
            g.panel[key(i,z)]=lower
        end
        fill(x,z+1,obj.w,1,floor)
        -- Keep the divider fixed and let the lid project eight painted
        -- rows over the floor, just short of the walking sprite's feet.
        local row=Architecture.dividerEdge(g:at(x,z-2)) and z+1 or P.wallRow(g,x,z,obj.w)
        local p=P.at(m,g,x,row,x,z-1)
        if kind=="display_cabinet" and obj.pair=="oak_lab" and obj.mid==0x31f then
            module("pipe_display")(p)
        else
            fittedCabinet(p,obj)
        end
        obj.drawn=true
    elseif obj.root=="lab_console" then
        for i=x,x+obj.w-1 do
            g.panel[key(i,z-1)],g.panel[key(i,z)]=0x69,0x71
        end
        fill(x,z+1,obj.w,1,0x81)
        labConsole(P.at(m,g,x,z+1,x,z-1),kind=="lab_screen")
        obj.drawn=true
    elseif kind=="lab_machine" then
        if obj.mid==0x2c0 then
            -- The wall-backed artwork needs the same two floor rows as
            -- the freestanding machine. Set the backing behind its feet.
            for i=x,x+1 do
                g:at(i,z-1).fixtureInset=1
                g.panel[key(i,z-1)]=0x69
                g.panel[key(i,z)]=0x71
            end
            fill(x,z+1,2,1,0x79)
        else
            fill(x,z-1,2,3,0x289)
        end
        g:contact(x+1,z+.9,1.65,1.55,.61)
        machine(P.at(m,g,x,z,x,z-1))
    elseif kind=="research_shelf" then
        fill(x,z-1,obj.w,3,0x289)
        -- The shelf spans both blocked rows. The carton occupies the
        -- middle of the lid and projects one row above its rear edge.
        local p=P.at(m,g,x,z,x,z-1)
        local h,d=20/Mesh.indoorRise,19/Mesh.indoorDepth
        local base=1/Mesh.indoorRise
        p:box(0,base,16-d,32,h,16,steel)
        p:front(0,32,base,h,16.02,0,20,32,19)
        p:caseFeet(obj.art,16-d,16,base,0x52526a)
        for _,a in ipairs({0,24}) do
            p:top(a,a+8,16-d,16,h+.02,a,1,8,19)
        end
        local cartonFront=16-4/Mesh.indoorDepth
        p:top(8,24,cartonFront,16,h+.02,8,16,16,4)
        local box=P.at(m,g,x,z,x,z-1,h/16)
        local lid=6/Mesh.indoorDepth
        box:foldedBox(8,cartonFront-lid,16,lid,10/Mesh.indoorRise,8,0,6,16,steel)
        g:contact(x+1,z+.53,1.9,.95,.53)
    end
end

local function furniture(m,g,replace,plain)
    local pair=g.primary
    local home=pair=="player_house" or pair=="house"

    local key=g.key
    local function fill(x,z,w,h,mid)
        local sample=plain[mid] or plain.base
        if type(mid)=="table" then sample=mid
        elseif not plain[mid] and mid and mid~=0x45 then
            local u,v=g:sample(mid)
            if u then sample={u,v} end
        end
        if mid==0x45 and not plain[mid] and plain[0x44] then
            sample={plain[0x44][1],plain[0x44][2]+.68,1,.31}
        end
        for i=x,x+w-1 do
            for j=z,z+h-1 do replace[key(i,j)]=sample end
        end
    end
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local id=g:mid(x,z)
            local unused=inside(g,x,z) and not replace[key(x,z)] and not g.panel[key(x,z)]
            local primary=id<0x280 and (plain[0x109] or plain[0x12b] or plain[1] or plain[0xa9])
            local obj=unused and Catalogue.anchor(g,x,z)
            local fitted=obj and obj.owner=="domestic.lua" and (home or primary or obj.wallpaper or obj.key=="ship_bin")
                and (Domestic.fit(m,g,x,z,obj,plain,fill) or Domestic.loose(m,g,x,z,obj,fill))
            if obj and obj.owner=="nursery.lua" then
                module("nursery").fit(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="roofobjects.lua" then
                module("roofobjects").fit(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="museum.lua" then
                module("museum").fit(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="gym.lua" then
                Gym.draw(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="league.lua" then
                module("league").fit(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="clinic.lua" and obj.wallpaper then
                module("clinic").fit(m,g,obj,fill)
                fitted=true
            elseif obj and obj.owner=="exchanges.lua" then
                module("exchanges").prepare(g,obj,fill)
                Models.draw(m,g,obj)
                fitted=true
            elseif obj and obj.owner=="seacottage.lua" then
                module("seacottage").prepare(g,obj,fill)
                Models.draw(m,g,obj)
                fitted=true
            -- Burgled house: fallen furniture and floor debris.
            elseif obj and obj.owner=="burglary.lua" then
                module("burglary").prepare(g,obj,fill)
                Models.draw(m,g,obj)
                fitted=true
            elseif obj and obj.owner=="linkroom.lua" then
                module("linkroom").prepare(m,g,obj,fill)
                Models.draw(m,g,obj)
                fitted=true
            elseif obj and obj.owner=="bookshelves.lua" then
                Bookshelves.prepare(g,obj,fill)
                Models.draw(m,g,obj)
                fitted=true
            end
            if unused and not fitted and not Shutters.fit(m,g,x,z,id,fill)
                    and not Fountains.indoor(m,g,x,z,id,replace)
                    and not Machines.fit(m,g,x,z,id,fill,obj) and not Study.fit(m,g,x,z,id,fill,plain,obj)
                    and not Worktops.fit(m,g,x,z,obj,fill) and not Market.fit(m,g,x,z,id,fill,replace)
                    and not Exhibits.fit(m,g,x,z,id,plain,fill,replace) then
                if obj and (obj.owner=="interior.lua" or obj.key=="rug") then I.fixture(m,g,obj,fill) end
            end
        end
    end
end

local Flooring=module("flooring")
local function room(m,g)
    Shell.scan(g)
    if Venues.draw(m,g) or Rotunda.draw(m,g) or Basins.draw(m,g) then return end
    local key=g.key
    local paint,counts,plain={},{},{}
    local best=0
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            -- Pick an intact panel for the sides of returns, even where
            -- almost every divider carries a phone, cabinet or painting.
            if g.primary==Mesh.officePair and not g.officeWall and Architecture.officePanel(g,x,z) then
                g.officeWall={x,z}
            end
            if inside(g,x,z) and (c.coll==0 or c.coll==0x2b and c.beh==8) then
                local id=c.mid
                counts[id]=(counts[id] or 0)+1
                plain[id]=plain[id] or {x,z}
                if counts[id]>best then best=counts[id]; plain.base=plain[id] end
            end
        end
    end
    plain.base=plain.base or {g.cx,g.cz}
    g.panel={}
    local recover,masked,margin,clear=Flooring.new(g,plain,counts,paint)
    if g.checkpoint then g.checkpoint(g) end
    Decor.populate(m,g,paint,plain)
    if g.checkpoint then g.checkpoint(g) end
    Cargo.plan(g,paint,plain)
    if g.checkpoint then g.checkpoint(g) end
    furniture(m,g,paint,plain)
    if g.checkpoint then g.checkpoint(g) end
    -- A chamfered perimeter changes the walls, not the contents.
    -- Pass through the recovered material under each fitted object.
    if Shell.court(m,g,paint,recover) then return end
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if c.coll==0x72 and not c.void then Stairs.place(m,g,x,z,c,paint,plain) end
        end
    end
    local estate=module("mansion")
    if g.primary==estate.pair then estate.plan(m,g,paint,plain) end
    local plantWalls=module("powerplant")
    if g.primary==plantWalls.pair then plantWalls.plan(m,g,paint,plain) end
    Gym.walls(m,g,paint,plain)
    Partitions.stagger(m,g,paint)
    Partitions.plan(g,paint,plain)
    local layout=g.def.midLayout
    local last=(layout.trueHeight or layout.height)-1
    -- A repeated parapet on both edges is one low surround. Stair
    -- landings can replace its rear artwork with a strip of floor.
    local view=g.overlook
    if view and view.back<view.link.front-1 then
        local frontRow,back=view.link.front-1,view.back
        local matches=0
        for x=0,view.width-1 do
            if inside(g,x,frontRow) and inside(g,x,back) and g:blocked(x,frontRow)
                and g:mid(x,frontRow)==g:mid(x,back) then matches=matches+1 end
        end
        if matches>view.width/2 then
            for x=0,view.width-1 do paint[key(x,back)]=false end
            view.parapet=frontRow
        end
    end
    if g.primary=="building__rom_082d50c4" then module("league").surround(m,g,paint,plain) end
    Walls.surround(m,g,paint)
    if g.checkpoint then g.checkpoint(g) end
    Walls.plan(g,paint,last)
    if g.checkpoint then g.checkpoint(g) end
    Cornice.plan(g,paint,last)
    if g.checkpoint then g.checkpoint(g) end
    -- Wall openings: trace warp holes once the lids are known.
    Openings.plan(g)
    if g.checkpoint then g.checkpoint(g) end
    for _,run in ipairs(g.cornices) do Stairs.decorative(m,g,run,paint,plain) end
    local pieces=Relief.components(g,paint,last,masked)
    if g.checkpoint then g.checkpoint(g) end
    -- At an inside L the missing quarter is connected to open space
    -- diagonally. Continue the front trim to the actual edge of the
    -- side wall instead of restoring an entire square over that void.
    local function shoulder(i,z,side)
        local tile,below=g:at(i,z),g:at(i,z+1)
        if not (tile and tile.coll==0 and tile.extent and tile.extent.n==192 and not tile.extent.rect and
                below and below.extent and inside(g,i,z+1) and not inside(g,i+side,z+1)) then return end
        local e=below.extent
        return (side<0 and e.l==8 or side>0 and e.r==8) and i+.5 or nil
    end
    for z=g.z0,g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            if inside(g,x,z) and not c.swept and not c.sideWall then
                local left=not inside(g,x-1,z)
                local right=not inside(g,x+1,z)
                local north=not inside(g,x,z-1)
                local south=not inside(g,x,z+1)
                local base=paint[key(x,z)]
                local ext=c.extent
                local l=left and x+ext.l/16 or x
                local r=right and x+ext.r/16 or x+1
                local cut=ext.n==192 and (shoulder(x,z,-1) or shoulder(x,z,1))
                if c.coll==0 and not cut then
                    -- The intact half above a partition can reach the
                    -- room perimeter. Only the missing *depth* needs a
                    -- donor there. A lateral cut defines the floor outline.
                    local fullWidth=ext.t==0 and ext.l==0 and ext.r==16 and ext.b==8 and Walls.supported(g,x,z+1)
                    base=recover(x,z,c,base,not (north or south) and (not (left or right) or fullWidth),left)
                    if c.floorTrim and not base then base=plain.base end
                elseif base and not base[3] and (c.coll==7 or c.coll==0x72) then
                    -- Stair landings and fitted furniture bypass walking
                    -- floor recovery but can sample the same painted strip.
                    base=clear(g:mid(base[1],base[2])) or base
                elseif base==nil and ext.n<256 then
                    if c.coll==7 and ext.rect and Walls.supported(g,x,z-1) and Walls.supported(g,x,z+1) then
                        -- A straight partition can pass an inner corner
                        -- between rooms. Keep its cross-section continuous
                        -- through the turn instead of cutting a notch.
                        if left and inside(g,x-1,z-1) and inside(g,x-1,z+1) then l=x end
                        if right and inside(g,x+1,z-1) and inside(g,x+1,z+1) then r=x+1 end
                    end
                end
                local f=south and z+ext.b/16 or z+1
                local divider=c.crossWall
                if base==nil and c.wallRows then
                    local lower=g:at(x,z+1)
                    local rows=c.wallRows
                    local tall=rows>1
                    local id=lower and lower.mid
                    local fixture=tall and not g.panel[key(x,z+1)] and not lower.artCrop and
                        (id==0x73 or id==0x74 or id>=0x30 and id<=0x37 or
                            (id==0x28f or id==0x28a) and g.primary=="player_house")
                    local joined=divider or (g.partitions and tall)
                    local profile=c.wallCap or c.cornice and c.cornice.stepped
                    local first=profile and Architecture.cabinet(g,x,z,paint)
                    if not c.cornice then
                        wall(m,g,x,z,rows,fixture or first,l,r,joined)
                    elseif c.object and c.object.builder=="bikeparts.lua" then
                        -- This continuous wall is drawn later by Cornice.draw.
                        -- Its lower course starts above the painted baseboard.
                        local run=c.cornice
                        F.wallMount(P.at(m,g,x,run.front,x,z,run.extra/16/Mesh.indoorRise),2/Mesh.indoorRise)
                    end
                    if first then
                        cabinet(m,g,x,z,first)
                    elseif fixture then
                        local edge=c.cornice and c.cornice.front or c.wallFront or z+rows
                        slab(m,l,edge+.006,r,edge+.46,.01,1.68,steel,x,z+.68,1,1.77,.25)
                    end
                    c.wall,c.divider=true,divider
                    base=c.stairFront or plain.base
                    for j=1,rows-1 do
                        local k=key(x,z+j)
                        local part=g:at(x,z+j)
                        if not part.swept and paint[k]~=false then
                            local exposed=c.wallFront==z+j and rows==2
                            paint[k]=part.wallFloor or c.wallFloor or exposed and margin(x,z+rows,part) or base
                        end
                    end
                    if c.stairOpening then base=false end
                    if c.leftFront~=c.rightFront then
                        g:contact(x+.25,c.leftFront,.62,.78,.39)
                        g:contact(x+.75,c.rightFront,.62,.78,.39)
                    else
                        local foot=c.leftFront or c.cornice and c.cornice.front or c.wallFront or z+rows
                        g:contact(x+.5,foot,1.24,.78,.39)
                    end
                    if fixture and not first and paint[key(x,z+2)]==nil then
                        paint[key(x,z+2)]=plain[9] or plain[0x281] or base
                    end
                elseif base==nil and (c.coll==7 or c.coll>=0x82) and (z<last or pieces[key(x,z)]) then
                    local group=pieces[key(x,z)]
                    local height=group and group.height or .62
                    if (left or right) and c.coll==7 and ext.n<256 then height=.37 end
                    -- Pickups are independent event sprites, even when placed
                    -- on a worktop. Publish its height with the geometry.
                    g.propHeights[key(x,z)]=height+.003
                    local t=z+ext.t/16
                    local v,w=(ext.b-ext.t)/16,(ext.r-ext.l)/16
                    if not ext.rect then
                        m:box({l,0,t},{r,height,f},steel)
                        Shell.cutPanel(m,g,x,z,l,r,0,height,f+.002)
                    else
                        local panel=g.panel[key(x,z)]
                        local u,q=x+ext.l/16,t
                        if panel then u,q=g:sampleOr(panel,u,q) end
                        if c.artCrop then u,q,w,v=unpack(c.artCrop) end
                        if c.object and c.object.key=="service_pad" and Market.counterPad(m,g,x,z,height+.003) then
                            u,q=g:sampleOr(0x2d4,x,z)
                        elseif c.object and c.object.owner=="worktops.lua" and Worktops.countertop(m,g,x,z,c.object,height+.003) then
                            u,q=g:sampleOr(0x2bf,x,z)
                        end
                        if group and group==pieces[key(x,z+1)] then
                            -- Keep the whole counter at its joined height and
                            -- replace the painted laptop with a separate mesh.
                            if c.object and c.object.key=="reception_laptop" then
                                u,q=g:sampleOr(0x36c,x,z)
                                module("deskcomputers").counter(P.at(m,g,x,z,x,z,height+.003))
                                c.object.drawn=true
                            end
                            m:box({l,0,t},{r,height,f},steel)
                            top(m,l,t,r,f,height+.003,u,q,w,v)
                        else
                            -- Keep the cap level with the preceding tiles.
                            -- Only the source cut changes at the leading edge.
                            local split=group and group.fold and group.fold/16 or v*.65
                            slab(m,l,t,r,f,0,height,steel,u,q,w,v,split)
                            if view and z==view.parapet then
                                local back=view.back
                                -- Only the rear corner caps turn the outline into the side walls.
                                -- Keep the front-facing shading from the shared parapet.
                                local corner=x==0 or x==view.width-1
                                slab(m,l,back,r,back+1,0,height,steel,u,q,w,v,split,corner and back)
                                g.propHeights[key(x,back)]=height+.003
                                g:contact(x+.5,back+1,.98,.85,.39)
                            end
                        end
                    end
                    g:contact(x+.5,z+.56,.98,.85,.39)
                    base=plain.base
                end
                -- The raised mat covers its own printed rectangle. Keep
                -- the local floor artwork visible around the inset ends.
                if c.doorRug then Shell.exit(m,g,x,z) end
                -- The solid rear curb covers the partial row at the deck edge.
                if view and view.deckBack and z<view.deckBack then base=false end
                if base~=false then
                    local u,v=x,z
                    if base then u,v=base[1],base[2] end
                    if c.wallCut or c.floorTrim then
                        Flooring.underWall(m,x,z,c,base,c.wallDonor or plain.base)
                    elseif not base and c.extent.n<256 then
                        Shell.cutFloor(m,g,x,z)
                    elseif base and base[3] then
                        top(m,l,z,r,f,0,u,v,base[3],base[4])
                    else
                        m:floor(l,z,r-l,f-z,0,u,v)
                    end
                end
                -- A cropped floor can move a pickup, but empty space
                -- beyond it is never evidence for a wall or a base.
                if south and f<z+1 and not g.ledgeDepth[key(x,z)] and not c.threshold then
                    g.ledgeDepth[key(x,z)]=(f-z)*.5-.55
                end
            end
        end
    end
    Cornice.draw(m,g)
    Walls.draw(m,g)
    Partitions.draw(m,g)
end

function I.draw(m,g)
    g.propHeights,g.ledgeDepth={},{}
    if g.cave then Shell.scan(g); Cavern.draw(m,g) else room(m,g) end
end
return I
