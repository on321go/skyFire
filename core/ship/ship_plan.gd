class_name ShipPlan extends RefCounted
## A ship as a plan (tech spec M4D section 6): a list of parts, each a hull spec (its rows
## of hull cells, HullBuilder's characters), a place on the fabricator's grid, and whether
## it is flipped left to right. The crashed Anvil is one such plan, with its four sections
## in their drawn places (anvil()); free placing makes others. Pure: no scene, no art.
##
## What may be built (problems(): empty means it may; the words are shown to the player):
##   every part inside the grid;
##   parts may overlap (Joey, 2026-11-21: "What if we allow overlapping of parts"), the
##   later one in the list lying on top: the cells a shaped part only keeps clear overlap
##   anything; hull may lie on hull so long as no part has more than half its hull cells
##   on the parts under it (so a part being put down needs half of itself on open
##   squares, and what is already there never becomes wrong), and no cell with an
##   engine's bell is shared at all;
##   1. every part joined to the rest along an edge (the ship is one piece);
##   2. a cabin: a part with a window to fly from (its spec says "cabin": a nose, a cabin);
##   3. engines (cells with a bell, 'E'), and nothing in the column under any of them.
##
## A part may sit half a cell to the right of its square (Part.half; Joey, 2026-11-22: "We
## should allow a half or full click over so noses are easier to center": a part an odd
## number of cells wide never centres on one an even number wide). Half a cell is one 16 px
## tile, so a ship still stands on the world's tiles. Sideways only: an engine's bells hang
## a fixed way under its cells. So every rule above is counted in half cells (Part.fine):
## each cell is two of them, side by side.
##
## What follows from a plan: its merged rows (for HullBuilder and the footprint), and its
## HullDef, the numbers it flies with. **Every part has its own numbers and the ship's are
## their sum** (Joey, 2026-11-20: "Stats could just be made part specific and the total
## becomes your total ship stats"). A part's come from its shape unless its spec's "stats"
## says otherwise (any of mass, fuel, thrust, engine_slots, open_slots: what makes a found
## part special). From its shape, so that the Anvil comes out exactly as
## data/ships/anvil.tres has it ("a good start"):
##   engine slots   one for each bell
##   bare thrust    THRUST_PER_BELL a bell
##   mass, fuel     in proportion to hull cells
##   open slots     a share of one for every CELLS_PER_SLOT cells; the ship's total is rounded up
## Turning is the one number that is not a sum: it falls with the square root of the
## ship's mass.

const GRID := Vector2i(14, 16)        # hull cells: FabricatorSite.GRID_TILES in cells. It was 10 tall until Joey built on it (2026-11-20: "I dont think the grid is high enough")
const SNAP_AT := Vector2i(4, 5)       # where SNAP puts the Anvil's top-left: the middle of the grid
const REF_CELLS := 28.0               # the Anvil: 28 hull cells ...
const REF_MASS := 10.0                # ... weigh this ...
const REF_FUEL := 24.0                # ... carry this ...
const REF_TURN := 6.0                 # ... and turn like this
const REF_SPIN := 2.5
const THRUST_PER_BELL := 500.0
const CELLS_PER_SLOT := 5.0
const MIN_OPEN_SLOTS := 5             # the least open slots any ship has, besides its engines' (Joey, 2026-11-22, after building the Delta: "beyond the engines each ship at least 5 upgrade slots", "so all ships can be upgraded a lot")

const BELLS := "EB"                   # the cells with an engine's bell under them: 'E' (HullBuilder draws the bell), 'B' (the part's own features do: the pod)
const CLEAR := "_"                    # a cell a part keeps clear round its shape: its own, never hull (ShipSpecs.test_parts)
const OUTSIDE := "KEEP EVERY PART INSIDE THE GRID"
const COVERED := "NO MORE THAN HALF OF A PART CAN OVERLAP"
const ON_BELL := "THE BELL END OF AN ENGINE CANNOT OVERLAP"
const APART := "EVERY PART MUST TOUCH ANOTHER"
const NO_CABIN := "THE SHIP NEEDS A NOSE OR CABIN WITH A WINDOW"
const NO_ENGINES := "THE SHIP NEEDS ENGINES"
const BLOCKED := "NOTHING CAN BE UNDER AN ENGINE"

