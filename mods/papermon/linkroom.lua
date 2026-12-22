-- Link-room furniture. The art reaches into the walking lanes on both
-- sides of each terminal. Keep collision and interaction cells native.
local _,module=...
local P,Mesh=module("parts"),module("mesh")
local G=module("geometry")
local L={}
local ink,steel,silver,white=0x414a6a,0x7b7b94,0xcdd5d5,0xf6ffff
local rise,depth=Mesh.indoorRise,Mesh.indoorDepth

function L.prepare(m,g,obj,fill)
    local x,z=obj.x,obj.z
    if obj.key=="trade_chair" then
        fill(x,z,1,2,0x288)
        -- The two ends of the court ring share their tiles with the
        -- handles and chair shadows. Retain just the painted corners.
        local u=obj.back=="left" and 0 or 9
        local p=P.at(m,g,x,z)
        if g:mid(x,z-1)==obj.mid-8 then
            fill(x,z-1,1,1,0x288)
            p:top(u,u+7,-16,-12,.03,u,-16,7,4,1,21)
        end
        p:top(u,u+7,28,32,.03,u,28,7,4,1,21)
    elseif obj.key=="trade_machine" then
        fill(x,z,2,3,0x288)
        P.at(m,g,x,z):box(15,0,0,17,.03,48,0x628b94)
    else
        fill(x,z,obj.w,obj.h,0x344)
        for i=x,x+obj.w-1 do
            if g:mid(i,z+obj.h)==0x346 then fill(i,z+obj.h,1,1,0x344) end
        end
    end
end

-- Sweep from the seat towards the seam. Each section gives x, base
-- and top heights, near and far depths, and the finish from the last
-- section. A point h rows up and d behind the side panel takes row
-- 40-h-d in the 19 x 37 half of the cutout (including the table).
local function tradeShell(sections)
    local shell=G.new()
    local function point(x,h,d)
        return shell:vertex({x,h/rise,-d/depth},(x+3)/19,(37-h-d)/37)
    end
    local prev
    for i,section in ipairs(sections) do
        local x,base,top,near,far,finish,foot=unpack(section)
        local a,b=point(x,foot or base,near),point(x,top,near)
        local c,d=point(x,top,far),point(x,base,far)
        local lip,trim
        if prev then
            local A,B,C,D=unpack(prev)
            if finish=="socket" then
                -- The raised latch owns these five rows. Leave plain
                -- metal behind its clipped corners, not a second latch.
                local left=sections[i-1][1]
                local bl,br=point(left,10,near),point(x,10,near)
                local tl,tr=point(left,15,near),point(x,15,near)
                shell:quad(A,a,br,bl,"panel")
                shell:quad(bl,br,tr,tl,"bezel")
                shell:quad(tl,tr,b,B,"panel")
                shell:quad(B,b,c,C,"ledge")
            elseif finish=="keys" then
                -- Clamp the key pad at its join with the sloping return.
                -- The next column in the sprite contains a dark outline.
                local v=shell.vertices
                shell:face(v[B],v[b],v[c],v[C],"keys")
                shell:quad(A,a,b,B,"panel")
            elseif finish=="return" then
                -- Wrap the ink around the slanted table ends without
                -- sampling the staircase of floor pixels behind them.
                local last=sections[i-1]
                local lastLip=prev[5] or point(last[1],last[3],last[5]-1)
                lip=point(x,top,far-1)
                shell:quad(B,b,lip,lastLip,"bezel")
                shell:quad(lastLip,lip,c,C,"edge")
                -- Keep a single row of ink above the silver apron.
                local lastTrim=prev[6] or point(last[1],last[3]-1,last[4])
                trim=point(x,top-1,near)
                shell:quad(A,a,trim,lastTrim,"bezel")
                shell:quad(lastTrim,trim,b,B,"edge")
            else
                shell:quad(A,a,b,B,"panel")
                shell:quad(B,b,c,C,finish)
            end
            shell:quad(C,c,d,D,"back")
            shell:quad(D,d,a,A,"edge")
        else
            shell:quad(a,b,c,d,"edge")
        end
        prev={a,b,c,d,lip,trim}
    end
    shell:quad(prev[4],prev[3],prev[2],prev[1],"edge")
    return shell
end

