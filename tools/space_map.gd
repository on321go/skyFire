extends SceneTree
## Debug: the whole of space as the game's own generator makes it (tech spec M6 step 3).
##   godot --headless --path . -s res://tools/space_map.gd -- --seed=1 [--list]
## Prints, a zone, how many of each kind its look asks for and how many found room, and
## how long the field and its chunks took to make. Writes, at one px a tile:
##   debug_out/space_map_<seed>.png          the whole field (3 by 3 zones, the barrier round it)
##   debug_out/space_map_<seed>_half.png     the same at half size, to look at whole
##   debug_out/space_zone_<col>_<row>_<seed>.png   each zone cut out of it
##   debug_out/space_giant_<seed>.png        the first giant at 4 px a tile: its caves and core
## Every tile in the pictures is asked of WorldGen.gen_chunk, a chunk at a time, and only
## for the chunks the game would make (WorldGen.is_empty_space is false). The rest (the
## discs, the lanes, the canisters, the loose things, the derelicts' rooms, the marks) is
## drawn from SpaceField.
## --list prints only, for several seeds: --seed=1,2,3.

const LETTERS: Dictionary = preload("res://tools/ship_concepts.gd").FONT
const MARKS: Dictionary[String, Array] = {"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1],
	"5": [7, 4, 7, 1, 7], "6": [7, 4, 7, 5, 7], "7": [7, 1, 1, 1, 1], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7],
	":": [0, 2, 0, 2, 0], ",": [0, 0, 0, 2, 4], ".": [0, 0, 0, 0, 2], "-": [0, 0, 7, 0, 0], "+": [0, 2, 7, 2, 0], "/": [1, 1, 2, 4, 4]}
const BG := Color("0b1020")
const TILES: PackedColorArray = [
	Color("0b1020"), Color("6b5a44"), Color("5d7896"), Color("2f4263"), Color("bfeaff"), Color("ffb84a"),
	Color("d78bff"), Color("f2f6fa"), Color("6dff9a"), Color("ff3c6e"), Color("ffe14a"), Color("ffffff"), Color("c9ced6")]
const TILE_WORDS := "ROCK BLUE-GREY   HARD CORE DARK   ICE PALE   ORE ORANGE   CRYSTAL VIOLET   GLOW CRYSTALS GREEN   SCRAP LIGHT GREY"
const LINE := Color("35507a")
const LANE := Color("2a5d86")
const BARRIER := Color("7a5cc8")
const TEXT := Color("9fd8ff")
const WHITE := Color("f2f6fa")
const PIECE := Color("ffe14a")
const DERELICT := Color("ff8a5c")
const LOOSE := Color("7d8794")
const PLANET := Color("16243c")
const MARGIN := 48                # px round the field
const TOP := 96                   # and above it, for the title
const FOOT := 124                 # and below, for the key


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
	var planet := load("res://data/planets/space.tres") as PlanetDef
	for world_seed in seeds:
		var field := SpaceField.make(planet, world_seed)      # made afresh, to time it
		_print(planet, world_seed, field)
		if not only_list:
			_picture(planet, world_seed)
	quit()


func _print(planet: PlanetDef, world_seed: int, field: SpaceField) -> void:
	var def := planet.space
	print("seed %d  gen %s  the field made in %d ms: %d bodies, %d canisters, %d loose things, %d lanes, %d planets" % [world_seed, WorldGen.fingerprint(planet, world_seed),
		field.made_ms, field.bodies.size(), field.canisters.size(), field.loose.size(), field.lanes.size(), field.discs.size()])
	print("  islands: %d, %d of them put in a stretch the others had left bare" % [field.hearts.size(), field.filled])
	print("  placed/asked            small rocks    rocks   giants     junk derelicts   pieces canisters    loose")
	var total := PackedInt32Array()
	total.resize(SpaceField.COUNTS)
	var order: PackedInt32Array = [SpaceField.Kind.SMALL, SpaceField.Kind.ROCK, SpaceField.Kind.GIANT, SpaceField.Kind.JUNK, SpaceField.Kind.DERELICT, SpaceField.Kind.PIECE, SpaceField.CANISTERS, SpaceField.LOOSE]
	for z in def.cells.size():
		var line := "  %d,%d %-16s" % [def.cells[z].at.x, def.cells[z].at.y, SpaceZones.title(def, z)]
		for k in order:
			line += "%11s" % ("%d/%d" % [field.placed[z][k], field.asked[z][k]])
			total[k] += field.placed[z][k]
		print(line)
	var sum := "  the whole field     "
	for k in order:
		sum += "%11d" % total[k]
	print(sum)
	for l in field.lanes:
		print("  lane %s %d: keeps to %s %.0f (%.0f tiles into its zones)" % ["west to east, row" if l.across else "north to south, column", l.index, "row" if l.across else "column", l.base, l.base - l.index * def.zone_tiles()])


