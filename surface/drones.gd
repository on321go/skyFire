class_name Drones extends Node2D
## The little robot drones that carry the big ship parts (Joey, 2026-11-19; tech spec M4
## section 4). They sleep inside the crashed ship's base section until all three buried
## sections are dug out (SectionState), then lift out of it one after another and from
## then on hover round it, their dock. One node moves and draws them all. Whether they
## are awake is read from the sections, so nothing of theirs is saved.
## Lifting and carrying are build steps 10 to 12: so far they only wake and idle.
## Sits after Creatures in the scene, so they draw over the terrain and the base.

const QUIET_TICKS := 30           # awake this early is a loaded game: no scene, no sound
const CHECK_TICKS := 10           # how often the sections are looked at while asleep
const RISE_S := 1.1               # a drone's climb out of the base to its place
const STAGGER_S := 0.5            # one starts this long after the one before
const HOVER_TILES := 4.0          # how far out from the top middle of the base they hang, sideways
const HOVER_FLAT := 0.4           # and how much of that upward: a low, wide fan, so they are in view from the ground beside the ship
const HOVER_CLEAR_PX := 9.0       # the lowest of them clears the hull by this much
const FAN_DEG := 70.0             # they fan out this far either side of straight up
const BOB_PX := 2.0
const SWAY_PX := 5.0
const BLINK_EVERY_S := 3.7
const BLINK_S := 0.12


class Drone extends RefCounted:
	var home: Vector2             # its place, from the dock
	var pos: Vector2              # where it is, in world px (canonical x)
	var phase: float
	var out_s: float              # seconds since it started to rise; negative: still inside


var list: Array[Drone] = []
var awake: bool = false
var _dock: Vector2                # the top middle of the base section, world px
var _ids: Array[StringName] = []
var _tick := 0
var _chime := AudioStreamPlayer.new()
var _chimed := 0


func _ready() -> void:
	_chime.stream = SfxBuilder.chime()
	add_child(_chime)
	var st := Game.edits.sampler.structures
	for i in range(1, st.placements.size()):
		_ids.append(st.placements[i].id)
	var base := st.find(&"base")
	_dock = WorldCoords.cell_to_px(base.cell) + Vector2(base.size.x * WorldCoords.TILE_PX * 0.5, 0.0)


func _physics_process(delta: float) -> void:
	_tick += 1
	if not awake:
		if _tick % CHECK_TICKS == 0 and Game.sections.all(_ids, SectionState.DUG_OUT):
			_wake(_tick > QUIET_TICKS)
		return
	var now := Game.now()
	for i in list.size():
		var d := list[i]
		d.out_s += delta
		if d.out_s < 0.0:
			continue
		if i >= _chimed:                             # a rising note as each one comes out
			_chimed = i + 1
			_chime.volume_db = Game.t.sfx_volume_db
			_chime.pitch_scale = 1.0 + 0.18 * i
			_chime.play()
		var k := minf(d.out_s / RISE_S, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)              # quick out of the hull, easing into place
		var hover := Vector2(SWAY_PX * sin(now * 0.6 + d.phase), BOB_PX * sin(now * 1.9 + d.phase * 2.0))
		d.pos = _dock + d.home * k + hover * k
	queue_redraw()


## `with_scene`: they are seen and heard coming out. Without it (a loaded game in which
## the sections were dug out long ago) they are simply at their places.
func _wake(with_scene: bool) -> void:
	awake = true
	var n := maxi(Game.t.drone_count, 1)
	for i in n:
		var d := Drone.new()
		var a := deg_to_rad(lerpf(-FAN_DEG, FAN_DEG, 0.5 if n == 1 else float(i) / (n - 1)))
		var reach := HOVER_TILES * WorldCoords.TILE_PX * (1.0 if i % 2 == 0 else 0.72)     # two rows, so they do not sit in a line
		d.home = Vector2(sin(a) * reach, -cos(a) * reach * HOVER_FLAT - HOVER_CLEAR_PX)
		d.phase = i * 1.7
		d.out_s = -STAGGER_S * i if with_scene else RISE_S
		d.pos = _dock
		list.append(d)
	_chimed = 0 if with_scene else n
	if with_scene:
		Events.drones_woke.emit()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or not awake:
		return
	var tex := ArtProvider.texture(ArtProvider.DRONE)
	var size := Vector2(DroneBuilder.SIZE)
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var now := Game.now()
	for d in list:
		if d.out_s < 0.0:
			continue
		var at := Vector2(d.pos.x + roundf((centre.x - d.pos.x) / ring) * ring, d.pos.y)
		var frame := DroneBuilder.Frame.BLINK if fmod(now + d.phase, BLINK_EVERY_S) < BLINK_S else DroneBuilder.Frame.OPEN
		draw_texture_rect_region(tex, Rect2((at - size * 0.5).round(), size), Rect2(frame * size.x, 0.0, size.x, size.y))
