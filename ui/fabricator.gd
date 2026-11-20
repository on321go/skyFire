class_name Fabricator extends CanvasLayer
## The fabricator's screen (tech spec M4D sections 3 and 6), opened with FABRICATOR at the
## machine (the drones' button). On the left the blueprint: a grid of hull cells, as large
## as any ship may be (ShipPlan.GRID: 14 x 10). On the right the parts, a crate each.
## What is on the blueprint, and where, is Game.plan; whether a part is paid for is
## Game.fabricator.
##
## SNAP (the button beside BACK shows the mode): the crashed Anvil's four places are
## outlined in the middle of the grid; tap one of its parts, or its place, and it snaps in.
## FREE: tap a part in the list and it is in your hand; tap a grid square and it is put
## down there (its middle on that square); tap a part on the blueprint and it is in your
## hand again; tap its row in the list to put it back. FLIP mirrors the part in hand, or
## the one chosen on the blueprint. No dragging: every move is two taps.
##
## A part on the blueprint is faint until it is repaired (REPAIR pays from the ship's
## store; parts that cost nothing are solid at once). One line says what the plan still
## breaks (ShipPlan.problems, in words). When it breaks nothing and every part on it is
## paid for: BUILD SHIP, and the drones build it on the pad. While a ship stands there:
## TAKE APART, which puts it back in here as its parts, paid for, its modules back in the
## store, the plan still on the blueprint to build again or rearrange.
## The world keeps running; Surface stops the astronaut's input while it is open. Esc or
## gamepad B closes it; Enter or A presses whichever of REPAIR, BUILD, TAKE APART shows.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const GRID_PX := Vector2(224.0, 160.0)   # the room the blueprint grid has; a hull cell is as big as fits (16 px for 14 x 10)
const ROW := Vector2(104.0, 21.0)        # a part's row in the list
const ROW_GAP := 2.0
const ROWS_DOWN := 6                     # rows in a column of the list

var player_id: int = 0
var is_open: bool = false
var free: bool = false                   # FREE placing; false: SNAP

var _panel := Control.new()
var _repair := Button.new()
var _build := Button.new()
var _apart := Button.new()
var _back := Button.new()
var _mode := Button.new()
var _flip := Button.new()
var _sel := &""                          # the part chosen on the blueprint, or none
var _hand := &""                         # FREE: the part being carried, or none
var _hand_flip := false
var _hover := Vector2i(-99, -99)         # FREE: the grid cell under the pointer
var _said := ""                          # why the last press did nothing
var _snap: Dictionary[StringName, Vector2i] = ShipSpecs.anvil_blueprint()
var _library: Dictionary[StringName, Dictionary] = ShipSpecs.library()


func _ready() -> void:
	layer = 16
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	for b: Button in [_repair, _build, _apart, _back, _mode, _flip]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
		_panel.add_child(b)
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_build.text = "BUILD SHIP"
	_build.pressed.connect(build)
	_apart.text = "TAKE APART"
	_apart.pressed.connect(take_apart)
	_flip.text = "FLIP"
	_flip.pressed.connect(flip)
	_mode.pressed.connect(func() -> void: set_free(not free))
	_repair.pressed.connect(func() -> void: repair(_sel))
	Events.fabricator_requested.connect(func() -> void:
		if not is_open:
			toggle())
	Events.resources_stored.connect(func(_p: int) -> void: _refresh())
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()


func toggle() -> void:
	is_open = not is_open
	_panel.visible = is_open
	Game.pointer_over_ui = is_open
	_drop_hand()
	_sel = &""
	_said = ""
	if is_open:
		if not free and not Game.plan.parts.is_empty() and not _plan_snapped():
			free = true                              # a blueprint that is not the Anvil's can only be worked on in FREE
		for p in Game.plan.parts:                    # the first part with something to do is chosen
			if Game.fabricator.state(p.id) == FabricatorState.PLACED:
				_sel = p.id
				break
	_refresh()
	toggled.emit(is_open)


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"hub")):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed(&"ui_accept"):
		for b: Button in [_repair, _build, _apart]:
			if b.visible and not b.disabled:
				b.pressed.emit()
				break
		get_viewport().set_input_as_handled()


func _drones() -> Drones:
	return get_node_or_null(^"../Drones") as Drones


