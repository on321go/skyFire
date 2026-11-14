class_name CrashedShip extends Node2D
## The recharge point at the player's crashed ship: sits at the middle of the base hull
## section (placed by Surface) and recharges players within Tunables.recharge_radius_px.
## The hull itself is tiles now (Structures, ArtProvider.wreck_art); this node only draws
## the recharge ring. Entering and repairing the ship is milestone 4.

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
