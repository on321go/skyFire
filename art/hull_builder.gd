class_name HullBuilder
## Draws a ship exterior from a grid of cells, in the Ship Constructor style: a thick hard
## outline, an inner frame line, panel grid, cockpit glass, doors, portholes and engine bells.
##
## A hull is rows of characters, one per 32 px cell (2 x 2 tiles), so a hull can later be
## buried on the tile grid and cut into sections along cell seams (design bible section 6).
##   .  empty            #  hull plate        S  dense panel (cargo, radiator)
##   C  cockpit glass (adjacent C cells merge into one canopy)
##   W  porthole         D  door / airlock    E  hull with an engine bell below
##   A  hull with an antenna on top           L  hull with a landing leg below
##   T  hull with a hazard stripe band
## Wedges shape the silhouette. Each is a cell cut by one straight edge:
##   top edges (hull below the line):    1 rises 45 deg to the right, 2 falls 45 deg;
##                                       q r  a shallow rise over two cells;  u v  a shallow fall
##   bottom edges (hull above the line): 3 belly rising 45 deg to the right, 4 belly falling;
##                                       j k  a shallow rising belly;  m n  a shallow falling belly
## A needle nose is "uv" over "jk"; a tail fin is "2" on top of the rear cell.

const CELL := 32
const PAD_SIDE := 8
const PAD_TOP := 22
const PAD_BOTTOM := 30
const OUTLINE := 2           # px: the thick outer line
const FRAME_AT := 5          # px in from the edge: the thin inner frame line
const CHAMFER := 9           # px cut off every convex corner

## char -> [is_bottom_edge, y at the cell's left side, y at its right side], y measured down from the cell top.
const WEDGES: Dictionary[String, Array] = {
	"1": [false, 32, 0], "2": [false, 0, 32], "q": [false, 32, 16], "r": [false, 16, 0], "u": [false, 0, 16], "v": [false, 16, 32],
	"3": [true, 32, 0], "4": [true, 0, 32], "j": [true, 32, 16], "k": [true, 16, 0], "m": [true, 0, 16], "n": [true, 16, 32],
}


static func size_of(rows: PackedStringArray) -> Vector2i:
	return Vector2i(rows[0].length() * CELL + PAD_SIDE * 2, rows.size() * CELL + PAD_TOP + PAD_BOTTOM)


## The y of the hull's bottom edge inside the image (where it would rest on the ground).
static func keel_y(rows: PackedStringArray) -> int:
	return PAD_TOP + rows.size() * CELL


