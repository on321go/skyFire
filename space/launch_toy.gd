extends Node2D
## The launch toy (milestone 2): one ship, one planet, nothing else. Open this scene and
## press F6. Build step 4: the ship on the pad, strip view, keyboard.
##   W / S  throttle up / down (it stays where you leave it)     X  cut the engines
##   A / D  turn                                                 R  back to the pad (debug)
## The dotted trajectory line (build step 5) is switched off; L shows it (debug).

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")
const IMPACT_SHOWN_S := 2.0
const STATS_WINDOW_S := 2.0
## The picture goes over from the flat strip to the round planet between these heights
## above the top of the air (the spec's handover, moved up: the strip now has scenery all the
## way to space).
const ROUND_FROM := 100.0
const ROUND_TO := 1700.0
## Far out the hull is a few pixels: below this zoom a marker takes its place.
const MARKER_ZOOM := 0.11
const MARKER_PX := 4.0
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

var _input_source := FlightInputSource.new()
var _marker := Node2D.new()
var _worst_ms: float = 0.0
var _shown_worst_ms: float = 0.0
var _window_s: float = 0.0
var _since_moment_s: float = MOMENT_GAP_S
var _sound_escape := AudioStreamPlayer.new()
var _sound_orbit := AudioStreamPlayer.new()


func _enter_tree() -> void:
	# The toy zooms, so it is drawn at the screen's own resolution: at the digging game's
	# 480 x 270 a ship shrunk to 40% loses whole lines of its drawing (tech spec M2 section 6
	# expected this). Sizes and positions are unchanged; only this scene is affected.
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# Before the children's _ready: they build themselves from the flight numbers.
	(get_node(^"PlanetView") as PlanetView).def = DEF
	(get_node(^"Ship") as FlightShip).def = DEF


func _exit_tree() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT      # the digging game's pixel canvas


func _ready() -> void:
	process_priority = 10                        # after the ship has placed itself for this frame
	_input_source.input = _ship.input
	add_child(_input_source)
	_line.ship = _ship
	_line.def = DEF
	_line.ending_changed.connect(_on_ending_changed)
	_sound_escape.stream = SfxBuilder.fanfare()
	_sound_orbit.stream = SfxBuilder.chime()
	add_child(_sound_escape)
	add_child(_sound_orbit)
	_camera.target = _ship
	_camera.space_at = DEF.atmo_height
	_camera.planet_radius = DEF.radius()
	_marker.draw.connect(_draw_marker)
	add_child(_marker)
	_camera.make_current()
	Game.scale_changed.connect(_place_info)
	_place_info()


func _process(delta: float) -> void:
	_since_moment_s += delta
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_window_s += delta
	if _window_s >= STATS_WINDOW_S:
		_shown_worst_ms = _worst_ms
		_worst_ms = 0.0
		_window_s = 0.0
	# Strongest on the pad at full power, fading as the air thins, none in space.
	# Re-entry shakes harder than the engines do.
	var heat := FlightModel.reentry_heat(DEF, _ship.state)
	_camera.shake = maxf(DEF.shake_px * _ship.power() * _ship.air(), DEF.shake_px * 1.6 * heat)
	_reentry.update(_ship.position, StripMap.vel_to_strip(DEF, _ship.state.pos, _ship.state.vel), heat)
	_camera.height = -_ship.strip.y
	_view.ship_x = _ship.position.x
	_view.round_view = smoothstep(DEF.atmo_height + ROUND_FROM, DEF.atmo_height + ROUND_TO, -_ship.strip.y)
	_marker.queue_redraw()
	_info.text = _info_text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not OS.is_debug_build() or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_R:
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


func _place_info() -> void:
	_info.position = Game.safe_inset() + Vector2(3.0, 2.0)


func _info_text() -> String:
	var s := _ship.state
	var status := "FLYING"
	if s.landed:
		status = "ON THE GROUND" if s.ignition <= 0.0 else ("ENGINES LIT" if s.ignition >= 1.0 else "IGNITION %d%%" % roundi(s.ignition * 100.0))
	elif s.fuel <= 0.0:
		status = "OUT OF FUEL"
	elif FlightModel.altitude(DEF, s) > DEF.atmo_height:
		status = "IN SPACE"
	elif FlightModel.reentry_heat(DEF, s) > 0.03:
		status = "RE-ENTRY"
	if ENDING_WORDS.has(_line.ending):
		status += "  -  " + ENDING_WORDS[_line.ending]
	if _ship.last_impact != FlightState.Impact.NONE and _ship.since_impact_s < IMPACT_SHOWN_S:
		status += ["", "  -  SOFT LANDING", "  -  TOO FAST", "  -  TIPPED OVER"][_ship.last_impact]
	return "THROTTLE %3d%%   FUEL %3d%%\nHEIGHT %d   SPEED %d   TILT %d\n%s\nW/S throttle  X cut  A/D turn  R pad  L line\n%d fps  worst %.0f ms (2s)" % [
		roundi(_ship.input.throttle * 100.0), roundi(s.fuel / DEF.fuel_max * 100.0),
		roundi(FlightModel.altitude(DEF, s)), roundi(s.vel.length()), roundi(rad_to_deg(FlightModel.tilt(s))), status,
		roundi(Engine.get_frames_per_second()), _shown_worst_ms]
