-- Game Corner and Prize Room fittings. The wall and aisle racks share
-- a glazed plinth, but only the aisle version has a second row of stock.
local _,module=...
local P,Mesh,G=module("parts"),module("mesh"),module("geometry")
local depth,rise=Mesh.indoorDepth,Mesh.indoorRise
local ink,grey,trim=0x52526b,0x848484,0xb5b5a5
local white,mint=0xffffff,0xa5ffb5
local E={}

function E.prepare(g,obj,fill)
    local x,z=obj.x,obj.z
    if obj.key=="exchange_counter" then
        for _,i in ipairs({x,x+8}) do
            g.panel[g.key(i,z)]=0x289
            fill(i,z+1,1,1,0x291)
        end
        fill(x+3,z+1,3,1,0x291)
        fill(x,z+2,9,2,0x291)
    elseif obj.key=="exchange_wall" then
        for i=x,x+1 do
            g.panel[g.key(i,z-1)]=0x281
            g.panel[g.key(i,z)]=0x289
        end
        fill(x,z+1,2,1,0x291)
    elseif obj.key=="exchange_floor" then
        fill(x,z,2,3,0x291)
        for j=z+1,z+2 do
            if g:mid(x+2,j)==0x293 then fill(x+2,j,1,1,0x291) end
        end
        if g:mid(x,z+3)==0x292 then fill(x,z+3,1,1,0x291) end
    end
end

