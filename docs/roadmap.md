# Sky-Fire — Roadmap

Written 2026-11-14, at the end of building milestone 1. One page: every milestone, what is in
it, what exists, and what is still only a design. Update it when a milestone closes.

- **The complete plan** is `design-bible.md` section 15: nine milestones, each ending in a
  fun question for the testers.
- **The detailed build plan** is one technical spec per milestone. Only milestone 1 has one
  (`tech-spec-m1.md`). Each later spec gets written just before that milestone is built.
- **Day-to-day state** is `../HANDOFF.md`.

## Where we are

**2026-12-01: milestone 6 is at step 13 of 25 (FUEL from ice in space; 6B; derelicts are buried in asteroids since the same day).** The next paragraph is the state of 2026-11-29.

**2026-11-29: milestone 5 is built and played (closed on Joey's word, 2026-11-26). Milestone 6 (space) has its spec, `tech-spec-m6.md`, agreed the same day, and its first step built: a space-flight toy.** The paragraph below is the state of 2026-11-22.

**Milestone 4 is built and its fun gate passed on Joey's word (2026-11-21: the kids "loved the searching for parts and building ships, the drones and all"; "I think so, we could test more but Id rather have more to test"). Milestone 5's spec is agreed (`tech-spec-m5.md`, Joey, 2026-11-22: 25 steps, one reset at step 23; nothing built).** Milestone 1 is fully built and its fun gate is passed (2026-11-14). One check is still open: the iPad, which Joey will run after the flight milestone. Milestone 2 is closed (2026-11-17): the kids "loved flying" and "really like landing and taking off"; what was carried forward is listed with its exit checks in `../HANDOFF.md`. Milestone 3 is being built to `tech-spec-m3.md` (agreed 2026-11-18).

| Milestone 1 exit check | State |
| --- | --- |
| Fun gate: the 8 and 9 year old testers dig for 10 minutes unprompted | **Passed 2026-11-14.** Joey: the 10 minute dig session "was great. My son and daughter loved it" |
| iPhone | Played 2026-11-13 and 14: digging, ship parts, new jetpack controls all good |
| iPad | Not run; Joey will test it after the flight milestone |
| 60 fps on the oldest test iPhone, no chunk-border spikes | Not measured |
| Kill the app mid-dig, relaunch: tunnels and position restored | **Passed on the iPhone 2026-11-14** |
| Same seed gives the same world on Mac and iOS | Matched on iPhone at step 9; not rechecked since |

## The nine milestones

| # | Milestone | What it adds | Built | Tech spec |
| --- | --- | --- | --- | --- |
| 1 | Dig toy | Diggable wrap-around planet, astronaut, laser, touch controls, save, tuning panel | All of it | Yes |
| 2 | Launch toy | Separate scene: one ship, thrust, trajectory line, round planet from space, landing | All of it; closed 2026-11-17 | Yes (`tech-spec-m2.md`) |
| 3 | Loot | Components in five rarities, pickups, pack, suit upgrades, depth gates, first hostile creature | A few pieces early (below); steps 1 to 10 of 11, with the hardness ladder, the scanner pulse and seven kinds of cave creature added on the way (2026-11-18); the playtest passed the fun gate 2026-11-19; loot rates and glow crystals are still to tune | Yes (`tech-spec-m3.md`) |
| 4 | Wrecks and Constructor | In four parts (spec section 1): 4A loot pace, 4B drones and rebuilding the crashed ship, 4C modules, the Constructor and its three gauges, 4D buried sites (a loot wreck, a repairable pod, big parts). The walkable interior, multi-cell modules and adjacency links are left for later | One slice early (below) | Yes (`tech-spec-m4.md`, agreed 2026-11-19; 4A to 4C built). Part 4D is respecified in `tech-spec-m4d.md` (agreed 2026-11-20; steps 1 to 6 of 17 are built: crates, the fabricator's machine, its screen, the build in beams (played by Joey: "fantastic") generators, the dig map, and the hull sheets redrawn (version 5, accepted); free placing has begun: free placing is built: parts are arranged on the fabricator's grid, built, flown and saved, with a test set of extra parts until the sites bring real ones; parts may overlap by up to half and lie in layers (2026-11-21); and be flipped top to bottom as well as left to right; noted for later: a store of completed ship blueprints (Joey), to lay out a collected ship in one press; the sites are next): a fabricator, a dig map with generators, hulls that stand on their tails, free placing of parts, then the sites. **Step 12 (2026-11-21): the twenty buried sites are in the world and the crashed Anvil is re-cut into plain pieces with its fins as separate finds; every save was reset by it; the starting area was then given back to the Anvil (the other parts lie at the ends of the drones' reach or far below) and the drones can fetch the sites' parts (step 16, built ahead of 13 to 15; played); the loot wreck's hold with the purple laser in it, modules thick round the sites and the pod as a second ship are built too (steps 13 to 15, not played): only step 17, the kids' playtest, is left of part 4D** |
| 5 | One whole planet | Four biomes, hops, ship as base, teleport pads, map, save slots. Joins digging to flight. **With the zones: Joey's whole ships buried, one to a zone (from `tech-spec-ships.md` section 6), and refuelling** | All of it; played by Joey and closed on his word 2026-11-26 (step 25, the kids' playtest of the whole loop, not reported as such) | Yes (`tech-spec-m5.md`, agreed 2026-11-22) |
| 6 | Space | In four parts (spec section 1): 6A the space scene and its flight (a flight toy first), 6B docking and the spacewalk, 6C the moon and the map, 6D fights. Space is a 3 by 3 grid of zones in one field; asteroids are the dig world's own tiles and do not move. A third planet is left for later | Steps 1 to 7 and 9 to 12 of 25 (2026-12-01; 8 is his playtest of 6A): the space-flight toy, flown and settled by Joey; several worlds in a game and save version 6; the field of space as the generator makes it (zones, bodies, lanes, the planets' discs); the space scene: a ship flying among the real rocks, from a SPACE button in the digging game (flown: islands of rocks, a crash for a hard blow on the nose); six looks with their backgrounds, the zone's name, a small map; the join: a built ship flies up off home into space and back down through the planet's disc, with its fuel, and a game closed in space opens there; loose things: drifting rocks that a blow breaks into pieces that fly on, debris, crates and fuel canisters, bits of ore and ice to scoop up (flown: three times the drifting rocks since); the suit where nothing falls: out of the test ship by a stand-in key, flying any way and stopping when the stick is let go, what a tile throws out coming to rest, loose things shoved, and the drones carrying a suit with no energy back to the hatch (flown: "it all worked great"); DOCK on any rock by the cord, EXIT and BOARD as buttons, the hatch charging the suit and taking the pack, and a game saved with him out of a built ship (not tried); what rocks hold by look, hard ground by depth into the body, space's own loot with orange in it, modules in scrap, and the husk of a mined rock (played: "looks and played well"; the husk outlined since); derelicts whose holds open to a blue laser, ship pieces crated into the ship's hold and brought to the fabricator (not seen in play) | Yes (`tech-spec-m6.md`, agreed 2026-11-29) |
| 7 | Life | Creature generator, pets, Habitat, hybrids | Nothing | No |
| 8 | Bases, gadgets, raids | Shipyard and modular hulls, ground bases, auto-miner, raids, alien parts | Nothing | No |
| 9 | Ship it | Onboarding, audio, final art, store builds | Nothing | No |

