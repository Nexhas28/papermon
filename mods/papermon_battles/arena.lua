-- Draw a battle scene. A venue lists its models, floor and light. The shadow
-- map and the floor are painted once when the venue opens. After that a frame
-- only draws the models and the lens.
local mod,module=...
local G=love.graphics
local Venues=module("arenas")
local Forms=module("arenaforms")
local A={}
-- The safe area every venue is composed for. Wider and taller windows see
-- more of the scene around it.
A.W,A.H=1280,720
A.focal,A.horizon,A.eye=900,262,1.9
local mobile=G.getRendererInfo()=="OpenGL ES"
local instanced=not mobile and G.drawInstanced and G.getSupported and (G.getSupported() or {}).instancing
local shader,lens,gather
local open,previous,sheet
local mapSize,floorSize=1024,1024
local defaultMap={-15,1,30,30}
local defaultFocus={12.5,36,2.6,4.0}
local defaultMoss={.38,.46,.21}
local defaultCloud={1,1,1}
local defaultWarmth={1.03,1.0,.96}
local defaultTint={1,1,1}
local lensVec={0,0,0,0}
local strideVec={0,0}
local hasCache,uState={},{}

local function resetState()
    for k in pairs(uState) do uState[k]=nil end
end

local language=mobile and G.getSupported and G.getSupported().glsl3 and "#pragma language glsl3\n" or ""
local function releaseObj(o)
    if o and o.release then o:release() end
end

local function setup()
    if shader then return end
    local scene,floor,glass=
        assert(mod:read("arena.glsl")),assert(mod:read("arenafloor.glsl")),assert(mod:read("arenalens.glsl"))
    local ok,err=pcall(function()
        gather=G.newShader(language.."#define GATHER\n"..glass)
        lens=G.newShader(language..glass)
        A.floor=G.newShader(language..floor)
        shader=G.newShader(language..(instanced and "#define INSTANCED\n" or "")..scene)
    end)
    if not ok then
        releaseObj(gather);releaseObj(lens);releaseObj(A.floor);releaseObj(shader)
        gather,lens,A.floor,shader=nil,nil,nil,nil
        hasCache={}
        resetState()
        error(err,0)
    end
    hasCache={}
    resetState()
end

local function mesh(shape)
    local m=G.newMesh(Forms.format,shape.vertices,"triangles","static")
    m:setVertexMap(shape.indices)
    return m
end

function A.project(x,y,z)
    local k=A.focal/z
    return A.W/2+x*k,A.horizon-(y-A.eye)*k,k
end

local function send(sh,name,...)
    local caps=hasCache[sh]
    if not caps then caps={};hasCache[sh]=caps end
    local ok=caps[name]
    if ok==nil then ok=sh:hasUniform(name) and true or false;caps[name]=ok end
    if ok then sh:send(name,...) end
end

