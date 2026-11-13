class_name FollowCamera extends Camera2D
## Follows one player. A sibling of the astronaut, not a child, so the ring-wrap shift
## (step 7) can move both explicitly.

var target: Node2D


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = Game.t.cam_smoothing


func _physics_process(_delta: float) -> void:
	if target == null:
		return
	position_smoothing_speed = Game.t.cam_smoothing
	position.x = target.position.x
	# Vertical dead zone: small hops and auto-steps do not move the view.
	var dead := Game.t.cam_dead_zone_tiles * WorldCoords.TILE_PX
	position.y = clampf(position.y, target.position.y - dead, target.position.y + dead)


## Jump straight to the target with no easing (spawn, teleports, ring wrap).
func snap_to_target() -> void:
	if target != null:
		position = target.position
		reset_smoothing()
