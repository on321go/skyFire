class_name ReentryFx extends Node2D
## The burn of re-entry (Joey, 2026-11-16): the air glowing and streaming round a ship that
## comes down out of space. A bright bow of light ahead of the ship, on the side it is
## travelling toward, and hot streaks torn back past the hull. First version.
## A sibling of the FlightShip placed before it, so the hull draws over it and the burn shows
## round the hull's edges. It stays unturned:
## the burn follows the way the ship is moving, not the way it is pointing.
## The scene calls update() every frame.

const BOW_RADIUS := 190.0      # px from the hull's middle: just clear of the hull on its leading side
const BOW_HALF_ANGLE := 1.2    # radians either side of the direction of travel
const STREAK_AMOUNT := 150
const STREAK_LIFE_S := 0.45

var _heat: float = 0.0
## Counts down the first frames, in which the burn is drawn once at an invisible strength.
## A graphics driver builds what it needs for an effect the first time that effect is drawn,
## which can stall a frame or more; better at the start on the pad than at the moment of re-entry.
var _warm: int = 4
var _dir := Vector2.DOWN       # the way the ship is moving on screen
var _streaks: CPUParticles2D


func _ready() -> void:
	var t := Game.t
	_streaks = CPUParticles2D.new()
	_streaks.amount = STREAK_AMOUNT
	_streaks.lifetime = STREAK_LIFE_S
	_streaks.emitting = false
	_streaks.local_coords = false                # left behind in the air as the ship drops past
	_streaks.direction = Vector2.RIGHT           # the emitter is turned to face back along the motion
	_streaks.spread = 16.0
	_streaks.gravity = Vector2.ZERO
	_streaks.initial_velocity_min = 60.0
	_streaks.initial_velocity_max = 220.0
	_streaks.scale_amount_min = 3.0
	_streaks.scale_amount_max = 7.0
	_streaks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_streaks.emission_rect_extents = Vector2(10.0, 175.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([t.color_astronaut, t.color_astronaut, t.color_line, Color(t.color_line, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	_streaks.color_ramp = g
	add_child(_streaks)


## `at`: the hull's middle. `motion`: the ship's velocity as it looks on screen. `heat` 0 to 1.
func update(at: Vector2, motion: Vector2, heat: float) -> void:
	position = at
	_heat = heat
	if _warm > 0:
		_warm -= 1
		_heat = maxf(heat, 0.04)
		heat = _heat
	if motion.length() > 1.0:
		_dir = motion.normalized()
	_streaks.emitting = heat > 0.03
	_streaks.position = _dir * (BOW_RADIUS * 0.8)
	_streaks.rotation = (-_dir).angle()
	_streaks.modulate.a = clampf(heat * 1.5, 0.0, 1.0) if _warm == 0 else 0.004
	modulate.a = 1.0 if _warm == 0 else 0.004
	queue_redraw()


func _draw() -> void:
	if _heat <= 0.03:
		return
	var t := Game.t
	var a := _dir.angle()
	# The bow: nested arcs ahead of the ship, the inner ones white-hot, flickering every frame.
	for i in 4:
		var r := BOW_RADIUS + i * 10.0 + randf_range(-3.0, 3.0)
		var half := BOW_HALF_ANGLE * (1.0 - i * 0.12) * randf_range(0.92, 1.0)
		var c := t.color_astronaut if i < 2 else t.color_line
		draw_arc(Vector2.ZERO, r, a - half, a + half, 28, Color(c, _heat * (0.9 - i * 0.2)), 5.0 - i)
	# A soft glow filling the bow
	var pts := PackedVector2Array([Vector2.ZERO])
	var cols := PackedColorArray([Color(t.color_line, 0.0)])
	for k in 13:
		var ang := a - BOW_HALF_ANGLE + BOW_HALF_ANGLE * 2.0 * k / 12.0
		pts.append(Vector2.from_angle(ang) * BOW_RADIUS)
		cols.append(Color(t.color_astronaut, _heat * 0.55 * (1.0 - absf(k - 6.0) / 6.5)))
	draw_polygon(pts, cols)
