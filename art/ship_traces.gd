class_name ShipTraces
## Joey's own ships drawn by HullBuilder, as the Anvil and the kit are, from outlines traced
## off his drawings (Joey, 2026-11-22, on the first, the Delta: "This came out great! I
## think we should do the rest, but one at a time ... I will definitely want to change to
## your version, and potentially make parts if the rest go this well").
##
## The tracing: tools/import_ship.gd -- --bare writes his hull with his guns taken off
## (debug_out/ship_bare_<name>.png); its outline is followed point by point, in that
## picture's own pixels, and made the same on both sides about its middle (his drawings
## lean a pixel or two). Each stretch of hull is a section of its own ("shapes"), so
## HullBuilder draws a seam where they join ("seams"). His windows are windows; his round
## hatches are ports; his guns are the game's cannons where he put them; his engines are
## the game's bells, smaller where his are ("s"). Everything else is HullBuilder's own:
## the thick outline, the frame line inside it, the panel lattice and what it scatters.
##
## Each trace: {"mid": the picture's middle, px; "at": where the picture's corner is on a
## canvas of whole cells, px (so that the middle is on a cell line); "rows": how many
## rows of cells the canvas has; "seed": HullBuilder's; then, all in the picture's pixels,
## left-hand side only where there is a left and a right:
##   "middle": sections that straddle the middle, each the left half of its outline from
##             its top point on the middle down to its bottom (it is closed across)
##   "sides":  sections of the left side, whole outlines; each is mirrored for the right
##   "windows": as "middle";  "ports": [x, y, size] on the middle or the left (mirrored)
##   "plates": as "middle": a raised plate's edge, one thin line
##   "grilles": [x, y, w, h] on the left, px (mirrored): a vent of upright bars
##   "guns": [x, y] on the left;  "bells": [x, y, size] on the middle or the left}

