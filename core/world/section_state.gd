class_name SectionState extends RefCounted
## Where each of the crashed ship's buried sections is on its way home (tech spec M4
## section 4), and the beacons the drones leave where one was lifted. A section only ever
## moves one stage forward:
##   BURIED     in the ground as the world made it
##   DUG_OUT    uncovered (Salvage's rule); still where it lay
##   IN_BEAM    lifted out of its place and held by the drones; `rise` says how far it has
##              come (tiles above where it lay), so a game closed mid-lift picks up there
##   AT_BASE    delivered, hanging over the base, not yet repaired
##   REPAIRED   paid for
##   ASSEMBLED  part of the standing ship (all of them at once)
## A section this has never heard of is BURIED, which is also how a version 2 save comes
## in: Salvage then reads DUG_OUT from the tiles, as it always has. Saved as `sections`
## and `beacons` in the save's meta (version 3).

enum { BURIED, DUG_OUT, IN_BEAM, AT_BASE, REPAIRED, ASSEMBLED }
const NAMES: PackedStringArray = ["BURIED", "DUG_OUT", "IN_BEAM", "AT_BASE", "REPAIRED", "ASSEMBLED"]

var beacons: Array[Vector2i] = []                 # canonical cells, in the order they were left
var _stage: Dictionary[StringName, int] = {}
var _rise: Dictionary[StringName, float] = {}


func stage(id: StringName) -> int:
	return _stage.get(id, BURIED)


## Moves a section to the next stage. False, and nothing changes, unless `to` is exactly
## one past where it is; ASSEMBLED is only reached through assemble().
func advance(id: StringName, to: int) -> bool:
	if to != stage(id) + 1 or to >= ASSEMBLED:
		return false
	_stage[id] = to
	if to != IN_BEAM:
		_rise.erase(id)
	return true


## How far a section in the beam has risen, in tiles; 0 for any other stage.
func rise(id: StringName) -> float:
	return _rise.get(id, 0.0) if stage(id) == IN_BEAM else 0.0


func set_rise(id: StringName, tiles: float) -> void:
	if stage(id) == IN_BEAM:
		_rise[id] = maxf(tiles, 0.0)


## How many of `ids` have reached `at_least`.
func count(ids: Array[StringName], at_least: int) -> int:
	var n := 0
	for id in ids:
		if stage(id) >= at_least:
			n += 1
	return n


func all(ids: Array[StringName], at_least: int) -> bool:
	return not ids.is_empty() and count(ids, at_least) == ids.size()


## The whole ship at once: only when every one of `ids` is REPAIRED.
func assemble(ids: Array[StringName]) -> bool:
	if ids.is_empty():
		return false
	for id in ids:
		if stage(id) != REPAIRED:
			return false
	for id in ids:
		_stage[id] = ASSEMBLED
	return true


## The ship is taken apart (the fabricator's TAKE APART): every one of `ids` is REPAIRED
## again, ready to be built. The one way a section goes back. False unless all are ASSEMBLED.
func take_apart(ids: Array[StringName]) -> bool:
	if ids.is_empty():
		return false
	for id in ids:
		if stage(id) != ASSEMBLED:
			return false
	for id in ids:
		_stage[id] = REPAIRED
	return true


## Leaves a beacon; the same cell twice is one beacon.
func add_beacon(cell: Vector2i) -> void:
	if not beacons.has(cell):
		beacons.append(cell)


func clear() -> void:
	_stage.clear()
	_rise.clear()
	beacons.clear()


## The save's form: { "nose": { "stage": 2, "rise": 3.5 }, "cargo": { "stage": 1 } }.
## Sections still BURIED are left out.
func to_data() -> Dictionary:
	var out := {}
	for id: StringName in _stage:
		if _stage[id] == BURIED:
			continue
		var entry := {"stage": _stage[id]}
		if _stage[id] == IN_BEAM:
			entry["rise"] = snappedf(_rise.get(id, 0.0), 0.01)
		out[String(id)] = entry
	return out


## [[x, y], ...]
func beacons_to_data() -> Array:
	var out := []
	for cell in beacons:
		out.append([cell.x, cell.y])
	return out


## Anything that is not a known stage for a named section is skipped (it stays BURIED).
func load_data(sections: Dictionary, beacon_list: Array) -> void:
	clear()
	for key: Variant in sections:
		var entry: Variant = sections[key]
		if not entry is Dictionary:
			continue
		var s := int((entry as Dictionary).get("stage", BURIED))
		if s <= BURIED or s > ASSEMBLED:
			continue
		var id := StringName(str(key))
		_stage[id] = s
		if s == IN_BEAM:
			_rise[id] = maxf(float((entry as Dictionary).get("rise", 0.0)), 0.0)
	for b: Variant in beacon_list:
		if b is Array and (b as Array).size() == 2:
			add_beacon(Vector2i(int(b[0]), int(b[1])))