## Left for right: the wedges that change when a part is flipped.
const FLIPPED := {"1": "2", "2": "1", "3": "4", "4": "3", "q": "v", "v": "q", "r": "u", "u": "r", "j": "n", "n": "j", "k": "m", "m": "k"}
## Top for bottom: the same for a part turned over (Part.flip_v).
const UPENDED := {"1": "4", "4": "1", "2": "3", "3": "2", "q": "m", "m": "q", "r": "n", "n": "r", "u": "j", "j": "u", "v": "k", "k": "v"}


class Part extends RefCounted:
	var id: StringName
	var spec: Dictionary              # its HullBuilder spec, as drawn (unflipped)
	var at: Vector2i                  # its top-left cell on the grid
	var flip: bool
	var flip_v: bool                  # top for bottom (Joey, 2026-11-21: "I would like to flip pieces vertical and horizontal"); never a part with a bell
	var half: bool                    # half a cell to the right of `at`

	## Its left edge, in half cells.
	func x2() -> int:
		return at.x * 2 + (1 if half else 0)

	## Its cells in half cells: (half-cell column, row) -> character, two for each cell.
	## `hull`: only its hull, not the cells it keeps clear. What the plan's rules count.
	func fine(hull: bool) -> Dictionary[Vector2i, String]:
		var out: Dictionary[Vector2i, String] = {}
		var from := hull_cells() if hull else cells()
		var shift := 1 if half else 0
		for c: Vector2i in from:
			out[Vector2i(c.x * 2 + shift, c.y)] = from[c]
			out[Vector2i(c.x * 2 + shift + 1, c.y)] = from[c]
		return out

	## Its rows as placed: mirrored if it is flipped, turned over if it is flipped top for bottom.
	func rows() -> PackedStringArray:
		var out := PackedStringArray()
		for row: String in spec["rows"]:
			var line := ""
			for i in row.length():
				var ch := row[row.length() - 1 - i] if flip else row[i]
				if flip:
					ch = String(ShipPlan.FLIPPED.get(ch, ch))
				line += String(ShipPlan.UPENDED.get(ch, ch)) if flip_v else ch
			out.append(line)
		if flip_v:
			out.reverse()
		return out

	func size() -> Vector2i:
		var r := PackedStringArray(spec["rows"])
		return Vector2i(r[0].length(), r.size())

	## Its own numbers: {mass, fuel, thrust, engine_slots, open_slots}. From its shape,
	## unless its spec's "stats" gives one outright. open_slots is a fraction here.
	func stats() -> Dictionary:
		var n := 0
		var bells := 0
		for row: String in spec["rows"]:
			n += row.length() - row.count(".") - row.count(ShipPlan.CLEAR)
			bells += row.count("E") + row.count("B")
		var out := {"mass": ShipPlan.REF_MASS * n / ShipPlan.REF_CELLS, "fuel": ShipPlan.REF_FUEL * n / ShipPlan.REF_CELLS,
			"thrust": ShipPlan.THRUST_PER_BELL * bells, "engine_slots": bells, "open_slots": n / ShipPlan.CELLS_PER_SLOT}
		out.merge(spec.get("stats", {}), true)
		return out

	## The grid cells that are hull (not the ones it only keeps clear), and the character in each.
	func hull_cells() -> Dictionary[Vector2i, String]:
		var out := cells()
		for c: Vector2i in out.keys():
			if out[c] == ShipPlan.CLEAR:
				out.erase(c)
		return out

	## The grid cells it fills, and the character in each. A shaped part fills the whole box
	## round its shape: the cells its shape leaves open are CLEAR ('_'), its own, not
	## hull. They may lie over or under anything, and they join it to nothing.
	func cells() -> Dictionary[Vector2i, String]:
		var out: Dictionary[Vector2i, String] = {}
		var r := rows()
		for y in r.size():
			for x in r[y].length():
				if r[y][x] != ".":
					out[at + Vector2i(x, y)] = r[y][x]
		return out


