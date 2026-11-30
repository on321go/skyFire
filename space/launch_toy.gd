extends Node2D
## The launch toy (milestone 2): one ship, one planet, nothing else. Open this scene and
## press F6. Build step 4: the ship on the pad, strip view, keyboard.
##   W / S  throttle up / down (it stays where you leave it)     X  cut the engines
##   A / D  turn                                                 R  back to the pad (debug)
##   H      tow home, when the tank is empty in flight (also the button that appears)
## Touch: the left stick points the nose where the thumb pushes; the right stick up or down
## raises or lowers the throttle; a PLANET button top-right.
## Gamepad: left stick turns, right trigger is the throttle, X the planet view, Y the tow.
##   M      the planet view on and off: the whole planet, to see where you are and choose where to go
## The dotted trajectory line (build step 5) is switched off; L shows it (debug).

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")
const IMPACT_SHOWN_S := 2.0
## The tuning panel's saved flight numbers: only what differs from the project's.
const OVERRIDE_PATH := "user://flight_override.json"

## The project's own flight numbers, as they were before any saved or live change (what the
## panel's Reset goes back to). Taken once: DEF is shared and outlives a restart of the scene.
static var _def_defaults: FlightDef
const STATS_WINDOW_S := 2.0
## Far out the hull is a few pixels: below this zoom a marker takes its place.
const MARKER_ZOOM := 0.11
const MARKER_PX := 4.0
const MESSAGE_FONT := 12
const MESSAGE_Y := 0.2         # share of the view's height, from the top
const RELEASE_KICK_PX := 6.0   # the beat of extra shake as the ship is let go
## The engine's sound is Joey's to supply (2026-11-16: the roar generated in code was removed,
## "I will download a good one to use"). Put a looping sound at this path and it plays, louder
## and higher as the engines build, quieter in space, cut dead when they stop. No file, no sound.
const ENGINE_SOUND := "res://audio/engine_loop.ogg"
const ENGINE_DB := Vector2(-26.0, 2.0)       # quietest to loudest, before the game's volume
const ENGINE_PITCH := Vector2(0.7, 1.15)
const ENGINE_SPACE_DB := -7.0                # in space the roar is heard only through the hull
const HAPTIC_EVERY_S := 0.12                 # phones: a buzz this often while the engines build on the pad
const KICK_PX := 7.0           # screen px of jolt for the hardest landing
const MOMENT_GAP_S := 3.0      # an ending that flickers at its edge does not flash and chime again within this
const ENDING_WORDS: Dictionary[int, String] = {
	Trajectory.Ending.LANDS: "COMING BACK DOWN", Trajectory.Ending.ORBIT: "IN ORBIT", Trajectory.Ending.ESCAPE: "ESCAPING"}

@onready var _view: PlanetView = $PlanetView
@onready var _ship: FlightShip = $Ship
@onready var _line: TrajectoryLine = $Line
@onready var _flash: ColorRect = $DebugLayer/Flash
@onready var _reentry: ReentryFx = $Reentry
@onready var _camera: FlightCamera = $Camera
@onready var _info: Label = $DebugLayer/Info
@onready var _hud: CanvasLayer = $Hud
@onready var _touch: CanvasLayer = $Touch