# ---- the parts ----

## The parts listed: the Anvil's four always (one not yet lifted shows as still in the
## ground), then whatever else the fabricator holds or the plan has on it.
func _listed() -> Array[StringName]:
	var out: Array[StringName] = [&"base", &"cargo", &"engines", &"nose"]
	for id in Game.fabricator.ids():
		if not out.has(id):
			out.append(id)
	for p in Game.plan.parts:
		if not out.has(p.id):
			out.append(p.id)
	return out


## True if the fabricator has this part to work with (in its list or on the blueprint).
func _have(id: StringName) -> bool:
	return Game.fabricator.state(id) != FabricatorState.NONE


func _title(id: StringName) -> String:
	return String((_library.get(id, {}) as Dictionary).get("name", String(id).to_upper()))


## Every part on the blueprint is one of the Anvil's, unflipped, in its snapped place.
func _plan_snapped() -> bool:
	for p in Game.plan.parts:
		if p.flip or not _snap.has(p.id) or p.at != ShipPlan.SNAP_AT + _snap[p.id]:
			return false
	return true


# ---- what a press does ----

## SNAP or FREE. Going back to SNAP is refused while the blueprint holds anything the
## Anvil's outline has no place for.
func set_free(on: bool) -> void:
	if Game.ship_assembled():
		return
	if not on and not _plan_snapped():
		_said = "CLEAR THE BLUEPRINT TO SNAP AGAIN"
	else:
		free = on
		_said = ""
		_drop_hand()
	_refresh()


## Puts a part the fabricator holds on the blueprint with its top-left cell at `at`. A part
## that costs nothing to repair is ready at once. False if it is not there to place.
func place_at(id: StringName, at: Vector2i, flipped: bool = false) -> bool:
	var fab := Game.fabricator
	if Game.ship_assembled() or not _library.has(id) or not _have(id) or Game.plan.find(id) != null:
		return false
	Game.plan.add(_library[id], at, flipped)
	if fab.state(id) == FabricatorState.HELD:
		fab.place(id)
		if Game.t.repair_cost(id).is_empty() and _drones() != null:
			_drones().repair(id)
	_sel = id
	_said = ""
	Save.request_save()
	_refresh()
	return true


## SNAP: a part of the Anvil's goes to its own place.
func place(id: StringName) -> bool:
	return _snap.has(id) and place_at(id, ShipPlan.SNAP_AT + _snap[id])


## Takes a part off the blueprint, back to the list. One that is paid for stays paid for.
func lift(id: StringName) -> bool:
	if Game.ship_assembled() or not Game.plan.remove(id):
		return false
	Game.fabricator.unplace(id)                      # only one not yet paid for: it is a crate again
	if _sel == id:
		_sel = &""
	Save.request_save()
	_refresh()
	return true


## Mirrors the part in hand, or the chosen part where it lies.
func flip() -> void:
	if _hand != &"":
		_hand_flip = not _hand_flip
	elif Game.plan.find(_sel) != null and not Game.ship_assembled():
		Game.plan.find(_sel).flip = not Game.plan.find(_sel).flip
		Save.request_save()
	_refresh()


## Pays for a placed part out of the ship's store.
func repair(id: StringName) -> bool:
	var drones := _drones()
	if drones == null or Game.fabricator.state(id) != FabricatorState.PLACED or not drones.repair(id):
		return false
	_said = ""
	_refresh()
	return true


## The plan breaks no rule and is paid for: the drones build the ship on the pad.
func build() -> bool:
	var drones := _drones()
	if drones == null or Game.ship_assembled() or not drones.plan_ready():
		return false
	if not drones.start_assembly():
		_said = "THE DRONES ARE BUSY"
		_refresh()
		return false
	if is_open:
		toggle()
	return true


## The standing ship comes back in here as its parts.
func take_apart() -> bool:
	var drones := _drones()
	if drones == null or not drones.take_apart():
		return false
	_sel = &""
	_said = ""
	free = free or not _plan_snapped()
	_refresh()
	return true


