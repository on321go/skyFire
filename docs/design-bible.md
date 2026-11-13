# Sky-Fire (code name) — Game Design Bible

Nov 12, 2026 · @Joey Rubin

## 1. Vision and pillars

Sky-Fire is a cozy 2D dig-and-fly game: you laser your way through a blocky planet, pull glowing ship parts out of the ground, bolt them into a hull you excavated yourself, and feel the engines fight gravity until the sky turns into space.

The one-line pitch for a kid: **"Dig up a spaceship, build it your way, and fly it off the planet."**

**Design pillars.** Every feature must serve at least one, and anything that fights one gets cut.

1. **Digging is the toy.** The mining laser must be fun with no goals at all. Every swipe of the beam can reveal something.
2. **Every part is a visible upgrade.** A component is never just a number. It is a block you see in your ship or on your suit, coloured by rarity.
3. **Flight is felt.** Thrust, mass, drift and gravity are real and readable. Launching should be a moment you want to repeat.
4. **Cozy, never punishing.** No permadeath, no lost progress, no timers. Mistakes cost a little time and usually make a funny story.
5. **Small worlds, many of them.** Planets are compact and finishable in a few sessions. Variety comes from visiting more of them, not from one huge map.

**Audience.** Ages 7 and up. Younger players get the dig-find-build loop with assists on. Older players get optimisation: thrust-to-weight, fuel budgets, perk synergies and hybrid breeding.

**Platforms.** Mobile first (landscape, touch), then Steam Deck, then Switch.

**What it is not (v1).** Not online multiplayer (two-device co-op is planned), not a survival game with hunger or oxygen death, not a combat-first game. Hostile creatures cost suit energy, never progress. Raids arrive late and can be switched off.

## 2. Core loops

The game is three nested loops, and each one ends by widening the next.

**Minute loop (the toy):** aim laser, break blocks, a part pops out with a rarity glow, grab it, spot the next thing. There should be a small reward every 20 to 40 seconds of digging.

**Session loop (5 to 15 minutes):**

1. Leave the ship with an empty pack and a goal (a wreck silhouette, a scanner ping, a deeper layer).
2. Dig, traverse, collect parts and resources.
3. Return to the ship or a base. Install parts, craft a suit upgrade, refuel.
4. See one number or ability visibly improve. Stop here or go again.

**Long loop (the journey):**

1. **Grounded.** No ship. Explore on foot and excavate your first hull.
2. **Hopper.** The ship can make short suborbital hops between biomes on the same planet. This teaches flight early and safely.
3. **Orbiter.** Enough thrust and fuel to reach escape velocity. Asteroids, satellites and derelicts open up.
4. **Voyager.** Reach other planets with new gravity, biomes, parts and creatures. Repeat the loop with better tools.
5. **Warden.** Creatures, hybrids, a fleet of ships as bases, and (optionally) alien raids to fend off.

The key structural decision is step 2. Flight is not locked behind hours of digging. The first working ship flies badly within the first hour, and escape velocity is the reward for making it fly well.

## 3. The astronaut

The astronaut has one tool, one resource bar and six upgrade slots. That is the whole character sheet.

**Mining laser.** A continuous beam aimed freely in 360 degrees. Each block has a hardness; the laser's tier decides what it can cut and how fast. Blocks crack visibly before breaking. Broken blocks drop resources, and anything buried in them pops out as a pickup.

**Suit energy.** One bar powers both the laser and the jetpack. It refills quickly near your ship or a base, slowly in sunlight on the surface, and not at all deep underground. Running out never kills you. The laser sputters and the jetpack stops, so you walk home. This is the only pressure in on-foot play, and it creates the "how deep do I dare go" decision.

**Suit slots.** Each takes one component, so rarity colours apply to the suit exactly as they do to the ship.

| Slot | What it changes | Top-tier perk examples |
| --- | --- | --- |
| Laser | Cut speed, hardness tier, beam range | Wide beam, chain-break ore veins |
| Jetpack | Burst, then hover, then sustained flight | Mid-air dash, free hover while mining |
| Boots | Jump height, then double jump, then wall grip | Fall-proof, magnetic walk on hulls |
| Battery | Energy capacity and recharge rate | Recharge from mined crystals |
| Scanner | Ping radius; shows rarity colours through rock | Marks wrecks and creatures on the map |
| Pack | Carry slots | Auto-vacuum pickups, send-home drone |

**Movement feel.** Tight platforming: coyote time, jump buffering, variable jump height. The jetpack is the star. It should feel a little floaty and very forgiving, because it is the on-foot preview of ship flight.

**Falling and hazards.** No fall damage beyond a comic stumble. Hazard layers (heat, cold, toxic gas) drain suit energy faster until the matching suit upgrade is installed. Hazards are gates, not killers.

**If energy hits zero in a hazard:** a rescue drone flies in, lifts the astronaut out and carries them to the nearest safe zone (a ship or base), with everything they were carrying. Nothing is ever lost.

**Character.** The astronaut and every ship are characters, not tokens.

- **Astronaut card.** A detail card in the hub shows the astronaut's face behind the visor, a name the player chooses, the six suit slots and a few lifetime stats (blocks dug, deepest depth, planets visited). The face is drawn in code from a few parts (eyes, mouth, hair or antennae, visor tint) so it can be customised and can react: a grin on a legendary find, wide eyes at lift-off.
- **Ship card.** Each ship has a name the player sets and can change at any time, shown on the hull, on the map strip and in the Constructor title bar. The card also shows where the hull was found, flights flown and furthest distance reached. Wrecks arrive with a faded original name the player can keep or replace.
- **In play.** The helmet shows a two-pixel expression at normal zoom, and the ship has small idle touches (blinking nav light, engine ticking as it cools). These are cheap and do most of the work of making players care.

