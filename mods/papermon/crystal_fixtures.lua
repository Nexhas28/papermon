-- Build into a private mesh first. A bad chart must not erase the painted
-- object or leave half a cabinet in the room's shared index buffer.
local _,module=...
local Mesh,Parts=module("mesh"),module("parts")
local Mask=module("crystal_mask")
local Geometry=module("catalogue_geometry")
local Venue=module("catalogue_venue")
local F={}
F.catalogue={
    catalogue_field=module("catalogue_field"),
    catalogue_public=module("catalogue_public"),
    catalogue_arcade=module("catalogue_arcade"),
    catalogue_shop=module("catalogue_shop"),
    catalogue_clinic=module("catalogue_clinic"),
    catalogue_research=module("catalogue_research"),
    catalogue_school=module("catalogue_school"),
    catalogue_house=module("catalogue_house"),
    catalogue_traditional=module("catalogue_traditional"),
    catalogue_home=module("catalogue_home"),
    catalogue_objects_b=module("catalogue_objects_b").builders,
    catalogue_counters=module("catalogue_counters").builders
}
local registry={}
for family,builders in pairs(F.catalogue) do
    for name,builder in pairs(builders) do
        if family~="catalogue_field" or name=="flowers" then registry[family.."."..name]=builder end
    end
end
local lab={
    ["lab_models.shelves"]={96,0,"shelves"},["lab_models.computer"]={32,16,"computer"},
    ["lab_models.bed"]={0,16,"bed"},["lab_models.desk"]={32,64,"desk"},
    ["lab_models.counter"]={96,48,"counter"},["lab_models.bin"]={144,48,"bin"}
}
local house={
    ["crystal.table"]="table",["crystal.kitchen"]="kitchen",
    ["crystal.television"]="television",["crystal.divider"]="divider"
}
local function normalized(x)
    assert(x>=-1e-6 and x<=1.000001)
    return math.max(0,math.min(1,x))
end

-- Elm's original builders use absolute UVs even for triangle charts.
-- Shift those charts to the local match and replace external ink/trim
-- samples with a foreground pixel from this same cabinet.
local function labModel(mesh,o,m,spec)
    local models=module("lab_models")
    local u,v,name=unpack(spec)
    local front=name=="bed" and 32 or name=="shelves" and models.shelfDepth or 16
    local p=Parts.at(mesh,nil,o.x,((m.y+m.h)/Mesh.indoorDepth-front)/16,0,0)
    models[name](p,u,v)
    local sx,sy=mesh.su/16,mesh.sv/16
    local dx,dy=(16*o.x-u)*sx,(16*o.z-v)*sy
    for _,a in ipairs(mesh.vertices) do
        a[4],a[5]=a[4]+dx,a[5]+dy
        a[13],a[14],a[15],a[16]=a[13]+dx,a[14]+dy,a[15]+dx,a[16]+dy
        if a[13]==a[15] and a[14]==a[16] and not Mask.contains(m,a[4]/sx-m.x,a[5]/sy-m.y) then
            local x=(m.x+math.floor(m.w/2)+.5)*sx
            local y=(m.y+math.floor(m.h/2)+.5)*sy
            a[4],a[5],a[13],a[14],a[15],a[16]=x,y,x,y,x,y
        end
    end
end

local function build(image,o)
    if o.building or not o.builder then return end
    local m=Mask.new(o)
    if not m then return end
    local mesh=Mesh.new(image)
    local foot=m.y+m.h
    local p=Parts.at(mesh,nil,m.x/16,foot/16/Mesh.indoorDepth,m.x/16,m.y/16)
    local builder=registry[o.builder]
    local venue=Venue[o.builder:match("^venue%.(%w[%w_]*)$")]
    if builder then
        builder(p)
    elseif venue then
        venue(Geometry.new(p,m.h),m.w,m.h,m)
    elseif lab[o.builder] then
        labModel(mesh,o,m,lab[o.builder])
    elseif house[o.builder] then
        -- These four original models use cell-relative charts and origins.
        local q=Parts.at(mesh,nil,o.x,o.z/Mesh.indoorDepth,o.x,o.z):localDepth(0,1/Mesh.indoorDepth)
        module("crystal")[house[o.builder]](q)
    else
        return
    end
    if #mesh.indices==0 then return end
    for _,v in ipairs(mesh.vertices) do
        v[4],v[5]=normalized(v[4]),normalized(v[5])
    end
    if lab[o.builder] then Mask.trimEdges(m,mesh) end
    if not house[o.builder] and not Mask.validUV(m,mesh) then return end
    return {mesh=mesh,mask=m,footPx=foot}
end

function F.build(image,o)
    local ok,prop=pcall(build,image,o)
    if ok then return prop end
end
return F
