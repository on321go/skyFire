class_name Fabricator extends CanvasLayer
## The fabricator's screen (tech spec M4D sections 3 and 6), opened with FABRICATOR at the
## machine (the drones' button). On the left the blueprint: a grid of hull cells, as large
## as any ship may be (ShipPlan.GRID: 14 x 16). On the right the parts, a picture each.
## What is on the blueprint, and where, is Game.plan; whether a part is paid for is
## Game.fabricator.
##
## SNAP (the button beside BACK shows the mode): the crashed Anvil's four places are
## outlined in the middle of the grid; tap one of its parts, or its place, and it snaps in.
## FREE, as rebuilt after Joey used the first version (2026-11-20: "Why not just have a
## remove option? Or allow me to press it again to remove it"):
##   tap a part on the right          it is in your hand
##   tap a square of the grid         it is put down there, its middle on that square
##                                    (it may overlap what is there, and lies on top;
##                                    refused, and kept in hand, if more than half of it
##                                    would lie on other parts, if a bell end would be
##                                    shared, or if it would be off the grid)
##   tap a part on the blueprint      it is chosen: REMOVE, FLIP and REPAIR are for it
##   then tap an empty square         it moves there (and on top of what it overlaps)
##   then tap it again, or REMOVE     it goes back to the parts on the right
## FLIP L-R mirrors the part in hand, or the chosen part where it lies; FLIP UP-DN turns
## it over (not a part with an engine's bell: the button is not there for one). No dragging.
## The parts on the right are small pictures of themselves, drawn to one scale: faint with
## a tick once on the blueprint, dashed while still in the ground. The chosen part's name
## and state are written under the grid.
##
## A part on the blueprint is faint until it is repaired (REPAIR pays from the ship's
## store; parts that cost nothing are solid at once). One line says what the plan still
## breaks (ShipPlan.problems, in words). When it breaks nothing and every part on it is
## paid for: BUILD SHIP, and the drones build it on the pad. While a ship stands there:
## TAKE APART, which puts it back in here as its parts, paid for, its modules back in the
## store, the plan still on the blueprint to build again or rearrange.
## SHIPS (beside BACK; it reads PARTS while it is up) turns the right-hand side into the
## catalogue of whole ships (ShipCatalogue; docs/tech-spec-ships.md section 5): the Anvil,
## the pod and Joey's six, each a shape: grey and NOT FOUND, FOUND (seen in the ground, or
## some of its parts here), or HERE. Tap one: a line says where the player is with it, and
## for one that is all here LAY OUT clears the blueprint and puts it on, ready to repair
## and build.
## The world keeps running; Surface stops the astronaut's input while it is open. Esc or
## gamepad B closes it; Enter or A presses whichever of REPAIR, BUILD, TAKE APART shows.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const GRID_ROOM := Vector2(170.0, 194.0) # the room the blueprint grid has; a hull cell is as big as fits (12 px for 14 x 16)
const TILE := Vector2(36.0, 32.0)        # a part's tile in the parts on the right
const TILE_GAP := 2.0
const TILES_ACROSS := 7
const THUMB_CELL := 8.0                  # a hull cell in a part's thumbnail, px, at most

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
var _flip_v := Button.new()
var _nudge_l := Button.new()          # FREE: the chosen part half a cell left, or right (Joey, 2026-11-22: "a half or full click over so noses are easier to center")
var _nudge_r := Button.new()
var _remove := Button.new()
var _clear := Button.new()            # CLEAR ALL: every part off the blueprint, for another ship
var _ships := Button.new()            # SHIPS / PARTS: the right-hand side is the catalogue of whole ships, or the parts
var _lay := Button.new()              # LAY OUT: the chosen ship of the catalogue, all here, goes on the blueprint
var _berth := Button.new()            # MOVE SHIP TO BERTH: the drones carry the standing ship off the pad (docs/tech-spec-m5.md step 16)
var _recall := Button.new()           # RECALL: the drones bring a ship that stands in the open to a berth (docs/tech-spec-m5.md step 22b)
var _prev := Button.new()             # < and >: the parts a page at a time (docs/tech-spec-m5.md step 14)
var _next := Button.new()
var page := 0                         # which page of the parts is up
var catalogue := false                # the SHIPS page is up (docs/tech-spec-ships.md section 5)
var _ship_sel := &""                   # the ship chosen on it, or none
var _shapes: Dictionary[StringName, Texture2D] = {}     # a catalogue ship's shape in flat white
const SHIP_TILE := Vector2(66.0, 92.0)   # a ship's tile on the SHIPS page
const SHIPS_ACROSS := 4
var _sel := &""                          # the part chosen on the blueprint, or none
var _hand := &""                         # FREE: the part being carried, or none
var _hand_flip := false
var _hand_flip_v := false
var _hover := Vector2i(-99, -99)         # FREE: the grid cell under the pointer
var _drag := &""                         # FREE: the part a held finger or button is moving: the one in hand, or one on the blueprint
var _grab := Vector2i.ZERO               # the cell of that part the drag holds it by, from its top-left
var _press_at := Vector2.INF             # where a press came down on a part on the blueprint: it is a drag once the pointer leaves that cell
var _touched := false                    # a touch has been seen: the part is drawn above the finger, not under it
const LIFT_MM := 7.0                     # how far above the finger
var _tap_frame := -1                     # the frame of the last press on the panel: a touch also arrives as a click, and one tap is one press
var _said := ""                          # why the last press did nothing
var _why := ""                           # why the last part tried did not fit (_fits)
var _snap: Dictionary[StringName, Vector2i] = ShipSpecs.anvil_blueprint()
## The Anvil's two fins have places in SNAP as well (ShipSpecs.anvil_fins): the two buried
## delta fins, which are always the first two sites. Extras: the Anvil is whole without them.
const FINS: Array[StringName] = [&"delta.0", &"delta.1"]
var _snap_flip: Dictionary[StringName, bool] = {}
var _library: Dictionary[StringName, Dictionary] = ShipSpecs.library()


