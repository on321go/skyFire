extends SceneTree
## Concept sheet for art pass 3: the astronaut side-on, with a backpack, an arm that points
## along the aim, and a jetpack flame with smoke. Three colour treatments to choose from.
## The figure is in the game (B is the default look); the flame and smoke here are a still drawing.
##   godot --headless --path . -s res://tools/astronaut_concepts.gd
## Writes debug_out/astronaut_concepts.png.
##
## The shapes and colours come from art/astronaut_sprite_builder.gd, which the game uses.

const Concepts := preload("res://tools/ship_concepts.gd")       # for its 3 x 5 label font

const W := 16
const H := 22
const SHOULDER := AstronautSpriteBuilder.SHOULDER
const NOZZLE := AstronautSpriteBuilder.NOZZLE


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var white := t.color_astronaut
	var line := t.color_line
	var bg := t.color_bg
	var scale := 6
	var gap := 10
	var names: Array[String] = ["IDLE", "RUN A", "RUN B", "RUN C", "JUMP", "JET", "AIM UP", "AIM DOWN"]
	var frames: PackedInt32Array = [AstronautSpriteBuilder.Frame.IDLE, AstronautSpriteBuilder.Frame.RUN_A, AstronautSpriteBuilder.Frame.RUN_B, AstronautSpriteBuilder.Frame.RUN_C, AstronautSpriteBuilder.Frame.JUMP, AstronautSpriteBuilder.Frame.FALL, AstronautSpriteBuilder.Frame.IDLE, AstronautSpriteBuilder.Frame.IDLE]
	var cell := Vector2i(W + gap + 6, H + 46)
	var sheet := Image.create_empty(gap * 2 + cell.x * names.size(), 14 + cell.y * AstronautSpriteBuilder.LOOK_COUNT, false, Image.FORMAT_RGBA8)
	sheet.fill(bg)
	for li in AstronautSpriteBuilder.LOOK_COUNT:
		var body := AstronautSpriteBuilder.build_image(li, white, line, bg)
		var arm := AstronautSpriteBuilder.palette(li, white, line, bg)
		var y0 := 14 + li * cell.y
		_text(sheet, Vector2i(gap, y0 - 9), AstronautSpriteBuilder.LOOK_NAMES[li], line)
		var ground := y0 + H + 24
		for gx in range(0, sheet.get_width(), 2):
			sheet.set_pixel(gx, ground, t.color_dim)
		for fi in names.size():
			var name := names[fi]
			var frame := frames[fi]
			var lift := 22 if name == "JET" else (5 if name == "JUMP" else 0)
			var at := Vector2i(gap + fi * cell.x, ground - H - lift)
			sheet.blend_rect(body, Rect2i(frame * W, 0, W, H), at)
			if name == "JET":
				_flame(sheet, at + NOZZLE, white, line, t.color_dim)
			var deg := AstronautSpriteBuilder.ARM_DEG[frame]
			if name == "AIM UP":
				deg = -60.0
			elif name == "AIM DOWN":
				deg = 60.0
			_arm(sheet, at + SHOULDER, deg, arm[0], arm[4], arm[5])
			_text(sheet, Vector2i(at.x, ground + 4), name, t.color_dim.lightened(0.3))
	sheet.resize(sheet.get_width() * scale, sheet.get_height() * scale, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/astronaut_concepts.png")
	print("debug_out/astronaut_concepts.png  ", sheet.get_size())
	quit()


## The arm: a two-pixel-thick limb from the shoulder with the laser tool as a bright tip.
func _arm(img: Image, shoulder: Vector2i, deg: float, outline: Color, fill: Color, tip: Color) -> void:
	var dir := Vector2.from_angle(deg_to_rad(deg))
	for i in 8:
		var p := Vector2i((Vector2(shoulder) + dir * i).round())
		for o: Vector2i in [Vector2i.ZERO, Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
			img.set_pixelv(p + o, outline if i == 0 or i == 5 else fill)
	var end := Vector2i((Vector2(shoulder) + dir * 8.0).round())
	img.set_pixelv(end, tip)
	img.set_pixelv(end + Vector2i(1, 0), tip)
	img.set_pixelv(end + Vector2i(0, 1), tip)
	img.set_pixelv(end + Vector2i(1, 1), tip)


## Jetpack exhaust under the nozzle: a white-hot core in a blue flame, and smoke puffs trailing off.
func _flame(img: Image, nozzle: Vector2i, core: Color, flame: Color, smoke: Color) -> void:
	var shape: PackedStringArray = ["ffffff", "fccccf", "fccccf", ".fccf.", ".fccf.", ".fccf.", "..cf..", "..ff..", "..f...", "...f.."]
	for y in shape.size():
		for x in shape[y].length():
			if shape[y][x] != ".":
				img.set_pixelv(nozzle + Vector2i(x - 3, y), core if shape[y][x] == "c" else flame)
	for puff: Array in [[Vector2i(-3, 12), 1], [Vector2i(2, 14), 2], [Vector2i(-4, 17), 2], [Vector2i(3, 20), 3]]:
		var c: Vector2i = nozzle + (puff[0] as Vector2i)
		var r: int = puff[1]
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var d := Vector2(x, y).length()
				if d <= r + 0.3 and d >= r - 0.8 and c.y + y < img.get_height() and c.x + x >= 0:
					img.set_pixelv(c + Vector2i(x, y), smoke.lightened(0.15))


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
