-- The counter, till, display cases and shelf units are independent pieces.
local _,module=...
local Catalogue=module("catalogue")
local Mesh=module("mesh")
local G=module("geometry")
local Counter=module("storecounter")
local P,F=module("parts"),module("fixtures")
local M={}
local ink,slate=0x505369,0x7d8593
local white=0xf5f7fc
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local clearance=1/rise
-- A session can replace the order sheet with an empty glass case.
-- Sample the uninterrupted glazing beneath the separate page so the
-- animated and static versions share a single countertop silhouette.
local glazing={{0x2a8,0x2bf,0x2aa},{0x2b0,0x2c0,0x2b2}}
local glassFront,glassHeight=15,9/rise
local function display(p,w)
    p:foot(w*.5,11,w*.71,12,.56)
    p:light(w*.5,14,w,25,.063,.133,.178)
    local back=glassFront-11/depth
    p:foldedBox(0,back,w,11/depth,glassHeight,0,-4,7,15,ink,1,clearance)
    p:feet(2,w-2,back,glassFront,3,clearance,ink)
end

-- The glass case hides the bottom of the stock box in the drawing.
-- Unfold the twelve visible rows over the lid and the top of the front,
-- then carry the cardboard and tape down to the floor on the clerk's side.
local function stockBox()
    local s=G.new()
    local front=14.5
    local back=front-9/depth
    local function section(x)
        local y,lip,fold,base=16,16-1/rise,16-3/rise,1/rise
        return {{x,y,back},{x,y,front-1/depth},{x,lip,front},{x,fold,front},
                {x,base,front},{x,0,front},{x,0,back},{x,base,back},
                {x,fold,back},{x,lip,back}}
    end
    local function endPanel(r,reverse)
        local function panel(a,b,c,d,paint)
            if reverse then s:face(r[d],r[c],r[b],r[a],paint)
            else s:face(r[a],r[b],r[c],r[d],paint) end
        end
        panel(1,2,3,10,"flap")
        panel(10,3,4,9,"card")
        panel(9,4,5,8,"side")
        panel(8,5,6,7,"edge")
    end
    local left=section(0)
    endPanel(left,true)
    for _,x in ipairs({1,6,10,15,16}) do
        local right=section(x)
        local function v(q,row) return s:vertex(q,q[1]/16,row/12) end
        local function fold(i,a,b,style)
            s:quad(v(left[i],a),v(left[i+1],b),v(right[i+1],b),v(right[i],a),style)
        end
        fold(1,0,8,"lid")
        fold(2,8,10,"crease")
        fold(3,10,12,"front")
        local function band(i,style)
            local j=i%#left+1
            s:face(left[i],left[j],right[j],right[i],style)
        end
        local stripe=(x==1 or x==16) and "edge" or x==10 and "tape"
        band(4,stripe or "card")
        band(5,"edge")
        band(6,"edge")
        band(7,"edge")
        band(8,stripe or "card")
        band(9,stripe or "card")
        band(10,stripe or "flap")
        left=right
    end
    endPanel(left,false)
    return s
end
local carton=stockBox()
local wrapper={lid=G.art(0,0,16,12,21,1.02),crease=G.art(0,0,16,12,21,1.07),
    front=G.art(0,0,16,12,21,1.12),edge=ink,flap=0xdecd6a,card=0xc5b44a,side=0xb4a441,tape=0x837310}

-- All three devices sit on the same cap. The CRT's glass straddles the
-- tile seam at row 16, so its bezel and screen need one upright face.
local demoHeight=8/rise
local function demoStation(p)
    local front=15.8
    p:foldedBox(16,front-6/depth,16,6/depth,10/rise,16,8,14,24,ink,2)
    -- The controller obscures the console's left front corner. Keep its
    -- buttons off the console face and give the pad its own thickness.
    local nose=front-3/depth
    local back=nose-8/depth
    p:case(2,0,back,14,4/rise-.04,nose-.04,.55,ink)
    p:top(3,13,back,back+1/depth,4/rise,3,9,10,1,1.02,21)
    p:top(2,14,back+1/depth,nose,4/rise,2,10,12,7,1.02,21)
    p:front(2,14,2/rise,4/rise,nose,2,17,12,2,1.12,21)
    p:front(8,14,0,2/rise,nose,8,19,6,2,1.12,21)
    p:foldedBox(0,nose,8,front-nose,2/rise,0,19,22,24,ink,1)
