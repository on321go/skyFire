class_name Ship extends RefCounted
## A hull and what is fitted in its slots (tech spec M4 section 6). Engine slots take
## engines only; the open slots take any other module. Saved as `ship` in the save's meta.

var hull: HullDef
## What is in its tank, of hull.fuel (tech spec M5 section 7): a flight starts with this
## and brings back what is left. A new ship is full; it is filled with ice (Fuelling).
var fuel: float
## Never built yet (the fabricator's next ship, once the last has left the pad): whatever
## hull it is given, its tank is full, as a newly built ship's is. Drones clears it when
## the ship is built. Saved.
var fresh := false
var _slots: Array[Item] = []


func _init(p_hull: HullDef) -> void:
	hull = p_hull
	fuel = hull.fuel
	_slots.resize(hull.slot_count())


## Another hull under the same ship (a ship built to another plan). Whatever is fitted
## that no longer fits its slot is handed back, for the store.
func set_hull(p_hull: HullDef) -> Array[Item]:
	var loose: Array[Item] = []
	var old := _slots.duplicate()
	hull = p_hull
	fuel = hull.fuel if fresh else minf(fuel, hull.fuel)      # the fuel it had, as far as the new tank holds it
	_slots.clear()
	_slots.resize(hull.slot_count())
	for i in old.size():
		if old[i] == null:
			continue
		if can_fit(i, old[i]):
			_slots[i] = old[i]
		else:
			loose.append(old[i])
	return loose


func item(index: int) -> Item:
	return _slots[index] if index >= 0 and index < _slots.size() else null


## Whether this module may go in that slot (whatever is there now).
func can_fit(index: int, module: Item) -> bool:
	if module == null or index < 0 or index >= _slots.size() or not Item.SHIP_TYPES.has(module.type):
		return false
	return (module.type == &"engine") == hull.is_engine_slot(index)


## Fits a module and returns what was in the slot (null if it was empty). If it does not
## fit, nothing changes and the module itself is handed back.
func fit(index: int, module: Item) -> Item:
	if not can_fit(index, module):
		return module
	var old := _slots[index]
	_slots[index] = module
	return old


## Empties a slot and returns what was there.
func remove(index: int) -> Item:
	var old := item(index)
	if old != null:
		_slots[index] = null
	return old


func modules() -> Array[Item]:
	var out: Array[Item] = []
	for m in _slots:
		if m != null:
			out.append(m)
	return out


## The save's form: { "hull": "anvil", "fuel": 12.5, "slots": [["engine", 0], null, ...] }.
func to_data() -> Dictionary:
	var slots := []
	for m in _slots:
		slots.append(null if m == null else m.to_array())
	var out := {"hull": String(hull.id), "fuel": fuel, "slots": slots}
	if fresh:
		out["fresh"] = true
	return out


## Replaces what is fitted with a saved ship's. Anything that does not fit its slot (an
## older build's layout, a module kind not built yet) is left out. The hull is not changed.
func load_data(data: Dictionary) -> void:
	_slots.fill(null)
	var saved: Variant = data.get("fuel")            # a save from before fuel was kept: a full tank
	fuel = clampf(float(saved), 0.0, hull.fuel) if saved is float or saved is int else hull.fuel
	fresh = bool(data.get("fresh", false))
	if fresh:
		fuel = hull.fuel
	var slots: Variant = data.get("slots", [])
	if not slots is Array:
		return
	for i in mini((slots as Array).size(), _slots.size()):
		if slots[i] is Array:
			var m := Item.from_array(slots[i])
			if can_fit(i, m):
				_slots[i] = m
