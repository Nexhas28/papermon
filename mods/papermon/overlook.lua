-- Build the street with the outdoor generators, then place the whole
-- neighbourhood in roof coordinates. Keep the two gameplay grids separate.
local _,module=...
local Mesh=module("mesh")
local O={}

-- The sky is baked into the border art. Whole sky stamps must not
-- seed interior walls, and mixed stamps retain their rail and trim.
function O.trim(g)
    local sky=g:pixel(g.primary,g:mid(0,0),0,0)
    local view=g.overlook
    view.width=g.layout.trueWidth or g.layout.width
    local masks={}
    view.back=view.link.front
    for z=math.max(0,g.z0),g.z1 do
        if g.checkpoint then g.checkpoint(g) end
        for x=math.max(0,g.x0),math.min(view.width-1,g.x1) do
            local c=g:at(x,z)
            if z>=view.link.front then c.void=true
            elseif not c.void then
                local clear=masks[c.mid]
                if not clear then
                    clear={}
                    for j=0,15 do
                        for i=0,15 do
                            if g:pixel(c.pair,c.mid,i,j)==sky then clear[#clear+1]=j*16+i end
                        end
                    end
                    masks[c.mid]=clear
                end
                if #clear==256 then c.void=true
                else
                    view.back=math.min(view.back,z)
                    for _,pixel in ipairs(clear) do
                        g.padding=g.padding or {}
                        g.padding[#g.padding+1]={(x-g.x0)*16+pixel%16+.5,
                            (z-g.z0)*16+math.floor(pixel/16)+.5,0,0,0,0}
                    end
                end
            end
        end
    end
end

-- Bake the city's ground contacts at shared tile corners. The live
-- contact map stays in deck coordinates for the player and furniture.
local function groundShade(city)
    local shade={}
    for _,c in ipairs(city.contacts) do
        local x,z,w,h,a=unpack(c)
        for j=math.ceil(z-h),math.floor(z+h) do
            for i=math.ceil(x-w),math.floor(x+w) do
                local key=city.key(i,j)
                local r=((x-i)/w)^2+((z-j)/h)^2
                shade[key]=math.min(shade[key] or 1,1-a*.75*math.exp(-2*r))
            end
        end
    end
    return shade
end

function O.draw(m,g,draw)
    local view=g.overlook
    local city,link=view.field,view.link
    local street=Mesh.new(g.texture,city.x0,city.z0-city.atlasRow)
    city.roofLink={door=link.door,row=link.row,span=link.front-(view.deckBack or view.back),width=view.width}
    draw(street,city)
    local host=city.hostBuilding
    if not host or not host.envelope then return end
    local wall=host.envelope
    local scale=view.width/host.w
    -- Only the supporting building spans the expanded playable deck.
    -- Keep the city at one unit per tile, centred under the deck.
    local centre=host.x+host.w*.5
    local front=link.front-(wall.front-wall.rear)*(scale-1)*.5
    view.depth=wall.height*scale
    view.host=host
    local function project(x,y,z)
        return view.width*.5+(x-centre),y-view.depth,front+(z-wall.front)
    end
    local offset=#m.vertices
    local shade=groundShade(city)
    for index,v in ipairs(street.vertices) do
        if g.checkpoint and index%2048==0 then g.checkpoint(g) end
        if v[2]==0 and v[9]==5 then
            local value=shade[city.key(v[1],v[3])] or 1
            for i=10,12 do v[i]=v[i]*value end
        end
        if index>=host.firstVertex and index<=host.lastVertex then
            v[1]=(v[1]-host.x)*scale
            v[2]=(v[2]-wall.height)*scale
            v[3]=link.front+(v[3]-wall.front)*scale
        else
            v[1],v[2],v[3]=project(v[1],v[2],v[3])
        end
        m.vertices[#m.vertices+1]=v
    end
    for _,i in ipairs(street.indices) do m.indices[#m.indices+1]=offset+i end
    m.hasGlass=m.hasGlass or street.hasGlass
    for _,build in ipairs(city.instanceOrder or {}) do
        g.instances=g.instances or {}
        g.instanceOrder=g.instanceOrder or {}
        local rows=g.instances[build]
        if not rows then
            rows={}
            g.instances[build]=rows
            g.instanceOrder[#g.instanceOrder+1]=build
        end
        for _,r in ipairs(city.instances[build]) do
            r[1],r[2],r[3]=project(r[1],r[2],r[3])
            r[9]=r[9]+city.atlasRow
            rows[#rows+1]=r
        end
    end
    for _,point in ipairs(city.padding or {}) do
        g.padding=g.padding or {}
        point[2]=point[2]+city.atlasRow*16
        g.padding[#g.padding+1]=point
    end
    view.field=nil
end
return O
