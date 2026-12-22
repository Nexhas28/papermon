-- Build both orientations and installations with the field mesh builders.
local module=assert(loadfile("tools/papermon_modules.lua"))({art={},instances={},water={},plateau={}})
local Mesh=module("mesh")
local texture={getDimensions=function() return 16,16 end}
local function noop() end
local function build(name,key,mid,side)
    local m=Mesh.new(texture)
    local g={panel={},propHeights={},ledgeDepth={},contact=noop,key=function(x,z) return z*16+x end}
    local cells={}
    function g:at(x,z)
        local k=self.key(x,z)
        cells[k]=cells[k] or {}
        return cells[k]
    end
    local obj={x=0,z=0,key=key,root=key,mid=mid,back=side}
    if name=="interior" then module(name).fixture(m,g,obj,noop)
    elseif name=="linkroom" then module(name).draw(m,g,obj)
    else module(name).preview(m,obj) end
    return m.vertices,g
end

-- The felt supports all three starter slots at a single low height.
local tableTop,g=build("interior","lab_table")
local height=g.propHeights[0]*16
assert(height>12 and height<14 and g.propHeights[0]==g.propHeights[1] and g.propHeights[1]==g.propHeights[2])
for _,v in ipairs(tableTop) do assert(v[2]*16<=height+.001) end

-- A different backing must never scale the chamber or tilt the lens.
local oak=build("interior","lab_machine",0x2ab)
local lab,room=build("interior","lab_machine",0x2c0)
assert(#oak==#lab and room:at(0,-1).fixtureInset==1 and room:at(1,-1).fixtureInset==1)
for i,v in ipairs(oak) do
    for j=1,3 do assert(v[j]==lab[i][j],"lab machine geometry differs") end
end
-- The crown rises above its bezel in both installations.
for _,mid in ipairs({0x2ab,0x2c0}) do
    local centre,edge
    for _,v in ipairs(build("interior","lab_machine",mid)) do
        if v[9]>=0 and v[14]*16==-7 then
            if v[1]==1 then centre=math.max(centre or 0,v[2]) end
            if v[1]*16==3 then edge=v[2] end
        end
    end
    assert(centre and edge and (centre-edge)*16>3)
end

-- The inclined display faces the seat and mirrors with the cabinet.
for _,side in ipairs({"left","right"}) do
    local screen=false
    for _,v in ipairs(build("machines","arcade_cabinet",0,side)) do
        if v[9]>=0 and math.abs(v[6])>.8 and v[7]>.3 then
            assert((v[6]<0)==(side=="left"))
            screen=true
        end
    end
    assert(screen)
end

-- Allow for the visible return at the room edge. The display must face
-- the aisle and sit behind the bezel, clear of the control shelf.
local lid,controls,width=false,false,0
local rear={}
local left,right,high,low=math.huge,-math.huge,math.huge,-math.huge
for _,v in ipairs(build("machines","arcade_end")) do
    assert(v[1]>=0 and v[3]>=1 and v[3]<=2)
    width=math.max(width,v[1]*16)
    local y=v[2]*16*Mesh.indoorRise
    -- The west-facing machine has one vertical rear plane from foot to lid.
    if v[6]>.9 and v[1]>.5 then
        assert(v[1]*16==15 and math.abs(v[7])<.001,"tapered cabinet back")
        rear[math.floor(y+.5)]=true
    end
    if v[9]==21 and v[14]*16==2 then
        assert(v[7]>.99 and math.abs(y-19)<.001 and v[13]*16==7 and v[15]==1)
        lid=true
    elseif v[9]==21 and v[14]*16==12 then
        assert(v[7]>.99 and math.abs(y-10)<.001 and v[15]*16==4)
        controls=true
    elseif v[9]<0 and v[6]<-.9 and v[7]>0 and v[10]==v[11] and v[11]==v[12] then
        -- The grey window spans two columns and ten rows in projection.
        local z=(v[3]-1)*16*Mesh.indoorDepth-7
        assert(math.abs(z)<=2.501 and y>=12 and y<=17.3)
        assert(v[1]*16>3.2+2.8*(y-10)/9)
        left,right=math.min(left,v[1]*16),math.max(right,v[1]*16)
        high,low=math.min(high,z-y),math.max(low,z-y)
    end
end
assert(lid and controls and width==15)
assert(rear[0] and rear[10] and rear[19])
assert(right-left>1 and right-left<=2 and math.abs(low-high-10)<.1)

-- Each recorder has a projecting dial on the opposite side to its rail.
for mid=0x334,0x337 do
    local dial,lid,rail=false,false,false
    for _,v in ipairs(build("linkroom","recorder_machine",mid)) do
        if v[9]>=0 and v[14]*16==19 and v[16]*16==27 then
            assert((v[13]+v[15]>1)==(mid<0x336) and v[3]>1)
            assert(v[7]>.1 and v[8]>.95,"control should tilt up from the tray")
            dial=true
        elseif v[9]>=0 and v[14]*16==6 and v[16]*16==16 then
            assert(v[7]>.99 and v[2]*16>24,"hatch must face up")
            lid=true
        elseif v[9]>=0 and v[14]*16==8 and v[16]*16==9 then
            assert((v[1]<.5)==(mid<0x336),"rail belongs on the aisle side")
            rail=true
        end
    end
    assert(dial and lid and rail)
end

-- Both screens face their respective seats, not the ceiling. The
-- glass spans the rise from the coloured ledge to the shared lid.
local sockets,screens={},{}
local trade,grid=build("linkroom","trade_machine")
for _,v in ipairs(trade) do
    local left=v[1]<1
    if v[9]==21 and v[14]*16==25 and v[16]*16==30 and v[8]>.99 then
        assert((v[3]-1)*16>19.65,"latch must project beyond the panel")
        sockets[left]=true
    elseif v[9]==21 and v[14]*16==17 and v[16]*16==18 then
        assert(v[13]*16==(left and 4 or 27))
        assert(v[6]*(left and -1 or 1)>.9 and v[7]>.3,"trade screen facing away from seat")
        local row=math.floor(v[2]*16*Mesh.indoorRise+.5)
        screens[left]=screens[left] or {}
        screens[left][row]=true
    end
end
for _,left in ipairs({true,false}) do
    assert(sockets[left],"missing transfer latch")
    assert(screens[left] and screens[left][12] and screens[left][17],"short trade screen")
    local support=grid.propHeights[grid.key(left and 0 or 1,1)]
    assert(math.abs(support*16*Mesh.indoorRise-17)<.001,"trade support must follow lid")
end
print("Verified lab furniture, arcade displays and link machine controls")
