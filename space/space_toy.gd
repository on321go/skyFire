extends Node2D
## The space-flight toy (tech spec M6, section 6 and build step 1): a ship, stars, and
## stand-in rocks that are not tiles (ToyRocks), to settle how flying in space feels
## before any of the real space is built on it. Every number is in the tuning panel
## (T, F3, gamepad Select, or a three-finger tap).
##   WASD, the left touch stick or a gamepad's stick: the way to go; let go to stop.
##   DOCK (E): beside a rock, the docking assist brings the ship to rest by it and a cord
##     goes out from the ship and takes hold of the rock.
##   VIEW (Z): AUTO (close at rest, far when moving), FAR (as on leaving the planet), WIDE.
##   SHIP (N): the free test Anvil, then every ship standing in the game in play.
##   Docked, the toy's tank fills by itself: fuel here is not the game's.

const SPACE: SpaceFlightDef = preload("res://data/flight/space.tres")
const FLIGHT: FlightDef = preload("res://data/flight/launch_toy.tres")
const OVERRIDE_PATH := "user://space_flight_override.json"
const REFRESH_TICKS := 20         # how often the panel's changes reach the ship
const REFILL_S := 3.0             # docked: a full tank in this long (the toy only)
const MESSAGE_S := 1.6
const STAR_TILE := 512.0
const STAR_LAYERS: Array[Array] = [[0.02, 90, 0.45], [0.05, 50, 0.7], [0.1, 24, 1.0]]      # how far it slides with the ship, how many, how bright

const VIEWS: Array[String] = ["AUTO", "FAR", "WIDE"]

static var _defaults: SpaceFlightDef
static var _view := 0             # which of VIEWS the player has chosen: kept over a Restart

@onready var _rocks: ToyRocks = $Rocks
@onready var _ship: SpaceShip = $Ship
@onready var _camera: Camera2D = $Camera
@onready var _info: Label = $Layer/Info
@onready var _message: Label = $Layer/Message
@onready var _stars: Control = $Back/Stars
@onready var _touch: CanvasLayer = $Touch

## The one set of dials, reached through a variable. **Never read a dial as SPACE.x:** the
## engine works a const resource's property out once, when the script is compiled, so a
## number changed in the tuning panel is not seen (found 2026-11-29: Restart kept the old
## zone size). And a const's members cannot be set through its name either.
var _space: SpaceFlightDef = SPACE
var def: SpaceFlightDef           # the dials as this ship flies them
var docking := false              # the docking assist has the ship
var dock_phase: int = DockPilot.Phase.FLY
var _dock_at := -1                # the rock it is docking on, or docked on
var _input_source := SpaceInputSource.new()
var _dock := Button.new()
var _pick := Button.new()
var _zoom := Button.new()
var _buttons := CanvasLayer.new()
## The cord: 0 to 1, how far out it is. It goes out once the assist has the ship at rest,
## and the ship is docked when it has hold of the rock.
var cord: float = 0.0
var _cord_node := Node2D.new()
var _which := 0                   # 0: the free test ship; n: the nth ship standing in the game
var _tick := 0
var _message_s := 0.0
var _star_points: Array[PackedVector2Array] = []
var _hardest := 0.0               # the hardest knock yet, px/s (the stats line)


func _enter_tree() -> void:
	# Drawn at the screen's own resolution, as the launch toy is: this scene zooms.
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if _defaults == null:
		_defaults = SPACE.duplicate() as SpaceFlightDef
		if Game.saves_enabled:                   # never in headless checks: they fly the project's numbers
			TunableOverrides.apply(SPACE, TunableOverrides.read(OVERRIDE_PATH))
	var panel := get_node(^"TuningPanel")
	panel.set(&"target", SPACE)
	panel.set(&"defaults", _defaults)
	panel.set(&"override_path", OVERRIDE_PATH)
	panel.set(&"restart_only", true)


func _exit_tree() -> void:
	_space.obstacle = Callable()
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT      # the digging game's pixel canvas


