class_name Laser extends Node2D
## The mining laser (tech spec section 7). A grid walk over tile data, per-cell damage,
## crack overlay and beam. A child of its astronaut, which calls update() once per tick.

const CRACK_POOL := 16
const DECAY_PASS_S := 1.0
const TIP_PX := 2.0
const ASSIST_STEP_DEG := 1.0

var player_id: int = 0

var _damage: Dictionary[Vector2i, float] = {}      # canonical cell -> 0..1
var _last_hit: Dictionary[Vector2i, float] = {}    # canonical cell -> _clock when last cut
var _clock: float = 0.0
var _decay_in: float = DECAY_PASS_S
var _cracks: Array[Sprite2D] = []
var _beam_on: bool = false
var _beam_end := Vector2.ZERO                      # local
var _flicker: bool = false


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


## One tick of the laser. `origin` is the muzzle in world pixels, `aim` the stick vector.
## `firing` is false when the stick is below the threshold or the suit is out of energy.
func update(delta: float, origin: Vector2, aim: Vector2, firing: bool) -> void:
	_clock += delta
	_decay_in -= delta
	if _decay_in <= 0.0:
		_decay_in = DECAY_PASS_S
		_decay()
	_beam_on = firing
	if firing:
		var t := Game.t
		var r := _cast(origin, aim.normalized(), t)
		_beam_end = to_local(r["point"])
		_flicker = not _flicker
		if r["hit"]:
			_cut(delta, r["cell"], t)
	_place_cracks()
	queue_redraw()


func _cast(origin: Vector2, dir: Vector2, t: Tunables) -> Dictionary:
	var r := GridRay.cast(origin, dir, t.laser_range, Game.is_solid)
	if r["hit"]:
		return r
	# Aim assist: thumbs are imprecise. Nearest angle first, either side.
	var k := ASSIST_STEP_DEG
	while k <= t.aim_assist_deg:
		for side: float in [1.0, -1.0]:
			var near := GridRay.cast(origin, dir.rotated(deg_to_rad(k * side)), t.laser_range, Game.is_solid)
			if near["hit"]:
				return near
		k += ASSIST_STEP_DEG
	return r


func _cut(delta: float, hit_cell: Vector2i, t: Tunables) -> void:
	var cell := WorldCoords.wrap_cell(hit_cell, Game.planet.ring_tiles())
	var def := Game.tile_def(Game.tile(cell))
	if def.min_laser_tier > t.laser_tier:
		return                                     # too hard: no damage (spark and dull tone: step 8b)
	var d: float = _damage.get(cell, 0.0) + delta * t.laser_power / def.hardness_s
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


func _on_tile_changed(cell: Vector2i, _old_id: int, _new_id: int, _by: int) -> void:
	_damage.erase(cell)
	_last_hit.erase(cell)


func _place_cracks() -> void:
	var ring := float(Game.planet.ring_px())
	var i := 0
	for cell: Vector2i in _damage:
		if i >= CRACK_POOL:
			break
		var s := _cracks[i]
		var px := WorldCoords.cell_to_px(cell)
		px.x += roundf((global_position.x - px.x) / ring) * ring    # the copy of the cell nearest us
		s.position = px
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
	draw_line(Vector2.ZERO, _beam_end, c, 1.0)
	if _flicker:
		draw_rect(Rect2(_beam_end - Vector2(TIP_PX, TIP_PX) * 0.5, Vector2(TIP_PX, TIP_PX)), Game.t.color_astronaut)
