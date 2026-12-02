extends Node2D
## Space (tech spec M6 section 3 and build step 4): the field as the generator makes it,
## drawn by the digging world's own chunks, with a ship flying among its rocks.
##   WASD, the left touch stick or a gamepad's stick: the way to go; let go to stop.
##   VIEW (Z): AUTO (close at rest, far when moving), FAR, WIDE.
##   SHIP (N): the free test Anvil, then every ship standing in the game in play.
## The flight is the space toy's, dial for dial (data/flight/space.tres; T, F3, gamepad
## Select or a three-finger tap for the panel); what is in the way is the tiles
## (SpaceBump) and the barrier.
##
##   MAP (M): the small map: the zones, the planets, the ship.
## Behind the stars each look has its own picture (SpaceBackdrop), fading into the next at
## a border; a zone's name crosses the screen on entering it.
##
##
## **Two ways in (step 6, the join).** A built ship that flies up off the home planet and
## away (launch_toy.gd) arrives here, out of a moment's dark, beside the planet's disc on the side it left over,
## with the fuel it has: `joined`. It burns that fuel and nothing fills it; out of fuel it
## is towed back to the ground it left; flown into its planet's disc it goes down over
## that side; and the game is saved as it floats, so a game closed here opens here.
## The other way is the SPACE button in the digging game: the free test ship, north of
## home, a tank that fills at rest, SHIP (N) to try another, nothing saved. It cannot go
## down: flying into a disc does nothing.
##
## **Loose things (step 7; Loose, LooseField).** Drifting rocks, debris, crates and fuel
## canisters. The ship knocks them away (never a crash: they give way); a hard blow breaks
## a rock into pieces that fly on, down to bits of ore and ice; flown into, a bit or a
## crate goes into the ship's store (a built ship: Game.stored; the test ship: counted on
## the HUD only) and a canister into the tank.
##
## **The suit (step 9; Weightless, Astronaut._drift).** Where nothing falls he flies where
## the left stick points, any way, and stops when it is let go; what a tile throws out
## slows to rest (Pickups); he shoves the small loose things about and a big one shoves
## him, and a bit or a crate he floats into goes into his pack; with no energy left the
## ship's drones carry him back to the hatch.
##
## **DOCK, EXIT, BOARD (step 10).** Near a body DOCK (E) is offered: the docking assist
## (DockPilot) flies the ship to rest a cord's length off the body's nearest side and a
## cord goes out and takes hold of it; any push of a stick takes the ship back. With the
## ship at rest, docked or not, EXIT (X): the astronaut is out at the hatch (on the
## cord's side, docked), the view closes in, the digging game's sticks and its HUD come
## up. The hatch is a recharge point and takes his pack (RechargePoint, as a ship on the
## ground). Near the hull BOARD (X): he is aboard and the ship is flown again. Out of a
## built ship the game is saved as he floats, and a game closed then opens with him out;
## out of the free test ship nothing is saved (Save.hold).
##
## **What rocks hold (step 11).** By the look of the zone (WorldGen.Sampler.space_tile);
## hard ground by depth into the body (Game.tier_at); parts by space's own tables
## (LootGen); a body's husk where its tiles are gone (Chunk). Out of the ship he has
## SCAN, the glints, the dots round ground too hard for his laser, and PACK.
##
## **Derelicts and ship pieces (step 12; Structures.for_space, Salvage).** A derelict's
## hull lies in its room and its hold opens to a blue laser worn beside it; a ship piece
## is a part of the kit in its lump of rock. Dug free with the ship at rest within
## `crate_reach` tiles, a part is crated by the ship's drones and rides in the ship's
## hold (Game.hold) to the fabricator.
##
## **As far as step 12 goes.** Not here yet: FUEL from ice (13); the moon's disc as a way down (17).

const SPACE: SpaceFlightDef = preload("res://data/flight/space.tres")
const FLIGHT: FlightDef = preload("res://data/flight/launch_toy.tres")
const OVERRIDE_PATH := "user://space_flight_override.json"      # the toy's: one set of numbers
const REFRESH_TICKS := 20         # how often the panel's changes reach the ship
const REFILL_S := 3.0             # at rest: a full tank in this long (until the game's own fuel, step 6)
const START_CLEAR := 12.0         # tiles beyond what is kept clear round home, where the ship begins
const SHAKE_PX := 7.0             # screen px the camera is thrown about by a crash at top speed
const SCRAPE := 120.0             # px/s: a blow this hard that is no crash still throws a few sparks
const KNOCK := 40.0               # px/s: a bump this hard or harder is counted
const STATS_WINDOW_S := 2.0
const STAR_TILE := 512.0
const STAR_LAYERS: Array[Array] = [[0.02, 90, 0.45], [0.05, 50, 0.7], [0.1, 24, 1.0]]      # how far it slides with the ship, how many, how bright
const VIEWS: Array[String] = ["AUTO", "FAR", "WIDE"]
const SURFACE := "res://surface/surface.tscn"
const LAUNCH := "res://space/launch_toy.tscn"
const VEIL_S := 0.35              # how long the screen takes to go dark, and to clear (launch_toy.gd's)
const CRATE_HOLDS := 3            # a crate: this many of one resource
const NEWS_S := 2.5               # how long the HUD says what was just taken
const BANNER_S := 3.2             # how long a zone's name takes to cross the screen
const ASTRONAUT: PackedScene = preload("res://surface/astronaut.tscn")
const SUIT_TOUCH: PackedScene = preload("res://ui/touch_layer.tscn")
const HUD: PackedScene = preload("res://ui/hud.tscn")
const HUD_DROP := 50.0            # px: the suit's HUD stands under this scene's own lines
const DOCK_LOOK_TICKS := 15       # how often the body to dock on is looked for
const SITE_LOOK_TICKS := 30       # how often the ship pieces dug free are looked at
const CRATE_SPEED := 240.0        # px/s: a crate on its way to the ship's hold
const SUIT_BALL := 8.0            # px: the suit as a ball, among the loose things

static var _view := 0             # which of VIEWS the player has chosen: kept while the game runs

@onready var _chunks: ChunkManager = $ChunkManager
@onready var _field_view: SpaceFieldView = $Field
@onready var _ship: SpaceShip = $Ship
@onready var _loose: Loose = $Loose
@onready var _pickups: Pickups = $Pickups
@onready var _camera: Camera2D = $Camera
@onready var _info: Label = $Layer/Info
@onready var _stars: Control = $Back/Stars
@onready var _touch: CanvasLayer = $Touch

