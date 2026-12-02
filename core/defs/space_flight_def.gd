class_name SpaceFlightDef extends Resource
## The numbers of flight in space (tech spec M6, section 6): one set for the game, in
## data/flight/space.tres, and what a ship's own parts make of them (for_ship). Nothing
## here is the planet's: no gravity, no air. Units: base-canvas pixels, seconds.
## Every number is in the space toy's tuning panel: the toy exists to settle them.

@export_group("Flight")
## The engines' top speed for the free test ship; a ship's own follows from its thrust for weight (below).
@export var top_speed: float = 560.0
## How fast the engines reach it, px/s^2, for the same ship.
@export var accel_base: float = 700.0
## How fast the nose turns to the stick, rad/s, for a ship with no gyro.
@export var turn_rate: float = 9.0
## The space boosters take off whatever speed is not along the nose, this share a second
## (as a rate: 0 slides like a real ship, 5 has lost nearly all of it in half a second).
@export var grip: float = 5.0
## The boosters' braking, px/s^2: with the stick let go (stop assist), and against speed
## that is backwards or over what the stick asks for.
@export var brake: float = 500.0
## Stick let go: the boosters bring the ship to rest. Off: it coasts.
@export var stop_assist: bool = true
## One stick flies the ship: where it points is the way, how far it is pushed is the speed.
## Off: the left stick only points, and the right stick's throttle is the speed (as over the planet).
@export var one_stick: bool = true
## Share of its speed into a rock that a ship keeps, bouncing off, in a light bump.
@export var bounce: float = 0.4

@export_group("A crash")
## Joey, 2026-11-29, flying among the real rocks: "there should be more bounce ... I don't
## like that if I hit an asteroid the ship just stops. There should be more of a crash and
## dramatic recovery needed." So a hard blow throws the ship back spinning, with nobody
## flying it; then the boosters right it and the stick has it again.
## **Only a blow on the nose is a crash** (Joey, 2026-11-29 21:38, after flying it: "it
## happens a little too much ... only let the spin and loss of control happen for head on
## collisions, or fast collisions that happen close to head on. For side swipes and other
## hits to the sides of the ship lets show the reaction and move the ship a little so it
## has a bounce effect, but no spin or loss of control"). And a ship already tumbling is
## not thrown again by what it drifts into.
@export var crash_speed: float = 200.0     # px/s into something fixed: this hard or harder, and on the nose, is a crash
@export var crash_angle: float = 40.0      # degrees either side of the nose within which a blow is "on the nose"
@export var side_bounce: float = 0.6       # share of its speed into the rock that a hard blow anywhere else is bounced back with
@export var crash_bounce: float = 0.85     # share of its speed into the rock that it is thrown back with
@export var crash_spin: float = 9.0        # rad/s it spins at after a crash at top speed (less after a slower one)
@export var tumble_least: float = 0.45     # seconds out of control after the lightest crash
@export var tumble_most: float = 1.1       # and after one at top speed
@export var tumble_drag: float = 0.5       # share of its speed a tumbling ship loses a second

@export_group("A ship's parts")
## Thrust for weight of the ship the numbers above are for (the free test ship: 3200 / 34).
@export var ref_ratio: float = 94.0
## How strongly thrust for weight tells: top speed and acceleration go with (ratio / ref) ^ this.
@export var ratio_power: float = 0.5
@export var ratio_least: float = 0.6       # no ship is slower than this share of the numbers above
@export var ratio_most: float = 1.5        # or faster than this

@export_group("Boosters alone")
## With an empty tank the boosters still move the ship, slowly: never stranded.
@export var booster_top: float = 90.0
@export var booster_accel: float = 200.0

@export_group("Docking")
## Docking is by a cord (Joey, 2026-11-29: "a cord that comes from the ship and attaches to
## the asteroid ... like a docking umbilical"; set down on a small rock the ship "doesn't
## look right"): the assist brings the ship to rest a little off the rock, as it is
## pointing, and the cord goes out to the rock's skin.
@export var dock_range: float = 600.0      # px from a rock's skin: nearer than this, DOCK is offered
@export var dock_speed: float = 260.0      # px/s: the fastest the docking assist flies
@export var dock_gap: float = 90.0         # px left between the ship and the rock: the cord's length
@export var dock_least: float = 24.0       # px: a rock smaller than this (its radius) is not docked on
@export var cord_s: float = 0.45           # seconds the cord takes to go out

@export_group("Loose things")
@export var loose_drag: float = 0.04       # share of its speed a drifting thing loses a second
@export var loose_bounce: float = 0.6      # how springy a knock is, 0 to 1
@export var loose_break: float = 330.0     # px/s: a blow harder than this breaks a loose rock into pieces that fly on
@export var loose_chip: float = 150.0      # px/s: a blow harder than this (and lighter than that) knocks a chip or two off it
@export var loose_least: float = 9.0       # px: a piece smaller than this (its radius) is not a rock but ore or ice to pick up
@export var bit_drag: float = 1.3          # share of its speed a bit of ore or ice loses a second: it is there to be caught
@export var scoop_reach: float = 26.0      # px beyond the hull's ball at which a bit, a crate or a canister is taken
@export var ship_weight: float = 34.0      # the free test ship's weight in a knock (a loose rock of radius 30 weighs 22)
@export var canister_fuel: float = 0.15    # share of a full tank one canister gives

