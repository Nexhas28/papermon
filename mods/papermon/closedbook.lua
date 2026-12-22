-- One binding shared by the fallen and tabletop editions.
local _,module=...
local G=module("geometry")
local ink,white=0x52526a,0xffffff

-- Trace the binding once from the bottom cover, in around the pages
-- and out over the lid. One unbroken edge wraps the spine. Cover
-- artwork shares the top surface rather than sitting on raised strips.
local function binding(blue,red)
    local s=G.new()
    local w,d=blue and 5.5 or 4.3,blue and 4 or 4.5
    local h=2.4
    local function ring(y,cut)
        local a,b=w-cut,d-cut
        return {{-a,y,-b},{a,y,-b},{a,y,d},{-a,y,d}}
    end
    local bottom=ring(0,0)
    s:face(unpack(bottom))
    local low=bottom
    for _,high in ipairs({ring(.5,0),ring(.5,.4),ring(1.85,.4),ring(1.85,0),ring(h,0)}) do
        for i=1,4 do
            local j=i%4+1
            if i~=3 or high[i][2]~=low[i][2] then
                local pages=i~=3 and low[i][2]==.5 and high[i][2]==1.85
                s:face(low[i],high[i],high[j],low[j],pages and "pages" or "body")
            end
        end
        low=high
    end
    local u,v=w-(blue and 1 or .6),d-(blue and .5 or .6)
    local function band(a,b,group)
        s:face({-u,h,a},{-u,h,b},{u,h,b},{u,h,a},group)
    end
    for i,a in ipairs(low) do
        local b=low[i%4+1]
        local function inset(c) return {c[1]*u/w,h,c[3]*v/d} end
        s:face(a,inset(a),inset(b),b)
    end
    if blue then
        local function corner(x,z) return s:vertex({x,h,z},x>0 and 1 or 0,z>0 and 1 or 0) end
        s:quad(corner(-u,-v),corner(-u,v),corner(u,v),corner(u,-v),"label")
    elseif red then
        band(-v,-3.3,"red")
        band(-3.3,-1.45,"white")
        band(-1.45,1.3,"red")
        band(1.3,2.1,"gold")
        band(2.1,v,"red")
    else
        band(-v,-3.25,"blue")
        band(-3.25,-1.65,"white")
        band(-1.65,-.95,"blue")
        band(-.95,1.1,"yellow")
        -- The green corner ends on the diagonal beneath the gold band.
        local a,b,c=s:vertex({-u,h,1.1}),s:vertex({-u,h,v}),s:vertex({1.2,h,v})
        local d0,e,f=s:vertex({u,h,v}),s:vertex({u,h,1.1}),s:vertex({-1.6,h,1.1})
        s:quad(a,b,c,f,"green")
        s:quad(f,c,d0,e,"blue")
    end
    return s
end

local bindings={blue_book=binding(true),fallen_book=binding(false,true),green_book=binding(false)}
local covers={body=ink,pages=0xeee6ce,label=G.art(3,-5,9,7,21,1.06),red=0xe68b62,
    white=white,gold=0xffcd5a,blue=0x9ccdf6,yellow=0xe6d57b,green=0x6ac56a}
return function(p,colour,x,z)
    local blue=colour=="blue_book"
    local angle=blue and 0 or colour=="fallen_book" and -math.pi/4 or math.pi/4
    p:shape(bindings[colour],covers,{x or (blue and 7.5 or 7.8),0,z or (blue and -1.5 or -.45),yaw=angle})
end
