class_name HullBuilder
## Draws a ship exterior in the Ship Constructor style: a thick hard outline, an inner frame
## line, panel grid, cockpit glass, doors, portholes, engine bells, thrusters.
##
## A hull spec is a Dictionary:
##   "rows":     the core, one character per 32 px cell (2 x 2 tiles), so a hull can be buried
##               on the tile grid and cut into sections along cell seams (design bible section 6)
##   "shapes":   extra hull sections as polygons, flat [x0, y0, x1, y1, ...] in cell units
##               measured from the core's top-left. They join the core: same outline, frame
##               and panelling. Noses, fins, towers, booms, belly pods.
##   "seams":    true: every extra section's own edge is drawn where it lies inside the
##               hull, so sections that join each other (a fuselage and its wings, on a
##               hull with no core: tools/ship_traced.gd) show where they join. Without
##               it only the core's edge is kept, as it always was.
##   "features": attachments, each {"type": ...}:
##       thruster  {x, y, len}  rear engine pointing left on a nacelle tube `len` cells long
##       bell      {x, y, s}    engine bell hanging down from (x, y); s: its size, 1 if not given
##                                (0.6 for a small ship whose two engines are close together)
##       leg       {x, y, len}  landing leg hanging down from (x, y), `len` cells long (default 0.65)
##       window    {poly}       glass of any shape (cockpits)
##       port      {x, y, s}    porthole centred at (x, y), s px across (default 14)
##       plate     {poly}       a raised plate of any shape: its edge, one thin line (a
##                                hatch cover, a panel set into the hull)
##       grille    {x, y, w, h} a vent of upright bars filling the box whose top-left is
##                                (x, y), w by h cells (an engine pod's intake)
##       cannon    {x, y, r, deg}  weapon: a dome of radius r half-sunk in the hull edge at
##                                 (x, y) with a barrel at `deg` (0 = forward, -90 = up)
## Features stand for components the player bolts onto the outside of a hull (engines,
## turrets...), so they are allowed to crowd and overlap: that is the player's design.
##
## Core cell characters:
##   .  empty            #  hull plate        S  dense panel (cargo, radiator)
##   C  cockpit glass (adjacent C cells merge into one canopy)
##   W  porthole         D  door / airlock    E  hull with an engine bell below
##   A  hull with an antenna on top           L  hull with a landing leg below
##   T  hull with a hazard stripe band
## Wedges, each a cell cut by one straight edge:
##   top edges (hull below the line):    1 rises 45 deg to the right, 2 falls 45 deg;
##                                       q r  a shallow rise over two cells;  u v  a shallow fall
##   bottom edges (hull above the line): 3 belly rising 45 deg to the right, 4 belly falling;
##                                       j k  a shallow rising belly;  m n  a shallow falling belly

const CELL := 32
const PAD := 6
const OUTLINE := 2           # px: the thick outer line
const FRAME_AT := 5          # px in from the edge: the thin inner frame line
const CHAMFER := 9           # px cut off every convex corner of the core

## char -> [is_bottom_edge, y at the cell's left side, y at its right side], y measured down from the cell top.
const WEDGES: Dictionary[String, Array] = {
	"1": [false, 32, 0], "2": [false, 0, 32], "q": [false, 32, 16], "r": [false, 16, 0], "u": [false, 0, 16], "v": [false, 16, 32],
	"3": [true, 32, 0], "4": [true, 0, 32], "j": [true, 32, 16], "k": [true, 16, 0], "m": [true, 0, 16], "n": [true, 16, 32],
}


