class_name GateOutline extends Node2D
## Ground the player's laser cannot cut is outlined in the colour of the laser that could
## (Joey, 2026-11-18: "a slight outline to the [soil] that cannot be affected by the laser
## with the type of laser color upgrade you need"). Dots, not a line, along the edge of the
## too-hard ground, wherever it meets ground or air the laser can deal with. Ground nothing
## cuts (bedrock, hull) is not marked. With the hardness ladder (Gate) that is also the
## deeper bands of hard rock and the single tile round a buried part that is locked. It goes away as soon as a good enough laser is worn.
##
## Looking at every tile on screen each frame would cost too much, so a few rows are
## looked at each physics tick and the whole view is gone over about eight times a second.

const ROWS_PER_TICK := 3
const MARGIN_TILES := 2           # looked at beyond the view's edge, so nothing pops in
const DOT_EVERY := 3              # px between dots along an edge
const INSET := 1                  # px inside the tile, clear of the tile's own outline

# Row (tile y) -> [x, edges, rarity, ...] for each marked cell in it; x is as the view saw it.
var _rows: Dictionary[int, PackedInt32Array] = {}
var _next_row: int = 0
var _left: int = 0
var _right: int = 0
var _top: int = 0
var _bottom: int = 0


func _physics_process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or Game.players.is_empty():
		return
	var size := get_viewport_rect().size / cam.zoom
	var origin := cam.get_screen_center_position() - size * 0.5
	_left = floori(origin.x / WorldCoords.TILE_PX) - MARGIN_TILES
	_right = floori((origin.x + size.x) / WorldCoords.TILE_PX) + MARGIN_TILES
	_top = floori(origin.y / WorldCoords.TILE_PX) - MARGIN_TILES
	_bottom = floori((origin.y + size.y) / WorldCoords.TILE_PX) + MARGIN_TILES
	for y: int in _rows.keys():                  # rows that have left the view
		if y < _top or y > _bottom:
			_rows.erase(y)
	if _next_row < _top or _next_row > _bottom:
		_next_row = _top
	var tier := Game.players[0].stats.laser_tier
	# One strip of rows, with a row above and below and a column either side, read once.
	var width := _right - _left + 3
	var need := PackedInt32Array()
	need.resize(width * (ROWS_PER_TICK + 2))
	for ry in ROWS_PER_TICK + 2:
		for rx in width:
			need[ry * width + rx] = _needed(Vector2i(_left - 1 + rx, _next_row - 1 + ry), tier)
	for ry in range(1, ROWS_PER_TICK + 1):
		var marks := PackedInt32Array()
		for rx in range(1, width - 1):
			var mine := need[ry * width + rx]
			if mine < 0:
				continue
			var edges := 0
			if need[(ry - 1) * width + rx] != mine:
				edges |= TileAtlasBuilder.UP
			if need[ry * width + rx + 1] != mine:
				edges |= TileAtlasBuilder.RIGHT
			if need[(ry + 1) * width + rx] != mine:
				edges |= TileAtlasBuilder.DOWN
			if need[ry * width + rx - 1] != mine:
				edges |= TileAtlasBuilder.LEFT
			if edges != 0:
				marks.append(_left - 1 + rx)
				marks.append(edges)
				marks.append(mine)
		var y := _next_row - 1 + ry
		if marks.is_empty():
			_rows.erase(y)
		else:
			_rows[y] = marks
	_next_row += ROWS_PER_TICK
	queue_redraw()


## The rarity of laser a cell needs if this laser's tier cannot cut it, else -1.
func _needed(cell: Vector2i, tier: int) -> int:
	var want := Game.tier_at(cell)
	if want >= Gate.UNBREAKABLE and Game.sealed_tier(cell) > 0:      # a shut wreck's hull: the laser that opens its hold
		want = Game.sealed_tier(cell)
	return SuitStats.rarity_for_tier(want) if want > tier else -1


func _draw() -> void:
	var px := float(WorldCoords.TILE_PX)
	var far := px - 1.0 - INSET
	for y: int in _rows:
		var marks := _rows[y]
		for i in range(0, marks.size(), 3):
			var at := Vector2(marks[i], y) * px
			var edges := marks[i + 1]
			var c := Rarity.color(Game.t, marks[i + 2])
			for d in range(1, WorldCoords.TILE_PX, DOT_EVERY):
				if edges & TileAtlasBuilder.UP:
					draw_rect(Rect2(at + Vector2(d, INSET), Vector2.ONE), c)
				if edges & TileAtlasBuilder.DOWN:
					draw_rect(Rect2(at + Vector2(d, far), Vector2.ONE), c)
				if edges & TileAtlasBuilder.LEFT:
					draw_rect(Rect2(at + Vector2(INSET, d), Vector2.ONE), c)
				if edges & TileAtlasBuilder.RIGHT:
					draw_rect(Rect2(at + Vector2(far, d), Vector2.ONE), c)
