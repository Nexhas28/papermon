-- Two independent bascule leaves. Leave the centre free of supports,
-- with the lift cables anchored above the railings of each leaf.
local _,module=...
local P,G=module("parts"),module("geometry")
local D={height=2/16}
-- The first walkable row is a grass verge. Fit the structure between
-- the path edges (32..80), allowing for the raised rear girder.
local centre,scale=58,.5
-- Centre the approach between the two posts on the dry path (32..80).
local bankCentre,inset=56,7
function D.footOffset(row,bank)
    -- Map the four native lanes onto the four positions across the deck.
    return ((bank and bankCentre or centre)+(row-2.5)*16*scale)/16-row-.78
end
local ink,steel,light,white=0x434664,0x646e8c,0xa7b6ce,0xf5f7ff
local oak,brass,gold=0x9b5434,0xe68c37,0xffdb79
local navy,blue,ice=0x344060,0x547699,0xc3d9ec

-- Turn the pier pile and both iron hoops as one profile. The upper
-- hoop takes the stay, leaving a short length of timber above it.
local pile=G.lathe({
    {0,-2},{4,-2,"wood"},{4,10},{4.5,10},{4.5,13,"rim"},{4,14,"wood"},
    {4,25},{4.5,25},{4.5,28,"rim"},{4,29,"wood"},{4,31,"bark"},
    {3.65,32,"cut"},{2.5,32,"grain"},{1.5,32,"cut"},{0,32}
},16)
local timber={body=0x424054,rim=0x9293a3,wood=0xb08245,bark=0x855634,
    cut=0xf6d884,grain=0xc09755}
-- The hoops sit half a pixel forward of the path centre, clear of the grass.
local shift=(bankCentre+.5-centre)/scale
local reach=83+inset
local cable=G.sweep({{3,27,shift,.9},{reach,19.5,0,.9}},6)
local lug=G.extrude({{-3,8},{3,8},{3,20},{1.5,22},{-1.5,22},{-3,20}},6)

-- A bridge needs a bottom even below ground level. Turn the seven
-- recessed bays down and close the opposite face with the plank art.
local bays={}
for x=1,97,16 do bays[#bays+1]={x,4,14,56,1.25} end
local leaf=G.cutBox(112,64,6,bays)
local frame={body=0x947346,back=false,front=navy,reveal=ink,inset=blue}
local girder=G.cutBox(112,7.9,12,{})
local stripe=G.cutBox(110,3,.3,{})
local bead=G.cutBox(110,.9,.5,{})

local function rail(p,x,X,v)
    local count=math.ceil((X-x)/10)
    for i=0,count-1 do
        local u=x+(i+.5)*(X-x)/count
        p:box(u-1,8,v-1.4,u+1,14,v+1.4,blue)
    end
    p:beam(x,v,X,v,10,11,1.5,steel,ice)
    p:box(x,14,v-1.8,X,15,v+1.8,navy)
    p:box(x,15,v-2,X,17,v+2,white)
end

local function suspension(p,a,v,dir)
    -- Set each pile into the dirt beyond the water cut. Only the stay
    -- spans the gap between the bank and the socket on the moving leaf.
    local t=a+56-(56+inset)*dir
    local pin=t+reach*dir
    rail(p,a,pin-3,v)
    rail(p,pin+3,a+111.8,v)
    p:shape(pile,timber,{t,0,v+shift,scale={1,1,1/scale}})
    p:shape(lug,{body=steel,front=navy,back=navy},{pin,0,v})
    p:box(pin-1,18,v-3.2,pin+1,20,v+3.2,light)
    p:shape(cable,ink,{t,0,v,scale={dir,1,1}})
end

function D.draw(m,g,x,z)
    -- Use the same board stock as the boarding pier. Rotate the UVs
    -- across the span so the boards run perpendicular to travel.
    local tx,tz=g:sample(0x1c6,g:at(x,z).pair)
    local p=P.at(m,g,x,z+(centre-48)/16,tx,tz,D.height-6.4/16):localDepth(48,scale)
    for side=0,1 do
        local a=side*112
        p:shape(leaf,frame,{a+56,3.4,16,pitch=math.pi/2})
        for i=0,6 do
            local l=a+16*i
            for k=16,48,32 do
                p:plane(p:pt(l+16,6.4,k),p:pt(l+16,6.4,k+32),p:pt(l,6.4,k+32),p:pt(l,6.4,k),
                    .04,.04,15.92,15.92,1.035)
            end
        end
        -- The bronze joint sits on the boards between the timber curbs.
        local seam=side==0 and 109 or 112
        p:box(seam,6.4,19,seam+3,6.9,77,ink)
        p:box(seam+.5,6.9,19,seam+2.5,7,77,brass)
        for v=22,74,16 do p:box(seam+.6,7,v,seam+2.4,7.3,v+3,gold) end
        for _,v in ipairs({10,86}) do
            p:shape(girder,navy,{a+56,.1,v})
            local outward=v==10 and -1 or 1
            p:shape(stripe,blue,{a+56,4,v+6.15*outward})
            p:shape(bead,ice,{a+56,7,v+6.25*outward})
            local edge=v==10 and 16 or 77
            p:box(a,6.4,edge,a+112,7.1,edge+3,oak)
            p:box(a,7.1,edge,a+112,7.5,edge+3,brass)
            suspension(p,a,v,1-2*side)
        end
    end
end
return D
