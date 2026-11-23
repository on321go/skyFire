extends Control
## The game's first scene (tech spec M5 section 9): three save slots as three cards. A tap
## on a card plays it: the save in it, or a NEW GAME on a planet of its own (a random
## seed). DELETE under a card with a save in it, held for HOLD_S, empties it. Keys 1 to 3
## choose as well, and `-- --slot=N` on the command line opens slot N at once. With saves off (headless runs: tools/check.sh) there is nothing to
## choose: the digging game opens at once, unsaved, on seed 1.
##
## A slot is opened once in a run of the game (Save.open_slot): to play another, the game
## is closed and opened again.

const GAME := "res://surface/surface.tscn"
const CARD := Vector2(132.0, 132.0)
const GAP := 12.0
const TOP := 58.0
const HOLD_S := 1.5
const TITLE_FONT := 16
const FONT := 8

var _cards: Array[Button] = []
var _deletes: Array[Button] = []
var _pictures: Array[TextureRect] = []
var _texts: Array[Label] = []     # each card's words, under its astronaut
var _held := -1                   # the slot whose DELETE is held down
var _held_s := 0.0
var _opening := false
## Until milestone 5's world replaces today's (tech spec M5 section 10 and step 23): a
## button to play on it, in slots of its own, so no save of today's world is touched.
const NEW_PLANET := "home5"
const NEW_ROOT := "user://slots_home5"
var _try: Button
var _old_root := ""


func _ready() -> void:
	if not Game.saves_enabled:
		get_tree().change_scene_to_file.call_deferred(GAME)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for n in Save.SLOTS:
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(card)
		card.pressed.connect(_pressed_card.bind(n))
		add_child(card)
		_cards.append(card)
		var picture := TextureRect.new()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		card.add_child(picture)
		_pictures.append(picture)
		var words := Label.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_theme_font_size_override(&"font_size", FONT)
		words.add_theme_color_override(&"font_color", Game.t.color_astronaut)
		card.add_child(words)
		_texts.append(words)
		var delete := Button.new()
		delete.focus_mode = Control.FOCUS_NONE
		SceneSwitch.dress(delete)
		delete.text = "HOLD TO DELETE"
		delete.button_down.connect(func() -> void:
			_held = n
			_held_s = 0.0)
		delete.button_up.connect(func() -> void: _held = -1)
		add_child(delete)
		_deletes.append(delete)
	_try = Button.new()
	_try.focus_mode = Control.FOCUS_NONE
	SceneSwitch.dress(_try)
	_try.pressed.connect(_pressed_try)
	add_child(_try)
	_old_root = Save.root
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	refresh()
	if "--new-planet" in OS.get_cmdline_user_args():     # `-- --new-planet --slot=2`: as TRY THE NEW PLANET pressed first
		toggle_new_planet()
	for arg in OS.get_cmdline_user_args():           # `-- --slot=2`: straight into that slot, without the picker (for running the game from a shell)
		if arg.begins_with("--slot="):
			open(clampi(arg.get_slice("=", 1).to_int() - 1, 0, Save.SLOTS - 1))


## A press is answered on the screen before the work begins: making a planet's world, to
## know whether a save is of it, takes a moment in which nothing can be drawn (Joey,
## 2026-11-23: "When I press the try new planet button the game froze").
var _busy := false
func _pressed_try() -> void:
	if _opening or _busy:
		return
	_busy = true
	_try.text = "ONE MOMENT..."
	await get_tree().process_frame
	await get_tree().process_frame
	_busy = false
	toggle_new_planet()


func _pressed_card(n: int) -> void:
	if _opening or _busy:
		return
	_busy = true
	_texts[n].text = "OPENING..."
	await get_tree().process_frame
	await get_tree().process_frame
	_busy = false
	open(n)


## Plays slot `n`.
func open(n: int) -> void:
	if _opening:
		return
	_opening = true
	Save.open_slot(n)
	get_tree().change_scene_to_file.call_deferred(GAME)


## TRY THE NEW PLANET: the three slots become that planet's own, and back.
func toggle_new_planet() -> void:
	if _opening:
		return
	var on := String(Game.planet.id) != NEW_PLANET
	Game.use_planet(NEW_PLANET if on else "home")
	Save.root = NEW_ROOT if on else _old_root
	refresh()


