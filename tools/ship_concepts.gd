extends SceneTree
## Concept sheet: draws every hull in hulls() with HullBuilder, with the astronaut for scale,
## to debug_out/ship_concepts.png (2x). Not part of the game yet.
##   godot --headless --path . -s res://tools/ship_concepts.gd
##
## Sheet v4 (2026-11-13): Joey's paint-overs of the v1 hulls, redrawn and corrected. The v1 bodies are the
## cores; his additions are the "shapes" and "features".

const GAP := 22
const SHEET_W := 1000


func hulls() -> Array[Dictionary]:
	return [
		{"name": "A DART", "rows": ["1A##", "#ED#"],
			"shapes": [[3.6, 0.02, 5.9, 0.5, 6.35, 0.8, 6.35, 1.2, 5.9, 1.5, 3.6, 1.98]],
			"features": [
				{"type": "cannon", "x": 4.7, "y": 0.2, "r": 0.28, "deg": -40.0}, {"type": "cannon", "x": 4.7, "y": 1.8, "r": 0.28, "deg": 40.0},
				{"type": "thruster", "x": 0.5, "y": 0.45, "len": 0.5}, {"type": "thruster", "x": 0.1, "y": 1.1, "len": 0.6},
				{"type": "thruster", "x": 0.1, "y": 1.7, "len": 0.4},
				{"type": "window", "poly": [5.5, 0.7, 6.1, 0.86, 6.1, 1.14, 5.5, 1.3]},
				{"type": "port", "x": 2.5, "y": 0.5}]},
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
		{"name": "D ANVIL", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
			"shapes": [[0.1, 1.9, -1.35, 4.8, 0.1, 4.8], [5.9, 1.9, 7.35, 4.8, 5.9, 4.8]],
			"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]},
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
		{"name": "H LONGHAUL", "rows": ["1CC2.....", "###SSSSSS", "#W#SSSSSS", "D########"],
			"shapes": [
				[8.5, 1.0, 9.4, 1.0, 10.85, 1.8, 11.0, 2.0, 11.0, 3.05, 10.85, 3.25, 9.4, 4.0, 8.5, 4.0],
				[0.4, 3.9, 1.4, 4.85, 5.3, 4.85, 6.8, 3.9]],
			"features": [
				{"type": "thruster", "x": 0.1, "y": 1.5, "len": 0.5}, {"type": "thruster", "x": 0.1, "y": 2.5, "len": 0.5},
				{"type": "bell", "x": 2.0, "y": 4.85}, {"type": "bell", "x": 3.3, "y": 4.85}, {"type": "bell", "x": 4.6, "y": 4.85},
				{"type": "port", "x": 9.75, "y": 1.9, "s": 18}, {"type": "port", "x": 10.35, "y": 2.7, "s": 18}]},
	]


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var specs := hulls()
	var sheet_rows: Array[Array] = [[]]
	var x := GAP
	var images: Array[Image] = []
	for i in specs.size():
		var img := HullBuilder.build(specs[i], t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 100 + i)
		images.append(img)
		if x + img.get_width() + GAP + 16 > SHEET_W and not sheet_rows[-1].is_empty():
			sheet_rows.append([])
			x = GAP
		sheet_rows[-1].append(i)
		x += img.get_width() + GAP + 16
	var total_h := GAP
	var row_h: PackedInt32Array = []
	for row: Array in sheet_rows:
		var h := 0
		for i: int in row:
			h = maxi(h, images[i].get_height())
		row_h.append(h)
		total_h += h + GAP
	var sheet := Image.create_empty(SHEET_W, total_h, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	var man := AstronautSpriteBuilder.build_image(t.color_astronaut, t.color_bg).get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	var y := GAP
	for ri in sheet_rows.size():
		x = GAP
		var ground := y + row_h[ri] - HullBuilder.PAD       # the lowest bell rim or leg rests here
		for gx in range(0, SHEET_W, 2):
			sheet.set_pixel(gx, ground, t.color_dim)
		for i: int in sheet_rows[ri]:
			var img := images[i]
			sheet.blend_rect(man, Rect2i(Vector2i.ZERO, man.get_size()), Vector2i(x, ground - man.get_height()))
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x + 16, y + row_h[ri] - img.get_height()))
			x += img.get_width() + GAP + 16
		y += row_h[ri] + GAP
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/ship_concepts.png")
	print("debug_out/ship_concepts.png  ", sheet.get_size())
	quit()
