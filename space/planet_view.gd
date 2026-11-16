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
## Ridgelines: [texture id, drawn at this many times its size, slides past at this share of the ship's speed]
const RIDGES: Array[Array] = [[ArtProvider.BG_FAR, 3.0, 0.35], [ArtProvider.BG_NEAR, 2.0, 0.6]]
const HAZE := 0.6              # how strongly the air tints the sky at the ground
const EDGE_BAND := 40.0        # px: the pale band at the top of the air
## Clouds stay where they are in the world, so they pass at the ship's true speed and mark
## height. One slot every CLOUD_CELL px along the ring, in bands: [lowest, highest (px above
## the ground), chance a slot has a cloud, drawn at this scale].
const CLOUD_CELL := 608.0
const CLOUD_BANDS: Array[Array] = [[230.0, 330.0, 0.85, 1.0], [430.0, 540.0, 0.7, 1.3], [640.0, 740.0, 0.5, 0.8]]
const CLOUD_SHAPES := 5
const CLOUD_FRONT := 0.25      # share of clouds drawn in front of the ship, see-through

var def: FlightDef

var _dither: ImageTexture
var _cloud_tex: Array[ImageTexture] = []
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
	for i in CLOUD_SHAPES:
		_cloud_tex.append(ImageTexture.create_from_image(_cloud_image(rng, rng.randi_range(150, 280), rng.randi_range(44, 70), fill, t.color_line)))
	for band in CLOUD_BANDS:
		var slots: Array = []
		for i in roundi(def.ring_px / CLOUD_CELL):
			slots.append([rng.randf() * CLOUD_CELL * 0.6, rng.randf_range(band[0], band[1]), rng.randi() % CLOUD_SHAPES,
					rng.randf() < CLOUD_FRONT] if rng.randf() < float(band[2]) else [])
		_clouds.append(slots)
	_front.z_index = 1
	_front.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_front.draw.connect(_draw_ground)
	add_child(_front)


func _process(_delta: float) -> void:
	queue_redraw()
	_front.queue_redraw()


## What the current camera shows, in world space, with a margin for the shake.
func _view() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return Rect2()
	var size := get_viewport_rect().size / cam.zoom
	return Rect2((cam.get_screen_center_position() - size * 0.5).floor(), size).grow(16.0)


func _draw() -> void:
	var view := _view()
	if view.position.y >= 0.0:
		return
	var t := Game.t
	var sky := Rect2(view.position, Vector2(view.size.x, minf(view.end.y, 0.0) - view.position.y))
	draw_texture_rect_region(ArtProvider.texture(ArtProvider.BG_STARS), sky, Rect2((sky.position * STAR_DRIFT).floor(), sky.size))
	# The air: thick and blue at the ground, thinning to nothing, with a pale band at its top edge.
	var top := -def.atmo_height
	var air := Color(t.color_dim, HAZE)
	_band(view, 0.0, top * 0.45, air, Color(t.color_dim, HAZE * 0.3))
	_band(view, top * 0.45, top, Color(t.color_dim, HAZE * 0.3), Color(t.color_line, 0.16))
	_band(view, top, top - EDGE_BAND, Color(t.color_line, 0.16), Color(t.color_line, 0.0))
	draw_rect(Rect2(view.position.x, top - 1.0, view.size.x, 2.0), Color(t.color_line, 0.35))
	# Ridgelines on the horizon, the far one first
	var cam_x := view.get_center().x
	for ridge in RIDGES:
		var tex := ArtProvider.texture(ridge[0])
		var s: float = ridge[1]
		var dst := Rect2(view.position.x, -tex.get_height() * s, view.size.x, tex.get_height() * s)
		draw_texture_rect_region(tex, dst, Rect2((view.position.x - cam_x * (1.0 - float(ridge[2]))) / s, 0.0, view.size.x / s, tex.get_height()))
	_draw_clouds(self, view, false)


## A strip of sky right across the view from height y0 to y1, shading from one colour to the other.
func _band(view: Rect2, y0: float, y1: float, c0: Color, c1: Color) -> void:
	var l := view.position.x
	var r := view.end.x
	draw_polygon(PackedVector2Array([Vector2(l, y0), Vector2(r, y0), Vector2(r, y1), Vector2(l, y1)]), PackedColorArray([c0, c0, c1, c1]))


func _draw_clouds(on: Node2D, view: Rect2, front: bool) -> void:
	var slots_per_ring := roundi(def.ring_px / CLOUD_CELL)
	for b in CLOUD_BANDS.size():
		var s: float = CLOUD_BANDS[b][3]
		for slot in range(floori(view.position.x / CLOUD_CELL) - 1, floori(view.end.x / CLOUD_CELL) + 1):
			var c: Array = _clouds[b][posmod(slot, slots_per_ring)]
			if c.is_empty() or c[3] != front:
				continue
			var tex := _cloud_tex[c[2]]
			var size := Vector2(tex.get_size()) * s
			on.draw_texture_rect(tex, Rect2(Vector2(slot * CLOUD_CELL + float(c[0]), -float(c[1]) - size.y), size), false,
					Color(1.0, 1.0, 1.0, 0.5) if front else Color.WHITE)


## One outline cloud: a row of overlapping puffs on a flat base.
func _cloud_image(rng: RandomNumberGenerator, w: int, h: int, fill: Color, line: Color) -> Image:
	var mask := BitMap.new()
	mask.create(Vector2i(w, h))
	var base := h - 3
	var x := 0.0
	while x < w:
		var r := minf(rng.randf_range(h * 0.28, h * 0.5), base * 0.5)
		# lower puffs toward the ends, so the cloud tapers
		var edge := minf(x + r, w - x - r) / (w * 0.5)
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


func _draw_ground() -> void:
	var view := _view()
	_draw_clouds(_front, view, true)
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