## The numbers being flown: the toy's own (DEF), or, when LAUNCH was pressed at the rebuilt
## ship (Game.fly_built), the built ship's: DEF with its thrust, fuel burn, weight and
## turning replaced (ShipStats). The tuning panel always edits DEF; a built ship takes a
## change of the toy's numbers at the next Restart.
var def: FlightDef = DEF
var _input_source := FlightInputSource.new()
var _marker := Node2D.new()
var _worst_ms: float = 0.0
var _shown_worst_ms: float = 0.0
var _window_s: float = 0.0
var _since_moment_s: float = MOMENT_GAP_S
var _sound_escape := AudioStreamPlayer.new()
var _sound_orbit := AudioStreamPlayer.new()
var _sound_thud := AudioStreamPlayer.new()
var _sound_down := AudioStreamPlayer.new()
var _sound_engine := AudioStreamPlayer.new()
var _since_haptic_s: float = 0.0
const SCOOP_SHOWN_S := 1.6
## The zone chosen to fly to (tech spec M5 section 6), or -1: none. While one is chosen the
## HUD says where the ship is coming down and the planet view shows it. Chosen by a tap on
## the round planet, or the keys 1 to 6 (0: none). **The dotted line is not drawn for it,
## nor for the autopilot** (Joey, 2026-11-22, after flying with it: "I really dont like
## having the dotted line when flying. It takes away from the experience"; and after
## watching the autopilot with it: "I still dont like the dotted line. Lets remove it from
## autopilot too"). L in a debug build still shows it.
var destination: int = -1
var _tap_frame := -1
## The autopilot is flying to the destination (HopPilot; tech spec M5 section 6). Any push
## of the player's takes the ship back.
var autopilot := false
var auto_phase: int = HopPilot.Phase.LANDED
var _auto := Button.new()
var _refused := ""                 # why the autopilot would not start, shown for REFUSED_SHOWN_S
var _refused_s := 99.0
const REFUSED_SHOWN_S := 3.0
const AUTO_SPARE := 0.03           # share of a tank the autopilot wants left when it lands
var zone_first: float = 0.0        # where zone 0 begins along the strip: the pad is at its middle
var clouds: FuelClouds             # the fuel clouds of this world (tech spec M5 section 7)
var _scooped_s := 99.0             # seconds since a cloud was scooped
var _message := Label.new()        # the one line in the middle of the screen: landings, warnings, refuelling
var _tow := Button.new()
## The flight is a built ship's own, begun here (Game.fly_built when the scene opened; the
## BACK TO DIGGING button clears that before the scene closes).
var _built := false
## And it is joined to the digging world (a planet of zones: Game.flight): it began on the
## ground of the zone the ship left, and a soft landing ends it there (tech spec M5 section 5).
var joined := false
var _lifted := false               # it has left the ground on this flight
var _ending_s := -1.0              # a soft landing: seconds until the digging world opens; negative: not ending
var _ended := false
## The hop tutorial (tech spec M5 section 6, step 22; a planet of zones): the first time a
## destination is set AUTOPILOT is pointed at; the first time the autopilot flies, each of
## its moves is named as it makes it; the same four lines prompt the first hop flown by
## hand. Game.tutorial holds which have been done.
const HOP_LINES: Array[String] = ["CLIMB TO THE BRIGHT CLOUDS", "LEAN TOWARDS %s", "ENGINES OFF: COAST", "TURN ROUND AND BURN TO LAND"]
var _hand_stage := 0               # which of the four lines a hop by hand has reached
var _auto_flew := false            # the autopilot has flown on this flight
var _zone_was := -1                # the zone the ship was over last frame
var _entered_s := 99.0             # seconds since it crossed into another
const ENTERED_SHOWN_S := 3.0
const ENDING_S := 1.6              # LANDED IN <ZONE> is read first
const SURFACE := "res://surface/surface.tscn"
## ---- The way up to space, and back down from it (tech spec M6 section 7, step 6).
## A joined flight from the home planet that is ESCAPING (the line no longer comes back
## down) above the air and going outward for ESCAPE_S, or that has climbed past
## SPACE_GATE_PX however slowly, leaves: the screen dips to dark, and the space scene
## opens with the ship beside the planet's disc on the side it left from. A ship that
## flies into the disc comes back here high over that side (Game.flight["reentry"]),
## coming down, out of the same dark. **The view stays on the ship both ways** (Joey,
## 2026-11-29 22:49, of the first build, which pulled back to the round planet with the
## ship as a marker and matched the planet's size to its disc: "very strange ... takes you
## out of the immersion ... weird and almost glitchy"). The flight view high up and the
## space view flying are both at 20%, so the ship is the same size either side of the dark.
const SPACE := "res://space/space.tscn"
const SPACE_WORLD := &"space"
const ESCAPE_S := 2.0
const SPACE_GATE_PX := 8000.0
const VEIL_S := 0.35               # how long the screen takes to go dark, and to clear again
var leaving := false               # on its way to space: the screen is going dark
var _escaping_s := 0.0
var _veil := 0.0                   # 0 to 1: how dark the screen is, for the change to space and back


func _enter_tree() -> void:
	# The toy zooms, so it is drawn at the screen's own resolution: at the digging game's
	# 480 x 270 a ship shrunk to 40% loses whole lines of its drawing (tech spec M2 section 6
	# expected this). Sizes and positions are unchanged; only this scene is affected.
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# Before the children's _ready: they build themselves from the flight numbers.
	if _def_defaults == null:
		_def_defaults = DEF.duplicate() as FlightDef
		if Game.saves_enabled:                   # never in headless checks: they fly the project's numbers
			TunableOverrides.apply(DEF, TunableOverrides.read(OVERRIDE_PATH))
	# The tuning panel (T, F3, gamepad Select, or a three-finger tap) edits the flight numbers here.
	var panel := get_node(^"TuningPanel")
	panel.set(&"target", DEF)
	panel.set(&"defaults", _def_defaults)
	panel.set(&"override_path", OVERRIDE_PATH)
	panel.set(&"restart_only", true)
	_built = Game.fly_built
	joined = _built and Game.flight.has("from") and not Game.flight.has("to")
	def = ShipStats.from(Game.ship_now(), Game.component_defs, DEF).def if Game.fly_built else DEF
	if Game.fly_built:                           # the built ship's fuel is real (tech spec M5 section 7): nothing fills it on the ground here
		def.refuel_s = INF
	(get_node(^"PlanetView") as PlanetView).def = def
	zone_first = Zones.first_for(def.ring_px)
	(get_node(^"PlanetView") as PlanetView).zone_first = zone_first
	clouds = FuelClouds.new(def, Game.world_seed)
	(get_node(^"PlanetView") as PlanetView).fuel_clouds = clouds
	def.ground = Callable()
	def.ground_top = 0.0
	if LandingGrounds.has(Game.planet):          # the real ground under the flight (step 23b)
		def.ground = _ground_under
		def.ground_top = GROUND_TOP
		(get_node(^"PlanetView") as PlanetView).ground = func(tile: int, rough: bool) -> float: return ground_px(Game.planet.zone_middle(0) + tile, rough)
		for s in Game.parked:
			if s.place == StandingShip.OPEN and s != Game.flight.get("ship"):
				(get_node(^"PlanetView") as PlanetView).open_ships.append(_strip_of(s.cell.x + int(s.footprint()["size"].x) / 2))
	(get_node(^"Ship") as FlightShip).def = def


