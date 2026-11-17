# Sky-Fire — Technical Spec: Milestone 2 (Launch Toy)

Nov 14, 2026 · agreed by Joey the same day, with the lift-off requirements in section 6 added at his request.

## 1. Scope and exit criteria

Milestone 2 delivers one ship you can launch, fly to space, bring back and land, in a scene of its own with nothing else in it. Its only job is to prove that launching is fun (design bible sections 7 and 15).

It is deliberately separate from the digging game. The two are joined in milestone 5.

**In scope.**

- One hard-coded ship (the D Anvil) on flat ground
- Newtonian flight: thrust along the heading, gravity, fuel that burns and lightens the ship, atmospheric drag
- The trajectory line, with its three endings (comes back down, orbit, escape) and the "arc snaps open" moment
- One continuous zoom from ship-size to whole-planet, with the flat ground handing over to a round planet
- Landing, soft or hard, and relaunching
- Touch controls on phone and tablet (rotate stick, throttle slider), keyboard and gamepad
- Auto-stabilise and landing assist, on by default
- A fuel bar and a small flight HUD
- Flight numbers in the tuning panel

**Out of scope.** The astronaut, terrain, digging, the Constructor, ship stats from components (the numbers are fixed), damage, other planets, asteroids, hold-to-circularise, saving a flight in progress, audio beyond an engine tone.

**Exit criteria.**

| Check | Pass condition |
| --- | --- |
| Fun gate | The tester relaunches after landing without being asked |
| Lift-off | It feels like a real rocket leaving: Joey's call (section 6, "Lift-off") |
| Reach space | A first-time player reaches orbit height within three tries, with assists on |
| Prediction | With the engine off, the ship follows the drawn line: after 10 s it is within 4 px of where the line said |
| Handover | Climbing or descending through the handover height shows no jump in position, speed or the line |
| Frame rate | 60 fps on the oldest test iPhone at every zoom level |
| Headless | `tools/check.sh` passes, including the new flight tests |

## 2. What is reused, what is new

**Reused unchanged:** project settings, `Game` (tunables, scaling), `Events`, `ArtProvider`, `HullBuilder` and the D Anvil spec, `Tunables` and the tuning panel, `tools/check.sh`, the test runner, the palette.

**New.**

```text
res://
  core/flight/     flight_model.gd, trajectory.gd, strip_map.gd, flight_input.gd   (headless-testable)
  core/defs/       flight_def.gd (FlightDef resource: the ship's and planet's flight numbers)
  data/flight/     launch_toy.tres
  space/           launch_toy.tscn/.gd, flight_ship.gd, flight_camera.gd, planet_view.gd,
                   trajectory_line.gd, flight_input_source.gd
  ui/              flight_hud.tscn/.gd, flight_touch.tscn/.gd
  tests/           test_flight_model.gd, test_trajectory.gd, test_strip_map.gd
```

`core/flight/` follows the same rule as the rest of `core/`: values in, values out, no scene or autoload access.

**How the toy is opened.** The main scene stays the digging game. The tuning panel gets a "Launch toy" button, and the toy's HUD gets a "Back to digging" button. On the Mac, `launch_toy.tscn` can also be run directly with F6.

## 3. The one big design decision: one simulation, two views

The bible (section 14) describes two scenes with a conversion at the handover height: flat-strip physics below it, round-planet physics above it, and a swap in between. It calls that swap "the single riskiest piece of engineering in the project".

**This spec does it differently, and I recommend it.** The ship is always simulated around a round planet, from the launch pad up. Only the picture changes: below the handover height the round world is *drawn* unrolled as a flat strip; above it, it is drawn as a circle. The two pictures cross-fade during the zoom.

| | Bible: two physics, converted | This spec: one physics, two views |
| --- | --- | --- |
| Speed and position at the handover | Converted by a pair of functions; any error is a visible jump | Never converted: nothing to get wrong |
| Trajectory line | Must predict across the swap | One function, the same at every height |
| Gravity near the ground | Straight down | Toward the planet's centre, which near the ground *is* straight down |
| Cost | Higher risk | The flat picture is slightly stretched high up: a ship 40 tiles up covers a little more strip than its true ground distance. The zoom and cloud layer hide it |

