extends "res://tests/suite.gd"

const EPS := 0.001
var _solid: Dictionary[Vector2i, bool] = {}
var _ring := 0   # 0: no wrap


func _is_solid(cell: Vector2i) -> bool:
	return _solid.has(Vector2i(posmod(cell.x, _ring), cell.y) if _ring > 0 else cell)


func _cast(origin: Vector2, dir: Vector2, max_px: float) -> Dictionary:
	return GridRay.cast(origin, dir.normalized(), max_px, _is_solid)


func _expect_hit(r: Dictionary, cell: Vector2i, point: Vector2, msg: String) -> void:
	eq(r["hit"], true, msg + " hits")
	if r["hit"]:
		eq(r["cell"], cell, msg + " cell")
		var p: Vector2 = r["point"]
		check(p.distance_to(point) < EPS, "%s point: got %s, want %s" % [msg, p, point])


func test_axis_aligned() -> void:
	_solid = {Vector2i(5, 0): true, Vector2i(-4, 0): true, Vector2i(0, 3): true, Vector2i(0, -3): true}
	_ring = 0
	var o := Vector2(8, 8)
	_expect_hit(_cast(o, Vector2.RIGHT, 200), Vector2i(5, 0), Vector2(80, 8), "right")
	_expect_hit(_cast(o, Vector2.LEFT, 200), Vector2i(-4, 0), Vector2(-48, 8), "left")
	_expect_hit(_cast(o, Vector2.DOWN, 200), Vector2i(0, 3), Vector2(8, 48), "down")
	_expect_hit(_cast(o, Vector2.UP, 200), Vector2i(0, -3), Vector2(8, -32), "up")


func test_range() -> void:
	_solid = {Vector2i(5, 0): true}
	_ring = 0
	var o := Vector2(8, 8)
	var miss := _cast(o, Vector2.RIGHT, 71.9)
	eq(miss["hit"], false, "just short of the face misses")
	check((miss["point"] as Vector2).distance_to(Vector2(79.9, 8)) < EPS, "miss returns end of range")
	check(not miss.has("cell"), "miss has no cell")
	eq(_cast(o, Vector2.RIGHT, 72.0)["hit"], true, "exactly at the face hits")
	eq(_cast(o, Vector2.UP, 500)["hit"], false, "nothing there misses")


func test_diagonal() -> void:
	_solid = {Vector2i(3, 3): true}
	_ring = 0
	_expect_hit(_cast(Vector2(8, 8), Vector2(1, 1), 200), Vector2i(3, 3), Vector2(48, 48), "exact diagonal")
	# shallow diagonal: enters (4, 1) through its left face at x = 64
	_solid = {Vector2i(4, 1): true}
	_expect_hit(_cast(Vector2(0, 8), Vector2(4, 1), 200), Vector2i(4, 1), Vector2(64, 24), "shallow diagonal")
	# up-left
	_solid = {Vector2i(-2, -3): true}
	var r := _cast(Vector2(8, 8), Vector2(-2, -3), 200)
	eq(r["hit"], true, "up-left hits")
	eq(r.get("cell"), Vector2i(-2, -3), "up-left cell")
	# a diagonal never tunnels between two cells that touch only at a corner unless it passes exactly through
	_solid = {Vector2i(1, 0): true, Vector2i(0, 1): true}
	eq(_cast(Vector2(4, 8), Vector2(1, 1), 200)["hit"], true, "blocked by the L of two cells")


func test_start_inside_solid() -> void:
	_solid = {Vector2i(2, 2): true}
	_ring = 0
	for d: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2(1, -1), Vector2(-3, 2)]:
		_expect_hit(_cast(Vector2(40, 37), d, 80), Vector2i(2, 2), Vector2(40, 37), "inside solid %s" % d)


func test_zero_components() -> void:
	_solid = {Vector2i(0, 4): true, Vector2i(6, 0): true}
	_ring = 0
	# origin exactly on a grid line, with a zero component on the other axis
	_expect_hit(_cast(Vector2(0, 0), Vector2(0, 1), 200), Vector2i(0, 4), Vector2(0, 64), "straight down from a corner")
	_expect_hit(_cast(Vector2(16, 0), Vector2(1, 0), 200), Vector2i(6, 0), Vector2(96, 0), "straight right along a grid line")
	eq(_cast(Vector2(8, 8), Vector2(0, -1), 1000)["hit"], false, "straight up, nothing")
	eq(_cast(Vector2(8, 8), Vector2(-1, 0), 1000)["hit"], false, "straight left, nothing")


func test_across_seam() -> void:
	_ring = 1216
	_solid = {Vector2i(1214, 0): true, Vector2i(2, 5): true}
	# standing at x = 8 px, firing left: hits canonical cell 1214, reported unwrapped as -2
	_expect_hit(_cast(Vector2(8, 8), Vector2.LEFT, 80), Vector2i(-2, 0), Vector2(-16, 8), "left across x = 0")
	# standing near the end of the ring, firing right and down across the seam
	var o := Vector2(1215 * 16 + 8, 8)
	var r := _cast(o, Vector2(3, 5).normalized(), 200)
	eq(r["hit"], true, "right-down across the seam hits")
	eq(r.get("cell"), Vector2i(1218, 5), "reported unwrapped (canonical 2, 5)")
