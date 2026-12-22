-- Pixel bounds relative to the matched rectangle. Keep the furniture and
-- anything resting on it, leaving the backing, cast shadow and floor out.
local function feet(width,height,rows,inset,leg)
    return {{height-rows,height,inset,inset+leg},{height-rows,height,width-inset-leg,width-inset}}
end

-- The grey outside a post and between the feet is a cast shadow.
-- At a turn the upright arm continues through the entire foot row.
local function counterEnd(mask,y,l,r,arm)
    local left,right=arm=="left",arm=="right"
    mask[#mask+1]={y-6,y-1,left and l or l+1,right and r or r-1}
    mask[#mask+1]={y-1,y,left and l or l+2,left and l+16 or l+5}
    mask[#mask+1]={y-1,y,right and r-16 or r-5,right and r or r-2}
end

-- The steel legs end in a narrower two-pixel sole. Silph and Rocket
-- desks put their outlines at the very edge of the source rectangle.
local function writingDesk(width,top,bottom,towers,inset)
    local height=bottom-top
    local l=inset or 1
    local r=width-l
    local mask={{height-5,height-1,l,l+4},{height-5,height-1,r-4,r},
        {height-1,height,l+1,l+3},{height-1,height,r-3,r-1}}
    if towers then
        mask[#mask+1]={0,6,24,24+towers*8}
        mask[#mask+1]={3,6,8,23}
    elseif top==10 then
        -- Clipboard projects two pixels above the worktop.
        mask[#mask+1]={0,2,2,14}
    elseif top==-4 or top==12 then
        mask[#mask+1]={0,1,1,width-1}
    end
    return {0,top,width,height,mask}
end

local function meetingTable(width,top)
    local mask={}
    for i=0,12 do mask[#mask+1]={i,i+1,13-i,width-13+i} end
    for i=0,7 do mask[#mask+1]={43+i,44+i,5+i,width-5-i} end
    for x=16,width-16,16 do mask[#mask+1]={51,53,x-3,x+3} end
    return {0,top,width,53,mask}
end

local function chair(obj)
    if obj.back=="north" then
        return {2,0,12,16,{{0,1,1,11},{5,7,1,11},{14,15,0,3},{14,15,9,12},{15,16,1,2},{15,16,10,11}}}
    end
    local right,cafe=obj.back=="right",obj.finish=="red"
    local mask
    if cafe then
        mask=feet(12,16,2,0,3)
        mask[#mask+1]={0,1,1,3}
        mask[#mask+1]={1,5,0,4}
        mask[#mask+1]={5,6,0,11}
    else
        mask={{0,1,1,4},{1,4,0,5},{4,5,0,11},{10,11,1,12},{11,13,2,12},{14,15,2,5},{15,16,3,4}}
        -- A tipped chair covers one toe of its upright neighbour.
        if obj.owner=="burglary.lua" and not right then
            mask[#mask+1]={13,14,2,8}
        else
            mask[#mask+1]={13,14,2,12}
            mask[#mask+1]={14,15,9,12}
            mask[#mask+1]={15,16,10,11}
        end
    end
    if right then
        for _,span in ipairs(mask) do span[3],span[4]=12-span[4],12-span[3] end
    end
    return {cafe and 2 or right and 4 or 0,0,12,16,mask}
end

local function computerDesk(top,empty)
    local height=empty and 19 or 26
    local mask={{height-6,height-4,1,31},{height-4,height-1,1,5},
        {height-1,height,2,4},{height-4,height,20,31}}
    if empty then mask[#mask+1]={0,1,1,31}
    else
        mask[#mask+1]={0,7,16,24}
        mask[#mask+1]={3,7,0,15}
    end
    return {0,top,32,height,mask}
end
local function terminal(width,height)
    local mask={{0,1,2,8},{1,4,2,15}}
    for x=0,width-1,16 do
        mask[#mask+1]={height-6,height-4,x+1,x+15}
        for _,a in ipairs({x+1,x+11}) do
            mask[#mask+1]={height-4,height-1,a,a+4}
            mask[#mask+1]={height-1,height,a+1,a+3}
        end
    end
    return {0,1,width,height,mask}
end
local fixed={
    lab_desk=computerDesk(14),
    cottage_desk=computerDesk(14),
    safari_desk=computerDesk(6),
    pickup_desk=computerDesk(5,true),
    display_desk=writingDesk(48,6,32,2),
    office_desk=writingDesk(48,6,40,1),
    rocket_computer_desk=writingDesk(32,0,40,nil,0),
    workstation=terminal(32,55),
    terminal=terminal(16,39),
    reading_table=meetingTable(64,10),
    conference_table=meetingTable(80,-6),
    lab_table={0,3,48,25,{{21,24,1,6},{21,24,42,47},{24,25,2,5},{24,25,43,46}}},
    school_table=writingDesk(48,-4,40),
    sofa={0,9,48,23,{{0,1,4,44},{1,2,3,45},{2,6,2,46},{6,7,1,47},{21,23,1,6},{21,23,42,47}}},
    club_sofa={0,8,32,24,{{0,1,11,21},{1,2,8,24},{2,3,4,28},{3,4,2,30},{4,6,1,31},
        {22,23,1,5},{22,23,27,31},{23,24,2,4},{23,24,28,30}}},
    lab_machine={0,9,32,39,{{0,1,12,20},{1,2,9,23},{2,3,7,25},{3,4,6,26},{4,5,5,27},{5,6,4,28},
        {6,8,3,29},{8,18,2,30},{26,30,1,31},{30,32,2,30},{32,33,1,31}}},
}

return function(obj,g)
    local key,id=obj.key,obj.mid
    local w,h=obj.w*16,obj.h*16
    if key=="club_table" then
        return {0,0,w,32,{{0,1,1,w-1},{27,29,1,w-1},{29,31,2,6},{29,31,w-6,w-2},
            {31,32,3,5},{31,32,w-5,w-3}}}
    end
    if key=="galley_plate" or key=="island_plates" then
        local n,mask=key=="island_plates" and 2 or 1,{}
        for i=0,n-1 do
            local b=i*8
            mask[#mask+1]={b,b+1,2,9}
            mask[#mask+1]={b+1,b+2,1,10}
            mask[#mask+1]={b+6,b+7,1,10}
            mask[#mask+1]={b+7,b+8,2,9}
        end
        return {4,0,11,n*8,mask}
    elseif key=="galley_fittings" then
        local a=id==0x2eb and 8 or 0
        local b=8-a
        return {1,2,15,14,{{0,2,a+1,a+6},{2,5,a,a+7},{5,6,a+1,a+6},{6,8,0,0},
            {8,10,b+1,b+6},{10,13,b,b+7},{13,14,b+1,b+6}}}
    end
    if obj.root=="book_stack" then return {0,0,16,16,"ink"} end
    if key=="club_side_sofa" then
        local mask={{0,1,1,5},{1,3,0,6},{3,4,0,14},{4,5,0,15},{29,30,1,15},{30,31,2,4},{30,31,12,14}}
        if obj.back=="right" then
            for _,span in ipairs(mask) do span[3],span[4]=16-span[4],16-span[3] end
        end
        return {0,1,16,31,mask}
    end
    if obj.root=="wall_sofa" then
        if obj.finish=="orange" then
            return {0,9,w,23,{{0,1,4,w-4},{1,2,3,w-3},{2,6,2,w-2},{6,7,1,w-1},
                {20,21,1,w-1},{21,22,1,6},{21,22,w-6,w-1},{22,23,2,5},{22,23,w-5,w-2}}}
        end
        return {0,9,w,23,{{0,1,2,w-2},{1,2,1,w-1},{21,22,1,5},{21,22,w-5,w-1},{22,23,2,4},{22,23,w-4,w-2}}}
    end
    if key=="desk" then
        local plain=g and g:mid(obj.x+1,obj.z)==0x86
        return {0,11,32,37,{{0,1,4,12},{1,2,2,14},{2,10,1,15},{23,25,1,31},
            {25,29,1,13},{25,29,plain and 27 or 20,31},{29,37,3,13}}}
    elseif key=="office_table" then
        return writingDesk(w,id==0x396 and 10 or 12,h-8,nil,0)
    elseif key=="metal_table" then
        return {0,3,w,h-12,feet(w,h-12,3,1,5)}
    elseif key=="striped_table" then
        return writingDesk(w,id==0x2e8 and -4 or 4,h)
    elseif obj.root=="chair" then
        return chair(obj)
    elseif key=="woven" then
        local inset=w<h and 8 or 0
        return {inset,5,w-inset,h-5,feet(w-inset,h-5,4,1,4)}
    elseif key=="island" then
        return {1,13,30,h-13,feet(30,h-13,1,1,2)}
    elseif key=="corner_counter" then
        local mask={{0,1,1,w-1},{20,h-2,w-16,w}}
        counterEnd(mask,20,0,w,"right")
        counterEnd(mask,h+4,w-16,w)
        return {0,-4,w,h+4,mask}
    elseif key=="wall_counter" then
        local mask={{0,h-12,0,16},{h-12,h-11,0,w-1}}
        counterEnd(mask,h+8,0,w)
        return {0,-8,w,h+8,mask}
    elseif key=="straight_counter" then
        local mask={}
        counterEnd(mask,h+8,0,w)
        return {0,-8,w,h+8,mask}
    elseif key=="path_left" or key=="path_right" then
        local x=key=="path_left" and 0 or w-16
        local mask={{0,1,1,w-1},{20,h-16,x,x+16},{h-16,h-15,x==0 and 0 or 1,x==0 and w-1 or w}}
        counterEnd(mask,20,0,w,x==0 and "left" or "right")
        counterEnd(mask,h+4,0,w)
        return {0,-4,w,h+4,mask}
    elseif key=="house_counter" then
        local mask={}
        counterEnd(mask,20,0,w)
        local left=g:mid(obj.x,obj.z-1)==0x29c
        local right=g:mid(obj.x+obj.w-1,obj.z-1)==0x29e
        mask[#mask+1]={0,1,left and 0 or 1,right and w or w-1}
        return {0,-4,w,20,mask}
    elseif key=="console" then
        -- Both versions share the television, but the controllers and leads differ.
        if g and g:mid(obj.x,obj.z+1)==0x28e then
            return {0,13,16,42,{{0,1,3,13},{1,2,2,14},{26,28,0,0},{28,29,2,14},{29,36,1,15},
                {36,37,2,14},{37,38,12,13},{38,40,1,8},{38,40,11,13},{40,41,1,12},{41,42,1,8}}}
        end
        return {0,13,16,43,{{0,1,3,13},{1,2,2,14},{26,28,0,0},{28,29,4,12},{29,30,3,13},
            {30,38,2,14},{38,39,1,14},{39,40,0,13},{40,41,0,12},{41,42,0,8},{42,43,1,7}}}
    end
    return fixed[key]
end
