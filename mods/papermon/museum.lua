-- Museum furnishings use painted overhangs on both sides of their solid
-- rows. Keep the art origin separate from the footprint and wall plane.
local _,module=...
local P,Mesh=module("parts"),module("mesh")
local M={}
local ink,brass,gold,trim=0x52526a,0xa48b52,0xdecd4a,0x62624a
local rise=Mesh.indoorRise

local function showcase(p,width,tiers)
    local narrow=width==32
    local fold=8+16*tiers
    local depth=math.min(16*tiers/Mesh.indoorDepth,16*tiers+5)
    local front=16*tiers+3
    local back=front-depth
    local h=16/rise
    p:foot(width/2,front-depth/2,width-2,depth,.58)
    -- The small cabinet has an open rail. The two dark rows between
    -- the front legs are a painted shadow, not a continuation of it.
    local gap=narrow and 2/rise or 0
    if narrow then
        local rail=6/rise
        p:case(0,gap,back,width,rail,front,.7,brass)
        p:box(5,rail,back,width-5,rail+2,front,gold)
        p:box(5,rail+2,back,width-5,h,front,0x417ba4)
        local seam=back+depth/(fold-8)
        for _,x in ipairs({0,width-5}) do
            for _,z in ipairs({back+1,front-4}) do
                p:case(x,0,z,x+5,.9,z+4,.6,trim)
                p:case(x,.9,z,x+5,gap,z+4,.6,brass)
            end
            p:front(x,x+5,0,gap,front+.06,x,fold+14,5,2)
            -- Recess the side pane between the silver stiles.
            p:box(x+.7,rail,back+3,x+4.3,h-1,front-3,0x62bdd5)
            for _,z in ipairs({back,front-3}) do
                p:case(x+.1,rail,z,x+4.9,h-1,z+3,.6,ink)
                for _,edge in ipairs({x,x+4.9}) do
                    p:box(edge,rail+.9,z+.8,edge+.1,h-1,z+2.2,0xbdc5cd)
                end
            end
            p:case(x,h-1,back,x+5,h+.5,front,.65,ink)
            local a=x==0 and 1 or x
            p:top(a,a+4,back,seam,h+.55,a,8,4,1,1.08)
            p:top(x,x+5,seam,front,h+.55,x,9,5,fold-9,1.08)
        end
        p:top(5,width-5,back,front,h+.05,5,8,width-10,fold-8,1.08)
    else
        -- The brass plinth spans the case only below the end boards.
        -- Above it, stop both the rail and the glass at the inside of
        -- each board. A second skin here flashes as the camera moves.
        p:box(1,0,back,width-1,3,front,trim)
        p:box(0,3,back,width,5,front,brass)
        p:box(5,5,back,width-5,h/2,front,brass)
        p:box(5,h/2,back,width-5,h,front,0x417ba4)
        for _,x in ipairs({0,width-5}) do
            p:box(x,5,back,x+5,h,front,ink)
            p:box(x+.8,h,back+.4,x+4.2,h+.2,front,0xbdc5cd)
        end
        p:top(0,width,back,front,h+.29,0,8,width,fold-8,1.08)
    end
    -- Keep the placard out of the glass so its lettering appears once.
    local left=narrow and 9 or 17
    local right,last=left+14,narrow and 8 or 13
    local low,high=(16-last)/rise,14/rise
    local rows=narrow and 14 or 16
    p:front(0,left,gap,h,front+.06,0,fold,left,rows)
    p:front(right,width,gap,h,front+.06,right,fold,width-right,rows)
    p:front(left,right,high,h,front+.06,left,fold,14,2)
    p:front(left,right,gap,low,front+.06,left,fold+last,14,rows-last)
    p:box(left,low,front,right,high,front+1,ink)
    p:front(left,right,low,high,front+1.06,left,fold+2,14,last-2,1.17)
end

local function divider(p)
    local h=30/rise
    p:foot(8,32,16,63,.46)
    p:box(0,0,0,16,h-2,64,trim)
    p:box(0,h-2,0,16,h,64,brass)
    p:top(0,16,0,64,h+.06,0,0,16,46,1.07)
    p:front(0,16,0,h,64.06,0,46,16,30)
end

