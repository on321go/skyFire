class_name PlanetView extends Node2D
## What the planet looks like from the ship (tech spec M2, section 6). Build step 4 version:
## the strip view only. The round view and the cross-fade arrive in build step 6.
## Redrawn every frame for whatever the current camera shows.
##
## Back to front: stars; the air (a blue haze, thickest at the ground, gone at
## FlightDef.atmo_height, with a pale band at its top edge: above that band is space); two
## mountain ridgelines on the horizon; clouds at fixed heights; [the ship]; a few clouds in
## front; the ground with the launch pad and its flame trench.
## The ridges, clouds and haze are there to show speed and height (Joey, 2026-11-16).

const PAD_HALF := 128.0        # px: half the launch pad's width
const PAD_DEEP := 7.0
## The flame trench: a pit in the pad under the engine bells, so the flame has somewhere to
## go and can be seen while the ship stands on the pad. x from the pad's middle, y downward.
const TRENCH := Rect2(-68.0, 0.0, 132.0, 56.0)
const STAR_DRIFT := 0.25       # stars slide past at a quarter of the ship's speed: they are far away
## Ridgelines: [texture id, drawn at this many times its size, slides sideways at this share
## of the ship's speed, sinks at this share of the ship's climb]. Sinking slower than the
## ground is what makes them seem to stand up behind it as the ship leaves.
const RIDGES: Array[Array] = [[ArtProvider.BG_FAR, 3.0, 0.3, 0.8], [ArtProvider.BG_NEAR, 2.0, 0.6, 0.92]]
const VIEW_Y_ON_PAD := -200.0  # px: about where the camera's middle is while the ship stands on the pad
const HAZE := 0.6              # how strongly the air tints the sky at the ground
const EDGE_BAND := 60.0        # px: the pale band at the top of the air
## A moon: so far away it hardly moves, which is what makes everything else look near.
const MOON_DRIFT := 0.06
const MOON_AT := Vector2(150.0, -85.0)       # screen px from the middle of the view, while on the pad
const MOON_R := 64.0
## Clouds. Bands of sky, each with one slot every `cell` px along the ring:
## [lowest, highest (px above the ground), cell, chance a slot has a cloud, scale, kind,
##  drift, share drawn in front of the ship]. Drift 1 means fixed in the world: those pass at
## the ship's true speed and mark its height. Lower drift is a distant layer.
enum Kind { PUFF, TOWER, STREAK }
const CLOUD_BANDS: Array[Array] = [
	[200.0, 1500.0, 304.0, 0.55, 0.5, Kind.PUFF, 0.45, 0.0],        # far, small and faint
	[230.0, 360.0, 608.0, 0.85, 1.0, Kind.PUFF, 1.0, 0.3],
	[470.0, 780.0, 608.0, 0.8, 1.35, Kind.PUFF, 1.0, 0.4],
	[850.0, 1350.0, 1216.0, 0.9, 2.0, Kind.TOWER, 1.0, 0.5],        # big stacked ones to fly through
	[1300.0, 1750.0, 608.0, 0.5, 0.9, Kind.PUFF, 1.0, 0.3],
	[1700.0, 2250.0, 608.0, 0.8, 1.5, Kind.STREAK, 1.0, 0.4],       # thin, high streaks
	[2300.0, 2700.0, 1216.0, 0.75, 2.4, Kind.STREAK, 1.0, 0.2],
]
const CLOUD_SHAPES: Array[int] = [6, 4, 4]   # how many different pictures of each kind

var def: FlightDef

