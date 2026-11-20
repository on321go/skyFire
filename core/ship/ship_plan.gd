class_name ShipPlan extends RefCounted
## A ship as a plan (tech spec M4D section 6): a list of parts, each a hull spec (its rows
## of hull cells, HullBuilder's characters), a place on the fabricator's grid, and whether
## it is flipped left to right. The crashed Anvil is one such plan, with its four sections
## in their drawn places (anvil()); free placing makes others. Pure: no scene, no art.
##
## What may be built (problems(): empty means it may; the words are shown to the player):
##   every part inside the grid, and no two parts in the same cell;
##   1. every part joined to the rest along an edge (the ship is one piece);
##   2. a cabin (a part whose spec says "cabin": the Anvil's base, a pod's);
##   3. engines (cells with a bell, 'E'), and nothing in the column under any of them.
##
## What follows from a plan: its merged rows (for HullBuilder and the footprint), and its
## HullDef, the numbers it flies with. Those scale from the Anvil, which comes out exactly
## as data/ships/anvil.tres has it (Joey, 2026-11-20: "a good start"):
##   engine slots   one for each bell
##   bare thrust    THRUST_PER_BELL a bell
##   mass, fuel     in proportion to hull cells
##   open slots     one for every CELLS_PER_SLOT cells, rounded up
##   turning        falls with the square root of size

const GRID := Vector2i(14, 10)        # hull cells: FabricatorSite.GRID_TILES in cells
const REF_CELLS := 28.0               # the Anvil: 28 hull cells ...
const REF_MASS := 10.0                # ... weigh this ...
const REF_FUEL := 24.0                # ... carry this ...
const REF_TURN := 6.0                 # ... and turn like this
const REF_SPIN := 2.5
const THRUST_PER_BELL := 500.0
const CELLS_PER_SLOT := 5.0

const OUTSIDE := "KEEP EVERY PART INSIDE THE GRID"
const OVERLAP := "TWO PARTS ARE IN THE SAME PLACE"
const APART := "EVERY PART MUST TOUCH ANOTHER"
const NO_CABIN := "THE SHIP NEEDS A CABIN"
const NO_ENGINES := "THE SHIP NEEDS ENGINES"
const BLOCKED := "NOTHING CAN BE UNDER AN ENGINE"

## Left for right: the wedges that change when a part is flipped.
const FLIPPED := {"1": "2", "2": "1", "3": "4", "4": "3", "q": "v", "v": "q", "r": "u", "u": "r", "j": "n", "n": "j", "k": "m", "m": "k"}


class Part extends RefCounted:
	var id: StringName
	var spec: Dictionary              # its HullBuilder spec, as drawn (unflipped)
	var at: Vector2i                  # its top-left cell on the grid
	var flip: bool

	## Its rows as placed: mirrored if it is flipped.
	func rows() -> PackedStringArray:
		var out := PackedStringArray()
		for row: String in spec["rows"]:
			if not flip:
				out.append(row)
				continue
			var line := ""
			for i in range(row.length() - 1, -1, -1):
				line += String(ShipPlan.FLIPPED.get(row[i], row[i]))
			out.append(line)
		return out

	func size() -> Vector2i:
		var r := PackedStringArray(spec["rows"])
		return Vector2i(r[0].length(), r.size())

	## The grid cells its hull fills, and the character in each.
	func cells() -> Dictionary[Vector2i, String]:
		var out: Dictionary[Vector2i, String] = {}
		var r := rows()
		for y in r.size():
			for x in r[y].length():
				if r[y][x] != ".":
					out[at + Vector2i(x, y)] = r[y][x]
		return out


var parts: Array[Part] = []


## The crashed Anvil as it was built: its four sections in their drawn places.
static func anvil() -> ShipPlan:
	var plan := ShipPlan.new()
	var places := ShipSpecs.anvil_blueprint()
	for spec in ShipSpecs.anvil_sections():
		plan.add(spec, places[spec["id"]])
	return plan


## Puts a part on the plan. Nothing is checked here: problems() says what is wrong.
func add(spec: Dictionary, at: Vector2i, flip: bool = false) -> Part:
	var p := Part.new()
	p.id = spec["id"]
	p.spec = spec
	p.at = at
	p.flip = flip
	parts.append(p)
	return p


func find(id: StringName) -> Part:
	for p in parts:
		if p.id == id:
			return p
	return null


## Takes a part off the plan. False if it is not on it.
func remove(id: StringName) -> bool:
	var p := find(id)
	if p == null:
		return false
	parts.erase(p)
	return true


