-- Crystal workstations. Lift and setback are measured in projected source
-- pixels. Only the raised shell gets the display chart, even on its sides.
local _,module=...
local pixel=module("catalogue_geometry").pixel
local C={}

-- A turned CRT. The first two corners run right to left along the face,
-- then around the narrower hood. Each corner gives x, top row, foot row.
-- Project the same chart across the bezel and recessed glass so the ink
-- staircase stays continuous where the planes meet.
local function turned(g,deck,corners,chart,body)
    local roof,base={},{}
    for i,c in ipairs(corners) do
        local d=g.rows-deck-c[3]
        roof[i]=g:point(c[1],deck+c[3]-c[2],d)
        base[i]=g:point(c[1],deck,d)
    end
    g:cap(roof,chart)
    g:cap(base,body,true)
    for i=2,#roof do
        local j=i%#roof+1
        local art=corners[i][4] and chart or body
        g:triangle(base[i],base[j],roof[j],art)
        g:triangle(base[i],roof[j],roof[i],art)
    end
    local rim={roof[2],roof[1],base[1],base[2]}
    local left,right=corners[2],corners[1]
    local function pane(t,y)
        local x=left[1]+(right[1]-left[1])*t
        local row=left[3]+(right[3]-left[3])*t
        return g:point(x,deck+y,g.rows-deck-row+.45)
    end
    local h=left[3]-left[2]
    local glass={pane(.2,h-1.1),pane(.83,h-1.1),pane(.83,1.8),pane(.2,1.8)}
    g:join(glass,rim,chart)
    g:cap(glass,chart)
end

local function mouse(g,ink)
    local art={10,10,6,5}
    local function ring(y,cut)
        local function pt(x,d) return g:point(x,y,d) end
        return {pt(11,4),pt(15,4),pt(16,3),pt(16,2.1),pt(15,1+cut),pt(11,1+cut),pt(10,2.1),pt(10,3)}
    end
    local top,base=ring(9,.3),ring(7,0)
    g:cap(top,art)
    g:join(top,base,art)
    g:cap(base,ink,true)
    -- Meet the back of the mouse below its top edge, then follow the
    -- four visible runs of the lead.
    g:box(12,14,7,7.23,4,6,ink)
    for _,run in ipairs({{13,16,8},{12,14,9},{16,17,9},{17,18,10}}) do
        local x,X,row=unpack(run)
        g:box(x,X,7,7.23,15-row,16-row,ink,nil,{x,row,X-x,1})
    end
end

function C.rocket_pc_desk(g)
    local ink,grey,dark,light=pixel(0,0),pixel(4,4),pixel(1,16),pixel(1,1)
    -- Open knee space, three supports and the drawer under the CRT.
    for _,x in ipairs({0,18,29}) do
        g:box(x,x+3,0,5,0,3,dark,{x,18,3,5})
        g:box(x,x+3,0,5,12,16,dark)
    end
    g:box(3,18,3,5,0,2,dark,{3,18,15,2})
    g:box(21,29,1,5,0,15,dark,{21,18,8,4})
    g:box(0,32,5,6,0,16,ink)
    -- Restore the grey desktop and its one-pixel highlight from clean
    -- swatches. No source chart on this surface contains the peripherals.
    g:box(0,32,6,7,15,16,ink)
    for _,x in ipairs({0,31}) do g:box(x,x+1,6,7,0,15,ink) end
    g:box(1,31,6,7,14,15,light)
    g:box(1,2,6,7,0,14,dark,nil,light)
    g:box(2,31,6,7,0,14,dark,nil,grey)
    turned(g,7,{{25.55,6.7,14.46},{18,3.26,11.02},{20.25,1,7.6},{23.55,1,7.15},{30,4,9.75,true}},
        {18,1,12,14},dark)
    mouse(g,ink)
end

-- Raised keyboard or control panel. The painted bottom row folds down
-- onto the front edge, leaving only the key rows facing up.
local function keys(g,x,X,t,b,lift)
    local d=g.rows-lift-b
    g:box(x,X,lift,lift+1,d,d+b-t-1,pixel(x,b-1),{x,b-1,X-x,1},{x,t,X-x,b-t-1})
end

-- The display face ends just above the drive. The two end courses of
-- the hood follow the narrower black line on the back of the monitor.
local function display(g,x,X,t,b,foot,deck,back,step)
    local d=g.rows-foot-deck
    local metal=pixel(x+1,t)
    g:box(x,X,deck,deck+foot-b,d,d+t-back+3,metal,{x,b,X-x,foot-b})
    g:screen(x,X,t,b,d,d+1,{x,t,X-x,b-t},metal,{x,t-1,X-x,1})
    local y,Y=deck+foot-b,deck+foot-t
    local far=d+t-back+2
    g:profile({x,Y,X,Y,X,y,x,y},d+1,far,metal,{{x,back+1,X-x,t-back-2},metal,metal,metal},metal,
        {x,Y-3,X,Y-3,X,y,x,y})
    g:box(x+step,X-step,y,Y-3,far,far+1,metal,nil,{x+step,back,X-x-2*step,1})
