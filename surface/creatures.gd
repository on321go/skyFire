class_name Creatures extends Node2D
## The Zappers (tech spec M3 section 8): small cave floaters that cost suit energy, never
## progress. Each has a post in open cave (CreaturePosts). It bobs there until a player
## comes within sight with nothing in the way, then drifts toward them through open air,
## slower than they run, and gives up at the end of its leash. A touch costs energy (less
## with a shield) and throws the astronaut back. Half a second of laser stuns it: it curls
## up, dims and hangs still for a while, harmless. Nothing is killed and nothing is saved:
## they are back at their posts on every load. One node moves and draws them all.

enum State { POST, CHASE, RETURN, STUNNED }

const HALF := 5.0                 # half its size for touching walls and players, px
const TOUCH_PX := 11.0            # this close to a player's middle is a touch
const BEAM_PX := 8.0              # this close to the beam counts as under it
const LOOK_EVERY := 6             # ticks between looks for a player (a line-of-sight walk)
const TOUCH_AGAIN_S := 1.6        # after a touch it backs off this long
const RETURN_SPEED := 0.6         # share of its speed going home
const BOB_PX := 2.0
const WAKE_TILES := 40.0          # further than this from every player it does nothing

class Zapper extends RefCounted:
	var post: Vector2             # world px, x canonical
	var pos: Vector2
	var state: int = 0
	var target: Astronaut
	var under_beam: float = 0.0
	var stunned_for: float = 0.0
	var rest: float = 0.0         # seconds until it may touch again
	var phase: float = 0.0

var list: Array[Zapper] = []
var _tick: int = 0
var _zap: AudioStreamPlayer
var _hush: AudioStreamPlayer


func _ready() -> void:
	for cell in CreaturePosts.find(Game.planet, Game.world_seed, Game.edits.sampler, Game.loot, Game.t.zapper_count):
		var z := Zapper.new()
		z.post = WorldCoords.cell_center_px(cell)
		z.pos = z.post
		z.phase = cell.x * 0.7 + cell.y * 1.3
		list.append(z)
	_zap = AudioStreamPlayer.new()
	_zap.stream = SfxBuilder.dull()
	add_child(_zap)
	_hush = AudioStreamPlayer.new()
	_hush.stream = SfxBuilder.chime()
	add_child(_hush)


func _physics_process(delta: float) -> void:
	_tick += 1
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	var tile := float(WorldCoords.TILE_PX)
	for z in list:
		var near := _nearest_player(z.pos)
		if near == null or Game.ring_distance(z.pos, near.position) > WAKE_TILES * tile:
			continue
		z.rest = maxf(0.0, z.rest - delta)
		# the laser: time under any player's beam adds up; off it, it drains away
		var lit_by := _beam_on(z)
		z.under_beam = z.under_beam + delta if lit_by != null else maxf(0.0, z.under_beam - delta)
		if z.state == State.STUNNED:
			z.stunned_for -= delta
			if z.stunned_for <= 0.0:
				z.state = State.RETURN
			continue
		if lit_by != null and z.under_beam >= t.zapper_stun_beam_s:
			z.state = State.STUNNED
			z.stunned_for = t.zapper_stun_s
			z.under_beam = 0.0
			z.target = null
			Events.creature_stunned.emit(lit_by.player_id)
			_play(_hush, 0.6)
			continue
		# who to go for: looked at a few times a second
		if _tick % LOOK_EVERY == 0:
			var seen: Astronaut = null
			if z.rest == 0.0 and Game.ring_distance(z.pos, z.post) <= t.zapper_leash_tiles * tile:
				seen = _sees(z, t.zapper_sight_tiles * tile)
			z.target = seen
			z.state = State.CHASE if seen != null else (State.POST if Game.ring_distance(z.pos, z.post) < 2.0 else State.RETURN)
		match z.state:
			State.CHASE:
				if z.target != null:
					var to := _toward(z.pos, z.target.position, ring)
					if to.length() <= TOUCH_PX:
						_touch(z, z.target, to)
					else:
						_drift(z, to.normalized() * t.zapper_speed * delta)
			State.RETURN:
				var home := _toward(z.pos, z.post, ring)
				_drift(z, home.limit_length(t.zapper_speed * RETURN_SPEED * delta))
		z.pos.x = fposmod(z.pos.x, ring)
	queue_redraw()