static func build(spec: Dictionary, line: Color, dim: Color, bg: Color, bright: Color, rng_seed: int) -> Image:
	var rows := PackedStringArray(spec["rows"])
	var cols := rows[0].length()
	var shapes: Array[PackedVector2Array] = []
	for flat: Array in spec.get("shapes", []):
		shapes.append(_poly(flat))
	var features: Array = spec.get("features", [])
	var soft := line.darkened(0.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	# 0. bounds in cell units, then the pixel offset of the core's top-left
	var ext := _extent(rows, shapes, features)
	var lo := ext[0]
	var hi := ext[1]
	var off := Vector2i(PAD, PAD) - Vector2i((lo * CELL).floor())
	var size := Vector2i(((hi - lo) * CELL).ceil()) + Vector2i(PAD, PAD) * 2
	var full := Rect2i(Vector2i.ZERO, size)
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)

	# 1. things that sit behind the hull
	for f: Dictionary in features:
		if f["type"] == "cannon":
			_cannon(img, _at(f, off), float(f["r"]) * CELL, deg_to_rad(float(f.get("deg", -45.0))), line, bg, bright)
		elif f["type"] == "thruster":
			_thruster(img, Vector2i(_at(f, off)), int(float(f["len"]) * CELL), line, dim, bg)

	# 2. silhouette: core cells plus extra sections
	var mask := BitMap.new()
	mask.create(size)
	for r in rows.size():
		for c in cols:
			var ch := rows[r][c]
			if ch == ".":
				continue
			var o := off + Vector2i(c, r) * CELL
			for py in CELL:
				for px in CELL:
					if _in_cell(ch, px, py) and not _chamfered(rows, c, r, ch, px, py):
						mask.set_bit(o.x + px, o.y + py, true)
	var core_inner := _eroded(mask, 1, full)                 # the core alone, for section seams
	var core_mask := _eroded(mask, 0, full)
	for poly in shapes:
		var px_poly := _to_px(poly, off)
		var box := _bounds(px_poly).intersection(full)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), px_poly):
					mask.set_bit(x, y, true)

	# 3. shells: outline band, inner frame line, interior
	var inside_outline := _eroded(mask, OUTLINE, full)
	var frame_outer := _eroded(mask, FRAME_AT, full)
	var interior := _eroded(mask, FRAME_AT + 1, full)
	for y in size.y:
		for x in size.x:
			if not mask.get_bit(x, y):
				continue
			if not inside_outline.get_bit(x, y):
				img.set_pixel(x, y, line)
			elif frame_outer.get_bit(x, y) and not interior.get_bit(x, y):
				img.set_pixel(x, y, soft)
			else:
				img.set_pixel(x, y, bg)

	# 3b. section seams: where an extra section joins the core, the core's edge stays visible
	if not shapes.is_empty():
		for y in size.y:
			for x in size.x:
				if core_mask.get_bit(x, y) and not core_inner.get_bit(x, y) and interior.get_bit(x, y):
					img.set_pixel(x, y, soft)

	# 3c. "seams": each extra section's own edge, where it is inside the hull
	if spec.get("seams", false):
		for poly in shapes:
			var px_poly := _to_px(poly, off)
			var box := _bounds(px_poly).grow(1).intersection(full)
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					if not interior.get_bit(x, y) or not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), px_poly):
						continue
					for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) + d, px_poly):
							img.set_pixel(x, y, soft)
							break

	# 4. panel work inside the frame, on the 32 px lattice across core and extra sections alike
	var c0 := floori(lo.x)
	var r0 := floori(lo.y)
	for r in range(r0, ceili(hi.y)):
		for c in range(c0, ceili(hi.x)):
			var ch := _cell(rows, c, r)
			if WEDGES.has(ch):
				continue
			var o := off + Vector2i(c, r) * CELL
			var core := ch != "."
			if not core and not _dot_ok(interior, o.x + CELL / 2, o.y + CELL / 2):
				# lattice cell mostly outside an extra section: seams only
				_seams(img, interior, o, dim, true, true)
				continue
			_seams(img, interior, o, dim, not core or _plate(rows, c + 1, r) or _cell(rows, c + 1, r) == ".",
					not core or _plate(rows, c, r + 1) or _cell(rows, c, r + 1) == ".")
			if ch == "S":                                    # dense panel
				for py in range(4, CELL - 5):
					for px in range(4, CELL - 5):
						if (px + py) % 2 == 0:
							_dot(img, interior, o.x + px, o.y + py, dim)
				_box(img, interior, Rect2i(o.x + 3, o.y + 3, CELL - 7, CELL - 7), soft, 1)
			elif ch == "T":                                  # hazard stripes across the middle
				for py in range(11, 21):
					for px in CELL:
						_dot(img, interior, o.x + px, o.y + py, soft if (px + py) % 8 < 4 else bg)
				for px in CELL:
					_dot(img, interior, o.x + px, o.y + 10, soft)
					_dot(img, interior, o.x + px, o.y + 21, soft)
			elif ch == "#" or ch == ".":
				var roll := rng.randf()
				if roll < 0.3:                               # sparse dots
					for py in range(6, CELL - 6, 4):
						for px in range(6, CELL - 6, 4):
							_dot(img, interior, o.x + px, o.y + py, dim)
				elif roll < 0.45:                            # vent
					for i in 4:
						for px in range(9, 23):
							_dot(img, interior, o.x + px, o.y + 10 + i * 3, soft)
				elif roll < 0.55:                            # hatch plate
					_box(img, interior, Rect2i(o.x + 8, o.y + 8, 15, 15), soft, 1)
					_dot(img, interior, o.x + 15, o.y + 15, bright)
			_dot(img, interior, o.x + 2, o.y + 2, line)      # rivets
			_dot(img, interior, o.x + CELL - 4, o.y + 2, line)

	# 5. core features
	for r in rows.size():
		var c := 0
		while c < cols:
			var ch := rows[r][c]
			var o := off + Vector2i(c, r) * CELL
			match ch:
				"C":
					var run := c
					while run + 1 < cols and rows[r][run + 1] == "C":
						run += 1
					_glass(img, inside_outline, Rect2i(o.x + 5, o.y + 6, (run - c + 1) * CELL - 10, CELL - 13), line, dim, bg, bright, 4)
					c = run
				"W":
					_glass(img, inside_outline, Rect2i(o.x + 9, o.y + 9, 14, 14), line, dim, bg, bright, 4)
				"D":
					_door(img, inside_outline, o, line, dim, bg, bright)
				"E":
					if not _solid(rows, c, r + 1):
						_engine(img, Vector2i(o.x + CELL / 2, o.y + CELL), line, dim, bg)
				"A":
					if not _solid(rows, c, r - 1):
						_antenna(img, o, line, bright)
				"L":
					if not _solid(rows, c, r + 1):
						_leg(img, Vector2i(o.x + CELL / 2, o.y + CELL), line)
			c += 1

	# 6. attachments in front
	for f: Dictionary in features:
		match f["type"]:
			"bell":
				_engine(img, Vector2i(_at(f, off)), line, dim, bg, float(f.get("s", 1.0)))
			"leg":
				_leg(img, Vector2i(_at(f, off)), line, int(float(f.get("len", 0.65)) * CELL))
			"plate":
				var edge := _to_px(_poly(f["poly"]), off)
				for i in edge.size():
					_line(img, Vector2i(edge[i]), Vector2i(edge[(i + 1) % edge.size()]), soft, 1)
			"grille":
				var g0 := Vector2i(_at(f, off))
				var gs := Vector2i((Vector2(f["w"], f["h"]) * CELL).round())
				for gy in gs.y:
					for gx in range(0, gs.x, 3):
						_dot(img, interior, g0.x + gx, g0.y + gy, soft)
						_dot(img, interior, g0.x + gx + 1, g0.y + gy, dim)
			"port":
				var p := Vector2i(_at(f, off))
				var d: int = f.get("s", 14)
				_glass(img, inside_outline, Rect2i(p.x - d / 2, p.y - d / 2, d, d), line, dim, bg, bright, maxi(4, d / 4))
			"window":
				_window(img, inside_outline, _to_px(_poly(f["poly"]), off), line, dim, bg, bright)
	return img


