class_name TileAtlasBuilder
## Draws the blueprint tile atlas in code.
##   rows:    one per tile type (id - 1), then one row of surface decorations
##   columns: 16 edge masks x VARIANTS looks x 2 tones (normal, then light). Mask bits:
##            up 1, right 2, down 4, left 8; a bit is set when that neighbour is AIR.
## Each cell picks its look from a hash of its world position (variant_for), so the same
## ground always looks the same but neighbouring tiles do not repeat on a grid. Dirt also
## comes in a light tone, laid down in patches a few tiles across, and two of its looks have
## a stone embedded in them.
## Patterns (tech spec M5 section 3): the ground of each zone's look is drawn in a pattern
## of its own, in the same two colours, and the seam on a border in a fifth. Each pattern
## after the first is a block of rows below the last (BLOCK rows a block) holding only the
## tiles that differ: dirt, rock and hard rock, and the ore and crystal that lie in them.

const TILE := WorldCoords.TILE_PX
const MASKS := 16
const VARIANTS := 6
const PATTERNS := 5              # LookDef.Pattern
const BLOCK := 13                # rows a pattern: one per tile type (ids 1 to 12), then the decorations' row
const LIGHT := VARIANTS          # column-group offset of the light tone (dirt only)
const STONE_SMALL := 4           # dirt looks with an embedded stone
const STONE_LARGE := 5
# How often each look is used, out of 12 rolls.
const VARIANT_ROLL: PackedInt32Array = [0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 4, 5]
const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8

## TileDef.fill values.
enum Fill { NONE, SPARSE, CHECKER, HATCH, CROSSHATCH, GLINT, GEMS, BODY, DECK, PLATE }
## Decoration kinds: drawn in the air cell above a surface tile; no collision.
enum Decor { TUFT, TUFT_TALL, PEBBLE, SPROUT, STALACTITE, STALACTITE_LONG, STALAGMITE, MUSHROOM }
const DECOR_COUNT := 8

# Sparkle pixels in line colour, per tile type that has `sparkle` set (fallback: ORE's).
const SPARKLE_ORE: Array[Vector2i] = [Vector2i(4, 6), Vector2i(5, 5), Vector2i(6, 4), Vector2i(11, 10)]
const SPARKLE_CRYSTAL: Array[Vector2i] = [Vector2i(8, 4), Vector2i(6, 6), Vector2i(10, 6), Vector2i(8, 8), Vector2i(4, 12)]


static func atlas_coords(id: int, mask: int, variant: int = 0, pattern: int = 0) -> Vector2i:
	return Vector2i(mask + variant * MASKS, id - 1 + (pattern * BLOCK if patterned(id) else 0))


## The tiles a look draws its own way; every other is the same everywhere.
static func patterned(id: int) -> bool:
	return id == WorldGen.Tile.DIRT or id == WorldGen.Tile.ROCK or id == WorldGen.Tile.HARD_ROCK or id == WorldGen.Tile.ORE or id == WorldGen.Tile.CRYSTAL


static func decor_coords(kind: int, tile_rows: int) -> Vector2i:
	return Vector2i(kind, tile_rows)


## Stable pseudo-random number for a world cell (x already wrapped).
static func cell_hash(cell: Vector2i) -> int:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


## Which column group a cell draws from: one of VARIANTS looks, plus LIGHT for dirt that
## falls in a light patch.
static func variant_for(id: int, cell: Vector2i) -> int:
	var v := VARIANT_ROLL[cell_hash(cell) % VARIANT_ROLL.size()]
	if id == WorldGen.Tile.DIRT:
		var patch := Vector2i(floori(cell.x / 3.0), floori(cell.y / 2.0))
		if cell_hash(patch + Vector2i(9173, 311)) % 3 == 0:
			v += LIGHT
	return v


static func tile_rows(defs: Array[TileDef]) -> int:
	var rows := 0
	for d in defs:
		rows = maxi(rows, d.id)
	return rows


