# Changelog

## 1.15.3

- On Android, **Cathode** now retries automatically if the picture turns red or nearly black, or if your device can’t run the effect on the first try. (@Nexhas28)
- The retry keeps the full CRT effect, including scanlines, glow, dither filtering and high-refresh beam scanning. It may run more slowly on some phones. (@Nexhas28)
- **FireRed in Pallet Town** · Cathode off and on<br>![Trainer in Pallet Town with Cathode off](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.3/docs/images/cathode-firered-off.png) ![The same trainer with Cathode on](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.3/docs/images/cathode-firered-on.png)

## 1.15.2

- Both Pokémon now stay visible in **Battle Scenes** with **Cathode** on, even when the arena has black bars above and below it. This fixes missing original and animated sprites on high-resolution screens. (@Nexhas28)
- **FireRed in Mt. Moon** · Before (1.15.1) and after (1.15.2), with Cathode on in both screenshots<br>![Before the fix, the battle menu shows Charizard and Clefairy but the arena is empty](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.2/docs/images/cathode-battle-before.png) ![After the fix, Charizard faces Clefairy in the arena](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.2/docs/images/cathode-battle-after.png)

## 1.15.1

- Fixed an issue on Android that could make **Cathode** show **Failed** when you turned it on in **Options → PAPERMON**. (@Nexhas28)
- **FireRed in Pallet Town** · Before (Cathode off) and after (Cathode on)<br>![Trainer in Pallet Town with Cathode off](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.1/docs/images/cathode-firered-off.png) ![The same trainer with Cathode on](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.1/docs/images/cathode-firered-on.png)
- **Crystal in New Bark Town at night** · Before (Cathode off) and after (Cathode on)<br>![New Bark Town at night with Cathode off](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.1/docs/images/cathode-crystal-off.png) ![The same night scene with Cathode on](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.1/docs/images/cathode-crystal-on.png)

## 1.15.0

