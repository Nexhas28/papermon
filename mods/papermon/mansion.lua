-- The estate tileset paints the crown two cells north of the support.
-- Fold every run onto that support, including interrupted dado courses.
local _,module=...
local P,G=module("parts"),module("geometry")
local Mesh=module("mesh")
local M={pair="building__rom_082d4f2c"}
local ink,wood,shade,rose,cream=0x52526a,0xa4624a,0x8b5239,0xde947b,0xffeebd
local height=31/Mesh.indoorRise
local shaft=G.lathe({{0,0},{6,0},{6,1,"light"},{5,2,"body"},{5,5,"shadow"},{5.6,6,"light"},
    {5,7,"body"},{5,10,"shadow"},{5.6,11,"light"},{5,12,"body"},{5,15,"shadow"},{6,16},{0,16}},12)
local stone={body=cream,light=0xfff6d5,shadow=0xbda473}
local function column(p,tall)
    local h=((tall and 56 or 40)-16*Mesh.indoorDepth)/Mesh.indoorRise-24
    local v=tall and 50 or 34
    p:box(0,0,0,16,15,16,shade)
    p:front(0,16,0,15,16.04,0,v,16,14)
    p:box(.5,15,.5,15.5,16,15.5,wood)
    p:shape(shaft,stone,{8,16,8,scale={1,h/16,1}})
    p:box(0,16+h,0,16,24+h,16,shade)
    p:front(0,16,16+h,24+h,16.04,0,24,16,8)
    p:top(0,16,0,16,24.04+h,0,8,16,16)
    p:foot(8,8,19,19,.52)
end

local function statue(p,art)
    local jade=0x52836a
    p:case(.1,0,1,15.9,13,15,.9,ink,jade)
    for _,x in ipairs({0,11}) do p:front(x,x+5,0,13,15.04,x,22,5,9) end
    p:front(5,11,0,6,15.04,5,26,6,5)
    p:box(5,6,15,11,13,15.6,ink)
    p:front(5,11,6,13,15.64,5,22,6,4)
    p:box(0,13,.5,16,14,15.5,0xb4e6cd)
    p:statueFigure(art,21,14,14)
    p:foot(8,8,17,16,.55)
end

local function window(p)
    local function band(a,b,l,r,d)
        local y,Y=(32-b)*height/32,(32-a)*height/32
        p:box(l,y,16,r,Y,16+d,shade)
        p:front(l,r,y,Y,16.04+d,l,a,r-l,b-a,1.15,21)
    end
    band(0,1,12,20,1)
    band(1,2,10,22,1)
    band(2,3,8,24,1)
    band(3,4,7,25,1)
    band(4,5,6,26,1)
    band(5,10,5,27,1)
    band(10,24,7,25,.8)
    for _,x in ipairs({5,25}) do band(10,24,x,x+2,1.5) end
    band(24,27,4,28,2.4)
    band(27,31,10,22,1.4)
end

function M.draw(m,g,obj)
    local p=P.at(m,g,obj.x,obj.z,obj.left,obj.top)
    if obj.key=="estate_column" then column(p,obj.h==4)
    elseif obj.key=="switch_statue" then statue(p,obj.art)
    elseif obj.key=="arched_window" then window(p) end
end