## A tap on a part's row in the list.
func tap(id: StringName) -> void:
	if Game.ship_assembled() or not _have(id):
		return
	_said = ""
	if Game.plan.find(id) != null:                   # on the blueprint: chosen
		_drop_hand()
		_sel = id
	elif not free:
		if not place(id):
			_said = "SWITCH TO FREE TO PLACE THAT PART"
	elif _hand == id:
		_drop_hand()                                 # put back
	else:
		_hand = id
		_hand_flip = false
		_sel = &""
	_refresh()


## A tap on a square of the grid.
func tap_cell(cell: Vector2i) -> void:
	if Game.ship_assembled():
		return
	_said = ""
	if _hand != &"":                                 # put down, its middle on the square
		var id := _hand
		var flipped := _hand_flip
		_drop_hand()
		place_at(id, cell - _size(id) / 2, flipped)
		return
	var under := _part_at(cell)
	if under != &"":
		if free and _sel == under:                   # a second tap on the chosen part: in hand
			var was_flipped := Game.plan.find(under).flip
			lift(under)
			_hand = under
			_hand_flip = was_flipped
		else:
			_sel = under
	elif not free:                                   # an empty place of the Anvil's: its part snaps in
		for id: StringName in _snap:
			if Rect2i(ShipPlan.SNAP_AT + _snap[id], _size(id)).has_point(cell) and Game.plan.find(id) == null and _have(id):
				place(id)
				return
	else:
		_sel = &""
	_refresh()


func _drop_hand() -> void:
	_hand = &""
	_hand_flip = false


## The part on the blueprint whose hull fills this cell, or none.
func _part_at(cell: Vector2i) -> StringName:
	for p in Game.plan.parts:
		if p.cells().has(cell):
			return p.id
	return &""


## A part's size in hull cells.
func _size(id: StringName) -> Vector2i:
	var rows := PackedStringArray((_library[id] as Dictionary)["rows"])
	return Vector2i(rows[0].length(), rows.size())


## What a part's repair costs, in words ("20 ORE 10 ICE"), and what the store still lacks
## for it ("5 MORE ORE"; empty if it can be paid).
func _cost_words(id: StringName) -> PackedStringArray:
	var words := ""
	var short := ""
	var cost := Game.t.repair_cost(id)
	for kind: StringName in cost:
		words += "%s%d %s" % ["" if words == "" else " ", cost[kind], String(kind).to_upper()]
		var lack := cost[kind] - int(Game.stored.get(kind, 0))
		if lack > 0:
			short += "%s%d MORE %s" % ["" if short == "" else " ", lack, String(kind).to_upper()]
	return PackedStringArray([words, short])


func _refresh() -> void:
	var fab := Game.fabricator
	var built := Game.ship_assembled()
	var drones := _drones()
	_repair.visible = not built and _hand == &"" and fab.state(_sel) == FabricatorState.PLACED
	if _repair.visible:
		var words := _cost_words(_sel)
		_repair.disabled = words[1] != ""
		_repair.text = "%s NEEDS\n%s" % [_title(_sel), words[1]] if words[1] != "" else "REPAIR %s\n%s" % [_title(_sel), words[0]]
	_build.visible = not built and not _repair.visible and _hand == &"" and drones != null and drones.plan_ready()
	_apart.visible = built
	_mode.visible = not built
	_mode.text = "FREE" if free else "SNAP"
	_flip.visible = not built and free and (_hand != &"" or Game.plan.find(_sel) != null)
	_layout()
	_panel.queue_redraw()


# ---- layout ----

func _left() -> float:
	return Game.safe_inset().x + MARGIN


func _top() -> float:
	return Game.safe_inset().y + MARGIN


## A hull cell on the blueprint, px: whole pixels, as big as the grid's room allows.
func _cell_px() -> float:
	return floorf(minf(GRID_PX.x / ShipPlan.GRID.x, GRID_PX.y / ShipPlan.GRID.y))


func _grid_at() -> Vector2:
	return Vector2(_left() + 24.0, _top() + 18.0)      # room on the left for fins, which hang outside the grid


func _grid_rect() -> Rect2:
	return Rect2(_grid_at(), Vector2(ShipPlan.GRID) * _cell_px())


## Where a rectangle of grid cells is on the screen.
func _cells_rect(at: Vector2i, size: Vector2i) -> Rect2:
	return Rect2(_grid_at() + Vector2(at) * _cell_px(), Vector2(size) * _cell_px())


