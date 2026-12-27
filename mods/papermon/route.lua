-- Crystal's Johto tileset uses 4x4 blocks of eight-pixel tiles. Recover
-- shapes from those tiles, keeping UVs on the live, time-coloured map.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local R={}

-- Sample just the four leaf colours. A whole sprite stretched over
-- each sloping face would repeat the sky gaps and break the outline.
local leaf={{1,0},{0,0},{2,1},{10,0}}
local crown={2,3,4,3,2,1,2,1}
local shade={3,4,4,3,3,2,3,2}
local outline={4,4,4,4,4,4,4,4}
local profile={{-1,2},{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1}}
local function ring(p,y,r,z,offset)
    local points={}
    for i,c in ipairs(profile) do points[i]=p:pt((offset or 8)+c[1]*r/2,y,z+c[2]*r/2) end
    return points
end
local function skirt(p,a,b,tones)
    for i=1,8 do
        local j=i%8+1
        local swatch=leaf[tones[i]]
        p:plane(a[i],a[j],b[j],b[i],swatch[1]+.5,swatch[2]+.5,0,0,1)
    end
end
local function cap(p,tip)
    for i=2,6,2 do p:plane(tip[1],tip[i+2],tip[i+1],tip[i],1.5,.5,0,0,1) end
end
-- Four points across each of six rounded sprays. Keep the valleys full
-- enough that the next tier can emerge from beneath the previous one.
local function tree(p,tall,segments)
    segments=segments or 24
    local z=tall and 23 or 8
    local h=tall and 36 or 22
    local phase=(p.x*7+p.z*3)%5
    local function point(x,y,d)
        -- Share one sprite across the crown. Give depth less weight
        -- than the field projection so front-facing tips retain their
        -- markings. Stop above the grass at the foot of the sprite.
        local u=math.max(.5,math.min(15.5,8+x))
        local row=(h-y)*(tall and .75 or .64)+math.abs(d)*(tall and .52 or .40)
        local v=math.min(tall and 26.5 or 12.5,.5+row)
        return {p:pt(8+x,y,z+d),p.u+u/16,p.v+v/16}
    end
    local region={p.u,p.v,p.u+1,p.v+(tall and 2 or 1)}
    local function band(a,b,light)
        p.m:artBand(a,b,light,region)
    end
    local turn=math.pi/6+(phase-2)*.045
    local function whorl(y,r,droop)
        local points={}
        for i=1,segments do
            local angle=i*2*math.pi/segments+turn
            local lobe=.5+.5*math.cos(i*math.pi/2)
            local length=r*(1-(1-lobe)*.13)
            -- Offset the smaller needle tips between the main sprays.
            local dip=droop*(lobe+.36*((i+1)%2))*(1-(i+phase)%3*.1)
            points[i]=point(length*math.sin(angle),y-dip,length*.82*math.cos(angle))
        end
        return points
    end
    local top=point((phase-2)*.14,h,0)
    local neck=whorl(h-3,1.8,.4)
    for i=1,segments do
        local a,b=neck[i%segments+1],neck[i]
        p.m:tri(top[1],a[1],b[1],top[2],top[3],a[2],a[3],b[2],b[3],1)
    end
    local function layer(y,r)
        local shoulder=whorl(y+2.7,r*.82,.42)
        local spray=whorl(y+1,r*.97,.56)
        local fringe=whorl(y,r,2.05)
        local under=whorl(y-.6,r*.70,.56)
        band(neck,shoulder,1.08)
        band(shoulder,spray,1.14)
        band(spray,fringe,.84)
        band(fringe,under,.61)
        neck=under
        turn=turn+(y%2==0 and .12 or -.12)
    end
    if tall then
        layer(29,3.55)
        layer(22,5.55)
        layer(15,6.9)
    else
        layer(15,4.9)
    end
    layer(8,tall and 8 or 7.65)
    local trunk=whorl(5,1.5,0)
    band(neck,trunk,.48)
    local roots=whorl(0,2.25,0)
    for i=1,segments do
        local j=i%segments+1
        p:plane(trunk[i][1],trunk[j][1],roots[j][1],roots[i][1],7.5,.5,0,0,i%3==0 and .7 or 1)
    end
