-- Furniture with a repeated mechanical profile. Infer orientation and
-- run length from the upholstery, control face, end and foot swatches.
local _,module=...
local P,I,Art=module("parts"),module("instances"),module("art")
local M={}
local edge,grey,white=0x52526b,0x93939f,0xeff7f7
local Mesh=module("mesh")
local dark=0xa44a20

-- Bollards in a column overlap the cap of the post behind them. Only
-- the final one contains an unobstructed foot, but all share the button.
local function post(m)
    local p=P.at(m,nil,0,0)
    p:lathe(8,8,6.27,6.39,0,1.58,edge,grey,12)
    p:lathe(8,8,5.69,5.97,1.45,7.23,0xb5b5b5,grey,12,{2.22,8.05,11.56,4.2,1.07})
    p:lathe(8,8,6.31,6.34,8.5,2.51,edge,grey,12)
    p:lathe(8,8,6.43,6.11,10.94,1.27,grey,0xe6e6e6,12)
    p:lathe(8,8,6.14,5.48,12.13,1.41,0xe6e6e6,0xffffff,12)
    p:case(5.61,8.86,13.43,10.39,10.53,14.54,.18,0xff8442)
    p:front(6.08,9.92,9.3,10.14,14.59,6.03,8.04,3.94,.91,1.23)
end
local function bollard(g,x,z,fill)
    local ts=g.sources[g.primary]
    local t=Art.tile(ts,g:mid(x,z))
    if not t then return end
    local function px(i,j) return Art.pixel(ts,t,i,j) end
    local orange=px(7,8)
    if orange~=px(6,8) or orange~=px(9,8) or orange~=px(3,7) or orange==px(7,9) or
        px(7,1)~=px(9,3) or px(7,1)==px(7,5) then return end
    local head=g:at(x,z-1)
    if head and head.coll==0 and head.mid==0x38a then fill(x,z-1,1,1,0x2ee)
    elseif head and head.coll==7 and head.mid==0x382 then
        head.artCrop={x,z-1,1,13.71/16}
    end
    fill(x,z,1,1,0x2ee)
    I.place(g,post,x,0,z,1,1,1,x,z)
    g:contact(x+.5,z+.52,.79,.69,.65)
    g:at(x,z).stamp="bollard"
    return true
end

local function stool(left)
    return function(m)
        local p=P.at(m,nil,0,0)
        p:lathe(8,8,4.79,4.82,0,1.33,edge,0xb5b5a5,10)
        p:lathe(8,8,2.11,1.82,1.29,3.17,0x7b7b7b,edge)
        p:case(1.74,4.4,1.71,14.26,6.3,14.29,1.65,edge,0x4a84c5)
        p:case(2.15,6.16,2.09,13.85,7.36,13.91,1.42,0x4a84c5,0x8cc5ff)
        local l=left and 1.11 or 12.41
        local a=left and 3.61 or 2.67
        p:top(a,a+9.59,2.84,13.16,7.42,left and 5.26 or 3.81,4.22,6.03,5.56,1.08)
        p:case(l,4.85,1.43,l+2.48,13.6,14.57,.82,edge,0x4a84c5)
        p:case(l+.23,7.36,1.69,l+2.25,14.24,14.31,.66,0x4a84c5,0x8cc5ff)
    end
