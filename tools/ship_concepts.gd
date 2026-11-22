extends SceneTree
## Concept sheets, drawn with HullBuilder at 2x with the astronaut for scale. Not in the game yet.
##   godot --headless --path . -s res://tools/ship_concepts.gd -- --sheet=base|variants|parts|sections|batch|all [--lying]
## Writes debug_out/ship_concepts_v5.png (base), ship_variants_v5.png, ship_parts.png, ship_sections.png (the crashed Anvil, its four sections, a delta fin, and the six rebuilt).
##
## Sheet v5 (2026-11-20, tech spec M4D section 5): every ship takes off vertically. A Dart, B Mule,
## C Kestrel, G Cruiser, H Longhaul and O Pincer were drawn lying down; they now stand on their tails
## (ShipSpecs.on_tail), on the thrusters at their backs, with the bells and legs on their bellies
## removed and a third thruster added where there were two (B, G, H, O). M Bastion Raider loses its
## three side thrusters. The other eight are as they were. --lying writes the old sheets
## (ship_concepts.png, v4, and ship_variants.png, v3) as they were drawn.
##
## Sheet v4 (2026-11-13): Joey's paint-overs of the v1 hulls, redrawn and corrected. The v1 bodies are the
## cores; his additions are the "shapes" and "features".

const GAP := 22
const SHEET_W := 1000
## The hulls drawn lying down: where the third thruster goes on those with two (ShipSpecs.on_tail's
## `third`: x along the tail, y forward of the back edge; x negative: it has three already).
const ON_TAIL: Dictionary[String, Vector2] = {"A DART": Vector2(-1.0, 0.0), "B MULE": Vector2(1.55, -0.6), "C KESTREL": Vector2(-1.0, 0.0),
	"G CRUISER": Vector2(1.27, -0.45), "H LONGHAUL": ShipSpecs.LONGHAUL_THIRD, "O PINCER": Vector2(2.4, 0.45)}
const SIDE_THRUSTERS_OFF: Array[String] = ["M BASTION RAIDER"]

var _lying := false


## Version 5 of a hull: stood on its tail if it was drawn lying, side thrusters off if it is the Raider.
func _v5(spec: Dictionary) -> Dictionary:
	var name := String(spec["name"])
	if _lying:
		return spec
	if ON_TAIL.has(name):
		return ShipSpecs.on_tail(spec, ON_TAIL[name])
	if SIDE_THRUSTERS_OFF.has(name):
		var out := spec.duplicate()
		out["features"] = (spec["features"] as Array).filter(func(f: Dictionary) -> bool: return f["type"] != "thruster")
		return out
	return spec


