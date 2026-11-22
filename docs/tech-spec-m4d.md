# Sky-Fire — Technical Spec: Milestone 4, part 4D (the fabricator, the map, the hulls, custom ships, sites)

Nov 20, 2026 · **Agreed by Joey 2026-11-20**, with the six assumptions of section 9 as recommended and three additions (a grid cap, TAKE APART, and how step 1 is left playable: section 9). It replaces section 8 and steps 19 to 24 of `tech-spec-m4.md`. Written from Joey's notes and answers of 2026-11-20 (HANDOFF has his words). Parts 4A to 4C are built and played; read HANDOFF first for what exists. Steps 1 to 16 are built (the v5 sheets accepted: "These look awesome") (step 5, his playtest: "fantastic"). **The grid cap was raised to 14 x 10 hull cells (28 x 20 tiles) on his word the same day**, so every hull on the concept sheets fits; where this spec says 8 x 7 or 16 x 14, read that.

## 1. Why 4D changed

The playtest of parts 4B and 4C found three things. The delivered parts stacked over the base look odd, and the ship appears with a flash. Joey wants parts to be shrunk and put into a **fabrication machine**, assembled on a **grid screen**, and built at a **launch site** by the drones' beams, with a toggle between snap and free placing so that ships can be customised. He wants a **map** when digging, with a **generator** left wherever a part was lifted. And six of the concept hulls are drawn lying down: they stand on their tails.

So 4D is five pieces, each ending in something to play or look at:

| Piece | What | Steps |
| --- | --- | --- |
| 4D-1 | The fabricator, snap only: crates, blueprint, a real build | 1 to 5 |
| 4D-2 | Generators and the dig map | 6 to 7 |
| 4D-3 | The hull sheet, version 5 | 8 |
| 4D-4 | Free placing: custom ships | 9 to 11 |
| 4D-5 | Sites: the loot wreck, the pod, parts in the ground | 12 to 17 |

**Out of scope:** everything `tech-spec-m4.md` already excludes; rear or belly engines as a second kind of thrust (milestone 5, with hops); fuel as a resource; engine perks; the ship's card inside the launch toy.

## 2. What stays, what goes

**Stays as built:** the lift up to open sky (CALL DRONES, the lamp, the shaft, `LiftPath`); `SectionState`; the Constructor, modules and `ShipStats`; LAUNCH; the standing ship as tiles with its own TileSet source.

**Goes:** parts hanging one over another above the base (`Drones.hang_px`, the cone of beam); REPAIR and ASSEMBLE on the drones' button; the flash.

**Changes:** what the drones carry home (a crate); where repair is paid (the fabricator); how the ship appears (built in beams, section by section); `beacons` are generators and are drawn as such; the save goes to version 4.

## 3. 4D-1: the fabricator

**The crate.** A lifted part rises through its shaft as now. The moment it has open sky and is clear of the ground, the drones **shrink it** (about a second: the part's picture scales down into a small crate, 12 x 10 px, with the part's pictogram on it) and carry the crate home at carrying height. Nothing large flies over the landscape.

**The fabricator and the pad.** When the drones wake they set down a **fabricator**: a small machine, 3 x 2 tiles, on the ground beside the base, on the side with the flatter ground and **clear of the largest ship the blueprint grid allows: 8 x 7 hull cells, 16 x 14 tiles, the Anvil's 12 x 10 and two tiles more each way** (a pure placement, `core/world/fabricator_site.gd`, the way the base's own spot is found). It is their dock, a recharge and unload point, and it stays for good. **The pad** is where ships are built and stand: the rebuilt ship's present place (`Structures.ship_cell`). When the first ship is built the base section is taken up into it, as now; the fabricator is what remains on the ground.

