class_name LiftPath
## The way out for a big ship part the drones are lifting (tech spec M4 section 4): a
## straight shaft from where the part lies to open sky, as wide as the part. No path is
## searched for: the part rises while the ground over it is open and waits when it is not,
## and the player digs what is in the way (the drones light it).
##
## The part is carried turned to its narrowest: the engines, 12 x 2 as they lie, go up on
## end, 2 wide. So before anything rises the part has to be stood up where it lies:
## `start_rect` is where it stands, and the ground inside that rectangle is in the way too.
## Pure: the world is asked through `is_solid`, a Callable(cell: Vector2i) -> bool that
## must answer false for the part's own tiles and wrap x itself.


## How a part of `size` tiles (as it lies) is carried: {"size": Vector2i, "turns": int}.
## One quarter turn if that makes it narrower; a square or a part already upright is left.
static func carry(size: Vector2i) -> Dictionary:
	if size.x > size.y:
		return {"size": Vector2i(size.y, size.x), "turns": 1}
	return {"size": size, "turns": 0}


## Where the part stands before it rises: its carried size, centred on the middle of
## where it lies, its bottom on the bottom row of where it lies.
static func start_rect(lying_cell: Vector2i, lying_size: Vector2i) -> Rect2i:
	var c: Vector2i = carry(lying_size)["size"]
	return Rect2i(lying_cell.x + (lying_size.x - c.x) / 2, lying_cell.y + lying_size.y - c.y, c.x, c.y)


## A whole ship is not carried up a shaft as wide as itself: it is shrunk to its crate
## where it lies and the crate rises (docs/tech-spec-ships.md section 4: the Heavy's shaft
## would be 14 tiles wide). Where the crate starts: CRATE_TILES, in the middle of where
## the ship lies. The ground inside it must be open before the ship is packed, as a part's
## standing place must.
const CRATE_TILES := Vector2i(2, 1)
static func crate_rect(lying_cell: Vector2i, lying_size: Vector2i) -> Rect2i:
	return Rect2i(lying_cell + (lying_size - CRATE_TILES) / 2, CRATE_TILES)


## The part's rectangle once it has risen `rise` whole tiles.
static func risen(start: Rect2i, rise: int) -> Rect2i:
	return Rect2i(start.position - Vector2i(0, rise), start.size)


## The solid cells in the way of a part at `rect`: inside it (it cannot stand there yet)
## and in the `look_rows` rows over it, lowest row first: what the drones light.
static func blocked(rect: Rect2i, look_rows: int, is_solid: Callable) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(rect.end.y - 1, rect.position.y - look_rows - 1, -1):
		for x in range(rect.position.x, rect.end.x):
			if is_solid.call(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## True when nothing solid is inside `rect`: the part can stand (or be) there.
static func fits(rect: Rect2i, is_solid: Callable) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if is_solid.call(Vector2i(x, y)):
				return false
	return true


## How many rows straight over `rect` are open across its whole width, counted up to
## `cap` (or up to `top_row`, above which there is only sky and every row is open).
static func room(rect: Rect2i, cap: int, top_row: int, is_solid: Callable) -> int:
	var n := 0
	var y := rect.position.y - 1
	while n < cap:
		if y >= top_row:
			for x in range(rect.position.x, rect.end.x):
				if is_solid.call(Vector2i(x, y)):
					return n
		n += 1
		y -= 1
	return n


## How far the part may rise from `rect` now, in whole tiles: the open rows over it less
## the `clearance` the drones keep under a roof. Above ground there is no roof to keep
## clear of, so a part with open sky over it may always rise `cap`.
static func may_rise(rect: Rect2i, clearance: int, cap: int, top_row: int, is_solid: Callable) -> int:
	if open_sky(rect, top_row, is_solid):
		return cap
	return clampi(room(rect, cap + clearance, top_row, is_solid) - clearance, 0, cap)


## True when nothing solid is anywhere over `rect`, right up to `top_row`: it is out.
static func open_sky(rect: Rect2i, top_row: int, is_solid: Callable) -> bool:
	for y in range(rect.position.y - 1, top_row - 1, -1):
		for x in range(rect.position.x, rect.end.x):
			if is_solid.call(Vector2i(x, y)):
				return false
	return true
