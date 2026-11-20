extends SceneTree
## Concept sheet: the little levitating robot drones that carry big ship parts (Joey,
## 2026-11-19; tech spec M4 section 4 and step 7). Four looks, each beside the astronaut at
## the game's scale, enlarged three times to read, and at work: two of them holding the
## crashed ship's cargo section in their levitation beams under ground that is in the way,
## one flashing its lamp on the tile to dig. Drawings only: none of this is built.
##   godot --headless --path . -s res://tools/drone_concepts.gd
## Writes debug_out/drone_concepts.png.

const Concepts := preload("res://tools/ship_concepts.gd")       # for its 3 x 5 label font

const SCALE := 4
const COL := 124
const TOP_GROUND := 62          # the ground line of the top scene
const WORK_TOP := 84            # the roof of the bottom scene
const LOAD_TOP := 150

# '#' line colour, 'o' bright, ' ' body fill, '.' clear. The emitter is the bright pixel
# at the bottom middle; the eye-light is the bright cluster in the body.
const DRONES: Array = [
	["A POD", "ROUND, ONE BIG EYE", [
		"...###...",
		"..#   #..",
		".# ooo #.",
		"## ooo ##",
		".#     #.",
		"..#####..",
		"...#o#...",
		"....o....",
	]],
	["A POD, BIGGER", "THE ONE JOEY PICKED", [      # 2026-11-19: "A is my fav. I would say make them bigger"
		"....#####....",
		"..##     ##..",
		".#         #.",
		".#  ooooo  #.",
		"##  ooooo  ##",
		"##  ooooo  ##",
		".#         #.",
		".#         #.",
		"..##     ##..",
		"....#####....",
		".....#o#.....",
		"......o......",
	]],
	["B SAUCER", "FLAT, A DOME ON TOP", [
		"....###....",
		"...# o #...",
		".#########.",
		"#  o   o  #",
		".#########.",
		"....#o#....",
		".....o.....",
	]],
	["C LANTERN", "TALL, A LAMP WITH A HOOK", [
		"..##...",
		"...#...",
		"..###..",
		".#   #.",
		"#  o  #",
		"# ooo #",
		"#  o  #",
		".#   #.",
		"..###..",
		"..#o#..",
		"...o...",
	]],
	["D TWIN", "TWO HOVER RINGS", [
		"###.......###",
		".#.........#.",
		".#..#####..#.",
		".###  o  ###.",
		"....# o #....",
		".....###.....",
		"......o......",
	]],
]


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var cargo: Dictionary = ShipSpecs.anvil_sections()[2]
	var load_img := HullBuilder.build(cargo, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 7)
	var sheet := Image.create_empty(COL * DRONES.size() + 8, LOAD_TOP + load_img.get_height() + 6, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg)
	var label := t.color_dim.lightened(0.3)
	var beam := t.color_dim.lightened(0.15)
	for i in DRONES.size():
		var entry: Array = DRONES[i]
		var rows: Array = entry[2]
		var w: int = (rows[0] as String).length()
		var h := rows.size()
		var x0 := 6 + i * COL
		_text(sheet, Vector2i(x0, 4), entry[0], t.color_line)
		_text(sheet, Vector2i(x0, 11), entry[1], label)
		# 1. beside the astronaut, at the game's scale, hovering; and three times the size
		for gx in range(x0, x0 + COL - 10, 2):
			sheet.set_pixel(gx, TOP_GROUND, t.color_dim)
		sheet.blend_rect(man, Rect2i(0, 0, 16, 22), Vector2i(x0 + 2, TOP_GROUND - 22))
		_drone(sheet, rows, Vector2i(x0 + 24, TOP_GROUND - 20 - h), 1, t)
		_drone(sheet, rows, Vector2i(x0 + 46 + (40 - w * 3) / 2, 22 + (36 - h * 3) / 2), 3, t)
		# 2. at work. The roof: one row of rock tiles, with the tile to dig lit by the lamp.
		_text(sheet, Vector2i(x0, WORK_TOP - 8), "AT WORK", label)
		for gy in 16:
			for gx in COL - 10:
				if (gx + gy) % 2 == 0:
					sheet.set_pixel(x0 + gx, WORK_TOP + gy, t.color_dim)
		for gx in COL - 10:
			sheet.set_pixel(x0 + gx, WORK_TOP + 16, t.color_line)
		var lit := Vector2i(x0 + 48, WORK_TOP)
		for gy in 16:
			for gx in 16:
				var edge := gx == 0 or gy == 0 or gx == 15 or gy == 15
				sheet.set_pixel(lit.x + gx, lit.y + gy, t.color_astronaut if edge or (gx + gy) % 2 == 0 else t.color_bg)
		# the load, and a drone over each end of it holding it in a beam
		var load_at := Vector2i(x0 + (COL - 10 - load_img.get_width()) / 2, LOAD_TOP)
		sheet.blend_rect(load_img, Rect2i(Vector2i.ZERO, load_img.get_size()), load_at)
		var mid := load_at.x + load_img.get_width() / 2
		var hold_y := LOAD_TOP + 6
		for side: int in [-1, 1]:
			var at := Vector2i(mid + side * 30 - w / 2, 118 - h)
			var emitter := Vector2i(at.x + w / 2, at.y + h)
			for y in range(emitter.y, hold_y):                 # the levitation beam: a cone with a dotted heart
				var spread := (y - emitter.y) * 9 / maxi(hold_y - emitter.y, 1)
				sheet.set_pixel(emitter.x - spread, y, beam)
				sheet.set_pixel(emitter.x + spread, y, beam)
				if (y - emitter.y) % 3 == 0:
					sheet.set_pixel(emitter.x, y, t.color_astronaut)
			_drone(sheet, rows, at, 1, t)
			if side == -1:                                     # this one's lamp is on the tile to dig
				var eye := Vector2i(at.x + w / 2, at.y)
				var target := lit + Vector2i(8, 17)
				for s in 40:
					if s % 3 != 2:
						var p := Vector2(eye).lerp(Vector2(target), s / 39.0)
						sheet.set_pixel(roundi(p.x), roundi(p.y), t.color_astronaut)
	sheet.resize(sheet.get_width() * SCALE, sheet.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/drone_concepts.png")
	print("debug_out/drone_concepts.png  ", sheet.get_size())
	quit()


func _drone(img: Image, rows: Array, at: Vector2i, k: int, t: Tunables) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := Color(0, 0, 0, 0)
			match row[x]:
				"#":
					c = t.color_line
				"o":
					c = t.color_astronaut
				" ":
					c = t.color_bg
			if c.a > 0.0:
				img.fill_rect(Rect2i(at.x + x * k, at.y + y * k, k, k), c)


func _text(img: Image, at: Vector2i, text: String, c: Color) -> void:
	var x := at.x
	for ch in text:
		if Concepts.FONT.has(ch):
			var rows: Array = Concepts.FONT[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx) and x + rx < img.get_width():
						img.set_pixel(x + rx, at.y + ry, c)
		x += 4