## ---- The real ground (tech spec M5 step 23b; Joey, 2026-11-23: "we are still not seeing
## the actual dig landing area when flying"). The strip's ground line is the level of the
## landing grounds: each zone's own, eased from one ground's to the next's between them.
## A column's ground stands above or below that line by what Game.ground_row finds there
## now: hills, landforms, a border ridge, a hole that has been dug.
const GROUND_TOP := 1600.0         # px: nothing on the planet stands higher over the line
var _ground_px: Dictionary[int, float] = {}


## How far column `col`'s ground stands above the strip's ground line, in px.
## `rough` (the planet view, zoomed far out, asks for thousands at once): the ground as
## it was made, not as it has been dug, which costs a fiftieth of looking.
var _rough_px: Dictionary[int, float] = {}
func ground_px(col: int, rough: bool = false) -> float:
	var ring := Game.planet.ring_tiles()
	var c := posmod(col, ring)
	if _ground_px.has(c):
		return _ground_px[c]
	if rough and _rough_px.has(c):
		return _rough_px[c]
	if LandingGrounds.on_flat(Game.planet, c):       # a landing ground is the line itself, whatever stands on it (the wreck's base at home, before the drones take it)
		_ground_px[c] = 0.0
		return 0.0
	var sampler := Game.edits.sampler
	var zone := Game.planet.zone_of(c)
	var from_mid := posmod(c - Game.planet.zone_middle(zone) + ring / 2, ring) - ring / 2
	var next := posmod(zone + (1 if from_mid >= 0 else -1), Game.planet.zone_count)
	var line := lerpf(float(sampler.ground_level(zone)), float(sampler.ground_level(next)), absf(from_mid) * Game.planet.zone_count / float(ring))
	if rough:
		var forms := sampler.form_rows(c)
		var top := mini(sampler.surface_y(c), forms.x) if forms.y > forms.x else sampler.surface_y(c)
		_rough_px[c] = (line - top) * WorldCoords.TILE_PX
		return _rough_px[c]
	var h := (line - Game.ground_row(c)) * WorldCoords.TILE_PX
	_ground_px[c] = h
	return h


## The ground a ship at strip x would stand on: the highest under its width, as in the
## digging world (Game.open_cell).
func _ground_under(x: float) -> float:
	var mid := Game.planet.zone_middle(0) + roundi(x / WorldCoords.TILE_PX)
	var half := ceili(float(_ship.get("_half_wide")) / WorldCoords.TILE_PX) if _ship != null else 0
	var top := -INF
	for c in range(mid - half, mid + half + 1):
		top = maxf(top, ground_px(c))
	return top


func _exit_tree() -> void:
	if _built and _ship != null and _ship.state != null:     # what is left in the tank goes back with the ship
		Game.ship_now().fuel = clampf(_ship.state.fuel, 0.0, Game.ship_now().hull.fuel)
	if joined and not _ended:                        # left by BACK TO DIGGING: in the air that is a tow; on the ground it never left, it simply stands there
		_set_arrival(int(Game.flight["from"]), _lifted and not _ship.state.landed)
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT      # the digging game's pixel canvas


func _ready() -> void:
	process_priority = 10                        # after the ship has placed itself for this frame
	_input_source.input = _ship.input
	_input_source.def = def
	if joined:                                   # on the ground of the zone it left; a ship that stood in the open, where it stood
		_ship.to_ground(_strip_of(int(Game.flight["col"])) if Game.flight.get("place") == StandingShip.OPEN else Zones.middle(def.ring_px, zone_first, int(Game.flight["from"])))
	if joined and Game.flight.has("reentry"):    # back from space: high over the side it flew in on, coming down
		var back: Dictionary = Game.flight["reentry"]
		_ship.to_sky(SpaceJoin.reentry(def, float(back["angle"]), float(back.get("heading", float(back["angle"]))), back.get("vel", Vector2.ZERO)))
		Game.flight.erase("reentry")
		_lifted = true
		_camera.zoom = Vector2(FlightCamera.ZOOM_SPACE, FlightCamera.ZOOM_SPACE)      # as it is this high: the camera eases its zoom, and would open close on the ship
		_veil = 1.0                              # out of the dark the space view went into
	if Game.fly_built:                           # it starts with what is in its tank, not a full one
		_ship.state.fuel = clampf(Game.ship_now().fuel, 0.0, def.fuel_max)
	add_child(_input_source)
	_line.ship = _ship
	_line.def = def
	_line.ending_changed.connect(_on_ending_changed)
	_sound_escape.stream = SfxBuilder.fanfare()
	_sound_orbit.stream = SfxBuilder.chime()
	_sound_thud.stream = SfxBuilder.dull()
	_sound_down.stream = SfxBuilder.click()
	for sound: AudioStreamPlayer in [_sound_escape, _sound_orbit, _sound_thud, _sound_down]:
		add_child(sound)
	if ResourceLoader.exists(ENGINE_SOUND):
		_sound_engine.stream = load(ENGINE_SOUND)
	add_child(_sound_engine)
	_ship.touched.connect(_on_touched)
	_ship.lifted_off.connect(_on_lifted_off)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.add_theme_font_size_override(&"font_size", MESSAGE_FONT)
	_message.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_message.add_theme_color_override(&"font_outline_color", Game.t.color_bg)
	_message.add_theme_constant_override(&"outline_size", 4)
	$DebugLayer.add_child(_message)
	_auto.focus_mode = Control.FOCUS_NONE
	SceneSwitch.dress(_auto)
	_auto.pressed.connect(toggle_autopilot)
	_auto.resized.connect(_place_info)
	$DebugLayer.add_child(_auto)
	_input_source.taken_back.connect(func() -> void: stop_autopilot())
	_tow.text = "TOW BACK  (H)" if joined else "TOW HOME  (H)"
	_tow.focus_mode = Control.FOCUS_NONE
	SceneSwitch.dress(_tow)
	_tow.pressed.connect(_tow_home)
	_tow.resized.connect(_place_info)
	$DebugLayer.add_child(_tow)
	_touch.connect(&"planet_view_pressed", _toggle_planet_view)
	_info.visible = OS.is_debug_build()
	_camera.target = _ship
	_camera.foot = float(_ship.get("_pivot_up"))
	_camera.space_at = def.atmo_height
	_camera.planet_radius = def.radius()
	_marker.draw.connect(_draw_marker)
	add_child(_marker)
	_camera.make_current()
	for z in Zones.COUNT:                            # the round planet names a zone FULL when a joined flight could not land there
		_view.full.append(joined and z != int(Game.flight["from"]) and Game.free_berth(z) == &"")
	Game.scale_changed.connect(_place_info)
	_place_info()