## The one set of dials, reached through a variable: never read a dial as SPACE.x (a const
## resource's property is worked out when the script is compiled; space_toy.gd has the story).
var _space: SpaceFlightDef = SPACE
var def: SpaceFlightDef           # the dials as this ship flies them
## The ship is a built ship of the game's, flown up here (Game.flight["space"]): its fuel
## is real, it can go down, and the game is saved as it floats.
var joined := false
var going_down := -1              # the disc (an index into field.discs) it is going down through, or -1
## 0 to 1: how dark the screen is. The change between a planet and space is made in the
## dark, the view on the ship all the while (launch_toy.gd has why).
var _veil: float = 0.0
var _veil_rect := ColorRect.new()
var _zoom_arrive := false         # it arrives flying: the view begins as far out as the flight view was
var _zoom_now: float = 0.4        # the view's own zoom, before that pull
var _tow := Button.new()
var _was_moving := false
var field: SpaceField
var zone: int = -1                # the zone the ship is in
var scooped: Dictionary[StringName, int] = {}      # what this flight has taken: a resource's id, or &"fuel" (canisters)
var _news := ""                   # the last thing taken, for the HUD
var _news_s: float = 0.0
var crashes: int = 0              # how often it has crashed (SpaceFlightDef.crash_speed or harder)
var _shake: float = 0.0           # screen px the camera is shaken by, dying away
var _fx := CrashFx.new()
var bumps: int = 0                # how often the ship has struck something fixed, at KNOCK or harder
var hardest: float = 0.0          # and the hardest of them, px/s
var worst_ms: float = 0.0         # the longest frame since the scene opened
var most_live: int = 0            # the most chunks alive at once
var _input_source := SpaceInputSource.new()
## The astronaut, out of the ship; null while he is aboard.
var suit: Astronaut
var _suit_input := LocalInputSource.new()
var _suit_body := SpaceState.new()     # him as LooseField.suit asks for him
var _charge: RechargePoint        # the hatch as a recharge point, while he is out
var _suit_touch: CanvasLayer      # the digging game's two sticks, up while he is out
var _hud: CanvasLayer             # and its HUD: his energy, his pack, what he finds
var _hub: Hub                     # the PACK screen, and SCAN: his while he is out (step 11: there are parts in the rocks)
var _scan: ScanButton
## Docking (section 6): the assist has the ship, then the cord goes out; `cord` is 0 to 1,
## how far out it is, and the ship is docked (SpaceState.docked) when it has hold.
var docking := false
var dock_phase: int = DockPilot.Phase.FLY
var cord: float = 0.0
var dock_near: int = -1           # the body DOCK is offered for (an index into field.bodies), or -1
var _dock_at: int = -1            # the body it is docking on, or docked on
var _dock_mid := Vector2.ZERO     # that body's middle, px
var _dock_radius: float = 0.0     # and how far from it its skin is, toward the ship
var _dock_skin := Vector2.INF     # where the cord has hold
var _dock := Button.new()
var _door := Button.new()         # EXIT, or BOARD
var _fuel_btn := Button.new()     # FUEL: a built ship at rest, from the ice in its store (step 13)
## The tank filling from the ship's store (tech spec M6 section 8: "FUEL ... of a ship at
## rest, from ice in the ship's store. No hose, no fabricator"). The planet's own pump
## (Fuelling) and its numbers (Tunables.fuel_per_ice, fuel_fill_s). It stops when she moves.
var fuelling := false
var _pump := Fuelling.new()
var _cord_node := Node2D.new()
var _crates: Array[Dictionary] = []    # { "pos", "title" }: crates flying to the ship (the part is in the hold already)
var _crate_node := Node2D.new()
var _told_far: Dictionary[StringName, bool] = {}       # the pieces he has been told are too far from the ship
var _pick := Button.new()
var _zoom := Button.new()
var _map := Button.new()
var _backdrop := SpaceBackdrop.new()
var _banner := Label.new()
var _banner_s: float = BANNER_S   # how long the name has been crossing; BANNER_S: it is gone
var _named: int = -1              # the zone whose name was last sent across
var _chart := SpaceChart.new()
var _chart_layer := CanvasLayer.new()
var _buttons := CanvasLayer.new()
var _flight: FlightDef = FLIGHT
var _which := 0                   # 0: the free test ship; n: the nth ship standing in the game
var _tick := 0
var _star_points: Array[PackedVector2Array] = []
var _field_px := Vector2.ZERO
var _barrier_px: float = 0.0
var _window_worst: float = 0.0
var _shown_worst: float = 0.0
var _window_s: float = 0.0


func _enter_tree() -> void:
	# Drawn at the screen's own resolution, as the toys are: this scene zooms.
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var panel := get_node(^"TuningPanel")
	panel.set(&"target", SPACE)
	panel.set(&"defaults", SpaceFlightDef.stock(SPACE, OVERRIDE_PATH, Game.saves_enabled))
	panel.set(&"override_path", OVERRIDE_PATH)


func _exit_tree() -> void:
	if suit != null:                             # the scene closed with him out: what he carries was kept by Save.keep_scene
		Game.players.erase(suit)
		Save.hold = false
		_loose.no_suit()
	_space.obstacle = Callable()
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT      # the digging game's pixel canvas


