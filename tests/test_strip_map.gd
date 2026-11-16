extends "res://tests/suite.gd"
## StripMap: strip to circle and back, positions, velocities and headings, at several
## heights and across the ring seam.

var _d: FlightDef = load("res://data/flight/launch_toy.tres")

const HEIGHTS: Array[float] = [0.0, 16.0, 600.0, 800.0, 3000.0]
const VELS: Array[Vector2] = [Vector2(0.0, -120.0), Vector2(305.0, 0.0), Vector2(-90.0, 45.0), Vector2(431.0, -200.0)]


func _xs() -> Array[float]:
	var ring := _d.ring_px
	return [0.0, 0.5, 100.0, 4864.0, 9728.0, 14592.0, ring * 0.5, ring - 100.0, ring - 0.5, ring - 0.05]


func test_landmarks() -> void:
	near(StripMap.to_circle(_d, Vector2.ZERO).distance_to(Vector2(0.0, -_d.radius())), 0.0, 0.001, "the pad is at the top")
	var quarter := StripMap.to_circle(_d, Vector2(_d.ring_px * 0.25, 0.0))
	near(quarter.distance_to(Vector2(_d.radius(), 0.0)), 0.0, 0.001, "a quarter of the way right is the planet's right side")
	near(StripMap.to_circle(_d, Vector2(0.0, -600.0)).length(), _d.radius() + 600.0, 0.001, "up the strip is away from the centre")
	var v := StripMap.vel_to_circle(_d, Vector2.ZERO, Vector2(10.0, -20.0))
	near(v.distance_to(Vector2(10.0, -20.0)), 0.0, 0.0001, "at the pad the two views agree about velocity")
	near(StripMap.angle_to_strip(Vector2(_d.radius(), 0.0), 0.0), -PI / 2.0, 0.0001, "nose away from the planet is nose up on the strip")


func test_position_round_trip() -> void:
	var worst := 0.0
	for x in _xs():
		for h in HEIGHTS:
			var strip := Vector2(x, -h)
			var back := StripMap.to_strip(_d, StripMap.to_circle(_d, strip))
			worst = maxf(worst, maxf(absf(StripMap.dx(_d, strip.x, back.x)), absf(back.y - strip.y)))
			check(back.x >= 0.0 and back.x < _d.ring_px, "x stays on the ring (%.3f)" % back.x)
	# The spec asks for a thousandth of a pixel. Godot's Vector2 is single precision, and at
	# the far side of a 58,368 px ring one step of an x coordinate is 0.004 px, so that is
	# the best any round trip through a Vector2 can do there.
	check(worst < 0.005, "strip to circle and back: within the precision of a Vector2 (worst %.5f)" % worst)


func test_velocity_round_trip() -> void:
	var worst := 0.0
	for x in _xs():
		for h in HEIGHTS:
			for v in VELS:
				var strip := Vector2(x, -h)
				var c := StripMap.to_circle(_d, strip)
				var back := StripMap.vel_to_strip(_d, c, StripMap.vel_to_circle(_d, strip, v))
				worst = maxf(worst, back.distance_to(v))
	check(worst < 0.001, "velocity to circle and back: within a thousandth (worst %.5f)" % worst)


func test_velocity_means_the_same_motion() -> void:
	# moving a point along the strip for a moment moves its circle twin by the circle velocity
	var strip := Vector2(4000.0, -700.0)
	var v := Vector2(200.0, -60.0)
	var dt := 0.01
	var moved := StripMap.to_circle(_d, strip + v * dt) - StripMap.to_circle(_d, strip)
	near((moved / dt).distance_to(StripMap.vel_to_circle(_d, strip, v)), 0.0, 0.5, "velocity matches the change in position")
	near(StripMap.vel_to_circle(_d, strip, Vector2(100.0, 0.0)).length(), 100.0 * (_d.radius() + 700.0) / _d.radius(), 0.001,
			"sideways speed is stretched by (R + h) / R")


func test_seam() -> void:
	var a := StripMap.to_circle(_d, Vector2(_d.ring_px - 0.25, -50.0))
	var b := StripMap.to_circle(_d, Vector2(0.25, -50.0))
	near(a.distance_to(b), 0.5 * (_d.radius() + 50.0) / _d.radius(), 0.005, "half a pixel apart across the seam, not a ring apart")
	near(StripMap.dx(_d, _d.ring_px - 10.0, 10.0), 20.0, 0.0001, "shortest way crosses the seam")
	near(StripMap.to_circle(_d, Vector2(_d.ring_px + 30.0, 0.0)).distance_to(StripMap.to_circle(_d, Vector2(30.0, 0.0))), 0.0, 0.002,
			"an x beyond the ring is the same place")


func test_angle_round_trip() -> void:
	for x in _xs():
		var strip := Vector2(x, -300.0)
		var c := StripMap.to_circle(_d, strip)
		for a: float in [-3.0, -1.0, 0.0, 0.7, 2.5]:
			near(angle_difference(StripMap.angle_to_circle(_d, strip, StripMap.angle_to_strip(c, a)), a), 0.0, 0.00001, "heading there and back")