end

function C.house_pc(g)
    local body=pixel(1,22)
    g:box(1,15,0,1,0,16,body,{1,23,14,1})
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,1,2,0,16,body,{x,22,2,1},{x,6,2,16})
    end
    g:box(2,14,1,2,0,16,body,nil,pixel(5,15))
    keys(g,2,14,16,22,2)
    display(g,2,14,4,11,15,2,0,1)
end
C.red_pc,C.gate_pc,C.radio_pc,C.ship_pc=C.house_pc,C.house_pc,C.house_pc,C.house_pc

function C.tower_pc(g)
    local body=pixel(2,25)
    g:box(0,16,0,7,0,24,body,{0,25,16,7})
    -- The return runs behind the screen and continues to the north.
    g:box(0,16,7,8,19,24,body,nil,{0,0,16,5})
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,7,8,0,19,body,{x,24,2,1},{x,5,2,19})
    end
    g:box(2,14,7,8,0,19,body,{2,24,12,1},pixel(1,18))
    keys(g,2,14,19,24,8)
    display(g,2,14,8,15,19,8,5,0)
end

function C.mobile_pc(g)
    local body=pixel(1,20)
    g:box(0,16,0,4,0,19,body,{0,20,16,4})
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,4,5,0,19,body,{x,19,2,1},{x,0,2,19})
    end
    g:box(2,14,4,5,0,19,body,{2,19,12,1},pixel(1,15))
    keys(g,2,14,15,19,5)
    display(g,2,14,4,11,15,5,0,0)
end

-- Two orientations of the same angled terminal. The pink office version
-- faces the keys to its right. The blue counter units face left.
function C.mobile_desk(g)
    local ink,light,red=pixel(0,7),pixel(2,8),pixel(15,0)
    local dark=pixel(0,15)
    g:box(0,19,0,7,0,15,dark,{0,17,19,7})
    g:box(19,28,1,7,0,15,dark,{19,17,9,6})
    g:box(28,32,0,7,0,15,dark,{28,17,4,7})
    g:box(0,16,7,8,0,1,dark,{0,16,16,1})
    g:box(0,1,7,8,1,13,ink)
    g:box(1,14,7,8,1,8,light)
    g:box(14,16,7,8,1,10,ink,nil,{14,6,2,9})
    g:box(16,32,7,8,0,8,dark,{16,16,16,1},light)
    g:box(1,14,7,8,8,9,ink)
    g:box(1,14,7,8,9,12,red)
    g:box(1,3,7,8,12,13,ink)
    g:box(3,14,7,8,12,13,red)
    g:box(16,32,7,8,8,10,ink,nil,{16,6,16,2})
    g:box(14,32,7,8,10,13,red)
    g:box(0,32,7,8,13,14,ink)
    g:box(0,32,7,8,14,15,light)
    g:box(0,32,7,8,15,16,red)
    turned(g,8,{{14,3.2,12.8},{4,7.6,15.95,true},{1,4,11.65},{7,1,6.6},{10,1,7.5}},
        {1,1,13,15},dark)
    keys(g,16,32,8,16,8)
end

function C.mobile_link(g)
    local body=pixel(0,16)
    g:box(0,16,0,7,0,16,body,{0,17,16,7})
    g:box(0,3,7,8,0,16,body,{0,16,3,1},{0,0,3,16})
    local cream=pixel(3,15)
    g:box(3,13,7,8,0,15,body,{3,16,10,1},cream)
    g:box(3,5,7,8,15,16,body,nil,pixel(2,0))
    g:box(5,9,7,8,15,16,body,nil,cream)
    g:box(9,13,7,8,15,16,body,nil,{9,0,4,1})
    g:box(13,15,7,8,2,16,body,nil,cream)
    g:box(13,15,7,8,0,2,body,nil,{13,14,2,2})
    g:box(15,16,7,8,0,16,body,nil,{15,0,1,16})
    turned(g,8,{{10.8,6.7,15.95},{3,3,12.65},{5.4,0,7.3},{8.5,0,7.2},{15,4,11.05,true}},
        {3,0,12,16},pixel(4,8))
end

function C.mobile_terminal(g)
    local body=pixel(1,28)
    g:box(0,16,0,7,0,16,body,{0,25,16,7})
    keys(g,0,16,16,25,7)
    g:screen(0,16,6,16,9,15,{0,6,16,10},pixel(2,4),{0,0,16,6})
end

-- A terminal with two stepped rear corners. Adjacent columns remain
-- straight so their charts never include the floor above the case.
local function hood(g,y,Y,d,D,body)
    g:box(0,16,y,Y,d,D-2,body,nil,{0,2,16,D-d-2})
    g:box(1,15,y,Y,D-2,D-1,body,nil,{1,1,14,1})
    g:box(2,14,y,Y,D-1,D,body,nil,{2,0,12,1})
end

function C.tower_terminal(g)
    local body=pixel(1,20)
    g:box(0,16,0,4,0,14,body,{0,28,16,4})
    keys(g,0,16,22,28,4)
    g:screen(0,16,8,22,6,8,{0,8,16,14},body,{0,6,16,2})
    hood(g,4,18,8,14,body)
