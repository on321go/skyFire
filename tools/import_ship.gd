extends SceneTree
## Joey's own ship drawings brought into the game as they are (ship design conversation,
## 2026-11-21: option 2, whole hulls from his art; HullBuilder's cells made ships "not even
## kinda close" to his). Cuts one ship out of his sheet, brings it down to the game's pixel
## size and snaps it to the game's tones. Nothing in the game uses the result yet.
##   godot --headless --path . -s res://tools/import_ship.gd [-- --ship=delta] [--detail]
## Reads  docs/reference/joey-ships-2026-11-21.png (his sheet, a screenshot from his iPad's
##        drawing app, drawn over one of the game's 2x concept sheets).
## Writes art/ships/<id>.png: the ship at game size in three marker tones, coloured from the
##        palette when it is loaded (BG black: inside the hull; DIM grey: his fainter inner
##        lines; LINE white: his outlines; clear: outside the ship);
##        debug_out/ship_import_<id>.png: his drawing beside the game's version, the ship
##        with the astronaut and the Anvil for scale, and the cells and solid tiles it would take;
##        debug_out/ship_import_fleet.png: all of them on one ground line with the Anvil.

const SHEET := "res://docs/reference/joey-ships-2026-11-21.png"
## His sheet's pixels to one game pixel: the label under the Delta is 67 game px long in the
## 3 x 5 font and 114 px long in his screenshot.
const SRC_PER_PX := 114.0 / 67.0
const SHEET_BG := Color8(13, 17, 35)
const LINE_AT := 0.42             # of the brightest line: at or above, an outline
const DIM_AT := 0.2               # at or above, a fainter inner line
const MARGIN := 3                 # game px of clear border kept round the ship while it is worked on
const BG := Color(0, 0, 0, 1)
const DIM := Color(0.5, 0.5, 0.5, 1)
const LINE := Color(1, 1, 1, 1)
const FONT: Dictionary = preload("res://tools/ship_concepts.gd").FONT

## id -> [the box round the ship on his sheet, px (clear of his handwriting and the labels),
## plain]. Plain: only his outlines are kept, none of his fainter inner lines (the three big
## rockets: "we can simplify the interior markings as they are a little complicated").
## The ids are working names until Joey names them; only the Delta has a name on his sheet.
const SHIPS: Dictionary[String, Array] = {
	"delta": [Rect2i(56, 26, 324, 160), false],
	"hauler": [Rect2i(209, 462, 289, 391), false],
	"prong": [Rect2i(787, 420, 237, 432), false],
	"heavy": [Rect2i(115, 937, 350, 697), true],
	"rocket": [Rect2i(518, 1079, 278, 555), true],
	"needle": [Rect2i(869, 980, 313, 656), true],
}


func _init() -> void:
	var which := "all"
	var detail := false                              # --detail: the plain ships with their inner lines kept, to compare (files end _detail)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ship="):
			which = arg.trim_prefix("--ship=")
		if arg == "--detail":
			detail = true
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(SHEET))
	sheet.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/ships"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	var fleet: Array[Image] = []
	var names: Array[String] = []
	for id: String in SHIPS:
		if which != "all" and which != id:
			continue
		var crop := sheet.get_region(SHIPS[id][0])
		var marked := convert_ship(crop, SHIPS[id][1] and not detail)
		if not detail:
			marked.save_png("res://art/ships/%s.png" % id)
			print("art/ships/%s.png  %s" % [id, marked.get_size()])
			_still(id, crop, marked)
		fleet.append(marked)
		names.append(id)
	if fleet.size() > 1:
		_fleet(fleet, names, "ship_import_fleet_detail" if detail else "ship_import_fleet")
	quit()