**The screen** (`ui/fabricator.gd`, opened with the drones' button at the fabricator, which reads FABRICATOR): on the left a **blueprint grid**, one square per hull cell (32 px in the world, drawn smaller), showing the Anvil's outline with a place for each of its four sections; on the right the **crates** the fabricator holds. Tap a crate: it snaps into its place on the blueprint, faint. Each placed part shows its repair cost; REPAIR pays it and the part goes solid. The base section is in the list from the start and costs nothing. With every place filled and repaired: **BUILD SHIP**. **TAKE APART** (shown while a ship stands on the pad): the ship goes back into the fabricator as its parts, repaired, for nothing, and its fitted modules go back to the store. It is what lets a ship be rebuilt in another shape, and what lets a game whose ship was assembled before the fabricator existed use the screen at all.

**The build.** BUILD closes the screen. If ground is in the ship's footprint or a player stands in it, the drones light it and wait, as now. Then they build: one section at a time, bottom first (engines, then cargo and base, then nose), each drawn in from its lower edge upward over about a second and a half while two drones hold their beams on it; its tiles become solid as it completes. About six seconds in all, then the fanfare and SHIP REBUILT.

**Save version 4.** `fabricator`: its cell, the crates it holds, what is placed and repaired on the blueprint. Version 3 migrates: AT_BASE becomes a crate in the fabricator; REPAIRED becomes placed and repaired; ASSEMBLED stays assembled, and the fabricator is simply there.

## 4. 4D-2: generators and the map

**Generators.** What `SectionState.beacons` records is drawn as a small generator (about 10 x 12 px: a box on two feet with a lit top) standing on the floor under where the part lay. Every part the drones lift leaves one, sites included. It is a recharge and unload point, as the dug-out section was.

**The map.** A **MAP** button in the digging game (top, beside PACK; M on the keyboard). It shows the whole planet as a ring, as the flight's planet view does: the ground line with its mountains, a marker for the player, the base or ship, the fabricator, each generator, and each section or site that has been found and not yet lifted. Markers are drawn at their true place round the ring and their true depth. The world keeps running; any press closes it. Nothing on it can be tapped in this milestone.

## 5. 4D-3: the hulls

`tools/ship_concepts.gd` draws version 5 of both sheets for Joey to accept:

- **A Dart, B Mule, C, G, H Longhaul and O Pincer stand on their tails:** nose up, sitting on the thrusters at their backs.
- Their **belly bells are removed**. Hulls with two back thrusters (B, G, H, O) get a **third**, so every hull stands on three or more.
- **M Bastion Raider** loses its three side thrusters; it is vertical as drawn.
- The other eight are untouched. D Anvil is the standard.

A hull's engine slots are its bells. Nothing about flight changes: one thrust, along the nose.

## 6. 4D-4: free placing

**A ship becomes a plan** (`core/ship/ship_plan.gd`, pure): a list of parts, each a spec (rows of hull cells), a grid position, and whether it is flipped left to right. The Anvil's blueprint is one such plan with every part in its drawn place.

**The toggle.** The fabricator's screen gets **SNAP / FREE**. In FREE, a tapped part is carried by the finger and dropped on any grid square (whole squares only); a second tap on a placed part picks it up again; a FLIP button mirrors the part in hand. Three rules, shown in words when broken, and BUILD stays greyed until they hold:

1. Every part touches another along an edge.
2. The ship has a cabin (the base section, or a pod's).
3. It has engines, and nothing is under them.

**What follows from the plan.** The ship's picture is drawn by `HullBuilder` from the merged cells, so seams, outline and panelling come out as one hull. Its footprint on the pad, its tiles, its TileSet source (rebuilt when BUILD is pressed, not at start-up) and its picture in the launch toy all come from the plan. Its engine slots are the bells of its engine parts; its open slots are a count by how many cells it has. `HullDef` numbers (thrust, turning) scale with size in a way to be set at step 9 and judged in flight. The plan is saved.

**In this milestone the only parts are the Anvil's four**, until the sites add more: free placing them gives odd Anvils, which is the point of building it before the parts arrive.

## 7. 4D-5: sites

As `tech-spec-m4.md` section 8, with these changes:

- **Four buried sites in every 250 tiles** (`core/world/sites.gd`), most of them single parts from the parts library, lifted like sections, shrunk to crates, and added to the fabricator's list for FREE placing. The hardpoints of the old decision 7 are not needed: free placing replaces them.
- **The loot wreck**, 300 to 450 tiles out: not liftable. At 80% uncovered its hold opens and throws its modules out. **The purple laser moves into it** from its cave.
- **The pod**, inside the home 250: a small whole hull (A Dart, on its tail). Repaired where it lies, lifted, crated, and built at the pad as a second ship, chosen in the fabricator.
- **Which part lies where (agreed 2026-11-21, Joey: "I like your recommendation, lets do it"):** the sites inside the drones' range of the pad are **picked by hand**, so that what can be fetched on the first planet adds up to at least one buildable ship that is not the Anvil; the sites further out are seeded freely from the parts library. **Where they lie (Joey, 2026-11-21, after playing): the starting area is dedicated to the Anvil; the picked sites are at the ends of the drones' reach, past the engines, or far below, so that the player assembles the Anvil and wakes the drones first.** The list for the picked sites (agreed the same day, with the save reset): the Anvil's two delta fins (cut from its sections in the same reset), the pod, a spire nose, a three-wide hull, a three-wide engine block, two boosters; pairs lie one each side of the base. Further out, parts are dealt from a shuffled bag so that no kind repeats before every kind has appeared.
- **Modules lie thick in the ground touching any site.**
- Drones still reach only `drone_range_tiles` from their dock: sites further out can be found, dug and marked on the map, and wait for milestone 5.
- **Step 12 changes the world's structures and resets every save. Joey is told before it is built.**

## 8. Build steps

Each ends in something to see or a test, is committed on its own, and `tools/check.sh` passes before it is called ready.

**4D-1** 1. **Crates:** shrink at open sky, carry, no stack. Until steps 3 and 4 the crates are set down on the ground beside the base and the drones' button still offers REPAIR and ASSEMBLE, so the game can be played at every commit. Check: stills; the smoke test's lifts end with crates. **Built 2026-11-20.** 2. **Fabricator site and machine:** placement, art, dock, save version 4 and its migration. From here the crates go into the machine (a socket on it lights for each) instead of standing on the ground; REPAIR and ASSEMBLE stay on the drones' button, at the base or the machine, until steps 3 and 4. Check: tests; a still. **Built 2026-11-20.** 3. **Fabricator screen, snap:** blueprint, crates, REPAIR, TAKE APART. BUILD SHIP still ends in the flash until step 4. **Built 2026-11-20.** Check: stills; a scripted placing. 4. **The build in beams.** As built: the first time, the standing base is lifted whole to its place (0.8 s) and the other three are drawn in; a rebuild draws all four in. Nothing is solid until the last is done, and the build waits while a player is in the way. Check: stills of three moments; the smoke test builds the ship. **Built 2026-11-20.** 5. **Playtest:** Joey rebuilds the Anvil through the fabricator.

**4D-2** 6. **Generators.** Check: a still. **Built 2026-11-20.** 7. **The map.** Check: stills at the start and with three generators. **Built 2026-11-20.**

**4D-3** 8. **Hull sheets, version 5.** As drawn: a bell mounted higher than the others gets a pylon down to their height, so every hull stands level. Check: Joey accepts them. **Drawn and accepted 2026-11-20.**

**4D-4** 9. **`ShipPlan`:** the model, the three rules, footprint, slots. Check: tests. **Built 2026-11-20**, with the scaling Joey agreed ("a good start"): an engine slot and 500 bare thrust for each bell; mass and fuel in proportion to hull cells (the Anvil's 28 cells are 10 and 24); an open slot for every 5 cells, rounded up; turning and top spin divided by the square root of size. The Anvil's plan gives exactly `anvil.tres`. Two things the rules needed that section 6 does not list: every part inside the 14 x 10 grid, and no two parts in the same cell. Rule 1 is read as "the ship is one piece". 10. **A ship from a plan:** picture, tiles, pad, flight. Check: an odd Anvil built by script stands on the pad and flies in the smoke test. **Split in two on Joey's word (2026-11-20): 10a, the plan drives the picture, the tiles, the pad and the build in the digging world (built 2026-11-20); 10b, the plan drives flight and the Constructor's slots, and is saved (built 2026-11-20).** Agreed with it: **every part carries its own numbers and the ship's are their sum** (his idea), from the part's shape unless its spec's `stats` says otherwise; and **one thrust along the nose stays**, so a lopsided ship flies straight. 11. **SNAP / FREE and FLIP.** Check: stills; Joey builds a ship of his own shape. **Built 2026-11-20**, with a test set of eight extra parts handed out by the tuning panel's Give parts (his ask: to test building without finding parts), since the Anvil's four were the only parts in the game. As built it is two taps, not a drag: a part in the list, then a grid square; a second tap on a chosen part on the blueprint takes it in hand again. A part on the blueprint that is not paid for cannot be built; a paid-for part can be off the blueprint. A ship need not use every part: the rest stay in the fabricator. **Reworked the same day after Joey built with it** ("pretty hard to make a ship and really suffered on the fun level"): the grid is 14 x 16; a nose is a cabin; a second test kit in which nothing is drawn outside a part's own cells, everything is one to three cells wide, and wings, fins and boosters are parts of their own; REMOVE, a tap on an empty square to move the chosen part, a second tap to take it off; a part cannot be put down on another. HANDOFF has his words. **A third kit the next morning** (he found the second fitted but was plain: "the nose sections and hulls from our parts list and completed ships are the styling I think the game needs"): the concept sheets' spire, capsule nose, delta fin and horn come back as parts that fill the whole box round their shape, the cells the shape leaves open kept clear (`_`), so nothing still hangs over a neighbour. Agreed with it: the crashed Anvil's own sections are re-cut into plain pieces, fins as separate finds, in step 12's reset. **Parts may overlap (2026-11-21, Joey's idea after building with the third kit):** clear cells overlap anything, a part may have up to half its hull cells on the parts under it, a bell's cell is never shared, the later part is drawn on top (layering; fusing the overlap is not done). Built. **FLIP top to bottom** for parts without a bell: built the same day (FLIP L-R and FLIP UP-DN). **Noted for later (Joey): a store of completed ship blueprints**, so that a whole ship that has been collected (like the Anvil) is laid out in one press; not specified.

**4D-5** 12. **Sites** (the reset). **Built 2026-11-21**, with the Anvil re-cut (cut C: the nose and the engines as they were, the middle as two plain blocks three cells wide, no fin on any section; the two delta fins are the first two sites). `Sites.list` is the list, `Structures` places it after the four sections: the eight picked (fins 30 and 34 tiles out and 6 to 7 down, boosters 68 and 62, HULL 3 118, SPIRE 3 124, the pod 190, ENGINE 3 182; four each side), then six each side from 290 to 565, one of them the loot wreck at 345 or 400, the rest from the bag. **Moved the same day after Joey played it: the starting area is the Anvil's alone.** No site lies within 165 tiles of the base unless it is 55 tiles down or more: the fins, the boosters, the pod and the engine block are at the ends (172 to 207 out, three each side), HULL 3 and SPIRE 3 far below the starting area (68 and 74 down); the distances given earlier in this step are superseded. The detector answers to the three sections alone until they are dug out, then to the sites. One fin and one booster stand with a tip showing above the ground (Joey: "some can poke out but other can rest below ground"). The pod is the A Dart and the loot wreck the H Longhaul, both the version 5 hulls (on their tails, no side engines), the wreck laid on its side: **their shapes, the kit's rows and every number in `Sites` are part of the world from here on, and changing one resets every save.** A site is hidden, shown, found, detected and dug out as a section is, is not counted in SHIP PARTS and cannot be lifted until step 16. The save reset needs no action: the fingerprint sets old saves aside. Check: `tests/test_sites.gd`; stills of the cut, of where the sites lie, and of four sites dug round. 13. **The loot wreck and the purple laser.** **Built 2026-11-21** (after 16): dug out, the wreck's hold throws out the purple laser and six modules as pickups, once; the purple laser is no longer placed in a cave. The hold opens only for a player wearing a blue laser or better (the lock the laser's tile had; the assistant's addition, not yet put to Joey). The whole hull is drawn once it is open. No reset. 14. **Modules round sites.** **Built 2026-11-21:** one module per 14 tiles of ground within 3 tiles of any site (`LootTable.one_in_site`, in the panel); 3 to 11 a site on seed 1. No reset. 15. **The pod as a second ship.** **Built 2026-11-21:** the pod is a part that is a whole ship (one engine slot, 500 thrust, a third of the Anvil's weight); REPAIR AND LIFT POD at the dug-out pod pays its repair with the lift (40 ore, 10 ice) and the drones bring it home; alone on the blueprint it builds as the POD, and parts may be added to it. One ship stands at a time; fitted modules go back to the store when a ship is taken apart (two ships each keeping their fit waits for the blueprint store). No reset. 16. **Parts from the ground in the fabricator.** **Built 2026-11-21, ahead of 13 to 15, on Joey's word after he could not call the drones to a fin:** the drones lift any site that holds a part (not the pod, not the wreck), also with a ship standing; the part is in the fabricator's list under its site's id and placed like any other; the two delta fins snap to their places beside the Anvil in SNAP. No reset. 17. **Tuning and the kids' playtest:** the milestone's fun gate. **Run by Joey 2026-11-21:** they "loved the searching for parts and building ships, the drones and all" and built ships on their own; they felt the grind of finding ore, and misread the resources (the pictures were redrawn for it). Tuning the costs is open.

## 9. Assumed in the draft: all agreed by Joey, 2026-11-20

His words: "1 yes. 2 yes, great idea. 3 yes." to three questions: all six as recommended with the grid cap; TAKE APART in step 3; crates on the ground with the old buttons kept for step 1.

1. **The fabricator is set down beside the base when the drones wake**, and the pad is where the ship stands today. **Added:** it stands clear of the largest ship the grid allows, 8 x 7 hull cells (16 x 14 tiles).
2. **The base section is a part like the others** (free, already "repaired") and is taken up into the first ship. It is the only cabin until the pod, so rule 2 of free placing puts it in every ship until then.
3. **Free placing comes before the sites**, with only the Anvil's four parts to place, so that the hard part (a ship from a plan) is proved before the world is reset for new parts.
4. **A custom ship's flight numbers scale with its size.** Step 9 proposes how. The assistant's starting point: bare thrust for each engine part, turning that falls with the number of cells, nothing else touched.
5. **The map shows found things only**, never what is still hidden. Found means revealed, by the rule that un-hides a section today.
6. **Two ships:** when the pod is built, only one ship stands on the pad at a time; the other is held in the fabricator as its plan. Fitted modules stay with their ship.

**Added the same day:**

7. **TAKE APART** in the fabricator (section 3), built at step 3.
8. **Step 1 leaves the game playable:** crates on the ground beside the base, REPAIR and ASSEMBLE as they were, until steps 3 and 4.