local function rack(p,aisle)
    local offset=aisle and 8 or -8
    local h=16/rise
    -- The deeper tray projects toward the customer, clear of the aisle
    -- behind it. Keep the nose short of the next walking lane.
    local front=aisle and 20.5 or 15.8
    local back=aisle and 2 or front-11/depth
    p:foot(15.5,aisle and (front+back)/2 or 9,24,12,.55)
    -- Separate feet, glass doors, recessed merchandise and projecting lip.
    for _,x in ipairs({1,25}) do p:box(x,0,back+1,x+5,1/rise,front,ink) end
    p:box(0,1/rise,back,31,9/rise,front,ink)
    p:front(0,31,1/rise,9/rise,front+.04,0,offset+23,31,8,1.12,21)
    p:box(0,9/rise,back,31,h-2,front-1,grey)
    p:front(0,31,9/rise,h-2,front-.96,0,offset+17,31,6,1.12,21)
    p:box(0,h-2,back,31,h,front,ink)
    p:front(0,31,h-2,h,front+.04,0,offset+15,31,2,1.12,21)
    p:box(3,h,back,28,h+.4,front-1,white)
    for _,x in ipairs({0,28}) do
        p:box(x,h,back,x+3,h+2,front-2,grey)
        p:top(x,x+3,back,front-2,h+2.04,x,aisle and 6 or -5,3,aisle and 13 or 8,1.02,21)
    end
    if aisle then
        -- A white return behind the middle stack joins the two side rails.
        p:box(11,h+.4,back,20,h+2.9,back+2.9,grey)
        p:box(11,h+2.9,back+1.3,20,h+3,back+2.9,white)
    end

    -- Each strip follows the width of the printed label at that row.
    -- Close only the exposed shoulders where the next strip widens.
    local function stock(x,z,Z,high,low,rows)
        local y=h+.4
        local function endFace(a,b,t,q)
            p.m:solid(p:pt(b,t,q),p:pt(a,t,q),p:pt(a,y,q),p:pt(b,y,q),ink,nil,true)
        end
        local first,last=rows[1][1],rows[#rows][1]+rows[#rows][2]
        local prev
        for _,step in ipairs(rows) do
            local v,n,inset=unpack(step)
            local a,b=x+inset,x+7-inset
            local u,w=(v-first)/(last-first),(v+n-first)/(last-first)
            local start,stop=z+(Z-z)*u,z+(Z-z)*w
            local top,bottom=high+(low-high)*u,high+(low-high)*w
            local l,r=p:pt(a,top,start),p:pt(b,top,start)
            local f,t=p:pt(a,bottom,stop),p:pt(b,bottom,stop)
            p:plane(l,r,t,f,a,v,b-a,n,1.02,21)
            p.m:solid(l,f,p:pt(a,y,stop),p:pt(a,y,start),ink,nil,true)
            p.m:solid(t,r,p:pt(b,y,start),p:pt(b,y,stop),ink,nil,true)
            if prev then
                endFace(a,x+prev,top,start)
                endFace(x+7-prev,b,top,start)
            else
                endFace(a,b,top,start)
            end
            prev=inset
        end
        endFace(x+7,x,low,Z)
    end
    if aisle then
        stock(4,back,back+7.65,h+6.1,h+1.6,{{2,1,2},{3,1,1},{4,7,0}})
        stock(20,back,back+7.65,h+6.1,h+1.6,{{2,1,1},{3,8,0}})
        for _,x in ipairs({4,20}) do stock(x,back+7.7,front-1,h+2.9,h+1.9,{{11,10,0}}) end
        stock(12,back+3,front-1,h+4.4,h+1.9,{{6,15,0}})
    else
        for _,x in ipairs({4,12,20}) do
            stock(x,back+.5,front-2,h+5.4,h+1.9,{{-6,1,1},{-5,10,0}})
        end
    end
end

local function writingPad(p)
    p:case(3,0,3,13,.7,11,1,trim)
    p:box(4,.7,4,12,1,10,0xffff7b)
end

-- The two halves either meet flush or stop at the glass insert. Running
-- a continuous plinth through it would fill the gap between its feet.
local function returnShape(glass)
    local s=G.new()
    local stop=glass and 48 or 72
    local function ring(a,y)
        return {{a,y,-30+a},{16-a,y,-30+a},{16-a,y,a},{stop,y,a},
            {stop,y,16-a},{5,y,16-a},{a,y,11}}
    end
    local below=ring(1,0)
    local function cap(t,top)
        local function panel(a,b,c,d)
            if top then a,c=c,a end
            local paint=top and "mint" or "ink"
            if d then s:face(t[a],t[b],t[c],t[d],paint)
            else s:tri(s:vertex(t[a]),s:vertex(t[b]),s:vertex(t[c]),paint) end
        end
        panel(1,2,3,7)
        panel(3,6,7)
        panel(3,4,5,6)
    end
    cap(below,false)
    local function step(a,y,paint)
        local above=ring(a,y)
        for i,v in ipairs(below) do
            local j=i%#below+1
            if i~=4 or glass and v[2]~=y then s:face(v,above[i],above[j],below[j],paint) end
        end
        below=above
    end
    step(1,1.6,"ink")
    step(1.25,1.6,"ink")
    step(1.25,6,"grey")
    step(1,6,"ink")
    step(1,8,"ink")
    step(0,8,"trim")
    step(0,10,"trim")
    step(.1,10,"white")
    step(.1,10.6,"white")
    step(2.5,10.6,"white")
    step(2.5,10.85,"mint")
    cap(below,true)
    return s
end
local continuous,split=returnShape(false),returnShape(true)
local finish={ink=ink,grey=grey,trim=trim,white=white,mint=mint}
local function counter(p,glass)
    local side=glass and split or continuous
    p:shape(side,finish)
    p:shape(side,finish,{144,0,0,scale={-1,1,1}})
    for i=0,8 do p:foot(i*16+8,8,16,12,.5) end
    p:support(9,1,10.85)
    if glass then
        local foot=11/9
        p:feet(50,94,0,16,3,foot,ink)
        p.m:box(p:pt(48,foot,-.1),p:pt(96,11,16.1),ink,nil,{[5]=true,[6]=true})
        p:top(48,96,-.1,16.1,11,48,-4,48,11,1.02,21)
        p:front(48,96,foot,11,16.1,48,7,48,8,1.12,21)
    else
        for i=2,6,2 do writingPad(P.at(p.m,p.g,p.x+i,p.z,nil,nil,10.85/16)) end
    end
end

function E.draw(m,g,obj)
    local x,z=obj.x,obj.z
    if obj.key=="exchange_counter" then
        counter(P.at(m,g,x,z+2),g:mid(x+3,z+2)==0x2bc)
    elseif obj.key=="exchange_pad" then
        writingPad(P.at(m,g,x,z))
    else
        local aisle=obj.key=="exchange_floor"
        local row=aisle and z+1 or P.wallRow(g,x,z,2)
        rack(P.at(m,g,x,row,x,z),aisle)
    end
end
return E
