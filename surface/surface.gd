extends Node2D
## The on-foot world scene: chunk streaming, one astronaut, follow camera.
## Left mouse aims and fires on desktop. R refills energy (debug). Shift+N wipes the save and starts again (debug). L cycles the astronaut look (debug).
## ` (backtick) or F4 toggles the free-fly debug camera (the astronaut's input is paused while it is on).

const STATS_WINDOW_S := 2.0

@onready var _chunks: ChunkManager = $ChunkManager
@onready var _astronaut: Astronaut = $Astronaut
@onready var _camera: FollowCamera = $FollowCamera
@onready var _debug_camera: Camera2D = $DebugCamera
@onready var _stats: Label = $DebugLayer/Stats
@onready var _touch: CanvasLayer = $TouchLayer
@onready var _ship: RechargePoint = $CrashedShip
@onready var _hub: Hub = $Hub

var _ship_home := Vector2.ZERO     # canonical position

var _input_source := LocalInputSource.new()
var _worst_ms: float = 0.0
var _shown_worst_ms: float = 0.0
var _window_s: float = 0.0
var _gen_print := ""


func _ready() -> void:
	# Determinism fingerprint: must read d10bfaf1 on every platform for seed 1 with stock dials.
	_gen_print = WorldGen.chunk_md5(Game.planet, 1, Vector2i(5, 3)).left(8)
	print("[gen] seed-1 chunk (5,3) md5 ", _gen_print)
	add_child(LandingMarks.new())                # a landing ground's posts and names: nothing on a planet without grounds
	var base := Game.edits.sampler.structures.find(&"base")
	var ship_x := base.cell.x + base.size.x / 2
	_ship_home = WorldCoords.cell_to_px(base.cell) + Vector2(base.size * WorldCoords.TILE_PX) * 0.5
	_ship.position = _ship_home
	var x := WorldCoords.wrap_x(ship_x + Game.t.spawn_offset, Game.planet.ring_tiles())   # the base may sit at the seam
	var feet := WorldCoords.cell_to_px(Vector2i(x, Game.surface_y(x))) + Vector2(WorldCoords.TILE_PX * 0.5, 0.0)
	_astronaut.position = feet - Vector2(0.0, Astronaut.HALF_H + 1.0)
	var saved := Save.player_state(_astronaut.player_id)
	if not saved.is_empty():
		_astronaut.position = Vector2(saved.get("x", _astronaut.position.x), saved.get("y", _astronaut.position.y))
		if saved.get("pack") is Dictionary:
			_astronaut.pack.load_data(saved["pack"])
		if saved.get("suit") is Array:
			_astronaut.suit.load_data(saved["suit"])
		if saved.has("look"):
			_astronaut.look = int(saved["look"])
		_astronaut.refresh_stats()                 # before the energy: a battery raises what it can hold
		_astronaut.set_energy(saved.get("energy", Game.t.energy_max))
	if Game.flight_arriving() and LandingGrounds.has(Game.planet):      # back from a flight: beside the place his ship comes down on
		var flown: StandingShip = Game.flight.get("ship")
		var wide: Vector2i = ShipSpecs.footprint((flown.plan if flown != null else Game.pad_plan()).spec())["size"]
		var col: int
		if Game.flight["at"] == StandingShip.OPEN:   # in the open: by where it came down, or (back where it stood) by where it stands
			col = (int(Game.flight["x"]) + wide.x / 2 if Game.flight.has("x") else flown.cell.x + wide.x) + LandingGrounds.STAND_CLEAR
		else:
			col = LandingGrounds.ship_cell(Game.planet, int(Game.flight["to"]), Game.flight["at"], wide, Game.edits.sampler).x + wide.x + LandingGrounds.STAND_CLEAR
		_astronaut.position = WorldCoords.cell_to_px(Vector2i(WorldCoords.wrap_x(col, Game.planet.ring_tiles()), Game.ground_row(col))) \
				+ Vector2(WorldCoords.TILE_PX * 0.5, -(Astronaut.HALF_H + 1.0))
	if saved.is_empty() and Save.new_look >= 0:        # a new game from the slot picker: that slot's astronaut
		_astronaut.look = Save.new_look
	# The ship's hold (M6 step 12): what its drones crated in space goes to the fabricator
	# when the ship is down on a landing ground (and when the free test ship is back);
	# a ship that came down in the open keeps it.
	if not Game.hold.is_empty() and not (Game.flight_arriving() and Game.flight.get("at") == StandingShip.OPEN):
		var went := Game.deliver_hold()
		if went > 0:
			Events.drone_news.emit.call_deferred("FROM THE SHIP'S HOLD: %d PART%s IN THE FABRICATOR" % [went, "" if went == 1 else "S"])
			Save.request_save()
	_astronaut.frozen = true
	_input_source.input = _astronaut.input
	if not DisplayServer.is_touchscreen_available() and not Game.t.debug_touch_on_desktop:
		_input_source.mouse_aim_origin = _astronaut
	add_child(_input_source)
	Game.players.append(_astronaut)
	_astronaut.ring_wrapped.connect(_on_ring_wrapped.bind(_astronaut))
	Events.tile_changed.connect(_on_tile_changed)
	Events.item_collected.connect(_on_item_collected)
	Events.player_hit.connect(func(player: int, _energy: float) -> void:
		var followed := _camera.target as Astronaut
		if followed != null and player == followed.player_id:
			_camera.nudge())
	_hub.toggled.connect(_on_hub_toggled)
	($Constructor as Constructor).toggled.connect(_on_hub_toggled)
	($Fabricator as Fabricator).toggled.connect(_on_hub_toggled)
	($DigMap as DigMap).toggled.connect(_on_hub_toggled)
	_hub.drop_requested.connect(func(item: Item) -> void: ($Pickups as Pickups).put_down(item, _astronaut.position))
	Game.scale_changed.connect(_place_stats)
	_place_stats()
	_camera.target = _astronaut
	_camera.snap_to_target()
	_hub._refresh.call_deferred()                  # the button shows how many parts a loaded pack holds
	_camera.make_current()


