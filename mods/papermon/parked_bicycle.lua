-- Cerulean's street and shop bikes. X runs from the front tyre to the rear
-- across the 20-pixel cutout. The long silver stroke crosses the path in Z.
local _,module=...
local G=module("geometry")
-- Keep one set of shapes and poses. Each sprite supplies its own
-- finishes, including the independent rim, saddle and handlebar colours.
local ink=0x414a6a
local function finishes(c)
    return {
        metal={body=c.steel,top=c.white,base=ink,front=c.silver,back=c.silver},
        rubber={body=ink,tread=c.slate,lip=c.rim,inside=c.inner},
        hub={body=c.steel,border=c.grey,endcap=c.silver},
        spoke={body=c.grey,top=c.steel},
        frame={body=c.frame,top=c.highlight,shade=c.stay},
        stay={body=c.stay,top=c.frame,base=ink},
        handle={body=ink,shine=c.handle},
        grip={body=ink,edge=c.slate},
        saddle={body=c.side,edge=ink,front=c.seat,back=ink},
        pedal={body=ink,top=c.silver},
        joint=c.slate,stand=ink
    }
end
local paints={
    blue=finishes{
        slate=0x5a5a73,grey=0x7b7b83,steel=0xacbdcd,silver=0xcddeee,white=0xf6f6ff,
        frame=0x62a4de,highlight=0x9cd5ff,stay=0x4a83c5,handle=0xcddeee,
        rim=0xe6dea4,inner=0xcdb46a,seat=0xe6dea4,side=0xcdb46a
    },
    red=finishes{
        slate=0x414a6a,grey=0x8b8b83,steel=0x8b8b83,silver=0xc5c5c5,white=0xffffff,
        frame=0xcd3129,highlight=0xff7b4a,stay=0xcd3129,handle=0x8b8b83,
        rim=0x94524a,inner=0xffffff,seat=0xf6c5c5,side=0xff7b4a
    },
    yellow=finishes{
        slate=0x414a6a,grey=0x8b8b83,steel=0x8b8b83,silver=0xc5c5c5,white=0xffffff,
        frame=0xd5c541,highlight=0xf6f620,stay=0xb4b400,handle=0x7b7bf6,
        rim=0x8b8b83,inner=0xffffff,seat=0xc5c5c5,side=0x8b8b83
    }
}
local radius=4.15
local seatTop,gripTop=11.3,13.7
local centre=8.33

