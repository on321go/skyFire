class_name Constructor extends CanvasLayer
## The Constructor (tech spec M4 section 6): the rebuilt ship's build screen, opened with
## BUILD at the ship (the drones' button). On the left the hull and its slots: three for
## engines (its three bells) and six open ones for tanks and gyros. On the right the ship's
## store of modules, a count for every kind in every colour. Underneath, three gauges that
## move as modules go in: Lift, Range, Handling, each a bar and a verdict in plain words.
## Tap a module in the store (the first slot it fits is chosen for you) or tap a slot,
## then FIT. Tap a fitted module, then REMOVE. No dragging. Nothing fitted ever makes the
## ship worse (ShipStats), so there is no wrong move. LAUNCH flies it as it is.
## The same screen is the ship's card away from the ship (the hub's SHIP button; Joey,
## 2026-11-20: "see the stats of the ship outside of build mode"): slots, modules and
## gauges to look at, with no FIT, REMOVE or LAUNCH.
## The world keeps running; Surface stops the astronaut's input while it is open. Esc or
## gamepad B closes it.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const SLOT := 22.0                       # a slot's frame
const SLOT_GAP := 4.0
const STORE_CELL := Vector2(26.0, 11.0)  # a count in the store
const STORE_HEAD := 22.0                 # the row of pictograms over the counts
const GAUGE_W := 96.0

var player_id: int = 0
var is_open: bool = false
var read_only: bool = false              # opened away from the ship: to look at, not to change

var _panel := Control.new()
var _fit := Button.new()
var _remove := Button.new()
var _back := Button.new()
var _launch := Button.new()
var _to_pad := Button.new()           # MOVE TO BUILD PAD: a ship on a berth is carried back to the pad (docs/tech-spec-m5.md step 16)
var _fuel := Button.new()             # FUEL: the drones fill the tank from the ice in the ship's store (tech spec M5 section 7)
var _sel_slot := -1                      # a slot of the ship, or -1
var _sel_store := Vector2i(-1, -1)       # (index into Item.SHIP_TYPES, rarity), or (-1, -1)
var _tap_frame := -1                     # the frame of the last press on the panel: a touch also arrives as a click, and one tap is one press
var _empty: Dictionary[StringName, Texture2D] = {}
var _flight: FlightDef = preload("res://data/flight/launch_toy.tres")


func _ready() -> void:
	layer = 16
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	for b: Button in [_fit, _remove, _back, _launch, _fuel, _to_pad]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
		_panel.add_child(b)
	_launch.text = "LAUNCH"
	_launch.pressed.connect(_on_launch)
	_fuel.pressed.connect(_on_fuel)
	_to_pad.text = "MOVE TO\nBUILD PAD"
	_to_pad.pressed.connect(_on_to_pad)
	Events.ship_changed.connect(func() -> void:
		if _panel.visible:
			_refresh())
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_fit.text = "FIT"
	_fit.pressed.connect(_on_fit)
	_remove.text = "REMOVE"
	_remove.pressed.connect(_on_remove)
	for type in Item.SHIP_TYPES:
		_empty[type] = ImageTexture.create_from_image(ItemIconBuilder.build_image(type, Game.t.color_dim, Game.t.color_dim, Game.t.color_bg))
	Events.constructor_requested.connect(func() -> void:
		if not is_open:
			read_only = false
			toggle())
	Events.ship_card_requested.connect(func() -> void:
		if not is_open:
			if not Game.parked.has(Game.hand):       # the card shows the pad's ship, or, with none there, the first on a berth
				Game.hand = Game.parked[0] if not Game.ship_assembled() and not Game.parked.is_empty() else null
			read_only = not _at_ship() or Game.hand != null
			toggle())
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()


func toggle() -> void:
	is_open = not is_open
	_tap_frame = Engine.get_process_frames()      # the press that opened the screen is not also a press on it (DigMap._on_panel_input)
	_panel.visible = is_open
	Game.pointer_over_ui = is_open
	_sel_slot = -1
	_sel_store = Vector2i(-1, -1)
	_refresh()
	toggled.emit(is_open)


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"hub")):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed(&"ui_accept"):
		if _fit.visible:
			_on_fit()
		elif _remove.visible:
			_on_remove()
		get_viewport().set_input_as_handled()