func _ready() -> void:
	process_priority = 10                        # after the ship has placed itself for this frame
	field = Game.edits.sampler.space
	if field == null:
		push_error("space.tscn opened in a world that is not space (%s): Save.go_to_world(&\"space\", ...) first" % Game.world)
		return
	_field_px = Vector2(field.size * WorldCoords.TILE_PX)
	_barrier_px = float(field.def.barrier_tiles * WorldCoords.TILE_PX)
	_field_view.field = field
	_space.obstacle = _push_out
	joined = Game.fly_built and Game.flight.has("space")
	if joined:
		_arrive()
	else:
		_set_ship(0)
		_ship.put(start())
	_ship.bumped.connect(_on_bumped)
	_loose.open(field)
	_loose.process_physics_priority = 5          # stepped by this scene, after the ship has moved
	_loose.taken.connect(_on_taken)
	_loose.struck.connect(func(at: Vector2, n: Vector2, radius: float, broke: bool) -> void:
		_fx.burst(at, n, clampf(radius / 40.0, 0.0, 1.0) * (0.6 if broke else 0.2), true))
	_loose.suit_took.connect(_on_suit_took)
	_loose.no_suit()
	add_child(_suit_input)                       # fills nothing until someone is out
	_suit_input.adrift = true
	_suit_touch = SUIT_TOUCH.instantiate() as CanvasLayer
	add_child(_suit_touch)
	_suit_touch.set("blocked", true)
	_hud = HUD.instantiate() as CanvasLayer
	_hud.set("in_space", true)
	_hud.set("drop", HUD_DROP)
	_hud.visible = false
	add_child(_hud)
	# what the rocks hold, seen as on the planet: the scanner's glints, and dots round ground his laser cannot cut
	_pickups.add_sibling(LootGlints.new())
	_pickups.add_sibling(GateOutline.new())
	_scan = ScanButton.new()
	add_child(_scan)
	_hub = Hub.new()
	add_child(_hub)
	_hub.toggled.connect(func(open: bool) -> void:
		_suit_input.enabled = not open
		_suit_touch.set("blocked", open or suit == null))
	_hub.drop_requested.connect(func(item: Item) -> void:
		if suit != null:
			_pickups.put_down(item, suit.position))
	_suit_ui(false)
	# what is placed in space: found, dug round and opened as on the planet (Salvage). Before the chunks, as there
	var salvage := Salvage.new()
	salvage.name = "Salvage"
	add_child(salvage)
	move_child(salvage, _chunks.get_index())
	Events.drone_news.connect(_say)
	Events.site_uncovered.connect(_on_site_uncovered)
	_crate_node.draw.connect(_draw_crates)
	add_child(_crate_node)
	_cord_node.draw.connect(_draw_cord)
	add_child(_cord_node)
	move_child(_cord_node, _ship.get_index())    # over the rocks, under the ship
	_input_source.taken_back.connect(func() -> void: _stop_docking("YOU HAVE THE SHIP"))
	Events.tile_changed.connect(func(_cell: Vector2i, _old: int, _new: int, _by: int) -> void: _solid.clear())
	add_child(_fx)                               # over the ship
	_input_source.input = _ship.input
	add_child(_input_source)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for layer: Array in STAR_LAYERS:
		var points := PackedVector2Array()
		for i in int(layer[1]):
			points.append(Vector2(rng.randf_range(0.0, STAR_TILE), rng.randf_range(0.0, STAR_TILE)))
		_star_points.append(points)
	_stars.draw.connect(_draw_stars)
	_info.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_info.add_theme_color_override(&"font_outline_color", Game.t.color_bg)
	_info.add_theme_constant_override(&"outline_size", 3)
	_info.add_theme_font_size_override(&"font_size", 8)
	_info.add_theme_constant_override(&"line_spacing", -2)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The buttons stand over the touch sticks (layer 10): under them SHIP and VIEW took no
	# touch in the toy (Joey's phone, 2026-11-29).
	_buttons.layer = 15
	add_child(_buttons)
	_tow.text = "TOW BACK  (H)"
	_tow.pressed.connect(tow_back)
	_tow.visible = false
	_pick.visible = not joined                   # a built ship is the one that was flown here
	($SceneSwitch as CanvasLayer).visible = not joined      # and its ways home are down through the disc, or a tow: not a button
	_dock.pressed.connect(toggle_dock)
	_dock.visible = false
	_door.pressed.connect(door)
	_door.visible = false
	_fuel_btn.pressed.connect(begin_fuel)
	_fuel_btn.visible = false
	for button: Button in [_pick, _zoom, _map, _tow, _dock, _door, _fuel_btn]:
		button.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(button)
		button.resized.connect(_layout)
		_buttons.add_child(button)
	_pick.pressed.connect(next_ship)
	_zoom.pressed.connect(next_view)
	_zoom.text = "VIEW: %s  (Z)" % VIEWS[_view]
	_map.pressed.connect(toggle_map)
	_map.text = "MAP  (M)"
	# each look's picture: over the stars, under everything of the world
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.add_sibling(_backdrop)
	# a zone's name, crossing the screen
	_banner.add_theme_font_size_override(&"font_size", 20)
	_banner.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_banner.add_theme_color_override(&"font_outline_color", Game.t.color_bg)
	_banner.add_theme_constant_override(&"outline_size", 4)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	$Layer.add_child(_banner)
	# the dark for a change of scene, over everything
	_veil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil_rect.color = Color(Game.t.color_bg, _veil)
	var veil_layer := CanvasLayer.new()
	veil_layer.layer = 20
	add_child(veil_layer)
	veil_layer.add_child(_veil_rect)
	# the small map, over the buttons
	_chart_layer.layer = 16
	add_child(_chart_layer)
	_chart.field = field
	_chart.ship = _ship.state
	_chart.visible = false
	_chart.shut.connect(toggle_map)
	_chart_layer.add_child(_chart)
	var planet := _touch.get_node_or_null(^"Root/Planet") as Control
	if planet != null:
		planet.visible = false                   # the round planet's view has no meaning here
	_zoom_now = _space.zoom_fly if _zoom_arrive else _space.zoom_rest
	_camera.zoom = Vector2(_zoom_now, _zoom_now)
	_camera.position = _ship.position
	_frame_camera(0.0)
	_camera.make_current()
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_set_view()
	# a game closed with the ship docked, or with its astronaut out of it: as it was
	if joined and Game.flight.has("space"):
		var sp: Dictionary = Game.flight["space"]
		if bool(sp.get("docked", false)):
			_dock_again()
		if bool(sp.get("out", false)):
			var saved := Save.player_state(0)
			suit_out(Vector2(float(saved["x"]), float(saved["y"])) if saved.has("x") else Vector2.INF, float(saved.get("energy", -1.0)))
		sp.erase("out")


## A built ship arrives (Game.flight["space"]): up from its planet, beside the disc on
## the side it left over, going outward, the view pulled back to the disc as the flight
## view left it; or, in a game opened again, at rest where it floated.
func _arrive() -> void:
	var sp: Dictionary = Game.flight["space"]
	_ship.build(Game.plan_now())
	_flight = ShipStats.from(Game.ship_now(), Game.component_defs, FLIGHT).def
	_refresh_def()
	_ship.state.fuel = clampf(Game.ship_now().fuel, 0.0, def.fuel_max)
	if sp.has("pos"):                            # a game opened again
		_ship.put(Vector2(float(sp["pos"][0]), float(sp["pos"][1])))
		_ship.state.heading = float(sp.get("heading", -PI / 2.0))
		_ship.put(_ship.state.pos)
		return
	var disc := disc_of(StringName(str(sp.get("planet", Game.HOME))))
	if disc < 0:
		_ship.put(start())
		return
	var d := field.discs[disc]
	var angle := float(sp.get("angle", -PI / 2.0))
	_ship.state.heading = angle
	_ship.put(SpaceJoin.out_place(d.mid, d.radius, d.air, angle) * WorldCoords.TILE_PX)
	_ship.state.vel = Vector2.from_angle(angle) * minf(float(sp.get("speed", 0.0)), def.top)
	_veil = 1.0                                  # out of the dark the flight view went into
	_zoom_arrive = true


## The disc of a planet in the field (an index into field.discs), or -1.
func disc_of(planet: StringName) -> int:
	for i in field.discs.size():
		if field.discs[i].planet == planet:
			return i
	return -1


## Down through a planet's disc (tech spec M6 section 7): into its air the screen dips to
## dark, and the planet's own flight view opens, the ship high over the side it flew in on.
func _go_down(delta: float) -> void:
	var s := _ship.state
	if going_down < 0:
		var into := field.disc_at(s.pos / WorldCoords.TILE_PX)
		if into < 0 or not joined or field.discs[into].planet != StringName(str(Game.flight["space"].get("planet", Game.HOME))) \
				or not ResourceLoader.exists("res://data/planets/%s.tres" % field.discs[into].planet):
			return
		going_down = into
		_input_source.enabled = false            # it flies on as it was going, into the dark
		_ship.input.aim = Vector2.ZERO
		_ship.input.throttle = 0.0
		_ship.input.brake = false
		return
	if _veil < 0.999:
		return
	var d := field.discs[going_down]
	Game.ship_now().fuel = clampf(s.fuel, 0.0, Game.ship_now().hull.fuel)
	Game.flight["reentry"] = {"angle": SpaceJoin.side_of(d.mid, s.pos / WorldCoords.TILE_PX), "heading": s.heading, "vel": s.vel}
	Game.flight.erase("space")
	set_physics_process(false)
	Save.go_to_world(d.planet, LAUNCH)


