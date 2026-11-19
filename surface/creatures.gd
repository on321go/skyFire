class_name Creatures extends Node2D
## The cave creatures (tech spec M3 section 8, much grown since): they cost suit energy or
## time, never progress. Each has a post in open cave (CreaturePosts). One node moves and
## draws them all. Nothing is saved: they are at their posts on every load.
##
## What they share: the laser pushes them back and makes them flash; half a second of beam
## stuns them for a while; enough beam in all pops them, leaving gel, and they are back at
## their post later. A touch costs energy (less with a shield).
##
##  - Zapper: floats. Drifts toward a player in sight through open air, slower than they
##    run, and gives up at the end of its leash. Stunned, it falls and lies flat. Some
##    posts hold a pack of them in ambush (Joey, 2026-11-18): curled up dim on the cave
##    roof like part of the rock until a player comes close, then all of them at once.
##  - Strider (Joey's): a blob of slime on the floor, dragged along by its legs: reach,
##    then pull. It leaves a sticky trail that slows the astronaut, and so does its touch.
##    Stunned, its legs fold in and it is a puddle.
##  - Roller (Joey's): an armoured roly-poly. It paces until it sees a player on its level,
##    curls up and rolls at them, faster than they run but only in a straight line. Rolled
##    up, the laser glances off. It stops when it hits something and lies unrolled and
##    dazed for a moment: that is when to beam it. Walking, it is harmless.
##  - Lure: lives in a cave wall and shows a purple glint, from further off than a real
##    part shows without a scan. Come close and it snaps. A scan shows it for what it is.
##    It cannot move, so it can be beamed from a distance; popped, it leaves a real part.
##  - Magpie: takes resources from the pack (never parts, never energy) and runs to its
##    nest. Stunning or popping it on the way makes it drop them; going to the nest gives
##    back everything it has taken, and something extra the first time. Nests are saved.
##  - Clinger: hangs from a cave roof and drops on a player passing under. Latched to the
##    pack it sips energy until the jetpack shakes it off; the laser cannot reach it there.
##  - Burrower: lives in the dirt just under the surface (the only one that does). It comes
##    for a player as a ripple along the ground, slower than running, comes up under them
##    and throws them in the air. It can only come up through dirt, so standing on rock,
##    ore or ice is safe. The ripple can be beamed.

enum Kind { ZAPPER, STRIDER, ROLLER, LURE, MAGPIE, CLINGER, BURROWER }
enum Cling { HANG, DROP, LATCHED, GROUND, RISE }
enum Burrow { HIDE, RIPPLE, UP }
enum Raid { HOME, OUT, BACK }
enum State { POST, CHASE, RETURN, STUNNED, GONE }
enum Roll { WALK, CURL, ROLL, DAZED }

const HALF := 5.0                 # half a creature's size for touching walls and players, px
const TOUCH_PX := 11.0            # this close to a player's middle is a touch
const BEAM_PX := 8.0              # this close to the beam counts as under it
const LOOK_EVERY := 6             # ticks between looks for a player (a line-of-sight walk)
const TOUCH_AGAIN_S := 1.6        # after a touch it leaves the player alone this long
const RETURN_SPEED := 0.6         # share of its speed going home
const BOB_PX := 2.0
const WAKE_TILES := 40.0          # further than this from every player it does nothing
const HURT_HEALS := 0.25          # beam time forgotten each second off the beam
const FLASH_HZ := 12.0            # how fast it flickers white under the beam
const POP_S := 0.35               # how long the burst shows
const SETTLE_TILES := 60          # how far down a ground creature looks for a floor when the world starts
# Zapper packs
const PACK_AWAKE_S := 12.0        # once woken a pack stays up this long after it last had someone to go for
const PACK_SPREAD_PX := 13.0      # how far apart a pack hangs
# Strider
const REACH_S := 0.45             # it stands still reaching this long
const DRAG_S := 0.55              # then drags itself this long
const TRAIL_STEP_PX := 6.0        # a piece of trail is laid every this far
const TRAIL_REACH := Vector2(9.0, 14.0)   # how near a piece of trail the astronaut's feet must be to stick
const SLIME_TOUCH_S := 2.5        # how long a Strider's touch slows him
# Roller
const PACE_PX := 18.0             # px/s walking
const PACE_TILES := 2.5           # how far from its post it paces
const CURL_S := 0.45              # the warning: it curls before it rolls
const ROLL_TILES := 16.0          # it unrolls after this far if nothing stopped it
const LEVEL_TILES := 1.5          # a player this near its own height is "on its level"
const KNOCK_HARD := 1.6           # a rolling hit throws further
# Lure
const LURE_OPEN_S := 1.2          # its mouth stays open this long after a snap
const LURE_REST_S := 3.0          # and it does not snap again for this long
const LURE_WALL_TILES := 3        # how far from its post it looks for a wall to live in
const LURE_SCAN_REACH := 2.5      # times the scanner's radius: a running scan this near shows it
# Clinger
const ROOF_TILES := 30            # how far up from its post it looks for a roof to hang from
const DROP_UNDER_TILES := 1.0     # a player this close to straight under it sets it off
const DROP_REACH_TILES := 9.0     # and no further below than this
const CLING_GROUND_S := 2.0       # how long it lies where it fell before going back up
const CLING_REST_S := 4.0         # after being shaken off it will not drop again this long
const RISE_SPEED := 50.0
# Burrower
const BURROW_KEEP_FROM_BASE := 30 # tiles
const BURROW_LEASH_TILES := 16.0
const BURROW_UP_S := 1.3          # how long it stands out of the ground
const BURROW_REST_S := 4.0
const BURROW_CLIMB_TILES := 6      # how steep a step in the ground a ripple can follow
const BURROW_LEVEL_TILES := 8.0   # a player this near its height can be gone for: the surface is steep
# Magpie
const NEST_PX := 20.0             # this close to a nest opens it
const GIVE_UP_S := 6.0            # a raid or a run home that takes longer than this is cut short
const NEST_BONUS: Dictionary[StringName, int] = {&"ore": 6, &"gel": 2}   # what a nest holds besides what was taken, the first time it is opened