## True when this player stands at the rebuilt ship (where BUILD is offered).
func _at_ship() -> bool:
	var drones := _drones()
	for p in Game.players:
		if p.player_id == player_id:
			return drones != null and drones.at_pad(p)
	return false


# ---- what is selected ----

func _store_item() -> Item:
	if _sel_store.x < 0:
		return null
	var item := Item.make(Item.SHIP_TYPES[_sel_store.x], _sel_store.y)
	return item if Game.ship_parts.count(item) > 0 else null


func _on_fit() -> void:
	var module := _store_item()
	if read_only or module == null or not Game.ship_now().can_fit(_sel_slot, module) or not Game.ship_parts.take(module):
		return
	var old := Game.ship_now().fit(_sel_slot, module)
	if old != null:
		Game.ship_parts.add(old)                    # what was in the slot goes back into the store
	Save.request_save()
	Events.ship_changed.emit()
	if _store_item() == null:
		_sel_store = Vector2i(-1, -1)
	_refresh()


## Flies the ship as it is built: the launch toy, with this ship's numbers. The game is
## saved first; BACK TO DIGGING there returns here.
func _on_launch() -> void:
	if read_only or not ShipStats.from(Game.ship_now(), Game.component_defs, _flight).can_fly() or Game.ship_now().fuel <= 0.0:
		return
	if _drones() != null and _drones().lifting():    # not from under the drones while they carry a part (tech spec M5 section 4)
		Events.drone_news.emit("THE DRONES ARE BUSY WITH A LIFT")
		return
	toggle()
	Save.save_now()
	if LandingGrounds.has(Game.planet) and _drones() != null:      # the join: it rises off the top of the screen, then the flight opens over that ground
		_drones().lift_off()
		return
	Game.fly_built = true
	get_tree().change_scene_to_file.call_deferred("res://space/launch_toy.tscn")


func _drones() -> Drones:
	return get_node_or_null(^"../Drones") as Drones


## MOVE TO BUILD PAD: the drones carry this ship back to the pad; the screen closes so
## the carry is seen.
func _on_to_pad() -> void:
	if not read_only and _drones() != null and Game.parked.has(Game.hand) and Game.hand.place == StandingShip.OPEN:
		if _drones().to_berth_here(Game.hand):       # in the open: MOVE TO BERTH, of the zone it stands in
			toggle()
		else:
			_refresh()
		return
	if read_only or _drones() == null or not _drones().move_to_pad(Game.hand):
		_refresh()
		return
	toggle()


## FUEL: the drones' hose fills the tank while ice lasts in the ship's store.
func _on_fuel() -> void:
	if read_only or _drones() == null:
		return
	_drones().begin_fuel()
	_refresh()


func _on_remove() -> void:
	if read_only:
		return
	var old := Game.ship_now().remove(_sel_slot)
	if old == null:
		return
	Game.ship_parts.add(old)
	Save.request_save()
	Events.ship_changed.emit()
	_refresh()


func _refresh() -> void:
	var module := _store_item()
	_fit.visible = not read_only and module != null and Game.ship_now().can_fit(_sel_slot, module)
	_remove.visible = not read_only and not _fit.visible and Game.ship_now().item(_sel_slot) != null
	_launch.visible = not read_only
	_launch.disabled = Game.ship_now().fuel <= 0.0         # an empty tank flies nowhere
	var drones := _drones()
	var need := Fuelling.ice_to_fill(Game.ship_now(), Game.t.fuel_per_ice)
	_fuel.visible = not read_only and drones != null and need > 0
	if _fuel.visible:
		var have := int(Game.stored.get(&"ice", 0))
		var why := drones.fuel_refusal()             # said on the button: the HUD's line is under this screen
		_fuel.disabled = drones.fuelling or have <= 0 or why != ""
		_fuel.text = "FUELLING" if drones.fuelling else ("NO FUEL HERE\n%s" % why if why != "" else ("FUEL\nNO ICE" if have <= 0 else "FUEL\n%d ICE" % mini(need, have)))
	_to_pad.visible = not read_only and drones != null and Game.parked.has(Game.hand)
	if _to_pad.visible:
		var in_open := Game.hand.place == StandingShip.OPEN
		var cannot := drones.berth_here_refusal(Game.hand) if in_open else drones.pad_refusal(Game.hand)
		_to_pad.disabled = cannot != ""
		_to_pad.text = ("MOVE TO\nBERTH" if cannot == "" else "NO BERTH\n%s" % cannot) if in_open else "MOVE TO\nBUILD PAD"
	_layout()
	_panel.queue_redraw()