end

local function demoCounter(m,g,x,z)
    local p=P.at(m,g,x,z+1,x,z)
    local h=demoHeight
    p:case(1,0,.7,111,1/rise,15.7,3,ink)
    p:case(1.3,1/rise,1,110.7,4/rise,15.8,3,0x83bd39)
    p:case(0,4/rise,0,112,5/rise,16,4,ink)
    p:case(.15,5/rise,.15,111.85,h,15.95,4,0xd5cde6)
    p:case(1,h,1,111,h+.04,15,3,white)
    p:front(5,107,0,h,16.04,5,24,102,8,1.12,21)
    p:support(7,1,h+.04)
    for i=0,6 do
        p:foot(i*16+8,8,16,12,.48)
        local station=Catalogue.anchor(g,x+i,z+1)
        if station and station.key=="demo_station" then
            demoStation(P.at(m,g,x+i,z+1,x+i,z,(h+.04)/16))
        end
    end
end

-- Two bays share a centre post. Keep the painted rows on separate
-- surfaces so the stock sits behind the rails in both shop layouts.
local function shelves(p,row)
    local back=19
    local lip=back+4/depth-.5
    local function panel(x,X,bottom,first,last,z,body,light)
        local y,Y=bottom/rise,(bottom+last-first)/rise
        p:box(x,y,back,X,Y,z,body)
        p:front(x,X,y,Y,z+.02,x,row+first,X-x,last-first,light or 1.12,21)
    end
    p:box(0,clearance,back-.5,48,18/rise,back,ink)
    for _,x in ipairs({0,22,44}) do
        panel(x,x+4,0,8,26,lip,ink)
    end
    for _,x in ipairs({4,26}) do
        p:foot(x+9,24,18,10,.64)
        -- Rows 18–19 look down into the bins. The cyan rim folds
        -- over their projecting front, above the dark bottom edge.
        local rear=lip+.3
        local front=rear+1.5/depth
        p:box(x,clearance,back,x+18,8/rise,rear,ink)
        p:box(x,2/rise,rear,x+18,7/rise,front,ink)
        p:top(x,x+18,rear,front,7/rise+.02,x,row+18.5,18,1.5,1.08,21)
        p:front(x,x+18,2/rise,7/rise,front+.02,x,row+20,18,5,1.12,21)
        for tier=0,1 do
            local y=8+tier*5
            local first=14-tier*4
            p:box(x,y/rise,back,x+18,(y+.5)/rise,lip+.25,ink)
            p:box(x,(y+.5)/rise,back,x+18,(y+1)/rise,lip+.3,0xdee6e6)
            for _,a in ipairs({x+1,x+10}) do
                local b=a+(a==x+1 and 8 or 7)
                local z=lip-.75
                panel(a,b,y+1,first,first+3,z,ink,1.18)
                p:top(a,b,z-1/depth,z,(y+4)/rise+.02,a,row+first,b-a,1,1.08,21)
            end
        end
    end
    -- The four back corners in the sprite contain wall pixels.
    -- Build the dark outline around the white lids and green labels.
    p:box(0,18/rise,back,48,19/rise,lip+.5,ink)
    for x=0,24,24 do
        panel(x,x+24,19,4,7,lip+.5,ink)
        p:top(x+1,x+23,lip+.5-3/depth,lip+.5,22/rise+.02,x+1,row+1,22,3,1.02,21)
    end
