class_name SiteGlow extends Node2D
## The scanner's help in finding the big buried things: the wreck's sections and the ship
## parts of the sites (Joey, 2026-11-26: his son found "finding the ships with only the
## indicators bars is too hard ... a scan could reveal a larger glowing area for younger
## players"). Each pulse of the scanner (LootGlints._emit calls pulse) lights every such
## thing the detector would answer to (Salvage.detectable: the wreck's sections first, the
## sites after) within Tunables.detector_range_tiles of the player: a soft glow over where
## it lies, bigger than the thing, for Tunables.scan_lit_s; and from off the screen an
## arrow at the screen's edge. A child of LootGlints, so it is drawn over the ground.
## Nothing is stored.

const FADE_S := 1.0               # it dims over its last second
const MARGIN_TILES := 3.0         # the glow reaches this far past the thing's longer half
const RINGS := 4
const ARROW_INSET := 14.0
const ARROW_PX := 9.0

var _until: Dictionary[int, float] = {}         # index into the placements -> the clock time its glow ends
var _clock := 0.0


## A pulse went out from this player.
func pulse(player: Astronaut) -> void:
	var salvage := get_node_or_null(^"../../Salvage") as Salvage
	if salvage == null:
		return
	var st := Game.edits.sampler.structures
	var cell := WorldCoords.px_to_cell(player.position)
	for i in range(st.first, st.placements.size()):
		if salvage.detectable(i) and st.distance_to(i, cell) <= Game.t.detector_range_tiles:
			_until[i] = _clock + Game.t.scan_lit_s


## The things glowing now (for the tools and the checks).
func lit() -> Array[int]:
	return _until.keys()


func _physics_process(delta: float) -> void:
	_clock += delta
	if _until.is_empty():
		return
	var salvage := get_node_or_null(^"../../Salvage") as Salvage
	for i: int in _until.keys():
		if _until[i] <= _clock or salvage == null or not salvage.detectable(i):
			_until.erase(i)                          # time is up, or it has been dug out
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _until.is_empty():
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var half := get_viewport_rect().size / cam.zoom * 0.5
	var beat := 0.5 + 0.5 * sin(Game.now() * 3.0)
	var st := Game.edits.sampler.structures
	for i: int in _until:
		var p := st.placements[i]
		var strength := clampf((_until[i] - _clock) / FADE_S, 0.0, 1.0)
		var at := (Vector2(p.cell) + Vector2(p.size) * 0.5) * tile
		at.x += roundf((centre.x - at.x) / ring) * ring          # the copy nearest the view
		var r := (maxf(p.size.x, p.size.y) * 0.5 + MARGIN_TILES) * tile
		var hue := t.color_astronaut if Game.edits.sampler.structures.site(i) else t.color_anvil     # the crashed ship's own pieces glow yellow
		for k in RINGS:                                  # soft: discs one inside the other, brightest at the middle
			draw_circle(at, r * (1.0 - float(k) / RINGS) * (0.94 + 0.06 * beat), Color(hue, (0.05 + 0.03 * beat) * strength))
		draw_arc(at, r * (0.94 + 0.06 * beat), 0.0, TAU, 64, Color(hue, (0.35 + 0.3 * beat) * strength), 1.0)
		var off := at - centre
		if absf(off.x) > half.x + r or absf(off.y) > half.y + r:     # none of it in view: point to it
			var inner := half - Vector2(ARROW_INSET, ARROW_INSET)
			var s := minf(inner.x / maxf(absf(off.x), 0.001), inner.y / maxf(absf(off.y), 0.001))
			var tip := centre + off * s
			var dir := off.normalized()
			var across := Vector2(-dir.y, dir.x)
			var c := Color(hue, (0.6 + 0.4 * beat) * strength)
			draw_colored_polygon(PackedVector2Array([tip, tip - dir * ARROW_PX + across * ARROW_PX * 0.7, tip - dir * ARROW_PX - across * ARROW_PX * 0.7]), c)
			draw_arc(tip - dir * ARROW_PX * 0.5, ARROW_PX * (1.2 + 0.3 * beat), 0.0, TAU, 20, Color(c, c.a * 0.5), 1.0)
