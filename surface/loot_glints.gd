class_name LootGlints extends Node2D
## Buried components seen through the ground (tech spec M3 section 5, changed 2026-11-18
## to Joey's scanner pulse): a twinkling cross in the part's rarity colour over its tile.
##  - Parts within Tunables.scan_passive_tiles always show.
##  - The scanner is switched on with a press (Astronaut.scan_left) and runs for a while.
##    While it runs a pulse goes out from the player every Tunables.scan_pulse_s: a ring
##    that travels outward and lights each part it passes for Tunables.scan_lit_s. Rarer
##    parts are lit from further:
##        range = scanner radius * (1 + RARER_REACH * rarity)
##    so a bare suit's pulse lights a common part out to 5 tiles and a purple one to 12.5.
##    When the scanner stops, what it lit fades and it must be pressed again.
## Nothing is stored.

const PASSIVE_EVERY := 6          # physics ticks between looks at the cells close by
const RARER_REACH := 0.5
const TWINKLE_HZ := 1.6
const FADE_S := 1.0               # a lit part dims over its last second
const RING_SEGMENTS := 96
const ARROW_INSET := 8.0          # how far inside the screen's edge an arrow sits
const RING_TRAIL_PX := 5.0        # the fainter ring follows this far behind

## A pulse on its way out: where it started, how old it is, and the parts it will light
## with the distance (tiles) at which the ring reaches each.
class Pulse extends RefCounted:
	var origin: Vector2
	var age: float = 0.0
	var reach: float                 # tiles: the ring stops here
	var hits: Array[Dictionary] = []   # { cell, item, dist }

var _near: Dictionary[Vector2i, Item] = {}      # canonical cell -> part, always shown
var _lit: Dictionary[Vector2i, Item] = {}       # lit by a pulse
var _lit_until: Dictionary[Vector2i, float] = {}
var _pulses: Array[Pulse] = []
var _next_pulse: Dictionary[int, float] = {}    # player id -> seconds until their next pulse
var _clock: float = 0.0
var _in: int = 0
var _ping: AudioStreamPlayer
var _sites := SiteGlow.new()                    # the big buried things a pulse lights (its own script)
var _own := AnvilMarks.new()                    # the mark over each of the crashed ship's pieces that shows


func _ready() -> void:
	Events.tile_changed.connect(_on_tile_changed)
	Events.scan_started.connect(func(player: int, _s: float) -> void: _next_pulse[player] = 0.0)
	_ping = AudioStreamPlayer.new()
	_ping.stream = SfxBuilder.ping()
	_ping.max_polyphony = 2
	add_child(_ping)
	add_child(_own)
	add_child(_sites)                                # the last child: tools/smoke_touch.gd finds it so


## A tile broke: a part that was in it is not buried any more.
func _on_tile_changed(cell: Vector2i, _old_id: int, _new_id: int, _by: int) -> void:
	var c := WorldCoords.wrap_cell(cell, Game.planet.ring_tiles())
	_near.erase(c)
	_lit.erase(c)
	_lit_until.erase(c)


func _physics_process(delta: float) -> void:
	var t := Game.t
	_clock += delta
	# 1. the scanner: a pulse from each player whose scanner is on
	for player in Game.players:
		if player.scan_left <= 0.0:
			continue
		var wait: float = _next_pulse.get(player.player_id, 0.0) - delta
		if wait <= 0.0:
			wait = t.scan_pulse_s
			_emit(player)
		_next_pulse[player.player_id] = wait
	# 2. pulses travel; the ring lights what it passes
	for pulse in _pulses:
		pulse.age += delta
		var r := pulse.age * t.scan_speed_tiles
		while not pulse.hits.is_empty() and float(pulse.hits[0]["dist"]) <= r:
			var hit: Dictionary = pulse.hits.pop_front()
			var cell: Vector2i = hit["cell"]
			if Game.loot_at(cell) != null:
				_lit[cell] = hit["item"]
				_lit_until[cell] = _clock + t.scan_lit_s
	_pulses = _pulses.filter(func(p: Pulse) -> bool: return p.age * t.scan_speed_tiles <= p.reach)
	for cell: Vector2i in _lit_until.keys():
		if _lit_until[cell] <= _clock:
			_lit.erase(cell)
			_lit_until.erase(cell)
	# 3. the cells close by, a few times a second
	_in -= 1
	if _in <= 0:
		_in = PASSIVE_EVERY
		_near.clear()
		for player in Game.players:
			for hit in _parts_round(player.position, t.scan_passive_tiles, 0.0):
				_near[hit["cell"]] = hit["item"]
	queue_redraw()


func _emit(player: Astronaut) -> void:
	var pulse := Pulse.new()
	pulse.origin = player.position
	var radius := player.stats.scanner_radius_tiles
	pulse.reach = radius * (1.0 + RARER_REACH * (Rarity.COUNT - 1))
	pulse.hits = _parts_round(player.position, radius, RARER_REACH)
	pulse.hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	_pulses.append(pulse)
	_sites.pulse(player)
	_ping.volume_db = Game.t.sfx_volume_db - 6.0
	_ping.play()


