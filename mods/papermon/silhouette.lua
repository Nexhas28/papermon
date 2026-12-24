-- Resolve a sprite against its native upper layer. The supplied bounds
-- select a region, not a silhouette. This works over different walls and
-- floors, and can trace protrusions into adjacent cells without claiming
-- disconnected objects there.
local sheets=setmetatable({},{__mode="k"})
return function(g,obj,bounds)
    local x0,y0,w,h,mode=unpack(bounds)
    if not g.foreground then return {x0,y0,w,h} end
    local brush={}
    if obj.underlay then
        for _,q in ipairs(obj.underlay) do brush[q[2]*obj.w+q[1]]=q[3] end
    end
    local function tile(x,y)
        local a,b=math.floor(x/16),math.floor(y/16)
        local c=g:at(obj.left+a,obj.top+b)
        if not c or c.void or c.pair~=obj.pair then return end
        return (a>=0 and a<obj.w and brush[b*obj.w+a]) or c.mid
    end
    -- A complete stamp has the same outline everywhere on its source
    -- sheet. Key it by the resolved underlay, just as ink() sees it.
    -- Extended silhouettes still need their neighbours on every placement.
    local cache,stamp
    local source=g.sources and g.sources[obj.pair]
    if source and (mode=="strip" or mode=="matte") and x0==0 and y0==0 and w==16 and h==16 then
        stamp=tile(0,0)
        if stamp then
            local sheet=sheets[source]
            if not sheet then sheet={strip={},matte={}}; sheets[source]=sheet end
            cache=sheet[mode]
            if cache[stamp] then return cache[stamp] end
        end
    end
    local bg=mode=="matte" and g:pixel(obj.pair,tile(x0,y0),x0%16,y0%16)
    local function ink(x,y)
        local id=tile(x,y)
        return id and g:foreground(obj.pair,id,x%16,y%16) and (not bg or g:pixel(obj.pair,id,x%16,y%16)~=bg)
    end
    local left,right,top,bottom=x0+w,x0,y0+h,y0
    local rows={}
    for y=y0,y0+h-1 do
        local l,r=x0,x0+w
        if mode=="extend" then
            if ink(l,y) then while l>x0-15 and ink(l-1,y) do l=l-1 end end
            if ink(r-1,y) then while r<x0+w+15 and ink(r,y) do r=r+1 end end
        end
        local first
        for x=l,r do
            if x<r and ink(x,y) then
                first=first or x
            elseif first then
                rows[y]=rows[y] or {}
                rows[y][#rows[y]+1]={first,x}
                left,right=math.min(left,first),math.max(right,x)
                top,bottom=math.min(top,y),y+1
                first=nil
            end
        end
    end
    if bottom<=top then
        local empty={x0,y0,w,h}
        if cache then cache[stamp]=empty end
        return empty
    end
    if mode=="strip" or mode=="matte" then left,right=x0,x0+w end
    local spans={}
    for y=top,bottom-1 do
        local row=rows[y] or {{left,left}}
        if #row>1 or row[1][1]~=left or row[1][2]~=right then
            for _,run in ipairs(row) do
                local prev=spans[#spans]
                local a,b=run[1]-left,run[2]-left
                if prev and prev[2]==y-top and prev[3]==a and prev[4]==b then
                    prev[2]=y-top+1
                else
                    spans[#spans+1]={y-top,y-top+1,a,b}
                end
            end
        end
    end
    local art={left,top,right-left,bottom-top,spans[1] and spans}
    if cache then cache[stamp]=art end
    return art
end
