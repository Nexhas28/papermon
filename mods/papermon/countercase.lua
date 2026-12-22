-- Match the profile of the cream gatehouse counters and the blue
-- restaurant counter. Each inset follows the entire run, including the
-- inside corners. Only the work surface changes direction in the atlas.
local _,module=...
local G=module("geometry")
local C={hall=11.41,kitchen=12}
local ink=0x52526a

-- Clockwise in plan, starting on a free end. Opposite pairs describe
-- cross sections through the two mitres or the ends of a straight run.
local function outline(kind,w,d,r)
    local l,h=r,w-r
    local a,b=.5+r,d-r
    local x,X,t,f=16-r,w-16+r,16-r,d-16+r
    if kind=="path_left" then
        return {{h,b},{l,b},{l,a},{h,a},{h,t},{x,t},{x,f},{h,f}}
    elseif kind=="path_right" then
        return {{l,a},{h,a},{h,b},{l,b},{l,f},{X,f},{X,t},{l,t}}
    elseif kind=="corner_counter" then
        return {{l,a},{h,a},{h,b},{X,b},{X,t},{l,t}}
    elseif kind=="wall_counter" then
        return {{h,b},{l,b},{l,r},{x,r},{x,f},{h,f}}
    end
    -- The two restaurant sections meet flush along their shared edge.
    if kind~="house_counter" then a=r end
    if kind=="serving_counter" then b=d end
    if kind=="counter_return" then a=0 end
    return {{l,a},{h,a},{h,b},{l,b}}
end

function C.draw(p,kind,w,d)
    local side=kind=="serving_counter"
    local kitchen=side or kind=="counter_return"
    local height=kitchen and C.kitchen or C.hall
    local shape=G.new()
    local paint={edge=ink,metal=kitchen and 0x7b7b7b or 0x838383,lip=0xb4b4a4}
    local plan=outline(kind,w,d,0)
    local function ring(r,row)
        local points=outline(kind,w,d,r)
        local y=(9-row)*height/9
        for i,v in ipairs(points) do points[i]={v[1],y,v[2]} end
        return points
    end
    local bottom=ring(.65,8)
    for i=1,#bottom/2-1 do
        local j=#bottom+1-i
        shape:face(bottom[i],bottom[i+1],bottom[j-1],bottom[j],"edge")
    end
    local below,prev=bottom,8
    local function step(inset,row,finish)
        local above=ring(inset,row)
        for i,a in ipairs(below) do
            local j=i%#below+1
            local l,r=plan[j][1],plan[i][1]
            if l<r and not side and row~=prev then
                -- Clamp each band to its own ink. Below the lip, cream
                -- counters have one column of shadow outside each free
                -- post. A post at an inside turn meets the worktop instead.
                local front=plan[i][2]
                if not kitchen and row>=3 then
                    if l==0 or front==d then l=l+1 end
                    if r==w or front==d then r=r-1 end
                end
                local band=#paint+1
                paint[band]=G.art(l,front-9+prev,r-l,row-prev,21,1.12)
                shape:face(below[j],a,above[i],above[j],band)
            elseif row~=prev or a[1]==below[j][1] or a[3]~=above[i][3] then
                -- At the flush restaurant joint there is no ledge.
                shape:face(a,above[i],above[j],below[j],finish)
            end
        end
        below,prev=above,row
    end
    step(.65,7,"edge")
    step(1.4,7,"edge")
    step(1.4,3,"metal")
    step(.65,3,"edge")
    step(.65,2,"edge")
    step(0,2,"edge")
    step(0,0,"lip")
    p:shape(shape,paint)

    -- Set each foot just behind the lower rail so its last row stays
    -- visible at field tilt. The re-entrant corners have no feet.
    for i,v in ipairs(plan) do
        local a,b=plan[(i-2)%#plan+1],plan[i%#plan+1]
        if (v[1]-a[1])*(b[2]-v[2])>(v[2]-a[2])*(b[1]-v[1]) then
            local pad=kitchen and 2.5 or 3.5
            local x=v[1]+(a[1]+b[1]>2*v[1] and pad or -pad)
            local z=v[2]+(a[2]+b[2]>2*v[2] and 2.25 or -2.25)
            p:box(x-1.5,0,z-1.5,x+1.5,height/9,z+1.5,ink)
        end
    end
end
return C