end
local function machine(left)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    return function(m)
        local p=P.at(m,nil,0,0)
        -- Work in projected pixels. The same strip runs over the buttons,
        -- up the sloping mint screen and across the seven-pixel amber hood.
        local function pt(x,y,z) return p:pt(x,y/rise,z/depth) end
        local function row(a) return 14/16+a[3]*depth-a[2]*rise end
        local function paint(a,b,c,d,light)
            local region={a[1],2/16,c[1],22/16}
            local function tri(q,r,s)
                m:tri(q,r,s,q[1],row(q),r[1],row(r),s[1],row(s),light,nil,21,region)
            end
            tri(a,b,c)
            tri(a,c,d)
        end
        local function section(x,X,back,y,Y,lip,light)
            if not left then x,X,y,Y=16-X,16-x,Y,y end
            local a,b,c,d=pt(x,y,back),pt(X,Y,back),pt(X,Y,12),pt(x,y,12)
            local e,f,g,h=pt(x,2,back),pt(X,2,back),pt(X,2,12),pt(x,2,12)
            local l,r=pt(x,lip,12),pt(X,lip,12)
            paint(a,b,c,d,light)
            paint(d,c,r,l,1.22)
            m:solid(l,r,g,h,dark,1.12,true)
            m:solid(b,a,e,f,dark,nil,true)
            m:solid(a,d,h,e,dark,nil,true)
            m:solid(c,b,f,g,dark,nil,true)
            m:solid(h,g,f,e,edge,nil,true)
        end
        section(0,1,4,5,5,4,1.12)
        section(1,2,3,5,5,4,1.12)
        section(2,5,1,5,5,4,1.12)
        section(5,9,0,5,12,5,1.22)
        section(9,16,0,12,12,10,1.05)
        -- The exposed end of each run has a red stripe and a recessed foot.
        local function band(a,b,y,Y,back,front,col)
            if not left then a,b=16-b,16-a end
            m:box(pt(a,y,back),pt(b,Y,front),col,1.12)
        end
        band(2,16,0,2,1,12,edge)
        band(4,14,.6,1.4,12,12.02,grey)
        band(1,15,3,4,12,12.02,0xd57339)
        band(15,16,2,10,12,12.02,edge)
    end
end
local seats={[true]=stool(true),[false]=stool(false)}
local cabinets={[true]=machine(true),[false]=machine(false)}
-- The west-facing cabinet exposes its side at the edge of the room.
-- Leave room for that return inside the sprite's apparent width.
local G=module("geometry")
local width,shelf,crest=15,3.2,6
local hood=G.extrude({{shelf,10,"base"},{width,10,"side"},{width,19,"lid"},{crest,19,"slope"}},10)
local hoodPaint={
    base=false,side=0x9c884a,back=0x9c884a,lid=G.art(16,2,-9,10,21,1.08),slope=false,
    front=G.solid(0xbdac62,1.16)
}
-- The grey window occupies only columns 6–7 of the sprite. Leave the
-- ochre cheeks and pale rails visible around it, even from the aisle.
local display=G.new()
local function panelPoint(t,z,inset)
    return {shelf+(crest-shelf)*t+inset,10+9*t,z}
end
local function band(low,high,left,right,inset,group)
    display:face(panelPoint(high,left,inset),panelPoint(low,left,inset),
        panelPoint(low,right,inset),panelPoint(high,right,inset),group)
end
local bottom,top,half,recess=.24,.8,2.5,.18
band(0,bottom,-5,5,0,"trim")
band(top,1,-5,5,0,"trim")
band(bottom,top,-5,-half,0,"case")
band(bottom,top,half,5,0,"case")
local function rim(t,z,T,Z)
    display:face(panelPoint(t,z,0),panelPoint(T,Z,0),panelPoint(T,Z,recess),panelPoint(t,z,recess),"ink")
end
rim(top,-half,bottom,-half)
rim(bottom,-half,bottom,half)
rim(bottom,half,top,half)
rim(top,half,top,-half)
band(bottom,top,-half,half,recess,"glass")
local screenPaint={trim=G.solid(0xeee67b,1.22),case=G.solid(0xbdac62,1.22),ink=edge,glass=G.solid(0x7b7b7b,1.14)}