end

function C.radio_terminal(g)
    local body=pixel(1,18)
    g:box(1,15,0,1,0,8,body,{1,23,14,1})
    g:box(0,16,1,8,0,8,body,{0,16,16,7})
    keys(g,0,16,12,16,8)
    g:box(0,16,8,16,4,5,body,{0,4,16,8},{0,3,16,1})
    hood(g,8,16,5,8,body)
end
C.radio_terminal_high=C.radio_terminal

-- Two mobile booths share a console. The left-hand screen and keypad
-- stop at row 52, twelve pixels before the feet of the side banks.
function C.mobile_battle(g)
    local metal,blue=pixel(4,2),pixel(20,46)
    for _,x in ipairs({0,48}) do
        g:box(x,x+16,0,24,0,24,metal,{x,40,16,24},{x,16,16,24})
        g:box(x,x+16,0,24,24,29,metal)
        g:box(x,x+16,24,34,24,29,metal,{x,6,16,10},{x,1,16,5})
        g:box(x+1,x+15,0,34,29,30,metal,nil,{x+1,0,14,1})
    end
    -- The top band sits behind both faces. Keep the second display's
    -- battle or trade symbol local to its own panel.
    g:box(16,48,0,20,24,37,metal)
    g:box(16,48,20,27,24,37,metal,{16,13,32,7},{16,0,32,13})
    g:screen(16,32,26,40,18,20,{16,26,16,14},metal,{16,24,16,2})
    g:screen(32,48,26,40,18,20,{32,26,16,14},metal,{32,24,16,2})
    g:box(16,48,6,20,20,24,metal,nil,{16,20,32,4})
    g:box(16,32,0,6,12,24,blue,{16,46,16,6})
    g:box(32,48,0,6,0,24,metal,{32,58,16,6})
    keys(g,16,40,40,46,6)
    g:box(32,40,6,12,0,6,metal,{32,52,8,6},{32,46,8,6})
    g:box(40,48,6,16,0,8,metal,{40,48,8,10},{40,40,8,8})
end
C.mobile_trade=C.mobile_battle

function C.copycat_tv(g)
    local oak,blue=pixel(1,20),pixel(3,10)
    g:box(0,16,0,8,0,.4,oak,{0,16,16,8})
    g:box(1,15,0,8,.4,10,oak)
    g:box(1,15,8,9,0,1,blue,{1,15,14,1},{1,14,14,1})
    g:screen(0,16,6,15,1,7,{0,6,16,9},blue,{0,0,16,6})
end

function C.mobile_pad(g)
    local body=pixel(1,9)
    g:box(1,9,0,2,0,7,body,{1,14,8,2})
    g:box(0,9,2,3,0,7,body,{0,13,9,1})
    keys(g,0,9,9,13,3)
    g:screen(0,9,2,9,4,5,{0,2,9,7},body,{0,1,9,1})
    g:box(1,8,3,10,5,6,body,nil,{1,0,7,1})
end

-- Four identical stations share one rack. Recess the central strip of
-- circuitry by two rows, with the original blue bevels around it.
function C.mobile_bank(g)
    local blue,ink=pixel(4,4),pixel(0,0)
    for _,band in ipairs({{0,23},{41,64}}) do
        local x,X=unpack(band)
        g:box(x,X,0,14,18,114,blue,nil,{x,0,X-x,96})
    end
    g:box(23,41,0,12,32,99,ink,nil,{23,17,18,67})
    g:box(23,41,0,12,99,114,blue)
    g:box(23,41,12,14,99,114,blue,{23,15,18,2},{23,0,18,15})
    g:box(23,41,0,14,18,32,blue,nil,{23,82,18,14})

    g:box(0,64,0,5,0,18,ink,{0,123,64,5})
    for x=0,48,16 do
        g:box(x,x+16,5,6,13,18,ink)
        for _,u in ipairs({x,x+15}) do
            g:box(u,u+1,5,6,0,13,ink,nil,{u,109,1,13})
        end
        g:box(x+1,x+15,5,6,0,13,ink,nil,pixel(x+1,121))
        g:screen(x,x+16,100,108,14,18,{x,100,16,8},blue,{x,96,16,4})
        for row=110,119,3 do keys(g,x+2,x+6,row,row+2,6) end
        keys(g,x+7,x+14,109,121,6)
    end
end

-- Both banks slope down towards the aisle. Follow each column's two
-- clipped ends and keep every top chart inside that column's outline.
local function sideBank(g,east)
    for i=0,15 do
        local x=east and 15-i or i
        local t=math.max(7-i,0)
        local b=i<7 and 109+i or 112+i
        local lift=math.min(14,6+i)
        local d,D=127-b,127-t
        g:box(x,x+1,0,lift,d,D-lift,pixel(x,22),{x,b-lift,1,lift},{x,t,1,b-lift-t})
    end
end
function C.mobile_west(g) sideBank(g,false) end
function C.mobile_east(g) sideBank(g,true) end

return C