## The fuel clouds: each one the ship is inside is scooped into its tank.
func _physics_process(delta: float) -> void:
	clouds.step(delta)
	_scooped_s += delta
	var s := _ship.state
	if s.landed:
		return
	# from the ship's middle (its node; `strip` is its feet), as far as half its width reaches
	var taken := clouds.scoop(def, _ship.position.x, -_ship.position.y, float(_ship.get("_half_wide")))
	if taken > 0:
		s.fuel = minf(s.fuel + taken * def.cloud_fuel * def.fuel_max, def.fuel_max)
		_scooped_s = 0.0
		_sound_orbit.play()


func _process(delta: float) -> void:
	if _ending_s >= 0.0 and not _ended:              # a soft landing on a joined flight: the digging world opens on that zone
		if not _ship.state.landed:
			_ending_s = -1.0                         # off again before it settled
		else:
			_ending_s -= delta
			if _ending_s < 0.0:
				end_flight(zone_now(), false)
	_leave_for_space(delta)
	if leaving or _veil > 0.0:                       # the dark between here and space
		_veil = move_toward(_veil, 1.0 if leaving else 0.0, delta / VEIL_S)
		_flash.color = Color(Game.t.color_bg, _veil)
	_since_moment_s += delta
	_entered_s += delta
	if not Game.planet.looks.is_empty():             # a border crossed in the air is said, whatever can be seen of the ground
		var over := zone_now()
		if _zone_was >= 0 and over != _zone_was and not _ship.state.landed:
			_entered_s = 0.0
		_zone_was = over
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_window_s += delta
	if _window_s >= STATS_WINDOW_S:
		_shown_worst_ms = _worst_ms
		_worst_ms = 0.0
		_window_s = 0.0
	# Strongest on the pad at full power, fading as the air thins, none in space.
	# Re-entry shakes harder than the engines do.
	var heat := FlightModel.reentry_heat(def, _ship.state)
	_camera.shake = maxf(def.shake_px * _ship.power() * _ship.air(), def.shake_px * 1.6 * heat)
	_reentry.update(_ship.position, StripMap.vel_to_strip(def, _ship.state.pos, _ship.state.vel), heat)
	_camera.height = -_ship.strip.y
	_view.ship_x = _ship.position.x
	_view.round_view = _camera.far               # the round planet comes with the planet view
	_marker.queue_redraw()
	_engine_sound(delta)
	_info.text = _info_text()
	var s := _ship.state
	_hud.set(&"fuel", s.fuel / def.fuel_max)
	_hud.set(&"height", FlightModel.altitude(def, s))
	_hud.set(&"speed", s.vel.length())
	_hud.set(&"throttle", _ship.input.throttle)
	_hud.set(&"status", _status_text())
	_message.text = _message_text()
	_tow.visible = _needs_tow()
	_refused_s += delta
	_auto.visible = destination >= 0 and not _needs_tow() and (autopilot or not (_ship.state.landed and zone_now() == destination))
	_auto.text = "AUTOPILOT ON\nTOUCH A STICK TO FLY" if autopilot else "AUTOPILOT\nTO %s" % (Zones.title(destination) if destination >= 0 else "")
	if _teaching() and not autopilot and destination >= 0 and not Game.tutorial.has("watch"):      # pointed at, the first time: it says what it is for, and blinks
		_auto.text = "AUTOPILOT\nWATCH A HOP"
		_auto.modulate.a = 0.55 + 0.45 * absf(sin(Game.now() * 4.0))
	else:
		_auto.modulate.a = 1.0
	_view.destination = destination
	_view.lands_x = _line.lands_x() if destination >= 0 else INF
	var course := course_text()
	if (course == "") != (String(_hud.get(&"course")) == ""):
		_hud.set(&"course", course)
		_place_info()
	_hud.set(&"course", course)
	_hud.set(&"on_course", on_course())


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.physical_keycode >= KEY_0 and key.physical_keycode <= KEY_0 + Zones.COUNT:      # 1 to 6: a destination; 0: none
		set_destination(key.physical_keycode - KEY_1)
		return
	if key.physical_keycode == KEY_P:                # P: the autopilot on and off
		toggle_autopilot()
		return
	if not OS.is_debug_build():
		return
	if key.physical_keycode == KEY_R and not joined:
		_ship.to_pad()
		_ship.input.throttle = 0.0
	elif key.physical_keycode == KEY_L:
		_line.shown = not _line.shown


