-- Exhibition barriers and road lighting. Neighbouring scenery shares
-- the tiles under the lamp, wall and plaque. These rules identify all
-- parts before placing any furniture or fence-post instances.
local _,module=...
local Art,C,I=module("art"),module("contour"),module("instances")
local P=module("parts")
local K={}
local road="general__rom_082d4b3c"
local garden="general__rom_082d4b54"
local ink,edge,white=0x424a6b,0x8992a2,0xe6eef5

-- The streetlight replaces one picket on the fence centreline. Use
-- the same bends, flared shade and porcelain lens on both sides.
local G=module("geometry")
local lampFoot=G.lathe({{0,0},{3.15,0},{3.35,1.7,"red"},{3.08,17.65,"rim"},
    {2.86,18.55,"shine"},{2.15,19.35,"red"},{1.37,19.35},{0,19.35}},12)
local crook=G.sweep({{0,19.35,0,1.37},{0,41.45,0,1.31},{.21,43.05,0,1.28},
    {1.03,44.48,0,1.27},{2.45,45.33,0,1.26},{4.78,45.55,0,1.25}},8)
local shade=G.lathe({{0,39.15,"white"},{1.92,39.45,"white"},{3.05,41.45,"lens"},
    {3.25,43.15},{4.15,43.7},{4.15,45,"red"},{3.55,46.9,"rim"},
    {2.28,47.97,"shine"},{1.25,48.63,"shine"},{0,48.63}},12)
local lampPaint={body=0x52526a,red=0xc54a41,rim=0xde6a62,shine=0xffcd8b,
    lens=0xb4cdd5,white=0xffffff}
local function lamp(side)
    return function(m)
        local p=P.at(m,nil,0,0)
        p:shape(lampFoot,lampPaint)
        p:shape(crook,0xde6a62,{scale={side,1,1}})
        p:shape(shade,lampPaint,{side*8.5,0,0})
    end
end
local forward,reverse=lamp(1),lamp(-1)
local function lamps(g,x,z,id)
    local side=id==0x323 and 1 or -1
    local hood=side==1 and 0x324 or 0x32c
    if g:mid(x,z+1)~=id+8 or g:mid(x,z+2)~=id+16 or g:mid(x+side,z)~=hood then return end
    for j=z,z+2 do
        local c=g:at(x,j)
        c.lampRail=side==1 and 0xf5 or 0xf4
    end
    g:at(x+side,z).unpaint=true
    if side==1 and g:mid(x+side,z+2)==0x334 then g:at(x+side,z+2).unpaint=true end
    g:at(x,z+2).lampBase=true
    local X,Z=x+.5+.25*side,z+2.25
    I.place(g,side==1 and forward or reverse,X,0,Z,1,1,1)
    g:contact(X,Z,.61,.57,.72)
    g:glow(X+side*8.5/16,Z,2.56,2.77,.67,.40,.138)
end

local function enclosure(g,x,z)
    local c=g:at(x,z)
    if not c or c.pair~=garden then return end
    local id=c.mid
    return (id>=0x293 and id<=0x295) or id==0x29b or id==0x29c
end
local wall={
    occupied=enclosure,foot=.032,lip=.026,inset=.109,radius=.209,
    bevel=.114,split=.243,shade=1.13,contact=.49,
    height=function() return .898 end,
    floor=function(m,g,x,z) Art.ground(m,g,x,z) end,
    materials=function(g,c,x,z)
        local u,v=g:sampleOr(0x29b,x,z,c.pair)
        local a,b=g:sampleOr(0x294,x,z,c.pair)
        return u+.248,v,.504,1,a,b+3/16,1,12/16
    end
}
local function panel(m)
    local p=P.at(m,nil,0,0)
    p:box(.02,.07,6.06,15.98,2.21,12.64,ink)
    p:box(.17,1.88,6.28,15.83,10.93,12.24,edge)
    p:front(.68,15.32,2.01,10.79,12.29,.68,5.08,14.64,8.98,1.12)
    p:box(0,10.51,5.93,16,11.73,12.81,0xd4e1f3)
    p:case(.08,10.92,5.66,15.92,12.32,13.07,.59,0x9cadbe,white)
end
local function endPost(m,g,x,z)
    local p=P.at(m,g,x,z)
    p:case(-1.26,0,5.33,1.26,12.17,13.36,.41,edge,white)
    p:front(-.64,.64,1.4,11.38,13.41,.2,4,1.48,9.16,1.16)
    p:case(-1.53,11.88,5.04,1.53,13.38,13.66,.53,edge,white)
end
local function fence(g,x,z)
    local c=g:at(x,z)
    if not c or c.pair~=garden then return end
    local m=c.mid
    return m==0x28e or m==0x28f or m==0x338 or m==0x339
end
local function barrier(m,g,x,z,c)
    Art.ground(m,g,x,z)
    local p=P.at(m,g,x,z)
    p:foot(8,10,14,9,.62)
    local plaque=c.mid==0x28f or c.mid==0x339
    local u,v=x,z
    if plaque then u,v=g:sampleOr(0x28e,x,z,c.pair) end
    I.place(g,panel,x,0,z,1,1,1,u,v)
    endPost(m,g,x,z)
    if not fence(g,x+1,z) then
        local q=P.at(m,g,x,z)
        q:case(14.86,0,5.33,17.14,12.67,13.36,.41,edge,white)
    end
    if plaque then
        p:case(1.13,2.11,12.34,14.87,13.37,14.16,.41,ink,edge)
        p:front(1.43,14.57,2.48,13.09,14.21,1.43,4,13.14,9.37,1.16)
    end
    c.parapet=true
end
-- Only the front wheel overhangs the neighbouring path. Keep the
-- original two ground stamps and use the same anchor in the catalogue.
function K.bicycle(m,g,x,z)
    module("parked_bicycle")(P.at(m,g,x,z))
end

function K.plan(g,x,z,c)
    local id=c.mid
    if c.pair==road and (id==0x323 or id==0x325) then
        lamps(g,x,z,id)
    elseif id==0x2e9 and c.pair=="general__rom_082d4af4" and g:mid(x-1,z)==0x2e8 then
        c.cycle=true
        g:at(x-1,z).cyclePath=true
    end
end
function K.tile(m,g,x,z,c)
    local id=c.mid
    if c.cycle then
        Art.ground(m,g,x,z)
        K.bicycle(m,g,x,z)
    elseif c.cyclePath then Art.ground(m,g,x,z,0xdd,nil,c.pair)
    elseif c.pair~=garden then return false
    elseif fence(g,x,z) then barrier(m,g,x,z,c)
    elseif enclosure(g,x,z) then
        C.cell(m,g,x,z,wall,c)
        if id==0x29c then
            local p=P.at(m,g,x,z)
            p:case(6.23,4.67,15.16,9.77,9.62,16.43,.43,ink,white)
            p:front(6.36,9.64,5.07,9.42,16.47,6.15,5.2,3.7,4.7,1.14)
        end
        c.surround=true
    elseif (id>=0x290 and id<=0x292 or id==0x298) and enclosure(g,x,z+1) then
        Art.ground(m,g,x,z,0xc6,1,c.pair)
    else return false end
    return true
end
return K
