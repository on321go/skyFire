class_name DigMap extends CanvasLayer
## The map when digging (Joey, 2026-11-20: "a map view like we do during flying, but when
## digging ... so the user can keep track of where things are on the planet"; tech spec M4D
## section 4). A MAP button beside PACK (M on the keyboard, Back on a gamepad). The whole
## planet as a ring, the base at the top, as the flight's planet view has the launch pad:
## the ground line with its mountains, the rock down to bedrock, and a marker for the
## player, the base or ship, the fabricator, each generator the drones left, and each
## buried part that has been found and not yet lifted. Every marker is at its true place
## round the ring and its true depth; depth is drawn larger than life (the planet is
## deeper than its own radius), evenly from the ground line to bedrock near the middle.
## Found things only: nothing still hidden is shown. Nothing on it can be pressed: the
## world keeps running, and any press or key closes it.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const RIM_R := 104.0                     # the ground at row 0, px from the map's middle
const CORE_R := 26.0                     # bedrock
const STEP_TILES := 4                    # the ground line is sampled this often round the ring
const BUTTON_GAP := 3.0

var player_id: int = 0
var is_open: bool = false
## Opened from a lit teleport pad (tech spec M5 section 4, step 20): a tap on another lit
## ground, or its number key, moves the astronaut there. Any other press closes the map.
var choosing: bool = false

var _button := Button.new()
var _panel := Control.new()
var _ground := PackedFloat32Array()      # generation's surface row at each sample
var _base_x := 0.0                       # the column at the top of the map: the middle of the base


func _ready() -> void:
	layer = 16
	if not InputMap.has_action(&"dig_map"):
		InputMap.add_action(&"dig_map")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_M
		InputMap.action_add_event(&"dig_map", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event(&"dig_map", pad)
	var base := Game.edits.sampler.structures.find(&"base")
	_base_x = base.cell.x + base.size.x * 0.5
	var ring := Game.planet.ring_tiles()
	for i in ring / STEP_TILES:
		_ground.append(float(Game.surface_y(i * STEP_TILES)))
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	_button.text = "MAP"
	_button.focus_mode = Control.FOCUS_NONE
	SceneSwitch.dress(_button)
	_button.pressed.connect(toggle)
	add_child(_button)
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	Events.teleport_requested.connect(func() -> void:
		if not is_open and not _screen_open():
			toggle()
			choosing = true)
	_layout()


func toggle() -> void:
	is_open = not is_open
	choosing = false
	_panel.visible = is_open
	Game.pointer_over_ui = is_open
	toggled.emit(is_open)
	_panel.queue_redraw()


func _process(_delta: float) -> void:
	_button.visible = not is_open and not _screen_open()             # out of the way of the hub and the other screens
	if _button.visible:
		_layout()
	if is_open:
		_panel.queue_redraw()                        # the player's marker moves and blinks


func _unhandled_input(event: InputEvent) -> void:
	if is_open:
		if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
			var key := event as InputEventKey
			if choosing and key != null and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + Game.planet.zone_count:
				teleport_to(key.physical_keycode - KEY_1)      # 1 to 6: that zone's pad, if it is lit
			if is_open:
				toggle()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"dig_map") and not _screen_open():
		toggle()
		get_viewport().set_input_as_handled()


func _on_panel_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		if choosing:
			var at: Vector2 = event.position
			teleport_to(_zone_at(at))
		if is_open:
			toggle()


## The zone under a point of the map; -1 on a planet with none, or at its very middle.
func _zone_at(at: Vector2) -> int:
	var rel := at - _middle()
	if Game.planet.zone_count <= 0 or rel.length() < CORE_R * 0.5:
		return -1
	return Game.planet.zone_of(roundi(_base_x + atan2(rel.x, -rel.y) / TAU * Game.planet.ring_tiles()))


## Teleports this map's player to a zone's pad and closes the map. False (and the map
## stays) if that pad is dark, or it is the one he stands on.
func teleport_to(zone: int) -> bool:
	var drones := get_node_or_null(^"../Drones") as Drones
	for p in Game.players:
		if p.player_id != player_id or drones == null or zone < 0 or zone == Game.planet.zone_of(floori(p.position.x / WorldCoords.TILE_PX)):
			continue
		if drones.teleport(p, zone):
			if is_open:
				toggle()
			return true
	return false


## True while the hub, the Constructor, the fabricator's screen or the tuning panel is open.
func _screen_open() -> bool:
	for path: NodePath in [^"../Hub", ^"../Constructor", ^"../Fabricator"]:
		var screen := get_node_or_null(path)
		if screen != null and bool(screen.get(&"is_open")):
			return true
	var panel := get_node_or_null(^"../TuningPanel")
	return panel != null and bool(panel.get(&"visible"))