class Creature extends RefCounted:
	var kind: int = 0
	var post: Vector2             # world px, x canonical
	var pos: Vector2
	var state: int = 0
	var target: Astronaut
	var under_beam: float = 0.0
	var stunned_for: float = 0.0
	var rest: float = 0.0         # seconds until it may touch again
	var hurt: float = 0.0         # beam time taken in all, toward popping
	var lit: bool = false         # under a beam this tick
	var glanced: bool = false     # a beam is on it but its shell turns it
	var fall: float = 0.0         # falling speed
	var grounded: bool = false    # resting on ground
	var gone_for: float = 0.0     # seconds until a popped one is back
	var phase: float = 0.0
	var facing: int = 1           # the way a ground creature is going: 1 right, -1 left
	var clock: float = 0.0        # the Strider's reach-and-drag cycle; the Roller's time in its mode
	var mode: int = 0             # Roll, for a Roller
	var rolled: float = 0.0       # px rolled so far
	var trail_at: Vector2         # where the Strider last laid trail
	var wall := Vector2i.ZERO     # the Lure's tile
	var out := Vector2.ZERO       # which way the Lure faces out of its wall
	var open_for: float = 0.0     # the Lure's mouth is open
	var shown: bool = false       # the Lure is seen for what it is
	var carry: Dictionary[StringName, int] = {}   # what a Magpie has on its back
	var nest_key: String = ""     # its nest in Game.nests
	var bonus_given: bool = false # its nest's extra has been handed out this session
	var pack: int = -1            # which ambush pack a Zapper belongs to; -1 for a lone one
	var awake: float = 0.0        # seconds a pack member stays up
	var hanging: bool = false     # curled on the roof, waiting

var list: Array[Creature] = []
var _tick: int = 0
var _zap: AudioStreamPlayer
var _hush: AudioStreamPlayer
var _pops: Array[Vector3] = []       # x, y and age of each burst
var _trail: Array[Vector3] = []      # x, y and age of each piece of slime


func _ready() -> void:
	var t := Game.t
	var posts := CreaturePosts.find(Game.planet, Game.world_seed, Game.edits.sampler, Game.loot, t.zapper_count)
	for i in posts.size():
		var cell := posts[i]
		var z := Creature.new()
		z.post = WorldCoords.cell_center_px(cell)
		z.phase = cell.x * 0.7 + cell.y * 1.3
		# Which kind lives here is the world's, like the post: the first two (the showpieces'
		# guards) and the rest of the Zappers' share float; the others walk.
		var roll := (LootGen._hash(Game.world_seed, cell, 21) % 1000) / 1000.0
		if i >= 2 and roll < t.strider_share:
			z.kind = Kind.STRIDER
		elif i >= 2 and roll < t.strider_share + t.roller_share:
			z.kind = Kind.ROLLER
		elif i >= 2 and roll < t.strider_share + t.roller_share + t.lure_share:
			z.kind = Kind.LURE if _lure_spot(z, cell) else Kind.ZAPPER      # no wall near: a Zapper lives here after all
		elif i >= 2 and roll < t.strider_share + t.roller_share + t.lure_share + t.magpie_share:
			z.kind = Kind.MAGPIE
			z.nest_key = "%d,%d" % [cell.x, cell.y]
		elif i >= 2 and roll < t.strider_share + t.roller_share + t.lure_share + t.magpie_share + t.clinger_share:
			z.kind = Kind.CLINGER if _roof_spot(z) else Kind.ZAPPER        # no roof over it: a Zapper after all
		if _walks(z):                                # a walker's post is the floor under the open cave
			z.post = _floor_under(z.post)
			z.grounded = true
			z.facing = 1 if int(roll * 1000.0) % 2 == 0 else -1
		z.pos = z.post
		z.trail_at = z.pos
		list.append(z)
		# A pack in ambush: this Zapper and its fellows hang from the roof over the post.
		var cave := z.post
		if z.kind == Kind.ZAPPER and i >= 2 and (LootGen._hash(Game.world_seed, cell, 22) % 1000) / 1000.0 < t.zapper_pack_share and _roof_spot(z):
			z.pos = z.post
			z.pack = i
			z.hanging = true
			for n in range(1, t.zapper_pack_size):
				var mate := Creature.new()
				mate.post = cave + Vector2(PACK_SPREAD_PX * ceili(n / 2.0) * (1 if n % 2 == 1 else -1), 0.0)
				if Game.is_solid(WorldCoords.px_to_cell(mate.post)) or not _roof_spot(mate):
					continue                         # no open cave with a roof over it just there
				mate.pos = mate.post
				mate.phase = z.phase + n * 1.9
				mate.pack = i
				mate.hanging = true
				list.append(mate)
	_add_burrowers(t)
	_zap = AudioStreamPlayer.new()
	_zap.stream = SfxBuilder.dull()
	add_child(_zap)
	_hush = AudioStreamPlayer.new()
	_hush.stream = SfxBuilder.chime()
	add_child(_hush)


## The Clinger's post is the roof over the open cave: it hangs just under it.
func _roof_spot(z: Creature) -> bool:
	var tile := float(WorldCoords.TILE_PX)
	var cell := WorldCoords.px_to_cell(z.post)
	for i in ROOF_TILES:
		if Game.is_solid(cell - Vector2i(0, i + 1)):
			z.post = Vector2(z.post.x, (cell.y - i) * tile + HALF)
			return true
	return false


## Burrowers do not live in caves: they are spread through the dirt at the surface, all
## round the planet, away from the base. A post is the top of a dirt tile under open sky.
func _add_burrowers(t: Tunables) -> void:
	var ring := Game.planet.ring_tiles()
	var base := Game.edits.sampler.structures.find(&"base")
	var home := 0 if base == null else base.cell.x + base.size.x / 2
	var made := 0
	for i in 400:
		if made >= t.burrower_count:
			break
		var x := home + LootGen._hash(Game.world_seed, Vector2i(i, 77), 41) % ring - ring / 2
		if absi(x - home) < BURROW_KEEP_FROM_BASE:
			continue
		var cell := Vector2i(WorldCoords.wrap_x(x, ring), Game.surface_y(x))
		if Game.tile(cell) != WorldGen.Tile.DIRT or Game.tile(cell - Vector2i(0, 1)) != WorldGen.Tile.AIR:
			continue
		var crowded := false                         # not two in the same stretch of ground
		for other in list:
			if other.kind == Kind.BURROWER and absf(other.post.x - WorldCoords.cell_center_px(cell).x) < 20.0 * WorldCoords.TILE_PX:
				crowded = true
		if crowded:
			continue
		var z := Creature.new()
		z.kind = Kind.BURROWER
		z.post = Vector2(WorldCoords.cell_center_px(cell).x, cell.y * float(WorldCoords.TILE_PX))
		z.pos = z.post
		z.phase = cell.x * 0.7
		list.append(z)
		made += 1


func _walks(z: Creature) -> bool:
	return z.kind == Kind.STRIDER or z.kind == Kind.ROLLER or z.kind == Kind.MAGPIE


