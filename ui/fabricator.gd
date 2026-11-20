class_name Fabricator extends CanvasLayer
## The fabricator's screen (tech spec M4D section 3), opened with FABRICATOR at the machine
## (the drones' button). Snap only for now. On the left the blueprint: a grid of hull
## cells, as large as any ship may be (FabricatorSite.GRID_TILES: 14 x 10), with the Anvil's four
## places outlined. On the right the parts, a crate each: one still in the ground, one in
## the machine's list (tap it, or its place, and it snaps onto the blueprint, faint), one
## placed (REPAIR pays for it from the ship's store and it goes solid; the base costs
## nothing), one ready. With every place filled and paid for: BUILD SHIP, and the drones
## put it together on the pad. While a ship stands there: TAKE APART, which puts it back
## in here as its parts, repaired, for nothing, its modules back in the store.
## The world keeps running; Surface stops the astronaut's input while it is open. Esc or
## gamepad B closes it; Enter or A presses whichever button is showing.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const GRID_PX := Vector2(224.0, 160.0)   # the room the blueprint grid has; a hull cell is as big as fits (16 px for 14 x 10)
const ROW_H := 26.0                      # a part's row in the list
const ROW_W := 190.0

var player_id: int = 0
var is_open: bool = false

var _panel := Control.new()
var _repair := Button.new()
var _build := Button.new()
var _apart := Button.new()
var _back := Button.new()
var _sel := &""                          # the part chosen, or none
var _said := ""                          # why the last press did nothing
var _order: Array[StringName] = []       # the blueprint's parts, as listed
var _places: Dictionary[StringName, Vector2i] = ShipSpecs.anvil_blueprint()


func _ready() -> void:
	layer = 16
	for id: StringName in [&"base", &"cargo", &"engines", &"nose"]:
		if _places.has(id):
			_order.append(id)
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	for b: Button in [_repair, _build, _apart, _back]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
		_panel.add_child(b)
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_build.text = "BUILD SHIP"
	_build.pressed.connect(build)
	_apart.text = "TAKE APART"
	_apart.pressed.connect(take_apart)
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
	_sel = &""
	_said = ""
	if is_open:                                      # the first part with something to do is chosen
		for id in _order:
			if Game.fabricator.state(id) == FabricatorState.PLACED:
				_sel = id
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


# ---- what a press does ----

## A crate in the list snaps into its place on the blueprint. A part that costs nothing
## to repair (the base) is ready at once.
func place(id: StringName) -> bool:
	if not _places.has(id) or not Game.fabricator.place(id):
		return false
	if Game.t.repair_cost(id).is_empty():
		Game.fabricator.repair(id)
	_sel = id
	_said = ""
	Save.request_save()
	_refresh()
	return true


## Pays for a placed part out of the ship's store.
func repair(id: StringName) -> bool:
	var drones := _drones()
	if drones == null or Game.fabricator.state(id) != FabricatorState.PLACED or not drones.repair(id):
		return false
	_said = ""
	_refresh()
	return true


## Every place is filled and paid for: the drones build the ship on the pad.
func build() -> bool:
	var drones := _drones()
	if drones == null or not _ready_to_build():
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
	_refresh()
	return true


func _ready_to_build() -> bool:
	for id in _order:
		if Game.fabricator.state(id) != FabricatorState.REPAIRED:
			return false
	return not Game.ship_assembled()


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
	_repair.visible = not built and fab.state(_sel) == FabricatorState.PLACED
	if _repair.visible:
		var words := _cost_words(_sel)
		var title := String(_sel).to_upper()
		_repair.disabled = words[1] != ""
		_repair.text = "%s NEEDS\n%s" % [title, words[1]] if words[1] != "" else "REPAIR %s\n%s" % [title, words[0]]
	_build.visible = not _repair.visible and _ready_to_build()
	_apart.visible = built
	_layout()
	_panel.queue_redraw()


# ---- layout ----

func _left() -> float:
	return Game.safe_inset().x + MARGIN


func _top() -> float:
	return Game.safe_inset().y + MARGIN


## A hull cell on the blueprint, px: whole pixels, as big as the grid's room allows.
func _cell_px() -> float:
	var cells := _grid_cells()
	return floorf(minf(GRID_PX.x / cells.x, GRID_PX.y / cells.y))


func _grid_cells() -> Vector2i:
	return FabricatorSite.GRID_TILES * WorldCoords.TILE_PX / HullBuilder.CELL


func _grid_at() -> Vector2:
	return Vector2(_left() + 24.0, _top() + 18.0)      # room on the left for fins, which hang outside the grid


## Where a part's hull goes on the screen: the blueprint is centred in the grid.
func _place_rect(id: StringName) -> Rect2:
	var plan := Vector2i.ZERO                        # the blueprint's size, cells
	for other: StringName in _places:
		plan = plan.max(_places[other] + _cells(other))
	var from := _grid_at() + Vector2((_grid_cells() - plan) / 2) * _cell_px()
	return Rect2(from + Vector2(_places[id]) * _cell_px(), Vector2(_cells(id)) * _cell_px())


## A part's size in hull cells.
func _cells(id: StringName) -> Vector2i:
	return Vector2i(ArtProvider.section_core(id).size) / HullBuilder.CELL


