# Battle views for other mods

A battle mod can set its battles in Papermon's 3D field: the place around the player, in Papermon's own camera and light, without people. Papermon draws nothing for battles on its own. The battle mod asks for a view when it wants one.

## Ask for a view

FireRed only. Look it up once every mod has loaded, since Papermon may load after yours:

```lua
local view
mod.events:on("mods.loaded", function()
    local papermon = mod.find and mod.find("papermon")
    local api = papermon and papermon.exports and papermon.exports.battle
    if type(api) == "table" and api.api == 1 then view = api end
end)

-- later, while drawing a battle
local image = view and view.draw(x, y) -- cells, as Player.px / 16
if image then
    local u, v, size = view.project(x, y - 3) -- where a figure three cells north stands
end
```

- `draw(x, y, tall)` draws the field centred on the feet of a figure standing on cell `(x, y)`. Cells count as the host's do (`Player.px / 16`), and fractions are fine. `tall` is how many tiles the view shows from top to bottom. Leave it out for the field's own.
- It returns Papermon's own canvas, the size of the field. The next view draws over it, so draw or copy it first.
- It returns `nil` while Papermon is not the 3D field that is on, before the field has drawn once, without a depth buffer, or when the view fails. A failure is logged once.
- `project(x, y, lift)` gives where a figure standing on cell `(x, y)` has its feet in the last view: `u` and `v` as fractions of the image, and `size`, one tile as a fraction of the image height. `lift` raises the point by that many tiles. It gives `nil` before a view.
- A view leaves out the player, people, the host's field overlay and the weather. It keeps the time of day and the field's lens.
- Drawing costs about one field frame, and a taller view can load more of the map the first time. Draw every frame while your camera moves, then keep the image.
- The graphics state is saved and restored around each view.
