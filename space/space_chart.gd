class_name SpaceChart extends Control
## The small map of space (tech spec M6 section 11, the map of 6A): the grid with each
## zone's name, the barrier round it, the planets, and the ship. Opened and shut by MAP
## (M); a tap anywhere shuts it. The ship flies on under it. (The whole map, with what has
## been found and a destination to fly to, is 6C's.)

signal shut

var field: SpaceField
var ship: SpaceState
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP     # a touch on the map is not a touch on a stick


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		accept_event()
		shut.emit()


func _draw() -> void:
	if field == null or ship == null:
		return
	var t := Game.t
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(t.color_bg, 0.86))
	var def := field.def
	var grid := Vector2(def.grid())
	var cell := floorf(minf((size.x - 40.0) / grid.x, (size.y - 44.0) / grid.y))
	var o := ((size - grid * cell) * 0.5 + Vector2(0.0, 4.0)).floor()
	var scale_px := cell / def.zone_tiles()          # canvas px a tile
	draw_string(font, Vector2(o.x, o.y - 8.0), "SPACE", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, t.color_astronaut)
	draw_string(font, Vector2(o.x, o.y - 8.0), "TAP OR M TO CLOSE", HORIZONTAL_ALIGNMENT_RIGHT, grid.x * cell, 6, t.color_line)
	var here := SpaceZones.of(def, ship.pos / WorldCoords.TILE_PX)
	for z in def.cells.size():
		var r := Rect2(o + Vector2(def.cells[z].at) * cell, Vector2(cell, cell))
		if z == here:
			draw_rect(r, Color(t.color_dim, 0.45))
		draw_rect(r, Color(t.color_line, 0.5), false, 1.0)
		draw_string(font, r.position + Vector2(3.0, 9.0), SpaceZones.title(def, z), HORIZONTAL_ALIGNMENT_LEFT, cell - 6.0, 6, t.color_astronaut if z == here else t.color_line)
		for side in SpaceZones.STEPS.size():         # the barrier, on every side with no zone beyond it
			if not SpaceZones.barred(def, z, side):
				continue
			var a := r.position
			var b := r.position + Vector2(cell, 0.0)
			match side:
				SpaceZones.Side.WEST:
					b = r.position + Vector2(0.0, cell)
				SpaceZones.Side.EAST:
					a = r.position + Vector2(cell, 0.0)
					b = r.end
				SpaceZones.Side.SOUTH:
					a = r.position + Vector2(0.0, cell)
					b = r.end
			draw_line(a, b, t.color_epic, 2.0)
	for d in field.discs:
		var at := o + d.mid * scale_px
		draw_circle(at, maxf(d.radius * scale_px, 3.0), t.color_bg.lerp(t.color_dim, 0.6))
		draw_arc(at, maxf(d.radius * scale_px, 3.0), 0.0, TAU, 24, t.color_astronaut, 1.0)
		var name := String(d.planet).to_upper()
		draw_string(font, at + Vector2(-30.0, maxf(d.radius * scale_px, 3.0) + 8.0), name, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 6, t.color_astronaut)
	# the ship: an arrow the way it points, beating
	var at := o + ship.pos / WorldCoords.TILE_PX * scale_px
	var nose := Vector2.from_angle(ship.heading)
	var k := 5.0 + 1.2 * sin(_t * 6.0)
	draw_colored_polygon(PackedVector2Array([at + nose * k, at - nose * k * 0.7 + nose.orthogonal() * k * 0.6, at - nose * k * 0.7 - nose.orthogonal() * k * 0.6]), t.color_anvil)
	draw_string(font, at + Vector2(-30.0, -8.0), "YOU", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 6, t.color_anvil)