## Every hull cell of the plan and its character. Where two parts overlap, the later wins.
func cells() -> Dictionary[Vector2i, String]:
	var out: Dictionary[Vector2i, String] = {}
	for p in parts:
		out.merge(p.cells(), true)
	return out


## The smallest rectangle of cells that holds every part's hull; empty with no parts.
func bounds() -> Rect2i:
	var all := cells()
	if all.is_empty():
		return Rect2i()
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c: Vector2i in all:
		lo = lo.min(c)
		hi = hi.max(c)
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## The plan as one hull's rows, from the top-left of its bounds: what HullBuilder draws
## and ShipSpecs.footprint() measures.
func rows() -> PackedStringArray:
	var all := cells()
	var b := bounds()
	var out := PackedStringArray()
	for y in b.size.y:
		var line := ""
		for x in b.size.x:
			line += all.get(b.position + Vector2i(x, y), ".")
		out.append(line)
	return out


func cell_count() -> int:
	return cells().size()


## Engine bells: the cells with one under them.
func bells() -> int:
	var n := 0
	for ch: String in cells().values():
		if ch == "E":
			n += 1
	return n


## What is wrong with the plan, in the player's words, most basic first; empty: it may be built.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary[Vector2i, int] = {}         # cell -> the part that fills it
	var outside := false
	var overlap := false
	for i in parts.size():
		for c: Vector2i in parts[i].cells():
			outside = outside or c.x < 0 or c.y < 0 or c.x >= GRID.x or c.y >= GRID.y
			overlap = overlap or seen.has(c)
			seen[c] = i
	if outside:
		out.append(OUTSIDE)
	if overlap:
		out.append(OVERLAP)
	if not _one_piece(seen):
		out.append(APART)
	var cabin := false
	for p in parts:
		cabin = cabin or bool(p.spec.get("cabin", false))
	if not cabin:
		out.append(NO_CABIN)
	var all := cells()
	var engines := 0
	var blocked := false
	var low := bounds().end.y
	for c: Vector2i in all:
		if all[c] != "E":
			continue
		engines += 1
		for y in range(c.y + 1, low):
			blocked = blocked or all.has(Vector2i(c.x, y))
	if engines == 0:
		out.append(NO_ENGINES)
	elif blocked:
		out.append(BLOCKED)
	return out


func ok() -> bool:
	return not parts.is_empty() and problems().is_empty()


## True if every part can be reached from the first through parts that share an edge.
func _one_piece(owner: Dictionary[Vector2i, int]) -> bool:
	if parts.size() <= 1:
		return true
	var joined: Dictionary[int, Array] = {}
	for c: Vector2i in owner:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if owner.has(c + d) and owner[c + d] != owner[c]:
				joined.get_or_add(owner[c], []).append(owner[c + d])
				joined.get_or_add(owner[c + d], []).append(owner[c])
	var reached := {0: true}
	var todo: Array[int] = [0]
	while not todo.is_empty():
		for other: int in joined.get(todo.pop_back(), []):
			if not reached.has(other):
				reached[other] = true
				todo.append(other)
	return reached.size() == parts.size()


## The numbers this plan flies with and the slots it has, scaled from the Anvil.
func hull_def(id: StringName = &"custom", title: String = "CUSTOM") -> HullDef:
	var def := HullDef.new()
	var size := maxf(cell_count(), 1.0) / REF_CELLS
	def.id = id
	def.title = title
	def.engine_slots = bells()
	def.thrust = THRUST_PER_BELL * bells()
	def.mass = REF_MASS * size
	def.fuel = REF_FUEL * size
	def.open_slots = ceili(cell_count() / CELLS_PER_SLOT)
	def.turn_accel = REF_TURN / sqrt(size)
	def.max_spin = REF_SPIN / sqrt(size)
	return def


## The save's form: [{ "id": "nose", "at": [0, 0], "flip": false }, ...].
func to_data() -> Array:
	var out := []
	for p in parts:
		out.append({"id": String(p.id), "at": [p.at.x, p.at.y], "flip": p.flip})
	return out


## `library`: the spec of every part there is, by id. A part it does not know, or an entry
## that is malformed, is skipped.
func load_data(data: Array, library: Dictionary[StringName, Dictionary]) -> void:
	parts.clear()
	for entry: Variant in data:
		if not entry is Dictionary:
			continue
		var id := StringName(str((entry as Dictionary).get("id", "")))
		var at: Variant = (entry as Dictionary).get("at")
		if library.has(id) and at is Array and (at as Array).size() == 2 and find(id) == null:
			add(library[id], Vector2i(int(at[0]), int(at[1])), bool((entry as Dictionary).get("flip", false)))
