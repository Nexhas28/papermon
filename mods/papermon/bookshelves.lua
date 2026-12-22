-- Build from a single native lid/front rectangle. Different rooms supply
-- wallpaper, placement depth and palette. The join and geometry live here.
local _,module=...
local P,Mesh,R=module("parts"),module("mesh"),module("relief")
local B={}

-- A flat lid can carry only as many rows as its projected depth.
-- Continue the remaining artwork down the face at the same pixel pitch.
local function lid(rows,limit)
    local count=math.min(rows,math.floor(limit*Mesh.indoorDepth))
    return count/Mesh.indoorDepth,count
end

-- Only the two posts extend into row 11. The whole lid folds along
-- one edge, including the shallow version against a partition.
local rise,pitch=Mesh.indoorRise,1/Mesh.indoorDepth
local rails={[5]=true,[6]=true}
local backingOnly={[1]=true,[4]=true,[5]=true,[6]=true}
local trim={[1]=true,[3]=true,[4]=true,[5]=true,[6]=true}
local function greenCase(p,partition)
    local depth,rows=lid(8,partition and 8 or 11.5)
    local front=partition and 8 or depth+.08
    local back,inset=front-depth,front-pitch
    local fold=11+rows
    local function level(row) return (40-row)/rise end
    local h=level(fold)
    for _,x in ipairs({1,27}) do
        p.m:box(p:pt(x,0,back),p:pt(x+4,h,front),0x50854e,nil,rails)
        p:top(x,x+4,back,back+pitch,h,x,11,4,1,1.02,21)
        local start=partition and fold or 39
        p:front(x,x+4,0,level(start),front,x,start,4,40-start,1.12,21)
    end
    p.m:box(p:pt(5,level(39),back+pitch),p:pt(27,h,partition and inset or front),0x52526b,nil,backingOnly)
    p:top(1,31,back+pitch,front,h,1,12,30,fold-12,1.02,21)
    if not partition then
        -- Keep the uprights, rails and book spines on one continuous face.
        p:front(1,31,level(39),h,front,1,fold,30,39-fold,1.12,21)
        p:foot(16,(back+front)/2,30,depth,.46)
        return
    end
    local function board(row,stop)
        p.m:box(p:pt(5,level(stop),inset),p:pt(27,level(row),front),0x39394d,nil,trim)
        p:front(5,27,level(stop),level(row),front,5,row,22,stop-row,1.12,21)
    end
    board(fold,24)
    board(29,31)
    board(36,39)
    -- The leaning spines cross several columns. Recess each whole row
    -- by one projected pixel and spend that pixel on the shelf below.
    for _,row in ipairs({24,31}) do
        local low,high=level(row+5),level(row+1)
        p:front(5,27,low,high,inset,5,row,22,4,1.12,21)
        p:top(5,27,inset,front,low,5,row+4,22,1,1.02,21)
        p.m:solid(p:pt(5,level(row),inset),p:pt(27,level(row),inset),
            p:pt(27,high,inset),p:pt(5,high,inset),0x39394d,nil,true)
    end
    p:foot(16,(back+front)/2,30,depth,.46)
end

-- Burgled house: ransacked storage. MB_BURGLARY (0xA2) debris blocks a
-- ransacked case's painted foot row. That collision is not part of the
-- case, so stand it on the same wall row as the intact stamp.
local burglary=0xa2
function B.standing(g,x,z,width)
    for i=x,x+width-1 do
        local c=g:at(i,z+1)
        if not c or c.beh~=burglary or c.coll==0 then return P.wallRow(g,x,z,width) end
    end
    for i=x,x+width-1 do
        local head=g:at(i,z-1)
        if head then head.fixtureRow=z end
    end
    return z
end

function B.draw(m,g,obj)
    local x,z=obj.left,obj.top
    if obj.key=="office_bookshelf" then return greenCase(P.at(m,g,x,z+2,x,z),true) end
    local inset,first,width,height=unpack(obj.art)
    local stop=first+height
    local library=obj.root=="lab_bookshelf"
    local free=obj.key=="lab_bookshelf" and first==9
    local foot=z+((free or obj.h==2) and 1 or 2)
    -- In the Center the counter occupies the next row. Use the same
    -- front and cap, with the case recessed into its wall alcove.
    if obj.key=="clinic_shelf" then foot=z+1 end
    if foot==z+2 then foot=B.standing(g,x,z+1,obj.w) end
    if obj.root=="bookshelf" and width==30 and first==11 and stop==40 then
        return greenCase(P.at(m,g,x,foot,x,z))
    end
    local step=library and 16 or width
    local p=P.at(m,g,x,foot,x,z)
    local clearance=1/rise
    for i=0,width-1,step do
        local u=x+i/16
        local fold=R.fold(g,u*16+3,z*16,step-6,first+1,math.min(first+13,stop-2))
            or first+(library and 9 or 11)
        local depth,rows=lid(fold-first,free and 15.75 or 11.5)
        fold=first+rows
        local back=free and (16-depth)/2 or .08
        local function strip(l,r,skip)
            p:foldedBox(l,back+skip*pitch,r-l,depth-skip*pitch,(stop-fold)/rise,
                l,first+skip,fold,stop-1,0x52526b,nil,clearance)
        end
        local shoulder=obj.root=="narrow_bookshelf"
        if shoulder then
            -- The two steps at the back contain wallpaper on both sides.
            strip(0,1,2)
            strip(1,2,1)
            strip(2,14,0)
            strip(14,15,1)
            strip(15,16,2)
        else strip(inset+i,inset+i+step,0) end
        if i==0 then p:caseFeet(obj.art,back+(shoulder and 2*pitch or 0),back+depth,clearance,0x52526b) end
        p:foot(inset+i+step/2,back+depth/2,step,depth,.46)
    end
end

-- Wall and floor recovery belong to the placement, not the model.
local backing={
    [0x2ed]=0x282,[0x6b]=0x281,[0x2cd]=0x282,[0xae]=0x111,[0x300]=0x111,
    [0x2a8]=0x298,[0x2fa]=0x2d8,[0x298]=0x288,[0x323]=0x287,
    -- Burgled house: the ransacked case stands on the shaded boards.
    [0x285]=0x111
}
function B.prepare(g,obj,fill)
    local x,z,w=obj.left,obj.top,obj.w
    local first=obj.art[2]
    if obj.key=="office_bookshelf" then
        for i=x,x+w-1 do
            g.panel[g.key(i,z)]=0x289
            g.panel[g.key(i,z+1)]=0x291
        end
        fill(x,z+2,w,1,backing[obj.mid])
    elseif obj.h==2 then
        -- These cases start on the lower wallpaper row. Their feet
        -- occupy a blocked floor cell, not a third wall row.
        local ship=obj.key=="cabin_bookcase"
        for i=x,x+w-1 do
            if ship then g.panel[g.key(i,z)]=0x2fb
            else g:at(i,z).artCrop={i,z,1,first/16} end
        end
        fill(x,z+1,w,1,ship and 0x2fc or 0x296)
    elseif obj.key=="lab_bookshelf" and first==9 then
        fill(x,z,w,3,0x289)
    else
        local donor=obj.mid==0x73 and obj.key=="bookcase" and 0x79 or backing[g:mid(x,z)]
        for i=x,x+w-1 do
            local top,lower=g:at(i,z),g:at(i,z+1)
            top.artCrop={i,z,1,first/16}
            lower.artCrop={i,z+(first-1)/16,1,1/16}
        end
        if obj.h==3 then fill(x,z+2,w,1,donor) end
    end
end
return B
