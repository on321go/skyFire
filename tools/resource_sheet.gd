extends SceneTree
## Debug: the three resources (and gel) as the game shows them, side by side and large:
## the tile in the ground, what it throws out, and the pack's line on the HUD.
##   godot --headless --path . -s res://tools/resource_sheet.gd
## Writes debug_out/resource_sheet.png. Columns: IN THE GROUND, ON THE GROUND, IN THE PACK.

const SCALE := 8
const FONT: Dictionary = preload("res://tools/ship_concepts.gd").FONT


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var defs: Array[TileDef] = []
	for name: String in ["air", "dirt", "rock", "hard_rock", "ice", "ore", "crystal", "bedrock", "glow", "wreck"]:
		defs.append(load("res://data/tiles/%s.tres" % name) as TileDef)
	var atlas := TileAtlasBuilder.build_image(defs, t.color_line, t.color_dim, t.color_astronaut)
	var kinds: Array[StringName] = [&"ore", &"ice", &"crystal", &"gel"]
	var tiles := {&"ore": WorldGen.Tile.ORE, &"ice": WorldGen.Tile.ICE, &"crystal": WorldGen.Tile.CRYSTAL}
	var sheet := Image.create_empty(64 * SCALE, (kinds.size() * 22 + 12) * SCALE, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	_text(sheet, Vector2i(2, 2), "IN THE GROUND", t.color_line, 2)
	_text(sheet, Vector2i(22 * SCALE, 2), "THROWN OUT", t.color_line, 2)
	_text(sheet, Vector2i(42 * SCALE, 2), "IN THE PACK", t.color_line, 2)
	for i in kinds.size():
		var kind := kinds[i]
		var y := (10 + i * 22) * SCALE
		_text(sheet, Vector2i(2, y - 14), String(kind).to_upper(), t.color_astronaut, 2)
		if tiles.has(kind):
			var at := TileAtlasBuilder.atlas_coords(tiles[kind], 0, 0) * 16
			_big(sheet, atlas.get_region(Rect2i(at, Vector2i(16, 16))), Vector2i(2 * SCALE, y))
		_big(sheet, ItemIconBuilder.resource_pickup_image(kind, t.color_line, t.color_astronaut, t.color_bg), Vector2i(24 * SCALE, y + 3 * SCALE))
		_big(sheet, ArtProviderIcons.pack_icon(kind, t), Vector2i(44 * SCALE, y + 3 * SCALE))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/resource_sheet.png")
	print("debug_out/resource_sheet.png  ", sheet.get_size())
	quit()


## What the HUD draws for a resource (ArtProvider.resource_icon builds the same image).
class ArtProviderIcons:
	static func pack_icon(kind: StringName, t: Tunables) -> Image:
		return ItemIconBuilder.resource_pickup_image(kind, t.color_line, t.color_astronaut, t.color_bg)


func _big(sheet: Image, img: Image, at: Vector2i) -> void:
	var copy := img.duplicate() as Image
	copy.convert(Image.FORMAT_RGBA8)
	copy.resize(copy.get_width() * SCALE, copy.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	sheet.blend_rect(copy, Rect2i(Vector2i.ZERO, copy.get_size()), at)


func _text(img: Image, at: Vector2i, text: String, c: Color, size: int) -> void:
	var x := at.x
	for ch in text:
		if FONT.has(ch):
			var rows: Array = FONT[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx):
						img.fill_rect(Rect2i(x + rx * size, at.y + ry * size, size, size), c)
		x += 4 * size
