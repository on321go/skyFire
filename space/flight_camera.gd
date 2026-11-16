class_name FlightCamera extends Camera2D
## The launch toy's camera, build step 4 version: fixed zoom, riding with the ship, plus the
## engine shake. The altitude-driven zoom of tech spec M2 section 6 arrives in build step 6.

const LOOK_DOWN := 40.0        # px: the view sits a little below the ship, to show the flame

var target: Node2D
## Shake strength in screen pixels; a new random offset every frame. Set by the scene.
var shake: float = 0.0


func _process(_delta: float) -> void:
	if target != null:
		position = target.position + Vector2(0.0, LOOK_DOWN)
	offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake).round() if shake > 0.0 else Vector2.ZERO
