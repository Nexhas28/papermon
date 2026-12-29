# Time of day for other mods

Papermon keeps no clock. A mod that has one tells Papermon the hour, and the 3D field follows it outdoors: dawn, day, a golden afternoon, sunset with the windows lit, a violet twilight and night. From early evening to dawn, street lamps and lit windows also light the ground, walls and people near them, except on the most basic phones. With no mod answering, the field stays in daylight.

The looks follow SuperVoxel69's hours and blend straight into each other:

| Hour | Look |
| --- | --- |
| 6:00 | Dawn |
| 7:30 to 15:00 | Day |
| 16:30 | Golden |
| 18:00 | Dusk |
| 18:45 | Violet |
| 19:30 to 4:30 | Night |
| 5:15 | Violet |

## Register a clock

FireRed and LeafGreen only. Register once every mod has loaded, since Papermon may load after yours:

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

- Papermon asks about twice a second, never while drawing, and eases a sudden jump over about a second.
- Return `nil` while your clock should not count, for example when your own option is off.
- During a poll, removing a clock takes effect immediately. New or replacement clocks start on the next poll.
- A clock that raises an error is logged once and dropped.
- `api.unregister(id)` removes yours, and `api.hours()` gives the hour Papermon is drawing, or `nil`.

Outdoor Battle Scenes follow the same hour when the add-on is enabled. Indoors and caves keep their own lighting.
