-- The light outdoors. Papermon knows the hour when another mod gives it one,
-- and Crystal keeps its own clock. Battle scenes follow the same curve.
local mod=...
-- An hour, past midnight counted on, and the light left in each channel.
local looks={{6,.94,.94,.84},{7.5,1,1,1},{15,1,1,1},{16.5,.95,1,.88},{18,.9,.93,.81},{18.75,.62,.73,.93},
    {19.5,.39,.57,.86},{28.5,.39,.57,.86},{29.25,.62,.73,.93},{30,.94,.94,.84}}
local byDaytime={MORN=6.5,DAY=12,NITE=22,DARK=22}
local shade={0,0,0}

local function crystalHour(world)
    if type(world)~="table" then return end
    if type(world.hour)=="function" then
        local ok,h=pcall(world.hour,world)
        if ok and type(h)=="number" then
            local m=0
            if type(world.minute)=="function" then
                local mok,mins=pcall(world.minute,world)
                if mok and type(mins)=="number" then m=mins end
            end
            return (h%24)+math.max(0,math.min(59,m))/60
        end
    end
    return byDaytime[world.daytime]
end

-- What the hour takes from each channel, or nothing without a clock.
return function(world)
    local hour=world and crystalHour(world)
    if not hour and mod.generation==2 then
        hour=crystalHour(mod.game and mod.game.world)
    end
    if not hour then
        local papermon=mod.find and mod.find("papermon")
        local clock=papermon and papermon.exports and papermon.exports.timeOfDay
        hour=clock and clock.api==1 and clock.hours()
    end
    if not hour then return end
    if hour<6 then hour=hour+24 end
    for i=2,#looks do
        local a,b=looks[i-1],looks[i]
        if hour<=b[1] then
            local u=(hour-a[1])/(b[1]-a[1])
            for n=1,3 do shade[n]=1-a[n+1]-(b[n+1]-a[n+1])*u end
            return shade
        end
    end
end
