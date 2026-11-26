class_name FlightDef extends Resource
## The flight numbers of one ship on one planet (tech spec M2, section 4). Milestone 2 has
## one instance, data/flight/launch_toy.tres; from milestone 4 the ship's half comes from
## ShipStats. Units: base-canvas pixels, seconds, mass units.
## The defaults here are the spec's starting numbers; launch_toy.tres holds what has been
## changed since (2026-11-16: a sky 3.5 times taller, with the fuel and thrust to climb it).

@export_group("Planet")
@export var ring_px: float = 19456.0         # distance round the planet; the radius follows from it
@export var flight_gravity: float = 30.0     # px/s^2 at the ground (not the on-foot gravity)
@export var atmo_height: float = 800.0       # px: air, and so drag, below this
@export var air_falloff: float = 1.0         # how fast the air thins with height: density = (1 - height / atmo_height) ^ this. 1 is a straight line; higher keeps the thick air near the ground
@export var drag: float = 0.0083             # per px: falling speed at the ground settles near sqrt(gravity / drag)
## How much of the drag is left when the ship flies nose-first: 1 is none taken off (the
## spec: drag does not care which way the ship points). Sideways-on or tail-first always
## gets the full drag, so a ship coming down on its engines to land is still braked by the air.
@export var streamline: float = 1.0
@export var handover_height: float = 600.0   # px: where the picture changes from strip to circle; no effect on physics

@export_group("Re-entry")
## A ship coming down out of space is pulled into the air (Joey, 2026-11-16: "a big push from
## reentering the atmosphere", a faster descent the player can fight with the engines).
@export var reentry_band: float = 700.0      # px below the top of the air over which the pull acts; strongest at the top, gone at the bottom
@export var reentry_pull: float = 90.0       # px/s^2 toward the planet at the top of the band; 0 switches the pull off
@export var reentry_glow_speed: float = 110.0   # px/s: slower than this in the air, a ship back from space no longer glows
@export var reentry_glow_full: float = 260.0    # px/s: at this speed the glow is at its strongest

@export_group("Ship")
@export var dry_mass: float = 10.0
@export var fuel_max: float = 8.0
@export var thrust: float = 702.0            # lift 1.3 on a full tank
@export var burn_rate: float = 0.2           # fuel per second at full throttle
## Above the air the engines are stronger and thriftier (Joey, 2026-11-16: space flight
## "should be faster and more responsive", and should use half the fuel or less). 1 and 1
## are plain physics: the same engine everywhere.
@export var space_thrust: float = 1.0        # thrust is multiplied by this in space
@export var space_burn: float = 1.0          # and fuel burn by this
@export var space_blend: float = 400.0       # px below the top of the air over which the change comes in
@export var turn_accel: float = 6.0          # rad/s^2
@export var max_spin: float = 2.5            # rad/s
@export var aim_gain: float = 6.0            # pointing the nose: rad/s of turn per radian still to go
@export var ignite_s: float = 1.0            # fire and smoke on the pad before the ship is released
@export var refuel_s: float = 3.0            # landed with the throttle at zero: a full refill takes this long

@export_group("Fuel clouds")
## A band of bright clouds in the top of the air (tech spec M5 section 7): flying through
## one scoops fuel. Where they are comes from the world's seed (FuelClouds).
@export var cloud_low: float = 2300.0        # px above the ground: the band's foot
@export var cloud_high: float = 2700.0       # and its top: under the top of the air
@export var cloud_spacing: float = 1500.0    # px of ring to a cloud
@export var cloud_radius: float = 90.0       # px: the ship's middle this near a cloud's takes it
@export var cloud_fuel: float = 0.12         # share of a full tank one cloud gives
@export var cloud_back_s: float = 60.0       # seconds until a taken cloud is back

@export_group("Landing")
@export var safe_speed: float = 40.0         # px/s
@export var safe_tilt_deg: float = 25.0      # from upright
@export var bounce: float = 0.3              # share of speed kept after a hard landing
@export var assist_height: float = 240.0     # px: landing assist turns the ship upright below this
@export var assist_max_drift: float = 50.0   # px/s sideways: faster than this is flying along the ground, not landing, and the assist leaves the ship alone

@export_group("Assists")
@export var assist_stabilise: bool = true    # releasing the stick stops the rotation
@export var assist_landing: bool = true      # low and coming down slowly, the ship is turned upright; and the TOO FAST warning

@export_group("Feel")
@export var shake_px: float = 3.0            # screen px of camera shake at full power on the pad; fades with the air


## The real ground (tech spec M5 step 23b), set by the flight scene and not saved: how
## many px the ground under a ship at strip x stands above the strip's ground line (below
## it: negative). Not set: the ground is the line. `ground_top`: no ground is higher.
var ground: Callable
var ground_top: float = 0.0


func radius() -> float:
	return ring_px / TAU


## Gravity's strength constant: acceleration at distance r from the centre is mu() / r^2.
func mu() -> float:
	return flight_gravity * radius() * radius()