## Left of the PACK button, the same size.
func _layout() -> void:
	var pack := get_node_or_null(^"../Hub") as Hub
	_button.custom_minimum_size = Hub.BUTTON_MM * Game.px_per_mm
	_button.size = Vector2.ZERO
	_button.size = _button.get_combined_minimum_size()
	if pack != null:
		_button.position = pack._button.position - Vector2(BUTTON_GAP + _button.size.x, 0.0)
	else:
		_button.position = Vector2(get_viewport().get_visible_rect().size.x - 2.0 * (BUTTON_GAP + _button.size.x), Game.safe_inset().y + BUTTON_GAP)


# ---- where things are ----

func _middle() -> Vector2:
	var view := get_viewport().get_visible_rect().size
	return Vector2(view.x * 0.5, view.y * 0.5 + 6.0)


## A place in the world, in tiles (x anywhere, y a row: 0 the datum, down positive), on the map.
func _on_map(tiles: Vector2) -> Vector2:
	var a := TAU * (tiles.x - _base_x) / Game.planet.ring_tiles()
	var r := RIM_R - tiles.y * (RIM_R - CORE_R) / Game.planet.depth_tiles()
	return _middle() + Vector2(sin(a), -cos(a)) * r


func _px_on_map(px: Vector2) -> Vector2:
	return _on_map(px / float(WorldCoords.TILE_PX))


# ---- drawing ----

