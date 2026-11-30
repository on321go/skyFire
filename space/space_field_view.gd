class_name SpaceFieldView extends Node2D
## What of space is drawn and is not tiles (tech spec M6 section 4): the barrier round
## the field, a wall of light, and each planet as a disc with its air round it. From
## SpaceField. **A planet's disc is only drawn here: the way down through it is step 6.**

var field: SpaceField
var line_px: float = 1.0          # how thick a line is drawn, in world px: the scene sets it from the zoom


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if field == null or cam == null:
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var half := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(200.0, 200.0)
	var view := Rect2(cam.get_screen_center_position() - half, half * 2.0)
	# the planets
	for d in field.discs:
		var mid := d.mid * tile
		var air := (d.radius + d.air) * tile
		if not view.grow(air).has_point(mid):
			continue
		draw_circle(mid, air, Color(t.color_dim, 0.22))
		draw_arc(mid, air, 0.0, TAU, 96, Color(t.color_line, 0.5), line_px)
		draw_circle(mid, d.radius * tile, t.color_bg.lerp(t.color_dim, 0.45))
		draw_arc(mid, d.radius * tile, 0.0, TAU, 96, t.color_astronaut, line_px * 2.0)
	# the barrier: on every side of a zone that has no zone beyond it
	var def := field.def
	var wall := Color(t.color_epic, 0.55)
	var thick := def.barrier_tiles * tile
	var step_px := 96.0
	for z in def.cells.size():
		var r := Rect2(SpaceZones.rect(def, z))
		r = Rect2(r.position * tile, r.size * tile)
		if not view.intersects(r.grow(thick)):
			continue
		for side in SpaceZones.STEPS.size():
			if not SpaceZones.barred(def, z, side):
				continue
			var across := side == SpaceZones.Side.NORTH or side == SpaceZones.Side.SOUTH      # the wall runs west to east
			var from := r.position                                                           # its outer edge, from here
			var inward := Vector2.ZERO
			match side:
				SpaceZones.Side.WEST:
					inward = Vector2.RIGHT
				SpaceZones.Side.EAST:
					from = Vector2(r.end.x, r.position.y)
					inward = Vector2.LEFT
				SpaceZones.Side.NORTH:
					inward = Vector2.DOWN
				SpaceZones.Side.SOUTH:
					from = Vector2(r.position.x, r.end.y)
					inward = Vector2.UP
			var along := Vector2.RIGHT if across else Vector2.DOWN
			var length := r.size.x if across else r.size.y
			draw_line(from, from + along * length, wall, line_px * 3.0)
			draw_line(from + inward * thick, from + inward * thick + along * length, wall, line_px)
			# the hatching, only where it is in view
			var lo := (view.position.x - from.x) if across else (view.position.y - from.y)
			var hi := lo + (view.size.x if across else view.size.y)
			var k := maxi(floori(lo / step_px), 0)
			while k * step_px < minf(hi, length):
				var a := from + along * (k * step_px)
				draw_line(a, a + along * minf(thick, length - k * step_px) + inward * thick, wall, line_px)
				k += 1