end
-- Unfold the sprite around one extruded profile. Row 12 is the bottom,
-- row 8 meets the keypad and row 5 meets the top of the display.
local function register(p,base,offset,flip)
    local step=1/rise
    local deck,high=base+4*step,base+7*step
    local side=15
    local back=side-10/Mesh.indoorDepth
    local function span(x,X)
        if flip then return 16-X,16-x end
        return x,X
    end
    local left,right=span(2,16)
    local keys,edge=span(4,7)
    local hood,endcap=span(10,16)
    local tray,lip=span(2,3)
    local clerk=flip and right or left
    local out=flip and 1 or -1
    -- The dark rim drops two sprite rows between the keypad and the drawer.
    local rim=back+1/Mesh.indoorDepth
    local corner=back+2/Mesh.indoorDepth
    local a,b=span(2,4)
    local start,stop=span(3,4)
    local za,zb=flip and back or corner,flip and corner or back
    local innerLeft=p:pt(start,deck,math.max(za,rim))
    local innerRight=p:pt(stop,deck,math.max(zb,rim))
    local outerLeft,outerRight=p:pt(a,deck,za),p:pt(b,deck,zb)
    p:plane(outerLeft,outerRight,innerRight,innerLeft,tray,offset,1,1)
    p.m:solid(outerRight,outerLeft,p:pt(a,base,za),p:pt(b,base,zb),slate)
    p:top(tray,lip,corner,side,deck,tray,offset,1,8)
    p:plane(innerLeft,innerRight,p:pt(stop,deck,side),p:pt(start,deck,side),start,offset,1,8)
    p:top(keys,edge,back,rim,deck,flip and 9 or 6,offset-2,1,1)
    p:top(keys,edge,rim,side,deck,keys,offset-1,3,9)
    p:top(hood,endcap,back,side,high,hood,offset-5,6,10)

    -- Each successive column of the screen is painted one row higher.
    for i=0,2 do
        local l,r=span(7+i,8+i)
        local y,Y=deck+i*step,deck+(i+1)*step
        if flip then y,Y=Y,y end
        p:plane(p:pt(l,y,back),p:pt(r,Y,back),p:pt(r,Y,side),p:pt(l,y,side),l,offset-3-i,1,10)
    end

    -- The whole side, including the printed stripe, lies on one plane.
    p:front(left,right,base,deck,side,left,offset+8,14,4,1)
    p:front(hood,endcap,deck,high,side,hood,offset+5,6,3,1)
    local l,r=span(7,10)
    local apex=flip and l or r
    p.m:triangle(p:pt(l,deck,side),p:pt(apex,high,side),p:pt(r,deck,side),0xb4b4a4)
    p.m:triangle(p:pt(r,deck,back),p:pt(apex,high,back),p:pt(l,deck,back),slate)
    local rearLeft,rearRight=span(4,16)
    p.m:solid(p:pt(rearRight,deck,back),p:pt(rearLeft,deck,back),p:pt(rearLeft,base,back),p:pt(rearRight,base,back),slate)
    p.m:solid(p:pt(endcap,high,back),p:pt(hood,high,back),p:pt(hood,deck,back),p:pt(endcap,deck,back),slate)

    -- End panels close the shell. The drawer sits inside the low end.
    local function panel(x,y,z,Z,h,color)
        if x>8 then z,Z=Z,z end
        p.m:solid(p:pt(x,h,z),p:pt(x,h,Z),p:pt(x,y,Z),p:pt(x,y,z),color)
    end
    panel(flip and left or right,base,back,side,high,0xdee6e6)
    panel(clerk,base,corner,side,deck,ink)
    panel(clerk+out*.05,base+1,corner+1,side-1,deck-1,0xb4b4a4)
    panel(clerk+out*.1,base+3,corner+3,side-3,base+4,ink)
end
local function till(p,reverse)
    p:foot(8,28,12,30,.56)
    -- Use clean glass under the till, then wrap the mat and edge over a square front.
    p:box(0,clearance,0,16,13,17,ink)
    p:top(0,16,0,17,13.05,0,24,16,13)
    p:foldedBox(0,17,16,30,13.05,0,reverse and 22 or 14,39,47,ink,nil,clearance)
    p:feet(1,15,0,47,3,clearance,ink)
    register(p,13.05,reverse and 8 or 0,reverse)