-- Revolve one closed cross section about each axle. The inner return
-- is the rim itself, leaving a clear opening between the four spokes.
local function wheel()
    local s=G.new()
    local profile={{radius,-.47,"tread"},{radius,.47,"body"},{3.92,.71,"body"},
        {3.27,.71,"lip"},{2.64,.55,"inside"},{2.64,-.55,"lip"},{3.27,-.71,"body"},{3.92,-.71,"body"}}
    local rings={}
    for j,v in ipairs(profile) do
        local row={}
        for i=0,15 do
            local a=i*math.pi/8
            row[i+1]=s:vertex({v[1]*math.cos(a),v[1]*math.sin(a),v[2]})
        end
        rings[j]=row
    end
    for j,row in ipairs(rings) do
        local nextRow=rings[j%#rings+1]
        for i=1,16 do
            local k=i%16+1
            s:quad(row[i],row[k],nextRow[k],nextRow[i],profile[j][3])
        end
    end
    return s
end

-- Cache the fixed cuts and local placements. Both faces of the fork
-- and rear stays sit outside the tyre walls, meeting at the axle ends.
local pieces={}
local function add(shape,paint,x,y,z,roll,pitch)
    pieces[#pieces+1]={shape,paint,{x-4,y,centre+z,roll=roll,pitch=pitch}}
end
local function bar(x,y,X,Y,z,w,d,paint)
    local dx,dy=X-x,Y-y
    local angle=math.atan2(dy,dx)
    local beam=G.cutBox(math.sqrt(dx*dx+dy*dy),w,d,{})
    add(beam,paint,(x+X+w*math.sin(angle))/2,(y+Y-w*math.cos(angle))/2,z,angle)
end
local tyre=wheel()
local axle=G.lathe({{0,0,"endcap"},{.53,0,"border"},{.7,.16},{.7,3.54,"border"},{.53,3.7,"endcap"},{0,3.7}},8)
for _,x in ipairs({radius,20-radius}) do
    add(tyre,"rubber",x,radius,0)
    add(axle,"hub",x,radius,-1.85,0,math.pi/2)
    for i=0,3 do
        local a=(i+.5)*math.pi/2
        local dx,dy=math.cos(a),math.sin(a)
        bar(x+.6*dx,radius+.6*dy,x+2.7*dx,radius+2.7*dy,0,.24,.22,"spoke")
    end
end

-- A broad sloping tube with a bright upper edge and a dark underside.
local frame=G.extrude({{4.9,8.75,"shade"},{9.5,5.36,"shade"},{10.85,4.87,"shade"},
    {11.02,6.98,"top"},{5.6,10.22,"top"},{4.9,10.22}},1.76)
add(frame,"frame",0,0,0)
local fork=G.extrude({{3.62,4.14},{4.72,4.14},{5.51,8.55},{5.4,9.12},{4.03,9.12}},.63)
for _,side in ipairs({-1,1}) do
    add(fork,"metal",0,0,1.14*side)
    bar(10.47,6.62,15.85,radius,1.09*side,.91,.56,"stay")
    bar(10.11,radius,15.85,radius,1.1*side,.94,.62,"stay")
end
add(G.cutBox(1.46,1.72,2.95,{}),"metal",4.72,8.48,0)

-- The bar spans nine pixels. Set its elevation independently of that
-- span so the grips sit just over two pixels above the saddle.
local barY=gripTop-.8
add(G.cutBox(1.04,barY-10.2,1.08,{}),"metal",4.72,10.2,0)
local handle=G.extrude({{-.66,-.56},{.66,-.56},{.88,-.28},{.88,.27},
    {.56,.59,"shine"},{-.56,.59},{-.88,.27},{-.88,-.28}},6.02)
add(handle,"handle",4.72,barY,0)
local grip=G.panel(1.78,1.6,1.56,.31,.14,1)
for _,side in ipairs({-1,1}) do
    add(grip,"grip",4.72,gripTop-1.6,side*3.72)
end

bar(10.08,4.13,11.65,9.89,0,1.17,1.23,"metal")
add(G.panel(4.2,3.34,1.84,.85,.39,2),"saddle",
    11.77,seatTop-.92,1.67,0,-math.pi/2)
add(G.lathe({{0,0},{.82,0},{.82,3.4},{0,3.4}},8),"joint",10.14,4.15,-1.7,0,math.pi/2)
for _,side in ipairs({-1,1}) do
    local x,y=10.14-.91*side,4.15-1.03*side
    bar(10.14,4.15,x,y,1.83*side,.58,.36,"spoke")
    add(G.cutBox(1.75,.9,1.13,{}),"pedal",x,y-.45,2.47*side)
end
-- Extend the kickstand to the same ground plane as both tyres.
add(G.cutBox(.49,4.05,.5,{}),"stand",10.79,.23,-2.62,0,.45)
add(G.cutBox(.91,.48,.85,{}),"joint",10.79,0,-2.62)

-- Red shop basket. Follow the tapered shell over the lip and down into
-- the opening. The centre strip on each end catches the sprite's glint.
local function frontBasket()
    local s=G.new()
    local previous
    local function ring(y,w,d,c,group)
        local row={}
        local t=(w-c)*.32
        for i,v in ipairs({{c-w,-d},{-t,-d},{t,-d},{w-c,-d},{w,c-d},{w,d-c},
                {w-c,d},{t,d},{-t,d},{c-w,d},{-w,d-c},{-w,c-d}}) do
            row[i]=s:vertex({v[1],y,v[2]})
        end
        if previous then
            for i=1,12 do
                local j=i%12+1
                local finish=group
                if group=="silver" and i%2==0 then finish="shine" end
                s:quad(previous[i],row[i],row[j],previous[j],finish)
            end
        end
        previous=row
        return row
    end
    local base=ring(9.1,1.81,2.95,.43)
    ring(9.72,1.98,3.18,.5,"edge")
    ring(12.32,2.25,3.87,.56,"silver")
    ring(12.32,2.36,4,.6,"edge")
    ring(12.93,2.36,4,.6,"silver")
    ring(12.93,1.96,3.55,.37,"edge")
    ring(12.84,1.36,2.65,.24,"shine")
    local floor=ring(9.64,1.2,2.42,.21,"inside")
    local bottom=s:vertex({0,9.1,0})
    local inset=s:vertex({0,9.64,0})
    for i=1,12 do
        local j=i%12+1
        s:tri(bottom,base[i],base[j],"edge")
        s:tri(inset,floor[j],floor[i],"inside")
    end
    return s
end
local basket=frontBasket()
local basketPaint={silver=0xc5c5c5,shine=0xffffff,edge=ink,inside=0xc5c5c5}
local bracket=G.cutBox(.98,.72,1.36,{})

return function(p,colour)
    local paint=assert(paints[colour or "blue"],"unknown bicycle finish")
    for _,piece in ipairs(pieces) do p:shape(piece[1],paint[piece[2]],piece[3]) end
    if colour=="red" then
        p:shape(basket,basketPaint,{-2.64,0,centre})
        p:shape(bracket,paint.metal,{-.17,10.64,centre})
    end
    p:foot(6,centre,18.3,3.7,.5)
end