## `bg`: what a landform's body is filled with (Fill.BODY): it stands in the sky, so it must hide it.
static func build_image(defs: Array[TileDef], line: Color, dim: Color, bright: Color = Color.WHITE, bg: Color = Color.BLACK) -> Image:
	var rows := tile_rows(defs)
	assert(rows + 1 == BLOCK, "a pattern's block is every tile type and the decorations")
	var img := Image.create_empty(MASKS * VARIANTS * 2 * TILE, PATTERNS * BLOCK * TILE, false, Image.FORMAT_RGBA8)   # transparent
	var light := dim.lerp(line, 0.55)
	for pattern in PATTERNS:
		for d in defs:
			if d.id == WorldGen.Tile.AIR or (pattern > 0 and not patterned(d.id)):
				continue
			for tone in (2 if d.id == WorldGen.Tile.DIRT else 1):
				for variant in VARIANTS:
					for mask in MASKS:
						_draw_tile(img, atlas_coords(d.id, mask, variant + tone * LIGHT, pattern) * TILE, d, mask, variant, line, light if tone == 1 else dim, bright, pattern, bg)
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
		for pattern in (PATTERNS if patterned(d.id) else 1):
			for variant in (VARIANTS * 2 if d.id == WorldGen.Tile.DIRT else VARIANTS):
				for mask in MASKS:
					var at := atlas_coords(d.id, mask, variant, pattern)
					src.create_tile(at)
					if d.solid:
						var td := src.get_tile_data(at, 0)
						td.add_collision_polygon(0)
						td.set_collision_polygon_points(0, 0, box)
	for kind in DECOR_COUNT:
		src.create_tile(decor_coords(kind, tile_rows(defs)))      # no collision
	return ts


static func _draw_tile(img: Image, at: Vector2i, d: TileDef, mask: int, variant: int, line: Color, dim: Color, bright: Color, pattern: int = 0, bg: Color = Color.BLACK) -> void:
	var last := TILE - 1
	var clear := Color(0, 0, 0, 0)
	if d.fill == Fill.BODY:                           # a landform: opaque, like a ridge of the skyline
		img.fill_rect(Rect2i(at, Vector2i(TILE, TILE)), bg)
	# 1. transparent already. 2. dither, broken up per variant.
	var fill_color := line if d.fill == Fill.GLINT else dim   # ice has no dots; its strokes must read
	for y in TILE:
		for x in TILE:
			if _fill_at(d.fill, x, y, variant, d.id, pattern):
				img.set_pixel(at.x + x, at.y + y, fill_color)
	# 2a. dirt looks with a stone in them: a light outline with a dark middle, for contrast
	if d.fill == Fill.SPARSE and variant >= STONE_SMALL:
		var big := variant == STONE_LARGE
		var r := Rect2i(3, 4, 10, 7) if big else Rect2i(6, 6, 6, 4)
		var stone := line.darkened(0.25)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var lx := x - r.position.x
				var ly := y - r.position.y
				var rx := r.size.x - 1 - lx
				var ry := r.size.y - 1 - ly
				if mini(lx, rx) + mini(ly, ry) < (2 if big else 1):
					continue                                  # rounded corners
				var edge := mini(mini(lx, rx), mini(ly, ry)) == 0 or mini(lx, rx) + mini(ly, ry) == (2 if big else 1)
				img.set_pixel(at.x + x, at.y + y, stone if edge else clear)
		if big:
			img.set_pixel(at.x + 7, at.y + 7, dim)
			img.set_pixel(at.x + 9, at.y + 8, dim)
	# 2c. glow crystals: a cluster of gems, light outlines with bright hearts
	if d.fill == Fill.GEMS:
		var o := Vector2i(variant % 3 - 1, variant % 2)
		for gem: Array in [[Vector2i(5, 6), 3], [Vector2i(11, 5), 2], [Vector2i(9, 11), 3]]:
			var c: Vector2i = gem[0] + o
			var rad: int = gem[1]
			for y in range(-rad, rad + 1):
				for x in range(-rad, rad + 1):
					var m := absi(x) + absi(y)
					if m == rad:
						img.set_pixel(at.x + c.x + x, at.y + c.y + y, line)
					elif m < rad:
						img.set_pixel(at.x + c.x + x, at.y + c.y + y, bright if m <= rad - 2 else clear)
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