end
-- One incline from the blue outer edge to the tray. Project the sprite
-- down the slope and over the front without shifting the red base stripe.
local function rackRim(p,mirror)
    local left=mirror and 12 or 0
    local back=48-36/depth
    local function height(x)
        return (9+(mirror and 16-x or x))/rise
    end
    local function point(x,y,z)
        return {p:pt(x,y,z),p.u+x/16,p.v+(46+(z-48)*depth-y*rise)/16}
    end
    local function face(a,b,c,d,light,region)
        p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],light,nil,21,region)
        p.m:tri(a[1],c[1],d[1],a[2],a[3],c[2],c[3],d[2],d[3],light,nil,21,region)
    end
    -- Clamp each column to its stepped rear outline. Adjacent columns
    -- share the same plane and fold edge, with no walls between them.
    for x=left,left+3 do
        local y,Y=height(x),height(x+1)
        local a,b=point(x,y,back),point(x+1,Y,back)
        local c,d=point(x+1,Y,48),point(x,y,48)
        local region={a[2],math.max(a[3],b[3]),b[2],p.v+45/16}
        face(a,b,c,d,1.02,region)
        face(d,c,point(x+1,clearance,48),point(x,clearance,48),1.12,region)
    end
    local right=left+4
    local a,b=p:pt(left,height(left),back),p:pt(right,height(right),back)
    local l,r=p:pt(left,clearance,back),p:pt(right,clearance,back)
    local t,f=p:pt(left,clearance,48),p:pt(right,clearance,48)
    local blue=0x5294c5
    p.m:solid(b,a,l,r,blue,nil,true)
    p.m:solid(t,f,r,l,blue,nil,true)
    if mirror then
        p.m:solid(p:pt(right,height(right),48),b,r,f,blue,nil,true)
    else
        p.m:solid(a,p:pt(left,height(left),48),t,l,blue,nil,true)
    end
end

local function rack(p,mirror)
    p:foot(8,24,13,32,.65)
    -- Wrap the stepped outer rim, trays and raised spine separately.
    -- All strips end at the same front edge, including the red stripe.
    local function strip(x,w,first,fold)
        if mirror then x=16-x-w end
        local d=(fold-first)/depth
        p:foldedBox(x,48-d,w,d,(52-fold)/rise,x,first-6,fold-6,45,ink,nil,clearance)
    end
    rackRim(p,mirror)
    strip(4,6,3,39)
    strip(10,1,1,37)
    strip(11,4,0,36)
    strip(15,1,1,37)
    p:feet(0,16,48-36/depth,48,3,clearance,ink)
end
local plum,lilac,mist=0x594e70,0xb79acb,0xe5dff2
local function bench(p,right)
    local back=right and 12 or 0
    local seat=right and 0 or 4
    p:foot(8,24,11,28,.55)
    for _,x in ipairs({1,12}) do
        for _,z in ipairs({2,43}) do
            p:box(x,0,z,x+3,3,z+3,plum)
            p:box(x,1,z-.1,x+3,2,z+3.1,0x92be4d)
        end
    end
    p:case(.4,3,1,15.6,6,47,1.4,plum)
    p:case(back,6,1,back+4,15,47,1.2,plum)
    p:case(back+.3,15,1.4,back+3.7,16,46.6,1,lilac,0xe3bae9)
    -- One upholstered pad spans the three independently usable seats.
    p:case(seat,6,0,seat+12,8,48,1.5,plum)
    p:case(seat+.6,8,.5,seat+11.4,9,47.5,1.5,mist,white)
    for row=0,2 do P.at(p.m,p.g,p.x,p.z+row):cushion(9) end
end