local function endMachine(m)
    -- The upper tile only supplies artwork. The foot occupies the lower tile.
    local p=P.at(m,nil,0,1,0,0)
    local rise,depth=Mesh.indoorRise,Mesh.indoorDepth
    local back,front=2/depth,12/depth
    m:box(p:pt(0,0,back),p:pt(width,10/rise,front),edge,1,{[5]=true,[6]=true})
    p:front(0,width,0,10/rise,front,0,22,16,10,1.16,21)
    p:top(0,shelf,back,front,10/rise,0,12,4,10,1.08,21)
    local pose={0,0,7/depth,scale={1,1/rise,1/depth}}
    p:shape(hood,hoodPaint,pose)
    p:shape(display,screenPaint,pose)
end

function M.preview(m,obj)
    if obj.root=="arcade_end" then return endMachine(m) end
    local builders=obj.root=="arcade_stool" and seats or cabinets
    builders[obj.back=="left"](m)
end

local slotBank=module("slotbank")
local function bank(m,g,x,z,id,fill)
    local first,last,dx=slotBank(g,x,z,id)
    if first~=z then return end
    local left,n=dx==-1,last-first
    local head=g:mid(x,z-1)
    if head==id-16 or head==0x2d8 or head==0x2d9 then fill(x,z-1,1,1,0x291) end
    if g:mid(x,z+n+1)==id+16 then fill(x,z+n+1,1,1,0x291) end
    if g:mid(x+dx,z+n+1)==0x288 then fill(x+dx,z+n+1,1,1,0x291) end
    fill(math.min(x,x+dx),z,2,n+1,0x291)
    for j=z,z+n do
        I.place(g,cabinets[left],x,0,j,1,1,1,x,z)
        I.place(g,seats[left],x+dx,0,j,1,1,1,x+dx,j)
        P.at(m,g,x+dx,j):cushion(7.42)
        g:contact(x+.5,j+.5,1.16,.98,.6)
        g:contact(x+dx+.5,j+.5,.67,.67,.59)
        g:glow(x+.5+dx*.38,j+.5,.82,.59,.042,.064,.03)
        g:at(x,j).stamp="arcade"
    end
    return true
end
-- Some light columns and consoles are printed on traversable,
-- reflective floor tiles. Identify a round lamp, straight shaft and
-- trailing shadow, or the two columns of indicators on a sloped tray.
-- No collision edit or room-specific position is needed.
local function pylon(m)
    local p=P.at(m,nil,0,0)
    p:lathe(8,8,5.92,5.96,0,1.56,edge,grey,12)
    p:lathe(8,8,5.83,5.45,1.49,11.95,grey,white,12,{3.05,16,9.9,12.42,1.12})
    p:lathe(8,8,5.46,5.91,13.42,1.63,0xded6e6,grey,12)
    p:lathe(8,8,5.34,4.18,14.99,1.28,edge,grey,12)
    p:lathe(8,8,4.17,4.17,16.25,1.64,0x63efb5,0x7bffce,12)
    p:lathe(8,8,4.18,5.78,17.87,1.31,edge,0xa5844a,12)
    p:lathe(8,8,5.83,5.54,19.15,1.83,0xa5844a,0xffd673,12,{3.08,9,9.87,3.8,1.19})
    p:lathe(8,8,5.41,4.81,20.94,.98,0xffd673,0xffffad,12)
    p:lathe(8,8,3.02,2.7,21.88,.63,0xd6b56b,0xffd673,12)
end
local function receiver(p)
    -- Take the keyboard from the same strip at the base of the screen
    -- as the panel trim. The six live pixels stay on their own tray.
    p:foot(24,16,26,21,.55)
    p:foot(24,34,19,16,.47)
    p:light(24,19,33,27,.152,.093,.029)
    p:case(8.58,0,.038,39.42,11.68,14.29,1.04,edge,white)
    p:case(8.23,11.49,.18,39.77,14.6,14.72,1.11,0xbd9641,0xdee694)
    p:front(9.52,38.48,11.8,14.47,14.77,9.48,7.15,29.03,4.82,1.12)
    p:case(9.03,14.55,.47,38.97,15.13,10.81,.61,grey,white)
    p:top(9.38,38.62,.82,10.46,15.18,9.29,-3.69,29.42,8.56,1.06)
    p:case(13.13,0,12.92,34.87,2.21,39.96,1.38,edge,grey)
    p:case(13.06,2.14,13.47,34.94,9.64,39.69,1.12,0x7b7b7b,grey)
    p:front(14.03,33.97,2.19,9.26,39.74,14,32.01,20,7.86,1.1)
    p:case(13.31,9.41,13.74,34.69,10.41,39.39,.82,0xb5b5a5,white)
    p:case(15.71,10.37,14.61,32.29,10.94,36.98,.63,edge)
    p:top(16.03,31.97,14.94,36.77,10.98,16.05,16,15.9,15.91,1.17)
    for _,a in ipairs({13.21,32.15}) do
        p:case(a,10.37,14.74,a+2.64,11.63,38.38,.54,0xb5b5a5,white)
    end