local function shuttle(p)
    p:foot(24,16,47,31,.54)
    p:case(0,0,0,48,5,32,1,ink,brass)
    p:box(1,5,1,47,6,31,gold)
    -- Separate the swept wings from the raised fuselage and engine bank.
    local function layer(rows,y,h)
        for _,span in ipairs(rows) do
            local v=span[3]
            local z=2+v*1.12
            local l,r=span[1],span[2]
            p:box(l,y,z,r,y+h,z+1.12,ink)
            p:top(l,r,z,z+1.12,y+h+.05,l,v,r-l,1,1.12)
        end
    end
    layer({{14,19,0},{14,21,1},{14,23,2},{14,25,3},{14,30,4},{14,31,5},
        {14,30,15},{14,29,16},{14,28,17},{14,27,18},{14,26,19},{14,24,20},
        {14,22,21},{14,20,22},{14,19,23}},6,2)
    layer({{5,12,3},{5,13,4},{5,14,5},{6,37,6},{7,40,7},{4,41,8},{3,42,9},
        {3,44,10},{2,45,11},{2,46,12},{2,46,13},{3,45,14},{3,45,15},{3,44,16},
        {4,14,17},{30,39,17},{8,14,18}},6,4)
    for _,x in ipairs({1,21,41}) do
        p:case(x,0,29,x+6,10,33,1,ink,0xeef6ee)
        p:front(x,x+6,0,11,33.1,x,21,6,11)
        if x<41 then
            for i=0,13 do
                local y=7-3*math.sin(math.pi*i/13)
                p:box(x+6+i,y,32,x+7+i,y+2,33,0xf6ac6a)
            end
        end
    end
end

local function counter(p,obj)
    local cross=obj.key=="museum_crossbar"
    local long=obj.key=="museum_counter"
    local w,d=cross and 32 or 16,long and 96 or cross and 16 or 32
    local back=long and -16 or 0
    p:foot(w/2,(back+d)/2,w,d-back,.46)
    p:box(0,0,back,w,1,d,trim)
    p:box(0,1,back,w,9,d,brass)
    p:box(0,9,back,w,12,d,trim)
    p:box(cross and 0 or 1,12,back,w-1,12.4,d,gold,1.08)
    if long then p:box(w-1,12,d-16,w,12.4,d,gold,1.08) end
    if long or cross then p:front(0,16,0,9,d+.08,0,cross and 27 or 107,16,5) end
end

function M.draw(m,g,obj)
    local p=P.at(m,g,obj.x,obj.z,obj.left,obj.top)
    if obj.root=="museum_case" then showcase(p,16*obj.w,obj.h-2)
    elseif obj.root=="museum_counter" then counter(p,obj)
    elseif obj.key=="museum_divider" then divider(p)
    elseif obj.key=="shuttle" then shuttle(p)
    elseif obj.key=="amber_stand" then module("exhibits").display(p)
    end
end

function M.fit(m,g,obj,fill)
    if obj.wallpaper then
        if obj.h==3 then
            P.wallRow(g,obj.x,obj.z+1,1)
            fill(obj.x,obj.z+2,1,1)
        end
        return
    end
    -- The counter starts against the wall. Its painted rear edge occupies
    -- the skirting board, which must stay upright behind the raised top.
    if obj.key=="specimen_case" then
        fill(obj.left,obj.top,obj.w,1,0x109)
        fill(obj.left,obj.z,obj.w,1,0x124)
        fill(obj.left,obj.z+1,obj.w,1,0x134)
    elseif obj.key=="museum_counter" then
        g.panel[g.key(obj.x,obj.z-1)]=0x28f
        fill(obj.x,obj.z,1,obj.h-1,0x281)
    else
        fill(obj.left,obj.top,obj.w,obj.h,0x281)
    end
    M.draw(m,g,obj)
end

function M.mount(m,g,obj,f,h)
    local x,z=obj.x,obj.z
    local p=P.at(m,g,x,f,x,z)
    for j,id in ipairs(obj.wallpaper) do g.panel[g.key(x,z+j-1)]=id end
    if obj.key=="wall_plant" then
        module("fixtures").plant(p,8,7,.95)
    elseif obj.key=="museum_pillar" then
        p:box(1,5,0,15,h-4,6,trim)
        p:box(0,0,0,16,5,7,ink)
        p:box(0,h-4,0,16,h,7,brass)
        p:top(0,16,-4/Mesh.indoorDepth,7,h+.06,0,0,16,8,1.08)
        p:front(0,16,0,h,7.06,0,8,16,30)
    else
        local u,v,w,d=unpack(obj.art)
        local y,Y=(32-v-d)/rise,(32-v)/rise
        p:box(u,y,0,u+w,Y,1.5,trim)
        p:front(u,u+w,y,Y,1.56,u,v,w,d)
    end
end
return M
