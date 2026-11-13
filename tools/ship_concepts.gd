extends SceneTree
## Concept sheet: draws every hull in HULLS with HullBuilder, with the astronaut for scale,
## to debug_out/ship_concepts.png (2x). Not part of the game yet.
##   godot --headless --path . -s res://tools/ship_concepts.gd

const HULLS: Array[Dictionary] = [
	{"name": "1 DART - escape pod", "rows": ["1AC2", "DE#3"]},
	{"name": "2 HOPPER - scout", "rows": [".1CC2", "1#W##", "DE#E3"]},
	{"name": "3 MULE - light hauler", "rows": ["1SSS#C2", "#SSS#W#", "LE#E#D3"]},
	{"name": "4 KESTREL - explorer", "rows": ["..1AWCC2", "1##S###C", "#SS#W#D3", "4E#EE#3."]},
	{"name": "5 ANVIL - tanker", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"]},
	{"name": "6 LONGHAUL - freighter", "rows": ["1CC2.......", "###SSSSSS2.", "#W#SSSSSS#2", "DE#E#LE#E#3"]},
	{"name": "7 BASTION - heavy", "rows": ["...1AA2...", "..1CCCC2..", "1########2", "#W#SS#W##C", "#D#SS####3", "4E#EE#EE3."]},
	{"name": "8 ARK - habitat", "rows": ["....1WAW2....", "..1#######2..", "1##W#W#W###C2", "#SSS####SSS#C", "#SSS#D##SSS##", "4###########3", ".4E#EE#EE#E3."]},
]
const GAP := 26
const SHEET_W := 900


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var sheet_rows: Array[Array] = [[]]
	var x := GAP
	var images: Array[Image] = []
	for i in HULLS.size():
		var rows := PackedStringArray(HULLS[i]["rows"])
		var img := HullBuilder.build(rows, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 100 + i)
		images.append(img)
		if x + img.get_width() + GAP > SHEET_W and not sheet_rows[-1].is_empty():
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
		var ground := y + row_h[ri] - 6                       # engine rims and legs rest here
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
