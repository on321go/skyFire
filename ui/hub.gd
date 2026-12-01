class_name Hub extends CanvasLayer
## The hub (tech spec M3 section 6): one button, top-right, opens a full-screen panel with
## what the astronaut is wearing on the left and what the pack holds on the right. Tap a
## part for its card; EQUIP wears it, and whatever was in that slot goes back where the
## new part came from. Under the pack is the ship's store: a count for every kind of part
## in every colour. Packs are unloaded into it at the ship, and there its parts can be
## worn or fused (several of a kind and colour into one of the next colour; nothing fuses
## into legendary). Away from the ship it can only be looked at.
## No dragging. The world keeps running; Surface stops the astronaut's input while it is open.
## Keyboard Tab and gamepad Start open and close it; arrows or the d-pad step through the
## parts, and accept (Enter, gamepad A) equips.

signal toggled(open: bool)
## The player asked to put the selected part from the pack down on the ground.
signal drop_requested(item: Item)

const FONT_SIZE := 8
const MARGIN := 6.0
const BUTTON_MM := Vector2(11.0, 7.0)    # the hub button is at least this big
const SUIT_W := 168.0                    # width of the suit side
const SLOT := 22.0                       # a suit slot's frame
const CELL := Vector2(24.0, 27.0)        # a pack cell: icon, pips, a gap
const CARD_H := 62.0
const SHIP_CELL := Vector2(24.0, 11.0)   # a count in the ship's store
const SHIP_HEAD := 20.0                  # the row of pictograms over the counts
const MAN_SCALE := 4
## What a laser of each rarity adds, in the card's words. Ground is edged in the colour of
## the laser it needs, so the card names that colour.
const LASER_TEXT: PackedStringArray = ["", "CUTS GROUND EDGED IN GREEN", "CUTS GROUND EDGED IN BLUE", "CUTS GROUND EDGED IN PURPLE", "CUTS EVERYTHING"]
## Where each slot sits round the astronaut, as offsets from the middle of the suit side.
const SLOT_AT: Dictionary[StringName, Vector2] = {
	&"laser": Vector2(-62.0, -52.0), &"battery": Vector2(-62.0, -14.0), &"scanner": Vector2(-62.0, 24.0),
	&"jetpack": Vector2(62.0, -52.0), &"shield": Vector2(62.0, -14.0), &"pack": Vector2(62.0, 24.0),
	&"boots": Vector2(0.0, 62.0),
}

var player_id: int = 0
var is_open: bool = false

var _button := Button.new()
var _panel := Control.new()
var _equip := Button.new()
var _back := Button.new()
var _fuse := Button.new()
var _drop := Button.new()
## What to do next, shown here while it applies (and on the HUD for a moment when the game
## opens). One line of a quest list to come (Joey, 2026-11-26: "we could always have a
## quest hub that shares the info as well").
const NEXT_FIND := "FIND THE SHIP'S PARTS BURIED NEAR THE BASE\nMORE BARS: CLOSER.  PRESS SCAN TO SEE WHERE THEY ARE"
var _next := Label.new()
var _exit := Button.new()            # SAVE AND EXIT: back to the slot picker (Joey, 2026-11-26)
var _ship_card := Button.new()       # SHIP: the rebuilt ship's slots and gauges (the Constructor's screen, to look at)
var _sel_ship := Vector2i(-1, -1)    # (index into Item.TYPES, rarity) when a kind in the ship's store is selected
var _sel_worn: StringName = &""      # a slot's type when a worn part is selected
var _sel_pack: int = -1              # an index into the pack when a carried part is selected
var _tap_frame := -1                     # the frame of the last press on the panel: a touch also arrives as a click, and one tap is one press
var _empty: Dictionary[StringName, Texture2D] = {}
## The ship's store, a column a kind: the suit's seven, a gap, then the ship's modules.
var _kinds: Array[StringName] = Item.TYPES + Item.SHIP_TYPES
const STORE_GAP := 8.0