## Out of fuel: fetched back to the ground it left, empty, and the digging world opens there.
func tow_back() -> void:
	if not joined or going_down >= 0 or _ship.state.fuel > 0.0 or suit != null:
		return
	var home := StringName(str(Game.flight["space"].get("planet", Game.HOME)))
	Game.tow_flight_from_space()
	set_physics_process(false)
	Save.go_to_world(home, SURFACE)


## The camera on the ship (on the astronaut while he is out), and the dark that covers a change of scene.
func _frame_camera(delta: float) -> void:
	_veil = move_toward(_veil, 1.0 if going_down >= 0 else 0.0, delta / VEIL_S)
	_veil_rect.color = Color(Game.t.color_bg, _veil)
	_camera.zoom = Vector2(_zoom_now, _zoom_now)
	_camera.position = suit.position if suit != null else _ship.position


## Where a suit floats at the hatch: beside the hull, on whichever side has no rock in
## it; failing both, off its tail or its nose.
func hatch_place() -> Vector2:
	var s := _ship.state
	var nose := Vector2.from_angle(s.heading)
	var side := nose.orthogonal()
	var out := _ship.half.x + _space.hatch_gap + Astronaut.HALF_H
	var along := _ship.half.y + _space.hatch_gap + Astronaut.HALF_H
	var spots: Array[Vector2] = [s.pos + side * out, s.pos - side * out, s.pos - nose * along, s.pos + nose * along]
	if s.docked and _dock_skin != Vector2.INF:   # docked: on the cord's side, which is what he leaves and comes back by
		var skin := _dock_skin
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(skin) < b.distance_squared_to(skin))
	return Weightless.clear_spot(PackedVector2Array(spots), Vector2(Astronaut.HALF_W + 1.0, Astronaut.HALF_H + 1.0), _is_solid)


## EXIT (X): out of the ship, which must be at rest (docked or not). He floats at the
## hatch with the pack, the suit and the look of the game's own astronaut and a full suit
## of energy; the ship holds where it is and is not flown until he is aboard again.
## `at` and `energy`: a game opened again, where and how he was.
func suit_out(at := Vector2.INF, energy: float = -1.0) -> bool:
	if suit != null or going_down >= 0 or docking or _ship.state.tumble > 0.0 or _ship.state.vel.length() > 1.0:
		return false
	suit = ASTRONAUT.instantiate() as Astronaut
	suit.position = at if at != Vector2.INF else hatch_place()
	_ship.add_sibling(suit)
	var saved := Save.player_state(suit.player_id)
	if saved.get("pack") is Dictionary:
		suit.pack.load_data(saved["pack"])
	if saved.get("suit") is Array:
		suit.suit.load_data(saved["suit"])
	if saved.has("look"):
		suit.look = int(saved["look"])
	suit.refresh_stats()
	suit.set_energy(energy if energy >= 0.0 else suit.stats.energy_max)
	suit.bounds = Rect2(Vector2(_barrier_px, _barrier_px), _field_px - Vector2(_barrier_px, _barrier_px) * 2.0)
	suit.hatch = hatch_place()
	_charge = RechargePoint.new()                # the ship at rest charges the suit and takes the pack, as a ship on the ground does
	_charge.position = suit.hatch
	_ship.add_sibling(_charge)
	Game.players.append(suit)
	Save.hold = not joined                       # the free test ship is no ship of the game's: nothing to save him with
	Save.request_save()
	_suit_input.input = suit.input
	if not DisplayServer.is_touchscreen_available() and not Game.t.debug_touch_on_desktop:
		_suit_input.mouse_aim_origin = suit
	_input_source.enabled = false                # the ship is not flown while he is out: it holds where it is
	_ship.input.aim = Vector2.ZERO
	_ship.input.throttle = 0.0
	_ship.input.brake = true
	_touch.set("blocked", true)
	_suit_touch.set("blocked", false)
	_suit_ui(true)
	_hud.call("_on_energy_changed", suit.player_id, suit.energy)
	return true


## His HUD, PACK and SCAN: up while he is out of the ship, away (and deaf) while he is aboard.
func _suit_ui(out: bool) -> void:
	_hud.visible = out
	for ui: CanvasLayer in [_hub, _scan]:
		ui.visible = out
		ui.process_mode = Node.PROCESS_MODE_INHERIT if out else Node.PROCESS_MODE_DISABLED
	if out:
		_hub._refresh.call_deferred()


## True while he is near enough to the hull to go aboard (SpaceFlightDef.board_reach).
func near_ship() -> bool:
	if suit == null:
		return false
	var local := (suit.position - _ship.state.pos).rotated(-(_ship.state.heading + PI / 2.0))
	return (local.abs() - _ship.half).max(Vector2.ZERO).length() <= _space.board_reach


## BOARD (X): back in the ship, from beside its hull, with what he carries kept for the
## game. Not while the drones have him.
func suit_in() -> bool:
	if suit == null or suit.haul.active() or not near_ship():
		return false
	Save.keep_aboard()
	Game.players.erase(suit)
	suit.queue_free()
	suit = null
	_charge.queue_free()
	_charge = null
	Save.hold = false
	_suit_input.input = null
	_suit_input.mouse_aim_origin = null
	_input_source.enabled = going_down < 0
	_touch.set("blocked", false)
	_suit_touch.set("blocked", true)
	if _hub.is_open:
		_hub.toggle()
	_suit_input.enabled = true
	_suit_ui(false)
	_loose.no_suit()
	if joined:
		Save.save_now()                          # afloat again, with him aboard
	return true


## True while a built ship can be fuelled: his own ship, he aboard, at rest (docked or not).
func can_fuel() -> bool:
	var s := _ship.state
	return joined and going_down < 0 and suit == null and not docking and s.tumble <= 0.0 and s.vel.length() <= 1.0 and _ship.input.throttle <= 0.0


## FUEL (F): the tank fills while ice lasts in the ship's store. False, and why is said,
## if there is nothing to do.
func begin_fuel() -> bool:
	if fuelling or not can_fuel():
		return false
	var ship := Game.ship_now()
	if ship.fuel >= ship.hull.fuel - 0.0001:
		_say("THE TANK IS FULL")
		return false
	if int(Game.stored.get(&"ice", 0)) <= 0:
		_say("NO ICE IN THE SHIP: DIG SOME FOR FUEL")
		return false
	fuelling = true
	_pump.bank = 0.0
	_say("FUELLING")
	return true


