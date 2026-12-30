# Papermon

[![Watch the Papermon launch trailer](docs/images/trailer.jpg)](https://github.com/Nexhas28/papermon/releases/download/v1.10.4/Papermon-Launch-Trailer.mp4)

**[Download Papermon 1.15.2](https://github.com/Nexhas28/papermon/releases/latest)** · [Watch the trailer](https://github.com/Nexhas28/papermon/releases/download/v1.10.4/Papermon-Launch-Trailer.mp4) · [Read the guide](docs/Papermon%20Guide.md)

Papermon is an HD-2D field renderer for FireRed or LeafGreen in [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp). It turns the maps, tiles and sprites from your own import into a 3D field with connected streets, furnished interiors, animated water, shadows and depth of field. Press **F7** to cycle the views: 3D, Original, HGSS and Off.

It also supports Pokémon Crystal across Johto and Kanto — towns, routes, furnished interiors, caves, ruins, real-time shadows, and glowing night windows (F7 cycles 3D, HGSS and Off).

This build adds [Cathode](docs/Papermon%20Guide.md#cathode) under **Options → PAPERMON → CATHODE**. It simulates a slot-mask CRT and stays on across F7 view changes. It starts **OFF**.

## Screenshots

| | |
| --- | --- |
| ![Celadon Department Store](docs/images/celadon-city.jpg) | ![Cinnabar Island](docs/images/cinnabar-island.jpg) |
| ![Viridian City Gym](docs/images/viridian-city.jpg) | ![Crossing a bridge over open water](docs/images/bridge.jpg) |
| ![Inside a Pokémon Center](docs/images/pokemon-center.jpg) | ![Professor Oak's lab](docs/images/oaks-lab.jpg) |

### Three views

All three screenshots show the same spot on Silph Co. 4F. **Off** shows FireRed’s native graphics.

| 3D | Off | HGSS |
| --- | --- | --- |
| ![Silph Co. in 3D](docs/images/silph-co-3d.png) | ![Silph Co. with Papermon off](docs/images/silph-co-off.png) | ![Silph Co. in HGSS](docs/images/silph-co-hgss.png) |

## Install

1. Open **Mods** in the Gen1Recomp launcher.
2. Download `papermon-1.15.2.zip` from the [latest release](https://github.com/Nexhas28/papermon/releases/latest). Drop it onto the launcher and enable **Papermon** for FireRed, LeafGreen or Crystal.
3. Start the game and press **F7** to choose a view.

Papermon needs an up-to-date Gen1Recomp build and your own game import. No ROM or game data is included. The [guide](docs/Papermon%20Guide.md) covers requirements, controls and compatibility.

## Battle Scenes add-on

**Papermon • Battle Scenes** brings single battles into 3D settings that match where you are in FireRed, LeafGreen or Crystal.

| Viridian Forest | Route 19 beach |
| --- | --- |
| ![Charizard facing Pikachu in a forest clearing](docs/images/battle-forest.png) | ![Pikachu facing Snorlax on the sand beside the sea](docs/images/battle-beach.png) |
| **Cave** | **Lance's room** |
| ![Pikachu facing Onix among the rocks of a cave](docs/images/battle-cave.png) | ![Venusaur facing Lance's Gyarados on the red carpet](docs/images/battle-lance.png) |

The animated sprites come from your own copy of Pokémon Black or White. On Windows, macOS, Linux, Android and Xbox, they need that import, and battles stay in 2D without it. If you prefer your game's original sprites, set **BATTLE SPRITES** to **ORIGINAL** under **Options → PAPERMON**. 3D battles then need no import. The launcher can't import Black or White on iOS, Switch or PS4. Without the import, battles there are in 3D with the original sprites.

Battle Scenes also requires Papermon. Download the separate `papermon_battles` ZIP alongside Papermon on the [latest release](https://github.com/Nexhas28/papermon/releases/latest) and follow the [add-on guide](docs/Battle%20Scenes.md).

## Build from source

| Directory | Contents |
| --- | --- |
| [mods/papermon](mods/papermon/) | The installable mod |
| [mods/papermon_battles](mods/papermon_battles/) | The Battle Scenes add-on, a mod of its own |
| [tools](tools/) | Packaging script and test loader |
| [tests](tests/) | Regression tests that run without game data |
| [docs](docs/) | Player guides ([Papermon](docs/Papermon%20Guide.md) and [Battle Scenes](docs/Battle%20Scenes.md)), [geometry library reference](docs/Geometry.md), [time of day for other mods](docs/Time%20of%20Day.md) and [battle views for other mods](docs/Battle%20Views.md) |

`make check` runs the linter and tests. It needs LuaJIT, Luacheck and Python 3 (plus `glslangValidator` and `clang++` for the full shader checks). GitHub [runs the same checks](.github/workflows/test.yml) on every pull request and push to `main`. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, test suites and pull request guidelines.

`make pack GEN1RECOMP=/path/to/gen1recomp` validates both mods with Gen1Recomp's modkit and writes one ZIP for each to `dist/`. Each ZIP works on all platforms.

To publish a release, set the same new `version` in both manifests, add a matching section to `CHANGELOG.md`, update the ZIP names here and in both guides, then push to `main`. The [release workflow](.github/workflows/release.yml) tests and publishes both ZIPs together. Gen1Recomp compares both installed versions with the same release tag, even when only one mod changed.

Keep the filenames exactly `<mod_id>-<version>.zip` so the launcher can distinguish the overlapping IDs. Gen1Recomp 0.4.20 caches one selected ZIP per repository string. The lowercase owner in Battle Scenes’ top-level `github` field gives it a separate cache entry for the same GitHub release.

The changelog section becomes the release notes, and the release stops if it is missing or has no bullet list. Write it for players:

- Use a short bullet list, with one improvement in each bullet.
- Say what is better in the game in plain words, without code or file names.
- If a pull request made the change, end the bullet with its author's GitHub name in brackets. Leave the name as plain text so that GitHub links it.

```markdown
## 1.2.3

- Characters no longer disappear when you walk on iPhone and iPad. (@username)
- Caves load faster.
```

## License

Copyright (C) 2026 Nexhas28. Released under the [GNU GPL version 3](LICENSE) with a [required attribution term](ATTRIBUTION.md).

The Cathode port in `mods/papermon/cathode.lua` and `cathode*.glsl` carries the [GNU AGPL version 3](mods/papermon/CATHODE-LICENSE). The mod ZIP includes the shader and Lua sources.

You may study, modify and build on this mod. If you share a copy or anything based on it, you must release it under the same license with its source, keep the notices, and visibly credit "Based on Nexhas28's Papermon" with a link to this repository.

## Credits

Based on Nexhas28's Papermon (https://github.com/Nexhas28/papermon)

[Cathode](https://github.com/jeff-strutb/nativeshvc/tree/e83289edccebc9823e2afd727c2d7a30552e1dec/src/render/shaders/cathode) and its [rendering code](https://github.com/jeff-strutb/nativeshvc/blob/e83289edccebc9823e2afd727c2d7a30552e1dec/src/engine/cathode.c) are adapted from nativeshvc by Jeffrey Wilbur, Strut B, LLC.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)

Pokémon and all related names and content belong to Nintendo, Creatures Inc. and GAME FREAK inc. This is an unofficial fan project and is not affiliated with them. It contains no ROM data.
