extends SceneTree
## One of Joey's ships as HullBuilder draws it from its traced outline (art/ship_traces.gd),
## beside his drawing and his picture brought in as it is (tools/import_ship.gd). Each is
## shown to him as a still before it goes into the game: one at a time, on his word.
##   godot --headless --path . -s res://tools/ship_traced.gd [-- --ship=hauler]
## Writes debug_out/ship_traced_<id>.png: the three side by side, then the two at the
## game's size with the astronaut and the Anvil.

const Import := preload("res://tools/import_ship.gd")
const FONT: Dictionary = preload("res://tools/ship_concepts.gd").FONT
func _init() -> void:
	var id := &"interceptor"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ship="):
			id = StringName(arg.trim_prefix("--ship="))
	var t := load("res://data/tunables.tres") as Tunables
	var traced := HullBuilder.build(ShipTraces.spec(id), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, int(ShipTraces.TRACES[id]["seed"]))
	traced = traced.get_region(traced.get_used_rect())
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(Import.SHEET))
	sheet.convert(Image.FORMAT_RGBA8)
	var job: Dictionary = Import.SHIPS[String(id)]
	var his := sheet.get_region(job["box"])
	# his picture brought in as it is, whatever the game has for this ship now
	var imported := ShipSpecs.coloured(Import.fitted(Import.convert_ship(his, job.get("plain", false)), job), t.color_line, t.color_dim, t.color_bg, t.color_astronaut)
	var big := 4 if imported.get_height() < 120 else 2
	var gap := 24
	var label := 20
	his.resize(roundi(his.get_width() / Import.SRC_PER_PX) * big, roundi(his.get_height() / Import.SRC_PER_PX) * big, Image.INTERPOLATE_CUBIC)
	var a := imported.duplicate() as Image
	a.resize(a.get_width() * big, a.get_height() * big, Image.INTERPOLATE_NEAREST)
	var b := traced.duplicate() as Image
	b.resize(b.get_width() * big, b.get_height() * big, Image.INTERPOLATE_NEAREST)
	# the lower row, twice the game's size: both on the ground with the astronaut and the Anvil
	var anvil := HullBuilder.build(ShipSpecs.anvil(), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	var row_h := maxi(anvil.get_height(), maxi(imported.get_height(), traced.get_height())) + 8
	var scene := Image.create_empty(man.get_width() + imported.get_width() + traced.get_width() + anvil.get_width() + 16 * 4, row_h, false, Image.FORMAT_RGBA8)
	var ground := row_h - 4
	for gx in range(0, scene.get_width(), 2):
		scene.set_pixel(gx, ground, t.color_dim)
	var x := 0
	var starts: Array[int] = []
	for img: Image in [man, imported, traced, anvil]:
		starts.append(x)
		scene.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, ground - img.get_height() + (HullBuilder.PAD if img == anvil else 0)))
		x += img.get_width() + 16
	scene.resize(scene.get_width() * 2, scene.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var top_h := maxi(his.get_height(), maxi(a.get_height(), b.get_height()))
	var out := Image.create_empty(maxi(his.get_width() + a.get_width() + b.get_width() + gap * 4, scene.get_width() + gap * 2), label + top_h + gap + label + scene.get_height() + gap + label, false, Image.FORMAT_RGBA8)
	out.fill(t.color_bg)
	_text(out, Vector2i(gap, 6), "JOEYS DRAWING", t.color_line)
	out.blit_rect(his, Rect2i(Vector2i.ZERO, his.get_size()), Vector2i(gap, label))
	_text(out, Vector2i(gap * 2 + his.get_width(), 6), "HIS PICTURE BROUGHT IN", t.color_line)
	out.blend_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i(gap * 2 + his.get_width(), label))
	_text(out, Vector2i(gap * 3 + his.get_width() + a.get_width(), 6), "TRACED AND DRAWN BY HULLBUILDER", t.color_line)
	out.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(gap * 3 + his.get_width() + a.get_width(), label))
	var y2 := label + top_h + gap
	_text(out, Vector2i(gap, y2 + 6), "AT THE GAMES SIZE", t.color_line)
	out.blend_rect(scene, Rect2i(Vector2i.ZERO, scene.get_size()), Vector2i(gap, y2 + label))
	for i in 3:
		_text(out, Vector2i(gap + starts[i + 1] * 2, y2 + label + scene.get_height() + 4), ["BROUGHT IN", "TRACED", "THE ANVIL"][i], t.color_dim.lightened(0.3))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	out.save_png("res://debug_out/ship_traced_%s.png" % id)
	print("debug_out/ship_traced_%s.png  %s  (traced hull %s, imported %s)" % [id, out.get_size(), traced.get_size(), imported.get_size()])
	quit()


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