end

-- Wrap painted fronts around a shallow solid with a distinct top edge.
local function case(p,x,X,y,Y,z,Z,u,v,w,h,top)
    local a,b,c,d=p:pt(x,Y,z),p:pt(X,Y,z),p:pt(X,Y,Z),p:pt(x,Y,Z)
    local e,f,g,k=p:pt(x,y,z),p:pt(X,y,z),p:pt(X,y,Z),p:pt(x,y,Z)
    p:plane(a,b,c,d,u,v,w,top or 1,1)
    p:plane(d,c,g,k,u,v,w,h,1)
    p:plane(b,a,e,f,u,v,w,h,.84)
    p:plane(a,d,k,e,u,v,1,h,.86)
    p:plane(c,b,f,g,u+w-1,v,1,h,.86)
    p:plane(k,g,f,e,u,v+h-1,w,1,.65)
end
local function sapling(p)
    case(p,6,10,0,11,7,10,6,10,4,5)
    for i=0,1 do
        local x,y=4.5+7*i,7+i*2
        local a,b=ring(p,y+8,2,8,x),ring(p,y+5,4.5,8,x)
        local c,d=ring(p,y+2,4.5,8,x),ring(p,y,2,8,x)
        cap(p,a)
        skirt(p,a,b,crown)
        skirt(p,b,c,shade)
        skirt(p,c,d,outline)
        skirt(p,d,ring(p,y-1,1,8,7+i*2),outline)
    end
end
local function sign(p)
    local ink,grey,silver,white={2.5,1.5},{1.5,1.5},{4.5,4.5},{.5,.5}
    for _,x in ipairs({2,14}) do
        local foot=ring(p,0,1.8,8,x)
        local base=ring(p,1.2,1.4,8,x)
        local post=ring(p,6,1.15,8,x)
        for i=1,8 do
            local j=i%8+1
            local c=i==1 and silver or ink
            p:plane(post[i],post[j],base[j],base[i],c[1],c[2],0,0,1)
            p:plane(base[i],base[j],foot[j],foot[i],ink[1],ink[2],0,0,1)
        end
    end
    -- Square 16-pixel frame with a raised lip around the message.
    local previous
    local function rim(inset,z,c,highlight)
        local x,X,y,Y=inset,16-inset,4+inset,20-inset
        local edge={p:pt(x,Y,z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(x,y,z)}
        if previous then
            for i=1,4 do
                local j=i%4+1
                local tone=i==1 and highlight or c
                p:plane(previous[i],previous[j],edge[j],edge[i],tone[1],tone[2],0,0,1)
            end
        end
        previous=edge
        return edge
    end
    local back=rim(0,6.6)
    p:plane(back[4],back[3],back[2],back[1],grey[1],grey[2],0,0,1)
    rim(0,9,ink,grey)
    rim(.85,9.85,grey,white)
    rim(1.9,9.85,silver,white)
    rim(3,9.25,ink)
    p:front(3,13,7,17,9.25,3,4,10,7,1)
end

-- Project each stone's eight rows once across the crest and sloping
-- face. Keep the original bed visible in the gaps and around bends.
local function ledge(p,u,v,stone,bare)
    if not bare then p:top(u,u+8,v,v+8,0,u,v,8,8,.64) end
    local phase=(p.x*2+u/8+3*(p.z*2+v/8))%5
    local h=3.7+phase*.34
    local left=stone and stone[1] or p.u+u/16
    local top=stone and stone[2] or p.v+v/16
    local region={left,top,left+.5,top+.5}
    local function contour(y,r,shift)
        local points={}
        for i,c in ipairs(profile) do
            local x,z=c[1]/2,c[2]/2
            local k=r*(1-.04*((i+phase)%3))
            local height=y+shift*(.35*x-.35*z)
            local depth=4+z*k-shift*.55
            local pos=p:pt(u+4+x*k+shift*(phase-2)*.34,height,v+depth)
            -- Keep the bright upper edge on the visible side of the ridge.
            local row=math.max(.5,8-(8-depth)*.56-height*4.2/h)
            points[i]={pos,left+(4+k*x)/16,top+row/16}
        end
        return points
    end
    local crest=contour(h,2.95,1)
    local shoulder=contour(h*.74,3.75,.2)
    local foot=contour(0,4,0)
    for i=2,7 do
        local a,b,c=crest[1],crest[i+1],crest[i]
        p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],1,nil,nil,region)
    end
    p.m:artBand(crest,shoulder,1,region)
    p.m:artBand(shoulder,foot,.79,region)