## Finds the Lure a wall to live in: the nearest dirt or rock tile to its post with open
## air beside it. Its position is the face of that tile. False if there is none.
func _lure_spot(z: Creature, post: Vector2i) -> bool:
	var best_d := 9999
	for dy in range(-LURE_WALL_TILES, LURE_WALL_TILES + 1):
		for dx in range(-LURE_WALL_TILES, LURE_WALL_TILES + 1):
			var cell := post + Vector2i(dx, dy)
			var id := Game.tile(cell)
			if (id != WorldGen.Tile.DIRT and id != WorldGen.Tile.ROCK) or dx * dx + dy * dy >= best_d or Game.loot_at(cell) != null:
				continue
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
				if Game.tile(cell + side) == WorldGen.Tile.AIR:
					best_d = dx * dx + dy * dy
					z.wall = cell
					z.out = Vector2(side)
					break
	if best_d == 9999:
		return false
	z.post = WorldCoords.cell_center_px(z.wall) + z.out * (WorldCoords.TILE_PX * 0.5)
	return true


## Standing height on the first floor under a point (generated or dug).
func _floor_under(at: Vector2) -> Vector2:
	var tile := float(WorldCoords.TILE_PX)
	var cell := WorldCoords.px_to_cell(at)
	for i in SETTLE_TILES:
		if Game.is_solid(cell + Vector2i(0, i + 1)):
			return Vector2(at.x, (cell.y + i + 1) * tile - HALF - 1.0)
	return at


func _physics_process(delta: float) -> void:
	_tick += 1
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	var tile := float(WorldCoords.TILE_PX)
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].z += delta
		if _pops[i].z > POP_S:
			_pops.remove_at(i)
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i].z += delta
		if _trail[i].z > t.slime_trail_s:
			_trail.remove_at(i)
	_stick_players(t)
	for z in list:
		if z.state == State.GONE:                    # popped: back at its post in a while
			z.gone_for -= delta
			if z.gone_for <= 0.0:
				z.state = State.POST
				z.pos = z.post
				z.hurt = 0.0
				z.mode = Roll.WALK
				z.grounded = _walks(z)
			continue
		var near := _nearest_player(z.pos)
		if near == null or Game.ring_distance(z.pos, near.position) > WAKE_TILES * tile:
			continue
		z.rest = maxf(0.0, z.rest - delta)
		# the laser: time under any player's beam adds up; off it, it drains away
		var lit_by := _beam_on(z)
		if z.kind == Kind.CLINGER and z.mode == Cling.LATCHED:
			lit_by = null                            # on his back, where his own laser cannot reach
		if z.kind == Kind.BURROWER and z.mode == Burrow.HIDE:
			lit_by = null                            # deep in the dirt
		z.glanced = lit_by != null and z.kind == Kind.ROLLER and (z.mode == Roll.CURL or z.mode == Roll.ROLL) and z.state != State.STUNNED
		if z.glanced:
			lit_by = null                            # rolled up, its shell turns the beam
		z.under_beam = z.under_beam + delta if lit_by != null else maxf(0.0, z.under_beam - delta)
		z.lit = lit_by != null
		z.hurt = z.hurt + delta if z.lit else maxf(0.0, z.hurt - HURT_HEALS * delta)
		if z.lit and z.hurt >= t.zapper_pop_beam_s:
			_pop(z, lit_by)
			continue
		if z.lit and z.state != State.STUNNED:       # the beam shoves it along its own line
			var laser := lit_by.laser()
			var shove := (laser.beam_stop - laser.beam_start).normalized() * t.zapper_beam_push * delta
			if z.kind == Kind.ZAPPER:
				_drift(z, shove)
			elif _walks(z):
				_step(z, shove.x, false)
		if _walks(z) or ((z.kind == Kind.ZAPPER or z.kind == Kind.CLINGER) and z.state == State.STUNNED):
			_gravity(z, delta, t)                    # walkers always; a Zapper only when stunned
		if z.state == State.STUNNED:
			z.stunned_for -= delta
			if z.stunned_for <= 0.0:
				z.state = State.RETURN
				z.mode = Roll.WALK
				z.clock = 0.0
				if z.kind == Kind.ZAPPER:
					z.grounded = false
				if z.kind == Kind.CLINGER:
					z.mode = Cling.RISE
					z.grounded = false
				if z.kind == Kind.BURROWER:
					z.mode = Burrow.HIDE
					z.pos = z.post
					z.rest = BURROW_REST_S
			continue
		if lit_by != null and z.under_beam >= t.zapper_stun_beam_s:
			_stun(z, lit_by)
			continue
		match z.kind:
			Kind.ZAPPER:
				_zapper(z, delta, t, ring, tile)
			Kind.STRIDER:
				_strider(z, delta, t, ring, tile)
			Kind.ROLLER:
				_roller(z, delta, t, ring, tile)
			Kind.LURE:
				_lure(z, delta, t, ring, tile)
			Kind.MAGPIE:
				_magpie(z, delta, t, ring, tile)
			Kind.CLINGER:
				_clinger(z, delta, t, ring, tile)
			Kind.BURROWER:
				_burrower(z, delta, t, ring, tile)
		z.pos.x = fposmod(z.pos.x, ring)
	queue_redraw()


## Stunned: by half a second of beam, or by touching a shield that has its perk.
func _stun(z: Creature, by: Astronaut) -> void:
	z.state = State.STUNNED
	z.stunned_for = Game.t.zapper_stun_s
	z.fall = 0.0
	if z.kind == Kind.ZAPPER or z.kind == Kind.CLINGER:
		z.grounded = false
	z.under_beam = 0.0
	z.target = null
	_spill(z)                                        # a Magpie drops what it was carrying
	Events.creature_stunned.emit(by.player_id)
	_play(_hush, 0.6)


# --- the three kinds ---------------------------------------------------------------

