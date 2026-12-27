local _,module=...
local G=module("catalogue_geometry")
local pixel=G.pixel
local R={}

-- The two worktops share a pedestal and the same two horizontal rails.
-- Use local swatches throughout. The facility has two distinct palettes.
local function stand(g,computer)
    local ink,wood,dark=pixel(0,16),pixel(1,20),pixel(1,16)
    for _,x in ipairs({0,18,29}) do
        g:box(x,x+3,0,5,0,2.1,dark,{x,18,3,5})
        g:box(x,x+3,0,5,13,15.2,dark)
        g:box(x,x+3,2,5,2.1,13,wood)
    end
    g:box(3,18,3,5,.16,1.35,dark,{3,18,15,2})
    g:box(3,18,2,3,0,1.35,ink)
    g:box(3,18,1,2,0,1.35,dark)
    g:box(3,18,3,5,13.7,15.2,wood)
    for _,x in ipairs({18,29}) do g:box(x,x+3,0,2,2.1,13,dark) end
    g:box(21,29,0,5,1,15.2,wood)
    g:box(21,29,0,1,0,1,ink)
    g:box(21,29,1,2,.17,1,wood,{21,21,8,1})
    g:box(21,29,2,3,0,1,ink)
    g:box(21,29,3,5,.17,1,wood,{21,18,8,2})
    g:box(23,27,4,4.99,-.21,.17,dark,{23,18,4,1})
    g:box(0,32,5,6,0,15.2,ink)
    g:box(0,32,6,6.73,0,15.2,dark,{0,16,32,1})

    -- Leave no duplicate screen or paper on the exposed top, even
    -- when looking behind the CRT from the far corner.
    local light=pixel(2,1)
    g:box(0,32,6.73,7,0,1,dark,{0,16,32,1},computer and ink or {0,15,32,1})
    for _,x in ipairs({0,31}) do g:box(x,x+1,6.73,7,1,14,ink) end
    g:box(1,2,6.73,7,1,14,light)
    g:box(2,30,6.73,7,1,14,wood)
    g:box(30,31,6.73,7,1,14,dark)
    if computer then
        for _,x in ipairs({0,31}) do g:box(x,x+1,6.73,7,14,15,ink) end
        g:box(1,2,6.73,7,14,15,wood)
        g:box(2,31,6.73,7,14,15,light)
    else
        g:box(0,32,6.73,7,14,15,wood,nil,{0,1,32,1})
    end
    g:box(1,31,6.73,7,15,16,ink)
    return ink,wood,dark
end

function R.desk(p)
    local g=G.new(p,23)
    local _,_,dark=stand(g)
    -- Separate paper surfaces only a fraction of a pixel above the top.
    g:box(8,17,7,7.1,0,7.9,dark,nil,{8,8,9,8})
    local function page(y)
        return {g:point(19.51,y,7.87),g:point(23.05,y,4.7),g:point(23.05,y,3.15),
            g:point(19.51,y,.16),g:point(17,y,2.78),g:point(17,y,5.05)}
    end
    local sheet,bottom=page(7.08),page(7)
    g:cap(sheet,{17,8,6,8})
    g:join(sheet,bottom,dark)
    g:cap(bottom,dark,true)
end