## A touch: energy, a shove, and the Zapper backs off for a moment.
func _touch(z: Zapper, player: Astronaut, to: Vector2) -> void:
	var t := Game.t
	var cost := t.zapper_hit_energy * player.stats.hit_scale
	player.set_energy(player.energy - cost)
	var away := to.normalized() if to.length() > 0.01 else Vector2.UP
	player.velocity = Vector2(away.x * t.zapper_knock, -absf(t.zapper_knock) * 0.6)
	z.rest = TOUCH_AGAIN_S
	z.target = null
	z.state = State.RETURN
	Events.player_hit.emit(player.player_id, cost)
	_play(_zap, 2.2)
	if t.haptics:
		Input.vibrate_handheld(t.haptic_ms * 3)


## Moves through open air only, one axis at a time, so it slides along a wall.
func _drift(z: Zapper, step: Vector2) -> void:
	if not Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x + step.x + signf(step.x) * HALF, z.pos.y))):
		z.pos.x += step.x
	if not Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + step.y + signf(step.y) * HALF))):
		z.pos.y += step.y


func _nearest_player(at: Vector2) -> Astronaut:
	var best: Astronaut = null
	var best_d := INF
	for p in Game.players:
		var d := Game.ring_distance(at, p.position)
		if d < best_d:
			best = p
			best_d = d
	return best


## The nearest player within `reach` px with no solid tile between.
func _sees(z: Zapper, reach: float) -> Astronaut:
	var ring := float(Game.planet.ring_px())
	var best: Astronaut = null
	var best_d := reach
	for p in Game.players:
		var to := _toward(z.pos, p.position, ring)
		if to.length() > best_d or to.length() < 0.01:
			continue
		if not GridRay.cast(z.pos, to.normalized(), to.length(), Game.is_solid)["hit"]:
			best = p
			best_d = to.length()
	return best


## The player whose beam is on this Zapper this tick, or null.
func _beam_on(z: Zapper) -> Astronaut:
	var ring := float(Game.planet.ring_px())
	for p in Game.players:
		var laser := p.laser()
		if not laser.beam_live:
			continue
		var a := _toward(z.pos, laser.beam_start, ring)       # the beam, seen from the Zapper
		var b := _toward(z.pos, laser.beam_stop, ring)
		var ab := b - a
		var along := 0.0 if ab.length_squared() < 0.01 else clampf(-a.dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (a + ab * along).length() <= BEAM_PX:
			return p
	return null


func _toward(a: Vector2, b: Vector2, ring: float) -> Vector2:
	return Vector2(fposmod(b.x - a.x + ring * 0.5, ring) - ring * 0.5, b.y - a.y)


func _play(p: AudioStreamPlayer, pitch: float) -> void:
	p.volume_db = Game.t.sfx_volume_db
	p.pitch_scale = pitch
	p.play()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tex := ArtProvider.texture(ArtProvider.ZAPPER)
	var size := float(CreatureBuilder.SIZE)
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var reach := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(size, size)
	var now := Time.get_ticks_msec() / 1000.0
	for z in list:
		var at := Vector2(z.pos.x + roundf((centre.x - z.pos.x) / ring) * ring, z.pos.y)
		if absf(at.x - centre.x) > reach.x or absf(at.y - centre.y) > reach.y:
			continue
		var frame := CreatureBuilder.Frame.STUNNED
		if z.state != State.STUNNED:
			at.y += BOB_PX * sin(now * 2.0 + z.phase)
			var beat := int(now * (6.0 if z.state == State.CHASE else 2.0) + z.phase) % 2
			frame = (CreatureBuilder.Frame.CHASE_A if z.state == State.CHASE else CreatureBuilder.Frame.DRIFT_A) + beat
		draw_texture_rect_region(tex, Rect2((at - Vector2(size, size) * 0.5).round(), Vector2(size, size)), Rect2(frame * size, 0.0, size, size))
