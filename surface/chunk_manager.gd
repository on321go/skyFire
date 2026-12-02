class_name ChunkManager extends Node2D
## Keeps the chunks covering the view (plus a one-chunk margin) alive. Generation runs on
## WorkerThreadPool; at most one finished chunk is drawn per physics tick.
##
## Chunks are keyed by canonical coordinate (x wrapped to the ring) but positioned at the
## unwrapped chunk x nearest the view, which is what makes the ring seam invisible.

const MARGIN := 1

var live_count: int:
	get: return _live.size()
var pending_count: int:
	get: return _pending.size()
var pool_count: int:
	get: return _pool.size()
var last_apply_ms: float = 0.0
var max_apply_ms: float = 0.0

var _view := Rect2()
const GLOW_CHECK_TICKS := 30    # how often spent glow crystals are checked for regrowth
var _glow_tick := 0
var _live: Dictionary[Vector2i, Chunk] = {}                 # canonical coord -> node
var _pending: Dictionary[Vector2i, int] = {}                # canonical coord -> task id
var _ready_data: Dictionary[Vector2i, PackedByteArray] = {} # generated, waiting to be drawn
var _ready_rows: Dictionary[Vector2i, PackedInt32Array] = {} # surface rows for the same chunks
var _wanted: Dictionary[Vector2i, int] = {}                 # canonical coord -> unwrapped chunk x
var _pool: Array[Chunk] = []
var _bare: Dictionary[Vector2i, bool] = {}                  # space: canonical coord -> no body reaches into this chunk
var _mutex := Mutex.new()
var _results: Array[Dictionary] = []                        # worker -> main, guarded by _mutex


## The visible world rectangle in (unwrapped) pixels. Call once per physics tick.
func set_view(rect: Rect2) -> void:
	_view = rect


const _SELF_AND_NEIGHBOURS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


func _ready() -> void:
	Events.tile_changed.connect(_on_tile_changed)
	Events.glow_changed.connect(_on_glow_changed)
	Events.section_lifted.connect(_on_section_lifted)
	Events.wreck_opened.connect(_on_section_lifted)  # every cell of the wreck is drawn afresh: all of its hull shows now


## A section has left the ground: every cell its art covered is drawn afresh (the fins and
## bells that hung off it are not tiles, so no tile change redraws them).
func _on_section_lifted(index: int) -> void:
	var rect := ArtProvider.wreck_rect(index)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := WorldCoords.wrap_cell(Vector2i(x, y), Game.planet.ring_tiles())
			var coord := WorldCoords.cell_to_chunk(c)
			if _live.has(coord):
				_live[coord].has_wreck_art()         # a ship of another shape may reach into a chunk the last one did not
				_live[coord].redraw(WorldCoords.cell_to_local(c))


## A glow crystal went dim or regrew: its chunk draws its crystals afresh.
func _on_glow_changed(cell: Vector2i) -> void:
	var coord := WorldCoords.wrap_chunk(WorldCoords.cell_to_chunk(cell), Game.planet.ring_chunks)
	if _live.has(coord):
		_live[coord].notify_runtime_tile_data_update()


## Redraw the changed cell in its chunk, and in any neighbouring chunk whose apron holds it.
func _on_tile_changed(cell: Vector2i, _old_id: int, new_id: int, _by: int) -> void:
	var chunk := WorldCoords.cell_to_chunk(cell)
	var local := WorldCoords.cell_to_local(cell)
	for d in _SELF_AND_NEIGHBOURS:
		var seen_at := local - d * WorldCoords.CHUNK_TILES     # the cell in chunk + d's local space
		if not _in_apron(seen_at):
			continue
		var coord := WorldCoords.wrap_chunk(chunk + d, Game.planet.ring_chunks)
		if _live.has(coord):
			_live[coord].write(seen_at, new_id)
	# Hull tiles show or hide by the air near them, further than the neighbours redrawn above.
	var r := Game.edits.sampler.structures.reveal
	if not Game.edits.sampler.structures.touches(cell - Vector2i(r, r), r * 2 + 1):
		return
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := WorldCoords.wrap_cell(cell + Vector2i(dx, dy), Game.planet.ring_tiles())
			if Game.edits.sampler.structures.index_at(c) < 0:
				continue
			var coord := WorldCoords.cell_to_chunk(c)
			if _live.has(coord):
				_live[coord].redraw(WorldCoords.cell_to_local(c))


static func _in_apron(local: Vector2i) -> bool:
	return local.x >= -1 and local.y >= -1 and local.x <= WorldCoords.CHUNK_TILES and local.y <= WorldCoords.CHUNK_TILES


## Generated data with every edit laid over it, apron included. Done at draw time, so a
## chunk that was generating while tiles changed still comes out current.
func _with_edits(coord: Vector2i, data: PackedByteArray) -> PackedByteArray:
	for d in _SELF_AND_NEIGHBOURS:
		var pairs := Game.edits.chunk_edits(WorldCoords.wrap_chunk(coord + d, Game.planet.ring_chunks))
		for i in range(0, pairs.size(), 2):
			var local := WorldCoords.index_to_local(pairs[i]) + d * WorldCoords.CHUNK_TILES
			if _in_apron(local):
				data[WorldGen.apron_index(local)] = pairs[i + 1]
	return data


## Ring wrap: the view jumped by one ring length mid-tick. Re-place every live chunk now so
## the frame drawn after this tick is identical to the one before it.
func shift_view(dx: float) -> void:
	_view.position.x += dx
	_refresh_wanted()
	for coord: Vector2i in _live:
		if _wanted.has(coord):
			_place(_live[coord], coord)


