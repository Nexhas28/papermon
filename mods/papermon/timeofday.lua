-- Copyright (C) 2026 Nexhas28. Licensed under GPLv3 with a required
-- attribution term under Section 7(b). See LICENSE and ATTRIBUTION.md.
-- This notice covers every file in this folder.

-- The hour of the day, as other mods tell it. Papermon keeps no clock: any mod
-- can register one through exports.timeOfDay, and with nobody answering there
-- is no hour. Nothing here draws; the field may read TimeOfDay.hours().
local TimeOfDay={}

-- How often the hour is asked for, in seconds.
TimeOfDay.ASK=.5

local hours,asked=nil,-math.huge

-- Other mods' clocks, highest priority first (ties by id, never load order).
local providers={}
local function order(a,b)
    if a.priority~=b.priority then return a.priority>b.priority end
    return a.id<b.id
end
local function ask()
    for i=1,#providers do
        local p=providers[i]
        local ok,h=pcall(p.fn)
        if not ok then
            print("[papermon] time of day from "..p.id.." failed and is ignored: "..tostring(h))
            table.remove(providers,i)
            return ask()
        end
        if type(h)=="number" and h==h and h~=math.huge and h~=-math.huge then return h%24 end
    end
    return nil
end

local api={api=1}
-- fn() returns the hour, 0-24 with minutes as a fraction, or nil for no opinion.
function api.register(id,fn,priority)
    if type(id)~="string" or type(fn)~="function" then return false end
    api.unregister(id)
    providers[#providers+1]={id=id,fn=fn,priority=tonumber(priority) or 0}
    table.sort(providers,order)
    asked=-math.huge
    return true
end
function api.unregister(id)
    for i=#providers,1,-1 do
        if providers[i].id==id then table.remove(providers,i) end
    end
    asked=-math.huge
end
-- The last hour a clock gave, or nil when no mod gives one.
function api.hours() return hours end
TimeOfDay.api=api
TimeOfDay.hours=api.hours

local function now()
    return love and love.timer and love.timer.getTime() or os.clock()
end

-- Once a frame, before the field is drawn.
function TimeOfDay.update(t)
    t=t or now()
    if t-asked<TimeOfDay.ASK then return end
    asked=t
    hours=ask()
end

return TimeOfDay