## 4. World structure

Each planet is a ring: a side-scrolling strip that wraps around, so walking far enough east brings you back to where you started. Biomes sit side by side around the ring, and depth layers sit under all of them.

This answers the hard 2D question of how to reach different regions. There are two axes of exploration and each has its own key.

**Around the ring (horizontal): biomes.** A starter planet has 4 to 5 biomes of roughly 250 tiles each, about 1,200 tiles around. Walking between neighbours is possible but slow, and some borders are blocked by a cliff, chasm or hazard field. The intended way to cross the planet is a ship hop, which is why the Hopper stage exists. Mountains are simply tall biomes: you climb them from outside or tunnel into them.

**Into the ground (vertical): layers.** About 300 tiles deep.

| Layer | Depth | Gate | What is there |
| --- | --- | --- | --- |
| Surface | 0 | None | Common parts lying about, plants, creatures, wreck tips |
| Topsoil | 0 to 40 | Starter laser | Common and uncommon parts, basic ore, ice for fuel |
| Caverns | 40 to 140 | Laser tier 2, jetpack helps | Open caves, rare parts, buried wreck bodies, cave creatures |
| Deep | 140 to 260 | Laser tier 3, heat or cold suit | Epic parts, crystal, large ship hulls |
| Core vault | 260+ | Laser tier 4 | One legendary site per planet |

**Landmarks you can read from far away.** Navigation is by silhouette, not by minimap.

- **Wreck tips.** Every buried ship pokes something above ground: a fin, an antenna, a tilted tower. Bigger tip means bigger wreck below.
- **Skyline.** Each biome has a distinct horizon shape (peaks, mesas, mushroom forest, ice spires) drawn in the parallax background, so you always know where you are.
- **Beacons.** Placeable light poles that show on the map strip and through rock on the scanner.
- **Map strip.** A thin ring-shaped map at the top of the screen showing biomes, your ships, bases and beacons. No fog-of-war grid to manage.

**Getting around without tedium.**

- Ship hops between landing sites.
- Teleport pads between any of your ships and bases, unlocked early.
- Your own tunnels persist, so shafts become roads. Later a lift module makes a shaft instant.

**How the ring meets space.** On foot the planet is a flat strip. Seen from space it is a circle, and your position on the strip maps to an angle on that circle. Above a set altitude the camera zooms out and the view hands over from strip to circle (details in section 7). Where you come down decides which biome you land in.

**Planet variety.** Each planet is generated from a seed plus a few dials: gravity, atmosphere thickness, biome set, layer hazards, and which component families are common. A low-gravity ice moon and a heavy jungle world should play differently on foot and in the cockpit.

## 5. Components, rarity and resources

There are three kinds of thing to find, and only one of them has rarity.

| Kind | Examples | Rarity? | Used for |
| --- | --- | --- | --- |
| Resources | Ore, ice, crystal, bio-gel, scrap | No, they stack | Fuel, repairs, crafting base parts and gadgets |
| Components | Engine, fuel tank, laser core, jetpack | Yes, five colours | Slotted into a ship, a base or the suit |
| Hulls | Small pod, hauler, alien frame | No, each is unique | The frame that components slot into |

**Rarity ladder.** Colour is the only thing a young player needs to read. Higher colours are stronger and, from purple up, behave differently.

| Colour | Rarity | Power | Extra | Where it mostly comes from |
| --- | --- | --- | --- | --- |
| Grey | Common | x1.0 | None | Surface, topsoil |
| Green | Uncommon | x1.25 | None | Topsoil, caverns, small wrecks |
| Blue | Rare | x1.6 | None | Caverns, wreck interiors, asteroids |
| Purple | Epic | x2.0 | 1 perk | Deep layer, large wrecks, derelicts |
| Orange | Legendary | x2.5 | 1 unique named perk | Core vaults, alien salvage, rare derelicts |

The multipliers are starting values for tuning, not final numbers.

**Where parts hide.** Loose in the open, embedded in blocks (visible as a faint glint, coloured once the scanner is good enough), in sealed caches that need a laser tier, and in the rooms of buried wrecks. Density is highest inside wrecks so that excavating one feels like opening a treasure chest slowly.

**Fusing.** Three components of the same type and colour fuse into one of the next colour. This keeps grey and green parts worth picking up for the whole game, and it gives a guaranteed path to good gear for players with bad luck.

**Scrapping.** Any component breaks down into scrap, which repairs hulls. Nothing found is ever useless.

**Component families.** Each planet type favours certain families (an ice moon is rich in fuel tanks and shields, a volcanic world in engines). This is the reason to travel: the part you want is more common somewhere else.

## 6. Ships

A ship is a hull with a grid of slots, and its flight stats are the plain sum of what you put in the slots. The Ship Constructor screen in your mock-ups is exactly this system.

**Finding a hull.** Hulls are never crafted. They are dug up.

1. Spot a wreck tip on the surface.
2. Excavate around the wreck with the laser. Wreck blocks are laser-proof, so the hull's outline emerges as you clear the dirt. This is the archaeology moment and it should look great.
3. Enter the wreck. Loot the components still inside.
4. When the hull is at least 80% uncovered, a repair prompt appears. Pay scrap and ore to restore it.
5. The repaired hull becomes a ship with empty slots, sitting where you found it. Clearing the sky above it is your first launch puzzle.