## His drawing of one ship (a crop of the sheet) as the game's picture of it, in marker tones.
static func convert_ship(crop: Image, plain: bool = false) -> Image:
	# 1. how bright each pixel is over the sheet's background, 0 to 1
	var w := crop.get_width()
	var h := crop.get_height()
	var glow := Image.create_empty(w, h, false, Image.FORMAT_RF)
	var top := 0.001
	for y in h:
		for x in w:
			var c := crop.get_pixel(x, y)
			var v := maxf(maxf(c.r - SHEET_BG.r, c.g - SHEET_BG.g), maxf(c.b - SHEET_BG.b, 0.0))
			glow.set_pixel(x, y, Color(v, 0, 0))
			top = maxf(top, v)
	# 2. down to the game's pixels
	var gw := roundi(w / SRC_PER_PX)
	var gh := roundi(h / SRC_PER_PX)
	glow.resize(gw, gh, Image.INTERPOLATE_LANCZOS)
	# 3. tones, on a canvas with a clear border
	var size := Vector2i(gw, gh) + Vector2i(MARGIN, MARGIN) * 2
	var full := Rect2i(Vector2i.ZERO, size)
	var line := BitMap.new()
	line.create(size)
	var dim := BitMap.new()
	dim.create(size)
	for y in gh:
		for x in gw:
			var v := glow.get_pixel(x, y).r / top
			if v >= LINE_AT:
				line.set_bit(x + MARGIN, y + MARGIN, true)
			elif v >= DIM_AT and not plain:
				dim.set_bit(x + MARGIN, y + MARGIN, true)
	# 4. inside the hull: whatever cannot be reached from the border without crossing an
	#    outline (the outline closed by one pixel first, so a one-pixel gap does not leak)
	var wall := BitMap.new()
	wall.create(size)
	for y in size.y:
		for x in size.x:
			wall.set_bit(x, y, line.get_bit(x, y))
	wall.grow_mask(1, full)
	wall.grow_mask(-1, full)
	var outside := BitMap.new()
	outside.create(size)
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	outside.set_bit(0, 0, true)
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if full.has_point(q) and not outside.get_bit(q.x, q.y) and not wall.get_bit(q.x, q.y) and not line.get_bit(q.x, q.y):
				outside.set_bit(q.x, q.y, true)
				stack.append(q)
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			if line.get_bit(x, y):
				out.set_pixel(x, y, LINE)
			elif not outside.get_bit(x, y):
				out.set_pixel(x, y, DIM if dim.get_bit(x, y) else BG)
	return out.get_region(out.get_used_rect())


## The marker tones as the game's palette shows them.
static func coloured(marked: Image, line: Color, dim: Color, bg: Color) -> Image:
	var out := Image.create_empty(marked.get_width(), marked.get_height(), false, Image.FORMAT_RGBA8)
	for y in marked.get_height():
		for x in marked.get_width():
			var c := marked.get_pixel(x, y)
			if c.a < 0.5:
				continue
			out.set_pixel(x, y, line if c.r > 0.75 else (dim if c.r > 0.25 else bg))
	return out


## What the ship would be on the blueprint grid and in the ground: the box of 32 px hull
## cells round it (its foot on a cell edge, centred), and which 16 px tiles of that box are
## solid: a tile counts when the ship covers at least half of it, as ShipSpecs.footprint
## counts. [cells wide, cells tall, PackedByteArray of tiles (row-major), the picture's place in the box (px)].
static func tiles(marked: Image) -> Array:
	var cell := HullBuilder.CELL
	var tile := WorldCoords.TILE_PX
	var cw := ceili(marked.get_width() / float(cell))
	var ch := ceili(marked.get_height() / float(cell))
	var ox := (cw * cell - marked.get_width()) / 2
	var oy := ch * cell - marked.get_height()
	var tw := cw * cell / tile
	var th := ch * cell / tile
	var solid := PackedByteArray()
	solid.resize(tw * th)
	for r in th:
		for c in tw:
			var covered := 0
			for py in tile:
				for px in tile:
					var x := c * tile + px - ox
					var y := r * tile + py - oy
					if x >= 0 and y >= 0 and x < marked.get_width() and y < marked.get_height() and marked.get_pixel(x, y).a > 0.5:
						covered += 1
			solid[r * tw + c] = 1 if covered * 2 >= tile * tile else 0
	return [cw, ch, solid, Vector2i(ox, oy)]


