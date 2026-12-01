extends CanvasLayer
## HUD (tech spec section 8): one energy bar top-left; under it the count of ship parts dug
## out with the detector's signal bars beside it, and, next to a part that still needs
## digging, its name and how far along it is; then what the pack holds of each resource
## (tech spec M3 section 6); the seed in debug builds.
## Follows one player id; listens to Events and never polls the astronaut.

const BAR_SIZE := Vector2(64.0, 9.0)        # the energy bar: it was 48 x 6 with no word and no number, and hard to find (Joey, 2026-11-26)
const BAR_AT := Vector2(34.0, 0.0)          # from the HUD's top-left: after the word ENERGY
const ROW := 5.0                            # how much lower the rows under the bar stand than they did under the small one
const MARGIN := 4.0

var player_id: int = 0
## In space (the astronaut out of his ship; M6 step 10): the energy bar, the pack's line
## and what was just found, and nothing of the crashed ship's parts. Set before it is ready.
var in_space: bool = false
var drop: float = 0.0           # px lower than the screen's top corner: the space scene's own lines stand there

const SIGNAL_BARS := 5          # must match Salvage.SIGNAL_BARS
const SIGNAL_AT := Vector2(70.0, 3.0)    # from the top-left of the parts line: just right of "SHIP PARTS 0/3"
const PARTS_FLASH_S := 2.0      # the count turns white this long after a part is dug out

var _fraction: float = 1.0
var _energy: float = 0.0        # the number beside the bar
var _hint: Label                # what to do, while the wreck's parts are still in the ground (Joey, 2026-11-26: "so my kids can tell what to do without help")
const HINT_S := 20.0            # shown this long after the game opens, then gone: always there it was "distracting" (Joey, the same day); the PACK screen keeps it (Hub.next_words)
var _hint_s := HINT_S
var _flash: Tween
var _done: int = 0
var _total: int = 0
var _bars: int = 0              # detector signal, 0 to SIGNAL_BARS; -1 hides it (no parts left)
var _beside := ""               # "NOSE 45%" while next to a part that is not dug out yet
const NOTE_S := 6.0             # how long DRONES ONLINE shows
var _note := ""                 # a line of news shown where the progress goes, when there is none
var _note_tween: Tween

const PACK_AT := Vector2(0.0, 23.0)      # from the top-left of the energy bar: under the two parts lines
const PACK_STEP := 31.0         # px from one resource's icon to the next
const PACK_FLASH_S := 0.6       # a count shows white this long after it goes up
const PACK_FULL_S := 2.0        # how long PACK FULL shows
const STORED_S := 4.0           # how long the ship's totals show after unloading into it
var _stored_s: float = 0.0
var _taken_s: float = 0.0          # TAKEN! shows this long after a Magpie's raid
const FOUND_S := 2.0            # a component just picked up shows this long, top middle
var _found: Item
var _found_s: float = 0.0
var _found_needed: bool = false  # the banner is showing the laser that is needed, not a find
var _counts: Dictionary[StringName, int] = {}
var _count_flash: Dictionary[StringName, float] = {}
var _full_s: float = 0.0

@onready var _bar: Control = $Bar
@onready var _seed: Label = $Seed
@onready var _parts: Label = $Parts
@onready var _signal: Control = $Signal
@onready var _pack: Control = $Pack
@onready var _found_box: Control = $Found