const TRACES: Dictionary[StringName, Dictionary] = {
	&"interceptor": {"mid": 91.5, "at": Vector2(4.5, 0.0), "rows": 3, "seed": 7,
		"middle": [[Vector2(91.5, 0), Vector2(86.5, 3), Vector2(79, 17), Vector2(77, 40), Vector2(78, 66), Vector2(79, 71)]],
		"sides": [[Vector2(80, 16), Vector2(64, 27), Vector2(52, 43), Vector2(0, 82), Vector2(3, 85), Vector2(43, 78), Vector2(46, 86),
			Vector2(49, 87), Vector2(61, 70), Vector2(80, 66)]],
		"windows": [[Vector2(91.5, 7), Vector2(87, 12), Vector2(84, 24), Vector2(84, 40), Vector2(87, 45)]],
		"ports": [[56.0, 60.0, 10]],
		"guns": [[43.5, 48.5]],
		"bells": [[83.5, 71.0, 0.6]]},
	&"hauler": {"mid": 80.0, "at": Vector2(16.0, 0.0), "rows": 7, "seed": 11,
		"middle": [
			[Vector2(80, 0), Vector2(72, 3), Vector2(66, 10), Vector2(61, 22), Vector2(60, 36), Vector2(53, 42), Vector2(51, 60), Vector2(52, 77), Vector2(56, 92), Vector2(56, 97)],
			[Vector2(80, 95), Vector2(56, 95), Vector2(56, 134)],
			[Vector2(80, 131), Vector2(58, 131), Vector2(46, 143), Vector2(46, 203), Vector2(55, 213), Vector2(58, 220)]],
		"sides": [
			[Vector2(28, 146), Vector2(47, 144), Vector2(47, 204), Vector2(28, 203)],
			[Vector2(10, 123), Vector2(20, 123), Vector2(28, 145), Vector2(30, 152), Vector2(30, 203), Vector2(25, 208), Vector2(6, 208), Vector2(0, 203), Vector2(1, 156)]],
		"windows": [[Vector2(80, 10), Vector2(72, 10), Vector2(66, 27)]],
		"ports": [[80.0, 107.0, 12], [80.0, 121.0, 12], [57.0, 157.0, 16], [80.0, 157.0, 16], [57.0, 181.0, 16], [80.0, 181.0, 16], [38.0, 164.0, 8]],
		"grilles": [[7.0, 157.0, 18.0, 11.0], [7.0, 174.0, 18.0, 11.0]],
		"guns": [[51.5, 57.0]],
		"bells": [[15.5, 208.0, 0.8]]},
	&"prong": {"mid": 65.0, "at": Vector2(15.0, 0.0), "rows": 8, "seed": 5,
		"middle": [
			[Vector2(65, 70), Vector2(60, 67), Vector2(57, 1), Vector2(50, 0), Vector2(18, 110), Vector2(22, 124), Vector2(22, 150), Vector2(65, 150)],
			[Vector2(65, 148), Vector2(40, 148), Vector2(40, 188), Vector2(38, 191), Vector2(43, 208), Vector2(43, 238), Vector2(52, 245), Vector2(65, 245)]],
		"sides": [
			[Vector2(22, 150), Vector2(41, 150), Vector2(41, 190), Vector2(24, 190)],
			[Vector2(7, 112), Vector2(17, 112), Vector2(22, 124), Vector2(24, 134), Vector2(24, 199), Vector2(22, 203), Vector2(3, 203), Vector2(1, 199), Vector2(0, 134), Vector2(2, 124)]],
		"windows": [[Vector2(65, 78), Vector2(58, 78), Vector2(54, 84), Vector2(54, 112), Vector2(57, 116), Vector2(65, 116)]],
		"ports": [[41.0, 124.0, 12], [65.0, 187.0, 12]],
		"grilles": [[59.0, 158.0, 6.0, 14.0], [8.0, 150.0, 10.0, 12.0]],
		"guns": [[33.7, 56.0]],
		"bells": [[12.5, 203.0, 0.8]]},
	&"rocket": {"mid": 77.0, "at": Vector2(3.0, 0.0), "rows": 10, "seed": 3,
		"middle": [
			[Vector2(77, 0), Vector2(71, 1), Vector2(47, 75), Vector2(45, 91), Vector2(77, 91)],
			[Vector2(77, 89), Vector2(46, 89), Vector2(48, 95), Vector2(39, 125), Vector2(39, 131), Vector2(77, 131)],
			[Vector2(77, 128), Vector2(32, 128), Vector2(12, 208), Vector2(0, 273), Vector2(30, 288), Vector2(77, 290)]],
		"windows": [[Vector2(77, 42), Vector2(71, 56), Vector2(77, 56)], [Vector2(77, 62), Vector2(66, 62), Vector2(59, 81), Vector2(77, 81)]],
		"plates": [[Vector2(77, 175), Vector2(58, 175), Vector2(55, 179), Vector2(55, 250), Vector2(60, 268), Vector2(77, 270)]],
		"ports": [[34.0, 192.0, 9], [34.0, 206.0, 9], [34.0, 221.0, 9], [34.0, 236.0, 9], [67.0, 197.0, 12]],
		"grilles": [[51.0, 140.0, 9.0, 16.0], [61.0, 252.0, 16.0, 11.0]],
		"guns": [[54.5, 52.0]],
		"bells": [[50.0, 289.0, 0.9], [77.0, 290.0, 0.9]]},
	&"needle": {"mid": 86.0, "at": Vector2(10.0, 0.0), "rows": 12, "seed": 9,
		"middle": [
			[Vector2(86, 0), Vector2(78, 1), Vector2(67, 52), Vector2(65, 54), Vector2(56, 112), Vector2(86, 112)],
			[Vector2(86, 110), Vector2(55, 110), Vector2(51, 141), Vector2(48, 156), Vector2(41, 160), Vector2(38, 184), Vector2(86, 184)],
			[Vector2(86, 182), Vector2(37, 182), Vector2(33, 213), Vector2(16, 292), Vector2(0, 317), Vector2(0, 342), Vector2(38, 342), Vector2(42, 347), Vector2(86, 347)],
			[Vector2(86, 345), Vector2(79, 345), Vector2(81, 368), Vector2(86, 370)]],
		"sides": [
			[Vector2(49, 116), Vector2(57, 112), Vector2(54, 142), Vector2(50, 141), Vector2(46, 133)],
			[Vector2(32, 187), Vector2(39, 183), Vector2(36, 214), Vector2(33, 213), Vector2(29, 206)]],
		"windows": [[Vector2(86, 39), Vector2(83, 40), Vector2(83, 57), Vector2(86, 58)], [Vector2(86, 200), Vector2(76, 200), Vector2(70, 219), Vector2(86, 219)]],
		"plates": [[Vector2(86, 76), Vector2(83, 76), Vector2(82, 79), Vector2(82, 194), Vector2(86, 194)], [Vector2(86, 226), Vector2(72, 226), Vector2(72, 306), Vector2(86, 306)]],
		"ports": [[86.0, 240.0, 12], [86.0, 285.0, 12], [44.0, 254.0, 11], [44.0, 272.0, 11], [44.0, 290.0, 11], [59.0, 201.0, 9]],
		"grilles": [[66.0, 311.0, 20.0, 12.0]],
		"guns": [[66.0, 54.0]],
		"bells": [[64.5, 347.0, 1.0]]},
	&"heavy": {"mid": 98.0, "at": Vector2(14.0, 0.0), "rows": 12, "seed": 13,
		"middle": [
			[Vector2(98, 0), Vector2(92, 1), Vector2(63, 92), Vector2(59, 113), Vector2(64, 119), Vector2(98, 119)],
			[Vector2(98, 117), Vector2(64, 117), Vector2(54, 164), Vector2(50, 172), Vector2(98, 172)],
			[Vector2(98, 170), Vector2(39, 172), Vector2(16, 277), Vector2(0, 366), Vector2(33, 377), Vector2(37, 383), Vector2(98, 383)]],
		"windows": [[Vector2(98, 52), Vector2(91, 70), Vector2(98, 70)], [Vector2(98, 82), Vector2(87, 82), Vector2(81, 101), Vector2(98, 101)],
			[Vector2(98, 137), Vector2(92, 138), Vector2(84, 172), Vector2(81, 205), Vector2(86, 215), Vector2(98, 217)]],
		"plates": [[Vector2(98, 222), Vector2(84, 224), Vector2(70, 238), Vector2(70, 334), Vector2(98, 334)], [Vector2(98, 338), Vector2(69, 338), Vector2(68, 350), Vector2(88, 356), Vector2(98, 357)]],
		"ports": [[67.0, 194.0, 12], [44.0, 266.0, 12], [44.0, 285.0, 12], [44.0, 304.0, 12], [44.0, 322.0, 12]],
		"grilles": [[93.0, 240.0, 5.0, 20.0], [93.0, 308.0, 5.0, 20.0]],
		"guns": [[64.5, 87.5]],
		"bells": [[53.0, 383.0, 1.0], [98.0, 383.0, 1.0]]},
}
const GUN_R := 0.28               # a cannon's dome, cells: the Dart's, on every ship
const GUN_DEG := 60.0             # its barrel, degrees up from level, pointing away from the middle


