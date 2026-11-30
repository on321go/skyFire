# Sky-Fire — Technical Spec: Milestone 6 (space)

Nov 29, 2026 · **Agreed by Joey 2026-11-29, 14:35** ("Ok, lets build it", after home in the middle at 14:27). It was a draft until then; the notes of that day follow. Changed the same day on his reply (13:45): the big rocks may keep still "as long as we have other space stuff that can move and be bumped and crash into stuff with inertia" (section 5b, new); the jetpack in space thrusts in all directions (section 8, as it was drafted). **Changed again at 14:27 on his word: home is in the middle of the grid** ("I love this, home in the middle. Then as we add planets we can add the cells of space around them"), the field's edge is a barrier, and the change between the planet's flight view and space is made while the view is pulled far back (sections 4, 7, 10). Two mock-up pictures, drawn from this spec and not by the game: `docs/m6_field_mock.png` (the whole field) and `docs/m6_view_mock.png` (the screen, flying and out of the ship). Written from Joey's ideas for space (2026-11-26, 13:48) and his answers (14:23), both in HANDOFF, and from a check of the digging code made the day this was written (section 2). What he has said is marked **his**; everything the draft adds is listed in section 14 for him to confirm. Read HANDOFF first for what exists.

## 1. Scope and exit

Milestone 6 puts a space to fly, dig and fight in above the planet, and a second planet at the far end of it.

**His (2026-11-26):**

1. Space is zones in a 3 by 3 grid, 4 to 6 looks, told apart by the background. Done the simple way: one field, a zone is only where the ship is.
2. Asteroids small and giant, asteroid fields that split space, junk, derelict ships and ship pieces, "filled with loot and exploration". The astronaut gets out to mine and explore.
3. Space flight is "very responsive": a stop assist, a fast change of direction, a docking assist "like a quick autopilot landing". Every ship has small space boosters that work only in space, and they are why.
4. The moon seen from the starting planet is the second planet, a smaller one, loaded into. A map for travel.
5. Fights last: damage drains shields, energy and fuel and is mended with resources; modules can be knocked off and fetched back; the ship is never lost.
6. Four parts, each ending in a playtest: **6A** the space scene and its flight, **6B** docking and the spacewalk, **6C** the moon and the map, **6D** fights.

**Exit:** the bible's gate for this milestone: "Is the second planet exciting to arrive at?" Before that, each part's own playtest (steps 8, 14, 20 and 25), and `tools/check.sh` passing on the Mac.

**Out of scope:** a third planet (the roadmap's line says "second and third"; this spec stops at the moon); walkable insides of derelicts (the bible's own scope valve: loot on docking); creatures living on asteroids, pets and hybrids (7); the Shipyard, alien ships and raids (8); warp; the unlock that the second planet is to be in the store build (9); one world with no cut between flying and digging.

## 2. What the digging code can and cannot do for a floating rock