func _ready() -> void:
	Events.energy_changed.connect(_on_energy_changed)
	Game.scale_changed.connect(_layout)
	Events.section_uncovered.connect(_on_section_uncovered)
	Events.section_progress.connect(_on_section_progress)
	Events.section_signal.connect(_on_section_signal)
	Events.drones_woke.connect(_show_note.bind("DRONES ONLINE"))
	Events.drone_news.connect(_show_note)
	_signal.draw.connect(_draw_signal)
	Events.resource_collected.connect(_on_resource_collected)
	Events.pack_full.connect(_on_pack_full)
	Events.resources_stolen.connect(func(player: int) -> void:
		if player == player_id:
			_taken_s = PACK_FULL_S
			_pack.queue_redraw())
	Events.resources_stored.connect(_on_resources_stored)
	Events.item_collected.connect(_on_item_collected)
	Events.laser_refused.connect(_on_laser_refused)
	_found_box.draw.connect(_draw_found)
	get_viewport().size_changed.connect(_layout)
	_pack.draw.connect(_draw_pack)
	_bar.draw.connect(_draw_bar)
	_total = Structures.SECTIONS - 1                 # every section but the base; the buried sites are extras, not counted
	_parts.add_theme_color_override(&"font_color", _parts_colour())
	Events.site_uncovered.connect(func(id: StringName) -> void:
		var site := Game.edits.sampler.structures.find(id)
		var title := site.title if site != null else String(id).to_upper()
		if site != null and site.part == &"wreck":
			_show_note("THE WRECK'S HOLD IS OPEN")
		elif site != null and not ShipSpecs.is_part_kind(site.part):
			_show_note("DUG OUT: %s" % title)
		else:                                        # a part: say what to do with it, or why nothing can be done yet
			_show_note("%s DUG OUT: %s" % [title, "CALL THE DRONES" if Game.fabricator.is_set else "THE DRONES MUST WAKE TO FETCH IT"]))
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override(&"font_size", 8)
	_hint.add_theme_constant_override(&"line_spacing", -2)
	_hint.add_theme_color_override(&"font_outline_color", Game.t.color_bg)
	_hint.add_theme_constant_override(&"outline_size", 3)
	_hint.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	add_child(_hint)
	_show_parts()
	_seed.visible = OS.is_debug_build()
	_seed.text = "seed %d" % Game.world_seed
	_seed.add_theme_color_override(&"font_color", Game.t.color_dim.lightened(0.3))
	_layout()


func _layout() -> void:
	if not is_inside_tree():                         # (the space scene changes how the screen is drawn as it closes)
		return
	var at := Game.safe_inset() + Vector2(MARGIN, MARGIN + drop)
	_parts.visible = not in_space
	_signal.visible = _signal.visible and not in_space
	_seed.visible = _seed.visible and not in_space
	_bar.position = at
	_bar.size = Vector2(BAR_AT.x + BAR_SIZE.x + 40.0, BAR_SIZE.y)
	_seed.position = at + Vector2(BAR_AT.x + BAR_SIZE.x + 44.0, -2.0)
	_parts.position = at + Vector2(0.0, BAR_SIZE.y - 1.0)
	_signal.position = _parts.position + SIGNAL_AT
	_pack.position = at + (Vector2(0.0, BAR_SIZE.y + 6.0) if in_space else PACK_AT + Vector2(0.0, ROW - 2.0))
	_hint.position = at + Vector2(0.0, HINT_Y)
	_found_box.position = Vector2(roundf(get_viewport().get_visible_rect().size.x * 0.5) - 30.0, at.y)


const HINT_Y := 38.0             # from the HUD's top-left: under the pack's line
## The count and the bars are the crashed ship's colour while any of its three pieces is
## still in the ground: the same yellow as those pieces on the map and under the scan.
func _parts_colour() -> Color:
	return Game.t.color_anvil if _done < _total else Game.t.color_line


func _show_parts() -> void:
	_parts.text = "SHIP PARTS %d/%d" % [_done, _total]
	if _beside != "" or _note != "":
		_parts.text += "\n" + (_beside if _beside != "" else _note)
	if _hint != null:
		_hint.visible = _done < _total and _hint_s > 0.0 and not in_space
		_hint.text = Hub.NEXT_FIND


## A line of news under the parts count for NOTE_S, the count white while it shows.
func _show_note(text: String) -> void:
	_note = text
	_show_parts()
	if _note_tween != null:
		_note_tween.kill()
	_note_tween = create_tween()
	_note_tween.tween_interval(NOTE_S)
	_note_tween.tween_callback(func() -> void:
		_note = ""
		_show_parts())