func _ready() -> void:
	process_priority = 10                        # after the ship has placed itself for this frame
	_rocks.field = maxf(_space.toy_zone_tiles, 200.0) * ToyRocks.TILE
	var start := Vector2(_rocks.field * 0.5, _rocks.field * 0.5)
	_rocks.def = _space
	_rocks.make(6, start)
	_space.obstacle = _rocks.push_out
	_set_ship(0)
	_ship.put(start)
	_ship.bumped.connect(func(speed: float) -> void: _hardest = maxf(_hardest, speed))
	_input_source.input = _ship.input
	_input_source.taken_back.connect(func() -> void: _stop_docking("YOU HAVE THE SHIP"))
	add_child(_input_source)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for layer: Array in STAR_LAYERS:
		var points := PackedVector2Array()
		for i in int(layer[1]):
			points.append(Vector2(rng.randf_range(0.0, STAR_TILE), rng.randf_range(0.0, STAR_TILE)))
		_star_points.append(points)
	_stars.draw.connect(_draw_stars)
	for label: Label in [_info, _message]:
		label.add_theme_color_override(&"font_color", Game.t.color_astronaut)
		label.add_theme_color_override(&"font_outline_color", Game.t.color_bg)
		label.add_theme_constant_override(&"outline_size", 3)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_font_size_override(&"font_size", 8)
	_info.add_theme_constant_override(&"line_spacing", -2)
	_message.add_theme_font_size_override(&"font_size", 12)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cord_node.draw.connect(_draw_cord)
	add_child(_cord_node)
	move_child(_cord_node, _ship.get_index())    # over the rocks, under the ship
	_zoom.pressed.connect(next_view)
	_zoom.text = "VIEW: %s  (Z)" % VIEWS[_view]
	# The buttons stand over the touch sticks (layer 10), as the corner's BACK TO DIGGING
	# does: the right stick's zone is the whole right of the screen, and under it SHIP and
	# VIEW took no touch (Joey's phone, 2026-11-29).
	_buttons.layer = 15
	add_child(_buttons)
	for button: Button in [_dock, _pick, _zoom]:
		button.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(button)
		button.resized.connect(_layout)
		_buttons.add_child(button)
	_dock.pressed.connect(toggle_dock)
	_pick.pressed.connect(next_ship)
	var planet := _touch.get_node_or_null(^"Root/Planet") as Control
	if planet != null:
		planet.visible = false                   # the planet's view has no meaning here
	_camera.zoom = Vector2(_space.zoom_rest, _space.zoom_rest)
	_camera.position = _ship.position
	_camera.make_current()
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()


## The ships there are to fly: null (the free test Anvil), then each one standing in the game.
func ships() -> Array:
	var out: Array = [null]
	for s in Game.standing():
		out.append(s)
	return out


func _set_ship(n: int) -> void:
	var all := ships()
	_which = posmod(n, all.size())
	var standing := all[_which] as StandingShip
	_ship.build(standing.plan if standing != null else null)
	var flight := ShipStats.from(standing.ship, Game.component_defs, FLIGHT).def if standing != null else FLIGHT
	_flight = flight
	_refresh_def()
	_ship.state.fuel = def.fuel_max
	_pick.text = "SHIP: %s  (N)" % _ship.title


var _flight: FlightDef = FLIGHT


## The dials as the panel has them now, for the ship in hand.
func _refresh_def() -> void:
	def = _space.for_ship(_flight, _ship.ball())
	# With one stick the right stick has nothing to do: it is put away, so it neither shows under a thumb nor takes a touch.
	var right := _touch.get_node_or_null(^"Root/ThrottleStick") as Control
	if right != null and _touch.visible:
		right.visible = not def.one_stick
		right.process_mode = Node.PROCESS_MODE_DISABLED if def.one_stick else Node.PROCESS_MODE_INHERIT
	_ship.def = def
	_rocks.def = def
	_input_source.def = def