-- Each tree, tuft and stone has a fixed placement. Send all the copies
-- of a model together, both for the shadow map and in the moving scene.
local placements={{"site","float",4},{"pose","float",4},{"tone","float",4}}
local function batch(list,own)
    local batches,byMesh={},{}
    for _,q in ipairs(list) do
        local group=byMesh[q.mesh]
        if not group then
            group={mesh=q.mesh,cast=q.cast,rows={}}
            byMesh[q.mesh]=group
            batches[#batches+1]=group
        end
        local s,p,t=q.site,q.pose,q.tone
        group.rows[#group.rows+1]={s[1],s[2],s[3],0,p[1],p[2],p[3],0,t[1],t[2],t[3],t[4]}
    end
    for _,group in ipairs(batches) do
        local stream=own(G.newMesh(placements,group.rows,"points","static"))
        for _,attr in ipairs(placements) do group.mesh:attachAttribute(attr[1],stream,"perinstance") end
        group.count,group.rows=#group.rows,nil
    end
    return batches
end
local function models(list,shadow)
    if uState.shadowPass~=shadow then
        shader:send("shadowPass",shadow)
        uState.shadowPass=shadow
    end
    for _,q in ipairs(list) do
        if not shadow or q.cast then
            if q.count then
                G.drawInstanced(q.mesh,q.count)
            else
                shader:send("site",q.site)
                shader:send("pose",q.pose)
                shader:send("tone",q.tone)
                G.draw(q.mesh)
            end
        end
    end
end

local function reset()
    G.origin()
    G.setScissor()
    G.setShader()
    G.setDepthMode()
    G.setMeshCullMode("none")
    G.setColorMask(true,true,true,true)
    G.setColor(1,1,1,1)
    G.setBlendMode("replace","premultiplied")
end

local function release(scene)
    for _,object in ipairs(scene.own) do object:release() end
end

local function build(name)
    local venue=Venues[name]
    local scene={name=name,venue=venue,own={},list={}}
    local function own(object) scene.own[#scene.own+1]=object;return object end
    -- Some venues use the same model with and without a cast shadow.
    local shapes={[true]={},[false]={}}
    local function add(list,form,x,z,size,options)
        options=options or {}
        if form.animated or (options.sway or 0)>0 then scene.animated=true end
        local cast=options.cast~=false
        local m=shapes[cast][form]
        if not m then m=own(mesh(form));shapes[cast][form]=m end
        local t=options.tint or defaultTint
        list[#list+1]={mesh=m,site={x,options.y or 0,z,0},
            pose={size,size*(options.tall or 1),options.turn or 0,0},
            tone={t[1],t[2],t[3],not mobile and options.sway or 0},contact=options.contact,cast=cast}
    end
    local ok,err=pcall(function()
        reset()
        local area=venue.area or {-16,1,32,32}
        scene.area=area
        -- One huge quad for the ground and one behind everything.
        local base=Forms.new()
        local water=venue.water
        local tint=water or {1,1,1}
        local kind=water and 7 or 4
        local a=base:vertex(-70,0,58,kind,tint[1],tint[2],tint[3])
        local b=base:vertex(70,0,58,kind,tint[1],tint[2],tint[3])
        local c=base:vertex(70,0,.9,kind,tint[1],tint[2],tint[3])
        local d=base:vertex(-70,0,.9,kind,tint[1],tint[2],tint[3])
        base:quad(a,d,c,b)
        base:smooth()
        for _,q in ipairs(base.vertices) do q[4],q[5],q[6]=0,1,0 end
        if not venue.indoors then
            local z=57.5
            local function corner(x,y)
                return base:vertex(x,y,z,5,1,1,1,0,x*A.focal/z/A.H,(y-A.eye)*A.focal/z/A.horizon)
            end
            base:quad(corner(-90,-20),corner(90,-20),corner(90,70),corner(-90,70))
        end
        add(scene.list,base,0,0,1,{cast=false})
        venue.place(function(form,x,z,size,options) add(scene.list,form,x,z,size,options) end)
        local floor=own(G.newCanvas(floorSize,floorSize,{dpiscale=1,mipmaps="manual"}))
        floor:setFilter("linear","nearest")
        floor:setMipmapFilter("linear")
        floor:setWrap("mirroredrepeat","mirroredrepeat")
        scene.floor=floor
        G.setCanvas(floor)
        G.clear(0,0,0,1)
        local paint=A.floor
        G.setShader(paint)
        send(paint,"floorArea",area)
        send(paint,"texels",{floorSize,floorSize})
        for key,value in pairs(venue.floor) do send(paint,key,value) end
        G.draw(own(G.newCanvas(1,1,{dpiscale=1})),0,0,0,floorSize,floorSize)
        G.setShader()
        -- Settle each model on the ground with a soft dark rim.
        G.setBlendMode("multiply","premultiplied")
        for _,q in ipairs(scene.list) do
            local r=q.contact
            if r then
                local x=(q.site[1]-area[1])/area[3]*floorSize
                local y=(q.site[3]-area[2])/area[4]*floorSize
                for i=1,7 do
                    local k=1-.085*(q.contactDepth or 1)
                    G.setColor(k,k,k*1.012,1)
                    G.ellipse("fill",x,y,r*(.45+i*.1)/area[3]*floorSize,r*(.40+i*.09)/area[4]*floorSize,24)
                end
            end
        end
        -- Daylight falls through the windows in slanted panes.
        G.setBlendMode("add","alphamultiply")
        G.setColor(1,.93,.76,.13)
        for _,q in ipairs(venue.pools or {}) do
            for j=0,1 do for i=0,1 do
                local corners={}
                for _,at in ipairs({{0,0},{.86,0},{.86,.92},{0,.92}}) do
                    local u,v=i+at[1],j+at[2]
                    corners[#corners+1]=(q[1]+u*.95+v*.42-area[1])/area[3]*floorSize
                    corners[#corners+1]=(q[2]-v*1.25-area[2])/area[4]*floorSize
                end
                G.polygon("fill",corners)
            end end
        end
        reset()
        G.setCanvas()
        floor:generateMipmaps()
        if instanced then scene.list=batch(scene.list,own) end
        local map=own(G.newCanvas(mapSize,mapSize,{dpiscale=1}))
        map:setFilter("nearest","nearest")
        scene.map=map
        G.setCanvas({map,depth=true})
        G.clear(0,0,0,1,0,1)
        G.setDepthMode("less",true)
        G.setShader(shader)
        scene.light=venue.light
        shader:send("toLight",venue.light)
        shader:send("mapArea",venue.map or defaultMap)
        send(shader,"moment",0)
        uState.moment=0
        G.scale(mapSize,mapSize)
        models(scene.list,true)
    end)
    if not ok then
        release(scene)
        error(err,0)
    end
    return scene
end

-- Docking a Switch resets the display without updating the mode serial.
local hasResolution,resolution=pcall(function()
    if not require("src.core.Platform").isNX() then return require("src.core.FaithfulRes") end
end)
if not hasResolution or type(resolution)~="table" then resolution={} end
local mode=resolution.modeSerial
local boundScene
-- How often a venue could not be built. Each battle there may try again.
local failed={}
-- Prepare a venue ahead of its first frame. Returns false when it can't.
function A.open(name)
    -- Setting a window mode clears all canvases, even at the same size.
    if mode~=resolution.modeSerial then
        A.dispose()
        mode=resolution.modeSerial
    end
    if open and open.name==name then return true end
    if (failed[name] or 0)>=3 or not Venues[name] then return false end
    -- Both a switch and a failed shadow pass invalidate the shared lighting.
    boundScene=nil
    if previous and previous.name==name then
        open,previous=previous,open
        return true
    end
    -- Make room before building so at most two venues own textures and meshes.
    if previous then release(previous);previous=nil end
    G.push("all")
    local ok,result=pcall(function() setup();return build(name) end)
    G.pop()
    if not ok then
        failed[name]=(failed[name] or 0)+1
        print("[papermon_battles] Battle scene "..name..": "..tostring(result))
        return false
    end
    failed[name]=nil
    -- Keep only the active venue if we cannot detect lost textures.
    if open and mode==nil then release(open);open=nil end
    previous,open=open,result
    return true
end

local function uniforms(scene,scale,ox,oy,time)
    if uState.moment~=time then
        shader:send("moment",time)
        uState.moment=time
    end
    if boundScene~=scene then
        local v=scene.venue
        shader:send("toLight",v.light)
        shader:send("mapArea",v.map or defaultMap)
        shader:send("heights",scene.map)
        shader:send("floorArt",scene.floor)
        shader:send("floorArea",scene.area)
        shader:send("sunColor",v.sun)
        shader:send("skyColor",v.sky)
        shader:send("bounceColor",v.bounce)
        shader:send("hazeColor",v.hazeColor)
        shader:send("haze",v.haze)
        shader:send("focus",v.focus or defaultFocus)
        send(shader,"zenith",v.zenith or v.hazeColor)
        send(shader,"mossColor",v.moss or defaultMoss)
        send(shader,"lichen",v.lichen or 1)
        send(shader,"cloudColor",v.cloud or defaultCloud)
        boundScene=scene
    end
    local l1,l2,l3,l4=A.focal*scale,oy+A.horizon*scale,ox+A.W/2*scale,A.eye
    if uState.l1~=l1 or uState.l2~=l2 or uState.l3~=l3 or uState.l4~=l4 then
        lensVec[1],lensVec[2],lensVec[3],lensVec[4]=l1,l2,l3,l4
        shader:send("lens",lensVec)
        uState.l1,uState.l2,uState.l3,uState.l4=l1,l2,l3,l4
    end
end

-- Limit the multisampled backdrop to a 1080p safe area on dense displays.
-- The sprites, effects and type are composed at the window's own resolution.
local daylight={0,0,0}
local function releaseSheet()
    if not sheet then return end
    releaseObj(sheet.raw);releaseObj(sheet.half);releaseObj(sheet.view)
    sheet=nil
    uState.soft=nil
end
local function makeSheet(w,h,hw,hh)
    local raw,half,view
    local ok,err=pcall(function()
        raw=G.newCanvas(w,h,{dpiscale=1,msaa=mobile and 0 or 4})
        half=G.newCanvas(hw,hh,{dpiscale=1})
        view=G.newCanvas(w,h,{dpiscale=1})
        raw:setFilter("linear","linear")
        half:setFilter("linear","linear")
        view:setFilter("linear","linear")
    end)
    if not ok then
        releaseObj(raw);releaseObj(half);releaseObj(view)
        error(err,0)
    end
    return {raw=raw,rawTarget={raw,depth=true},half=half,view=view,w=w,h=h,hw=hw,hh=hh}
end
local function drawInner(scene,w,h,scale,ox,oy,moment,same,shade)
    reset()
    if not sheet or sheet.w~=w or sheet.h~=h then
        releaseSheet()
        sheet=makeSheet(w,h,math.ceil(w/2),math.ceil(h/2))
    end
    if not same then
        G.setCanvas(sheet.rawTarget)
        local back=scene.venue.hazeColor
        G.clear(back[1],back[2],back[3],1,0,1)
        G.setDepthMode("less",true)
        G.setShader(shader)
        uniforms(scene,scale,ox,oy,moment)
        models(scene.list,false)
        reset()
        G.setCanvas(sheet.half)
        G.setShader(gather)
        local sx,sy=8.5*scale/w,8.5*scale/h
        if uState.sx~=sx or uState.sy~=sy then
            strideVec[1],strideVec[2]=sx,sy
            gather:send("stride",strideVec)
            uState.sx,uState.sy=sx,sy
        end
        G.draw(sheet.raw,0,0,0,sheet.hw/w,sheet.hh/h)
        sheet.scene,sheet.scale,sheet.ox,sheet.oy,sheet.moment=scene,scale,ox,oy,moment
    end
    -- A change of hour only affects this last pass. The clock reuses its
    -- colour table, so keep the three values that were actually drawn.
    G.setCanvas(sheet.view)
    G.setShader(lens)
    local v=scene.venue
    if uState.soft~=sheet.half then
        send(lens,"soft",sheet.half)
        uState.soft=sheet.half
    end
    local warmth=v.warmth or defaultWarmth
    if uState.warmth~=warmth then
        send(lens,"warmth",warmth)
        uState.warmth=warmth
    end
    if uState.sr~=shade[1] or uState.sg~=shade[2] or uState.sb~=shade[3] then
        send(lens,"shade",shade)
        uState.sr,uState.sg,uState.sb=shade[1],shade[2],shade[3]
    end
    local vig=v.vignette or .34
    if uState.vig~=vig then
        send(lens,"vignette",vig)
        uState.vig=vig
    end
    G.draw(sheet.raw)
end
function A.draw(w,h,scale,ox,oy,time,shade)
    local scene=open
    if not scene then return end
    local k=math.min(1,1.5/scale,2560/math.max(w,h))
    w,h=math.max(1,math.floor(w*k+.5)),math.max(1,math.floor(h*k+.5))
    scale,ox,oy=scale*k,ox*k,oy*k
    -- Phones keep the scene still. Desktops can reuse the same picture
    -- anywhere there is no wind, moving water or sky.
    local moment=not mobile and scene.animated and time%4096 or 0
    local same=sheet and sheet.scene==scene and sheet.w==w and sheet.h==h
        and sheet.scale==scale and sheet.ox==ox and sheet.oy==oy and sheet.moment==moment
    shade=shade or daylight
    if same and sheet.r==shade[1] and sheet.g==shade[2] and sheet.b==shade[3] then return sheet.view end
    G.push("all")
    local ok,err=pcall(drawInner,scene,w,h,scale,ox,oy,moment,same,shade)
    G.pop()
    if not ok then error(err,0) end
    sheet.r,sheet.g,sheet.b=shade[1],shade[2],shade[3]
    return sheet.view
end

function A.dispose()
    releaseSheet()
    if open then release(open);open=nil end
    if previous then release(previous);previous=nil end
    boundScene=nil
    failed={}
    releaseObj(gather);releaseObj(lens);releaseObj(A.floor);releaseObj(shader)
    gather,lens,A.floor,shader=nil,nil,nil,nil
    hasCache={}
    resetState()
end

-- The row where something stands, given the row for level ground.
function A.stand(row) return row-(open and open.venue.stand or 0)*(row-A.horizon)/A.eye end
function A.indoors() return open and open.venue.indoors end
return A