func _still(id: String, crop: Image, marked: Image) -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var ship := coloured(marked, t.color_line, t.color_dim, t.color_bg)
	var big := 4 if marked.get_height() < 120 else 2
	var gap := 24
	var w := ship.get_width()
	var h := ship.get_height()
	# top row, 4x: his drawing (smoothed up to the same size) and the game's picture
	var his := crop.duplicate() as Image
	his.resize(roundi(crop.get_width() / SRC_PER_PX) * big, roundi(crop.get_height() / SRC_PER_PX) * big, Image.INTERPOLATE_CUBIC)
	var mine := ship.duplicate() as Image
	mine.resize(w * big, h * big, Image.INTERPOLATE_NEAREST)
	# bottom row, 2x: on the ground with the astronaut and the Anvil; and its hull cells
	var anvil := HullBuilder.build(ShipSpecs.anvil(), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	var row_h := maxi(h, anvil.get_height()) + 8
	var scene := Image.create_empty(man.get_width() + 8 + w + 16 + anvil.get_width() + 8, row_h, false, Image.FORMAT_RGBA8)
	var ground := row_h - 4
	for gx in range(0, scene.get_width(), 2):
		scene.set_pixel(gx, ground, t.color_dim)
	scene.blend_rect(man, Rect2i(Vector2i.ZERO, man.get_size()), Vector2i(0, ground - man.get_height()))
	scene.blend_rect(ship, Rect2i(Vector2i.ZERO, ship.get_size()), Vector2i(man.get_width() + 8, ground - h))
	scene.blend_rect(anvil, Rect2i(Vector2i.ZERO, anvil.get_size()), Vector2i(man.get_width() + 8 + w + 16, ground - anvil.get_height() + HullBuilder.PAD))
	scene.resize(scene.get_width() * 2, scene.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var grid: Array = tiles(marked)
	var cell := HullBuilder.CELL
	var tile := WorldCoords.TILE_PX
	var cw: int = grid[0]
	var ch: int = grid[1]
	var solid: PackedByteArray = grid[2]
	var tw := cw * cell / tile
	var boxes := Image.create_empty(cw * cell + 1, ch * cell + 1, false, Image.FORMAT_RGBA8)
	var count := 0
	for i in solid.size():
		if solid[i] != 0:
			count += 1
			boxes.fill_rect(Rect2i((i % tw) * tile + 1, (i / tw) * tile + 1, tile - 1, tile - 1), t.color_dim.darkened(0.3))
	boxes.blend_rect(ship, Rect2i(Vector2i.ZERO, ship.get_size()), grid[3])
	for r in ch + 1:
		for x in range(0, cw * cell + 1, 2):
			boxes.set_pixel(x, r * cell, t.color_dim)
	for c in cw + 1:
		for y in range(0, ch * cell + 1, 2):
			boxes.set_pixel(c * cell, y, t.color_dim)
	boxes.resize(boxes.get_width() * 2, boxes.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var label := 20
	var sheet_w := maxi(his.get_width() + mine.get_width() + gap * 3, scene.get_width() + boxes.get_width() + gap * 3)
	var sheet := Image.create_empty(sheet_w, label + maxi(his.get_height(), mine.get_height()) + gap + label + maxi(scene.get_height(), boxes.get_height()) + gap, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	_text(sheet, Vector2i(gap, 6), "JOEYS DRAWING", t.color_line)
	sheet.blit_rect(his, Rect2i(Vector2i.ZERO, his.get_size()), Vector2i(gap, label))
	var x2 := gap * 2 + his.get_width()
	_text(sheet, Vector2i(x2, 6), "IN THE GAME   EACH SQUARE IS ONE GAME PIXEL", t.color_line)
	sheet.blend_rect(mine, Rect2i(Vector2i.ZERO, mine.get_size()), Vector2i(x2, label))
	var y2 := label + maxi(his.get_height(), mine.get_height()) + gap
	_text(sheet, Vector2i(gap, y2 + 6), "AT THE GAMES SIZE   WITH THE ASTRONAUT AND THE ANVIL", t.color_line)
	sheet.blend_rect(scene, Rect2i(Vector2i.ZERO, scene.get_size()), Vector2i(gap, y2 + label))
	var x3 := gap * 2 + scene.get_width()
	_text(sheet, Vector2i(x3, y2 + 6), "ON THE GRID   %s CELLS BY %s   SOLID TILES SHADED" % [_word(cw), _word(ch)], t.color_line)
	sheet.blend_rect(boxes, Rect2i(Vector2i.ZERO, boxes.get_size()), Vector2i(x3, y2 + label))
	sheet.save_png("res://debug_out/ship_import_%s.png" % id)
	print("debug_out/ship_import_%s.png  %s  (%d by %d cells, %d of %d tiles solid)" % [id, sheet.get_size(), cw, ch, count, solid.size()])


## Every imported ship on one ground line at twice the game's size, with the astronaut and
## the Anvil, each over its working name and its size in cells.
func _fleet(ships: Array[Image], names: Array[String], file: String) -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var gap := 14
	var anvil := HullBuilder.build(ShipSpecs.anvil(), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	var w := gap + man.get_width() + gap + anvil.get_width() + gap
	var h := anvil.get_height()
	for img in ships:
		w += img.get_width() + gap
		h = maxi(h, img.get_height())
	var ground := gap + h
	var sheet := Image.create_empty(w, ground + 22, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	for gx in range(0, w, 2):
		sheet.set_pixel(gx, ground, t.color_dim)
	var x := gap
	sheet.blend_rect(man, Rect2i(Vector2i.ZERO, man.get_size()), Vector2i(x, ground - man.get_height()))
	x += man.get_width() + gap
	var labels: Array = []                           # [x, text]: drawn after the sheet is doubled
	for i in ships.size():
		var img := coloured(ships[i], t.color_line, t.color_dim, t.color_bg)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, ground - img.get_height()))
		var grid: Array = tiles(ships[i])
		labels.append([x, names[i].to_upper(), "%s BY %s" % [_word(grid[0]), _word(grid[1])]])
		x += img.get_width() + gap
	sheet.blend_rect(anvil, Rect2i(Vector2i.ZERO, anvil.get_size()), Vector2i(x, ground - anvil.get_height() + HullBuilder.PAD))
	labels.append([x, "THE ANVIL", "SIX BY FIVE"])
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	for l: Array in labels:
		_text(sheet, Vector2i(int(l[0]) * 2, ground * 2 + 8), l[1], t.color_line)
		_text(sheet, Vector2i(int(l[0]) * 2, ground * 2 + 24), l[2], t.color_dim.lightened(0.3))
	sheet.save_png("res://debug_out/%s.png" % file)
	print("debug_out/%s.png  %s" % [file, sheet.get_size()])


## A small number in words: the labels' font has no digits.
func _word(n: int) -> String:
	const WORDS: Array[String] = ["NONE", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN"]
	return WORDS[n] if n < WORDS.size() else "MANY"


## Labels in the concept sheets' 3 x 5 font, twice the size.
func _text(img: Image, at: Vector2i, text: String, c: Color) -> void:
	var x := at.x
	for ch in text:
		if FONT.has(ch):
			var rows: Array = FONT[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx):
						img.fill_rect(Rect2i(x + rx * 2, at.y + ry * 2, 2, 2), c)
		x += 8
