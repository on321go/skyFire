extends Node2D
## The sky (tech spec section 5): stars and two outline ridgelines on Parallax2D layers.
##
## Seam rule: every layer's repeat width must divide ring_px * scroll_scale.x, or the ring
## wrap would make the layer jump. All textures are 1216 px wide (ring_px / 16) and the
## scales are 1/8, 1/4 and 1/2, so the shift is always a whole number of repeats.

const FILL_BELOW_PX := 600.0


func _ready() -> void:
	var ring := Game.planet.ring_px()
	for layer: Dictionary in [
		{"id": ArtProvider.BG_STARS, "scale": Vector2(0.125, 0.125), "y": -256.0, "tile_y": true, "z": -30},
		{"id": ArtProvider.BG_FAR, "scale": Vector2(0.25, 0.3), "y": -3.0, "tile_y": false, "z": -20},
		{"id": ArtProvider.BG_NEAR, "scale": Vector2(0.5, 0.4), "y": 41.0, "tile_y": false, "z": -10},
	]:
		var tex := ArtProvider.texture(layer["id"])
		var scale_v: Vector2 = layer["scale"]
		assert(is_zero_approx(fmod(ring * scale_v.x, tex.get_width())), "parallax layer would pop at the ring seam")
		var p := Parallax2D.new()
		p.scroll_scale = scale_v
		p.repeat_size = Vector2(tex.get_width(), tex.get_height() if layer["tile_y"] else 0)
		p.repeat_times = 3
		p.z_index = layer["z"]
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.position.y = layer["y"]
		p.add_child(s)
		if not layer["tile_y"]:                          # solid body under the skyline
			var fill := Polygon2D.new()
			var w := float(tex.get_width())
			var y0 := s.position.y + tex.get_height()
			fill.polygon = PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y0 + FILL_BELOW_PX), Vector2(0, y0 + FILL_BELOW_PX)])
			fill.color = Game.t.color_bg
			p.add_child(fill)
		add_child(p)
