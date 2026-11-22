# Ship concepts from Joey, 2026-11-21

`ship-concepts-joey-2026-11-21.png` (his file: `Untitled_Design-27.png`). Eight ships he
drew and the kids love, filed "for whenever we are adding more". **None is in the game, in
`tools/ship_concepts.gd` or in `ShipSpecs`.** This note is the assistant's reading of the
picture, so that a later session knows what is there without opening it; where it guesses,
it says so.

All eight are drawn standing, engines at the foot, which fits the rule since sheet
version 5 (every ship takes off vertically; no side or belly engines). Only one is named
on the sheet.

| # | Where on the sheet | What it is (the assistant's working name unless quoted) | To note when it is built |
| --- | --- | --- | --- |
| 1 | Top left | **"DELTA INTERCEPTOR"** (his label, with the astronaut beside it for scale): a flat flying wing, a pointed cockpit in the middle, two small bells | Much wider than tall, and small: about four astronauts across. Nearly all wing: little hull to hold cells |
| 2 | Top middle | Gunship: a long body tapering to a point at the bottom, two prongs at the top, a big engine pod each side | **Which end is the nose is not clear:** the taper is at the bottom and the pods' bells point down. Ask him |
| 3 | Top right | Cross-wing fighter: a long thin nose, straight wings with a tall cannon at each tip, two bells | Thin parts everywhere: the wings and cannons are a cell or less |
| 4 | Middle left | Hauler: a rounded nose with a long canopy, a neck, a wide body with six round hatches, an engine pod each side | The six hatches read as a hold: a second loot wreck, or a cargo ship |
| 5 | Middle right | Fork: two tall prongs at the nose (the Bastion's fork, the Pincer's mandibles), a hatched canopy between them, an engine pod each side | Closest to hulls already on the sheets: E Bastion, O Pincer |
| 6 | Bottom left | Great wedge: a tall arrowhead with a second arrowhead as its tip, a hatched canopy, rows of square ports down both flanks, a wide engine block | The biggest of the eight |
| 7 | Bottom middle | Wedge: the same family, smaller and plainer, three bells | |
| 8 | Bottom right | Dagger: a very tall narrow triangle with a spine down the middle, small fins on its flanks, two bells | Taller than the 14 x 16 blueprint grid is likely to allow at this scale |

**From Joey the same evening:** all eight are vertical, nose up. The second is his top-down view of the Razor Crest, guns beside the nose; the set is "very star wars inspired"; fine for testing, to be changed before shipping. **The assistant does not redraw the second, the third or the three wedges into the game** (known film ships); the first, the fourth and the fifth were redrawn for batch 2 (`tools/ship_concepts.gd -- --sheet=batch`), with three new ships in place of the other five.

## What adding them would take (so it is not found out at the time)

- **They are drawn in a finer hand than HullBuilder draws:** thin double outlines, fine
  panel lines, round ports in rows. The fifteen hulls in the game are rows of 32 px cells
  with a thick outline. Each of these would be redrawn as a spec (rows, shapes, features),
  as his paint-overs of 2026-11-13 were for sheet version 4, and would come out chunkier.
  Show him a sheet before any goes in the ground.
- **Side engine pods** (2, 4, 5) are new as a part: an engine block that hangs beside a
  hull, bell down. The kit's BOOSTER is the nearest thing.
- **Anything buried is part of the world** (HANDOFF, step 12): a hull that goes into a
  site resets every save. Add ships in batches, not one at a time.
- **To raise with him before any is built:** two of them sit close to very well-known film
  ships (3, the cross-wing fighter; 6 to 8, the wedge family). Fine as drawings for the
  kids; worth a second look at the silhouettes before a store build (milestone 9).