local caps={[0x2a1]=true,[0x2a2]=true,[0x2a3]=true,[0x2f3]=true,[0x2f4]=true,[0x331]=true,[0x332]=true}
-- The flat stamps include the front fascia and turns two rows north
-- of the joint. Trace the exposed edges after folding, at half-tile
-- resolution so exterior returns and full partitions share a contour.
local function trim(cells)
    local function present(x,z) return cells[z] and cells[z][x] end
    local lines={ink,shade,0xffb494}
    for z,row in pairs(cells) do
        for x,p in pairs(row) do
            local l,r,a,b=x*8-p.x*16,(x+1)*8-p.x*16,0,16
            local y=height+.04
            local function strip(u,v,U,V,c)
                p.m:solid(p:pt(u,y,v),p:pt(U,y,v),p:pt(U,y,V),p:pt(u,y,V),c,1.05)
            end
            for _,c in ipairs(lines) do
                if not present(x-1,z) then strip(l,a,l+1,b,c); l=l+1 end
                if not present(x+1,z) then strip(r-1,a,r,b,c); r=r-1 end
                if not present(x,z-1) then strip(l,a,r,a+1,c); a=a+1 end
                if not present(x,z+1) then strip(l,b-1,r,b,c); b=b-1 end
            end
            -- At an inside turn only the diagonal neighbour is absent.
            -- Continue both runs around the same three-pixel corner.
            for _,dz in ipairs({-1,1}) do
                local left=present(x-1,z) and not present(x-1,z+dz)
                local right=present(x+1,z) and not present(x+1,z+dz)
                if present(x,z+dz) and (left or right) then
                    for i,c in ipairs(lines) do
                        local v=dz==-1 and a or b-1
                        if left then
                            strip(l,v,l+i,v+1,c)
                            for j=i+1,3 do strip(l+j-1,v,l+j,v+1,lines[j]) end
                        end
                        if right then
                            strip(r-i,v,r,v+1,c)
                            for j=i+1,3 do strip(r-j,v,r-j+1,v+1,lines[j]) end
                        end
                        strip(left and l+3 or l,v,right and r-3 or r,v+1,rose)
                        if dz==-1 then a=a+1 else b=b-1 end
                    end
                end
            end
            strip(l,a,r,b,rose)
        end
    end
end

local function panel(p,l,r)
    local h=height
    p:box(l,0,0,r,h-8,1,shade)
    p:box(l,0,1,r,1,16.4,ink)
    p:box(l,1,1,r,11,16.3,wood)
    p:box(l,11,1,r,12,16.5,shade)
    p:box(l,12,1,r,h-9,16.01,cream)
    p:box(l,h-9,1,r,h-8,16.1,0xbda473)
    p:box(l,h-8,0,r,h-7,16.4,ink)
    p:box(l,h-7,0,r,h,16.6,shade)
    local u,v=p.g:sampleOr(0x2b2,p.u,p.v+2)
    P.at(p.m,p.g,p.x,p.z,u,v):front(l,r,0,12,16.54,l,3,r-l,13,1.13)
    p:foot(8,16,18,10,.34)
end

-- Corners sharing a header with the front courses start at the
-- folded back edge. A northbound return continues through the header.
local function starts(g,x,z)
    local id=g:mid(x,z)
    local prev=z>g.z0 and g:mid(x,z-1)
    if id==0x2dc then return true end
    -- A return entering from the north crosses the folded header.
    -- Only a new southbound branch loses its first two rows.
    if id==0x2f7 then return prev~=0x2ef end
    if id==0x2a0 or id==0x2a4 then return prev~=0x2e3 and prev~=0x2e4 end
    return (id==0x2f5 or id==0x2f6) and (prev==0x2eb or prev==0x2ec or prev==0x351 or prev==0x353)