func _exit_tree() -> void:
	Game.players.erase(_astronaut)


func _on_ring_wrapped(shift_px: float, who: Astronaut) -> void:
	if _camera.target == who:
		_camera.shift_x(shift_px)
		if _camera.is_current():
			_chunks.shift_view(shift_px)


func _place_stats() -> void:
	_stats.visible = OS.is_debug_build()
	_stats.position = Game.safe_inset() + Vector2(4.0, 62.0)      # under the energy bar, the two ship-parts lines and the pack line


func _on_tile_changed(_cell: Vector2i, _old_id: int, new_id: int, by: int) -> void:
	var followed := _camera.target as Astronaut
	if new_id == WorldGen.Tile.AIR and followed != null and by == followed.player_id:
		_camera.nudge()


## The hub is open: the astronaut stands still and the touch sticks are out of the way.
func _on_hub_toggled(open: bool) -> void:
	_input_source.enabled = not open and not _debug_camera.is_current()
	_touch.set("blocked", open)


## A purple or orange find gets the camera's kick as well as its sounds.
func _on_item_collected(player: int, item: Item) -> void:
	var followed := _camera.target as Astronaut
	if item.rarity >= Rarity.EPIC and followed != null and player == followed.player_id:
		_camera.nudge()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_R:
		_astronaut.set_energy(_astronaut.stats.energy_max)       # debug refill until the pod exists (step 10)
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_L and OS.is_debug_build():
		_astronaut.look += 1                           # debug: L tries the next astronaut look
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_G and key.shift_pressed and OS.is_debug_build():
		($Drones as Drones).debug_give_parts()         # debug: Shift+G puts the ship's parts in the fabricator
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_N and key.shift_pressed and OS.is_debug_build():
		Save.wipe()                                    # debug: Shift+N starts a new game
		get_tree().reload_current_scene()
	if key != null and key.pressed and not key.echo and (key.physical_keycode == KEY_QUOTELEFT or key.physical_keycode == KEY_F4):
		var fly := not _debug_camera.is_current()
		if fly:
			_debug_camera.position = _camera.get_screen_center_position()
			_debug_camera.make_current()
		else:
			_camera.make_current()
		_input_source.enabled = not fly


func _physics_process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport_rect().size / cam.zoom
	_chunks.set_view(Rect2(cam.get_screen_center_position() - size * 0.5, size))
	# Draw the ship's recharge ring at whichever copy of it is nearest the view (it may be across the seam).
	var ring := float(Game.planet.ring_px())
	_ship.position.x = _ship_home.x + roundf((cam.get_screen_center_position().x - _ship_home.x) / ring) * ring
	var standing := ($Drones as Drones).ship_frame(_astronaut.position)         # a ship too tall for the screen is framed by the camera, at its nearest copy too
	if standing.has_area():
		standing.position.x += roundf((_camera.position.x - standing.get_center().x) / ring) * ring
	_camera.frame = standing
	_input_source.stick_jump = _touch.visible
	_camera.look = _astronaut.input.aim.normalized() if _astronaut.firing else Vector2.ZERO
	# Never simulate a player over terrain that has no collision yet.
	for p in Game.players:
		p.frozen = not _chunks.is_ready_at(p.position) \
				or not _chunks.is_ready_at(p.position + Vector2(0.0, WorldCoords.TILE_PX * 2.0))


func _process(delta: float) -> void:
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_window_s += delta
	if _window_s >= STATS_WINDOW_S:
		_shown_worst_ms = _worst_ms
		_worst_ms = 0.0
		_window_s = 0.0
	var cell := WorldCoords.px_to_cell(_astronaut.position)
	_stats.text = "%d fps  worst %.1f ms (%.0fs)\nchunks %d live  %d pending  %d pooled  apply max %.2f ms\ncell %d, %d  (ring x %d)  seed %d\nvel %4.0f, %4.0f  %s  energy %3.0f  edits %d%s\nk %d  dpi %d  view %.0f x %.0f  gen %s" % [
		Engine.get_frames_per_second(), _shown_worst_ms, STATS_WINDOW_S,
		_chunks.live_count, _chunks.pending_count, _chunks.pool_count, _chunks.max_apply_ms,
		cell.x, cell.y, WorldCoords.wrap_x(cell.x, Game.planet.ring_tiles()), Game.world_seed,
		_astronaut.velocity.x, _astronaut.velocity.y,
		"floor" if _astronaut.is_on_floor() else "air", _astronaut.energy, Game.edits.edit_count(),
		"  FLY CAM (` to exit)" if _debug_camera.is_current() else "",
		Game.pixel_scale, Game.reported_dpi, get_viewport_rect().size.x, get_viewport_rect().size.y, _gen_print]
