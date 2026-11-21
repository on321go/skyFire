class_name Salvage extends Node2D
## Watches everything buried that Structures placed, bar the base: the crashed ship's three
## hull sections and the sites (Sites: parts, the pod, the loot wreck). A site is found,
## shown, detected and dug out exactly as a section is, but only the sections count
## towards SHIP PARTS n/3 and wake the drones; a site dug out says so in a line of its own
## (Events.site_uncovered).
##   found:     a player first comes within Tunables.find_radius_tiles of a section while
##              some of its hull shows. A soft bell; Events.section_found.
##   progress:  while a player is that close to a section that is not dug out yet, the HUD
##              shows how far along it is. Events.section_progress.
##   signal:    the detector. How close each player is to the nearest section still to dig
##              (a site only once all three sections are dug out),
##              as 0 to SIGNAL_BARS bars with no direction: a game of warmer and colder.
##              Events.section_signal.
##   uncovered: Tunables.uncover_fraction of the tiles touching its hull are open air.
##              Fanfare; Events.section_uncovered; the HUD count goes up and the section
##              becomes a recharge point.
## "Uncovered" is read from the tiles, so it survives a reload by itself. "Found" only
## decides whether the bell rings again, and is not saved.
## Sits before ChunkManager in the scene, so recharge rings draw behind the terrain.

const SIGNAL_BARS := 5

var _found: Dictionary[int, bool] = {}
var _points: Dictionary[int, RechargePoint] = {}     # section index -> its recharge point, once uncovered
var _homes: Dictionary[int, float] = {}              # section index -> canonical x of that point
var _dirty: Dictionary[int, bool] = {}               # sections with a tile changed near them
var _shown: Dictionary[int, String] = {}             # player id -> the progress last sent for them
var _bars: Dictionary[int, int] = {}                 # player id -> the signal last sent for them
var _tick := 0
var _started := false                                # false during the first check: no sounds for what was already dug out
var _fanfare := AudioStreamPlayer.new()
var _bell := AudioStreamPlayer.new()


func _ready() -> void:
	_fanfare.stream = SfxBuilder.fanfare()
	_bell.stream = SfxBuilder.chime()
	add_child(_fanfare)
	add_child(_bell)
	Events.tile_changed.connect(_on_tile_changed)
	for i in range(1, Game.edits.sampler.structures.placements.size()):
		_dirty[i] = true                             # first pass: one may already be dug out


## How many of the crashed ship's sections are dug out (the sites are not counted).
func uncovered_count() -> int:
	var n := 0
	for i: int in _points:
		if not Structures.is_site(i):
			n += 1
	return n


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
	_started = true
	for p in Game.players:
		var cell := WorldCoords.px_to_cell(p.position)
		var nearest := -1                            # the closest section still to dig that this player is beside
		var closest := -1                            # tiles to the closest section still to dig, however far
		# The detector answers to the crashed ship's sections alone until all three are dug
		# out (the drones wake), and to the sites after (Joey, 2026-11-21: "guide the players
		# to assembling the anvil first ... then ship part finding afterwords").
		var sites_too := uncovered_count() >= Structures.SECTIONS - 1
		for i in range(1, st.placements.size()):
			if _points.has(i):
				continue
			if (sites_too or not Structures.is_site(i)) and (closest < 0 or st.distance_to(i, cell) < closest):
				closest = st.distance_to(i, cell)
			if st.distance_to(i, cell) > Game.t.find_radius_tiles:
				continue
			if not _found.has(i) and Game.edits.section_showing(i):
				_find(i)
			if _found.has(i) and (nearest < 0 or st.distance_to(i, cell) < st.distance_to(nearest, cell)):
				nearest = i
		var id := &"" if nearest < 0 else st.placements[nearest].id
		var progress := 0.0 if nearest < 0 else minf(Game.edits.section_uncovered(nearest) / Game.t.uncover_fraction, 1.0)
		var key := "%s %.3f" % [id, progress]
		if _shown.get(p.player_id, " 0.000") != key:
			_shown[p.player_id] = key
			Events.section_progress.emit(p.player_id, id, progress)
		var bars := -1
		if closest >= 0:
			var strength := 1.0 - float(closest) / p.stats.detector_range_tiles
			bars = 0 if strength <= 0.0 else clampi(ceili(strength * SIGNAL_BARS), 1, SIGNAL_BARS)
		if _bars.get(p.player_id, -2) != bars:
			_bars[p.player_id] = bars
			Events.section_signal.emit(p.player_id, bars)


func _find(i: int) -> void:
	_found[i] = true
	_play(_bell, 0.8)
	Events.section_found.emit(Game.edits.sampler.structures.placements[i].id)


func _uncover(i: int) -> void:
	_found[i] = true
	var st := Game.edits.sampler.structures
	var p := st.placements[i]
	Game.sections.advance(p.id, SectionState.DUG_OUT)        # no effect on a section already further along
	var point := RechargePoint.new()
	point.position = WorldCoords.cell_to_px(p.cell) + Vector2(p.size * WorldCoords.TILE_PX) * 0.5
	_homes[i] = point.position.x
	_points[i] = point
	add_child(point)
	if _started:
		_play(_fanfare, 1.0)
	if Structures.is_site(i):
		Events.site_uncovered.emit(p.id)
	else:
		Events.section_uncovered.emit(p.id, uncovered_count(), Structures.SECTIONS - 1)


func _play(sound: AudioStreamPlayer, pitch: float) -> void:
	sound.volume_db = Game.t.sfx_volume_db
	sound.pitch_scale = pitch
	sound.play()