-- This screen points to the left towards the keyboard. Its lower edge
-- runs three rows lower at the right corner. The hood extends diagonally
-- back to the right, and the glass is set into the near face.
local function monitor(g,ink,wood,dark)
    local art={19,0,12,8}
    local function course(y)
        return {g:point(22.84,y or 13.81,9.27),g:point(26.77,y or 13.65,8.05),
            g:point(31,y or 12.64,6.8),g:point(27.92,y or 13.84,3.8),
            g:point(27,y or 14,1.34),g:point(19,y or 14,4.94)}
    end
    local roof,waist,base=course(),course(8),course(6.96)
    g:fan(roof,g:point(25,14.05,5.51),art)
    g:join(waist,base,ink)
    g:fan(base,g:point(25,6.96,5.51),dark,true)
    g:box(28,30,7,7.12,3.85,5.51,dark)
    local paint={wood,wood,{28,6,3,1},dark,false,wood}
    for i,colour in ipairs(paint) do
        if colour then
            local j=i%#roof+1
            g:triangle(waist[i],waist[j],roof[j],colour)
            g:triangle(waist[i],roof[j],roof[i],colour)
        end
    end
    local function frame(x,X,y,Y,d)
        local function pt(u,v) return g:point(u,v,4.94-.45*(u-19)+d) end
        return {pt(x,Y),pt(X,Y),pt(X,y),pt(x,y)}
    end
    local rim={roof[6],roof[5],waist[5],waist[6]}
    local bevel=frame(21,26,10,13.91,.09)
    local screen=frame(21.3,25.7,10.3,13.61,.39)
    local glass=frame(21.88,25.12,10.94,12.97,.23)
    g:join(bevel,rim,{art,wood,{19,10,8,2},{19,6,2,3}})
    g:join(screen,bevel,ink)
    g:join(glass,screen,ink)
    g:cap(glass,{22,7,4,3})
end

function R.computer(p)
    local g=G.new(p,23)
    local ink,wood,dark=stand(g,true)
    monitor(g,ink,wood,dark)
    -- Low papers behind the keyboard. The short cable rests on the top.
    g:box(3,9,7,7.05,7,12.95,dark,nil,{3,3,6,6})
    local function page(y)
        return {g:point(9,y,10.48),g:point(11.45,y,12.99),g:point(12.56,y,12.99),
            g:point(16.55,y,9.22),g:point(14.55,y,7.14),g:point(9,y,7.14)}
    end
    local a,b=page(7.05),page(7)
    g:cap(a,{9,3,8,7})
    g:join(a,b,dark)
    g:cap(b,dark,true)
    g:box(16,17,7,7.07,2,8,dark)
    g:box(16,18.18,7.07,7.42,6.03,6.95,ink)
    g:box(18,19.65,7,7.42,6.95,7.86,ink)
    g:box(18.86,19.65,7,7.42,6.6,6.95,ink)
    g:box(4,16,7,7.73,2,7.27,ink)
    g:box(5,15,7.73,7.89,5,6,wood,nil,{5,9,10,1})
    for _,r in ipairs({10,11,12}) do
        g:box(5,15,7.73,8,14-r,14.93-r,dark,nil,{5,r,10,1})
    end
end

-- The same wooden cap sits on the bookcase and on the metal cabinet.
local function lid(g,body)
    local ink,wood=pixel(0,8),pixel(3,3)
    g:box(0,16,23,24,0,7,body,{0,8,16,1},{0,1,16,7},ink)
    g:box(1,15,23,24,7,8,wood,nil,ink,ink,ink)
end

function R.books(p)
    local g=G.new(p,32)
    local ink,wood,dark=pixel(0,8),pixel(3,3),pixel(1,8)
    lid(g,dark)
    g:box(1,15,0,1,0,7.68,ink)
    g:box(0,16,1,2,0,7.68,dark,{0,30,16,1})
    g:box(0,16,2,3,0,7.68,ink)
    g:box(7,9,3,7,0,7.68,ink)
    for _,x in ipairs({0,9}) do
        g:box(x,x+7,3,7,.21,7.68,wood,{x,25,7,4},ink)
    end
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,7,23,0,7.68,dark,{x,9,2,16})
    end
    g:box(2,14,7,23,6.51,7.68,wood,ink)
    for _,r in ipairs({10,18}) do
        local y=27-r
        g:box(2,14,y-2,y,0,6.51,dark,{2,r+5,12,2},ink)
        for i,pair in ipairs({{3,5},{6,7},{8,10},{11,13}}) do
            local x,X=unpack(pair)
            local d=.5+i*.12
            g:box(x,X,y,y+5-d,d,5.75,dark,{x,r,X-x,5-d},ink)
        end
    end
end

