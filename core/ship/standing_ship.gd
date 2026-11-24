class_name StandingShip extends RefCounted
## A ship that stands in the world somewhere other than under the fabricator's hands (tech
## spec M5 section 4, step 16): its own plan, what is fitted in its slots, its fuel, the
## zone it is in and the place on that zone's landing ground it stands on. It is tiles in
## the world, as the ship on the build pad is (Game.park sets them; they are in the save's
## edits like any tile). The ship on the build pad is still Game.plan and Game.ship; it
## becomes one of these when it leaves the pad.
## Saved in the save's "ships" after the pad's own: Ship.to_data() with "plan", "zone" and
## "place" added.

const BUILD := &"build"
## Where a ship may stand on a ground besides the build pad (LandingGrounds.places).
const BERTHS: Array[StringName] = [&"berth_0", &"berth_1"]
## Not on a landing ground at all: it stands in the open, where it came down (step 22b;
## Joey, 2026-11-23: "landing anywhere should be something that can be done. Even if its
## not on a flat surface"). Its `cell` is then saved with it: the ground under it may be
## dug afterwards, and it stays where it stood.
const OPEN := &"open"

var plan: ShipPlan
var ship: Ship
var zone := 0
var place := BERTHS[0]
## Not saved: where it stands (its footprint's top-left tile) and its TileSet source, both
## set when its art is made (ArtProvider.add_parked); -1: not yet.
var cell := Vector2i.ZERO
var art := -1
## Not saved: the drones are carrying it to its place (Drones.move_to_berth). It is in
## Game.parked already, so a save made now keeps it, but it is not drawn there and has no
## tiles until it is set down (Game.arrive; a loaded game sets it down at once).
var arriving := false
## In the open: the column its middle came down on, until its art is made and `cell` set
## from the ground there (ArtProvider.add_parked); then `placed`, and `cell` is where it is.
var col := 0
var placed := false


## A ship of this plan, new: nothing fitted, a full tank.
static func make(p_plan: ShipPlan, p_zone: int, p_place: StringName) -> StandingShip:
	var s := StandingShip.new()
	s.plan = p_plan
	s.ship = Ship.new(hull_for(p_plan))
	s.zone = p_zone
	s.place = p_place
	return s


## The hull a plan flies as, named as Game.refresh_ship_hull names the pad's.
static func hull_for(p_plan: ShipPlan) -> HullDef:
	if p_plan.is_anvil():
		return p_plan.hull_def(&"anvil", "ANVIL")
	if p_plan.parts.size() == 1 and StringName(p_plan.parts[0].spec.get("kind", &"")) == &"pod":
		return p_plan.hull_def(&"pod", "POD")
	return p_plan.hull_def(&"custom", "YOUR OWN SHIP")


## Its footprint in tiles: {"size", "solid"} (ShipSpecs.footprint of the whole plan).
## Kept once made: a ship's hull does not change while it stands (it is asked for several
## times a tick, and making it from an Anvil's four parts took 3.7 ms each time: on the
## iPad that pushed a tick past its sixteenth of a second, so the engine ran eight ticks a
## frame to catch up, at 5 frames a second. Joey, 2026-11-24).
var _footprint: Dictionary = {}
var _footprint_of: ShipPlan
var _footprint_parts := -1
func footprint() -> Dictionary:
	if _footprint.is_empty() or _footprint_of != plan or _footprint_parts != plan.parts.size():
		_footprint = ShipSpecs.footprint(plan.spec())
		_footprint_of = plan
		_footprint_parts = plan.parts.size()
	return _footprint


func to_data() -> Dictionary:
	var out := ship.to_data()
	out["plan"] = plan.to_data()
	out["zone"] = zone
	out["place"] = String(place)
	if place == OPEN:
		out["cell"] = [cell.x, cell.y]
	return out


## Null for anything that is not a ship standing on a berth or in the open: no plan, a
## plan whose parts are not all known, a place there is not.
static func from_data(data: Dictionary, library: Dictionary[StringName, Dictionary]) -> StandingShip:
	var saved: Variant = data.get("plan")
	var where := StringName(str(data.get("place", "")))
	var at: Variant = data.get("cell")
	var open := where == OPEN and at is Array and (at as Array).size() == 2
	if not saved is Array or (saved as Array).is_empty() or not (BERTHS.has(where) or open):
		return null
	var p := ShipPlan.new()
	p.load_data(saved, library)
	if p.parts.size() != (saved as Array).size():
		return null
	var s := make(p, int(data.get("zone", 0)), where)
	s.ship.load_data(data)
	if open:
		s.cell = Vector2i(int(at[0]), int(at[1]))
		s.placed = true
	return s