func base_hulls() -> Array[Dictionary]:
	return [
		ShipSpecs.dart(),
		{"name": "B MULE", "rows": ["1SSS#W2", "#SSS#W#", "###E#D3"],
			"shapes": [
				[-0.12, 0.3, 0.0, -0.45, 1.9, -0.5, 2.1, 0.05, 0.9, 0.05],
				[0.05, 1.1, -0.6, 1.3, -0.6, 1.8, 0.05, 2.05],
				[-0.25, 2.7, 0.05, 3.35, 1.8, 3.35, 2.05, 2.98, 0.2, 2.98],
				[4.55, 0.05, 4.6, -0.4, 6.1, -0.4, 7.9, 0.4, 10.25, 0.75, 10.25, 1.25, 8.6, 1.2, 8.3, 0.85, 6.95, 0.8, 6.2, 0.05],
				[4.55, 2.95, 4.6, 3.45, 6.1, 3.45, 7.9, 2.6, 10.25, 2.25, 10.25, 1.75, 8.6, 1.8, 8.3, 2.15, 6.95, 2.2, 6.2, 2.95]],
			"features": [
				{"type": "thruster", "x": 0.75, "y": 0.5, "len": 1.55}, {"type": "thruster", "x": 0.1, "y": 2.45, "len": 1.05},
				{"type": "leg", "x": 0.5, "y": 3.35}, {"type": "bell", "x": 1.4, "y": 3.35},
				{"type": "window", "poly": [6.0, 1.05, 6.5, 1.25, 6.5, 1.78, 6.0, 1.98]}]},
		{"name": "C KESTREL", "rows": ["..1AWCC2", "1##S###C", "#SS#W#D3", "4E#EE#3."],
			"features": [
				{"type": "cannon", "x": 4.5, "y": 0.06, "r": 0.3, "deg": -40.0}, {"type": "cannon", "x": 6.75, "y": 3.3, "r": 0.3, "deg": 35.0},
				{"type": "thruster", "x": 2.45, "y": 0.6, "len": 2.3}, {"type": "thruster", "x": 0.45, "y": 1.6, "len": 1.2},
				{"type": "thruster", "x": 0.1, "y": 2.5, "len": 0.9}]},
		ShipSpecs.anvil(),
		{"name": "E BASTION", "rows": ["...1AA2...", "..1CCCC2..", "1########2", "#W#SS#W##C", "#D#SS####3", "4E#EE#EE3."],
			"shapes": [
				[2.5, 1.0, 4.0, -4.2, 4.8, -4.2, 4.8, -1.4, 4.45, -1.2, 4.45, 0.05, 3.2, 1.0],
				[7.5, 1.0, 6.0, -4.2, 5.2, -4.2, 5.2, -1.4, 5.55, -1.2, 5.55, 0.05, 6.8, 1.0],
				[0.15, 4.3, 0.15, 6.35, 1.15, 6.35, 1.15, 5.6, 0.6, 4.9],
				[9.85, 4.3, 9.85, 6.35, 8.85, 6.35, 8.85, 5.6, 9.4, 4.9]],
			"features": [
				{"type": "cannon", "x": 0.03, "y": 3.3, "r": 0.3, "deg": -150.0}, {"type": "cannon", "x": 9.97, "y": 3.3, "r": 0.3, "deg": -30.0},
				{"type": "bell", "x": 0.65, "y": 6.35}, {"type": "bell", "x": 9.35, "y": 6.35}]},
		{"name": "F ARK", "rows": ["....1W#W2....", "..1#######2..", "1##W#W#W###C2", "#SSS####SSS#C", "#SSS#D##SSS##", "4###########3", ".4E#EE#EE#E3."],
			"shapes": [
				[4.3, 0.9, 5.55, -5.3, 6.0, -5.5, 7.0, -5.5, 7.45, -5.3, 8.7, 0.9],
				[0.05, 2.4, 0.05, -0.3, 0.9, -0.3, 1.9, 2.1],
				[12.95, 2.4, 12.95, -0.3, 12.1, -0.3, 11.1, 2.1]],
			"features": [
				{"type": "window", "poly": [6.05, -4.7, 6.95, -4.7, 7.25, -3.85, 5.75, -3.85]},
				{"type": "window", "poly": [5.55, -2.9, 5.95, -2.9, 5.75, -1.5, 5.3, -1.5]},
				{"type": "window", "poly": [7.05, -3.0, 7.45, -3.0, 7.65, -2.2, 7.25, -2.2]},
				{"type": "window", "poly": [7.35, -1.9, 7.75, -1.9, 7.9, -1.35, 7.5, -1.35]}]},
		{"name": "G CRUISER", "rows": ["#SSS###", "#SSS#W#", "######D"],
			"shapes": [
				[6.5, 0.0, 7.4, 0.0, 9.3, 0.95, 9.35, 1.1, 9.35, 2.2, 9.3, 2.35, 7.7, 2.88, 7.0, 3.0, 6.5, 3.0],
				[0.15, 0.1, 0.7, -0.6, 2.3, -0.6, 2.9, 0.1],
				[0.4, 2.9, 0.9, 3.4, 4.2, 3.4, 4.7, 2.9],
				[0.1, 1.0, -0.45, 0.85, -0.3, 1.27, -0.45, 1.7, 0.1, 1.55]],
			"features": [
				{"type": "thruster", "x": 0.1, "y": 0.5, "len": 0.4}, {"type": "thruster", "x": 0.1, "y": 2.1, "len": 0.4},
				{"type": "leg", "x": 1.1, "y": 3.4}, {"type": "bell", "x": 2.3, "y": 3.4}, {"type": "bell", "x": 3.7, "y": 3.4},
				{"type": "port", "x": 7.45, "y": 1.35, "s": 18}, {"type": "port", "x": 8.2, "y": 1.0, "s": 18},
				{"type": "port", "x": 8.85, "y": 1.5, "s": 18}]},
		ShipSpecs.longhaul(),
	]