## Where the core's top-left cell corner lands inside the image build() returns, in pixels.
## Add cell * CELL to it to find any point of the hull.
static func origin_px(spec: Dictionary) -> Vector2i:
	var shapes: Array[PackedVector2Array] = []
	for flat: Array in spec.get("shapes", []):
		shapes.append(_poly(flat))
	var ext := _extent(PackedStringArray(spec["rows"]), shapes, spec.get("features", []))
	return Vector2i(PAD, PAD) - Vector2i((ext[0] * CELL).floor())


## [lo, hi]: everything the hull draws, in cell units from the core's top-left.
static func _extent(rows: PackedStringArray, shapes: Array[PackedVector2Array], features: Array) -> Array[Vector2]:
	var cols := rows[0].length()
	var lo := Vector2.ZERO
	var hi := Vector2(cols, rows.size())
	for r in rows.size():
		assert(rows[r].length() == cols, "hull rows must be the same width")
		if "A" in rows[r]:
			lo.y = minf(lo.y, r - 0.7)
		if "E" in rows[r] or "L" in rows[r]:
			hi.y = maxf(hi.y, r + 1.8)
	for poly in shapes:
		for p in poly:
			lo = lo.min(p)
			hi = hi.max(p)
	for f: Dictionary in features:
		var at := Vector2(f.get("x", 0.0), f.get("y", 0.0))
		match f["type"]:
			"thruster":
				lo = lo.min(Vector2(at.x - float(f["len"]) - 0.5, at.y - 0.5))
				hi = hi.max(at + Vector2(0.0, 0.5))
			"bell":
				hi = hi.max(at + Vector2(0.5, 0.8))              # (a smaller bell is inside this too)
			"leg":
				hi = hi.max(at + Vector2(0.5, float(f.get("len", 0.65)) + 0.15))
			"cannon":
				lo = lo.min(at - Vector2.ONE * (float(f["r"]) * 2.4 + 0.1))
				hi = hi.max(at + Vector2.ONE * (float(f["r"]) * 2.4 + 0.1))
	return [lo, hi]