## The signature moment (spec section 5): the first frame the line stops coming back down.
## Escape: the line snaps open, a rising call and a flash. Reaching orbit: a smaller version.
func _on_ending_changed(ending: int, was: int) -> void:
	if was == -1 or _since_moment_s < MOMENT_GAP_S:
		return                                   # lift-off itself is not a moment; nor is a flicker
	var sound: AudioStreamPlayer
	var strength := 0.0
	if ending == Trajectory.Ending.ESCAPE:
		sound = _sound_escape
		strength = 0.45
	elif ending == Trajectory.Ending.ORBIT and was == Trajectory.Ending.LANDS:
		sound = _sound_orbit
		strength = 0.2
	else:
		return
	_since_moment_s = 0.0
	sound.volume_db = Game.t.sfx_volume_db
	sound.play()
	_flash.color = Color(Game.t.color_astronaut, strength)
	create_tween().tween_property(_flash, ^"color:a", 0.0, 0.5)


## The ship as a small arrowhead of fixed size on screen, once the hull is too small to see.
func _draw_marker() -> void:
	var zoom := _camera.zoom.x
	if zoom >= MARKER_ZOOM:
		return
	var a := 1.0 - smoothstep(MARKER_ZOOM * 0.5, MARKER_ZOOM, zoom)
	var s := MARKER_PX / zoom
	var t := Transform2D(_ship.rotation, _ship.position)
	if _ship.power() > 0.01:
		_marker.draw_line(t * Vector2(0.0, s * 0.6), t * Vector2(0.0, s * (1.0 + 1.6 * _ship.power())), Color(Game.t.color_line, a), s * 0.5)
	_marker.draw_colored_polygon(PackedVector2Array([t * Vector2(0.0, -s * 1.5), t * Vector2(s, s), t * Vector2(0.0, s * 0.4), t * Vector2(-s, s)]),
			Color(Game.t.color_astronaut, a))


## In the planet view a tap or a click on the round planet chooses the zone under it. Taken
## before the touch sticks see it: there the whole screen is the map.
func _input(event: InputEvent) -> void:
	if not _camera.planet_view or _camera.far < 0.95:
		return
	var at := Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		at = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		at = (event as InputEventMouseButton).position
	if at == Vector2.INF or Engine.get_process_frames() == _tap_frame:      # a touch also arrives as a click (and a click as a touch on a desktop): one tap, one choice
		return
	# A tap on a button is the button's, not the planet's under it (Joey, 2026-11-22: AUTOPILOT
	# sits over the foot of the planet, so pressing it in the map chose the zone down there
	# instead, the far side, and the press was lost).
	for b: Node in find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).get_global_rect().has_point(at):
			return
	_tap_frame = Engine.get_process_frames()
	var zone := _view.zone_at(get_viewport().canvas_transform.affine_inverse() * at)
	if zone >= 0:
		set_destination(zone)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tow") and _needs_tow():
		_tow_home()
	elif event.is_action_pressed(&"planet_view"):
		_toggle_planet_view()


func _toggle_planet_view() -> void:
	_camera.planet_view = not _camera.planet_view


## The engine: louder and higher as it builds, cut dead the moment it stops (in space that
## silence is the point: design bible section 7, "Engine cut-off"). Phones buzz with it
## while the ship is held on the pad.
func _engine_sound(delta: float) -> void:
	var power := _ship.power()
	if power <= 0.01:
		_sound_engine.stop()
		return
	if _sound_engine.stream != null:
		var in_space := FlightModel.space_share(def, FlightModel.altitude(def, _ship.state))
		_sound_engine.volume_db = lerpf(ENGINE_DB.x, ENGINE_DB.y, power) + ENGINE_SPACE_DB * in_space + Game.t.sfx_volume_db
		_sound_engine.pitch_scale = lerpf(ENGINE_PITCH.x, ENGINE_PITCH.y, power)
		if not _sound_engine.playing:
			_sound_engine.play()
	_since_haptic_s += delta
	if Game.t.haptics and _ship.state.landed and _since_haptic_s >= HAPTIC_EVERY_S:
		_since_haptic_s = 0.0
		Input.vibrate_handheld(roundi(20.0 + 60.0 * power))


## Released: the shake peaks for a beat, and a phone gives one long buzz.
func _on_lifted_off() -> void:
	_lifted = true
	_hand_stage = 0
	if destination >= 0 and not autopilot:
		Game.tutorial["watch"] = true                # he flies it himself: AUTOPILOT is not pointed at again
	_camera.kick = RELEASE_KICK_PX
	if Game.t.haptics:
		Input.vibrate_handheld(450)