func _picture(planet: PlanetDef, world_seed: int) -> void:
	var def := planet.space
	var field := SpaceField.for_world(planet, world_seed)
	var side := def.zone_tiles()
	var img := Image.create_empty(field.size.x + MARGIN * 2, field.size.y + TOP + FOOT, false, Image.FORMAT_RGB8)
	img.fill(BG)
	var o := Vector2i(MARGIN, TOP)                    # the field's north-west corner in the picture
	# the planets, under everything: the air, the disc, and (dotted) how far is kept clear
	for d in field.discs:
		_disc(img, o + Vector2i(d.mid), d.radius + d.air, PLANET.lerp(BG, 0.5))
		_disc(img, o + Vector2i(d.mid), d.radius, PLANET)
		_ring(img, o + Vector2i(d.mid), d.radius, WHITE, 1.0)
		_ring(img, o + Vector2i(d.mid), d.radius + d.air, TEXT, 1.0)
		_ring(img, o + Vector2i(d.mid), d.keep, LINE, 0.25)
		var name := String(d.planet).to_upper()
		_text(img, o + Vector2i(d.mid) - Vector2i(name.length() * 12, 15), name, WHITE, 6)
	# the lanes: both edges, dashed
	for l in field.lanes:
		for along in (field.size.x if l.across else field.size.y):
			if (along / 6) % 3 == 2:
				continue
			for edge: float in [-def.lane_tiles * 0.5, def.lane_tiles * 0.5]:
				var at := floori(l.at(along + 0.5) + edge)
				img.set_pixelv(o + (Vector2i(along, at) if l.across else Vector2i(at, along)), LANE)
	# the tiles: every chunk the game would make, from the generator
	var made := 0
	var worst := 0
	var t0 := Time.get_ticks_usec()
	var solid := 0
	for cy in ceili(field.size.y / float(WorldCoords.CHUNK_TILES)):
		for cx in ceili(field.size.x / float(WorldCoords.CHUNK_TILES)):
			var chunk := Vector2i(cx, cy)
			if WorldGen.is_empty_space(planet, world_seed, chunk):
				continue
			var t1 := Time.get_ticks_usec()
			var data := WorldGen.gen_chunk(planet, world_seed, chunk)
			worst = maxi(worst, Time.get_ticks_usec() - t1)
			made += 1
			for ly in WorldCoords.CHUNK_TILES:
				for lx in WorldCoords.CHUNK_TILES:
					var id := data[WorldGen.apron_index(Vector2i(lx, ly))]
					if id != WorldGen.Tile.AIR:
						solid += 1
						img.set_pixelv(o + WorldCoords.chunk_local_to_cell(chunk, Vector2i(lx, ly)), TILES[id])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var all := ceili(field.size.y / float(WorldCoords.CHUNK_TILES)) * ceili(field.size.x / float(WorldCoords.CHUNK_TILES))
	print("  chunks: %d of the field's %d have a body in them and were made, in %.0f ms (%.2f ms a chunk, the worst %.2f ms); %d tiles are solid, %.1f%% of the field" % [made, all, ms, ms / maxi(made, 1),
		worst / 1000.0, solid, 100.0 * solid / (field.size.x * field.size.y)])
	# what is not tiles
	for d in field.loose:
		var at := o + Vector2i((d.pos / WorldCoords.TILE_PX).floor())
		var r := maxi(roundi(d.radius / WorldCoords.TILE_PX), 1)
		img.fill_rect(Rect2i(at - Vector2i(r / 2, r / 2), Vector2i(r, r)), LOOSE)
	for at in field.canisters:
		var c := o + Vector2i(at.floor())
		img.fill_rect(Rect2i(c - Vector2i(4, 0), Vector2i(9, 1)), WHITE)
		img.fill_rect(Rect2i(c - Vector2i(0, 4), Vector2i(1, 9)), WHITE)
	for b in field.bodies:
		if b.kind == SpaceField.Kind.DERELICT:
			_box(img, Rect2i(o + b.cell, b.size), DERELICT)
			_box(img, Rect2i(o + b.cell, b.size).grow(4), DERELICT)
		elif b.kind == SpaceField.Kind.PIECE:
			_diamond(img, o + Vector2i(b.mid), int(b.reach) + 6, PIECE)
	# the zones, their names and counts
	var grid := def.grid()
	for z in def.cells.size():
		var r := SpaceZones.rect(def, z)
		for i in side:
			if i % 4 < 2:
				if not SpaceZones.barred(def, z, SpaceZones.Side.EAST):
					img.set_pixelv(o + Vector2i(r.end.x, r.position.y + i), LINE)
				if not SpaceZones.barred(def, z, SpaceZones.Side.SOUTH):
					img.set_pixelv(o + Vector2i(r.position.x + i, r.end.y), LINE)
		_text(img, o + r.position + Vector2i(14, 14), SpaceZones.title(def, z), WHITE, 6)
		var p := field.placed[z]
		_text(img, o + r.position + Vector2i(14, 52), "%d SMALL ROCKS  %d ROCKS  %d GIANTS  %d JUNK  %d DERELICTS  %d SHIP PIECES  %d CANISTERS  %d LOOSE" % [p[SpaceField.Kind.SMALL],
			p[SpaceField.Kind.ROCK], p[SpaceField.Kind.GIANT], p[SpaceField.Kind.JUNK], p[SpaceField.Kind.DERELICT], p[SpaceField.Kind.PIECE], p[SpaceField.CANISTERS], p[SpaceField.LOOSE]], TEXT, 2)
	# the barrier
	var whole := Rect2i(o, field.size)
	for k in def.barrier_tiles:
		_box(img, whole.grow(-k), BARRIER)
	_box(img, whole.grow(10), BARRIER)
	for i in range(0, field.size.x + 20, 12):
		for k in 10:
			for edge: int in [whole.position.y - 10, whole.end.y]:
				img.set_pixel(clampi(whole.position.x - 10 + i + k, 0, img.get_width() - 1), edge + k, BARRIER)
			for edge: int in [whole.position.x - 10, whole.end.x]:
				img.set_pixel(edge + k, clampi(whole.position.y - 10 + i + k, 0, img.get_height() - 1), BARRIER)
	# the words
	_text(img, Vector2i(MARGIN, 18), "SPACE AS THE GAME MAKES IT   SEED %d   ONE PIXEL IS ONE TILE   A ZONE IS %d TILES A SIDE" % [world_seed, side], WHITE, 6)
	_text(img, Vector2i(MARGIN, 60), "%d BODIES OF TILES IN %d CHUNKS OF %d   THE FIELD MADE IN %d MS   NORTH IS UP" % [field.bodies.size(), made, all, field.made_ms], TEXT, 4)
	var y := TOP + field.size.y + 26
	_text(img, Vector2i(MARGIN, y), "TILES: " + TILE_WORDS, TEXT, 4)
	_text(img, Vector2i(MARGIN, y + 30), "ORANGE BOX: THE ROOM KEPT FOR A DERELICT, NO HULL YET   YELLOW DIAMOND: A SHIP PIECE LIES IN THIS ROCK   WHITE +: A FUEL CANISTER   GREY DOT: A LOOSE THING, WHERE IT BEGINS", TEXT, 4)
	_text(img, Vector2i(MARGIN, y + 60), "DASHED PAIR: A CLEAR LANE, %d TILES WIDE   DOTTED CIRCLE: NOTHING FIXED INSIDE IT   VIOLET: THE BARRIER   YELLOW BOXES: ONE SCREEN, AT WIDE 300 BY 169 TILES, AT FAR 150 BY 84" % def.lane_tiles, TEXT, 4)
	# what one screen shows, in the south-west of the zone that holds home
	var corner := o + SpaceZones.rect(def, maxi(def.zone_of_planet(&"home"), 0)).position + Vector2i(40, side - 230)
	_box(img, Rect2i(corner, Vector2i(300, 169)), PIECE)
	_box(img, Rect2i(corner + Vector2i(75, 42), Vector2i(150, 84)), PIECE)
	_text(img, corner + Vector2i(0, 175), "ONE SCREEN AT WIDE, AND IN IT ONE AT FAR", PIECE, 2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	var path := "res://debug_out/space_map_%d.png" % world_seed
	img.save_png(path)
	print("  ", path, "  ", img.get_size())
	for z in def.cells.size():
		var cut := img.get_region(Rect2i(o + SpaceZones.rect(def, z).position - Vector2i(8, 8), Vector2i(side + 16, side + 16)))
		cut.save_png("res://debug_out/space_zone_%d_%d_%d.png" % [def.cells[z].at.x, def.cells[z].at.y, world_seed])
	var half := img.duplicate() as Image
	half.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	half.save_png("res://debug_out/space_map_%d_half.png" % world_seed)
	# the first giant, close
	for b in field.bodies:
		if b.kind == SpaceField.Kind.GIANT:
			var s := WorldGen.Sampler.new(planet, world_seed)
			var close := Image.create_empty((b.size.x + 8) * 4, (b.size.y + 8) * 4 + 20, false, Image.FORMAT_RGB8)
			close.fill(BG)
			for cy in b.size.y + 8:
				for cx in b.size.x + 8:
					var id := s.tile(b.cell + Vector2i(cx - 4, cy - 4))
					if id != WorldGen.Tile.AIR:
						close.fill_rect(Rect2i(cx * 4, cy * 4, 4, 4), TILES[id])
			_text(close, Vector2i(6, close.get_height() - 14), "A GIANT IN %s  %d BY %d TILES  4 PX A TILE" % [SpaceZones.title(def, b.zone), b.size.x, b.size.y], TEXT, 2)
			close.save_png("res://debug_out/space_giant_%d.png" % world_seed)
			break


func _box(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(Rect2i(r.position, Vector2i(r.size.x, 1)), c)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), c)
	img.fill_rect(Rect2i(r.position, Vector2i(1, r.size.y)), c)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), c)


