class_name RocketFx extends Node2D
## The ship's exhaust (tech spec M2, section 6 "Lift-off"). The jetpack's approach (JetFx) made
## much larger: under every engine bell a flame column a few ship-lengths long that rides
## with the ship, widening and cooling from white to blue; a smoke trail left behind in the
## air, thinning as the air does and gone in space; and smoke billowing out along the ground
## on both sides while the engines burn close to it.
## A child of the FlightShip, placed before its sprite so the hull draws over the flames.
## The ship calls update() every tick.

const FLAME_AMOUNT := 280
const FLAME_LIFE_S := 0.42
const FLAME_SPEED := Vector2(850.0, 1250.0)    # px/s, min and max, at full power: a column of about 450 px, two and a half ship-lengths
const FLAME_SIZE := Vector2(6.0, 11.0)
const TRAIL_AMOUNT := 110
const TRAIL_LIFE_S := 3.6
const GROUND_AMOUNT := 160
const GROUND_LIFE_S := 2.8
const GROUND_SPEED := Vector2(70.0, 230.0)
const GROUND_REACH := 96.0                     # px: the exhaust reaches the ground below this height

var _flames: Array[CPUParticles2D] = []
var _trails: Array[CPUParticles2D] = []
var _ground: Array[CPUParticles2D] = []
var _puffs: Array[CPUParticles2D] = []


## `nozzles`: where each bell's exhaust leaves, in the ship's own space.
func build(nozzles: PackedVector2Array) -> void:
	var t := Game.t
	var puff := t.color_dim.lightened(0.25)
	for at in nozzles:
		# Smoke first, so the flame draws over it.
		var trail := _emitter(TRAIL_AMOUNT, TRAIL_LIFE_S)
		trail.local_coords = false                           # stays in the air where it was made
		trail.position = at
		trail.spread = 28.0
		trail.initial_velocity_min = 30.0
		trail.initial_velocity_max = 90.0
		trail.damping_min = 20.0
		trail.damping_max = 40.0
		trail.gravity = Vector2(0.0, -10.0)
		trail.scale_amount_min = 6.0
		trail.scale_amount_max = 14.0
		trail.color_ramp = _ramp([Color(puff, 0.0), puff, Color(puff, 0.0)], [0.0, 0.15, 1.0])
		_trails.append(trail)
	for at in nozzles:
		var flame := _emitter(FLAME_AMOUNT, FLAME_LIFE_S)
		flame.local_coords = true                            # a rigid column under the bell
		flame.position = at
		flame.spread = 4.0
		var widen := Curve.new()                             # the column spreads as it leaves the bell
		widen.add_point(Vector2(0.0, 0.7))
		widen.add_point(Vector2(1.0, 1.9))
		flame.scale_amount_curve = widen
		flame.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		flame.emission_rect_extents = Vector2(11.0, 1.0)
		flame.color_ramp = _ramp([t.color_astronaut, t.color_astronaut, t.color_line, Color(t.color_line, 0.0)], [0.0, 0.3, 0.65, 1.0])
		_flames.append(flame)
	for side: float in [-1.0, 1.0]:
		var g := _emitter(GROUND_AMOUNT, GROUND_LIFE_S)
		g.local_coords = false
		g.direction = Vector2(side, -0.12)
		g.spread = 14.0
		g.damping_min = 50.0
		g.damping_max = 110.0
		g.gravity = Vector2(0.0, -16.0)                      # it rolls out, slows, then lifts
		g.scale_amount_min = 4.0
		g.scale_amount_max = 10.0
		g.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		g.emission_rect_extents = Vector2(20.0, 3.0)
		g.color_ramp = _ramp([Color(puff, 0.0), puff, Color(puff, 0.0)], [0.0, 0.1, 1.0])
		_ground.append(g)
	for side: float in [-1.0, 1.0]:
		var p := _emitter(40, 1.4)                           # dust thrown out by a touchdown
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		p.direction = Vector2(side, -0.25)
		p.spread = 22.0
		p.damping_min = 60.0
		p.damping_max = 140.0
		p.gravity = Vector2(0.0, -10.0)
		p.scale_amount_min = 3.0
		p.scale_amount_max = 8.0
		p.color_ramp = _ramp([Color(puff, 0.0), puff, Color(puff, 0.0)], [0.0, 0.1, 1.0])
		_puffs.append(p)
	update(0.0, 0.0, Vector2.ZERO)


## `power` 0 to 1: how hard the engines burn. `height`: the ship's feet above the ground, px.
## `ground_at`: the point on the ground under the ship, in world space. `air`: air density
## there, 1 at the ground to 0 in space (smoke needs air to hang in).
func update(power: float, height: float, ground_at: Vector2, air: float = 1.0) -> void:
	var on := power > 0.01
	var size := 0.5 + 0.5 * power
	for f in _flames:
		f.emitting = on
		f.initial_velocity_min = FLAME_SPEED.x * (0.2 + 0.8 * power)
		f.initial_velocity_max = FLAME_SPEED.y * (0.2 + 0.8 * power)
		f.scale_amount_min = FLAME_SIZE.x * size
		f.scale_amount_max = FLAME_SIZE.y * size
	for s in _trails:
		s.emitting = on and air > 0.01
		s.modulate.a = clampf(air * 4.0, 0.0, 1.0)
		s.position.y = _flames[0].position.y + 260.0 * power     # the smoke begins where the flame is burning out
	var near := clampf(1.0 - height / GROUND_REACH, 0.0, 1.0) * power
	for i in _ground.size():
		var g := _ground[i]
		g.emitting = near > 0.01
		g.global_rotation = 0.0
		g.global_position = ground_at + Vector2((i * 2 - 1) * 30.0, -4.0)
		g.initial_velocity_min = GROUND_SPEED.x * (0.3 + 0.7 * near)
		g.initial_velocity_max = GROUND_SPEED.y * (0.3 + 0.7 * near)


## A burst of dust at a touchdown. `at`: the point on the ground, in world space. `strength` 0 to 1.
func puff(at: Vector2, strength: float) -> void:
	for i in _puffs.size():
		var p := _puffs[i]
		p.global_rotation = 0.0
		p.global_position = at + Vector2((i * 2 - 1) * 40.0, -3.0)
		p.initial_velocity_min = 60.0 * strength
		p.initial_velocity_max = 260.0 * strength
		p.restart()


func _emitter(amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.emitting = false
	p.direction = Vector2.DOWN
	p.gravity = Vector2.ZERO
	add_child(p)
	return p


func _ramp(colors: Array[Color], offsets: Array[float]) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	return g
