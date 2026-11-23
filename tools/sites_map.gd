extends SceneTree
## Debug: where the crashed ship's sections and the buried sites lie (Structures, Sites).
##   godot --headless --path . -s res://tools/sites_map.gd -- --seed=1 [--list]
## Prints every placement (kind, tiles from the base, depth under the surface, how it lies)
## and writes two pictures, both with the base in the middle:
##   debug_out/sites_reach_<seed>.png  the drones' reach, 280 tiles either side, 4 px a tile
##   debug_out/sites_ring_<seed>.png   the whole ring, 2 px a tile
## Yellow: the crashed ship's own sections. Green: the eight picked sites. Orange: the
## sites beyond reach. Pink: the loot wreck. The number after a name is its tiles from the
## base. The two whole ships are labelled with their hulls. White: Joey's ships and their pieces.
## A planet of zones (--planet=home_m4 (the old planet)): a picture a zone in place of the reach
## (sites_zone<n>_<seed>_<planet>.png), its borders and the ends of its flat ground dotted.
## --list prints only, for several seeds: --seed=1,2,3.

const LETTERS: Dictionary = preload("res://tools/ship_concepts.gd").FONT
const DIGITS: Dictionary[String, Array] = {"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1],
	"5": [7, 4, 7, 1, 7], "6": [7, 4, 7, 5, 7], "7": [7, 1, 1, 1, 1], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7]}
const GROUND: PackedColorArray = [
	Color("0f1424"), Color("1d3049"), Color("2a4666"), Color("3a618a"), Color("31506f"),
	Color("2a4666"), Color("3a618a"), Color("f2f6fa"), Color("2a4666"), Color("ff3c6e"), Color("ffe14a"), Color("ffffff")]
const SECTION := Color("ffd23c")
const PICKED := Color("5cff8a")
const FAR := Color("ff8a5c")
const WRECK := Color("ff5cf0")
const LINE := Color("9fd8ff")
const HULLS: Dictionary[StringName, String] = {&"pod": "POD THE DART", &"wreck": "LOOT WRECK THE LONGHAUL"}   # which hull a whole ship is, on its label
const SKY := 62                   # rows drawn above row 0
const DEEP := 150                 # rows drawn below it


func _init() -> void:
	var seeds: PackedInt32Array = [1]
	var only_list := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seeds = []
			for s in arg.trim_prefix("--seed=").split(","):
				seeds.append(s.to_int())
		if arg == "--list":
			only_list = true
	var planet := load("res://data/planets/home.tres") as PlanetDef
	for arg in OS.get_cmdline_user_args():           #: the planet of milestone 5 (its pictures' names end _home)
		if arg.begins_with("--planet="):
			planet = load("res://data/planets/%s.tres" % arg.get_slice("=", 1)) as PlanetDef
	for world_seed in seeds:
		var sampler := WorldGen.Sampler.new(planet, world_seed)
		_print(planet, world_seed, sampler)
		if not only_list:
			var base := sampler.structures.placements[0]
			var mid := base.cell.x + base.size.x / 2
			if planet.zone_count > 0:                # a planet of zones: a picture a zone, its landing ground in the middle (sites_zone<n>_<seed>_<planet>.png)
				for zone in planet.zone_count:
					_picture(planet, world_seed, sampler, planet.zone_tiles() / 2 + 16, 2, "zone%d" % zone, planet.zone_middle(zone))
			else:
				_picture(planet, world_seed, sampler, 280, 2, "reach", mid)
			_picture(planet, world_seed, sampler, planet.ring_tiles() / 2, 1, "ring", mid)
	quit()


## Signed tiles from the base's middle to a placement's, the short way round.
func _from_base(st: Structures, p: Structures.Placement, ring: int) -> int:
	var base := st.placements[0]
	return posmod(p.cell.x + p.size.x / 2 - (base.cell.x + base.size.x / 2) + ring / 2, ring) - ring / 2


func _print(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler) -> void:
	var st := sampler.structures
	var ring := planet.ring_tiles()
	print("seed %d  gen %s  base at x %d" % [world_seed, WorldGen.fingerprint(planet, world_seed), st.placements[0].cell.x])
	var loot := LootGen.new(planet, world_seed, sampler, load("res://data/loot/loot_table.tres") as LootTable, null, load("res://data/loot/module_table.tres") as LootTable)
	for i in st.placements.size():
		var p := st.placements[i]
		var modules := 0                             # ship modules in the ground within LootGen.SITE_REACH of it (M4D step 14)
		for y in range(-LootGen.SITE_REACH, p.size.y + LootGen.SITE_REACH):
			for x in range(-LootGen.SITE_REACH, p.size.x + LootGen.SITE_REACH):
				var item := loot.at(p.cell + Vector2i(x, y))
				if item != null and Item.SHIP_TYPES.has(item.type):
					modules += 1
		var open := 0
		for y in range(p.cell.y - Structures.HIDE_MARGIN, p.cell.y + p.size.y + Structures.HIDE_MARGIN):
			for x in range(p.cell.x - Structures.HIDE_MARGIN, p.cell.x + p.size.x + Structures.HIDE_MARGIN):
				if sampler.terrain(Vector2i(x, y)) == WorldGen.Tile.AIR:
					open += 1
		print("  %2d %-12s %-13s %5d from base  top %3d under the surface (row %3d)  %2d x %-2d  turns %d%s%s" % [i, p.id, p.title,
			_from_base(st, p, ring), p.cell.y - sampler.surface_y(p.cell.x + p.size.x / 2), p.cell.y, p.size.x, p.size.y, p.turns, " flipped" if p.flip else "",
			"" if open == 0 or i == 0 else "  (%d open tiles near it)" % open], "  modules beside it: %d" % modules)