Some wrecks are too broken to repair and are loot only. Small pods are near the surface; large hulls sit in the Deep layer and are multi-session projects.

**The Sky Crane (unlockable machine).** A heavy-lift machine that flies in, grabs a large object once it has been uncovered, and carries it to your base.

- **What it lifts.** Large multi-cell modules too big to carry, hull sections, and whole excavated hulls or ships.
- **How it is called.** Plant a lift beacon on the object. The object must be fully uncovered with open sky above it, so the digging still has to be done; the crane removes the hauling, not the excavation. The crane descends, clamps on, strains visibly under heavy loads, and sets the object down on a landing pad at the chosen ship or base.
- **Why it matters.** Without it, a repaired hull must be flown out from where it lies and big modules stay where they were found. With it, deep wrecks become salvage you can bring home, which is what makes a collection of ships and a parts yard practical.
- **Unlock and upgrades.** Built at a Workshop after the first hull is repaired. Lift capacity is a stat set by its own engine component, so a better engine lets it lift bigger hulls. It is the big sibling of the rescue drone and shares its look.
- **Limits.** One lift at a time, and it works within one planet. Moving hulls between planets means flying them or, later, the Shipyard.

**Hull properties.** Slot grid shape and size, dry mass, number of engine mounts along the bottom edge, and one hull trait (for example, light frame, built-in cargo, heat-proof).

**Module types.**

| Module | Stat it feeds | Notes |
| --- | --- | --- |
| Engine | Thrust | Only fits engine mounts. More thrust burns more fuel. |
| Fuel tank | Fuel capacity | Fuel has mass, so a full ship is sluggish. |
| Reactor | Power | Everything except tanks and cargo draws power. |
| Gyro | Turn rate, auto-stabilise | Makes flying easier; the main assist part. |
| Cargo | Carry capacity | Loaded cargo adds mass. |
| Shield | Damage and re-entry heat absorbed | Needed for thick atmospheres and raids. |
| Scanner | Detection range in space | Finds asteroids, derelicts, signals. |
| Landing gear | Safe landing speed, slope tolerance | Makes landings forgiving. |
| Habitat | Creature pens | See section 9. |
| Workshop | Fusing, crafting, teleport pad | Turns a ship into a base. |
| Turret | Defence | Late game, section 10. |

**The four numbers.** The Constructor shows four gauges that update live as parts are dragged in, each with a plain-language verdict.

- **Lift:** thrust divided by weight. Below 1.0 the ship cannot leave the ground, and the gauge says "Too heavy to lift off."
- **Range:** how much speed change the fuel can buy. Bands are labelled Hop, Orbit, Next planet.
- **Power:** supply against demand. Under-powered modules switch off.
- **Handling:** turn rate against mass.

A young player reads the verdict words. An older player reads the numbers and starts optimising.

**Simplification for v1.** Thrust always acts through the ship's centre, so engine placement cannot make a ship spin uncontrollably. Lopsided-thrust physics can come later as an optional expert mode.

**Multiple ships.** Any number of ships can exist, one active at a time. A parked ship is a base. This gives a natural fleet: a light scout for hopping, a heavy hauler parked as a mining base, a habitat ship for creatures.

**Modular hulls (late-game unlock).** Eventually hulls themselves come apart and go back together in any shape, so ship design is limited only by imagination. This is the end state of the original drawing: a ship made of a huge number of boxes.

- **How it works.** A Shipyard, found derelict in space or built there some time after the first planet, unlocks cutting any owned hull into **hull sections** along its seams and welding sections from any hulls into a new frame. Sections keep their slots, mounts and traits, so an alien nose can sit on a hauler's belly.
- **Rules that keep it flyable.** All sections must connect. Engines only fit mounts on an exposed bottom edge. Every section adds mass. The four gauges update live, so a silly design simply reads "Too heavy to lift off" instead of failing in flight.
- **Why it is late.** Found hulls give the early game its goals and its archaeology. Free-form building too early removes the reason to dig up the next wreck. Once it unlocks, every wreck becomes a source of sections, which renews the whole loop.
- **Build it in from day one.** A hull is stored as a set of grid cells with per-cell slot and mount data, never as a fixed picture. Found hulls are then just pre-arranged sets, and modularity is a later unlock of an editor, not a rewrite. Hull outlines are generated from the cell set, which the code-drawn art already does.

**The ship is a place.** The astronaut walks around inside the ship, as in the mock-up. The Constructor is the ship's interior in build mode: carry a module to an empty slot and set it down, or use the side trays to drag parts from cargo.

- **Three views, one toggle.** Outside on foot, inside the ship, and zoomed-out flight. A single button switches between interior and flight view whenever the astronaut is aboard.
- **Time keeps running.** While the player is inside during flight, the ship keeps drifting on its arc. Walking to the back to swap a fuel tank mid-coast is exactly the kind of moment this game is for. Thrust is only available from the pilot seat.
- **In space.** The astronaut can step out of the airlock and jetpack freely to mine asteroids or board derelicts.

**Multi-cell modules.** Modules come in shapes: 1x1, 1x2, 2x2 and L-shapes. Bigger parts are stronger per cell, so fitting them into an odd-shaped hull is a packing puzzle. Engines stay on bottom mounts.

**Adjacency links.** Some modules boost a neighbour, shown as a glowing line between them the moment they touch. One rule per module type, always a bonus and never a penalty.

