-- Read the water and coping separately. The round garden basin and
-- the tiled indoor pool share one fountain head and spray profile.
local _,module=...
local P,Water,Art=module("parts"),module("water"),module("art")
local F={}
local bright=0xe6edf7
local tau=2*math.pi

-- The flat pool closes the top of the pedestal. Each overflow starts
-- along four of its edges, so there is no seam around the rim.
local G=module("geometry")
local foot=6.17
local lobes,steps=6,4
local lip,high=6.46,17.4
local column=G.lathe({
    {0,0,"base"},{foot,0,"dark"},{5.67,1.31,"steel"},{4.27,1.31,"shade"},
    {4.27,2.1,"shaft"},{3.54,high-4.85,"steel"},{lip,high-1.09,"bright"},
    {lip,high,"water"},{0,high}
},lobes*steps)
for _,v in ipairs(column.vertices) do
    v[4],v[5]=.5+v[1]/(2*lip),.5+v[3]/(2*lip)
end
local enamel={base=0x5b657a,dark=0x52526a,steel=0xc0c7d4,shade=0x689aca,
    shaft=0xacd5ff,bright=bright,water=G.art(4,4,8,7.5,38)}
local inset=setmetatable({base=false},{__index=enamel})

-- Each sheet clears the stone, then parts slightly from its neighbours.
-- Continue the exact scalloped contact edge out onto the pool for foam.
local function path(reach,side,t,foam)
    local a=(.5+.5*side*(1-.16*t*t*(1-foam)))*tau/lobes
    local r=lip+(reach-lip-1.42*side^2)*t+foam*3.86
    return a,r
end
local function spray(reach)
    local function spill(u,t,foam)
        local a,r=path(reach,2*u-1,t,foam)
        local y=high-(high-.18)*t*t
        return {-r*math.sin(a),y,r*math.cos(a)}
    end
    local sheet=G.patch(steps,6,function(u,t) return spill(u,t,0) end)
    -- Distance along the arc, with shorter steps at the lip.
    for _,v in ipairs(sheet.vertices) do v[5]=v[5]*(1+2*v[5])/3 end
    return {sheet=sheet,
        wash=G.patch(steps,1,function(u,d) return spill(u,1,d) end),
        reach=reach}
end
local garden,lobby=spray(13.34),spray(16.48)
local curtain=G.art(4,4,8,7.5,39)
local foam=G.art(4,4,8,7.5,40)
local function head(m,g,x,z,y,u,v,flow)
    local p=P.at(m,g,x,z,u,v,y)
    p:shape(column,flow==garden and inset or enamel)
    for i=0,lobes-1 do
        local angle=(i-.5)*tau/lobes
        local pose={yaw=-angle}
        p:shape(flow.sheet,curtain,pose)
        p:shape(flow.wash,foam,pose)
        -- Launch the spray at the quarter points of this sheet's landing.
        for side=-1,1,2 do
            local a,r=path(flow.reach,.5*side,1,0)
            local dx,dz=-math.sin(angle+a),math.cos(angle+a)
            Water.bead(m,x+r*dx/16,y+.024,z+r*dz/16,.042,.16*dx,.20+.032*side,.16*dz)
        end
    end
    g:glow(x,z,flow.reach/13,flow.reach/13,.012,.049,.067)
end

-- One shell from the stone foot around the brass coping to the pool.
-- The water is an annulus meeting the pedestal, with no hidden discs.
local level=5.27
local basin=G.lathe({
    {0,0,"stone"},{19.83,0,"dark"},{20.36,1.3,"stone"},{20.36,3.06,"dark"},
    {20.97,3.6,"brass"},{20.97,5.19,"edge"},{18.98,5.73,"rim"},
    {17.92,5.73,"inner"},{17.92,level,"water"},{foot,level}
},24)
for _,v in ipairs(basin.vertices) do
    v[4],v[5]=.5+v[1]/35.84,.5+v[3]/35.84
end
local glaze={dark=0x52526a,stone=0x7b7b83,brass=0x9b8168,edge=0xcbac73,
    rim=0xe7d59d,inner=0x6b7896,water=G.art(5.024,27.84,5.952,4.032,24,1.08)}

-- Keep the lawn outside the garden basin, including its brass rim.
local edges={}
function F.verge(g,x,z,c)
    for dz=-2,1 do for dx=-1,1 do
        if g:mid(x+dx,z+dz)==0x2d1 then
            local key=dz*3+dx
            if not edges[key] then
                local mask={}
                for j=0,15 do for i=0,15 do
                    if (i-7.5-dx*16)^2+(j-15.66-dz*16)^2>22^2 then mask[j*16+i]=true end
                end end
                edges[key]=mask
            end
            return g:sward(x,z,c,edges[key])
        end
    end end
end

function F.garden(m,g,x,z)
    local p=P.at(m,g,x+.5,z+1.01,x,z)
    p:foot(0,0,30,27,.73)
    p:shape(basin,glaze)
    head(m,g,x+.5,z+1.01,level/16,x,z,garden)
end

function F.lobby(m,g,x,z)
    head(m,g,x+.5,z+1.85,0,x,z,lobby)
end

-- Some rim stamps belong to two basins. Read their four quadrants
-- individually, without assuming the outline, centre or pool count.
function F.indoor(m,g,x,z,id,paint)
    if g.primary~="building__rom_082d4ecc" or id<0x3c6 or id>0x3df then return end
    local c=g:at(x,z)
    if c.coll~=7 then return end
    local ts=g.sources[c.pair]
    local tile=Art.tile(ts,id)
    local light=Art.pixel(ts,Art.tile(ts,0x3c8),8,8)
    local dark=Art.pixel(ts,Art.tile(ts,0x3c9),8,8)
    if not (tile and light and dark and light~=dark) then return end
    local jet=id==0x3de or id==0x3df
    local blocks={}
    if not jet then
        local wet=false
        for i=0,8,8 do for j=0,8,8 do
            local ink=Art.pixel(ts,tile,i+3,j+3)
            if ink==light or ink==dark then wet=true
            else blocks[#blocks+1]={i,j} end
        end end
        if not wet then return end
    end
    Water.basin(m,g,x,z,c,jet and 0x3c9 or id)
    paint[g.key(x,z)]=false
    if id==0x3de and g:mid(x,z+1)==0x3df then
        F.lobby(m,g,x,z)
    end
    if #blocks>0 then
        local p=P.at(m,g,x,z)
        for _,b in ipairs(blocks) do
            local a,t=b[1],b[2]
            p:box(a,0,t,a+8,4.86,t+8,0x747487)
            p:case(a+.021,4.79,t+.02,a+7.98,5.93,t+7.98,.33,0xb5b5a5,0xd6d6d6)
            p:case(a+.24,5.83,t+.25,a+7.76,6.41,t+7.75,.29,0xd6d6d6,bright)
            p:top(a+.56,a+7.44,t+.56,t+7.44,6.46,a+1.29,t+1.17,5.32,5.56,1.05)
            p:foot(a+4,t+4,6.8,6.8,.53)
        end
    end
    return true
end
return F
