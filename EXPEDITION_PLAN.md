# Vespervale expedition update

**First playable scene.** A rider whistles. A pale stag steps out from behind a shrine. Across a gap, the rider can see a mooncrystal and the broken outline of a bridge. They aim at the carved socket and cast. Amber light leaves the lantern, the missing stones snap into place in sequence, and the stag carries them across. A small creature following their glow skids to a halt at the far lamp. The player made each of those moments happen.

## Two reasons someone might share a run

1. **“Look what my lantern did.”** A short, silent clip should make the before, cast and crossing legible. Keep the stag's antlers, target socket, and far bank in frame. Let a nearby creature react visibly to the same cast. Landfall's Content Warning gives players footage of a situation they helped create. Our experiment is the personal encounter and its readable consequence. [Landfall's game description](https://landfall.se/content-warning)
2. **“Can you cross my valley with more light?”** A result card shows a traced route, remaining light, and a playable expedition code. A friend gets the same starting terrain and potential encounters. Spelunky's Daily Challenge demonstrates the social premise of players attempting the same adventure. Vespervale should first test sharing on demand with unlimited retries. [Spelunky Daily Challenge](https://spelunkyworld.com/dailychallenge/)

Both are product hypotheses. Use the existing browser export for the first tests.

## Playable rules

| Feature | First version | Acceptance |
| --- | --- | --- |
| Pick an expedition | Two selectable maps. Shrine Vale is the forgiving introduction with a footpath around the first gap. Stagfall Gorge has two crossings and a longer, sheltered detour. Preview the crossing pattern, encounter intensity, and terrain silhouette. Choose a fresh seed or enter a friend's code. | Map choice changes route decisions. Restart retains the map, seed and generator version. Return to Maps from a completed or failed run. |
| Hail and ride | Whistle with F on safe ground to call a moonstag. Approach and press E to ride or dismount. Start tuning at 1.6× walking speed, with the same light cost per block. Antlers and hoofbeats communicate mounted state in first person. | One stag per run. It appears on supported ground, can cross the awakened bridge, and dismount requires a clear landing. Invalid dismount keeps the rider aboard. |
| Cast Moonbridge | Aim at an eligible ruined socket and press Q. Show a preview of the span and the 8-light cost. On success, a ribbon travels from lantern to arch and lights the stones. Bridge stays solid until restart. Cast works on foot or mounted. Ordinary RMB block placement remains available. | Deduct light once per successful cast. Reject occupied spans, duplicate casts, or insufficient reserve with a readable prompt. The visible crossing and its collision agree. Require more than 8 light so the rider survives the cast. Validate both banks, every deck cell, rider and mount clearance before charging. The conjured deck gives no mining reward and resets on retry. Preserve mouse control through the effect. |
| Random creep encounters | Introduce one lantern moth called a Gloamling. It stirs at a seeded roost after the introductory crossing, flashes before a lunge and tries to steal a little light. A placed lantern lures it away. A nearby bridge cast startles it. Start with a cap of two active moths. | Player can spot it, avoid it, or divert it. Validate spawn clearance on the edited terrain and skip invalid sites. Pause/guide freezes it. Restart clears timers, actors and stolen-light state. |
| Replay and share | Result screen offers Retry, Choose Map, and Copy Expedition Code. Show crystals recovered, finishing light, and route. Include map ID, generator version and seed in each code. | Pasting the code into a second browser session recreates the starting layout and roosts. Player choices can change how encounters unfold. Invalid codes leave the picker usable. |

## Swarm implementation order

Use three medium-effort GPT-6.2-sol workers. Give one owner each for world, traversal, and presentation. The coordinator owns main.gd and main.tscn, the run-state transitions, and integration. Fix shared interfaces at the start of each milestone.

| Milestone | World worker | Traversal and encounters worker | Presentation worker | Integration gate |
| --- | --- | --- | --- | --- |
| 1. One crossing | In world.gd and map resources, define map ID, seed, bounds, crystal positions, bridge endpoints and a safe alternate path. Add world validation and bridge collision. | In player.gd and a mount scene, implement hail, mount, steering and safe dismount. | Create a readable socket, cast preview, short VFX, chime, and mounted control prompts. Use PixelLab for original stag portraits and map emblems. | In a desktop browser, hail, ride, cast, cross, mine the crystal and restart. Verify cast rejection and light accounting on foot and mounted. |
| 2. One encounter | Supply candidate roosts and safe ground queries. Validate against edited cells when activating a roost. | Own the encounter controller and Gloamling scene. Use a seeded event stream independent of terrain generation. | Add roost wake-up, lunge warning and lure feedback. Offer reduced effects without hiding the collision timing. | Test the safe detour, lure and cast reactions; gate simulation on PLAYING. Measure frame times on the same browser and hardware against the existing build at max creature count. |
| 3. Two maps and replay | Author Gorge, validate both routes across representative seeds, implement versioned expedition codes. | Exercise riding, falling, crystal collection and restart on both maps. | In ui.gd and navigation.gd, ship picker, preview, updated guide and result card. Distinguish dormant and awakened crossings on the minimap. | Open a friend's code in a clean browser, complete both maps and retry. From the title screen, choose a map, hail and ride, cast, lure a moth, collect all three crystals, then restart. Confirm HUD, pause, keyboard navigation, pointer capture and win/loss still work. |

**Implementation.** `expedition_maps.gd` defines each map's spawn, islands, routes, crystals, roosts, and chart bounds. `world.gd` generates the seeded terrain and manages bridges and encounters. `main.gd` owns the seed, light reserve, run state, and restart. Both walking and riding consume light based on the distance reported by `player.gd`. The minimap caches the terrain chart and updates its crossing markers when a bridge awakens.

**Prototype placement and collision.** Try the crossing by the amber crystal, with bank centers at (11, 3, −17) and (11, 3, −22). A four-seed probe found clear banks there. Author the ravine before generating chunks and reserve the bank approaches so new seeds stay playable. Reuse the player's existing physics body while riding; attach the stag visual and change speed and eye height. Give the solid bridge its own collision layer visible to the rider, keep the terrain mining ray separate, and reject block placement inside a span.

## Playtest decisions

Show five new players the single crossing before producing the second map. First observe whether they summon the stag, identify the cast target and cross without coaching. Show a silent eight-second clip to someone who has never played and ask what the rider changed. Record the answer in their own words.

Next watch whether anyone deliberately uses the lantern to distract the moth or chooses the long road to conserve light. If people only flee in confusion, change its warning and lure behavior before adding more species. At the result screen, see whether anyone retries a route or voluntarily gives a friend the code. A clicked Copy button is weaker evidence than a second person actually playing that expedition.