func next_ship() -> void:
	var at := _ship.state.pos
	_stop_docking("")
	_set_ship(_which + 1)
	_ship.put(at)
	_ship.state.docked = false


## DOCK: the assist takes the ship to the nearest rock big enough; pressed again, or any
## push of a stick, gives it back.
func toggle_dock() -> void:
	if docking:
		_stop_docking("YOU HAVE THE SHIP")
		return
	if _ship.state.docked:
		return
	var at := _rocks.dock_rock(_ship.state.pos, def.radius)
	if at < 0:
		return
	_dock_at = at
	docking = true
	dock_phase = DockPilot.Phase.FLY
	_input_source.autopilot = _fly_dock


func _fly_dock(inp: SpaceInput) -> void:
	var rock := _rocks.rocks[_dock_at]
	dock_phase = DockPilot.fly(def, _ship.state, rock.pos, rock.radius, inp)
	if dock_phase == DockPilot.Phase.DOCKED:         # at rest by the rock: the cord goes out, and docked when it has hold
		inp.aim = Vector2.ZERO
		inp.throttle = 0.0
		_ship.state.vel = Vector2.ZERO
		cord = minf(cord + 1.0 / (60.0 * maxf(def.cord_s, 0.05)), 1.0)
		if cord >= 1.0:
			_ship.state.docked = true
			docking = false
			_input_source.autopilot = Callable()
			_say("DOCKED")


func _stop_docking(words: String) -> void:
	if docking and words != "":
		_say(words)
	docking = false
	_input_source.autopilot = Callable()


## VIEW: the next of AUTO, FAR and WIDE.
func next_view() -> void:
	_view = (_view + 1) % VIEWS.size()
	_zoom.text = "VIEW: %s  (Z)" % VIEWS[_view]


## The cord, from the hull's side nearest the rock to the rock's skin: a line with a little
## slack in it, a reel at the ship and a clamp on the rock.
func _draw_cord() -> void:
	if cord <= 0.0 or _dock_at < 0 or _dock_at >= _rocks.rocks.size():
		return
	var t := Game.t
	var w := _rocks.line_px
	var to := _rocks.skin_point(_dock_at, _ship.position)
	var dir := (to - _ship.position).normalized()
	var from := _ship.position + dir * minf(_ship.half.x, _ship.half.y) * 0.9
	var tip := from.lerp(to, cord)
	var across := Vector2(-dir.y, dir.x)
	var slack := 7.0 * sin(cord * PI) + (2.0 if cord >= 1.0 else 0.0)
	var pts := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		pts.append(from.lerp(tip, f) + across * slack * sin(f * PI))
	_cord_node.draw_polyline(pts, t.color_astronaut, w * 1.5)
	_cord_node.draw_rect(Rect2(from - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), t.color_bg)
	_cord_node.draw_rect(Rect2(from - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), t.color_astronaut, false, w)
	if cord >= 1.0:
		_cord_node.draw_line(tip - across * 9.0, tip + across * 9.0, t.color_astronaut, w * 2.0)
		_cord_node.draw_line(tip - across * 9.0, tip - across * 9.0 + dir * 7.0, t.color_astronaut, w * 1.5)
		_cord_node.draw_line(tip + across * 9.0, tip + across * 9.0 + dir * 7.0, t.color_astronaut, w * 1.5)
	else:
		_cord_node.draw_circle(tip, 4.0, t.color_astronaut)


func _say(words: String) -> void:
	_message.text = words
	_message_s = MESSAGE_S


func _physics_process(delta: float) -> void:
	_tick += 1
	if _tick % REFRESH_TICKS == 0:
		_refresh_def()
	var s := _ship.state
	_rocks.step(delta, s, def.radius)
	if s.docked:
		s.fuel = minf(s.fuel + def.fuel_max * delta / REFILL_S, def.fuel_max)
	elif not (docking and dock_phase == DockPilot.Phase.DOCKED):
		cord = maxf(cord - delta * 5.0, 0.0)         # let go: it reels in