end
function M.plan(m,g,paint,plain)
    local cells={}
    local function crown(p,l,r)
        local row=cells[p.z] or {}
        cells[p.z]=row
        for i=l,r-1,8 do row[p.x*2+i/8]=p end
    end
    local function side(p,l,r)
        p:box(l,0,0,r,height-8,16,wood)
        p:box(l,height-8,0,r,height,16,shade)
        crown(p,l,r)
        -- Name the support that actually received the wall. A folded
        -- header shares that support only once the return has been built.
        local x,z=p.x,p.z
        local c=g:at(x,z)
        if not c then return end
        c.wall,c.wallOwner,c.wallHeight=true,z,height/16
        if z>=g.z0+2 and starts(g,x,z-2) then
            -- A crossing return can occupy the second header row.
            for j=z-2,z-1 do
                local source=g:at(x,j)
                if not source.wall then source.wallOwner=z end
            end
        end
    end
    local function cover(x,z)
        local k=g.key(x,z)
        if paint[k]==nil then paint[k]=plain.base end
    end
    local function join(x,z,count,l,r)
        for j=z,z+count-1 do
            side(P.at(m,g,x,j),l,r)
            cover(x,j)
        end
    end
    for z=g.z0,g.z1 do
        for x=g.x0,g.x1 do
            local c=g:at(x,z)
            local id=c.mid
            if not c.void and not c.fringe then
                local obj=c.object
                if obj and obj.owner=="mansion.lua" and obj.x==x and obj.z==z then
                    M.draw(m,g,obj)
                    for i=obj.left,obj.left+obj.w-1 do
                        for j=obj.top,z do cover(i,j) end
                    end
                end
                -- Restore the unshaded floor for both exposed tiles and
                -- samples recovered beneath the furniture.
                local k=g.key(x,z)
                local sample=paint[k]
                local floor=type(sample)=="table" and (sample.mid or g:mid(sample[1],sample[2])) or id
                if floor==0x285 or floor==0x287 then paint[k]=plain[floor-1] or plain.base end
                -- Thin strips on the preceding floor row are the back
                -- edge of the painted lid. Turn only connected returns.
                if id==0x2ef and (g:mid(x,z-1)==0x2b0 or g:mid(x,z-1)==0x2b5) then
                    cover(x,z)
                elseif id==0x2ed or id==0x2ee or id==0x2ef or id==0x30c then
                    join(x,z,caps[g:mid(x,z+1)] and 3 or 1,0,16)
                elseif id==0x2e3 or id==0x32d or id==0x2e4 or id==0x32e then
                    local left=id==0x2e3 or id==0x32d
                    join(x,z,caps[g:mid(x,z+1)] and 3 or 1,left and 8 or 0,left and 16 or 8)
                elseif id>=0x29b and id<=0x29f or id==0x2db or id==0x2eb or id==0x2ec or id>=0x351 and id<=0x353
                    or id>=0x2e0 and id<=0x2e2 or id==0x357 or id==0x2b0 or id>=0x37b and id<=0x37d then
                    cover(x,z)
                elseif caps[id] then
                    local l,r=id==0x331 and 8 or 0,id==0x332 and 8 or 16
                    local p=P.at(m,g,x,z+2,x,z)
                    panel(p,l,r)
                    crown(p,l,r)
                    -- Fluted half columns flank intact outer returns.
                    if id==0x2a1 or id==0x2a3 then
                        local centre=id==0x2a1 and 3 or 13
                        p:shape(shaft,stone,{centre,11,16,scale={.56,(height-20)/16,.56}})
                        p:box(centre-3,0,16,centre+3,11,20,wood)
                        p:box(centre-3,height-10,16,centre+3,height-7,20,wood)
                    end
                    for j=z,z+2 do cover(x,j) end
                elseif id==0x2bd and g:mid(x,z-1)~=0x2b5 then
                    if g:mid(x,z+1)==0x350 then
                        side(P.at(m,g,x,z),0,16)
                    else
                        join(x,z,2,0,16)
                        local p=P.at(m,g,x,z+2,x,z)
                        panel(p,0,16)
                        crown(p,0,16)
                    end
                    for j=z,z+2 do cover(x,j) end
                elseif id==0x2b4 or id==0x2dc or id>=0x2f5 and id<=0x2f7 or id==0x2b5 and g:mid(x,z+1)~=0x2bd
                    or id==0x2a8 or id==0x2ac or id==0x2a0 or id==0x2a4 or id==0x335 or id==0x336 then
                    local left=id==0x2a8 or id==0x2a0 or id==0x335
                    local right=id==0x2ac or id==0x2a4 or id==0x336
                    if id==0x2b5 and g:mid(x,z+1)==0x2ef then
                        cover(x,z)
                    elseif not starts(g,x,z) and not starts(g,x,z-1) then
                        local l,r=left and 8 or 0,right and 8 or 16
                        side(P.at(m,g,x,z),l,r)
                    end
                    cover(x,z)
                end
            end
        end
    end
    trim(cells)
end
return M
