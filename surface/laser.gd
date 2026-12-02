class_name Laser extends Node2D
## The mining laser (tech spec section 7). A grid walk over tile data, per-cell damage,
## crack overlay and beam. A child of its astronaut, which calls update() once per tick.

const CRACK_POOL := 16
const DECAY_PASS_S := 1.0
const TIP_PX := 2.0
const ASSIST_STEP_DEG := 1.0

enum Hit { NONE, CUT, BLOCKED }

## The owner's finished numbers (SuitStats): power, tier and range come from the laser worn.
var stats: SuitStats
var player_id: int = 0

const REFUSED_REPEAT_S := 3.0   # how often the HUD is told the laser needed, while the beam stays on too-hard ground
var _refused_at: float = -100.0
## Where the beam is drawn from, in this node's space: the muzzle of the gun the astronaut
## holds. Looks only: the cut is still measured from the origin passed to update().
var beam_from := Vector2.ZERO

var _damage: Dictionary[Vector2i, float] = {}      # canonical cell -> 0..1
var _last_hit: Dictionary[Vector2i, float] = {}    # canonical cell -> _clock when last cut
var _clock: float = 0.0
var _decay_in: float = DECAY_PASS_S
var _cracks: Array[Sprite2D] = []
var _beam_on: bool = false
var _beam_end := Vector2.ZERO                      # local
var _flicker: bool = false
var _fx := LaserFx.new()
var _aim := Vector2.RIGHT                          # the beam's direction this tick
## The beam this tick, in world pixels, for things that are not tiles (creatures).
var beam_live: bool = false
var beam_start := Vector2.ZERO
var beam_stop := Vector2.ZERO


func _ready() -> void:
	var holder := Node2D.new()
	holder.top_level = true                        # world space: cracks do not follow the astronaut
	add_child(holder)
	for i in CRACK_POOL:
		var s := Sprite2D.new()
		s.texture = ArtProvider.texture(ArtProvider.CRACKS)
		s.hframes = CrackBuilder.FRAMES
		s.centered = false
		s.visible = false
		holder.add_child(s)
		_cracks.append(s)
	Events.tile_changed.connect(_on_tile_changed)
	add_child(_fx)


## One tick of the laser. `origin` is the muzzle in world pixels, `aim` the stick vector.
## `firing` is false when the stick is below the threshold or the suit is out of energy.
func update(delta: float, origin: Vector2, aim: Vector2, firing: bool) -> void:
	_clock += delta
	_decay_in -= delta
	if _decay_in <= 0.0:
		_decay_in = DECAY_PASS_S
		_decay()
	_beam_on = firing
	var state := Hit.NONE
	var point := origin
	var dir := aim.normalized()
	_aim = dir
	if firing:
		var t := Game.t
		var r := _cast(origin, dir, t)
		point = r["point"]
		_beam_end = to_local(point)
		_flicker = not _flicker
		if r["hit"]:
			state = _cut(delta, r["cell"], t)
	_fx.show_hit(delta, state, point, dir)
	beam_live = firing
	beam_start = origin
	beam_stop = point
	_place_cracks()
	queue_redraw()


func _cast(origin: Vector2, dir: Vector2, t: Tunables) -> Dictionary:
	var r := GridRay.cast(origin, dir, stats.laser_range, Game.is_solid)
	if r["hit"]:
		return r
	# Aim assist: thumbs are imprecise. Nearest angle first, either side.
	var k := ASSIST_STEP_DEG
	while k <= t.aim_assist_deg:
		for side: float in [1.0, -1.0]:
			var near := GridRay.cast(origin, dir.rotated(deg_to_rad(k * side)), stats.laser_range, Game.is_solid)
			if near["hit"]:
				return near
		k += ASSIST_STEP_DEG
	return r


func _cut(delta: float, hit_cell: Vector2i, t: Tunables) -> Hit:
	var cell := WorldCoords.wrap_cell(hit_cell, Game.planet.ring_tiles())
	var def := Game.tile_def(Game.tile(cell))
	var tier := Game.tier_at(cell)                # the tile's type, its depth and any part buried in it (Gate)
	if tier > stats.laser_tier:
		var sealed := Game.sealed_tier(cell)          # a shut wreck's hull: say the laser that opens its hold
		var need := SuitStats.rarity_for_tier(sealed if sealed > stats.laser_tier else tier)
		if need >= 0 and _clock >= _refused_at + REFUSED_REPEAT_S:
			_refused_at = _clock
			Events.laser_refused.emit(player_id, need)
		return Hit.BLOCKED                         # too hard: no damage; the fx teach the gate
	_wear(cell, delta, def)
	if stats.has_perk(&"wide_beam"):               # the two tiles either side of the beam's line take the same, if this laser can cut them
		var across := Vector2i(0, 1) if absf(_aim.x) >= absf(_aim.y) else Vector2i(1, 0)
		for side: Vector2i in [across, -across]:
			var beside := WorldCoords.wrap_cell(cell + side, Game.planet.ring_tiles())
			if Game.is_solid(beside) and Game.tier_at(beside) <= stats.laser_tier:
				_wear(beside, delta, Game.tile_def(Game.tile(beside)))
	return Hit.CUT


## One tick of beam on one tile: its damage grows, and at full it breaks.
func _wear(cell: Vector2i, delta: float, def: TileDef) -> void:
	var d: float = _damage.get(cell, 0.0) + delta * stats.laser_power / def.hardness_s
	if d >= 1.0:
		Game.set_tile(cell, WorldGen.Tile.AIR, player_id)   # _on_tile_changed clears the entry
	else:
		_damage[cell] = d
		_last_hit[cell] = _clock


func _decay() -> void:
	for cell: Vector2i in _last_hit.keys():
		if _clock - _last_hit[cell] >= Game.t.damage_decay_s:
			_damage.erase(cell)
			_last_hit.erase(cell)


func _on_tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int) -> void:
	_damage.erase(cell)
	_last_hit.erase(cell)
	if by == player_id and new_id == WorldGen.Tile.AIR:
		_fx.burst(_nearest_px(cell) + Vector2(WorldCoords.TILE_PX, WorldCoords.TILE_PX) * 0.5, Game.tile_def(old_id))


## Top-left pixel of the copy of `cell` nearest this laser (cells are canonical; we may be
## standing just across the seam from it).
func _nearest_px(cell: Vector2i) -> Vector2:
	var ring := float(Game.planet.ring_px())
	var px := WorldCoords.cell_to_px(cell)
	px.x += roundf((global_position.x - px.x) / ring) * ring
	return px


func _place_cracks() -> void:
	var i := 0
	for cell: Vector2i in _damage:
		if i >= CRACK_POOL:
			break
		var s := _cracks[i]
		s.position = _nearest_px(cell)
		s.frame = clampi(int(_damage[cell] * CrackBuilder.FRAMES), 0, CrackBuilder.FRAMES - 1)
		s.visible = true
		i += 1
	while i < CRACK_POOL:
		_cracks[i].visible = false
		i += 1


func _draw() -> void:
	if not _beam_on:
		return
	var c := Game.t.color_line
	draw_line(beam_from, _beam_end, c, 1.0)
	if _flicker:
		draw_rect(Rect2(_beam_end - Vector2(TIP_PX, TIP_PX) * 0.5, Vector2(TIP_PX, TIP_PX)), Game.t.color_astronaut)
