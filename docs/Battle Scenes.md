# Papermon Battle Scenes 1.14.1

An add-on for Papermon. Single battles in FireRed, LeafGreen and Crystal take place inside a 3D scene that matches the place.

## Install

You need [Papermon](https://github.com/Nexhas28/papermon/releases/latest) 1.10.7 or newer, Gen1Recomp 0.4.20 or newer, and your own FireRed, LeafGreen or Crystal import. LeafGreen requires Papermon 1.11.1 or newer, and Crystal requires Papermon 1.13.0 or newer.

For animated sprites on Windows, macOS, Linux, Android and Xbox, you also need your own Pokémon Black or White: an untrimmed `.nds` dump of the cartridge. You don’t need it if you choose the game’s original sprites. No ROM or game data is included. The launcher can’t import it on iOS, Switch or PS4, so without an import the add-on uses the original sprites there.

1. Install and enable Papermon for your game first.
2. Download `papermon_battles-1.14.1.zip` from the [same release as Papermon](https://github.com/Nexhas28/papermon/releases/latest) and drop it onto **Mods** in the Gen1Recomp launcher.
3. Enable **Papermon • Battle Scenes** for the same game. It does not load without Papermon.
4. On Windows, macOS, Linux, Android and Xbox, open **Extra Importers** in the launcher’s settings, choose Pokémon Black or White and select your dump. Skip this step on iOS, Switch and PS4, or if you want the original sprites.
5. Start the game. For the original sprites, open **Options → PAPERMON** and set **BATTLE SPRITES** to **ORIGINAL**.

On Windows, macOS, Linux, Android and Xbox, battles stay in 2D while **BATTLE SPRITES** is on **ANIMATED** and the import is missing. Each time you start the game, the first battle that would have been in 3D shows a message that says what to import and which setting works without it. It closes after 15 seconds, when the battle ends, or when you press SELECT or tap it. **Options → PAPERMON** shows **NEEDS IMPORT** beside **BATTLE SCENES** until the import is there, and offers **OR USE ORIGINAL SPRITES**, which switches for you. You can import at any time and don’t need to reinstall the add-on. If your import is from an older version, import again.

If you have Battle Scenes 1.1.0 or earlier, install the new ZIP manually once. From 1.12.1 onward, choose **Check for updates** in **Mods** to check both mods. They share a version number and release page but install separately.

## The scenes

The place decides the scene: Viridian Forest and Ilex Forest, open routes, long grass, lakes, the sea, beaches, mountains, Mt. Ember, caves, the icy caves of Seafoam Islands, Icefall Cave and Ice Path, Ruins of Alph, Sprout Tower, Tin Tower, Burned Tower, Mt. Silver's summit, houses, the offices of Silph Co. and Goldenrod Radio Tower, hideouts and the Power Plant, the Pokémon Tower and the dojo each have their own, and so do all Johto and Kanto gyms, the Elite Four and the Champion. Outdoors the scene follows Crystal’s own clock, or the time of day that Papermon shows when another mod keeps a clock.

By default, Pokémon are sized from their Pokédex heights and how far they stand from the camera. A Pokémon one metre tall matches the scale of the scenery. Smaller Pokémon get a boost so you can still see them, and very tall ones like Onix shrink to fit.

To make small Pokémon bigger, open **Options → PAPERMON** and turn **POKÉDEX SIZES** off. Each side then uses a fixed height for all Pokémon. Wide sprites still shrink to fit the scene.

On high-resolution displays, the 3D background scales up from a 1080p view to save graphics memory. The Pokémon, move effects and text keep their usual resolution.

Gen1Recomp still runs the battle and draws every move, so the rules and the timing do not change. Oak’s advice during the first rival battle appears over the 3D scene. Double battles, the Safari Zone, ghosts, the Old Man, Poké Dude and Crystal catching tutorials, link battles and the Trainer Tower keep the original picture. When another mod shows battles in its own way and hides the game’s names and HP bars, this add-on leaves those battles to it.

## Animated or original sprites

Under **Options → PAPERMON**, **BATTLE SPRITES** chooses between **ANIMATED**, the default, and **ORIGINAL**. A change takes effect from the next battle.

With **ANIMATED** and the Pokémon Black or White import, you see both Pokémon with their animations, and your own from head to toe. On computers, the add-on fills in the poses between the original frames. The Pokémon and moving scenery animate at up to 30 frames per second. This leaves the game’s controls, menus and move effects at their usual speed. Phones show the original poses against a still background.

With **ORIGINAL**, 3D battles use the game’s own sprites for both Pokémon, even if you have the import. On iOS, Switch and PS4, battles without the import also use them with **ANIMATED**. Unown, Spinda, Castform and Deoxys always use them, because the import has only one look of each. Both games crop back sprites at the waist, so they stand at the lower edge of the screen.

If a sprite mod provides a full back view and marks where the feet are, Battle Scenes places your Pokémon on the ground and uses your **POKÉDEX SIZES** setting. Animated sprites keep a steady size as they move.

## Turn it off

Open **Options → PAPERMON** and turn **BATTLE SCENES** off. All three battle settings are also available in the mod list under **Papermon • Battle Scenes**. Setting Papermon to **Off** with F7 also restores the original battles.