## Every buried part within reach of a point: `radius` tiles for a common part, further
## for rarer ones by `rarer`. Each is { cell (canonical), item, dist (tiles) }.
func _parts_round(at: Vector2, radius: float, rarer: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ring := Game.planet.ring_tiles()
	var here := WorldCoords.px_to_cell(at)
	var reach := ceili(radius * (1.0 + rarer * (Rarity.COUNT - 1)))
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := WorldCoords.wrap_cell(here + Vector2i(dx, dy), ring)
			if not Game.loot.showpieces.has(cell) and not Game.loot.maybe(cell):
				continue
			var item := Game.loot_at(cell)
			var dist := Vector2(dx, dy).length()
			if item != null and dist <= radius * (1.0 + rarer * item.rarity):
				out.append({"cell": cell, "item": item, "dist": dist})
	return out


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var now := Time.get_ticks_msec() / 1000.0
	# the pulses: a ring that fades as it goes, with a fainter one just behind it
	for pulse in _pulses:
		var r := pulse.age * t.scan_speed_tiles
		var strength := clampf(1.0 - r / pulse.reach, 0.0, 1.0)
		var origin := Vector2(pulse.origin.x + roundf((centre.x - pulse.origin.x) / ring) * ring, pulse.origin.y)
		var r_px := r * WorldCoords.TILE_PX
		draw_arc(origin, r_px, 0.0, TAU, RING_SEGMENTS, Color(t.color_astronaut, 0.2 + 0.8 * strength), 1.0)
		if r_px > RING_TRAIL_PX:
			draw_arc(origin, r_px - RING_TRAIL_PX, 0.0, TAU, RING_SEGMENTS, Color(t.color_line, 0.5 * strength), 1.0)
	# the parts
	for cell: Vector2i in _near:
		_glint(cell, _near[cell], 1.0, centre, ring, now)
	var arrows := false                              # the scanner's perk: lit parts off screen are pointed to from its edge
	for p in Game.players:
		arrows = arrows or p.stats.has_perk(&"edge_arrows")
	var half := get_viewport_rect().size / cam.zoom * 0.5
	for cell: Vector2i in _lit:
		if not _near.has(cell):
			var strength := clampf((_lit_until[cell] - _clock) / FADE_S, 0.0, 1.0)
			_glint(cell, _lit[cell], strength, centre, ring, now)
			if arrows:
				var at := WorldCoords.cell_center_px(cell)
				at.x += roundf((centre.x - at.x) / ring) * ring
				var off := at - centre
				if absf(off.x) > half.x or absf(off.y) > half.y:
					_arrow(centre, off, half, Color(Rarity.color(t, _lit[cell].rarity), strength))


## A small arrowhead just inside the screen's edge, pointing at something beyond it.
func _arrow(centre: Vector2, off: Vector2, half: Vector2, c: Color) -> void:
	var inner := half - Vector2(ARROW_INSET, ARROW_INSET)
	var k := minf(inner.x / maxf(absf(off.x), 0.001), inner.y / maxf(absf(off.y), 0.001))
	var tip := centre + off * k
	var dir := off.normalized()
	var across := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 6.0 + across * 4.0, tip - dir * 6.0 - across * 4.0]), c)


func _glint(cell: Vector2i, item: Item, strength: float, centre: Vector2, ring: float, now: float) -> void:
	var at := WorldCoords.cell_center_px(cell)
	at.x += roundf((centre.x - at.x) / ring) * ring          # the copy nearest the view
	at = at.floor()
	var c := Color(Rarity.color(Game.t, item.rarity), strength)
	var big := Rarity.has_perk(item.rarity)
	# Each glint keeps its own time, so a field of them does not blink in step.
	var beat := 0.5 + 0.5 * sin(TAU * TWINKLE_HZ * now + cell.x * 1.7 + cell.y * 2.3)
	var arm := (3.0 if beat > 0.5 else 2.0) if big else (2.0 if beat > 0.5 else 1.0)
	draw_rect(Rect2(at - Vector2(arm + 1.0, arm + 1.0), Vector2(arm * 2.0 + 3.0, arm * 2.0 + 3.0)), Color(Game.t.color_bg, strength))
	draw_rect(Rect2(at - Vector2(arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), c)
	draw_rect(Rect2(at - Vector2(0.0, arm), Vector2(1.0, arm * 2.0 + 1.0)), c)
	draw_rect(Rect2(at, Vector2.ONE), Color(Game.t.color_astronaut, strength))
	if Item.SHIP_TYPES.has(item.type):               # a ship module: the same cross in a small square
		draw_rect(Rect2(at - Vector2(arm + 1.5, arm + 1.5), Vector2(arm * 2.0 + 4.0, arm * 2.0 + 4.0)), c, false, 1.0)
