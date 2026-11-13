extends Camera2D
## Free-fly camera. Debug only (reads the keyboard directly; gameplay never does).
## ` (backtick) or F4 toggles it in the surface scene. WASD or arrows to fly, Shift for slow.


func _physics_process(delta: float) -> void:
	if not is_current():
		return
	var dir := Vector2(
		_axis(KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT),
		_axis(KEY_W, KEY_UP, KEY_S, KEY_DOWN))
	var speed := Game.t.debug_fly_speed
	if Input.is_physical_key_pressed(KEY_SHIFT):
		speed *= Game.t.debug_fly_slow
	position += dir.normalized() * speed * delta


func _axis(neg_a: Key, neg_b: Key, pos_a: Key, pos_b: Key) -> float:
	var neg := Input.is_physical_key_pressed(neg_a) or Input.is_physical_key_pressed(neg_b)
	var pos := Input.is_physical_key_pressed(pos_a) or Input.is_physical_key_pressed(pos_b)
	return float(pos) - float(neg)