end
local function gate(p)
    case(p,0,64,0,38,2,30,0,0,64,32)
    case(p,16,32,0,19,30,32,16,16,16,16)
    case(p,40,56,19,29,30,31,40,8,16,8)
    -- Banded eaves, overlapping courses and ridge cap.
    case(p,-1,65,37,39,0,32,3,0,1,1)
    case(p,-1,65,39,41,0,32,1,0,1,1)
    for i=0,3 do
        local z,Z=4*i,32-4*i
        local y=41+2*i
        case(p,0,64,y,y+2,z,Z,6,0,1,1)
        for x=1,61,4 do
            case(p,x,x+3,y+2,y+2.5,z,Z,1,0,1,1)
        end
    end
    case(p,-1,65,49,51,14,18,3,0,1,1)
end

local function grass(p,x,z,light)
    -- Raise the two banks of leaves, keeping the centre cleft on the ground.
    p:top(x,x+8,z,z+8,0,x,z,8,8,light or .75)
    for i=0,1 do
        local a=x+4*i
        local b=a+4
        local peak=a+2
        p:plane(p:pt(a,0,z),p:pt(peak,1.75,z),p:pt(peak,1.75,z+8),p:pt(a,0,z+8),a,z,2,8,1)
        p:plane(p:pt(peak,1.75,z),p:pt(b,0,z),p:pt(b,0,z+8),p:pt(peak,1.75,z+8),peak,z,2,8,1)
    end
end

-- Also used to isolate real field geometry in the Crystal catalogue.
R.fixtures={tree=tree,sign=sign,sapling=sapling,gate=gate,grass=grass,ledge=ledge}

