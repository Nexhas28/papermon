-- Gen 2 supplies a palette-resolved map image and a sorted billboard pass.
-- Keep both live so room decorations and sprite changes follow the host.
local mod,module=...
local Camera=module("camera")
local Bedroom=module("bedroom")
local Playfield=require("src.render.Playfield")
local G=love.graphics
local J={}
local route,ground,rows,edges,blocksCopy,uBorderFocus
local function sameBlocks(a,b)
    if not b or #a~=#b then return false end
    for i=1,#a do if a[i]~=b[i] then return false end end
    return true
end

local function clearEdges()
    for _,edge in ipairs(edges or {}) do
        if edge.mesh then edge.mesh:release() end
    end
    edges=nil
end
local canvas,rear,front,shader,project,layout

function J.disposeField(release)
    release(canvas,rear,front,shader,route)
    clearEdges()
    route,ground,rows,blocksCopy=nil,nil,nil,nil
    canvas,rear,front,shader,project,layout=nil,nil,nil,nil,nil,nil
end

local function prepare(w,h,width,height,level,dpi,outdoor)
    if project and project.w==w and project.h==h and project.width==width and project.height==height
        and project.outdoor==outdoor and project.level==level and project.dpi==dpi then return project end
    if canvas then canvas:release() end
    -- If the new canvas is refused, returning to the old size must not reuse this one.
    canvas,project=nil,nil
    local span=outdoor and height or math.max(height+.6,(width+1.6)*h/w)
    local cam=Camera.new(nil,level==1 and 1 or 3,h/span,span)
    local focus={width/2,height/2}
    local function point(x,z,lift)
        local dx,dy,_,unit=Camera.project(cam,x-focus[1],lift or 0,z-focus[2])
        return w/2+dx,h/2+dy,unit/16
    end
    canvas=G.newCanvas(w,h,{dpiscale=dpi})
    shader=shader or G.newShader(assert(mod:read("room.glsl")))
    shader:send("camera",cam)
    shader:send("centre",{w/2,h/2})
    project={focus=focus,outdoor=outdoor,w=w,h=h,width=width,height=height,level=level,dpi=dpi,point=point}
    return project
end

local function prepareRoute(world)
    local Route=module("route")
    local blocks=world.map.blocks
    if not route or not sameBlocks(blocks,blocksCopy) then
        local mesh
        mesh,ground,rows=Route.build(world.mapImage,world.map)
        if not mesh then return false end
        route=mesh:upload(route)
        blocksCopy={}
        for i=1,#blocks do blocksCopy[i]=blocks[i] end
        clearEdges()
    end
    local neighbors=world.neighbors
    if edges then
        if #edges~=#neighbors+1 then clearEdges() end
        for i,nb in ipairs(neighbors) do
            local edge=edges and edges[i+1]
            if not edge or edge.id~=nb.id or edge.x~=nb.ox or edge.z~=nb.oy then
                clearEdges()
                break
            end
        end
    end
    if not edges then edges=Route.surround(world.mapImage,world.map,neighbors) end
    return true
end

