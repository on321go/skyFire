class_name SpaceShip extends Node2D
## A ship in space (tech spec M6, section 6). Owns a SpaceState, steps it once per physics
## tick from its SpaceInput, and draws the hull turned to its heading with its engines'
## flame and the small jets of its space boosters. `position` is the ship's middle.

## The ship struck something fixed: how fast, px/s.
signal bumped(speed: float)

const BELL_PX := 24.0             # how far engine bells hang below the hull (HullBuilder), as FlightShip
const JET_PX := 26.0              # a booster's jet at its longest
const JET_FROM := 30.0            # px/s of speed to shed before a jet shows

var def: SpaceFlightDef
var state := SpaceState.new()
var input := SpaceInput.new()
var title := ""
var half := Vector2(48.0, 112.0)  # half the hull's width and height, px

var _fx: RocketFx
var _hull: Sprite2D
var _from_pos := Vector2.ZERO     # drawn between the last two physics ticks, as FlightShip is
var _to_pos := Vector2.ZERO
var _from_rot: float = 0.0
var _to_rot: float = 0.0
var _jets := Node2D.new()
var _shed := Vector2.ZERO         # the speed the boosters took off this tick, px/s^2, in the world's axes


## Draws this ship: `plan` null is the free test Anvil, else a ship as it was built.
func build(plan: ShipPlan) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var t := Game.t
	var spec := plan.spec() if plan != null else ShipSpecs.anvil()
	var rows := PackedStringArray(spec["rows"])
	var core := Vector2(rows[0].length(), rows.size()) * HullBuilder.CELL
	half = core * 0.5 + Vector2(0.0, BELL_PX * 0.5)
	title = String(spec.get("name", "ANVIL")) if plan != null else "TEST ANVIL"
	var nozzles := PackedVector2Array()
	for at in ShipPlan.nozzles(spec):
		nozzles.append(at * float(HullBuilder.CELL) + Vector2(0.0, BELL_PX - 2.0) - core * 0.5)
	_fx = RocketFx.new()
	add_child(_fx)
	_fx.build(nozzles)
	_hull = Sprite2D.new()
	var origin := Vector2(HullBuilder.origin_px(spec))
	if plan != null:
		var picture := ArtProvider.ship_picture(plan)
		_hull.texture = ImageTexture.create_from_image(picture["image"])
		origin = Vector2(picture["origin"])
	else:
		_hull.texture = ImageTexture.create_from_image(
			HullBuilder.build(spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400))
	_hull.centered = false
	_hull.position = -origin - core * 0.5
	add_child(_hull)
	_jets = Node2D.new()
	_jets.draw.connect(_draw_jets)
	add_child(_jets)


## The ship as a ball, for bumping: between half its width and half its height.
func ball() -> float:
	return (half.x + half.y) * 0.5


## Puts the ship somewhere at once: a jump, nothing drawn in between.
func put(pos: Vector2) -> void:
	state.pos = pos
	state.vel = Vector2.ZERO
	_place()
	_from_pos = _to_pos
	_from_rot = _to_rot
	position = _to_pos
	rotation = _to_rot


## 0 to 1: how hard the engines burn, for the flame. On the boosters alone, a flicker.
func power() -> float:
	if state.tumble > 0.0:
		return 0.0                                   # after a crash the engines are out until it is righted
	var throttle := clampf(input.throttle, 0.0, 1.0)
	return throttle if state.fuel > 0.0 else throttle * 0.12


func _physics_process(delta: float) -> void:
	if def == null:
		return
	var before := state.vel
	var nose := Vector2.from_angle(state.heading)
	SpaceModel.step(def, state, input, delta)
	# what the boosters did this tick: everything but the engines' own push along the nose
	_shed = Vector2.ZERO
	if state.bump == 0.0 and delta > 0.0:
		_shed = (state.vel - before) / delta - nose * (def.accel * clampf(input.throttle, 0.0, 1.0) if state.fuel > 0.0 else 0.0)
	else:
		bumped.emit(state.bump)
	_place()
	if _fx != null:
		_fx.update(power(), 100000.0, Vector2.ZERO, 0.0)
	_jets.queue_redraw()


func _process(_delta: float) -> void:
	if _hull != null:                            # after a crash the hull flickers until someone is flying it again
		_hull.modulate.a = 1.0 if state.tumble <= 0.0 else (0.45 if int(state.tumble * 16.0) % 2 == 0 else 1.0)
	var f := Engine.get_physics_interpolation_fraction()
	position = _from_pos.lerp(_to_pos, f)
	rotation = lerp_angle(_from_rot, _to_rot, f)


func _place() -> void:
	_from_pos = _to_pos
	_from_rot = _to_rot
	_to_pos = state.pos
	_to_rot = state.heading + PI / 2.0


## The boosters' jets: short bright lines from the hull's four corners, pointing the way
## the boosters push gas (against the push they give the ship).
func _draw_jets() -> void:
	if state.tumble > 0.0:
		if state.tumble < state.tumbled / 3.0:       # righting itself: every booster fires against the spin
			var c := Game.t.color_astronaut
			var against := -signf(state.spin)
			for corner: Vector2 in [Vector2(-half.x, -half.y * 0.7), Vector2(half.x, -half.y * 0.7), Vector2(-half.x, half.y * 0.6), Vector2(half.x, half.y * 0.6)]:
				var out := corner.orthogonal().normalized() * against
				_jets.draw_line(corner, corner + out * JET_PX * 1.4, c, 3.0)
				_jets.draw_line(corner + out * 4.0, corner + out * JET_PX * 2.0, Color(Game.t.color_line, 0.7), 5.0)
		return
	var strength := clampf((_shed.length() - JET_FROM) / maxf(def.brake if def != null else 500.0, 1.0), 0.0, 1.0)
	if strength <= 0.0:
		return
	var out := (-_shed).rotated(-rotation).normalized()      # in the hull's own axes
	var c := Game.t.color_astronaut
	for corner: Vector2 in [Vector2(-half.x, -half.y * 0.7), Vector2(half.x, -half.y * 0.7), Vector2(-half.x, half.y * 0.6), Vector2(half.x, half.y * 0.6)]:
		if corner.normalized().dot(out) < -0.2:
			continue                                 # a jet on the far side would fire through the hull
		_jets.draw_line(corner, corner + out * JET_PX * (0.4 + 0.6 * strength), c, 3.0)
		_jets.draw_line(corner + out * 4.0, corner + out * JET_PX * 1.5 * strength, Color(Game.t.color_line, 0.7), 5.0)
