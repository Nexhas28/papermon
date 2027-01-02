# Papermon 1.15.3 guide

## Install

You need an up-to-date [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) build with the Gen 3 world rendering hook, and your own FireRed or LeafGreen import. Papermon needs Gen1Recomp 0.4.13 or newer. The original 0.2.62 application bundle lacks the hook.

1. Open **Mods** in the Gen1Recomp launcher. If an older Papermon is installed, remove that version first.
2. Drop `papermon-1.15.3.zip` onto the launcher. Enable **Papermon** for **FireRed**, **LeafGreen** or **Crystal**. Its engine permission gives the renderer access to the live layout, textures, actor poses and field effects.
3. Launch your game. Papermon stays off while SuperVoxel69, Voxel Diorama or Gmarc's Gen 2 Voxel Mod is enabled, so disable those first. If another world renderer takes precedence, switch it off.

The same ZIP works on every platform Gen1Recomp supports. It includes the Lua source, shaders and a manifest. Gen1Recomp gets the game data from your import.

## Controls

Press **F7** during free movement to cycle views, or change **Options → PAPERMON → DISPLAY MODE**. Some Mac keyboards use **Fn + F7**. Gen1Recomp remembers the setting.

| View | Appearance |
| --- | --- |
| 3D | Daylight, soft focus, shadows and a tilted perspective camera |
| Original | Centred parallel view with square office floor tiles and full-height office desks |
| HGSS | Offset orthographic view with daylight |
| Off | Gen1Recomp’s original field |

The 3D camera tilts 41.32° from overhead and uses a 16.18° vertical field of view. Objects near the bottom of the screen appear larger than distant ones. All three views follow the player indoors, even when the entire room fits on screen.

3D remains the default. Press F7 once from 3D to reach Original.

Use the host’s normal controls. Defaults include arrows or WASD to walk, Z to confirm, X to cancel and Escape for Start. Switch to **Off** to compare in place.

### Cathode

Set **Options → PAPERMON → CATHODE** to **ON** in FireRed, LeafGreen or Crystal. It starts **OFF**. Gen1Recomp remembers it separately from **DISPLAY MODE**, so you can use it with any F7 view, including **Off**. If you play with Battle Scenes, update both ZIPs so 3D battles use the same shader.

[Cathode](https://github.com/jeff-strutb/nativeshvc#cathode) simulates a CRT’s scanlines, coloured slots, bloom, glass reflections and fading phosphor glow. The picture expands slightly after a sudden jump in brightness. Fine mask detail fades out at smaller window sizes.

Cathode follows Gen1Recomp’s **ZOOM** setting on the map. At the widest views, the shader limits its internal grid to 1024 × 576 to control GPU memory use. It still draws sprite edges at the window’s full resolution.

Where Papermon and Battle Scenes can save the scenery behind the sprites, Cathode uses it to blend checkerboard transparency while keeping the background sharp. On frames that arrive already combined, it detects dithering from the picture. The host can apply **Shader FX** and draw overlays afterward. Turn **Shader FX** off to see Cathode on its own.

On a 120 Hz or faster display, the beam scans from top to bottom when the game keeps pace with the display. A lower frame cap or a missed refresh returns it to a steady picture. Cathode leaves the frame cap unchanged.

On a Mac, start the game with Cathode already **ON** to get Retina resolution. If you just enabled it, close and reopen the game once. The window keeps its size, and the extra pixels let Cathode show finer detail in fullscreen. Changing resolution during play can clear the game's map textures, so Retina mode stays in effect for the session even if you toggle Cathode off.

Gen1Recomp outputs SDR. On OpenGL ES, Cathode can store the same 16-bit values in pairs of 8-bit textures if floating-point buffers are unavailable or produce a corrupt picture. All effects remain active. This can take more GPU time.

**N/A** means the device lacks GLSL 3 or required render targets. If you see **FAILED**, the game continues without the effect. Switch Cathode off and back on to retry.

### Standing grass

In FireRed and LeafGreen, open **Options → PAPERMON → STANDING GRASS**. The setting appears on devices that support instanced drawing. It starts **ON** on desktop and **OFF** on mobile (OpenGL ES), including compact mode. Mobile uses fewer blades to reduce rendering work.

Turn it **OFF** for the original flat lawn if the game slows down. The field may pause briefly as it rebuilds. Gen1Recomp remembers your choice. Tall grass, wild encounters and Crystal are unchanged.

### Untamed Advanced

Enable [Untamed Advanced](https://github.com/goldenroddeptstore/Untamed-Advanced) alongside Papermon in FireRed or LeafGreen to see your follower and wild Pokémon in **3D**, **Original** and **HGSS**. Use **Followers** and **OW encounters** in Untamed Advanced’s options to choose which appear. **Mod sprites** also changes the look of Pokémon already on the map.

### Restore Papermon after changing Tilt in FireRed or LeafGreen

Turning on **Options → Extras → Tilt** saves Papermon as **Off**. Turning Tilt back off or reinstalling the mod leaves that setting in place.

Open **Options → PAPERMON → DISPLAY MODE** and press Right once from **Off** to select **3D**. This turns Tilt off automatically. With a keyboard, you can also close the menu and press **F7** while you can walk.

## What changes

Papermon builds the field as you move. It reads tile artwork, neighboring tiles, collision and behavior data to separate the ground from structures and objects. It uses your game’s original pixels for surface textures and upright animated characters. Hidden faces, trim, thickness and lighting are inferred. Some uncommon details remain painted on surfaces.

Buildings share wall edges. Rails connect around turns. Furniture exposes the floor underneath, and the healing animation follows the machine. The camera can see through a small area of an obstruction when it covers the trainer. The field stays continuous as a connected route changes its coordinate system.

Papermon keeps no clock of its own. When another mod keeps one, such as WoobleDex, the field outdoors follows its time of day: dawn, a golden afternoon, sunset with the windows lit, a violet twilight and night, blending slowly from one to the next. Without such a mod it stays in daylight.

Gen1Recomp still runs the story, movement rules, menus, dialogue, battles and saving. The mod leaves battles in the host’s original presentation. The separate [Battle Scenes add-on](Battle%20Scenes.md) shows them in 3D scenes. Other ROM revisions, custom tilesets, different graphics drivers and combinations with other renderers have not been verified.

## Crystal support

With imported Crystal data, enable Papermon for **Crystal** to explore Johto and Kanto in 3D — including towns, routes, buildings, furnished interiors, caves, ruins, animated water and flowers, real-time shadows, Flash lighting in dark caves, and glowing night windows. Press **F7** to cycle 3D, HGSS and Off. The host still handles NPCs, pickups, movement, encounters and battles.