func _zapper(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	if z.pack >= 0:                                  # one of a pack in ambush
		z.awake = maxf(0.0, z.awake - delta)
		if z.target != null:
			z.awake = maxf(z.awake, 3.0)
		z.hanging = z.awake == 0.0 and Game.ring_distance(z.pos, z.post) < 2.0
		if z.hanging:
			z.state = State.POST
			if _tick % LOOK_EVERY == 0 and z.rest == 0.0 and _sees(z, t.zapper_ambush_tiles * tile) != null:
				for mate in list:                    # one sees him: all of them drop
					if mate.pack == z.pack and mate.state != State.GONE:
						mate.awake = PACK_AWAKE_S
			return
		if z.awake == 0.0:                           # nobody left to go for: back to the roof
			z.target = null
			z.state = State.RETURN
			var up := _toward(z.pos, z.post, ring)
			_drift(z, up.limit_length(t.zapper_speed * RETURN_SPEED * delta))
			return
	if _tick % LOOK_EVERY == 0:                      # who to go for: looked at a few times a second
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
					_touch(z, z.target, to, t.zapper_pack_hit_energy if z.pack >= 0 else t.zapper_hit_energy, 1.0)
					if z.state != State.STUNNED:             # a shield with its perk has just stunned it
						z.state = State.RETURN
				else:
					_drift(z, to.normalized() * t.zapper_speed * delta)
		State.RETURN:
			var home := _toward(z.pos, z.post, ring)
			_drift(z, home.limit_length(t.zapper_speed * RETURN_SPEED * delta))


## Reach, then drag: it only moves in the second half of its cycle, toward a player it can
## see or else back to its post, and it lays slime where it has been.
func _strider(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	if _tick % LOOK_EVERY == 0:
		z.target = _sees(z, t.strider_sight_tiles * tile) if z.rest == 0.0 else null
		z.state = State.CHASE if z.target != null else State.RETURN
	var goal := z.post
	if z.target != null:
		goal = z.target.position
	var to := _toward(z.pos, goal, ring)
	if z.target != null and to.length() <= TOUCH_PX + 2.0:
		var caught := z.target
		_touch(z, caught, to, t.strider_hit_energy, 0.5)
		caught.slowed = maxf(caught.slowed, SLIME_TOUCH_S)       # its slime is on him
		return
	if absf(to.x) < tile * 0.5 and z.target == null:
		z.clock = 0.0                                # home: it rests, reaching
		return
	z.facing = 1 if to.x >= 0.0 else -1
	z.clock = fmod(z.clock + delta, REACH_S + DRAG_S)
	if z.clock >= REACH_S and z.grounded:
		_step(z, z.facing * t.strider_speed * delta, true)
		if z.pos.distance_to(z.trail_at) >= TRAIL_STEP_PX or absf(z.pos.x - z.trail_at.x) > 100.0:
			z.trail_at = z.pos
			_trail.append(Vector3(z.pos.x, z.pos.y + HALF, 0.0))


## Paces by its post; sees a player on its own level, curls, rolls, hits something, lies dazed.
func _roller(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	z.clock += delta
	match z.mode:
		Roll.WALK:
			if _tick % LOOK_EVERY == 0 and z.rest == 0.0 and z.grounded:
				var seen := _sees(z, t.roller_sight_tiles * tile)
				if seen != null and absf(seen.position.y - z.pos.y) <= LEVEL_TILES * tile:
					z.facing = 1 if _toward(z.pos, seen.position, ring).x >= 0.0 else -1
					z.mode = Roll.CURL
					z.clock = 0.0
					z.state = State.CHASE
					return
			z.state = State.POST
			var from_post := _toward(z.post, z.pos, ring).x
			if absf(from_post) > PACE_TILES * tile and signf(from_post) == z.facing:
				z.facing = -z.facing                 # far enough: turn back
			if z.grounded and not _step(z, z.facing * PACE_PX * delta, true):
				z.facing = -z.facing                 # a wall: turn round
		Roll.CURL:
			if z.clock >= CURL_S:
				z.mode = Roll.ROLL
				z.rolled = 0.0
		Roll.ROLL:
			var before := z.pos.x
			var went := _step(z, z.facing * t.roller_speed * delta, false)
			z.rolled += absf(z.pos.x - before)
			for p in Game.players:                   # it bowls into whoever is in its way
				var to := _toward(z.pos, p.position, ring)
				if z.rest == 0.0 and to.length() <= TOUCH_PX + 2.0:
					_touch(z, p, to, t.roller_hit_energy, KNOCK_HARD)
					went = false
			if z.state == State.STUNNED:             # it rolled into a shield with its perk
				z.mode = Roll.DAZED
				return
			if not went or z.rolled >= ROLL_TILES * tile:
				z.mode = Roll.DAZED                  # stopped: unrolled, on its back, and open to the beam
				z.clock = 0.0
				z.state = State.RETURN
		Roll.DAZED:
			if z.clock >= t.roller_dazed_s:
				z.mode = Roll.WALK
				z.clock = 0.0


## In its wall: seen for what it is by a running scan or a beam; snaps at whoever comes close.
func _lure(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	z.open_for = maxf(0.0, z.open_for - delta)
	z.shown = z.open_for > 0.0 or z.lit
	for p in Game.players:
		var to := _toward(z.pos, p.position, ring)
		if p.scan_left > 0.0 and to.length() <= p.stats.scanner_radius_tiles * LURE_SCAN_REACH * tile:
			z.shown = true
		if z.rest == 0.0 and to.length() <= t.lure_snap_tiles * tile:
			_touch(z, p, to, t.lure_hit_energy, 1.3)
			z.rest = LURE_REST_S
			z.open_for = LURE_OPEN_S
			z.shown = true


## At its nest until it sees a player with something in the pack; runs out, takes some, runs
## home and puts it in the nest. Whoever reaches the nest gets all of it back.
func _magpie(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	z.clock += delta
	for p in Game.players:                           # the nest: opened by walking up to it
		if Game.ring_distance(p.position, z.post) <= NEST_PX:
			_open_nest(z)
	match z.mode:
		Raid.HOME:
			z.state = State.POST
			var home := _toward(z.pos, z.post, ring)
			if absf(home.x) > 4.0 and z.grounded:
				z.facing = 1 if home.x >= 0.0 else -1
				_step(z, z.facing * t.magpie_speed * 0.5 * delta, true)
			elif z.rest == 0.0 and _tick % LOOK_EVERY == 0:
				var seen := _sees(z, t.magpie_sight_tiles * tile)
				if seen != null and _has_resources(seen):
					z.target = seen
					z.mode = Raid.OUT
					z.clock = 0.0
		Raid.OUT:
			z.state = State.CHASE
			if z.target == null or not _has_resources(z.target) or z.clock > GIVE_UP_S:
				z.mode = Raid.HOME
				z.target = null
				return
			var to := _toward(z.pos, z.target.position, ring)
			if to.length() <= TOUCH_PX + 2.0 and z.target.stats.has_perk(&"stun_back"):
				var guarded := z.target                  # the shield's perk: it gets nothing and is stunned
				z.mode = Raid.HOME
				z.rest = t.magpie_rest_s
				_stun(z, guarded)
				return
			if to.length() <= TOUCH_PX + 2.0:
				z.carry = z.target.pack.take_some(t.magpie_steal)
				Events.resources_stolen.emit(z.target.player_id)
				_play(_zap, 3.0)
				z.target = null
				z.mode = Raid.BACK
				z.clock = 0.0
				return
			z.facing = 1 if to.x >= 0.0 else -1
			if z.grounded:
				_step(z, z.facing * t.magpie_speed * delta, true)
		Raid.BACK:
			z.state = State.RETURN
			var home := _toward(z.pos, z.post, ring)
			if absf(home.x) <= 4.0 or z.clock > GIVE_UP_S:
				if z.clock > GIVE_UP_S:
					z.pos = z.post                   # it knows a way home that you do not
				_stash(z)
				z.mode = Raid.HOME
				z.rest = t.magpie_rest_s
				return
			z.facing = 1 if home.x >= 0.0 else -1
			if z.grounded:
				_step(z, z.facing * t.magpie_speed * delta, true)


## Hangs; drops on a player passing under; latched, it sips energy until the jetpack shakes
## it off; then it lies where it fell a moment and goes back up to its roof.
func _clinger(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	match z.mode:
		Cling.HANG:
			z.state = State.POST
			if z.rest > 0.0 or _tick % LOOK_EVERY != 0:
				return
			for p in Game.players:
				var to := _toward(z.pos, p.position, ring)
				if absf(to.x) <= DROP_UNDER_TILES * tile and to.y > 0.0 and to.y <= DROP_REACH_TILES * tile \
						and not GridRay.cast(z.pos, to.normalized(), to.length(), Game.is_solid)["hit"]:
					z.mode = Cling.DROP
					z.target = p
					z.fall = 0.0
					z.state = State.CHASE
		Cling.DROP:
			z.fall = minf(z.fall + Game.planet.gravity * delta, t.max_fall * 1.3)
			if z.target != null:                     # it steers a little as it falls
				z.pos.x += clampf(_toward(z.pos, z.target.position, ring).x, -40.0 * delta, 40.0 * delta)
			for p in Game.players:
				if _toward(z.pos, p.position, ring).length() <= TOUCH_PX:
					Events.player_hit.emit(p.player_id, 0.0)
					_play(_zap, 1.6)
					if p.stats.has_perk(&"stun_back"):         # it cannot hold on to that shield
						z.mode = Cling.GROUND
						z.clock = 0.0
						z.rest = CLING_REST_S
						_stun(z, p)
						return
					z.mode = Cling.LATCHED
					z.target = p
					z.clock = 0.0
					return
			if Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + z.fall * delta + HALF + 1.0))):
				z.pos.y = floorf((z.pos.y + z.fall * delta + HALF + 1.0) / tile) * tile - HALF - 1.0
				z.mode = Cling.GROUND                # missed
				z.clock = 0.0
			else:
				z.pos.y += z.fall * delta
		Cling.LATCHED:
			if z.target == null:
				z.mode = Cling.GROUND
				return
			z.pos = z.target.position + Vector2(-z.target.facing * 4.0, -7.0)
			z.target.set_energy(z.target.energy - t.clinger_drain * z.target.stats.hit_scale * delta)
			z.clock = z.clock + delta if z.target.jetting else maxf(0.0, z.clock - delta * 0.5)
			if z.clock >= t.clinger_shake_s:         # shaken off
				z.mode = Cling.GROUND
				z.target = null
				z.clock = 0.0
				z.fall = 0.0
				z.rest = CLING_REST_S
				_play(_hush, 1.0)
		Cling.GROUND:
			z.state = State.RETURN
			if not Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + HALF + 2.0))):
				z.fall = minf(z.fall + Game.planet.gravity * delta, t.max_fall)
				z.pos.y += z.fall * delta
				return
			z.clock += delta
			if z.clock >= CLING_GROUND_S:
				z.mode = Cling.RISE
				z.clock = 0.0
		Cling.RISE:
			z.state = State.RETURN
			z.clock += delta
			var home := _toward(z.pos, z.post, ring)
			if home.length() <= 3.0 or z.clock > GIVE_UP_S:
				z.pos = z.post
				z.mode = Cling.HANG
				return
			_drift(z, home.limit_length(RISE_SPEED * delta))