function R.build(image,map)
    local m=Mesh.new(image)
    local tiles=map.tileset.blocks
    local rows={}
    local function block(x,z)
        return tiles[map:blockId(math.floor(x/2),math.floor(z/2))+1]
    end
    local function tile(x,z)
        return block(x,z)[1+x%2*2+z%2*8]
    end
    local w,h=map.widthCells,map.heightCells
    local lawn,stone
    for z=0,h-1 do
        for x=0,w-1 do
            if not lawn and tile(x,z)==5 then lawn=Parts.at(m,nil,0,0,x,z) end
            -- A whole sunlit rock straddles the seam between two run
            -- tiles. Reuse that live swatch around bends and at ends.
            if not stone then
                local cells=block(x,z)
                for j=0,1 do
                    local i=1+2*(x%2)+8*(z%2)+4*j
                    if cells[i]==76 and cells[i+1]==76 then stone={x+.25,z+j*.5} end
                end
            end
            if lawn and stone then break end
        end
        if lawn and stone then break end
    end
    if not lawn then return end
    local function recover(x,z,width,height,light)
        lawn.x,lawn.z=x,z
        for v=0,height-8,8 do
            for u=0,width-8,8 do lawn:top(u,u+8,v,v+8,0,0,0,8,8,light or 1) end
        end
    end
    local props,covered={},{}
    for z=1,h do props[z]={} end
    local function add(row,p,build,tall)
        table.insert(props[row],{p,build,tall})
    end
    for z=0,h-1 do
        for x=0,w-1 do
            if not covered[z*w+x] then
                local id=tile(x,z)
                local p=Parts.at(m,nil,x,z)
                local key=z+1
                if id==30 then
                    local tall=z+1<h and tile(x,z+1)==46
                    recover(x,z,16,tall and 32 or 16,.87)
                    if tall then key=z+2; covered[(z+1)*w+x]=true end
                    add(math.min(h,key),p,tree,tall)
                elseif id==16 and map.id=="NEW_BARK_TOWN" then
                    -- Roof runs vary in width. Include the full facade so its
                    -- left edge (also tile 26) cannot spawn a Route 29 gate.
                    local right=x+1
                    while right<w and tile(right,z)==17 do right=right+1 end
                    local depth=z+1<h and tile(x,z+1)==13 and 4 or 2
                    if right==x+1 or z+depth>h or tile(x,z+depth/2)~=26 then return end
                    local width=(right-x)*16
                    recover(x,z,width,depth*16,.85)
                    add(z+depth,p,module("crystal").building,{width=width,height=depth*16})
                    for j=z,z+depth-1 do
                        for i=x,right-1 do covered[j*w+i]=true end
                    end
                elseif id==26 then
                    if map.id~="ROUTE_29" then return end
                    recover(x,z,64,32,.72)
                    add(math.min(h,z+2),p,gate)
                    for j=0,1 do
                        for i=0,3 do
                            if x+i<w and z+j<h then covered[(z+j)*w+x+i]=true end
                        end
                    end
                elseif id==19 then
                    recover(x,z,16,16)
                    add(key,p,sapling)
                elseif id==78 then
                    recover(x,z,16,16)
                    add(key,p,sign)
                else
                    local cells=block(x,z)
                    for j=0,1 do
                        for i=0,1 do
                            local t=cells[1+2*(x%2)+i+8*(z%2)+4*j]
                            local u,v=i*8,j*8
                            if t==4 then
                                grass(p,u,v)
                            elseif t==59 or t==61 or (t>=75 and t<=77) then
                                ledge(p,u,v,stone)
                            else
                                p:top(u,u+8,v,v+8,0,u,v,8,8,1)
                            end
                        end
                    end
                end
            end
        end
    end
    local ground=#m.indices
    for z=1,h do
        for _,item in ipairs(props[z]) do item[2](item[1],item[3]) end
        rows[z]=#m.indices
    end
    return m,ground,rows
end

-- Reuse one patch for the unbounded forest outside the connected maps.
R.patch=6
-- Each cell is one 1x2 ground quad and tree, recorded as {x,z,start,count}
-- so the forest can leave out cells under a connected map.
function R.surround(image,map,neighbors)
    local m=Mesh.new(image)
    local cells={}
    for i,id in ipairs(map.blocks) do
        if id==map.borderBlock then
            local u,v=(i-1)%map.width*2,math.floor((i-1)/map.width)*2
            for z=0,R.patch-1,2 do
                for x=0,R.patch-1 do
                    local first=#m.indices
                    local p=Parts.at(m,nil,x,z,u,v)
                    p:top(0,16,0,32,0,.5,.5,0,0,.8)
                    tree(p,true)
                    cells[#cells+1]={x,z,first+1,#m.indices-first}
                end
            end
            break
        end
    end
    local edges={{mesh=m:upload(),cells=cells}}
    for i,nb in ipairs(neighbors) do
        local width,height=nb.image:getDimensions()
        local mesh=Mesh.new(nb.image)
        Parts.at(mesh,nil,nb.ox/16,nb.oy/16,0,0):top(0,width,0,height,0,0,0,width,height,1)
        edges[i+1]={mesh=mesh:upload(),id=nb.id,x=nb.ox,z=nb.oy}
    end
    return edges
end
return R