## A tick of the pump. (The game's ship has this tick's fuel already: _physics_process.)
func _work_fuel(delta: float) -> void:
	if not fuelling:
		return
	var ship := Game.ship_now()
	var going := can_fuel() and _pump.step(ship, Game.stored, Game.t.fuel_per_ice, Game.t.fuel_fill_s, delta)
	_ship.state.fuel = clampf(ship.fuel, 0.0, def.fuel_max)
	if going:
		return
	fuelling = false
	var share := roundi(ship.fuel / ship.hull.fuel * 100.0)
	if can_fuel():
		_say("THE TANK IS FULL" if share >= 100 else "OUT OF ICE: THE TANK IS AT %d%%" % share)
	Save.save_now()


## The one button for both: EXIT aboard, BOARD out.
func door() -> void:
	if suit == null:
		suit_out()
	else:
		suit_in()


## The body to dock on from where the ship is: the nearest by its reach that has tiles,
## within the assist's range; -1 for none.
func dock_body() -> int:
	var at := _ship.state.pos / WorldCoords.TILE_PX
	var best := -1
	var best_d := INF
	for i in field.bodies.size():
		var b := field.bodies[i]
		if absf(b.mid.x - at.x) > b.reach + 80.0 or absf(b.mid.y - at.y) > b.reach + 80.0 or not (b.has_tiles() or b.kind == SpaceField.Kind.DERELICT):
			continue
		var d := (at.distance_to(b.mid) - b.reach) * WorldCoords.TILE_PX - def.radius
		if d < def.dock_range and d < best_d and b.reach * WorldCoords.TILE_PX >= def.dock_least:
			best_d = d
			best = i
	return best


## Takes body `at` as the one to dock on: its middle, and where a line from the ship to
## it meets its skin. False if that line meets nothing (it is dug away there).
func _dock_on(at: int) -> bool:
	var mid := field.bodies[at].mid * WorldCoords.TILE_PX
	var skin := DockPilot.skin(_ship.state.pos, mid, _is_solid)
	if skin == Vector2.INF:
		return false
	_dock_at = at
	_dock_mid = mid
	_dock_skin = skin
	_dock_radius = mid.distance_to(skin)
	return true


## DOCK (E): the docking assist takes the ship to rest a cord's length off the nearest
## body, and the cord goes out. Pressed while it flies: the player has the ship again.
func toggle_dock() -> void:
	if suit != null or going_down >= 0 or _ship.state.tumble > 0.0:
		return
	if docking:
		_stop_docking("YOU HAVE THE SHIP")
		return
	if _ship.state.docked:
		return
	var at := dock_body()
	if at < 0:
		return
	if not _dock_on(at):
		_say("NOTHING THERE FOR THE CORD TO TAKE HOLD OF")
		return
	docking = true
	dock_phase = DockPilot.Phase.FLY
	_input_source.autopilot = _fly_dock


func _fly_dock(inp: SpaceInput) -> void:
	dock_phase = DockPilot.fly(def, _ship.state, _dock_mid, _dock_radius, inp)
	if dock_phase == DockPilot.Phase.DOCKED:         # at rest by the body: the cord goes out, and docked when it has hold
		inp.aim = Vector2.ZERO
		inp.throttle = 0.0
		_ship.state.vel = Vector2.ZERO
		cord = minf(cord + 1.0 / (60.0 * maxf(def.cord_s, 0.05)), 1.0)
		if cord >= 1.0:
			if not _dock_on(_dock_at):               # (dug away meanwhile)
				_stop_docking("NOTHING THERE FOR THE CORD TO TAKE HOLD OF")
				return
			_ship.state.docked = true
			docking = false
			_input_source.autopilot = Callable()
			_say("DOCKED")
			if joined:
				Save.save_now()


func _stop_docking(words: String) -> void:
	if docking and words != "":
		_say(words)
	docking = false
	_input_source.autopilot = Callable()


## A game opened again with the ship docked: the cord is out as it was, if what it held is still there.
func _dock_again() -> void:
	var at := dock_body()
	if at >= 0 and _dock_on(at):
		_ship.state.docked = true
		cord = 1.0


## The cord while the ship is docked: it lets go if what it held has been dug away.
func _tend_cord(delta: float) -> void:
	var s := _ship.state
	if s.docked:
		cord = 1.0
		if _tick % 30 == 0 and not _dock_on(_dock_at):
			s.docked = false
			_say("THE CORD HAS NOTHING LEFT TO HOLD")
	elif not (docking and dock_phase == DockPilot.Phase.DOCKED):
		cord = maxf(cord - delta * 5.0, 0.0)         # let go: it reels in
	if _tick % DOCK_LOOK_TICKS == 0:
		dock_near = dock_body() if suit == null and not s.docked and going_down < 0 else -1
	_cord_node.queue_redraw()


## The cord, from the hull's side nearest the body to the body's skin: a line with a
## little slack in it, a reel at the ship and a clamp on the rock (the toy's, step 1).
func _draw_cord() -> void:
	if cord <= 0.0 or _dock_skin == Vector2.INF:
		return
	var t := Game.t
	var w := 1.0 / _camera.zoom.x
	var to := _dock_skin
	var dir := (to - _ship.position).normalized()
	var from := _ship.position + dir * minf(_ship.half.x, _ship.half.y) * 0.9
	var tip := from.lerp(to, cord)
	var across := Vector2(-dir.y, dir.x)
	var slack := 7.0 * sin(cord * PI) + (2.0 if cord >= 1.0 else 0.0)
	var pts := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		pts.append(from.lerp(tip, f) + across * slack * sin(f * PI))
	_cord_node.draw_polyline(pts, t.color_astronaut, maxf(w * 1.5, 1.0))
	_cord_node.draw_rect(Rect2(from - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), t.color_bg)
	_cord_node.draw_rect(Rect2(from - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), t.color_astronaut, false, maxf(w, 1.0))
	if cord >= 1.0:
		_cord_node.draw_line(tip - across * 9.0, tip + across * 9.0, t.color_astronaut, maxf(w * 2.0, 1.0))
		_cord_node.draw_line(tip - across * 9.0, tip - across * 9.0 + dir * 7.0, t.color_astronaut, maxf(w * 1.5, 1.0))
		_cord_node.draw_line(tip + across * 9.0, tip + across * 9.0 + dir * 7.0, t.color_astronaut, maxf(w * 1.5, 1.0))
	else:
		_cord_node.draw_circle(tip, 4.0, t.color_astronaut)


## Something placed in space is dug out (Salvage): a derelict's hold has opened, or a ship piece is free.
func _on_site_uncovered(id: StringName) -> void:
	var p := Game.edits.sampler.structures.find(id)
	if p != null:
		_say("THE DERELICT'S HOLD IS OPEN" if p.part == &"wreck" else "%s DUG FREE" % p.title)
	_tend_sites()


