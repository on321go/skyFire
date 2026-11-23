class_name FabricatorState extends RefCounted
## The fabricator (tech spec M4D section 3): where it stands once the drones have set it
## down, and the parts it holds. A part in it is
##   HELD      a crate in its list, not paid for
##   PLACED    on the blueprint, faint, not yet paid for
##   REPAIRED  paid for. On the blueprint or back in the list: which, the plan says
##             (Game.plan holds the parts that are on the blueprint and where)
## The crashed ship's base is in the list from the start. When a ship is built the parts
## go into it and the list is empty; the machine stays. Saved as `fabricator` in the
## save's meta (version 4): { "cell": [x, y], "parts": [["base", 0], ["cargo", 2]] },
## with "base_taken": true once a ship has been built: the base section no longer stands
## on the pad as the world made it, whether or not a ship stands there now.
## A save without a cell (one migrated from version 3) gets its machine set down when the
## scene starts: where depends on the ground, which a migration cannot see.

enum { HELD, PLACED, REPAIRED }
const NONE := -1

var cell := Vector2i.ZERO             # its top-left tile; meaningless until is_set
var is_set := false
var zone := 0                         # the zone whose landing ground it stands on (tech spec M5 section 4): 0 home, where the drones first set it down
var base_taken := false               # a ship has been built: the base is part of it, or a crate in here
var ship_built := false               # a ship stands on the pad now
var _ids: Array[StringName] = []      # in the order they came
var _state: Dictionary[StringName, int] = {}


func set_down(at: Vector2i) -> void:
	cell = at
	is_set = true


## The parts it holds, in the order they came.
func ids() -> Array[StringName]:
	return _ids.duplicate()


## NONE if it does not hold that part.
func state(id: StringName) -> int:
	return _state.get(id, NONE)


## Takes a crate in. False if it already holds that part.
func hold(id: StringName) -> bool:
	if _state.has(id):
		return false
	_ids.append(id)
	_state[id] = HELD
	return true


## Takes a part in already on the blueprint and paid for (a ship taken apart). False if
## it already holds that part.
func hold_repaired(id: StringName) -> bool:
	if not hold(id):
		return false
	_state[id] = REPAIRED
	return true


## A held crate goes on the blueprint.
func place(id: StringName) -> bool:
	if state(id) != HELD:
		return false
	_state[id] = PLACED
	return true


## A placed part that is not yet paid for goes back to the list.
func unplace(id: StringName) -> bool:
	if state(id) != PLACED:
		return false
	_state[id] = HELD
	return true


## A placed part is paid for (the caller takes the resources).
func repair(id: StringName) -> bool:
	if state(id) != PLACED:
		return false
	_state[id] = REPAIRED
	return true


## Every part it holds is on the blueprint and paid for, and there is at least one.
func ready_to_build() -> bool:
	for id in _ids:
		if _state[id] != REPAIRED:
			return false
	return not _ids.is_empty()


## These parts have gone into a ship; the rest stay in the list.
func release(gone: Array[StringName]) -> void:
	for id in gone:
		_ids.erase(id)
		_state.erase(id)


## The ship is built: the parts are in it. The machine stays where it is.
func empty() -> void:
	_ids.clear()
	_state.clear()


func clear() -> void:
	empty()
	cell = Vector2i.ZERO
	is_set = false
	zone = 0
	base_taken = false
	ship_built = false


func to_data() -> Dictionary:
	var parts := []
	for id in _ids:
		parts.append([String(id), _state[id]])
	var out := {"parts": parts}
	if is_set:
		out["cell"] = [cell.x, cell.y]
	if zone != 0:
		out["zone"] = zone
	if base_taken:
		out["base_taken"] = true
	if ship_built:
		out["ship_built"] = true
	return out


## Anything malformed is skipped; a part named twice is held once.
func load_data(data: Dictionary) -> void:
	clear()
	base_taken = bool(data.get("base_taken", false))
	zone = int(data.get("zone", 0))
	ship_built = bool(data.get("ship_built", false))
	var at: Variant = data.get("cell")
	if at is Array and (at as Array).size() == 2:
		set_down(Vector2i(int(at[0]), int(at[1])))
	var parts: Variant = data.get("parts", [])
	if not parts is Array:
		return
	for entry: Variant in parts:
		if not entry is Array or (entry as Array).size() != 2:
			continue
		var s := int(entry[1])
		if s < HELD or s > REPAIRED or not hold(StringName(str(entry[0]))):
			continue
		_state[StringName(str(entry[0]))] = s
