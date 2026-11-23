# Sky-Fire — Technical Spec: Milestone 5 (one whole planet)

Nov 22, 2026 · **Agreed by Joey 2026-11-22, 12:05** ("1 every hop is fine. 2 yes. 3 yes": the autopilot on every hop, the rest of section 13, and the spec as a whole). Nothing is built. Written from his answers of 2026-11-22 (11:26, 11:45 and 12:02; HANDOFF has his words). What he has agreed is marked **agreed**; what the draft assumes beyond that is listed in section 13 for him to confirm. Read HANDOFF first for what exists.

## 1. Scope and exit

Milestone 5 joins the digging game to flight on one planet big enough to need a ship.

**Agreed (Joey, 2026-11-22):**

1. The digging world is as big as the launch toy's: 3,648 tiles round (114 chunks; today 1,216). Every save is reset, once.
2. Six zones of 608 tiles (19 chunks), four looks.
3. Borders are soft: on foot he can cross, find and dig; nothing is lifted until the ship is there.
4. The drones' reach is the zone their dock stands in.
5. Moving: two scenes as now; one landing ground a zone; the drones carry the fabricator to wherever the flown ship lands; every ship stays parked where it was left with its modules and fuel.
6. All six of his ships lie on this planet, small to big outward.
7. Ships in pieces: "pieces is probably better for game play". The Rocket is cut first, as a trial.
8. Refuelling: ice on the ground and fuel clouds in the air. Fuel from asteroids "and other items in space" is for later (milestone 6).
9. A destination is chosen on the map and the dotted line shows the way, **with an autopilot that flies it** (12:02: "I meant a autopilot with the dotted line. As an early way to show people how to hop").
10. Three save slots, a random planet for each new game.
11. Teleport pads and a hop tutorial are in. Journal hints and the crash-landing opening are left to milestone 9.

**Exit:** the bible's gate: an hour of play from bare suit to first orbit, then outside testers. Before that: `tools/check.sh` passes on the Mac; the same seed gives the same world on the Mac and the iPhone; a hop to the next zone, a part fetched there, a second ship built there and flown back, all played by Joey.

**Out of scope:** other planets, asteroids, fuel found in space (6); flying inside the digging world; landing anywhere but a landing ground; damage from a hard landing; walkable interiors; the full floating-islands world; journal hints and the opening (9).

## 2. The planet and its zones

`PlanetDef` gets `zone_count` (0 today: no zones, everything as it is) and `looks` (one `LookDef` a zone). The new planet has `ring_chunks = 114`, `zone_count = 6`.

`core/world/zones.gd` (`Zones`, pure): `of(planet, column)`, `middle(planet, zone)`, `span(planet, zone)`, `look(planet, zone)`, `border_share(planet, column)` (0 inside a zone, rising to 1 on a border, for blending). **Zones lie on chunk lines:** zone 0 is the 19 chunks centred on chunk 0, where the base stands (about 300 tiles either side of it), and the rest follow eastward.

