-- The field and catalogue share threshold ownership and the same
-- row-by-row silhouette. The walking surface includes rounded corners.
local D={}
local aprons={
    [0x2f7]={{0x2f6,0x2f7,0x306},{0x2fe,0x2ff,0x30e}},
    [0x2ce]={{0x2cd,0x2ce,0x2cf}},
    [0x322]={{0x330,0x331,0x322,0x332,0x333}},
}
-- Projecting planters displace the bottom of the visible wall.
function D.leaf(ink)
    return ink and ink>0 and math.floor(ink/256)%256>math.max(ink%256,math.floor(ink/65536))+15
end

-- The two doorside rows have a narrow crown, a widening body and a
-- dense lower band. Measure where the crown begins relative to the sill.
function D.plantings(g,b)
    if not b.split or b.blank or b.tail or not g.pixel then return end
    local front=b.z+b.d
    local roots,drop={},nil
    for x=b.x+1,b.x+b.w-2 do
        if math.abs(x-b.doorX)>=2 then
            local first,wide,total=nil,0,0
            for z=front-3,front-1 do
                local c=g:at(x,z)
                if c then
                    for y=0,15 do
                        local n=0
                        for i=0,15 do
                            -- The host may flatten the lower half of a plant into the wall.
                            if D.leaf(g:pixel(c.pair,c.mid,i,y)) then n=n+1 end
                        end
                        -- A separate roof band above the crown cannot
                        -- contribute to the continuous foliage run.
                        if n<2 then
                            first,wide,total=nil,0,0
                        else
                            first=first or (z-front)*16+y
                            if n>=12 then wide=wide+1 end
                            total=total+n
                        end
                    end
                end
            end
            if first and first<=-24 and wide>=16 and total>=320 then
                local offset=math.max(0,-first-27)
                if offset<=16 and (not drop or offset==drop) then
                    drop=offset
                    roots[#roots+1]=x
                end
            end
        end
    end
    if #roots>=2 and roots[1]<b.doorX and roots[#roots]>b.doorX then return roots,drop end
end
local function dirtApproach(g,left,right,z)
    for i=left,right do
        local id=i==left and 0xd3 or i==right and 0xd5 or 0xd4
        if g:mid(i,z-1)~=id or g:blocked(i,z) then return false end
    end
    return true
end

-- A roof may start halfway down the landing, a row before the first
-- full roof tile. Count the warp lanes and include both stair cheeks.
-- Leave steps with plain paving or a narrower dirt path intact.
function D.rearLanding(g,back)
    local z=back.z-1
    local x=back.x+math.floor(back.w/2)
    if g:behavior(x,z)~=0x65 then return end
    local left,right=x-1,x+1
    while left>=back.x and g:behavior(left,z)==0x65 do left=left-1 end
    while right<back.x+back.w and g:behavior(right,z)==0x65 do right=right+1 end
    if left<back.x or right>=back.x+back.w then return end
    if not dirtApproach(g,left,right,z) then return end
    local sill={left,right}
    for i=left,right do g:at(i,z).rearSill=sill end
end

-- A roof can also share its rear course with a walkable approach.
function D.rearPath(m,g,x,z,sill)
    local left,right
    if sill then left,right=unpack(sill)
    else
        local id=g:mid(x,z-1)
        if id<0xd3 or id>0xd5 then return end
        left=x-(id-0xd3)
        right=left+2
        if not dirtApproach(g,left,right,z) then return end
    end
    -- Only the upper eight pixels contain the dirt and sill. Repeat
    -- the sill surface to fill the space vacated by the painted roof.
    -- The outermost pixel of each end tile belongs to the roof trim.
    -- Keep that column on plain grass for the full depth of the tile.
    local start,width=x,1
    if x==left or x==right then
        local u,v=g:swatch(7,1)
        width=15/16
        m:floor(x==left and x or x+width,z,1/16,1,0,u,v)
        if x==left then start=x+1/16 end
    end
    m:floor(start,z,width,.5,0,start,z)
    for j=8,14,2 do m:floor(start,z+j/16,width,2/16,0,start,z+6/16) end
    return true
end

function D.find(g,b)
    if b.blank or b.tail then return end
    local z=b.z+b.d
    local pattern=aprons[g:mid(b.doorX,z)]
    if not pattern then return end
    local w,h=#pattern[1],#pattern
    local x=b.doorX-math.floor(w/2)
    for j,row in ipairs(pattern) do for i,id in ipairs(row) do
        if g:mid(x+i-1,z+j-1)~=id then return end
    end end
    return x,w,h
end
function D.outline(width,h,mark)
    local last,rows={},{}
    for j=0,h*16-1 do
        local l,r=0,width
        while l<r and not mark(l,j) do l=l+1 end
        while r>l and not mark(r-1,j) do r=r-1 end
        if l==r then break end
        if j==0 and r-l<width*.72 then return end
        rows[#rows+1]={l,r}
        for i=l,r-1 do last[math.floor(i/16)]=j end
    end
    if not rows[3] then return end
    return rows,last
end
return D