func _ready() -> void:
	layer = 16                                   # over the touch sticks and the scene switch, under the tuning panel
	if not InputMap.has_action(&"hub"):
		InputMap.add_action(&"hub")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_TAB
		InputMap.action_add_event(&"hub", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_START
		InputMap.action_add_event(&"hub", pad)
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	for b: Button in [_button, _equip, _back, _fuse, _drop, _ship_card, _exit]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
	_button.pressed.connect(toggle)
	_ship_card.text = "SHIP"
	_ship_card.pressed.connect(func() -> void:
		toggle()
		Events.ship_card_requested.emit())
	_panel.add_child(_ship_card)
	_exit.text = "SAVE AND\nEXIT"
	_exit.pressed.connect(func() -> void:
		Save.save_now()
		Save.leaving = true                          # the picker forgets this game once this scene is gone (Save.leave_game)
		get_tree().change_scene_to_file.call_deferred("res://ui/slot_picker.tscn"))
	_panel.add_child(_exit)
	_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_next.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_next.add_theme_constant_override(&"line_spacing", -2)
	_next.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_panel.add_child(_next)
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_equip.text = "EQUIP"
	_equip.pressed.connect(_on_equip)
	add_child(_button)
	_panel.add_child(_equip)
	_fuse.pressed.connect(_on_fuse)
	_panel.add_child(_fuse)
	_drop.text = "DROP"
	_drop.pressed.connect(_on_drop)
	_panel.add_child(_drop)
	_panel.add_child(_back)
	for type in _kinds:                          # an empty slot shows its pictogram faintly
		_empty[type] = ImageTexture.create_from_image(ItemIconBuilder.build_image(type, Game.t.color_dim, Game.t.color_dim, Game.t.color_bg))
	Events.item_collected.connect(func(_p: int, _i: Item) -> void: _refresh())
	Events.resources_stored.connect(func(_p: int) -> void: _refresh())
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_button.resized.connect(_layout)
	_refresh()
	_layout()


func _player() -> Astronaut:
	for p in Game.players:
		if p.player_id == player_id:
			return p
	return null


func toggle() -> void:
	is_open = not is_open
	_tap_frame = Engine.get_process_frames()      # the press that opened the screen is not also a press on it (DigMap._on_panel_input)
	_panel.visible = is_open
	_button.visible = not is_open
	Game.pointer_over_ui = is_open
	_sel_worn = &""
	_sel_pack = -1
	_sel_ship = Vector2i(-1, -1)
	_refresh()
	toggled.emit(is_open)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"hub"):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed(&"ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed(&"ui_accept"):
		_on_equip()
		get_viewport().set_input_as_handled()
	elif is_open and (event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down")):
		_step(1)
		get_viewport().set_input_as_handled()
	elif is_open and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up")):
		_step(-1)
		get_viewport().set_input_as_handled()


## Moves the selection through the worn parts, then the carried ones.
func _step(by: int) -> void:
	var p := _player()
	if p == null:
		return
	var worn: Array[StringName] = []
	for type in Item.TYPES:
		if p.suit.item(type) != null:
			worn.append(type)
	var held: Array[Vector2i] = []                # the kinds the ship holds any of
	for r in Rarity.COUNT:
		for ti in _kinds.size():
			if Game.ship_parts.count(Item.make(_kinds[ti], r)) > 0:
				held.append(Vector2i(ti, r))
	var carried := p.pack.items.size()
	var count := worn.size() + carried + held.size()
	if count == 0:
		return
	var at := -1 if by > 0 else 0
	if _sel_worn != &"":
		at = worn.find(_sel_worn)
	elif _sel_pack >= 0:
		at = worn.size() + _sel_pack
	elif _sel_ship.x >= 0:
		at = worn.size() + carried + held.find(_sel_ship)
	at = posmod(at + by, count)
	_sel_worn = worn[at] if at < worn.size() else &""
	_sel_pack = at - worn.size() if at >= worn.size() and at < worn.size() + carried else -1
	_sel_ship = held[at - worn.size() - carried] if at >= worn.size() + carried else Vector2i(-1, -1)
	_refresh()


func _selected() -> Item:
	var p := _player()
	if p == null:
		return null
	if _sel_worn != &"":
		return p.suit.item(_sel_worn)
	if _sel_pack >= 0 and _sel_pack < p.pack.items.size():
		return p.pack.items[_sel_pack]
	if _sel_ship.x >= 0:
		return Item.make(_kinds[_sel_ship.x], _sel_ship.y)
	return null


## The selected kind in the ship's store, if the player is at the ship and it holds one.
func _ship_part() -> Item:
	var p := _player()
	if p == null or _sel_ship.x < 0 or not p.at_ship:
		return null
	var item := Item.make(_kinds[_sel_ship.x], _sel_ship.y)
	return item if Game.ship_parts.count(item) > 0 else null


func _on_equip() -> void:
	var p := _player()
	var from_ship := _ship_part()
	if p != null and from_ship != null and Item.TYPES.has(from_ship.type) and Game.ship_parts.take(from_ship):
		var old := p.suit.equip(from_ship)       # what was worn goes into the ship's store
		if old != null:
			Game.ship_parts.add(old)
		p.refresh_stats()
		Save.request_save()
		_sel_ship = Vector2i(-1, -1)
		_sel_worn = from_ship.type
		_refresh()
		return
	if p == null or _sel_pack < 0 or _sel_pack >= p.pack.items.size():
		return
	var type := p.pack.items[_sel_pack].type
	if p.pack.equip(_sel_pack, p.suit):
		p.refresh_stats()
		Save.request_save()
		_sel_pack = -1
		_sel_worn = type                         # stay on the part, now worn
		_refresh()


## Puts the selected part from the pack on the ground (Joey, 2026-11-18: a full pack and a
## purple find, with nothing to do about it). Nothing is destroyed: it can be picked up again.
func _on_drop() -> void:
	var p := _player()
	if p == null or _sel_pack < 0 or _sel_pack >= p.pack.items.size():
		return
	var item := p.pack.items[_sel_pack]
	p.pack.items.remove_at(_sel_pack)
	_sel_pack = mini(_sel_pack, p.pack.items.size() - 1)
	drop_requested.emit(item)
	Save.request_save()
	_refresh()


func _on_fuse() -> void:
	var item := _ship_part()
	if item == null:
		return
	var made := Game.ship_parts.fuse(item, Game.t.fuse_costs())
	if made != null:
		Save.request_save()
		_sel_ship = Vector2i(_sel_ship.x, made.rarity)      # follow the new part
		_refresh()


func _refresh() -> void:
	var p := _player()
	_button.text = "PACK" if p == null or p.pack.items.is_empty() else "PACK %d" % p.pack.items.size()
	var from_ship := _ship_part()
	_equip.visible = ((_sel_pack >= 0 and _selected() != null) or from_ship != null) and Item.TYPES.has(_selected().type)     # a ship module is fitted at the ship, not worn
	_drop.visible = _sel_pack >= 0 and _selected() != null
	_ship_card.visible = not Game.standing().is_empty()
	_fuse.visible = from_ship != null and Game.ship_parts.can_fuse(from_ship, Game.t.fuse_costs())
	if _fuse.visible:
		_fuse.text = "FUSE %d" % PartStore.fuse_cost(from_ship, Game.t.fuse_costs())
	_layout()
	_panel.queue_redraw()


const NEXT_W := 124.0              # the room between SAVE AND EXIT and the card of the part chosen
## "NEXT: ..." while there is something to say; "" when not. Today one thing: the wreck's
## parts still in the ground.
func next_words() -> String:
	var st := Game.edits.sampler.structures
	if st.placements.size() < Structures.SECTIONS:   # a world with no crashed ship in it (space)
		return ""
	for i in range(1, Structures.SECTIONS):
		if Game.sections.stage(st.placements[i].id) < SectionState.DUG_OUT:
			return "NEXT: " + NEXT_FIND.replace("\n", ". ")
	return ""


func _layout() -> void:
	if not is_inside_tree():                         # (the space scene changes how the screen is drawn as it closes)
		return
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2(0.0, Game.safe_inset().y)
	if OS.has_feature("mobile"):
		inset.x = maxf(DisplayServer.window_get_size().x - DisplayServer.get_display_safe_area().end.x, 0.0) / Game.pixel_scale
	_button.custom_minimum_size = BUTTON_MM * Game.px_per_mm
	_button.size = Vector2.ZERO
	_button.position = Vector2(view.x - inset.x - 3.0 - _button.size.x, inset.y + 3.0)
	_back.custom_minimum_size = _button.custom_minimum_size
	_back.size = Vector2.ZERO
	_back.position = Vector2(view.x - inset.x - 3.0 - _back.size.x, inset.y + 3.0)
	_ship_card.custom_minimum_size = _button.custom_minimum_size
	_ship_card.size = Vector2.ZERO
	_ship_card.position = Vector2(_back.position.x - 3.0 - _ship_card.size.x, inset.y + 3.0)
	_exit.custom_minimum_size = _button.custom_minimum_size
	_exit.size = Vector2.ZERO
	_next.text = next_words()
	_next.visible = _next.text != ""
	_next.size = Vector2(NEXT_W, 60.0)
	_next.position = Vector2(Game.safe_inset().x + 3.0 + _exit.get_combined_minimum_size().x + 6.0, view.y - 3.0 - _next.size.y)
	_exit.position = Vector2(Game.safe_inset().x + 3.0, view.y - 3.0 - _exit.size.y)      # the bottom-left corner: out of the way of the pack's lines and of BACK
	_equip.custom_minimum_size = _button.custom_minimum_size
	_equip.size = Vector2.ZERO
	_fuse.custom_minimum_size = _button.custom_minimum_size
	_fuse.size = Vector2.ZERO
	_drop.custom_minimum_size = _button.custom_minimum_size
	_drop.size = Vector2.ZERO
	var buttons_x := view.x - inset.x - MARGIN - 4.0
	if _drop.visible:                            # EQUIP over DROP, for a part in the pack
		_equip.position = Vector2(buttons_x - _equip.size.x, view.y - MARGIN - CARD_H + 3.0)
		_drop.position = Vector2(buttons_x - _drop.size.x, view.y - MARGIN - 3.0 - _drop.size.y)
	elif _fuse.visible:                          # EQUIP over FUSE, for a kind in the ship's store
		_equip.position = Vector2(buttons_x - _equip.size.x, view.y - MARGIN - CARD_H + 3.0)
		_fuse.position = Vector2(buttons_x - _fuse.size.x, view.y - MARGIN - 3.0 - _fuse.size.y)
	else:
		_equip.position = Vector2(buttons_x - _equip.size.x, view.y - MARGIN - CARD_H * 0.5 - _equip.size.y * 0.5)
	_panel.queue_redraw()


## Top-left of the suit side, and of the pack grid.
func _suit_middle() -> Vector2:
	var view := get_viewport().get_visible_rect().size
	return Vector2(Game.safe_inset().x + MARGIN + SUIT_W * 0.5, (view.y - CARD_H) * 0.5 + 4.0)


func _grid_at() -> Vector2:
	return Vector2(Game.safe_inset().x + MARGIN + SUIT_W + 10.0, Game.safe_inset().y + 34.0)


func _grid_columns() -> int:
	var view := get_viewport().get_visible_rect().size
	return maxi(1, floori((view.x - MARGIN - _grid_at().x) / CELL.x))


func _slot_rect(type: StringName) -> Rect2:
	return Rect2(_suit_middle() + SLOT_AT[type] - Vector2(SLOT, SLOT) * 0.5, Vector2(SLOT, SLOT))


func _cell_rect(index: int) -> Rect2:
	var cols := _grid_columns()
	return Rect2(_grid_at() + Vector2(index % cols, index / cols) * CELL, CELL - Vector2(2.0, 2.0))


## Top-left of the ship's store: under the pack's cells.
func _ship_at() -> Vector2:
	var p := _player()
	var shown := 12 if p == null else maxi(p.pack.slots, p.pack.items.size())
	var rows := ceili(shown / float(_grid_columns()))
	return _grid_at() + Vector2(0.0, rows * CELL.y + 9.0)


func _ship_rect(type_index: int, rarity: int) -> Rect2:
	var gap := STORE_GAP if type_index >= Item.TYPES.size() else 0.0
	return Rect2(_ship_at() + Vector2(type_index * SHIP_CELL.x + gap, SHIP_HEAD + rarity * SHIP_CELL.y), SHIP_CELL)


func _on_panel_input(event: InputEvent) -> void:
	var press := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press = true
		at = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		press = true
		at = (event as InputEventScreenTouch).position
	var p := _player()
	if not press or p == null or Engine.get_process_frames() == _tap_frame:
		return
	_tap_frame = Engine.get_process_frames()
	for type in Item.TYPES:
		if _slot_rect(type).grow(3.0).has_point(at) and p.suit.item(type) != null:
			_sel_worn = type
			_sel_pack = -1
			_sel_ship = Vector2i(-1, -1)
			_refresh()
			return
	for i in p.pack.items.size():
		if _cell_rect(i).has_point(at):
			_sel_pack = i
			_sel_worn = &""
			_sel_ship = Vector2i(-1, -1)
			_refresh()
			return
	for ti in _kinds.size():
		for r in Rarity.COUNT:
			if _ship_rect(ti, r).has_point(at) and Game.ship_parts.count(Item.make(_kinds[ti], r)) > 0:
				_sel_ship = Vector2i(ti, r)
				_sel_worn = &""
				_sel_pack = -1
				_refresh()
				return


func _draw_panel() -> void:
	var t := Game.t
	var view := get_viewport().get_visible_rect().size
	var font := ThemeDB.fallback_font
	var p := _player()
	_panel.draw_rect(Rect2(Vector2.ZERO, view), Color(t.color_bg, 0.94))
	if p == null:
		return
	var left := Game.safe_inset().x + MARGIN
	var top := Game.safe_inset().y + MARGIN
	# --- the suit
	_panel.draw_string(font, Vector2(left, top + 7.0), "SUIT", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	var mid := _suit_middle()
	var man := ArtProvider.astronaut(p.look)
	var frame := Vector2(man.get_width() / float(AstronautSpriteBuilder.FRAME_COUNT), man.get_height())
	_panel.draw_texture_rect_region(man, Rect2(mid - frame * MAN_SCALE * 0.5, frame * MAN_SCALE), Rect2(Vector2.ZERO, frame))
	for type in Item.TYPES:
		var r := _slot_rect(type)
		var worn := p.suit.item(type)
		var icon_at := r.position + (r.size - Vector2(ItemIconBuilder.SIZE, ItemIconBuilder.SIZE)) * 0.5
		_panel.draw_texture(_empty[type] if worn == null else ArtProvider.item_icon(worn), icon_at)
		if worn != null:
			_pips(Vector2(icon_at.x + 2.0, r.end.y + 1.0), worn.rarity)
		if type == _sel_worn:
			_panel.draw_rect(r.grow(2.0), t.color_astronaut, false, 1.0)
		var name := Game.component_defs[type].title
		var name_w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
		_panel.draw_string(font, Vector2(r.get_center().x - name_w * 0.5, r.position.y - 3.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_dim.lightened(0.3))
	# --- the pack
	var grid := _grid_at()
	_panel.draw_string(font, Vector2(grid.x, top + 7.0), "PACK  %d / %d" % [p.pack.items.size(), p.pack.slots], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	var x := grid.x
	for kind in Pack.RESOURCES:                  # what is carried, and what the ship holds
		_panel.draw_texture(ArtProvider.resource_icon(kind), Vector2(x, top + 11.0))
		var text := "%s %d  (SHIP %d)" % [String(kind).to_upper(), p.pack.resource(kind), Game.stored.get(kind, 0)]      # by name as well: which is which
		_panel.draw_string(font, Vector2(x + 12.0, top + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
		x += 20.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	for i in maxi(p.pack.slots, p.pack.items.size()):
		var r := _cell_rect(i)
		var frame_r := Rect2(r.position, Vector2(ItemIconBuilder.SIZE + 2.0, ItemIconBuilder.SIZE + 2.0))
		if i < p.pack.items.size():
			var item := p.pack.items[i]
			_panel.draw_texture(ArtProvider.item_icon(item), r.position + Vector2.ONE)
			_pips(r.position + Vector2(3.0, ItemIconBuilder.SIZE + 3.0), item.rarity)
			if i == _sel_pack:
				_panel.draw_rect(frame_r.grow(1.0), t.color_astronaut, false, 1.0)
		elif i < p.pack.slots:
			_panel.draw_rect(Rect2(r.position + Vector2(8.0, 8.0), Vector2(4.0, 4.0)), t.color_dim, false, 1.0)
	# --- the ship's store: a pictogram for each kind, then a count in each colour
	var ship := _ship_at()
	_panel.draw_string(font, Vector2(ship.x, ship.y - 2.0), "IN THE SHIP  %d" % Game.ship_parts.total() + ("" if p.at_ship else "   (GO TO THE SHIP TO USE THESE)"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	for ti in _kinds.size():
		_panel.draw_texture(_empty[_kinds[ti]], Vector2(_ship_rect(ti, 0).position.x + 3.0, ship.y + 1.0))
		for r in Rarity.COUNT:
			var cell := _ship_rect(ti, r)
			var n := Game.ship_parts.count(Item.make(_kinds[ti], r))
			var rc := Rarity.color(t, r)
			if n == 0:
				_panel.draw_rect(Rect2(cell.get_center() - Vector2.ONE, Vector2(2.0, 2.0)), Color(rc, 0.3))
			else:
				var label := str(n)
				var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
				_panel.draw_string(font, Vector2(cell.get_center().x - w * 0.5, cell.end.y - 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, rc)
			if Vector2i(ti, r) == _sel_ship:
				_panel.draw_rect(cell.grow(-0.5), t.color_astronaut, false, 1.0)
	# --- the card
	var card := Rect2(grid.x, view.y - MARGIN - CARD_H, view.x - MARGIN - grid.x, CARD_H)
	_panel.draw_rect(card, t.color_dim, false, 1.0)
	var item := _selected()
	if item == null:
		var hint := "TAP A PART" if not p.pack.items.is_empty() else "NOTHING YET: LOOK FOR A GLINT IN THE GROUND"
		_panel.draw_string(font, card.position + Vector2(8.0, CARD_H * 0.5 + 3.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_dim.lightened(0.3))
		return
	var def := Game.component_defs[item.type]
	var c := Rarity.color(t, item.rarity)
	var big := Vector2(ItemIconBuilder.SIZE, ItemIconBuilder.SIZE) * 2.0
	_panel.draw_texture_rect(ArtProvider.item_icon(item), Rect2(card.position + Vector2(8.0, (CARD_H - big.y) * 0.5 - 2.0), big), false)
	for i in Rarity.pips(item.rarity):
		_panel.draw_rect(Rect2(card.position.x + 12.0 + i * 6.0, card.position.y + (CARD_H + big.y) * 0.5 + 1.0, 4.0, 4.0), c)
	var tx := card.position.x + big.x + 18.0
	_panel.draw_string(font, Vector2(tx, card.position.y + 14.0), "%s %s" % [Rarity.NAMES[item.rarity], def.title], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, c)
	_panel.draw_string(font, Vector2(tx, card.position.y + 24.0), def.effect_text(item.rarity), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
	var line_y := 34.0
	var more := LASER_TEXT[item.rarity] if item.type == &"laser" else ""
	if more != "":
		_panel.draw_string(font, Vector2(tx, card.position.y + line_y), more, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
		line_y += 10.0
	if Rarity.has_perk(item.rarity) and def.perk_text != "":     # purple and orange: the slot's perk, in the part's colour (ship modules have none)
		_panel.draw_string(font, Vector2(tx, card.position.y + line_y), "PERK: " + def.perk_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, c)
	if _sel_worn != &"":
		_panel.draw_string(font, Vector2(tx, card.position.y + 57.0), "WORN", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
	elif _sel_ship.x >= 0:
		# How fusing stands for this kind: what it costs and what it makes, or that this is as far as it goes.
		var have := Game.ship_parts.count(item)
		var cost := PartStore.fuse_cost(item, t.fuse_costs())
		var line := "%d IN THE SHIP" % have
		if cost > 0:
			line += ".  %d FUSE INTO 1 %s" % [cost, Rarity.NAMES[item.rarity + 1]]
		elif item.rarity < Rarity.LEGENDARY:
			line += ".  LEGENDARY CANNOT BE MADE, ONLY FOUND"
		_panel.draw_string(font, Vector2(tx, card.position.y + 57.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)


func _pips(at: Vector2, rarity: int) -> void:
	var c := Rarity.color(Game.t, rarity)
	for i in Rarity.pips(rarity):
		_panel.draw_rect(Rect2(at.x + i * 3.0, at.y, 2.0, 2.0), c)