end
local function instrument(m,g,x,z,fill)
    local c=g:at(x,z)
    if c.beh~=0x23 or c.coll~=0 or g:behavior(x,z+1)~=0x23 then return end
    local ts=g.sources[c.pair]
    local t=Art.tile(ts,c.mid)
    local function px(i,j) return Art.pixel(ts,t,i,j) end
    local ground=px(0,0)
    if not ground or ground<=0 then return end
    if ground==px(15,0) and ground==px(0,15) and ground==px(15,15) and px(7,3)~=ground
        and px(7,3)==px(2,7) and px(7,3)==px(13,7) and px(7,7)==px(8,6)
        and px(7,7)~=px(5,7) and px(7,7)~=px(7,3) then
        local shaft=Art.tile(ts,g:mid(x,z+1))
        local pad=Art.tile(ts,g:mid(x,z+2))
        if not (shaft and pad and g:behavior(x,z+2)==0x23) then return end
        if Art.pixel(ts,shaft,2,7)~=px(2,7) or Art.pixel(ts,pad,8,0)==ground
            or Art.pixel(ts,pad,8,7)~=ground then return end
        fill(x,z,1,3)
        I.place(g,pylon,x,0,z+1,1,1,1,x,z)
        g:contact(x+.5,z+1.5,.69,.61,.66)
        g:glow(x+.5,z+1.5,1.31,1.23,.156,.118,.053)
        local base=g:at(x,z+1)
        base.stamp,base.obstacle="pylon",true
        P.at(m,g,x,z+1):support(1,1,22.51)
        return true
    end
    local lamp=px(3,2)
    if lamp==px(7,7) or lamp==ground or ground~=px(15,7) or px(1,1)~=px(14,1) then return end
    for _,i in ipairs({3,11}) do
        for j=2,12,5 do
            if px(i,j)~=lamp or px(i+1,j+1)~=lamp or px(i,j+2)==lamp then return end
        end
    end
    for j=z-1,z+1 do for i=x-1,x+1 do
        if g:behavior(i,j)~=0x23 or g:blocked(i,j) then return end
    end end
    fill(x,z,1,1)
    fill(x-1,z+1,3,1)
    local p=P.at(m,g,x-1,z-1)
    receiver(p)
    P.at(m,g,x,z):support(1,1,11)
    c.stamp,c.obstacle="receiver",true
    return true
end
function M.fit(m,g,x,z,id,fill,obj)
    if obj and obj.root=="arcade_end" then
        fill(x,obj.top,1,2,0x291)
        I.place(g,endMachine,x,0,obj.top,1,1,1,x,obj.top)
        g:contact(x+width/32,z+.58,width/16,.86,.6)
        g:at(x,z).stamp=obj.root
        return true
    end
    if g.hasPolish and instrument(m,g,x,z,fill) then return true end
    if (id==0x388 or id==0x380 or id==0x389) and g:at(x,z).coll==7 then
        return bollard(g,x,z,fill)
    end
    if (id==0x2b8 or id==0x2b9) and g.primary=="building__rom_082d4cec" then
        return bank(m,g,x,z,id,fill)
    end
end
return M
