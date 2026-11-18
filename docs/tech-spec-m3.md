# Sky-Fire — Technical Spec: Milestone 3 (Loot)

Nov 17, 2026 · **Agreed by Joey 2026-11-18**, with all ten decisions in section 11 as recommended ("I read the 10 and I think they are all good"). Decisions 1 (the colours) still waits on his look at step 1's sheet.

## 1. Scope and exit criteria

Milestone 3 puts things in the ground worth finding and gives the astronaut somewhere to put them: components in five rarity colours, a pack, six suit slots that change how the astronaut plays, and a reason to go deeper. Its job is to prove the colour chase (design bible sections 3, 5 and 15).

It is built in the digging game only. The launch toy is untouched.

**In scope.**

- Resources as pickups: ore, ice and crystal tiles drop what they are when broken
- Suit components in five rarities for the six suit slots (laser, jetpack, boots, battery, scanner, pack)
- Components buried in the ground, seen as coloured glints; pickups collected by walking near them
- The pack: stacks of resources, slots for components
- A hub with two pages, Pack and Suit: look at a part, equip it, fuse three into one
- Suit stats: what is equipped changes the laser, jetpack, jump, energy, scanner and pack
- The depth gate: laser tier comes from the equipped laser
- Six small perks, one per slot, on purple and orange parts
- The first hostile creature and the laser stun
- Save version 2 (pack, suit, items lying on the ground), migrating version 1
- Loot numbers in the tuning panel

**Out of scope.** Ship components and hulls (milestone 4), scrapping and repair (4), crafting (see decision 4), hazard layers and hazard suit parts (see decision 8), sealed caches as their own tile, the core vault and legendary sites, the astronaut card, journal, map, befriending creatures, pets, unlocking astronaut looks.

**Exit criteria.**

| Check | Pass condition |
| --- | --- |
| Fun gate | A purple glint makes the tester change direction (bible section 15) |
| Reward rhythm | In a 10 minute session a tester picks something up at least every 40 s on average, and equips at least two parts without being told how |
| Gate | A tester who meets hard rock with a grey laser understands what is needed (says or does it) |
| Frame rate | 60 fps on the oldest test iPhone with 40 pickups and 30 glints on screen |
| Persistence | Kill the app with a full pack and items on the ground, relaunch: pack, suit and ground items restored |
| Migration | A milestone 1 save loads with its tunnels and position, an empty pack and a bare suit |
| Determinism | Same seed gives the same loot in the same cells on Mac and iOS |
| Headless | `tools/check.sh` passes, including the new tests |

## 2. What is reused, what is new

**Reused unchanged:** world generation and its golden hashes (loot does not change a single tile id), `WorldEdits`, `Game.set_tile` and `Events.tile_changed`, chunks, the laser's damage and tier check, suit energy, `Salvage`, the tuning panel, `TunableOverrides`, the test runner.

**Changed:** `Astronaut` and `Laser` read their numbers from a `SuitStats` value instead of straight from `Tunables`; `SaveIO` goes to version 2; the HUD gains a pack line; `TileDef` gains `drops`.

**New.**

```text
res://
  core/loot/     rarity.gd, component_def.gd, item.gd, loot_gen.gd, pack.gd, suit.gd, suit_stats.gd   (headless-testable)
  data/loot/     six component .tres (one per slot), loot_table.tres
  art/           item_icon_builder.gd (frame, pictogram, rarity border, pips)
  surface/       pickup.gd, pickups.gd (the list in the world), loot_glints.gd, creature.gd
  ui/            hub.tscn/.gd (Pack and Suit pages), item_card.gd
  tests/         test_loot_gen.gd, test_pack.gd, test_suit_stats.gd, test_save_io.gd (extended)
  tools/         loot_sheet.gd (every icon in every colour), dump_planet.gd gains --loot
```

`core/loot/` follows the `core/` rule: values in, values out.

## 3. Items

**Resources** are counts. Three kinds in this milestone: ore, ice, crystal. Scrap and bio-gel arrive with wrecks and creatures.

**A component is a value, not an object:** `{ type, rarity }`. Two green jetpacks are identical. That is the bible's "one number, plus a perk at purple and orange" (decision 13), and it keeps saves, stacking and fusing trivial.

