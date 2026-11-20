class_name ShipSpecs
## Hull specs the game itself uses (HullBuilder format). The rest of the fleet still lives in
## tools/ship_concepts.gd as concepts; specs move here as ships go into the game.


## D ANVIL: the fat capsule with delta fins. The player's crashed ship (Joey, 2026-11-13).
static func anvil() -> Dictionary:
	return {"name": "D ANVIL", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
		"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 1.9)), ShipParts.place(ShipParts.DELTA, Vector2(6.0, 1.9), 1.0, 0, true)],
		"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]}


## The crashed Anvil cut along cell seams into four hull sections (cut B, Joey 2026-11-13).
## The base stays at spawn; the nose, cargo and engines are buried (core/world/structures.gd).
## The right fin stays on the cabin wall it is welded to; the left fin goes with the cargo.
## "cabin": a ship must have one such part (ShipPlan's rule 2): one with a window to fly
## from. The nose counts as well as the base (Joey, 2026-11-20: refused "because I had no
## cabin ... but I had a nose and cargo area").
static func anvil_sections() -> Array[Dictionary]:
	return [
		{"id": &"base", "name": "BASE", "cabin": true, "rows": ["##W#", "D#CC"],
			"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(4.0, 0.0), 1.0, 0, true)]},
		{"id": &"nose", "name": "NOSE", "cabin": true, "rows": [".1AA2.", "1####2"],
			"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]},
		{"id": &"cargo", "name": "CARGO", "rows": ["#S", "#S"],
			"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 0.0))]},
		{"id": &"engines", "name": "ENGINES", "rows": ["LE#EEL"]}]


## Where each section's top-left hull cell is in the whole Anvil: its blueprint (tech spec
## M4D section 3). The sections' rows laid at these places give anvil()'s rows.
static func anvil_blueprint() -> Dictionary[StringName, Vector2i]:
	return {&"nose": Vector2i(0, 0), &"cargo": Vector2i(0, 2), &"base": Vector2i(2, 2), &"engines": Vector2i(0, 4)}


## A hull drawn lying down, nose to the right, stood on its tail: nose up, sitting on the
## thrusters at its back (Joey, 2026-11-20: "we should change them to be sitting on the
## other set of engines for takeoff"; tech spec M4D section 5). The whole spec is turned a
## quarter turn anticlockwise. Its rear thrusters become engine bells underneath; the bells
## and legs it had on its belly are removed (they would stick out of its side); antennas go
## with them. `third` adds one more bell, for a hull with only two thrusters: x is its place
## along the tail in the lying hull's cell units down from its top (negative: none), y how
## far forward of the hull's back edge it is mounted (negative: behind it, on a tail block).
## So that the ship stands level, every bell hangs at the height of the lowest: one mounted
## higher (a stepped tail, a thruster that was on a long nacelle) gets a pylon of hull down
## to that height.
const PYLON_HALF := 0.32          # half a pylon's width, cells
const PYLON_ROOT := 0.2           # how far a pylon reaches up into the hull it hangs from
static func on_tail(spec: Dictionary, third: Vector2 = Vector2(-1.0, 0.0)) -> Dictionary:
	const TURNED := {"1": "4", "2": "1", "3": "2", "4": "3", "E": "#", "L": "#", "A": "#"}
	var rows := PackedStringArray(spec["rows"])
	var cols := rows[0].length()
	var out_rows: Array = []
	for r in cols:                                   # the lying hull's columns, front first, are the standing hull's rows
		var line := ""
		for c in rows.size():
			var ch := rows[c][cols - 1 - r]
			line += String(TURNED.get(ch, ch))
		out_rows.append(line)
	var shapes: Array = []
	for flat: Array in spec.get("shapes", []):
		shapes.append(_turn_flat(flat, cols))
	var features: Array = []
	var bells: Array[Vector2] = []                   # where each hangs from, standing: x along the tail, y down
	for f: Dictionary in spec.get("features", []):
		match f["type"]:
			"bell", "leg":
				pass                                     # off the belly
			"thruster":
				bells.append(Vector2(f["y"], cols - float(f["x"])))
			"window":
				features.append({"type": "window", "poly": _turn_flat(f["poly"], cols)})
			"cannon":
				var cannon := f.duplicate()
				cannon["x"] = f["y"]
				cannon["y"] = cols - float(f["x"])
				cannon["deg"] = float(f["deg"]) - 90.0
				features.append(cannon)
			_:
				var moved := f.duplicate()
				moved["x"] = f["y"]
				moved["y"] = cols - float(f["x"])
				features.append(moved)
	if third.x >= 0.0:
		bells.append(Vector2(third.x, cols - third.y))
	var floor_y := 0.0
	for b in bells:
		floor_y = maxf(floor_y, b.y)
	for b in bells:
		if b.y < floor_y - 0.05:
			shapes.append([b.x - PYLON_HALF, b.y - PYLON_ROOT, b.x + PYLON_HALF, b.y - PYLON_ROOT, b.x + PYLON_HALF, floor_y, b.x - PYLON_HALF, floor_y])
		features.append({"type": "bell", "x": b.x, "y": floor_y})
	return {"name": spec["name"], "rows": out_rows, "shapes": shapes, "features": features}


## A flat polygon turned with on_tail: (x, y) becomes (y, cols - x).
static func _turn_flat(flat: Array, cols: int) -> Array:
	var out: Array = []
	for i in range(0, flat.size() - 1, 2):
		out.append(flat[i + 1])
		out.append(cols - float(flat[i]))
	return out


## A test kit of parts for free placing, handed out by the tuning panel's Give parts until
## the buried sites bring real ones. Version 2, after Joey built with the first (2026-11-20:
## "an impossible game of tetris"; "remove wings from hulls, and make hulls 1, 2 or 3
## stacks long. SO, you can make a ship as wide or slim as you want"). Its rules:
##   - **what you see is what it fills:** nothing is drawn outside a part's own cells but
##     the bell under an engine. No fins or spires hanging over the neighbours' squares.
##   - **everything is one, two or three cells wide**, so any nose sits on any body of its
##     width and bodies stack to any height: slim, wide, or stepped.
##   - **wings, fins and boosters are parts of their own**, for the sides.
## Each is a part like any other: its numbers come from its shape (ShipPlan.Part.stats)
## unless "stats" says more. "cabin": it has a window to fly from (ShipPlan's rule 2).
## Several of a kind have ids of their own (hull2, hull2b): a part is one thing.
static func test_parts() -> Array[Dictionary]:
	var kinds: Array[Dictionary] = [
		# noses, each with its canopy
		{"id": &"nose1", "name": "NOSE 1", "cabin": true, "rows": ["C"]},
		{"id": &"nose2", "name": "NOSE 2", "cabin": true, "rows": ["12", "CC"]},
		{"id": &"nose3", "name": "NOSE 3", "cabin": true, "rows": ["1#2", "CCC"]},
		# bodies: two cells tall, one to three wide
		{"id": &"hull1", "name": "HULL 1", "rows": ["#", "#"], "count": 2},
		{"id": &"hull2", "name": "HULL 2", "rows": ["W#", "##"], "count": 2},
		{"id": &"hull3", "name": "HULL 3", "rows": ["#W#", "###"], "count": 2},
		{"id": &"cabin2", "name": "CABIN 2", "cabin": true, "rows": ["W#", "D#"]},
		{"id": &"cargo2", "name": "CARGO 2", "rows": ["SS", "SS"]},
		{"id": &"cargo3", "name": "CARGO 3", "rows": ["SSS", "SSS"]},
		{"id": &"tank2", "name": "FUEL TANK 2", "rows": ["TT", "##"], "stats": {"fuel": 20.0}},
		# engines: one cell tall, a bell under every cell
		{"id": &"engine1", "name": "ENGINE 1", "rows": ["E"], "count": 2},
		{"id": &"engine2", "name": "ENGINE 2", "rows": ["EE"]},
		{"id": &"engine3", "name": "ENGINE 3", "rows": ["EEE"]},
		# for the sides: drawn for the left, FLIP for the right
		{"id": &"fin", "name": "FIN", "rows": ["1"], "count": 2},
		{"id": &"wing", "name": "WING", "rows": ["1", "#"], "count": 2},
		{"id": &"bigwing", "name": "BIG WING", "rows": [".1", "1#", "##"], "count": 2},
		{"id": &"booster", "name": "BOOSTER", "rows": ["T", "#", "E"], "count": 2}]
	var out: Array[Dictionary] = []
	for kind in kinds:
		for n in int(kind.get("count", 1)):
			var part := kind.duplicate()
			part.erase("count")
			if n > 0:
				part["id"] = StringName("%s%s" % [kind["id"], "bcdef"[n - 1]])
			out.append(part)
	return out


## Every part there is, by id: what a saved plan's parts are looked up in (ShipPlan.load_data).
static func library() -> Dictionary[StringName, Dictionary]:
	var out: Dictionary[StringName, Dictionary] = {}
	for spec in anvil_sections() + test_parts():
		out[spec["id"]] = spec
	return out


## The 16 px tiles a spec's core fills when it lies in the world: {"size": Vector2i (tiles),
## "solid": PackedByteArray (row-major, 1 = filled)}. A tile counts when the hull covers at
## least half of it, so a 45 degree wedge cell fills three of its four tiles. Fins, engine
## bells, legs and antennas ("shapes" and features) are drawn but never solid.
static func footprint(spec: Dictionary) -> Dictionary:
	var rows := PackedStringArray(spec["rows"])
	var per := HullBuilder.CELL / WorldCoords.TILE_PX          # tiles per cell side
	var size := Vector2i(rows[0].length(), rows.size()) * per
	var solid := PackedByteArray()
	solid.resize(size.x * size.y)
	for r in rows.size():
		for c in rows[r].length():
			var ch := rows[r][c]
			if ch == ".":
				continue
			for ty in per:
				for tx in per:
					var covered := 0
					for py in WorldCoords.TILE_PX:
						for px in WorldCoords.TILE_PX:
							if HullBuilder._in_cell(ch, tx * WorldCoords.TILE_PX + px, ty * WorldCoords.TILE_PX + py):
								covered += 1
					if covered * 2 >= WorldCoords.TILE_PX * WorldCoords.TILE_PX:
						solid[(r * per + ty) * size.x + c * per + tx] = 1
	return {"size": size, "solid": solid}
