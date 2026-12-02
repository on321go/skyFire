class_name ShipSpecs
## Hull specs the game itself uses (HullBuilder format). The rest of the fleet still lives in
## tools/ship_concepts.gd as concepts; specs move here as ships go into the game.


## D ANVIL: the fat capsule with delta fins. The player's crashed ship (Joey, 2026-11-13).
static func anvil() -> Dictionary:
	return {"name": "D ANVIL", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
		"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 1.9)), ShipParts.place(ShipParts.DELTA, Vector2(6.0, 1.9), 1.0, 0, true)],
		"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]}


## The crashed Anvil cut along cell seams into four plain hull sections (cut C, 2026-11-21;
## cut B, Joey 2026-11-13, had a fin welded to the base and one to the cargo and a base four
## cells wide: "almost impossible to build another ship with them"). Each is a plain block
## that fits the parts kit: the two body pieces are three cells wide, the nose and the
## engines the Anvil's full six. The whole Anvil's picture is unchanged, so the door at the
## foot of the third column now goes with the cargo bay. The two delta fins are parts of
## their own, buried apart from the sections (core/world/sites.gd): anvil_fins().
## The base stays at spawn; the nose, cargo and engines are buried (core/world/structures.gd).
## "cabin": a ship must have one such part (ShipPlan's rule 2): one with a window to fly
## from. The nose counts as well as the base (Joey, 2026-11-20: refused "because I had no
## cabin ... but I had a nose and cargo area").
static func anvil_sections() -> Array[Dictionary]:
	return [
		{"id": &"base", "name": "BASE", "cabin": true, "rows": ["#W#", "#CC"]},
		{"id": &"nose", "name": "NOSE", "cabin": true, "rows": [".1AA2.", "1####2"],
			"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]},
		{"id": &"cargo", "name": "CARGO", "rows": ["#S#", "#SD"]},
		{"id": &"engines", "name": "ENGINES", "rows": ["LE#EEL"]}]


## Where each section's top-left hull cell is in the whole Anvil: its blueprint (tech spec
## M4D section 3). The sections' rows laid at these places give anvil()'s rows.
static func anvil_blueprint() -> Dictionary[StringName, Vector2i]:
	return {&"nose": Vector2i(0, 0), &"cargo": Vector2i(0, 2), &"base": Vector2i(3, 2), &"engines": Vector2i(0, 4)}


## Where the Anvil's two delta fins go, as parts of their own (the kit's DELTA FIN, the
## second flipped), measured as anvil_blueprint() is: each [top-left cell, flipped]. The
## fin's one hull cell lies beside the leg at each end of the engines.
static func anvil_fins() -> Array[Array]:
	return [[Vector2i(-2, 2), false], [Vector2i(6, 2), true]]


## A DART, as drawn lying down (nose to the right). The pod buried inside the drones'
## reach is this hull, stood on its tail when it is built: pod().
static func dart() -> Dictionary:
	return {"name": "A DART", "rows": ["1A##", "#ED#"],
		"shapes": [[3.6, 0.02, 5.9, 0.5, 6.35, 0.8, 6.35, 1.2, 5.9, 1.5, 3.6, 1.98]],
		"features": [
			{"type": "cannon", "x": 4.7, "y": 0.2, "r": 0.28, "deg": -40.0}, {"type": "cannon", "x": 4.7, "y": 1.8, "r": 0.28, "deg": 40.0},
			{"type": "thruster", "x": 0.5, "y": 0.45, "len": 0.5}, {"type": "thruster", "x": 0.1, "y": 1.1, "len": 0.6},
			{"type": "thruster", "x": 0.1, "y": 1.7, "len": 0.4},
			{"type": "window", "poly": [5.5, 0.7, 6.1, 0.86, 6.1, 1.14, 5.5, 1.3]},
			{"type": "port", "x": 2.5, "y": 0.5}]}


## H LONGHAUL, as it was first drawn lying down: the freighter. Only the source for
## longhaul_standing(): since sheet version 5 no ship has side engines or bells on its belly.
static func longhaul() -> Dictionary:
	return {"name": "H LONGHAUL", "rows": ["1CC2.....", "###SSSSSS", "#W#SSSSSS", "D########"],
		"shapes": [
			[8.5, 1.0, 9.4, 1.0, 10.85, 1.8, 11.0, 2.0, 11.0, 3.05, 10.85, 3.25, 9.4, 4.0, 8.5, 4.0],
			[0.4, 3.9, 1.4, 4.85, 5.3, 4.85, 6.8, 3.9]],
		"features": [
			{"type": "thruster", "x": 0.1, "y": 1.5, "len": 0.5}, {"type": "thruster", "x": 0.1, "y": 2.5, "len": 0.5},
			{"type": "bell", "x": 2.0, "y": 4.85}, {"type": "bell", "x": 3.3, "y": 4.85}, {"type": "bell", "x": 4.6, "y": 4.85},
			{"type": "port", "x": 9.75, "y": 1.9, "s": 18}, {"type": "port", "x": 10.35, "y": 2.7, "s": 18}]}


## H LONGHAUL as the version 5 sheet has it (Joey, 2026-11-20: every ship takes off
## vertically): on its tail, its belly bells and legs gone, three bells at its back.
const LONGHAUL_THIRD := Vector2(3.5, 0.1)        # where its third bell goes (on_tail's `third`)
static func longhaul_standing() -> Dictionary:
	return on_tail(longhaul(), LONGHAUL_THIRD)


## The pod (tech spec M4D section 7): a small whole hull, the Dart on its tail, buried
## inside the drones' reach. 2 x 4 cells.
## It is a part as well as a ship (M4D step 15): fetched, it goes on the blueprint like any
## other, and alone it is a whole ship (a cabin, engines, nothing under them). Its foot is
## 'B' (ShipPlan.BELLS): hull whose bells are its own features, not HullBuilder's 'E'. Its
## numbers are its own: one engine slot, on a hull under a third the Anvil's weight. Its
## tank was its size's share (6.9: 34 s of full throttle) and its thrust a booster's (500)
## until Joey asked for more range (2026-11-22: "Yes, the POD should also be enhanced",
## with the bigger tanks of his own six; he had found it "ran out of fuel very fast"):
## now 12 (60 s, under the Delta's 80), and the thrust that keeps the lift-off he flew,
## since fuel weighs.
const POD_FUEL := 12.0
const POD_THRUST := 765.0
static func pod() -> Dictionary:
	var spec := on_tail(dart())
	var rows: Array = spec["rows"]
	rows[rows.size() - 1] = String(rows[rows.size() - 1]).substr(0, 1) + "B"       # "4#" -> "4B": the cell its three bells hang from
	spec["id"] = &"pod"
	spec["name"] = "POD"
	spec["cabin"] = true
	spec["stats"] = {"thrust": POD_THRUST, "fuel": POD_FUEL, "engine_slots": 1}
	return spec


## The loot wreck (tech spec M4D section 7): a freighter too broken to repair or lift,
## 300 to 450 tiles out. The version 5 Longhaul, 4 x 9 cells standing; Sites lays it on its
## side. (First buried as the hull drawn lying down, with its side thrusters and belly
## bells; Joey, 2026-11-21: "you might be using old models".)
static func loot_wreck() -> Dictionary:
	var spec := longhaul_standing()
	spec["id"] = &"wreck"
	spec["name"] = "WRECK"
	return spec


## What a buried site holds, by kind (core/world/sites.gd): a kind of part from the kit,
## the pod or the loot wreck. Empty for a kind there is not. **The rows of anything here
## are part of the world:** changing them moves what is buried and resets every save.
static func site_spec(kind: StringName) -> Dictionary:
	if kind == &"pod":
		return pod()
	if kind == &"wreck":
		return loot_wreck()
	for spec in part_kinds():
		if spec["id"] == kind:
			var out := spec.duplicate()
			out.erase("count")
			return out
	for spec in whole_ships() + ship_pieces():       # one of Joey's whole ships, or a piece of one: a site of its own, never dealt from the bag
		if spec["id"] == kind and not retired(kind):
			return spec
	return {}


## True for a ship of Joey's that is found in pieces (the Rocket, the Needle, the Heavy):
## its whole spec is no part any more (docs/tech-spec-m5.md section 8, step 14). It is
## not in the library and nothing buries it; whole_ships() still has it, for its name
## and picture in the catalogue and in the skylines' old wrecks.
static var _retired: Dictionary[StringName, bool] = {}
static func retired(id: StringName) -> bool:
	if _retired.is_empty():
		for piece: Dictionary in ShipPieceSpecs.DATA:
			_retired[piece["of"]] = true
	return _retired.has(id)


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
## the buried sites bring real ones. Version 3 (2026-11-21). Joey built with the first
## ("an impossible game of tetris": its spires and fins hung over squares they did not
## fill) and with the second, plain blocks that fitted ("a good improvement but the nose
## sections and hulls from our parts list and completed ships are the styling I think the
## game needs"). So: the second kit's rules, with the concept sheets' shapes back.
##   - **what you see is inside what it fills:** nothing is drawn outside a part's own
##     cells but the bell under an engine. A shaped part (a spire, a delta fin) fills the
##     whole box round its shape: the cells its shape leaves open are '_' in its rows,
##     kept clear, its own, never hull (ShipPlan). No other part can sit in them.
##   - **everything is one, two or three cells wide**, so any nose sits on any body of its
##     width and bodies stack to any height: slim, wide, or stepped.
##   - **wings, fins and boosters are parts of their own**, for the sides: drawn for the
##     left, FLIP for the right.
## Each is a part like any other: its numbers come from its hull cells (ShipPlan.Part.stats)
## unless "stats" says more. "cabin": it has a window to fly from (ShipPlan's rule 2).
## Several of a kind have ids of their own (hull2, hull2b): a part is one thing.
static func test_parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kind in part_kinds():
		for n in int(kind.get("count", 1)):
			var part := kind.duplicate()
			part.erase("count")
			if n > 0:
				part["id"] = StringName("%s%s" % [kind["id"], "bcdef"[n - 1]])
			out.append(part)
	return out


## The kinds of part there are: the kit above, one entry a kind ("count": how many of it
## the kit hands out). Also what the buried sites are dealt from (core/world/sites.gd).
static func part_kinds() -> Array[Dictionary]:
	return [
		# noses, each with its cockpit: the Ark's spire in two widths, the Anvil's capsule, a small cone
		{"id": &"spire3", "name": "SPIRE 3", "cabin": true, "rows": ["___", "_#_", "_#_", "_#_", "###"],
			"shapes": [[0.0, 5.0, 0.0, 4.0, 0.95, 0.3, 1.2, 0.05, 1.8, 0.05, 2.05, 0.3, 3.0, 4.0, 3.0, 5.0]],
			"features": [{"type": "window", "poly": [1.15, 0.5, 1.85, 0.5, 2.05, 1.15, 0.95, 1.15]},
				{"type": "window", "poly": [0.95, 1.7, 1.2, 1.7, 1.1, 2.6, 0.8, 2.6]}, {"type": "window", "poly": [1.85, 1.75, 2.1, 1.75, 2.25, 2.3, 2.0, 2.3]}]},
		{"id": &"spire2", "name": "SPIRE 2", "cabin": true, "rows": ["__", "__", "##"],
			"shapes": [[0.0, 3.0, 0.0, 2.0, 0.55, 0.25, 0.75, 0.05, 1.25, 0.05, 1.45, 0.25, 2.0, 2.0, 2.0, 3.0]],
			"features": [{"type": "window", "poly": [0.75, 0.45, 1.25, 0.45, 1.4, 0.95, 0.6, 0.95]}]},
		{"id": &"capsule3", "name": "CAPSULE 3", "cabin": true, "rows": ["1#2", "###"],
			"features": [{"type": "window", "poly": [0.95, 0.5, 2.05, 0.5, 2.35, 1.4, 0.65, 1.4]}]},
		{"id": &"cone1", "name": "CONE 1", "cabin": true, "rows": ["_", "#"],
			"shapes": [[0.0, 2.0, 0.0, 1.0, 0.3, 0.25, 0.5, 0.05, 0.7, 0.25, 1.0, 1.0, 1.0, 2.0]],
			"features": [{"type": "port", "x": 0.5, "y": 1.45, "s": 12}]},
		# bodies: two cells tall, one to three wide, panelled as the concept hulls are
		{"id": &"hull1", "name": "HULL 1", "rows": ["#", "#"], "count": 2},
		{"id": &"hull2", "name": "HULL 2", "rows": ["W#", "##"], "count": 2},
		{"id": &"hull3", "name": "HULL 3", "rows": ["#W#", "###"], "count": 2},
		{"id": &"cabin2", "name": "CABIN 2", "cabin": true, "rows": ["CC", "D#"]},
		{"id": &"cargo2", "name": "CARGO 2", "rows": ["SS", "SS"]},
		{"id": &"cargo3", "name": "CARGO 3", "rows": ["SSS", "SSS"]},
		{"id": &"tank2", "name": "FUEL TANK 2", "rows": ["TT", "##"], "stats": {"fuel": 20.0}},
		# engines: one cell tall, a bell under every cell
		{"id": &"engine1", "name": "ENGINE 1", "rows": ["E"], "count": 2},
		{"id": &"engine2", "name": "ENGINE 2", "rows": ["EE"]},
		{"id": &"engine3", "name": "ENGINE 3", "rows": ["EEE"]},
		# for the sides: the Anvil's delta fin and the Ark's horn, then plain wedges that fill their cells
		{"id": &"delta", "name": "DELTA FIN", "rows": ["__", "__", "_#"], "shapes": [[2.0, 0.05, 2.0, 3.0, 0.55, 3.0]], "count": 2},
		{"id": &"horn", "name": "HORN", "rows": ["__", "#_", "#_"], "shapes": [[0.0, 3.0, 0.0, 0.3, 0.85, 0.3, 1.85, 2.7, 1.95, 3.0]], "count": 2},
		{"id": &"fin", "name": "FIN", "rows": ["1"], "count": 2},
		{"id": &"wing", "name": "WING", "rows": ["1", "#"], "count": 2},
		{"id": &"bigwing", "name": "BIG WING", "rows": [".1", "1#", "##"], "count": 2},
		{"id": &"booster", "name": "BOOSTER", "rows": ["_", "#", "E"],
			"shapes": [[0.0, 2.0, 0.0, 1.0, 0.3, 0.25, 0.5, 0.05, 0.7, 0.25, 1.0, 1.0, 1.0, 2.0]], "count": 2}]


## Joey's own ships, brought in from his drawings as they are (docs/tech-spec-ships.md):
## each a part that is a whole ship, as the pod is, and never cut into parts. A spec with
## an "image" is drawn from that picture, not by HullBuilder (picture()); its "tiles" are
## its solid 16 px tiles, read off the picture (footprint()); its rows are made from those
## (a cell with any solid tile is hull, 'B' over each nozzle); its bells are "bell"
## features, for the flames. All of it is written by tools/import_ship.gd into
## art/whole_ships.gd. **Not in part_kinds():** the buried sites are not dealt from these.
static func whole_ships() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec: Dictionary in WholeShips.DATA:
		out.append(spec.duplicate(true))
	return out


## One of Joey's ships whole, by id, retired or not (its name, its picture, the numbers
## its pieces add up to); empty if there is none.
static func whole_ship(id: StringName) -> Dictionary:
	for spec: Dictionary in WholeShips.DATA:
		if spec["id"] == id:
			return spec.duplicate(true)
	return {}


## The pieces of Joey's ships that are found in pieces (docs/tech-spec-m5.md section 8:
## the Rocket, the Needle, the Heavy), top to bottom, ship by ship. Each is a part with a
## picture of its own, as a whole ship is ("image", "tiles", rows made from them), and a
## kit part once it is in the fabricator: it may go on any ship. "of": the ship it was cut
## from; "at": its box's place in that ship, cells; "cabin": the top piece; "crate": its
## hull is wider than three cells (crated()). Their numbers add up to the whole ship's.
## Written by tools/import_ship.gd -- --pieces into art/ship_piece_specs.gd. Not in
## part_kinds(): there is one of each.
static func ship_pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec: Dictionary in ShipPieceSpecs.DATA:
		out.append(spec.duplicate(true))
	return out


## The pieces of one ship, top to bottom; none if it is not cut.
static func pieces_of(ship: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in ship_pieces():
		if spec["of"] == ship:
			out.append(spec)
	return out


## What the tuning panel's Give parts hands out besides the Anvil's sections: the test
## kit, Joey's ships that are whole, and the pieces of those that are cut.
static func given_parts() -> Array[Dictionary]:
	var out := test_parts()
	for spec in whole_ships():
		if pieces_of(spec["id"]).is_empty():
			out.append(spec)
	out.append_array(ship_pieces())
	return out


## True for a part the drones shrink to its crate where it lies, the crate going up a
## narrow shaft: one of Joey's whole ships (docs/tech-spec-ships.md section 4), or a piece
## of one whose hull is wider than three cells (docs/tech-spec-m5.md section 8).
static func crated(spec: Dictionary) -> bool:
	return bool(spec.get("whole", false)) or bool(spec.get("crate", false))


## A part's picture: HullBuilder's drawing of its spec, or, for a whole ship from Joey's
## art, its own image coloured from the palette.
static func picture(spec: Dictionary, line: Color, dim: Color, bg: Color, bright: Color, rng_seed: int) -> Image:
	if not spec.has("image"):
		return HullBuilder.build(spec, line, dim, bg, bright, rng_seed)
	var img := (load(spec["image"]) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return coloured(img, line, dim, bg, bright)


## Where a part's top-left hull cell is in picture(): a whole ship's image is its cells
## exactly, with its engines hanging below them.
static func origin_px(spec: Dictionary) -> Vector2i:
	return Vector2i.ZERO if spec.has("image") else HullBuilder.origin_px(spec)


## An image in tools/import_ship.gd's marker tones as the palette shows it: black the
## inside of the hull, grey his fainter lines, white his outlines, yellow the bright;
## and for a ship HullBuilder drew (art/ship_traces.gd), a lighter grey its softer line.
static func coloured(marked: Image, line: Color, dim: Color, bg: Color, bright: Color) -> Image:
	var out := Image.create_empty(marked.get_width(), marked.get_height(), false, Image.FORMAT_RGBA8)
	for y in marked.get_height():
		for x in marked.get_width():
			var c := marked.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.r > 0.75 and c.b < 0.5:
				out.set_pixel(x, y, bright)
			elif c.r > 0.9:
				out.set_pixel(x, y, line)
			elif c.r > 0.65:                             # HullBuilder's softer line (a traced ship: its frame and seams)
				out.set_pixel(x, y, line.darkened(0.2))
			else:
				out.set_pixel(x, y, dim if c.r > 0.25 else bg)
	return out


## A part's spec as HullBuilder draws it: the cells it only keeps clear ('_') are empty.
static func drawn(spec: Dictionary) -> Dictionary:
	var out := spec.duplicate()
	var rows: Array = []
	for row: String in spec["rows"]:
		rows.append(row.replace("_", ".").replace("B", "#"))     # and 'B' is plain hull to HullBuilder: its bells are features
	out["rows"] = rows
	return out


## Every part there is, by id: what a saved plan's parts are looked up in (ShipPlan.load_data).
## The Anvil's sections, the test kit, Joey's whole ships, and every part a buried site can hold: a site's id
## is "<kind>.<n>" (Sites: "delta.0"), n its number among the world's SITE_NUMBERS sites,
## and it is that kind's spec under its own id. The pod is in it too; the loot wreck is not a part.
const SITE_NUMBERS := 128        # 20 on a planet with no zones, 59 on one of six (Sites); space's ship pieces are numbered from 64 (Structures.SPACE_FIRST)
static var _library: Dictionary[StringName, Dictionary] = {}
static func library() -> Dictionary[StringName, Dictionary]:
	if _library.is_empty():
		for spec in anvil_sections() + test_parts() + whole_ships() + ship_pieces():
			if not retired(spec["id"]):
				_library[spec["id"]] = spec
		for kind in part_kinds():
			var of_kind := site_spec(kind["id"])
			for n in SITE_NUMBERS:
				var part := of_kind.duplicate(true)
				part["id"] = StringName("%s.%d" % [kind["id"], n])
				part["kind"] = kind["id"]
				_library[part["id"]] = part
		for spec in whole_ships() + ship_pieces():   # Joey's ships and their pieces, found in the ground (Sites.by_zone)
			if retired(spec["id"]):
				continue
			for n in SITE_NUMBERS:
				var part: Dictionary = spec.duplicate(true)
				part["id"] = StringName("%s.%d" % [spec["id"], n])
				part["kind"] = spec["id"]
				_library[part["id"]] = part
		for n in SITE_NUMBERS:                       # and the pod, a whole ship that is a part too
			var whole := pod()
			whole["id"] = StringName("pod.%d" % n)
			whole["kind"] = &"pod"
			_library[whole["id"]] = whole
	return _library


## True if what a site of this kind holds is something the drones can lift and the
## fabricator can place: a part, or the pod. Not the loot wreck.
static func is_part_kind(kind: StringName) -> bool:
	return kind != &"wreck" and not site_spec(kind).is_empty()


## The 16 px tiles a spec's core fills when it lies in the world: {"size": Vector2i (tiles),
## "solid": PackedByteArray (row-major, 1 = filled)}. A tile counts when the hull covers at
## least half of it, so a 45 degree wedge cell fills three of its four tiles. Fins, engine
## bells, legs and antennas ("shapes" and features) are drawn but never solid.
static func footprint(spec: Dictionary) -> Dictionary:
	if spec.has("tiles"):                            # a whole ship from Joey's art: its solid tiles are its picture's
		var lines := PackedStringArray(spec["tiles"])
		var grid := Vector2i(lines[0].length(), lines.size())
		var filled := PackedByteArray()
		filled.resize(grid.x * grid.y)
		for y in grid.y:
			for x in grid.x:
				filled[y * grid.x + x] = 1 if lines[y][x] == "#" else 0
		return {"size": grid, "solid": filled}
	var rows := PackedStringArray(spec["rows"])
	var per := HullBuilder.CELL / WorldCoords.TILE_PX          # tiles per cell side
	var size := Vector2i(rows[0].length(), rows.size()) * per
	var solid := PackedByteArray()
	solid.resize(size.x * size.y)
	for r in rows.size():
		for c in rows[r].length():
			var ch := rows[r][c]
			if ch == "." or ch == "_":                   # '_': a cell a shaped part only keeps clear (ShipPlan.CLEAR). 'B' is a full cell, as any letter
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
