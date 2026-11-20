extends CanvasLayer
## The tuning panel (tech spec section 8): every Tunables number as a slider and every
## switch as a checkbox, applied live, for sitting with the testers. In the launch toy the
## same panel edits the flight numbers (FlightDef) instead: see `target`.
##   Open or close: the `debug_panel` action (F3, T, gamepad Select) or a three-finger tap.
##   Save:     writes what differs from the project's defaults to OVERRIDE_PATH; Game loads
##             it at start-up.
##   Reset:    back to the project's defaults, and forgets the saved changes.
##   New game: wipes the save slot and restarts the scene.
##   Give parts (the digging game only): a tester's short cut. Every buried ship part is
##          put in the fabricator as if dug out and lifted, the ship's store gets
##          resources, and a few ship modules go in with them.
## The game keeps running behind it. A number shown in white differs from its default.
## In the digging game a second row of buttons chooses what is being edited: TUNING (the
## game's Tunables), LOOT (the LootTable: how often the ground holds a suit part and how
## rare it is) or MODULES (the same for ship modules); each saved to its own file. Save and Reset act on the page that is showing.
## Colours are not listed. A few values are only read when the scene starts
## (astronaut_look, spawn_offset): use New game after changing them.

const OVERRIDE_PATH := "user://tunables_override.json"

## What the panel edits, the untouched copy it compares with and resets to, and the file
## Save writes. Left alone, it is the digging game's Tunables. The launch toy points it at
## its FlightDef before the panel is ready.
var target: Resource
var defaults: Resource
var override_path := OVERRIDE_PATH
## The third button. False: "New game" wipes the save slot and restarts the scene. True:
## "Restart" only restarts the scene (for values that are read when it starts).
var restart_only: bool = false
## The things this panel can edit, when there is more than one: { title, target, defaults,
## path }. Filled in _ready for the digging game; a panel handed its `target` has one page.
var pages: Array[Dictionary] = []
const WIDTH_FRACTION := 0.5
const FONT_SIZE := 8

var _root: PanelContainer
var _sliders: Dictionary[String, Range] = {}
var _checks: Dictionary[String, CheckBox] = {}
var _values: Dictionary[String, Label] = {}
var _touches: Dictionary[int, bool] = {}
var _rows: VBoxContainer
var _tabs: Array[Button] = []


func _ready() -> void:
	layer = 20
	visible = false
	if target == null:
		target = Game.t
		defaults = Game.t_defaults
		pages = [
			{"title": "Tuning", "target": Game.t, "defaults": Game.t_defaults, "path": OVERRIDE_PATH},
			{"title": "Loot", "target": Game.loot_table, "defaults": Game.loot_table_defaults, "path": Game.LOOT_OVERRIDE_PATH},
			{"title": "Modules", "target": Game.module_table, "defaults": Game.module_table_defaults, "path": Game.MODULE_OVERRIDE_PATH}]
	_build()
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_panel"):
		_toggle()
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_touches[touch.index] = true
			if _touches.size() == 3:
				_toggle()
		else:
			_touches.erase(touch.index)


func _process(_delta: float) -> void:
	# Clicks on the panel must not also fire the laser (LocalInputSource reads the mouse itself).
	Game.pointer_over_ui = visible and _root.get_global_rect().has_point(_root.get_global_mouse_position())


func _toggle() -> void:
	visible = not visible
	if visible:
		_refresh()


func _layout() -> void:
	if not is_inside_tree():
		return                                   # a size change while the scene is being restarted
	var view := get_viewport().get_visible_rect().size
	var inset := Game.safe_inset()
	_root.position = inset
	_root.size = Vector2(view.x * WIDTH_FRACTION - inset.x, view.y - inset.y)


func _build() -> void:
	var t := Game.t
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	_root = PanelContainer.new()
	_root.theme = theme
	var back := StyleBoxFlat.new()
	back.bg_color = Color(t.color_bg, 0.9)
	back.border_color = t.color_line
	back.set_border_width_all(1)
	back.set_content_margin_all(3.0)
	_root.add_theme_stylebox_override(&"panel", back)
	add_child(_root)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	_root.add_child(column)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	var row: Array = [["Save", _on_save], ["Reset", _on_reset], ["Restart" if restart_only else "New game", _on_new_game], ["Close", _toggle]]
	if not restart_only:                         # the digging game: a tester's short cut to the fabricator (Joey, 2026-11-20)
		row.insert(3, ["Give parts", _on_give_parts])
	for b: Array in row:
		var button := Button.new()
		button.text = b[0]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(b[1])
		buttons.add_child(button)
	if pages.size() > 1:                         # what is being edited
		var tabs := HBoxContainer.new()
		column.add_child(tabs)
		for i in pages.size():
			var tab := Button.new()
			tab.text = pages[i]["title"]
			tab.toggle_mode = true
			tab.button_pressed = i == 0
			tab.focus_mode = Control.FOCUS_NONE
			tab.pressed.connect(show_page.bind(i))
			tabs.add_child(tab)
			_tabs.append(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 0)
	scroll.add_child(rows)
	_rows = rows
	_build_rows()