-- The 32 rows split into a four-pixel crown, ten-pixel dial face,
-- four-pixel ledge and fourteen-pixel cabinet. Keep the keypad upright.
local function phone(p)
    local shell,shade=0x9c8bac,0x52526a
    local shelf,head=14/rise,24/rise
    local face=16-4/depth
    local rear=face-4/depth
    p:foot(8,11,10,9,.44)
    for x=2,10,8 do
        p:box(x,0,5,x+4,2/rise,16,shade)
        p:front(x,x+4,0,2/rise,16.04,x,22,4,2,1.16)
    end
    p:box(0,2/rise,4,16,shelf,16,shade)
    p:front(0,16,2/rise,shelf,16.04,0,10,16,12,1.18)
    p:top(1,15,4,16,shelf+.04,1,8,14,2,1.08)
    p:front(6,15,shelf,head,face+.04,6,-4,9,10,1.19)
    -- Step the lid in plan so the wallpaper stays outside its outline.
    for i=0,3 do
        local left=4-i
        local z=rear+i/depth
        local right=math.min(13+i,15)
        p:box(left,shelf,z,right,head,z+1/depth,shade)
        p:top(left,right,z,z+1/depth,head+.04,left,i-8,right-left,1,1.06)
    end
    -- A shallow receiver keeps the two white highlights clear of the keys.
    p:box(2,shelf+4/rise,face,5,head-2/rise,face+.55,shell)
    p:front(2,5,shelf+4/rise,head-2/rise,face+.6,2,0,3,1,1.18)
    for _,row in ipairs({3,9}) do
        local top=head+(4-row+.7)/rise
        p:case(1,top-5/rise,face-.2,6,top,face+1.25,.5,shade)
        p:front(1,6,top-5/rise,top,face+1.3,1,row-8,5,5,1.18)
    end
end

local function pad(p)
    p:case(0,0,2,16,1,14,1.5,ink)
    p:case(.7,1,2.7,15.3,1.3,13.3,1,0x81b848)
    p:case(2,1.3,4,14,1.6,12,1.4,0xffdf59)
end

-- A fitted till and a folded counter have different deck heights.
-- Place the same pad after the deck has supplied its actual surface.
function M.counterPad(m,g,x,z,height)
    local obj=Catalogue.anchor(g,x,z)
    if not obj or obj.key~="service_pad" then return end
    pad(P.at(m,g,x,z,nil,nil,height))
    obj.drawn=true
    return true
end

local function directory(p)
    -- Tilt the whole menu toward the customer. Each row moves back half
    -- a pixel and rises just enough to project to one original texel.
    local step=(1-depth*.5)/rise
    local function point(x,row,offset)
        return p:pt(x,(16-row)*step,12-.5*(16-row)+offset)
    end
    local frame=0x625a41
    local function panel(x,X,t,b)
        p:plane(point(x,t,0),point(X,t,0),point(X,b,0),point(x,b,0),x,t-8,X-x,b-t,1.14,21)
        p.m:solid(point(X,t,-1),point(x,t,-1),point(x,b,-1),point(X,b,-1),frame)
        for _,i in ipairs({x,X}) do
            if i==x then p.m:solid(point(i,t,-1),point(i,t,0),point(i,b,0),point(i,b,-1),frame)
            else p.m:solid(point(i,t,0),point(i,t,-1),point(i,b,-1),point(i,b,0),frame) end
        end
    end
    panel(2,14,0,1)
    panel(1,15,1,15)
    panel(2,14,15,16)
    p.m:solid(point(2,0,-1),point(14,0,-1),point(14,0,0),point(2,0,0),frame)
    for _,x in ipairs({4,10}) do
        p:box(x,0,4,x+2,.65,12.6,frame)
        p:box(x,0,11.4,x+2,1.8,12.6,0xc5ac5a)
        p:front(x,x+2,0,1.8,12.62,x,6,2,2,1.2,21)
        p:box(x,.65,4.5,x+2,7,7.2,0x8b7b52)
    end
end

