class_name TileAtlasBuilder
## Draws the blueprint tile atlas in code.
##   rows:    one per tile type (id - 1), then one row of surface decorations
##   columns: 16 edge masks x VARIANTS looks. Mask bits: up 1, right 2, down 4, left 8;
##            a bit is set when that neighbour is AIR.
## Each cell picks its variant from a hash of its world position (variant_of), so the same
## ground always looks the same but no two neighbouring tiles repeat on a grid.

const TILE := WorldCoords.TILE_PX
const MASKS := 16
const VARIANTS := 4
const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8

## TileDef.fill values.
enum Fill { NONE, SPARSE, CHECKER, HATCH, CROSSHATCH, GLINT }
## Decoration kinds: drawn in the air cell above a surface tile; no collision.
enum Decor { TUFT, TUFT_TALL, PEBBLE, SPROUT }
const DECOR_COUNT := 4

# Sparkle pixels in line colour, per tile type that has `sparkle` set (fallback: ORE's).
const SPARKLE_ORE: Array[Vector2i] = [Vector2i(4, 6), Vector2i(5, 5), Vector2i(6, 4), Vector2i(11, 10)]
const SPARKLE_CRYSTAL: Array[Vector2i] = [Vector2i(8, 4), Vector2i(6, 6), Vector2i(10, 6), Vector2i(8, 8), Vector2i(4, 12)]


static func atlas_coords(id: int, mask: int, variant: int = 0) -> Vector2i:
	return Vector2i(mask + variant * MASKS, id - 1)


static func decor_coords(kind: int, tile_rows: int) -> Vector2i:
	return Vector2i(kind, tile_rows)


## Stable pseudo-random number for a world cell (x already wrapped).
static func cell_hash(cell: Vector2i) -> int:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


static func variant_of(cell: Vector2i) -> int:
	return cell_hash(cell) % VARIANTS


static func tile_rows(defs: Array[TileDef]) -> int:
	var rows := 0
	for d in defs:
		rows = maxi(rows, d.id)
	return rows


static func build_image(defs: Array[TileDef], line: Color, dim: Color) -> Image:
	var rows := tile_rows(defs)
	var img := Image.create_empty(MASKS * VARIANTS * TILE, (rows + 1) * TILE, false, Image.FORMAT_RGBA8)   # transparent
	for d in defs:
		if d.id == WorldGen.Tile.AIR:
			continue
		for variant in VARIANTS:
			for mask in MASKS:
				_draw_tile(img, atlas_coords(d.id, mask, variant) * TILE, d, mask, variant, line, dim)
	for kind in DECOR_COUNT:
		_draw_decor(img, decor_coords(kind, rows) * TILE, kind, line.darkened(0.15))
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
		for variant in VARIANTS:
			for mask in MASKS:
				var at := atlas_coords(d.id, mask, variant)
				src.create_tile(at)
				if d.solid:
					var td := src.get_tile_data(at, 0)
					td.add_collision_polygon(0)
					td.set_collision_polygon_points(0, 0, box)
	for kind in DECOR_COUNT:
		src.create_tile(decor_coords(kind, tile_rows(defs)))      # no collision
	return ts


static func _draw_tile(img: Image, at: Vector2i, d: TileDef, mask: int, variant: int, line: Color, dim: Color) -> void:
	var last := TILE - 1
	var clear := Color(0, 0, 0, 0)
	# 1. transparent already. 2. dither, broken up per variant.
	var fill_color := line if d.fill == Fill.GLINT else dim   # ice has no dots; its strokes must read
	for y in TILE:
		for x in TILE:
			if _fill_at(d.fill, x, y, variant, d.id):
				img.set_pixel(at.x + x, at.y + y, fill_color)
	# 2b. exposed edges: sparse fills get a denser band just inside the line; dense fills
	#     get a clear gap, so the outline always reads.
	var dense := d.fill == Fill.CHECKER or d.fill == Fill.HATCH or d.fill == Fill.CROSSHATCH
	for i in TILE:
		for side: int in [UP, RIGHT, DOWN, LEFT]:
			if not mask & side:
				continue
			for depth: int in [1, 2, 3]:
				var p := _inset(side, i, depth)
				if dense:
					if depth == 1:
						img.set_pixel(at.x + p.x, at.y + p.y, clear)
				elif d.fill == Fill.SPARSE and depth == 3 and i % 2 == 0:
					img.set_pixel(at.x + p.x, at.y + p.y, dim)
	# 4. sparkle: bright pixels with the dither cleared around them so they read.
	if d.sparkle:
		var pts := SPARKLE_CRYSTAL if d.id == WorldGen.Tile.CRYSTAL else SPARKLE_ORE
		var shift := Vector2i((variant % 2) * 3, (variant / 2) * 2)
		for p in pts:
			var q := Vector2i(2 + (p.x + shift.x - 2) % 12, 2 + (p.y + shift.y - 2) % 12)
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					img.set_pixel(at.x + q.x + ox, at.y + q.y + oy, clear)
		for p in pts:
			var q := Vector2i(2 + (p.x + shift.x - 2) % 12, 2 + (p.y + shift.y - 2) % 12)
			img.set_pixel(at.x + q.x, at.y + q.y, line)
	# 3. 1 px line on every edge that faces air (last, so nothing overdraws it).
	for i in TILE:
		if mask & UP:
			img.set_pixel(at.x + i, at.y, line)
		if mask & DOWN:
			img.set_pixel(at.x + i, at.y + last, line)
		if mask & LEFT:
			img.set_pixel(at.x, at.y + i, line)
		if mask & RIGHT:
			img.set_pixel(at.x + last, at.y + i, line)
	# 3b. round every convex corner by one pixel.
	for corner: Array in [[UP | LEFT, 0, 0, 1, 1], [UP | RIGHT, last, 0, -1, 1], [DOWN | LEFT, 0, last, 1, -1], [DOWN | RIGHT, last, last, -1, -1]]:
		var bits: int = corner[0]
		if mask & bits == bits:
			var cx: int = corner[1]
			var cy: int = corner[2]
			var sx: int = corner[3]
			var sy: int = corner[4]
			img.set_pixel(at.x + cx, at.y + cy, clear)
			img.set_pixel(at.x + cx + sx, at.y + cy, clear)
			img.set_pixel(at.x + cx, at.y + cy + sy, clear)
			img.set_pixel(at.x + cx + sx, at.y + cy + sy, line)
			img.set_pixel(at.x + cx + sx * 2, at.y + cy, line)
			img.set_pixel(at.x + cx, at.y + cy + sy * 2, line)