## The top of the ground at a column, looked for near a height: where a ripple can be.
## NAN if there is none within reach (a cliff or a pit: it waits at the edge).
func _ground_top(x: float, near_y: float) -> float:
	var tile := float(WorldCoords.TILE_PX)
	var cell := WorldCoords.px_to_cell(Vector2(x, near_y))
	for dy in range(-BURROW_CLIMB_TILES, BURROW_CLIMB_TILES + 1):
		var c := cell + Vector2i(0, dy)
		if Game.is_solid(c) and not Game.is_solid(c - Vector2i(0, 1)):
			return c.y * tile
	return NAN


## It can travel under any ground but only come up through dirt: standing on rock, ore or
## ice is safe from it.
func _dirt_at(x: float, top: float) -> bool:
	return not is_nan(top) and Game.tile(WorldCoords.px_to_cell(Vector2(x, top + 1.0))) == WorldGen.Tile.DIRT


## Hidden in the dirt; a ripple along the ground toward a player standing on dirt; up under
## them, a toss, and down again.
func _burrower(z: Creature, delta: float, t: Tunables, ring: float, tile: float) -> void:
	match z.mode:
		Burrow.HIDE:
			z.state = State.POST
			if z.rest > 0.0 or _tick % LOOK_EVERY != 0:
				return
			for p in Game.players:
				var to := _toward(z.pos, p.position, ring)
				if absf(to.x) <= t.burrower_sight_tiles * tile and absf(to.y) <= BURROW_LEVEL_TILES * tile and p.is_on_floor() \
						and _dirt_at(p.position.x, _ground_top(p.position.x, p.position.y)):
					z.target = p
					z.mode = Burrow.RIPPLE
					z.state = State.CHASE
		Burrow.RIPPLE:
			var lost := z.target == null or absf(_toward(z.post, z.pos, ring).x) > BURROW_LEASH_TILES * tile
			if not lost:
				var to := _toward(z.pos, z.target.position, ring)
				lost = absf(to.x) > t.burrower_sight_tiles * tile * 1.5
				if not lost and absf(to.x) <= 5.0 and z.target.is_on_floor() and absf(z.target.position.y + Astronaut.HALF_H - z.pos.y) <= 8.0 \
						and _dirt_at(z.pos.x, z.pos.y):
					var caught := z.target               # under his feet: up it comes
					_touch(z, caught, Vector2(0.3 * z.facing, -1.0), t.burrower_hit_energy, 0.6)
					caught.velocity.y = -t.burrower_toss
					z.mode = Burrow.UP
					z.clock = 0.0
					return
				if not lost:
					z.facing = 1 if to.x >= 0.0 else -1
					var x := z.pos.x + z.facing * t.burrower_speed * delta
					var top := _ground_top(x, z.pos.y - 1.0)
					if not is_nan(top) and absf(to.x) > 2.0:     # a cliff or a pit: it waits at the edge
						z.pos = Vector2(x, top)
			if lost:
				z.mode = Burrow.HIDE
				z.target = null
				z.pos = z.post
				z.rest = BURROW_REST_S * 0.5
		Burrow.UP:
			z.state = State.RETURN
			z.clock += delta
			if z.clock >= BURROW_UP_S:
				z.mode = Burrow.HIDE
				z.pos = z.post
				z.rest = BURROW_REST_S