func _row_rect(index: int) -> Rect2:
	var from := Vector2(_grid_rect().end.x + 10.0, _top() + 30.0)
	return Rect2(from + Vector2(floorf(index / float(ROWS_DOWN)) * (ROW.x + ROW_GAP), (index % ROWS_DOWN) * (ROW.y + ROW_GAP)), ROW)


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var min_size := Hub.BUTTON_MM * Game.px_per_mm
	for b: Button in [_repair, _build, _apart, _back, _mode, _flip]:
		b.custom_minimum_size = min_size
		b.size = Vector2.ZERO
		b.size = b.get_combined_minimum_size()
	_back.position = Vector2(view.x - MARGIN - _back.size.x, _top())
	_mode.position = Vector2(_back.position.x - 3.0 - _mode.size.x, _top())
	_flip.position = Vector2(_mode.position.x - 3.0 - _flip.size.x, _top())
	for b: Button in [_repair, _build, _apart]:
		b.position = Vector2(view.x - MARGIN - b.size.x, view.y - MARGIN - b.size.y)


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and free and _hand != &"":
		var over := _cell_under((event as InputEventMouseMotion).position)
		if over != _hover:
			_hover = over
			_panel.queue_redraw()
		return
	var press := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press = true
		at = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		press = true
		at = (event as InputEventScreenTouch).position
	if not press:
		return
	var listed := _listed()
	for i in listed.size():
		if _row_rect(i).has_point(at):
			tap(listed[i])
			return
	if _grid_rect().has_point(at):
		tap_cell(_cell_under(at))


func _cell_under(at: Vector2) -> Vector2i:
	return Vector2i(((at - _grid_at()) / _cell_px()).floor())


# ---- drawing ----

