-- Reuse each repeated prop in both the light and camera passes. UVs are
-- relative to the prop's material sample in the live patch, in map units.
local _,module = ...
local Mesh = module("mesh")
local G = love.graphics
local I = {}
local format = {
    {"Placement","float",4}, -- centre.xyz, brightness
    {"Dimensions","float",3},
    {"MaterialUV","float",2}
}
local models = {}
local unit = {getDimensions=function() return 16,16 end}

function I.place(g,build,x,y,z,sx,sy,sz,u,v,value)
    if g.grade then y=y+g.grade(z)
    elseif g.lift then y=y+g.lift end
    local batches=g.instances
    if not batches then
        batches={}
        g.instances=batches
        g.instanceOrder={}
    end
    local rows=batches[build]
    if not rows then
        rows={}
        batches[build]=rows
        -- A hash-table walk changes with each shader reload. Keep the
        -- traversal order for all three passes, including contact edges.
        g.instanceOrder[#g.instanceOrder+1]=build
    end
    rows[#rows+1]={x,y,z,value or 1,sx,sy,sz,(u or g.x0)-g.x0,(v or g.z0)-g.z0}
end

-- Vertex streams and texture bindings are written in place. If a
-- driver rejects a write, no cached model can safely retain that state.
local function releaseModels(pool)
    for _,model in pairs(pool) do
        if model.mesh then model.mesh:release() end
        if model.cast then model.cast.mesh:release() end
        if model.stream then model.stream:release() end
        if model.views then
            for _,view in pairs(model.views) do view.stream:release() end
        end
    end
end
function I.discard()
    releaseModels(models)
    models={}
end
function I.releasePrivate(g)
    if g.privateModels then
        releaseModels(g.privateModels)
        g.privateModels=nil
    end
end
I.disposeField=I.discard

-- Only the colour pass needs distinct normals and tints at a crease.
-- Share the position, wind material and atlas samples in the sun pass
-- without changing the triangles, their order or their alpha tests.
local function shadowMesh(shape,g)
    local cast=Mesh.new(unit)
    cast.texture=shape.texture
    local points,indices,byX,remap=cast.vertices,cast.indices,{},{}
    for i,v in ipairs(shape.vertices) do
        if g.checkpoint and i%256==0 then g.checkpoint(g) end
        local list=byX[v[1]]
        if not list then
            list={}
            byX[v[1]]=list
        end
        for _,id in ipairs(list) do
            local q=points[id]
            if v[2]==q[2] and v[3]==q[3] and v[4]==q[4] and v[5]==q[5] and v[9]==q[9]
                and v[13]==q[13] and v[14]==q[14] and v[15]==q[15] and v[16]==q[16] then
                remap[i]=id
                break
            end
        end
        if not remap[i] then
            local id=#points+1
            points[id],list[#list+1],remap[i]=v,id,id
        end
    end
    for i,id in ipairs(shape.indices) do indices[i]=remap[id] end
    return cast
end
local function buildModel(pool,build,g)
    local model=pool[build]
    if not model then
        local shape=Mesh.new(unit)
        shape.solids={}
        build(shape)
        if g.checkpoint then g.checkpoint(g) end
        shape:join(g)
        shape.texture=g.texture
        if not g.compact then shape:reverse() end
        local cast
        if shape.canopy and not g.compact and pool==models and G.drawInstanced and G.getSupported().instancing~=false then
            cast=shadowMesh(shape,g)
        end
        -- Yield while both prototypes are CPU data. Once either mesh is
        -- allocated, finish the pair and publish it without suspending.
        local bounds=Mesh.bounds(shape)
        if g.checkpoint then g.checkpoint(g) end
        model={bounds=bounds,mesh=shape:upload()}
        if cast then
            model.views={}
            model.cast={mesh=cast:upload()}
        end
        model.fieldOnly=shape.fieldOnly
        model.opaque=true
        for _,v in ipairs(shape.vertices) do
            if not Mesh.opaqueModel(v[9]) then model.opaque=false;break end
        end
        pool[build]=model
    end
    return model
end
local function measureBatch(rows,box)
    if rows.batchBounds then return rows.batchBounds end
    local minX,maxX,minZ,maxZ=math.huge,-math.huge,math.huge,-math.huge
    for _,row in ipairs(rows) do
        local rx,rz,sx,sz=row[1],row[3],row[5],row[7]
        local x0,x1=rx+box[1]*sx-.25,rx+box[4]*sx+.25
        local z0,z1=rz+box[3]*sz-.25,rz+box[6]*sz+.25
        if x0<minX then minX=x0 end
        if x1>maxX then maxX=x1 end
        if z0<minZ then minZ=z0 end
        if z1>maxZ then maxZ=z1 end
    end
    local bounds={minX=minX,maxX=maxX,minZ=minZ,maxZ=maxZ}
    rows.batchBounds=bounds
    return bounds
end
-- Prebuild uncached instance prototypes and batch bounds during staged
-- background ticks without altering the live texture or stream bindings.
function I.stage(g)
    if not g.instances or not g.checkpoint then return end
    for _,build in ipairs(g.instanceOrder) do
        local rows=g.instances[build]
        local model=buildModel(models,build,g)
        measureBatch(rows,model.bounds)
        g.checkpoint(g)
    end
end
local function bind(model,stream)
    if model.bound==stream then return end
    model.bound=nil
    for _,att in ipairs(format) do
        model.mesh:attachAttribute(att[1],stream,"perinstance")
    end
    model.bound=stream
end
-- Placements start at the back of the map. Reverse them together with the
-- models and their triangles (Mesh.reverse), so nearby trees are drawn first.
local function flip(list)
    local i,j=1,#list
    while i<j do
        list[i],list[j]=list[j],list[i]
        i,j=i+1,j-1
    end
end
-- Drivers without per-instance attributes reuse the same GPU model.
-- Submitting one placement at a time avoids expanding a forest into
-- hundreds of thousands of temporary Lua vertex tables on a cache swap.
function I.upload(g,isolated)
    -- Interiors must preserve the outdoor placement streams.
    local pool=isolated and {} or models
    for build,model in pairs(pool) do
        if model.mesh and not (g.instances and g.instances[build]) then
            model.mesh:setTexture(nil)
            if model.cast then model.cast.mesh:setTexture(nil) end
        end
    end
    if not g.instances then return end
    if isolated then g.privateModels=pool end
    local supported=G.drawInstanced and G.getSupported().instancing~=false
    g.draws={}
    if not g.compact then flip(g.instanceOrder) end
    for _,build in ipairs(g.instanceOrder) do
        local rows=g.instances[build]
        if not g.compact then flip(rows) end
        local model=buildModel(pool,build,g)
        local count=#rows
        local batch={model.mesh,count,nil,measureBatch(rows,model.bounds),opaque=model.opaque,fieldOnly=model.fieldOnly}
        if not supported or (not isolated and (count>=16 or g.compact)) then
            batch.rows,batch.bounds=rows,model.bounds
            g.filterInstances=true
        end
        if supported then
            if not model.stream or model.stream:getVertexCount()<count then
                local previous=model.stream
                model.stream=G.newMesh(format,math.max(32,math.ceil(count*1.25)),"points","dynamic")
                if previous then previous:release() end
            end
            bind(model,model.stream)
            if model.cast then
                batch.cast=model.cast.mesh
                batch.cast:setTexture(g.texture)
                bind(model.cast,model.stream)
            end
            if batch.rows then
                batch.stream=model.stream
                if model.views then
                    batch.canopy=model
                    g.hasCanopy=true
                end
            else
                model.stream:setVertices(rows)
            end
        else
            g.manual=true
        end
        g.draws[#g.draws+1]=batch
        model.mesh:setTexture(g.texture)
    end
    g.instances,g.instanceOrder=nil,nil
end

-- A shorter prefix still matches. Keep the suffix until a changed row
-- needs an upload. On the fallback path draw directly from these rows.
local function publish(batch,visible,count,changed)
    if not changed then return end
    for i=#visible,count+1,-1 do visible[i]=nil end
    if batch.stream then
        batch.visible=nil
        batch.stream:setVertices(visible)
    end
    batch.visible=visible
end

-- Select a camera-visible prefix followed by offscreen shadow casters.
-- Bound both ends of a model in view space. Include its inverted height
-- near water, and allow for wind and one tile of camera rounding.
local function selectRows(batch,x,z,cam,width,height,slope,extent,across,reflect)
    local visible,casters=batch.visible or {},batch.casters or {}
    local count,extra,changed=0,0,false
    local b=batch.bounds
    local s,c,inv=cam[1],cam[2],cam[4]
    local top,bottom=height*cam.originY,height*(1-cam.originY)
    local half=width*.5
    local sx,sz=slope[1],slope[2]
    local rx,rz=across*.5+2,extent*.5+2
    local turn=cam.turn
    for _,row in ipairs(batch.rows) do
        local dx,dz=row[1]-x,row[3]-z
        local left,right=dx+b[1]*row[5],dx+b[4]*row[5]
        local far,near=dz+b[3]*row[7],dz+b[6]*row[7]
        -- The sun's casters stay on the world axes; the view may be turned.
        local vl,vr,vf,vn=left,right,far,near
        if turn then vl,vr,vf,vn=Mesh.turnBox(cam,left,right,far,near) end
        local lo,hi=row[2]+b[2]*row[6],row[2]+b[5]*row[6]
        local low,high=lo-cam.lift,hi-cam.lift
        if reflect then
            local rise=math.max(math.abs(lo),math.abs(hi))
            low,high=-rise-cam.lift,rise-cam.lift
        end
        local k=math.max(.25,1-inv*((vf-1.5)*c+low*s))
        if vl<=half*k+1.5 and vr>=-half*k-1.5
            and (vf-1.5)*s-high*c<=bottom*k and (vn+1.5)*s-low*c>=-top*k then
            count=count+1
            if visible[count]~=row then visible[count],changed=row,true end
        elseif not batch.fieldOnly and left-math.max(lo*sx,hi*sx)<=rx and right-math.min(lo*sx,hi*sx)>=-rx
            and far-math.max(lo*sz,hi*sz)<=rz and near-math.min(lo*sz,hi*sz)>=-rz then
            extra=extra+1
            casters[extra]=row
        end
    end
    batch[2],batch.sunCount=count,count+extra
    batch.casters=casters
    for i=1,extra do
        if visible[count+i]~=casters[i] then visible[count+i],changed=casters[i],true end
    end
    publish(batch,visible,count+extra,changed)
end

-- Project static placements onto the camera axes once. Each run of 16
-- keeps the union of those bounds and the most generous lens scale.
local function groups(batch,s,c,inv)
    local list={s=s,c=c,inv=inv}
    local b=batch.bounds
    local run
    for i,row in ipairs(batch.rows) do
        local lo,hi=row[2]+b[2]*row[6],row[2]+b[5]*row[6]
        -- Half a cell for camera rounding, plus leaf motion and edge slack.
        local l,r=row[1]+b[1]*row[5]-1.05,row[1]+b[4]*row[5]+1.05
        local far,near=row[3]+b[3]*row[7]-.75,row[3]+b[6]*row[7]+.75
        local top,bottom,k=far*s-hi*c,near*s-lo*c,1-inv*(far*c+lo*s)
        if i%16==1 then
            run={left=l,right=r,top=top,bottom=bottom,k=k}
            list[#list+1]=run
        else
            run.left,run.right=math.min(run.left,l),math.max(run.right,r)
            run.top,run.bottom=math.min(run.top,top),math.max(run.bottom,bottom)
            run.k=math.max(run.k,k)
        end
        run[#run+1]={l,r,top,bottom,k,row}
    end
    batch.groups=list
    return list
end
local function selectField(batch,x,z,cam,width,height)
    -- setVertices copies the rows. Keep its last prefix in place so a
    -- camera step needs neither a temporary list nor a second comparison.
    local visible=batch.visible or {}
    local count,changed=0,false
    local s,c,inv=cam[1],cam[2],cam[4]
    local top,bottom=height*cam.originY,height*(1-cam.originY)
    local y,shift=z*s-cam.lift*c,inv*(z*c+cam.lift*s)
    local half=width*.5
    local list=batch.groups
    if not list or list.s~=s or list.c~=c or list.inv~=inv then list=groups(batch,s,c,inv) end
    for i=1,#list do
        local g=list[i]
        local k=g.k+shift
        if k<.25 then k=.25 end
        if g.left<=x+half*k and g.right>=x-half*k and g.top<=y+bottom*k and g.bottom>=y-top*k then
            for j=1,#g do
                local box=g[j]
                local scale=box[5]+shift
                if scale<.25 then scale=.25 end
                if box[1]<=x+half*scale and box[2]>=x-half*scale and box[3]<=y+bottom*scale and box[4]>=y-top*scale then
                    count=count+1
                    if visible[count]~=box[6] then
                        visible[count]=box[6]
                        changed=true
                    end
                end
            end
        end
    end
    batch[2]=count
    publish(batch,visible,count,changed)
end

function I.prepare(g,centre,cam,width,height,slope,extent,compact,across)
    if not g.filterInstances then return end
    local step=compact and 1 or 2
    local x,z=step*math.floor(centre[1]/step+.5),step*math.floor(centre[2]/step+.5)
    -- A turned view turns about its own centre, not a rounded one.
    local turn=cam.turn
    if turn then x,z=centre[1],centre[2] end
    local ts,tc=turn and turn[1] or 0,turn and turn[2] or 0
    local last=g.instanceView
    if last and last.compact==compact and last.x==x and last.z==z and last.w==width and last.h==height and last.lift==cam.lift
        and last.inv==cam[4] and last.sin==cam[1] and last.cos==cam[2] and last.origin==cam.originY
        and last.ts==ts and last.tc==tc
        and (compact or last.sx==slope[1] and last.sz==slope[2] and last.extent==extent and last.across==across) then return end
    -- A rejected stream write leaves only a subset of batches updated.
    g.instanceView=nil
    for _,batch in ipairs(g.draws) do
        if batch.rows then
            if compact then selectField(batch,x,z,cam,width,height)
            else selectRows(batch,x,z,cam,width,height,slope,extent,across or extent,g.water) end
        end
    end
    g.instanceView={x=x,z=z,w=width,h=height,lift=cam.lift,inv=cam[4],sin=cam[1],cos=cam[2],origin=cam.originY,
        sx=slope[1],sz=slope[2],extent=extent,across=across,compact=compact,ts=ts,tc=tc}
end

local function intersects(a,b)
    return not (a and b) or (a.maxX>=b.minX and a.minX<=b.maxX and a.maxZ>=b.minZ and a.minZ<=b.maxZ)
end

-- Shader:send copies its values immediately. Share three vectors across
-- all manual scenery draws instead of allocating them per placement.
local position,scale,material={},{},{}
local manual={position,scale,material}
local function parameters(row)
    position[1],position[2],position[3],position[4]=row[1],row[2],row[3],row[4]
    scale[1],scale[2],scale[3]=row[5],row[6],row[7]
    material[1],material[2]=row[8],row[9]
    return manual
end

-- The coarse field list also covers mirrored crowns, camera rounding and
-- optional cutouts. A large forest should not be submitted in full to all
-- three targets. Keep the original order and the full sun stream intact.
local function selectCanopy(batch,view,reflection)
    local crop=view.crop
    local model=batch.canopy
    local key=reflection and "mirror" or crop and "crop" or "field"
    local pass=model.views[key]
    if not pass or pass.stream:getVertexCount()<batch[2] then
        local stream=G.newMesh(format,math.max(32,math.ceil(batch[2]*1.25)),"points","dynamic")
        if pass then pass.stream:release() end
        pass={stream=stream,visible={}}
        model.views[key]=pass
    end
    local rows=pass.visible or {}
    local cam,centre=view.cam,view.centre
    local s,c,pixels,inv=cam[1],cam[2],view.scale,cam[4]
    local x,z=centre[1],centre[2]
    -- Use each target's actual pixel grid. The mirror rounds its two
    -- dimensions independently and the cutout need not be centred.
    local left=(crop and crop.left or 0)-view.w*.5
    local top=(crop and crop.top or 0)-view.h*cam.originY
    local right=(left+(crop and 2*crop.r or view.w)+1)/pixels
    local bottom=(top+(crop and 2*crop.r or view.h)+1)/pixels
    left,top=(left-1)/pixels,(top-1)/pixels
    local b=batch.bounds
    local count,changed=0,false
    local turn=cam.turn
    for i=1,batch[2] do
        local row=batch.visible[i]
        local dx,dz=row[1]-x,row[3]-z
        local west,east=dx+b[1]*row[5],dx+b[4]*row[5]
        local far,near=dz+b[3]*row[7],dz+b[6]*row[7]
        if turn then west,east,far,near=Mesh.turnBox(cam,west,east,far,near) end
        local low,high=row[2]+b[2]*row[6],row[2]+b[5]*row[6]
        if reflection then low,high=-high,-low end
        low,high=low-cam.lift,high-cam.lift
        -- Bound both sides of the perspective divide, even when the
        -- crop is entirely to one side of the optical axis.
        local k0=math.max(.25,1-inv*(near*c+high*s))
        local k1=math.max(.25,1-inv*(far*c+low*s))
        -- light.glsl adds two sine waves of amplitude 1 and .25.
        local wind=.0125*math.max(0,b[5]*row[6]-.8)
        if west-wind<=math.max(right*k0,right*k1)
            and east+wind>=math.min(left*k0,left*k1)
            and far*s-high*c<=math.max(bottom*k0,bottom*k1)
            and near*s-low*c>=math.min(top*k0,top*k1)
            and (not reflection or not view.wet or view.wet:reaches(view,west-wind,
                east+wind,far*s-high*c,near*s-low*c,k0,k1)) then
            count=count+1
            if rows[count]~=row then rows[count],changed=row,true end
        end
    end
    if count>0 then
        publish(pass,rows,count,changed)
        bind(model,pass.stream)
    end
    return count
end

function I.draw(g,shader,reflection,sun,bounds,opaque)
    if not (g and g.draws) then return end
    local step=g.unit or 16
    if not g.tileSize then g.tileSize={step/g.texture:getWidth(),step/g.texture:getHeight()} end
    if g.manual then
        shader:send("tileSize",g.tileSize)
        shader:send("repeated",true)
        shader:send("manual",true)
        for _,pair in ipairs(g.draws) do
            if not pair.fieldOnly and not (reflection and pair.hideReflection) and intersects(pair[4],bounds) then
                local list=pair.visible or pair.rows or pair[3]
                local count=sun and pair.sunCount or pair[2]
                for i=1,count do
                    local params=pair.rows and parameters(list[i]) or list[i]
                    local pos=params[1]
                    if not bounds or (pos[1]>=bounds.minX-2 and pos[1]<=bounds.maxX+2
                            and pos[3]>=bounds.minZ-2 and pos[3]<=bounds.maxZ+2) then
                        shader:send("modelPosition",pos)
                        shader:send("modelScale",params[2])
                        shader:send("modelMaterial",params[3])
                        G.draw(pair[1])
                    end
                end
            end
        end
        shader:send("manual",false)
    else
        local started=false
        for _,pair in ipairs(g.draws) do
            local count=sun and pair.sunCount or pair[2]
            if count>0 and (not pair.fieldOnly or not (sun or reflection)) and (opaque==nil or pair.opaque==opaque)
                and not (reflection and pair.hideReflection) and intersects(pair[4],bounds) then
                if not started then
                    -- The shadow of a solid model never reads its art.
                    if not (sun and opaque) then shader:send("tileSize",g.tileSize) end
                    shader:send("repeated",true)
                    started=true
                end
                if pair.canopy and not sun then
                    if bounds and bounds.cam then count=selectCanopy(pair,bounds,reflection)
                    else bind(pair.canopy,pair.stream) end
                end
                if count>0 then G.drawInstanced(sun and pair.cast or pair[1],count) end
            end
        end
        if not started then return end
    end
    shader:send("repeated",false)
end
return I