The strip-to-circle functions still exist (`strip_map.gd`), because the view needs them and milestone 5 needs them to choose a landing site. They are tested for round-trip accuracy as the bible asks.

## 4. Flight model

`core/flight/flight_model.gd` is one pure function: state plus controls plus a time step gives the next state. The game calls it 60 times a second; the trajectory line calls the very same function with the engine off.

**Coordinates.** The planet's centre is the origin. Units are the base-canvas pixels used everywhere else, so 16 px is one tile.

| Quantity | Value | Where it comes from |
| --- | --- | --- |
| Planet radius `R` | 3,096 px (about 194 tiles) | The ring is 19,456 px round; `R` is that divided by 2π, so the strip and the circle agree |
| | **Changed 2026-11-16: about 9,290 px** | Joey made the toy's planet three times round (`ring_px` 58,368 in `launch_toy.tres`) to suit the taller sky. The digging world is still 19,456 px; whether it follows is a milestone 5 decision |
| Launch pad | Angle 0, altitude 0 | |

**State and controls.**

```gdscript
class_name FlightState extends RefCounted
var pos: Vector2          # from the planet's centre
var vel: Vector2
var heading: float        # radians; the way the nose points
var spin: float           # radians per second
var fuel: float           # mass units left
var landed: bool
var ignition: float       # 0 to 1: engines spooling up on the pad before the ship is released
```

```gdscript
class_name FlightInput extends RefCounted
var turn: float           # -1 to 1
var throttle: float       # 0 to 1
var stabilise: bool       # assist on
var land_assist: bool     # assist on
```

**One step** (semi-implicit Euler, fixed 1/60 s):

