# Sky-Fire — Technical Spec: Milestone 4 (Wrecks, the Constructor, ship parts as loot)

Nov 19, 2026 · **Agreed by Joey 2026-11-19**, with all nine decisions in section 11 as recommended. Written from his sixteen answers of the same day (HANDOFF, "Milestone 4 spec: questions and answers"). One point in decision 1 is still the assistant's reading: see the note there.

## 1. Scope, parts and exit criteria

Milestone 4 turns the dig into a ship. It fixes the loot pace the milestone 3 playtest found too fast, wakes the drones, rebuilds the crashed Anvil, makes ship modules loot, gives the ship a Constructor screen and lets the built ship fly in the launch toy. Then it buries more things worth hauling home.

It is too big for one run of work (the bible's own list for this milestone, plus drones, placed lasers, crystal regrowth and a resource sink). It is built as **four parts, each its own conversation, each ending in a playtest**:

| Part | Name | Build steps | Ends with |
| --- | --- | --- | --- |
| 4A | Pace | 1 to 6 | The laser ladder is placed, orange is gone from the home planet, crystals run down, loot rates are in the panel |
| 4B | Drones and the first ship | 7 to 12 | The three sections are carried home, repaired and assembled into the Anvil |
| 4C | Modules and the Constructor | 13 to 18 | Engines, tanks and gyros are found, fitted, and the ship flies with those numbers |
| 4D | Sites: wrecks and big parts | 19 to 24 | Four buried sites in every 250 tiles; a loot wreck, a repairable pod, big parts in a yard |

4A to 4C are specified here in full. **4D is specified in outline** (section 8): it depends on decisions 6 and 7 and gets its own short spec at the start of its conversation.

**Out of scope for the whole milestone** (agreed in answer 14 unless noted): a walkable ship interior, multi-cell modules, adjacency links, the Power gauge and reactor, naming cards, ships breaking up on a hard landing, free placement of exterior parts (the Shipyard, milestone 8), flying the ship out of the digging world (milestone 5), biomes (milestone 5), the mini map (roadmap), any retune of space or re-entry flight, the dotted trajectory line.

**Exit criteria.**

| Check | Pass condition |
| --- | --- |
| Fun gate (bible section 15) | A tester fits modules and flies the ship he built without help |
| Pace | In fresh worlds the testers reach a green laser in session one and a blue laser by about session three; nobody holds a purple part before the Anvil is assembled |
| Drones | A tester digs the shaft the drones are lighting without being told what the light means |
| Sink | Repairing the three sections uses up resources the tester has to go and get at least once |
| Persistence | Kill the app with a section in the drones' beam and modules fitted: everything is where it was |
| Migration | A version 2 save from the same world loads with its sections where the tiles say they are |
| Frame rate | 60 fps on the oldest test iPhone with drones carrying and the scanner running |
| Headless | `tools/check.sh` passes, including the new tests |

## 2. What is reused, what is new

**Reused unchanged:** world generation and its golden hashes until step 20; `Structures` placements for the crashed ship; `WorldEdits` and `Game.set_tile`; `Item`, `Rarity`, `ComponentDef`, pickups, the pack, `PartStore`, the hub's card; `Salvage`'s dig-out rule; `FlightModel` and everything in `space/`; `TunableOverrides`.

**Changed:** `LootGen` (placed finds replace the three showpieces; a rolled blue or better laser becomes another kind), `Gate.PART_TIER`, `LootTable` (no orange), `Tunables` fuse costs, `Item` (ship kinds beside suit kinds), `SaveIO` to version 3, the tuning panel (more than one target), `SceneSwitch` (the toy can be opened with a ship's numbers), `FlightShip` (takes a def and a hull instead of the fixed Anvil).

**New.**

```text
res://
  core/loot/    placed_find.gd, glow_charge.gd, module_gen.gd
  core/ship/    ship.gd (hull id, fitted modules), ship_stats.gd, hull_def.gd      (headless-testable)
  core/world/   section_state.gd (where each section is), lift_path.gd (the shaft a load needs), sites.gd (4D)
  data/loot/    placed_finds.tres, engine.tres, tank.tres, gyro.tres, module_table.tres
  data/ships/   anvil.tres (slots, masses), pod.tres (4D)
  surface/      drones.gd, beacon.gd, ship_yard.gd (sections in the beams, then the assembled ship)
  ui/           constructor.gd
  tests/        test_placed_finds.gd, test_glow_charge.gd, test_lift_path.gd, test_section_state.gd,
                test_ship_stats.gd, test_module_gen.gd, test_save_io.gd (extended)
  tools/        loot_census.gd (the throwaway census of 2026-11-19, kept this time)
```

## 3. Part 4A: pace

**The ladder, as decided.** Green in session one, blue by about session three, purple with the first ship, orange on other worlds.

**Placed finds** (`core/loot/placed_find.gd`, `data/loot/placed_finds.tres`). A list of entries; each is `{ item, lock_tier, near, far, shallow, deep, site, guarded, span }`. `LootGen` places them the way it places showpieces today. `span` is which 250-tile stretch of the ring the find belongs to (-1: measured from the base); milestone 5 turns spans into biomes, and each biome adds its own entries. Nothing else about biomes is assumed.

| Find | From the base | Below the surface | Where | Its tile needs |
| --- | --- | --- | --- | --- |
| Green laser | 8 to 25 tiles | 2 to 6 | Dirt or rock (as now) | Any laser |
| Blue laser | 90 to 140 | 40 to 80 | A cave wall, with a Zapper guard | Green laser |
| Purple laser | 300 to 450 | 60 to 90 | A guarded cave wall **until step 21**, then inside the loot wreck (**done 2026-11-21, M4D step 13: it is in the wreck's hold, which a blue laser opens**) | Blue laser |

`lock_tier` is per find because of the next rule: without it the purple laser would need itself.

**Purple parts need the purple laser** (answer 1). `Gate.PART_TIER` goes from `[1, 1, 2, 3, 4]` to `[1, 1, 2, 4, 5]`. A blue part still needs a green laser. Purple glints stay visible to everyone; the dotted box round them turns purple.

**Blue and better lasers are never rolled.** A ground roll or a Lure drop that comes up as a blue, purple or orange laser becomes another kind of part of the same colour (one more hash draw over the six other kinds). Grey and green lasers still roll. This changes the loot fingerprint (`1a1ffa78`); the new value is recorded.

**No orange on the home planet** (answer 4). `mix_hard` `[15, 35, 35, 14, 1]` becomes `[15, 35, 35, 15, 0]`; `mix_deep` `[0, 25, 40, 30, 5]` becomes `[0, 25, 40, 35, 0]`. Hard rock below row 270 can be cut by nothing until milestone 6. `PlanetDef` gains `max_rarity` (home: purple), which `LootGen` and the module table respect, so another planet only has to say orange.

**Fusing costs 10, 20, 30** (answer 2). `fuse_common` 10, `fuse_uncommon` 20, `fuse_rare` 30. Nothing fuses into orange, as now. Every kind of part fuses the same way, lasers included: see decision 1 for what that lets through.

**Glow crystals run down** (answer 5). `core/loot/glow_charge.gd` (`GlowCharge`, pure): a charge per crystal cell, absent meaning full. Recharging beside crystals takes the energy out of the nearest lit ones; a crystal holds `glow_charge` (150, what mining one pays today), then is **dim**: drawn with the dim fill and no sparkle, recharges nobody. It is full again `glow_regrow_s` (240) after it went dim. A lit crystal mined pays what it still holds; a dim one pays nothing. Not saved: every crystal is lit on load. `PlanetDef.glow_threshold` is not touched, so no world resets for this.

**Loot rates in the panel.** The tuning panel gets a row of target buttons at the top: TUNING (today's `Tunables`), LOOT (`LootTable`: the four rates, `deep_from`, and each mix as five sliders), and from step 15 MODULES. Saved to `user://loot_override.json` the same way. A changed rate changes what undug ground holds at once; no save is touched.

**`tools/loot_census.gd`.** Counts parts by colour inside two boxes round the base over seeds 1 to 6, and prints the placed finds' cells. It is how the pace is checked before the kids are.

## 4. Part 4B: drones and the first ship

**Waking.** The drones wake when all three buried sections are **dug out** (answer 9: the existing 80% rule; the HUD's SHIP PARTS 3/3). A short scene at the base: `drone_count` (4) small robots lift out of the base section, a fanfare, the HUD says DRONES ONLINE. From then on they idle round the base, their dock.

**The drone.** Drawn in code in the blueprint's two colours (`CreatureBuilder`-style, about 9 x 7 px): a small body, one eye-light, a levitation beam (a narrow cone of light from its underside to the load). A concept sheet comes first (step 7), as the creatures' did.

**Calling them.** Beside a dug-out section a **CALL DRONES** button appears where SCAN is. One job at a time. Each lift costs `lift_gel` gel from the ship's store (decision 5). They fly from the dock to the section in a straight line through anything (they are small and they hover; only the load needs room).

**The lift** (`core/world/lift_path.gd`, `LiftPath`, pure). The load is turned to its narrowest (the engines go up on end, 2 tiles wide; the cargo is 4). Its way out is **a straight shaft from where it lies to open sky**, the width of the load. `LiftPath.blocked(cells, top)` returns the solid cells in the next few rows above the load.

- The drones lift the load until solid ground is `lift_clearance` (1) tile above it, and wait there, beams on.
- **They flash a light on the ground that has to go** (answer 10): each blocked cell in the next `lift_look_rows` (4) rows is swept by a drone's lamp, a bright pulsing patch on the tile. No dotted outline. The player digs; the load rises as the way opens.
- Ground the player's laser cannot cut is lit in the colour of the laser it needs, as the gate outline does.
- Once in open sky the load is flown at `drone_carry_height` (12 tiles) over the surface line to the base, no path to find.

**What is left behind: a beacon** (answer 11). Where a section lay, the drones leave a small lit post (`surface/beacon.gd`). It keeps the recharge and unload point the dug-out section was. Beacons are saved, and are what a later mini map will show.

**Range.** Drones work within `drone_range_tiles` (250) of their dock (answer 12). Beyond it CALL DRONES is greyed and says OUT OF RANGE. Milestone 5 replaces the number with the biome's edges and decides where the dock goes when the ship leaves.

**At the base: the yard** (`surface/ship_yard.gd`). A delivered section hangs in the drones' beams over the base, in its own place in an exploded Anvil (decision 8). Standing at the base, each section shows **REPAIR** with its cost; paying takes the resources from the ship's store.

| Section | Placeholder cost (answer 7) |
| --- | --- |
| Nose | 40 ore |
| Cargo | 40 ore, 20 ice |
| Engines | 60 ore, 20 crystal. **Built as 60 ore, 20 ice (2026-11-19):** crystal only lies below row 250, in ground that needs the purple laser, so it cannot be a cost of the first ship |

All in `Tunables` (a Ship group) and the panel.

**Assembly.** With all three repaired, **ASSEMBLE**. The Anvil is 12 x 10 tiles and its engines go under the base, so the base is raised one cell and any ground inside the ship's footprint has to go first: the drones light it, the same way. Then the sections close up with a flash and the fanfare, the base's tiles and the hanging sections are replaced by one standing ship (`ShipYard`: the whole-Anvil picture from `HullBuilder`, collision on its footprint), and the HUD says SHIP REBUILT. The ship is the recharge point, the unload point and the store, as the base was.

**State and save.** `core/world/section_state.gd`: each section is BURIED, DUG_OUT, IN_BEAM (with its height), AT_BASE, REPAIRED or ASSEMBLED. `Structures` placements do not change, so the `gen` fingerprint does not. A lifted section's tiles are set to air through `Game.set_tile` (ordinary edits). **Save version 3** adds `sections`, `beacons` and, from step 16, `ship`. Version 2 migrates by reading BURIED or DUG_OUT from the tiles.

## 5. Part 4C: modules

**Changed by Joey 2026-11-20, after step 14 (his words are in HANDOFF): a bare hull flies, and modules only ever add.** The Anvil with nothing fitted has 1,500 thrust, the toy's fuel and the toy's turning: the first flight is rough, and every module found is felt at once. Engines add thrust on a ladder of their own (grey 500, green 750, blue 1,050, purple 1,650, orange 2,200 each; three grey are about the free toy's 3,200, three purple twice it). Tanks make the fuel last longer and weigh nothing. Gyros raise the hull's turning by a share. No module has a mass. **There is no starting kit** (decision 4 is withdrawn). The table and the paragraphs below, and section 6's `ShipStats` line, gauge bands and starting kit, are the first version.

**Three kinds in this milestone** (answer 6, cut down: decision 3).

| Module | Gauge | At power 1.0 (grey) | Mass |
| --- | --- | --- | --- |
| Engine | Lift | 420 thrust | 1.0 |
| Fuel tank | Range | 8 fuel | 0.5 empty |
| Gyro (manoeuvre) | Handling | +1.5 turn acceleration, +0.6 top spin | 0.5 |

Rarity multiplies the first number, as it does for suit parts: an orange engine is 1,050. Shield, weapon and warp modules are named in `Item.SHIP_TYPES` so saves and the store already know them, but **none is generated**: each needs a thing to do (damage, enemies, other planets) that does not exist yet.

**They are `Item`s.** `Item.SHIP_TYPES`, and `Item.ALL` for everything that loads or stores a part. They are picked up, carried in the pack, unloaded into the ship's store and fused exactly like suit parts. The hub shows them in a second row of the store, with their own pictograms (flame-bell, drum, ring).

**Their own drop table** (`core/loot/module_gen.gd`, `data/loot/module_table.tres`): a separate hash draw, only in cells the suit roll left empty, so suit finds are neither moved nor thinned. One module per `one_in` (600) tiles of dirt, rock or hard rock, mixes as the suit table's. From step 22 the ground touching a site holds them far more thickly. The scanner lights them like any part; their glint is the same cross with a small square round it.

## 6. Part 4C: the Constructor and flight

**`HullDef`** (`data/ships/anvil.tres`): hull mass, base turn rate, and the slot list. The Anvil has **3 engine slots** (its three bells) and **6 open slots** for tanks and gyros. A hull is a list of slots, not a picture, as the bible asks.

**`ShipStats.from(hull, modules, flight_def)`** (pure) returns a `FlightDef` copy: `thrust` is the engines' sum, `fuel_max` the tanks' sum, `turn_accel` and `max_spin` the hull's plus the gyros', `dry_mass` the hull's plus every module's. Nothing else in the flight def is touched, so the air, re-entry and space numbers are exactly today's.

**Three gauges**, each a bar and a verdict in plain words:

- **Lift:** thrust over weight on a full tank. Under 1.0: TOO HEAVY TO LIFT OFF. 1.0 to 1.5: STRAINS. 1.5 to 2.5: FLIES WELL. Over: ROCKET.
- **Range:** fuel against what a climb to space burns. HOP, SPACE, SPACE AND BACK.
- **Handling:** turn rate over mass. SLUGGISH, STEADY, NIMBLE.

**The screen** (`ui/constructor.gd`), opened by a BUILD button at the assembled ship: the hull drawn large with its slots, the ship's store of modules beside it, the gauges underneath. Tap a slot, tap a module, FIT; tap a fitted one, REMOVE. No dragging. Gauges move as parts go in. A lit bell is drawn for each engine fitted.

**The starting kit** (decision 4): the repaired engines section brings three grey engines and the cargo section one grey tank. Lift is about 1.2: it flies, and strains, as Joey chose on 2026-11-17.

**Flying it.** A **LAUNCH** button at the assembled ship opens the launch toy with the built ship's def (`SceneSwitch` carries it; `FlightShip` reads it). Coming back returns to the digging game as now. **The free LAUNCH TOY button stays** (answer 13), with today's 3,200-thrust Anvil.

## 7. Save and tests

**Save version 3:** `sections` (state and beam height by id), `beacons` (cells), `ship` (hull id and a module or null per slot), `yard` (4D). Glow charge is not saved.

| File | Asserts |
| --- | --- |
| `test_placed_finds.gd` | For twelve seeds: all three lasers exist, inside their bands, in diggable ground. No rolled part and no Lure drop is a blue or better laser over 200,000 cells. No orange anywhere. The recorded loot fingerprint |
| `test_gate.gd` (extended) | A blue laser cannot free a purple part; it can free the purple laser's own tile |
| `test_glow_charge.gd` | A crystal gives 150 and no more; is full again after the regrow time; two crystals in reach are drained nearest first |
| `test_lift_path.gd` | The narrowest turn of each section; blocked cells for a load under an overhang; a clear shaft reports open sky |
| `test_section_state.gd` | Every state change in order, none skipped; version 2 migrates from tiles; round-trip |
| `test_module_gen.gd` | Rate within tolerance; never in a cell that holds a suit part; only the three kinds |
| `test_ship_stats.gd` | An empty hull cannot lift. The starting kit gives lift 1.15 to 1.3. Each module moves only its own gauge and the mass. Verdict bands |

`tools/smoke.gd` gains: drain a crystal; and from step 11 a scripted lift (dig the shaft by script, the section reaches the base). `tools/smoke_flight.gd` gains a flight on the starting kit's def.

## 8. Part 4D: sites (outline only)

Answer 15: not only whole wrecks. **Four buried sites in every 250 tiles of the ring** (about twenty in today's world), most of them single big parts from the parts library (`ShipParts`: spire, tower, delta fin, horn, wing, fork, belly pod, nose cones), placed by `core/world/sites.gd` the way `Structures` places sections. Two sites are special:

- **The loot wreck**, 300 to 450 tiles out: too broken to repair. At 80% uncovered its hold opens and throws its modules out (answer 16). The purple laser is in it.
- **The pod**, inside the home 250: a small hull (A Dart) that can be repaired where it lies, carried home by the drones, and chosen at the yard as a second ship.

**This step changes the world's structures, so it resets every save** (decision 2).

What is not settled, and why 4D waits for its own spec: what a big part does once it is in the yard (decision 7), and that the drones cannot reach sites outside the home 250 until the ship can move in milestone 5 (decision 6).

## 9. Build steps

Each ends in something to see or a test that passes, and is committed on its own. `tools/check.sh` before each is called ready.

**4A, pace**
1. **Census tool.** `tools/loot_census.gd`. Check: it reproduces the 2026-11-19 numbers.
2. **Placed finds.** `PlacedFind`, the table, `lock_tier`; blue and better lasers never rolled, Lures included. Check: `test_placed_finds.gd`; a still of the blue laser in its cave with its guard.
3. **The gate and orange.** `PART_TIER`, the two mixes, `PlanetDef.max_rarity`. Check: `test_gate.gd`; the census shows no orange.
4. **Fuse costs.** 10, 20, 30; the card's wording. Check: the store's card in a still.
5. **Glow crystals.** `GlowCharge`, the dim look, regrowth. Check: test; stills of a lit and a dim crystal. **Joey resets his games here** and plays the pace.
6. **Loot in the panel.** Target buttons, LOOT sliders, override file. Check: a still of the panel; a rate changed live changes the census.

**4B, drones and the first ship**
7. **Drone concept sheet.** Three or four looks, with the beam and the lamp, beside the astronaut and a section. Check: Joey picks one.
8. **Section state and save version 3.** Pure model, migration. Check: tests.
9. **Waking and the dock.** The scene at 3/3, drones idling at the base. Check: stills.
10. **Lift path.** `LiftPath`. Check: test.
11. **The lift.** CALL DRONES, the beam, the lamp on blocked ground, the rise, the flight home, gel cost. Check: scripted lift in smoke; stills of the lamp on rock. First thing to play.
12. **Beacons, yard, repair, assembly.** Check: stills of the exploded Anvil in the beams and of the standing ship; scripted repair and assemble. **Playtest: the kids rebuild the ship.**

**4C, modules and the Constructor**
13. **Module definitions and icons.** `Item.SHIP_TYPES`, three `.tres`, pictograms on the loot sheet. Check: Joey accepts the sheet.
14. **Ship model.** `HullDef`, `Ship`, `ShipStats`. Check: `test_ship_stats.gd`.
15. **Modules in the ground.** `ModuleGen`, glint, pickup, the store's second row, MODULES in the panel. Check: test; dig one up.
16. **Constructor screen.** Slots, FIT, REMOVE, gauges, save. Check: stills; scripted fit changes the gauges.
17. **Fly what you built.** LAUNCH with the ship's def; lit bells. Check: `smoke_flight.gd` on the starting kit; Joey flies it.
18. **Tuning and playtest.** The fun gate.

**4D, sites** (to be re-specified)
19. Parts concept sheet at world scale. 20. `Sites` placement (**world reset**). 21. The loot wreck and its hold; the purple laser moves in. 22. Modules thick round sites. 23. The pod: repair, carry, second ship. 24. Big parts in the yard; playtest.

## 10. Risks

| Risk | How it shows up | What to do |
| --- | --- | --- |
| The blue laser is too hard or too easy to find | Pace check, census | Its band and depth are data; the detector could point at it |
| Digging a 45-tile shaft is a chore, not a game | Step 11 playtest | Narrower loads, a faster rise, or the fallback Joey named: the drones pack the part into a crate |
| The lamp is not understood | Drones exit check | Add the dotted outline back as well |
| Lift 1.2 feels bad after the free toy's 3,200 | Step 17 | More engines in the kit, or higher grey thrust. Not a flight retune |
| Thrust in space is multiplied by 4, so stacked engines are huge up there | Step 17 | Noted 2026-11-17; watch, do not retune unasked |
| Fusing at 10, 20, 30 means nobody ever fuses | Playtest | The three numbers are in the panel |
| Steep ground at the base leaves no room for the ship | Step 12, seed 1 | The drones light what must be dug; if that is too much, they level it themselves |
| Two resets annoy the testers | Steps 5 and 20 | Do 20 as early in 4D as possible |
| Drones, lamps and beams on the oldest iPhone | Frame-rate check | They are a handful of sprites; measure at step 11 |

## 11. Decisions (all nine agreed by Joey, 2026-11-19, as recommended)

**His words on each:** fusing, "10 grey, equal 1 green, 20 green equal 1 blue"; big parts (7), "I take your recommendations"; "module list is fine"; "reset is fine, just let me know at that point"; "Drones is fine"; the four smaller ones (4, 5, 8, 9), "I am fine with all your recommendations". **Read, not said:** his fusing answer names two steps and does not mention lasers. It is taken as decision 1 as recommended (lasers fuse like every other part) with 30 blues to a purple kept from his earlier "10, 20 and 30". Both are one number or one line to change if he meant otherwise. **Tell him before step 5 and before step 20: those are the two resets.**

1. **Fusing.** Read as: every part fuses at 10, 20, 30, lasers too. That leaves one way round "blue lasers are placed": 20 green lasers make a blue one. The census puts about seven green lasers within 120 tiles of the base, so it is a long grind, not a leak. The other reading: lasers alone never fuse past green. Recommended: the first, as written.
2. **Two resets, not one.** The pace cannot be judged on saves that already hold purple, so step 5 needs fresh games; step 20 forces another because wrecks change the world. Recommended: accept both.
3. **Three modules now.** Engine, tank, gyro. Shield, weapons and warp wait until there is damage, an enemy and a second planet. "Weight offset" is the gyro. Landing gear is dropped. Recommended.
4. **The starting kit:** three grey engines and one grey tank come with the repaired sections, so the first ship flies at once, badly. The alternative is an empty hull and "find an engine" as the first goal. Recommended: the kit.
5. **Changed by Joey 2026-11-19, after step 11: a lift costs 20 ore, not gel** ("I dont wanna search for creatures to kill. Lets make it one of the easier resources to get"). `Tunables.lift_ore`. Gel has no use again. As first written: **A lift costs gel** (4 a lift, placeholder). Gel only comes from popping creatures. Set it to 0 if you would rather the drones were free. Recommended: 4.
6. **Sites outside the home 250 cannot be fetched in this milestone.** Drones stay within range of their dock and the ship cannot move until milestone 5. Those parts can be found, dug out and beaconed, and wait. Recommended: accept; it is the reason to want the hop.
7. **What a big part does.** You agreed to no exterior bolt-ons in this milestone (14) and to burying big parts (15). Recommended for 4D: a hull has a few fixed hardpoints (nose, top, left, right, belly); a yard part fits one, mirrored for left and right, and adds its look and its weight. Free placement and hundreds of parts are the ship design session and the Shipyard.
8. **Delivered sections hang in the drones' beams** over the base until assembled, instead of lying on the ground. Recommended; judged from stills at step 12.
9. **The purple laser sits in a guarded cave 300 to 450 tiles out until the loot wreck exists** (step 21). Recommended, so 4A can be played on its own.