var parts: Array[Part] = []


## The crashed Anvil as it was built: its four sections in their drawn places, its
## top-left cell at `at` (SNAP_AT: in the middle of the grid, where snapping puts it).
static func anvil(at: Vector2i = Vector2i.ZERO) -> ShipPlan:
	var plan := ShipPlan.new()
	var places := ShipSpecs.anvil_blueprint()
	for spec in ShipSpecs.anvil_sections():
		plan.add(spec, at + places[spec["id"]])
	return plan


## True if this is the Anvil as it crashed, wherever on the grid it sits: its four
## sections in their places, with or without a delta fin in either of its fins' places
## (ShipSpecs.anvil_fins) and nothing else.
func is_anvil() -> bool:
	var places := ShipSpecs.anvil_blueprint()
	var nose := find(&"nose")
	if nose == null:
		return false
	var origin := nose.at - places[&"nose"]
	var sections := 0
	for p in parts:
		if p.flip_v or p.half:
			return false
		if places.has(p.id):
			if p.flip or p.at != origin + places[p.id]:
				return false
			sections += 1
		elif p.spec.get("kind", p.id) == &"delta" and [p.at - origin, p.flip] in ShipSpecs.anvil_fins():
			continue
		else:
			return false
	return sections == places.size()


## Slides every part by the same amount.
func shift(by: Vector2i) -> void:
	for p in parts:
		p.at += by


## True if a part may be flipped top for bottom: any without an engine's bell (thrust
## runs one way, along the nose, so a bell stays down).
static func can_upend(spec: Dictionary) -> bool:
	for row: String in spec["rows"]:
		if row.contains("E") or row.contains("B"):
			return false
	return true


## Puts a part on the plan. Nothing is checked here: problems() says what is wrong.
func add(spec: Dictionary, at: Vector2i, flip: bool = false, flip_v: bool = false, half: bool = false) -> Part:
	var p := Part.new()
	p.id = spec["id"]
	p.spec = spec
	p.at = at
	p.half = half
	p.flip = flip
	p.flip_v = flip_v and ShipPlan.can_upend(spec)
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


## Every hull cell of the plan and its character (cells only kept clear are not among
## them). Where two parts overlap, the later wins. In whole cells: a part half a cell over
## is counted on its own square (`at`), so this is for counting and for the merged rows,
## not for the rules (fine_hull()).
func cells() -> Dictionary[Vector2i, String]:
	var out: Dictionary[Vector2i, String] = {}
	for p in parts:
		out.merge(p.hull_cells(), true)
	return out


## Every cell any part fills, hull or kept clear.
func filled() -> Dictionary[Vector2i, String]:
	var out: Dictionary[Vector2i, String] = {}
	for p in parts:
		out.merge(p.cells(), true)
	return out


## Every hull cell of the plan in half cells (Part.fine), later parts over earlier.
func fine_hull() -> Dictionary[Vector2i, String]:
	var out: Dictionary[Vector2i, String] = {}
	for p in parts:
		out.merge(p.fine(true), true)
	return out


## The smallest rectangle of cells that holds every part's hull; empty with no parts. A
## part half a cell over may leave half a cell of it empty at either side.
func bounds() -> Rect2i:
	var all := fine_hull()
	if all.is_empty():
		return Rect2i()
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c: Vector2i in all:
		lo = lo.min(c)
		hi = hi.max(c)
	var left := floori(lo.x / 2.0)
	return Rect2i(left, lo.y, floori(hi.x / 2.0) - left + 1, hi.y - lo.y + 1)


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
		if BELLS.contains(ch):
			n += 1
	return n


