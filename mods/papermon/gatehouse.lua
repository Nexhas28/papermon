-- One entrance plan and one wall height, no matter which map owns the
-- camera. Leave the local front rectangle intact for doors and UVs.
local _,module=...
local H={}
function H.attach(b,back)
    b.back=back
    b.model=module("models").gatehouse
end

function H.join(g,buildings)
    local taken={}
    for _,b in ipairs(buildings) do
        local n=g.gatehouses[g.key(b.x,b.z)]
        if n and b.w==n.front.w and b.d==n.front.d then
            local back=n.back
            H.attach(b,back)
            taken[g.key(back.x,back.z)]=back
        end
    end
    -- Keep the local rear fallback when the entrance has not streamed in.
    for i=#buildings,1,-1 do
        local b=buildings[i]
        local back=taken[g.key(b.x,b.z)]
        if back and b.w==back.w and b.d==back.d then table.remove(buildings,i) end
    end
end

local G,Parts,Mesh=module("geometry"),module("parts"),module("mesh")
local ink,edge,stone,light=0x414a6a,0x7b7b83,0xacbdcd,0xdee6ee
local frames={}
local flashing=G.extrude({{-1,0},{1,0},{.5,1.1,"crest"},{-.5,1.1,"sun"}},1)
local rib=G.extrude({{-.86,0},{.86,0},{.37,.96,"crest"},{-.37,.96,"sun"}},1)
local zinc={body=edge,crest=0x94a4b4,sun=light,front=ink}

function H.depth(b,h)
    local height=h+(b.elevation and 8.5 or 3)
    -- Leave the entire rear landing visible above the projected eave.
    return (b.d+b.back.d)*16-math.ceil(height*Mesh.indoorRise/Mesh.outdoorDepth)-2
end

-- Some entrances narrow at the doors. Keep the wide part inside the
-- wider footprint, with one continuous sheet through the middle.
local function plan(b,depth)
    local l=(b.back.x-b.x)*16
    return l,l+b.back.w*16,b.back.w>b.w and b.d*16 or depth-b.back.d*16
end

-- The foot of each broad bay can include the crown of the next row
-- of bushes. Continue the clear plinth beside the piers across the bay.
function H.front(p,b,x,X,d,h)
    local l,r=unpack(b.gate)
    local function strip(a,c,y,Y,u,w)
        local scale=(X-x)/(p.w-4)
        p.front(x+(a-2)*scale,y,d,x+(c-2)*scale,Y,u,b.split+h-Y,w,Y-y,1.10)
    end
    strip(2,p.w-2,6,h,2,p.w-4)
    strip(2,8,0,6,2,6)
    strip(8,l,0,6,l-8,8)
    strip(l,r,0,6,l,r-l)
    strip(r,p.w-8,0,6,r,8)
    strip(p.w-8,p.w-2,0,6,p.w-8,6)
end

-- The two widths meet along an open section. Trace the outside perimeter
-- only, repeating a clean wall bay between the front and back corners.
function H.returns(p,b,x,X,d,D,h)
    local l,r,turn=plan(b,D+2)
    l,r=l+x,r-x
    local v=p.v
    local function run(a,z,c,Z)
        local span=math.abs(c-a)+math.abs(Z-z)
        local n=math.ceil(span/16)
        local function corner(i,y) return v(a+(c-a)*i/n,y,z+(Z-z)*i/n) end
        for i=1,n do
            local function course(y,Y,u,t,w,rows)
                p.skin(corner(i-1,Y),corner(i,Y),corner(i,y),corner(i-1,y),u,t,w,rows,.95)
            end
            if b.gate then course(0,h,b.gate[1]-16,b.split,16,h)
            else
                course(0,4,3,b.split,4,3)
                course(4,h,4,b.split,8,15)
            end
        end
    end
    run(X,d,X,turn)
    run(X,turn,r,turn)
    run(r,turn,r,D)
    run(r,D,l,D)
    run(l,D,l,turn)
    run(l,turn,x,turn)
    run(x,turn,x,d)
    p.bounds(math.min(l,x),math.max(r,X),d,D,h)
