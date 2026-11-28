# Vespervale

Vespervale is a first-person fantasy voxel game made in Godot. The world is built from blocks you can mine and place, and each of its twelve regions asks for a different kind of expedition: awaken shrines and face the Hollow Warden, ride wind lifts through aerial gates, hold a forge at temperature, steer a beam through mirrors, plant an orchard, escort a wagon, chart a constellation, and more. Lantern light is both your stamina and your currency: walking, placing blocks and casting moonbridges spend it, while mining pays some back.

This repository is the make.fun entry for that game. The Godot project lives at the repository root, and a committed web export lives in `game/` so the entry can be played as plain static files without a build step.

## Play

```sh
node serve.ts
```

Open <http://localhost:8080>. Any static server works, for example:

```sh
python3 -m http.server 8000 --directory game
```

Use WASD and the mouse to move and look, Space to jump, left click to mine, right click to place a lantern block, G to interact, F to call your companion, E to mount or dismount, Q to cast, Tab for mission details, H for the field guide, and Escape to pause. Space or Enter skips a cinematic.

Start at camp, speak to Iona, complete the three local assignments, then walk through the expedition gate to begin the region's main challenge. A fall into the void or an empty lantern ends the run at the checkpoint screen; retrying restores light and supplies while keeping completed assignments and collected crystals.

## Repository layout

| Path | Contents |
| --- | --- |
| `game/` | The playable static export: `index.html` and the generated engine payload in `game/vendor/` (`index.js`, `index.wasm`, `index.pck`, audio worklets, icons). |
| `*.gd`, `main.tscn`, `project.godot` | Godot 4.4 project source. `main.gd` orchestrates; the other scripts own world generation, player movement, campaigns, districts, economy, UI, and the twelve finales. |
| `assets/`, `locale/` | Fonts, illustration, generated texture references, and the English/Vietnamese strings. |
| `qa/` | Headless Godot check scenes for the finales and campaigns. |
| `screenshots/` | Four 1152×648 captures of this build; the first by filename is the cover. |

The files in `game/vendor/` are the Godot web engine and compiled pack, not hand-written source. `game/.gdignore` keeps Godot from importing the export directory.

## Rebuilding the web export

The committed build was produced from this project with the Web preset in `export_presets.cfg`, which writes to `build/web`. With Godot 4.4 or newer and the matching web export templates installed:

```sh
mkdir -p build/web
touch build/.gdignore
godot --headless --editor --import
godot --headless --export-release Web build/web/index.html
```

The export directory is not committed. To refresh `game/`, copy the new `index.html` to `game/index.html`, copy the remaining `index.*` payload files into `game/vendor/`, and point the shell at those paths: the script, icon and splash references in `index.html`, plus `executable`, `mainPack` and the `fileSizes` keys in `GODOT_CONFIG` all use the `vendor/` prefix. Keep `game/.gdignore` in place.

## Screenshots

1. `1-play.jpg` — camp, Iona, HUD and minimap
2. `2-title.jpg` — title screen
3. `3-atlas.jpg` — the twelve-region expedition atlas
4. `4-cinematic.jpg` — Shrine Vale arrival cinematic

## License and credits

The repository is MIT licensed; see `LICENSE`. Barlow and Cormorant Garamond ship under the SIL Open Font License in `assets/`. The baseline game was imported from the local Vespervale reference project at the owner's request; the static packaging, README and captures in this repository are new.