## What is wrong with the plan, in the player's words, most basic first; empty: it may be built.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary[Vector2i, int] = {}         # cell -> a part that fills it, hull or kept clear
	var hull := _hull_owners()
	var outside := false
	for i in parts.size():
		for c: Vector2i in parts[i].fine(false):
			outside = outside or c.x < 0 or c.y < 0 or c.x >= GRID.x * 2 or c.y >= GRID.y
			seen[c] = i
	if outside:
		out.append(OUTSIDE)
	out.append_array(overlap_problems())
	if not _one_piece(hull):                         # joined hull to hull: a kept-clear cell joins nothing
		out.append(APART)
	var cabin := false
	for p in parts:
		cabin = cabin or bool(p.spec.get("cabin", false))
	if not cabin:
		out.append(NO_CABIN)
	var all := fine_hull()
	var engines := 0
	var blocked := false
	var low := bounds().end.y
	for c: Vector2i in all:
		if not BELLS.contains(all[c]):
			continue
		engines += 1
		for y in range(c.y + 1, low):
			blocked = blocked or seen.has(Vector2i(c.x, y))      # hull, or the box of a shaped part
	if engines == 0:
		out.append(NO_ENGINES)
	elif blocked:
		out.append(BLOCKED)
	return out


func ok() -> bool:
	return not parts.is_empty() and problems().is_empty()


## What is wrong with how the parts overlap: COVERED if any part has more than half its
## hull cells on the hull of parts under it (earlier in the list), ON_BELL if a cell with
## a bell is shared with any part.
func overlap_problems() -> PackedStringArray:
	var hull := _hull_owners()
	var covered := false
	var on_bell := false
	for i in parts.size():
		var own := parts[i].fine(true)
		var on_others := 0
		for c: Vector2i in own:
			on_bell = on_bell or (ShipPlan.BELLS.contains(own[c]) and hull[c].size() > 1)
			if int(hull[c][0]) < i:                  # the owners are in the list's order: the first is the lowest
				on_others += 1
		covered = covered or on_others * 2 > own.size()
	var out := PackedStringArray()
	if covered:
		out.append(COVERED)
	if on_bell:
		out.append(ON_BELL)
	return out


## Every half cell of hull and the parts (their places in `parts`) whose hull is in it.
func _hull_owners() -> Dictionary[Vector2i, Array]:
	var out: Dictionary[Vector2i, Array] = {}
	for i in parts.size():
		for c: Vector2i in parts[i].fine(true):
			out.get_or_add(c, []).append(i)
	return out


## True if every part can be reached from the first through parts that share an edge or a cell.
func _one_piece(owners: Dictionary[Vector2i, Array]) -> bool:
	if parts.size() <= 1:
		return true
	var joined: Dictionary[int, Array] = {}
	for c: Vector2i in owners:
		for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN]:
			for a: int in owners[c]:
				for b: int in owners.get(c + d, []):
					if a != b:
						joined.get_or_add(a, []).append(b)
						joined.get_or_add(b, []).append(a)
	var reached := {0: true}
	var todo: Array[int] = [0]
	while not todo.is_empty():
		for other: int in joined.get(todo.pop_back(), []):
			if not reached.has(other):
				reached[other] = true
				todo.append(other)
	return reached.size() == parts.size()