-- The bike shop has three six-pixel courses. Model the dark recesses and
-- put the painted labels on the individual cartons behind each lip.
local stock={
    {{5,7},{9,14},{16,22},{24,27}},
    {{4,11},{13,22},{24,27}},
    {{5,10},{12,17},{19,27}}
}
local sage=0x83948b
local function bikeShelf(p)
    local front=29
    local back=front-8/depth
    local function y(row) return (32-row)/rise end
    p:foot(16,25,29,9,.56)
    p:box(3,clearance,back,29,y(13),back+1.4,ink)
    p:feet(2,30,back,front,2,clearance,ink)
    for _,x in ipairs({0,29}) do
        p:case(x,clearance,back,x+3,y(13),front,.56,ink)
        p:box(x+.6,clearance,front,x+2.4,y(13),front+.14,sage)
    end
    for i,packages in ipairs(stock) do
        local row=7+6*i
        local shelf=y(row+4)
        p:box(3,y(row+6),back+1.4,29,shelf,front,ink)
        p:front(3,29,y(row+6),shelf,front+.05,3,row+4,26,2,1.14,21)
        for j,span in ipairs(packages) do
            local x,X=span[1],span[2]
            local z=front-.55-(j%2)*.34
            local top=shelf+4/rise
            p:box(x,shelf,back+2.2,X,top,z,ink)
            p:front(x,X,shelf,top,z+.04,x,row,X-x,4,1.18,21)
        end
    end
    -- Keep the white stripes on the two ends of the lid. The outside
    -- corners on the first row contain wall pixels.
    p:case(0,y(13),back,32,y(11)-.04,front,1,ink)
    p:top(1,31,back,back+1/depth,y(11),1,3,30,1)
    p:top(0,32,back+1/depth,front,y(11),0,4,32,7)
    p:front(.85,31.15,y(13),y(11),front+.04,1,11,30,2,1.1,21)
end

-- A thin chequered laminate over a dark apron. Four rebated gold legs
-- leave the end views open and carry the front and back edges equally.
local leg=G.panel(4,8.5,3.8,.7,.25,1)
local function bikeTable(p)
    local front=15.7
    local back=front-11/depth
    local h=8/rise
    local offset,radius=2.35,1.96
    p:foot(16,8,28,14,.52)
    for _,x in ipairs({3,29}) do
        for _,z in ipairs({back+offset,front-offset}) do
            p:shape(leg,ink,{x,0,z})
            p:box(x-1,1.1,z-radius,x+1,5.25,z+radius,0xb99c48)
            p:box(x-1,5.25,z-radius,x+1,8.4,z+radius,slate)
        end
        -- Join the two trim panels at their inside edges. Only the
        -- narrow strip above them runs all the way across the legs.
        p:box(x-1,6,back+offset+radius,x+1,8.4,front-offset-radius,ink)
        p:box(x-1,8.4,back+2,x+1,h-3,front-2,ink)
    end
    for _,z in ipairs({back+.55,front-1.75}) do
        p:box(4,6,z,28,h-3,z+1.2,ink)
        p:box(5,7.3,z-.04,27,h-3,z,slate)
        p:box(5,7.3,z+1.2,27,h-3,z+1.24,slate)
    end
    p:case(0,h-3,back,32,h-.04,front,.95,ink)
    p:top(1,31,back,front,h,1,13,30,11,1.03,21)
    p:front(1,31,h-3,h,front+.04,1,24,30,2,1.12,21)
end

-- The original counter casts half a tile of shade onto two edges
-- of the carpet. Keep the unshaded half, including the thin binding.
local function carpetEdges(m,g,x,z,paint,repeatTile)
    local function clear(i,j,mid,w,d)
        if g:mid(i,j)~=mid then return end
        paint[g.key(i,j)]=false
        m:floor(i,j,w,d,0,repeatTile[1],repeatTile[2])
        if w<1 then m:floor(i+w,j,1-w,d,0) end
        if d<1 then m:floor(i,j+d,1,1-d,0) end
    end
    for i=x,x+6 do clear(i,z+4,0x2dc,1,.5) end
    for j=z,z+3 do clear(x+7,j,j==z and 0x2c9 or 0x2d1,.5,1) end
    clear(x+7,z+4,0x2d2,.5,.5)