func _ready() -> void:
	var fins := ShipSpecs.anvil_fins()
	for n in FINS.size():
		_snap[FINS[n]] = fins[n][0]
		_snap_flip[FINS[n]] = fins[n][1]
	layer = 16
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	for b: Button in [_repair, _build, _apart, _back, _mode, _flip, _flip_v, _nudge_l, _nudge_r, _remove, _clear, _ships, _lay, _prev, _next, _berth, _recall]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
		_panel.add_child(b)
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_build.text = "BUILD SHIP"
	_build.pressed.connect(build)
	_apart.text = "TAKE APART"
	_apart.pressed.connect(take_apart)
	_berth.pressed.connect(move_to_berth)
	_recall.pressed.connect(recall)
	_flip.text = "FLIP\nL-R"
	_flip.pressed.connect(flip)
	_flip_v.text = "FLIP\nUP-DN"
	_flip_v.pressed.connect(flip_v)
	_nudge_l.text = "< HALF"
	_nudge_l.pressed.connect(func() -> void: nudge(-1))
	_nudge_r.text = "HALF >"
	_nudge_r.pressed.connect(func() -> void: nudge(1))
	_ships.pressed.connect(func() -> void: set_catalogue(not catalogue))
	_prev.text = "<"
	_prev.pressed.connect(func() -> void: turn_page(-1))
	_next.text = ">"
	_next.pressed.connect(func() -> void: turn_page(1))
	_lay.text = "LAY OUT"
	_lay.pressed.connect(func() -> void: lay_out(_ship_sel))
	_clear.text = "CLEAR\nALL"
	_clear.pressed.connect(clear_all)
	_remove.text = "REMOVE"
	_remove.pressed.connect(func() -> void:
		if _hand != &"":
			_drop_hand()
			_refresh()
		else:
			lift(_sel))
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
	_tap_frame = Engine.get_process_frames()      # the press that opened the screen is not also a press on it (DigMap._on_panel_input)
	_panel.visible = is_open
	Game.pointer_over_ui = is_open
	_drop_hand()
	_sel = &""
	_said = ""
	catalogue = false
	_ship_sel = &""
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
		for b: Button in [_lay, _repair, _build, _apart]:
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
		if not out.has(id) and _library.has(id):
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
		if p.flip_v or p.half or not _snap.has(p.id) or p.flip != _snap_flip.get(p.id, false) or p.at != ShipPlan.SNAP_AT + _snap[p.id]:
			return false
	return true


# ---- the catalogue of whole ships ----

## Every part the player has: in the fabricator, on the blueprint, or in the standing ship.
func _all_have() -> Array[StringName]:
	var out := Game.fabricator.ids()
	for p in Game.plan.parts:
		if not out.has(p.id):
			out.append(p.id)
	return out


## The kinds of the buried parts that have been found: seen in the ground or dug out, by
## the rule that marks one on the dig map.
func _found_kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	var placed := Game.edits.sampler.structures.placements
	for i in range(1, placed.size()):
		if Game.sections.stage(placed[i].id) >= SectionState.DUG_OUT or Game.edits.section_showing(i):
			out.append(placed[i].part)
	return out


func ship_state(id: StringName) -> int:
	return ShipCatalogue.state(ShipCatalogue.entry(id), _all_have(), _found_kinds(), _library)


## SHIPS or PARTS on the right-hand side.
func set_catalogue(on: bool) -> void:
	catalogue = on
	_ship_sel = &""
	_said = ""
	_drop_hand()
	_refresh()


## A tap on a ship of the catalogue: chosen, and one line says where the player is with it.
func tap_ship(id: StringName) -> void:
	_ship_sel = id
	_said = ""
	_refresh()


## LAY OUT: a ship that is all here goes on the blueprint in one press, in place of
## whatever was on it (Joey's "store of completed ship blueprints"). The Anvil as SNAP
## has it; any other in the middle of the grid, in FREE. Paid-for parts stay paid for.
func lay_out(id: StringName) -> bool:
	if Game.ship_assembled():
		_said = "TAKE THE SHIP APART TO CHANGE IT"
		_refresh()
		return false
	var e := ShipCatalogue.entry(id)
	var laid := ShipCatalogue.plan(e, _all_have(), _library)
	if laid == null:
		return false
	clear_all()
	for p in laid.parts:
		place_at(p.id, p.at, p.flip, p.flip_v)
	free = id != &"anvil"
	if not free:                                     # and its fins, if they have been fetched
		for fin in FINS:
			if _have(fin):
				place(fin)
	catalogue = false
	_ship_sel = &""
	_sel = &""
	for p in Game.plan.parts:                        # the first part with something to pay is chosen
		if Game.fabricator.state(p.id) == FabricatorState.PLACED:
			_sel = p.id
			break
	_said = "THE %s IS ON THE BLUEPRINT" % e["name"]
	_refresh()
	return true


## A ship's tile on the SHIPS page: rows of SHIPS_ACROSS.
func _ship_rect(index: int) -> Rect2:
	var from := Vector2(_grid_rect().end.x + 10.0, _top() + 30.0)
	return Rect2(from + Vector2((index % SHIPS_ACROSS) * (SHIP_TILE.x + TILE_GAP), floorf(index / float(SHIPS_ACROSS)) * (SHIP_TILE.y + TILE_GAP)), SHIP_TILE)


## A catalogue ship's shape in flat white, to be tinted: the Anvil whole, the pod, or one
## of Joey's ships.
func _shape(id: StringName) -> Texture2D:
	if not _shapes.has(id):
		if id == &"anvil":
			var img: Image = ArtProvider.ship_picture(ShipPlan.anvil())["image"]
			img = img.duplicate()
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a > 0.5:
						img.set_pixel(x, y, Color.WHITE)
			_shapes[id] = ImageTexture.create_from_image(img)
		else:
			var kind: StringName = ShipCatalogue.entry(id)["parts"][0]
			if _library.has(id):                         # one of Joey's ships, whole or found in pieces: the whole ship's own shape
				kind = id
			var part := kind
			if not _library.has(part):                   # a part from a site: any of that kind has its picture
				for key: StringName in _library:
					if _library[key].get("kind", &"") == kind:
						part = key
						break
			_shapes[id] = ArtProvider.section_silhouette(part)
	return _shapes[id]