func _draw_panel() -> void:
	var t := Game.t
	var view := get_viewport().get_visible_rect().size
	var font := ThemeDB.fallback_font
	var st := Game.edits.sampler.structures
	var now := Game.now()
	var dim_label := t.color_dim.lightened(0.3)
	_panel.draw_rect(Rect2(Vector2.ZERO, view), Color(t.color_bg, 0.95))
	_panel.draw_string(font, Vector2(Game.safe_inset().x + MARGIN, Game.safe_inset().y + MARGIN + 7.0), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	# the planet: the rock from the ground line down to bedrock, the ground line over it
	var rim := PackedVector2Array()
	var n := _ground.size()
	for i in n + 1:
		rim.append(_on_map(Vector2((i % n) * STEP_TILES, _ground[i % n])))
	var rock := t.color_bg.lerp(t.color_dim, 0.45)
	var mid := _middle()
	for i in n:
		_panel.draw_colored_polygon(PackedVector2Array([rim[i], rim[i + 1], mid]), rock)
	_panel.draw_circle(mid, CORE_R, t.color_bg)
	_panel.draw_arc(mid, CORE_R, 0.0, TAU, 48, t.color_dim.lightened(0.15), 1.0)
	for row in Game.planet.layer_depths:               # where the ground changes, faintly: something to judge depth by
		_panel.draw_arc(mid, RIM_R - row * (RIM_R - CORE_R) / Game.planet.depth_tiles(), 0.0, TAU, 96, Color(t.color_line, 0.18), 1.0)
	_panel.draw_polyline(rim, t.color_line, 1.0)
	# the zones (tech spec M5 section 2): a tick out from the ground at each border, each zone's name outside it
	if Game.planet.zone_count > 0:
		var wide := Game.planet.zone_tiles()
		var here := -1
		for p in Game.players:
			here = Game.planet.zone_of(floori(p.position.x / WorldCoords.TILE_PX))
		for z in Game.planet.zone_count:
			var edge := float(Game.planet.zone_first() + z * wide)
			var from := _on_map(Vector2(edge, 0.0))
			_panel.draw_line(from, from + (from - mid).normalized() * 9.0, t.color_line, 1.0)
			var at := _on_map(Vector2(edge + wide * 0.5, 0.0))
			var out := (at - mid).normalized()
			at += out * 16.0
			var words := Zones.title(z)
			var size := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE)
			_panel.draw_string(font, at + Vector2(size.x * 0.5 * (out.x - 1.0), 3.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut if z == here else dim_label)
	# the teleport pads (step 20): a ring at each ground's pad, bright where it is lit
	if LandingGrounds.has(Game.planet):
		for z in Game.planet.zone_count:
			var col := LandingGrounds.teleport_column(Game.planet, z, st)
			_mark(&"pad" if Game.lit_pads.has(z) else &"pad_dark", _on_map(Vector2(col, Game.surface_y(col) - 3.0)) , now if choosing else 0.0)
	if choosing:
		var words := "TELEPORT: TAP A LIT GROUND, OR PRESS ITS NUMBER"
		_panel.draw_string(font, Vector2((view.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x) * 0.5, Game.safe_inset().y + MARGIN + 7.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
	# what has been found: parts still in the ground, generators, the fabricator, the base or ship
	var shown := {"part": false, "generator": false, "fabricator": false}
	for i in range(1, st.placements.size()):
		var p := st.placements[i]
		if Game.sections.stage(p.id) < SectionState.IN_BEAM and (Game.sections.stage(p.id) == SectionState.DUG_OUT or Game.edits.section_showing(i)):
			_mark(&"part", _on_map(Vector2(p.cell) + Vector2(p.size) * 0.5), now)
			shown["part"] = true
	for cell in Game.sections.beacons:
		_mark(&"generator", _on_map(Vector2(cell) + Vector2(0.5, 0.5)), now)
		shown["generator"] = true
	if Game.fabricator.is_set:
		_mark(&"fabricator", _on_map(Vector2(Game.fabricator.cell) + Vector2(FabricatorSite.SIZE) * 0.5), now)
		shown["fabricator"] = true
	var base := st.placements[0]
	var has_ship := Game.ship_assembled()
	if has_ship or not Game.fabricator.base_taken:     # a bare pad has nothing to mark
		_mark(&"ship", _on_map(Vector2(base.cell) + Vector2(base.size) * 0.5), now)
	for p in Game.players:
		_mark(&"you", _px_on_map(p.position), now)
	# what the marks mean
	var legend: Array = [[&"you", "YOU"]]
	if has_ship or not Game.fabricator.base_taken:
		legend.append([&"ship", "SHIP" if has_ship else "BASE"])
	if shown["fabricator"]:
		legend.append([&"fabricator", "FABRICATOR"])
	if shown["generator"]:
		legend.append([&"generator", "GENERATOR"])
	if shown["part"]:
		legend.append([&"part", "SHIP PART"])
	if not Game.lit_pads.is_empty():
		legend.append([&"pad", "TELEPORT PAD"])
	var at := Vector2(Game.safe_inset().x + MARGIN + 5.0, view.y - MARGIN - legend.size() * 11.0 + 4.0)
	for entry: Array in legend:
		_mark(entry[0], at, 0.0)
		_panel.draw_string(font, at + Vector2(9.0, 3.0), entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut if entry[0] == &"you" else t.color_line)
		at.y += 11.0
	var hint := "TAP OR PRESS ANY KEY TO CLOSE"
	_panel.draw_string(font, Vector2(view.x - MARGIN - font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x, view.y - MARGIN - 2.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)


## One marker, its middle at `at`. `now` 0 draws it still (the legend).
func _mark(kind: StringName, at: Vector2, now: float) -> void:
	var t := Game.t
	at = at.round()
	match kind:
		&"you":                                      # a bright dot in a ring that beats
			var beat := fmod(now * 1.2, 1.0) if now > 0.0 else 0.4
			_panel.draw_arc(at, 3.0 + 5.0 * beat, 0.0, TAU, 16, Color(t.color_astronaut, 1.0 - beat), 1.0)
			_panel.draw_circle(at, 2.0, t.color_astronaut)
		&"ship":                                     # a bright wedge, nose up
			var tri := PackedVector2Array([at + Vector2(0.0, -5.0), at + Vector2(4.0, 3.0), at + Vector2(-4.0, 3.0)])
			_panel.draw_colored_polygon(tri, t.color_bg)
			tri.append(tri[0])
			_panel.draw_polyline(tri, t.color_astronaut, 1.0)
		&"fabricator":                               # a box with a hopper's notch
			_panel.draw_rect(Rect2(at - Vector2(3.5, 2.5), Vector2(7.0, 5.0)), t.color_bg)
			_panel.draw_rect(Rect2(at - Vector2(3.5, 2.5), Vector2(7.0, 5.0)), t.color_line, false, 1.0)
			_panel.draw_rect(Rect2(at - Vector2(1.5, 4.5), Vector2(3.0, 2.0)), t.color_line)
		&"generator":                                # a small box with a lamp that blinks
			_panel.draw_rect(Rect2(at - Vector2(2.5, 1.5), Vector2(5.0, 4.0)), t.color_bg)
			_panel.draw_rect(Rect2(at - Vector2(2.5, 1.5), Vector2(5.0, 4.0)), t.color_line, false, 1.0)
			_panel.draw_rect(Rect2(at - Vector2(1.0, 4.0), Vector2(2.0, 2.0)), Color(t.color_astronaut, 1.0 if now <= 0.0 or fmod(now * 0.7 + at.x * 0.1, 1.0) < 0.6 else 0.3))
		&"pad", &"pad_dark":                         # a ring: a teleport pad, bright if it is lit (beating while one is being chosen)
			var lit := kind == &"pad"
			_panel.draw_circle(at, 3.5, t.color_bg)
			_panel.draw_arc(at, 3.5, 0.0, TAU, 12, t.color_astronaut if lit else t.color_dim.lightened(0.2), 1.0)
			if lit:
				_panel.draw_circle(at, 1.0, t.color_astronaut)
				if now > 0.0:
					var beat := fmod(now * 1.5, 1.0)
					_panel.draw_arc(at, 4.0 + 6.0 * beat, 0.0, TAU, 16, Color(t.color_astronaut, 1.0 - beat), 1.0)
		&"part":                                     # a hollow diamond: something to come back for
			var d := PackedVector2Array([at + Vector2(0.0, -4.0), at + Vector2(4.0, 0.0), at + Vector2(0.0, 4.0), at + Vector2(-4.0, 0.0), at + Vector2(0.0, -4.0)])
			_panel.draw_colored_polygon(d.slice(0, 4), t.color_bg)
			_panel.draw_polyline(d, t.color_astronaut, 1.0)