## True when the chunk containing this world position is drawn and collidable.
func is_ready_at(px: Vector2) -> bool:
	var c := WorldCoords.px_to_chunk(px)
	if c.y < _top_row():
		return true      # open sky: nothing to load
	if _empty_space(WorldCoords.wrap_chunk(c, Game.planet.ring_chunks)):
		return true      # empty space: the same
	return _live.has(WorldCoords.wrap_chunk(c, Game.planet.ring_chunks))


func _physics_process(_delta: float) -> void:
	if _view.size == Vector2.ZERO:
		return
	_refresh_wanted()
	_unload_unwanted()
	_request_missing()
	_collect_results()
	_apply_one()
	_glow_tick += 1
	if _glow_tick % GLOW_CHECK_TICKS == 0 and Game.glow.any_dim():
		for cell in Game.glow.regrown(Game.now(), Game.t.glow_regrow_s):
			_on_glow_changed(cell)


func _exit_tree() -> void:
	for task_id: int in _pending.values():
		WorkerThreadPool.wait_for_task_completion(task_id)
	_pending.clear()


func _refresh_wanted() -> void:
	_wanted.clear()
	var c0 := WorldCoords.px_to_chunk(_view.position) - Vector2i(MARGIN, MARGIN)
	var c1 := WorldCoords.px_to_chunk(_view.end) + Vector2i(MARGIN, MARGIN)
	# Rows entirely above the highest possible terrain are all air: never build them.
	c0.y = maxi(c0.y, _top_row())
	var in_space := Game.planet.space != null
	for cy in range(c0.y, c1.y + 1):
		for ux in range(c0.x, c1.x + 1):
			var coord := Vector2i(posmod(ux, Game.planet.ring_chunks), cy)
			if in_space and _empty_space(coord):
				continue                             # most of space: never made (tech spec M6 section 5)
			_wanted[coord] = ux


## True for a chunk of space that holds nothing: no body reaches into it (its apron
## counted) and no tile in it has been changed. Always false on a planet.
func _empty_space(coord: Vector2i) -> bool:
	var space := Game.edits.sampler.space
	if space == null:
		return false
	if not _bare.has(coord):
		var origin := WorldCoords.chunk_to_cell(coord) - Vector2i.ONE
		_bare[coord] = not space.touches(origin, WorldGen.APRON_TILES) and not Game.edits.sampler.structures.touches(origin, WorldGen.APRON_TILES)
	return _bare[coord] and Game.edits.chunk_edits(coord).is_empty()


func _top_row() -> int:
	return WorldCoords.cell_to_chunk(Vector2i(0, -Game.planet.highest_ground() - 2)).y


func _unload_unwanted() -> void:
	for coord: Vector2i in _live.keys():
		if _wanted.has(coord):
			_place(_live[coord], coord)      # may have moved one ring over
		else:
			var chunk := _live[coord]
			chunk.release()
			_pool.append(chunk)
			_live.erase(coord)
	for coord: Vector2i in _ready_data.keys():
		if not _wanted.has(coord):
			_ready_data.erase(coord)
			_ready_rows.erase(coord)


func _request_missing() -> void:
	for coord: Vector2i in _wanted:
		if _live.has(coord) or _pending.has(coord) or _ready_data.has(coord):
			continue
		_pending[coord] = WorkerThreadPool.add_task(
			_generate.bind(coord, Game.planet, Game.world_seed), false, "gen_chunk")


## Worker thread. Touches nothing shared except _results, under the mutex.
func _generate(coord: Vector2i, planet: PlanetDef, world_seed: int) -> void:
	var data := WorldGen.gen_chunk(planet, world_seed, coord)
	var rows := WorldGen.surface_rows(planet, world_seed, coord.x)
	_mutex.lock()
	_results.append({"coord": coord, "data": data, "rows": rows})
	_mutex.unlock()


func _collect_results() -> void:
	_mutex.lock()
	var done := _results
	_results = []
	_mutex.unlock()
	for r in done:
		var coord: Vector2i = r["coord"]
		WorkerThreadPool.wait_for_task_completion(_pending[coord])   # already finished; frees the task
		_pending.erase(coord)
		if _wanted.has(coord):
			_ready_data[coord] = r["data"]
			_ready_rows[coord] = r["rows"]


func _apply_one() -> void:
	if _ready_data.is_empty():
		return
	# Nearest to the view centre first, so what is on screen fills in before the margin.
	var centre := _view.get_center() / WorldCoords.CHUNK_PX - Vector2(0.5, 0.5)
	var best := Vector2i.ZERO
	var best_d := INF
	for coord: Vector2i in _ready_data:
		var d := Vector2(_wanted[coord], coord.y).distance_squared_to(centre)
		if d < best_d:
			best_d = d
			best = coord
	var t0 := Time.get_ticks_usec()
	var chunk := _take_chunk()
	chunk.show_data(best, _with_edits(best, _ready_data[best]), _ready_rows[best])
	_ready_rows.erase(best)
	_place(chunk, best)
	_live[best] = chunk
	_ready_data.erase(best)
	last_apply_ms = (Time.get_ticks_usec() - t0) / 1000.0
	max_apply_ms = maxf(max_apply_ms, last_apply_ms)


func _place(chunk: Chunk, coord: Vector2i) -> void:
	chunk.position = WorldCoords.chunk_to_px(Vector2i(_wanted[coord], coord.y))


func _take_chunk() -> Chunk:
	if not _pool.is_empty():
		return _pool.pop_back()
	var chunk := Chunk.new()
	chunk.tile_set = ArtProvider.tileset()
	add_child(chunk)
	return chunk
