extends SceneTree
## Concept sheet for milestone 3, build step 1: every component icon in every rarity colour,
## with its pips, and each colour as a glint in the game's own dirt and rock tiles.
##   godot --headless --path . -s res://tools/loot_sheet.gd
## Writes debug_out/loot_sheet.png (and loot_sheet_1x.png, one image pixel per game pixel).
## The icons, colours and tiles are the game's (ItemIconBuilder, Tunables, TileAtlasBuilder).
## The glints are a drawing for judging colour only: the real ones arrive with step 4.

const Concepts := preload("res://tools/ship_concepts.gd")       # for its 3 x 5 label font

const SCALE := 6
const TILE := 16
const COL := 62                 # one rarity column
const LEFT := 44                # room for the row labels
const ROW := 30                 # one icon row
const GROUND_Y := 14
const ICONS_Y := GROUND_Y + TILE * 3 + 14
var KINDS: Array[StringName] = Item.TYPES + Item.SHIP_TYPES     # the suit's parts, then the ship's modules


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var defs: Array[TileDef] = []
	for n: String in ["air", "dirt", "rock", "hard_rock", "ice", "ore", "crystal", "bedrock", "glow", "wreck"]:
		defs.append(load("res://data/tiles/%s.tres" % n) as TileDef)
	var atlas := TileAtlasBuilder.build_image(defs, t.color_line, t.color_dim, t.color_astronaut)
	var sheet := Image.create_empty(LEFT + COL * Rarity.COUNT + 6, ICONS_Y + ROW * KINDS.size() + 4, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	var label := t.color_dim.lightened(0.3)
	_text(sheet, Vector2i(4, GROUND_Y + 5), "IN DIRT", label)
	_text(sheet, Vector2i(4, GROUND_Y + TILE + 5), "IN ROCK", label)
	_text(sheet, Vector2i(4, GROUND_Y + TILE * 2 + 5), "HARD ROCK", label)
	for r in Rarity.COUNT:
		var c := Rarity.color(t, r)
		var x0 := LEFT + r * COL
		_text(sheet, Vector2i(x0, 4), Rarity.NAMES[r], c)
		# Three rows of three real tiles: dirt, rock, hard rock, with a glint in each.
		for row in 3:
			for i in 3:
				var cell := Vector2i(r * 7 + i, row)
				var id := row + 1
				var coords := TileAtlasBuilder.atlas_coords(id, 0, TileAtlasBuilder.variant_for(id, cell))
				sheet.blend_rect(atlas, Rect2i(coords * TILE, Vector2i(TILE, TILE)), Vector2i(x0 + i * TILE, GROUND_Y + row * TILE))
			_glint(sheet, Vector2i(x0 + TILE + 8 + row * 9 - 9, GROUND_Y + row * TILE + 8), c, t.color_astronaut, t.color_bg, Rarity.has_perk(r))
		for ti in KINDS.size():
			var at := Vector2i(x0 + 4, ICONS_Y + ti * ROW)
			var icon := ItemIconBuilder.build_image(KINDS[ti], c, t.color_astronaut, t.color_bg)
			sheet.blend_rect(icon, Rect2i(0, 0, ItemIconBuilder.SIZE, ItemIconBuilder.SIZE), at)
			var pips := ItemIconBuilder.pips_image(r, c)
			sheet.blend_rect(pips, Rect2i(Vector2i.ZERO, pips.get_size()), at + Vector2i(2, ItemIconBuilder.SIZE + 2))
			# The same colour beside the HUD's line blue: a bar in a line-blue frame.
			var bar := Rect2i(at.x + 24, at.y + 6, 26, 6)
			sheet.fill_rect(bar, t.color_line)
			sheet.fill_rect(bar.grow(-1), t.color_bg)
			sheet.fill_rect(Rect2i(bar.position + Vector2i(1, 1), Vector2i(4 + r * 5, 4)), c)
	for ti in KINDS.size():
		var def := load("res://data/loot/%s.tres" % KINDS[ti]) as ComponentDef
		_text(sheet, Vector2i(4, ICONS_Y + ti * ROW + 7), def.title, label)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/loot_sheet_1x.png")
	sheet.resize(sheet.get_width() * SCALE, sheet.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	sheet.save_png("res://debug_out/loot_sheet.png")
	print("debug_out/loot_sheet.png  ", sheet.get_size())
	quit()


## A glint as a drawing: a cross in the rarity's colour with a white middle, on a cleared
## patch so it reads on the dither. Purple and orange are larger.
func _glint(img: Image, at: Vector2i, c: Color, core: Color, bg: Color, big: bool) -> void:
	var arm := 2 if big else 1
	img.fill_rect(Rect2i(at - Vector2i(arm + 1, arm + 1), Vector2i(arm * 2 + 3, arm * 2 + 3)), bg)
	for d in range(-arm, arm + 1):
		img.set_pixelv(at + Vector2i(d, 0), c)
		img.set_pixelv(at + Vector2i(0, d), c)
	img.set_pixelv(at, core)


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