```gdscript
class_name Item extends RefCounted
var type: StringName      # &"laser", &"jetpack", &"boots", &"battery", &"scanner", &"pack"
var rarity: int           # Rarity.COMMON .. LEGENDARY (0 to 4)
```

**Rarity** (`core/loot/rarity.gd`). Power is the bible's ladder.

| Rarity | Colour | Hex (proposed) | Pips | Power |
| --- | --- | --- | --- | --- |
| Common | Grey | `a7afb8` | 1 | 1.0 |
| Uncommon | Green | `6ee06a` | 2 | 1.25 |
| Rare | Blue | `4d8dff` | 3 | 1.6 |
| Epic | Purple | `c070ff` | 4 | 2.0 |
| Legendary | Orange | `ff9d3a` | 5 | 2.5 |

These five are the first hues in the game beyond the blueprint palette. They live in `Tunables` (Palette group) with the other colours. A mock-up is in `debug_out/rarity_swatches.png`; the real check is build step 1's sheet, drawn by the game.

**What a component does.** An empty slot is the astronaut as he is today: nothing is taken away from the current build. A component adds its slot's bonus times its rarity's power.

| Slot | Bonus at power 1.0 | Also | Perk (purple and orange) |
| --- | --- | --- | --- |
| Laser | Cut speed +30% | Beam range +15%. **Tier: grey 1, green 2, blue 3, purple and orange 4** | Wide beam: also damages the two tiles beside the one hit |
| Jetpack | Fly speed and climb +20% | | Hovering costs no energy |
| Boots | Jump height +15% | Run speed +10% | Double jump |
| Battery | Energy capacity +40% | | Mining ore and crystal gives energy |
| Shield (added 2026-11-18) | Soaks up 25% of a hit's energy cost (never more than 80%) | | Stuns what touches it |
| Scanner | Glint range +40% | Detector range +40% | Glints off screen show as coloured arrows at the screen edge |
| Pack | +4 component slots, +10 per stack | | Pulls pickups in from three times as far |

**Changed 2026-11-18 (Joey, after step 2):** a seventh slot, the **shield**, "so we have protection from attacks"; and the laser's colour lengthens the beam as well as speeding the cut (the bible's "beam range"). The only attack in this milestone is the Zapper (section 8), so **shields are left out of what the ground holds until step 10 builds it**: a part that does nothing must not turn up. The shield slot is also the natural home for the heat and cold protection of decision 8, when hazards are designed. Boots stay as specced; Joey doubts jumping will matter beside the hover jetpack and will judge it in play. Wherever this spec says six slots, read seven.

So an orange battery is +100% capacity and an orange laser cuts 75% faster. All of these are numbers in the component `.tres` files and in the panel.

`SuitStats.from(tunables, suit)` returns the finished numbers (laser power and tier, jet speeds, jump velocity, energy max, scanner radius, pack sizes, perk flags). Nothing else in the game multiplies a rarity.

## 4. Where loot is

**Resources** come from the tiles that already exist. `TileDef.drops` names a resource and a count: ore 1, ice 1, crystal 1. Glow crystals keep paying energy and drop nothing. The world does not change.

**Components are buried in ordinary tiles.** `LootGen.at(planet, world_seed, cell) -> Item` (or null) is a pure function of the cell: an integer hash, no noise, so it is the same on every platform and costs nothing until asked.

- Only dirt, rock and hard rock hold components. The tile is still that tile, with the same hardness and tier. Breaking it pops the component out as a pickup.
- **A buried component exists exactly as long as its tile is unbroken.** So nothing about buried loot is ever saved, and a change to the loot numbers never invalidates a save: the worst case is that undug ground holds different things.
- Chance per tile, and the rarity roll, depend on the layer:

| Layer (current world) | Tiles down | One component per | Grey | Green | Blue | Purple | Orange |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Dirt | 0 to about 28 | 220 tiles | 75 | 22 | 3 | | |
| Rock | 28 to 130 | 160 tiles | 45 | 35 | 17 | 3 | |
| Hard rock (laser tier 2) | 130 to 250 | 110 tiles | 15 | 35 | 35 | 14 | 1 |
| Below 250 | 250 to bedrock | 90 tiles | | 25 | 40 | 30 | 5 |

  First guesses. A tunnel two tiles tall clears roughly 20 to 30 tiles in 10 s in dirt, so this is a component every one to two minutes of steady digging, with ore and ice filling the gaps to reach the bible's "something every 20 to 40 seconds".