func _disc(img: Image, mid: Vector2i, radius: float, c: Color) -> void:
	var r := ceili(radius)
	for y in range(-r, r + 1):
		var half := int(sqrt(maxf(radius * radius - y * y, 0.0)))
		img.fill_rect(Rect2i(mid.x - half, mid.y + y, half * 2 + 1, 1), c)


## A circle's line; `share` of it drawn (under 1: dotted).
func _ring(img: Image, mid: Vector2i, radius: float, c: Color, share: float) -> void:
	var steps := ceili(radius * TAU)
	for k in steps:
		if share < 1.0 and fmod(k, 8.0) >= 8.0 * share:
			continue
		img.set_pixelv(mid + Vector2i((Vector2.from_angle(TAU * k / steps) * radius).round()), c)


func _diamond(img: Image, mid: Vector2i, r: int, c: Color) -> void:
	for k in r + 1:
		for sx: int in [-1, 1]:
			for sy: int in [-1, 1]:
				img.set_pixelv(mid + Vector2i(sx * k, sy * (r - k)), c)


func _text(img: Image, at: Vector2i, text: String, c: Color, scale: int = 1) -> void:
	var x := at.x
	for ch in text:
		if LETTERS.has(ch) or MARKS.has(ch):
			var rows: Array = LETTERS[ch] if LETTERS.has(ch) else MARKS[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx):
						img.fill_rect(Rect2i(x + rx * scale, at.y + ry * scale, scale, scale), c)
		x += 4 * scale
