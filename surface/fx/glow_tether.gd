class_name GlowTether extends Node2D
## The beam from a glow crystal to the astronaut it is recharging (Joey, 2026-11-26: his son
## "didn't notice the crystals recharging him ... a beam tethers the player to the crystal").
## A child of the Astronaut, made in its _ready. The Astronaut calls hold(cell) every tick a
## crystal gives it energy; the beam fades a moment after the last call.

const FADE_S := 0.25
const BEADS := 4                  # bright dots that run down the beam, crystal to astronaut
const BEAD_SPEED := 1.6           # beam lengths a second

var _cell := Vector2i.ZERO
var _left := 0.0                  # seconds of beam left
var _t := 0.0


func hold(cell: Vector2i) -> void:
	_cell = cell
	_left = FADE_S


func showing() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	_t += delta
	queue_redraw()


func _draw() -> void:
	if _left <= 0.0:
		return
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	var to := Vector2(_cell) * WorldCoords.TILE_PX + Vector2.ONE * WorldCoords.TILE_PX * 0.5 - global_position
	to.x = fposmod(to.x + ring * 0.5, ring) - ring * 0.5       # the short way round the ring
	var a := clampf(_left / FADE_S, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(_t * 9.0)
	draw_line(to, Vector2.ZERO, Color(t.color_astronaut, 0.3 * a), 6.0)
	draw_line(to, Vector2.ZERO, Color(t.color_astronaut, 0.9 * a * pulse), 2.0)
	for i in BEADS:
		var k := fposmod(_t * BEAD_SPEED + float(i) / BEADS, 1.0)
		draw_circle(to.lerp(Vector2.ZERO, k), 2.0, Color(t.color_line, a))
	draw_arc(to, 5.0 + 2.0 * pulse, 0.0, TAU, 16, Color(t.color_astronaut, 0.8 * a), 1.0)