-- A pair of highlighted circular fittings occupies each horizontal opening.
-- Keep the dark recessed centre visible through the ring.
local function dial(g,x,row,ink,metal)
    local function ring(r,d)
        local out={}
        for i=0,7 do
            local a=(i-.5)*math.pi/4
            out[#out+1]=g:point(x+math.sin(a)*r,32-row-2.23+math.cos(a)*r,d)
        end
        return out
    end
    local stripe={x-2,row,4,4}
    local rear,rim=ring(2.12,1),ring(2.12,.28)
    local inside,hub=ring(1.11,.28),ring(1.11,.62)
    g:cap(hub,ink)
    g:join(hub,inside,ink)
    g:join(inside,rim,stripe)
    g:join(rim,rear,ink)
    g:cap(rear,metal,true)
end

function R.cabinet(p)
    local g=G.new(p,32)
    local ink,metal=pixel(0,8),pixel(1,8)
    lid(g,metal)
    g:box(0,16,0,1,0,7.65,ink)
    g:box(0,16,1,4,0,7.65,metal,{0,28,16,3})
    g:box(0,16,4,5,0,7.65,ink,{0,27,16,1})
    g:box(0,16,5,8,0,7.65,metal,{0,24,16,3})
    g:box(4,12,4.27,5.31,-.27,0,metal,{4,27,8,1},ink)
    for _,x in ipairs({0,14}) do
        g:box(x,x+2,8,23,0,7.65,metal,{x,9,2,15})
    end
    g:box(2,14,8,23,1,7.65,metal,ink)
    for _,r in ipairs({10,18}) do
        local y=27-r
        local h=r==10 and 2 or 1
        g:box(2,14,y-h,y,0,1,metal,{2,r+5,12,h},ink)
        g:box(7,9,y+1,y+2,.28,1,metal,nil,ink)
        for _,x in ipairs({5,11}) do dial(g,x,r,ink,metal) end
    end
end

-- The dark outline on the soil surrounds two exposed roots. The upper
-- frame is a ring of four pieces. Its rear corners are cut back a pixel.
local function planter(g,ink,wood,dark)
    g:box(3,13,0,1,0,5.75,ink)
    g:box(3,13,1,2,0,5.75,dark,{3,29,10,1})
    g:box(2,14,2,5,0,5.82,dark,{2,26,12,3},nil,{3,26,3,3},{2,26,12,3})
    g:box(3,13,5,6,5,6,wood,nil,ink)
    for _,x in ipairs({2,12}) do
        g:box(x,x+2,5,6,1,5,wood,nil,{x,20,2,4})
    end
    g:box(4,12,5,6,4,5,wood,nil,{4,20,8,1})
    g:box(2,14,5,6,0,1,wood,{2,25,12,1},{2,24,12,1})
    g:box(4,12,5,5.61,1,4,ink)
    g:box(5,6,5.61,5.89,1,2,dark)
    g:box(6,10,5.61,6.12,2,3,dark,nil,{6,22,4,1})
    g:box(7,9,5.61,5.98,1,2,dark)
    g:box(6,10,5.61,12,3,4,dark,{6,16,4,6.39},ink,ink)
    g:box(6,10,12,17,3,4,dark)
end

-- Build lobes around a solid crown. Each ridge follows the cutout on
-- the near surface, then turns away along the camera axis. The other
-- side uses a different sequence of green facets for each clump.
local function foliage(g)
    local leaf,shade,glint=pixel(3,3),pixel(3,4),pixel(3,2)
    local greens={leaf,shade,leaf,leaf,shade,glint,leaf,shade}
    local function tuft(chart,outline,shift,radius)
        local cx,cy=0,0
        local ring={}
        local function pt(x,y,d)
            local z=7.7-.56*y+shift+d
            return g:point(x,31-y-z,z)
        end
        for i=1,#outline,2 do
            local x,y=outline[i],outline[i+1]
            ring[#ring+1]=pt(x,y,0)
            cx,cy=cx+x,cy+y
        end
        cx,cy=cx/#ring,cy/#ring
        local high,low=pt(cx,cy,-radius),pt(cx,cy,radius)
        for i,a in ipairs(ring) do
            local b=ring[i%#ring+1]
            g:triangle(high,a,b,chart)
            g:triangle(low,b,a,greens[(i+math.floor(cx+cy))%#greens+1])
        end
    end
    local mid={2,3,12,12}
    tuft(mid,{3,4,7,3,12,3,14,5,14,12,12,14.95,6,14.95,2,12,2,6},.42,4.76)

    -- Separate clusters along the top leave the two-row notch.
    tuft({1,0,3,3},{1.15,.18,3.81,.12,4,2.83,1.08,2.97},.54,1.69)
    tuft({2,1,5,6},{2,1,6.9,1,7,4.4,4.57,6,2,4.6},-.33,2.41)
    tuft({6,0,1,3},{6,.05,8.2,.18,6.83,1.82,6.07,3.4},.06,1.1)
    tuft({8,1,6,6},{8,1.05,13,1,14.9,3.06,14,6,8.13,5.41},.24,2.68)
    tuft({9,0,1,4},{9.1,.08,9.84,.08,10.38,1.14,8.88,2.8},.05,.96)
    tuft({11,0,3,5},{11,.31,13.66,.08,14.1,2,12,4.31,11,2},-.44,1.21)
    -- Mounds facing both along and away from the original sight line.
    -- They give the crown a rounded volume with several distinct peaks.
    for _,d in ipairs({-2.37,2.61}) do
        tuft(mid,{3.01,4.71,6.1,3.15,9.3,4.25,8.92,8,5.04,9.31,3.47,7.86},d,1.85)
        tuft(mid,{8,3.51,11.61,3,13.37,5.06,13.9,7.8,11,10.38,8.58,8.08},d+.13,1.68)
        tuft(mid,{2.32,7.92,5.5,6.25,9.11,9.11,7.5,14.01,3,12.64},d-.17,1.88)
        tuft(mid,{6,11.06,9.45,7.65,13.84,8.28,13.14,12.95,9.01,13.72},d,1.58)
    end
    local left,right={1,6,7,9},{8,1,7,14}
    tuft({9,1,6,8},{11.5,2.1,14.7,.95,15,4.4,14.92,7.97,11.19,7,10.43,4},.12,2.08)
    tuft({10,2,6,2},{11.5,3.8,14.36,2,16,2,16,4.16},-.39,1.93)
    tuft({1,4,5,1},{1,4.69,2.32,3.74,5,4.06,5,5.08,2.32,5},-.33,1.38)
    tuft(left,{1.14,6,4.59,6,6.69,7.9,5.1,11,1,11},-.03,2.12)
    tuft({0,8,7,1},{0,8.47,2,7.86,3.6,8.14,2,9.17,0,9},-.45,1.33)
    tuft({12,6,4,1},{12,6.08,15.87,6.03,16,6.89,12,6.93},-.03,1.14)
    tuft({9,8,7,3},{9,9.2,12,8,16,8.06,15.9,10.95,12,11,9,10.8},-.71,2.16)
    tuft({0,11,5,1},{0,11.55,1.75,10.56,4.1,11.84,1,12.12},.22,1.46)
    tuft(left,{1,10.45,4.6,9,6.6,12.65,5.81,14.73,1.04,15},-.42,2.22)
    tuft(right,{9,6,13,5.41,15,8.12,14.99,13,9.5,14},.43,2.49)
    tuft({3,10,10,6},{3,12.79,4.7,10.86,10.65,11.04,13,13.18,13,16,3,16},.22,2.41)
    tuft({3,12,4,5},{3,14,7,13,7,16.81,3,17},-.23,1.66)
    tuft({8,12,5,5},{8,14,11,13,13,16.81,8,17},.31,1.92)
    tuft({10,13,6,3},{10,13.13,13.85,13,16,13,15.93,15.94,11,16},-.21,1.66)
end

function R.plant(p)
    local g=G.new(p,31)
    local ink,wood,dark=pixel(4,30),pixel(4,25),pixel(4,26)
    planter(g,ink,wood,dark)
    foliage(g)
end

return R