-- The screen rises five rows across three columns. Its bezel shares
-- the lower coloured ledge and the higher lid, not a second flat cap.
local cabinet=tradeShell({
    {0,6,12,0,14},{3,3,12,0,14,"ledge"},{4,3,12,0,14,"ledge"},
    {7,3,17,0,15,"bezel"},{9,3,17,0,15,"ledge"},{14,3,17,0,15,"socket"},{16,3,17,0,15,"ledge"}
})
local plinth=tradeShell({{3,1,3,0,14},{16,1,3,0,14,"edge"}})
local screen=G.panel(9/depth,math.sqrt(3^2+(5/rise)^2),.8,1.1,.36,1)
local cheek=G.panel(12/depth,4.5/rise,.6,1.2,.25,1)
-- A cantilevered side table wraps behind each lid. The low end with
-- the two keys projects three pixels beside the seat. Keep it over
-- the ledge; only the high shelf can overhang the lane behind it.
-- Drop the near foot of the bend into the ledge, not the rear edge:
-- otherwise the ring on the floor shows through above the screen.
local sideTable=tradeShell({
    {-3,12,15,11,15},{-2,12,15,11,16,"edge"},{2,12,15,11,16,"keys"},
    {4,15,16,13,16,"return",11},{6,15,17,14.6,19,"return"},
    {7,15,17,15,19,"ledge"},{15,15,17,15,19,"ledge"}
})
local socket=G.panel(5,5/rise,.9,.75,0,1)
local function trade(p)
    local front=19.65
    p:box(3,0,front-14/depth,29,1/rise,front,ink)
    for _,sign in ipairs({1,-1}) do
        local origin=sign==1 and 0 or 32
        local pose={origin,0,front,scale={sign,1,1}}
        local function art(light)
            return G.art(origin-3*sign,3,19*sign,37,21,light)
        end
        local paint={edge=ink,back=steel,panel=art(1.12),ledge=art(1.04),bezel=silver,
            keys=G.art(origin-2*sign,14,4*sign,-5,21,1.04)}
        p:shape(cabinet,paint,pose)
        p:shape(plinth,paint,pose)
        p:shape(sideTable,paint,pose)
        local yaw=-sign*math.pi/2
        p:shape(cheek,{body=ink,edge=steel,front=silver},{origin,6.75/rise,front-7/depth,yaw=yaw})
        -- Use the two glass swatches, not the sprite's foreshortened
        -- staircase: the tilt itself supplies that diagonal in the field.
        local glass=sign==1 and 4 or 27
        p:shape(screen,{body=steel,edge=G.art(glass,16,1,1),front=G.art(glass,17,1,1,21,1.16)},
            {origin+sign*4,12/rise,front-6.5/depth,yaw=yaw,pitch=-math.atan(3*rise/5)})
        local x=origin+sign*10.5
        p:box(x-1.5,15/rise,front-20/depth,x+1.5,17/rise,front-19/depth,ink)
        local u=sign==1 and 9 or 18
        p:shape(socket,{body=steel,front=G.art(u,25,5,5,21,1.12)},{u+2.5,10/rise,front+.2})
        p:foot(origin+8*sign,9,12,15,.6)
    end
    p:support(2,1,17/rise)
end

-- The top hatch occupies eleven printed rows. The front casting rolls
-- down to a shadow gap above the separate slide-out tray.
local head=G.panel(13.6,11.8,13.4,2,.75,2)
local hatch=G.panel(9.2,13.3,1.3,1.35,.4,2)
local runner=G.panel(3.1,12,2,1.2,.35,2)
local latch=G.extrude({{-2.6,0},{2.6,0},{3.5,1},{3.5,8},{2.4,10.4},
    {1.4,11.2},{-1.4,11.2},{-2.4,10.4},{-3.5,8},{-3.5,1}},2)