## What the catalogue says of the chosen ship, in a line.
func _ship_words(id: StringName) -> String:
	var e := ShipCatalogue.entry(id)
	var name := String(e["name"])
	var n := (e["parts"] as Array).size()
	var here := ShipCatalogue.parts_here(e, _all_have(), _library)
	match ship_state(id):
		ShipCatalogue.HERE:
			return "%s: STANDING ON THE PAD" % name if Game.ship_assembled() and Game.plan.find(ShipCatalogue.part_for(e["parts"][0], _all_have(), _library)) != null \
					else "%s: ALL HERE. LAY OUT PUTS IT ON THE BLUEPRINT" % name
		ShipCatalogue.FOUND:
			if here > 0:
				return "%s: %d OF ITS %d PARTS ARE HERE. THE REST ARE IN THE GROUND" % [name, here, n]
			if n > 1:
				return "%s: FOUND. ITS PARTS ARE IN THE GROUND: DIG THEM OUT AND CALL THE DRONES" % name
			return "%s: FOUND. IT IS ON THE MAP: DIG IT OUT AND CALL THE DRONES" % name
	return "%s: NOT FOUND YET. IT IS SOMEWHERE OUT THERE IN THE GROUND" % name


func _draw_catalogue(font: Font, dim_label: Color) -> void:
	var t := Game.t
	var list := ShipCatalogue.entries()
	var have := _all_have()
	_panel.draw_string(font, _ship_rect(0).position + Vector2(0.0, -6.0), "SHIPS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	for i in list.size():
		var e := list[i]
		var id: StringName = e["id"]
		var r := _ship_rect(i)
		var state := ship_state(id)
		_panel.draw_rect(r, Color(t.color_dim, 0.1 if state == ShipCatalogue.NOT_FOUND else 0.25))
		# its shape: grey until it is found
		var tex := _shape(id)
		var room := Vector2(r.size.x - 8.0, r.size.y - 41.0)
		var k := minf(1.0, minf(room.x / tex.get_width(), room.y / tex.get_height()))
		var to := Rect2((r.position + Vector2(r.size.x * 0.5, 4.0 + room.y * 0.5) - Vector2(tex.get_size()) * k * 0.5).round(), (Vector2(tex.get_size()) * k).round())
		_panel.draw_texture_rect(tex, to, false, Color(t.color_dim, 0.7) if state == ShipCatalogue.NOT_FOUND else Color(t.color_line, 0.55 if state == ShipCatalogue.FOUND else 1.0))
		# its name, and where the player is with it
		var ink := dim_label if state == ShipCatalogue.NOT_FOUND else t.color_line
		_panel.draw_multiline_string(font, Vector2(r.position.x + 2.0, r.end.y - 28.0), String(e["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, FONT_SIZE, 2, ink)
		var word := "NOT FOUND"
		if state == ShipCatalogue.HERE:
			word = "HERE"
		elif state == ShipCatalogue.FOUND:
			var here := ShipCatalogue.parts_here(e, have, _library)
			word = "%d OF %d" % [here, (e["parts"] as Array).size()] if here > 0 else "FOUND"
		_panel.draw_string(font, Vector2(r.position.x + 2.0, r.end.y - 3.0), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, FONT_SIZE, t.color_astronaut if state == ShipCatalogue.HERE else ink)
		if state == ShipCatalogue.NOT_FOUND:
			_dashed_rect(r.grow(-1.0), dim_label)
		if id == _ship_sel:
			_panel.draw_rect(r, t.color_astronaut, false, 1.0)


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
func place_at(id: StringName, at: Vector2i, flipped: bool = false, upended: bool = false, half: bool = false) -> bool:
	var fab := Game.fabricator
	if Game.ship_assembled() or not _library.has(id) or not _have(id) or Game.plan.find(id) != null:
		return false
	if not _fits(id, at, flipped, upended, half):
		return false
	Game.plan.add(_library[id], at, flipped, upended, half)
	if fab.state(id) == FabricatorState.HELD:
		fab.place(id)
		if Game.t.repair_cost(id).is_empty() and _drones() != null:
			_drones().repair(id)
	_sel = id
	_said = ""
	Save.request_save()
	_refresh()
	return true


## True if the part, put down with its top-left cell at `at` (and lifted from where it is,
## if it is on the blueprint), would lie wholly on the grid and overlap the others no more
## than a plan allows (ShipPlan.overlap_problems). If not, _why says why not.
func _fits(id: StringName, at: Vector2i, flipped: bool, upended: bool, half: bool = false) -> bool:
	var trial := ShipPlan.new()
	for p in Game.plan.parts:
		if p.id != id:
			trial.add(p.spec, p.at, p.flip, p.flip_v, p.half)
	for cell: Vector2i in trial.add(_library[id], at, flipped, upended, half).fine(false):      # in half cells: it may sit half a cell over
		if not Rect2i(0, 0, ShipPlan.GRID.x * 2, ShipPlan.GRID.y).has_point(cell):
			_why = "NO ROOM THERE: TRY ANOTHER SQUARE"
			return false
	var wrong := trial.overlap_problems()
	_why = "" if wrong.is_empty() else wrong[0]
	return wrong.is_empty()


## Moves a part on the blueprint so that its middle is on `cell`, and on top of any part
## it overlaps there. False, and nothing changes, if it would not fit there.
func move(id: StringName, cell: Vector2i) -> bool:
	var part := Game.plan.find(id)
	if part == null or Game.ship_assembled():
		return false
	return move_to(id, cell - _size(id) / 2)


## The same, by where its top-left cell goes (a drag keeps hold of the cell it was taken by).
func move_to(id: StringName, to: Vector2i) -> bool:
	var part := Game.plan.find(id)
	if part == null or Game.ship_assembled():
		return false
	if not _fits(id, to, part.flip, part.flip_v):
		return false
	Game.plan.remove(id)                             # and back on at the end of the list: on top
	Game.plan.add(_library[id], to, part.flip, part.flip_v)
	Save.request_save()
	return true


## SNAP: a part of the Anvil's goes to its own place.
func place(id: StringName) -> bool:
	return _snap.has(id) and place_at(id, ShipPlan.SNAP_AT + _snap[id], _snap_flip.get(id, false))


## CLEAR ALL: every part comes off the blueprint and the screen is in FREE, ready for
## another ship (Joey, 2026-11-21: "I was not able to remove the Anvil blueprint from the
## constructions screen, so I could not build the pod"). Paid-for parts stay paid for.
func clear_all() -> void:
	if Game.ship_assembled():
		return
	for p: ShipPlan.Part in Game.plan.parts.duplicate():
		Game.plan.remove(p.id)
		Game.fabricator.unplace(p.id)
	_drop_hand()
	_sel = &""
	free = true
	_said = "THE BLUEPRINT IS CLEAR: TAP A PART, THEN A SQUARE"
	Save.request_save()
	_refresh()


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


## Mirrors the part in hand, or the chosen part where it lies: left for right, or (`over`)
## top for bottom, which a part with an engine's bell will not do.
func flip(over: bool = false) -> void:
	var id := _hand if _hand != &"" else _sel
	if over and _library.has(id) and not ShipPlan.can_upend(_library[id]):
		_said = "AN ENGINE STAYS BELL DOWN"
	elif _hand != &"":
		_hand_flip = _hand_flip != (not over)
		_hand_flip_v = _hand_flip_v != over
	elif Game.plan.find(_sel) != null and not Game.ship_assembled():
		var part := Game.plan.find(_sel)
		var side := part.flip != (not over)
		var up := part.flip_v != over
		if _fits(_sel, part.at, side, up, part.half):
			Game.plan.remove(_sel)                   # and back on at the end of the list: on top, as _fits tried it
			Game.plan.add(_library[_sel], part.at, side, up, part.half)
			_said = ""
			Save.request_save()
		else:
			_said = "NO ROOM TO FLIP IT THERE"
	_refresh()


func flip_v() -> void:
	flip(true)


## Moves the chosen part on the blueprint half a cell left (-1) or right (1): two presses
## are a whole cell. So a nose three cells wide can be centred on a body of four. As a
## move, it goes on top of what it overlaps. False, and nothing changes, if it would not
## fit there.
func nudge(way: int) -> bool:
	var part := Game.plan.find(_sel)
	if part == null or Game.ship_assembled() or not free:
		return false
	var x2 := part.x2() + signi(way)
	var to := Vector2i(floori(x2 / 2.0), part.at.y)
	var half := posmod(x2, 2) == 1
	if not _fits(_sel, to, part.flip, part.flip_v, half):
		_said = _why
		_refresh()
		return false
	Game.plan.remove(_sel)
	Game.plan.add(_library[_sel], to, part.flip, part.flip_v, half)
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
## MOVE SHIP TO BERTH: the standing ship leaves the pad as it is; the screen closes so
## the carry is seen, and the blueprint is empty for the next ship.
func move_to_berth() -> bool:
	var drones := _drones()
	if drones == null or not drones.move_to_berth():
		_refresh()
		return false
	_sel = &""
	_said = ""
	if is_open:
		toggle()
	return true


## RECALL: the nearest ship in the open is carried to a berth here; the screen closes so
## it is seen coming in.
func recall() -> bool:
	var drones := _drones()
	if drones == null or not drones.recall():
		_refresh()
		return false
	if is_open:
		toggle()
	return true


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
	if Game.ship_assembled():                        # say why nothing happens (Joey, 2026-11-21: a tap that does nothing "looks like its broken")
		_said = "TAKE THE SHIP APART TO CHANGE IT"
		_refresh()
		return
	if not _have(id):
		return
	_said = ""
	if Game.plan.find(id) != null:                   # on the blueprint: chosen
		_drop_hand()
		_sel = id
	elif not free and place(id):
		pass                                         # SNAP: one of the Anvil's own, in its place
	elif not free:
		# SNAP has no place for it (the pod, a booster): the screen goes over to FREE with the
		# part in hand, instead of asking for a button he could not find (Joey, 2026-11-21:
		# "switch to free to place that part ... but there was no free button": the button
		# read SNAP, the mode it was in)
		free = true
		_hand = id
		_hand_flip = false
		_hand_flip_v = false
		_sel = &""
		_said = "FREE BUILDING: DRAG IT ONTO THE GRID, OR TAP A SQUARE"
	elif _hand == id:
		_drop_hand()                                 # put back
	else:
		_hand = id
		_hand_flip = false
		_hand_flip_v = false
		_sel = &""
	_refresh()


## A tap on a square of the grid.
func tap_cell(cell: Vector2i) -> void:
	if Game.ship_assembled():
		return
	_said = ""
	var under := _part_at(cell)
	if _hand != &"":                                 # put down, its middle on the square
		if place_at(_hand, cell - _size(_hand) / 2, _hand_flip, _hand_flip_v):
			_drop_hand()
		else:
			_said = _why
	elif under != &"":                               # chosen: REMOVE takes it off, a drag or a tap on an empty square moves it (a second tap took it off until 2026-11-26)
		_sel = under
	elif free and Game.plan.find(_sel) != null:      # the chosen part moves to the empty square
		if not move(_sel, cell):
			_said = _why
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
	_hand_flip_v = false


## The part on the blueprint in this cell, or none: the topmost whose hull is in it, or
## failing that the topmost that keeps it clear round its shape.
func _part_at(cell: Vector2i) -> StringName:
	var boxed := &""
	for i in range(Game.plan.parts.size() - 1, -1, -1):
		var p := Game.plan.parts[i]
		if p.hull_cells().has(cell):
			return p.id
		if boxed == &"" and p.cells().has(cell):
			boxed = p.id
	return boxed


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
	_repair.visible = not built and not catalogue and _hand == &"" and fab.state(_sel) == FabricatorState.PLACED
	if _repair.visible:
		var words := _cost_words(_sel)
		_repair.disabled = words[1] != ""
		_repair.text = "%s NEEDS\n%s" % [_title(_sel), words[1]] if words[1] != "" else "REPAIR %s\n%s" % [_title(_sel), words[0]]
	_build.visible = not built and not catalogue and not _repair.visible and _hand == &"" and drones != null and drones.plan_ready()
	_ships.text = "PARTS" if catalogue else "SHIPS"      # what a press goes to
	page = clampi(page, 0, pages() - 1)                  # the list may have grown shorter
	_prev.visible = not catalogue and pages() > 1
	_next.visible = _prev.visible
	_lay.visible = catalogue and not built and _ship_sel != &"" and ship_state(_ship_sel) == ShipCatalogue.HERE
	_apart.visible = built
	_recall.visible = not catalogue and drones != null and LandingGrounds.has(Game.planet) and not drones.open_ships().is_empty()
	if _recall.visible:
		var no := drones.recall_refusal()
		_recall.disabled = no != ""
		_recall.text = "RECALL\nSHIP" if no != "BOTH BERTHS ARE TAKEN" else "RECALL:\nBERTHS FULL"
	_berth.visible = built and drones != null and LandingGrounds.has(Game.planet)
	if _berth.visible:
		var why := drones.berth_refusal()
		_berth.disabled = why != ""
		_berth.text = "MOVE SHIP\nTO BERTH" if why == "" or why != "BOTH BERTHS ARE TAKEN" else "BERTHS\nFULL"
	_mode.visible = not built and not catalogue
	_mode.text = "SNAP\nANVIL" if free else "FREE\nBUILD"     # what a press goes to, not the mode it is in
	_clear.visible = not built and not catalogue and _hand == &"" and not Game.plan.parts.is_empty()
	_flip.visible = not built and not catalogue and free and (_hand != &"" or Game.plan.find(_sel) != null)
	var held := _hand if _hand != &"" else _sel
	_flip_v.visible = _flip.visible and _library.has(held) and ShipPlan.can_upend(_library[held])
	_nudge_l.visible = not built and not catalogue and free and _hand == &"" and Game.plan.find(_sel) != null
	_nudge_r.visible = _nudge_l.visible
	# REMOVE in SNAP as well, for the chosen part on the blueprint (Joey, 2026-11-21: he snapped
	# his one fin onto the Anvil, wanted it off again, "and the remove button wasn't there")
	_remove.visible = not built and not catalogue and ((free and _hand != &"") or Game.plan.find(_sel) != null)
	_layout()
	_panel.queue_redraw()


# ---- layout ----

func _left() -> float:
	return Game.safe_inset().x + MARGIN


func _top() -> float:
	return Game.safe_inset().y + MARGIN


## A hull cell on the blueprint, px: whole pixels, as big as the grid's room allows.
## Never smaller than GRID_ROOM gives (the phone, the desktop window); on a tall screen it
## takes the height there is over the two lines at the foot and the buttons under it
## (Joey, 2026-11-26, the iPad: the grid stood in a corner of the screen, "super small").
func _cell_px() -> float:
	var view := get_viewport().get_visible_rect().size
	var foot := 3.0 + Hub.BUTTON_MM.y * Game.px_per_mm + 3.0 + 26.0 + MARGIN
	var room := Vector2(view.x - _left() - 14.0 - 10.0 - TILES_ACROSS * (TILE.x + TILE_GAP) - MARGIN, view.y - _top() - 14.0 - foot)
	room = room.max(GRID_ROOM)
	return floorf(minf(room.x / ShipPlan.GRID.x, room.y / ShipPlan.GRID.y))


func _grid_at() -> Vector2:
	return Vector2(_left() + 14.0, _top() + 14.0)      # a little room on the left for the Anvil's fins, which hang outside their cells


func _grid_rect() -> Rect2:
	return Rect2(_grid_at(), Vector2(ShipPlan.GRID) * _cell_px())


## Where a rectangle of grid cells is on the screen.
func _cells_rect(at: Vector2i, size: Vector2i) -> Rect2:
	return Rect2(_grid_at() + Vector2(at) * _cell_px(), Vector2(size) * _cell_px())


## A part's tile on the right: rows of TILES_ACROSS. `slot`: its place on the page that
## is up (_slot).
func _row_rect(slot: int) -> Rect2:
	var from := Vector2(_grid_rect().end.x + 10.0, _top() + 30.0)
	return Rect2(from + Vector2((slot % TILES_ACROSS) * (TILE.x + TILE_GAP), floorf(slot / float(TILES_ACROSS)) * (TILE.y + TILE_GAP)), TILE)


## The parts are shown a page at a time: TILE_ROWS rows, which is what stands above the
## buttons at the foot of the screen (docs/tech-spec-m5.md step 14; Joey chose pages
## with < and > over a list that scrolls, 2026-11-22). One page: no buttons. More: a
## page is a row shorter, and < and > stand where the last row was.
const TILE_ROWS := 6
func _tile() -> Vector2:
	return TILE


## How many parts a page holds.
func _page() -> int:
	return TILES_ACROSS * (TILE_ROWS if _listed().size() <= TILES_ACROSS * TILE_ROWS else TILE_ROWS - 1)


func pages() -> int:
	return maxi(1, ceili(_listed().size() / float(_page())))


## The place on the page that is up of the part `index` in _listed(); -1: on another page.
func _slot(index: int) -> int:
	var held := _page()
	return index - page * held if index >= page * held and index < (page + 1) * held else -1


## < and >: the page before or after, round from the last to the first.
func turn_page(by: int) -> void:
	page = posmod(page + by, pages())
	_refresh()
	_panel.queue_redraw()


## The page a part is on comes up (LAY OUT, a part taken off the blueprint by a tap there).
func show_part(id: StringName) -> void:
	var at := _listed().find(id)
	if at >= 0:
		page = at / _page()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var min_size := Hub.BUTTON_MM * Game.px_per_mm
	for b: Button in [_repair, _build, _apart, _back, _mode, _flip, _flip_v, _nudge_l, _nudge_r, _remove, _clear, _ships, _lay, _prev, _next, _berth, _recall]:
		b.custom_minimum_size = min_size
		b.size = Vector2.ZERO
		b.size = b.get_combined_minimum_size()
	_back.position = Vector2(view.x - MARGIN - _back.size.x, _top())
	_ships.position = Vector2(_back.position.x - 3.0 - _ships.size.x, _top())
	_mode.position = Vector2(_ships.position.x - 3.0 - _mode.size.x, _top())
	_flip.position = Vector2(_mode.position.x - 3.0 - _flip.size.x, _top())
	_flip_v.position = Vector2(_flip.position.x - 3.0 - _flip_v.size.x, _top())
	var beside := _flip_v if _flip_v.visible else (_flip if _flip.visible else _mode)     # in SNAP there is no FLIP: it sits beside the mode button
	_remove.position = Vector2(beside.position.x - 3.0 - _remove.size.x, _top())
	var leftmost := _remove if _remove.visible else beside
	_recall.position = Vector2(leftmost.position.x - 3.0 - _recall.size.x, _top())      # the top row's left end
	_nudge_l.position = Vector2(_grid_rect().position.x, _grid_rect().end.y + 3.0)      # under the grid's left corner
	_nudge_r.position = Vector2(_nudge_l.position.x + _nudge_l.size.x + 3.0, _nudge_l.position.y)
	for b: Button in [_repair, _build, _apart, _lay]:
		b.position = Vector2(view.x - MARGIN - b.size.x, view.y - MARGIN - b.size.y)
	_prev.position = _row_rect(TILES_ACROSS * (TILE_ROWS - 1)).position      # where the last row was
	_next.position = Vector2(_prev.position.x + _prev.size.x + 3.0, _prev.position.y)
	if _apart.visible and _lay.visible:
		_lay.position.x = _apart.position.x - 3.0 - _lay.size.x
	_berth.position = Vector2((_lay.position.x if _lay.visible else _apart.position.x) - 3.0 - _berth.size.x, view.y - MARGIN - _berth.size.y)
	var corner := _repair if _repair.visible else (_build if _build.visible else null)     # CLEAR ALL sits left of whichever is up
	_clear.position = Vector2((corner.position.x - 3.0 if corner != null else view.x - MARGIN) - _clear.size.x, view.y - MARGIN - _clear.size.y)


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touched = true
	# A drag (Joey, 2026-11-26: on a device "I am using my finger so I don't get the fine
	# control ... make parts movable on the board"). Followed by the pointer's own events,
	# which a touch screen sends too (the click and the motion the engine makes of a touch).
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var held := (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if held and _drag == &"" and _press_at != Vector2.INF and Game.plan.find(_sel) != null and _cell_under(motion.position) != _cell_under(_press_at):
			_drag = _sel                             # a part on the blueprint, held and pulled off its cell
			_grab = _cell_under(_press_at) - Game.plan.find(_sel).at
		if free and (_hand != &"" or _drag != &""):
			var over := _cell_under(_pointer(motion.position) if held else motion.position)
			if over != _hover:
				_hover = over
				_panel.queue_redraw()
		return
	if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_let_go()
		return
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
	_press_at = Vector2.INF
	if catalogue:                                    # the SHIPS page: a ship is chosen; the blueprint is left alone
		var ships := ShipCatalogue.entries()
		for i in ships.size():
			if _ship_rect(i).has_point(at):
				tap_ship(ships[i]["id"])
		return
	var listed := _listed()
	for i in listed.size():
		if _slot(i) >= 0 and _row_rect(_slot(i)).has_point(at):
			if _hand != listed[i]:                   # (the part in hand, pressed again, stays in hand: REMOVE puts it back)
				tap(listed[i])
			if _hand == listed[i]:                   # in hand: held, it is dragged to the grid from here
				_drag = _hand
				_grab = _size(_hand) / 2
				_hover = Vector2i(-99, -99)
			return
	if _grid_rect().has_point(at):
		var had := _hand
		tap_cell(_cell_under(at))
		if free and had == &"" and _hand == &"" and Game.plan.find(_sel) != null and _part_at(_cell_under(at)) == _sel and not Game.ship_assembled():
			_press_at = at                           # on a part of the blueprint: a drag if the pointer now leaves this cell


## Where a held pointer counts as pointing: a finger hides what is under it, so the part
## it drags is drawn, and put down, LIFT_MM above it.
func _pointer(at: Vector2) -> Vector2:
	return at - Vector2(0.0, LIFT_MM * Game.px_per_mm) if _touched else at


## The button or the finger is let go: a dragged part goes down where it was shown. A part
## from the list that will not go there stays in hand (a tap on a square still puts it
## down); one from the blueprint that will not go there stays where it was.
func _let_go() -> void:
	var id := _drag
	_drag = &""
	_press_at = Vector2.INF
	if id == &"" or not free or Game.ship_assembled():
		return
	if not Rect2i(Vector2i.ZERO, ShipPlan.GRID).has_point(_hover):
		_hover = Vector2i(-99, -99)
		_refresh()
		return
	_said = ""
	if id == _hand:
		if place_at(_hand, _hover - _grab, _hand_flip, _hand_flip_v):
			_drop_hand()
		else:
			_said = _why
	elif Game.plan.find(id) != null and _hover - _grab != Game.plan.find(id).at:
		if move_to(id, _hover - _grab):
			_sel = id
		else:
			_said = _why
	_hover = Vector2i(-99, -99)
	_refresh()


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
				continue                             # a fin's place shows dim, as a section's does, until the fin is fetched
			var r := _cells_rect(ShipPlan.SNAP_AT + _snap[id], _size(id))
			var tint := t.color_line if _have(id) else dim_label
			_dashed_rect(r.grow(-1.5), tint)
			var label := "FIN" if FINS.has(id) else _title(id)
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
			_panel.draw_string(font, Vector2(r.get_center().x - w * 0.5, r.get_center().y + 3.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, tint)
	# the parts on the blueprint: faint until paid for
	for p in Game.plan.parts:
		var paid := built or fab.state(p.id) == FabricatorState.REPAIRED
		var over := Vector2(floorf(_cell_px() * 0.5) if p.half else 0.0, 0.0)      # half a cell to the right of its square
		_draw_part(p.id, p.at, p.flip, p.flip_v, 1.0 if paid else 0.4, over)
		if p.id == _sel and not built:
			var box := _cells_rect(p.at, p.size())
			box.position += over
			_panel.draw_rect(box.grow(1.0), t.color_astronaut, false, 1.0)
	# FREE: the part in hand, where it would go (a pointer shows it; a finger just taps)
	if _hand != &"" and Rect2i(Vector2i.ZERO, ShipPlan.GRID).has_point(_hover):
		var at := _hover - (_grab if _drag == _hand else _size(_hand) / 2)
		_draw_part(_hand, at, _hand_flip, _hand_flip_v, 0.6)
		_dashed_rect(_cells_rect(at, _size(_hand)), t.color_astronaut if _fits(_hand, at, _hand_flip, _hand_flip_v) else dim_label)
	elif _drag != &"" and Game.plan.find(_drag) != null and Rect2i(Vector2i.ZERO, ShipPlan.GRID).has_point(_hover):
		var moved := Game.plan.find(_drag)               # a part of the blueprint being dragged: where it would go
		var at := _hover - _grab
		_draw_part(_drag, at, moved.flip, moved.flip_v, 0.6)
		_dashed_rect(_cells_rect(at, _size(_drag)), t.color_astronaut if _fits(_drag, at, moved.flip, moved.flip_v) else dim_label)
	if catalogue:
		_draw_catalogue(font, dim_label)
	else:
		# the parts: a small picture of each, all to one scale
		var head := _row_rect(0).position
		_panel.draw_string(font, head + Vector2(0.0, -6.0), "THE SHIP STANDS ON THE PAD" if built else "PARTS", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
		var listed := _listed()
		if pages() > 1:
			_panel.draw_string(font, Vector2(_next.position.x + _next.size.x + 6.0, _next.position.y + _next.size.y * 0.5 + 3.0), "PAGE %d OF %d" % [page + 1, pages()], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
		for i in listed.size():
			if _slot(i) < 0:
				continue
			var id := listed[i]
			var r := _row_rect(_slot(i))
			var on_plan := Game.plan.find(id) != null
			var there := on_plan or _have(id)
			_panel.draw_rect(r, Color(t.color_dim, 0.25 if there else 0.1))
			_draw_thumb(id, r, 0.3 if on_plan or not there else 1.0)
			if on_plan:                                      # a tick: it is on the blueprint (or in the ship)
				var c := r.end - Vector2(9.0, 7.0)
				_panel.draw_polyline(PackedVector2Array([c, c + Vector2(2.0, 3.0), c + Vector2(6.0, -3.0)]), t.color_astronaut if fab.state(id) == FabricatorState.REPAIRED or built else t.color_line, 1.0)
			elif not there:
				_dashed_rect(r.grow(-1.0), dim_label)
			if (id == _sel or id == _hand) and not built:
				_panel.draw_rect(r, t.color_astronaut, false, 1.0)
	# the part in hand or chosen: its name and how it stands
	var named := _hand if _hand != &"" else _sel
	if named != &"" and not built and not catalogue:
		var state := "IN HAND" if named == _hand else ("ON THE BLUEPRINT" if fab.state(named) == FabricatorState.REPAIRED else "NEEDS REPAIR")
		if _nudge_l.visible:                         # < HALF and HALF > are under the grid's corner: its name beside them, and NEEDS REPAIR is on the REPAIR button
			_panel.draw_string(font, Vector2(_nudge_r.position.x + _nudge_r.size.x + 5.0, grid.end.y + 10.0), _title(named), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
		else:
			_panel.draw_string(font, Vector2(grid.position.x, grid.end.y + 10.0), "%s: %s" % [_title(named), state], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	# what the ship's store holds, and what to do next
	var at_text := Vector2(_left(), view.y - MARGIN - 14.0)
	var store := "IN THE SHIP:"
	for kind in Pack.RESOURCES:
		store += "  %d %s" % [int(Game.stored.get(kind, 0)), String(kind).to_upper()]
	_panel.draw_string(font, at_text, store, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, dim_label)
	var line := _said if _said != "" else _next_words()
	if catalogue and _said == "":
		line = _ship_words(_ship_sel) if _ship_sel != &"" else "TAP A SHIP. ONE THAT IS ALL HERE CAN BE LAID OUT ON THE BLUEPRINT"
	_panel.draw_string(font, at_text + Vector2(0.0, 11.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)


## A part's own picture with its top-left hull cell at grid cell `at`.
func _draw_part(id: StringName, at: Vector2i, flipped: bool, upended: bool, alpha: float, over: Vector2 = Vector2.ZERO) -> void:
	var k := _cell_px() / HullBuilder.CELL
	var tex := ArtProvider.section_texture(id)
	var core := ArtProvider.section_core(id)
	if flipped:
		core.position.x = tex.get_width() - core.end.x
	if upended:
		core.position.y = tex.get_height() - core.end.y
	var to := Rect2(_grid_at() + Vector2(at) * _cell_px() + over - core.position * k, tex.get_size() * k)
	if (_library[id] as Dictionary).has("image"):    # a whole ship from Joey's art: a small picture made for this size, so its thin lines are not lost
		tex = ArtProvider.section_small(id, k)
	if flipped or upended:
		_panel.draw_set_transform(Vector2(to.position.x * 2.0 + to.size.x if flipped else 0.0, to.position.y * 2.0 + to.size.y if upended else 0.0),
			0.0, Vector2(-1.0 if flipped else 1.0, -1.0 if upended else 1.0))
	_panel.draw_texture_rect(tex, to, false, Color(1.0, 1.0, 1.0, alpha))
	_panel.draw_set_transform(Vector2.ZERO)


## A part as a small diagram of its cells, in the middle of `r`: a square a cell, a
## triangle for a sloped one, the canopy bright, a bell under an engine. (Its real picture
## shrunk this far loses its lines.)
func _draw_thumb(id: StringName, r: Rect2, alpha: float) -> void:
	var t := Game.t
	if (_library[id] as Dictionary).has("image"):    # a whole ship from Joey's art: its own shape, small (its cells would be a blob)
		var tex := ArtProvider.section_silhouette(id)
		var k := minf((_tile().x - 6.0) / tex.get_width(), (_tile().y - 8.0) / tex.get_height())
		var to := Rect2((r.get_center() - Vector2(tex.get_size()) * k * 0.5 - Vector2(0.0, 2.0)).round(), (Vector2(tex.get_size()) * k).round())
		_panel.draw_texture_rect(tex, to, false, Color(t.color_line, alpha))
		return
	var rows := PackedStringArray((_library[id] as Dictionary)["rows"])
	var size := _size(id)
	var c := floorf(minf(THUMB_CELL, minf((_tile().x - 6.0) / size.x, (_tile().y - 10.0) / size.y)))
	var from := (r.get_center() - Vector2(size) * c * 0.5 - Vector2(0.0, 2.0)).round()
	var body := Color(t.color_line, alpha)
	for flat: Array in (_library[id] as Dictionary).get("shapes", []):      # its shape, if it has one
		var points := PackedVector2Array()
		var inside := true                           # the Anvil's own fins hang outside their cells: left out here
		for i in range(0, flat.size() - 1, 2):
			inside = inside and float(flat[i]) >= 0.0 and float(flat[i]) <= size.x and float(flat[i + 1]) >= 0.0 and float(flat[i + 1]) <= size.y
			points.append(from + Vector2(flat[i], flat[i + 1]) * c)
		if inside:
			_panel.draw_colored_polygon(points, body)
	for y in size.y:
		for x in size.x:
			var ch := rows[y][x]
			if ch == "." or ch == ShipPlan.CLEAR:
				continue
			var o := from + Vector2(x, y) * c
			var tl := o
			var tr := o + Vector2(c, 0.0)
			var br := o + Vector2(c, c)
			var bl := o + Vector2(0.0, c)
			match ch:
				"1":
					_panel.draw_colored_polygon(PackedVector2Array([tr, br, bl]), body)
				"2":
					_panel.draw_colored_polygon(PackedVector2Array([tl, br, bl]), body)
				"3":
					_panel.draw_colored_polygon(PackedVector2Array([tl, tr, bl]), body)
				"4":
					_panel.draw_colored_polygon(PackedVector2Array([tl, tr, br]), body)
				_:
					_panel.draw_rect(Rect2(o, Vector2(c, c)), Color(t.color_astronaut, alpha) if ch == "C" else body)
					if ch == "S" or ch == "W" or ch == "D" or ch == "T":      # a dark middle: cargo, a porthole, a door, a stripe
						_panel.draw_rect(Rect2(o + Vector2(2.0, 2.0), Vector2(c - 4.0, c - 4.0)), Color(t.color_bg, alpha))
					if ShipPlan.BELLS.contains(ch):  # its bell
						_panel.draw_colored_polygon(PackedVector2Array([o + Vector2(c * 0.5, c), o + Vector2(c - 1.0, c + 4.0), o + Vector2(1.0, c + 4.0)]), Color(t.color_astronaut, alpha))
			_panel.draw_rect(Rect2(o, Vector2(c, c)).grow(-0.5), Color(t.color_bg, alpha * 0.6), false, 1.0)     # the seams between cells


## One line saying what there is to do, or what the plan still breaks.
func _next_words() -> String:
	var fab := Game.fabricator
	if Game.ship_assembled():
		return "TAKE IT APART TO BUILD IT AGAIN OR CHANGE IT"
	if _hand != &"":
		return "DRAG IT ONTO THE GRID, OR TAP A SQUARE"
	if free and Game.plan.find(_sel) != null and fab.state(_sel) == FabricatorState.REPAIRED:
		return "DRAG IT TO MOVE IT, OR TAP AN EMPTY SQUARE. REMOVE TAKES IT OFF"
	if not free and Game.plan.find(_sel) != null and fab.state(_sel) == FabricatorState.REPAIRED:
		return "%s: PRESS REMOVE TO TAKE IT OFF THE BLUEPRINT" % _title(_sel)
	for p in Game.plan.parts:
		if fab.state(p.id) != FabricatorState.REPAIRED:
			return "REPAIR THE PARTS ON THE BLUEPRINT"
	if not free:
		for id: StringName in _snap:
			if Game.plan.find(id) == null and _have(id):
				return "TAP A PART TO PUT IT ON THE BLUEPRINT"
		var missing := 0
		for id: StringName in _snap:
			if not _have(id) and not FINS.has(id):
				missing += 1
		if missing > 0:
			return "%d MORE PART%s TO DIG OUT AND LIFT, OR SWITCH TO FREE" % [missing, "" if missing == 1 else "S"]
	if Game.plan.parts.is_empty():
		return "TAP A PART ON THE RIGHT, THEN A SQUARE OF THE GRID"
	var wrong := Game.plan.problems()
	return wrong[0] if not wrong.is_empty() else "READY: BUILD SHIP"


func _dashed_rect(r: Rect2, colour: Color) -> void:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		_panel.draw_dashed_line(c[i], c[(i + 1) % 4], colour, 1.0, 3.0)
