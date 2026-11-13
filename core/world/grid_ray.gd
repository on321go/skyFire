class_name GridRay
## Grid traversal over tile data (Amanatides and Woo). Exact, cheap and identical on every
## device, which co-op needs. Not a physics raycast.


## First solid cell along a ray. `dir` must be normalised. `is_solid` is Callable(Vector2i) -> bool.
## Returns {"hit": true, "cell": Vector2i, "point": Vector2} or {"hit": false, "point": end of range}.
## `cell` is not wrapped: across the seam it runs below 0 or past the ring, next to the origin.
static func cast(origin_px: Vector2, dir: Vector2, max_px: float, is_solid: Callable) -> Dictionary:
	var tile := float(WorldCoords.TILE_PX)
	var pos := origin_px / tile
	var cell := Vector2i(floori(pos.x), floori(pos.y))
	var step := Vector2i(int(signf(dir.x)), int(signf(dir.y)))
	var inv := Vector2(INF if dir.x == 0.0 else 1.0 / absf(dir.x), INF if dir.y == 0.0 else 1.0 / absf(dir.y))
	var t_max := Vector2(
		((cell.x + (1 if step.x > 0 else 0)) - pos.x) / dir.x if dir.x != 0.0 else INF,
		((cell.y + (1 if step.y > 0 else 0)) - pos.y) / dir.y if dir.y != 0.0 else INF)
	var t := 0.0
	var max_t := max_px / tile
	while t <= max_t:
		if is_solid.call(cell):
			return {"hit": true, "cell": cell, "point": (pos + dir * t) * tile}
		if t_max.x < t_max.y:
			t = t_max.x
			t_max.x += inv.x
			cell.x += step.x
		else:
			t = t_max.y
			t_max.y += inv.y
			cell.y += step.y
	return {"hit": false, "point": origin_px + dir * max_px}