local tray=G.panel(13.8,6.8,14,1.4,.65,2)
local function recorder(p,obj)
    local left=obj.mid<0x336
    local function x(u) return left and u or 16-u end
    local function pixel(u,v) return G.art(x(u+.5)-.5,v,1,1,21,1.08) end
    local bright,shade=pixel(3,8),pixel(1,10)
    local y=16/rise
    -- The dark chassis joins the two shells through the recessed waist.
    for _,u in ipairs({2,11}) do
        p:case(u,0,1.8,u+3,2.4,14.6,.6,ink,steel)
    end
    p:shape(tray,{body=steel,edge=ink,front=silver,back=ink},{8,1.4,8})
    p:box(2,7,2,14,14,13,ink)
    p:box(2.6,8.2,3,13.4,12.4,13.4,steel)
    p:front(2,14,2.25,7.9,15.04,2,26,12,4,1.1,21)
    p:shape(head,{body=steel,edge=ink,front=silver,back=steel},{8,y-12.4,7.3})
    -- The white hatch folds away from the viewer. Keep the handle
    -- printed on the lid, with the colour rail on the aisle side.
    local u=left and 5 or 4
    p:shape(hatch,{body=steel,edge=ink,front=G.art(u,6,7,10,21,1.07)},
        {x(8.5),y-.5,14,pitch=-math.pi/2})
    p:shape(runner,{body=ink,edge=ink,front=bright},{x(2.35),y-.65,13.6,pitch=-math.pi/2})
    p:case(x(1.35)-1.2,y-11.2,3,x(1.35)+1.2,y-.8,12,.9,ink)
    local handle=x(15)
    p:case(handle-.95,10,5,handle+.95,y-1,12,.6,ink,white)
    p:shape(runner,{body=ink,edge=ink,front=shade},{x(1.75),y-12.7,13.1})
    p:box(x(1.75)-.7,y-3.3,14.12,x(1.75)+.7,y-.65,14.28,ink)
    p:front(x(1.75)-.7,x(1.75)+.7,y-3.3,y-.65,14.3,x(3.5)-.5,8,1,1,1.08,21)
    -- The arched control straddles the waist. Its face sits proud of
    -- the tray, with a continuous rim around the original cross marking.
    p:shape(latch,{body=ink,front=G.art(left and 6 or 3,19,7,8,21,1.12)},
        {x(9.5),7.8,15.2,pitch=-.16})
    p:foot(8,8,11,11,.57)
    p:support(1,1,y)
end

local deskHeight=10/rise
-- One casting with a through opening. Each continuous course wraps
-- the four corners without the end caps of four overlapping rails.
local deskBase=G.cutBox(64,46,deskHeight,{{10,12,44,22}})
local counter=G.cutBox(63,45,6,{{9,11,45,23}})
local function desk(p)
    local y=deskHeight
    p:shape(deskBase,{body=steel,reveal=steel,front=ink},{32,y/2,47,pitch=-math.pi/2})
    p:shape(counter,{body=silver,front=white,reveal=steel},{32,y-2.5,46.5,pitch=-math.pi/2})
    p:box(.5,0,47,63.5,1.15,47.12,ink)
    p:box(.5,4.5,47,63.5,y-1,47.12,silver)
    p:box(10,4,13,54,y-1,13.1,silver)
    p:top(4,60,1.5,13.3,y+.56,4,3,56,9,1.03,21)
    for _,z in ipairs({7,41}) do p:foot(32,z,46,11,.47) end
    p:case(15,y,34,49,y+1,47,.8,ink)
    p:top(15,49,34,47,y+1.06,15,30,34,10,1.04,21)
    p:front(15,49,y-2,y+1,47.22,15,39,34,2,1.08,21)
    p:support(4,1,y)
    P.at(p.m,p.g,p.x,p.z+2):support(4,1,y)
    for _,x in ipairs({0,3}) do P.at(p.m,p.g,p.x+x,p.z+1):support(1,1,y) end
end

local function terminal(p)
    p:case(1,0,3,14,2,13,1,ink,steel)
    p:case(2,1,4,13,4,12,1,steel,0xb4acd5)
    p:case(1,3,3,14,13,9,1,ink,0xdedeff)
    p:front(1,14,3,13,9.08,1,-5,13,10,1.08,21)
    p:top(2,13,3,9,13.05,2,-7,11,4,1.04,21)
end

function L.draw(m,g,obj)
    local x,z=obj.x,obj.z
    if obj.key=="record_desk" then
        desk(P.at(m,g,x,z))
        terminal(P.at(m,g,x+3,z+2,nil,nil,deskHeight/16))
    elseif obj.key=="trade_machine" then trade(P.at(m,g,x,z+1,x,z))
    else recorder(P.at(m,g,x,z+1,x,z),obj) end
end
return L