## Shows another of `pages`: its numbers replace the rows.
func show_page(i: int) -> void:
	target = pages[i]["target"]
	defaults = pages[i]["defaults"]
	override_path = pages[i]["path"]
	for n in _tabs.size():
		_tabs[n].set_pressed_no_signal(n == i)
	_build_rows()
	_refresh()


## A row for every number and switch of `target`, under its group's heading.
func _build_rows() -> void:
	var t := Game.t
	var rows := _rows
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	_sliders.clear()
	_checks.clear()
	_values.clear()
	var group := ""
	for p in TunableOverrides.props(target):
		var name: String = p["name"]
		if p["group"] != group:
			group = p["group"]
			var head := Label.new()
			head.text = group.to_upper()
			head.add_theme_color_override(&"font_color", t.color_line)
			rows.add_child(head)
		if p["type"] == TYPE_BOOL:
			var check := CheckBox.new()
			check.text = name
			check.focus_mode = Control.FOCUS_NONE
			check.toggled.connect(_on_changed.bind(name, group))
			rows.add_child(check)
			_checks[name] = check
			continue
		var row := HBoxContainer.new()
		rows.add_child(row)
		var label := Label.new()
		label.text = name
		label.custom_minimum_size.x = 96.0
		label.clip_text = true
		row.add_child(label)
		var slider := HSlider.new()
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		if p.get("entry", false):                # one weight of a mix: 0 is allowed, and a 0 can be raised
			slider.step = 1.0
			slider.max_value = 100.0
		else:
			_set_range(slider, TunableOverrides.value(defaults, name), p["type"] == TYPE_INT)
		slider.value_changed.connect(_on_changed.bind(name, group))
		row.add_child(slider)
		_sliders[name] = slider
		var value := Label.new()
		value.custom_minimum_size.x = 34.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_values[name] = value


## A slider range guessed from the default: zero to three times it, in steps of about a
## hundredth of it. Whole numbers that are at least 1 by default cannot go to zero (several
## are tick counts the code divides by).
func _set_range(slider: Range, default: float, whole: bool) -> void:
	if whole:
		slider.step = 1.0
		slider.min_value = 1.0 if default >= 1.0 else 0.0
		slider.max_value = maxf(default * 3.0, 4.0)
		return
	var size := absf(default)
	slider.step = 0.01 if size == 0.0 else pow(10.0, floorf(log(size) / log(10.0)) - 2.0)
	if default > 0.0:
		slider.min_value = 0.0
		slider.max_value = default * 3.0
	elif default < 0.0:
		slider.min_value = default * 4.0
		slider.max_value = size
	else:
		slider.min_value = 0.0
		slider.max_value = 1.0


## Controls from the current values, without firing their change signals.
func _refresh() -> void:
	for name: String in _sliders:
		_sliders[name].set_value_no_signal(TunableOverrides.value(target, name))
		_show_value(name)
	for name: String in _checks:
		_checks[name].set_pressed_no_signal(target.get(name))


func _show_value(name: String) -> void:
	var v: Variant = TunableOverrides.value(target, name)
	var label := _values[name]
	label.text = str(v) if v is int else String.num(v, 3)
	label.add_theme_color_override(&"font_color", Game.t.color_astronaut if v != TunableOverrides.value(defaults, name) else Game.t.color_line)


func _on_changed(value: Variant, name: String, group: String) -> void:
	var is_whole := typeof(TunableOverrides.value(target, name)) == TYPE_INT
	TunableOverrides.put(target, name, roundi(value) if is_whole else value)
	if _values.has(name):
		_show_value(name)
	if group == "Touch" or group == "Camera and scaling":      # these are laid out, not read every tick
		Game.apply_scale()
		Game.scale_changed.emit()


func _on_save() -> void:
	var err := TunableOverrides.write(override_path, TunableOverrides.diff(target, defaults))
	if err != OK:
		push_error("[tuning] could not write %s: %s" % [override_path, error_string(err)])


func _on_reset() -> void:
	TunableOverrides.copy(target, defaults)
	TunableOverrides.write(override_path, {})
	_refresh()
	Game.apply_scale()
	Game.scale_changed.emit()


## A tester's short cut (Drones.debug_give_parts): the ship's buried parts are in the
## fabricator, with resources and a few modules, without digging for any of it.
func _on_give_parts() -> void:
	var drones := get_tree().current_scene.get_node_or_null(^"Drones") as Drones if get_tree().current_scene != null else null
	if drones != null:
		drones.debug_give_parts()
	_toggle()


func _on_new_game() -> void:
	if not restart_only:
		Save.wipe()
	get_tree().reload_current_scene()
