# Vespervale

[![make.fun · make-minecraft-01](https://make.fun/badge/make-minecraft-01.svg)](https://make.fun/bounty/make-minecraft-01?utm_source=github&utm_medium=readme&utm_campaign=make-minecraft-01)
[![rank](https://make.fun/badge/make-minecraft-01/benhaq/hachimicraft/rank.svg)](https://make.fun/bounty/make-minecraft-01/leaderboard?utm_source=github&utm_medium=readme&utm_campaign=make-minecraft-01)
[![reward](https://make.fun/badge/make-minecraft-01/benhaq/hachimicraft/reward.svg)](https://make.fun/bounty/make-minecraft-01?utm_source=github&utm_medium=readme&utm_campaign=make-minecraft-01)

Vespervale is a first-person fantasy voxel game made in Godot. The world is built from blocks you can mine and place — Minecraft at heart — and each of its twelve regions adds one twist: awaken shrines and face the Hollow Warden, ride wind lifts through aerial gates, hold a forge at temperature, steer a beam through mirrors, plant an orchard, escort a wagon, chart a constellation, and more. Lantern light is both your stamina and your currency: walking, placing blocks and casting moonbridges spend it, while mining pays some back.

This repository is an entry in make.fun's **Make Minecraft (with a twist!)** bounty (https://make.fun/bounty/make-minecraft-01), sponsored by Freebuff (https://freebuff.com/). The recorded Freebuff session imported the baseline game from a local Vespervale project and packaged it for the web.

This repository is the make.fun entry for that game. The Godot project lives at the repository root, and a committed web export lives in `game/` so the entry can be played as plain static files without a build step.

## Play

```sh
node serve.ts
```

Open <http://localhost:8080>. The first launch shows an overhead view of the whole Shrine Vale — a capture of the game's own generated map — for a few seconds; click or press any key to skip it. Any static server works, for example:

```sh
python3 -m http.server 8000 --directory game
```

Use WASD and the mouse to move and look, Space to jump, left click to mine, right click to place a lantern block, G to interact, F to call your companion, E to mount or dismount, Q to cast, Tab for mission details, H for the field guide, and Escape to pause. Space or Enter skips a cinematic.

Start at camp, speak to Iona, complete the three local assignments, then walk through the expedition gate to begin the region's main challenge. A fall into the void or an empty lantern ends the run at the checkpoint screen; retrying restores light and supplies while keeping completed assignments and collected crystals.

## Repository layout

| Path | Contents |
| --- | --- |
| `game/` | The playable static export: `index.html` and the generated engine payload in `game/vendor/` (`index.js`, `index.wasm`, `index.pck`, audio worklets, icons). |
| `*.gd`, `main.tscn`, `project.godot` | Godot 4.7.2 project source. `main.gd` orchestrates; the other scripts own world generation, player movement, campaigns, districts, economy, UI, and the twelve finales. |
| `assets/`, `locale/` | Fonts, illustration, generated texture references, and the English/Vietnamese strings. |
| `qa/` | Headless Godot check scenes for the finales and campaigns. |
| `screenshots/` | Four captures of the web build. The moonbridge cast is the cover. |

The files in `game/vendor/` are the Godot web engine and compiled pack, not hand-written source. `game/.gdignore` keeps Godot from importing the export directory.

## Rebuilding the web export

The committed build was produced with Godot 4.7.2 and the matching Web export templates. The Web preset in `export_presets.cfg` writes to `build/web`:

```sh
mkdir -p build/web
touch build/.gdignore
godot --headless --path . --editor --import
godot --headless --path . --export-release Web build/web/index.html
node tools/pack-web.mjs
```

The export directory is not committed. `tools/pack-web.mjs` copies the payload into `game/vendor/`, rewrites the shell's paths and `GODOT_CONFIG`, and leaves the page at `game/index.html`. The preset excludes `qa/`, `screenshots/`, `game/`, `out/` and `build/` from the pack; keep those exclusions when adding new non-game directories. `screenshots/.gdignore` and `game/.gdignore` stop Godot importing the hand-in images and the committed build.

## Screenshots

1. [Awakening a moonbridge](screenshots/1-moonbridge.jpg) in Shrine Vale. The lantern spell opens a crossing over the ravine.
2. [The moonstag](screenshots/2-moonstag.jpg) on a moonlit trail in Stagfall Gorge.
3. [Iona at camp](screenshots/3-camp.jpg), where the Shrine Vale expedition begins.
4. [Shrine Vale from above](screenshots/4-loading.jpg) on the first-launch screen.

## License and credits

The repository is MIT licensed; see `LICENSE`. Barlow and Cormorant Garamond ship under the SIL Open Font License in `assets/`. The baseline game was imported from the local Vespervale reference project at the owner's request; the static packaging, README and captures in this repository are new.