end

local function sheet(m,parts,p,b,h,depth)
    local w,y=p.w,h+2
    local l,r,turn=plan(b,depth)
    local function slab(a,c,d,D,front)
        m:box(p.v(a,h-1,D),p.v(c,y,d),ink,nil,{[3]=front,[5]=true,[6]=true})
        -- Always use a full interior bay for repeats. Only the two
        -- outside courses carry the dark verge and its highlight.
        for x=a,c-16,16 do
            local u=x==a and 0 or x==c-16 and w-16 or 16
            if b.gate then
                p.roof(x,x+16,d,D,y,y,u,16,16,16)
            else
                -- Keep the gold shingle pattern at its native eight-pixel
                -- pitch, including through the change in width.
                local start=d
                while start<D do
                    local t=32+(b.split-4-(start-1))%16
                    local finish=math.min(D,start+t-16)
                    p.roof(x,x+16,start,finish,y,y,u,t-(finish-start),16,finish-start)
                    start=finish
                end
            end
        end
    end
    slab(0,w,1,turn,true)
    slab(l,r,turn,depth,false)
    p.front(0,h-1,1,w,y,0,b.split-3,w,3)
    local function shoulder(a,c)
        if a==c then return end
        local v=p.v
        p.solid(v(a,y,turn),v(c,y,turn),v(c,h-1,turn),v(a,h-1,turn),ink)
    end
    shoulder(l,0)
    shoulder(w,r)
    if b.gate then
        for x=math.min(l,0)+8,math.max(w,r)-8,8 do
            local d=(x<0 or x>w) and turn or 1
            local D=(x<l or x>r) and turn or depth-1.6
            -- A raised fold passes through both sections without end caps
            -- or a second light-catching edge at the old map boundary.
            parts:shape(rib,zinc,{x-.5,y-.08,-(D+d)/2,scale={1,1,D-d-.2}})
        end
    end
end

function H.roof(m,p,b,h,depth)
    local parts=Parts.at(m,nil,b.x,b.z+b.d,b.x,b.z,b.support)
    local l,r=plan(b,depth)
    local y=h+2
    if b.elevation then
        module("rooftops").deck(p,b,h,depth)
        y=h+7
    else sheet(m,parts,p,b,h,depth) end
    local metal=b.elevation and {body=edge,crest=0xbdc5a4,sun=0xf6f6ff} or b.gate and zinc
        or {body=0xa4944a,crest=0xe6d58b,sun=0xffeec5}
    local centre=(l+r)/2
    parts:shape(flashing,metal,{centre,y-.08,1-depth,scale={1,1,r-l},yaw=math.pi/2})

    -- Recessed rear opening and stone approach. All treads stop on the
    -- blocked side of the original warp, even on a three-lane entrance.
    local wall=depth-2
    local width=b.back.path*16-12
    local a,c=centre-width/2,centre+width/2
    frames[width]=frames[width] or G.cutBox(width+8,27,5,{{4,0,width,23}})
    parts:shape(frames[width],{body=ink,back=stone,top=light,reveal=edge,front=false},
        {centre,0,-wall-2.5})
    p.box(a,0,wall-.1,c,23,wall+.4,0x303149)
    local stop=(b.d+b.back.d)*16-1
    p.box(a,0,wall+.4,c,2,stop-4,edge)
    p.box(a,0,stop-4,c,1,stop,stone)
    p.box(a+1,2,wall+.5,c-1,2.4,stop-5,light)
    for _,x in ipairs({a-2,c}) do
        p.box(x,0,wall+5,x+2,3,stop,ink)
        p.box(x+.2,3,wall+5,x+1.8,3.5,stop-.5,stone)
    end
end

return H