## What each card says, from what is in its slot now.
func refresh() -> void:
	_try.text = "BACK TO TODAY'S PLANET" if String(Game.planet.id) == NEW_PLANET else "TRY THE NEW PLANET"
	for n in Save.SLOTS:
		var s := Save.slot_summary(n)
		var used := not bool(s["empty"]) and not bool(s.get("stale", false))
		var look := int(s["look"]) if used else Save.NEW_LOOKS[n % Save.NEW_LOOKS.size()]
		var frame := AtlasTexture.new()
		frame.atlas = ArtProvider.astronaut(look)
		frame.region = Rect2(Vector2.ZERO, Vector2(AstronautSpriteBuilder.FRAME))
		_pictures[n].texture = frame
		_texts[n].text = card_text(n, s)
		_deletes[n].visible = not bool(s["empty"])
	_layout()


## A card's words: the slot, and for a save its planet, how long it has been played, how
## many ships stand, and where the player is.
static func card_text(n: int, s: Dictionary) -> String:
	var head := "SLOT %d\n" % (n + 1)
	if bool(s["empty"]):
		return head + "\nNEW GAME"
	if bool(s.get("stale", false)):
		return head + "A SAVE FROM AN\nOLDER WORLD\nNEW GAME"
	var minutes := int(float(s["played_s"]) / 60.0)
	var played := "%d MIN" % minutes if minutes < 60 else "%d H %d MIN" % [minutes / 60, minutes % 60]
	var ships := int(s["ships"])
	return head + "PLANET %d\nPLAYED %s\n%s\n%s" % [int(s["seed"]), played, "NO SHIP YET" if ships == 0 else ("1 SHIP" if ships == 1 else "%d SHIPS" % ships), Zones.title(int(s["zone"]))]


func _layout() -> void:
	if _cards.is_empty():
		return
	var view := get_viewport().get_visible_rect().size
	var wide := Save.SLOTS * CARD.x + (Save.SLOTS - 1) * GAP
	for n in Save.SLOTS:
		var at := Vector2((view.x - wide) * 0.5 + n * (CARD.x + GAP), TOP)
		_cards[n].position = at
		_cards[n].size = CARD
		var frame := Vector2(AstronautSpriteBuilder.FRAME) * 2.0
		_pictures[n].position = Vector2((CARD.x - frame.x) * 0.5, 8.0)
		_pictures[n].size = frame
		_texts[n].position = Vector2(0.0, 8.0 + frame.y + 6.0)
		_texts[n].size = Vector2(CARD.x, CARD.y - _texts[n].position.y)
		_deletes[n].custom_minimum_size = Hub.BUTTON_MM * Game.px_per_mm
		_deletes[n].size = Vector2.ZERO
		_deletes[n].position = Vector2(at.x + (CARD.x - _deletes[n].size.x) * 0.5, at.y + CARD.y + 6.0)
	_try.custom_minimum_size = Hub.BUTTON_MM * Game.px_per_mm
	_try.size = Vector2.ZERO
	_try.position = Vector2(view.x - _try.size.x - 6.0, view.y - _try.size.y - 6.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _held < 0:
		return
	_held_s += delta
	queue_redraw()
	if _held_s >= HOLD_S:
		Save.delete_slot(_held)
		_held = -1
		refresh()


func _draw() -> void:
	var t := Game.t
	var view := get_viewport().get_visible_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), t.color_bg)
	var font := ThemeDB.fallback_font
	var title := "SKY-FIRE"
	draw_string(font, Vector2((view.x - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TITLE_FONT).x) * 0.5, 30.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TITLE_FONT, t.color_astronaut)
	var line := "CHOOSE A GAME" if String(Game.planet.id) != NEW_PLANET else "THE NEW PLANET: SIX ZONES, THREE TIMES ROUND. ITS OWN SAVES"
	draw_string(font, Vector2((view.x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT).x) * 0.5, 46.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT, t.color_line)
	if _held >= 0:                                   # the hold filling up along the button's foot
		var b := _deletes[_held]
		draw_rect(Rect2(b.position + Vector2(0.0, b.size.y + 2.0), Vector2(b.size.x * clampf(_held_s / HOLD_S, 0.0, 1.0), 2.0)), t.color_astronaut)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + Save.SLOTS:
		open(key.physical_keycode - KEY_1)