end

-- Other interiors stamp the same display cases on orange tiles, or
-- reverse the till. Resolve the whole footprint at once, including
-- shelves' overhang and the pre-painted drop shadow behind the glass.
function M.fit(m,g,x,z,_,fill,paint)
    local match=Catalogue.anchor(g,x,z)
    if not match or match.owner~="market.lua" then return end
    local key=match.key
    if key=="store_bench_left" or key=="store_bench_right" then
        fill(x,z,1,3,0x2c0)
        bench(P.at(m,g,x,z),key=="store_bench_right")
    elseif key=="pay_phone" then
        fill(x,z-1,1,1,0x2ae)
        fill(x,z,1,1,0x2b6)
        fill(x,z+1,1,1,0x2c0)
        phone(P.at(m,g,x,z))
    elseif key=="demo_counter" then
        fill(x,z,7,2,0x2c0)
        fill(x,z,1,2,0x2c1)
        demoCounter(m,g,x,z)
    elseif key=="demo_station" then
        demoStation(P.at(m,g,x,z,x,z-1))
    elseif match.root=="service_island" then
        local level=Counter.height/16
        if key=="service_island" then
            fill(x,z-1,7,1,0x2cc)
            -- One clean repeat straddles the shadow and the painted front rail.
            -- Sample it across the tile boundary to keep the carpet dots square.
            local carpet={x+2,z+1.5,1,1}
            fill(x,z,7,4,carpet)
            if paint then carpetEdges(m,g,x,z,paint,carpet) end
            pad(P.at(m,g,x+3,z+3,nil,nil,level))
            directory(P.at(m,g,x+6,z+3,nil,nil,level))
        else
            -- Erase both strips of the baked cast shadow. The dark
            -- border at the store's west wall belongs to the floor.
            fill(x,z-1,match.w,match.h,0x2c0)
            if key=="sales_counter" then
                fill(x,z-1,1,match.h,0x2c1)
                for j=z,z+2 do
                    local id=g:mid(x+match.w,j)
                    if id==0x2bd or id==0x2c3 then fill(x+match.w,j,1,1,0x2c0) end
                end
            else
                for i=x,x+match.w-1 do
                    if g:mid(i,z+4)==0x2c5 then fill(i,z+4,1,1,0x2c0) end
                end
            end
            M.counterPad(m,g,x+math.floor((match.w-1)/2),z,level)
        end
        Counter.draw(P.at(m,g,x,z),match)
    elseif key=="service_pad" then
        if paint and match.h==2 then
            fill(x,z-1,1,1,0x2c0)
        else pad(P.at(m,g,x,z)) end
    elseif key=="store_directory" then directory(P.at(m,g,x,z))
    elseif key=="shop_till" then
        fill(x,z,1,1,0x296)
        fill(x,z+1,1,2,0x29e)
        till(P.at(m,g,x,z),true)
    elseif key=="shop_shelf" then
        for i=x,x+1 do g.panel[g.key(i,z)]=0x28e end
        fill(x,z+1,2,1,0x296)
        bikeShelf(P.at(m,g,x,z))
    elseif key=="shop_table" then
        -- The upper row paints the lid over the aisle.
        fill(x,z,2,2,0x29e)
        bikeTable(P.at(m,g,x,z+1,x,z))
    elseif key=="store_left" or key=="store_right" then
        fill(x,z-1,1,4,0x2c0)
        rack(P.at(m,g,x,z),key=="store_right")
    elseif key=="store_long_case" then
        fill(x,z-1,1,3,0x2c0)
        local p=P.at(m,g,x,z)
        -- The rear outline is painted on the aisle. Fold the last three
        -- rows of reflections over the front to stay on the two solid cells.
        local d=24/depth
        p:foot(8,16,12,23,.56)
        p:foldedBox(0,32-d,16,d,12/rise,0,-4,20,31,ink,1,clearance)
        -- Only the right foot is visible on the narrow end tile.
        -- Recess the left foot behind the front rail.
        for _,left in ipairs({2,11}) do
            local edge=left==2 and 32-1/depth or 32
            p:box(left,0,32-d,left+3,clearance,35-d,ink)
            p:box(left,0,edge-3,left+3,clearance,edge,ink)
        end
    elseif key=="store_case" then
        fill(x,z-1,3,2,0x2c0)
        display(P.at(m,g,x,z),48)
    elseif key=="store_shelves" then
        fill(x,z,1,1,0x2ad)
        fill(x+1,z,2,1,0x2ae)
        fill(x,z+1,3,1,0x2c0)
        shelves(P.at(m,g,x,z),6)
    elseif key=="store_till" then
        local p=P.at(m,g,x,z)
        -- The cutout includes five pixels behind the counter and a three-tile return.
        local length=match.art[4]-5
        local bend=length-16
        fill(x,z-1,1,1,0x2ae)
        fill(x,z,1,length/16,0x2c0)
        fill(x-2,z+length/16-2,1,2,0x2c1)
        fill(x-1,z+length/16-2,1,2,0x2c0)
        p:foot(8,bend/2,12,bend*.65,.58)
        p:foot(-8,length-8,30,12,.58)
        p:case(1,0,1,15,10,bend+8,3,0x83bd39)
        p:case(-31,0,bend,15,10,length,4,0x83bd39)
        p:case(0,9,0,16,12,bend+10,5,0xd5cde6,0xf6ffff)
        p:case(-32,9,bend,16,12,length,5,0xd5cde6,0xf6ffff)
        if not M.counterPad(m,g,x-1,z+bend/16,12/16) then
            p:top(-16,0,bend+2,length-2,12.05,-16,length-19,16,10)
        end
        p:front(-27,11,0,9,length+.05,-27,length-5,38,5)
        register(p,12,8,false)
    else return end
    return true