# ---- layout ----

func _left() -> float:
	return Game.safe_inset().x + MARGIN


func _top() -> float:
	return Game.safe_inset().y + MARGIN


## The left of the screen is two columns (Joey, 2026-11-26: on the iPhone the gauges lay
## over the slots and the hull over both; everything was placed by hand for a view 270
## tall): the hull on the left, as big as its column allows, and beside it the slots with
## the gauges under them. The store keeps the right half.
const MID_W := 208.0                     # the slots and the gauges at their full width
const HULL_MIN_W := 80.0
const HULL_MOST := 2.0                   # the hull's picture is never drawn bigger than this
func _mid_x() -> float:
	var room := _store_at().x - 10.0 - _left()
	return _left() + maxf(room - MID_W - 6.0, HULL_MIN_W) + 6.0


func _mid_w() -> float:
	return _store_at().x - 10.0 - _mid_x()


## Where the hull's picture may be: from under the title to the foot of the screen.
func _hull_room() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	return Rect2(_left(), _top() + 14.0, _mid_x() - 6.0 - _left(), view.y - MARGIN - _top() - 14.0)


## The engine slots in rows of three; the open ones in rows of three beside them. (The
## Anvil: three engines in a row, six open in two rows. A ship built to another plan has
## as many of each as its parts give it.)
func _slot_rect(index: int) -> Rect2:
	var at := Vector2(_mid_x(), _top() + 26.0)
	var step := SLOT + SLOT_GAP
	if Game.ship_now().hull.is_engine_slot(index):
		return Rect2(at + Vector2((index % 3) * step, floorf(index / 3.0) * step), Vector2(SLOT, SLOT))
	var i := index - Game.ship_now().hull.engine_slots
	return Rect2(at + Vector2(clampf(_mid_w() - 3.0 * step, 3.0 * step + 2.0, 96.0) + (i % 3) * step, floorf(i / 3.0) * step), Vector2(SLOT, SLOT))


## The top of the gauges: under the lowest row of slots.
func _gauges_y() -> float:
	var hull := Game.ship_now().hull
	var rows := maxi(ceili(hull.engine_slots / 3.0), ceili((hull.slot_count() - hull.engine_slots) / 3.0))
	return _top() + 26.0 + maxi(rows, 1) * (SLOT + SLOT_GAP) + 8.0


func _store_at() -> Vector2:
	return Vector2(get_viewport().get_visible_rect().size.x * 0.5 + 34.0, _top() + 30.0)


func _store_rect(kind: int, rarity: int) -> Rect2:
	return Rect2(_store_at() + Vector2(kind * STORE_CELL.x, STORE_HEAD + rarity * STORE_CELL.y), STORE_CELL)


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var min_size := Hub.BUTTON_MM * Game.px_per_mm
	for b: Button in [_fit, _remove, _back, _launch, _fuel, _to_pad]:
		b.custom_minimum_size = min_size
		b.size = Vector2.ZERO
	_launch.position = Vector2(_store_at().x, view.y - MARGIN - _launch.size.y)
	_fuel.position = Vector2(_launch.position.x + _launch.size.x + 3.0, view.y - MARGIN - _fuel.size.y)
	_to_pad.position = Vector2((_fuel.position.x + _fuel.size.x if _fuel.visible else _launch.position.x + _launch.size.x) + 3.0, view.y - MARGIN - _to_pad.size.y)
	_back.position = Vector2(view.x - MARGIN - _back.size.x, _top())
	_fit.position = Vector2(view.x - MARGIN - _fit.size.x, view.y - MARGIN - _fit.size.y)
	_remove.position = Vector2(view.x - MARGIN - _remove.size.x, view.y - MARGIN - _remove.size.y)