func _has_resources(p: Astronaut) -> bool:
	for kind in Pack.RESOURCES:
		if p.pack.resource(kind) > 0:
			return true
	return false


## What it carries goes into its nest (Game.nests, which is saved).
func _stash(z: Creature) -> void:
	if z.carry.is_empty():
		return
	var nest: Dictionary = Game.nests.get(z.nest_key, {})
	for kind: StringName in z.carry:
		nest[String(kind)] = int(nest.get(String(kind), 0)) + z.carry[kind]
	Game.nests[z.nest_key] = nest
	z.carry.clear()
	Save.request_save()


## What it carries falls where it is (stunned or popped on the way home).
func _spill(z: Creature) -> void:
	var pickups := get_node_or_null("../Pickups") as Pickups
	if pickups != null:
		for kind: StringName in z.carry:
			pickups.drop_resource(kind, z.carry[kind], z.pos)
	z.carry.clear()


## Everything the nest holds comes out as pickups, with its extra the first time.
func _open_nest(z: Creature) -> void:
	var nest: Dictionary = Game.nests.get(z.nest_key, {})
	if nest.is_empty() and z.bonus_given:
		return
	var pickups := get_node_or_null("../Pickups") as Pickups
	if pickups == null:
		return
	for kind: Variant in nest:
		if Pack.RESOURCES.has(StringName(str(kind))) and int(nest[kind]) > 0:
			pickups.drop_resource(StringName(str(kind)), int(nest[kind]), z.post)
	Game.nests.erase(z.nest_key)
	if not z.bonus_given:
		z.bonus_given = true
		for kind: StringName in NEST_BONUS:
			pickups.drop_resource(kind, NEST_BONUS[kind], z.post)
	Save.request_save()
	_play(_hush, 1.2)


# --- what they share ---------------------------------------------------------------

## Whoever stands in fresh slime is slowed for as long as they stay in it.
func _stick_players(_t: Tunables) -> void:
	if _trail.is_empty():
		return
	var ring := float(Game.planet.ring_px())
	for p in Game.players:
		if not p.is_on_floor():
			continue
		var feet := p.position + Vector2(0.0, Astronaut.HALF_H)
		for piece in _trail:
			var to := _toward(feet, Vector2(piece.x, piece.y), ring)
			if absf(to.x) <= TRAIL_REACH.x and absf(to.y) <= TRAIL_REACH.y:
				p.slowed = maxf(p.slowed, 0.25)
				break


## Enough beam: it bursts, leaves gel where it was, and is gone until it comes back at its post.
func _pop(z: Creature, by: Astronaut) -> void:
	var t := Game.t
	_pops.append(Vector3(z.pos.x, z.pos.y, 0.0))
	var pickups := get_node_or_null("../Pickups") as Pickups
	if pickups != null:
		var gel: int = [t.zapper_gel, t.strider_gel, t.roller_gel, t.lure_gel, t.magpie_gel, t.clinger_gel, t.burrower_gel][z.kind]
		for i in gel:
			pickups.drop_resource(&"gel", 1, z.pos + z.out * 10.0)
		if z.kind == Kind.LURE:                      # the false glint turns out to hold a real part: green or blue
			var h := LootGen._hash(Game.world_seed, z.wall, 33)
			var lure_rarity := Rarity.RARE if (h >> 8) % 5 < 2 else Rarity.UNCOMMON
			pickups.drop_item(Item.make(LootGen.kind_for(h >> 12, lure_rarity), lure_rarity), z.pos + z.out * 10.0)
	_spill(z)
	z.state = State.GONE
	z.gone_for = t.zapper_respawn_s
	z.target = null
	z.lit = false
	Events.creature_popped.emit(by.player_id)
	_play(_hush, 1.5)
	if t.haptics:
		Input.vibrate_handheld(t.haptic_ms * 2)


## A touch: energy (less with a shield), a shove, and it leaves the player alone for a moment.
func _touch(z: Creature, player: Astronaut, to: Vector2, energy: float, knock: float) -> void:
	var t := Game.t
	var cost := energy * player.stats.hit_scale
	player.set_energy(player.energy - cost)
	var away := to.normalized() if to.length() > 0.01 else Vector2.UP
	player.velocity = Vector2(away.x * t.zapper_knock * knock, -absf(t.zapper_knock) * 0.6 * knock)
	z.rest = TOUCH_AGAIN_S
	z.target = null
	Events.player_hit.emit(player.player_id, cost)
	if player.stats.has_perk(&"stun_back") and z.kind != Kind.BURROWER:
		_stun(z, player)                             # the shield's perk: what touches it is stunned (the Burrower is already going back down)
	_play(_zap, 2.2)
	if t.haptics:
		Input.vibrate_handheld(t.haptic_ms * 3)


## A floater's move: through open air only, one axis at a time, so it slides along a wall.
func _drift(z: Creature, step: Vector2) -> void:
	if not Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x + step.x + signf(step.x) * HALF, z.pos.y))):
		z.pos.x += step.x
	if not Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + step.y + signf(step.y) * HALF))):
		z.pos.y += step.y


## A walker's move along the ground. Climbs a single tile if `climb`. False if a wall stopped it.
func _step(z: Creature, dx: float, climb: bool) -> bool:
	if dx == 0.0:
		return true
	var ahead := Vector2(z.pos.x + dx + signf(dx) * HALF, z.pos.y)
	if not Game.is_solid(WorldCoords.px_to_cell(ahead)):
		z.pos.x += dx
		return true
	var tile := float(WorldCoords.TILE_PX)
	if climb and z.grounded and not Game.is_solid(WorldCoords.px_to_cell(ahead - Vector2(0.0, tile))) \
			and not Game.is_solid(WorldCoords.px_to_cell(z.pos - Vector2(0.0, tile))):
		z.pos.y -= tile
		z.pos.x = ahead.x + signf(dx)                # up and onto the step, so it has ground under it
		return true
	return false


