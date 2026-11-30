class_name JetFx extends Node2D
## The jetpack's exhaust (art pass 3): a short, bright flame at the backpack's nozzle while
## the jetpack fires, and smoke puffs left behind in the world, drifting and fading.
## A child of the Astronaut, placed before its sprite so the body draws over the flame.
## The Astronaut calls show_jet() every tick.

const FLAME_AMOUNT := 18
const FLAME_LIFE_S := 0.14
const SMOKE_AMOUNT := 14
const SMOKE_LIFE_S := 0.9

var _flame: CPUParticles2D
var _smoke: CPUParticles2D


func _ready() -> void:
	var t := Game.t
	# Flame: rides with the astronaut. White-hot at the nozzle, line colour further out, gone at the tip.
	_flame = _emitter(FLAME_AMOUNT, FLAME_LIFE_S)
	_flame.local_coords = true
	_flame.spread = 10.0
	_flame.initial_velocity_min = 70.0
	_flame.initial_velocity_max = 120.0
	_flame.scale_amount_min = 2.0
	_flame.scale_amount_max = 3.0
	_flame.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_flame.emission_rect_extents = Vector2(1.5, 0.5)
	_flame.color_ramp = _ramp([t.color_astronaut, t.color_line, Color(t.color_line, 0.0)], [0.0, 0.45, 1.0])
	# Smoke: stays where it was made, so it trails behind a moving astronaut.
	_smoke = _emitter(SMOKE_AMOUNT, SMOKE_LIFE_S)
	_smoke.local_coords = false
	_smoke.spread = 35.0
	_smoke.initial_velocity_min = 12.0
	_smoke.initial_velocity_max = 30.0
	_smoke.gravity = Vector2(0.0, -14.0)                 # it slows, then lifts a little
	_smoke.scale_amount_min = 2.0
	_smoke.scale_amount_max = 4.0
	var puff := t.color_dim.lightened(0.25)
	_smoke.color_ramp = _ramp([Color(puff, 0.0), puff, Color(puff, 0.0)], [0.0, 0.2, 1.0])


## `nozzle` is where the exhaust leaves the backpack, in the astronaut's own space.
## `slant`: how far the exhaust is turned from straight down, radians, clockwise: flying
## right it streams back to the left (Joey's son, 2026-11-29).
func show_jet(on: bool, nozzle: Vector2, slant: float = 0.0) -> void:
	var out := Vector2.DOWN.rotated(slant)
	_flame.emitting = on
	_smoke.emitting = on
	_flame.direction = out
	_smoke.direction = out
	_flame.position = nozzle
	_smoke.position = nozzle + out * 12.0                # the smoke starts where the flame ends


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