## A landing: the sound of it, a jolt if it was hard. The ship throws its own dust.
func _on_touched(impact: int, speed: float) -> void:
	var hard := impact != FlightState.Impact.SOFT
	if not hard and _lifted and destination >= 0 and zone_now() == destination:      # the hop is done: its lines have been shown
		if _auto_flew:
			Game.tutorial["auto"] = true
		else:
			Game.tutorial["hand"] = true
	if joined and _lifted and not hard and not _ended:
		_ending_s = ENDING_S
	var sound := _sound_thud if hard else _sound_down
	sound.volume_db = Game.t.sfx_volume_db
	sound.pitch_scale = 1.0 if hard else 0.6
	sound.play()
	if hard:
		_camera.kick = KICK_PX * clampf(speed / 120.0, 0.3, 1.0)
		if Game.t.haptics:
			Input.vibrate_handheld(150)


## Chooses the zone to fly to; the same zone again, or -1, chooses none.
func set_destination(zone: int) -> void:
	if joined and zone >= 0 and zone < Zones.COUNT and zone != destination and zone != int(Game.flight["from"]) and Game.free_berth(zone) == &"":
		_refused = "%s IS FULL: BOTH BERTHS ARE TAKEN" % Zones.title(zone)      # a zone with no berth cannot be chosen (tech spec M5 section 4)
		_refused_s = 0.0
		return
	destination = -1 if zone == destination or zone < 0 or zone >= Zones.COUNT else zone
	stop_autopilot()


## Where the autopilot flies to: the middle of the destination, along the strip.
func target_x() -> float:
	return Zones.middle(def.ring_px, zone_first, destination)


## AUTOPILOT: the ship flies itself to the destination and lands (HopPilot). First the hop
## is flown in its head from where the ship is now, with the fuel it has: if that does not
## end with a soft landing in the destination, it is not started and the screen says why
## (clouds scooped on the way are not counted, so it errs on the safe side). False then.
func start_autopilot() -> bool:
	if destination < 0 or autopilot or _needs_tow():
		return false
	var tried := HopPilot.rehearse(def, _ship.state, target_x())
	var spare := float(tried["fuel"]) < AUTO_SPARE * def.fuel_max        # it would land on its last drops: not started
	if not tried["ok"] or spare or Zones.of(def.ring_px, zone_first, float(tried["x"])) != destination:
		_refused = "NOT ENOUGH FUEL FOR %s" % Zones.title(destination) if tried["dry"] or spare or _ship.state.fuel <= 0.0 else "THE AUTOPILOT CANNOT FLY THIS TO %s" % Zones.title(destination)
		_refused_s = 0.0
		return false
	autopilot = true
	_auto_flew = true
	Game.tutorial["watch"] = true                # it has been found
	_camera.planet_view = false                  # out of the map, to watch the ship go (Joey, 2026-11-22)
	_input_source.autopilot = _fly_auto
	return true


## Hands the ship back to the player (who takes it back by any push of a stick).
func stop_autopilot() -> void:
	if not autopilot:
		return
	autopilot = false
	auto_phase = HopPilot.Phase.LANDED
	_input_source.autopilot = Callable()


func toggle_autopilot() -> void:
	if autopilot:
		stop_autopilot()
		_ship.input.throttle = 0.0               # switched off by its button: engines off, as letting go of everything
	else:
		start_autopilot()


func _fly_auto(inp: FlightInput) -> void:
	auto_phase = HopPilot.control(def, _ship.state, target_x(), inp)
	if auto_phase == HopPilot.Phase.LANDED:      # down in the destination: its work is done
		stop_autopilot.call_deferred()


## True where a flight can go on into space: a joined flight from the home planet of a
## game that has a space.
func can_leave() -> bool:
	return joined and not _ended and Game.world == Game.HOME and Game.planet.id == Game.HOME and ResourceLoader.exists("res://data/planets/%s.tres" % SPACE_WORLD)


## Watches for the ship leaving the planet, pulls the view back, and opens space.
func _leave_for_space(delta: float) -> void:
	if not can_leave():
		return
	var s := _ship.state
	var height := FlightModel.altitude(def, s)
	if not leaving:
		var outward := not s.landed and height > def.atmo_height and s.vel.dot(s.pos) > 0.0
		_escaping_s = _escaping_s + delta if outward and _line.ending == Trajectory.Ending.ESCAPE else 0.0
		if _escaping_s >= ESCAPE_S or (outward and height >= SPACE_GATE_PX):
			leaving = true
			stop_autopilot()
			_camera.planet_view = false              # (if the player had the round planet up: the change is made on the ship)
		return
	if _veil < 0.999:
		return
	_ended = true
	Game.ship_now().fuel = clampf(s.fuel, 0.0, Game.ship_now().hull.fuel)
	Game.flight["space"] = {"planet": String(Game.planet.id), "angle": s.pos.angle(), "speed": s.vel.length()}
	Save.go_to_world(SPACE_WORLD, SPACE)


## The zone the ship is over.
func zone_now() -> int:
	return Zones.of(def.ring_px, zone_first, _ship.strip.x)


## The zone the dotted line comes down in; -1 when it does not within its reach.
func lands_in() -> int:
	return Zones.of(def.ring_px, zone_first, _line.lands_x()) if _line.lands_x() != INF else -1


## True while the ship is coming down in the destination, or stands in it.
func on_course() -> bool:
	return destination >= 0 and (zone_now() if _ship.state.landed else lands_in()) == destination


