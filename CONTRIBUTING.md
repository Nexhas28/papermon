# Contributing to Papermon

Papermon is a Lua mod for [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) covering the main HD-2D field renderer (`mods/papermon`) and the Battle Scenes add-on (`mods/papermon_battles`).

## Repository layout

| Path | Purpose |
| --- | --- |
| `mods/papermon/` | Main Papermon mod (`manifest.json`, Lua modules, GLSL shaders, licence copies) |
| `mods/papermon_battles/` | Battle Scenes add-on mod |
| `tests/` | Offline Lua and Python test suites, plus engine-coupled Lua checks |
| `tools/` | Test module loader (`papermon_modules.lua`) and release verifier (`release.py`) |
| `docs/` | Player guides, [Geometry.md](docs/Geometry.md) and [Time of Day.md](docs/Time%20of%20Day.md) |

Every file inside `mods/papermon/` and `mods/papermon_battles/` is checked by `tests/workspace.py`. Each mod includes `manifest.json`, `LICENSE`, `ATTRIBUTION.md`, and `.lua`/`.glsl` files reachable from `main.lua` via `module(...)`, `pixelShader(...)` or `mod:read("....glsl")`. Keep `LICENSE` and `ATTRIBUTION.md` in each mod folder identical to the root copies. The main mod also includes [CATHODE-LICENSE](mods/papermon/CATHODE-LICENSE) for the AGPLv3 code adapted from [nativeshvc](https://github.com/jeff-strutb/nativeshvc).

## Setup

To run the offline linter and test suite you need:

- `luajit`
- `luacheck`
- `python3`

For full shader verification in `tests/shaders.py`, also install:

- `glslangValidator` (`glslang-tools` on Debian/Ubuntu) — checks OpenGL ES 3.2 and ES 1.00 shader compilation and `highp` precision
- `clang++` — runs the synthetic lens filter checks

If either tool is missing locally, `tests/shaders.py` prints a `Skipping ...` line and skips those checks. CI requires both tools and fails if anything is skipped.

### Optional Gen1Recomp checkout

Validating and packaging the mods — and running the engine-coupled tests (`tests/updates.lua` and `tests/tilt.lua`) — requires a local [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) checkout at `.local/gen1recomp` (or pass `GEN1RECOMP=/path/to/gen1recomp`). CI checks out the tag pinned in `GEN1RECOMP_REF` inside [`.github/workflows/release.yml`](.github/workflows/release.yml) and also installs `python3-pil` alongside the other packages.

## Make targets

| Command | What it does |
| --- | --- |
| `make lint` | Checks mod package layout (`tests/workspace.py`), runs `luacheck` on both mods (`--std luajit --globals love --max-line-length 140 --quiet`), and syntax-checks `tools/*.py` and `tests/*.py`. |
| `make check` | Runs `make lint`, all Lua suites in `LUA_TESTS`, all Python suites in `PY_TESTS`, and (when the Gen1Recomp checkout is present) `tests/updates.lua` and `tests/tilt.lua` for FireRed and LeafGreen. |
| `make check-gpu` | Runs Cathode on synthetic pictures in LÖVE 11.5, including a high-DPI battle before and after the opponent faints. Requires `love` on your path, GLSL 3 and RGBA16F. The test simulates refresh timing, so a 60 Hz display works. CI runs both desktop OpenGL and OpenGL ES under Xvfb with Mesa. The ES suite repeats the rendering checks with RGBA16F disabled and tests recovery from failed shader passes. |
| `make validate` | Runs `make lint` and `modkit.py validate` on both mods. Uses `BASE=imported` by default; pass `BASE=fixture` to validate without imported game data. |
| `make pack` | Runs `make validate`, builds `dist/papermon-<version>.zip` and `dist/papermon_battles-<version>.zip`, and verifies both archives and guides with `tools/release.py`. |

## Tests

- **Offline Lua suites** live in `tests/<name>.lua` and run under `luajit` without LÖVE or game data (several load mod files via `tools/papermon_modules.lua`). Add new suite stems to `LUA_TESTS` in [`Makefile`](Makefile). Helper files that are loaded by other tests rather than run directly (such as `tests/terrain_mesh.lua`) are not listed in `LUA_TESTS`.
- **Python suites** live in `tests/<name>.py` (`shaders.py` and `workspace_test.py`). Add new suite stems to `PY_TESTS` in [`Makefile`](Makefile).
- **Engine-coupled Lua suites** (`tests/updates.lua` and `tests/tilt.lua`) take the Gen1Recomp checkout path as an argument and are invoked conditionally by the `check` target in [`Makefile`](Makefile).

## Branches and pull requests

- Branch from `origin/main`. Use a short prefixed name matching the repository's history: `fix/...`, `perf/...`, `feature/...`, `docs/...`, `test/...`, `ci/...`, `chore/...`, or `release/X.Y.Z` for releases.
- Keep each pull request focused on a single concern.
- Write clear, sentence-case PR titles describing what changed (for example, *Stop repeated terrain rebuilds when entering towns at wide zoom*).
- Run `make check` before opening a PR and fill in [`.github/pull_request_template.md`](.github/pull_request_template.md). GitHub Actions ([`.github/workflows/test.yml`](.github/workflows/test.yml)) runs `make check` (rejecting any skipped tests) and `make pack BASE=fixture` on every PR and push to `main`.
- Do not bump the `version` field in `mods/papermon/manifest.json` or `mods/papermon_battles/manifest.json` in ordinary PRs: merging a higher version in `mods/papermon/manifest.json` to `main` automatically publishes a GitHub release, and bumping `mods/papermon_battles/manifest.json` alone breaks shared versioning across both mods.
- Use the issue forms in [`.github/ISSUE_TEMPLATE/bug_report.yml`](.github/ISSUE_TEMPLATE/bug_report.yml) for bug reports and [`.github/ISSUE_TEMPLATE/feature_request.yml`](.github/ISSUE_TEMPLATE/feature_request.yml) for feature requests.

## Release procedure

Papermon and Battle Scenes are released together under one shared version number (`X.Y.Z`).

1. Create a branch named `release/X.Y.Z` from `origin/main`.
2. Update all six versioned files:
   - Set `"version": "X.Y.Z"` in both `mods/papermon/manifest.json` and `mods/papermon_battles/manifest.json`. Keep the lowercase `"github": "nexhas28/papermon"` value in Battle Scenes so the Gen1Recomp launcher caches the two ZIPs separately.
   - Add a `## X.Y.Z` section at the top of `CHANGELOG.md` written for players as a plain `- ...` bullet list (no code or file names; end PR-backed bullets with `(@username)` in plain text). The release workflow extracts this section as the release notes and fails if it is missing or contains anything other than `- ...` lines.
   - Update the version and ZIP filenames across the docs: `papermon-X.Y.Z.zip` and the download link in `README.md`, `papermon-X.Y.Z.zip` and the heading in `docs/Papermon Guide.md`, and `papermon_battles-X.Y.Z.zip` and the heading in `docs/Battle Scenes.md`. `tools/release.py` checks that both guides reference their new ZIP filename.
3. Open a PR titled `Prepare Papermon and Battle Scenes X.Y.Z` and wait for the test workflow to pass.
4. Merging the PR to `main` triggers [`.github/workflows/release.yml`](.github/workflows/release.yml), which checks that `mods/papermon/manifest.json` is ahead of every existing `v*` tag, runs `make check` and `make pack BASE=fixture`, and publishes release `vX.Y.Z` with both ZIPs attached.

## What never goes in the repository

Never commit game data, ROMs, saves or local build artefacts. [`.gitignore`](.gitignore) excludes:

- ROMs, saves and LÖVE archives: `*.gba`, `*.gb`, `*.gbc`, `*.sav`, `*.srm`, `*.state*`, `*.love`
- Local checkouts, scratch files, logs and packaged archives: `/.local/`, `/build/`, `/dist/`, `*.zip`, `*.log`

## Licence and attribution

Papermon is released under the [GNU GPL v3](LICENSE) with the GPLv3 Section 7(b) attribution term in [`ATTRIBUTION.md`](ATTRIBUTION.md). Any copy, fork, modified version or work based on this mod must keep `LICENSE`, `ATTRIBUTION.md` and all copyright and author notices, and visibly credit:

> Based on Nexhas28's Papermon (https://github.com/Nexhas28/papermon)
