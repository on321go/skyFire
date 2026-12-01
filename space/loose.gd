class_name Loose extends Node2D
## The loose things of space, drawn and stepped (tech spec M6 section 5b; the rules are
## LooseField's): drifting rocks that a blow breaks into pieces that fly on, debris,
## crates, fuel canisters, and the bits of ore and ice to scoop up.
##
## One node holds them all as data, as Pickups does. Where they have drifted to is kept
## while the game runs (`_kept`: down to the planet and up again they are where they were
## left); a save keeps only which are gone (Game.loose_gone).

## A ship flew into something to take: `kind` is LooseField.Kind, `salt` its own roll.
signal taken(kind: int, salt: int, at: Vector2)
## A loose rock or a piece of debris was broken (`broke`) or chipped by a blow along `n`.
signal struck(at: Vector2, n: Vector2, radius: float, broke: bool)

## The suit, out of the ship, floated into something to take (a bit or a crate).
signal suit_took(kind: int, salt: int, at: Vector2)

const ALIVE_MARGIN := 700.0       # px beyond the view's edge that things are still alive

static var _kept: LooseField       # the one in play, kept from scene to scene
static var _kept_for: SpaceField

var things: LooseField
var line_px: float = 1.0          # how thick a line is drawn, in world px: the scene sets it from the zoom
var view := Rect2()               # what the camera shows, world px: only what is in it is drawn
var broken: int = 0               # how many were broken or chipped since the scene opened
var awake: int = 0                # how many were in the last view drawn

var _field: SpaceField
var _field_px := Vector2.ZERO
var _barrier_px: float = 0.0


## The loose things of `field`: those already in play if there are any (the same field,
## and the same list of those gone), else the seed's, less those gone.
func open(field: SpaceField) -> void:
	_field = field
	_field_px = Vector2(field.size * WorldCoords.TILE_PX)
	_barrier_px = float(field.def.barrier_tiles * WorldCoords.TILE_PX)
	if _kept == null or _kept_for != field or not is_same(_kept.gone, Game.loose_gone):
		_kept = LooseField.from_field(field, Game.loose_gone)
		_kept_for = field
	things = _kept


## One tick: `ship` is knocked in place; `half` is half the hull's width and height, the
## hull three balls in a row along its longer side (SpaceBump.push_out_hull's).
func step(delta: float, def: SpaceFlightDef, ship: SpaceState, half: Vector2, solid: Callable) -> void:
	var along := Vector2.from_angle(ship.heading if half.y >= half.x else ship.heading + PI / 2.0) * absf(half.y - half.x)
	things.hull = PackedVector2Array([Vector2.ZERO, along, -along])
	things.alive_px = clampf(maxf(view.size.x, view.size.y) * 0.5 + ALIVE_MARGIN, ALIVE_MARGIN * 2.0, LooseField.ALIVE_PX)
	for e in things.step(delta, def, ship, minf(half.x, half.y), solid, _near_tiles, _field_px, _barrier_px):
		if String(e["what"]) == "take":
			taken.emit(int(e["kind"]), int(e["salt"]), e["at"])
		else:
			broken += 1
			struck.emit(e["at"], e["n"], float(e["radius"]), String(e["what"]) == "break")
	queue_redraw()


## The suit among them, one tick (LooseField.suit): `body` is where he is and how he
## moves, changed in place when something shoves him; `takes`: Callable(kind, salt) -> bool,
## has his pack room for it? Call it before step, with nobody out call no_suit.
func step_suit(body: SpaceState, radius: float, def: SpaceFlightDef, takes: Callable) -> void:
	things.second = body.pos
	for e in things.suit(body, radius, def.suit_weight, def.suit_scoop, def, takes):
		if String(e["what"]) == "take":
			suit_took.emit(int(e["kind"]), int(e["salt"]), e["at"])
		else:
			broken += 1
			struck.emit(e["at"], e["n"], float(e["radius"]), String(e["what"]) == "break")


## Nobody is out of the ship: things are alive round the ship alone.
func no_suit() -> void:
	things.second = Vector2.INF


func _near_tiles(box: Rect2i) -> bool:
	return _field.any_in(box)


## A lumpy outline of `r`, rolled from `salt`: `points` of them, each between
## 1 - `rough` and 1 of `r` from the middle.
static func outline(salt: int, r: float, points: int, rough: float) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var out := PackedVector2Array()
	for i in points:
		out.append(Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / points) * r * rng.randf_range(1.0 - rough, 1.0))
	return out


func _draw() -> void:
	if things == null:
		return
	var t := Game.t
	var seen := 0
	for it in things.items:
		if not view.grow(it.radius + 4.0).has_point(it.pos):
			continue
		seen += 1
		draw_set_transform(it.pos, it.turn)
		match it.kind:
			LooseField.Kind.ROCK, LooseField.Kind.DEBRIS:
				var rock := it.kind == LooseField.Kind.ROCK
				if it.shape.is_empty():
					it.shape = outline(it.salt, it.radius, clampi(int(it.radius / 4.0) + 5, 6, 12), 0.3) if rock else outline(it.salt, it.radius, 5, 0.55)
				draw_colored_polygon(it.shape, t.color_bg)
				var edge := it.shape.duplicate()
				edge.append(edge[0])
				draw_polyline(edge, t.color_common if rock else t.color_line, line_px * 1.5)
				if not rock:                         # a torn plate: a seam across it, and a rivet or two
					draw_line(it.shape[0] * 0.7, it.shape[2] * 0.7, t.color_dim.lerp(t.color_line, 0.4), line_px)
					draw_line(it.shape[1] * 0.5, it.shape[3] * 0.6, t.color_dim.lerp(t.color_line, 0.4), line_px)
			LooseField.Kind.CRATE:
				var side := it.radius * 0.8
				var box := Rect2(-side, -side, side * 2.0, side * 2.0)
				draw_rect(box, t.color_bg)
				draw_rect(box, t.color_anvil, false, line_px * 1.5)
				draw_line(Vector2(-side, -side), Vector2(side, side), t.color_anvil, line_px)
				draw_line(Vector2(-side, side), Vector2(side, -side), t.color_anvil, line_px)
			LooseField.Kind.CANISTER:
				var can := Rect2(-9.0, -15.0, 18.0, 30.0)
				draw_rect(can, t.color_bg)
				draw_rect(can, t.color_astronaut, false, line_px * 1.5)
				draw_line(Vector2(-5.0, 0.0), Vector2(5.0, 0.0), t.color_astronaut, line_px)
				draw_line(Vector2(0.0, -5.0), Vector2(0.0, 5.0), t.color_astronaut, line_px)
			_:                                       # a bit to pick up: a small bright stone in its resource's colour
				var c := t.color_common if it.kind == LooseField.Kind.ORE else (t.color_line if it.kind == LooseField.Kind.ICE else t.color_epic)
				var r := maxf(it.radius, line_px * 3.0)      # at WIDE it is still a dot to see
				var gem := PackedVector2Array([Vector2(0.0, -r), Vector2(r * 0.8, 0.0), Vector2(0.0, r), Vector2(-r * 0.8, 0.0)])
				draw_colored_polygon(gem, c)
	draw_set_transform(Vector2.ZERO)
	awake = seen