## The ship pieces dug free (section 9): with the ship at rest within `crate_reach` tiles
## its drones crate one and it is in the ship's hold: its tiles go from the rock, and a
## crate flies to the hull. Too far, or the ship moving: he is told once what it wants.
func _tend_sites() -> void:
	var st := Game.edits.sampler.structures
	var s := _ship.state
	for i in st.placements.size():
		var p := st.placements[i]
		if p.part == &"wreck" or Game.sections.stage(p.id) != SectionState.DUG_OUT:
			continue
		var mid := (Vector2(p.cell) + Vector2(p.size) * 0.5) * WorldCoords.TILE_PX
		if s.vel.length() > 1.0 or mid.distance_to(s.pos) > _space.crate_reach * WorldCoords.TILE_PX:
			if not _told_far.has(p.id):
				_told_far[p.id] = true
				_say("%s IS FREE: BRING THE SHIP WITHIN %d TILES OF IT AND HER DRONES WILL CRATE IT" % [p.title, roundi(_space.crate_reach)])
			continue
		Game.sections.advance(p.id, SectionState.IN_BEAM)
		for y in p.size.y:
			for x in p.size.x:
				if p.solid[y * p.size.x + x] != 0:
					Game.set_tile(p.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
		Game.hold.append(p.id)
		Events.section_lifted.emit(i)
		_crates.append({"pos": mid, "title": p.title})
		_say("%s CRATED: ON ITS WAY TO THE SHIP'S HOLD" % p.title)
		Save.request_save()


func _draw_crates() -> void:
	var t := Game.t
	var w := maxf(1.0 / _camera.zoom.x, 1.0)
	for c in _crates:
		var box := Rect2(Vector2(c["pos"]) - Vector2(9.0, 9.0), Vector2(18.0, 18.0))
		_crate_node.draw_rect(box, t.color_bg)
		_crate_node.draw_rect(box, t.color_anvil, false, w * 1.5)
		_crate_node.draw_line(box.position, box.end, t.color_anvil, w)
		_crate_node.draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), t.color_anvil, w)


## A word for the HUD's third line, for a while.
func _say(words: String) -> void:
	_news = words
	_news_s = NEWS_S


## Has his pack room for what a loose thing is? (A crate: what its own roll says it holds.)
func _suit_takes(kind: int, salt: int) -> bool:
	var what: StringName = LooseField.RESOURCE.get(kind, Pack.RESOURCES[salt % Pack.RESOURCES.size()])
	return suit != null and suit.pack.resource(what) < suit.pack.stack


## He floated into a bit or a crate: into his pack; what does not fit stays where it was, to pick up.
func _on_suit_took(kind: int, salt: int, at: Vector2) -> void:
	if suit == null:
		return
	var what: StringName = LooseField.RESOURCE.get(kind, Pack.RESOURCES[salt % Pack.RESOURCES.size()])
	var n := CRATE_HOLDS if kind == LooseField.Kind.CRATE else 1
	var left := suit.pack.add_resource(what, n)
	Events.resource_collected.emit(suit.player_id, what, suit.pack.resource(what))
	if left > 0:
		_pickups.drop_resource(what, left, at)
	_news = "%s+%d %s IN THE PACK" % ["A CRATE: " if kind == LooseField.Kind.CRATE else "", n - left, String(what).to_upper()]
	_news_s = NEWS_S


## The astronaut out of the ship, one tick: where the hatch is, the ground under him
## loaded or not, and the loose things he touches.
func _tend_suit() -> void:
	if suit == null:
		return
	suit.hatch = hatch_place()
	_charge.position = suit.hatch
	suit.frozen = not _chunks.is_ready_at(suit.position)
	_suit_body.pos = suit.position
	_suit_body.vel = suit.velocity
	if suit.haul.active():                       # carried: nothing he touches counts, but things round him are alive
		_loose.things.second = suit.position
		return
	_loose.step_suit(_suit_body, SUIT_BALL, _space, _suit_takes)
	if _suit_body.pos != suit.position:
		suit.position = _suit_body.pos
	suit.velocity = _suit_body.vel


## Where the free test ship begins: north of the home planet, just
## beyond what is kept clear round it. With no home in the field: the field's middle.
func start() -> Vector2:
	for d in field.discs:
		if d.planet == Game.HOME:
			return (d.mid + Vector2(0.0, -(d.keep + START_CLEAR))) * WorldCoords.TILE_PX
	return _field_px * 0.5


## SpaceFlightDef.obstacle: the tiles of space and the barrier, against the hull as long
## and as wide as it is, turned the way it points (SpaceBump.push_out_hull; the model's
## one ball is not used: some hulls are over twice as long as wide).
func _push_out(pos: Vector2, _radius: float) -> Vector2:
	# most of the time nothing is near: then only the barrier is asked about
	var reach := ceili(_ship.half.length() / WorldCoords.TILE_PX) + 2
	var corner := WorldCoords.px_to_cell(pos) - Vector2i(reach, reach)
	var near := field.touches(corner, reach * 2 + 1) or not Game.edits.chunk_edits(WorldCoords.cell_to_chunk(WorldCoords.px_to_cell(pos))).is_empty()
	return SpaceBump.push_out_hull(pos, _ship.state.heading, _ship.half.y, _ship.half.x, _is_solid if near else _nothing, _field_px, _barrier_px)


func _nothing(_cell: Vector2i) -> bool:
	return false


## Game.is_solid, remembered: a ship leaning on a rock asks about the same few hundred
## tiles tick after tick, and each answer is a walk through the generator. Forgotten when
## any tile changes, and when it has grown large.
var _solid: Dictionary[Vector2i, bool] = {}
func _is_solid(cell: Vector2i) -> bool:
	var known: Variant = _solid.get(cell)
	if known != null:
		return known
	if _solid.size() > 65536:                    # (8192 until step 7: many loose things beside rocks ask about many more tiles)
		_solid.clear()
	var solid := Game.is_solid(cell)
	_solid[cell] = solid
	return solid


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
	_flight = ShipStats.from(standing.ship, Game.component_defs, FLIGHT).def if standing != null else FLIGHT
	_refresh_def()
	_ship.state.fuel = def.fuel_max
	_pick.text = "SHIP: %s  (N)" % _ship.title


## The dials as the panel has them now, for the ship in hand.
func _refresh_def() -> void:
	def = _space.for_ship(_flight, _ship.ball())
	# With one stick the right stick has nothing to do: it is put away.
	var right := _touch.get_node_or_null(^"Root/ThrottleStick") as Control
	if right != null and _touch.visible:
		right.visible = not def.one_stick
		right.process_mode = Node.PROCESS_MODE_DISABLED if def.one_stick else Node.PROCESS_MODE_INHERIT
	_ship.def = def
	_input_source.def = def


func next_ship() -> void:
	if joined or suit != null:
		return
	var at := _ship.state.pos
	_set_ship(_which + 1)
	_ship.put(at + _push_out(at, def.radius))        # a bigger ship beside a rock: clear of it


## MAP: the small map, opened or shut.
func toggle_map() -> void:
	_chart.visible = not _chart.visible