func _row_rect(index: int) -> Rect2:
	return Rect2(Vector2(get_viewport().get_visible_rect().size.x * 0.5 + 24.0, _top() + 30.0 + index * (ROW_H + 3.0)), Vector2(ROW_W, ROW_H))


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var min_size := Hub.BUTTON_MM * Game.px_per_mm
	for b: Button in [_repair, _build, _apart, _back]:
		b.custom_minimum_size = min_size
		b.size = Vector2.ZERO
		b.size = b.get_combined_minimum_size()
	_back.position = Vector2(view.x - MARGIN - _back.size.x, _top())
	for b: Button in [_repair, _build, _apart]:
		b.position = Vector2(view.x - MARGIN - b.size.x, view.y - MARGIN - b.size.y)


func _on_panel_input(event: InputEvent) -> void:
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
	for i in _order.size():
		var id := _order[i]
		if _row_rect(i).has_point(at) or _place_rect(id).has_point(at):
			tap(id)
			return


## A tap on a part's row or on its place: a crate in the list snaps in; anything else is
## chosen.
func tap(id: StringName) -> void:
	if Game.ship_assembled() or Game.fabricator.state(id) == FabricatorState.NONE:
		return
	if not place(id):
		_sel = id
		_refresh()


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
	var grid := Rect2(_grid_at(), Vector2(_grid_cells()) * _cell_px())
	_panel.draw_rect(grid, Color(t.color_dim, 0.25))
	_panel.draw_rect(grid, t.color_dim.lightened(0.15), false, 1.0)
	for y in range(1, _grid_cells().y):
		for x in range(1, _grid_cells().x):
			_panel.draw_rect(Rect2(grid.position + Vector2(x, y) * _cell_px() - Vector2(0.5, 0.5), Vector2.ONE), dim_label)
	# each part in its place: outlined while it is not there, faint once placed, solid once paid for
	var k := _cell_px() / HullBuilder.CELL
	for id in _order:
		var r := _place_rect(id)
		var state := FabricatorState.REPAIRED if built else fab.state(id)
		var alpha := 1.0 if state == FabricatorState.REPAIRED else (0.4 if state == FabricatorState.PLACED else 0.0)
		if alpha > 0.0:
			var tex := ArtProvider.section_texture(id)
			_panel.draw_texture_rect(tex, Rect2(r.position - ArtProvider.section_core(id).position * k, tex.get_size() * k), false, Color(1.0, 1.0, 1.0, alpha))
		else:
			_dashed_rect(r.grow(-1.5), t.color_line if state == FabricatorState.HELD else dim_label)
			var label := String(id).to_upper()
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
			_panel.draw_string(font, Vector2(r.get_center().x - w * 0.5, r.get_center().y + 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line if state == FabricatorState.HELD else dim_label)
		if id == _sel and not built:
			_panel.draw_rect(r.grow(1.0), t.color_astronaut, false, 1.0)
	# the list
	var head := _row_rect(0).position
	_panel.draw_string(font, head + Vector2(0.0, -6.0), "THE SHIP STANDS ON THE PAD" if built else "PARTS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	var crate := Vector2(CrateBuilder.SIZE)
	for i in _order.size():
		var id := _order[i]
		var r := _row_rect(i)
		var state := fab.state(id)
		var words := ""
		var colour := dim_label
		if built:
			words = "IN THE SHIP"
		elif state == FabricatorState.NONE:
			words = "STILL IN THE GROUND"
		elif state == FabricatorState.HELD:
			words = "TAP TO PLACE"
			colour = t.color_astronaut
		elif state == FabricatorState.PLACED:
			words = "REPAIR: %s" % _cost_words(id)[0]
			colour = t.color_astronaut
		else:
			words = "READY"
			colour = t.color_line
		var there := built or state != FabricatorState.NONE
		_panel.draw_rect(r, Color(t.color_dim, 0.25 if there else 0.1))
		_panel.draw_texture_rect_region(ArtProvider.texture(ArtProvider.CRATE), Rect2(r.position + Vector2(6.0, (ROW_H - crate.y * 2.0) * 0.5), crate * 2.0),
				Rect2(CrateBuilder.frame(id) * crate.x, 0.0, crate.x, crate.y), Color(1.0, 1.0, 1.0, 1.0 if there else 0.35))
		_panel.draw_string(font, r.position + Vector2(38.0, 11.0), String(id).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line if there else dim_label)
		_panel.draw_string(font, r.position + Vector2(38.0, 21.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, colour)
		if id == _sel and not built:
			_panel.draw_rect(r, t.color_astronaut, false, 1.0)
	# what the ship's store holds, and what to do next
	var at := Vector2(_left(), view.y - MARGIN - 14.0)
	var store := "IN THE SHIP:"
	for kind in Pack.RESOURCES:
		store += "  %d %s" % [int(Game.stored.get(kind, 0)), String(kind).to_upper()]
	_panel.draw_string(font, at, store, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	_panel.draw_string(font, at + Vector2(0.0, 11.0), _said if _said != "" else _next_words(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)


## One line saying what there is to do.
func _next_words() -> String:
	var fab := Game.fabricator
	if Game.ship_assembled():
		return "TAKE IT APART TO BUILD IT AGAIN"
	var missing := 0
	for id in _order:
		if fab.state(id) == FabricatorState.NONE:
			missing += 1
	for id in _order:
		if fab.state(id) == FabricatorState.HELD:
			return "TAP A PART TO PUT IT ON THE BLUEPRINT"
	for id in _order:
		if fab.state(id) == FabricatorState.PLACED:
			return "REPAIR THE PARTS ON THE BLUEPRINT"
	if missing > 0:
		return "%d MORE PART%s TO DIG OUT AND LIFT" % [missing, "" if missing == 1 else "S"]
	return "READY: BUILD SHIP"


func _dashed_rect(r: Rect2, colour: Color) -> void:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		_panel.draw_dashed_line(c[i], c[(i + 1) % 4], colour, 1.0, 3.0)