| Module | Likes to sit beside | Bonus |
| --- | --- | --- |
| Engine | Fuel tank | Less fuel burned |
| Reactor | Shield or turret | More output from that module |
| Cargo | Cargo | Extra capacity per linked pair |
| Gyro | Centre of the hull | Better handling |
| Habitat | Habitat | Faster eggs |

**The crashed ship.** The player's own ship is the first wreck. It is too broken to fly, but its cockpit section becomes the first base, and its surviving modules are the starting kit. Its other sections are scattered across the starter planet. Once the Shipyard unlocks, they can be welded back together, which gives the whole game a quiet long-term goal: rebuild the ship you arrived in.

## 7. Flight physics

Flight is real Newtonian motion with a dotted line that always shows where you are going to end up. The physics gives the feel; the line makes it playable for a seven-year-old.

**The model.**

- The ship has a position, a velocity and a heading. Nothing slows it down in space except its own engines.
- Thrust pushes along the heading. Acceleration is thrust divided by current mass, and mass drops as fuel burns, so the ship gets livelier as the tank empties.
- Gravity pulls toward the planet's centre and weakens with distance. Each planet has its own strength.
- Atmosphere adds drag below a set altitude. It caps falling speed, which makes landings forgiving, and makes heavy-atmosphere planets harder to leave.

```latex
a = \frac{T}{m_{dry} + m_{fuel} + m_{cargo}} \qquad v_{esc} = \sqrt{\frac{2\mu}{r}} \qquad \Delta v = v_e \ln\frac{m_{full}}{m_{empty}}
```

These are the three relationships the Constructor gauges are built on. Constants are tuned for fun, not realism: a launch to space should take 20 to 40 seconds, not eight minutes.

**The trajectory line.** A dotted arc shows the path the ship will follow if you let go right now. It ends in one of three ways, each with its own colour and icon: it hits the ground (you will come back down), it closes into a loop (you are in orbit), or it runs off the screen (you have escaped). "Reaching escape velocity" is the moment the arc snaps open, with a sound and a screen flourish. That moment is the game's signature.

**The fun moments to protect.**

1. **Lift-off.** Engines spool, dust kicks up, the ship strains, then rises. Lift near 1.0 should feel heavy and thrilling.
2. **The gravity turn.** Tilting over to build sideways speed, watching the arc stretch around the planet.
3. **Engine cut-off.** Silence and drift. The ship keeps going.
4. **Flip and burn.** Turning around to slow down, because that is the only brake.
5. **Landing.** Falling tail-first, feathering the engine, touching down under the safe speed.

**Zoom and the handover.** One continuous camera move links three scales.

| Scale | Altitude | What you see | Gravity |
| --- | --- | --- | --- |
| Surface | Ground to low sky | Astronaut-size view, blocks and parts visible | Straight down |
| Ascent | Low sky to the handover line | Camera pulls back, ship shrinks, horizon starts to curve | Straight down, weakening |
| Space | Above the handover line | Planet is a circle, ship is small, as in your reference image | Toward planet centre |

At the handover line the flat strip is swapped for the round planet. Sideways speed on the strip becomes speed around the circle, so momentum carries through exactly. A short cloud layer and the zoom hide the swap. Descent runs the same thing in reverse, and the angle you come down at picks the spot on the strip.

**Failure is soft.** A hard landing damages one or two modules (repair with scrap) and bounces the ship. Running out of fuel in space triggers a rescue tow back to the last landing site for a scrap fee. Nobody is ever stranded.

**Assists (all optional, on by default for new players).**

- Auto-stabilise: releasing the stick stops rotation. Strength comes from the Gyro module.
- Landing assist: holds the ship upright and warns when too fast.
- Hold-to-circularise: once in space, one button burns to make a stable orbit.

Turning assists off earns nothing but pride. Never gate content behind difficulty.

**In space.** Asteroids are small bodies you match speed with and mine using the ship's laser or by stepping out in the suit. Derelicts and satellites are docked with, then explored on foot in zero gravity using the same block-and-laser rules as planets. Other planets are reached by pointing the arc at them; inside a planet's pull its gravity takes over.

## 8. Bases and gadgets

A base is the same slot-grid system as a ship, without engines. One system covers both, which halves the build work and means every component has two homes.

**Ship as base.** Land a ship on flat ground and deploy a landing platform. It now recharges the suit, stores cargo and, with a Workshop module, hosts a teleport pad. Parking different ships in different biomes is the main way to hold territory.

**Ground base.** Craft a Base Core from resources and place it anywhere, including in a cave or inside a cleared wreck. Add room frames around it; each frame is a slot that takes a module. Bases can grow where ships cannot land.

**What bases are for.** Each is a reason to build one in a specific place.

- **Recharge and respawn point** near a deep dig.
- **Teleport network** between all ships and bases on a planet. Between planets you still fly.
- **Auto-miner:** slowly collects the local biome's resource while you are away, capped at one storage load so it never plays the game for you.
- **Refinery:** turns ice into fuel, ore into repair plates.
- **Habitat:** houses creatures in the biome they like.

**Gadgets** are small craftable devices that make exploring easier, the "build devices that make the game easier" thread from No Man's Sky.

| Gadget | Effect |
| --- | --- |
| Beacon | Landmark visible on the map strip and scanner |
| Lift | Instant travel up and down a shaft you dug |
| Bridge kit | Spans a gap with walkable blocks |
| Light pole | Lights caves; some creatures are drawn to it |
| Magnet post | Pulls loose parts in a radius into a bin |
| Signal dish | Reveals the nearest undiscovered wreck |

