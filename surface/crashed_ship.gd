class_name CrashedShip extends Node2D
## The player's crashed ship at spawn (the D Anvil hull): the first recharge point.
## Drawn by HullBuilder, tilted and sunk into the ground. It sits behind the terrain in the
## scene tree, so everything below the original surface line is hidden and it reads as
## half-buried. Scenery plus recharge for now; entering and repairing it is milestone 4.
## Origin: the middle of the keel (the hull's bottom edge).

var _t: float = 0.0
var _charging: bool = false
var _sprite := Sprite2D.new()


func _ready() -> void:
	var spec := ShipSpecs.anvil()
	var rows := PackedStringArray(spec["rows"])
	var keel := Vector2(rows[0].length() * 0.5, rows.size()) * HullBuilder.CELL
	_sprite.texture = ArtProvider.texture(ArtProvider.SHIP_ANVIL)
	_sprite.centered = false
	_sprite.position = -(Vector2(HullBuilder.origin_px(spec)) + keel)
	var tilt := Node2D.new()                    # rotate about the keel, then sink
	tilt.rotation_degrees = Game.t.crash_tilt_deg
	tilt.position.y = Game.t.crash_sink_px
	tilt.add_child(_sprite)
	add_child(tilt)


func _enter_tree() -> void:
	Game.recharge_points.append(self)


func _exit_tree() -> void:
	Game.recharge_points.erase(self)


func _process(delta: float) -> void:
	_t += delta
	var near := false
	for p in Game.players:
		near = near or Game.ring_distance(p.position, position) <= Game.t.recharge_radius_px
	if near != _charging or near:
		_charging = near
		queue_redraw()


func _draw() -> void:
	if not _charging:
		return
	# recharge ring while a player is in range
	var r := Game.t.recharge_radius_px
	var segs := 48
	var spin := _t * 0.4
	for i in range(0, segs, 2):
		var a0 := spin + TAU * i / segs
		var a1 := spin + TAU * (i + 0.6) / segs
		draw_line(Vector2(cos(a0), sin(a0)) * r, Vector2(cos(a1), sin(a1)) * r, Game.t.color_dim, 1.0)
