class_name BackgroundBuilder
## Code-drawn sky: outline ridgelines with dithered right-hand faces, and single-pixel stars.
## Every image tiles horizontally (stars tile both ways).


## A jagged skyline `width` px wide that wraps. Heights are measured up from the image bottom.
static func ridge(width: int, height: int, rng_seed: int, peak_min: int, peak_max: int, valley_max: int,
		step_min: int, step_max: int, line: Color, dim: Color, bg: Color) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	# Control points alternate valley, peak, valley... and close back onto the first one.
	var xs: PackedInt32Array = []
	var hs: PackedInt32Array = []
	var x := 0
	var peak := false
	while x < width - step_min:
		xs.append(x)
		hs.append(rng.randi_range(peak_min, peak_max) if peak else rng.randi_range(3, valley_max))
		peak = not peak
		x += rng.randi_range(step_min, step_max)
	if xs.size() % 2 == 1:
		xs.remove_at(xs.size() - 1)
		hs.remove_at(hs.size() - 1)
	xs.append(width)
	hs.append(hs[0])
	var top: PackedInt32Array = []
	var base: PackedInt32Array = []
	var falling: PackedByteArray = []
	top.resize(width)
	base.resize(width)
	falling.resize(width)
	for i in xs.size() - 1:
		for cx in range(xs[i], xs[i + 1]):
			var f := float(cx - xs[i]) / (xs[i + 1] - xs[i])
			top[cx] = height - 1 - roundi(lerpf(hs[i], hs[i + 1], f))
			base[cx] = height - 1 - mini(hs[i], hs[i + 1])
			falling[cx] = 1 if hs[i + 1] < hs[i] else 0
	var img := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for cx in width:
		var y0 := top[cx]
		var prev := top[posmod(cx - 1, width)]
		for y in range(y0, height):                      # opaque body, so nearer layers hide farther ones
			img.set_pixel(cx, y, bg)
		if falling[cx] == 1 and cx % 2 == 0:             # dithered right-hand face
			for y in range(y0 + 2, base[cx] + 1):
				if y % 2 == 0:
					img.set_pixel(cx, y, dim)
		# 1 px outline, joined to the previous column
		if y0 < prev:
			for y in range(y0, prev):
				img.set_pixel(cx, y, line)
		elif y0 > prev:
			for y in range(prev + 1, y0 + 1):
				img.set_pixel(cx, y, line)
		else:
			img.set_pixel(cx, y0, line)
	return img


## The skylines of the looks after the first (tech spec M5 section 3): the same outline
## style as ridge(), which stays the mountains', in another shape. Wraps as ridge() does.
## `tall_min`..`tall_max` is how high the shapes stand and `low_max` the ground between.
enum Shape { PEAKS, MESAS, SPIRES, CAPS }

static func skyline(shape: int, width: int, height: int, rng_seed: int, tall_min: int, tall_max: int, low_max: int,
		line: Color, dim: Color, bg: Color) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var m := _Mask.new(width, height)
	# low ground between the shapes, rolling
	var x := 0
	var h0 := rng.randi_range(3, low_max)
	var from := h0
	while x < width:
		var run := mini(rng.randi_range(30, 80), width - x)
		var to := rng.randi_range(3, low_max) if x + run < width else h0
		for i in run:
			m.span(x + i, 0, roundi(lerpf(from, to, float(i) / run)), 0)
		from = to
		x += run
	x = rng.randi_range(4, 30)
	match shape:
		Shape.MESAS:              # flat tops, sides stepped in twice, strata across the body
			while true:
				var w := rng.randi_range(46, 120)
				if x + w + 12 > width:
					break
				var top := rng.randi_range(tall_min, tall_max)
				var step := rng.randi_range(4, 9)
				for i in w:
					var e := mini(i, w - 1 - i)
					var h := top if e >= step * 2 else (roundi(top * 0.78) if e >= step else roundi(top * 0.5))
					m.span(x + i, 0, h, 1 if i >= w - step * 2 else 0)
					if i < w - step * 2:
						for layer in range(top - 7, low_max, -11):
							if (x + i) % 5 != 4 and layer < h - 2:
								m.mark(x + i, layer, 2)
				x += w + rng.randi_range(18, 70)
		Shape.SPIRES:             # thin needles, alone or in twos and threes
			while x + 60 < width:
				var tall := rng.randi_range(tall_min, tall_max)
				for n in rng.randi_range(1, 3):
					var b := rng.randi_range(7, 15)
					var apex := rng.randi_range(b / 3, b * 2 / 3)
					for i in b:
						var f := float(i) / maxi(apex, 1) if i < apex else float(b - 1 - i) / maxi(b - 1 - apex, 1)
						m.span(x + i, 0, low_max / 2 + roundi(tall * f), 1 if i > apex else 0)
					x += b - 2
					tall = roundi(tall * rng.randf_range(0.45, 0.8))
				x += rng.randi_range(12, 48)
		Shape.CAPS:               # a stem and a domed cap wider than it
			while true:
				var tall := rng.randi_range(tall_min, tall_max)
				var rx := rng.randi_range(maxi(8, tall / 4), maxi(11, tall / 2))
				if x + rx * 2 + 8 > width:
					break
				var ry := maxi(5, roundi(rx * 0.55))
				var under := tall - ry                      # the cap's underside
				var stem := rng.randi_range(3, 6)
				for i in stem:
					m.span(x + rx - stem / 2 + i, 0, under, 1 if i >= stem - 1 and stem > 3 else 0)
				for dx in range(-rx, rx + 1):
					var dome := ry * sqrt(1.0 - float(dx * dx) / (rx * rx))
					m.span(x + rx + dx, under - 3, under + maxi(roundi(dome), 1), 1 if dx > rx / 4 else 0)
				x += rx * 2 + rng.randi_range(5, 30)
	return m.image(line, dim, bg)


## A picture built as a mask and outlined: solid cells, some marked for shading.
class _Mask extends RefCounted:
	var w: int
	var h: int
	var solid := PackedByteArray()
	var shade := PackedByteArray()

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		solid.resize(w * h)
		shade.resize(w * h)

	## Column x (wrapped) made solid from `low` to `high` px above the bottom.
	func span(x: int, low: int, high: int, mark_as: int) -> void:
		var cx := posmod(x, w)
		for up in range(maxi(low, 0), mini(high, h - 1) + 1):
			var i := (h - 1 - up) * w + cx
			solid[i] = 1
			shade[i] = mark_as

	func mark(x: int, up: int, mark_as: int) -> void:
		if up >= 0 and up < h:
			shade[(h - 1 - up) * w + posmod(x, w)] = mark_as

	func _open(x: int, y: int) -> bool:
		if y < 0:
			return true
		if y >= h:
			return false
		return solid[y * w + posmod(x, w)] == 0

	## Opaque where solid: a 1 px line wherever it meets the sky, a sparse dither where
	## shaded (1), `dim` where marked (2).
	func image(line: Color, dim: Color, bg: Color) -> Image:
		var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var i := y * w + x
				if solid[i] == 0:
					continue
				if _open(x, y - 1) or _open(x - 1, y) or _open(x + 1, y) or _open(x, y + 1):
					img.set_pixel(x, y, line)
				elif (shade[i] == 1 and x % 2 == 0 and y % 2 == 0) or shade[i] == 2:
					img.set_pixel(x, y, dim)
				else:
					img.set_pixel(x, y, bg)
		return img


static func stars(size: Vector2i, count: int, rng_seed: int, bright: Color, faint: Color) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for i in count:
		img.set_pixel(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1), bright if i % 5 == 0 else faint)
	return img