## VIEW: the next of AUTO, FAR and WIDE.
func next_view() -> void:
	_view = (_view + 1) % VIEWS.size()
	_zoom.text = "VIEW: %s  (Z)" % VIEWS[_view]


## The ship struck something fixed. A crash (on the nose and hard: the model has thrown
## it back, tumbling): a flash, sparks and chips where it struck, and the camera is
## shaken. A hard blow anywhere else: a few sparks and a small shake.
func _on_bumped(speed: float) -> void:
	if speed >= KNOCK:                           # leaning on a rock is not a knock
		bumps += 1
	hardest = maxf(hardest, speed)
	var s := _ship.state
	var hard := clampf(inverse_lerp(def.crash_speed, maxf(def.top, def.crash_speed + 1.0), speed), 0.0, 1.0)
	var at := s.pos - s.bump_n * minf(_ship.half.x, _ship.half.y)
	if s.crashed:
		crashes += 1
		_fx.burst(at, s.bump_n, hard)
		_shake = maxf(_shake, lerpf(SHAKE_PX * 0.5, SHAKE_PX, hard))
	elif speed >= SCRAPE:                        # a blow to its side, or a lighter one: seen and felt, but still flown
		_fx.burst(at, s.bump_n, hard, true)
		_shake = maxf(_shake, SHAKE_PX * 0.3)


## The ship flew into something to take. A bit of ore, ice or crystal, or a crate (three
## of one thing): into the store, for a built ship; a canister: into the tank.
func _on_taken(kind: int, salt: int, _at: Vector2) -> void:
	var what := &"fuel"
	var n := 1
	if kind == LooseField.Kind.CANISTER:
		_ship.state.fuel = minf(_ship.state.fuel + def.fuel_max * def.canister_fuel, def.fuel_max)
	else:
		what = LooseField.RESOURCE.get(kind, Pack.RESOURCES[salt % Pack.RESOURCES.size()])      # a crate: what it holds is its own roll
		n = CRATE_HOLDS if kind == LooseField.Kind.CRATE else 1
		if joined:
			Game.stored[what] = int(Game.stored.get(what, 0)) + n
			Events.resources_stored.emit(0)
	scooped[what] = int(scooped.get(what, 0)) + n
	_news = "FUEL CANISTER: +%d%% FUEL" % roundi(def.canister_fuel * 100.0) if what == &"fuel" else "%s+%d %s" % ["A CRATE: " if kind == LooseField.Kind.CRATE else "", n, String(what).to_upper()]
	_news_s = NEWS_S


## What the camera shows, in the world's px, told to the chunks.
func _set_view() -> void:
	var size := get_viewport_rect().size / _camera.zoom
	_chunks.set_view(Rect2(_camera.position - size * 0.5, size))
	_loose.view = Rect2(_camera.position - size * 0.5, size)


func _physics_process(delta: float) -> void:
	if field == null:
		return
	_tick += 1
	if _tick % REFRESH_TICKS == 0:
		_refresh_def()
	var s := _ship.state
	if joined:
		# the game's own ship: its tank is real, and where it floats is kept for the save
		Game.ship_now().fuel = clampf(s.fuel, 0.0, Game.ship_now().hull.fuel)
		if Game.flight.has("space"):
			Game.flight["space"]["pos"] = [s.pos.x, s.pos.y]
			Game.flight["space"]["heading"] = s.heading
			Game.flight["space"]["docked"] = s.docked
		var moving := s.vel.length() > 1.0
		if (_was_moving and not moving) or _tick == 30:      # come to rest, and on arriving: the game is saved as it floats
			Save.save_now()
		_was_moving = moving
		_work_fuel(delta)
		_go_down(delta)
	elif s.vel == Vector2.ZERO and _ship.input.throttle <= 0.0:
		s.fuel = minf(s.fuel + def.fuel_max * delta / REFILL_S, def.fuel_max)
	if going_down < 0:
		_tend_suit()
		_loose.step(delta, def, s, _ship.half, _is_solid)
	_tend_cord(delta)
	if _tick % SITE_LOOK_TICKS == 0:
		_tend_sites()
	for c in _crates:                                # crates on their way to the hull
		c["pos"] = Vector2(c["pos"]).move_toward(s.pos, CRATE_SPEED * delta)
		if Vector2(c["pos"]).distance_to(s.pos) < 4.0:
			_say("%s IS IN THE SHIP'S HOLD (%d THERE)" % [c["title"], Game.hold.size()])
	_crates = _crates.filter(func(c: Dictionary) -> bool: return Vector2(c["pos"]).distance_to(s.pos) >= 4.0)
	_crate_node.queue_redraw()
	zone = SpaceZones.of(field.def, s.pos / WorldCoords.TILE_PX)
	if zone >= 0 and zone != _named:             # into another zone: its name crosses the screen
		_named = zone
		_banner.text = SpaceZones.title(field.def, zone)
		_banner_s = 0.0
	_set_view()
	most_live = maxi(most_live, _chunks.live_count)


