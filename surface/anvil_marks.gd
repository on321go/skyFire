class_name AnvilMarks extends Node2D
## A mark over each of the crashed ship's three buried pieces that shows and is not yet
## dug out: a yellow chevron pointing down at it, bobbing, in the colour those pieces have
## on the map, under the scan and in the HUD's count (Joey, 2026-11-29: with his son he
## found "a lot of extra ship parts around the starting area, and it gets a little
## confusing for a user to know that they aren't the 3 pieces we need"). A spare part of a
## site that pokes out of the ground has no mark. A piece no one has uncovered any of has
## none either: finding it is still the detector's game. A child of LootGlints, so it is
## drawn over the ground. Nothing is stored.

const OVER_TILES := 2.5           # the chevron's point is this far above the piece's top
const BOB_PX := 3.0
const HALF_W := 8.0
const TALL := 9.0
const CHECK_TICKS := 20           # which pieces show is asked this often (WorldEdits keeps the answer)

var _tick := 0
var _marked: Array[int] = []      # indices into the placements


## The pieces marked now (for the tools and the checks).
func marked() -> Array[int]:
	return _marked


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % CHECK_TICKS == 1:
		_marked.clear()
		var st := Game.edits.sampler.structures
		for i in range(1, mini(Structures.SECTIONS, st.placements.size())):
			if Game.sections.stage(st.placements[i].id) < SectionState.DUG_OUT and Game.edits.section_showing(i):
				_marked.append(i)
	if not _marked.is_empty() or _tick % CHECK_TICKS == 1:
		queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _marked.is_empty():
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var st := Game.edits.sampler.structures
	for i in _marked:
		var p := st.placements[i]
		var tip := Vector2(p.cell.x + p.size.x * 0.5, p.cell.y - OVER_TILES) * tile
		tip.x += roundf((centre.x - tip.x) / ring) * ring           # the copy nearest the view
		tip.y += BOB_PX * sin(Game.now() * 4.0)
		var shape := PackedVector2Array([tip, tip + Vector2(HALF_W, -TALL), tip + Vector2(0.0, -TALL + 3.0), tip + Vector2(-HALF_W, -TALL)])
		draw_colored_polygon(shape, t.color_anvil)
		shape.append(tip)
		draw_polyline(shape, t.color_bg, 1.0)
