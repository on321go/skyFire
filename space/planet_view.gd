class_name PlanetView extends Node2D
## What the planet looks like from the ship (tech spec M2, section 6). Build step 4 version:
## the strip view only. Stars, a flat ground line with the dirt dither under it, and the
## launch pad with its flame trench. The round view and the cross-fade arrive in build step 6.
## Redrawn every frame for whatever the current camera shows.

const PAD_HALF := 128.0        # px: half the launch pad's width
const PAD_DEEP := 7.0
## The flame trench: a pit in the pad under the engine bells, so the flame has somewhere to
## go and can be seen while the ship stands on the pad. x from the pad's middle, y downward.
const TRENCH := Rect2(-68.0, 0.0, 132.0, 56.0)
const STAR_DRIFT := 0.25       # stars slide past at a quarter of the ship's speed: they are far away

var def: FlightDef

var _dither: ImageTexture
var _front := Node2D.new()     # the ground: drawn over the ship's flames, which stop at it


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var t := Game.t
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(t.color_bg)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(5, 5)]:
		img.set_pixelv(p, t.color_dim)
	_dither = ImageTexture.create_from_image(img)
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
	if view.position.y < 0.0:
		var sky := Rect2(view.position, Vector2(view.size.x, minf(view.end.y, 0.0) - view.position.y))
		draw_texture_rect_region(ArtProvider.texture(ArtProvider.BG_STARS), sky, Rect2((sky.position * STAR_DRIFT).floor(), sky.size))


func _draw_ground() -> void:
	var view := _view()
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
