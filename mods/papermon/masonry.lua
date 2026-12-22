-- Fortified walls. Shared pieces cover both the dry passes and the
-- channels. Resolve the clear centre of each span before building the arch.
local _,module=...
local Art,P,E=module("art"),module("parts"),module("exhibits")
local Water,I=module("water"),module("instances")
local M={}
local stone,silver,shade,ink=0xd6d6de,0xb5b5a5,0x7b7b84,0x52526b
local terracotta,orange,bronze=0xad4200,0xe68c19,0xc56300
function M.bollard(m)
    local p=P.at(m,nil,0,0)
    p:lathe(8,8,7.23,7.22,0,1.77,ink,shade)
    p:lathe(8,8,6.53,6.33,1.71,2.52,shade,stone)
    p:lathe(8,8,5.51,5.04,4.18,7.44,silver,stone,12,{2.9,6.12,10.2,5.05,1.04})
    p:lathe(8,8,5.22,4.39,11.44,1.27,shade,0xffffff,12)
    p:top(4.99,11.01,4.99,11.01,12.76,4.86,1.69,6.28,5.13,1.1)
end
local crown=37.42
local function spandrel(m)
    local p=P.at(m,nil,0,0)
    p:box(0,-.8,0,16,30.2,16,shade)
    p:box(0,30.2,0,16,32.28,16,silver)
    p:top(0,16,0,16,32.32,.18,.01,15.64,15.98,1.01)
end
local function course(m)
    local p=P.at(m,nil,0,0)
    p:box(0,-.67,0,16,31.38,16,shade)
    p:box(0,31.38,0,16,35.74,16,silver)
    p:box(.68,35.74,0,15.32,crown-.04,16,stone)
    p:top(.66,15.34,0,16,crown,.92,0,14.16,16,1.05)
end
local wall={
    [0x28c]=0x28c,[0x28d]=0x28d,[0x28e]=0x28e,
    [0x2ad]=0x28c,[0x2b5]=0x28c,[0x2b0]=0x28c,[0x2b4]=0x28c,[0x2b8]=0x28c,[0x2bc]=0x28c,
    [0x2c0]=0x28c,[0x2c1]=0x28d,[0x2c2]=0x28e,[0x2c3]=0x28c
}
local ends={[0x294]=0x28c,[0x295]=0x28d,[0x298]=0x28d,[0x299]=0x28e}
local backs={
    [0x284]=1,[0x285]=1,[0x286]=1,[0x287]=1,[0x288]=0x28a,
    [0x2a2]=0x115,[0x29a]=0x115,
    [0x316]=0xdb,[0x317]=0xdd,[0x29b]=0xdb,
    [0x2a8]=1,[0x2a9]=1,[0x2aa]=1,[0x2ab]=1,[0x2ac]=1,[0x2b6]=1,
    [0x2bd]=1,[0x2be]=1,[0x2bf]=1
}
-- Some mixed footings also carry the old ellipse on the next tile.
-- Replace those with the corresponding dry edge or animated beach.
local shore={[0x290]=0x11d,[0x323]=0x11c,[0x320]=0x31e,[0x321]=0x31f}
local stoneFloor={[0x2c7]=1,[0x2c6]=0x28a,[0x2e8]=0x281,[0x2e9]=0x283,[0x2ea]=0x289,[0x2eb]=0x28b}
local function courseEnd(m,g,x,z,id,top)
    local p=P.at(m,g,x,z)
    local rib=top==0x28c
    local u,v=g:sampleOr(top,x,z)
    local q=P.at(m,g,x,z,u,v)
    if rib then
        p:box(0,-.6,0,16,31.39,22.58,shade)
        p:lathe(8,22.26,7.89,7.84,0,3.28,shade,silver,12)
        p:lathe(8,22.26,7.44,7.44,3.24,24.95,bronze,orange,12,{2.12,8.48,11.76,3.42,1.04})
        for i=0,2 do
            local y=3.49+i*8.15
            p:lathe(8,22.26,7.7,7.7,y,1.81,terracotta,orange,12)
            p:lathe(8,22.26,7.77,7.66,y+.86,.81,orange,bronze,12)
        end
        p:case(.02,27.28,1,15.98,31.53,30.16,3.42,ink)
        p:case(.01,29.24,.14,15.99,35.83,30.09,3.8,shade,stone)
        p:box(0,31.39,0,16,35.77,17,silver)
        p:case(.68,35.71,2.39,15.32,crown-.04,29.21,3.59,stone)
        p:box(.68,35.72,0,15.32,crown-.04,6.14,stone)
        q:top(.68,15.32,0,25.44,crown,.92,.1,14.16,15.8,1.05)
        p:foot(8,27,17,14,.62)
    else
        p:box(0,-.42,0,16,30.59,24,shade)
        p:box(0,29.68,0,16,32.25,25.36,silver)
        q:top(0,16,0,16,32.32,.18,.01,15.64,15.98,1.01)
        q:top(0,16,16,25.36,32.32,.18,.01,15.64,9.34,1.01)
        p:front(0,16,.47,29.79,24.06,0,6.19,16,24.69,1.15)
        p:box(0,.01,23.93,16,1.81,25.05,ink)
        p:box(0,26.67,23.98,16,28.76,25.46,shade)
        if id==0x298 then
            p:box(11.04,1.8,24.06,16,26.65,24.98,shade)
            p:front(11.04,16,1.86,26.62,25.02,11.04,8,4.96,19.74)
        elseif id==0x299 then
            p:box(0,1.8,24.06,4.96,26.65,24.98,shade)
            p:front(0,4.96,1.86,26.62,25.02,0,8,4.96,19.74)
        end
        p:foot(8,24,16,10,.53)
    end
