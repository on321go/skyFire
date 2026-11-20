class_name ShipStats extends RefCounted
## What a built ship can do: its flight numbers and the Constructor's three gauges (tech
## spec M4 section 6). Everything is the plain sum of the hull and what is fitted:
##   thrust     the engines' (ComponentDef.bonus times the rarity's power)
##   fuel       the tanks'
##   turning    the hull's own, raised by each gyro's share
##   weight     the hull's plus every module's
## `def` is the launch toy's FlightDef with those four things (and only those) replaced, so
## the air, re-entry and space numbers are exactly the toy's. Nothing else multiplies a
## module's rarity.

# The gauges' verdict bands (the words are section 6's).
const LIFT_FLIES := 1.0           # under this it cannot leave the ground
const LIFT_WELL := 1.5
const LIFT_ROCKET := 2.5
const BURN_SPACE_S := 45.0        # seconds of full throttle: under this it is a hop
const BURN_BACK_S := 100.0        # and from this it reaches space and comes back under power
const TURN_STEADY := 4.5          # rad/s^2
const TURN_NIMBLE := 7.5

var def: FlightDef                # ready for the flight model
var lift: float                   # thrust over weight on a full tank, at the ground
var burn_s: float                 # seconds of full throttle the fuel lasts
var turn: float                   # rad/s^2
var mass_full: float              # weight with full tanks


static func from(ship: Ship, defs: Dictionary[StringName, ComponentDef], flight: FlightDef) -> ShipStats:
	var s := ShipStats.new()
	var thrust := 0.0
	var fuel := 0.0
	var turn_share := 0.0
	var spin_share := 0.0
	var mass := ship.hull.mass
	for m in ship.modules():
		var d: ComponentDef = defs.get(m.type)
		if d == null:
			continue
		var power := Rarity.power(m.rarity)
		mass += d.mass
		match m.type:
			&"engine":
				thrust += d.bonus * power
			&"tank":
				fuel += d.bonus * power
			&"gyro":
				turn_share += d.bonus * power
				spin_share += d.bonus_b * power
	s.def = flight.duplicate() as FlightDef
	s.def.thrust = thrust
	s.def.fuel_max = fuel
	s.def.dry_mass = mass
	s.def.turn_accel = ship.hull.turn_accel * (1.0 + turn_share)
	s.def.max_spin = ship.hull.max_spin * (1.0 + spin_share)
	s.mass_full = mass + fuel
	s.lift = thrust / (s.mass_full * flight.flight_gravity)
	s.burn_s = fuel / flight.burn_rate if flight.burn_rate > 0.0 else 0.0
	s.turn = s.def.turn_accel
	return s


func can_fly() -> bool:
	return lift >= LIFT_FLIES and burn_s > 0.0


func lift_word() -> String:
	if def.thrust <= 0.0:
		return "NO ENGINE"
	if lift < LIFT_FLIES:
		return "TOO HEAVY TO LIFT OFF"
	if lift < LIFT_WELL:
		return "STRAINS"
	if lift < LIFT_ROCKET:
		return "FLIES WELL"
	return "ROCKET"


func range_word() -> String:
	if burn_s <= 0.0:
		return "NO FUEL"
	if burn_s < BURN_SPACE_S:
		return "HOP"
	if burn_s < BURN_BACK_S:
		return "SPACE"
	return "SPACE AND BACK"


func handling_word() -> String:
	if turn < TURN_STEADY:
		return "SLUGGISH"
	if turn < TURN_NIMBLE:
		return "STEADY"
	return "NIMBLE"