## 9. Life forms, pets and hybrids

Creatures are built from swappable parts, so a hybrid is a visible mix of its two parents and the collection is effectively endless.

**Anatomy.** Every creature is assembled in code from five parts: body shape, legs or fins, head, pattern, and colour. Each species also carries two traits. A planet has 6 to 10 native species spread across its biomes and cave layers.

**Befriending, not catching.** The scanner reveals what a creature likes (a plant, a crystal, a light pole). Offer it and stay calm nearby; after a short trust meter fills, it follows you. There are no cages. A followed creature walks back to a Habitat module with you.

**Hostile creatures.** Some species are hostile, mostly in caves and the Deep layer, and each planet has two or three.

- **What they do.** Charge, spit or grab. A hit knocks the astronaut back and drains suit energy. If the suit drains fully, the rescue drone carries the astronaut to a safe zone. No death, no item loss.
- **What the player does.** The mining laser stuns a hostile, and sustained fire defeats it. Defeated hostiles drop bio-gel and the area repopulates later. There is no separate weapon.
- **Why they are worth it.** A stunned hostile can be scanned, and each has a calming item. Calmed hostiles can be befriended like any other creature and carry the strongest traits, such as Guard (scares off other hostiles) and Breaker (cracks hard blocks). The scary thing in the cave becomes the best pet, and its traits pass into hybrids.
- **Telegraphing.** Hostiles are drawn with an angular silhouette and a warning sound, so an eight-year-old can always tell before getting close.

**Pets do things.** One creature can travel with you at a time, and its traits are small helpers.

| Trait | Help it gives |
| --- | --- |
| Sniffer | Points toward the nearest buried component |
| Glow | Lights caves |
| Digger | Breaks soft blocks beside you |
| Pack | Extra carry slots |
| Springy | Rideable; big jumps |
| Heat-proof or Frost-proof | Shares hazard resistance while close |

**Hybrids.** Put two creatures in the same Habitat and an egg appears after some play time. The hatchling takes each of its five parts from one parent or the other, and one trait from each. Cross-planet pairs are the point: a glow-moth from the ice moon with a digger-beetle from the jungle gives a glowing digger that exists nowhere in the wild.

- Some trait pairs combine into a new **fusion trait** found only in hybrids. These are the creature equivalent of legendary parts.
- Hybrids can be released on any planet with a suitable biome. They settle in, and later visits find a small wild population. The player has changed the world, permanently and visibly.

**The Xenolog.** A journal page per species and hybrid, filled in by scanning, befriending and breeding. Each planet page shows how many of its species are found. This is the main long-tail collection goal and the best fit for the youngest players.

## 10. Alien threats and salvage

Raids are a late-game, opt-in layer: the player triggers them, sees them coming, and is paid in alien parts for winning.

**Trigger.** Deep-space signals and core vaults contain alien relics. Carrying or activating one raises a visible Signal meter. When it fills, a raid is scheduled and a countdown shows on the map strip. Players who never touch relics are never raided.

**The raid.** Alien ships arrive in the zoomed-out space view and attack whichever ship or base holds the relic.

- **In space:** the player flies and turrets fire automatically at what is in range. Skill is in positioning and drift, using the same flight physics. No twin-stick aiming on a phone.
- **On the ground:** shields absorb hits and turrets defend. The player repairs and re-slots modules during the fight.

**Losing** costs a few damaged modules and the relic's charge. No ship or base is ever destroyed.

**Winning** leaves alien wrecks, drifting in orbit or crashed on the planet. They are excavated and looted like any wreck and contain **alien components**: a separate family with the same five colours, an angular silhouette, and behaviours human parts lack (for example, an engine that needs no fuel but overheats). Alien hulls are the best in the game.

**Modes, chosen at world creation and changeable any time.**

| Mode | Raids | For |
| --- | --- | --- |
| Peaceful | Off. Alien parts come from derelicts instead. | Youngest players, pure cozy play |
| Adventure | On, gentle, long warnings | Default |
| Challenge | Larger waves, shorter warnings | Players who want the fight |

## 11. Progression and replayability

Progress is gated by what you have built, never by levels or experience points. If the ship can reach it, you can go.

**The gates, in order.**

| Gate | Opened by | Opens |
| --- | --- | --- |
| Caverns | Laser tier 2 | Rare parts, first wreck bodies |
| Flight | First repaired hull, lift above 1.0 | Hops, other biomes |
| Deep layer | Laser tier 3 and a hazard suit part | Epic parts, large hulls |
| Space | Range in the Orbit band | Asteroids, satellites, derelicts |
| Other planets | Range in the Next planet band | New biomes, families, creatures |
| Other star systems | Warp core, built from one legendary per planet | A fresh seeded system, forever |

**Why people will keep playing.**

- **Seeded worlds.** Every planet and system comes from a seed. Seeds can be typed in and shared, so siblings and friends can compare the same world.
- **The colour chase.** Five rarities, fusing, and perks on purple and orange parts mean there is always a better engine somewhere.
- **Build variety.** Hull shape plus module choice gives real ship archetypes: a featherweight scout, a tanker, a flying zoo.
- **The Xenolog.** Hybrid combinations run into the thousands.
- **Planet completion.** Each planet has a one-page checklist: biomes visited, wrecks excavated, species found, core vault opened. A finished planet earns a stamp and a cosmetic.
- **Launch as a toy.** If the flight feels right, players relaunch for its own sake. This is the cheapest replayability in the design and the reason flight gets early prototype time.

