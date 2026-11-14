class_name Salvage extends Node2D
## Watches the crashed ship's buried hull sections (Structures; every placement but the base).
##   found:     a player comes within Tunables.find_radius_tiles of a section while some of
##              its hull shows. Events.section_found; the HUD counts these.
##   uncovered: Tunables.uncover_fraction of the tiles around it are open air.
##              Events.section_uncovered; the section becomes a recharge point.
## "Uncovered" is read from the tiles, so it survives a reload by itself. "Found" is only
## remembered for the session: the save (step 11) must store it.
## Sits before ChunkManager in the scene, so recharge rings draw behind the terrain.

var _found: Dictionary[int, bool] = {}
var _points: Dictionary[int, RechargePoint] = {}     # section index -> its recharge point, once uncovered
var _homes: Dictionary[int, float] = {}              # section index -> canonical x of that point
var _dirty: Dictionary[int, bool] = {}               # sections with a tile changed near them
var _tick := 0
var _sound := AudioStreamPlayer.new()


func _ready() -> void:
	_sound.stream = SfxBuilder.fanfare()
	_sound.max_polyphony = 2
	add_child(_sound)
	Events.tile_changed.connect(_on_tile_changed)
	for i in range(1, Game.edits.sampler.structures.placements.size()):
		_dirty[i] = true                             # first pass: one may already be dug out


func found_count() -> int:
	return _found.size()


func _on_tile_changed(cell: Vector2i, _old_id: int, _new_id: int, _by: int) -> void:
	var st := Game.edits.sampler.structures
	for i in range(1, st.placements.size()):
		if st.distance_to(i, cell) <= 1:
			_dirty[i] = true


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % Game.t.salvage_check_ticks == 0:
		_check()
	# Keep each recharge ring at whichever copy of it is nearest the view (it may be across the seam).
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var ring := float(Game.planet.ring_px())
	for i: int in _points:
		_points[i].position.x = _homes[i] + roundf((cam.get_screen_center_position().x - _homes[i]) / ring) * ring


func _check() -> void:
	var st := Game.edits.sampler.structures
	for i in range(1, st.placements.size()):
		if not _points.has(i) and _dirty.has(i):
			_dirty.erase(i)
			if Game.edits.section_uncovered(i) >= Game.t.uncover_fraction:
				_uncover(i)
		if not _found.has(i) and _player_near(i) and Game.edits.section_showing(i):
			_find(i)


func _player_near(i: int) -> bool:
	var st := Game.edits.sampler.structures
	for p in Game.players:
		if st.distance_to(i, WorldCoords.px_to_cell(p.position)) <= Game.t.find_radius_tiles:
			return true
	return false


func _find(i: int) -> void:
	_found[i] = true
	var st := Game.edits.sampler.structures
	_play(1.0)
	Events.section_found.emit(st.placements[i].id, _found.size(), st.placements.size() - 1)


func _uncover(i: int) -> void:
	if not _found.has(i):
		_find(i)
	var p := Game.edits.sampler.structures.placements[i]
	var point := RechargePoint.new()
	point.position = WorldCoords.cell_to_px(p.cell) + Vector2(p.size * WorldCoords.TILE_PX) * 0.5
	_homes[i] = point.position.x
	_points[i] = point
	add_child(point)
	_play(0.75)
	Events.section_uncovered.emit(p.id)


func _play(pitch: float) -> void:
	_sound.volume_db = Game.t.sfx_volume_db
	_sound.pitch_scale = pitch
	_sound.play()