Checked in the code and by a run (a body of 99 tiles put in open sky over the base with the planet's gravity set to 0, the astronaut beside it; the probe is not in the project).

**It can, as it stands, if the rock keeps still on the world's grid.** Nothing in the digging code knows what ground is. The chunks, the laser, its cracks, the hardness gates, glints and the scanner, pickups and glow crystals all ask three things of `Game` (`tile`, `is_solid`, `set_tile`), by cell, in one grid. In the run the body was drawn (99 of 99 cells), stopped the astronaut at its face to the pixel, and was cut by the beam tile by tile.

**It cannot serve a rock of tiles that drifts or turns.** A cell is turned into pixels with no body of its own in between (`WorldCoords`), in 32 uses of `Game.is_solid` under `surface/`, the laser's grid walk, the cracks, the pickups and the astronaut's collision. A second grid with its own place and angle would have to be carried through all of them. **So: anything made of tiles does not move** (his, 13:45: fine, so long as other things do: section 5b).

**What does assume a planet, and has to change (each seen in the code, the starred ones also in the run):**

| What | Where | Today |
| --- | --- | --- |
| The generator | `WorldGen.Sampler.terrain` | Sky above a ground line, rock below. Space needs its own: empty, but for bodies |
| Which chunks exist* | `ChunkManager._top_row`, `is_ready_at` | No chunk is made above the highest ground: a body 300 rows up was solid in the data and not drawn (0 of 99) |
| One world at a time | `Game.planet`, `Game.edits`, `Game.loot` (174 and 78 uses) | One planet, one table of edits, one save of them a slot |
| The astronaut's flying* | `Astronaut._physics_process` | With no gravity the jetpack climbs at 140 px/s and never stops; pushing the stick down only switches it off. No way to fly down |
| Pickups* | `Pickups` (`Game.planet.gravity`) | Thrown out, they never come to rest and drift away |
| Sunlight charge, the underground backdrop, tufts on dirt | `Astronaut._scan`, `Chunk._draw_backing`, `Chunk._draw_cell` | All read the ground line |
| Hardness by depth | `Gate.tier` | By row from the surface |
| What is buried | `Structures`, `Sites`, `LootGen` | Placed by distance from the base and depth under the ground |

**What follows for the design.** Space itself is made a world the digging code is pointed at: one grid for the whole field, rocks at fixed cells in it. Then there is no second scene for a spacewalk and no loading of a rock: the ship stops, the astronaut steps out where he is, and small rocks and giant ones are the same thing at different sizes. This is the simple transition he asked for, for both. Only planets are loaded (the moon).

## 3. Worlds

`Game` holds one world in play at a time and the state of each: `Game.world` (`&"home"`, `&"space"`, `&"moon"`), and for each its `PlanetDef`, its edits, its loot, its pickups on the ground, what is dug out. `Game.use_world(id)` swaps them at a change of scene, as `Game.forget_game` and `Save.open_slot` already swap a whole game (2026-11-26). Everything that reads `Game.planet` or `Game.edits` goes on reading it.

Space is a `PlanetDef` (`data/planets/space.tres`) that carries a `SpaceDef` (the field's own numbers: the zone's size, the looks, how many bodies): no gravity, no ground line, no zones of the planet's sort, its own generator (section 5). **The home planet's ground does not change: its fingerprint test holds at every step, and no step of this milestone resets a planet's save.**

Three scenes: the digging world (`surface.tscn`, on home and on the moon), planet flight (`launch_toy.tscn`, over home and over the moon), and a new one, `space/space.tscn`: the digging world's own nodes (ChunkManager, Astronaut, Pickups, LootGlints, the hub and HUD) on the space world, with the ship flying in it.

## 4. The field and its zones

A square of 3 by 3 zones. **A zone is 1,088 tiles a side** (34 chunks, 17,408 px; his, 2026-11-29 15:57, after flying 768: it "did seem rather small", "lets go to 1100", and 1,088 is the nearest whole number of chunks; **flown by him at this size, 16:14: "this size works great! I flew from one side to the other and it felt right"**): seven screens across at the FAR view, about 31 s at a ship's top speed, about a minute and a half from one edge of the field to the other. It was 768 (24 chunks) in the draft and in the two mock-up pictures, whose counts are for that size. The number is `SpaceDef.zone_chunks` and is settled in the toy (step 1) on a field of dummy rocks at the real spacing.

**The field is a box with a barrier round it** (his, 14:27: "space anomalies and giant space barriers to the edges the ship can't currently fly through. If we ever expand we can create an object that removes the barrier allowing a ship to get through"). The barrier is drawn (an anomaly: a wall of light, not tiles) and is solid to a ship, a suit and every loose thing. Nothing opens it in this milestone. **The grid is data, not a fixed 3 by 3** (`SpaceDef.cells`: each cell its look, and a planet if it holds one), so a later planet brings its own cells beyond a gap in the barrier. The world's ring is made a zone wider than the field so the planet's wrap is never met.

`core/world/space_zones.gd` (`SpaceZones`, pure): `of(pos)`, `middle(zone)`, `look(zone)`, `border_share(pos)` for the fade.

| | West | Middle | East |
| --- | --- | --- | --- |
| **North** | SPIRAL GALAXY | THE BELT | MANY MOONS: **the moon** |
| **Middle** | SHIP GRAVEYARD | HOME ORBIT: **home** | BINARY STAR |
| **South** | THE BELT | SPIRAL GALAXY | SHIP GRAVEYARD |

Six looks on nine zones, none beside itself. **Home is in the middle (his, 14:27):** space on every side of it and every other zone next to it. The moon is in the north-east corner, one zone away.

**A planet in the field is a disc** at the middle of its zone, drawn and not tiles, about a fifth of its real size (home: a radius of 110 tiles; for real it is 580, so wider across than a zone, which is why it cannot be tiles here). Round it is its zone's ordinary space, to fly and get out in. The disc is the way into the planet's own flight view (section 7).

**A look is its background and what it favours** (`SpaceLookDef`, `data/space_looks/*.tres`):

| Look | Background (drawn in code, far behind the stars) | Favours |
| --- | --- | --- |
| HOME ORBIT | Plain stars: the planet itself is in the zone | Junk, satellites, small rocks, fuel canisters. Nothing hostile, ever |
| THE BELT | A ringed giant | Rocks thick enough to thread; ore and ice |
| SHIP GRAVEYARD | A nebula, old hulls small in it | Derelicts, ship pieces, modules |
| SPIRAL GALAXY | The spiral | Few bodies, big ones: giant asteroids with caves; crystal |
| BINARY STAR | Two suns | Ice and crystal; the best loot |
| MANY MOONS | Small far moons | The moon itself; giant rocks round it |

Backgrounds fade one into the next over the last 64 tiles before a border, as the skylines do, and the zone's name crosses the screen on entering. **Strong colours stay reserved for rarity:** the looks differ by shape.

## 5. Bodies

`core/world/space_field.gd` (`SpaceField`, pure, cached and shared as `Structures` is): every body of a (space, seed), each with its kind, its cells and its zone. The sampler asks it; a chunk no body touches is never made (`touches`, as `Structures.touches`).

| Kind | Size | What it is |
| --- | --- | --- |
| Small rock | 3 to 8 tiles | Rock with ore or ice. In clusters. Too small to dock on: the ship stops beside |
| Rock | 10 to 30 | A mix by look; parts buried in it as in the planet's ground |
| Giant | 80 to 200 | Caves and glow crystals inside (the planet's cave fields), a hard core behind the laser gates, placed finds. One or two a zone where the look has them |
| Junk | 2 to 12 | Scrap: a new tile, soft, with a high chance of a module |
| Derelict | A hull | One of the game's hulls, drifting whole: a loot wreck with a hold (section 9) |
| Ship piece | A part | A site, as on the planet |
| Canister | No tiles | A fuel canister: flown through, it gives fuel as a cloud does |

Rules, each with a test (**a fifth, no long stretch empty, and islands were added 2026-11-29: step 4's "as built" has them; a lane is 24 wide now**): no two bodies touch; a lane at least 12 tiles wide runs through every zone in both directions, the belt included; nothing fixed lies within 45 tiles of a planet's air, all the way round, since a ship may come out anywhere there; a body lies wholly in one zone. **Hardness by depth becomes depth into the body** (tiles in from its skin), so a giant's core is the deep rock of space.

**First-cut counts a zone of 768 tiles; a zone of 1,088 has twice the room, so twice as many to keep the spacing he called "full and alive"** (the mock-up's; `SpaceLookDef` holds them, **doubled, since step 3**; step 3's picture and his eye settle them):

| Look | Small rocks | Rocks | Giants | Junk | Derelicts | Ship pieces | Canisters | Loose things |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| HOME ORBIT | 30 | 4 | 0 | 14 | 0 | 1 | 8 | 40 |
| THE BELT | 90 | 22 | 1 | 4 | 0 | 1 | 3 | 70 |
| SHIP GRAVEYARD | 25 | 6 | 0 | 20 | 3 | 3 | 4 | 50 |
| SPIRAL GALAXY | 15 | 5 | 2 | 2 | 1 | 1 | 2 | 15 |
| BINARY STAR | 30 | 10 | 1 | 2 | 1 | 2 | 2 | 25 |
| MANY MOONS | 20 | 8 | 2 | 2 | 0 | 1 | 2 | 20 |

In a belt zone the bodies lie thick in a band across it. Over the whole field the mock-up has 9 giants, 88 rocks, about 270 small rocks, 70 pieces of junk, 9 derelicts, 14 ship pieces, 30 canisters and about 350 loose things.

**Loot.** Space is where orange is (his, 2026-11-19: "orange is the reason to explore other worlds"): the space world's `max_rarity` is legendary; blue and purple are commoner than at home. Tables by look, counted by `tools/loot_census.gd`.

## 5b. What moves

His, 13:45: "I don't want all of space to be static but large parts of it are fine." So beside the bodies of tiles there are **loose things**: drifting rocks, debris off the junk and the derelicts, crates, canisters. They are not tiles and are never dug into.

- `space/loose.gd` (`Loose`): one node holds them all as data, as `Pickups` does: a place, a speed, a spin, a size, a weight. Where each begins comes from the seed (`SpaceField.loose`), most of them already drifting slowly.
- **They have inertia.** The ship knocks them away and is slowed by the heavy ones (speed is shared out by weight); they strike one another; they bounce off the bodies of tiles (`Game.is_solid`) and off the field's edge. Nothing slows them but a faint drag, so a struck rock sails a long way.
- **A blow breaks pieces off, it does not make the rock vanish (his, 2026-11-29 16:35, after flying the toy, where a hard blow simply removed the rock: "crashing into white rocks isn't fun. I would love them to break apart and smaller pieces move around and crash into stuff, or small chunks break off but the majority of the asteroid moves away from the ship like a ricochet").** So, for step 7: a loose rock struck hard splits into two to four smaller loose rocks that fly apart with the blow's speed shared among them, each able to strike and split again down to a least size, where it becomes ore or ice to pick up; a lighter blow knocks a chunk or two off and sends the rest away whole. Debris gives scrap and now and then a module the same way. The astronaut's beam cuts a piece off at a time. He can shove the small ones about; a big one shoves him. **To be looked at again with the guns of 6D** ("maybe we redo how white asteroids work when shot or bumped into"): a shot and a bump should break a rock by the one rule.
- **A crate or a canister** is taken by flying or floating into it.
- **Only those near are alive:** within about two screens of the ship or of an astronaut. The rest wait where they are.
- **No harm from a blow until 6D;** from then a fast one costs shield, and creatures are the other things that move.
- **Kept:** where they have drifted to, while the game runs; in the save only which are broken or taken. A game opened again has the rest back where the seed puts them.

## 6. Space flight

Its own model, not the planet's: `core/flight/space_model.gd` (`SpaceModel`, pure, one `step()` as `FlightModel` has). No gravity anywhere in the field.

- **The ship goes where the stick points.** The nose turns to the stick at once (the gyros' number), the engines push along the nose up to a top speed (first cut: about 560 px/s for a bare Anvil, near the speed of a low orbit today), and the boosters take off whatever speed is not along the nose: `grip`, from 0 (it slides as a real ship would) to 1 (it turns like a car). That is the fast change of direction.
- **Stop assist:** stick let go, the boosters bring it to rest: `brake`, px/s². A switch in the tuning panel, on by default.
- **What a ship's parts do here:** engines give the top speed and how fast it is reached; gyros the turn; tanks how long the engines burn. The boosters are every ship's, the same, and burn nothing. Engine fuel burns at the space rate the toy has today (0.4 of the air's).
- **Bumping a rock:** the ship's box against the tile data (`Game.is_solid`), a soft bounce; a loose thing is knocked away (section 5b). No damage until 6D. **A hard blow is a crash (his, 2026-11-29 21:05): thrown back spinning, out of control for about a second, then righted: step 4's "as built" has it.**
- **Docking assist, by a cord (changed 2026-11-29 15:36 on his word, after flying the toy: "We should do docking with a cord that comes from the ship and attaches to the asteroid. The landing doesn't look right when the asteroid is small. Like a docking umbilical"):** near a body a DOCK button. Pressed, the ship flies itself to rest a cord's length off the body's nearest side, pointing as it was, and a cord goes out from the hull and takes hold of the rock. Any fixed body can be docked on, small ones too. The cord is what the astronaut leaves and comes back by (6B): `core/flight/dock_pilot.gd` (`DockPilot`, pure, giving the same input a player's hands would, as `HopPilot` does). Any push of the stick takes the ship back.
- **The view is the player's to set (his, 15:36: "the ability to set the zoom size to the furthest away we get when leaving the planet, so the player can see more space"):** VIEW goes through AUTO (20% moving, closing in at rest), FAR (20% held, the view on leaving the planet) and WIDE (10%). It closes in when the astronaut is out, whatever is set.

**The toy comes first (step 1), as the launch toy did:** a scene of stars, the ship and dummy rocks that are not tiles, with every number above in its tuning panel, on touch and keyboard, for the free test ship and for any built ship. The feel is settled there, by him and the kids, before anything else is built on it.

## 7. Between a planet and space

His, 14:16 and 14:27: a ship may leave from any zone of the planet, "from the other side of the planet from the home base" too, and must find space there; and the change may be made "when we zoom out when flying deep enough into space ... so the planet is smaller and more appropriate for the zone. Whatever works better for performance."

- **Two views of one place.** The planet's flight view is as it is today: the planet at its real size, round, with its air and the space over it. In the field the same planet is a disc a fifth of that size. The change from one to the other is made where the two pictures can be the same picture: with the flight view pulled far back (the round planet view there is today), the planet on the screen is the size the disc is in the space view.
- **Up:** a ship that is ESCAPING (the flight scene already knows: at escape speed, heading out, clear of the air) for two seconds, or that passes `space_gate_px` (proposed 8,000 px up, for a ship that climbs slowly), leaves. The camera pulls back to the round view as it does now; at the far end of that pull the space scene opens: the ship beside the disc **on the side of the planet it left from**, going outward at its speed. Orbiting below the gate stays as it is.
- **Down:** flying into the disc's air opens the flight view, pulled far back, with the ship high **over the side it flew in on**, coming down, back from space: the re-entry the kids like. The view closes in as it descends. So the zone to land in is chosen by which side the ship comes from.
- **Which side is which:** an angle round the disc is the same angle round the planet (`StripMap`), so east of the disc is over the zone that is east on the round planet view.
- **Performance:** nothing new is asked of either scene. The flight view makes no chunks; the space scene has none to make near a disc (the 45 tiles kept clear).
- **Fuel** is the ship's own tank across all three scenes.
- **Out of fuel in space:** the boosters still steer and stop it; TOW BACK takes it to the ground it left, empty, as now.
- **A game closed in space** opens in space, the ship at rest where it was.

## 8. Out of the ship

- **EXIT** whenever the ship is at rest (docked or not). The astronaut is beside the hatch; the camera closes in to the digging view. **BOARD** within reach of the ship. The ship at rest is a recharge point and takes the pack, as a ship on the ground does.
- **The suit in space** (`Astronaut` where the world has no gravity; his, 13:45: "we can just use the pack to move with thrust in all directions when in space", down included, since nothing falls): he flies where the left stick points and stops when it is let go: the ship's rule, small. No jump, no step. The jetpack drains energy only while it pushes.
- **Energy:** the ship, glow crystals in the giants, and the trickle. No sunlight charge in space. At no energy he is drawn back to the hatch by the ship's drones: never stranded.
- **Digging** is the planet's: the same laser, gates, glints, scanner and pickups. A thrown pickup slows to rest (no gravity to bring it down) and is drawn in as now.
- **Fuel in space:** FUEL in the Constructor of a ship at rest, from ice in the ship's store. No hose, no fabricator.

## 9. Derelicts and ship pieces

Both are `Structures` placements in the space world, so the detector, the scan's glow, the map's marks and the hold are the code there is.

- **What a derelict is for (his, 2026-11-29 19:56): ship weapon upgrades, found only in space** (section 12). Until 6D makes weapons, its hold has the loot of section 5.
- **A derelict** is the loot wreck's kind: dug round (it lies part sunk in a rock, or free), its hold opens to a laser of a given colour and throws out what is in it. No inside to walk in.
- **A ship piece** freed in space is crated by the drones that ride in the ship and goes into **the ship's hold**; it reaches the fabricator when that ship next lands on a landing ground. The ship must be at rest within 40 tiles of it.
- Which pieces: the kit's kinds from the bag, as the planet's zones deal them. No new hull art in this milestone.

## 10. The moon

A second planet, small: `data/planets/moon.tres`, three zones of 608 tiles (1,824 round, half of home), its own seed drawn from the game's.

- **On foot:** gravity 400 (home is 700). **In flight:** weaker gravity, **no air**: no drag, no re-entry glow, no fuel clouds. Fuel there is ice.
- **Two new looks** (working names CRATERS and RILLES; each a skyline, a ground pattern and its dials), in the moon's own muted family.
- **What it holds:** ten sites a zone as home's outer zones have; a second loot wreck; **the orange laser, placed** (his, 2026-11-19: lasers are placed, not rolled). Legendary loot.
- **Per world:** ships standing, teleport pads, sites and what is dug each belong to a world. There is one fabricator and it follows the ship, to the moon too. No teleport between worlds.
- **Arriving and leaving** are section 7's, at the moon's disc (a radius of 70 tiles) in MANY MOONS: the side flown in on is the side come down over.

## 11. The map

- **In 6A, small:** the grid with each zone's name, the ship, home in the middle, the barrier. Opened by the planet-view button.
- **In 6C, whole:** the moon, every derelict and giant he has come near, a ship left at rest, and **a destination**: a tap on a zone, on home or on the moon, sets it; **AUTOPILOT** flies there along the clear lanes (`SpacePilot`, pure), offered every time, any push of the stick taking the ship back, as on a hop.

## 12. Fights (6D)

Laid out here to the depth 6A to 6C need; **re-specified after 6C is played, as 4D was.**

- **A fight toy first** in the space toy: one creature, the gun, the shield.
- **Who:** large versions of the planet's creatures (`CreatureBuilder` at three to four times the size), two kinds to begin: one that rams, one that spits slow bolts. By look; none in HOME ORBIT. A PEACEFUL switch turns them off.
- **The gun:** every ship has one. It fires by itself at what is ahead of the nose and in range. Weapon and shield modules (named since milestone 4, never generated) come into the loot and the Constructor.
- **Weapon upgrades are found only in space (his, 2026-11-29 19:56: "when we do ship weapons we should make upgrades to the ship weapons only found in space. Maybe thats what wrecks on asteroids are for").** So: no weapon module in a planet's ground or in a planet's wreck; the derelicts of section 9 are where they are (their holds, and the scrap round them), which gives the derelicts a purpose of their own beside the loot wreck's kind of hold. To settle when 6D is specified: whether shields are space-only too, and whether the moon counts as a planet for this.
- **Being hit:** the shield first, which comes back after a quiet spell; then fuel; and with the shield down a hit may knock a module off: it floats where it fell until fetched, and its slot is mended with resources. Nothing is destroyed. A ship with no fuel is towed.
- **What a win gives:** crystal, modules, a chance of orange.

## 13. Save, and resets

- **Save version 6:** the world in play; a file of edits a world (`edits_home.bin`, `edits_space.bin`, `edits_moon.bin`); each ship's world and where it stands or floats; the ship's hold; pickups a world. A version 5 save is read: its one table is home's.
- **No planet save is reset by this milestone.** Space and the moon are new worlds, each with its own fingerprint. If space's layout has to change after it has been played, only what was dug in space is set aside, and he is told first.

## 14. Build steps

Each ends in something to see or a test, is committed on its own, and `tools/check.sh` passes before it is called ready. Stills are the evidence; what was not seen is said.

**6A: the space scene and its flight**

1. **The space-flight toy.** `SpaceModel`, `DockPilot`, `space/space_toy.tscn`, a SPACE TOY button beside LAUNCH TOY. With dummy loose rocks to knock about, so the feel of a bump is settled here too. Check: `tests/test_space_model.gd` (it stops from top speed inside a stated distance; a full turn-about inside a stated time; the dock pilot ends at rest beside a rock for each of the eight ships); a smoke; stills. **Then Joey and the kids fly it and the numbers are set.** **Built 2026-11-29; not yet flown by anyone.** As built:
    - **The model** is `core/flight/space_model.gd` with `SpaceState`, `SpaceInput` and the dials in `core/defs/space_flight_def.gd` (`SpaceFlightDef`, `data/flight/space.tres`: the project's numbers are the script's defaults). The nose turns to the stick at `turn_rate` (9 rad/s); the engines push along the nose to `top_speed` times how far the stick is pushed (560 px/s, reached at `accel_base` 700 px/s²); the boosters take sideways speed off at `grip` (5 a second), brake backwards speed and any over what is asked for, and with the stick let go bring the ship to rest at `brake` (500 px/s²: from flat out, 0.9 s and 309 px). `stop_assist` off: it coasts. With an empty tank the boosters alone move it at 90 px/s.
    - **A ship's parts:** top speed and acceleration go with the square root of its thrust for weight against the free test ship's (never under 0.6 or over 1.5 of the dials); the turn with its gyro number; fuel burns at the launch toy's space rate. `SpaceFlightDef.for_ship`.
    - **One stick or two** (`one_stick`, on): one stick is the way and the speed. Off, the left stick only points and the right stick pushed up (or W, or the trigger) is the engines while held. **His to choose by flying both.**
    - **The docking assist** is `core/flight/dock_pilot.gd`: straight in toward the rock's nearest side at no more than `dock_speed` (260), to rest `dock_gap` off it (as first built: 6 px, then turned engines to the rock; see his word below). DOCK again, or any push of a stick, gives the ship back. It flies straight at its rock and does not steer round another rock in its way: it bumps it.
    - **The toy** is `space/space_toy.tscn` (`space_toy.gd`, `space_ship.gd`, `space_input_source.gd`, `toy_rocks.gd`), from SPACE TOY beside LAUNCH TOY in the digging game. One zone (12,288 px a side) with the barrier round it; the west half as thick as a belt, the east half sparse: it asks for 2 giants, 22 rocks and 84 small rocks that stay put (fewer where there is no room), 94 loose rocks that drift and 10 canisters. **None of them is tiles and all of `toy_rocks.gd` is thrown away at steps 3, 4 and 7.** A loose rock and the ship share their speed by weight; a blow over `loose_break` (330 px/s) breaks a loose rock open (a burst and a count: nothing drops yet). The view is 20% moving and 40% at rest. Docked, the toy's tank fills by itself. SHIP (N) goes through the free test Anvil and every ship standing in the game in play; the game's own fuel is not touched.
    - **Every dial is in the tuning panel** (T, F3, three fingers), saved to `user://space_flight_override.json`.
    - **Checks:** `tests/test_space_model.gd` (8 tests: top speed along the stick and half the stick for half; the stop inside its distance; a turn-about in two seconds or less and a right-angle turn that has shed the old speed in 0.8 s; an empty tank; a rock in the way; all eight ships within the dials' bounds; the assist bringing each of the eight to rest a cord's length off a rock from three starts, one of them flat out, in under 15 s without a hard knock). `tools/smoke_space.gd` (in `check.sh`). Stills: `debug_out/space_fly.png`, `space_knock.png`, `space_stop.png`, `space_docking.png`, `space_docked.png`, `space_toy_button.png` (`tools/shot_space.gd`).
    - **Flown by Joey on the Mac, 2026-11-29 15:36:** "Speed and controls seem great"; "it felt full and alive, but the zone did seem rather small. Not the size of an entire zone on a planet, but I could be wrong, and the flying might be influencing that." **Three changes on his word, built the same hour:** (1) **the cord:** `DockPilot` no longer turns the ship engines to the rock: it comes to rest `dock_gap` off the skin (90 px, was 6) as it points, then the scene's cord goes out in `cord_s` (0.45 s) to the nearest point of the rock's outline (`ToyRocks.skin_point`) and the ship is docked when it has hold; it reels in when the ship leaves. `dock_least` is 24 px (was 70), so every fixed rock can be docked on; `dock_range` 600. (2) **VIEW (Z)**, top right: AUTO, FAR, WIDE (`zoom_wide` 0.1); kept over a Restart. (3) **The zone's size is a dial,** `toy_zone_tiles` (768; read at Restart), with the rocks kept at their spacing, and the HUD says how long the zone takes to cross flat out (768 tiles: 22 s). **A planet's zone is 608 tiles across and takes 1 min 50 s on foot: a space zone is bigger and is crossed five times as fast, which is likely why it feels small. His to try 1,024 and 1,536 and say; the spec's 768 stands until he does.** Stills: `space_cord_small.png`, `space_docked.png`, `space_wide.png`.
    - **15:57: "the wide view is awesome and makes zone flying feel more vast"; but "when adjusting the size to 1200 the zone never changes".** Found and fixed: the toy read the dial as `SPACE.toy_zone_tiles`, through the const, and **GDScript works a const resource's property out once, when the script is compiled**: a Restart saw 768 whatever the panel said (shown by a run: the const read 768 while the same resource through a variable read 1,100). Every dial is now read through a variable (`_space`), with the trap written at its declaration. The launch toy has no such read. **The dial's own number is now 1,088** ("lets go to 1100"). Checked by a run that sets the dial, restarts and reads the field (1,100 gives 17,600 px; 1,536 gives 24,576); `smoke_space` now checks the field against the dial at start.
    - **16:14, on the Mac and the phone: the zone at 1,088 "works great"; "flying felt great with one stick" on the phone; but there "the two buttons on the top right wouldn't register a touch".** Found and reproduced under xvfb with a touch on VIEW: SHIP and VIEW were on a layer under the touch sticks, and the right stick's zone is the whole right of the screen. **Fixed:** the toy's three buttons are on a layer over the sticks (15, as BACK TO DIGGING is); and with one stick the right stick is put away, since it has nothing to do. After the fix the same touch changes VIEW once. **The real space scene (step 4) must put its buttons over the sticks too.** One stick stays the default; stop assist, speed, grip and the knock stand as built.
    - **16:35: "Docking cord works great. Crashing into white rocks isn't fun"** (the toy's loose rocks, drawn grey-white): he wants them to break into pieces that move on, or to shed chunks and ricochet; "we can work on that later". Nothing changed in the toy; it is written into section 5b for step 7. **Step 1 is closed on his word: speed, controls, one stick, the cord, the WIDE view and a zone of 1,088 tiles are settled.**
    - **Not seen or not run:** the buttons' fix on a real phone; nothing on a device, no touch; no still at a phone's view (`--view-h` fails on the assistant's shell at present, for `shot_surface.gd` too); SHIP with a built ship (the checks have none standing); two loose rocks striking each other; the two-stick setting.
2. **Worlds in `Game`** and save version 6. Check: home's fingerprint unchanged; a version 5 save read; a smoke that goes to another world and back in one run with nothing carried over. **Built 2026-11-29.** As built:
    - **`Game.world`** (`&"home"` to begin) and `core/world/world_state.gd` (`WorldState`). `Game.planet`, `world_seed`, `edits`, `loot`, `glow` and `nests` are the world in play's, so nothing that reads them changed; the worlds not in play wait in `Game._worlds` as they were left. `Game.use_world(id)` swaps them; a world never been to is made from `data/planets/<id>.tres` and `Game.world_seed_of(id)` (worked out of the game's seed and the world's name). `Game.game_seed()` is the slot's seed whichever world is in play. `loot` is not kept: it is made anew from the world and its seed.
    - **The way between worlds is Save's:** `Save.keep_scene()` (the players' places, what they carry, what lies on the ground, taken from the running scene), the scene closed, `Save.use_world(id)` (the swap, the world's art thrown away and made again, the players and pickups readied for the new scene), the new scene opened. `Save.go_to_world(id, scene)` does all four from a running scene, closing it between frames. **A player keeps what he carries and wears; his place is a world's:** he comes back to where he stood, and in a world new to him begins where that world begins.
    - **Save version 6.** A version 5 save is read as it is: its world is home and it has no other. Home's things stay where they always were in `meta.json` (`seed`, `planet`, `gen`, `ground`, `nests`, the players' `x` and `y` are his place on home whichever world is in play), and **home's edits stay in `edits.bin`** (a departure from section 13's `edits_home.bin`: no file of an old save has to be moved). Added: `world` (the one in play) and `worlds` (each other world: its planet, seed, fingerprint, the players' places there, its pickups, its nests), and a file `edits_<world>.bin` each. **A game saved in another world opens in it.** A world whose fingerprint no longer matches is set aside by itself (`edits_<world>.stale.bin`); the rest of the save loads.
    - **Left for step 16, as section 10 has it:** the ships, the pads, the fabricator, the sections and the stores are still the game's and not a world's. Until then a ship parked on home would be taken for standing wherever the dig scene is opened; nothing in play opens it anywhere but home yet.
    - **Checks:** `tests/test_planets.gd` still holds home's fingerprint; `test_save_io.gd` (19 tests: a version 5 save migrates; other worlds' edits round trip; one world set aside; a wipe leaves no file); `tools/smoke_worlds.gd` (in `check.sh`), with the planet of milestones 1 to 4 standing in for a second world: a tile dug and pickups left on each, ore carried across, saved in the other world, back to home with all of it as left and nothing of the other; then left, opened again from the save in the world it was saved in, both whole. `check.sh` is now run in five parts on the assistant's shell (split also at `# The worlds of a game`).
    - **Not run:** one of Joey's own saves (version 5) opened by this build: the migration is tested on a made-up one, and the slots', ships', base's and join's smokes all save and load at version 6. `Save.go_to_world` itself (it needs a real change of scene; the smoke does its four moves by hand).
3. **`SpaceDef`, `SpaceField`, `SpaceZones`,** the sampler's space branch. Check: tests of the four rules and that the same seed gives the same field; `tools/space_map.gd` writes a picture of the whole field; the time to make it printed. **Built 2026-11-29; the picture waits for Joey's eye, and the counts are his to settle by it.** As built:
    - **The data.** `core/defs/space_def.gd` (`SpaceDef`: the zone's size, the cells, the barrier's thickness, the lane's width, what is kept clear, the sizes), `space_cell_def.gd` (`SpaceCellDef`: a cell's place in the grid, its look, and its planet, disc and air if it has one) and `space_look_def.gd` (`SpaceLookDef`: a look's name and its counts; its background is step 5's). `data/space_looks/*.tres` (six) and `data/planets/space.tres`: a `PlanetDef` with `space` set (new on `PlanetDef`), gravity 0, no zones of a planet's sort. **The field's north-west corner is the world's cell (0, 0)**; it is 3,264 tiles a side; the ring is 136 chunks (a zone wider), the depth 102.
    - **`SpaceZones`** (`core/world/space_zones.gd`, pure, in tiles): `of`, `rect`, `middle`, `look`, `title`, `beside`, `barred`, `across`, `border_share`. A zone is an index into `SpaceDef.cells`. A side on the barrier does not fade: there is nothing to fade to.
    - **`SpaceField`** (`core/world/space_field.gd`, pure, one a world, cached and shared as `Structures` is): `bodies`, `discs`, `lanes`, `canisters`, `loose` (where each loose thing begins: step 7 makes them move), and `asked` and `placed` a zone. **A body's shape is worked out, not stored:** a rock is an outline by angle round its middle, junk one to three plates. The field for a seed is made in **17 ms** on the assistant's shell.
    - **The counts are section 5's table doubled** (1,088 against 768 is twice the room). Over the field: 680 small rocks, 176 rocks, 18 giants, 140 pieces of junk, 18 derelicts, 28 ship pieces, 60 canisters, 710 loose things; every one finds room, for the five seeds tried. **Doubling also doubles the ship pieces (28), the derelicts (18) and the giants (18): his to say.** A zone's fixed things and loose things, beside the toy he called "full and alive" (216 and 188 at this size): THE BELT 236 and 140; SHIP GRAVEYARD 114 and 100; HOME ORBIT 98 and 80; BINARY STAR 92 and 50; MANY MOONS 66 and 40; SPIRAL GALAXY 52 and 30. **So only the belt is as full as the toy was.**
    - **The four rules as built.** (1) 4 tiles of open space between any two bodies' reaches. (2) **One lane through each row of zones and one through each column, each from barrier to barrier** (six in all, so two cross in every zone): it keeps to a line about a fifth of the way into its zones, or four fifths, wanders up to 19 tiles from it, is 12 tiles wide, and goes round a planet's air. (3) Nothing fixed within 45 tiles of a planet's air. (4) A body lies wholly in its zone, 2 tiles clear of the border, and clear of the barrier (3 tiles thick). In a belt, eight rocks in ten lie in a band through the zone's middle, three tenths of the zone wide, at an angle by the seed.
    - **The planets:** home's disc is 110 tiles in radius with 35 of air (a fifth of the flight view's 2,800 px); the moon's 70 with 20. **The moon has no air: its 20 is only the ring that is the way in, the assistant's number.**
    - **The generator.** `PlanetDef.space` set, `WorldGen.Sampler` makes no ground and places nothing (`Structures.none`); `Sampler.space_tile` is the whole of it; `WorldGen.gen_chunk` gives back an empty chunk at once where no body reaches, and `WorldGen.is_empty_space` says so beforehand (for step 4: such a chunk is never made). **1,677 of the field's 10,404 chunks have a body in them; one is made in about 1 ms (the worst 2.2 ms) against the planet's 45 ms;** 1.7% of the field's tiles are solid.
    - **What a body is made of is a first cut, look by look the same: step 11 settles it.** Junk is scrap. One small rock in three is ice right through; of the rest half are flecked with ore. A rock is rock with veins of ore and lenses of ice. A giant has caves and worm tunnels that widen with depth (the widest break out through the skin as mouths), glow crystals on their walls, and from 24 tiles in a core of hard rock with crystal. The planet's own noise dials are used as they are.
    - **Scrap is a new tile** (`WorldGen.Tile.SCRAP`, 12; `data/tiles/scrap.tres`: soft, tier 1, drops nothing yet; a fill of plates and rivets, `TileAtlasBuilder.Fill.PLATE`). The atlas has a row more a block (`BLOCK` 13). **Home's fingerprint is unchanged (its test holds) and a still of home's surface is as it was; no save is reset.**
    - **A derelict is only its room** (30 by 12 tiles, lying or standing): no tiles, until step 12 puts a hull there. **A ship piece is the lump of rock it lies in** (14 to 22 tiles): the piece itself is step 12's.
    - **Space's fingerprint** covers every body, the dials and a chunk of each kind; it is `383b40517ec9` for seed 1 as the counts stand. **It is not held by a test yet: hold it when the counts are settled, before step 4 lets anything be dug there.**
    - **Checks:** `tests/test_space_field.gd` (11 tests, seeds 1, 2 and 99): the grid is section 4's, no look beside itself, home in the middle, the moon in the north-east; the fade; the same seed gives the same field and another seed another; every look gets what it asks for and every body is within its size; rule 1 by every pair's reach and, for two zones, cell by cell with corners counted; rule 2 by every cell of every lane, 7 tiles either side, from barrier to barrier; rule 3 by every body and by rings of cells out from each planet; rule 4 by every body's box; the belt's band; the generator (each kind's tiles, a chunk told as empty is all AIR, nothing outside the field). `tools/check.sh` passes in five parts.
    - **The picture:** `tools/space_map.gd -- --seed=1` writes `debug_out/space_map_1.png` (one px a tile; every tile asked of `WorldGen.gen_chunk`), the same at half size, each zone cut out (`space_zone_<col>_<row>_1.png`) and the first giant at 4 px a tile (`space_giant_1.png`); `--list` prints the counts for several seeds.
    - **Not seen or not run:** nothing of this is in the game yet: no scene opens space, so no rock has been drawn by the game's chunks, flown past or dug (step 4). A scrap tile has been seen only in a dump of the atlas, never in a chunk. `Sampler.surface_y` answers row 0 for space, which means nothing there: step 4 must not lean on it (`ChunkManager._top_row`). Not run on the Mac or a device.
4. **The space scene:** chunks only where a body is, the ship among real rocks, the bump, the camera, the barrier. Check: a smoke that flies the belt at top speed and prints the worst frame and the chunks alive; stills. **Built 2026-11-29 (on his word after step 3's picture: "This looks great! Im excited to test it. Lets continue"); not yet flown by anyone.** As built:
    - **The scene** is `space/space.tscn` (`space.gd`): the stars, `SpaceFieldView` (the barrier and the planets' discs), the digging world's own `ChunkManager`, the toy's `SpaceShip`, a camera, the touch sticks, the tuning panel and BACK TO DIGGING. The flight is the toy's, dial for dial (`data/flight/space.tres`, the same saved numbers: `SpaceFlightDef.stock`, which the toy now uses too). VIEW (Z) and SHIP (N) as in the toy, on the layer over the sticks.
    - **The way in, until the join (step 6): a SPACE button** beside SPACE TOY in the digging game (`SceneSwitch.world`: it saves, then `Save.go_to_world`), and BACK TO DIGGING the same way home. **The ship begins north of home's disc**, 12 tiles beyond what is kept clear. **Its tank fills by itself at rest** (the toy's stand-in, until the game's fuel comes with the join). **Nothing is saved from space yet:** no astronaut is out, so `Save` writes nothing there; a game closed in space opens on home as it was when SPACE was pressed. After a visit the slot's save holds an entry for space (its seed and fingerprint, no edits): if the counts change later that entry is set aside by itself, with nothing lost.
    - **Chunks only where a body is:** `ChunkManager` skips every chunk of space no body reaches into and that has no changed tile (`_empty_space`; `SpaceField.touches` asks each rock by its outline toward the chunk, `Body.may_reach`), and `is_ready_at` calls such a chunk ready. Of the field's 10,404 chunks 1,477 are ever made. In space a chunk has no backdrop behind it (`Sampler.surface_h` is the bottom of the world there: all of space is "above ground") and nothing grows on a rock or hangs from one (`Chunk._draw_cell`). `ArtProvider` builds no ship's art in space.
    - **The bump:** `core/flight/space_bump.gd` (`SpaceBump`, pure): the hull as three balls in a row along whichever of its length and width is the longer, against `Game.is_solid` and the barrier; the model's soft bounce (`bounce` 0.3) is unchanged. **A true box was tried and taken out:** its corners caught and a ship leaning on a rock could not turn away. The price: a square corner of a hull's picture can lie a few px over a rock's edge (seen in `field_belt_rest.png`). Where no body is near, only the barrier is asked about.
    - **The camera** is the toy's: AUTO (40% at rest, 20% moving), FAR, WIDE (10%). **The barrier** is drawn on every side of a zone with no zone beyond it and holds the hull by whatever part of it is nearest. **A planet's disc is drawn and nothing more: a ship flies through it** (step 6).
    - **Measured by the smoke on the assistant's shell, headless (no drawing):** THE BELT's band flown end to end with the stick held flat out, steering round what is in the way: 28 s, 6 knocks; a tick 1.2 ms on average, the longest 6.3 ms; at most 49 chunks alive and 21 waiting at FAR; the slowest chunk 0.85 ms to draw. At WIDE in the middle of the belt 64 chunks are alive (29 at FAR), 11 of them with no tile in them (a rock's outline taken at its widest, or only a chunk's apron). **So section 15's worry about chunks keeping up is answered for this machine, not for a phone.**
    - **Checks:** `tests/test_space_bump.gd` (5 tests: a ball and a hull against a block of tiles and the barrier; through `SpaceModel`, a ship flat out into a rock stops at its face, is never inside it, and slides along it). `tools/smoke_field.gd` (in `check.sh`): in by the real SPACE button (**`Save.go_to_world` run for the first time, both ways**); the ship north of home; the belt as above with the ship's middle never in a solid tile; every cell of every live chunk drawn if and only if the world has a tile there, and no chunk of empty space alive; a rock rammed flat out (one knock, the ship at rest outside it); the barrier; WIDE; BACK TO DIGGING with home as it was left and the astronaut where he stood. `check.sh` passes in five parts.
    - **Stills** (`tools/shot_field.gd`, 1920 by 1080): `debug_out/field_start.png`, `field_belt_far.png`, `field_belt_wide.png`, `field_belt_rest.png`, `field_bump.png`, `field_giant.png`, `field_barrier.png`, and `field_button.png` (the digging game with SPACE).
    - **Seen in the stills, his to judge:** rocks are the dig world's tiles, dim with a bright edge, where the toy's were plain outlines: at FAR and WIDE they read as shapes, but ore and ice cannot be told apart there. Space is emptier than the toy: there are no loose rocks or canisters yet (step 7), and outside the belt a screen at FAR often holds one or two things. A giant's caves show the stars through them.
    - **Flown by Joey, Mac and phone, 2026-11-29 19:56:** "Far and wide rocks look fine. Bump is good. It felt very empty. Frame rate on the phone stayed at 60 fps in wide." **Settled: tile rocks at FAR and WIDE, the bump (three balls), and section 15's two worries (chunks keeping up on a phone; whether tile rocks read at the far view).** **Open: it is too empty.** What there is to do about it: loose things (step 7: 710 of them, none in the scene yet), canisters, and the counts themselves (only THE BELT is as full of fixed rocks as the toy was; nothing is dug in space yet, so the counts can still change freely). His to choose.
    - **The field made fuller on his word (20:15), one commit, `check.sh` passes in five parts:** "there was very little to see and explore and I didn't see any of the giant areas to eventually dig at ... one stretch on the left side of the home planet where I flew for 14 seconds in wide view and saw no rocks at all. That is way too long. I would add more clusters of asteroids around larger asteroids in the middle of the cluster. Like mini islands to sail to." Built:
        - **Islands** (`SpaceLookDef.islands`; `SpaceField._place_island`): a big rock (20 to 30 tiles) at the heart, 2 to 4 rocks and 7 to 12 small rocks round it within 55 tiles of its skin. Each is put, of 24 places tried, where it is furthest from every other island and planet, so they spread. **A giant is the heart of an island too** (4 to 7 rocks, 12 to 20 small rocks, within 95 tiles). 16 islands a zone (14 in SPIRAL GALAXY and MANY MOONS, 8 in THE BELT, which has its band besides). The rocks and small rocks of step 3's table are still there, between the islands.
        - **A fifth rule: no long stretch is empty.** After the islands, every box of 360 by 128 tiles (either way up, on a grid of 80) that has nothing fixed in it and no planet is given a rock with small ones round it (`SpaceDef.sight_box`; 13 such for seed 1). `tests/test_space_field.gd` holds it for eight seeds with a bigger box, 440 by 169: a WIDE screen and four seconds of flight. **So flying straight, a WIDE screen is never empty for more than 4 s** (it was 14).
        - **HOME ORBIT has a giant now** (one, the assistant's choice on his "I didn't see any of the giant areas": something to dig at near home). The field has 19.
        - **A lane is 24 tiles wide, not 12** (the assistant's, found while flying the fuller belt: the free test Anvil is 17 tiles across and the longest hull 24 long; a lane of 12 between islands would not pass them).
        - **Over the field now, seed 1:** 3,191 bodies (it was 1,060): 2,190 small rocks, 796 rocks, 19 giants, 140 junk, 18 derelicts' rooms, 28 ship pieces; 154 islands. A zone has about 350 fixed things (the toy he called "full and alive": 216). Made in 62 ms (17); 3,420 of 10,404 chunks have a body (1,477); 2.6% of the tiles are solid (1.7%).
        - **The smoke in the fuller belt:** 33 s to thread the band, 8 knocks; a tick 0.56 ms on average (the script's own looking ahead taken out), the longest 8.5 ms; at most 51 chunks alive at FAR, 75 at WIDE in the middle of the belt (64 before). `space.gd` now remembers what `Game.is_solid` answered (a ship leaning on a rock asked the generator about the same tiles every tick: 3.9 ms a tick; forgotten when a tile changes).
        - **Space's fingerprint changed** (it is not held yet). His slot's entry for space, if he saved after a visit, no longer matches and is set aside by itself: it held nothing. **No save is reset.**
        - **Not seen or not run:** not flown by anyone; the frame rate on the phone with three times the rocks (it was 60 at WIDE before); whether it is now too full to fly through in the belt.
    - **Flown again, 20:46: "this was a lot better. I noticed 13 or 14 large body asteroids as I flew around the edges. That seems ok. My instincts say each zone should have at least 2 large bodies with a lot of smaller clustered around to explore, as it seems like some zones have zero."** So: **every zone has at least two giants** (SHIP GRAVEYARD had none and HOME ORBIT one: both have two now; a test holds two a zone). 24 over the field. The graveyard's are where its derelicts can lie at step 12 (his "wrecks on asteroids"). `check.sh` passes in five parts; not flown since.
    - **21:05, on the phone: "in space the FPS was always 60"** (with the fuller field). **And of the bump: "there should be more bounce with the ship hitting asteroids. It isn't very fun or interesting now, and I don't like that if I hit an asteroid the ship just stops. There should be more of a crash and dramatic recovery needed ... Maybe some animation as well."** Built (one commit, `check.sh` passes in five parts, stills seen, **not flown**):
        - **A crash** (`SpaceModel`, pure; the toy has it too, since it flies the same model): a blow of `crash_speed` (200 px/s) or harder into anything fixed, the barrier too, throws the ship back at `crash_bounce` (0.85) of the speed it struck with, spinning (`crash_spin`, 9 rad/s at top speed; the way a glancing blow would turn it), and for `tumble_least` to `tumble_most` seconds (0.45 to 1.1, by how hard) nothing flies it: the stick and the engines do nothing, it drifts and turns, and may strike something else and be thrown again. For the last third of that the boosters right it; then the stick has it again. Flat out, it is thrown back about 400 px. **A lighter bump is as before but springier** (`bounce` 0.4, was 0.3). No damage (that is 6D's).
        - **What it looks like** (`space/crash_fx.gd`, the scene only): a flash where the hull struck, sparks thrown back off the rock, chips of rock tumbling away; the camera is shaken (7 screen px at most, dying away in under half a second); the hull flickers and its engines are out while it tumbles; every booster fires as it rights itself; the HUD's line reads CRASH! THE BOOSTERS ARE RIGHTING HER. **No sound: the game has none in space yet.**
        - **All six numbers are in the tuning panel** (group "A crash"), his and the kids' to set by flying. `crash_speed` 0 turns crashes off.
        - **Checks:** `tests/test_space_model.gd` (two more tests: thrown back at over four fifths of its speed, tumbling the longest time, the stick doing nothing until it is righted and then having it again; a blow under the crash speed is only a bump; a glancing blow from either side spins it either way). `smoke_field`: a rock rammed flat out is a crash, the ship thrown well back, righted and at rest; the barrier the same. Stills: `field_crash.png`, `field_crash_tumble.png`.
        - **Not seen or not run:** how it feels, which is the whole point of it; it moving (a still shows one frame); whether 1.1 s without the stick is fun or a punishment; the docking assist after this change beyond its own tests (it flies under the crash speed). **Seen in a still and left:** a hairline between two chunks across a big rock at a zoom between FAR and AUTO's rest.
    - **21:38, flown: "I like this a lot, but it happens a little too much. We should tone it down a little and only let the spin and loss of control happen for head on collisions, or fast collisions that happen close to head on. For side swipes and other hits to the sides of the ship lets show the reaction and move the ship a little so it has a bounce effect, but no spin or loss of control. When I flew through a couple rocks during the test I was bouncing around like crazy and spinning out a lot."** Built (one commit, `check.sh` passes in five parts, **not flown**): **a crash is now a hard blow on the nose only:** `crash_speed` or harder, and the rock within `crash_angle` (40 degrees) either side of where the nose points. A hard blow anywhere else is bounced off at `side_bounce` (0.6: more than a light bump's 0.4) with the ship still flown and pointing as it was. **A ship already tumbling is not thrown again** by what it drifts into: it comes off softly and the tumble runs out as it was going to (this was the "bouncing around like crazy"). In the scene a blow that is no crash but 120 px/s or harder throws a few sparks and a chip or two and shakes the camera a little: no flash. `tests/test_space_model.gd` has a test of it (nine headings from nose on to tail first; a second blow while tumbling). The two new numbers are in the tuning panel.
    - **Not seen or not run (as written before he flew it):** nobody has flown it; nothing on the Mac or a device, no touch; no still at a phone's view; SHIP with a built ship (the checks have none standing); the frame time with drawing, on any machine that matters; what was dug in space (nothing can dig there yet).
    - **Space's fingerprint is still not held by a test:** nothing can be dug in space until step 10; hold it then.
5. **Looks:** six backgrounds, the fade, the zone's name, the small map. Check: stills of each and of a border. **Built 2026-11-29 (on his word "that is great. lets continue", 21:48); not yet seen by him.** As built:
    - **The backgrounds** are `space/space_backdrop.gd` (`SpaceBackdrop`), drawn in code over the stars and under everything of the world, in the game's own blues: HOME ORBIT plain stars; THE BELT a ringed giant with bands of cloud; SHIP GRAVEYARD a nebula of soft blobs with seven small old hulls in it; SPIRAL GALAXY a two-armed spiral; BINARY STAR two suns with their glow and a thread of gas between; MANY MOONS seven small moons. **Dimmer than a planet of the field, so the far giant is not taken for somewhere to fly to.** A picture slides a little against the ship (0.09 canvas px a tile: 49 px over half a zone) and comes in from the side its zone lies on.
    - **The fade** is `SpaceZones.shares` (pure, tested): the zone the ship is in is whole; a zone next door fades in over the last 64 tiles before its border and is whole on it, so on either side of a border both are whole and nothing jumps. Near a corner both zones beside it show. Nothing fades in from the barrier.
    - **The zone's name** crosses the screen from right to left in 3.2 s on entering a zone (fast in, slow across the middle, fast out), and on arriving in space.
    - **The small map** is `space/space_chart.gd` (`SpaceChart`): MAP (M), a third button under VIEW, on the layer over the sticks: the grid with each zone's name, the zone the ship is in lit, the barrier in violet on every side with no zone beyond, home and the moon as discs with their names, the ship as a beating yellow arrow the way it points with YOU over it. A tap anywhere, or M, shuts it; the ship flies on under it. **Section 11 has it opened by the planet-view button: that button is the touch layer's and is put away in space, so it is a button of its own.**
    - **Checks:** `tests/test_space_field.gd` (a test of the fade: whole in the middle, half at 32 tiles, both whole on either side of a border, none from the barrier, two at a corner). `smoke_field`: the name on arriving and in THE BELT, the zone's own background showing, the map opened and shut. `check.sh` passes in five parts. Stills (`tools/shot_looks.gd`): `debug_out/look_<id>.png` for the six looks (each with its name crossing), `look_border.png` and `look_border_in.png` (THE BELT and SPIRAL GALAXY on their border, and 32 tiles in), `look_map.png`.
    - **Not seen or not run:** by him; anything moving (the name's crossing, the fade as it is flown through, the pictures sliding); on a device; the map on a phone (its names are 6 px type, as the dig map's). **His to say:** the six pictures themselves and how bright they are; whether the name should cross or stand; the working names of the looks.
6. **The join:** the disc, up and down by the far view, the side kept, the tow, a game closed in space. Check: a test that a ship leaving over each of the planet's six zones comes out on that side of the disc and one flying in from each of eight sides comes down over the zone on that side; a smoke that leaves home, crosses a zone and re-enters with its fuel; stills of the two pictures at the change, side by side.
7. **Loose things** (section 5b): drifting rocks, debris, crates and canisters; the bump, the breaking into smaller pieces that fly on and strike other things, the scoop. Check: tests (speed shared by weight; one comes to rest against a body and not inside it; the same seed gives the same ones); a smoke that rams one into a rock and takes what it drops; stills.
8. **Playtest 6A:** up from home, three zones crossed, things knocked about and something scooped, home by re-entry.

**6B: docking and the spacewalk**

9. **The suit with no gravity,** pickups that come to rest, the pull back to the hatch. Check: tests; a smoke; a still.
10. **EXIT, BOARD, DOCK on real bodies,** the ship as a recharge point. Check: a smoke that docks, gets out, cuts a tile, takes what it drops and boards; stills.
11. **What rocks hold:** materials by look, caves and crystals in giants, depth into the body, the tables. Check: the census by look; stills inside a giant.
12. **Derelicts and ship pieces,** the hold, the ship's hold to the fabricator. Check: tests; a smoke that opens a derelict and brings a piece home; stills.
13. **FUEL from ice at a ship at rest.** Check: a test; a still.
14. **Tuning, then playtest 6B.**

**6C: the moon and the map**

15. **The moon as a world:** its planet file, two looks, its flight numbers. Check: its fingerprint held by a test; stills of both looks and of a landing ground.
16. **Per-world ships, pads and sites;** the fabricator follows to the moon. Check: tests; a smoke.
17. **Space to the moon and back.** Check: a smoke that lands there and leaves; stills.
18. **What the moon holds:** its sites, its wreck, the orange laser. Check: `tools/sites_map.gd --planet=moon`; the census.
19. **The whole map, a destination, AUTOPILOT.** Check: `tests/test_space_pilot.gd` (from each zone to each other, for the eight ships, it arrives or says beforehand that the tank will not reach); stills.
20. **Playtest 6C,** and the bible's question.

**6D: fights** (steps to be re-specified after 6C)

21. The fight toy. 22. Shield and weapon modules. 23. Damage, a module knocked off and fetched, mending. 24. Creatures by look, what they drop, PEACEFUL. 25. Playtest, and the milestone's gate.

## 15. Not known until built

- **Whether chunks keep up with a ship at top speed on a phone.** A chunk takes 45 ms to make and about 4.5 ms to draw on the assistant's shell, one drawn a tick; at 560 px/s the ship needs about seven new ones a second in the belt. The space generator should be far cheaper than the planet's. If it is not enough: far rocks drawn as plain outlines and tiles made only near a slow ship. Step 4 measures it.
- **Whether tile rocks read at the 20% view on a phone,** where a tile is about a millimetre.
- **Whether the dock pilot copes with a ragged rock.** Step 1 tries it on dummy rocks only.
- **How flying the suit with no gravity feels on touch.** Nobody has tried it.
- **Whether 1,088 tiles a zone is right** (768 felt small to him in the toy): nine zones of it are twice the tiles to make and to save.
- **How long a change of world takes** (the world's pictures are made again: `ArtProvider.forget_world`, `ensure_world`); never timed on a phone.
- **Whether a slow ship can leave at all:** the gate height is the fallback, untried.
- **Whether the change at the far view reads as one move** or as a cut: the planet is the same size in both pictures, but the stars, the ship's size on the screen and the loose things are not the same. Step 6's side-by-side stills, then his eye.
- **Whether the kids find their way home** with the small map of 6A.

## 16. Assumed in the draft: agreed with the spec as a whole, 2026-11-29 14:35

1. **Agreed 13:45.** Asteroids, and everything else made of tiles, do not drift or turn; loose things do (17).
2. **One scene for flying and for the spacewalk.** EXIT works wherever the ship is at rest; DOCK is only the autopilot that parks it and puts out the cord (his, 15:36). Small and giant rocks are handled the same way, so there is no separate "land on a big one".
3. **The field is a box with a barrier round it (his, 14:27), not a ring;** the grid is data so cells can be added with a later planet; **a zone is 1,088 tiles** (his, 15:57; flown and confirmed 16:14).
4. **Agreed 14:27: home in the middle.** Still to confirm: the six looks and their names, where each lies, the moon in the north-east corner.
5. **Leaving the planet** by escaping, or past 8,000 px, and coming out beside its disc on the side left from; **coming home is a re-entry** over the side flown in on; the change made at the far view (his, 14:27).
6. **Space flight:** the stick is the direction, the ship stops when it is let go, the boosters burn no fuel, engines set the top speed. No damage from bumping a rock until 6D.
7. **The suit in space** flies where the stick points, any way (his, 13:45), and stops when it is let go; no sunlight charge; drawn back to the hatch at no energy.
8. **Derelicts are loot wrecks:** a hold that opens, no inside to walk in.
9. **A ship piece found in space rides in the ship's hold** and reaches the fabricator at the next landing on a landing ground.
10. **Orange loot starts in space; the orange laser is placed on the moon.**
11. **The moon:** three zones, gravity 400, no air, two new looks; one fabricator that follows the ship there; no teleport between worlds.
12. **Only the moon in this milestone;** a third planet later.
13. **Fights:** the gun fires by itself at what is ahead; two kinds of creature; HOME ORBIT is always safe; a PEACEFUL switch; 6D is specified again after 6C.
14. **No creatures on or in asteroids** in this milestone.
15. **A game closed in space opens in space.**
16. **The order of section 14,** with the flight toy first and the small map in 6A.
17. **Loose things** (section 5b): not tiles, never dug into; knocked about with inertia, broken open by a hard blow or the beam; only those near are alive; where they drifted to is not saved.
18. **The counts of section 5,** as the mock-up shows them.
19. **A planet in the field is a disc a fifth of its size,** with its zone's ordinary space round it.