func _process(delta: float) -> void:
	var s := _ship.state
	var moving := s.vel.length() > 12.0 or _ship.input.throttle > 0.0
	var goal := def.zoom_fly if moving or _view == 1 else def.zoom_rest
	if _view == 2:
		goal = def.zoom_wide
	_cord_node.queue_redraw()
	var z := exp(lerpf(log(_camera.zoom.x), log(goal), 1.0 - exp(-def.zoom_ease * delta)))
	_camera.zoom = Vector2(z, z)
	_camera.position = _ship.position
	_rocks.line_px = 1.0 / z
	_stars.queue_redraw()
	_message_s = maxf(0.0, _message_s - delta)
	_message.visible = _message_s > 0.0 or docking
	if docking:
		_message.text = "DOCKING: TOUCH A STICK TO FLY"
	var near := _rocks.dock_rock(s.pos, def.radius)
	_dock.visible = docking or (near >= 0 and not s.docked)
	_dock.text = "DOCKING...  (E)" if docking else "DOCK  (E)"
	var across_s := _rocks.field / maxf(def.top, 1.0)
	_info.text = "FUEL %d%%   SPEED %d   %s\n%s%s\nknocked open %d   canisters %d   hardest knock %d\n%d fps   zoom %d%%   top %d  accel %d  turn %.1f\nzone %d tiles: %d s across flat out" % [
		roundi(100.0 * s.fuel / maxf(def.fuel_max, 0.001)), roundi(s.vel.length()), _ship.title,
		"DOCKED BY THE CORD: THE TANK FILLS. PUSH A STICK TO LEAVE" if s.docked else ("TANK EMPTY: BOOSTERS ONLY. DOCK TO FILL IT" if s.fuel <= 0.0 else "STICK: THE WAY TO GO. LET GO: STOP"),
		"" if def.stop_assist else "   (STOP ASSIST OFF)",
		_rocks.broken, _rocks.scooped, roundi(_hardest),
		Engine.get_frames_per_second(), roundi(z * 100.0), roundi(def.top), roundi(def.accel), def.turn,
		roundi(_rocks.field / ToyRocks.TILE), roundi(across_s)]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_E:
		toggle_dock()
	elif key.physical_keycode == KEY_N:
		next_ship()
	elif key.physical_keycode == KEY_Z:
		next_view()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset := Game.safe_inset()
	_info.position = inset + Vector2(4.0, 2.0)
	_message.position = Vector2(0.0, view.y * 0.2)
	_message.size = Vector2(view.x, 16.0)
	_dock.size = Vector2.ZERO
	_pick.size = Vector2.ZERO
	_dock.position = Vector2((view.x - _dock.size.x) * 0.5, view.y - _dock.size.y - 4.0)      # bottom middle, between the thumbs
	_pick.position = Vector2(view.x - _pick.size.x - 4.0 - inset.x, inset.y + 4.0)
	_zoom.size = Vector2.ZERO
	_zoom.position = Vector2(view.x - _zoom.size.x - 4.0 - inset.x, _pick.position.y + _pick.size.y + 3.0)
	_stars.size = view


## Stars far behind everything: three layers that slide a little with the ship, so
## speed can be seen even where there is no rock in view.
func _draw_stars() -> void:
	var t := Game.t
	var view := _stars.size
	_stars.draw_rect(Rect2(Vector2.ZERO, view), t.color_bg)
	for i in STAR_LAYERS.size():
		var slide := float(STAR_LAYERS[i][0])
		var c := Color(t.color_line.lerp(t.color_astronaut, 0.5), float(STAR_LAYERS[i][2]))
		var off := _camera.position * slide
		for p in _star_points[i]:
			var at := Vector2(fposmod(p.x - off.x, STAR_TILE), fposmod(p.y - off.y, STAR_TILE))
			var x := at.x
			while x < view.x:
				var y := at.y
				while y < view.y:
					_stars.draw_rect(Rect2(x, y, 1.0, 1.0), c)
					y += STAR_TILE
				x += STAR_TILE