func _process(delta: float) -> void:
	if field == null:
		return
	if _tick > 30:                               # not the scene's own opening
		worst_ms = maxf(worst_ms, delta * 1000.0)
	_window_worst = maxf(_window_worst, delta * 1000.0)
	_window_s += delta
	if _window_s >= STATS_WINDOW_S:
		_shown_worst = _window_worst
		_window_worst = 0.0
		_window_s = 0.0
	var s := _ship.state
	var moving := s.vel.length() > 12.0 or _ship.input.throttle > 0.0
	var goal := def.zoom_fly if moving or _view == 1 else def.zoom_rest
	if _view == 2:
		goal = def.zoom_wide
	if suit != null:                             # out of the ship the view closes in, whatever is set (section 6)
		goal = def.zoom_suit
	_zoom_now = exp(lerpf(log(_zoom_now), log(goal), 1.0 - exp(-def.zoom_ease * delta)))
	_frame_camera(delta)
	var z := _camera.zoom.x
	_tow.visible = joined and going_down < 0 and s.fuel <= 0.0 and suit == null
	_pick.visible = not joined and suit == null      # (out of the ship PACK stands where SHIP does,
	_zoom.visible = suit == null                     # and the view is his own, whatever is set)
	_dock.visible = going_down < 0 and suit == null and (docking or (dock_near >= 0 and not s.docked))
	_dock.text = "DOCKING...  (E)" if docking else "DOCK  (E)"
	_door.visible = going_down < 0 and ((suit == null and not docking and s.tumble <= 0.0 and s.vel.length() <= 1.0) or (suit != null and not suit.haul.active() and near_ship()))
	_door.text = "EXIT  (X)" if suit == null else "BOARD  (X)"
	var to_fill := Fuelling.ice_to_fill(Game.ship_now(), Game.t.fuel_per_ice) if joined else 0
	_fuel_btn.visible = to_fill > 0 and (fuelling or can_fuel())
	if _fuel_btn.visible:
		var ice := int(Game.stored.get(&"ice", 0))
		_fuel_btn.disabled = fuelling or ice <= 0
		_fuel_btn.text = "FUELLING" if fuelling else ("FUEL: NO ICE" if ice <= 0 else "FUEL: %d ICE  (F)" % mini(to_fill, ice))
	_place_low()
	_shake = maxf(_shake - delta * SHAKE_PX * 2.2, 0.0)
	_camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake / (z * Game.pixel_scale) if _shake > 0.0 else Vector2.ZERO
	_fx.line_px = 1.0 / z
	_loose.line_px = 1.0 / z
	_news_s = maxf(_news_s - delta, 0.0)
	_field_view.line_px = 1.0 / z
	_stars.queue_redraw()
	# what shows behind the stars: this zone's picture, and a neighbour's fading in at a border
	var at := s.pos / WorldCoords.TILE_PX
	var showing := []
	for pair: Array in SpaceZones.shares(field.def, at):
		showing.append([field.def.cells[pair[0]].look.id, pair[1], at - SpaceZones.middle(field.def, pair[0])])
	_backdrop.showing = showing
	_backdrop.queue_redraw()
	_banner_s = minf(_banner_s + delta, BANNER_S)
	_banner.visible = _banner_s < BANNER_S
	if _banner.visible:
		var view := get_viewport().get_visible_rect().size
		var wide := _banner.get_minimum_size().x
		_banner.position = Vector2(lerpf(view.x, -wide, ease(_banner_s / BANNER_S, -1.6)), view.y * 0.24)      # in fast, slow across the middle, out fast
	var cell := WorldCoords.px_to_cell(s.pos)
	_info.text = "FUEL %d%%   SPEED %d   %s\n%s\n%s\n%d fps  worst %.1f ms (%.0fs)   zoom %d%%   tile %d, %d\nchunks %d live  %d pending  %d pooled  apply max %.2f ms   knocks %d  hardest %d" % [
		roundi(100.0 * s.fuel / maxf(def.fuel_max, 0.001)), roundi(s.vel.length()), _ship.title + _scooped_line(),
		SpaceZones.title(field.def, zone) if zone >= 0 else "",
		_line_now(),
		Engine.get_frames_per_second(), _shown_worst, STATS_WINDOW_S, roundi(z * 100.0), cell.x, cell.y,
		_chunks.live_count, _chunks.pending_count, _chunks.pool_count, _chunks.max_apply_ms, bumps, roundi(hardest)]


## What this flight has scooped up, for the HUD's first line.
func _scooped_line() -> String:
	var out := ""
	for kind in Pack.RESOURCES:
		if scooped.has(kind):
			out += "   %s %d" % [String(kind).to_upper(), scooped[kind]]
	if not Game.hold.is_empty():
		out += "   HOLD: %d PART%s" % [Game.hold.size(), "" if Game.hold.size() == 1 else "S"]
	return out


## The HUD's third line: the one thing to know now.
func _line_now() -> String:
	var s := _ship.state
	if going_down >= 0:
		return ""
	if s.tumble > 0.0:
		return "CRASH! THE BOOSTERS ARE RIGHTING HER"
	if suit != null and suit.haul.active():
		return "NO ENERGY: THE DRONES ARE %s" % ("COMING FOR YOU" if suit.haul.state == Weightless.Haul.COMING else "CARRYING YOU BACK TO THE HATCH")
	if _news_s > 0.0:
		return _news
	if suit != null:
		return "AT THE SHIP: THE SUIT CHARGES AND THE PACK GOES ABOARD" if suit.at_ship else "STICK: FLY ANY WAY. LET GO: STOP"
	if docking:
		return "DOCKING: PUSH A STICK TO TAKE HER BACK"
	if s.docked:
		return "DOCKED BY THE CORD. PUSH A STICK TO LEAVE"
	if s.fuel <= 0.0:
		if joined and int(Game.stored.get(&"ice", 0)) > 0:
			return "TANK EMPTY: STOP AND FUEL HER FROM HER ICE (F), OR TOW BACK (H)"
		return "TANK EMPTY: BOOSTERS ONLY. TOW BACK (H) TAKES HER HOME" if joined else "TANK EMPTY: BOOSTERS ONLY. STOP TO FILL IT"
	if not joined and field.disc_at(s.pos / WorldCoords.TILE_PX) >= 0:
		return "THE TEST SHIP CANNOT GO DOWN: FLY A BUILT SHIP UP FROM THE PLANET"
	return "STICK: THE WAY TO GO. LET GO: STOP"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tow"):
		tow_back()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_N and not joined:
		next_ship()
	elif key.physical_keycode == KEY_Z:
		next_view()
	elif key.physical_keycode == KEY_M:
		toggle_map()
	elif key.physical_keycode == KEY_X:
		door()
	elif key.physical_keycode == KEY_F and suit == null:
		begin_fuel()
	elif key.physical_keycode == KEY_E and suit == null:     # (out of the ship E is his scanner)
		toggle_dock()


func _layout() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport().get_visible_rect().size
	var inset := Game.safe_inset()
	_info.position = inset + Vector2(4.0, 2.0)
	_pick.size = Vector2.ZERO
	_pick.position = Vector2(view.x - _pick.size.x - 4.0 - inset.x, inset.y + 4.0)
	_zoom.size = Vector2.ZERO
	_zoom.position = Vector2(view.x - _zoom.size.x - 4.0 - inset.x, _pick.position.y + _pick.size.y + 3.0)
	_map.size = Vector2.ZERO
	_map.position = Vector2(view.x - _map.size.x - 4.0 - inset.x, _zoom.position.y + _zoom.size.y + 3.0)
	_tow.size = Vector2.ZERO
	_tow.position = Vector2((view.x - _tow.size.x) * 0.5, view.y * 0.34)
	_place_low()
	_stars.size = view
	_backdrop.size = view
	_chart.size = view
	_veil_rect.size = view


## DOCK, the door (EXIT or BOARD) and FUEL: the bottom right corner, where the digging
## world keeps its buttons (Joey, 2026-12-01: "We have been putting those button to the
## bottom right since the phone doesn't have a lot of room"), inside the display's safe
## area. The door lowest (out of the ship BOARD stands over SCAN), DOCK over it, FUEL over both.
func _place_low() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		inset = Vector2(maxf(DisplayServer.window_get_size().x - safe.end.x, 0.0), maxf(DisplayServer.window_get_size().y - safe.end.y, 0.0)) / Game.pixel_scale
	var right := view.x - inset.x - 4.0
	var y := view.y - inset.y - 4.0
	var scan := _scan.get("_button") as Control
	if suit != null and scan != null:
		y = scan.position.y - 3.0
	for button: Button in [_door, _dock, _fuel_btn]:
		button.size = Vector2.ZERO
		button.position = Vector2(right - button.size.x, y - button.size.y)
		if button.visible:
			y = button.position.y - 3.0


## Stars far behind everything: three layers that slide a little with the ship, so speed
## can be seen where there is no rock in view. (Each look's own background: step 5.)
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