# --- geometry ---

static func _poly(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


static func _to_px(poly: PackedVector2Array, off: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(p * CELL + Vector2(off))
	return out


static func _bounds(poly: PackedVector2Array) -> Rect2i:
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2i(Vector2i(lo.floor()), Vector2i((hi - lo).ceil()) + Vector2i.ONE)


static func _at(f: Dictionary, off: Vector2i) -> Vector2:
	return Vector2(f["x"], f["y"]) * CELL + Vector2(off)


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


## Convex corners of full core cells are cut at 45 degrees.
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


static func _dot_ok(clip: BitMap, x: int, y: int) -> bool:
	var s := clip.get_size()
	return x >= 0 and y >= 0 and x < s.x and y < s.y and clip.get_bit(x, y)


static func _dot(img: Image, clip: BitMap, x: int, y: int, c: Color) -> void:
	if _dot_ok(clip, x, y):
		img.set_pixel(x, y, c)


static func _seams(img: Image, clip: BitMap, o: Vector2i, c: Color, right: bool, below: bool) -> void:
	for i in CELL:
		if right:
			_dot(img, clip, o.x + CELL - 1, o.y + i, c)
		if below:
			_dot(img, clip, o.x + i, o.y + CELL - 1, c)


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


## A rectangular window: thick frame with cut corners, hatched glass, bright glints.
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


## Glass of any shape: thick frame, hatch, glints.
static func _window(img: Image, clip: BitMap, poly: PackedVector2Array, line: Color, dim: Color, bg: Color, bright: Color) -> void:
	var box := _bounds(poly)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var p := Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(p, poly):
				continue
			var framed := false
			for d: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				framed = framed or not Geometry2D.is_point_in_polygon(p + d, poly)
			_dot(img, clip, x, y, line if framed else (dim if (x + y) % 4 == 0 else bg))
	var g := Vector2i(box.position) + Vector2i(box.size.x / 3, box.size.y / 2 + 2)
	for i in 4:
		if Geometry2D.is_point_in_polygon(Vector2(g.x + i, g.y - i), poly):
			_dot(img, clip, g.x + i, g.y - i, bright)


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


## Engine bell hanging down from `top` (centre x, y of the surface it hangs from).
## `k`: its size (1: the bell every hull has had; smaller for a small ship).
static func _engine(img: Image, top: Vector2i, line: Color, dim: Color, bg: Color, k: float = 1.0) -> void:
	var cx := top.x
	var y0 := top.y
	var neck := int(7 * k)
	var rows := int(16 * k)
	_fill(img, Rect2i(cx - neck, y0, neck * 2, 5), line)     # neck collar
	_fill(img, Rect2i(cx - neck + 2, y0 + 2, neck * 2 - 4, 3), bg)
	for i in rows:                                           # flare
		var half := int(5 * k) + int(i * 0.5)
		var y := y0 + 5 + i
		for x in range(cx - half, cx + half):
			var edge := mini(x - (cx - half), (cx + half - 1) - x)
			_put(img, x, y, line if edge < 2 else (dim if (x + y) % 3 == 0 and i > 3 else bg))
	var rim := int(5 * k) + int((rows - 1) * 0.5) + 2        # 14 at full size
	_fill(img, Rect2i(cx - rim, y0 + 5 + rows, rim * 2, 3), line)        # rim


## Rear thruster: a nacelle tube running left from `at` for `length` px, ending in a bell.
static func _thruster(img: Image, at: Vector2i, length: int, line: Color, dim: Color, bg: Color) -> void:
	var x0 := at.x - length                                  # where the tube ends and the bell starts
	for x in range(x0, at.x + 4):                            # tube
		for dy in range(-6, 7):
			var edge := absi(dy) >= 5
			_put(img, x, at.y + dy, line if edge else (dim if (x - x0) % 8 == 0 else bg))
	_fill(img, Rect2i(x0 - 5, at.y - 7, 5, 14), line)        # collar
	_fill(img, Rect2i(x0 - 3, at.y - 5, 3, 10), bg)
	for i in 16:                                             # flare, opening to the left
		var half := 5 + int(i * 0.5)
		var x := x0 - 5 - i
		for y in range(at.y - half, at.y + half):
			var edge := mini(y - (at.y - half), (at.y + half - 1) - y)
			_put(img, x, y, line if edge < 2 else (dim if (x + y) % 3 == 0 and i > 3 else bg))
	_fill(img, Rect2i(x0 - 24, at.y - 14, 3, 28), line)      # rim


## Laser cannon: a dome (drawn behind the hull, so only the bulge shows) and a barrel.
static func _cannon(img: Image, at: Vector2, radius: float, angle: float, line: Color, bg: Color, bright: Color) -> void:
	var r := ceili(radius) + 2
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := Vector2(x, y).length()
			if d <= radius:
				_put(img, int(at.x) + x, int(at.y) + y, line if d > radius - 2.0 else bg)
	var dir := Vector2.from_angle(angle)
	var a := Vector2i(at + dir * (radius - 2.0))
	var b := Vector2i(at + dir * radius * 2.2)
	_line(img, a, b, line, 2)
	_fill(img, Rect2i(b.x, b.y, 2, 2), bright)                # muzzle
	var side := Vector2(-dir.y, dir.x) * 3.0                  # muzzle brake
	var m := at + dir * radius * 1.7
	_line(img, Vector2i(m - side), Vector2i(m + side), line, 1)


static func _antenna(img: Image, o: Vector2i, line: Color, bright: Color) -> void:
	var x := o.x + CELL / 2
	_line(img, Vector2i(x, o.y - 1), Vector2i(x, o.y - 16), line, 2)
	_line(img, Vector2i(x - 5, o.y - 12), Vector2i(x + 6, o.y - 12), line, 1)
	_line(img, Vector2i(x - 3, o.y - 8), Vector2i(x + 4, o.y - 8), line, 1)
	_fill(img, Rect2i(x, o.y - 19, 2, 2), bright)


static func _leg(img: Image, top: Vector2i, line: Color, length: int = 21) -> void:
	_line(img, top, Vector2i(top.x - 6, top.y + length - 1), line, 2)
	_line(img, Vector2i(top.x + 6, top.y), Vector2i(top.x - 3, top.y + mini(12, length / 2)), line, 1)
	_fill(img, Rect2i(top.x - 14, top.y + length, 18, 3), line)
