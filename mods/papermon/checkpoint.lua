-- East-west gates. Depth is measured north from the foot of the wall.
local _,module=...
local G,Parts=module("geometry"),module("parts")
local ink,edge,steel,brick=0x414a6a,0x7b7b83,0xacbdcd,0xd5c583
local seam=G.extrude({{-.78,0,"base"},{.78,0},{.36,1.1,"crest"},{-.36,1.1,"sun"}},1)
local paint={base=false,body=edge,crest=edge,sun=edge,front=ink,back=ink}

-- Trace the walls clockwise, looking at each face from outside. Both
-- elevations have five panes, but only the short ends have entrances.
local function walls(p,b,front,rear,h)
    local v,w=p.v,p.w
    local foot=b.wallFoot or b.d*16
    local rows=b.wallFoot and h-4 or h
    local top=foot-rows
    local sill=h-13
    p.bounds(2,w-2,front+1,rear-1,h)

    local function strip(x,d,X,D,y,Y,u,t,width,height,colour,kind)
        local a,c,e,f=v(x,Y,d),v(X,Y,D),v(X,y,D),v(x,y,d)
        -- At a streaming boundary the second stamp may not be loaded.
        if b.roofOnly and not b.wallFoot then
            p.solid(a,c,e,f,colour,nil,true)
        else
            p.skin(a,c,e,f,u,t,width,height,kind==14 and 1.14 or 1.08,kind or 21)
        end
    end

    local function elevation(dir,d)
        local function x(u) return dir>0 and u or w-u end
        local function face(l,r,y,Y,offset,t,n,colour,kind)
            local z=d+dir*offset
            strip(x(l),z,x(r),z,y,Y,l,t,r-l,n,colour,kind)
        end
        -- The ribbed piers wrap onto the ends. Their inner edges
        -- frame the inset wall, including the returns beside the glass.
        local function reveal(u,z,U,Z)
            p.solid(v(x(u),h-1,z),v(x(U),h-1,Z),v(x(U),0,Z),v(x(u),0,z),ink,nil,true)
        end
        local endAt,inset=d+dir*6,d+dir*1.5
        local function pier(y,Y,t)
            face(1,8,y,Y,0,t,Y-y,steel)
            face(w-8,w-1,y,Y,0,t,Y-y,steel)
            strip(x(1),endAt,x(1),d,y,Y,1,t,7,Y-y,steel)
            strip(x(w-1),d,x(w-1),endAt,y,Y,w-8,t,7,Y-y,steel)
        end
        pier(0,rows-1,top+1)
        reveal(2,endAt,1,endAt)
        reveal(w-1,endAt,w-2,endAt)
        reveal(8,d,8,inset)
        reveal(w-8,inset,w-8,d)

        face(8,w-8,0,7,1,foot-8,7,steel)
        face(8,w-8,7,rows-13,1,top+12,rows-20,brick)
        -- The raised half of a pair has one more four-pixel course.
        if h>rows then
            pier(rows-1,h-1,top+1)
            face(8,w-8,rows-13,sill,1,foot-16,4,brick)
        end
        -- Keep the gold line on the frame. Only the seven rows of blue
        -- glass and the intervening mullions belong to the window shader.
        face(8,w-8,sill,sill+1,1,top+11,1,edge)
        face(8,w-8,sill+1,h-4,1.5,top+3,7,0x62a4de,14)
        face(8,w-8,h-4,h-1,1,top,3,edge)
        local function lip(y,a,c,colour)
            p.solid(v(x(8),y,d+dir*a),v(x(w-8),y,d+dir*a),v(x(w-8),y,d+dir*c),v(x(8),y,d+dir*c),colour)
        end
        lip(sill+1,1.5,1,steel)
        lip(h-4,1,1.5,ink)
    end
    elevation(1,front)
    elevation(-1,rear)

    -- Tile the unobstructed stretch of brickwork below the windows.
    -- Anchor the staggered courses to the plinth on both sides of each door.
    local function side(dir)
        local x=dir<0 and 2 or w-2
        local function run(a,c,y)
            local d,D=dir<0 and c or a,dir<0 and a or c
            local u=8+(dir<0 and rear-6-c or a-front-6)%8
            if y==0 then strip(x,d,x,D,0,7,u,foot-8,c-a,7,steel) end
            for base=7,h-2,8 do
                local low,high=math.max(y,base),math.min(base+8,h-1)
                if high>low then
                    strip(x,d,x,D,low,high,u,foot-8-(high-base),c-a,high-low,brick)
                end
            end
        end
        local start=front+6
        for _,door in ipairs(b.sideDoors) do
            if door.dir==dir then
                run(start,door.front,0)
                run(door.front,door.back,door.soffit)
                start=door.back
            end
        end
        run(start,rear-6,0)
    end
    side(-1)
    side(1)

    -- Ground-level boxes normally omit the underside. Follow the inset
    -- wall and all four projecting piers when viewed from below.
    local function base(x,X,d,D)
        p.solid(v(x,0,d),v(X,0,d),v(X,0,D),v(x,0,D),ink,nil,true)
    end
    base(2,w-2,front+6,rear-6)
    for _,d in ipairs({front,rear-6}) do
        base(1,8,d,d+6)
        base(w-8,w-1,d,d+6)
    end
    base(8,w-8,front+1,front+6)
    base(8,w-8,rear-6,rear-1)
end

local function roof(m,p,b,front,depth,h,cut)
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local w,v,y=p.w,p.v,h+3
    m:box(v(0,h-1,depth),v(w,y,front),ink,nil,{[3]=true,[5]=true,[6]=true})
    p.front(0,h-1,front,w,y,0,cut-3,w,4)
    p.skin(v(w,y,depth),v(0,y,depth),v(0,h-1,depth),v(w,h-1,depth),0,cut-3,w,4)
    -- Keep the rear outline clear of both grass corners and extend the
    -- uninterrupted middle of the sheet at one texel per model pixel.
    p.roof(0,w,depth-1,depth,y,y,1,0,w-2,1)
    p.roof(0,w,depth-8,depth-1,y,y,0,1,w,7)
    p.roof(0,w,front,front+4,y,y,0,cut-7,w,4)
    local d=front+4
    while d<depth-8 do
        local span=math.min(24,depth-8-d)
        p.roof(0,w,d,d+span,y,y,0,8,w,span)
        d=d+span
    end
    for x=7.5,w-8,8 do
        parts:shape(seam,paint,{x,y,-(depth+front)/2,scale={1,1,depth-front-.3}})
    end
end

return function(m,p,b)
    local cut=b.roofOnly and b.d*16-1 or b.split
    local h=b.eaveHeight or (b.roofOnly and 32 or b.d*16-cut-1)
    local front=-(b.joinFront or 0)
    local depth=b.joinRear and b.d*16-b.joinRear or math.min(cut+3,52)
    walls(p,b,front+(b.joinFront and 0 or 1),depth-(b.joinRear and 0 or 1),h)
    roof(m,p,b,front,depth,h,cut)
    b.drawSides(p,b,m)
end
