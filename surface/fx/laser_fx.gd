class_name LaserFx extends Node2D
## Everything the laser makes you feel (tech spec section 7, "Feedback"): sparks while
## cutting, a spark and dull tone on tiles that are too hard, debris, click and chime on a
## break, haptics. Lives in world space; its Laser drives it.

const DEBRIS_POOL := 6
const SPARK_AMOUNT := 10          # spec: 8 to 12 live
const BLOCKED_AMOUNT := 5
const DULL_REPEAT_S := 0.3

var _sparks: CPUParticles2D
var _blocked: CPUParticles2D
var _debris: Array[CPUParticles2D] = []
var _next_debris: int = 0
var _click: AudioStreamPlayer
var _chime: AudioStreamPlayer
var _dull: AudioStreamPlayer
var _dull_in: float = 0.0


func _ready() -> void:
	top_level = true
	_sparks = _emitter(SPARK_AMOUNT, 0.22, Game.t.color_line)
	_sparks.spread = 55.0
	_sparks.initial_velocity_min = 25.0
	_sparks.initial_velocity_max = 70.0
	_sparks.gravity = Vector2(0.0, 220.0)
	_blocked = _emitter(BLOCKED_AMOUNT, 0.12, Game.t.color_astronaut)
	_blocked.spread = 80.0
	_blocked.initial_velocity_min = 15.0
	_blocked.initial_velocity_max = 35.0
	_blocked.gravity = Vector2.ZERO
	for i in DEBRIS_POOL:
		var d := _emitter(Game.t.fx_debris_ore, 0.55, Game.t.color_line)
		d.one_shot = true
		d.explosiveness = 1.0
		d.spread = 180.0
		d.gravity = Vector2(0.0, 520.0)
		_debris.append(d)
	_click = _player(SfxBuilder.click(), 4)
	_chime = _player(SfxBuilder.chime(), 2)
	_dull = _player(SfxBuilder.dull(), 1)


## Called every tick by the Laser. `point` is the beam end in world pixels.
func show_hit(delta: float, state: int, point: Vector2, dir: Vector2) -> void:
	_sparks.emitting = state == Laser.Hit.CUT
	_blocked.emitting = state == Laser.Hit.BLOCKED
	_dull_in = maxf(0.0, _dull_in - delta)
	if state == Laser.Hit.NONE:
		return
	var away := -dir
	_sparks.position = point
	_sparks.direction = away
	_blocked.position = point
	_blocked.direction = away
	if state == Laser.Hit.BLOCKED and _dull_in == 0.0:
		_dull_in = DULL_REPEAT_S
		_play(_dull, 1.0)


## A tile at world position `centre` just broke.
func burst(centre: Vector2, def: TileDef) -> void:
	var d := _debris[_next_debris]
	_next_debris = (_next_debris + 1) % DEBRIS_POOL
	d.position = centre
	d.amount = Game.t.fx_debris_ore if def.sparkle else Game.t.fx_debris
	d.color = Game.t.color_astronaut if def.sparkle else Game.t.color_line
	d.initial_velocity_min = 30.0
	d.initial_velocity_max = 120.0 if def.sparkle else 80.0
	d.restart()
	_play(_click, def.break_pitch)
	if def.sparkle:
		_play(_chime, 1.0)        # nothing to collect yet, but the reward moment exists
	if Game.t.haptics:
		Input.vibrate_handheld(Game.t.haptic_ms)


func _play(p: AudioStreamPlayer, pitch: float) -> void:
	p.volume_db = Game.t.sfx_volume_db
	p.pitch_scale = pitch
	p.play()


func _emitter(amount: int, lifetime: float, color: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.color = color
	p.emitting = false
	p.direction = Vector2.UP
	add_child(p)
	return p


func _player(stream: AudioStream, polyphony: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.max_polyphony = polyphony
	add_child(p)
	return p
