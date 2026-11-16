extends Node2D
## The launch toy (milestone 2): one ship, one planet, nothing else. Open this scene and
## press F6. Build step 4: the ship on the pad, strip view, keyboard.
##   W / S  throttle up / down (it stays where you leave it)     X  cut the engines
##   A / D  turn                                                 R  back to the pad (debug)

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")
const IMPACT_SHOWN_S := 2.0
const STATS_WINDOW_S := 2.0

@onready var _view: PlanetView = $PlanetView
@onready var _ship: FlightShip = $Ship
@onready var _reentry: ReentryFx = $Reentry
@onready var _camera: FlightCamera = $Camera
@onready var _info: Label = $DebugLayer/Info

var _input_source := FlightInputSource.new()
var _worst_ms: float = 0.0
var _shown_worst_ms: float = 0.0
var _window_s: float = 0.0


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
	_camera.target = _ship
	_camera.make_current()
	Game.scale_changed.connect(_place_info)
	_place_info()


func _process(delta: float) -> void:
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
	_info.text = _info_text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key.pressed and not key.echo and key.physical_keycode == KEY_R:
		_ship.to_pad()
		_ship.input.throttle = 0.0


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
	if _ship.last_impact != FlightState.Impact.NONE and _ship.since_impact_s < IMPACT_SHOWN_S:
		status += ["", "  -  SOFT LANDING", "  -  TOO FAST", "  -  TIPPED OVER"][_ship.last_impact]
	return "THROTTLE %3d%%   FUEL %3d%%\nHEIGHT %d   SPEED %d   TILT %d\n%s\nW/S throttle  X cut  A/D turn  R pad\n%d fps  worst %.0f ms (2s)" % [
		roundi(_ship.input.throttle * 100.0), roundi(s.fuel / DEF.fuel_max * 100.0),
		roundi(FlightModel.altitude(DEF, s)), roundi(s.vel.length()), roundi(rad_to_deg(FlightModel.tilt(s))), status,
		roundi(Engine.get_frames_per_second()), _shown_worst_ms]