- The type is an even roll over the slots (the shield joins the roll at step 10).
- **Showpieces.** So the fun gate does not depend on luck, each world places three fixed finds near the start, the way the hull sections are placed (`Structures`): a green within 25 tiles of the base, a blue in a cave wall 30 to 60 tiles out, a **purple** in a cavern wall 60 to 100 tiles out and no deeper than the caves reach without tier 2. They are ordinary buried components at chosen cells.

**The bible's orange rule is bent here:** it says legendary parts come only from core vaults and alien salvage. This table lets one appear, rarely, below 250. See decision 7.

## 5. Seeing and collecting

**Glints** (`surface/loot_glints.gd`). A buried component shows as a small twinkling cross in its rarity colour, drawn over its tile. It shows when it is within **scanner range** of a player, through rock, and rarer parts shine further:

`range = scanner_radius * (1 + 0.5 * rarity)`, with `scanner_radius` 5 tiles on a bare suit.

| Bare suit | Grey | Green | Blue | Purple | Orange |
| --- | --- | --- | --- | --- | --- |
| Seen from | 5 tiles | 7.5 | 10 | 12.5 | 15 (the edge of the screen) |

That one rule is the scanner, the colour chase and the fun gate together: a purple glint appears at the edge of the view long before a grey one would. Purple and orange glints are larger and pulse; every glint has the colour, so pips are for the pack, not the ground. The node checks the cells round each player a few times a second; nothing is stored.