static func _fill_at(fill: int, x: int, y: int, variant: int, id: int, pattern: int = 0) -> bool:
	var block := _h(variant * 31 + id, x / 4, y / 4) % 16      # one roll per 4 x 4 block
	if pattern > 0 and (fill == Fill.SPARSE or fill == Fill.CHECKER or fill == Fill.HATCH):
		return _look_fill_at(pattern, fill, x, y, variant, block)
	match fill:
		Fill.SPARSE:      # clusters: single dots, dashes, little triangles and squares, and gaps
			var lx := x % 4
			var ly := y % 4
			var row := (block >> 2) % 3
			if variant == 3:                      # the look with short lines mixed in
				if block < 4:
					return ly == row and lx <= 2                                   # a dash
				if block < 9:
					return ly == row and lx == 1                                   # a dot
				if block < 12:
					return (ly == 1 and lx == 1) or (ly == 2 and lx == 2)          # a diagonal pair
				return false
			if block < 6:
				return ly == row and lx == 1                                       # a dot
			if block < 8:
				return ly == row and (lx == 1 or lx == 2)                          # a pair
			if block < 10:
				return (ly == 1 and (lx == 1 or lx == 2)) or (ly == 2 and lx == 1) # a triangle
			if block == 10:
				return ly >= 1 and ly <= 2 and lx >= 1 and lx <= 2                 # a square
			return false
		Fill.CHECKER:     # 2 px checker with the odd bare patch
			if block == 0 and (x / 4 + y / 4 + variant) % 2 == 0:
				return false
			return (x + y) % 2 == 0
		Fill.HATCH:       # diagonal, 4 px pitch, with breaks
			return (x + y) % 4 == 0 and block > 1
		Fill.CROSSHATCH:  # both diagonals
			return (x + y) % 4 == 0 or posmod(x - y, 4) == 0
		Fill.DECK:        # a landing ground's floor: a plate with a rail under its edge and ribs
			return y == 3 or (y > 3 and y < 8 and x % 8 == 3) or (y == 11 and x % 4 < 2)
		Fill.PLATE:       # scrap (space junk): four plates a tile, a rivet in each
			return x % 8 == 0 or y % 8 == 0 or (x % 8 == 4 and y % 8 == 4)
		Fill.BODY:        # a landform's body: a few dots, a ridge's shading
			return x % 4 == 1 and y % 4 == 1 and block > 5
		Fill.GLINT:       # short strokes, like light on glass; each variant places them differently
			var o := variant * 3
			return (x + y == 11 + o % 5 and x >= 4 and x <= 7) or (x + y == 20 - o % 4 and x >= 9 and x <= 12)
	return false


