class_name FabricatorSite
## Where the drones set the fabricator down (tech spec M4D section 3): beside the pad the
## ship stands on, on the side with the flatter ground, and clear of the largest ship the
## blueprint grid allows, so no ship built on the pad can ever stand on it. Pure: the
## caller says where the ground is.

const SIZE := Vector2i(3, 2)          # the machine, tiles
const GRID_TILES := Vector2i(16, 14)  # the largest ship the blueprint allows: 8 x 7 hull cells
const MARGIN := 2                     # tiles kept between that ship and the machine
const REACH := 8                      # how many places are tried on each side, going outward
const STEP_COST := 4.0                # a tile of unevenness under the machine weighs this much ...
const FOOT_COST := 1.0                # ... a tile above or below the pad's foot this much ...
const FAR_COST := 0.5                 # ... and a tile further out this much


## How far out from the pad's edge the machine must begin, tiles.
static func keep_out(pad_width: int) -> int:
	return maxi(GRID_TILES.x - pad_width, 0) / 2 + MARGIN


## The machine's top-left cell (x wrapped into the ring). `pad` is the ship's footprint,
## cells; `ground.call(x)` is the row of the highest solid tile in column x (any x: the
## callee wraps). The machine's feet are on the highest ground under it.
static func find(pad: Rect2i, ring: int, ground: Callable) -> Vector2i:
	var keep := keep_out(pad.size.x)
	var best := Vector2i.ZERO
	var best_score := INF
	for off in REACH:
		for side: int in [-1, 1]:
			var x0 := pad.position.x - keep - SIZE.x - off if side < 0 else pad.end.x + keep + off
			var top := 1 << 30
			var low := -(1 << 30)
			for i in SIZE.x:
				var y := int(ground.call(x0 + i))
				top = mini(top, y)
				low = maxi(low, y)
			var score := (low - top) * STEP_COST + absi(top - pad.end.y) * FOOT_COST + off * FAR_COST
			if score < best_score:
				best_score = score
				best = Vector2i(posmod(x0, ring), top - SIZE.y)
	return best