## The pixel `depth` px in from `side`, `i` px along it.
static func _inset(side: int, i: int, depth: int) -> Vector2i:
	var last := TILE - 1
	match side:
		UP:
			return Vector2i(i, depth)
		DOWN:
			return Vector2i(i, last - depth)
		LEFT:
			return Vector2i(depth, i)
	return Vector2i(last - depth, i)


## Small stable hash for breaking patterns up inside a tile.
static func _h(a: int, b: int, c: int) -> int:
	var h := a * 374761393 + b * 668265263 + c * 2246822519
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


static func _fill_at(fill: int, x: int, y: int, variant: int, id: int) -> bool:
	var block := _h(variant * 31 + id, x / 4, y / 4) % 16      # one roll per 4 x 4 block
	match fill:
		Fill.SPARSE:      # loose dots: singles, pairs and the odd gap, each block on its own row
			if y % 4 != (block >> 2) % 3:
				return false
			if block < 9:
				return x % 4 == 1
			if block < 14:
				return x % 4 == 1 or x % 4 == 2
			return false
		Fill.CHECKER:     # 2 px checker with the odd bare patch
			if block == 0 and (x / 4 + y / 4 + variant) % 2 == 0:
				return false
			return (x + y) % 2 == 0
		Fill.HATCH:       # diagonal, 4 px pitch, with breaks
			return (x + y) % 4 == 0 and block > 1
		Fill.CROSSHATCH:  # both diagonals
			return (x + y) % 4 == 0 or posmod(x - y, 4) == 0
		Fill.GLINT:       # short strokes, like light on glass; each variant places them differently
			var o := variant * 3
			return (x + y == 11 + o % 5 and x >= 4 and x <= 7) or (x + y == 20 - o % 4 and x >= 9 and x <= 12)
	return false


## Two-frame twinkle (5 x 5 each, side by side): a plus, then a dot.
static func glint_image(c: Color) -> Image:
	var img := Image.create_empty(10, 5, false, Image.FORMAT_RGBA8)
	for i in 5:
		img.set_pixel(i, 2, c)
		img.set_pixel(2, i, c)
	img.set_pixel(7, 2, c)
	return img


static func _draw_decor(img: Image, at: Vector2i, kind: int, c: Color) -> void:
	var px: Array[Vector2i] = []
	match kind:
		Decor.TUFT:
			px = [Vector2i(5, 15), Vector2i(5, 14), Vector2i(4, 13), Vector2i(8, 15), Vector2i(8, 14), Vector2i(8, 13),
				Vector2i(11, 15), Vector2i(11, 14), Vector2i(12, 13)]
		Decor.TUFT_TALL:
			px = [Vector2i(6, 15), Vector2i(6, 14), Vector2i(6, 13), Vector2i(5, 12), Vector2i(5, 11),
				Vector2i(9, 15), Vector2i(9, 14), Vector2i(10, 13), Vector2i(10, 12), Vector2i(12, 15)]
		Decor.PEBBLE:
			px = [Vector2i(6, 15), Vector2i(5, 14), Vector2i(6, 13), Vector2i(7, 13), Vector2i(8, 13), Vector2i(9, 14), Vector2i(9, 15),
				Vector2i(12, 15), Vector2i(12, 14), Vector2i(13, 15)]
		Decor.SPROUT:
			px = [Vector2i(8, 15), Vector2i(8, 14), Vector2i(8, 13), Vector2i(8, 12), Vector2i(7, 11), Vector2i(6, 10), Vector2i(6, 11),
				Vector2i(9, 11), Vector2i(10, 10), Vector2i(10, 11), Vector2i(8, 10)]
	for p in px:
		img.set_pixel(at.x + p.x, at.y + p.y, c)