static func build(rows: PackedStringArray, line: Color, dim: Color, bg: Color, bright: Color, rng_seed: int) -> Image:
	var cols := rows[0].length()
	var size := size_of(rows)
	var full := Rect2i(Vector2i.ZERO, size)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	# 1. silhouette
	var mask := BitMap.new()
	mask.create(size)
	for r in rows.size():
		assert(rows[r].length() == cols, "hull rows must be the same width")
		for c in cols:
			var ch := rows[r][c]
			if ch == ".":
				continue
			var o := _origin(c, r)
			for py in CELL:
				for px in CELL:
					if _in_cell(ch, px, py) and not _chamfered(rows, c, r, ch, px, py):
						mask.set_bit(o.x + px, o.y + py, true)

	# 2. shells: outline band, inner frame line, interior
	var inside_outline := _eroded(mask, OUTLINE, full)
	var frame_outer := _eroded(mask, FRAME_AT, full)
	var interior := _eroded(mask, FRAME_AT + 1, full)

	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			if not mask.get_bit(x, y):
				continue
			if not inside_outline.get_bit(x, y):
				img.set_pixel(x, y, line)
			elif frame_outer.get_bit(x, y) and not interior.get_bit(x, y):
				img.set_pixel(x, y, line.darkened(0.2))
			else:
				img.set_pixel(x, y, bg)

	# 3. panel work inside the frame
	for r in rows.size():
		for c in cols:
			var ch := rows[r][c]
			if ch == "." or WEDGES.has(ch):
				continue
			var o := _origin(c, r)
			if _plate(rows, c + 1, r):                       # seam to the right
				for py in CELL:
					_dot(img, interior, o.x + CELL - 1, o.y + py, dim)
			if _plate(rows, c, r + 1):                       # seam below
				for px in CELL:
					_dot(img, interior, o.x + px, o.y + CELL - 1, dim)
			if ch == "S":                                    # dense panel
				for py in range(4, CELL - 5):
					for px in range(4, CELL - 5):
						if (px + py) % 2 == 0:
							_dot(img, interior, o.x + px, o.y + py, dim)
				_box(img, interior, Rect2i(o.x + 3, o.y + 3, CELL - 7, CELL - 7), line.darkened(0.2), 1)
			elif ch == "T":                                  # hazard stripes across the middle
				for py in range(11, 21):
					for px in CELL:
						_dot(img, interior, o.x + px, o.y + py, line.darkened(0.2) if (px + py) % 8 < 4 else bg)
				for px in CELL:
					_dot(img, interior, o.x + px, o.y + 10, line.darkened(0.2))
					_dot(img, interior, o.x + px, o.y + 21, line.darkened(0.2))
			elif ch == "#":
				var roll := rng.randf()
				if roll < 0.3:                               # sparse dots
					for py in range(6, CELL - 6, 4):
						for px in range(6, CELL - 6, 4):
							_dot(img, interior, o.x + px, o.y + py, dim)
				elif roll < 0.45:                            # vent
					for i in 4:
						for px in range(9, 23):
							_dot(img, interior, o.x + px, o.y + 10 + i * 3, line.darkened(0.2))
				elif roll < 0.55:                            # hatch plate
					_box(img, interior, Rect2i(o.x + 8, o.y + 8, 15, 15), line.darkened(0.2), 1)
					_dot(img, interior, o.x + 15, o.y + 15, bright)
			_dot(img, interior, o.x + 2, o.y + 2, line)      # rivets
			_dot(img, interior, o.x + CELL - 4, o.y + 2, line)

	# 4. features
	for r in rows.size():
		var c := 0
		while c < cols:
			var ch := rows[r][c]
			var o := _origin(c, r)
			match ch:
				"C":
					var run := c
					while run + 1 < cols and rows[r][run + 1] == "C":
						run += 1
					_glass(img, mask, Rect2i(o.x + 5, o.y + 6, (run - c + 1) * CELL - 10, CELL - 13), line, dim, bg, bright, 4)
					c = run
				"W":
					_glass(img, mask, Rect2i(o.x + 9, o.y + 9, 14, 14), line, dim, bg, bright, 4)
				"D":
					_door(img, mask, o, line, dim, bg, bright)
				"E":
					if not _solid(rows, c, r + 1):
						_engine(img, o, line, dim, bg)
				"A":
					if not _solid(rows, c, r - 1):
						_antenna(img, o, line, bright)
				"L":
					if not _solid(rows, c, r + 1):
						_leg(img, o, line)
			c += 1
	return img


# --- geometry ---

static func _origin(c: int, r: int) -> Vector2i:
	return Vector2i(PAD_SIDE + c * CELL, PAD_TOP + r * CELL)


static func _cell(rows: PackedStringArray, c: int, r: int) -> String:
	if r < 0 or r >= rows.size() or c < 0 or c >= rows[0].length():
		return "."
	return rows[r][c]


static func _solid(rows: PackedStringArray, c: int, r: int) -> bool:
	return _cell(rows, c, r) != "."


static func _plate(rows: PackedStringArray, c: int, r: int) -> bool:
	var ch := _cell(rows, c, r)
	return ch != "." and not WEDGES.has(ch)


static func _in_cell(ch: String, px: int, py: int) -> bool:
	if not WEDGES.has(ch):
		return true
	var w := WEDGES[ch]
	var edge: float = lerpf(w[1], w[2], (px + 0.5) / CELL)
	return py + 0.5 <= edge if w[0] else py + 0.5 >= edge


## Convex corners of full cells are cut at 45 degrees.
static func _chamfered(rows: PackedStringArray, c: int, r: int, ch: String, px: int, py: int) -> bool:
	if WEDGES.has(ch):
		return false
	var last := CELL - 1
	var up := _solid(rows, c, r - 1)
	var down := _solid(rows, c, r + 1)
	var left := _solid(rows, c - 1, r)
	var right := _solid(rows, c + 1, r)
	if not up and not left and px + py < CHAMFER:
		return true
	if not up and not right and (last - px) + py < CHAMFER:
		return true
	if not down and not left and px + (last - py) < CHAMFER:
		return true
	if not down and not right and (last - px) + (last - py) < CHAMFER:
		return true
	return false


static func _eroded(mask: BitMap, px: int, rect: Rect2i) -> BitMap:
	var out := BitMap.new()
	out.create(mask.get_size())
	for y in rect.size.y:
		for x in rect.size.x:
			if mask.get_bit(x, y):
				out.set_bit(x, y, true)
	out.grow_mask(-px, rect)
	return out


# --- drawing helpers (all clip to the image; `clip` keeps detail inside a shell) ---

