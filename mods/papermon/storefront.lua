-- Build the silhouette in plan. Only the straight panes and the two
-- entrance panels sample the sprite, whose returns already show depth.
local ink,violet,shade=0x52526a,0xb494de,0x836aac
local gold,light,steel=0xd5ac4a,0xf6ee94,0x7b7b83

local function strip(p,a,c,y,Y,colour)
    local v=p.v
    p.solid(v(a[1],Y,a[2]),v(c[1],Y,c[2]),v(c[1],y,c[2]),v(a[1],y,a[2]),colour)
end

local function pier(p,x,d,D,H,sign,endX)
    local radius=6
    local function run(a,c,colour)
        if sign<0 then a,c=c,a end
        strip(p,a,c,0,1,ink)
        strip(p,a,c,1,3,shade)
        strip(p,a,c,3,H,colour)
    end
    local prev={x,d+radius}
    run({x,D},prev,violet)
    local colours={shade,violet,0xdec5ff,0xdedee6,0xdec5ff,violet}
    for i,colour in ipairs(colours) do
        local angle=i*math.pi/(2*#colours)
        local point={x+sign*radius*(1-math.cos(angle)),d+radius*(1-math.sin(angle))}
        run(prev,point,colour)
        prev=point
    end
    run(prev,{endX,d},shade)
end

local function bay(p,x,X,d,H)
    -- The straight panes start and end on the sprite's eight-pixel grid.
    -- Keep the face just inside the overhang and behind the doorsteps.
    local a,c=math.ceil(x/8)*8,math.floor(X/8)*8
    local face=.5
    local rim={{x,d},{x+1,d},{a-1,face+.3},{a,face},
               {c,face},{c+1,face+.3},{X-1,d},{X,d}}
    local glass={[2]=0x73bdf6,[3]=0xdedee6,[5]=0x4a94cd,[6]=0x2973ac}
    for i=1,#rim-1 do
        local l,r=rim[i],rim[i+1]
        local function band(y,Y,colour) strip(p,l,r,y,Y,colour) end
        if i==1 or i==7 then
            band(0,H,ink)
        else
            band(0,1,ink)
            band(1,5,gold)
            band(5,6,light)
            for floor=0,4 do
                local y=6+16*floor
                band(y,y+1,steel)
                if i==4 then
                    p.front(a,y+1,face,c,y+10,a,84,c-a,9,1.08,14)
                else
                    band(y+1,y+10,glass[i])
                end
                band(y+10,y+11,ink)
                local top=floor==4 and H or y+16
                band(y+11,top-1,gold)
                band(top-1,top,light)
            end
        end
    end
end

return function(p,b,x,X,d,D,H)
    local bays=b.shopfronts
    pier(p,x,d,D,H,1,bays[1][1])
    pier(p,X,d,D,H,-1,bays[#bays][2])
    strip(p,{X,D},{x,D},0,H,violet)
    for i,span in ipairs(bays) do
        local left,right=unpack(span)
        bay(p,left,right,d,H)
        local nextBay=bays[i+1]
        if nextBay then
            p.front(right,0,d,nextBay[1],H,right,b.split,nextBay[1]-right,H,1.10)
        end
    end
end
