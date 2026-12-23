# Time of day for other mods

Papermon keeps no clock. A mod that has one can tell Papermon the hour, so the 3D field can follow the same time of day as the rest of the game. With no mod answering, Papermon has no hour.

## Register a clock

FireRed only. Register once every mod has loaded, since Papermon may load after yours:

```lua
mod.events:on("mods.loaded", function()
    local papermon = mod.find and mod.find("papermon")
    local api = papermon and papermon.exports and papermon.exports.timeOfDay
    if type(api) == "table" and api.api == 1 then
        api.register(mod.id, function()
            return hours -- 0 to 24, minutes as a fraction (18.5 is 18:30), or nil for no opinion
        end, 0)          -- priority: the highest that answers wins, ties by id
    end
end)
```

- Papermon asks about twice a second, never while drawing.
- Return `nil` while your clock should not count, for example when your own option is off.
- During a poll, removing a clock takes effect immediately. New or replacement clocks start on the next poll.
- A clock that raises an error is logged once and dropped.
- `api.unregister(id)` removes yours, and `api.hours()` gives the last hour a clock gave, or `nil`.
