-- Papermon Geometry Library. Generate once in source pixels and place through Parts.
local _,module=...
local D,C,F=module("geodata"),module("geocurves"),module("geoforms")
local G={
    new=D.new,patch=D.patch,subdivide=D.subdivide,
    lathe=C.lathe,loft=C.loft,sweep=C.sweep,path=C.path,bezier=C.bezier,leaf=C.leaf,
    panel=F.panel,extrude=F.extrude,roof=F.roof,arch=F.arch,cutBox=F.cutBox
}

-- One bounded cache per fixed design. The caller chooses when to switch tiers.
function G.cached(build)
    local cache={}
    return function(detail)
        detail=detail or 2
        assert(detail==1 or detail==2 or detail==3,"expected detail 1, 2 or 3")
        if not cache[detail] then cache[detail]=assert(build(detail),"missing geometry") end
        return cache[detail]
    end
end

function G.solid(rgb,light,twoSided)
    return {rgb=rgb,light=light or 1,open=twoSided}
end
function G.art(u,v,width,height,kind,light)
    assert(width~=0 and height~=0 and (kind or 21)>=0,"invalid source rectangle or material")
    return {art={u,v,width,height},kind=kind or 21,light=light or 1}
end

-- Resolve a style once per group. Connected facets share one sample rectangle
-- even when their UVs span only a fraction of a texel.
local function material(p,style)
    if type(style)=="number" then style=G.solid(style) end
    if style.art then
        local x,y,w,h=unpack(style.art)
        local u,v=p.u+x/16,p.v+y/16
        w,h=w/16,h/16
        return {u=u,v=v,w=w,h=h,kind=style.kind,light=style.light,
            region={math.min(u,u+w),math.min(v,v+h),math.max(u,u+w),math.max(v,v+h)}}
    end
    assert(type(style.rgb)=="number" and style.rgb>=0 and style.rgb<=0xffffff,"expected a Papermon colour or atlas style")
    return style
end

-- Rotate about local Z, then X, then Y. Translate in pixels before the
-- existing depth adjustment, cell conversion and support height in Parts:pt.
local identity={}
local worldPool={}
local function transform(p,vertices,pose)
    local sx,sy,sz=1,1,1
    if pose.scale then sx,sy,sz=unpack(pose.scale) end
    local du=p.depthUnit or 1
    local determinant=sx*sy*sz*du
    assert(determinant~=0,"zero scale collapses geometry")
    local x,y,z=pose[1] or 0,pose[2] or 0,pose[3] or 0
    local cr,sr=math.cos(pose.roll or 0),math.sin(pose.roll or 0)
    local cp,sp=math.cos(pose.pitch or 0),math.sin(pose.pitch or 0)
    local cy,ry=math.cos(pose.yaw or 0),math.sin(pose.yaw or 0)
    local inv=1/16
    local zi=p.depthUnit and du*inv or inv
    local z0=p.z+(p.depthUnit and (p.depthOffset+z*du)*inv or z*inv)
    local x0,y0=p.x+x*inv,p.height+y*inv
    -- Compose scale -> roll (Z) -> pitch (X) -> yaw (Y) into 3x4 affine rows.
    local m11=(cy*cr+ry*sp*sr)*sx*inv
    local m12=(-cy*sr+ry*sp*cr)*sy*inv
    local m13=ry*cp*sz*inv
    local m21=cp*sr*sx*inv
    local m22=cp*cr*sy*inv
    local m23=-sp*sz*inv
    local m31=(cy*sp*sr-ry*cr)*sx*zi
    local m32=(cy*sp*cr+ry*sr)*sy*zi
    local m33=cy*cp*sz*zi
    for i=1,#vertices do
        local v=vertices[i]
        local a,b,c=v[1],v[2],v[3]
        local w=worldPool[i]
        local wx=x0+m11*a+m12*b+m13*c
        local wy=y0+m21*a+m22*b+m23*c
        local wz=z0+m31*a+m32*b+m33*c
        if w then
            w[1],w[2],w[3]=wx,wy,wz
        else
            worldPool[i]={wx,wy,wz}
        end
    end
    return worldPool,determinant<0
end

-- Shape winding uses (b-a) cross (c-a). Mesh:tri computes the opposite
-- cross product. Swap B/C exactly once unless placement already mirrors it.
function G.emit(p,shape,paint,pose)
    local vertices,indices,groups=shape.vertices,shape.indices,shape.groups
    assert(#indices%3==0,"incomplete triangle")
    local world,mirrored=transform(p,vertices,pose or identity)
    local m,styles=p.m,{}
    local first=#m.indices
    local palette=type(paint)=="table" and not paint.art and not paint.rgb
    for i=1,#indices,3 do
        local group=groups and groups[(i+2)/3] or "body"
        local style=styles[group]
        if style==nil then
            local spec=paint
            if palette then
                spec=paint[group]
                if spec==nil then spec=paint.body end
            end
            assert(spec~=nil,"missing paint for "..group)
            if spec==false then style=false else style=material(p,spec) end
            styles[group]=style
        end
        if style then
            local a,b,c=indices[i],indices[i+1],indices[i+2]
            if not mirrored then b,c=c,b end
            if style.region then
                local x,y,z=vertices[a],vertices[b],vertices[c]
                local u,v,w,h=style.u,style.v,style.w,style.h
                m:tri(world[a],world[b],world[c],u+x[4]*w,v+x[5]*h,u+y[4]*w,v+y[5]*h,
                    u+z[4]*w,v+z[5]*h,style.light,nil,style.kind,style.region)
            else
                m:triangle(world[a],world[b],world[c],style.rgb,style.light,not style.open)
            end
        end
    end
    return (#m.indices-first)/3
end
return G