## Falls until something is under it, and rests there.
func _gravity(z: Creature, delta: float, t: Tunables) -> void:
	var tile := float(WorldCoords.TILE_PX)
	if z.grounded and Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + HALF + 2.0))):
		return
	z.grounded = false
	z.fall = minf(z.fall + Game.planet.gravity * delta, t.max_fall)
	var down := z.fall * delta
	if Game.is_solid(WorldCoords.px_to_cell(Vector2(z.pos.x, z.pos.y + down + HALF + 1.0))):
		z.pos.y = floorf((z.pos.y + down + HALF + 1.0) / tile) * tile - HALF - 1.0
		z.grounded = true
		z.fall = 0.0
	else:
		z.pos.y += down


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
func _sees(z: Creature, reach: float) -> Astronaut:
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


## The player whose beam is on this creature this tick, or null.
func _beam_on(z: Creature) -> Astronaut:
	var ring := float(Game.planet.ring_px())
	for p in Game.players:
		var laser := p.laser()
		if not laser.beam_live:
			continue
		var a := _toward(z.pos, laser.beam_start, ring)       # the beam, seen from the creature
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


# --- drawing -----------------------------------------------------------------------

func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var reach := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(32.0, 32.0)
	var now := Time.get_ticks_msec() / 1000.0
	for piece in _trail:                             # slime: dim dashes on the floor, thinning as they dry
		var at := Vector2(piece.x + roundf((centre.x - piece.x) / ring) * ring, piece.y)
		if absf(at.x - centre.x) > reach.x or absf(at.y - centre.y) > reach.y:
			continue
		draw_rect(Rect2((at - Vector2(3.0, 0.0)).round(), Vector2(5.0, 1.0)), Color(t.color_line, 0.8 * (1.0 - piece.z / t.slime_trail_s)))
	for pop in _pops:                                # a burst: dots flying out and fading
		var mid := Vector2(pop.x + roundf((centre.x - pop.x) / ring) * ring, pop.y)
		var k := pop.z / POP_S
		for i in 10:
			var a := TAU * i / 10.0
			draw_rect(Rect2((mid + Vector2(cos(a), sin(a)) * (4.0 + 22.0 * k)).floor(), Vector2(2.0, 2.0)), Color(t.color_astronaut, 1.0 - k))
	for z in list:
		if z.state == State.GONE:
			continue
		var at := Vector2(z.pos.x + roundf((centre.x - z.pos.x) / ring) * ring, z.pos.y)
		if absf(at.x - centre.x) > reach.x or absf(at.y - centre.y) > reach.y:
			continue
		var white := false
		if z.lit:                                    # under the beam: it flickers white and shudders
			at += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).round()
			white = int(now * FLASH_HZ) % 2 == 0
		match z.kind:
			Kind.ZAPPER:
				_draw_zapper(z, at, white, now)
			Kind.STRIDER:
				_draw_strider(z, at, white)
			Kind.ROLLER:
				_draw_roller(z, at, white, now)
			Kind.LURE:
				_draw_lure(z, at, white, now)
			Kind.MAGPIE:
				_draw_magpie(z, at, white, now, centre, ring)
			Kind.CLINGER:
				_draw_clinger(z, at, white)
			Kind.BURROWER:
				_draw_burrower(z, at, white, now)
		if z.glanced:                                # the beam turned by its shell: a white spark
			draw_rect(Rect2((at + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 2.0))).round(), Vector2(2.0, 2.0)), t.color_astronaut)


func _draw_zapper(z: Creature, at: Vector2, white: bool, now: float) -> void:
	var tex := ArtProvider.texture(ArtProvider.ZAPPER_HIT if white else ArtProvider.ZAPPER)
	var size := float(CreatureBuilder.SIZE)
	var frame := CreatureBuilder.Frame.FLAT if z.grounded and z.state == State.STUNNED else CreatureBuilder.Frame.STUNNED
	if z.state != State.STUNNED and not z.hanging:     # hanging in ambush it is the same dim curl as a stunned one, still, on the roof
		at.y += BOB_PX * sin(now * 2.0 + z.phase)
		var beat := int(now * (6.0 if z.state == State.CHASE else 2.0) + z.phase) % 2
		frame = (CreatureBuilder.Frame.CHASE_A if z.state == State.CHASE else CreatureBuilder.Frame.DRIFT_A) + beat
	var lift := HALF + 1.0 - size * 0.5 if frame == CreatureBuilder.Frame.FLAT else 0.0     # the flat frame sits on the ground under it
	draw_texture_rect_region(tex, Rect2((at - Vector2(size, size) * 0.5 + Vector2(0.0, lift)).round(), Vector2(size, size)), Rect2(frame * size, 0.0, size, size))


## Drawn facing right; mirrored when it goes left. The blob's middle stands on its position.
func _draw_strider(z: Creature, at: Vector2, white: bool) -> void:
	var tex := ArtProvider.texture(ArtProvider.STRIDER_HIT if white else ArtProvider.STRIDER)
	var size := Vector2(CreatureBuilder.STRIDER_SIZE)
	var frame := CreatureBuilder.StriderFrame.PUDDLE
	if z.state != State.STUNNED:
		frame = CreatureBuilder.StriderFrame.DRAG if z.clock >= REACH_S else CreatureBuilder.StriderFrame.REACH
	draw_set_transform(Vector2(at.x, at.y + HALF + 1.0).round(), 0.0, Vector2(z.facing, 1.0))
	draw_texture_rect_region(tex, Rect2(Vector2(-CreatureBuilder.STRIDER_BODY_X, -size.y), size), Rect2(frame * size.x, 0.0, size.x, size.y))
	draw_set_transform(Vector2.ZERO)


## Drawn facing left; mirrored when it goes right. Its feet stand on the ground under it.
func _draw_roller(z: Creature, at: Vector2, white: bool, now: float) -> void:
	var tex := ArtProvider.texture(ArtProvider.ROLLER_HIT if white else ArtProvider.ROLLER)
	var size := Vector2(CreatureBuilder.ROLLER_SIZE)
	var frame := CreatureBuilder.RollerFrame.BACK
	var fade := 1.0
	if z.state == State.STUNNED:
		fade = 0.55
	elif z.mode == Roll.WALK:
		frame = CreatureBuilder.RollerFrame.WALK_A + int(now * 4.0 + z.phase) % 2
	elif z.mode == Roll.CURL or z.mode == Roll.ROLL:
		frame = CreatureBuilder.RollerFrame.BALL_A + int(now * (14.0 if z.mode == Roll.ROLL else 3.0)) % 2
	draw_set_transform(Vector2(at.x, at.y + HALF + 1.0).round(), 0.0, Vector2(-z.facing, 1.0))
	draw_texture_rect_region(tex, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(frame * size.x, 0.0, size.x, size.y), Color(1.0, 1.0, 1.0, fade))
	draw_set_transform(Vector2.ZERO)


