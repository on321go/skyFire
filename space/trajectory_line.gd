class_name TrajectoryLine extends Node2D
## The dotted line of tech spec M2 section 5: where the ship goes if the engines stay off
## from this moment. Recomputed ten times a second with Trajectory.predict(), which flies the
## same FlightModel.step() the ship does, and drawn in the strip view.
##   comes back down: line colour, a marker where it lands (if that is within the line's reach)
##   orbit, escape:   white
## `ending_changed` fires when the ending changes; the scene makes the moment of it.
## Placed before the ship in the scene, so the hull draws over the line's first dots.

signal ending_changed(ending: int, was: int)

const EVERY_TICKS := 6         # 60 Hz / 6: ten predictions a second
const DOT_GAP := 9.0           # screen px between dots
const DOT_SIZE := 2.0          # screen px
const CLEAR_OF_SHIP := 46.0    # screen px of line hidden at the ship's end
const MARK := 9.0              # screen px: half the width of the landing marker

## Off by default (Joey, 2026-11-16, after flying with it: the dotted line "ruins the focus
## on just flying the ship and exploring space"; tabled until there is a better way to show
## it). The prediction still runs, so `ending` and `ending_changed` keep working. L in the
## launch toy turns the dots on to look at them (debug builds).
var shown: bool = false
var ship: FlightShip
var def: FlightDef
## The last prediction's ending (Trajectory.Ending), or -1 while the ship stands on the ground.
var ending: int = -1

var _path := PackedVector2Array()      # strip space, x continuous from the ship's own
var _closed: bool = false
var _lands := Vector2.INF              # strip space; INF when there is no landing marker
var _tick: int = 0


func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % EVERY_TICKS != 0 or ship == null:
		return
	var was := ending
	if ship.state.landed:
		_path.clear()
		_lands = Vector2.INF
		ending = -1
	else:
		var p := Trajectory.predict(def, ship.state)
		_unroll(p)
		ending = p.ending
	if ending != was:
		ending_changed.emit(ending, was)


func _process(_delta: float) -> void:
	queue_redraw()


## Where the line meets the ground, along the strip (any lap); INF when it does not within
## its reach, or the ship stands on the ground.
func lands_x() -> float:
	return _lands.x if _lands != Vector2.INF else INF


## The predicted path from round the planet onto the strip, each point placed from the one
## before so the line never jumps a ring length at the seam (a lap of orbit is a ring long).
func _unroll(p: Trajectory.Prediction) -> void:
	_path.resize(p.points.size())
	var x := ship.strip.x
	var last := StripMap.to_strip(def, p.points[0]).x
	for i in p.points.size():
		var s := StripMap.to_strip(def, p.points[i])
		x += StripMap.dx(def, last, s.x)
		last = s.x
		_path[i] = Vector2(x, s.y)
	_closed = p.closed
	_lands = _path[_path.size() - 1] if p.lands_in_reach and p.ending == Trajectory.Ending.LANDS else Vector2.INF


func _draw() -> void:
	if not shown or _path.size() < 2:
		return
	var t := Game.t
	var zoom := get_viewport().canvas_transform.get_scale().x
	var color := t.color_line if ending == Trajectory.Ending.LANDS else t.color_astronaut
	var gap := DOT_GAP / zoom
	var half := DOT_SIZE * 0.5 / zoom
	var to_world := get_viewport().canvas_transform.affine_inverse()
	var view := Rect2(to_world * Vector2.ZERO, to_world.basis_xform(get_viewport_rect().size)).grow(gap)
	# The line was worked out up to a tenth of a second ago and the ship has moved on since:
	# start a little way along from wherever the hull is now.
	var hull := ship.position
	var skip := CLEAR_OF_SHIP / zoom
	# Dots are counted from the far end when the path lands, so they stay put on the ground
	# side while the ship eats them; otherwise from the ship.
	var total := 0.0
	if _lands != Vector2.INF:
		for i in _path.size() - 1:
			total += _path[i].distance_to(_path[i + 1])
	var along := fmod(total, gap) if total > 0.0 else 0.0
	var next := gap - along if along > 0.0 else 0.0
	for i in _path.size() - 1:
		var a := _path[i]
		var b := _path[i + 1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		if not view.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(gap)):
			next = fposmod(next - length, gap)           # off screen: keep the dots' rhythm, draw nothing
			continue
		var d := next
		while d < length:
			var at := a.lerp(b, d / length)
			if at.distance_to(hull) > skip:
				draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), color)
			d += gap
		next = d - length
	if _lands != Vector2.INF:
		var m := MARK / zoom
		var w := 2.0 / zoom
		draw_line(_lands + Vector2(-m, -m), _lands + Vector2(0.0, -w), t.color_astronaut, w)
		draw_line(_lands + Vector2(m, -m), _lands + Vector2(0.0, -w), t.color_astronaut, w)
		draw_line(_lands + Vector2(-m, -w * 0.5), _lands + Vector2(m, -w * 0.5), t.color_astronaut, w)
