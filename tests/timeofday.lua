-- Run from the repository root with luajit tests/timeofday.lua.
local TimeOfDay=assert(loadfile("mods/papermon/timeofday.lua"))({})
local api=TimeOfDay.api

-- Nobody answering: no hour.
local t=100
TimeOfDay.update(t)
assert(api.hours()==nil and TimeOfDay.hours()==nil,"no clock, no hour")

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

-- The hour is asked twice a second, and a new clock at once.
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
    t=t+TimeOfDay.ASK
    TimeOfDay.update(t)
    assert(api.hours()==12,"asked again after ASK")
    api.unregister("good")
    TimeOfDay.update(t)
    assert(api.hours()==nil,"unregistering asks again at once")
end
print("timeofday: ok")