var _dither: ImageTexture
var _cloud_tex: Array[Array] = []  # per kind, its pictures
var _clouds: Array[Array] = []     # per band, per slot: [] or [x in the slot, height, shape, front]
var _front := Node2D.new()     # the ground: drawn over the ship's flames, which stop at it


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var t := Game.t
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(t.color_bg)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(5, 5)]:
		img.set_pixelv(p, t.color_dim)
	_dither = ImageTexture.create_from_image(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var fill := t.color_bg.lerp(t.color_dim, 0.45)
	for kind in CLOUD_SHAPES.size():
		var pics: Array = []
		for i in CLOUD_SHAPES[kind]:
			var pic: Image
			match kind:
				Kind.PUFF:
					pic = _cloud_image(rng, rng.randi_range(120, 300), rng.randi_range(40, 72), 1, fill, t.color_line)
				Kind.TOWER:
					pic = _cloud_image(rng, rng.randi_range(200, 320), rng.randi_range(96, 140), rng.randi_range(2, 3), fill, t.color_line)
				_:
					pic = _streak_image(rng, rng.randi_range(240, 420), t.color_line)
			pics.append(ImageTexture.create_from_image(pic))
		_cloud_tex.append(pics)
	for band in CLOUD_BANDS:
		var slots: Array = []
		var cell: float = band[2]
		for i in roundi(def.ring_px / cell):
			slots.append([rng.randf() * cell * 0.6, rng.randf_range(band[0], band[1]), rng.randi() % CLOUD_SHAPES[band[5]],
					rng.randf() < float(band[7])] if rng.randf() < float(band[3]) else [])
		_clouds.append(slots)
	_front.z_index = 1
	_front.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_front.draw.connect(_draw_ground)
	add_child(_front)


func _process(_delta: float) -> void:
	queue_redraw()
	_front.queue_redraw()


## What is on screen this frame, in world space, with a margin. Taken from the transform the
## frame is actually drawn with, and never rounded: everything that drifts (moon, stars,
## ridges, far clouds) is placed from this rectangle's middle, and a middle rounded to whole
## pixels made those things shiver by a pixel every frame at speed, which showed as a blurred,
## doubled moon in space (Joey, 2026-11-16).
func _view() -> Rect2:
	var size := get_viewport_rect().size
	var to_world := get_viewport().canvas_transform.affine_inverse()
	return Rect2(to_world * Vector2.ZERO, to_world.basis_xform(size)).grow(16.0)


func _draw() -> void:
	var view := _view()
	if view.position.y >= 0.0:
		return
	var t := Game.t
	var sky := Rect2(view.position, Vector2(view.size.x, minf(view.end.y, 0.0) - view.position.y))
	draw_texture_rect_region(ArtProvider.texture(ArtProvider.BG_STARS), sky, Rect2(sky.position * STAR_DRIFT, sky.size))
	var cam := view.get_center()
	_draw_moon(cam + MOON_AT * (view.size.y - 32.0) / get_viewport_rect().size.y - (cam - Vector2(0.0, VIEW_Y_ON_PAD)) * MOON_DRIFT)
	# The air: thick and blue at the ground, thinning to nothing, with a pale band at its top edge.
	var top := -def.atmo_height
	var air := Color(t.color_dim, HAZE)
	_band(view, 0.0, top * 0.45, air, Color(t.color_dim, HAZE * 0.3))
	_band(view, top * 0.45, top, Color(t.color_dim, HAZE * 0.3), Color(t.color_line, 0.16))
	_band(view, top, top - EDGE_BAND, Color(t.color_line, 0.16), Color(t.color_line, 0.0))
	draw_rect(Rect2(view.position.x, top - 1.0, view.size.x, 2.0), Color(t.color_line, 0.35))
	_draw_clouds(self, view, 0, false)                   # the far layer, behind the mountains
	# Ridgelines on the horizon, the far one first. Each stands on a solid body down to the ground.
	var climbed := maxf(VIEW_Y_ON_PAD - cam.y, 0.0)
	for ridge in RIDGES:
		var tex := ArtProvider.texture(ridge[0])
		var s: float = ridge[1]
		var lift := climbed * (1.0 - float(ridge[3]))
		var dst := Rect2(view.position.x, -lift - tex.get_height() * s, view.size.x, tex.get_height() * s)
		if dst.position.y < view.end.y:
			draw_texture_rect_region(tex, dst, Rect2((view.position.x - cam.x * (1.0 - float(ridge[2]))) / s, 0.0, view.size.x / s, tex.get_height()))
			draw_rect(Rect2(view.position.x, -lift, view.size.x, lift), t.color_bg)
	for b in range(1, CLOUD_BANDS.size()):
		_draw_clouds(self, view, b, false)


## A strip of sky right across the view from height y0 to y1, shading from one colour to the other.
func _band(view: Rect2, y0: float, y1: float, c0: Color, c1: Color) -> void:
	var l := view.position.x
	var r := view.end.x
	draw_polygon(PackedVector2Array([Vector2(l, y0), Vector2(r, y0), Vector2(r, y1), Vector2(l, y1)]), PackedColorArray([c0, c0, c1, c1]))


func _draw_moon(at: Vector2) -> void:
	var t := Game.t
	draw_circle(at, MOON_R, t.color_bg.lerp(t.color_dim, 0.55))
	draw_arc(at, MOON_R, 0.0, TAU, 48, t.color_line, 2.0)
	for c: Vector3 in [Vector3(-0.35, -0.3, 0.2), Vector3(0.3, 0.15, 0.28), Vector3(-0.15, 0.5, 0.12), Vector3(0.45, -0.5, 0.1)]:
		draw_arc(at + Vector2(c.x, c.y) * MOON_R, c.z * MOON_R, 0.0, TAU, 20, t.color_dim.lightened(0.15), 1.5)


## The clouds of one band that are in view, either the ones behind the ship or the ones in front.
func _draw_clouds(on: Node2D, view: Rect2, b: int, front: bool) -> void:
	var band := CLOUD_BANDS[b]
	var cell: float = band[2]
	var s: float = band[4]
	var drift: float = band[6]
	# A distant band slides along with the camera, sideways only: its clouds keep their heights.
	var shift := Vector2(view.get_center().x * (1.0 - drift), 0.0)
	var tint := Color(1.0, 1.0, 1.0, 0.5) if front else (Color(1.0, 1.0, 1.0, 0.45) if drift < 1.0 else Color.WHITE)
	var slots: Array = _clouds[b]
	for slot in range(floori((view.position.x - shift.x) / cell) - 1, floori((view.end.x - shift.x) / cell) + 1):
		var c: Array = slots[posmod(slot, slots.size())]
		if c.is_empty() or c[3] != front:
			continue
		var tex: ImageTexture = _cloud_tex[band[5]][c[2]]
		var size := Vector2(tex.get_size()) * s
		var at := Vector2(slot * cell + float(c[0]), -float(c[1]) - size.y) + shift
		if at.y < view.end.y and at.y + size.y > view.position.y:
			on.draw_texture_rect(tex, Rect2(at, size), false, tint)


## One outline cloud: rows of overlapping puffs on a flat base. More than one tier stacks
## narrower rows on top, for a tall cloud.
func _cloud_image(rng: RandomNumberGenerator, w: int, h: int, tiers: int, fill: Color, line: Color) -> Image:
	var mask := BitMap.new()
	mask.create(Vector2i(w, h))
	var tier_h := h / float(tiers)
	var centre := w * rng.randf_range(0.4, 0.6)
	for tier in tiers:
		var base := h - 3 - int(tier * tier_h * 0.8)
		var half := w * 0.5 * (1.0 - 0.3 * tier)             # each tier is narrower than the one below
		var x := centre - half
		var end := centre + half
		while x < end:
			var r := minf(rng.randf_range(tier_h * 0.3, tier_h * 0.52), base * 0.5)
			# lower puffs toward the ends, so the cloud tapers
			var edge := minf(x + r - (centre - half), end - x - r) / half
			r = maxf(r * clampf(0.45 + edge * 1.3, 0.45, 1.0), 6.0)
			var c := Vector2(clampf(x + r, r + 2.0, w - r - 2.0), base - r)
			for py in range(maxi(int(c.y - r), 0), base):
				for px in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, w)):
					if Vector2(px + 0.5, py + 0.5).distance_squared_to(c) <= r * r:
						mask.set_bit(px, py, true)
			x += r * rng.randf_range(0.8, 1.3)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var body := Color(fill, 0.9)
	for py in h:
		for px in w:
			if not mask.get_bit(px, py):
				continue
			var inside := true
			for o: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
				var q := Vector2i(px, py) + o
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or not mask.get_bit(q.x, q.y):
					inside = false
			img.set_pixel(px, py, body if inside else line)
	return img