## The numbers this plan flies with and the slots it has: the sum of its parts' own.
func hull_def(id: StringName = &"custom", title: String = "CUSTOM") -> HullDef:
	var def := HullDef.new()
	var total := {"mass": 0.0, "fuel": 0.0, "thrust": 0.0, "engine_slots": 0.0, "open_slots": 0.0}
	for p in parts:
		var own := p.stats()
		for key: String in total:
			total[key] += float(own[key])
	var size := maxf(float(total["mass"]), 0.01) / REF_MASS
	def.id = id
	def.title = title
	def.engine_slots = roundi(total["engine_slots"])
	def.thrust = total["thrust"]
	def.mass = total["mass"]
	def.fuel = total["fuel"]
	# and never fewer than MIN_OPEN_SLOTS, however small the ship (Joey, 2026-11-22)
	def.open_slots = maxi(ceili(float(total["open_slots"]) - 0.0001), MIN_OPEN_SLOTS)
	def.turn_accel = REF_TURN / sqrt(size)
	def.max_spin = REF_SPIN / sqrt(size)
	return def


## Where every engine bell of a hull spec hangs from, in its cells: (the bell's middle, the
## hull's underside there). A bell is under each 'E' cell, and wherever the spec has a
## "bell" feature (a hull stood on its tail, such as the pod, has its bells as features:
## the launch showed no flame under them until this was asked instead of the 'E' cells
## alone; Joey, 2026-11-21: "with the normal 3 engines it comes with I still had no
## exhaust, or fire"). What the launch lights a flame under.
static func nozzles(hull_spec: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var hull_rows := PackedStringArray(hull_spec["rows"])
	for r in hull_rows.size():
		for c in hull_rows[r].length():
			if hull_rows[r][c] == "E":
				out.append(Vector2(c + 0.5, r + 1.0))
	for f: Dictionary in hull_spec.get("features", []):
		if f["type"] == "bell":
			out.append(Vector2(float(f["x"]), float(f["y"])))
	return out


## The plan as one HullBuilder spec: its merged rows, and every part's shapes and features
## (fins, windows, bells) moved to where the part is and mirrored if it is flipped. So the
## whole ship is drawn as one hull: one outline, one frame, panelling across the seams.
func spec(name: String = "SHIP") -> Dictionary:
	var origin := bounds().position
	var shapes: Array = []
	var features: Array = []
	for p in parts:
		var off := Vector2(p.at - origin) + Vector2(0.5 if p.half else 0.0, 0.0)
		var wide := float(p.size().x)
		var tall := float(p.size().y) if p.flip_v else -1.0
		for flat: Array in p.spec.get("shapes", []):
			shapes.append(_moved(flat, off, wide, p.flip, tall))
		for f: Dictionary in p.spec.get("features", []):
			var g := f.duplicate()
			if g.has("poly"):
				g["poly"] = _moved(g["poly"], off, wide, p.flip, tall)
			if g.has("x"):
				var x := float(g["x"])
				if p.flip:
					x = wide - x - (float(g.get("len", 0.0)) if g["type"] == "thruster" else 0.0)
				g["x"] = x + off.x
				g["y"] = (tall - float(g["y"]) if p.flip_v else float(g["y"])) + off.y
			if p.flip and g.has("deg"):
				g["deg"] = 180.0 - float(g["deg"])
			if p.flip_v and g.has("deg"):
				g["deg"] = -float(g["deg"])
			features.append(g)
	var merged := Array(rows())
	for p in parts:                                  # a part half a cell over: its bells are half a cell over too, which rows cannot say
		if not p.half:
			continue
		var own := p.hull_cells()
		for c: Vector2i in own:
			var at := c - origin
			if own[c] == "E" and String(merged[at.y])[at.x] == "E":
				merged[at.y] = String(merged[at.y]).substr(0, at.x) + "#" + String(merged[at.y]).substr(at.x + 1)
				features.append({"type": "bell", "x": at.x + 1.0, "y": at.y + 1.0})
	var out := {"name": name, "rows": merged, "shapes": shapes, "features": features}
	var solid := _tiles()
	if not solid.is_empty():
		out["tiles"] = solid                         # ShipSpecs.footprint reads these in place of the rows
	return out


## The plan's solid 16 px tiles as rows of '#' and '.', from the top-left of its bounds,
## when a part of it has tiles of its own (a whole ship from Joey's art: what is solid is
## its picture, not its cells: docs/tech-spec-ships.md section 2) or sits half a cell over
## (which rows of whole cells cannot say). The other parts' tiles are their cells', as
## ShipSpecs.footprint counts them. Empty when no part has or does: the footprint is then
## the rows', as it always was.
func _tiles() -> Array:
	var any := false
	var halves := false
	for p in parts:
		any = any or p.spec.has("tiles") or p.half
		halves = halves or p.half
	if not any:
		return []
	var b := bounds()
	var plain: Dictionary[Vector2i, String] = {}     # the hull cells of the parts drawn by cells and on their squares
	for p in parts:
		if not p.spec.has("tiles") and not p.half:
			plain.merge(p.hull_cells(), true)
	var plain_rows: Array = []
	for y in b.size.y:
		var line := ""
		for x in b.size.x:
			line += plain.get(b.position + Vector2i(x, y), ".")
		plain_rows.append(line)
	var fp := ShipSpecs.footprint({"rows": plain_rows})
	var size: Vector2i = fp["size"]
	var solid: PackedByteArray = fp["solid"]
	var per := size.x / b.size.x                     # tiles to a cell, each way
	for p in parts:                                  # a part drawn by cells, half a cell over: its own footprint, moved
		if p.spec.has("tiles") or not p.half:
			continue
		var own := ShipSpecs.footprint({"rows": Array(p.rows())})
		var own_size: Vector2i = own["size"]
		var at := (p.at - b.position) * per + Vector2i(per / 2, 0)
		for y in own_size.y:
			for x in own_size.x:
				var q := at + Vector2i(x, y)
				if own["solid"][y * own_size.x + x] != 0 and q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y:
					solid[q.y * size.x + q.x] = 1
	for p in parts:
		if not p.spec.has("tiles"):
			continue
		var lines := PackedStringArray(p.spec["tiles"])
		var from := (p.at - b.position) * per + Vector2i(per / 2 if p.half else 0, 0)
		for y in lines.size():
			var wide := lines[y].length()
			for x in wide:
				var q := from + Vector2i(x, y)
				if lines[y][wide - 1 - x if p.flip else x] == "#" and q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y:
					solid[q.y * size.x + q.x] = 1
	var out: Array = []
	for y in size.y:
		var line := ""
		for x in size.x:
			line += "#" if solid[y * size.x + x] != 0 else "."
		out.append(line)
	return out


## A flat polygon of a part, in the plan's cells: mirrored across the part's width if it
## is flipped, across its height (`tall`; negative: not) if it is turned over, wound the
## same way round, then moved to the part's place.
static func _moved(flat: Array, off: Vector2, wide: float, flip: bool, tall: float = -1.0) -> Array:
	var points: Array[Vector2] = []
	for i in range(0, flat.size() - 1, 2):
		var y := float(flat[i + 1])
		points.append(Vector2(wide - float(flat[i]) if flip else float(flat[i]), tall - y if tall >= 0.0 else y) + off)
	if flip != (tall >= 0.0):
		points.reverse()
	var out: Array = []
	for point in points:
		out.append(point.x)
		out.append(point.y)
	return out


## The save's form: [{ "id": "nose", "at": [0, 0], "flip": false }, ...], with
## "flip_v": true on a part that is turned over, "half": true on one half a cell over.
func to_data() -> Array:
	var out := []
	for p in parts:
		var entry := {"id": String(p.id), "at": [p.at.x, p.at.y], "flip": p.flip}
		if p.flip_v:
			entry["flip_v"] = true
		if p.half:
			entry["half"] = true
		out.append(entry)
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
			add(library[id], Vector2i(int(at[0]), int(at[1])), bool((entry as Dictionary).get("flip", false)), bool((entry as Dictionary).get("flip_v", false)), bool((entry as Dictionary).get("half", false)))