func _picture(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler, half: int, px: int, name: String, mid: int) -> void:
	var st := sampler.structures
	var ring := planet.ring_tiles()
	var img := Image.create_empty(half * 2 * px, (SKY + DEEP) * px, false, Image.FORMAT_RGB8)
	for y in SKY + DEEP:
		for x in half * 2:
			img.fill_rect(Rect2i(x * px, y * px, px, px), GROUND[sampler.terrain(Vector2i(mid - half + x, y - SKY))])
	# the drones' reach
	if planet.zone_count > 0:                        # the zone's borders, and the ends of the flat ground
		for x in half * 2:
			var col := mid - half + x
			var border := posmod(col - planet.zone_first(), planet.zone_tiles()) == 0
			var flat_end := LandingGrounds.from_middle(planet, col) == planet.landing_half_tiles
			if border or flat_end:
				for y in range(0, img.get_height(), 4 if border else 8):
					img.fill_rect(Rect2i(x * px, y, 1, 2), LINE)
				if border:
					_text(img, Vector2i(x * px + 3, 3), "ZONE %d" % planet.zone_of(col), LINE)
	for side: int in ([-1, 1] if planet.zone_count == 0 else []):
		var rx := (half + side * Sites.SPAN) * px
		if rx >= 0 and rx < img.get_width():
			for y in range(0, img.get_height(), 4):
				img.fill_rect(Rect2i(rx, y, 1, 2), LINE)
			_text(img, Vector2i(rx + (3 if side > 0 else -67), 3), "DRONES REACH %d" % Sites.SPAN, LINE)
	_text(img, Vector2i(3, img.get_height() - 8), "SEED %d   YELLOW THE ANVILS SECTIONS   GREEN PICKED SITES   ORANGE SITES BEYOND REACH   PINK THE LOOT WRECK   WHITE HIS SHIPS AND PIECES   NUMBERS ARE TILES FROM THE %s" % [world_seed, "BASE" if planet.zone_count == 0 or name == "ring" else "ZONES MIDDLE"], LINE)
	var label_row := 0
	for i in st.placements.size():
		var p := st.placements[i]
		var d := posmod(p.cell.x + p.size.x / 2 - mid + ring / 2, ring) - ring / 2
		if absi(d) + p.size.x > half:
			continue
		var c := SECTION if i < Structures.SECTIONS else (PICKED if i < Structures.SECTIONS + Sites.PICKED.size() else FAR)
		if p.part == &"wreck":
			c = WRECK
		if not ShipSpecs.whole_ship(p.part).is_empty() or not ShipSpecs.site_spec(p.part).get("of", &"") == &"":
			c = Color.WHITE                              # one of his ships, or a piece of one
		var left := half + posmod(p.cell.x - mid + ring / 2, ring) - ring / 2
		for y in p.size.y:
			for x in p.size.x:
				if p.solid[y * p.size.x + x] != 0:
					img.fill_rect(Rect2i((left + x) * px, (p.cell.y + y + SKY) * px, px, px), c)
		var box := Rect2i((left - 2) * px, (p.cell.y - 2 + SKY) * px, (p.size.x + 4) * px, (p.size.y + 4) * px)
		for x in range(box.position.x, box.end.x):
			for y: int in [box.position.y, box.end.y - 1]:
				if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
					img.set_pixel(x, y, c)
		for y in range(box.position.y, box.end.y):
			for x: int in [box.position.x, box.end.x - 1]:
				if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
					img.set_pixel(x, y, c)
		var text := "%s %d" % [HULLS.get(p.part, p.title), absi(d)] if i > 0 else "BASE"
		var at := Vector2i(clampi(box.position.x + box.size.x / 2 - text.length() * 2, 2, img.get_width() - text.length() * 4 - 2), box.end.y + 3 + (label_row % 2) * 8)
		_text(img, at, text, c)
		label_row += 1
	if true:
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	var path := "res://debug_out/sites_%s_%d%s.png" % [name, world_seed, "" if planet.zone_count == 0 else "_" + String(planet.id)]
	img.save_png(path)
	print(path, "  ", img.get_size())


func _text(img: Image, at: Vector2i, text: String, c: Color) -> void:
	var x := at.x
	for ch in text:
		if LETTERS.has(ch) or DIGITS.has(ch):
			var rows: Array = LETTERS[ch] if LETTERS.has(ch) else DIGITS[ch]
			for ry in 5:
				for rx in 3:
					var px := Vector2i(x + rx, at.y + ry)
					if int(rows[ry]) & (4 >> rx) and px.x >= 0 and px.y >= 0 and px.x < img.get_width() and px.y < img.get_height():
						img.set_pixel(px.x, px.y, c)
		x += 4
