# Sky-Fire — Technical Spec: Joey's ships (whole hulls from his own art)

Nov 21, 2026 · **Agreed by Joey 2026-11-21** ("yes lets do it": the six assumptions of section 8 as written). Written at the end of the ship design conversation, from his choices of that evening (HANDOFF has his words). It comes before milestone 5 and stands beside `tech-spec-m4d.md`, which it does not change. **Steps 6 and 7 (the burying and its playtest) are moved into milestone 5 on Joey's word, 2026-11-22: see section 6.** **Steps 1 to 5 of section 7 are built; Joey has flown the six ("they work great").**

## 1. What was decided

Joey drew six ships of his own. HullBuilder's 32 px cells could not draw them ("not even kinda close"), so **his art is brought in as it is**: `tools/import_ship.gd` cuts each ship from his sheet (`docs/reference/joey-ships-2026-11-21.png`), brings it to the game's pixel size and writes `art/ships/<id>.png` in marker tones that are coloured from the palette when loaded. His verdict on the first: "Yes its perfect." The batch, agreed 2026-11-21 ("I agree with all 6"):

1. All six are **whole hulls**: one part that is a complete ship, as the pod is. None is cut into parts. Kit parts may be added beside one.
2. The three big rockets keep his outlines only; the other three keep his inner lines.
3. A whole ship is **shrunk to its crate where it lies**, once dug out, and the crate goes up a narrow shaft.
4. Where they lie: the Interceptor inside the drones' reach, far below; the Hauler and the Prong beyond reach; the Rocket at the furthest site; the Heavy and the Needle not buried, held for milestone 6.
5. A **blueprint catalogue** in the fabricator: every whole ship, grey until found.
6. Each ship has its own flight numbers, proposed when the first is built to fly.

His guns are replaced with the game's cannon at one size, and the Heavy's engines with three of the game's bells (his ask; done in the tool).

| Ship | Id | Picture, px | Grid cells | Solid tiles | Engines |
| --- | --- | --- | --- | --- | --- |
| DELTA INTERCEPTOR | `interceptor` | 192 x 88 | 6 x 2 | 16 of 48 | 2 small bells |
| HAULER | `hauler` | 160 x 248 | 5 x 7 | 70 of 140 | a bell under each pod |
| PRONG | `prong` | 160 x 248 | 5 x 7 | 74 of 140 | a bell under each pod |
| HEAVY | `heavy` | 224 x 408 | 7 x 12 | 168 of 336 | 3 bells |
| ROCKET | `rocket` | 160 x 312 | 5 x 9 | 104 of 180 | 3 bells |
| NEEDLE | `needle` | 192 x 376 | 6 x 11 | 125 of 264 | 2 bells |

(As the game has them since 2026-11-22: **each is HullBuilder's drawing of an outline traced off his drawing (`art/ship_traces.gd`), not his picture brought in**: section 9. A ship's cells stop 24 px above the foot of its picture: its lowest 24 px hang below its cells, as a hull's bells do, so that it stands on its engines on the pad and in flight exactly as the Anvil stands on its bells.)

**The Delta's id becomes `interceptor`** (the tool's `delta` today): `delta` is already the kit's DELTA FIN, in the ground and in saves.

**Out of scope:** cutting any of them into parts (a possible follow-up, his words); hops, the ship flown out of the digging world, two ships standing (milestone 5); rear or belly engines; fuel as a resource; other planets; any change to the fifteen HullBuilder hulls or the parts kit.

## 2. A whole ship as a spec

A whole ship is a part spec like any other (`ShipSpecs.whole_ships()`, and in `library()`), with three differences:

- **`"image"`: its picture is the file, not HullBuilder's drawing.** One new function, `ShipSpecs.picture(spec, palette, seed)` -> {image, origin}, is asked at the four places that call `HullBuilder.build` today (`ArtProvider` three times, `FlightShip` once): it colours the PNG for an image spec and calls HullBuilder for every other. The PNG is loaded as an imported texture (lossless, no filter), so it is in the iOS export.
- **Its solid tiles come from the picture, tile by tile** (a 16 px tile is solid when the picture covers at least half of it: `ShipSpecs.footprint` gets the same branch). By 32 px cells almost none of the Interceptor would be solid. Wing tips and gun barrels are drawn but not solid, as fins are today.
- **Its rows are made from those tiles, once, by the tool, and written into the spec** (`art/whole_ships.gd`, generated): a cell with any solid tile is hull (`#`), a cell with none is empty (`.`: as built; another part may lie there, under a wing say), the lowest hull cell over each nozzle is `B` (the pod's letter: a bell that is the part's own). So `ShipPlan` needs no change: the grid, the overlap rules, "nothing under an engine", cell counts and `nozzles()` work as they do for the pod. Each has `"cabin": true`, a `"bell"` feature at each nozzle (for the flame) and `"stats"`.

