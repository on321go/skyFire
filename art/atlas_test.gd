extends Node2D
## Step 4 check: all 16 edge masks (columns) of every tile type (rows), from the live TileSet.
## Below it, the same tiles packed solid so the dither patterns can be judged as surfaces.

const PITCH := 24
const ORIGIN := Vector2i(52, 14)


func _ready() -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = ArtProvider.tileset()
	add_child(layer)
	for mask in TileAtlasBuilder.MASKS:
		_label(str(mask), Vector2(ORIGIN.x + mask * PITCH + 2, 2))
	var solid_y := ORIGIN.y + (Game.tile_defs.size() - 1) * PITCH + 8
	for d in Game.tile_defs:
		if d.id == WorldGen.Tile.AIR:
			continue
		var row := d.id - 1
		_label(d.name, Vector2(2, ORIGIN.y + row * PITCH + 3))
		for mask in TileAtlasBuilder.MASKS:
			# Each tile gets its own one-cell layer so the 24 px pitch leaves a gap around it.
			var one := TileMapLayer.new()
			one.tile_set = ArtProvider.tileset()
			one.position = Vector2(ORIGIN.x + mask * PITCH, ORIGIN.y + row * PITCH)
			one.set_cell(Vector2i.ZERO, 0, TileAtlasBuilder.atlas_coords(d.id, mask))
			add_child(one)
		# Solid 4 x 3 block: outline on the outer edges only.
		for by in 3:
			for bx in 4:
				var m := 0
				if by == 0: m |= TileAtlasBuilder.UP
				if by == 2: m |= TileAtlasBuilder.DOWN
				if bx == 0: m |= TileAtlasBuilder.LEFT
				if bx == 3: m |= TileAtlasBuilder.RIGHT
				layer.set_cell(Vector2i(row * 5 + bx, by), 0, TileAtlasBuilder.atlas_coords(d.id, m))
	layer.position = Vector2(ORIGIN.x - 44, solid_y)


func _label(text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Game.t.color_line)
	add_child(l)
