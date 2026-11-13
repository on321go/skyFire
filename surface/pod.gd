class_name CrashPod extends Node2D
## The crash pod at spawn: the first recharge point (tech spec step 10). Drawn in code,
## blueprint style. Origin is where it touches the ground. Registers itself with Game so
## the astronaut finds it without knowing this class.

const BLINK_S := 1.2

var _t: float = 0.0
var _charging: bool = false


func _enter_tree() -> void:
	Game.recharge_points.append(self)


func _exit_tree() -> void:
	Game.recharge_points.erase(self)


func _process(delta: float) -> void:
	_t += delta
	var near := false
	for p in Game.players:
		near = near or Game.ring_distance(p.position, position) <= Game.t.pod_radius_px
	_charging = near
	queue_redraw()


func _draw() -> void:
	var line := Game.t.color_line
	var dim := Game.t.color_dim
	var bg := Game.t.color_bg
	draw_set_transform(Vector2(0.0, -1.0), deg_to_rad(-14.0))        # it landed badly
	# hull: a squat capsule, 30 x 18, nose to the right
	var hull := PackedVector2Array([
		Vector2(-15, -3), Vector2(-12, -14), Vector2(-4, -18), Vector2(6, -18),
		Vector2(13, -13), Vector2(16, -6), Vector2(14, 0), Vector2(-13, 0)])
	draw_colored_polygon(hull, bg)
	for y in range(-16, 0, 3):                                       # dither fill
		for x in range(-12, 14, 3):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), hull):
				draw_rect(Rect2(x, y, 1, 1), dim)
	hull.append(hull[0])
	draw_polyline(hull, line, 1.0)
	draw_rect(Rect2(2, -14, 7, 6), bg)                               # window
	draw_rect(Rect2(2.5, -13.5, 6, 5), line, false, 1.0)
	draw_line(Vector2(-9, 0), Vector2(-9, -17), line, 1.0)           # panel seam
	draw_line(Vector2(-4, -18), Vector2(-7, -25), line, 1.0)         # bent antenna
	draw_line(Vector2(-7, -25), Vector2(-4, -27), line, 1.0)
	draw_line(Vector2(-14, 0), Vector2(-19, 4), line, 1.0)           # snapped landing leg
	if fmod(_t, BLINK_S) < BLINK_S * 0.5:                            # nav light still blinking
		draw_rect(Rect2(-5, -28, 2, 2), Game.t.color_astronaut)
	draw_set_transform(Vector2.ZERO)
	if _charging:                                                    # recharge ring while a player is in range
		var r := Game.t.pod_radius_px
		var segs := 24
		var spin := _t * 0.6
		for i in range(0, segs, 2):
			var a0 := spin + TAU * i / segs
			var a1 := spin + TAU * (i + 0.6) / segs
			draw_line(Vector2(cos(a0), sin(a0)) * r + Vector2(0, -8), Vector2(cos(a1), sin(a1)) * r + Vector2(0, -8), dim, 1.0)
