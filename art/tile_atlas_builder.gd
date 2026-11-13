class_name TileAtlasBuilder
## Draws the blueprint tile atlas in code: a row per tile type (id - 1), a column per edge
## mask. Mask bits: up 1, right 2, down 4, left 8; a bit is set when that neighbour is AIR.

const TILE := WorldCoords.TILE_PX
const MASKS := 16
const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8

## TileDef.fill values.
enum Fill { NONE, SPARSE, CHECKER, HATCH, CROSSHATCH, GLINT }

# Sparkle pixels in line colour, per tile type that has `sparkle` set (fallback: ORE's).
const SPARKLE_ORE: Array[Vector2i] = [Vector2i(4, 6), Vector2i(5, 5), Vector2i(6, 4), Vector2i(11, 10)]
const SPARKLE_CRYSTAL: Array[Vector2i] = [Vector2i(8, 4), Vector2i(6, 6), Vector2i(10, 6), Vector2i(8, 8), Vector2i(4, 12)]


static func atlas_coords(id: int, mask: int) -> Vector2i:
	return Vector2i(mask, id - 1)


static func build_image(defs: Array[TileDef], line: Color, dim: Color) -> Image:
	var rows := 0
	for d in defs:
		rows = maxi(rows, d.id)
	var img := Image.create_empty(MASKS * TILE, rows * TILE, false, Image.FORMAT_RGBA8)   # transparent
	for d in defs:
		if d.id == WorldGen.Tile.AIR:
			continue
		for mask in MASKS:
			_draw_tile(img, atlas_coords(d.id, mask) * TILE, d, mask, line, dim)
	return img


static func build_tileset(atlas: Texture2D, defs: Array[TileDef]) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	src.texture = atlas
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)                     # add before touching tile data
	var h := TILE * 0.5
	var box := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	for d in defs:
		if d.id == WorldGen.Tile.AIR:
			continue
		for mask in MASKS:
			var at := atlas_coords(d.id, mask)
			src.create_tile(at)
			if d.solid:
				var td := src.get_tile_data(at, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, box)
	return ts


static func _draw_tile(img: Image, at: Vector2i, d: TileDef, mask: int, line: Color, dim: Color) -> void:
	# 1. transparent already. 2. dither dots.
	var fill_color := line if d.fill == Fill.GLINT else dim   # ice has no dots; its strokes must read
	for y in TILE:
		for x in TILE:
			if _fill_at(d.fill, x, y):
				img.set_pixel(at.x + x, at.y + y, fill_color)
	# 4. sparkle: bright pixels with the dither cleared around them so they read.
	if d.sparkle:
		var pts := SPARKLE_CRYSTAL if d.id == WorldGen.Tile.CRYSTAL else SPARKLE_ORE
		for p in pts:
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					img.set_pixel(at.x + p.x + ox, at.y + p.y + oy, Color(0, 0, 0, 0))
		for p in pts:
			img.set_pixel(at.x + p.x, at.y + p.y, line)
	# 3. 1 px line on every edge that faces air (last, so nothing overdraws it).
	var last := TILE - 1
	for i in TILE:
		if mask & UP:
			img.set_pixel(at.x + i, at.y, line)
		if mask & DOWN:
			img.set_pixel(at.x + i, at.y + last, line)
		if mask & LEFT:
			img.set_pixel(at.x, at.y + i, line)
		if mask & RIGHT:
			img.set_pixel(at.x + last, at.y + i, line)


static func _fill_at(fill: int, x: int, y: int) -> bool:
	match fill:
		Fill.SPARSE:      # 4 px grid
			return x % 4 == 1 and y % 4 == 1
		Fill.CHECKER:     # 2 px checker
			return (x + y) % 2 == 0
		Fill.HATCH:       # diagonal, 4 px pitch
			return (x + y) % 4 == 0
		Fill.CROSSHATCH:  # both diagonals
			return (x + y) % 4 == 0 or posmod(x - y, 4) == 0
		Fill.GLINT:       # two short strokes, like light on glass
			return (x + y == 11 and x >= 4 and x <= 7) or (x + y == 20 and x >= 9 and x <= 12)
	return false
