class_name GlowCharge extends RefCounted
## Glow crystals run down (Joey, 2026-11-19; tech spec M4 section 3). A crystal holds a
## charge; recharging beside it takes the charge out, and a spent crystal is dim: it
## recharges nobody until it has regrown. Only crystals that are not full are remembered.
## Not saved: every crystal is full when the game is loaded. Time is handed in, in seconds.

var _left: Dictionary[Vector2i, float] = {}       # cell -> charge still held, for crystals partly used
var _dim_at: Dictionary[Vector2i, float] = {}     # cell -> when it ran out


## True while a spent crystal has not yet regrown.
func is_dim(cell: Vector2i, now: float, regrow_s: float) -> bool:
	return _dim_at.has(cell) and now - _dim_at[cell] < regrow_s


func any_dim() -> bool:
	return not _dim_at.is_empty()


## What a crystal still holds: `capacity` if untouched or regrown, 0 if dim.
func held(cell: Vector2i, capacity: float, now: float, regrow_s: float) -> float:
	if _dim_at.has(cell):
		return 0.0 if now - _dim_at[cell] < regrow_s else capacity
	return _left.get(cell, capacity)


## Takes up to `amount` from the crystals in `cells`, in the order given (nearest first).
## Returns what they gave. Those that ran out are appended to `went_dim`.
func drain(cells: Array[Vector2i], amount: float, capacity: float, now: float, regrow_s: float, went_dim: Array[Vector2i]) -> float:
	var got := 0.0
	for cell in cells:
		if got >= amount:
			break
		var has := held(cell, capacity, now, regrow_s)
		if has <= 0.0:
			continue
		_dim_at.erase(cell)                          # regrown: it starts again from full
		var take := minf(has, amount - got)
		got += take
		if has - take <= 0.0001:
			_left.erase(cell)
			_dim_at[cell] = now
			went_dim.append(cell)
		else:
			_left[cell] = has - take
	return got


## The crystals that have regrown since they were last asked about: forgotten here, so
## each is reported once (for redrawing).
func regrown(now: float, regrow_s: float) -> Array[Vector2i]:
	var back: Array[Vector2i] = []
	for cell: Vector2i in _dim_at:
		if now - _dim_at[cell] >= regrow_s:
			back.append(cell)
	for cell in back:
		_dim_at.erase(cell)
	return back


## A crystal that no longer exists (mined).
func forget(cell: Vector2i) -> void:
	_left.erase(cell)
	_dim_at.erase(cell)


func clear() -> void:
	_left.clear()
	_dim_at.clear()
