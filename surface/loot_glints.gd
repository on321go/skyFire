class_name LootGlints extends Node2D
## Buried components seen through the ground (tech spec M3 section 5): a twinkling cross in
## the part's rarity colour over its tile, shown while it is within scanner range of a
## player, and rarer parts shine further:
##     range = scanner radius * (1 + RARER_REACH * rarity)
## so with a bare suit a common part shows from 5 tiles and a purple one from 12.5.
## Nothing is stored: the cells round each player are looked at a few times a second.

const SCAN_EVERY := 6             # physics ticks between looks
const RARER_REACH := 0.5
const TWINKLE_HZ := 1.6

var _seen: Dictionary[Vector2i, Item] = {}      # canonical cell -> the part buried there
var _in: int = 0


func _physics_process(_delta: float) -> void:
	_in -= 1
	if _in > 0:
		return
	_in = SCAN_EVERY
	_seen.clear()
	for player in Game.players:
		var radius := player.stats.scanner_radius_tiles
		var reach := ceili(radius * (1.0 + RARER_REACH * (Rarity.COUNT - 1)))
		var here := WorldCoords.px_to_cell(player.position)
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var cell := here + Vector2i(dx, dy)
				if not Game.loot.showpieces.has(WorldCoords.wrap_cell(cell, Game.planet.ring_tiles())) and not Game.loot.maybe(cell):
					continue
				var item := Game.loot_at(cell)
				if item != null and Vector2(dx, dy).length() <= radius * (1.0 + RARER_REACH * item.rarity):
					_seen[WorldCoords.wrap_cell(cell, Game.planet.ring_tiles())] = item
	queue_redraw()


func _process(_delta: float) -> void:
	if not _seen.is_empty():
		queue_redraw()                 # the twinkle


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var now := Time.get_ticks_msec() / 1000.0
	for cell: Vector2i in _seen:
		var item := _seen[cell]
		var at := WorldCoords.cell_center_px(cell)
		at.x += roundf((centre.x - at.x) / ring) * ring          # the copy nearest the view
		at = at.floor()
		var c := Rarity.color(Game.t, item.rarity)
		var big := Rarity.has_perk(item.rarity)
		# Each glint keeps its own time, so a field of them does not blink in step.
		var beat := 0.5 + 0.5 * sin(TAU * TWINKLE_HZ * now + cell.x * 1.7 + cell.y * 2.3)
		var arm := (3.0 if beat > 0.5 else 2.0) if big else (2.0 if beat > 0.5 else 1.0)
		draw_rect(Rect2(at - Vector2(arm + 1.0, arm + 1.0), Vector2(arm * 2.0 + 3.0, arm * 2.0 + 3.0)), Game.t.color_bg)
		draw_rect(Rect2(at - Vector2(arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), c)
		draw_rect(Rect2(at - Vector2(0.0, arm), Vector2(1.0, arm * 2.0 + 1.0)), c)
		draw_rect(Rect2(at, Vector2.ONE), Game.t.color_astronaut)
