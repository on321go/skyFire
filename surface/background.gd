extends Node2D
## The sky (tech spec section 5): stars and two outline ridgelines on Parallax2D layers.
## On a planet of looks (tech spec M5 section 3) each look has its own two ridgelines, and
## which are shown goes by where the camera is: a zone's own, and over the last FADE_TILES
## before a border and the first after it, one faded into the other.
##
## Seam rule: every layer's repeat width must divide ring_px * scroll_scale.x, or the ring
## wrap would make the layer jump. All textures are 1216 px wide (ring_px / 16 today, / 48
## on the bigger ring) and the scales are 1/8, 1/4 and 1/2, so the shift is always a whole
## number of repeats.

const FILL_BELOW_PX := 600.0
const FADE_TILES := 64

var _shapes := {}                # skyline shape -> its layers (far, near)


func _ready() -> void:
	_add_layer(ArtProvider.texture(ArtProvider.BG_STARS), Vector2(0.125, 0.125), -256.0, true, -30)
	var shapes: Array[int] = [BackgroundBuilder.Shape.PEAKS]
	if not Game.planet.looks.is_empty():
		shapes.clear()
		for l in Game.planet.looks:
			if not (l as LookDef).skyline in shapes:
				shapes.append((l as LookDef).skyline)
	for shape in shapes:
		_shapes[shape] = [
			_add_layer(ArtProvider.skyline(shape, false, Game.planet.sky_wrecks), Vector2(0.25, 0.3), -3.0, false, -20),
			_add_layer(ArtProvider.skyline(shape, true, Game.planet.sky_wrecks), Vector2(0.5, 0.4), 41.0, false, -10)]
	set_process(shapes.size() > 1)
	if shapes.size() > 1:
		_process(0.0)


func _add_layer(tex: Texture2D, scale_v: Vector2, y: float, tile_y: bool, z: int) -> Parallax2D:
	assert(is_zero_approx(fmod(Game.planet.ring_px() * scale_v.x, tex.get_width())), "parallax layer would pop at the ring seam")
	var p := Parallax2D.new()
	p.scroll_scale = scale_v
	p.repeat_size = Vector2(tex.get_width(), tex.get_height() if tile_y else 0)
	p.repeat_times = 3
	p.z_index = z
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position.y = y
	p.add_child(s)
	if not tile_y:                                   # solid body under the skyline
		var fill := Polygon2D.new()
		var w := float(tex.get_width())
		var y0 := s.position.y + tex.get_height()
		fill.polygon = PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y0 + FILL_BELOW_PX), Vector2(0, y0 + FILL_BELOW_PX)])
		fill.color = Game.t.color_bg
		p.add_child(fill)
	add_child(p)
	return p


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var shown := Game.planet.skyline_shares(floori((cam.get_screen_center_position().x if cam != null else 0.0) / WorldCoords.TILE_PX), FADE_TILES)
	for shape: int in _shapes:
		var a: float = shown.get(shape, 0.0)
		for layer: Parallax2D in _shapes[shape]:
			layer.visible = a > 0.0
			layer.modulate.a = a
