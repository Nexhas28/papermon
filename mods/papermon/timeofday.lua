-- Copyright (C) 2026 Nexhas28. Licensed under GPLv3 with a required
-- attribution term under Section 7(b). See LICENSE and ATTRIBUTION.md.
-- This notice covers every file in this folder.

-- The time of day outdoors. Papermon keeps no clock: any mod can tell it the
-- hour through exports.timeOfDay, and with nobody answering the field stays
-- in daylight. The looks follow the hours SuperVoxel69 uses, each blending
-- straight into the next, so the time of day reads the same in every view.
local TimeOfDay={}

-- dusk: Papermon's evening light (0 day, 1 sunset; above .5 the windows glow).
-- light: what is left of the outdoor light per channel. The shaders take it as
-- timeShade, 1-light, so a shader that is never told keeps the day. Lit
-- windows are added after it and stay bright.
TimeOfDay.LOOKS={
    day={dusk=0,light={1,1,1}},
    dawn={dusk=.55,light={.94,.94,.84}},
    golden={dusk=.45,light={.95,1,.88}},
    dusk={dusk=1,light={.9,.93,.81}},
    violet={dusk=.8,light={.62,.73,.93}},
    night={dusk=.55,light={.39,.57,.86}},
}
-- Hours from 6:00, past midnight counted on (28.5 is 4:30).
TimeOfDay.DIAL={{6,"dawn"},{7.5,"day"},{15,"day"},{16.5,"golden"},{18,"dusk"},{18.75,"violet"},
    {19.5,"night"},{28.5,"night"},{29.25,"violet"},{30,"dawn"}}
-- How often the hour is asked for, and how fast a jump in it settles.
TimeOfDay.ASK=.5
TimeOfDay.SETTLE=1

local function blend(out,a,b,u)
    local v=1-u
    out.dusk=a.dusk*v+b.dusk*u
    for i=1,3 do out.light[i]=a.light[i]*v+b.light[i]*u end
    return out
end

-- The look at an hour (0-24), written into out. Nothing is allocated.
function TimeOfDay.lookAt(hours,out)
    local h=hours%24
    if h<6 then h=h+24 end
    local dial,looks=TimeOfDay.DIAL,TimeOfDay.LOOKS
    for i=1,#dial-1 do
        local a,b=dial[i],dial[i+1]
        if h<b[1] then return blend(out,looks[a[2]],looks[b[2]],(h-a[1])/(b[1]-a[1])) end
    end
    return blend(out,looks.dawn,looks.dawn,0)
end

local function fresh() return {dusk=0,light={1,1,1}} end
local current,target=fresh(),fresh()
local shade={0,0,0}
local hours,asked,last=nil,-math.huge,nil
local stamp=0

-- Other mods' clocks, highest priority first (ties by id, never load order).
local providers,ordered={},{}
local function order(a,b)
    if a.priority~=b.priority then return a.priority>b.priority end
    return a.id<b.id
end
-- Replace the list on changes so a callback can't shift the active poll.
local function setProvider(id,provider)
    providers[id]=provider
    ordered={}
    for _,p in pairs(providers) do ordered[#ordered+1]=p end
    table.sort(ordered,order)
end
local function ask()
    for _,p in ipairs(ordered) do
        if providers[p.id]==p then
            local ok,h=pcall(p.fn)
            if not ok then
                print("[papermon] time of day from "..p.id.." failed and is ignored: "..tostring(h))
                if providers[p.id]==p then setProvider(p.id,nil) end
            elseif providers[p.id]==p and type(h)=="number" and h==h and h~=math.huge and h~=-math.huge then
                return h%24
            end
        end
    end
    return nil
end

local api={api=1}
-- fn() returns the hour, 0-24 with minutes as a fraction, or nil for no opinion.
function api.register(id,fn,priority)
    if type(id)~="string" or type(fn)~="function" then return false end
    setProvider(id,{id=id,fn=fn,priority=tonumber(priority) or 0})
    asked=-math.huge
    return true
end
function api.unregister(id)
    if providers[id] then setProvider(id,nil) end
    asked=-math.huge
end
-- The hour Papermon is drawing, or nil when no mod gives one.
function api.hours() return hours end
TimeOfDay.api=api
TimeOfDay.hours=api.hours

local function now()
    return love and love.timer and love.timer.getTime() or os.clock()
end

-- Once a frame, before the field is drawn.
function TimeOfDay.update(t)
    t=t or now()
    if t-asked>=TimeOfDay.ASK then
        asked=t
        hours=ask()
        if hours then TimeOfDay.lookAt(hours,target) else blend(target,TimeOfDay.LOOKS.day,TimeOfDay.LOOKS.day,0) end
    end
    local k=last and math.min(1,(t-last)/TimeOfDay.SETTLE*5) or 1
    last=t
    local moved=math.abs(current.dusk-target.dusk)
    for i=1,3 do moved=moved+math.abs(current.light[i]-target.light[i]) end
    if moved==0 then return end
    blend(current,current,target,moved<.005 and 1 or k)
    for i=1,3 do shade[i]=1-current.light[i] end
    stamp=stamp+1
end

function TimeOfDay.dusk() return current.dusk end
-- Strength of street lamps and window light on the ground. The shader lights
-- the panes above dusk .5, so nothing spills from a dark window. At sunset the
-- sun still outshines them. They reach full strength at night.
function TimeOfDay.lamps(look)
    look=look or current
    local on=math.max(0,math.min(1,(look.dusk-.5)/.05))
    local light=look.light
    local dark=1-.3*light[1]-.59*light[2]-.11*light[3]
    return on*math.min(1,.4+1.5*dark)
end
-- 1-light per channel, as the shaders' timeShade.
function TimeOfDay.shade() return shade end
-- Changes whenever the look does (for the compact field's uniform cache).
function TimeOfDay.stamp() return stamp end
function TimeOfDay.current() return current end

return TimeOfDay
