class_name SpaceBump
## A ship against the tiles of space and the field's edge (tech spec M6, section 6: "the
## ship's box against the tile data, a soft bounce"). It answers what
## SpaceFlightDef.obstacle asks: how far a thing must be pushed to be clear of everything
## fixed. A ball (push_out), or a hull as three balls in a row (push_out_hull).
## Pure: what is solid is asked of a Callable.


## How far a ball of `radius` px at `pos` must move to be clear of the barrier round the
## field and of every solid tile; ZERO if it is clear. For a ball that has run into
## something: one whose middle is already inside a solid tile is only pushed out of that tile.
## `solid`: Callable(cell: Vector2i) -> bool. `field`: the field's size, px, its corner at
## (0, 0); `barrier`: how thick the wall round its edge is, px.
static func push_out(pos: Vector2, radius: float, solid: Callable, field: Vector2, barrier: float) -> Vector2:
	var out := Vector2.ZERO
	var edge := barrier + radius
	if pos.x < edge:
		out.x = edge - pos.x
	elif pos.x > field.x - edge:
		out.x = field.x - edge - pos.x
	if pos.y < edge:
		out.y = edge - pos.y
	elif pos.y > field.y - edge:
		out.y = field.y - edge - pos.y
	var tile := float(WorldCoords.TILE_PX)
	for pass_no in 3:                                # the deepest tile first, then whatever is still in the way
		var p := pos + out
		var c0 := WorldCoords.px_to_cell(p - Vector2(radius, radius))
		var c1 := WorldCoords.px_to_cell(p + Vector2(radius, radius))
		var deepest := 0.0
		var push := Vector2.ZERO
		for cy in range(c0.y, c1.y + 1):
			for cx in range(c0.x, c1.x + 1):
				var corner := Vector2(cx, cy) * tile
				var off := p - p.clamp(corner, corner + Vector2(tile, tile))      # from the tile's nearest point to the ball's middle
				var dd := off.length_squared()
				if dd >= radius * radius or not solid.call(Vector2i(cx, cy)):
					continue
				var far := sqrt(dd)
				if radius - far > deepest:
					deepest = radius - far
					var away := off / far if far > 0.0 else (p - corner - Vector2(tile, tile) * 0.5).normalized()
					push = (away if away != Vector2.ZERO else Vector2.UP) * (radius - far)
		if deepest <= 0.0:
			break
		out += push
	return out




## The same for a hull: `half_long` px from its middle to its nose and to its tail,
## `half_wide` to either side, its nose pointing along `heading`. Three balls in a row
## along whichever is the longer (a hull wider than it is long: across it), each as big as
## the shorter; the one deepest in is pushed clear first. Round, so a hull slides off a
## rock as the toy's ball did and no corner catches; the price is that a square corner
## of a hull's picture reaches a little past the balls, and may lie over a rock's edge.
## (A true box was tried: its corners caught, and a ship leaning on a rock could not
## turn away from it.)
static func push_out_hull(pos: Vector2, heading: float, half_long: float, half_wide: float, solid: Callable, field: Vector2, barrier: float) -> Vector2:
	if half_wide > half_long:
		return push_out_hull(pos, heading + PI / 2.0, half_wide, half_long, solid, field, barrier)
	var along := Vector2.from_angle(heading) * (half_long - half_wide)
	var out := Vector2.ZERO
	for pass_no in 3:
		var worst := Vector2.ZERO
		for k: float in [0.0, 1.0, -1.0]:
			var push := push_out(pos + out + along * k, half_wide, solid, field, barrier)
			if push.length_squared() > worst.length_squared():
				worst = push
		if worst == Vector2.ZERO:
			break
		out += worst
	return out