## The destination's line for the HUD: where it is, and where the ship is coming down.
func course_text() -> String:
	if destination < 0:
		return ""
	var to := Zones.title(destination)
	if _ship.state.landed:
		return "YOU ARE IN %s" % to if zone_now() == destination else "TO %s: %s" % [to, _way()]
	var lands := lands_in()
	if lands == destination:
		return "LANDS IN: %s" % to
	if _line.ending == Trajectory.Ending.ORBIT or _line.ending == Trajectory.Ending.ESCAPE:
		return "TO %s: %s   NOT COMING DOWN YET" % [to, _way()]
	return "TO %s: %s   LANDS IN: %s" % [to, _way(), Zones.title(lands) if lands >= 0 else "FAR AHEAD"]


## Which way the destination is by the shorter way round, and how many zones.
func _way() -> String:
	var n := Zones.hops(zone_now(), destination)
	if n == 0:
		return "BELOW YOU"
	return "%d %s" % [absi(n), "EAST >" if n > 0 else "< WEST"]


## True where the hop tutorial runs: a planet of zones.
func _teaching() -> bool:
	return Game.planet.zone_count > 0


## The hop tutorial's line for this moment; "" when it has nothing to say.
func tutorial_text() -> String:
	if not _teaching() or destination < 0:
		return ""
	var s := _ship.state
	var to := Zones.title(destination)
	if s.landed:
		return "PRESS AUTOPILOT TO WATCH A HOP" if not Game.tutorial.has("watch") and not autopilot and zone_now() != destination else ""
	if autopilot:
		if Game.tutorial.has("auto"):
			return ""
		match auto_phase:
			HopPilot.Phase.CLIMB:
				return HOP_LINES[0]
			HopPilot.Phase.LEAN:
				return HOP_LINES[1] % to
			HopPilot.Phase.COAST:
				return HOP_LINES[2]
			HopPilot.Phase.BRAKE, HopPilot.Phase.DOWN:
				return HOP_LINES[3]
		return ""
	if Game.tutorial.has("hand") or _auto_flew:
		return ""
	# by hand: up to the bright clouds; lean until the line comes down in the destination; coast; then, coming down low, turn and burn
	var height := FlightModel.altitude(def, s)
	var falling := s.vel.dot(s.pos) < 0.0
	match _hand_stage:
		0:
			if height >= def.cloud_low:
				_hand_stage = 1
		1:
			if lands_in() == destination:
				_hand_stage = 2
		2:
			if falling and height < def.cloud_low:
				_hand_stage = 3
			elif lands_in() != destination and not falling:
				_hand_stage = 1                      # off course again: lean some more
	return HOP_LINES[_hand_stage] % to if _hand_stage == 1 else HOP_LINES[_hand_stage]


## Where the ship comes down in the digging world, written into Game.flight: in the zone it
## left, where it stood; in another, on a free berth. A zone with no berth free: it is
## towed back to the ground it left, with its fuel. A tow for an empty tank arrives empty.
## (Step 22b) A landing that is not on a landing ground's flat stands the ship in the
## open, where it came down, whatever the zone and however full its berths.
func _set_arrival(zone: int, towed: bool) -> void:
	var f := Game.flight
	var from := int(f["from"])
	var fuel := 0.0 if towed else _ship.state.fuel
	var back := towed or not _lifted                 # to where it stood: a tow, or it never left the ground
	var col := land_col()
	f.erase("x")
	if not back and not LandingGrounds.on_flat(Game.planet, col):
		f["to"] = Game.planet.zone_of(col)
		f["at"] = StandingShip.OPEN
		f["x"] = col
		f["fuel"] = fuel
		f["towed"] = false
		return
	var stood_on_ground: bool = f["place"] != StandingShip.OPEN
	if not back and (zone != from or not stood_on_ground) and Game.free_berth(zone) == &"":
		zone = from                                  # no berth there: towed back to where it stood, with its fuel
		back = true
		towed = true
	f["to"] = zone
	f["at"] = f["place"] if back or (zone == from and stood_on_ground) else Game.free_berth(zone)
	# A tow of a ship that stood in the open sets it on a berth of that zone, if one is
	# free: towed back to the open it stood there empty, with no hose that reaches it and
	# no way to a berth (Joey, 2026-11-29). The base follows it, as it follows a landing.
	if towed and _lifted and not stood_on_ground and Game.free_berth(from) != &"":
		f["at"] = Game.free_berth(from)
	f["fuel"] = fuel
	f["towed"] = towed


## The planet's tile column under the ship (the launch pad, strip 0, is home's middle).
func land_col() -> int:
	return posmod(Game.planet.zone_middle(0) + roundi(_ship.strip.x / WorldCoords.TILE_PX), Game.planet.ring_tiles())


## And the strip x of a column.
func _strip_of(col: int) -> float:
	var ring := Game.planet.ring_tiles()
	return float(posmod(col - Game.planet.zone_middle(0) + ring / 2, ring) - ring / 2) * WorldCoords.TILE_PX


## True if the ship, where it is now, is over a landing ground's flat.
func over_ground() -> bool:
	return LandingGrounds.on_flat(Game.planet, land_col())


