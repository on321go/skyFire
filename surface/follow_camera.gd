class_name FollowCamera extends Camera2D
## Follows one player. A sibling of the astronaut, not a child, so the ring-wrap shift can
## move both explicitly. Smoothing is done here rather than with Camera2D's built-in
## smoothing, because the built-in state cannot be shifted by a ring length without a pop.

var target: Node2D
## Unit-length aim direction while the target is firing, else zero. Set by the scene each tick.
var look := Vector2.ZERO

var _goal := Vector2.ZERO     # where the camera is easing toward
var _nudge_ticks: int = 0


func _physics_process(_delta: float) -> void:
	if _nudge_ticks > 0:
		_nudge_ticks -= 1
		if _nudge_ticks == 0:
			offset = Vector2.ZERO
	if target == null:
		return
	_goal.x = target.position.x
	# Vertical dead zone: small hops and auto-steps do not move the view.
	var dead := Game.t.cam_dead_zone_tiles * WorldCoords.TILE_PX
	_goal.y = clampf(_goal.y, target.position.y - dead, target.position.y + dead)


func _process(delta: float) -> void:
	var goal := _goal + look * Game.t.cam_lookahead_px
	position = position.lerp(goal, 1.0 - exp(-Game.t.cam_smoothing * delta))


## Jump straight to the target with no easing (spawn, teleports).
func snap_to_target() -> void:
	if target != null:
		_goal = target.position
		position = _goal


## Ring wrap: move the camera and its goal together so nothing changes on screen.
func shift_x(dx: float) -> void:
	_goal.x += dx
	position.x += dx


## A one-tick kick when a tile breaks.
func nudge() -> void:
	offset = Vector2(0.0, Game.t.fx_nudge_px)
	_nudge_ticks = 2      # set mid-tick, so 2 leaves it visible for one full tick
