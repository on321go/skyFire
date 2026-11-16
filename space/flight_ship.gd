class_name FlightShip extends Node2D
## The ship in the launch toy (tech spec M2, section 6). Owns a FlightState, steps it once
## per physics tick from its FlightInput, and draws the D Anvil turned to the heading.
## Flight is simulated round the planet; this node lives in the strip view, so its position
## is the state unrolled through StripMap.
##
## FlightState.pos is the point under the ship's feet. The hull turns about its middle,
## which is `_pivot_up` px above that point.

const BELL_PX := 24.0          # how far engine bells and landing legs hang below the hull (HullBuilder)

var def: FlightDef
var state: FlightState
var input := FlightInput.new()
## The ship's feet on the strip. x is continuous: it keeps counting past the ring seam, so
## nothing that follows it ever jumps a ring length.
var strip := Vector2.ZERO
## The last time the ship met the ground: FlightState.Impact, and how long ago.
var last_impact: int = FlightState.Impact.NONE
var since_impact_s: float = 0.0

var _pivot_up: float = 0.0
var _fx: RocketFx


func _ready() -> void:
	var t := Game.t
	var spec := ShipSpecs.anvil()
	var rows := PackedStringArray(spec["rows"])
	var core := Vector2(rows[0].length(), rows.size()) * HullBuilder.CELL
	_pivot_up = core.y * 0.5 + BELL_PX
	var nozzles := PackedVector2Array()
	for r in rows.size():
		for c in rows[r].length():
			if rows[r][c] == "E":
				nozzles.append(Vector2((c + 0.5) * HullBuilder.CELL, (r + 1) * HullBuilder.CELL + BELL_PX - 2.0) - core * 0.5)
	_fx = RocketFx.new()
	add_child(_fx)
	_fx.build(nozzles)
	var hull := Sprite2D.new()
	hull.texture = ImageTexture.create_from_image(
		HullBuilder.build(spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400))
	hull.centered = false
	hull.position = -Vector2(HullBuilder.origin_px(spec)) - core * 0.5
	add_child(hull)
	to_pad()


## Back on the launch pad with a full tank.
func to_pad() -> void:
	state = FlightModel.on_pad(def)
	strip = Vector2.ZERO
	last_impact = FlightState.Impact.NONE
	_place()


## 0 to 1: how hard the engines are burning, for flame, smoke and shake. On the pad it
## follows the ignition build-up; in flight it is the throttle.
func power() -> float:
	if state.fuel <= 0.0:
		return 0.0
	var throttle := clampf(input.throttle, 0.0, 1.0)
	if state.landed:
		return state.ignition * (throttle if throttle > 0.0 else 1.0)
	return throttle


## Air density where the ship is: 1 at the ground, 0 above the atmosphere.
func air() -> float:
	return clampf(1.0 - FlightModel.altitude(def, state) / def.atmo_height, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	var before := StripMap.to_strip(def, state.pos).x
	FlightModel.step(def, state, input, delta)
	var now := StripMap.to_strip(def, state.pos)
	strip = Vector2(strip.x + StripMap.dx(def, before, now.x), now.y)
	since_impact_s += delta
	if state.impact != FlightState.Impact.NONE:
		last_impact = state.impact
		since_impact_s = 0.0
	_place()
	_fx.update(power(), -strip.y, Vector2(strip.x, 0.0))


func _place() -> void:
	rotation = StripMap.angle_to_strip(state.pos, state.heading) + PI / 2.0
	position = strip + Vector2(0.0, -_pivot_up)