0. Ignition. On the ground, raising the throttle does not lift the ship at once: `ignition` climbs from 0 to 1 over `ignite_s` while the ship is held down, then it is released at full thrust. Cutting the throttle during the hold winds it back down. In flight the engine answers instantly.
1. Rotation. `turn` accelerates `spin`; with `stabilise` on and the stick released, `spin` is braked to zero.
2. Thrust. `throttle * thrust / mass` along the heading, if there is fuel. Fuel burns at `throttle * burn_rate`; mass is `dry_mass + fuel`, so the ship gets livelier as the tank empties.
3. Gravity. `flight_gravity * (R / r)^2` toward the centre.
3a. Re-entry pull (added 2026-11-16, Joey's design). A ship that has been above the air since it last landed, and is descending, gets extra acceleration toward the planet through the top `reentry_band` (700 px) of the air: `reentry_pull` (90 px/s²) at the top edge, fading to zero at the bottom of the band. It makes coming home fast and something to fight with the engines; a glow and sparks round the ship (`space/reentry_fx.gd`) show it.
4. Drag. Below `atmo_height`, opposing the velocity, proportional to speed squared and to air density, which falls in a straight line from 1 at the ground to 0 at `atmo_height`. Changed 2026-11-16: density is (1 - height / `atmo_height`) to the power `air_falloff`, set to 3 in `launch_toy.tres`, so the thick air is near the ground and a ship falling from space picks up speed before it is braked (Joey: an engine-off descent "was very slow").
5. Velocity, then position, are updated in that order (velocity first is what makes it stable over an orbit).
6. Ground. If the new altitude is below zero: a landing if the speed is under `safe_speed` and the ship is within `safe_tilt` of upright, otherwise a bounce that keeps a fraction of the speed.

**Starting numbers.** These are first guesses. Finding the right ones is what this milestone is for.

| `FlightDef` field | Start value | Notes |
| --- | --- | --- |
| `flight_gravity` | 30 px/s² at the ground | Not the on-foot 700: see risks |
| `dry_mass` / `fuel_max` | 10 / 8 | Full ship weighs 18. **Changed 2026-11-16: fuel 14** (see the note under the table) |
| `thrust` | 702 | Lift of 1.3 on a full tank, 2.3 when nearly empty. **Changed 2026-11-16: 936**, still lift 1.3. **Changed 2026-11-17: 3,200** (lift about 3.1): Joey found that manoeuvring low down is only fun with far more engine than weight, and chose that over the slow take-off |
| `burn_rate` | 0.2 per second | 40 s of full throttle |
| `turn_accel` / `max_spin` | 6 rad/s² / 2.5 rad/s | |
| `atmo_height` | 800 px (50 tiles) | **Changed 2026-11-16: 2,800 px** |
| `drag` | 0.0083 per px | Falling speed at the ground settles near 60 px/s |
| `safe_speed` / `safe_tilt` | 40 px/s / 25 degrees | |
| `bounce` | 0.3 | Fraction of speed kept after a hard landing |
| `handover_height` | 600 px | Where the picture changes; no effect on physics |
| `ignite_s` | 1.0 s | Fire and smoke on the pad before the ship is released |
| `refuel_s` | 3.0 s | A landed ship with the throttle at zero refills in this time |

**Changed after the first flights (Joey, 2026-11-16): the sky is 3.5 times taller.** He asked for reaching space to take "triple or quadrupled" the distance. `atmo_height` is 2,800 px, and so that the ship can still climb it and have fuel left to play with, `fuel_max` is 14 and `thrust` 936 (lift stays 1.3; a full burn is now 70 s). Straight up at full throttle the top of the air comes after about 39 s (it was 17 s) with about 46% of the fuel left. Consequences to settle in step 6: the air is now nearly as deep as the planet's radius (3,096 px), so in the round view it is a very thick shell; and the lowest orbit clear of the air takes about 168 s a lap, not 90. The values live in `data/flight/launch_toy.tres`; the defaults in `flight_def.gd` are still the numbers in this table. The paragraph below describes the original numbers.

What those give, worked out from the formulas in bible section 7: orbital speed at the ground is about 305 px/s, one low orbit takes about 64 s, escape speed is about 431 px/s, and a full tank holds about 2,060 px/s of speed change. That is generous on purpose: nearly seven times orbital speed, so a child cannot run dry on a first flight.

**A rule of thumb for tuning.** The time a launch takes depends almost only on the planet's radius divided by its gravity: halving gravity makes every launch about 1.4 times longer, however strong the engine. The bible asks for 20 to 40 seconds to space. With the radius fixed by the ring, `flight_gravity` is the one dial that sets that.

## 5. Trajectory line

**Tabled 2026-11-16.** Built as below and flown; Joey found the dotted line took the focus off flying and exploring, switched it off, and wants a better way to show the same information. The prediction underneath is kept and tested. Everything in this section about how the line looks is on hold.

`core/flight/trajectory.gd` runs the flight model forward with the engine off and returns the path and how it ends.

- Up to 300 steps, recomputed 10 times a second (the bible's budget). The step is 0.25 s, so the line reaches 75 s ahead: more than one low orbit. Changed 2026-11-16 (Joey): 400 steps, 100 s; inside the air the path is flown at the game's own step, because 0.25 s is too coarse for drag; and an orbit that stays above the air is drawn as its exact ellipse instead of being stepped, so it closes whatever its size (a lap just above the air now takes about 168 s).
- **Endings.**

| Ending | Rule | Shown as |
| --- | --- | --- |
| Comes back down | The path meets the ground | Line colour; a marker where it lands |
| Orbit | The path goes once round the planet without meeting the ground | White; the loop closes |
| Escape | The ship's speed is at or above escape speed for its height | White, running off the screen |

- **The signature moment.** The first frame the ending changes to Escape: the line snaps open, a chime plays and the screen flashes once. Reaching Orbit gets a smaller version.
- The line is drawn dotted, in the current view (strip or circle), so it bends correctly in both.
- Because the prediction step (0.25 s) is longer than the game step (1/60 s), the line is very slightly off over a long coast. The prediction exit check sets how much is acceptable; if it fails, shorten the step and the reach.

## 6. Ship, views and camera

**Ship.** `flight_ship.gd` owns a `FlightState`, steps it in `_physics_process` from its `FlightInput`, and draws the D Anvil (`ShipSpecs.anvil()` through `HullBuilder`), rotated to the heading. Engine flame and smoke reuse the jetpack's particle approach, scaled by throttle. Dust kicks up from the ground while thrusting within a few tiles of it.

**Changed again after it was flown (2026-11-16):** the whole-planet view is a mode the player toggles (M), at any height, not something altitude does; in space the camera stays at 20%.

**Built differently (2026-11-16), see HANDOFF "Step 6":** the handover is above the air, not at 600 px, because the strip view now has scenery all the way to space; the round planet is drawn in the strip's own coordinates with the ship's "up" always up the screen, so there is no change of coordinates at all; and the camera follows Joey's 50% / 30% / 20% before the long pull-back to the whole planet.

**Two views of the same state** (`planet_view.gd`).

| View | Used | What is drawn |
| --- | --- | --- |
| Strip | Below `handover_height` | Flat ground line with the dirt dither under it, the launch pad, stars, the ship at its strip position |
| Circle | Above it | The planet as an outlined, dithered circle with an atmosphere ring and a pad marker, the ship as a small sprite |

Between 0.8 and 1.2 times `handover_height` both are drawn and cross-faded, behind a band of outline clouds.

**Camera** (`flight_camera.gd`). One continuous zoom driven by altitude, starting the instant the ship leaves the pad:

| Altitude | View height shows | 
| --- | --- |
| On the pad | The ship and a few tiles round it (as on foot) |
| Just off the pad | Already widening: the first ship-length of climb pulls the view back by about a half |
| `handover_height` | About 100 tiles |
| Low orbit | The whole planet with margin |

Zoom is eased, never stepped. It is the one place the game leaves whole-number pixel scaling, so some shimmer on thin lines while zooming is expected; if it is ugly, the ship and line are drawn in a full-resolution layer (the same fix the M1 spec lists for touch controls).

**Lift-off** (Joey, 2026-11-14: "I want the user to feel like a real rocket ship is blasting off", even if the smoke and fire run for a second before the ship moves, as in a real launch). This is the moment the milestone is judged on, so it is specified, not left to polish.

| Phase | What happens |
| --- | --- |
| Ignition (`ignite_s`, about 1 s) | The ship is held on the pad. Flame builds under the engines to full size; smoke and dust billow outward along the ground on both sides; the screen starts to shake and the shake grows; a rumble rises. Haptics on phones |
| Release | Shake at its peak for a beat. The ship starts to rise, slowly at first (lift 1.3 means it strains) |
| Climb-out | **The camera starts pulling back the moment the ship leaves the pad**, not at some altitude, and keeps pulling back as it climbs. The flame is a long, bright column several ship-lengths tall; the smoke trail stays behind in the air. Shake fades as the air thins and is gone above the atmosphere |

- The flame and trail are the jetpack's (`JetFx`) made much larger: more particles, longer life, one emitter per engine bell, sized by throttle.
- Shake is a camera offset of a few pixels, random each frame, scaled by throttle and by air density, so it is strongest on the pad and absent in space. Its strength (`shake_px`) and the ignition time are tunables.
- Engine cut-off in space is sudden silence and stillness, on purpose: the contrast is the point (bible section 7, "Engine cut-off").

**Landing.** On a soft landing the ship stops, stands upright and refuels fully over a few seconds. The player can launch again at once. A hard landing bounces with a thud and a "too fast" or "tipped over" message; there is no damage in this milestone. Out of fuel and not landed: a "Tow home" button appears and puts the ship back on the pad.

## 7. Controls and HUD

Gameplay reads a `FlightInput` filled once per tick by `flight_input_source.gd`, never the Input singleton, the same rule as on foot.

| Action | Touch | Gamepad | Keyboard |
| --- | --- | --- | --- |
| Rotate | Left stick, left and right | Left stick | A / D |
| Throttle | Right-edge vertical slider; stays where you leave it | Right trigger | W raises, S lowers, X cuts to zero |
| Tow home (when shown) | Button | Y | H |

New Input Map actions: `throttle` (analog), `throttle_up`, `throttle_down`, `throttle_cut`, `tow`.

**Assists** (both on by default, both switches in the tuning panel):

- **Auto-stabilise.** Releasing the stick stops the rotation.
- **Landing assist.** Below 15 tiles and descending, it turns the ship upright for you and shows "TOO FAST" when above `safe_speed`. Changed 2026-11-16: only while the ship's sideways speed is under `assist_max_drift` (50 px/s). Faster than that is flying along the ground, which Joey wants ships to be able to do, and the assist leaves the ship alone.

**HUD.** Fuel bar (top-left, where the energy bar is on foot), throttle level beside the slider, altitude and speed as two small numbers, and one line of plain words for the trajectory: "COMING BACK DOWN", "IN ORBIT", "ESCAPING".

## 8. Tests

| File | Asserts |
| --- | --- |
| `test_flight_model.gd` | Same inputs give the same state twice. Engine off above the atmosphere: total energy changes by less than 0.5% over one orbit. A ship started at orbital speed stays within 1% of its height for one orbit. Thrust lowers fuel and mass by the right amounts. A ship dropped through the atmosphere settles at the expected falling speed. Soft and hard landings are told apart |
| `test_trajectory.gd` | Three constructed states give the three endings. The engine-off game path and the predicted path agree within the exit-check tolerance |
| `test_strip_map.gd` | Strip position and velocity to circle and back are unchanged to within a thousandth of a pixel, at several heights and across the ring seam |

## 9. Build steps

Each ends in something to see or a test that passes, and is committed on its own.

1. **Flight model.** `FlightDef`, `FlightState`, `FlightInput`, `flight_model.gd`. Check: `test_flight_model.gd` passes.
2. **Trajectory.** `trajectory.gd`. Check: `test_trajectory.gd` passes.
3. **Strip map.** `strip_map.gd`. Check: `test_strip_map.gd` passes.
4. **Ship on the pad.** `launch_toy.tscn`, the ship drawn, keyboard control, strip view only, fixed camera, the ignition hold with a first version of flame, smoke and shake. Check: it holds, lifts off, tips over and falls back.
5. **Trajectory line.** Drawn in the strip view with its endings. Check: cut the engine and watch the ship follow the line.
6. **Zoom and the round view.** Camera, circle view, cross-fade. Check: fly to orbit on the Mac; no jump at the handover.
7. **Landing and relaunch.** Soft and hard landings, refuel, tow. Check: land and take off again three times.
8. **Feel.** The full lift-off of section 6: flame column, ground smoke, dust, shake, rumble, haptics, then the escape flourish. Check: Joey says it feels like a rocket.
9. **Touch and HUD.** Stick, throttle slider, flight HUD, assists. iPhone and iPad builds.
10. **Tuning and playtest.** Flight numbers in the panel, the "Launch toy" button, then sit with the testers.

## 10. Risks

| Risk | How it shows up | What to do |
| --- | --- | --- |
| Flight gravity is not on-foot gravity | The ship rises under 30 px/s² where the astronaut falls under 700 | Harmless in this milestone: there is no astronaut. It must be settled before milestone 5 joins the two; the likely answer is that flight is drawn at a smaller scale, which is the same thing |
| The launch is too fast or too slow to be fun | Step 6 | `flight_gravity` first, then `thrust`. Both are sliders |
| The line and the ship disagree | Exit check fails | Shorter prediction step |
| Zoom shimmer | Step 6 | Full-resolution layer for ship and line |
| The stretched strip looks wrong high up | Ship seems to speed up sideways below the handover | Lower `handover_height`, thicker cloud band |
| Throttle slider is awkward for small thumbs | Step 9 | Make it hold-to-thrust with a lock toggle |
| Rotating and throttling together is too much for an 8 year old | Fun gate | Stronger landing assist; an optional "point where I push" steering mode |

## 11. Decisions (all five agreed by Joey, 2026-11-14)

1. **One simulation, two views** (section 3), not the bible's two scenes with a conversion. Recommended.
2. **The ship is the D Anvil**, whole, as drawn on the concept sheet.
3. **No hold-to-circularise in this milestone.** The bible lists it as an assist; it is not needed to answer whether launching is fun.
4. **No damage on a hard landing yet**, only a bounce and a message.
5. **The toy is opened from the tuning panel**, not from the digging game itself.
