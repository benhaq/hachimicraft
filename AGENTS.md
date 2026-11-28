# AGENTS.md — Vespervale

A first-person voxel game in Godot, one script per system at the repository root, `main.gd` orchestrating. Design reference (the reserve economy, run structure, region table): [DESIGN.md](DESIGN.md). Player-facing controls and the region list: [README.md](README.md).

## Run it

Godot 4.7.2 with the Web export templates is installed at `/Applications/Godot.app` on this machine. Play the committed export without it, or re-export after changing gameplay:

```sh
python3 -m http.server 8000 --directory game        # http://localhost:8000
node serve.ts                                       # or the project's static server
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release Web build/web/index.html
node tools/pack-web.mjs                             # build/web -> game/
```

## The QA gate

Two headless scenes are the completion criterion for any gameplay change. Run all four invocations and read the exit code of each:

```sh
godot --headless --fixed-fps 60 res://qa/finale_check.tscn
godot --headless --fixed-fps 60 res://qa/finale_check.tscn -- --vi
godot --headless --fixed-fps 60 res://qa/campaign_check.tscn
godot --headless --fixed-fps 60 res://qa/campaign_check.tscn -- --vi
```

Done means every run prints `PASSED` with no `FAIL` line and no script error in the log — not that the scene started. Pass map IDs after `--` (for example `-- --vi gorge star`) to narrow a failure to one finale.

## Where code lives

| File | Owns |
| --- | --- |
| `main.gd` | State machine (`State`), action routing (`Action`), light reserve, restart, mining and placement |
| `world.gd` | Seeded chunk terrain, block colours, bridges, crystals, Gloamling roosts |
| `player.gd` | Movement, camera, ray targeting, mount handling |
| `campaign.gd` | Iona's contract, phases, mission gate, boss arena |
| `districts.gd` | Camp, farm and forge geometry and interaction stations |
| `economy.gd` | Gold, crops, bonds, weapon level and durability, saved to `user://` |
| `region_rules.gd` | The per-region rule bend, as small pure functions |
| `expedition_maps.gd` | The 12 layouts: spawn, islands, routes, crystals, roosts |
| `atlas.gd` | Region titles, endings, ordering flags |
| `map_trials.gd` | The three assignments per region |
| `ui.gd`, `navigation.gd` | Screens, HUD, minimap chart |
| `locale/*_vi.gd` | Vietnamese strings, one file per surface |

## Conventions

- Tabs, matching the existing scripts. Type annotations on exported and cross-script members.
- One script, one system. New behaviour goes in the script that already owns that system; cross-script state moves through typed method calls, not through new autoloads (`GameLocale` is the only autoload).
- Every user-visible string goes through `GameLocale.text()`, with its Vietnamese in the matching `locale/*_vi.gd`. A literal in a `.gd` file ships English-only and fails the Vietnamese QA pass.
- New regions touch four places in one change: `atlas.gd` (title, ending), `expedition_maps.gd` (layout), `region_rules.gd` (`NOTES` plus its effect), and a finale case in `qa/finale_check.gd`.
- Godot writes a `.uid` beside each `.gd`; commit it with the script.

## Gotchas

- `project.godot` records `PackedStringArray("4.4", "GL Compatibility")` while the README names Godot 4.7.2. Confirm which editor opened the project last before exporting, and keep the GL Compatibility renderer — the web build depends on it.
- `build/` and `.godot/` are gitignored. The Web preset writes to `build/web`; the committed, playable copy lives in `game/` (page at `game/index.html`, engine payload in `game/vendor/`). Run `node tools/pack-web.mjs` after exporting.
- The empty `build/.gdignore` and `game/.gdignore` stop Godot importing the built output.
- The production Web preset excludes `qa/`; adding a QA dependency to a runtime script still ships it.
- The web export is single-threaded and expects a static server; publish the whole of `game/`, never a partial copy.