## Variants of the three reference ships (D Anvil, E Bastion, F Ark) built from ShipParts,
## plus the Javelin (F's spire laid forward as the nose of an arrowhead ship) and the Pincer
## (the fork pointed forward as mandibles).
func variant_hulls() -> Array[Dictionary]:
	var P := ShipParts
	var out: Array[Dictionary] = []
	var nose := Vector2(2.0, 0.1)
	out.append({"name": "I JAVELIN", "rows": ["T##T", "####", "SSWS", "#D##"],
		"shapes": [P.place(P.SPIRE, nose, 0.9),
			[0.05, 3.7, -1.9, 4.6, -1.9, 3.5, 0.05, 0.4],          # swept wing, left
			[3.95, 3.7, 5.9, 4.6, 5.9, 3.5, 3.95, 0.4]],           # the same wing mirrored
		"features": [
			{"type": "bell", "x": 0.6, "y": 4.0}, {"type": "bell", "x": 2.0, "y": 4.0}, {"type": "bell", "x": 3.4, "y": 4.0},
			{"type": "leg", "x": -1.55, "y": 4.5, "len": 0.4}, {"type": "leg", "x": 5.75, "y": 4.5, "len": 0.4},
			{"type": "window", "poly": P.place(P.SPIRE_COCKPIT, nose, 0.9)},
			{"type": "window", "poly": P.place(P.SPIRE_SLITS[0], nose, 0.9)},
			{"type": "window", "poly": P.place(P.SPIRE_SLITS[0], nose, 0.9, 0, true)}]})
	var top := Vector2(3.0, 0.25)
	out.append({"name": "J ROCKET", "rows": [".1##2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
		"shapes": [P.place(P.DELTA, Vector2(0.0, 1.9)), P.place(P.DELTA, Vector2(6.0, 1.9), 1.0, 0, true), P.place(P.SPIRE, top, 0.62)],
		"features": P.spire_windows(top, 0.62, 0, false)})
	out.append({"name": "K ANVIL WIDE", "rows": [".1#AA#2.", "1######2", "#SS#W#D#", "LE#EE#EL"],
		"shapes": [P.place(P.DELTA, Vector2(0.0, 1.2), 0.9), P.place(P.DELTA, Vector2(8.0, 1.2), 0.9, 0, true)],
		"features": [
			{"type": "cannon", "x": 1.45, "y": 0.55, "r": 0.3, "deg": -135.0}, {"type": "cannon", "x": 6.55, "y": 0.55, "r": 0.3, "deg": -45.0},
			{"type": "window", "poly": [3.3, 0.5, 4.7, 0.5, 5.1, 1.45, 2.9, 1.45]}]})
	out.append({"name": "L BASTION SCOUT", "rows": ["1CCCC2", "#W##D#", "4E##E3"],
		"shapes": [P.place(P.TOWER, Vector2(1.6, 0.4), 0.55), P.place(P.TOWER, Vector2(4.4, 0.4), 0.55, 0, true)],
		"features": [
			{"type": "cannon", "x": 0.03, "y": 1.5, "r": 0.28, "deg": -150.0}, {"type": "cannon", "x": 5.97, "y": 1.5, "r": 0.28, "deg": -30.0}]})
	out.append({"name": "M BASTION RAIDER", "rows": ["...1AA2...", "..1CCCC2..", "1########2", "#W#SS#W##C", "#D#SS####3", "4E#EE#EE3."],
		"shapes": [P.place(P.TOWER, Vector2(3.5, 1.0)), P.place(P.TOWER, Vector2(6.5, 1.0), 1.0, 0, true)],
		"features": [
			{"type": "thruster", "x": 0.45, "y": 2.6, "len": 0.8}, {"type": "thruster", "x": 0.1, "y": 3.5, "len": 1.0},
			{"type": "thruster", "x": 0.1, "y": 4.5, "len": 0.8}, {"type": "cannon", "x": 9.95, "y": 3.5, "r": 0.3, "deg": 0.0}]})
	top = Vector2(3.5, 0.3)
	out.append({"name": "N ARK CUTTER", "rows": ["1#####2", "#SS#SS#", "#S#D#S#", "4E#E#E3"],
		"shapes": [P.place(P.SPIRE, top, 0.65), P.place(P.HORN, Vector2(0.0, 1.3), 0.7), P.place(P.HORN, Vector2(7.0, 1.3), 0.7, 0, true)],
		"features": P.spire_windows(top, 0.65)})
	out.append({"name": "O PINCER", "rows": ["1SS#W2", "#SS#D#", "4E#EE3"],
		"shapes": P.fork(Vector2(5.6, 1.5), 0.55, 1),
		"features": [
			{"type": "thruster", "x": 0.45, "y": 0.6, "len": 0.6}, {"type": "thruster", "x": 0.1, "y": 1.5, "len": 0.5},
			{"type": "window", "poly": [5.35, 1.1, 5.85, 1.25, 5.85, 1.75, 5.35, 1.9]}]})
	return out


## A polygon mirrored left for right across a core `wide` cells wide, wound the same way.
static func _mirror(flat: Array, wide: float) -> Array:
	var out: Array = []
	for i in range(flat.size() - 2, -1, -2):
		out.append(wide - float(flat[i]))
		out.append(flat[i + 1])
	return out


## Batch 2 (2026-11-21), for Joey to accept before any goes into the game: three of the
## eight ships he drew (docs/reference/ship-concepts-joey-2026-11-21.png: the Delta
## Interceptor, the hauler, the fork) redrawn as HullBuilder draws, and three new ones of
## the assistant's in place of the five on his sheet that follow well-known film ships.
## All stand on their bells. A side engine pod is a shape with a bell under it.
func batch_hulls() -> Array[Dictionary]:
	var P := ShipParts
	var out: Array[Dictionary] = []
	# P DELTA INTERCEPTOR: nearly all wing, a pointed cockpit in the middle, two small bells
	var wing: Array = [0.08, 0.75, -3.3, 2.05, -2.7, 2.3, -1.2, 1.95, 0.08, 2.0]
	out.append({"name": "P DELTA INTERCEPTOR", "rows": ["1C2", "#C#", "E#E"],
		"shapes": [wing, _mirror(wing, 3.0), [1.0, 0.1, 1.5, -1.1, 2.0, 0.1]],
		"features": [{"type": "port", "x": -1.3, "y": 1.75, "s": 10}, {"type": "port", "x": 4.3, "y": 1.75, "s": 10}]})
	# Q HAULER: a round nose with a long canopy, a neck, a wide hold with six round hatches, an engine pod each side
	var pod: Array = [-0.05, 4.2, -0.35, 3.7, -1.05, 3.7, -1.35, 4.2, -1.35, 6.9, -0.05, 6.9]
	out.append({"name": "Q HAULER", "rows": [".1C2.", ".#C#.", ".#C#.", ".###.", "1###2", "#WWW#", "#WWW#", "4E#E3"],
		"shapes": [pod, _mirror(pod, 5.0)],
		"features": [{"type": "bell", "x": -0.7, "y": 6.9}, {"type": "bell", "x": 5.7, "y": 6.9}]})
	# R FORK: two tall prongs at the nose with the canopy between them, an engine pod each side
	var side: Array = [-0.05, 2.3, -0.3, 1.9, -0.9, 1.9, -1.15, 2.3, -1.15, 4.4, -0.05, 4.4]
	out.append({"name": "R FORK", "rows": ["1CC2", "#CC#", "#SS#", "#WD#", "4EE3"],
		"shapes": [P.place(P.TOWER, Vector2(0.9, 0.5), 0.7), P.place(P.TOWER, Vector2(3.1, 0.5), 0.7, 0, true), side, _mirror(side, 4.0)],
		"features": [{"type": "bell", "x": -0.6, "y": 4.4}, {"type": "bell", "x": 4.6, "y": 4.4}]})
	# S HERON (new): a tall slim hull, wings swept forward so their tips stand above the shoulders, a wide tail
	var heron: Array = [0.05, 3.3, -1.9, 1.3, -1.5, 3.5, 0.05, 4.4]
	var tail: Array = [0.05, 4.9, -0.9, 6.0, 0.05, 6.0]
	out.append({"name": "S HERON", "rows": ["12", "CC", "##", "#W", "S#", "#D", "EE"],
		"shapes": [heron, _mirror(heron, 2.0), tail, _mirror(tail, 2.0)], "features": []})
	# T TORTOISE (new): a low wide dome, a band of cargo round its middle, four bells and a stub fin each side
	var stub: Array = [0.05, 2.1, -0.8, 2.6, -0.8, 3.4, 0.05, 3.9]
	out.append({"name": "T TORTOISE", "rows": ["..1AA2..", ".1#CC#2.", "1##CC##2", "#SS##SS#", "#W#DD#W#", "4E#EE#E3"],
		"shapes": [stub, _mirror(stub, 8.0)], "features": []})
	# U TWIN (new): two hulls side by side, joined by a bridge that carries the cockpit
	out.append({"name": "U TWIN", "rows": ["1#..#2", "#WCCW#", "######", "#S..S#", "#D..##", "E#..#E"],
		"shapes": [], "features": [{"type": "port", "x": 3.0, "y": 2.5, "s": 14}]})
	return out


## Every hull section and component on its own, each on a 2 x 2 stub of hull.
func part_hulls() -> Array[Dictionary]:
	var P := ShipParts
	var stub: Array = ["##", "##"]
	var top := Vector2(1.0, 0.2)
	return [
		{"name": "SPIRE", "rows": stub, "shapes": [P.place(P.SPIRE, top, 0.45)], "features": P.spire_windows(top, 0.45, 0, false)},
		{"name": "TOWER", "rows": stub, "shapes": [P.place(P.TOWER, Vector2(0.9, 0.3), 0.5)]},
		{"name": "FORK", "rows": ["###", "###"], "shapes": P.fork(Vector2(1.5, 0.3), 0.5)},
		{"name": "DELTA FIN", "rows": stub, "shapes": [P.place(P.DELTA, Vector2(0.0, 0.2), 0.65)]},
		{"name": "HORN", "rows": stub, "shapes": [P.place(P.HORN, Vector2(0.0, 1.2), 0.6)]},
		{"name": "WING", "rows": stub, "shapes": [P.place(P.WING, Vector2(0.0, 0.0), 0.55)]},
		{"name": "TAB", "rows": stub, "shapes": [P.place(P.TAB, Vector2(1.0, 0.0))]},
		{"name": "NOSE CONE", "rows": stub, "shapes": [P.place(P.CONE, Vector2(2.0, 1.0))],
			"features": [{"type": "window", "poly": [3.5, 0.7, 4.1, 0.86, 4.1, 1.14, 3.5, 1.3]}]},
		{"name": "BLUNT NOSE", "rows": stub, "shapes": [P.place(P.BLUNT, Vector2(2.0, 1.0), 0.66)],
			"features": [{"type": "port", "x": 2.7, "y": 0.95, "s": 18}]},
		{"name": "BELLY POD", "rows": stub, "shapes": [P.place(P.POD, Vector2(1.0, 2.0), 0.45)], "features": [{"type": "bell", "x": 1.0, "y": 2.2}]},
		{"name": "THRUSTER", "rows": stub, "features": [{"type": "thruster", "x": 0.1, "y": 1.0, "len": 0.4}]},
		{"name": "NACELLE", "rows": stub, "features": [{"type": "thruster", "x": 0.1, "y": 1.0, "len": 1.5}]},
		{"name": "ENGINE", "rows": ["##", "E#"]},
		{"name": "LEG", "rows": ["##", "#L"]},
		{"name": "CANNON", "rows": stub, "features": [{"type": "cannon", "x": 1.0, "y": 0.06, "r": 0.3, "deg": -45.0}]},
		{"name": "ANTENNA", "rows": ["A#", "##"]},
		{"name": "DOOR", "rows": ["##", "D#"]},
		{"name": "PORTHOLE", "rows": ["W#", "##"]},
		{"name": "CANOPY", "rows": ["CC", "##"]},
		{"name": "COCKPIT", "rows": stub, "features": [{"type": "window", "poly": [0.55, 0.45, 1.45, 0.45, 1.75, 1.3, 0.25, 1.3]}]},
		{"name": "CARGO", "rows": ["SS", "SS"]},
		{"name": "STRIPE", "rows": ["TT", "##"]},
	]


# 3 x 5 pixel font for labels: each glyph is five rows of three bits.
const FONT: Dictionary[String, Array] = {
	"A": [2, 5, 7, 5, 5], "B": [6, 5, 6, 5, 6], "C": [3, 4, 4, 4, 3], "D": [6, 5, 5, 5, 6], "E": [7, 4, 6, 4, 7], "F": [7, 4, 6, 4, 4],
	"G": [3, 4, 5, 5, 3], "H": [5, 5, 7, 5, 5], "I": [7, 2, 2, 2, 7], "J": [1, 1, 1, 5, 2], "K": [5, 5, 6, 5, 5], "L": [4, 4, 4, 4, 7],
	"M": [5, 7, 7, 5, 5], "N": [6, 5, 5, 5, 5], "O": [2, 5, 5, 5, 2], "P": [6, 5, 6, 4, 4], "Q": [2, 5, 5, 6, 3], "R": [6, 5, 6, 5, 5],
	"S": [3, 4, 2, 1, 6], "T": [7, 2, 2, 2, 2], "U": [5, 5, 5, 5, 7], "V": [5, 5, 5, 5, 2], "W": [5, 5, 7, 7, 5], "X": [5, 5, 2, 5, 5],
	"Y": [5, 5, 2, 2, 2], "Z": [7, 1, 2, 4, 7],
}


func _text(img: Image, at: Vector2i, text: String, c: Color) -> void:
	var x := at.x
	for ch in text:
		if FONT.has(ch):
			var rows: Array = FONT[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx):
						img.set_pixel(x + rx, at.y + ry, c)
		x += 4


func _init() -> void:
	var which := "all"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			which = arg.trim_prefix("--sheet=")
		if arg == "--lying":
			_lying = true
	var base: Array[Dictionary] = []
	for spec in base_hulls():
		base.append(_v5(spec))
	var variants: Array[Dictionary] = []
	for spec in variant_hulls():
		variants.append(_v5(spec))
	if which == "base" or which == "all":
		_sheet(base, "ship_concepts" if _lying else "ship_concepts_v5", 1000, 100)
	if which == "variants" or which == "all":
		_sheet(variants, "ship_variants" if _lying else "ship_variants_v5", 1000, 200)
	if which == "batch":
		_sheet(batch_hulls(), "ship_batch_2", 1000, 600)
	if which == "parts" or which == "all":
		_sheet(part_hulls(), "ship_parts", 760, 300)
	if which == "sections" or which == "all":
		# the Anvil as it flew; its four sections as they are cut (cut C: plain blocks, no fin
		# on any); its two delta fins, parts of their own; and the six put back together
		var whole: Array[Dictionary] = [ShipSpecs.anvil()]
		var fin := ShipSpecs.drawn(ShipSpecs.site_spec(&"delta"))
		var fins: Array[Dictionary] = [fin]
		var rebuilt := ShipPlan.anvil(Vector2i(2, 0))
		for place: Array in ShipSpecs.anvil_fins():
			var id := StringName("fin%d" % rebuilt.parts.size())
			var spec := ShipSpecs.site_spec(&"delta")
			spec["id"] = id
			rebuilt.add(spec, Vector2i(2, 0) + (place[0] as Vector2i), place[1])
		var again := ShipSpecs.drawn(rebuilt.spec("REBUILT WITH BOTH FINS"))
		_sheet(whole + ShipSpecs.anvil_sections() + fins + ([again] as Array[Dictionary]), "ship_sections", 1000, 400)
	quit()


func _sheet(specs: Array[Dictionary], file: String, sheet_w: int, seed_base: int) -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var label_h := 10
	var sheet_rows: Array[Array] = [[]]
	var x := GAP
	var images: Array[Image] = []
	for i in specs.size():
		var img := HullBuilder.build(specs[i], t.color_line, t.color_dim, t.color_bg, t.color_astronaut, seed_base + i)
		images.append(img)
		if x + img.get_width() + GAP + 16 > sheet_w and not sheet_rows[-1].is_empty():
			sheet_rows.append([])
			x = GAP
		sheet_rows[-1].append(i)
		x += maxi(img.get_width(), 48) + GAP + 16
	var total_h := GAP
	var row_h: PackedInt32Array = []
	for row: Array in sheet_rows:
		var h := 0
		for i: int in row:
			h = maxi(h, images[i].get_height())
		row_h.append(h)
		total_h += h + label_h + GAP
	var sheet := Image.create_empty(sheet_w, total_h, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	var y := GAP
	for ri in sheet_rows.size():
		x = GAP
		var ground := y + row_h[ri] - HullBuilder.PAD       # the lowest bell rim or leg rests here
		for gx in range(0, sheet_w, 2):
			sheet.set_pixel(gx, ground, t.color_dim)
		for i: int in sheet_rows[ri]:
			var img := images[i]
			sheet.blend_rect(man, Rect2i(Vector2i.ZERO, man.get_size()), Vector2i(x, ground - man.get_height()))
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x + 16, y + row_h[ri] - img.get_height()))
			_text(sheet, Vector2i(x, ground + 4), String(specs[i]["name"]), t.color_line)
			x += maxi(img.get_width(), 48) + GAP + 16
		y += row_h[ri] + label_h + GAP
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/%s.png" % file)
	print("debug_out/%s.png  %s" % [file, sheet.get_size()])