## A joined flight is over: the digging world opens on the zone the ship is in.
func end_flight(zone: int, towed: bool) -> void:
	if not joined or _ended:
		return
	_set_arrival(zone, towed)
	_ended = true
	Game.ship_now().fuel = clampf(float(Game.flight["fuel"]), 0.0, Game.ship_now().hull.fuel)
	_built = false                               # _exit_tree leaves the tank as it now is
	get_tree().change_scene_to_file.call_deferred(SURFACE)


## Out of fuel and not on the ground: nothing the player can do but be fetched.
func _needs_tow() -> bool:
	return _ship.state.fuel <= 0.0 and not _ship.state.landed


## Back to the launch pad with a full tank (spec section 6; a scrap fee comes with the real game).
func _tow_home() -> void:
	if joined:                                   # to the ground it left, empty; the digging world opens there
		end_flight(int(Game.flight["from"]), true)
		return
	_ship.to_pad()
	_ship.input.throttle = 0.0
	if Game.fly_built:                           # the built ship is towed home as it is: empty
		_ship.state.fuel = 0.0


## The one line the player needs right now, most urgent first; empty most of the time.
func _message_text() -> String:
	var s := _ship.state
	if leaving:
		return ""
	if _needs_tow():
		return "OUT OF FUEL"
	if _refused_s < REFUSED_SHOWN_S:
		return _refused
	if _scooped_s < SCOOP_SHOWN_S:
		return "FUEL CLOUD  +%d%%" % roundi(def.cloud_fuel * 100.0)
	if _entered_s < ENTERED_SHOWN_S and not s.landed:
		return "NOW OVER %s" % Zones.title(zone_now())
	var refuelling := "REFUELLING %d%%" % roundi(s.fuel / def.fuel_max * 100.0) if s.landed and s.ignition <= 0.0 and s.fuel < def.fuel_max and is_finite(def.refuel_s) else ""
	if Game.fly_built and s.landed and s.fuel <= 0.0:
		refuelling = "THE TANK IS EMPTY: GO BACK AND FUEL IT WITH ICE"
	if _ending_s >= 0.0:
		var here := zone_now()
		if not over_ground():
			return "LANDED IN %s, AWAY FROM ITS GROUND" % Zones.title(here)
		if (here != int(Game.flight["from"]) or Game.flight.get("place") == StandingShip.OPEN) and Game.free_berth(here) == &"":
			return "%s'S GROUND IS FULL: TOWED BACK" % Zones.title(here)
		return "LANDED IN %s" % Zones.title(here)
	if _ship.last_impact != FlightState.Impact.NONE and _ship.since_impact_s < IMPACT_SHOWN_S:
		var landing: String = ["", "LANDED", "TOO FAST!", "TIPPED OVER!"][_ship.last_impact]
		return landing if refuelling == "" else landing + "  -  " + refuelling
	if s.landed:
		return refuelling if refuelling != "" else tutorial_text()
	# The landing assist's warning: low, coming down, and faster than a soft landing allows.
	if def.assist_landing and not autopilot and FlightModel.altitude(def, s) < def.assist_height and s.vel.dot(s.pos) < 0.0 \
			and s.vel.length() > def.safe_speed and Time.get_ticks_msec() % 600 < 400:
		return "TOO FAST"
	return tutorial_text()


func _place_info() -> void:
	if not is_inside_tree():
		return
	_info.position = Vector2(Game.safe_inset().x + 4.0, float(_hud.call(&"bottom")))
	var view := get_viewport().get_visible_rect().size
	_message.position = Vector2(0.0, view.y * MESSAGE_Y)
	_message.size = Vector2(view.x, 0.0)
	_auto.custom_minimum_size = Hub.BUTTON_MM * Game.px_per_mm
	_auto.size = Vector2.ZERO
	_auto.position = Vector2((view.x - _auto.size.x) * 0.5, view.y - _auto.size.y - 4.0)      # bottom middle, between the thumbs
	_tow.size = Vector2.ZERO                     # no bigger than its words
	_tow.position = Vector2((view.x - _tow.size.x) * 0.5, view.y * MESSAGE_Y + MESSAGE_FONT + 10.0)


## What the ship is doing, in plain words, for the HUD.
func _status_text() -> String:
	var s := _ship.state
	var status := "FLYING"
	if s.landed:
		status = "ON THE GROUND" if s.ignition <= 0.0 else ("ENGINES LIT" if s.ignition >= 1.0 else "IGNITION %d%%" % roundi(s.ignition * 100.0))
	elif s.fuel <= 0.0:
		status = "OUT OF FUEL"
	elif FlightModel.altitude(def, s) > def.atmo_height:
		status = "IN SPACE"
	elif FlightModel.reentry_heat(def, s) > 0.03:
		status = "RE-ENTRY"
	if ENDING_WORDS.has(_line.ending):
		status += "  -  " + ENDING_WORDS[_line.ending]
	return status


## Debug builds only: the keys, and the frame rate.
func _info_text() -> String:
	var keys := "" if _touch.visible else "W/S throttle  X cut  A/D turn  M planet view  H tow  R pad  L line\n"
	return keys + "%s  thrust %d  %d fps  worst %.0f ms (2s)  tilt %d" % ["YOUR SHIP" if Game.fly_built else "TEST SHIP", roundi(def.thrust),
		roundi(Engine.get_frames_per_second()), _shown_worst_ms, roundi(rad_to_deg(FlightModel.tilt(_ship.state)))]
