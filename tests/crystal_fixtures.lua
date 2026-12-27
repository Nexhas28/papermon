local import=assert(loadfile("tools/papermon_modules.lua"))({})
local Fixtures,Mask=import("crystal_fixtures"),import("crystal_mask")
local image={getDimensions=function() return 256,256 end}
local props,keys=0,{}
local function sample(_,key,_,x,z,w,h,opt)
    if not opt or not opt.builder or opt.building then return end
    if opt.builder:match("^route") or opt.builder:match("^bedroom") then return end
    -- Move even the absolute Elm charts away from their source origin.
    x,z=(x+1)%(16-w),(z+3)%(16-h)
    local o={key=key,x=x,z=z,w=w,h=h,art=opt.art,builder=opt.builder}
    local prop=assert(Fixtures.build(image,o),key)
    local m,mesh=prop.mask,prop.mesh
    assert(prop.footPx==m.y+m.h and #mesh.indices>0 and #mesh.indices%3==0)
    if not opt.builder:match("^crystal%.") then assert(Mask.validUV(m,mesh),key) end
    local raised=false
    for _,v in ipairs(mesh.vertices) do
        assert(v[4]>=0 and v[5]>=0 and v[4]<=1 and v[5]<=1,key)
        if v[2]>0 then raised=true end
    end
    assert(raised,key)
    for _,i in ipairs(mesh.indices) do assert(mesh.vertices[i]) end
    props=props+1
    keys[key]=true
end
import("catalogue_patterns")(sample,function()end,function()end)
assert(props>=71 and keys.time_capsule and keys.healing_machine and keys.lab_workstation and keys.gate_counter)

-- Field samples only build from their own cutout. Undo the field angle to
-- check that nothing is drawn beyond the rows and columns of the sprite.
local Mesh,venue=import("mesh"),{}
-- Check the complete native silhouette of the new box-built props.
-- Project the top and front of every course, including occluded portions.
local pixels={rocket_plant=330,rocket_chair=142,office_chair=142,mansion_desk=801,lance_statue=346,
    dance_stage=192*64,roulette_table=960,cafe_bar=1312,cafe_bar_end=768}
local function silhouette(key,m,mesh)
    local covered,n={},0
    local function row(v)
        return math.floor((v[3]*Mesh.indoorDepth-v[2]*Mesh.indoorRise)*16-m.y+.5)
    end
    for i=1,#mesh.vertices,4 do
        local a,c=mesh.vertices[i],mesh.vertices[i+2]
        if a[7]>.99 or a[8]>.99 then
            local l,r=math.floor(a[1]*16-m.x+.5),math.floor(c[1]*16-m.x+.5)
            for y=row(a),row(c)-1 do
                for x=l,r-1 do
                    assert(Mask.contains(m,x,y),key.." projects onto background")
                    local j=y*m.w+x
                    if not covered[j] then covered[j],n=true,n+1 end
                end
            end
        end
    end
    assert(n==pixels[key],key.." changed native silhouette")
end
-- A matching projection alone cannot detect a monitor painted flat.
-- Check the support plane, the mouse, the turned face and the clean top.
local function workstation(m,mesh)
    local desktop,mouse,screen=false,false,false
    local near,far=math.huge,-math.huge
    for _,v in ipairs(mesh.vertices) do
        local x,y=v[1]*16-m.x,v[2]*16*Mesh.indoorRise
        local setback=m.y+m.h-v[3]*16*Mesh.indoorDepth
        if math.abs(y-7)<1e-4 and v[7]>.99 then
            local u=v[13]*16/mesh.su-m.x
            assert(v[13]==v[15] and v[14]==v[16] and u<10,"peripheral still printed on desk")
            if u==4.5 then desktop=true end
        elseif x>=10 and x<=16 and y>8.9 then
            mouse=true
        elseif x>=18 and y>14 then
            near,far=math.min(near,setback),math.max(far,setback)
            screen=true
        end
    end
    assert(desktop and mouse and screen and far-near>3,"flat or missing Rocket PC")
    assert(not Mask.contains(m,8,21) and not Mask.contains(m,23,22),"floor under drawer or rail")
end
import("crystal_rules").venues(function(id,key,_,x,z,w,h,opt)
    local prop=assert(Fixtures.build(image,{key=key,x=x%8,z=z%8,w=w,h=h,art=opt.art,builder=opt.builder}),id.." "..key)
    local m,mesh=prop.mask,prop.mesh
    assert(Mask.validUV(m,mesh),key)
    if key=="rocket_pc_desk" then workstation(m,mesh) end
    if pixels[key] then silhouette(key,m,mesh) end
    local top,left,right,high=math.huge,math.huge,-math.huge,0
    for _,v in ipairs(mesh.vertices) do
        local row=v[3]*16*Mesh.indoorDepth-v[2]*16*Mesh.indoorRise-m.y
        top,high=math.min(top,row),math.max(high,v[2]*16*Mesh.indoorRise)
        left,right=math.min(left,v[1]*16-m.x),math.max(right,v[1]*16-m.x)
        assert(row<m.h+1.01,key.." falls below its sprite")
    end
    assert(high>0 and left>-1.01 and right<m.w+1.01,key)
    venue[key]={top=top,high=high}
end)
for _,key in ipairs({"hedge","hedge_long","radio_table","sprout_pillar","house_shelf_alt","hall_machine","vending",
    "kurt_books","kurt_shelf","kurt_bench","store_rack","store_table","store_plant","store_reception",
    "gate_corner","gate_table","gate_seat","gate_pc","gate_planter","centre_wing","centre_wing_end",
    "centre_divider","tv_console","dragon_head","dance_screen","brazier","station_seat","train_front",
    "train_door","train_body","train_back","oak_notice","lab_bin"}) do
    assert(venue[key],key.." has no model")
    assert(venue[key].top>-4.5,key.." rises above its sprite")
end
for key in pairs(pixels) do
    assert(venue[key] and math.abs(venue[key].top)<1e-4,key.." missing or displaced")
end
assert(math.abs(venue.dance_stage.high-4)<1e-4 and math.abs(venue.office_chair.high-5)<1e-4)
for _,key in ipairs({"house_pc","radio_pc","ship_pc","red_pc","gate_pc","mobile_pc","tower_pc","mobile_desk",
    "mobile_link","mobile_terminal","tower_terminal","radio_terminal","radio_terminal_high","mobile_battle","mobile_trade",
    "mobile_pad","mobile_bank","mobile_west","mobile_east","copycat_tv","rocket_pc_desk"}) do
    assert(venue[key] and venue[key].high>=9.99 and math.abs(venue[key].top)<1e-4,key.." missing or displaced")
end
-- A deep hedge is still knee-high, a table is only as high as its apron
-- (plus the microphone) and the carriage door clears the passenger.
assert(venue.hedge_long.high<17 and venue.radio_table.high<20)
assert(math.abs(venue.train_door.high-venue.train_body.high)<1e-4)

for _,name in ipairs({"catalogue_field.poke_ball","missing.bad","catalogue_field.boulder"}) do
    assert(not Fixtures.build(image,{builder=name,x=0,z=0,w=1,h=1}))
end
local art={x=2,y=3,w=12,h=10,spans={{0,2,0,0},{9,10,0,2},{9,10,10,12}}}
local m=Mask.new({x=1,z=1,w=1,h=1,art=art})
assert(not Mask.contains(m,0,0) and Mask.contains(m,0,2))
assert(Mask.contains(m,10,9) and not Mask.contains(m,8,9) and not Mask.contains(m,12,9))
local area,ink=0,0
Mask.partition(m,1,1,function(l,t,r,b,foreground)
    local n=(r-l)*(b-t)
    area=area+n
    if foreground then ink=ink+n end
end)
assert(area==256 and ink==88)
assert(not Mask.new({x=0,z=0,w=1,h=1,art={0,0,17,1}}))
assert(not Fixtures.build(image,{x=1,z=1,w=1,h=1,builder="catalogue_house.stool",art=art}))
print("Crystal cutout UVs, native contacts, lab remapping, span coverage and event exclusion passed")