func _draw_panel() -> void:
	var t := Game.t
	var view := get_viewport().get_visible_rect().size
	var font := ThemeDB.fallback_font
	var fab := Game.fabricator
	var built := Game.ship_assembled()
	var dim_label := t.color_dim.lightened(0.3)
	_panel.draw_rect(Rect2(Vector2.ZERO, view), Color(t.color_bg, 0.95))
	_panel.draw_string(font, Vector2(_left(), _top() + 7.0), "FABRICATOR", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	# the blueprint grid: a frame and a dot at every cell corner
	var grid := _grid_rect()
	var cell := _cell_px()
	_panel.draw_rect(grid, Color(t.color_dim, 0.25))
	_panel.draw_rect(grid, t.color_dim.lightened(0.15), false, 1.0)
	for y in range(1, ShipPlan.GRID.y):
		for x in range(1, ShipPlan.GRID.x):
			_panel.draw_rect(Rect2(grid.position + Vector2(x, y) * cell - Vector2(0.5, 0.5), Vector2.ONE), dim_label)
	# SNAP: the Anvil's places, outlined where its parts are not yet
	if not free and not built:
		for id: StringName in _snap:
			if Game.plan.find(id) != null:
				continue
			var r := _cells_rect(ShipPlan.SNAP_AT + _snap[id], _size(id))
			var tint := t.color_line if _have(id) else dim_label
			_dashed_rect(r.grow(-1.5), tint)
			var label := _title(id)
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
			_panel.draw_string(font, Vector2(r.get_center().x - w * 0.5, r.get_center().y + 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, tint)
	# the parts on the blueprint: faint until paid for
	for p in Game.plan.parts:
		var paid := built or fab.state(p.id) == FabricatorState.REPAIRED
		_draw_part(p.id, p.at, p.flip, 1.0 if paid else 0.4)
		if p.id == _sel and not built:
			_panel.draw_rect(_cells_rect(p.at, p.size()).grow(1.0), t.color_astronaut, false, 1.0)
	# FREE: the part in hand, where it would go (a pointer shows it; a finger just taps)
	if _hand != &"" and Rect2i(Vector2i.ZERO, ShipPlan.GRID).has_point(_hover):
		var at := _hover - _size(_hand) / 2
		_draw_part(_hand, at, _hand_flip, 0.6)
		_dashed_rect(_cells_rect(at, _size(_hand)), t.color_astronaut)
	# the list
	var head := _row_rect(0).position
	_panel.draw_string(font, head + Vector2(0.0, -6.0), "THE SHIP STANDS ON THE PAD" if built else "PARTS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	var crate := Vector2(CrateBuilder.SIZE)
	var listed := _listed()
	for i in listed.size():
		var id := listed[i]
		var r := _row_rect(i)
		var on_plan := Game.plan.find(id) != null
		var words := "STILL IN THE GROUND"
		var colour := dim_label
		if built and on_plan:
			words = "IN THE SHIP"
		elif id == _hand:
			words = "IN HAND"
			colour = t.color_astronaut
		elif on_plan:
			words = "ON THE PLAN" if fab.state(id) == FabricatorState.REPAIRED else "NEEDS REPAIR"
			colour = t.color_line if fab.state(id) == FabricatorState.REPAIRED else t.color_astronaut
		elif _have(id):
			words = "TAP TO PLACE" if not built else "SPARE"
			colour = t.color_astronaut if not built else dim_label
		var there := on_plan or _have(id)
		_panel.draw_rect(r, Color(t.color_dim, 0.25 if there else 0.1))
		_panel.draw_texture_rect_region(ArtProvider.texture(ArtProvider.CRATE), Rect2(r.position + Vector2(3.0, (ROW.y - crate.y) * 0.5).round(), crate),
				Rect2(CrateBuilder.frame(id) * crate.x, 0.0, crate.x, crate.y), Color(1.0, 1.0, 1.0, 1.0 if there else 0.35))
		_panel.draw_string(font, r.position + Vector2(19.0, 9.0), _title(id), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line if there else dim_label)
		_panel.draw_string(font, r.position + Vector2(19.0, 18.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, colour)
		if (id == _sel or id == _hand) and not built:
			_panel.draw_rect(r, t.color_astronaut, false, 1.0)
	# what the ship's store holds, and what to do next
	var at_text := Vector2(_left(), view.y - MARGIN - 14.0)
	var store := "IN THE SHIP:"
	for kind in Pack.RESOURCES:
		store += "  %d %s" % [int(Game.stored.get(kind, 0)), String(kind).to_upper()]
	_panel.draw_string(font, at_text, store, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	_panel.draw_string(font, at_text + Vector2(0.0, 11.0), _said if _said != "" else _next_words(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)


## A part's own picture with its top-left hull cell at grid cell `at`.
func _draw_part(id: StringName, at: Vector2i, flipped: bool, alpha: float) -> void:
	var k := _cell_px() / HullBuilder.CELL
	var tex := ArtProvider.section_texture(id)
	var core := ArtProvider.section_core(id)
	if flipped:
		core.position.x = tex.get_width() - core.end.x
	var to := Rect2(_grid_at() + Vector2(at) * _cell_px() - core.position * k, tex.get_size() * k)
	if flipped:
		_panel.draw_set_transform(Vector2(to.position.x * 2.0 + to.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	_panel.draw_texture_rect(tex, to, false, Color(1.0, 1.0, 1.0, alpha))
	_panel.draw_set_transform(Vector2.ZERO)


## One line saying what there is to do, or what the plan still breaks.
func _next_words() -> String:
	var fab := Game.fabricator
	if Game.ship_assembled():
		return "TAKE IT APART TO BUILD IT AGAIN OR CHANGE IT"
	if _hand != &"":
		return "TAP A SQUARE OF THE GRID TO PUT IT DOWN"
	for p in Game.plan.parts:
		if fab.state(p.id) != FabricatorState.REPAIRED:
			return "REPAIR THE PARTS ON THE BLUEPRINT"
	if not free:
		for id: StringName in _snap:
			if Game.plan.find(id) == null and _have(id):
				return "TAP A PART TO PUT IT ON THE BLUEPRINT"
		var missing := 0
		for id: StringName in _snap:
			if not _have(id):
				missing += 1
		if missing > 0:
			return "%d MORE PART%s TO DIG OUT AND LIFT, OR SWITCH TO FREE" % [missing, "" if missing == 1 else "S"]
	if Game.plan.parts.is_empty():
		return "TAP A PART, THEN A SQUARE OF THE GRID"
	var wrong := Game.plan.problems()
	return wrong[0] if not wrong.is_empty() else "READY: BUILD SHIP"


func _dashed_rect(r: Rect2, colour: Color) -> void:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		_panel.draw_dashed_line(c[i], c[(i + 1) % 4], colour, 1.0, 3.0)