## Unseen, it is only its glint: a purple cross on its wall, for anyone within its shine.
## Seen (by a scan, a beam or its own snap) it is a mouth in the wall with the glint on a stalk.
func _draw_lure(z: Creature, at: Vector2, white: bool, now: float) -> void:
	var t := Game.t
	if z.state != State.STUNNED and not z.shown:
		var near := _nearest_player(z.pos)
		if near == null or Game.ring_distance(z.pos, near.position) > t.lure_shine_tiles * WorldCoords.TILE_PX:
			return
		var mid := (at - z.out * (WorldCoords.TILE_PX * 0.5)).floor()      # the middle of its tile, where a part's glint would be
		var arm := 3.0 if sin(TAU * 1.6 * now + z.phase) > 0.0 else 2.0
		draw_rect(Rect2(mid - Vector2(arm + 1.0, arm + 1.0), Vector2(arm * 2.0 + 3.0, arm * 2.0 + 3.0)), t.color_bg)
		draw_rect(Rect2(mid - Vector2(arm, 0.0), Vector2(arm * 2.0 + 1.0, 1.0)), t.color_epic)
		draw_rect(Rect2(mid - Vector2(0.0, arm), Vector2(1.0, arm * 2.0 + 1.0)), t.color_epic)
		draw_rect(Rect2(mid, Vector2.ONE), t.color_astronaut)
		return
	var tex := ArtProvider.texture(ArtProvider.LURE_HIT if white else ArtProvider.LURE)
	var size := Vector2(CreatureBuilder.LURE_SIZE)
	var frame := CreatureBuilder.LureFrame.OUT
	if z.state != State.STUNNED:
		frame = CreatureBuilder.LureFrame.OPEN if z.open_for > 0.0 else CreatureBuilder.LureFrame.SHUT
	draw_texture_rect_region(tex, Rect2((at + z.out * 5.0 - size * 0.5).round(), size), Rect2(frame * size.x, 0.0, size.x, size.y))


## Drawn facing left; mirrored when it goes right. Its nest is a few twigs at its post,
## with a bright speck in it while it holds something.
func _draw_magpie(z: Creature, at: Vector2, white: bool, now: float, centre: Vector2, ring: float) -> void:
	var t := Game.t
	var nest := Vector2(z.post.x + roundf((centre.x - z.post.x) / ring) * ring, z.post.y + HALF + 1.0).round()
	for i in 5:
		draw_rect(Rect2(nest + Vector2(-8.0 + i * 4.0, -2.0 - (i % 2)), Vector2(3.0, 1.0)), t.color_dim.lightened(0.3))
	draw_rect(Rect2(nest + Vector2(-7.0, -1.0), Vector2(15.0, 1.0)), t.color_dim.lightened(0.3))
	if Game.nests.has(z.nest_key) or not z.bonus_given:
		draw_rect(Rect2(nest + Vector2(-1.0, -4.0), Vector2(2.0, 2.0)), t.color_astronaut)
	var tex := ArtProvider.texture(ArtProvider.MAGPIE_HIT if white else ArtProvider.MAGPIE)
	var size := Vector2(CreatureBuilder.MAGPIE_SIZE)
	var frame := CreatureBuilder.MagpieFrame.BACK
	if z.state != State.STUNNED:
		var moving := z.mode != Raid.HOME or absf(z.pos.x - z.post.x) > 4.0
		var beat := int(now * 10.0) % 2 if moving else 0
		frame = (CreatureBuilder.MagpieFrame.RUN_A if z.carry.is_empty() else CreatureBuilder.MagpieFrame.CARRY_A) + beat
	draw_set_transform(Vector2(at.x, at.y + HALF + 1.0).round(), 0.0, Vector2(-z.facing, 1.0))
	draw_texture_rect_region(tex, Rect2(Vector2(-size.x * 0.5, -size.y), size), Rect2(frame * size.x, 0.0, size.x, size.y))
	draw_set_transform(Vector2.ZERO)


func _draw_clinger(z: Creature, at: Vector2, white: bool) -> void:
	var tex := ArtProvider.texture(ArtProvider.CLINGER_HIT if white else ArtProvider.CLINGER)
	var size := Vector2(CreatureBuilder.CLINGER_SIZE)
	var frame := CreatureBuilder.ClingerFrame.LIMP
	if z.state != State.STUNNED and z.mode != Cling.GROUND:
		frame = CreatureBuilder.ClingerFrame.HANG if z.mode == Cling.HANG or z.mode == Cling.RISE else CreatureBuilder.ClingerFrame.DROP
	draw_texture_rect_region(tex, Rect2((at - size * 0.5).round(), size), Rect2(frame * size.x, 0.0, size.x, size.y))


## Hidden, nothing. As a ripple: three small humps travelling along the ground with a
## little dust thrown up. Up: the worm standing out of the ground, its mouth opening.
func _draw_burrower(z: Creature, at: Vector2, white: bool, now: float) -> void:
	var t := Game.t
	if z.state != State.STUNNED and z.mode == Burrow.HIDE:
		return
	if z.state != State.STUNNED and z.mode == Burrow.RIPPLE:
		var c := t.color_astronaut if white else t.color_line
		for i in 3:
			var hump := at + Vector2((i - 1) * 5.0 * z.facing, 0.0)
			var up := 1.0 + absf(sin(now * 9.0 + i * 1.3)) * 2.0
			draw_rect(Rect2((hump + Vector2(-2.0, -up)).round(), Vector2(4.0, 1.0)), c)
			draw_rect(Rect2((hump + Vector2(-3.0, -up + 1.0)).round(), Vector2(1.0, up)), c)
			draw_rect(Rect2((hump + Vector2(2.0, -up + 1.0)).round(), Vector2(1.0, up)), c)
		for i in 3:
			draw_rect(Rect2((at + Vector2(randf_range(-9.0, 9.0), randf_range(-7.0, -3.0))).round(), Vector2.ONE), t.color_dim.lightened(0.3))
		return
	var tex := ArtProvider.texture(ArtProvider.BURROWER_HIT if white else ArtProvider.BURROWER)
	var size := Vector2(CreatureBuilder.BURROWER_SIZE)
	var frame := CreatureBuilder.BurrowerFrame.LIMP
	if z.state != State.STUNNED:
		frame = CreatureBuilder.BurrowerFrame.OPEN if int(now * 5.0) % 2 == 0 else CreatureBuilder.BurrowerFrame.SHUT
	draw_texture_rect_region(tex, Rect2((at + Vector2(-7.0, 1.0 - size.y)).round(), size), Rect2(frame * size.x, 0.0, size.x, size.y))