func _on_panel_input(event: InputEvent) -> void:
	var press := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press = true
		at = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		press = true
		at = (event as InputEventScreenTouch).position
	# On a touch screen every tap comes twice, as a touch and as the click the engine makes of
	# it: taken twice, a part picked up was put back by the same tap (Joey, 2026-11-25, iPad
	# and iPhone: "the selected part would not get selected"). LaunchToy._input's rule.
	if not press or Engine.get_process_frames() == _tap_frame:
		return
	_tap_frame = Engine.get_process_frames()
	for i in Game.ship_now().hull.slot_count():
		if _slot_rect(i).grow(2.0).has_point(at):
			_sel_slot = i
			var module := _store_item()
			if module != null and not Game.ship_now().can_fit(i, module):
				_sel_store = Vector2i(-1, -1)        # that module does not go in this slot
			_refresh()
			return
	for kind in Item.SHIP_TYPES.size():
		for r in Rarity.COUNT:
			var item := Item.make(Item.SHIP_TYPES[kind], r)
			if _store_rect(kind, r).has_point(at) and Game.ship_parts.count(item) > 0:
				_sel_store = Vector2i(kind, r)
				if not Game.ship_now().can_fit(_sel_slot, item):
					_sel_slot = _slot_for(item)      # the first slot it fits: an empty one if there is one
				_refresh()
				return


## The slot a module would go in: the first empty one that takes it, else the one of its
## kind's slots holding the weakest module, else -1.
func _slot_for(module: Item) -> int:
	var weakest := -1
	for i in Game.ship_now().hull.slot_count():
		if not Game.ship_now().can_fit(i, module):
			continue
		var there := Game.ship_now().item(i)
		if there == null:
			return i
		if weakest < 0 or there.rarity < Game.ship_now().item(weakest).rarity:
			weakest = i
	return weakest


# ---- drawing ----

