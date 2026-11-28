# Vespervale QA

The finale regression scene launches all 12 maps through the atlas, opens Iona’s contract, finishes the three assignments and crosses the mission gate. It exercises the regional objectives and verifies each victory cinematic and result screen. The campaign regression scene covers Shrine Vale in more depth, including districts, pause, failure, retry, equipment and saved progress.

## Run the campaign checks

Use Godot 4.7.2 from the project root.

```sh
godot --headless --editor --import
godot --headless --fixed-fps 60 res://qa/finale_check.tscn
godot --headless --fixed-fps 60 res://qa/finale_check.tscn -- --vi
godot --headless --fixed-fps 60 res://qa/campaign_check.tscn
godot --headless --path . qa/twist_impact.tscn
```

Pass map IDs after `--` to select individual finales, for example `-- --vi gorge star`. The runners use separate journal and economy files and restore the original language after a native run. A failed gameplay assertion sets a nonzero exit code. Also inspect the Godot log for script errors. The production Web preset excludes the QA scenes.

## The loading panorama

`overview_capture.tscn` is the tool behind `assets/loading-world.png`. It instantiates `main.tscn`, generates the real seed-42 Shrine Vale through `world.gd`, `districts.gd` and `campaign.gd`, hangs a perspective camera high above the map, fits the whole landmass into frame and saves the image. The loading screen therefore shows the same landmass, paths, islands and camp the player walks in the first expedition, never independent concept art. Run it from the project root with a display (it needs the real renderer, not `--headless`):

```sh
godot --path . qa/overview_capture.tscn --resolution 1920x720 -- --out=/tmp/loading-world.png
```

Its flags (`--yaw`, `--pitch`, `--fov`, `--fog`, `--margin`, `--shift`, `--lift`, `--ambient`) reframe the same map. Copy the result over `assets/loading-world.png`, then run the import step above so Godot picks up the new texture.

The twist impact runner compares each regional light rule with its untwisted baseline, checks the English and Vietnamese twist and loading labels, and passes 53 checks. Tide and Star are objective twists rather than light-economy rules, so the finale runner covers their decisions.

The headless finale runner passed 711 checks in each language across all 12 seed-42 maps. An instrumented Chromium WebGL 2 build passed the same 711 checks in English. The suite covers route failures and recovery, objective markers, localized victory results, crystal indicators, and journal rewards. It walks through the gate using movement input, moves directly between distant objectives, and advances game timers in fixed steps. The production export also displayed all 12 distinct objective titles in the Atlas and launched the Vietnamese Glasswater expedition with pointer capture.

A separate Chromium probe used captured browser input to steer and restart the lift, turn a mirror, repeat a bell phrase, place a voxel with its targeting ray, and lock a star using relative mouse movement.

## Campaign checks recorded before regional finales

| Surface | Coverage | Result |
| --- | --- | --- |
| Godot native | All 12 seed-42 campaigns, including all 36 assignments, played through in each language | 977 checks passed per language |
| Seeded terrain | Walkable routes, crystal reachability, assignment positions and creature roosts across four seeds per map | 48 map and seed combinations passed |
| Mission boundaries | Walkable arch approaches, crystal positions, protected camp and district gates, and Warden arena approaches across three seeds per map | All 36 combinations passed |
| Gloamling attacks | A landed attack at camp, inside the crystal trial, and back at camp, each starting with 60 light | Reserves ended at 60, 55 and 60 respectively |
| District economy | Crop growth, sales, feeding, forge transactions, perks, reloads and district travel | 85 checks passed |
| Browser campaign | Instrumented Chromium WebGL 2 runs through Shrine Vale, Stagfall Gorge and Starfall Crown in Vietnamese | 250 gameplay checks passed. A page reload also restored the language, wallet, weapon level and animal bond |
| Production browser build | Vietnamese selection and reload, atlas launch, pointer capture, movement, pause and guide at desktop sizes | Completed in Chromium with no script or page errors |
| Rendered UI and sky | Twelve atlas entries, guide and HUD layout, Vietnamese accents, language switching, and daylight to night to daylight | Text fit the tested layouts. Sky brightness changed with the region, and native OpenGL shutdown was clean |

The campaign runner walks across the mission boundary with movement input. It moves directly between distant objectives and advances timers to cover all campaigns. These checks verify game rules and completion paths. Safari, Firefox, and human playtesting of pacing or translation preferences remain outside this pass.

Two isolated headless probes reported live objects on abrupt fixture shutdown. The full campaign runner and the native OpenGL shutdown check exited cleanly.