function J.render(ctx)
    local world=ctx.state
    if not world or not world.map or not world:isCrystal()
        or not world.mapImage or world.bgOverlay or world.fade then return end
    local outdoor=world.map.id=="ROUTE_29"
    if not outdoor and world.map.id~="PLAYERS_HOUSE_2F" then return end
    local width,height=world.mapImage:getDimensions()
    local dpi=Playfield.ratio()
    if outdoor then
        if width~=world.map.widthCells*16 or height~=world.map.heightCells*16 or not prepareRoute(world) then return end
        width,height=ctx.vw,ctx.vh
    else
        if width~=128 or height~=96 then return end
        local blocks=world.map.def.blocks
        -- Only slot occupancy changes the mesh. Variants reuse the live UVs.
        local installed=blocks[9]~=5
        local plant,poster=blocks[12]~=5,blocks[4]~=2
        local key=(installed and 1 or 0)+(plant and 2 or 0)+(poster and 4 or 0)
        if layout~=key then
            local back,near=Bedroom.build(world.mapImage,installed,plant,poster)
            rear,front=back:upload(rear),near:upload(front)
            layout=key
        end
    end
    local room=prepare(ctx.width,ctx.height,width/16,height/16,ctx.level,dpi,outdoor)
    if outdoor then
        room.focus[1],room.focus[2]=(ctx.cam.x+width/2)/16,(ctx.cam.y+height/2)/16
    end
    shader:send("focus",room.focus)
    G.setCanvas({canvas,depth=true})
    G.origin()
    G.setShader()
    G.setScissor()
    G.clear(.055,.047,.085,1,0,1)
    local function draw(mesh,image,depth)
        G.setShader(shader)
        G.setDepthMode(depth or "less",true)
        mesh:setTexture(image or world.mapImage)
        G.draw(mesh)
        mesh:setTexture()
        G.setDepthMode()
        G.setShader()
    end
    local drawn=0
    if outdoor then
        G.setColor(1,1,1,1)
        local patch=module("route").patch
        local x,z=unpack(room.focus)
        local dx,dz=room.width*.65,room.height*.8+2
        local border,cells=edges[1].mesh,edges[1].cells
        if border then
            -- Leave out forest cells under a connected map, so the map needs no
            -- 'always' depth and crowns south of it still overlap it.
            local covered={}
            for k,nb in ipairs(world.neighbors) do
                local w,h=nb.image:getDimensions()
                covered[k]={nb.ox/16,nb.oy/16,(nb.ox+w)/16,(nb.oy+h)/16}
            end
            local start,count=0,0
            local function flush()
                if count>0 then
                    border:setDrawRange(start,count)
                    draw(border)
                end
                count=0
            end
            for j=math.floor((z-dz)/patch)*patch,z+dz,patch do
                for i=math.floor((x-dx)/patch)*patch,x+dx,patch do
                    if i<0 or j<0 or i>=world.map.widthCells or j>=world.map.heightCells then
                        uBorderFocus=uBorderFocus or {0,0}
                        uBorderFocus[1],uBorderFocus[2]=x-i,z-j
                        shader:send("focus",uBorderFocus)
                        -- Cells are consecutive in the index buffer, so kept runs share one draw.
                        for _,c in ipairs(cells) do
                            local cx,cz,hidden=i+c[1],j+c[2],false
                            for _,r in ipairs(covered) do
                                if cx+1>r[1] and cx<r[3] and cz+2>r[2] and cz<r[4] then hidden=true break end
                            end
                            if hidden then flush()
                            elseif count==0 then start,count=c[3],c[4]
                            else count=count+c[4] end
                        end
                        flush()
                    end
                end
            end
            shader:send("focus",room.focus)
        end
        for i,nb in ipairs(world.neighbors) do draw(edges[i+1].mesh,nb.image) end
        route:setDrawRange(1,ground)
        draw(route)
        drawn=ground
    else
        local left,edge,pixel=room.point(0,room.height)
        G.setColor(.19,.13,.14,1)
        G.rectangle("fill",left,edge-1,ctx.width-2*left,3*pixel+1)
        G.setColor(.35,.25,.19,1)
        G.rectangle("fill",left,edge-1,ctx.width-2*left,pixel+1)
        G.setColor(1,1,1,1)
        draw(rear)
    end
    -- Interleave scenery with the host's ordered billboards at their feet.
    local function through(z)
        if outdoor then
            local stop=rows[math.min(#rows,math.floor(z/16))] or ground
            if stop>drawn then
                route:setDrawRange(drawn+1,stop-drawn)
                draw(route)
                drawn=stop
            end
        elseif drawn==0 and z>64 then
            draw(front)
            drawn=1
        end
    end
    if not world.peopleHidden then
        local p=world.player
        if not (world.playerHidden or world.playerMasked or world:flyHides()) then
            local z,lift,light=p.py+16,0,1
            if not outdoor then z,lift,light=Bedroom.stairPose(p.px+8,z) end
            local x,y,scale=room.point((p.px+8)/16,z/16,lift/16)
            G.setColor(.12,.06,.10,.32*light)
            G.ellipse("fill",x,y-4*scale,6*scale,1.6*scale)
            G.setColor(1,1,1,1)
        end
        -- drawPeople converts its scale to physical pixels before calling
        -- the billboard. Request one physical pixel per source pixel.
        G.scale(dpi,dpi)
        -- The host floors the camera offset at that scale, so undo the same integer offset.
        local sx,sy=math.floor(-ctx.cam.x),math.floor(-ctx.cam.y)
        world:drawPeople(1/dpi,function(fx,fy,body)
            local wx,wz=fx-sx,fy-sy
            G.push("all")
            G.origin()
            G.setColor(1,1,1,1)
            through(wz)
            G.pop()
            local z,lift,light=wz,0,1
            if not outdoor and wx==p.px+8 and wz==p.py+16 then z,lift,light=Bedroom.stairPose(wx,wz) end
            local x,y,scale=room.point(wx/16,z/16,lift/16)
            -- The two doll slots sit at the centre of the raised table.
            if not outdoor and wz==80 and wx>=64 and wx<96 then y=y-4*scale end
            G.push("all")
            G.setColor(light,light,light,1)
            G.translate(x,y)
            G.scale(scale,scale)
            G.translate(-fx,-fy)
            body()
            G.pop()
        end)
    end
    G.origin()
    through(math.huge)
    G.discard(false,true)
    return canvas
end
return J
