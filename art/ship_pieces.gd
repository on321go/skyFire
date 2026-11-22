class_name ShipPieces
## Joey's bigger ships cut into pieces along cell rows (tech spec M5, section 8): each
## piece is HullBuilder's drawing of its share of the traced outline (art/ship_traces.gd),
## closed along the cut, with the fittings that fall in it. A piece is found as a site of
## its own and is a kit part once it is in the fabricator.
##
## Step 2 of the spec: only tools/ship_pieces.gd asks this, for a still. Nothing in the
## game loads it yet.

## For each ship, top to bottom: {"id", "name", "rows": [first row, the row after its last]}
## in the whole ship's cells. The last piece keeps everything below its first row (the
## hull's foot and the bells hang under the cells, as on the whole ship).
const CUTS: Dictionary[StringName, Array] = {
	&"rocket": [
		{"id": &"rocket_nose", "name": "ROCKET NOSE CONE", "rows": [0, 3]},
		{"id": &"rocket_waist", "name": "ROCKET WAIST", "rows": [3, 4]},
		{"id": &"rocket_body", "name": "ROCKET BODY", "rows": [4, 8]},
		{"id": &"rocket_engines", "name": "ROCKET ENGINES", "rows": [8, 9]},
	],
	&"needle": [
		{"id": &"needle_nose", "name": "NEEDLE NOSE", "rows": [0, 3]},
		{"id": &"needle_neck", "name": "NEEDLE NECK", "rows": [3, 5]},
		{"id": &"needle_body", "name": "NEEDLE BODY", "rows": [5, 10]},
		{"id": &"needle_engines", "name": "NEEDLE ENGINES", "rows": [10, 11]},
	],
	&"heavy": [
		{"id": &"heavy_nose", "name": "HEAVY NOSE CONE", "rows": [0, 4]},
		{"id": &"heavy_waist", "name": "HEAVY WAIST", "rows": [4, 7]},
		{"id": &"heavy_body", "name": "HEAVY BODY", "rows": [7, 11]},
		{"id": &"heavy_engines", "name": "HEAVY ENGINES", "rows": [11, 12]},
	],
}
const FOOT_PX := 24                        # a ship's picture hangs this far under its cells (tools/import_ship.gd, FlightShip.BELL_PX)
const EDGE := 3.0 / HullBuilder.CELL      # a fitting moved off a cut keeps this far from it
const SLIVER := 8.0 / HullBuilder.CELL    # a cut-off scrap of glass or plate thinner than this is dropped


static func has(id: StringName) -> bool:
	return CUTS.has(id)


## The pieces of ship `id`, top to bottom. Each: {"id", "name", "cell": where its box of
## cells is in the whole ship's cells, "size": that box in cells, "spec": for HullBuilder}.
static func pieces(id: StringName) -> Array[Dictionary]:
	var cuts: Array = CUTS[id]
	var whole := _stood(ShipTraces.spec(id), int(cuts[cuts.size() - 1]["rows"][1]))
	var out: Array[Dictionary] = []
	for i in cuts.size():
		var cut: Dictionary = cuts[i]
		var r0 := float(cut["rows"][0])
		var r1 := float(cut["rows"][1])
		var hi := INF if i == cuts.size() - 1 else r1
		var polys: Array[PackedVector2Array] = []
		var lo_x := INF
		var hi_x := -INF
		for flat: Array in whole["shapes"]:
			var poly := _band(HullBuilder._poly(flat), r0, hi)
			if poly.size() < 3:
				continue
			polys.append(poly)
			for p in poly:
				lo_x = minf(lo_x, p.x)
				hi_x = maxf(hi_x, p.x)
		var c0 := floori(lo_x + 0.001)
		var c1 := ceili(hi_x - 0.001)
		var shift := Vector2(c0, r0)
		var shapes: Array = []
		for poly in polys:
			shapes.append(_flat(poly, shift))
		var features: Array = []
		for f: Dictionary in whole["features"]:
			var g := f.duplicate()
			match f["type"]:
				"window", "plate":
					var poly := _band(HullBuilder._poly(f["poly"]), r0, hi)
					if poly.size() < 3 or _height(poly) < SLIVER:
						continue
					g["poly"] = _flat(poly, shift)
				"grille":
					var mid_y := float(f["y"]) + float(f["h"]) * 0.5
					if mid_y < r0 or mid_y >= hi:
						continue
					g["x"] = float(f["x"]) - shift.x
					g["y"] = clampf(float(f["y"]), r0 + EDGE, minf(hi, r1) - float(f["h"]) - EDGE) - shift.y
				_:
					if float(f["y"]) < r0 or float(f["y"]) >= hi:
						continue
					g["x"] = float(f["x"]) - shift.x
					g["y"] = float(f["y"]) - shift.y
			features.append(g)
		var rows: Array = []
		for r in int(r1 - r0):
			rows.append(".".repeat(c1 - c0))
		out.append({"id": cut["id"], "name": cut["name"], "cell": Vector2i(c0, int(r0)), "size": Vector2i(c1 - c0, int(r1 - r0)),
			"spec": {"name": cut["name"], "rows": rows, "seams": true, "shapes": shapes, "features": features}})
	return out


## The traced spec moved down so that its lowest point (the foot of its bells) is FOOT_PX
## under its last row of cells: where the whole ship's picture has it on its canvas of
## cells (tools/import_ship.gd's boxed()), so that the rows cut here are the rows of the
## ship in the game, and the pieces put together stand as the whole ship stands.
static func _stood(spec: Dictionary, rows: int) -> Dictionary:
	var lowest := 0.0
	for flat: Array in spec["shapes"]:
		for i in range(1, flat.size(), 2):
			lowest = maxf(lowest, float(flat[i]))
	for f: Dictionary in spec["features"]:
		if f["type"] == "bell":
			lowest = maxf(lowest, float(f["y"]) + ShipTraces.bell_drop(float(f["s"])) / float(HullBuilder.CELL))
	var down := rows + FOOT_PX / float(HullBuilder.CELL) - lowest
	var out := spec.duplicate(true)
	for flat: Array in out["shapes"]:
		for i in range(1, flat.size(), 2):
			flat[i] = float(flat[i]) + down
	for f: Dictionary in out["features"]:
		if f.has("poly"):
			for i in range(1, (f["poly"] as Array).size(), 2):
				f["poly"][i] = float(f["poly"][i]) + down
		if f.has("y"):
			f["y"] = float(f["y"]) + down
	return out


## `poly` kept between the rows lo and hi (cells): cut straight across at each.
static func _band(poly: PackedVector2Array, lo: float, hi: float) -> PackedVector2Array:
	var out := _half(poly, lo, true)
	if hi < INF:
		out = _half(out, hi, false)
	return out


static func _half(poly: PackedVector2Array, y: float, below: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var a_in := a.y >= y if below else a.y <= y
		var b_in := b.y >= y if below else b.y <= y
		if a_in:
			out.append(a)
		if a_in != b_in:
			out.append(Vector2(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)), y))
	return out


static func _height(poly: PackedVector2Array) -> float:
	var lo := INF
	var hi := -INF
	for p in poly:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return hi - lo


static func _flat(poly: PackedVector2Array, shift: Vector2) -> Array:
	var out: Array = []
	for p in poly:
		out.append(p.x - shift.x)
		out.append(p.y - shift.y)
	return out