**Serving a wide age range.**

- No text is required to play. Verdict words and icons carry the Constructor; colour carries loot.
- Assists default on; depth is opt-in.
- A session can end usefully after 5 minutes. The game autosaves constantly and resumes exactly where it stopped.
- A gentle guide: the journal always shows one suggested next step ("Something big is buried east of here"). It can be ignored.
- No ads, timers or energy mechanics in the design. The business model is free with a one-time unlock after the first planet, so the first planet must be a complete, satisfying arc on its own: bare suit to first orbit, with nothing held back.

## 12. Controls and mobile-first UX

Landscape, two thumbs, and every action reachable without lifting a hand from the edges of the screen.

| Context | Left thumb | Right thumb | Buttons |
| --- | --- | --- | --- |
| On foot | Stick: walk; push up to jump, keep holding up for the jetpack, lean to steer | Stick: aim and fire the laser while held | Interact |
| Flying | Stick: rotate | Vertical slider: throttle | Circularise, Land assist, Exit ship |
| Constructor | Drag parts from side trays to slots | Same | Tap a part for its card |

**Rules.**

- Aim-and-fire on one stick means no separate fire button and no precision tapping on blocks.
- Jump and jetpack are on the move stick (up), not a button, so the right thumb stays free to aim and dig while flying. Decided 13 November 2026 after the first iPhone test; gamepad keeps A.
- Pickups are collected by walking near them. No tap-to-loot.
- Auto-jump up single blocks, so walking over rough ground needs no input.
- One menu button opens a single hub: Pack, Suit, Journal, Map, Settings.
- Touch targets at least 9 mm. HUD limited to the energy bar, map strip and context buttons.
- Every touch control maps to a gamepad input from day one. That makes the Steam Deck version mostly a layout pass.

| Action | Gamepad |
| --- | --- |
| Move / rotate | Left stick |
| Aim laser | Right stick |
| Jump, jetpack | A, hold A |
| Throttle | Right trigger |
| Interact | X |
| Hub | Start |

## 13. Art direction

Everything is drawn by code in a two-tone blueprint style, behind one interface, so real art can replace it later without touching gameplay.

**The two looks in your mock-ups are one system with a switch.**

|  | Style A: Blueprint | Style B: Shaded |
| --- | --- | --- |
| Reference | First ship and planet images | Second ship and planet images |
| Shapes | 1-pixel outlines, dither-dot fills | Same outlines plus 2 to 3 flat blue tones |
| Cost | Lowest; start here | A palette and fill pass on top of A |
| Background | Flat navy, outline clouds and peaks | Tonal sky, filled mountains |

Decision: Style A (blueprint) is the art style for now. Style B stays possible later because it is the same generators with a fuller palette.

**Palette.** Navy background, one line blue, two mid blues for Style B, white for the astronaut so the player is always findable. The five rarity colours (grey, green, blue, purple, orange) are the only other hues in the game. On a blue world a purple glint is unmissable, which is the point.

**Because rarity blue sits close to the line blue,** rare parts also get a distinct glow pulse and a pip count (1 to 5 pips) so colour is never the only signal. This also covers colour-blind players.

**What is generated.**

- **Blocks:** 16-pixel tiles. Each block type is an outline rule plus a dither pattern, drawn into a texture atlas at start-up.
- **Components:** a rounded square frame with a simple pictogram per type (flame, tank level, bolt, shield) and a rarity border. Exactly the icons in your Constructor mock-up.
- **Wrecks and hulls:** assembled from a hull's slot grid, extruded into an outline with fins and windows, then tilted and half-buried.
- **Creatures:** the five-part system from section 9, drawn as outlines.
- **Backgrounds:** parallax layers of noise-generated ridgelines and outline clouds; stars as single pixels.
- **Effects:** laser beam, sparks, dust, engine plumes as particles and lines.

**Resolution.** A 480 by 270 pixel base canvas scaled up by whole numbers keeps every line crisp on any screen.

**Upgrade path.** Each drawable asks an art provider for its texture by ID. Swapping the generated provider for a sprite-sheet provider is the whole art upgrade.

## 14. Technical architecture (Godot 4.7)

Three scenes share one data model: Surface, Space and Constructor read and write the same ship, inventory and world state, and never talk to each other directly.