The bible says the game is complete and shippable after milestone 6 plus onboarding.

## Where the big features live

| Feature | Milestone |
| --- | --- |
| Mining resources that are collected and used | 3 |
| Components that upgrade the suit | 3 |
| Components that upgrade the ship; building a ship | 4 |
| Repairing a dug-up hull | 4 |
| Flying: launch, orbit, landing | 2, joined to the planet in 5 |
| Moving hulls and big parts: little levitating robot drones, which replace the Sky Crane (Joey, 2026-11-19) | 4 |
| Other planets, space | 6 |
| Cutting hulls apart and welding them into new ships (Shipyard) | 8 |

## Decided during milestone 2, for later milestones (Joey, 2026-11-16)

| Idea | Lands in |
| --- | --- |
| Smaller ships built for flying round the planet, as well as ships for space | 4 (ship types from the Constructor) |
| Travel round the planet is a "hop": up above the air, coast, re-enter | 5 |
| A signal in the sky that the ship is high enough to start flying sideways, and a tutorial on hops | 5, and onboarding in 9 |
| A map where the player picks a destination marker, which shows the trajectory to fly for the hop (the use for the dotted line, now switched off) | 5 |
| Low orbit is where derelict ships, satellites, asteroids and space junk are found, flying round in the close view; the toggled planet view is for choosing where to go back down | 6 (a decorative version could come sooner) |
| Travel between planets needs its own scale (a system map) | 6 |
| A ship that lands too fast breaks up into its hull sections ("That might be cool"); the bible's version is damage to one or two modules | 4, with repair |
| The scanner as something pressed (Joey, 2026-11-18): a button sends out a visible pulse that lights up buried parts for a while, then needs pressing again; today glints simply show within range | Built in 3 (2026-11-18) |
| A hardness ladder (Joey, 2026-11-18): every laser colour has ground it cannot cut, and only legendary cuts everything, so each laser is the key to the next level of parts | Built in 3 (2026-11-18); its particulars wait for his verdict |
| Loot as a whole: how fast parts are found and upgraded, once ship upgrades are findable too (Joey, 2026-11-19: purple came "too early"; "a longer discussion") | Before 4's spec is agreed |
| Glow crystals are so common that energy never runs short (playtest 2026-11-19) | 3's tuning, or with the loot discussion |
| The three resources must look like something worth picking up (the kids took them for drilling debris) | Done in 3 (2026-11-19): bigger, bright-outlined, winking, with a "+1" on collecting; a colour of their own is the next step if needed |
| An explosive device to clear a larger area fast; a bar of device slots under the PACK button for it, a creature catcher "and more" (the kids, 2026-11-19; Joey: "a good idea we could use later") | New. The bible's gadgets are 8; catching creatures is 7 |
| Collecting the creatures (the kids "really wanted to") | 7 |
| Loot pace, decided 2026-11-19 (HANDOFF, "Loot and balance"): lasers placed not rolled, purple laser out of the starting area, orange off-world, glow crystals that run down and regrow, ship upgrades as pack loot with their own table, loot rates in the tuning panel | 4, first steps |
| Every ship part except the modules fitted inside is "big" and is carried to the surface by little robot drones the player clears a path for; the Sky Crane is dropped. The drones also move repaired hulls, wake when the crashed ship's three buried sections are found (their first job: assembling it), and work within one biome (Joey, 2026-11-19) | 4 spec |
| How a biome is defined and shown underground, where the skyline cannot be seen (Joey, 2026-11-19; first thoughts in HANDOFF) | 5, but 4's placed loot should allow for it |
| Telling biomes apart on the surface (Joey, 2026-11-21): some of the top soil drawn like the backgrounds, and a good deal of it not destructible, so that large parts keep the biome's look (mountains, for the one there is now). To settle with it: undiggable ground must leave a way to everything buried and a clear shaft for the drones | 5, with the biomes |
| Ships land anywhere, flat or not, not only on a zone's landing ground; the fabricator and the rest stay at the grounds; a RECALL button at the berths brings a ship back (Joey, 2026-11-23, after flying between zones: "if a user has a fast and nimble ship they want to use to fly over to parts of the map and land, they should be able to do that") | 5, step 22b: after the hop tutorial, before the reset (Joey, 2026-11-23: stands where it lands, no sliding; RECALL is free; the dig map shows it). **Built 2026-11-23; Joey flew past the ice spires and landed in the open the same day** |
| The flight scene shows the real dig ground, so a landing in the open is not blind (Joey, 2026-11-23: "we are still not seeing the actual dig landing area when flying") | 5, step 23b: **built 2026-11-23, not yet reviewed** (the flight lands on the real ground too). One world with no cut between flying and digging: not scheduled |
| Fuel from asteroid mining "and other items in space" (Joey, 2026-11-22) | 6 |
| Refuelling, in a fun way (Joey, 2026-11-22: "We will eventually need to figure out a fun way for refueling"). Fuel is only a tank that is full at every launch today; the pod's and his six ships' tanks were made bigger meanwhile | 5, with hops |
| More than one ship without taking one apart (Joey, 2026-11-21): "After building the Anvil we should be able to fly off the fabricator, land someplace else and build another ship." Until then one ship stands on the pad at a time. With it: each ship keeping its fitted modules, and the store of completed blueprints | 5, with hops and the ship as base |
| A catalogue of every ship's blueprint in the fabricator (Joey, 2026-11-21): the ones not yet found shown grey, to give players something to explore for; a found one is laid out in one press (his "store of completed blueprints"). Or an info page. Needs more whole ships in the ground than the Anvil and the pod | 5, or with the next batch of ships |
| More ships, from Joey's own new drawings: a ship design conversation of its own, **before milestone 5** (Joey, 2026-11-21). The first attempt to redraw them in the game's cell style was nothing like them and was taken out; how his art gets into the game was the first thing to settle. **Settled the same evening: his art is imported as it is, as whole hulls that do not break into parts** (`tools/import_ship.gd`; the Delta Interceptor done as a still, waiting for his verdict); cutting them into parts is a possible follow-up. **The batch is agreed (HANDOFF has the six points):** all six whole; the Delta in reach but deep, two beyond reach, one at the furthest site, two held for other planets; a whole ship is crated where it lies; the blueprint catalogue comes with them. Steps 1 to 5 of 7 built and the work stops there: **the burying (steps 6 and 7) is moved into milestone 5, to be done with the zones** (Joey, 2026-11-22: "should we define zones then burry more ships?"). **All six are redrawn by HullBuilder from outlines traced off his drawings (2026-11-22, each on his word), so they sit with the Anvil and the kit; cutting them into parts is put off to milestone 5 as well.** A whole ship is crated where it lies; the six are parts from Give parts, a whole ship is built and stands on the pad, each flies (Joey: "they work great"), and the fabricator has the SHIPS catalogue with LAY OUT | `tech-spec-ships.md`, agreed 2026-11-21 |
| A mini map that shows beacons (left where the drones lift something) and other places to come back to with a better laser (Joey, 2026-11-19) | 5, with the map |
| More module kinds: shields, weapons, warp or FTL for travel between planets (Joey, 2026-11-19); named in milestone 4, generated when there is damage, an enemy and a second planet | 6 and 8 |
| "Hundreds of parts so the user can construct a large variety of ships"; four buried sites in every biome of about 250 tiles (Joey, 2026-11-19) | 4D starts it with fixed hardpoints; free building is the ship design session and 8 |
| A taller sky, to make the climb to space longer again | Any time: one number, plus cloud bands |
| How biomes and planets are told apart (Joey asked 2026-11-17: new art in the same colours, or new colours per biome?). Advice given and accepted by Joey the same day ("all valid points and good recommendations"); a sample sheet was offered and not yet made: shape tells biomes apart (the bible's skyline per biome, plus ground pattern and decoration); each planet gets its own muted colour family; strong colours stay reserved for loot rarity, which the bible makes the one thing a young player reads by colour | 5 (biomes), 6 (planets) |
| Engine power is the main ship upgrade: starter engines near 1,200 thrust (the ship strains and wallows), found engines pushing toward 3,200 and more (nimble, fun low down). Thrust for weight is the headline gauge; weight is the price of every module; drag belongs to the hull, not the player | 4 (Constructor and its gauges) |
| The planet three times round with bigger biomes: flown in the launch toy; carrying it into the digging world resets every save | Decide at 5 |

## Built ahead of its milestone

These were pulled forward on purpose. Each is a foundation the later milestone can build on,
not the finished feature.

| What exists | Belongs to | What is still missing there |
| --- | --- | --- |
| The crashed ship as four hull sections: placed in the world, hidden until dug near, dug out, each a recharge point | 4 | Other wrecks, repair, entering, looting, the Constructor |
| Hull-section detector on the HUD (signal bars) | 3 (the scanner is a suit component there) | Making it a found, upgradeable part |
| Jetpack, always available, with hover and sideways flight | 3 (it becomes a found component) | Gating and upgrades |
| Suit energy, recharge at the ship, in sunlight and at glow crystals | 3 | Energy as an upgradeable stat |
| Three astronaut looks | 3 or 4 | A way to unlock them, and saving the choice |
| One save slot | 5 (several slots) | The slot picker |
| 15 ship hulls and a parts library as concept sheets | 4 | The real ship and part system |

## Where the bible and the game now disagree

Each needs a decision, then the bible updated. None blocks milestone 2 or 3.

1. **Exterior ship parts.** Joey, 2026-11-13: players bolt engines, turrets and other parts
   onto the outside of hulls, anywhere. Bible section 6: engines only on bottom mounts, thrust
   through the centre, turrets as slot modules. Settle before the milestone 4 spec.
2. **The crashed ship's sections.** Bible: scattered across the starter planet, welded back at
   the Shipyard (milestone 8). Game: within about 150 tiles of the start, each a recharge
   point once dug out. What "repairing" or "reassembling" them means before the Shipyard is
   not designed.
3. **The detector.** Not in the bible. It overlaps the scanner (milestone 3) and the signal
   dish (milestone 8).
4. **The jetpack.** Bible and spec describe a burst jetpack. The game has fly-where-you-point
   with hover, which Joey prefers.
5. **World shape.** Joey wants floating hills and bridges in open sky. The game keeps a
   surface line and puts them inside giant caverns. The full version is a generator rewrite,
   parked.
6. **Order.** The bible says not to start a milestone until the previous fun gate is a yes.
   Parts of 3 and 4 were built before milestone 1's gate was run.

## Next decision

Which milestone to specify next. The bible's order is 2 (launch toy): it is independent of
everything built so far, small, and proves the other half of the game early. The alternative
is 3 (loot), which makes the build the testers already have more rewarding. Either way the
first step is a technical spec, agreed before any of it is built.