## The ground of the looks after the first: dirt (SPARSE), rock (CHECKER) and hard rock
## (HATCH) in each look's own pattern. Every pattern repeats within 16 px both ways, so
## tiles join; `block` is the roll of the 4 x 4 block the pixel is in.
static func _look_fill_at(pattern: int, fill: int, x: int, y: int, variant: int, block: int) -> bool:
	var lx := x % 4
	var ly := y % 4
	var row := (block >> 2) % 3
	match pattern:
		1:                # MESAS: strata, everything lying flat
			if fill == Fill.SPARSE:
				if block < 7:
					return ly == row and lx <= 2                                   # a dash
				return block < 10 and ly == row and lx == 1                        # a dot
			if fill == Fill.CHECKER:
				return (ly == 0 and block > 1) or (ly == 2 and x % 8 == (variant * 2) % 8)
			return ly == 0 or (x % 8 == (4 if (y / 4) % 2 == 1 else 0) and block > 2)   # courses of blocks
		2:                # ICE SPIRES: shards, everything on the slant
			if fill == Fill.SPARSE:
				if block < 7:
					return lx + ly == 3 and lx >= 1 and lx <= 2                    # a slanted pair
				return block < 10 and ly == row and lx == 2
			if fill == Fill.CHECKER:
				return (2 * x + y) % 4 == 0 and block > 0                          # steep strokes
			return (x + y) % 8 == 0 or posmod(x - y, 8) == 0                       # facets
		3:                # MUSHROOM FOREST: spores and scales, everything round
			if fill == Fill.SPARSE:
				if block < 5:
					return (lx == 1 and (ly == 0 or ly == 2)) or (ly == 1 and (lx == 0 or lx == 2))   # a ring
				return block < 9 and lx == 1 and ly == 1
			if fill == Fill.CHECKER:
				return y % 2 == 0 and (x + (y / 2) % 2 * 2) % 4 == 0 and block > 0      # staggered dots
			var cx := (x + (y / 4) % 2 * 4) % 8
			return (ly == 0 and cx >= 2 and cx <= 5) or (ly == 1 and (cx == 1 or cx == 6)) or (ly >= 2 and (cx == 0 or cx == 7))   # scales
	# the seam: everything stood on end
	if fill == Fill.SPARSE:
		if block < 8:
			return lx == 1 + row % 2 and ly <= 2
		return block < 11 and lx == 1 and ly == row
	if fill == Fill.CHECKER:
		return lx == 0 and (block > 1 or ly == 0)
	return x % 2 == 0 and not (block == 0 and ly == 3)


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
		Decor.STALACTITE:        # hangs from the ceiling: a short spike and a nub
			px = [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(5, 1), Vector2i(7, 1), Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4),
				Vector2i(11, 0), Vector2i(12, 0), Vector2i(11, 1), Vector2i(11, 2)]
		Decor.STALACTITE_LONG:
			px = [Vector2i(6, 0), Vector2i(7, 0), Vector2i(8, 0), Vector2i(9, 0), Vector2i(6, 1), Vector2i(9, 1), Vector2i(6, 2), Vector2i(9, 2),
				Vector2i(7, 3), Vector2i(8, 3), Vector2i(7, 4), Vector2i(8, 4), Vector2i(7, 5), Vector2i(8, 5), Vector2i(7, 6), Vector2i(7, 7),
				Vector2i(7, 8), Vector2i(7, 9), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2)]
		Decor.STALAGMITE:        # rises from the floor
			px = [Vector2i(6, 15), Vector2i(7, 15), Vector2i(8, 15), Vector2i(9, 15), Vector2i(6, 14), Vector2i(9, 14), Vector2i(7, 13), Vector2i(8, 13),
				Vector2i(7, 12), Vector2i(8, 12), Vector2i(7, 11), Vector2i(7, 10), Vector2i(7, 9), Vector2i(12, 15), Vector2i(12, 14), Vector2i(12, 13)]
		Decor.MUSHROOM:
			px = [Vector2i(7, 15), Vector2i(7, 14), Vector2i(7, 13), Vector2i(5, 12), Vector2i(6, 12), Vector2i(7, 12), Vector2i(8, 12), Vector2i(9, 12),
				Vector2i(5, 11), Vector2i(9, 11), Vector2i(6, 10), Vector2i(7, 10), Vector2i(8, 10), Vector2i(12, 15), Vector2i(12, 14),
				Vector2i(11, 13), Vector2i(12, 13), Vector2i(13, 13)]
	for p in px:
		img.set_pixel(at.x + p.x, at.y + p.y, c)