**Engine settings.** Godot 4.7 stable ([release page](https://godotengine.org/releases/4.7/)), typed GDScript, Compatibility renderer (2D only, widest phone support), 480 by 270 viewport with integer scaling, physics at 60 Hz. The 4.7 release has breaking changes from 4.6, which does not matter for a new project but means older tutorials may need the [migration notes](https://linuxiac.com/godot-4-7-open-source-game-engine-released-with-linux-wayland-hdr-support/).

**Systems.**

| System | Approach | Why |
| --- | --- | --- |
| Definitions | Custom `Resource` classes saved as `.tres`: `TileDef`, `ComponentDef`, `HullDef`, `BiomeDef`, `PlanetDef`, `CreaturePartDef`, `TraitDef` | All content is data. Adding a part is a new file, not new code. |
| World generation | `FastNoiseLite` plus seed, per `PlanetDef`. Pure function: (seed, chunk coordinate) gives tiles. | Deterministic, shareable seeds, nothing stored for untouched land. |
| Terrain | 32 by 32 tile chunks, one `TileMapLayer` each, loaded in a window around the camera. Chunk x index wraps modulo ring length. | Constant memory on phones; wrap-around is free. |
| World saves | Per-chunk diff of changed tiles only, plus placed objects. | Small saves; tunnels persist. |
| Astronaut | `CharacterBody2D` with a small state machine. | Standard, tight platforming control. |
| Laser | Raycast along aim, damage accumulates per tile in a dictionary, tile swaps to cracked variants. | Cheap; no per-tile nodes. |
| Pickups | Pooled `Area2D` nodes with a magnet radius. | Many loose parts without spawn cost. |
| Ship flight | Custom integrator in `_physics_process` (semi-implicit Euler, fixed step). Not `RigidBody2D`. | The trajectory line runs the same function forward, so prediction matches reality exactly. |
| Ship stats | One pure function: (hull, installed components, fuel, cargo) gives a `ShipStats` struct. | Constructor gauges and flight use identical numbers. |
| Slot grids | One `SlotGrid` class used by ships, bases and the suit. | Single inventory and drag-drop implementation. |
| Art | `ArtProvider` autoload returns textures by ID; first implementation draws them with `Image` and `_draw` at start-up. | Art swap is one class. |
| Input | Input Map actions only. Touch layer uses the virtual joystick control added in 4.7 ([overview](https://gamefromscratch.com/godot-4-7-dev1-and-dev2-released/)). | Touch and gamepad share all gameplay code. |
| Saves | Versioned dictionary serialised with `var_to_bytes`, written atomically on every scene change and every 30 seconds. | Mobile apps get killed without warning. |
| Autoloads | `Game` (state, active ship, planet), `Save`, `Events` (signal bus), `ArtProvider` | Keep it to four. |

**Surface to space handover.** Both scenes live under one root and one camera rig. Crossing the handover altitude converts strip position to an angle and strip velocity to tangential and radial velocity, then swaps which scene is processing. The conversion is a pair of pure functions with a unit test for round-trip accuracy. This is the single riskiest piece of engineering in the project.

**Performance budget.** 60 frames per second on a five-year-old phone. At most 9 chunks live. Trajectory prediction capped at 300 steps, recomputed 10 times a second. Particles capped per effect.

**Co-op readiness (two devices).** Co-op is built later, but four rules from milestone 1 keep it cheap to add.

- Gameplay code reads an input struct per player, never the Input singleton directly.
- Every world change (tile broken, part picked up, module placed) goes through one function that emits an event. Those events are the save diff today and the network messages later.
- Every spawned thing has a stable ID. No code assumes there is exactly one astronaut.
- The host owns the world. A second device joins over the local network using Godot's high-level multiplayer API. Online play would need a relay service and is out of scope until asked for.

**Save slots.** Several named slots per device, each a separate folder holding the seed, world diffs, ships and journal. The slot picker shows the astronaut's face and ship name.

**Phone and tablet.** Same build. Camera zoom and touch-control size are set from physical screen size, so the astronaut is the same real-world size on both and a tablet simply shows more world.

**Project layout.**

```text
res://
  data/        .tres definitions (tiles, components, hulls, biomes, planets, creatures)
  core/        Game, Save, Events, ShipStats, SlotGrid, world gen (no scene dependencies)
  art/         ArtProvider and generators
  surface/     chunks, astronaut, laser, pickups, wrecks, bases
  space/       flight integrator, trajectory, bodies, handover
  constructor/ slot-grid UI
  ui/          HUD, hub menu, touch layer
  tests/       headless checks for world gen, ShipStats, handover
  HANDOFF.md   living status doc: what works, what is next, how to run checks
```

**Working rules.** Keep `core/` free of scene code so it can be checked headless. Run the headless tests before each device build. No imported art or audio files until the art decision in section 16 is made.

**Platform notes.** iOS and Android export directly. Steam Deck is the Linux export plus gamepad layout. Godot has no first-party Switch export; it needs a third-party porting service, so treat Switch as a later business decision, not an engineering task.

## 15. Build plan

Nine milestones, each ending in something your son can play and a yes-or-no fun question. Do not start a milestone until the previous gate is a yes.

The two toys come first. Milestones 1 and 2 are independent and prove the two things the whole game rests on: that digging is fun and that launching is fun.

| # | Milestone | What gets built | Fun gate |
| --- | --- | --- | --- |
| 1 | **Dig toy** | Project skeleton, generated tiles, chunked seeded terrain, astronaut movement, laser mining, touch controls | Does he keep digging for 10 minutes with nothing to find? |
| 2 | **Launch toy** | Separate test scene: one hard-coded ship, flat ground, gravity, thrust, trajectory line, zoom-out, round planet, handover, landing | Does he relaunch after landing without being asked? |
| 3 | **Loot** | Components with five rarities, pickups, pack, suit slots, jetpack and boots upgrades, suit energy, depth layers and gates, first hostile creature and laser stun, stacking pack | Does a purple glint make him change direction? |
| 4 | **Wrecks and Constructor** | Wreck generation with surface tips, excavation, repair, Constructor screen, `ShipStats`, the four gauges, fusing, hulls stored as cell sets, astronaut and ship cards with naming, walkable ship interior, multi-cell modules, adjacency links | Can he build a ship that flies without help? |
| 5 | **One whole planet** | Ring with 4 biomes, hops between them, ship-as-base, Sky Crane, teleport pads, map strip, journal hints, save slots, crash-landing opening. Join the two toys. | Vertical slice: an hour of play from bare suit to first orbit. Send to outside testers. |
| 6 | **Space** | Asteroids, satellites, derelict interiors in zero gravity, second and third planets with different gravity, rescue tow, interior and flight toggle in space, free spacewalks | Is the second planet exciting to arrive at? |
| 7 | **Life** | Creature generator, befriending, pets and traits, Habitat, hybrids, Xenolog, releasing hybrids | Does he name them? |
| 8 | **Bases, gadgets, raids** | Shipyard and modular hulls, ground bases, auto-miner, refinery, gadgets, Signal meter, raids, turrets, alien parts and hulls, three modes | Is a raid a highlight rather than an annoyance? |
| 9 | **Ship it** | Onboarding, audio, art decision and pass, warp to new systems, planet stamps, gamepad layout, store builds | Would a stranger's kid get it with no explanation? |

**What each early milestone needs from this document.**

- Milestone 1: sections 3, 4 (layers only), 12, 13, 14.
- Milestone 2: sections 7 and 14 (flight, handover).
- Milestone 3: sections 3 and 5.
- Milestone 4: section 6.

**Scope valves.** If the project runs long, cut in this order, last milestone first: raids, ground bases (keep ship-as-base), derelict interiors (make them loot-on-dock), releasing hybrids into the wild. The game is complete and shippable after milestone 6 plus onboarding.

## 16. Decisions made and open questions

These are the calls I made where the brief left room. Each is easy to reverse now and expensive to reverse after milestone 5.

| Decision | What I chose | The alternative |
| --- | --- | --- |
| Planet shape | Wrap-around ring, flat on foot, round from space | Fully round, walkable circular terrain: far more work for little gain on a phone |
| Early flight | Suborbital hops before escape velocity | Flight only after full escape: delays the best mechanic by hours |
| Engine placement | Thrust through the centre in v1 | Real torque from off-centre engines: fun for teens, frustrating for young kids |
| Death | None; wake at base with everything | Drop items on death: more tension, less cozy |
| Creatures | Befriend; some are hostile until stunned and calmed | Capture by weakening: clashes with the tone |
| Raids | Player-triggered, can be turned off | Random attacks: punishes kids who just want to dig |
| On-foot weapons (the mining laser stuns) | None | A blaster: adds a whole combat system |
| Bases | Same slot system as ships | Free-form block building: a second game's worth of work |

**Open questions for you and your son.**

- [x] Name: code name **Sky-Fire** ("Starscrap" is too close to an existing Steam game). Final name later.

  Check the final name against the App Store and Steam before committing to it.
- [x] Art style: A (blueprint) for now.
- [x] Character: astronaut detail card with a face, and nameable, renameable ships (section 3).
- [x] Business model: free, with a one-time unlock after the first planet.
- [x] Original drawing: a 2D ship packed with box-like components. Covered by the slot grid, and taken to its limit by modular hulls (section 6).
- [ ] Decided: the first planet and space travel around it are free. The second planet and everything beyond are the unlock.
- [ ] Decided: co-op is two devices on the same Wi-Fi, so kids play in the same room. Online is not planned.
- [ ] Decided: modular hulls unlock at a Shipyard that is found or built in space, some time after the first planet. Details to settle as we go.

**Sources.** Godot 4.7 details from the [official release page](https://godotengine.org/releases/4.7/), the [GameFromScratch dev-build overview](https://gamefromscratch.com/godot-4-7-dev1-and-dev2-released/) and [Linuxiac's release coverage](https://linuxiac.com/godot-4-7-open-source-game-engine-released-with-linux-wayland-hdr-support/). I read search summaries of these, not the full pages; check the virtual joystick node's exact name and API in the 4.7 class reference before milestone 1.

## 17. Pre-build decisions

The twenty questions asked before building, with the answers given on 12 November 2026. Where an answer changed an earlier section, that section has been updated.

| # | Question | Decision |
| --- | --- | --- |
| 1 | Place blocks? | Remove only, for now |
| 2 | Moving terrain (sand, liquids)? | Not in v1; take a pass at it in v2 |
| 3 | Does dirt drop anything? | No, except soil around a wreck, which drops scrap |
| 4 | Hostiles on foot? | Yes, some creatures are hostile; they feed the collection and hybrid system (section 9) |
| 5 | Device? | Phone and tablet |
| 6 | Flight control | Rotate and throttle, auto-stabilise on |
| 7 | Orbits | Real, with one-button circularise |
| 8 | Travel time | About a minute, with a time-skip once the arc is locked |
| 9 | Spacewalks | Yes |
| 10 | Walk inside the ship? | Yes; toggle between interior, exterior and zoomed-out flight (section 6) |
| 11 | Multi-cell modules | Yes, as a packing puzzle |
| 12 | Adjacency bonuses | Yes |
| 13 | Component stats | One number, plus a perk at purple and orange |
| 14 | Pack size | Stacks generously enough for a fun trip; limited so carrier units and an item-teleport module are worth getting |
| 15 | Crafting | Short fixed list, no recipe discovery, for now |
| 16 | Premise | A crash-landed explorer salvaging a way back to the stars; first modules come from the crashed ship |
| 17 | Co-op | Two devices |
| 18 | Main testers | Ages 8 and 9 |
| 19 | Saves | Several slots |
| 20 | What is "done"? | Free release: first planet plus space travel. Second planet onward is locked. The full game is open-ended. |

**Pack expansion path (from answer 14).** Stacks of 20 per resource and 12 component slots to start. Then, in order of unlock: a follower cart that doubles capacity on the surface, a Pack-trait pet, and a ship Teleporter module that sends the pack's contents home from anywhere on the planet.
