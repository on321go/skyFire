class_name SpaceZones
## The zones of space (tech spec M6 section 4): a grid of squares in one field, each with
## a look. Pure. A place is in tiles from the field's north-west corner; a zone is an
## index into `SpaceDef.cells`. Row 0 is north, column 0 west.

## The four sides of a zone, in the order `barred` and `beside` take them.
enum Side { WEST, EAST, NORTH, SOUTH }
const STEPS: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]


## The zone that holds `pos`, or -1 outside the field (or in a gap of the grid).
static func of(def: SpaceDef, pos: Vector2) -> int:
	var side := float(def.zone_tiles())
	return def.zone_at(floori(pos.x / side), floori(pos.y / side))


## A zone's square, in tiles.
static func rect(def: SpaceDef, zone: int) -> Rect2i:
	var side := def.zone_tiles()
	return Rect2i(def.cells[zone].at * side, Vector2i(side, side))


## A zone's middle: where its planet's disc is, if it has one.
static func middle(def: SpaceDef, zone: int) -> Vector2:
	return (Vector2(def.cells[zone].at) + Vector2(0.5, 0.5)) * float(def.zone_tiles())


static func look(def: SpaceDef, zone: int) -> SpaceLookDef:
	return def.cells[zone].look


## A zone's name for the player: its look's.
static func title(def: SpaceDef, zone: int) -> String:
	return def.cells[zone].look.title


## The zone next to `zone` on a side, or -1: there the barrier stands.
static func beside(def: SpaceDef, zone: int, side: int) -> int:
	var at := def.cells[zone].at + STEPS[side]
	return def.zone_at(at.x, at.y)


## True where a side of a zone is the field's edge.
static func barred(def: SpaceDef, zone: int, side: int) -> bool:
	return beside(def, zone, side) < 0


## The zone whose border `pos` is nearest to, across that border; -1 if that side is the
## barrier or `pos` is in no zone. With `border_share`: what to fade toward.
static func across(def: SpaceDef, pos: Vector2) -> int:
	var zone := of(def, pos)
	if zone < 0:
		return -1
	return beside(def, zone, _nearest_side(def, zone, pos))


## 0 inside a zone, rising to 1 on its border with another zone, over the last `blend`
## tiles before it (SpaceDef.fade_tiles if not given): for fading one background into the
## next. A side on the barrier does not count: there is nothing to fade to.
static func border_share(def: SpaceDef, pos: Vector2, blend: float = -1.0) -> float:
	var zone := of(def, pos)
	if zone < 0:
		return 0.0
	if blend < 0.0:
		blend = float(def.fade_tiles)
	var r := rect(def, zone)
	var least := INF
	for side in STEPS.size():
		if not barred(def, zone, side):
			least = minf(least, _to_side(r, side, pos))
	return clampf(1.0 - least / maxf(blend, 0.0001), 0.0, 1.0)


static func _to_side(r: Rect2i, side: int, pos: Vector2) -> float:
	match side:
		Side.WEST:
			return pos.x - r.position.x
		Side.EAST:
			return r.end.x - pos.x
		Side.NORTH:
			return pos.y - r.position.y
	return r.end.y - pos.y


static func _nearest_side(def: SpaceDef, zone: int, pos: Vector2) -> int:
	var r := rect(def, zone)
	var best: int = Side.WEST
	var least := INF
	for side in STEPS.size():
		if barred(def, zone, side):
			continue
		var d := _to_side(r, side, pos)
		if d < least:
			least = d
			best = side
	return best


## How much of each zone's background shows at `pos`, for fading one into the next with
## no line at a border (tech spec M6 section 4): [zone, share] pairs, the zone `pos` is in
## first and whole. A zone next door fades in over the last `blend` tiles before its
## border and is whole on it, so on either side of a border both are whole and nothing
## jumps. Nothing fades in from the barrier. Empty outside the field.
static func shares(def: SpaceDef, pos: Vector2, blend: float = -1.0) -> Array:
	var zone := of(def, pos)
	if zone < 0:
		return []
	if blend < 0.0:
		blend = float(def.fade_tiles)
	var out := [[zone, 1.0]]
	var r := rect(def, zone)
	for side in STEPS.size():
		var other := beside(def, zone, side)
		if other < 0:
			continue
		var share := clampf(1.0 - _to_side(r, side, pos) / maxf(blend, 0.0001), 0.0, 1.0)
		if share > 0.0:
			out.append([other, share])
	return out
