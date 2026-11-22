# Sky-Fire — Technical Spec: Joey's ships (whole hulls from his own art)

Nov 21, 2026 · **Draft, not yet agreed.** Written at the end of the ship design conversation, from Joey's choices of that evening (HANDOFF has his words). It comes before milestone 5 and stands beside `tech-spec-m4d.md`, which it does not change. Nothing in it is built except the tool that converts his drawings.

## 1. What was decided

Joey drew six ships of his own. HullBuilder's 32 px cells could not draw them ("not even kinda close"), so **his art is brought in as it is**: `tools/import_ship.gd` cuts each ship from his sheet (`docs/reference/joey-ships-2026-11-21.png`), brings it to the game's pixel size and writes `art/ships/<id>.png` in marker tones that are coloured from the palette when loaded. His verdict on the first: "Yes its perfect." The batch, agreed 2026-11-21 ("I agree with all 6"):

1. All six are **whole hulls**: one part that is a complete ship, as the pod is. None is cut into parts. Kit parts may be added beside one.
2. The three big rockets keep his outlines only; the other three keep his inner lines.
3. A whole ship is **shrunk to its crate where it lies**, once dug out, and the crate goes up a narrow shaft.
4. Where they lie: the Interceptor inside the drones' reach, far below; the Hauler and the Prong beyond reach; the Rocket at the furthest site; the Heavy and the Needle not buried, held for milestone 6.
5. A **blueprint catalogue** in the fabricator: every whole ship, grey until found.
6. Each ship has its own flight numbers, proposed when the first is built to fly.

His guns are replaced with the game's cannon at one size, and the Heavy's engines with three of the game's bells (his ask; done in the tool).

| Ship | Id | Picture, px | Grid cells | Solid tiles | Nozzles |
| --- | --- | --- | --- | --- | --- |
| DELTA INTERCEPTOR | `interceptor` | 183 x 88 | 6 x 3 | 27 of 72 | 2 |
| HAULER | `hauler` | 162 x 222 | 6 x 7 | 79 of 168 | 2 (one under each pod) |
| PRONG | `prong` | 131 x 246 | 5 x 8 | 77 of 160 | 2 (one under each pod) |
| HEAVY | `heavy` | 198 x 408 | 7 x 13 | 181 of 364 | 3 |
| ROCKET | `rocket` | 155 x 318 | 5 x 10 | 110 of 200 | 3 |
| NEEDLE | `needle` | 176 x 378 | 6 x 12 | 135 of 288 | 2 |

**The Delta's id becomes `interceptor`** (the tool's `delta` today): `delta` is already the kit's DELTA FIN, in the ground and in saves.

**Out of scope:** cutting any of them into parts (a possible follow-up, his words); hops, the ship flown out of the digging world, two ships standing (milestone 5); rear or belly engines; fuel as a resource; other planets; any change to the fifteen HullBuilder hulls or the parts kit.

## 2. A whole ship as a spec

A whole ship is a part spec like any other (`ShipSpecs.whole_ships()`, and in `library()`), with three differences:

- **`"image"`: its picture is the file, not HullBuilder's drawing.** One new function, `ShipSpecs.picture(spec, palette, seed)` -> {image, origin}, is asked at the four places that call `HullBuilder.build` today (`ArtProvider` three times, `FlightShip` once): it colours the PNG for an image spec and calls HullBuilder for every other. The PNG is loaded as an imported texture (lossless, no filter), so it is in the iOS export.
- **Its solid tiles come from the picture, tile by tile** (a 16 px tile is solid when the picture covers at least half of it: `ShipSpecs.footprint` gets the same branch). By 32 px cells almost none of the Interceptor would be solid. Wing tips and gun barrels are drawn but not solid, as fins are today.
- **Its rows are made from those tiles, once, by the tool, and written into the spec:** a cell with any solid tile is hull (`#`), a cell of its box with none is kept clear (`_`), the cell over each nozzle is `B` (the pod's letter: a bell that is the part's own). So `ShipPlan` needs no change: the grid, the overlap rules, "nothing under an engine", cell counts and `nozzles()` work as they do for the pod. Each has `"cabin": true`, a `"bell"` feature at each nozzle (for the flame) and `"stats"`.

A whole ship may be flipped left to right, never top to bottom (it has bells). Alone on the blueprint it is a ship. It may be built with kit parts, or with another whole ship, under the rules as they are.

`tests/test_ship_plan.gd` checks that every library part's picture fits its cells and bell: an image ship is checked against its own box of cells instead.

## 3. Numbers

By the rules there are (step 9 of 4D): mass and fuel in proportion to hull cells, here **four solid tiles to a cell**; 500 thrust and an engine slot for each nozzle; an open slot for every five cells. That gives a first cut, to be proposed as a table at step 3 and judged in flight, with `"stats"` for whatever a ship should have that its shape does not give it (the Interceptor is a fifth of the Anvil's weight on two engines by these rules: it will want taming).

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

`Sites` changes, so **every save is reset. Joey is told before this step and it waits for his word.**

- **Interceptor:** a ninth picked site, inside the drones' reach, far below: about 120 tiles out and 85 down (the pod is 44 down and "was tough": this is meant as a later goal, for a better laser).
- **Hauler and Prong:** one each side, in a fixed far place (about 455 out), 40 to 80 down.
- **Rocket:** the last far place on one side (about 565 out), 60 to 100 down, lying on its side.
- The other far places are dealt from the bag as now; the loot wreck keeps its place. The whole ships are **not** in the bag: there is one of each.
- They are hidden, found, detected and dug out as any site. Beyond the drones' reach they can be found and marked and wait for milestone 5, as the far parts do today.

Until this step every one of the six can be had from the tuning panel's Give parts, so all of sections 2 to 5 is played before anything is buried.

## 7. Build steps

Each ends in something to see or a test, is committed on its own, and `tools/check.sh` passes before it is called ready.

1. **Whole ships as specs:** the tool writes rows, nozzles and box for each; `whole_ships()`, `picture()`, footprint from the picture; the `interceptor` id. Give parts hands out all six. Check: tests; a still of the six as the fabricator's list shows them. No reset.
2. **On the blueprint and the pad:** placed in FREE, built in beams, standing as tiles. Check: stills of the Interceptor and the Heavy on the blueprint and built on the pad; the smoke test builds one by script.
3. **Flight:** a flame at each nozzle; the table of numbers proposed. Check: `smoke_flight.gd -- --ship=<id>` for each; stills on the pad with flames. **Joey flies them** and judges the numbers.
4. **The catalogue.** Check: stills of the page in its three states; the smoke test lays the Anvil out with one press.
5. **Crated where it lies.** Check: tests of the crate's path; the smoke test with a whole ship put in the ground by the test itself. No reset.
6. **The reset: the four buried.** Told to Joey first. Check: `tests/test_sites.gd`; `tools/sites_map.gd`; stills of each dug round.
7. **Playtest:** Joey and the kids find, lift and build the Interceptor.

## 8. Assumed in this draft: for Joey to confirm

1. The names as in section 1's table, and `interceptor` as the Delta's id.
2. A whole ship may be combined with kit parts and with another whole ship; flipped left to right only.
3. The catalogue's three states, and that LAY OUT clears the blueprint first.
4. The costs of section 4, and the pod's lift left as it is.
5. The Interceptor as a ninth site in reach at about 85 down; the far places of section 6.
6. The order of section 7: everything playable from Give parts first, the reset last.
