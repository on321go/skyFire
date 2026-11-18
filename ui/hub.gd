class_name Hub extends CanvasLayer
## The hub (tech spec M3 section 6): one button, top-right, opens a full-screen panel with
## what the astronaut is wearing on the left and what the pack holds on the right. Tap a
## part for its card; EQUIP wears it, and whatever was in that slot goes back to the pack.
## No dragging. The world keeps running; Surface stops the astronaut's input while it is open.
## Keyboard Tab and gamepad Start open and close it; arrows or the d-pad step through the
## parts, and accept (Enter, gamepad A) equips.

signal toggled(open: bool)

const FONT_SIZE := 8
const MARGIN := 6.0
const BUTTON_MM := Vector2(11.0, 7.0)    # the hub button is at least this big
const SUIT_W := 168.0                    # width of the suit side
const SLOT := 22.0                       # a suit slot's frame
const CELL := Vector2(24.0, 27.0)        # a pack cell: icon, pips, a gap
const CARD_H := 62.0
const MAN_SCALE := 4
const TIER_TEXT: PackedStringArray = ["", "", "CUTS HARD ROCK", "CUTS HARD ROCK AND CRYSTAL", "CUTS HARD ROCK AND CRYSTAL"]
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
var _sel_worn: StringName = &""      # a slot's type when a worn part is selected
var _sel_pack: int = -1              # an index into the pack when a carried part is selected
var _empty: Dictionary[StringName, Texture2D] = {}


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
	for b: Button in [_button, _equip, _back]:
		b.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(b)
	_button.pressed.connect(toggle)
	_back.text = "BACK"
	_back.pressed.connect(toggle)
	_equip.text = "EQUIP"
	_equip.pressed.connect(_on_equip)
	add_child(_button)
	_panel.add_child(_equip)
	_panel.add_child(_back)
	for type in Item.TYPES:                      # an empty slot shows its pictogram faintly
		_empty[type] = ImageTexture.create_from_image(ItemIconBuilder.build_image(type, Game.t.color_dim, Game.t.color_dim, Game.t.color_bg))
	Events.item_collected.connect(func(_p: int, _i: Item) -> void: _refresh())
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
	_panel.visible = is_open
	_button.visible = not is_open
	Game.pointer_over_ui = is_open
	_sel_worn = &""
	_sel_pack = -1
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
	var count := worn.size() + p.pack.items.size()
	if count == 0:
		return
	var at := -1 if by > 0 else 0
	if _sel_worn != &"":
		at = worn.find(_sel_worn)
	elif _sel_pack >= 0:
		at = worn.size() + _sel_pack
	at = posmod(at + by, count)
	_sel_worn = worn[at] if at < worn.size() else &""
	_sel_pack = -1 if at < worn.size() else at - worn.size()
	_refresh()


func _selected() -> Item:
	var p := _player()
	if p == null:
		return null
	if _sel_worn != &"":
		return p.suit.item(_sel_worn)
	if _sel_pack >= 0 and _sel_pack < p.pack.items.size():
		return p.pack.items[_sel_pack]
	return null


func _on_equip() -> void:
	var p := _player()
	if p == null or _sel_pack < 0 or _sel_pack >= p.pack.items.size():
		return
	var type := p.pack.items[_sel_pack].type
	if p.pack.equip(_sel_pack, p.suit):
		p.refresh_stats()
		Save.request_save()
		_sel_pack = -1
		_sel_worn = type                         # stay on the part, now worn
		_refresh()


func _refresh() -> void:
	var p := _player()
	_button.text = "PACK" if p == null or p.pack.items.is_empty() else "PACK %d" % p.pack.items.size()
	_equip.visible = _sel_pack >= 0 and _selected() != null
	_panel.queue_redraw()


func _layout() -> void:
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
	_equip.custom_minimum_size = _button.custom_minimum_size
	_equip.size = Vector2.ZERO
	_equip.position = Vector2(view.x - inset.x - MARGIN - 4.0 - _equip.size.x, view.y - MARGIN - CARD_H * 0.5 - _equip.size.y * 0.5)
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
	if not press or p == null:
		return
	for type in Item.TYPES:
		if _slot_rect(type).grow(3.0).has_point(at) and p.suit.item(type) != null:
			_sel_worn = type
			_sel_pack = -1
			_refresh()
			return
	for i in p.pack.items.size():
		if _cell_rect(i).has_point(at):
			_sel_pack = i
			_sel_worn = &""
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
		_panel.draw_texture(ArtProvider.resource_icon(kind), Vector2(x, top + 13.0))
		var text := "%d  (SHIP %d)" % [p.pack.resource(kind), Game.stored.get(kind, 0)]
		_panel.draw_string(font, Vector2(x + 8.0, top + 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)
		x += 16.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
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
	_panel.draw_string(font, Vector2(tx, card.position.y + 27.0), def.effect_text(item.rarity), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
	var more := TIER_TEXT[SuitStats.LASER_TIER[item.rarity]] if item.type == &"laser" else ""
	if more != "":
		_panel.draw_string(font, Vector2(tx, card.position.y + 38.0), more, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_astronaut)
	if _sel_worn != &"":
		_panel.draw_string(font, Vector2(tx, card.position.y + 51.0), "WORN", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_line)


func _pips(at: Vector2, rarity: int) -> void:
	var c := Rarity.color(Game.t, rarity)
	for i in Rarity.pips(rarity):
		_panel.draw_rect(Rect2(at.x + i * 3.0, at.y, 2.0, 2.0), c)