end
-- Raised spans have a consistent cross-section even on their returns.
local function span(p,z,h)
    local points={{-4.1,h},{.15,h},{7.49,h+7.82},{40.51,h+7.82},{47.85,h},{52.1,h}}
    local function strip(a,b,base,height,c,edge,width)
        local l,r=z-width*.5,z+width*.5
        local function pt(q,y,t) return p:pt(q[1],q[2]+y,t) end
        local A,B,C,D=pt(a,height,r),pt(b,height,r),pt(b,base,r),pt(a,base,r)
        local e,f,g,k=pt(a,height,l),pt(b,height,l),pt(b,base,l),pt(a,base,l)
        p.m:solid(A,B,C,D,c)
        p.m:solid(f,e,k,g,c)
        p.m:solid(e,f,B,A,edge)
        p.m:solid(D,C,g,k,ink)
    end
    for i=1,#points-1 do
        strip(points[i],points[i+1],-1.42,.4,ink,shade,6.12)
        strip(points[i],points[i+1],.34,4.12,silver,stone,5.81)
        strip(points[i],points[i+1],4.09,5.52,stone,0xffffff,6.12)
    end
end
function M.arch(m,g,x,z,sourceX,sourceZ,base,short)
    local p=P.at(m,g,x,z,sourceX,sourceZ,base)
    local crownZ=short and 13.04 or 26.46
    span(p,crownZ,33.66)
    if not short then
        span(p,5.61,33.66)
        for _,a in ipairs({14.27,33.73}) do
            p:box(a-1.02,40.86,8.48,a+1.02,44.29,23.6,shade)
            p:box(a-.87,44.17,8.49,a+.87,44.81,23.58,stone)
        end
    end
    for j=0,10 do
        local pad=j<5 and 0 or math.floor((j-4)*.84)
        local h=44.93-j
        p:box(16+pad,h,crownZ-1.59,32-pad,h+1.02,crownZ+3.31,shade)
        p:front(16+pad,32-pad,h,h+1,crownZ+3.36,pad,j,16-2*pad,1,1.13)
    end
    for i=0,2 do
        for j=0,1 do
            local c=g:at(x+i,math.floor(z)+j)
            if c then c.overhead=true end
        end
    end
end

local function abutment(m,g,x,z,mid)
    local plinth=mid==0x2e0 or mid==0x31c
    if mid==0x324 then Water.tile(m,g,x,z,g:at(x,z),true)
    else Art.ground(m,g,x,z,plinth and 0x28a or 1) end
    if z>g.z0 then E.statue(P.at(m,g,x,z,x,z-1),plinth and "league_plinth" or "league_statue") end
end

function M.wall(c)
    return c.pair=="general__rom_082d4b84" and wall[c.mid]
end
function M.tile(m,g,x,z,c)
    if c.pair~="general__rom_082d4b84" or c.mid<0x280 then return false end
    local id=c.mid
    local top=M.wall(c)
    if top then
        local u,v=g:sampleOr(top,x,z,c.pair)
        I.place(g,top==0x28c and course or spandrel,x,0,z,1,1,1,u,v)
        if not wall[g:mid(x,z-1)] then g:contact(x+.5,z,1.19,.89,.54) end
    elseif ends[id] and z<g.z1 then
        courseEnd(m,g,x,z,id,ends[id])
        Art.ground(m,g,x,z)
    elseif id==0x297 or id==0x29c or id==0x29d or id==0x2a0 or id==0x2a1 then
        if not ends[g:mid(x,z-1)] then return false end
        local dry=g:at(x,z+1)
        local neighbor=g:at(x+1,z+1)
        local beach=dry and dry.beh==0x17 or neighbor and neighbor.beh==0x17
        Art.ground(m,g,x,z,beach and 0x115 or 1,1,c.pair)
    elseif id==0x29f or id==0x2ef or id==0x324 or id==0x2e0 or id==0x31c then
        abutment(m,g,x,z,id)
    elseif shore[id] then Water.tile(m,g,x,z,c,shore[id])
    elseif stoneFloor[id] then
        Art.ground(m,g,x,z,stoneFloor[id],1,c.pair)
        g:contact(x+.5,z+.5,.89,.89,.79)
        I.place(g,M.bollard,x,0,z,1,1,1,x,z)
    elseif id>=0x325 and id<=0x32f or id==0x2a5 or id==0x2a6 or id==0x2ae or id==0x2af then
        Water.tile(m,g,x,z,c,true)
    elseif id>=0x2b1 and id<=0x2b3 or id>=0x2b9 and id<=0x2bb then
        Art.ground(m,g,x,z)
    elseif backs[id] then Art.ground(m,g,x,z,backs[id],1,c.pair)
    else return false end
    if (id==0x326 or id==0x2b2) and g:mid(x-1,z)==id-1 and g:mid(x+1,z)==id+1
        and g:mid(x,z+1)==id+8 then
        M.arch(m,g,x-1,z,x,z+1,0)
    end
    return true
end
return M
