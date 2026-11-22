extends SceneTree
## A trial (Joey, 2026-11-22: "I think this is a good place to try option 1 Finer
## HullBuilder, traced by hand. TO see if it will work and look more like the other ships
## and modules"): one of his ships drawn by HullBuilder, as the Anvil and the kit are, from
## an outline traced off his drawing, in place of his picture brought in as it is
## (tools/import_ship.gd, which is what the game uses). A still only: nothing here is in
## the game.
##   godot --headless --path . -s res://tools/ship_traced.gd
## Writes debug_out/ship_traced_delta.png: his drawing, the game's imported picture and the
## traced hull side by side at four times the game's size; then the two at the game's size
## with the astronaut and the Anvil.
##
## The tracing: the outline of his hull with his guns taken off (import_ship.gd --bare
## writes it: debug_out/ship_bare_delta_interceptor.png), followed point by point, in the
## picture's own pixels, and made the same on both sides about its middle (his drawing
## leans a pixel or two). The fuselage and each wing are hull sections of their own, so
## HullBuilder draws a seam where they join. His canopy is a window; his guns are the
## game's cannons where he put them; his two nozzles are two of the game's bells, small.
## Two things HullBuilder could not do before are added to it for this, both only where a
## spec asks ("seams", a bell's "s"): every hull there was is drawn exactly as it was.

const Import := preload("res://tools/import_ship.gd")
const FONT: Dictionary = preload("res://tools/ship_concepts.gd").FONT
const MID := 91.5                 # the picture's middle, px
const AT := Vector2(4.5, 0.0)     # where the picture's corner is on a canvas of whole cells, px (6 x 3 cells: the middle on a cell line)

## Left-hand outlines, px of the picture; the right-hand ones are these mirrored about MID.
const FUSELAGE_LEFT: Array[Vector2] = [Vector2(91.5, 0), Vector2(86.5, 3), Vector2(79, 17), Vector2(77, 40), Vector2(78, 66), Vector2(79, 76)]
const WING_LEFT: Array[Vector2] = [Vector2(80, 16), Vector2(64, 27), Vector2(52, 43), Vector2(0, 82), Vector2(3, 85), Vector2(43, 78), Vector2(46, 86),
	Vector2(49, 87), Vector2(61, 70), Vector2(80, 66)]
const CANOPY_LEFT: Array[Vector2] = [Vector2(91.5, 7), Vector2(87, 12), Vector2(84, 24), Vector2(84, 40), Vector2(87, 45)]
const GUN_LEFT := Vector2(43.5, 48.5)
const BELL_LEFT := Vector2(83.5, 76.0)
const BELL_SIZE := 0.6            # two of the game's bells at full size are wider than his fuselage
const PANEL_LEFT := Vector2(56.0, 60.0)       # the small square hatch he drew on each wing


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var traced := HullBuilder.build(spec(), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 7)
	traced = traced.get_region(traced.get_used_rect())
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(Import.SHEET))
	sheet.convert(Image.FORMAT_RGBA8)
	var his := sheet.get_region(Import.SHIPS["interceptor"]["box"])
	var whole: Dictionary = ShipSpecs.library()[&"interceptor"]
	var imported := ShipSpecs.picture(whole, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 1)
	imported = imported.get_region(imported.get_used_rect())
	var big := 4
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
	var row_h := anvil.get_height() + 8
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
	_text(out, Vector2i(gap * 2 + his.get_width(), 6), "IN THE GAME NOW   HIS PICTURE BROUGHT IN", t.color_line)
	out.blend_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i(gap * 2 + his.get_width(), label))
	_text(out, Vector2i(gap * 3 + his.get_width() + a.get_width(), 6), "THE TRIAL   TRACED AND DRAWN BY HULLBUILDER", t.color_line)
	out.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(gap * 3 + his.get_width() + a.get_width(), label))
	var y2 := label + top_h + gap
	_text(out, Vector2i(gap, y2 + 6), "AT THE GAMES SIZE", t.color_line)
	out.blend_rect(scene, Rect2i(Vector2i.ZERO, scene.get_size()), Vector2i(gap, y2 + label))
	for i in 3:
		_text(out, Vector2i(gap + starts[i + 1] * 2, y2 + label + scene.get_height() + 4), ["BROUGHT IN", "TRACED", "THE ANVIL"][i], t.color_dim.lightened(0.3))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	out.save_png("res://debug_out/ship_traced_delta.png")
	print("debug_out/ship_traced_delta.png  %s  (traced hull %s, imported %s)" % [out.get_size(), traced.get_size(), imported.get_size()])
	quit()


## The traced Interceptor as a HullBuilder spec: no core cells, three hull sections, and
## the game's own fittings.
static func spec() -> Dictionary:
	var fuselage: Array[Vector2] = FUSELAGE_LEFT.duplicate()
	for i in range(FUSELAGE_LEFT.size() - 1, 0, -1):         # down the left, back up the right (the nose is on the middle)
		fuselage.append(_mirror(FUSELAGE_LEFT[i]))
	var wing_right: Array[Vector2] = []
	for i in range(WING_LEFT.size() - 1, -1, -1):
		wing_right.append(_mirror(WING_LEFT[i]))
	var canopy: Array[Vector2] = CANOPY_LEFT.duplicate()
	for i in range(CANOPY_LEFT.size() - 1, 0, -1):
		canopy.append(_mirror(CANOPY_LEFT[i]))
	return {"name": "DELTA INTERCEPTOR TRACED", "rows": ["......", "......", "......"], "seams": true,
		"shapes": [_flat(WING_LEFT), _flat(wing_right), _flat(fuselage)],
		"features": [
			{"type": "cannon", "x": _cell(GUN_LEFT).x, "y": _cell(GUN_LEFT).y, "r": 0.28, "deg": -120.0},
			{"type": "cannon", "x": _cell(_mirror(GUN_LEFT)).x, "y": _cell(GUN_LEFT).y, "r": 0.28, "deg": -60.0},
			{"type": "bell", "x": _cell(BELL_LEFT).x, "y": _cell(BELL_LEFT).y, "s": BELL_SIZE}, {"type": "bell", "x": _cell(_mirror(BELL_LEFT)).x, "y": _cell(BELL_LEFT).y, "s": BELL_SIZE},
			{"type": "window", "poly": _flat(canopy)},
			{"type": "port", "x": _cell(PANEL_LEFT).x, "y": _cell(PANEL_LEFT).y, "s": 10}, {"type": "port", "x": _cell(_mirror(PANEL_LEFT)).x, "y": _cell(PANEL_LEFT).y, "s": 10}]}


static func _mirror(p: Vector2) -> Vector2:
	return Vector2(2.0 * MID - p.x, p.y)


## A point of the picture, px, in HullBuilder's cell units.
static func _cell(p: Vector2) -> Vector2:
	return (p + AT) / float(HullBuilder.CELL)


static func _flat(points: Array[Vector2]) -> Array:
	var out: Array = []
	for p in points:
		out.append(_cell(p).x)
		out.append(_cell(p).y)
	return out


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
