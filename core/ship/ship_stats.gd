class_name ShipStats extends RefCounted
## What a built ship can do: its flight numbers and the Constructor's three gauges (tech
## spec M4 section 6, as changed by Joey 2026-11-20). **A bare hull flies; each module adds
## to one thing and takes nothing from another:**
##   thrust     the hull's own, plus what each engine adds (ComponentDef.ladder)
##   fuel       the hull's; each tank makes it last longer (a lower burn rate), not weigh more
##   turning    the hull's own, raised by each gyro's share
##   weight     the hull's: modules weigh nothing
## `def` is the launch toy's FlightDef with thrust, fuel, burn rate, weight and turning
## replaced and nothing else, so the air, re-entry and space numbers are exactly the toy's.

# The gauges' verdict bands.
const LIFT_FLIES := 1.0           # under this it cannot leave the ground
const LIFT_WELL := 2.0            # a bare Anvil is 1.47: it strains
const LIFT_ROCKET := 3.5          # the free toy's Anvil is 3.14
const BURN_SPACE_S := 100.0       # seconds of full throttle: under this it is a hop
const BURN_BACK_S := 200.0        # from this it reaches space and comes back under power (a bare Anvil has 120)
const TURN_STEADY := 5.0          # rad/s^2 (a bare Anvil has 6)
const TURN_NIMBLE := 8.0

var def: FlightDef                # ready for the flight model
var lift: float                   # thrust over weight on a full tank, at the ground
var burn_s: float                 # seconds of full throttle the fuel lasts
var turn: float                   # rad/s^2


static func from(ship: Ship, defs: Dictionary[StringName, ComponentDef], flight: FlightDef) -> ShipStats:
	var s := ShipStats.new()
	var hull := ship.hull
	var thrust := hull.thrust
	var lasts := 1.0
	var turn_share := 0.0
	var spin_share := 0.0
	var mass := hull.mass
	for m in ship.modules():
		var d: ComponentDef = defs.get(m.type)
		if d == null:
			continue
		mass += d.mass
		match m.type:
			&"engine":
				thrust += d.amount(m.rarity)
			&"tank":
				lasts += d.amount(m.rarity)
			&"gyro":
				turn_share += d.amount(m.rarity)
				spin_share += d.bonus_b * Rarity.power(m.rarity)
	s.def = flight.duplicate() as FlightDef
	s.def.thrust = thrust
	s.def.fuel_max = hull.fuel
	s.def.burn_rate = flight.burn_rate / lasts
	s.def.dry_mass = mass
	s.def.turn_accel = hull.turn_accel * (1.0 + turn_share)
	s.def.max_spin = hull.max_spin * (1.0 + spin_share)
	s.lift = thrust / ((mass + hull.fuel) * flight.flight_gravity)
	s.burn_s = hull.fuel / s.def.burn_rate if s.def.burn_rate > 0.0 else 0.0
	s.turn = s.def.turn_accel
	return s


func can_fly() -> bool:
	return lift >= LIFT_FLIES and burn_s > 0.0


func lift_word() -> String:
	if lift < LIFT_FLIES:
		return "TOO HEAVY TO LIFT OFF"
	if lift < LIFT_WELL:
		return "STRAINS"
	if lift < LIFT_ROCKET:
		return "FLIES WELL"
	return "ROCKET"


func range_word() -> String:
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
