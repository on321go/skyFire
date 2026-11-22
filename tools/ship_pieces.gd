extends SceneTree
## One of Joey's ships cut into pieces along cell rows (art/ship_pieces.gd; tech spec M5,
## step 2), as a still for his verdict before any piece goes into the game.
##   godot --headless --path . -s res://tools/ship_pieces.gd [-- --ship=rocket]
## Writes debug_out/ship_pieces_<id>.png, at twice the game's size: the whole ship with the
## astronaut; its pieces apart, each in its own box of cells; the pieces put together.

const FONT: Dictionary = preload("res://tools/ship_concepts.gd").FONT
const BIG := 2
const APART := 22          # px between two pieces drawn apart
const GAP := 40
const LABEL := 20
const NAMES_W := 150       # room for the pieces' names, right of them


func _init() -> void:
	var id := &"rocket"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ship="):
			id = StringName(arg.trim_prefix("--ship="))
	var t := load("res://data/tunables.tres") as Tunables
	var seed_n := int(ShipTraces.TRACES[id]["seed"])
	var whole_spec := ShipTraces.spec(id)
	var whole := HullBuilder.build(whole_spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, seed_n)
	var whole_at := HullBuilder.origin_px(whole_spec)
	var pieces := ShipPieces.pieces(id)
	var cols := String(whole_spec["rows"][0]).length()
	var foot := whole.get_height() - whole_at.y              # the whole ship below its top row of cells, px
	var side := HullBuilder.PAD + 24                         # room either side of the cells for what sticks out (guns)
	var col_w := cols * HullBuilder.CELL + side * 2
	var apart_h := foot + APART * (pieces.size() - 1)
	var w := GAP + 40 + col_w + GAP + col_w + NAMES_W + GAP + col_w + GAP
	var h := LABEL + side + apart_h + GAP
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	out.fill(t.color_bg)
	var top := LABEL + side
	# 1. the whole ship, the astronaut beside it
	var x1 := GAP + 40 + side
	out.blend_rect(whole, Rect2i(Vector2i.ZERO, whole.get_size()), Vector2i(x1, top) - whole_at)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	out.blend_rect(man, Rect2i(Vector2i.ZERO, man.get_size()), Vector2i(GAP, top + foot - man.get_height()))
	# 2. apart, each in its box of cells; 3. together
	var x2 := x1 + col_w + GAP
	var x3 := x2 + col_w + NAMES_W + GAP
	var names: Array = []
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var img := HullBuilder.build(p["spec"], t.color_line, t.color_dim, t.color_bg, t.color_astronaut, seed_n + 1 + i)
		var at := HullBuilder.origin_px(p["spec"])
		var cell := Vector2i(p["cell"]) * HullBuilder.CELL
		var box := Rect2i(Vector2i(x2, top + APART * i) + cell, Vector2i(p["size"]) * HullBuilder.CELL)
		for c in range(0, int(p["size"].x) + 1):
			for y in range(box.position.y, box.end.y + 1, 3):
				out.set_pixel(box.position.x + c * HullBuilder.CELL, y, t.color_dim)
		for r in range(0, int(p["size"].y) + 1):
			for x in range(box.position.x, box.end.x + 1, 3):
				out.set_pixel(x, box.position.y + r * HullBuilder.CELL, t.color_dim)
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), box.position - at)
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x3, top) + cell - at)
		names.append([Vector2i(x2 + cols * HullBuilder.CELL + side, box.get_center().y - 8), String(p["name"]), "%s BY %s CELLS" % [_word(p["size"].x), _word(p["size"].y)]])
		print("%s  %s at %s  picture %s" % [p["id"], p["size"], p["cell"], img.get_size()])
	out.resize(w * BIG, h * BIG, Image.INTERPOLATE_NEAREST)
	_text(out, Vector2i((x1 - side) * BIG, 8), "THE %s WHOLE" % String(id).to_upper(), t.color_line)
	_text(out, Vector2i((x2 - side) * BIG, 8), "CUT INTO %s PIECES" % _word(pieces.size()), t.color_line)
	_text(out, Vector2i((x3 - side) * BIG, 8), "THE PIECES PUT TOGETHER", t.color_line)
	for n: Array in names:
		_text(out, Vector2i(n[0]) * BIG, n[1], t.color_line)
		_text(out, Vector2i(n[0]) * BIG + Vector2i(0, 16), n[2], t.color_dim.lightened(0.3))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	out.save_png("res://debug_out/ship_pieces_%s.png" % id)
	print("debug_out/ship_pieces_%s.png  %s" % [id, out.get_size()])
	quit()


func _word(n: int) -> String:
	const WORDS: Array[String] = ["NO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN"]
	return WORDS[n] if n < WORDS.size() else str(n)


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
