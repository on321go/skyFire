class_name FlightShip extends Node2D
## The ship in the launch toy (tech spec M2, section 6). Owns a FlightState, steps it once
## per physics tick from its FlightInput, and draws the D Anvil turned to the heading.
## Flight is simulated round the planet; this node lives in the strip view, so its position
## is the state unrolled through StripMap.
##
## FlightState.pos is the point under the ship's feet. The hull turns about its middle,
## which is `_pivot_up` px above that point.

## The ship met the ground: a FlightState.Impact, and how fast it was going (px/s).
signal touched(impact: int, speed: float)
## The ship was released from the ground at the end of the ignition hold.
signal lifted_off

const RIGHTING := 0.12         # share of the remaining lean a landed hull loses each tick as it settles upright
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
var _half_wide: float = 0.0
# Where the hull was at the last physics tick and the one before. It is drawn between the
# two, so it moves every frame on a screen faster than the 60 Hz the flight is stepped at
# (a 120 Hz display otherwise shows each position twice: fast motion stutters and doubles).
var _from_pos := Vector2.ZERO
var _to_pos := Vector2.ZERO
var _from_rot: float = 0.0
var _to_rot: float = 0.0
var _fx: RocketFx
var nozzle_count := 0             # how many bells have a flame (the smoke test asks)


func _ready() -> void:
	var t := Game.t
	var spec := Game.plan_now().spec() if Game.fly_built else ShipSpecs.anvil()      # the ship as built, or the free toy's Anvil
	var rows := PackedStringArray(spec["rows"])
	var core := Vector2(rows[0].length(), rows.size()) * HullBuilder.CELL
	_pivot_up = core.y * 0.5 + BELL_PX
	_half_wide = core.x * 0.5
	var nozzles := PackedVector2Array()
	for at in ShipPlan.nozzles(spec):                # under every bell: the 'E' cells', and a part's own (the pod's three)
		nozzles.append(at * float(HullBuilder.CELL) + Vector2(0.0, BELL_PX - 2.0) - core * 0.5)
	nozzle_count = nozzles.size()
	_fx = RocketFx.new()
	add_child(_fx)
	_fx.build(nozzles)
	var hull := Sprite2D.new()
	var origin := Vector2(HullBuilder.origin_px(spec))
	if Game.fly_built:                               # the ship as it stands on the pad: its parts' own pictures (ArtProvider.ship_picture)
		var picture := ArtProvider.ship_picture(Game.plan_now())
		hull.texture = ImageTexture.create_from_image(picture["image"])
		origin = Vector2(picture["origin"])
	else:
		hull.texture = ImageTexture.create_from_image(
			HullBuilder.build(spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400))
	hull.centered = false
	hull.position = -origin - core * 0.5
	add_child(hull)
	to_pad()


## Back on the launch pad with a full tank.
func to_pad() -> void:
	state = FlightModel.on_pad(def)
	strip = Vector2.ZERO
	last_impact = FlightState.Impact.NONE
	_place()
	_from_pos = _to_pos                          # a jump, not a move: nothing to draw in between
	_from_rot = _to_rot
	position = _to_pos
	rotation = _to_rot


## In the sky as `s` has it: a ship back from space (SpaceJoin.reentry). A jump, not a move.
func to_sky(s: FlightState) -> void:
	state = s
	strip = StripMap.to_strip(def, s.pos)
	last_impact = FlightState.Impact.NONE
	_place()
	_from_pos = _to_pos
	_from_rot = _to_rot
	position = _to_pos
	rotation = _to_rot


## Standing on the ground `x` px along the strip from the launch pad (a zone's landing
## ground: tech spec M5 section 5), with a full tank.
func to_ground(x: float) -> void:
	to_pad()
	state.pos = StripMap.to_circle(def, Vector2(x, 0.0))
	var h := ground()                            # the real ground there, if the scene knows it
	state.pos = StripMap.to_circle(def, Vector2(x, -h))
	state.heading = state.pos.angle()
	strip = Vector2(x, -h)
	_place()
	_from_pos = _to_pos
	_from_rot = _to_rot
	position = _to_pos
	rotation = _to_rot


## 0 to 1: how hard the engines are burning, for flame, smoke and shake. On the pad it
## follows the ignition build-up; in flight it is the throttle.
func power() -> float:
	if state.fuel <= 0.0:
		return 0.0
	var throttle := clampf(input.throttle, 0.0, 1.0)
	if state.landed:
		return state.ignition * (throttle if throttle > 0.0 else 1.0)
	return throttle


## How high the ground under the ship stands above the strip's ground line (step 23b).
func ground() -> float:
	return FlightModel.ground_at(def, state.pos)


## Air density where the ship is: 1 at the ground, 0 above the atmosphere.
func air() -> float:
	return FlightModel.air_density(def, FlightModel.altitude(def, state))


func _physics_process(delta: float) -> void:
	var before := StripMap.to_strip(def, state.pos).x
	var speed := state.vel.length()
	var was_landed := state.landed
	FlightModel.step(def, state, input, delta)
	if was_landed and not state.landed:
		lifted_off.emit()
	var now := StripMap.to_strip(def, state.pos)
	strip = Vector2(strip.x + StripMap.dx(def, before, now.x), now.y)
	since_impact_s += delta
	if state.impact != FlightState.Impact.NONE:
		last_impact = state.impact
		since_impact_s = 0.0
		touched.emit(state.impact, speed)
		_fx.puff(Vector2(strip.x, -ground()), clampf(speed / 120.0, 0.25, 1.0))
	_place()
	_fx.update(power(), -strip.y - ground(), Vector2(strip.x, -ground()), air())


func _process(_delta: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	position = _from_pos.lerp(_to_pos, f)
	rotation = lerp_angle(_from_rot, _to_rot, f)


func _place() -> void:
	_from_pos = _to_pos
	_from_rot = _to_rot
	_to_rot = StripMap.angle_to_strip(state.pos, state.heading) + PI / 2.0
	if state.landed:
		# The model stands a landed ship upright at once; the hull is seen to settle there.
		_to_rot = lerp_angle(_from_rot, _to_rot, RIGHTING)
	# The model knows the ship as one point, under its feet when upright. The hull turns
	# about its middle, a fixed height above that point, so turning in flight moves nothing
	# but the hull's angle. Only when that would push a leaning hull's lowest edge into the
	# ground is the hull held up to rest on that edge instead.
	var resting := _pivot_up * absf(cos(_to_rot)) + _half_wide * absf(sin(_to_rot))
	_to_pos = Vector2(strip.x, -maxf(_pivot_up - strip.y, resting + ground()))