func _draw_panel() -> void:
	var t := Game.t
	var view := get_viewport().get_visible_rect().size
	var font := ThemeDB.fallback_font
	var ship := Game.ship_now()
	_panel.draw_rect(Rect2(Vector2.ZERO, view), Color(t.color_bg, 0.95))
	var left := _left()
	var top := _top()
	_panel.draw_string(font, Vector2(left, top + 7.0), ("YOUR SHIP: %s   (GO TO THE SHIP TO CHANGE IT)" if read_only else "BUILD: %s") % ship.hull.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	# the hull
	var hull := ArtProvider.ship_texture_now()
	var room := _hull_room()
	var hull_size := (hull.get_size() * minf(HULL_MOST, minf(room.size.x / hull.get_width(), room.size.y / hull.get_height()))).floor()
	_panel.draw_texture_rect(hull, Rect2((room.get_center() - hull_size * 0.5).floor(), hull_size), false)
	# its slots
	var dim_label := t.color_dim.lightened(0.3)
	_panel.draw_string(font, _slot_rect(0).position + Vector2(0.0, -3.0), "ENGINES", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	_panel.draw_string(font, _slot_rect(ship.hull.engine_slots).position + Vector2(0.0, -3.0), "TANKS AND GYROS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	var module := _store_item()
	for i in ship.hull.slot_count():
		var r := _slot_rect(i)
		var there := ship.item(i)
		var icon_at := r.position + Vector2(2.0, 2.0)
		if there != null:
			_panel.draw_texture(ArtProvider.item_icon(there), icon_at)
		else:
			_panel.draw_texture(_empty[&"engine"] if ship.hull.is_engine_slot(i) else _empty[&"tank"], icon_at, Color(1.0, 1.0, 1.0, 0.45))
		if i == _sel_slot:
			_panel.draw_rect(r, t.color_astronaut, false, 1.0)
		elif module != null and ship.can_fit(i, module):
			_panel.draw_rect(r, Color(t.color_line, 0.6), false, 1.0)       # where the chosen module could go
	# the store
	var store := _store_at()
	_panel.draw_string(font, Vector2(store.x, store.y - 4.0), "MODULES IN THE SHIP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	var any := false
	for kind in Item.SHIP_TYPES.size():
		_panel.draw_texture(_empty[Item.SHIP_TYPES[kind]], Vector2(_store_rect(kind, 0).position.x + 4.0, store.y + 1.0))
		for r in Rarity.COUNT:
			var cell := _store_rect(kind, r)
			var n := Game.ship_parts.count(Item.make(Item.SHIP_TYPES[kind], r))
			var rc := Rarity.color(t, r)
			any = any or n > 0
			if n == 0:
				_panel.draw_rect(Rect2(cell.get_center() - Vector2.ONE, Vector2(2.0, 2.0)), Color(rc, 0.3))
			else:
				var label := str(n)
				var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
				_panel.draw_string(font, Vector2(cell.get_center().x - w * 0.5, cell.end.y - 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, rc)
			if Vector2i(kind, r) == _sel_store:
				_panel.draw_rect(cell.grow(-0.5), t.color_astronaut, false, 1.0)
	if not any:
		_panel.draw_string(font, Vector2(store.x, _store_rect(0, Rarity.COUNT).position.y + 10.0), "NONE YET: THEY ARE IN THE GROUND", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	# the selected module's line, or the selected slot's
	var shown: Item = module if module != null else ship.item(_sel_slot)
	var line_at := Vector2(store.x, _store_rect(0, Rarity.COUNT).position.y + 22.0)
	if shown != null:
		var def: ComponentDef = Game.component_defs[shown.type]
		_panel.draw_texture(ArtProvider.item_icon(shown), line_at)
		_panel.draw_string(font, line_at + Vector2(22.0, 7.0), "%s %s" % [Rarity.NAMES[shown.rarity], def.title], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Rarity.color(t, shown.rarity))
		_panel.draw_string(font, line_at + Vector2(22.0, 16.0), def.effect_text(shown.rarity), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
	elif _sel_slot >= 0:
		_panel.draw_string(font, line_at + Vector2(0.0, 7.0), "EMPTY. PICK A MODULE ABOVE", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	# the gauges
	var stats := ShipStats.from(ship, Game.component_defs, _flight)
	var tank := ship.fuel / ship.hull.fuel if ship.hull.fuel > 0.0 else 0.0
	var gauges: Array = [
		["FUEL", tank, "FULL" if tank >= 0.999 else ("EMPTY" if tank <= 0.0 else "%d%%" % roundi(tank * 100.0)), 1.0],
		["LIFT", stats.lift / 8.0, stats.lift_word(), ShipStats.LIFT_WELL / 8.0],
		["RANGE", stats.burn_s / 400.0, stats.range_word(), ShipStats.BURN_BACK_S / 400.0],
		["HANDLING", stats.turn / 14.0, stats.handling_word(), ShipStats.TURN_NIMBLE / 14.0]]
	for i in gauges.size():
		var at := Vector2(_mid_x(), _gauges_y() + i * 14.0)
		var gauge_w := clampf(_mid_w() - 48.0 - 6.0 - 58.0, 40.0, GAUGE_W)
		_panel.draw_string(font, at + Vector2(0.0, 7.0), gauges[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
		var bar := Rect2(at + Vector2(48.0, 1.0), Vector2(gauge_w, 7.0))
		_panel.draw_rect(bar, t.color_line, false, 1.0)
		_panel.draw_rect(Rect2(bar.position + Vector2(1.0, 1.0), Vector2((bar.size.x - 2.0) * clampf(float(gauges[i][1]), 0.0, 1.0), bar.size.y - 2.0)), t.color_line)
		var mark := bar.position.x + bar.size.x * float(gauges[i][3])           # where the next word begins
		_panel.draw_line(Vector2(mark, bar.position.y - 1.0), Vector2(mark, bar.end.y + 1.0), t.color_astronaut, 1.0)
		_panel.draw_string(font, at + Vector2(48.0 + gauge_w + 6.0, 7.0), gauges[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