| Zone | Where | Look (working name) | His ship there |
| --- | --- | --- | --- |
| 0 | Home | MOUNTAINS (today's) | DELTA INTERCEPTOR, whole, deep |
| 1 | East | MESAS | HAULER, whole |
| 2 | Two east | ICE SPIRES | ROCKET, in pieces |
| 3 | The far side | MUSHROOM FOREST | HEAVY, in pieces |
| 4 | Two west | MESAS | NEEDLE, in pieces |
| 5 | West | ICE SPIRES | PRONG, whole |

No look is beside itself, and east and west meet them in a different order.

**Distances, for judging the numbers (estimates from the toy's measured speeds; none flown):** a zone is 1 min 50 s at a flat-out run on level ground; the far side is about 5.5 minutes on foot and about 2 by ship. By Joey's one measure the bare Interceptor's tank covers about four zones.

## 3. Telling a zone apart

A `LookDef` (resource, `data/looks/*.tres`) holds everything that differs: the skyline's shape, the generation dials that today sit in `PlanetDef` (surface height, cave shape, caverns, boulders, ice and ore), the landform set, the ground pattern, and the leans of section 8. The home look is today's dials, unchanged.

**On the surface**

- **Skyline:** each look has its own two ridgelines (`BackgroundBuilder`: peaks today; flat-topped mesas; thin spires; caps on stems). Each is its own parallax layer, faded in and out by the camera's place over the last 64 tiles before a border. The textures stay 1,216 px wide, which still divides the bigger ring at every scroll scale.
- **Landforms (Joey's idea, 2026-11-21):** shapes drawn like the skyline, standing on the ground, of a new tile LANDFORM that no laser cuts. Rules, each with a test: a landform is at most 32 tiles wide with at least 12 tiles of ordinary ground between two; its root goes at most 6 tiles into the ground, so it can always be tunnelled under; **nothing is buried in a landform's columns** (sites, placed finds, the Anvil's sections), so every drone shaft is clear to the sky; none stands on a landing ground.
- **Border:** a taller ridge of the same tile, about 40 tiles wide, on each border.

**Underground**

- **Pattern:** each look draws dirt and rock with its own pattern in the same two colours (`TileAtlasBuilder`, one atlas a look; a chunk uses its zone's, and zones lie on chunk lines).
- **Cave shape:** the look's dials, blended over 48 tiles either side of a border so no wall of noise shows.
- **Seam:** under each border ridge a band of marked rock, diggable, all the way down. It hides the change of pattern.
- **Banner:** the zone's name across the screen on crossing, and on the map.

**Strong colours stay reserved for rarity:** looks differ by shape and pattern only.

## 4. Landing grounds, the base that moves, ships that stay

**A landing ground** lies at the middle of every zone: flat, generated with the world, floored with a new tile PAD that cannot be dug. On it, side by side: the **build pad** (where the fabricator's ship is built), the fabricator's place, **two berths** for ships that arrive, and a **teleport pad**. About 96 tiles wide (the grid's cap is 28 tiles a ship). At home the ground is laid round the base where it stands today.

**Ships.** `Game.ship` becomes `Game.ships`: each has its plan, its fitted modules, its fuel, its zone and where it stands (the build pad or a berth). Every one stands in the world as tiles, as the one ship does today, and has its own Constructor. Building a second ship no longer needs the first taken apart: a ship built on the pad stays there until it is flown; the pad must be empty to build the next. A ground holds three ships at most (the pad and two berths). **A zone whose berths are both taken shows FULL on the map and cannot be chosen;** a ship that comes down there anyway is towed back to the ground it left.

**The base moves with the ship (agreed).** When a ship touches down in a zone other than the fabricator's, the drones bring the fabricator, its parts store and the blueprint on its grid, and set it down at that ground: a short scene, five seconds at most. The dock is the fabricator. LAUNCH is refused while the drones are busy with a lift.

**The drones' reach (agreed)** is `Zones.of(dock) == Zones.of(site)`. `Tunables.drone_range_tiles` goes. Beside a dug-out part in another zone the button is grey: THE DRONES ARE IN <ZONE>: BRING A SHIP. They wake once, at home, as now.

**Teleport pads.** A ground's pad lights the first time a ship lands there (home's when the drones wake). At a lit pad a button opens the map; a tap on another lit ground moves the astronaut there. Astronauts only: nothing is carried but the pack.

## 5. The join

Two scenes, as now (agreed).

- **Lift-off:** LAUNCH in a ship's Constructor. In the digging world its engines light and it rises off the top of the screen (its tiles gone, two seconds), then the flight scene opens with that ship at that ground's place round the planet.
- **Flight:** `FlightDef.ring_px` is the planet's (they are equal already). The pad the toy draws becomes six landing grounds, each with a beacon; the ridgelines under the ship are its zone's look.
- **Touchdown:** a soft landing anywhere in a zone (`Zones.of` of the strip's x) ends the flight; the digging world opens on that zone's ground with the ship coming down the last screen onto a free berth. TOO FAST and TIPPED OVER bounce as now.
- **Out of fuel in the air:** the tow, as now, to the ground the ship left. It arrives empty.
- **The free LAUNCH TOY button** stays for the test ship and changes nothing in the world.

`Game.fly_built` grows into a small record handed between the scenes: which ship, from which zone, and coming back: where and with how much fuel. It is saved, so a game closed in flight comes back with the ship on the ground it left.

**The landing assist (Joey, 11:45: flying low "the ship tends to pull up ... makes me have to reposition the ship a lot").** The cause: with the stick let go, below 240 px, sinking, and drifting sideways at under 50 px/s, the assist turns the nose upright; near the ground drag holds every ship to 35 to 70 px/s, so low flying is nearly always under 50. Both numbers and the switch are in the toy's tuning panel today (`assist_landing`, `assist_max_drift`, `assist_height`). Proposed: he tries it off, and at 15 px/s and 120 px, and the default is set to whichever he prefers (step 1).

## 6. The map and a destination

One ring map, the dig map grown (it is already the whole planet as a ring).

- **It shows** the six zones with their names, each landing ground, every parked ship, lit pads, generators, found parts, the player. In the digging world it opens on the zone he is in (that arc, enlarged); a button shows the whole ring.
- **In flight** the same map opens from the planet-view button. **A tap on a zone makes it the destination** (a tap on it again clears it). While one is set: ~~the dotted line is drawn~~ **(taken out on Joey's word, 2026-11-22, after flying with it: "I really dont like having the dotted line when flying. It takes away from the experience. On an autopilot flight it would be cool": "come back to it later"; **and after watching the autopilot with it, 15:31: "I still dont like the dotted line. Lets remove it from autopilot too": it is drawn nowhere now**)**; a dot on the map where the line meets the ground; the line **LANDS IN: MESAS**, bright when that is the destination; a marker in the sky over the destination's ground.
- The target is 608 tiles wide: any soft landing in the zone counts.
- **Autopilot (agreed 12:02):** with a destination set, an **AUTOPILOT** button. Pressed, the ship flies the hop itself along the dotted line: up to the bright clouds, over, engines off, round, the burn, down onto the zone. `core/flight/hop_pilot.gd` (`HopPilot`, pure): from the ship's numbers, its state and the destination it gives the same `FlightInput` a player's hands would, so it flies by the same physics and burns the same fuel.
  - **Any push of the stick or the throttle takes the ship back,** at once; AUTOPILOT can be pressed again from wherever the ship then is, in the air or on the ground.
  - **It is offered on every hop, not only the first:** it is the way for a player who does not want to fly.
  - **Before it starts it flies the hop in its head** (the same model run ahead, a few thousand steps). If the tank will not reach, the destination reads NOT ENOUGH FUEL FOR <ZONE> and the autopilot is not offered; clouds scooped on the way are not counted, so it errs on the safe side.
  - It lands on its own only where a player may: a soft landing in the destination's zone.
- **Hop tutorial:** the first time a destination is set, the game points at AUTOPILOT (WATCH A HOP). While the autopilot flies, each of its moves is named as it happens: CLIMB TO THE BRIGHT CLOUDS; LEAN TOWARDS <ZONE>; ENGINES OFF: COAST; TURN ROUND AND BURN TO LAND. The same four lines prompt a player's first hop by hand. Each set shown once a slot.

## 7. Refuelling

Fuel becomes real: each ship's tank is saved and a launch starts with what is in it. The toy's free refill of a landed ship (three seconds) stays only for the test ship. **A newly built ship starts full.**

- **On the ground, ice (agreed):** at a ship standing on the ground where the fabricator is, its Constructor shows the tank and **FUEL**. The drones run a hose from the fabricator to the ship and the tank fills while ice lasts in the pack: `fuel_per_ice` (proposed 2: the Anvil's tank of 24 is 12 ice, the Heavy's 44 is 22), `fuel_fill_s` (proposed 4 s for a full tank). Both in the tuning panel.
- **In the air, fuel clouds (agreed):** a band of bright clouds in the top of the air (proposed 2,300 to 2,800 px up). Flying through one scoops it: `cloud_fuel` (proposed 6% of that ship's tank), one about every 1,500 px round the ring, each back after 60 s. Where they are is from the seed (`core/flight/fuel_clouds.gd`, pure). **The band is also the signal in the sky** he asked for on 2026-11-16: it marks the height to start flying sideways.
- **Never stranded:** the tow in the air; on the ground, ice is in every zone's soil.
- ICE SPIRES holds more ice than the other looks (section 8).

## 8. What is buried

`Sites.list(planet, seed)`: with no zones, today's list exactly. With zones:

- **Home (zone 0):** today's eight picked sites where they are, and the **Interceptor** as a ninth: about 120 tiles out, 85 down.
- **Every other zone: ten places,** five each side of its landing ground (60, 110, 160, 210 and 260 tiles from the zone's middle, 15 either way). Depth by how far out the zone is: zones 1 and 5, 25 to 90 down; 2 and 4, 40 to 110; the far side, 60 to 140.
  - The zone's ship takes one place if whole, or one place a piece.
  - **The loot wreck** takes one place in zone 1 or 5 (the seed's choice), 55 to 75 down, as now.
  - The rest are dealt from the shuffled bag of the kit's kinds, as now.
- That is 59 sites and the Anvil's four sections (24 today). His ships and their pieces are not in the bag: there is one of each.
- Landforms and landing grounds keep clear of every site, and the other way round (section 3).

**Ships in pieces.** A ship cut into pieces is found as the Anvil is: each piece a site, the catalogue counting them (ROCKET 2 OF 4) and LAY OUT placing them once all are in the fabricator.

- **The cut is along cell rows** of the traced hull (`art/ship_traces.gd` already has the sections). The Rocket: NOSE CONE (rows 0 to 2), WAIST (row 3), BODY (rows 4 to 7), ENGINES (row 8 and its three bells). Each piece is HullBuilder's drawing of its share of the outline, closed along the cut.
- **A piece is a kit part:** it may be put on any ship under the rules there are. **One rule is relaxed for pieces cut from his ships: they may be wider than three cells** (the Rocket's body and engines are five; the Heavy's are seven).
- **A piece wider than three cells is crated where it lies** (the ship spec's step 5, built); narrower ones rise as any part.
- **Numbers:** the pieces' mass, fuel, thrust and slots are shared out so that the four together are the Rocket he flew (1,900 thrust, mass 9.2, fuel 30, 3 engine slots, 6 open).
- The whole `rocket` spec is retired once its pieces are in (Give parts hands out the pieces).
- **Trial first:** the Rocket's four pieces as a still beside the whole ship. On his word the Needle and the Heavy are cut the same way, each shown as a still. A ship whose cut does not look right stays whole.

**Leans by look (no pattern of the ground changes with these two; they reset nothing by themselves):** each look favours two of the seven cave creatures, and one family of ship module (`LootTable` weights by look). **Ice by look does change the ground** and goes in with the rest of the world.

## 9. Save

- **Three slots.** A picker at start-up: three cards (time played, ships built, the zone he is in, the astronaut's look), NEW GAME on an empty one, hold to delete. **A new game draws a random seed.** Tools and tests ask for seed 1.
- **Save version 5:** `ships` (a list, in place of `ship`), the fabricator's zone, lit pads, the flight record of section 5, the tutorial's flags, the astronaut's look. A version 4 save is read (its one ship becomes the first of the list) until the switch sets it aside.
- The world's fingerprint works as now and covers the new placements.

## 10. One reset, and how the work stays seen before it

Everything that moves what is buried goes in at one step (step 23). Until then:

- **`data/planets/home.tres` is untouched** and a test holds its fingerprint (seed 1: `e1c6acac7aa5`) at every step. Every change to `WorldGen`, `Structures` and `Sites` is behind `zone_count > 0`.
- **The new world is `data/planets/home5.tres`.** The tools take `--planet=home5` (stills, the sites map, the census). In the tuning panel a debug switch, M5 PLANET, opens it in a slot of its own, so the real saves are never touched.
- **Step 23 is the switch:** `home5` becomes `home`, the debug switch goes, every old save is set aside by its fingerprint. **Joey is told before that step and it waits for his word.**
- If something found after the switch needs the ground moved again, that is a second reset and he is told first.

## 11. Build steps

Each ends in something to see or a test, is committed on its own, and `tools/check.sh` passes before it is called ready. Stills are the evidence; what was not seen is said.

**Part A: no reset, playable on today's world**

1. **Skipped for now (Joey, 12:39).** The landing assist's default, after Joey has tried the three settings in the toy's tuning panel. Check: `test_flight_model.gd` for the setting he chose.
2. **The Rocket cut, as a still:** four pieces beside the whole ship and on the grid. Nothing in the game. Then the Needle and the Heavy, each on his word. **The Rocket's still is made (2026-11-22: `art/ship_pieces.gd`, `tools/ship_pieces.gd`, `debug_out/ship_pieces_rocket.png`); all three cuts accepted by him the same day.**
3. **The pieces in the game from Give parts:** on the blueprint, built, flown. Check: tests that the pieces add up to the ship he flew and that a wide piece is crated where it lies; `smoke_whole.gd` builds the Rocket from four; stills. **Built 2026-11-22.** As built: the pieces are generated as the whole ships are (`tools/import_ship.gd -- --pieces`, `art/ship_piece_specs.gd`); a cut is made on the cell rows of the ship as it stands in the game, which moved the Needle's cuts 5 px and the Heavy's 1 px from the stills of step 2; `smoke_whole.gd` builds the Heavy from its four and `smoke_flight.gd -- --pieces=` flies all three; the whole specs of the three stay in the library until step 13; the fabricator's list lowers its tiles past six rows (a paged list is wanted by step 13). Stills: `debug_out/m5_3_*.png`.
3b. **Half a cell over (added 2026-11-22 on Joey's word, after he built with the pieces: a nose an odd number of cells wide cannot be centred on a body an even number wide):** a part may sit half a cell to the right of its square, sideways only; the plan's rules are counted in half cells; < HALF and HALF > for the chosen part; LAY OUT stays on whole cells. Half a cell is one tile, so nothing in the world changes. Check: `test_half_a_cell_over`; stills of his case on the blueprint and built. **Built 2026-11-22.**
4. **Fuel is kept, and FUEL with ice:** each ship's tank saved; the hose scene. Check: tests of the sums; smoke: fly, come back part empty, fuel with ice; stills of the Constructor's gauge and the hose. **Built 2026-11-22.** As built: the ice is the ship's store's (IN SHIP), as repairs are paid, not the pack's; the tow brings a built ship home empty; LAUNCH is greyed with an empty tank; a ship rebuilt to another plan keeps its fuel and is not filled. Stills: `debug_out/m5_4_*.png`.
5. **Fuel clouds:** the band, the scoop, the regrowing. Check: `tests/test_fuel_clouds.gd`; `smoke_flight.gd` flies through one; a still of the band. **Built 2026-11-22.** As built: the numbers are `FlightDef`'s new group "Fuel clouds" (the band 2,300 to 2,700 px, a radius of 90 px); a ship scoops with its middle and half its width; every ship scoops, the free test ship too; drawn in the strip view only. Stills: `debug_out/m5_5_*.png`.
6. **`Zones`, and a destination in flight:** the map with six zones, the tap, the dotted line, the dot, LANDS IN. Until step 18 a landing still returns to the home pad. Check: `tests/test_zones.gd`; smoke: a destination set, a scripted hop, LANDS IN reads right; stills. **Built 2026-11-22.** As built: `Zones` takes the ring's length and where zone 0 begins, in px or tiles, not a PlanetDef; the destination is chosen by a tap on the round planet in the planet view, or the keys 1 to 6; the HUD has a fourth line; the smoke test puts the ship over a zone rather than flying a hop (the pilot is step 7); the marker in the sky waits for step 19's grounds. Stills: `debug_out/m5_6_*.png`.
7. **The autopilot:** `HopPilot`, the button, taking the ship back, NOT ENOUGH FUEL. Check: `tests/test_hop_pilot.gd`: for each of the eight ships (the Anvil, the pod, his six) and hops of one, two and three zones either way, it lands softly in the destination's zone or says beforehand that the tank will not reach, and what it says beforehand is what happens; smoke: AUTOPILOT pressed, the ship lands in the next zone, a push of the stick on the way takes it back; stills of a hop at its four moments. **Built 2026-11-22.** As built: it climbs straight up, leans and coasts above the air (where the engines are four times as strong and thrifty), brakes over the place and falls nose up to one burn at the foot; it keeps no memory, so it can be switched on anywhere; all 48 hops of `tools/hop_table.gd` land softly in their zone in 84 to 150 s for 11% to 32% of a tank, the same however far; it wants 3% of a tank to spare; the dotted line is drawn only while it flies. Stills: `debug_out/m5_7_auto_*.png`.
8. **Save slots** and version 5. Check: `test_save_io.gd` (three slots, version 4 read); stills of the picker. **Built 2026-11-22.** As built: the picker is the game's first scene; a slot is opened once in a run (the world's art is built for one seed), so changing slot means closing the game; version 5 has the ships list, each player's look and the card's summary, and the rest of section 9's list comes with the steps that make those things; `tools/smoke_slots.gd` keeps its saves in a folder of its own. Still: `debug_out/slot_picker.png`.

**Part B: the new world, on `home5`, seen in stills and behind the debug switch**

9. **`home5`, the ring three times round, zones on chunk lines.** Check: home's fingerprint unchanged; `test_seam.gd` on the bigger ring; the time to build a world printed; a still of the ring map. **Built 2026-11-22.** As built: `PlanetDef.zone_count` (0 for `home`) with `zone_tiles()`, `zone_first()`, `zone_of(column)`, `zone_middle(zone)`; `data/planets/home5.tres` is `home` with `ring_chunks` 114 and `zone_count` 6, nothing else. Nothing in `WorldGen`, `Structures` or `Sites` was touched, so `home5` is today's generator on a ring three times as long (its finds are still scattered round the whole ring until step 14, and every zone looks the same until step 10). The switch: TRY THE NEW PLANET on the slot picker (bottom right; BACK TO TODAY'S PLANET returns), which sets `Game.use_planet("home5")` and keeps that planet's three slots in `user://slots_home5`; tools take `-- --planet=home5`. A slot's card now names the zone the astronaut was saved in. The dig map draws a tick at each zone border and each zone's name, the astronaut's in white. `tests/test_planets.gd`: `home`'s fingerprint for seed 1 is still `e1c6acac7aa5`; `home5` is 3,648 tiles and 58,368 px round, six zones of 19 chunks, zone 0 from column -288, the base and the Anvil's sections in zone 0, the seam joins (in that file, not `test_seam.gd`). The new planet's world for seed 1 is made in about 0.3 s on the assistant's shell (24 placements).
10. **Looks underground:** `LookDef`, dials blended at borders, a pattern a look, the seam. Check: tests of the blend; four stills underground and one across a border. **Built 2026-11-22.** As built: `core/defs/look_def.gd` (`LookDef`) and `data/looks/{mountains,mesas,ice_spires,mushroom_forest}.tres`; `PlanetDef.looks` (one a zone; `home5` names six), `blend_tiles` 48, `seam_tiles` 8, `dials_at(x)`, `pattern_at(x)`, `highest_ground()`. A look holds eleven dials: `surface_amp`, the cave, tunnel, cavern, island, boulder, dirt-pocket, ice, ore and glow thresholds, and `cave_y_scale`. **The noise frequencies, the layer depths and the gate depths stay the planet's** (a departure from "the dials that today sit in `PlanetDef`": frequencies cannot be mixed column by column). The thresholds are mixed over 48 tiles either side of a border, half and half on it; the cave stretch is not mixed: the sampler mixes the two cave fields instead, and for the worm tunnels mixes their sizes (mixed as they were, the two cancelled and the border was one long void: found in the first border still). `WorldGen.Sampler` reads every one of these through `dials(x)`; with no looks that is the planet's own numbers, so `home` is unchanged to the tile (its fingerprint test). **A planet of looks adds its looks' dials to its fingerprint.** **The seam is drawing only** (a departure: not a generated band of rock, which would have been a soft way down past the hardness gates): the eight columns on a border are drawn in a fifth pattern, everything stood on end. Patterns: one atlas, each pattern after the first a block of rows holding dirt, rock, hard rock, ore and crystal (`TileAtlasBuilder.PATTERNS` 5, `BLOCK` 10, `atlas_coords(id, mask, variant, pattern)`); `Chunk` picks by column. First-cut dials (step 24 tunes them): MESAS flat (amp 12), wide low galleries, more tunnels and boulders, little ice, more ore; ICE SPIRES jagged (amp 34), tall caves, much ice, less glow; MUSHROOM FOREST rolling (amp 16), the biggest caverns with more floating rock, the most glow. Measured on the assistant's shell: the atlas takes 0.5 s to draw at start (0.14 before) and its tileset 0.1 s (0.01); a chunk 45 ms (37 before, on `home` too: every dial is now read through a table).
11. **Skylines** by look, faded at borders. Check: the seam rule's assert; stills of each from the surface. **Built 2026-11-22.** As built: `LookDef.skyline` (PEAKS, MESAS, SPIRES, CAPS); `BackgroundBuilder.skyline(shape, ...)` draws the three new shapes as a mask and outlines it (`ridge()`, the mountains', is untouched, so `home`'s sky is the same picture); `ArtProvider.skyline(shape, near)` draws each the first time it is asked for; `surface/background.gd` makes a far and a near layer a shape and sets each one's alpha every frame from `PlanetDef.skyline_shares(camera column, 64)`. The fade is 64 tiles either side of a border (128 in all, not only the 64 before it): the next skyline comes in over the whole one up to the border, then the last goes out under it, so one is always whole and nothing pops. The seam rule's assert is on every layer and holds on the bigger ring (tested for the three scales). **11b, added at Joey's word (2026-11-22 18:03): old wrecks in the skylines.** `PlanetDef.sky_wrecks` (on for `home5`); `BackgroundBuilder.add_wrecks` draws his own ships' and pieces' pictures small (far 1/4.5, near 1/3.5), tipped over and sunk into each ridge, on sky pixels only so the ridge hides what is buried; three a far layer and two a near one, whole ships seven times in ten; among spires and stems they lie on the low ground. Scenery only. `tools/skyline_sheet.gd [-- --wrecks]` writes every skyline to one picture.
12. **Landforms and border ridges.** Check: tests of the five rules; stills of each look's surface and of a border. **Built 2026-11-22.** As built: tile `LANDFORM` (id 10, `data/tiles/landform.tres`, `min_laser_tier` 99 as bedrock, drawn as an opaque body with a few dots: `Fill.BODY`); `core/world/landforms.gd` (`Landforms`: the forms of a (planet, seed), cached and shared as `Structures` is; `profile(form, column)`); `LookDef.landforms` (how many a zone: 4, 5, 6, 6; their shape is the look's skyline shape: crags, stepped mesas, needles, a cap on a stem with a real overhang); `PlanetDef.landing_half_tiles` 48; `WorldGen.Sampler.form_rows(x)` and one test at the top of `terrain()`. A landform stands on the lowest ground under it (never floats; on a slope part of it is hidden in the hill). **A ridge rides the ground**: on every column of the 40 astride a border it is its own height (12 to 18 at the middle, 2 at its feet) above the ground there, rooted 4 to 6. Rule 4 holds by construction: a column within 3 of anything placed never gets a landform tile, so a ridge has a notch wherever a site lies under a border (seed 1 has one at column 320; step 14 moves sites off the borders). `LootGen` skips landform columns for placed finds. `highest_ground()` is the tallest look's ground plus 18, so the flight ceiling and the top chunk row clear every ridge. The forms are part of the fingerprint. `home` has none (tested; its fingerprint is unchanged).
13. **Landing grounds:** flat, the PAD tile, pad, berths, teleport pad. Check: tests (flat, clear, one a zone); stills. **Built 2026-11-22.** As built: tile `PAD` (id 11, `min_laser_tier` 99, `Fill.DECK`); `core/world/landing_grounds.gd` (`LandingGrounds`: `has`, `on_flat`, `centre(planet, zone, structures)`, `places(c)`); `landing_half_tiles` is **56** (113 tiles flat, not about 96: the layout is 100 wide and the base may come down up to 6 from the zone's middle). The sampler flattens the ground itself: within 56 of a zone's middle the surface is one row (the hills' own height there, held within 10 rows of row 0), eased back to the hills over 24 tiles either end; the floor row is PAD except within 3 columns of anything buried, where it is ordinary ground. Layout, west to east from the centre `c`: berth 1 `c-49..c-22`, the fabricator's strip `c-19..c-15` (where `FabricatorSite.find` already puts it on flat ground), the build pad `c-14..c+13`, berth 2 `c+16..c+43`, the teleport pad `c+46..c+49`. At home `c` is the middle of the pad the Anvil stands on. **Departure, his to confirm: on `home5` the Anvil's nose lies 74 tiles from the base, not 40** (`wreck_dist` 74, 106, 150; `crash_x` 16), because at 40 it lay under berth 1 or 2. `surface/landing_marks.gd` draws posts at each place's ends, its name, and the teleport pad's dark ring. Nothing uses the berths or the pad yet (steps 16 and 20). A site can still lie under a ground until step 14.
14. **Sites by zone:** (With it: the fabricator's parts list paged or scrolled, and the whole `rocket`, `needle` and `heavy` specs retired.) the list, his ships and pieces, the wreck. `Drones.crate_test_id` goes: the smoke test lifts the real Interceptor. Check: `test_sites.gd` rewritten for zones; `tools/sites_map.gd --planet=home5`; stills of each ship dug round. **Built 2026-11-22.** As built: `Sites.list(seed, planet)`: with no zones today's list exactly (`home` is `e1c6acac7aa5`); with zones `Sites.by_zone`, 59 sites. **Three departures from section 8, the first two on Joey's word (19:51):** a zone's places are 95, 135, 175, 215 and 255 tiles from its middle, 10 either way (not 60 to 260, 15 either way: the ground became 56 a side at step 13); at home the two picked sites far below (`hull3`, `spire3`) are 95 from the base, not 60 and 70; and away from home **no site shares a column with another** (`Structures._own_columns`), so every shaft is clear to the sky. `Structures` keeps each site on its side of its zone's ground, 4 tiles clear of the flat and of the border ridges (`_band_for`), so the floor is whole PAD and no ridge has a notch. `Site.zone`; a site's `dist` is from its zone's middle, at home from the base as before. The zone's ship takes its places by the seed; the wreck is in zone 1 or 5; 35 parts come from the bag (the first bag without the picked kinds, then every kind). **Landforms may now stand within 12 tiles of a site** (not on its columns): with ten sites a zone the old rule left room for two of five. **Retired:** `ShipSpecs.retired(id)`: the whole Rocket, Needle and Heavy are in no library and no site; `whole_ship(id)` still gives each for its name, its picture and the numbers its pieces add up to. **A save holding one whole gets its four pieces in its place** (`SaveIO._swap_retired`, any version; Joey's choice 3a). His three one-part ships and the twelve pieces are in the library under their sites' ids (`SITE_NUMBERS` 64). **The parts list is in pages** (his choice 2a): one page of six rows as before; with more than 42 parts a page is five rows and < and > stand where the sixth was, with PAGE 1 OF 2. `Drones.crate_test_id` is gone: `smoke_whole.gd -- --planet=home5` (in `check.sh`) builds on the new planet's pad and crates the real Interceptor. `test_sites.gd` keeps `home`'s tests and adds the zones' (five seeds). `tools/sites_map.gd -- --planet=home5` writes a picture a zone. The new planet's world for seed 1 takes about 1.5 s to make on the assistant's shell (63 placements; 0.3 s with 24). The whole ships' repair prices for the three retired (`Tunables.repair_rocket_*` and so on) are unused now; the pieces are priced as any part until step 24. Stills: `debug_out/sites_zone<n>_1_home5.png`, `m5_14_*.png`.
15. **Leans:** creatures, modules, ice. Check: `tools/loot_census.gd` by zone. **Built 2026-11-22.** As built: `LookDef` group "Leans": `creatures` (two kinds), `creature_weight` 2.5, `module`, `module_weight` 2.0. First cut, the assistant's choice (the spec names none; step 24 tunes): MOUNTAINS zapper and strider, engines; MESAS roller and burrower, gyros; ICE SPIRES clinger and zapper, tanks; MUSHROOM FOREST magpie and lure, engines. A favoured cave kind's share is multiplied and all six brought back to one whole (`CreaturePosts.leaned`, `kind_for`); Burrowers' tries are passed over six times in ten where the look does not favour them; a module's family is drawn with the favoured one counting double (`ModuleGen.type_for`). With no looks every one of these is the old sum to the bit (tested), so `home` is as it was. **Ice by look was already in:** it is step 10's `ice_threshold` dial (0.46 in ICE SPIRES, 0.72 in MESAS, 0.62 elsewhere); nothing in the ground moved at this step and no fingerprint changed. **Added, not in the spec: on a planet of zones the creatures' counts grow with the ring** (`CreaturePosts.scaled`: 150 cave posts and 30 Burrowers on `home5`, as thick on the ground as today's 50 and 10); without it the bigger planet had a third of the life. The Burrowers' posts moved into `CreaturePosts.burrowers` (pure) so the census can count them. `tools/loot_census.gd -- --planet=home5` prints a table by zone; `tests/test_leans.gd`.

**Part C: the join, on `home5` behind the debug switch**

16. **Several ships:** `Game.ships`, each standing with its modules and fuel; a second built with the first still standing. Check: tests; smoke builds two; stills of two ships on a ground. **In two commits, on Joey's word (2026-11-22 21:28). 16a built 2026-11-22: the ships as data and standing in the world.** As built: the ship on the build pad is still `Game.plan` and `Game.ship`; **`Game.parked`** holds the others (`StandingShip`: plan, `Ship`, zone, place `berth_0` or `berth_1`), `Game.standing()` lists all, `Game.free_berth(zone)`, `Game.park(s)`, `Game.unpark(s)`. Only on a planet of landing grounds: `home` has none and is as it was. A parked ship is WRECK tiles (in the save's edits) drawn from a TileSet source of its own (`ArtProvider.add_parked`, `rebuild_parked`). **It stands on its engines:** the floor cannot be dug, so its hull is raised by the rows of picture that hang under it (`LandingGrounds.ship_cell(..., hang)`); the pad's ship still has its engines dug into the ground as before. Saved in `ships` after the pad's own entry, each with `plan`, `zone`, `place`; the save's version is still 5 and an older save loads as one ship. Nothing puts a ship on a berth in play yet: `Drones.debug_park(ship_id)` for the tools (`--park=hauler,heavy` in `shot_surface.gd` and `dump_view.gd`). `tests/test_standing_ships.gd`; `tools/smoke_ships.gd` (in `check.sh`: two parked, saved, loaded into the running game, one taken away). Stills: `debug_out/m5_16a_*.png`. **16b built 2026-11-23: the player's way to it.** As built: **MOVE SHIP TO BERTH** on the fabricator's screen beside TAKE APART (`Drones.move_to_berth`, `berth_refusal`): the drones carry the pad's ship, as it is, to the first free berth in three seconds (`MOVE_S`), an arc six tiles high; the pad is bare, the blueprint empty, and the fabricator's next ship is a new one with a full tank when it is built (`Ship.fresh`). Reads BERTHS FULL, greyed, with both taken. **MOVE TO BUILD PAD** in a parked ship's Constructor (`move_to_pad`, `pad_refusal`): back to a bare pad with an empty blueprint, where it is the fabricator's ship again and can be taken apart. **The ship in hand:** BUILD beside a ship opens that ship's Constructor (`Game.hand`, `ship_now()`, `plan_now()`, `ArtProvider.ship_texture_now()`); FIT, REMOVE, FUEL (the hose runs to it) and LAUNCH (the toy flies it and brings its fuel back) work on it. A recharge ring at each parked ship; the view pulls back beside whichever tall ship he is nearest. The hub's SHIP card shows the pad's ship, or with none there the first on a berth. A ship being carried is in `parked` (or is the pad's) from the first moment, so a save in mid-carry keeps it; loading sets it down. **On a planet of grounds the pad's ship stands on its engines too** (`LandingGrounds.ship_cell`, `ArtProvider.pad_cell`): the build lit ten tiles of the ground's floor, which no laser cuts, for the Hauler and the Heavy (found by `smoke_ships.gd`, which now fails if a build lights any). `home` is as it was: engines in the ground. `TAKE APART` counts only the Anvil's sections that are in the pad's ship. `tools/smoke_ships.gd` plays it through; `shot_surface.gd --fab=28` to `31`. Stills: `debug_out/m5_16b_*.png`.
17. **The drones' reach is the zone; the base moves** to the ground where a ship lands. Check: tests; stills of the fabricator being set down.
18. **The join:** lift-off from the digging world, touchdown in a zone, the berth, the tow, FULL. Check: a smoke test that builds, hops one zone by script and finds the ship on that ground's berth with the fuel it landed with; stills.
19. **The flight scene knows the zones:** six grounds with beacons, the look's ridgelines under the ship. Check: stills over two zones.
20. **Teleport pads.** Check: tests of which are lit; smoke teleports; stills.
21. **The map when digging:** zones, ships, pads; the zone's arc and the whole ring; the banner on crossing. Check: stills.
22. **The hop tutorial.** Check: smoke sees each prompt once; stills.

**The reset**

23. **The switch.** Told to Joey first. Check: `tools/check.sh` on the Linux build and on the Mac; the fingerprint on the iPhone against the Mac's.
24. **Tuning after he plays:** fuel and cloud numbers, depths, repair costs for the pieces.
25. **Playtest:** Joey and the kids: the Interceptor found, lifted and built; a hop; a part fetched in another zone; a second ship. Then the gate.

## 12. Not known until built

- **How long a world takes to build with 63 placements.** 24 take 0.15 to 0.7 s on the assistant's shell; never timed on a phone. If it is too long, placements are built a zone at a time. **Step 14: 63 take about 1.5 s on that shell; still never timed on a phone.** **2026-11-23: about 0.25 s, after the slot picker stalled on it (`Structures._is_air`, `_near_placed`; the same placements to the tile).**
- **Whether home's hills are the same hills on the bigger ring.** The rules for where things lie at home are kept; the ground itself may differ.
- **Frame rate** with landforms and a second skyline fading in; never measured on the oldest iPhone.
- **Whether the jetpack can clear a border ridge** on one charge. Tunnelling under always works.
- **Hop times and the fuel a hop costs:** estimates from the toy; nobody has flown a hop to a chosen zone.
- **Whether one autopilot can fly all eight ships well.** Their lift runs from 1.45 to 2.38 and the pod has 60 s of burn. The test of step 7 is the judge; a ship it cannot fly a given hop is told NOT ENOUGH FUEL or flown a gentler arc.
- **How an autopilot hop looks:** nobody has watched one.
- **Whether a piece of a traced hull looks right cut along a cell row:** the reason for step 2.

## 13. Assumed in the draft: all agreed by Joey, 2026-11-22 (12:02 and 12:05)

1. **Confirmed 12:02.** "Pieces is probably better" is read as: the Rocket, the Needle and the Heavy are all found in pieces if their cuts look right, the Rocket's trial still first; the Interceptor, the Hauler and the Prong stay whole.
2. **Which ship lies where** is the table of section 2 (Hauler east, Prong west, Rocket two east, Needle two west, Heavy on the far side), and the looks' working names.
3. **Confirmed 12:02 ("I am ok with that if it works").** Pieces may be wider than three cells and may be put on any ship; a wide piece is crated where it lies.
4. **Corrected 12:02: he meant an autopilot** (section 6). Agreed 12:05 ("every hop is fine"): it is a button, offered on every hop; any push of the stick takes the ship back; it will not start a hop the tank cannot finish.
5. **Confirmed 12:02.** A ground holds three ships (the pad and two berths); a full zone cannot be chosen.
6. **Confirmed 12:02.** A newly built ship starts with a full tank; after that fuel is ice or clouds. The proposed numbers of section 7 are a first cut.
7. **Confirmed 12:02.** The tow is free and goes to the ground the ship left.
8. **Teleport pads carry the astronaut only,** between grounds a ship has landed on.
9. **Ten places in every zone but home; the Interceptor a ninth site at home;** the depths of section 8.
10. **Landing grounds are floored with a tile that cannot be dug,** and at home the ground is laid round the base where it stands.
11. **The dig map opens on the zone he is in,** with a button for the whole ring (today any press closes it).
12. **The order of section 11:** fuel, clouds, the destination, the autopilot and slots first on today's world; the new world in stills; the reset at step 23.
