class_name Fuelling extends RefCounted
## Filling a ship's tank from the ice in its store (tech spec M5 section 7: "On the ground,
## ice"). Pure: the drones' hose in the world and the Constructor's FUEL button drive it.
## One ice is taken from the store at a time and pumped in as `per_ice` of fuel; a whole
## tank takes `fill_s` seconds whatever its size. The last ice tops the tank off: what it
## held beyond a full tank is lost.

var bank := 0.0                   # fuel bought with ice and not yet pumped


## How many ice a full tank from here would take.
static func ice_to_fill(ship: Ship, per_ice: float) -> int:
	return ceili(maxf(ship.hull.fuel - ship.fuel, 0.0) / maxf(per_ice, 0.001) - 0.0001)


## Pumps for `dt` seconds. False once there is nothing more to do: the tank is full, or
## the store has no ice left and what was bought is in.
func step(ship: Ship, stored: Dictionary[StringName, int], per_ice: float, fill_s: float, dt: float) -> bool:
	var room := ship.hull.fuel - ship.fuel
	if room <= 0.0001:
		ship.fuel = ship.hull.fuel
		bank = 0.0
		return false
	if bank <= 0.0:
		if int(stored.get(&"ice", 0)) <= 0:
			return false
		stored[&"ice"] = int(stored[&"ice"]) - 1
		bank = per_ice
	var pumped := minf(minf(ship.hull.fuel / maxf(fill_s, 0.01) * dt, bank), room)
	ship.fuel += pumped
	bank -= pumped
	return true