**Changed 2026-11-18 (Joey's scanner pulse; particulars in HANDOFF):** only parts within 3 tiles show by themselves. A SCAN button switches the scanner on for 20 s; while it runs a visible pulse goes out every 2.5 s and lights each part it passes for 6 s, out to the ranges in the table above. The scanner part lengthens both range and running time.

**This differs from the bible,** which has glints faint and uncoloured until the scanner is upgraded. With that rule there is no purple glint for a tester to notice. Decision 2.

**Pickups** (`surface/pickup.gd`). A broken loot or resource tile throws its pickup out with a small hop and a sound pitched by rarity. Pickups fall, rest on the ground, and are kept in one list (`Pickups`) with ring-wrapped positions, drawn at the copy nearest the player and frozen while their chunk is not live. Within `pickup_radius` (1.5 tiles) they slide to the player and are collected: no tap. Blue and better get the bigger chime; purple and orange also get the camera nudge and, with haptics on, a buzz.

**Pack full:** the pickup stays on the ground and the HUD says PACK FULL once. Nothing is destroyed, ever.

## 6. Pack, suit and the hub

**Pack** (`core/loot/pack.gd`). Bible numbers: 12 component slots, stacks of 20 per resource, both raised by a pack component. One pack per player.

**Suit** (`core/loot/suit.gd`): six slots, each empty or one component of that slot's type.

**The hub** (`ui/hub.tscn`). One button, top-right inside the safe area (gamepad Start, keyboard Tab), opens a full-screen panel and pauses the astronaut's input; the world keeps running. Two pages.

- **Suit:** the astronaut drawn large with the six slots round him, each showing its icon or an empty frame.
- **Pack:** resource counts across the top, then the component grid.
- **Tap a component** for its card: icon, name, pips, one line of what it does in plain words ("CUTS HARD ROCK", "+50% ENERGY"), and up to two buttons: **EQUIP** (swaps with whatever is in the slot; the old part goes to the pack) and **FUSE** (shown when the pack and suit together hold three of that type and colour).
- No dragging in this milestone. Tap, then one button, is easier for small thumbs and for a gamepad; drag belongs to the Constructor.

**Changed 2026-11-18 (Joey):** fusing costs more at each step, 3 greys, 5 greens, 8 blues, and stops at purple: legendary is only ever found. Parts are stored in the ship (packs unload into it there, with the resources) and fusing and wearing from the store happen at the ship. The paragraph below is the original.

**Fusing.** Three of the same type and colour become one of the next colour, with a flash. Orange does not fuse. The bible lists this under milestone 4; it is here because without it a pack of twelve fills with duplicates that have no use. Decision 3.

**HUD.** Under the energy bar: the three resource counts, and a brief "+1" beside them when one is picked up. A new component shows its icon and name for two seconds. The hull-section count and detector stay as they are.

**Icons** (`art/item_icon_builder.gd`): the bible's rounded square with a pictogram per slot (bolt, flame, boot, cell, dish, bag), rarity border, pips under it. 18 x 18 px, drawn in code.

## 7. The depth gate

Hard rock and crystal already need laser tier 2, and the laser already refuses them with a white spark and a dull tone. Two changes:

- Tier comes from the equipped laser (section 3). `Tunables.laser_tier` stays as the bare suit's tier, 1.
- When the beam is refused, the HUD shows the icon of the laser that would cut it (a green-bordered bolt), once every few seconds. No words needed.

Crystal moves to tier 3, so there is a second gate below 250 tiles with something behind it. Tier 4 has nothing to cut yet.

The gate is soft on purpose: caves and caverns already run down through hard rock, so a bare suit can go deep by flying; it cannot dig there.

**Changed 2026-11-18 (Joey's hardness ladder; the particulars are in HANDOFF):** every laser colour has ground it stops at and only legendary cuts everything. Laser tiers are grey 1, green 2, blue 3, purple 4, orange 5. Hard rock and crystal get harder with depth in bands (green, then blue from row 175, purple from 220, legendary only from 270). And a buried part's own tile needs the laser one colour below the part, wherever it lies, so no laser can skip a step. The three showpieces are all lasers, each cutting the next one free.

## 8. The first hostile creature

One kind, drawn in code, not from the milestone 7 generator: a small cave floater, working name **Zapper**.

- Lives only in caverns and caves below 20 tiles, placed like showpieces: a handful per world, each near a blue or better component, so it guards something.
- Drifts through open air (no walking, no pathfinding: it steers toward the player when within 10 tiles and has a clear line, otherwise bobs in place). It cannot leave its cave by more than 12 tiles.
- **Touching it costs 60 energy** and pushes the astronaut back. It never takes items, never kills. At zero energy the astronaut walks home as now.
- **The laser stuns it:** half a second of beam and it curls up, dims and hangs still for 10 s, harmless. There is no killing and nothing drops.
- Not saved: creatures return to their posts on load.

It is the last build step and can be cut without touching the rest. Decision 6.

## 9. Save and tests

**Save version 2.** `meta.json` gains, per player, `pack` (resource counts and a list of `[type, rarity]`) and `suit` (six entries), and a top-level `ground` list of pickups lying in the world (`[x, y, kind, type, rarity]`). `SaveIO.migrate()` takes version 1 to 2 by adding an empty pack and suit. The `gen` fingerprint is **not** changed by loot (section 4), so current saves keep their tunnels.

| File | Asserts |
| --- | --- |
| `test_loot_gen.gd` | Same inputs give the same item twice. Over 200,000 cells each layer's rate and rarity mix are within tolerance of the table. Air, ore, ice, wreck and bedrock never hold a component. The three showpieces exist for twelve seeds, in solid tiles, inside their distance bands. A fixed list of cells for seed 1 hashes to a recorded value (the platform check) |
| `test_pack.gd` | Stacks cap and report overflow. Component slots cap. Equip swaps. Fuse takes exactly three and gives one of the next colour; orange and mixed sets refuse. Pack size follows the equipped pack |
| `test_suit_stats.gd` | A bare suit gives today's `Tunables` numbers exactly. Each slot's bonus scales with power. Tier follows laser colour. Perk flags only at purple and orange |
| `test_save_io.gd` | A version 1 fixture migrates. Pack, suit and ground items round-trip |

`tools/smoke.gd` gains: dig out a showpiece, walk over it, equip it, check the stat changed, save and reload.

## 10. Build steps and risks

Each step ends in something to see or a test that passes, and is committed on its own.

1. **Definitions and icons.** `Rarity`, `ComponentDef`, `Item`, the six `.tres`, the icon builder, `tools/loot_sheet.gd`. Check: Joey accepts the sheet (colours, pictograms, pips) on the Mac and on a phone screen.
2. **Pack, suit, stats.** The three pure models. Check: `test_pack.gd`, `test_suit_stats.gd`.
3. **Resource pickups.** `TileDef.drops`, `Pickup`, `Pickups`, HUD counts. Check: dig ore, walk over it, the count goes up. First thing the testers can feel.
4. **Buried components.** `LootGen`, showpieces, glints, component pickups (into the pack; nothing to do with them yet). Check: `test_loot_gen.gd`; walk from the base and see the green glint. **The fun-gate question can first be watched here.**
5. **Hub.** Pack and Suit pages, the card, equip; `Astronaut` and `Laser` read `SuitStats`. Check: equip a jetpack and feel it.
6. **Save version 2.** Check: tests; kill and relaunch on the iPhone.
7. **Depth gate.** Tier from the laser, the refusal hint, crystal to tier 3. Check: a green laser cuts hard rock.
8. **Fusing.** Check: three greys become a green.
9. **Perks.** Six, one commit each. Check: each by hand.
10. **Zapper and stun.**
11. **Tuning and playtest.** Loot group in the panel (rates, ranges, radius), then sit with the testers.

| Risk | How it shows up | What to do |
| --- | --- | --- |
| Rare blue reads as the blueprint's own blue | Step 1's sheet; in the mock-up it is the weakest of the five | Pips and pulse already back it up; if not enough, move the hue (decision 1) |
| Grey reads as the astronaut's white | Step 1 | Darker grey |
| Loot too thin or too thick | Reward-rhythm check | Three rates in the panel |
| The bare suit is already strong (hover, energy x6), so upgrades feel small | Step 5 | Raise the bonuses; do not weaken the bare suit the testers already love without asking Joey |
| A green laser turns up in the first minute and the gate vanishes | Playtest | Weight laser drops down in dirt, or make the showpiece green the laser |
| Hub is unreadable on a 480 x 270 canvas with 8 px text | Step 5; the tuning panel was built blind too | Draw the hub at screen resolution, as the launch toy is |
| Wide beam breaks the per-cell damage model | Step 9 | It is three ordinary hits; if it feels wrong, swap the perk for range |
| Zapper frightens or annoys | Step 10 | Cut it (decision 6) |

## 11. Decisions (all ten agreed by Joey, 2026-11-18, as recommended)

1. **The five colours** in section 3, after seeing step 1's sheet. Recommended as listed; blue is the one to look at hardest.
2. **Glints always show their colour, and rarer ones shine further** (section 5), instead of the bible's faint uncoloured glint until the scanner improves. Recommended: it is what makes the fun gate possible at all.
3. **Fusing now, not in milestone 4.** Recommended.
4. **Resources have nothing to spend them on in this milestone.** Ore, ice and crystal are collected and counted; their uses (fuel, repair, building) are milestone 4. The alternative is a small workbench at the base now: 12 ore buys a grey component of a slot you choose. Recommended: **no workbench yet**, but it is the first thing to add if the testers ask what ore is for.
5. **The bare suit keeps everything it has today** (hover jetpack, 600 energy). The bible has the jetpack start as a burst and earn hover. Recommended: keep, since the testers love it; components only add.
6. **The Zapper is in, last.** The bible lists a hostile creature here; the testers are 8 and 9 and it only ever costs energy. Recommended: build it last and judge it in the playtest.
7. **Orange can turn up below 250 tiles** at 5%, against the bible's core-vault-only rule, because this planet has no vault yet. Recommended: allow it; it is the reason to go to the bottom.
8. **No hazard layers.** The bible gates the deep layer with heat or cold and a "matching suit upgrade", but its six suit slots have nowhere to put one. That needs designing, and belongs with biomes in milestone 5. Recommended: leave out.
9. **The detector and the scanner are one instrument** (your question of 2026-11-14 about a resource and component meter). The scanner part lengthens glint range and the hull-section detector's range together; the resource counts sit on the HUD. Recommended.
10. **Astronaut looks are not loot yet.** They could be rare finds; left out to keep this milestone small.
