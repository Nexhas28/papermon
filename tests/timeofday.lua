-- Run from the repository root with luajit tests/timeofday.lua.
local TimeOfDay=assert(loadfile("mods/papermon/timeofday.lua"))({})
local api=TimeOfDay.api
local function near(a,b) return math.abs(a-b)<1e-9 end
local function same(g,look)
    return near(g.dusk,look.dusk)
        and near(g.light[1],look.light[1]) and near(g.light[2],look.light[2]) and near(g.light[3],look.light[3])
end
local L=TimeOfDay.LOOKS

-- The dial: each look at its own hour, a straight blend between.
do
    local out={dusk=0,light={0,0,0}}
    local marks={{6,"dawn"},{7.5,"day"},{12,"day"},{15,"day"},{16.5,"golden"},{18,"dusk"},{18.75,"violet"},
        {19.5,"night"},{23,"night"},{0,"night"},{4.5,"night"},{5.25,"violet"}}
    for _,m in ipairs(marks) do assert(same(TimeOfDay.lookAt(m[1],out),L[m[2]]),"look at "..m[1]) end
    TimeOfDay.lookAt(17.25,out)
    assert(near(out.dusk,(L.golden.dusk+L.dusk.dusk)/2),"17:15 is half golden, half dusk")
    TimeOfDay.lookAt(27,out)
    assert(same(out,L.night),"27 wraps to 3:00")
end

-- Lamps and the windows they shine from come on and go off together. The
-- glass lights above dusk .5 in light.glsl. At 16:36 and 6:15 it is dark.
do
    local out={dusk=0,light={0,0,0}}
    local function lamps(h) return TimeOfDay.lamps(TimeOfDay.lookAt(h,out)) end
    for i=0,24*60 do
        local power=lamps(i/60)
        assert(power>=0 and power<=1 and (power>0)==(out.dusk>.5),"lamps and windows disagree at "..i/60)
    end
    assert(lamps(12)==0 and lamps(16.6)==0 and lamps(6.25)==0)
    assert(near(lamps(21),1) and lamps(18)>.4 and lamps(18)<.65,"sunset must not wash out sunlit walls")
    local last=0
    for h=16.5,21,.05 do
        local power=lamps(h)
        assert(power>=last-1e-9,"lamps grow steadily through the evening")
        last=power
    end
end

-- Nobody answering: daylight, and no hour.
local t=100
TimeOfDay.update(t)
assert(api.hours()==nil and same(TimeOfDay.current(),L.day) and TimeOfDay.dusk()==0,"no clock is daylight")
local shade=TimeOfDay.shade()
assert(shade[1]==0 and shade[2]==0 and shade[3]==0 and TimeOfDay.stamp()==0,"daylight shades nothing")

-- Providers: the highest priority with an answer, ties by id, nil passes on.
do
    local calls={}
    assert(api.register("b",function() calls.b=true return 22 end,0))
    assert(api.register("a",function() calls.a=true return nil end,0))
    assert(api.register("z",function() calls.z=true return 13.5 end,5))
    assert(not api.register(1,function() end) and not api.register("x","no"),"invalid registrations refused")
    t=t+1
    TimeOfDay.update(t)
    assert(api.hours()==13.5 and calls.z and not calls.a,"highest priority answers first")
    api.unregister("z")
    t=t+1
    TimeOfDay.update(t)
    assert(calls.a and api.hours()==22,"a nil answer passes to the next (ids in order)")
    api.register("b",function() return 25 end,0)
    t=t+1
    TimeOfDay.update(t)
    assert(api.hours()==1,"re-registering an id replaces it; hours wrap")
    api.register("b",function() return 0/0 end,0)
    t=t+1
    TimeOfDay.update(t)
    assert(api.hours()==nil,"a NaN is no answer")
    api.unregister("a")
    api.unregister("b")
end

-- A clock may withdraw while being asked. The next clock still gets a turn.
do
    api.register("first",function() api.unregister("first") end,1)
    api.register("fallback",function() return 9 end)
    t=t+1
    TimeOfDay.update(t)
    assert(api.hours()==9,"self-removal must not skip the fallback")
    api.unregister("fallback")
end

-- A failure belongs to the callback that ran, even if it replaced itself.
do
    local calls=0
    api.register("earlier",function() calls=calls+1 end,2)
    api.register("changing",function()
        api.register("changing",function() return 17 end,1)
        error("old clock failed")
    end,1)
    api.register("fallback",function() return 9 end)
    local print0=print
    print=function() end
    t=t+1
    TimeOfDay.update(t)
    print=print0
    assert(calls==1 and api.hours()==9,"continue the same poll after a failure")
    TimeOfDay.update(t)
    assert(api.hours()==17,"the replacement survives and starts on the next poll")
    api.unregister("earlier")
    api.unregister("changing")
    api.unregister("fallback")
end

-- A failing clock is dropped, not retried every frame.
do
    local fails=0
    api.register("broken",function() fails=fails+1 error("no clock") end,9)
    api.register("good",function() return 22 end)
    local print0=print
    print=function() end
    t=t+1
    TimeOfDay.update(t)
    t=t+1
    TimeOfDay.update(t)
    print=print0
    assert(fails==1 and api.hours()==22,"the failing clock is dropped once")
end

-- The hour is asked twice a second, and a jump settles over about a second.
do
    local hour=22
    api.register("good",function() return hour end)
    t=t+TimeOfDay.ASK/4
    TimeOfDay.update(t)
    assert(api.hours()==22,"a new clock is asked at once")
    hour=12
    t=t+TimeOfDay.ASK/4
    TimeOfDay.update(t)
    assert(api.hours()==22,"not asked again before ASK")
    for _=1,60 do
        t=t+1/60
        TimeOfDay.update(t)
        if api.hours()==12 then break end
    end
    assert(api.hours()==12,"asked again after ASK")
    t=t+1/60
    TimeOfDay.update(t)
    local d=TimeOfDay.dusk()
    assert(d>0 and d<L.night.dusk,"night eases toward day")
    for _=1,120 do t=t+1/60 TimeOfDay.update(t) end
    assert(same(TimeOfDay.current(),L.day),"and settles")
    api.unregister("good")
end

-- The shaders get what is gone of the light, and a stamp when it changes.
do
    api.register("night",function() return 23 end)
    local before=TimeOfDay.stamp()
    t=t+1
    TimeOfDay.update(t)
    for _=1,120 do t=t+1/60 TimeOfDay.update(t) end
    assert(same(TimeOfDay.current(),L.night),"night")
    local shade=TimeOfDay.shade()
    for i=1,3 do assert(near(shade[i],1-L.night.light[i]),"timeShade is 1-light") end
    assert(TimeOfDay.stamp()>before,"the stamp moved")
    local settled=TimeOfDay.stamp()
    for _=1,10 do t=t+1/60 TimeOfDay.update(t) end
    assert(TimeOfDay.stamp()==settled,"a settled look keeps its stamp")
    api.unregister("night")
end
print("timeofday: ok")