func _on_section_progress(player: int, id: StringName, progress: float) -> void:
	if player != player_id:
		return
	var part := Game.edits.sampler.structures.find(id)   # a section, or a buried site: by its name, not its id ("DELTA FIN", not "DELTA.4")
	_beside = "" if id == &"" else "%s%s %d%%" % ["SPARE: " if _done < _total and part != null and Game.edits.sampler.structures.placements.find(part) >= Structures.SECTIONS else "", part.title if part != null else String(id).to_upper(), floori(progress * 100.0)]
	_show_parts()


func _on_section_signal(player: int, bars: int) -> void:
	if player != player_id:
		return
	_bars = bars
	_signal.queue_redraw()


## Five rising bars, like a phone's: lit ones in line colour, the rest dim.
func _draw_signal() -> void:
	if _bars < 0:
		return
	for i in SIGNAL_BARS:
		var h := 2.0 + i
		_signal.draw_rect(Rect2(i * 3.0, 6.0 - h, 2.0, h), _parts_colour() if i < _bars else Game.t.color_dim)


func _on_section_uncovered(_id: StringName, done: int, total: int) -> void:
	_done = done
	_total = total
	_show_parts()
	if _flash != null:
		_flash.kill()
	_parts.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_flash = create_tween()
	_flash.tween_interval(PARTS_FLASH_S)
	_flash.tween_callback(func() -> void: _parts.add_theme_color_override(&"font_color", _parts_colour()))


func _on_resource_collected(player: int, kind: StringName, total: int) -> void:
	if player != player_id:
		return
	_counts[kind] = total
	_count_flash[kind] = PACK_FLASH_S
	_pack.queue_redraw()


func _on_item_collected(player: int, item: Item) -> void:
	if player != player_id:
		return
	_found = item
	_found_s = FOUND_S
	_found_needed = false
	_found_box.queue_redraw()


## The beam is on ground this laser cannot cut: show the laser that would, where finds are
## shown (tech spec M3 section 7). A find just made is not pushed aside.
func _on_laser_refused(player: int, rarity: int) -> void:
	if player != player_id or (_found_s > 0.0 and not _found_needed):
		return
	_found = Item.make(&"laser", rarity)
	_found_s = FOUND_S
	_found_needed = true
	_found_box.queue_redraw()


## The component just picked up: its icon and pips, and its name in its rarity's colour.
## Or the laser that is needed, with NEEDED after its name.
func _draw_found() -> void:
	if _found == null or _found_s <= 0.0:
		return
	var c := Rarity.color(Game.t, _found.rarity)
	_found_box.draw_texture(ArtProvider.item_icon(_found), Vector2.ZERO)
	for i in Rarity.pips(_found.rarity):
		_found_box.draw_rect(Rect2(2.0 + i * 3.0, ItemIconBuilder.SIZE + 2.0, 2.0, 2.0), c)
	_found_box.draw_string(ThemeDB.fallback_font, Vector2(ItemIconBuilder.SIZE + 4.0, 12.0), String(_found.type).to_upper() + (" NEEDED" if _found_needed else ""), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, c)


func _on_resources_stored(player: int) -> void:
	if player != player_id:
		return
	_counts.clear()
	_stored_s = STORED_S
	_full_s = 0.0
	_pack.queue_redraw()


func _on_pack_full(player: int) -> void:
	if player == player_id:
		_full_s = PACK_FULL_S
		_pack.queue_redraw()