## A high, thin cloud: a few long strokes, each fading at its ends.
func _streak_image(rng: RandomNumberGenerator, w: int, line: Color) -> Image:
	var h := 22
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for i in rng.randi_range(3, 5):
		var y := rng.randi_range(1, h - 4)
		var x0 := rng.randi_range(0, w / 2)
		var length := rng.randi_range(w / 4, w - x0)
		var thick := rng.randi_range(1, 2)
		for px in range(x0, x0 + length):
			var a := clampf(minf(px - x0, x0 + length - px) / 24.0, 0.0, 1.0) * 0.75
			for k in thick:
				img.set_pixel(px, y + k, Color(line, a))
	return img


func _draw_ground() -> void:
	var view := _view()
	for b in CLOUD_BANDS.size():
		_draw_clouds(_front, view, b, true)
	if view.end.y <= 0.0:
		return
	var t := Game.t
	var pad_x := roundf(view.get_center().x / def.ring_px) * def.ring_px      # once per lap of the ring
	var pit := Rect2(TRENCH.position + Vector2(pad_x, 0.0), TRENCH.size)
	# Ground: opaque, so neither stars nor flames show through it. Everything but the pit.
	for r: Rect2 in [
			Rect2(view.position.x, 0.0, pit.position.x - view.position.x, view.end.y),
			Rect2(pit.end.x, 0.0, view.end.x - pit.end.x, view.end.y),
			Rect2(pit.position.x, pit.end.y, pit.size.x, view.end.y - pit.end.y)]:
		if r.size.x > 0.0 and r.size.y > 0.0:
			_front.draw_texture_rect_region(_dither, r, r)
	_front.draw_rect(Rect2(view.position.x, 0.0, pit.position.x - view.position.x, 2.0), t.color_line)
	_front.draw_rect(Rect2(pit.end.x, 0.0, view.end.x - pit.end.x, 2.0), t.color_line)
	# Launch pad: a slab let into the ground on each side of the pit
	for slab: Rect2 in [
			Rect2(pad_x - PAD_HALF, 0.0, PAD_HALF + TRENCH.position.x, PAD_DEEP),
			Rect2(pit.end.x, 0.0, PAD_HALF - TRENCH.end.x, PAD_DEEP)]:
		_front.draw_rect(slab, t.color_bg)
		_front.draw_rect(Rect2(slab.position, Vector2(slab.size.x, 2.0)), t.color_astronaut)
		_front.draw_rect(Rect2(slab.position.x, slab.end.y - 1.0, slab.size.x, 1.0), t.color_line)
		for i in int(slab.size.x / 16.0):
			_front.draw_rect(Rect2(slab.position.x + (i + 1) * 16.0 - 1.0, 2.0, 1.0, PAD_DEEP - 3.0), t.color_line)
	# The pit's walls and floor
	_front.draw_rect(Rect2(pit.position.x - 2.0, 0.0, 2.0, pit.size.y + 2.0), t.color_line)
	_front.draw_rect(Rect2(pit.end.x, 0.0, 2.0, pit.size.y + 2.0), t.color_line)
	_front.draw_rect(Rect2(pit.position.x, pit.end.y, pit.size.x, 2.0), t.color_line)
