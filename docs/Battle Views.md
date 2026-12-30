# Battle views for other mods

A battle mod can set its battles in Papermon's 3D field: the place around the player, in Papermon's own light, without people. Papermon's own [Battle Scenes](Battle%20Scenes.md) add-on does not use this: it builds scenes of its own. A battle mod asks for a view when it wants one, and Papermon draws nothing for battles on its own.

## Ask for a view

FireRed and LeafGreen. Look it up once every mod has loaded, since Papermon may load after yours:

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

- `draw(x, y, tall, pitch, fov, yaw)` draws the field centred on the feet of a figure standing on cell `(x, y)`. Cells count as the host's do (`Player.px / 16`), and fractions are fine.
  - `tall` is how many tiles the view shows from top to bottom at its centre. Leave it out for the field's own.
  - `pitch` is how far the camera looks down, in radians. Leave it out for the field's own, about 49 degrees. A view with its own pitch leaves out what is within a few tiles of the lens, so a tuft of grass right under the camera does not fill the picture.
  - `fov` is the lens's vertical angle, in radians. Leave it out for the field's own, about 16 degrees.
  - `yaw` turns the camera about the view's centre, in radians, positive towards the west (anticlockwise seen from above). Leave it out to look north as the field does. The field is built to be seen from the south, so keep turns small.
- It returns Papermon's own canvas, the size of the field. The next view or field frame draws over it, so draw or copy it first.
- It returns `nil` while Papermon is not the 3D field that is on (the Original and HGSS views included), before the field has drawn once, without a depth buffer, on GPUs that use the compact renderer, or when the view fails. A failure is logged once.
- `project(x, y, lift)` gives where a figure standing on cell `(x, y)` has its feet in the last view that finished drawing: `u` and `v` as fractions of the image, and `size`, one tile as a fraction of the image height. `lift` raises the point by that many tiles. It gives `nil` before a view, and after a view that failed.
- If `view.depth` exists, call `local depth, clipScale = view.depth()` after a successful draw. It returns nothing without a current view. The canvas belongs to Papermon. Only sample it, and only until the next draw attempt, field frame or invalidation.
  - Sample the red channel at the same UVs as the image. Compare `2 * sample.r - 1` with `-clipScale * d / w`, where `d` is camera depth in tiles increasing towards the viewer and `w` is the perspective divisor. Smaller values are nearer.
- `api.tilt` and `api.turn` are `true`: the view takes `pitch` and `fov`, and `yaw`.
- A view leaves out the player, people, the host's field overlay and the weather. It keeps the time of day.
- Drawing costs about one field frame, and a taller view can load more of the map the first time. Draw every frame while your camera moves, then keep the image.
- The graphics state is saved and restored around each view.
