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


static func stars(size: Vector2i, count: int, rng_seed: int, bright: Color, faint: Color) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for i in count:
		img.set_pixel(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1), bright if i % 5 == 0 else faint)
	return img
