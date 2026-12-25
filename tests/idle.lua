-- Idle refresh pacing and the rules for reusing a still frame.
local Idle=assert(loadfile("mods/papermon/idle.lua"))()
local ctx={cam={x=10,y=20},width=960,height=640,vw=240,vh=160,level=1}
local player={px=1,py=2,facing="up",visible=true,surfing=false,biking=false}
local function yes() return true end
local first=Idle.frame(nil,0,ctx,player,yes)
assert(first and first.time==0,"first frame missing")

-- Background animation refreshes at 15 Hz, whatever the present rate.
assert(Idle.frame(first,1/15-.001,ctx,player,yes)==first,"redrew a still field early")
local due,prior=Idle.frame(first,1/15,ctx,player,yes)
assert(due~=first and prior==first,"animation tick skipped")
for _,hz in ipairs({60,90,120}) do
    local last,draws=nil,0
    for i=0,hz-1 do
        local frame=Idle.frame(last,i/hz,ctx,player,yes)
        if frame~=last then draws,last=draws+1,frame end
    end
    assert(draws>=12 and draws<=15,hz.." Hz drew "..draws.." still frames a second")
end
-- Without a reuse check every present is drawn.
assert(Idle.frame(first,0.001,ctx,player)~=first,"reused without permission")

-- Movement is presented at once, with no record to reuse afterwards.
for _,key in ipairs({"moving","jumping"}) do
    player[key]=true
    assert(Idle.frame(first,0.001,ctx,player,yes)==nil,"throttled while "..key)
    player[key]=nil
end
-- A character walking past a still player is presented at once as well,
-- including the one still tick between two steps.
local function idleDraws(start,gap)
    local last,draws=nil,0
    for i=0,59 do
        local now=start+i/60
        local moving=gap and i%gap~=gap-1
        local frame=Idle.frame(last,now,ctx,player,not Idle.walking(now,moving) and yes)
        if frame~=last then draws,last=draws+1,frame end
    end
    return draws
end
assert(idleDraws(10)<=15,"still characters kept the field awake")
assert(idleDraws(20,17)==60,"throttled a walking character")
-- The hold ends a tenth of a second after the last step, and a clock that
-- jumps back does not bring it back.
assert(Idle.walking(30,true) and Idle.walking(30.099),"dropped the resting pose")
assert(not Idle.walking(30.101),"held the field awake after the last step")
assert(not Idle.walking(29.99),"held the field awake for a later step")

-- Anything that changes the picture wakes the field and drops the old pose.
for _,case in ipairs({
    {ctx.cam,"x"},{ctx.cam,"y"},{player,"px"},{player,"py"},{player,"facing"},{player,"visible"},
    {player,"surfing"},{player,"biking"},{ctx,"width"},{ctx,"height"},{ctx,"vw"},{ctx,"vh"},{ctx,"level"},
}) do
    local object,key=case[1],case[2]
    local old=object[key]
    object[key]="changed"
    local frame,last=Idle.frame(first,0.001,ctx,player,yes)
    assert(frame~=first and not last and frame.time==0.001,"stale field after "..key)
    object[key]=old
end

-- Every time-independent room material qualifies, and only those.
local function mesh(kind,texture)
    return {texture=texture or 1,indices={1,2,3},vertices={{0,0,0,0,0,0,0,1,kind}}}
end
for _,k in ipairs({-4,-3,-2,-1,0,5,6,16,21,22,27,29}) do
    assert(Idle.room({whole=true},mesh(k)),"still material "..k.." redrawn")
end
for _,k in ipairs({-5,4,7,8,26,30}) do
    assert(not Idle.room({whole=true},mesh(k)),"live material "..k.." cached")
end
assert(not Idle.room({},mesh(0)),"partial patch cached")

-- Only sprite and contact kinds may be compared and reused.
local function pose(body,marks,outline)
    return {body=body or mesh(4),marks=marks or mesh(30),outline=outline}
end
local base=pose()
for _,k in ipairs({4,26,7,30}) do
    assert(Idle.poses(pose(mesh(k)),pose(mesh(k))),"sprite kind "..k.." never reused")
end
for _,k in ipairs({0,8,12}) do
    assert(not Idle.poses(pose(mesh(k)),pose(mesh(k))),"animated kind "..k.." reused")
end
assert(not Idle.poses(pose(mesh(4,2)),base),"reused across atlases")
assert(not Idle.poses(pose(nil,mesh(30,2)),base),"reused stale shadow texture")
local more=mesh(4)
more.vertices[2]=more.vertices[1]
assert(not Idle.poses(pose(more),base),"new sprite ignored")
assert(not Idle.poses(pose(mesh(26)),base),"hidden reflection change ignored")
assert(not Idle.poses(pose(nil,nil,{1,6,6}),base) and not Idle.poses(base,pose(nil,nil,{1,6,6})),
    "outline appeared or vanished unnoticed")
assert(not Idle.poses(base,nil),"reused without a previous frame")

-- The shadow is kept only while light, atlas and flash radius all hold.
local sun={filtered=true,grid={paintVersion=3}}
local last,frame=pose(),pose()
Idle.unchanged(last,nil,sun,.5)
frame.matched=true
assert(last.sun==sun and last.radius==.5 and last.paintVersion==3,"record not kept")
assert(Idle.unchanged(frame,last,sun,.5),"still shadow rebuilt")
assert(not Idle.unchanged(frame,last,sun,.25),"flash radius change ignored")
assert(not Idle.unchanged(frame,last,{filtered=true,grid=sun.grid},.5),"new light ignored")
frame.matched=false
assert(not Idle.unchanged(frame,last,sun,.5),"moved pose kept its shadow")
