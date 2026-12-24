-- The light outdoors. Papermon knows the hour when another mod gives it one,
-- and the scenes follow the same looks as its field.
local mod=...
-- An hour, past midnight counted on, and the light left in each channel.
local looks={{6,.94,.94,.84},{7.5,1,1,1},{15,1,1,1},{16.5,.95,1,.88},{18,.9,.93,.81},{18.75,.62,.73,.93},
    {19.5,.39,.57,.86},{28.5,.39,.57,.86},{29.25,.62,.73,.93},{30,.94,.94,.84}}
local shade={0,0,0}

-- What the hour takes from each channel, or nothing without a clock.
return function()
    local papermon=mod.find and mod.find("papermon")
    local clock=papermon and papermon.exports and papermon.exports.timeOfDay
    local hour=clock and clock.api==1 and clock.hours()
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
