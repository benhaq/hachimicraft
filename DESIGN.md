# Vespervale — design

A first-person fantasy voxel game for desktop browsers. The world is made of blocks the player mines and places, and every region asks for a different way of crossing it. Controls and the player-facing description live in [README.md](README.md); this file is the design behind them.

On first launch, an overhead view of the whole of Shrine Vale holds for a few seconds with a lantern-lit loading bar, then gives way to the title screen; any click or key skips it. The picture is a capture of this game's own generated world, not painted art: `qa/overview_capture.tscn` builds the real map from `world.gd` at seed 42 and renders it from above into `assets/loading-world.png`, so the loading screen shows the same landmass, paths, islands and camp the player is about to walk. It is presentation only — no gameplay state changes before the title.

## The one rule

**Lantern light is stamina.** The reserve starts at 100 and pays for movement, for placing blocks, and for casting a moonbridge. Mining pays it back. Every region then bends that single rule in its own direction, which is what makes twelve regions feel like twelve games without a second mechanic.

| Constant (`main.gd`) | Value | Effect |
| --- | --- | --- |
| starting reserve | 100 | refilled on retry |
| `WALK_COST` | 0.76 | per unit travelled inside a mission |
| `PLACE_COST` | 8.0 | per lantern block |
| `STARTING_BLOCKS` | 8 | placement budget at the start |
| `CRYSTAL_LIGHT` | 38.0 | restored per mooncrystal |
| `SHRINE_CHARGE_TIME` | 1.2 s | standing in a shrine to awaken its crystal |
| `CRYSTAL_GOAL` | 3 | crystals before the finale |
| `VOID_DEPTH` | −20 | a fall below this ends the expedition |

Two places are deliberately free: the lobby, camp and districts cost no light for movement, and a bridge cast or lantern placed there costs nothing but the block. Light is spent only where the region's challenge is live, so the player can always return to camp and regroup.

## A run

Camp → Iona's contract → three assignments → the mission gate → regional finale → result card.

1. **Contract.** Iona asks for a sunroot. Delivering it (from the basket or the farm) opens three assignments on the minimap.
2. **Assignments.** Three objectives drawn from `collect`, `walk`, `relay`, `pulse`, `jump`, `hold`, `lantern`, `bridge`. Each pays exactly 3 gold, refills light and survives a retry; an interrupted one restarts from its first point.
3. **Gate.** Finishing all three opens the mission gate. Walking through it — with movement input, not a teleport — starts the region's finale and turns on light burn.
4. **Finale.** The region's own win condition. Shrine Vale is the template: awaken three shrines, mine their crystals, then answer the Hollow Warden's warning rings with aimed casts.
5. **Result.** A region-specific ending card, a route trace, and an expedition code another player can replay.

## Failure and retry

A fall past `VOID_DEPTH`, or a reserve that reaches zero inside a mission, ends the expedition at the checkpoint screen. A retry restores light and supplies, regenerates the terrain from the same seed, and resets the current finale. Collected crystals, completed assignments and earned gold carry over — the retry gives back position and tempo, never progress already earned.

Ordered shrines (`atlas.gd` `ordered`) reject an out-of-order crystal, so the pilgrimage has a direction the player can see.

## Regions

Each row is a layout, a win condition, and the one twist it adds to the Minecraft base.

| Region | Win condition | Twist (`atlas.gd`, `region_rules.gd`) |
| --- | --- | --- |
| Shrine Vale | Three shrines, three crystals, the Warden | **Shrine tithe** — awakening a shrine restores 20 light |
| Stagfall Gorge | Launch the wind lift, fly the aerial gates | **Updraft** — travel while airborne is free |
| Ember Stair | Hold the forge at working heat until the beacon is ready | **Forge hunger** — 4 mined blocks rekindle 12 light |
| Glasswater Basin | Turn mirrors to carry one beam to the receiver | **Mirror pool** — standing near a lantern recharges to 65 |
| Lantern Orchard | Plant cultivars, tend beds, complete the graft | **Living wood** — wood and leaf blocks return 6 light each |
| Reedwind Causeway | Deliver a dispatch before the timer expires | **Tailwind** — a cast grants 6 s of 1.35× speed |
| Tidemark Reach | Read the tide, cross on the ebb | **Ebb crossing** — floodways are safe only at the ebb |
| Frostglass Shelf | Cross the whiteout between shelters | **Shelter light** — travel near a lantern costs zero |
| Bellmaker's Hollow | Repeat the bells' audiovisual phrase | **Bell ward** — placing a lantern wards siphons for 12 s |
| Cobalt Kilns | Fill the flue blueprint, then fire | **Free fire** — every 3rd mined block fires a free placement |
| Cloudcaravan Steps | Escort the wagon to market | **Light load** — placement costs half |
| Starfall Crown | Hold the scope on the named stars | **Still scope** — aiming replaces walking |

## Districts and economy

Two gates in every camp — the farm at `(172, 4, 0)` and the forge at `(-172, 4, 0)` — travel to separate districts, each with a local floor-plan chart and a return gate to the same field position. A district visit pauses an active mission.

| Station | Rule |
| --- | --- |
| Farm beds | 16 s to a sunroot worth 4 gold |
| Orchard | 34 s to a moonapple worth 7 gold, plus 2 gold of hardwood |
| Stable | Feed to raise a bond level; each of three cuts riding light use by 8% |
| Market | Sells the basket |
| Blacksmith | Repair to full for 4 gold; upgrade to level 2 for 16, level 3 for 20 |
| Perk station | Trailcraft 12 gold (−15% walking cost), Harvest Lore 14 (+1 food per harvest) |

A weapon has 18 durability. A landed Warden hit spends one and deals damage equal to the weapon level; a worn weapon deals 1 until repaired. Crops grow on wall-clock time, including while the game is closed.

## What persists

Homestead, bonds, wallet, weapon level, perks and the challenge journal carry across expeditions and across sessions, saved to `user://` — which in a browser means the current site and profile. Terrain, roosts and the run itself do not.

## Invariants

- Light never changes in the lobby or a district, at any reserve level.
- Pause freezes an active mission; the reserve is identical after any pause.
- Distances, placements and casts are charged once per success, never on a rejected attempt.
- A retry restores the checkpoint, and only the checkpoint.
- The seed, not the session, decides the terrain.