- Give FireRed, LeafGreen and Crystal the scanlines, colour and glow of a CRT television with **Options → PAPERMON → CATHODE**. It starts off and remembers your choice when you switch views with F7. (@Nexhas28)
- Cathode follows your zoom on the map and works in 3D battles. If you use Battle Scenes, update both mods together. (@Nexhas28)
- On a Mac, turn on Cathode and restart the game once for full Retina detail. (@Nexhas28)
- **FireRed in Pallet Town** · Before (Cathode off) and after (Cathode on)<br>![Trainer in Pallet Town with Cathode off](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.0/docs/images/cathode-firered-off.png) ![The same trainer with Cathode on](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.0/docs/images/cathode-firered-on.png)
- **Crystal in New Bark Town at night** · Before (Cathode off) and after (Cathode on)<br>![New Bark Town at night with Cathode off](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.0/docs/images/cathode-crystal-off.png) ![The same night scene with Cathode on](https://raw.githubusercontent.com/Nexhas28/papermon/v1.15.0/docs/images/cathode-crystal-on.png)

## 1.14.2

- In Pokémon Crystal, cave walls, slopes and ledges now meet the floor at the right height. Small rock platforms in Victory Road and other caves now have square tops. (@Nexhas28)
- Your feet now follow each step on cave stairs, and the camera moves smoothly between landings in both 3D and HGSS. (@Nexhas28)
- Fixed gaps along cliffs and shorelines where maps meet in Pokémon Crystal, especially when zoomed out. (@Nexhas28)

## 1.14.1

- Fixed visual glitches in Pokémon Crystal 3D battles: removed trailing smears behind moving Pokémon and trainers, removed solid white boxes around original trainer and Pokémon sprites (while keeping interior details like shirts and highlights), smoothed the opponent slide-in during battle intros, and anchored the party Poké Ball tray onto its navy plate. (@Nexhas28)
- Improved performance across FireRed and LeafGreen overworlds with faster shadow, lighting, reflection, water, scenery, and terrain rendering plus much lower memory churn while walking and standing still, with no change to how the game looks. (@Nexhas28)
- Improved Pokémon Crystal overworld performance both frame-to-frame and while loading maps—especially in interiors, caves, and towns at night—by cutting redundant graphics work and caching still lighting passes, keeping the exact same visuals. (@Nexhas28)
- Made 3D Battle Scenes run smoother and load Pokémon faster by batching ground shadows, trimming redundant graphics updates and sprite readbacks, and optimizing smooth animation blending without changing the visual quality. (@Nexhas28)

## 1.14.0

- Battle Scenes now supports Pokémon Crystal across Johto and Kanto, with 3D arenas for all Johto and Kanto gyms, the Indigo Plateau Elite Four and Champion, Ruins of Alph, Sprout Tower, Tin Tower, Burned Tower, Ice Path and Mt. Silver, following Crystal’s time of day and supporting both animated and original sprites. (@Nexhas28)
- Added support for Untamed Advanced in FireRed and LeafGreen: your follower Pokémon, overworld wild encounters and their icons and spawn effects appear in **3D**, **Original** and **HGSS**, and enabling **Mod sprites** updates static Pokémon on the map with their animated sprites. (@Nexhas28)
- Improved outdoor lighting in FireRed and LeafGreen with richer daylight, softer sunsets and warm pools of light around street lamps and lit windows at night when a time-of-day mod is active. (@Nexhas28)
- Indoor areas now do less graphics work on empty lighting tiles, making interiors run more smoothly without changing how they look. (@Nexhas28)

## 1.13.3

- Battle Scenes now shows your Pokémon from head to toe when a compatible sprite mod provides a full back view. Its feet rest on the ground, and the game’s original back sprites keep their usual framing. (@poooooby)
- In FireRed and LeafGreen, compatible battle mods can now stage battles in the 3D scenery around you, with their own camera angles and Papermon’s time-of-day lighting. Battle Scenes keeps its own arenas. (@poooooby)

## 1.13.2

- In FireRed and LeafGreen, the wooden partitions in Saffron City’s Fighting Dojo now stand upright. The scrolls hang on the back wall, the flower sits in its vase, and the entrance pedestals have round stone tops. (@Nexhas28)

## 1.13.1

- The missing **Standing Grass** option is now available in FireRed and LeafGreen on mobile devices that support instanced drawing, including in compact mode. Turn it on under **Options → Papermon → Standing Grass**. (@Nexhas28)
- Standing grass starts **OFF** on mobile and uses fewer blades to reduce the load on your device. It still starts **ON** on supported desktops. The game remembers your choice. (@Nexhas28)

## 1.13.0

- Added full 3D support for Pokémon Crystal across Johto and Kanto, covering towns, routes, buildings, furnished interiors, caves, ruins, animated water and flowers, real-time shadows, Flash lighting in dark caves, and glowing night windows. Press **F7** to cycle 3D, HGSS and Off. (@Nexhas28)
- Exploring FireRed and LeafGreen now streams terrain more smoothly at normal speed and during fast travel, especially across Route 22 and town entrances, while using less texture memory. (@Nexhas28)

## 1.12.11

- Short grass now stands upright and sways in the wind in FireRed and LeafGreen on supported desktops. Tall grass and wild encounters work as before. (@Nexhas28)
- **Options → PAPERMON → STANDING GRASS** starts **ON**. If the game slows down, turn it **OFF** to restore flat lawns. The game remembers your choice. (@Nexhas28)

## 1.12.10

- The 3D field now does less graphics work each frame by skipping hidden surfaces and unnecessary shadow and reflection work, so exploring should run more smoothly on Switch, desktop and phones. (@Nexhas28)
- Drawing characters and planning map borders in the 3D field now does less repeated work. (@Nexhas28)
- Battle Scenes now does less work each frame by skipping empty layers and limiting sprite redraws to the area around each Pokémon, so 3D battles should run more smoothly on Switch and slower devices. (@Nexhas28)

## 1.12.9

- Added a **BATTLE SPRITES** option under **Options → PAPERMON**. Choosing **ORIGINAL** brings back the game’s own sprites in 3D battles without needing a Pokémon Black or White import; **ANIMATED** stays the default and still needs the import on Windows, macOS, Linux, Android and Xbox. Changes apply from the next battle. (@Nexhas28)
- With **POKÉDEX SIZES** on, small Pokémon such as Rattata are now drawn closer to their real size against the scenery in Battle Scenes; with it off, sizes stay the same as before. (@Nexhas28)

## 1.12.8

- **Battle Scenes now needs your own Pokémon Black or White.** On Windows, macOS, Linux, Android and Xbox, import it under **Extra Importers** in the Gen1Recomp launcher’s settings. Without it, battles stay in 2D and a message in the first battle tells you what to import. iOS, Switch and PS4 are unchanged. (@Nexhas28)
- **Options → PAPERMON** shows **NEEDS IMPORT** beside **BATTLE SCENES** while the Pokémon Black or White import is missing. (@Nexhas28)
- Battle Scenes no longer shows stray pixels from the neighbouring animation frame or broken outlines on animated Pokémon such as Squirtle. (@Nexhas28)

## 1.12.7

- Battles in Seafoam Islands and Icefall Cave now take place in icy caves with snowdrifts, frosted rock, ice pillars and hanging icicles, including icy pools on water. (@Nexhas28)
- Removed gem clusters from cave battle scenes, Saffron Gym and Lorelei’s room, and gave Lorelei’s room matching ice pillars and icicles. (@Nexhas28)
- Icicles and stalactites now hang from a ceiling in tall battle views in caves, Seafoam Islands, Icefall Cave and Lorelei’s room. (@Nexhas28)
- Opening the party, a Pokémon’s summary or the Berry Pouch during a battle with Kanto Gear now keeps the 3D scene on the main screen. (@Nexhas28)
- Battle scenes now keep their floor and shadows after you change **FAITHFUL RATIO** in the options. (@Nexhas28)
- 3D battles now return in the next battle after a brief graphics error instead of staying off until you restart the game, and a sprite-measuring error no longer leaves the field black. (@Nexhas28)
- Battle Scenes loads faster when you switch back and forth between two battle locations. (@Nexhas28)
- Battle Scenes does less graphics work on frames without a full-screen flash or fade. (@Nexhas28)
- On phones, other characters walk smoothly while you stand still. (mleo2003)
- Reduced stutter when riding the Pokémon Center escalator in either direction. (@Nexhas28)
- Outdoor areas near the edge of a map now load with shorter pauses, most noticeably on routes and in towns near the sea. (@Nexhas28)
- Still rooms containing item balls, boulders and other 3D objects now do less graphics work while nothing is moving. (@Nexhas28)
- The 3D field no longer stays black for the rest of the session after a brief graphics error, such as running short of memory while resizing the window. (@Nexhas28)
- The Crystal preview no longer drops to 2D for the rest of the session after a brief graphics error, such as running short of memory while resizing the window. (@Nexhas28)

## 1.12.6

- The 3D view stays on when you cross between maps, even at 4× speed. (@Nexhas28)
- Entering towns with the camera zoomed out is smoother, especially on the way into Vermilion City. (@Nexhas28)
- Battles stay in 3D when an opponent uses an original Pokémon sprite. (@Nexhas28)
- Cliffs no longer stretch into long triangles on some mobile devices. (@Nexhas28)
- Battle arenas now show the right lighting and scenery when you move between locations. (@Nexhas28)

## 1.12.5

- The first rival battle stays in 3D while Professor Oak gives you advice. (@Nexhas28)
- To make small Pokémon easier to see in battle, turn off **POKÉDEX SIZES** under **Options → PAPERMON**. The setting is on by default. (@Nexhas28)

## 1.12.4

- Walls in the Power Plant now meet at the same height without gaps at corners. (@Nexhas28)
- The Power Plant’s rubble now appears as piles of broken stone. (@Nexhas28)
- Power boxes in the Power Plant now have 3D cases, doors and latches. (@Nexhas28)
- Your Pokémon and its HP bar stay steady while you choose a move or action in Battle Scenes. (@Nexhas28)
- Battle Scenes no longer cuts off the tops of tall Pokémon from sprite mods. (@poooooby)
- Animated Pokémon from sprite mods keep a consistent size in battle. (@poooooby)

## 1.12.3

- Running and cycling in 3D are smoother at 2× and 4× speed. (@Nexhas28)
- Switching game speed while moving causes fewer pauses. (@Nexhas28)
- Routes scroll more smoothly when you zoom out on a computer. (@Nexhas28)
- On computers, the game is less likely to pause the first time you walk behind a tree. (@Nexhas28)

## 1.12.2

- The 3D battle scene stays visible when you open the bag on Kanto Gear’s companion screen. (@Nexhas28)
- Kanto Gear keeps showing battle messages after you back out of the bag or throw a Poké Ball. (@Nexhas28)

## 1.12.1

- Battle Scenes now shares Papermon’s version number. Install the new Battle Scenes ZIP once to get future updates through the launcher.

## 1.12.0

- You can now explore LeafGreen in 3D. (@Nexhas28)
- Battle Scenes now supports single battles in LeafGreen. (@Nexhas28)
- Battles run more smoothly on phones and computers. (@Nexhas28)

## 1.11.1

- Brings Papermon 1.12.0’s LeafGreen support and battle performance improvements to the 1.11 series. If you already have 1.12.0 or newer, keep it installed.

## 1.11.0

- Cliffs, woods and lake banks now continue past map edges. (@Nexhas28)
- Areas with lots of trees run more smoothly on Android. (@Nexhas28)
- Pokémon Center counters no longer disappear. (@Nexhas28)
- The Battle Scenes add-on brings single battles into 3D settings that match your surroundings. (@Nexhas28)
- Both Pokémon move in battle when you import Pokémon Black or White. (@Nexhas28)
- Pokémon now appear at sizes based on their Pokédex heights. (@Nexhas28)

## 1.10.7

- With a compatible clock mod, outdoor light now changes from dawn to dusk and windows glow at night. Without a clock mod, it stays daylight. (@poooooby)
- After enabling Tilt in FireRed, you can now switch back to 3D from the PAPERMON row in Options. This turns Tilt off automatically. (@Nexhas28)

## 1.10.6

- Fixed black squares that could cover the 3D world on some Android phones. (@Nexhas28)
- Shadows no longer flicker or linger when characters move on Android. (@Nexhas28)
- Fixed colored streaks and gaps along the edges of water on Android. (@Nexhas28)
- Android phones can draw the world faster while keeping waterfalls, fountains and reflections intact. (@Nexhas28)
- Walking and camera movement look smoother on Android screens that support 90 Hz or 120 Hz. (@Nexhas28)

## 1.10.5

- The 3D world is no longer upside down on iPhone and iPad. (@bryanthaboi)
- Characters no longer disappear after your first step on iPhone and iPad. (@bryanthaboi)
- Pokémon added by other mods now show up in the 3D world, and big ones like Lugia and Onix no longer get cut off. (@poooooby)
- Papermon now stays off and tells you why if you also have SuperVoxel69, Voxel Diorama or Gmarc's Gen 2 Voxel Mod switched on. Switch the other mod off to use Papermon. (@bryanthaboi)
- Papermon now needs Gen1Recomp 0.4.13 or newer, and tells you if yours is too old. (@bryanthaboi)

## 1.10.4

First public release.

- 3D, Original and HGSS views of the FireRed field, built from your own import.
- Modelled buildings, interiors, terrain, water, shadows and depth of field.
- Crystal preview of the upstairs bedroom in New Bark Town and Route 29.