func _process(delta: float) -> void:
	var live := _full_s > 0.0 or _stored_s > 0.0 or _taken_s > 0.0
	_taken_s = maxf(0.0, _taken_s - delta)
	_full_s = maxf(0.0, _full_s - delta)
	_stored_s = maxf(0.0, _stored_s - delta)
	if _found_s > 0.0:
		_found_s = maxf(0.0, _found_s - delta)
		if _found_s == 0.0:
			_found_box.queue_redraw()
	for kind: StringName in _count_flash:
		live = live or _count_flash[kind] > 0.0
		_count_flash[kind] = maxf(0.0, _count_flash[kind] - delta)
	if live:
		_pack.queue_redraw()
	if _hint.visible:
		_hint_s = maxf(0.0, _hint_s - delta)
		_hint.visible = _hint_s > 0.0


## Each resource's icon and how many the pack holds; a count shows white just after it
## goes up. After them, IN SHIP and the ship's totals for a few seconds after unloading,
## or PACK FULL while it applies.
func _draw_pack() -> void:
	var font := ThemeDB.fallback_font
	var x := 0.0
	for kind in Pack.RESOURCES:
		_pack.draw_texture(ArtProvider.resource_icon(kind), Vector2(x, -2.0))
		var bright: bool = _count_flash.get(kind, 0.0) > 0.0
		_pack.draw_string(font, Vector2(x + 12.0, 6.0), str(_held(kind)), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8,
				Game.t.color_astronaut if bright else Game.t.color_line)
		x += PACK_STEP
	if _taken_s > 0.0:
		_pack.draw_string(font, Vector2(x, 6.0), "TAKEN! FOLLOW IT", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Game.t.color_astronaut)
	elif _stored_s > 0.0:
		_pack.draw_string(font, Vector2(x, 6.0), "IN SHIP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Game.t.color_astronaut)
		x += 34.0
		for kind in Pack.RESOURCES:
			_pack.draw_texture(ArtProvider.resource_icon(kind), Vector2(x, -2.0))
			_pack.draw_string(font, Vector2(x + 12.0, 6.0), str(Game.stored.get(kind, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Game.t.color_astronaut)
			x += PACK_STEP + 6.0
	elif _full_s > 0.0:
		_pack.draw_string(font, Vector2(x, 6.0), "PACK FULL", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Game.t.color_astronaut)


## How many of a resource the followed player's pack holds, read from the pack itself, so
## a loaded game shows its counts before anything is picked up.
func _held(kind: StringName) -> int:
	for p in Game.players:
		if p.player_id == player_id:
			return p.pack.resource(kind)
	return _counts.get(kind, 0)


func _on_energy_changed(player: int, value: float) -> void:
	if player != player_id:
		return
	var full := Game.t.energy_max
	for p in Game.players:
		if p.player_id == player_id:
			full = p.stats.energy_max          # a battery makes the bar stand for more
	_fraction = value / full
	if floorf(value) != floorf(_energy) or _bar.get_meta(&"f", -1.0) != roundf(_fraction * (BAR_SIZE.x - 4.0)):
		_bar.set_meta(&"f", roundf(_fraction * (BAR_SIZE.x - 4.0)))
		_bar.queue_redraw()
	_energy = value


## ENERGY, the bar, and the number: white, and the word and number blinking, when it is low.
func _draw_bar() -> void:
	var line := Game.t.color_line
	var font := ThemeDB.fallback_font
	var low := _fraction <= Game.t.energy_low
	var ink := Game.t.color_astronaut if low else line
	_bar.draw_string(font, Vector2(0.0, 8.0), "ENERGY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, ink)
	_bar.draw_rect(Rect2(BAR_AT + Vector2(0.5, 0.5), BAR_SIZE - Vector2.ONE), line, false, 1.0)
	var inner := BAR_SIZE - Vector2(4.0, 4.0)
	_bar.draw_rect(Rect2(BAR_AT + Vector2(2.0, 2.0), Vector2(roundf(inner.x * _fraction), inner.y)), ink)
	for p in Game.players:                           # read from the suit itself: a full suit sends no news of its energy
		if p.player_id == player_id:
			_energy = p.energy
	_bar.draw_string(font, Vector2(BAR_AT.x + BAR_SIZE.x + 4.0, 8.0), "%d" % floori(_energy), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Game.t.color_astronaut)