static func has(id: StringName) -> bool:
	return TRACES.has(id)


## The traced ship as a HullBuilder spec: no core cells, its sections, the game's fittings.
static func spec(id: StringName) -> Dictionary:
	var t: Dictionary = TRACES[id]
	var mid: float = t["mid"]
	var at: Vector2 = t["at"]
	var shapes: Array = []
	for half: Array in t.get("sides", []):
		shapes.append(_flat(half, mid, at, false))
		shapes.append(_flat(half, mid, at, true))
	for half: Array in t.get("middle", []):
		shapes.append(_flat(_closed(half, mid), mid, at, false))
	var features: Array = []
	for g: Array in t.get("guns", []):
		for right: bool in [false, true]:
			var p := _cell(Vector2(g[0], g[1]), mid, at, right)
			features.append({"type": "cannon", "x": p.x, "y": p.y, "r": GUN_R, "deg": -90.0 + (1.0 if right else -1.0) * (90.0 - GUN_DEG)})
	for b: Array in t.get("bells", []):
		for right: bool in ([false] if is_equal_approx(float(b[0]), mid) else [false, true]):
			var p := _cell(Vector2(b[0], b[1]), mid, at, right)
			features.append({"type": "bell", "x": p.x, "y": p.y, "s": float(b[2])})
	for half: Array in t.get("windows", []):
		features.append({"type": "window", "poly": _flat(_closed(half, mid), mid, at, false)})
	for half: Array in t.get("plates", []):
		features.append({"type": "plate", "poly": _flat(_closed(half, mid), mid, at, false)})
	for o: Array in t.get("ports", []):
		for right: bool in ([false] if is_equal_approx(float(o[0]), mid) else [false, true]):
			var p := _cell(Vector2(o[0], o[1]), mid, at, right)
			features.append({"type": "port", "x": p.x, "y": p.y, "s": int(o[2])})
	for g: Array in t.get("grilles", []):
		for right: bool in [false, true]:
			var corner := Vector2(2.0 * mid - float(g[0]) - float(g[2]) if right else float(g[0]), g[1])
			features.append({"type": "grille", "x": (corner.x + at.x) / HullBuilder.CELL, "y": (corner.y + at.y) / HullBuilder.CELL,
				"w": float(g[2]) / HullBuilder.CELL, "h": float(g[3]) / HullBuilder.CELL})
	var rows: Array = []
	var cols := ceili((2.0 * (mid + at.x)) / HullBuilder.CELL)
	for r in int(t["rows"]):
		rows.append(".".repeat(cols))
	return {"name": String(id).to_upper(), "rows": rows, "seams": true, "shapes": shapes, "features": features}


## How far under the point it hangs from a bell of size `s` ends, px (HullBuilder._engine).
static func bell_drop(s: float) -> int:
	return 5 + int(16 * s) + 3


## Where each engine's flame comes out, in the px of HullBuilder.build(spec(id)): under
## every bell.
static func nozzles(id: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var drawn := spec(id)
	var origin := HullBuilder.origin_px(drawn)
	for f: Dictionary in drawn["features"]:
		if f["type"] == "bell":
			out.append(origin + Vector2i((Vector2(f["x"], f["y"]) * HullBuilder.CELL).round()) + Vector2i(0, bell_drop(float(f["s"]))))
	return out


## The left half of an outline that straddles the middle, closed: down the left, back up
## the right. A point on the middle is not doubled.
static func _closed(half: Array, mid: float) -> Array:
	var out: Array = half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		var p: Vector2 = half[i]
		if not is_equal_approx(p.x, mid):
			out.append(Vector2(2.0 * mid - p.x, p.y))
	return out


static func _cell(p: Vector2, mid: float, at: Vector2, right: bool) -> Vector2:
	return (Vector2(2.0 * mid - p.x if right else p.x, p.y) + at) / float(HullBuilder.CELL)


static func _flat(points: Array, mid: float, at: Vector2, right: bool) -> Array:
	var out: Array = []
	var order := points.duplicate()
	if right:
		order.reverse()
	for p: Vector2 in order:
		var c := _cell(p, mid, at, right)
		out.append(c.x)
		out.append(c.y)
	return out