A whole ship may be flipped left to right, never top to bottom (it has bells). Alone on the blueprint it is a ship. It may be built with kit parts, or with another whole ship, under the rules as they are.

`tests/test_ship_plan.gd` checks that every library part's picture fits its cells and bell: an image ship is checked against its own box of cells instead.

## 3. Numbers

By the rules there are (step 9 of 4D): mass and fuel in proportion to hull cells, here **four solid tiles to a cell**; 500 thrust and an engine slot for each nozzle; an open slot for every five cells. Three ships are given numbers of their own where those rules fail (the tool's `"stats"`): by the rules the Interceptor was a fifth of the Anvil's weight on 1,000 thrust (1,553 px up in six seconds against the pod's 248), and the Heavy and the Needle could not leave the ground (lift 0.94 and 0.86).

**First cut, 2026-11-22:** flown by Joey ("I flew them and they work great"). Then, after building the Delta: "it does not have a lot of spaces for upgrades and runs out of fuel fast"; "With 3 green fuel efficiency upgrades I got half way around the planet on a full tank. That seem a lot less than I thought, so we should make sure that beyond the engines each ship at least 5 upgrade slots and increase the fuel capacity of the Delta, and the other ships to make them all make sense with the delta upgrade."

**Second cut, the same morning: not yet flown.** Every tank is bigger, and since fuel weighs, every thrust is raised by as much as keeps the lift-off he flew (lift: thrust over weight with a full tank; under 1 cannot take off; the bare Anvil is 1.47. Burn: seconds at full throttle; the bare Anvil has 120):

| Ship | Thrust | Mass | Fuel | Lift | Burn (was) | Engine slots | Open slots | Up in 6 s (was) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| DELTA INTERCEPTOR | 1,500 | 5.0 | 16 | 2.38 | 80 s (30) | 2 | 5 | 413 px (422) |
| HAULER | 1,400 | 5.9 | 22 | 1.67 | 110 s (71) | 2 | 5 | 225 px (224) |
| PRONG | 1,250 | 6.7 | 22 | 1.45 | 110 s (80) | 2 | 5 | 159 px (164) |
| ROCKET | 1,900 | 9.2 | 30 | 1.62 | 150 s (110) | 3 | 6 | 206 px (202) |
| NEEDLE | 2,150 | 11.4 | 36 | 1.51 | 180 s (137) | 2 | 7 | 175 px (172) |
| HEAVY | 2,700 | 15.6 | 44 | 1.51 | 220 s (187) | 3 | 9 | 173 px (173) |

- **The order makes sense of the sizes:** the Delta has the smallest tank and the Heavy the biggest, each step up a real one; the Heavy alone is over the 200 s of "space and back".
- **By his measure** (three green tanks are 1.94 times the burn; 58 s took the Delta half way round), the bare Delta now goes about two thirds of the way round and with three green tanks about one and a third times round. An estimate from his one flight, not flown.
- **The Delta weighs 5.0, not 2.5:** with a tank of 16 on a hull of 2.5 it would be six times as lively empty as full. At 5.0 it is about as it was full (2.38) and empty (10 against 8). **Its turning comes down with it, from 12 to 8.5 rad/s^2** (turning is from mass for every ship; the Anvil's is 6, the pod's 10): his to judge.
- **No ship has fewer than five open slots, besides its engines'** (`ShipPlan.MIN_OPEN_SLOTS`). A rule for every ship: the Delta, the Hauler and the Prong have 5 (they had 1, 4 and 4); **the pod has 5 (it had 2)**, and so has any small ship of kit parts; the Rocket, the Needle, the Heavy and the Anvil (6) are as they were.
- **The pod as well (Joey, 09:21: "Yes, the POD should also be enhanced"):** its tank is 12 (60 s, was 6.9 and 34 s) and its thrust 765 (was 500), which is the same lift-off (1.72). Its weight and turning are as they were; it is livelier than before when nearly empty.
- **Refuelling is not designed** (Joey: "We will eventually need to figure out a fun way for refueling"): milestone 5.

## 4. Lifting a whole ship

Today a part rises up a shaft as wide as its narrow side and is shrunk at open sky. The Heavy would need a shaft 14 tiles wide; the Rocket 10. So, for a spec marked `"whole": true`:

- Dug out (the rule there is: `uncover_fraction` of the tiles touching its hull are open), the button reads **REPAIR AND LIFT**, as at the pod, at a cost by size in the tuning panel (proposed: Interceptor 40 ore 10 ice, as the pod; Hauler and Prong 80 and 20; Rocket 120 and 30).
- The drones **shrink it where it lies** (the same second of shrinking), its tiles go, and the **crate** rises from where its middle was: `LiftPath` with the crate's size, 2 tiles wide, the ground in its way lit as now. A generator is left, as now.
- **The pod is left as it is** (it is in saves and its shaft is 4 wide), unless Joey wants it the same.

No change to the world: no reset.

## 5. The catalogue

A **SHIPS** page in the fabricator's screen (a button beside the mode button). One row a ship: the Anvil, the pod, the six. Each is in one of three states:

- **Not found:** its silhouette in grey, its name, nothing else.
- **Found** (revealed in the ground, by the rule that shows a site on the map): its picture, and FOUND: ON THE MAP. For the Anvil: how many of its sections are in the fabricator.
- **Here** (every part of it is in the fabricator): **LAY OUT**: one press clears the blueprint (as CLEAR ALL) and puts the ship on it, ready for REPAIR and BUILD. This is his "store of completed blueprints".

The Heavy and the Needle are in the list and stay grey on this planet. What has been found is already in the save (the sites' states); nothing new is saved.

## 6. Burying them: the reset

**Not now: with the biomes, in milestone 5 (Joey, 2026-11-22, 09:44 and 09:50).** His words: "Im wondering if we should wait to bury the extra ships until we have the biomes done. The ships currently on the planet are a pretty good starting distribution for the main zone and two adjacent. But to make the work more explorable, should we define zones then burry more ships?" The assistant's view, which he agreed ("I agree"): three of the four would lie beyond the drones' reach and could not be fetched until milestone 5; the biomes move every site and reset the saves again; and with zones defined each can hold its own ship as the reward for reaching it. **So nothing below is built. Milestone 5's spec decides which ship lies in which zone** (and whether the Heavy and the Needle still wait for other planets); what follows is the plan as it stood, for that spec to start from. Until then the six are had from Give parts, and neither the lift of step 5 nor the catalogue's FOUND can be played with one of them.

`Sites` changes, so **every save is reset. Joey is told before this step and it waits for his word.**

- **Interceptor:** a ninth picked site, inside the drones' reach, far below: about 120 tiles out and 85 down (the pod is 44 down and "was tough": this is meant as a later goal, for a better laser).
- **Hauler and Prong:** one each side, in a fixed far place (about 455 out), 40 to 80 down.
- **Rocket:** the last far place on one side (about 565 out), 60 to 100 down, lying on its side.
- The other far places are dealt from the bag as now; the loot wreck keeps its place. The whole ships are **not** in the bag: there is one of each.
- They are hidden, found, detected and dug out as any site. Beyond the drones' reach they can be found and marked and wait for milestone 5, as the far parts do today.

Until this step every one of the six can be had from the tuning panel's Give parts, so all of sections 2 to 5 is played before anything is buried.

## 7. Build steps

Each ends in something to see or a test, is committed on its own, and `tools/check.sh` passes before it is called ready.

1. **Whole ships as specs:** the tool writes rows, nozzles and box for each; `whole_ships()`, `picture()`, footprint from the picture; the `interceptor` id. Give parts hands out all six. Check: tests; a still of the six as the fabricator's list shows them. No reset. **Built 2026-11-21** (`tests/test_ship_plan.gd` `test_whole_ships`; `debug_out/ships_1_list.png`; the world's fingerprint is as it was). In the list a whole ship is shown as its own shape in flat colour, not as a diagram of its cells.
2. **On the blueprint and the pad:** placed in FREE, built in beams, standing as tiles. Check: stills of the Interceptor and the Heavy on the blueprint and built on the pad; the smoke test builds one by script. **Built 2026-11-22.** As built: a plan with a whole ship in it carries its own solid tiles (`ShipPlan.spec()`'s `"tiles"`: the whole ship's from its picture, any kit part's from its cells), which the pad and the ship's tiles are made from; on the blueprint a whole ship is drawn from a small picture made for that size, in which a pixel is line if any pixel it stands for is, so his thin lines survive; **the ground wherever a whole ship's picture reaches past its solid tiles (wing tips, guns, the engines under it) is in the way of the build too and is lit to be dug**, or the ground would hide those parts. `tools/smoke_whole.gd` (in `check.sh`) builds the Interceptor and then the Heavy by taps and checks each tile. Stills: `debug_out/ships_2_*.png`.
3. **Flight:** a flame at each nozzle; the table of numbers proposed. Check: `smoke_flight.gd -- --ship=<id>` for each; stills on the pad with flames. **Joey flies them** and judges the numbers. **Built 2026-11-22 and flown by Joey the same morning: "I flew them and they work great."** The numbers are in section 3. The launch toy's camera keeps a tall ship's foot on the screen on the pad (`FlightCamera.foot`).
4. **The catalogue.** Check: stills of the page in its three states; the smoke test lays the Anvil out with one press. **Built 2026-11-22.** As built: SHIPS beside BACK (it reads PARTS while the page is up); the page takes the place of the parts on the right, eight tiles, each ship as its own shape in flat colour (grey: not found); a tap chooses a ship and a line says where the player is with it; LAY OUT, bottom right, for one that is all here. `core/ship/ship_catalogue.gd` (pure, tested). A ship with some of its parts here counts as found and shows "2 OF 4".
5. **Crated where it lies.** Check: tests of the crate's path; the smoke test with a whole ship put in the ground by the test itself. No reset. **Built 2026-11-22.** As built: a new phase of the drones' job, PACKING, between the part being taken out of the ground and its rising: the ship shrinks to its crate where it lies (drawn turned and mirrored as it lies), then the crate rises from the middle of where it lay up a shaft 2 tiles wide (`LiftPath.crate_rect`); the button reads REPAIR AND LIFT and the ship's name; the costs are in the tuning panel (`repair_<ship>_ore` and `_ice`, with `lift_ore` on top). **No whole ship is in the ground until step 6, so the smoke test and the stills use the pod standing in for one** (`Drones.crate_test_id`); the pod in play is lifted as it always was.
6. **The reset: the four buried.** Told to Joey first. Check: `tests/test_sites.gd`; `tools/sites_map.gd`; stills of each dug round.
7. **Playtest:** Joey and the kids find, lift and build the Interceptor.

## 8. Assumed in the draft: all agreed by Joey, 2026-11-21

1. The names as in section 1's table, and `interceptor` as the Delta's id.
2. A whole ship may be combined with kit parts and with another whole ship; flipped left to right only.
3. The catalogue's three states, and that LAY OUT clears the blueprint first.
4. The costs of section 4, and the pod's lift left as it is.
5. The Interceptor as a ninth site in reach at about 85 down; the far places of section 6.
6. The order of section 7: everything playable from Give parts first, the reset last.

## 9. Redrawn by HullBuilder from traced outlines (2026-11-22)

With the six in the game as imported pictures, Joey asked to try the option he had passed over: "I think this is a good place to try option 1 Finer HullBuilder, traced by hand. TO see if it will work and look more like the other ships and modules." On the Delta: "This came out great! I think we should do the rest, but one at a time ... I will definitely want to change to your version, and potentially make parts if the rest go this well." Each of the other five was shown as a still beside his drawing and taken into the game on his word.

- **`art/ship_traces.gd`** holds each trace: the outline of his hull with his guns off (`tools/import_ship.gd -- --bare`), followed by hand in that picture's pixels and made the same on both sides; sections that join (a nose, a waist, a body, pods), his windows, hatches as ports, panels as plates, vents as grilles, his guns as the game's cannons where he put them, his engines as the game's bells.
- **HullBuilder draws them**, with four things it does only where a spec asks, so that every hull there was is drawn exactly as before (the concept sheets are the same files byte for byte): `"seams"` (each section's own edge inside the hull), a bell's size `"s"`, a `"grille"`, a `"plate"`.
- **Nothing else changed:** `tools/import_ship.gd` (`TRACED`) writes HullBuilder's drawing where it wrote his picture, and the canvas of cells, solid tiles, rows, nozzles and numbers follow as before. Sizes moved a little (the table in section 1); slots, tanks and thrust did not.
- `tools/ship_traced.gd -- --ship=<id>` writes the comparison still; `debug_out/ship_import_fleet.png` the six as the game has them.
- **Parts cut from them are put off to milestone 5**, with the burying.
