class_name CrashFx extends Node2D
## What a crash looks like (Joey, 2026-11-29: "more of a crash ... maybe some animation as
## well"): where the hull struck, a flash, sparks thrown back off the rock the way the
## ship was thrown, and a few chips of rock tumbling away. Drawn, not simulated: nothing
## here touches the ship or the world.

const LIFE_S := 0.75
const SPARKS := 16
const CHIPS := 7

var line_px: float = 1.0          # how thick a line is drawn, in world px: the scene sets it from the zoom
var _bursts: Array[Dictionary] = []      # { at, n, age, hard (0 to 1), salt }


## A crash at `at` (world px), the ship thrown back along `n`; `hard`: 0 the lightest crash, 1 one at top speed.
## `glancing`: a blow to its side that was no crash: a few sparks and a chip or two, no flash.
func burst(at: Vector2, n: Vector2, hard: float, glancing: bool = false) -> void:
	_bursts.append({"at": at, "n": n, "age": 0.0, "hard": clampf(hard, 0.0, 1.0), "salt": randi(), "glancing": glancing})
	if _bursts.size() > 6:
		_bursts.pop_front()


func _process(delta: float) -> void:
	if _bursts.is_empty():
		return
	for b in _bursts:
		b["age"] = float(b["age"]) + delta
	_bursts = _bursts.filter(func(b: Dictionary) -> bool: return float(b["age"]) < LIFE_S)
	queue_redraw()


func _draw() -> void:
	var t := Game.t
	for b in _bursts:
		var age := float(b["age"]) / LIFE_S
		var at: Vector2 = b["at"]
		var n: Vector2 = b["n"]
		var hard := float(b["hard"])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(b["salt"])
		var glancing := bool(b["glancing"])
		if age < 0.18 and not glancing:              # the flash
			draw_circle(at, (30.0 + 50.0 * hard) * (0.4 + age / 0.18), Color(t.color_astronaut, 0.55 * (1.0 - age / 0.18)))
		for i in (SPARKS / 2 if glancing else SPARKS):                             # sparks: fast, bright, gone early
			var dir := n.rotated(rng.randf_range(-1.35, 1.35))
			var speed := rng.randf_range(260.0, 620.0) * (0.6 + 0.6 * hard)
			var far := speed * LIFE_S * (1.0 - pow(1.0 - age, 2.2))
			var fade := clampf(1.0 - age * 1.5, 0.0, 1.0)
			if fade > 0.0:
				draw_line(at + dir * far, at + dir * (far + 10.0 + 26.0 * fade), Color(t.color_astronaut.lerp(t.color_line, age), fade), line_px * 1.5)
		for i in (2 if glancing else CHIPS):                              # chips of rock: slower, turning, fading late
			var dir := n.rotated(rng.randf_range(-1.1, 1.1))
			var far := rng.randf_range(90.0, 260.0) * (0.6 + 0.5 * hard) * (1.0 - pow(1.0 - age, 1.6))
			var side := rng.randf_range(5.0, 12.0)
			var turn := rng.randf_range(-6.0, 6.0) * age
			var mid := at + dir * far
			var pts := PackedVector2Array()
			for k in 4:
				pts.append(mid + Vector2.from_angle(turn + TAU * k / 4.0) * side)
			pts.append(pts[0])
			draw_polyline(pts, Color(t.color_line, 1.0 - age * age), line_px)