end
function M.populate(m,g,x,z)
    local match=Catalogue.anchor(g,x,z)
    if not match or match.owner~="market.lua" then return end
    local key=match.key
    if key=="mart_window" then
        local p=P.at(m,g,x,z)
        p:light(10,24,34,72,.218,.204,.167)
        local top=4.81+22/rise
        p:box(0,4.67,15.74,16,top,16.56,ink)
        p:front(0,16,4.81,top,16.63,0,8,16,22,1.13,6)
        p:box(.14,4.38,16.3,15.84,5.3,17.5,white)
    elseif key=="mart_poster" then
        F.poster(P.at(m,g,x,z),.7,14.9,7.68,25.95,.76,9,14.25,15.2,0xcd9452)
    elseif key=="mart_shelves" then
        shelves(P.at(m,g,x,z),14)
    elseif key=="mart_plant" then F.plant(P.at(m,g,x,z),8,7.7,.98)
    elseif key=="mart_till" then till(P.at(m,g,x,z))
    elseif key=="mart_order" or key=="mart_case" then
        local p=P.at(m,g,x,z)
        local u,v=g:motif(g.primary,glazing)
        display(u and P.at(m,g,x,z,u,v+1) or p,48)
        if key=="mart_order" then
            local back=glassFront-9/depth
            p:box(20,glassHeight,back,28,glassHeight+.25,glassFront,slate)
            p:top(20,28,back,glassFront,glassHeight+.26,20,-2,8,9)
        end
    elseif key=="mart_short_case" then display(P.at(m,g,x,z),32)
    elseif key=="mart_left" or key=="mart_right" then
        rack(P.at(m,g,x,z),key=="mart_right")
    elseif key=="mart_box" then
        local p=P.at(m,g,x,z)
        p:shape(carton,wrapper)
        p:foot(8,8.5,15,12,.56)
    end
end
return M