static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _dot(img: Image, clip: BitMap, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and clip.get_bit(x, y):
		img.set_pixel(x, y, c)


static func _box(img: Image, clip: BitMap, r: Rect2i, c: Color, th: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x - r.position.x < th or r.end.x - 1 - x < th or y - r.position.y < th or r.end.y - 1 - y < th:
				_dot(img, clip, x, y, c)


static func _fill(img: Image, r: Rect2i, c: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_put(img, x, y, c)


static func _line(img: Image, a: Vector2i, b: Vector2i, c: Color, th: int) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / maxi(steps, 1)).round()
		for oy in th:
			for ox in th:
				_put(img, int(p.x) + ox, int(p.y) + oy, c)


## A window: thick frame with cut corners, hatched glass, two bright glints.
static func _glass(img: Image, clip: BitMap, r: Rect2i, line: Color, dim: Color, bg: Color, bright: Color, cut: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var lx := x - r.position.x
			var ly := y - r.position.y
			var rx := r.size.x - 1 - lx
			var ry := r.size.y - 1 - ly
			var corner := mini(mini(lx + ly, rx + ly), mini(lx + ry, rx + ry))
			if corner < cut:
				continue
			var edge := mini(mini(lx, rx), mini(ly, ry))
			if edge < 2 or corner < cut + 2:
				_dot(img, clip, x, y, line)
			elif (x + y) % 4 == 0:
				_dot(img, clip, x, y, dim)
			else:
				_dot(img, clip, x, y, bg)
	for i in 4:                                              # glints
		_dot(img, clip, r.position.x + 6 + i, r.position.y + 9 - i, bright)
		if r.size.x > 30:
			_dot(img, clip, r.position.x + 12 + i, r.position.y + 11 - i, bright)


static func _door(img: Image, clip: BitMap, o: Vector2i, line: Color, dim: Color, bg: Color, bright: Color) -> void:
	var r := Rect2i(o.x + 8, o.y + 5, 16, CELL - 8)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var lx := x - r.position.x
			var ly := y - r.position.y
			var rx := r.size.x - 1 - lx
			if mini(lx, rx) + ly < 3:                        # cut top corners
				continue
			if lx < 2 or rx < 2 or ly < 2 or mini(lx, rx) + ly < 5:
				_dot(img, clip, x, y, line)
			elif lx == 7 or lx == 8:
				_dot(img, clip, x, y, dim)                   # centre seam
			else:
				_dot(img, clip, x, y, bg)
	_dot(img, clip, o.x + 12, o.y + 18, line)                # handles
	_dot(img, clip, o.x + 19, o.y + 18, line)
	_dot(img, clip, o.x + 15, o.y + 2, bright)               # status light
	_dot(img, clip, o.x + 16, o.y + 2, bright)


## Engine bell hanging below the cell: neck, flared nozzle, rim.
static func _engine(img: Image, o: Vector2i, line: Color, dim: Color, bg: Color) -> void:
	var cx := o.x + CELL / 2
	var y0 := o.y + CELL
	_fill(img, Rect2i(cx - 7, y0, 14, 5), line)              # neck collar
	_fill(img, Rect2i(cx - 5, y0 + 2, 10, 3), bg)
	for i in 16:                                             # flare
		var half := 5 + int(i * 0.5)
		var y := y0 + 5 + i
		for x in range(cx - half, cx + half):
			var edge := mini(x - (cx - half), (cx + half - 1) - x)
			_put(img, x, y, line if edge < 2 else (dim if (x + y) % 3 == 0 and i > 3 else bg))
	_fill(img, Rect2i(cx - 14, y0 + 21, 28, 3), line)        # rim


static func _antenna(img: Image, o: Vector2i, line: Color, bright: Color) -> void:
	var x := o.x + CELL / 2
	_line(img, Vector2i(x, o.y - 1), Vector2i(x, o.y - 16), line, 2)
	_line(img, Vector2i(x - 5, o.y - 12), Vector2i(x + 6, o.y - 12), line, 1)
	_line(img, Vector2i(x - 3, o.y - 8), Vector2i(x + 4, o.y - 8), line, 1)
	_fill(img, Rect2i(x, o.y - 19, 2, 2), bright)


static func _leg(img: Image, o: Vector2i, line: Color) -> void:
	var x := o.x + CELL / 2
	var y := o.y + CELL
	_line(img, Vector2i(x, y), Vector2i(x - 6, y + 20), line, 2)
	_line(img, Vector2i(x + 6, y), Vector2i(x - 4, y + 12), line, 1)
	_fill(img, Rect2i(x - 14, y + 21, 18, 3), line)