@export_group("The suit in space")
## Out of the ship where nothing falls (tech spec M6 section 8; Joey, 2026-11-29: "we can
## just use the pack to move with thrust in all directions when in space"): he flies where
## the left stick points and stops when it is let go. His top speed is the jetpack's own
## (Tunables.jet_fly_speed and what the pack worn makes of it).
@export var suit_accel: float = 600.0      # px/s^2: how fast the jetpack has him going the way the stick points
@export var suit_brake: float = 500.0      # px/s^2: how fast he stops with the stick let go
@export var suit_weight: float = 4.0       # his weight in a knock with a loose thing (a loose rock of radius 13 weighs as much)
@export var suit_scoop: float = 10.0       # px beyond him at which a bit or a crate goes into his pack
@export var haul_speed: float = 300.0      # px/s: how fast the drones carry a suit with no energy back to the hatch
@export var hatch_reach: float = 40.0      # px from the hatch: nearer than this a suit with no energy is left where it is
@export var hatch_gap: float = 12.0        # px between the hull's side and a suit floating at the hatch
@export var board_reach: float = 48.0      # px from the hull: nearer than this BOARD is offered
@export var crate_reach: float = 40.0      # tiles: a ship piece dug free this near the ship at rest is crated by her drones
@export var pickup_throw: float = 60.0     # px/s: the fastest a broken tile throws out what it held, any way
@export var pickup_drag: float = 3.0       # share of its speed a thrown pickup loses a second: it comes to rest about a tile off
@export var zoom_suit: float = 1.0         # the view with the suit out: 1 is the digging game's own

@export_group("View")
## The player chooses the view (VIEW; Joey, 2026-11-29: "the ability to set the zoom size to
## the furthest away we get when leaving the planet, so the player can see more space"):
## AUTO closes in at rest and pulls back to zoom_fly moving; FAR holds zoom_fly; WIDE holds zoom_wide.
@export var zoom_fly: float = 0.2          # while flying (Joey, 2026-11-16: 20% in space, as on leaving the planet)
@export var zoom_rest: float = 0.4         # at rest, in AUTO
@export var zoom_wide: float = 0.1         # WIDE: twice as far again
@export var zoom_ease: float = 1.6         # per second

@export_group("The toy's field")
## Tiles along a side of the toy's one zone (a zone of the planet is 608 across; the spec's
## first number for space is 768). The rocks keep their spacing: a bigger zone has more of
## them. Read when the toy starts: press Restart.
@export var toy_zone_tiles: float = 1088.0     # Joey, 2026-11-29: 768 "did seem rather small ... lets go to 1100": 1,088 is the nearest whole number of chunks (34)


## What one ship's parts make of the numbers above, and what the scene tells the model.
## Not saved; set by for_ship and the scene.
var top: float = 560.0
var accel: float = 700.0
var turn: float = 9.0
var fuel_max: float = 24.0
var burn: float = 0.08            # fuel a second at full push
var radius: float = 60.0          # the ship as a ball, for bumping: px
var weight: float = 34.0
## Callable(pos: Vector2, radius: float) -> Vector2: how far a ball there must be pushed to
## be clear of everything fixed (ZERO: it is clear). Not set: nothing is in the way.
var obstacle: Callable


static var _stock: SpaceFlightDef


## The project's own numbers, untouched by the tuning panel (what its Reset goes back
## to), kept the first time a scene asks: then, with `with_saved`, the panel's saved
## numbers are laid over `live` (the one set every scene flies by). The toy and the space
## scene share them.
static func stock(live: SpaceFlightDef, override_path: String, with_saved: bool) -> SpaceFlightDef:
	if _stock == null:
		_stock = live.duplicate() as SpaceFlightDef
		if with_saved:
			TunableOverrides.apply(live, TunableOverrides.read(override_path))
	return _stock


## These numbers for one ship: `ship` is its FlightDef (ShipStats.from(...).def, or the
## toy's own), `ship_radius` the ball it is bumped as.
func for_ship(ship: FlightDef, ship_radius: float) -> SpaceFlightDef:
	var d := duplicate() as SpaceFlightDef
	var k := ship_factor(ship)
	d.top = top_speed * k
	d.accel = accel_base * k
	d.turn = turn_rate * clampf(ship.turn_accel / 6.0, 0.6, 1.8)      # 6: a hull with no gyro
	d.fuel_max = ship.fuel_max
	d.burn = ship.burn_rate * ship.space_burn
	d.radius = ship_radius
	d.weight = ship.dry_mass + ship.fuel_max
	d.obstacle = obstacle
	return d


## The share of the top speed and the acceleration a ship of this thrust for weight gets.
func ship_factor(ship: FlightDef) -> float:
	var ratio := ship.thrust / maxf(ship.dry_mass + ship.fuel_max, 0.001)
	return clampf(pow(ratio / ref_ratio, ratio_power), ratio_least, ratio_most)
