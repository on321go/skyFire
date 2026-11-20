class_name FabricatorSite
## Where the drones set the fabricator down (tech spec M4D section 3): beside the pad the
## ship stands on, on the side with the flatter ground, and clear of the largest ship the
## blueprint grid allows, so no ship built on the pad can ever stand on it. Pure: the
## caller says where the ground is.

const SIZE := Vector2i(3, 2)          # the machine, tiles
const GRID_TILES := Vector2i(28, 20)  # the largest ship the blueprint allows: 14 x 10 hull cells, every hull on the concept sheets (F Ark is 13 x 7; H Longhaul on its tail 4 x 9). It was 8 x 7 until Joey, 2026-11-20
const MARGIN := 2                     # tiles kept between that ship and the machine
const REACH := 8                      # how many places are tried on each side, going outward
const STEP_COST := 4.0                # a tile of unevenness under the machine weighs this much ...
const FOOT_COST := 1.0                # ... a tile above or below the pad's foot this much ...
const FAR_COST := 0.5                 # ... and a tile further out this much


## How far out from the pad's edge the machine must begin, tiles.
static func keep_out(pad_width: int) -> int:
	return maxi(GRID_TILES.x - pad_width, 0) / 2 + MARGIN


## True if a machine at `cell` stands outside the pad's keep-out, either side (x wraps).
static func clear_of(pad: Rect2i, ring: int, cell: Vector2i) -> bool:
	var keep := keep_out(pad.size.x)
	var off := posmod(cell.x - pad.position.x + ring / 2, ring) - ring / 2      # its left edge from the pad's, the short way round
	return off + SIZE.x <= -keep or off >= pad.size.x + keep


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
