class_name Astronaut extends CharacterBody2D
## The on-foot player. Driven only by its PlayerInput (tech spec section 6).
## Origin is the centre of the 10 x 20 capsule.

const HALF_W := 5.0
const HALF_H := 10.0
const RUN_ANIM_MIN_SPEED := 5.0   # px/s below which the idle frame shows
const MUZZLE := Vector2(0.0, -2.0)
const HURT_BLINK_S := 0.6         # the astronaut blinks this long after something hits him
## Flying sideways on the jetpack he leans the way he goes, and the exhaust streams back
## the other way (Joey's son, 2026-11-29: "lean his model in that direction so it looks
## more like flying, and have the jetpack shooting exhaust more horizontal in the other direction").
const LEAN_DEG := 24.0            # his lean at full sideways speed
const EXHAUST_DEG := 58.0         # and the exhaust's slant from straight down then
const LEAN_EASE := 10.0           # per second

## Emitted in the tick the player crosses the ring seam, after position was shifted by shift_px.
signal ring_wrapped(shift_px: float)

var player_id: int = 0
var input := PlayerInput.new()
var energy: float = 0.0
var pack := Pack.new()             # what this player is carrying (tech spec M3 section 6)
var suit := Suit.new()             # what this player is wearing
## The bare suit's numbers with what is worn added on; refreshed every tick, so a change
## in the hub or the tuning panel shows at once. Everything that used to read a suit number
## from Tunables reads it here.
var stats: SuitStats
var jetting: bool = false          # the jetpack is thrusting this tick (flame, smoke, energy drain)
var firing: bool = false
var scan_left: float = 0.0         # seconds the scanner stays on; pressed with the interact action (Joey, 2026-11-18)
var slowed: float = 0.0            # seconds left of being slowed by slime (Creatures sets it)
var at_ship: bool = false          # within reach of a recharge point this tick: the ship's store can be used
var frozen: bool = false          # true while the terrain under the player is not loaded yet
var facing: int = 1
## Which AstronautSpriteBuilder.Look is worn. All three exist; unlocking them is not built yet.
var look: int = 0:
	set(value):
		look = posmod(value, AstronautSpriteBuilder.LOOK_COUNT)
		if is_node_ready():
			_sprite.texture = ArtProvider.astronaut(look)
			_arm.texture = ArtProvider.astronaut_arm(look)

var _coyote: float = 0.0
var _buffer: float = 0.0
var _jump_rising: bool = false
var _jet_on: bool = false          # switched on in the air; stays on (hovering) until landing, a push down, or no energy
var _air_jumps: int = 0            # jumps made in the air since leaving the ground (the boots' perk allows one)
var _air_hold: float = 0.0         # how long jump has been held in the air, towards Tunables.jet_delay
var _step_ticks_left: int = 0
var _step_vx: float = 0.0
var _wanted_vx: float = 0.0
var _anim_t: float = 0.0
var _sun_in: int = 0
var _in_sun: bool = false
var _near_glow: bool = false
var _glow_cells: Array[Vector2i] = []    # the glow crystals in reach, nearest first (dim ones included: they may regrow)
var _tether: GlowTether                  # the beam from the crystal that is recharging him
var _hurt_s: float = 0.0           # blinking after a hit
var _lean: float = 0.0             # -1 to 1: how far he leans now, eased (the picture only: his body in the world stays upright)

## Where the world in play has no gravity (space; tech spec M6 section 8, step 9) he flies
## where the left stick points, any way, and stops when it is let go: no jump, no step,
## no walking. Weightless has the rules; the numbers are SpaceFlightDef's ("The suit in space").
var weightless: bool = false
## The ship's hatch, in the world: where a suit with no energy left is carried back to.
## The scene sets it every tick; Vector2.INF: there is no ship to be fetched to.
var hatch := Vector2.INF
## The box he is kept in (the field of space inside its barrier), world px; no area: none.
var bounds := Rect2()
var haul := Weightless.Haul.new()  # the pull back to the hatch
var _space: SpaceFlightDef         # the one set of dials (read through this variable, never through a const's name)
var _push := Vector2.ZERO          # the way the jetpack pushes him this tick, weightless
var _haul_fx: Node2D

@onready var _sprite: Sprite2D = $Sprite
@onready var _arm: Sprite2D = $Arm
@onready var _jet: JetFx = $JetFx
@onready var _laser: Laser = $Laser


## This player's laser (creatures ask it where the beam is).
func laser() -> Laser:
	return _laser


func _ready() -> void:
	_sprite.hframes = AstronautSpriteBuilder.FRAME_COUNT
	_arm.centered = false
	_arm.offset = Vector2(0.0, -AstronautSpriteBuilder.ARM_PIVOT_Y)   # turns about the shoulder: the left end of the picture
	look = Game.t.astronaut_look
	_laser.player_id = player_id
	_laser.position = MUZZLE
	_tether = GlowTether.new()
	add_child(_tether)
	refresh_stats()
	set_energy(stats.energy_max)
	weightless = Game.planet.gravity <= 0.0
	if weightless:
		_space = load("res://data/flight/space.tres") as SpaceFlightDef
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING     # no floor: every side of a rock is the same
		_haul_fx = Node2D.new()                  # the drones that fetch him, drawn in the world
		_haul_fx.top_level = true
		_haul_fx.draw.connect(_draw_haul)
		add_child(_haul_fx)
	Events.tile_changed.connect(_on_tile_changed)
	Events.player_hit.connect(func(player: int, _energy: float) -> void:
		if player == player_id:
			_hurt_s = HURT_BLINK_S)


func refresh_stats() -> void:
	stats = SuitStats.from(Game.t, suit, Game.component_defs)
	pack.set_capacity(stats.pack_slots, stats.pack_stack)
	_laser.stats = stats


func set_energy(value: float) -> void:
	var v := clampf(value, 0.0, stats.energy_max)
	if v != energy:
		energy = v
		Events.energy_changed.emit(player_id, energy)


func _spend(amount: float) -> void:
	if not Game.t.debug_free_energy:
		set_energy(energy - amount)


func _physics_process(delta: float) -> void:
	refresh_stats()
	if frozen:
		return
	var t := Game.t
	# 1. input was filled by its source earlier this tick.
	# 2 to 6. the move: on foot and by jetpack where there is gravity, adrift where there is none
	if weightless:
		_drift(delta)
	else:
		_walk(delta, t)
	# laser: after the move, so the beam starts where the body is drawn
	firing = input.firing(t.fire_threshold) and energy > 0.0 and not haul.active()
	_laser.update(delta, global_position + MUZZLE, input.aim, firing)
	if firing:
		_spend(t.laser_drain * delta)
	# scanner: a press switches it on for a while; it cannot be topped up while it runs
	scan_left = maxf(0.0, scan_left - delta)
	if input.interact_pressed and scan_left == 0.0:
		scan_left = stats.scan_active_s
		Events.scan_started.emit(player_id, scan_left)
	# no energy left where nothing falls: the ship's drones come for him
	if weightless and energy <= 0.0 and haul.call_out(position, hatch, _space.hatch_reach):
		Events.suit_hauled.emit(player_id)
	# 7. recharge: fast beside a recharge point, then sunlight or glow crystals, and a
	#    trickle everywhere so nobody is ever stranded underground
	_scan(t)
	var rate := t.recharge_trickle
	at_ship = false
	for point in Game.recharge_points:
		if Game.ring_distance(position, point.position) <= t.recharge_radius_px:
			rate = maxf(rate, t.recharge_pod)
			at_ship = true
			_unload()
	if _in_sun and is_on_floor():                              # sunlight charges you standing, not flying
		rate = maxf(rate, t.recharge_sun)
	set_energy(energy + maxf(rate * delta, _take_glow(delta, t, rate)))
	# 8. animation
	_animate(delta, t)
	_hurt_s = maxf(0.0, _hurt_s - delta)
	modulate.a = 0.3 if _hurt_s > 0.0 and int(_hurt_s * 16.0) % 2 == 0 else 1.0


## The move where there is gravity: running, the jump, the jetpack, the auto-step, the ring's seam.
func _walk(delta: float, t: Tunables) -> void:
	# 2. horizontal
	var accel := t.ground_accel if is_on_floor() else t.air_accel
	slowed = maxf(0.0, slowed - delta)
	var pace := t.slime_slow if slowed > 0.0 and not _jet_on else 1.0     # slime holds his feet; the jetpack lifts him clear
	velocity.x = move_toward(velocity.x, input.move.x * (stats.jet_fly_speed if _jet_on else stats.run_speed) * pace, accel * delta)
	# 3. vertical: gravity, buffered jump with coyote time, jump cut
	_coyote = t.coyote_time if is_on_floor() else maxf(0.0, _coyote - delta)
	_buffer = t.jump_buffer if input.jump_pressed else maxf(0.0, _buffer - delta)
	velocity.y = minf(velocity.y + Game.planet.gravity * delta, t.max_fall)
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = -stats.jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_jump_rising = true
		_step_ticks_left = 0
	if _jump_rising:
		if velocity.y >= 0.0:
			_jump_rising = false
		elif not input.jump_held:
			velocity.y *= t.jump_cut
			_jump_rising = false
	# jetpack: fly where you point. Holding jump in the air for jet_delay (or pressing it
	# again in the air) switches it on. While on: jump held climbs, otherwise it hovers, and
	# move.x flies sideways at jet_fly_speed. Pushing down, landing or running out of energy
	# switches it off. Walking off a ledge never switches it on.
	if is_on_floor():
		_jet_on = false
		_air_hold = 0.0
		_air_jumps = 0
	else:
		_air_hold = _air_hold + delta if input.jump_held else 0.0
		if input.jump_pressed and _coyote <= 0.0 and not _jet_on and _air_jumps < 1 and stats.has_perk(&"double_jump"):
			_air_jumps += 1                          # the boots' perk: one more jump in the air before the jetpack takes over
			velocity.y = -stats.jump_velocity
			_jump_rising = true
			_air_hold = 0.0
		elif _air_hold >= t.jet_delay or (input.jump_pressed and _coyote <= 0.0):
			_jet_on = true
		if input.move.y >= t.stick_jump_threshold or energy <= 0.0:
			_jet_on = false
			_air_hold = 0.0
	jetting = _jet_on
	if jetting:
		var rise := -stats.jet_max_rise if input.jump_held else 0.0      # target vertical speed: climb or hover
		if velocity.y > rise:
			velocity.y = maxf(velocity.y - t.jet_accel * delta, rise)
		if input.jump_held or not stats.has_perk(&"free_hover"):     # the jetpack's perk: hovering costs nothing, climbing still does
			_spend(t.jet_drain * delta)
	# 4. auto-step
	_auto_step(t)
	# 5. move
	_wanted_vx = velocity.x
	move_and_slide()
	# 6. ring wrap: x stays canonical
	var ring := float(Game.planet.ring_px())
	if position.x < 0.0 or position.x >= ring:
		var shift := -floorf(position.x / ring) * ring
		position.x += shift
		ring_wrapped.emit(shift)


## The move where there is none (Weightless): where the stick points, any way, at the
## jetpack's own speed; let go, he stops. The jetpack drains energy only while it pushes.
## With no energy left he is fetched back to the hatch, carried through whatever is in
## the way, and nothing he does counts until he is set down there.
func _drift(delta: float) -> void:
	if haul.active():
		velocity = haul.step(position, velocity, hatch, _space.haul_speed, _space.suit_brake, delta)
		position += velocity * delta
		jetting = false
		_push = Vector2.ZERO
		return
	_push = input.move.limit_length(1.0) if energy > 0.0 else Vector2.ZERO
	velocity = Weightless.suit_vel(velocity, _push, stats.jet_fly_speed, _space.suit_accel, _space.suit_brake, delta)
	jetting = _push != Vector2.ZERO
	if jetting:
		_spend(Game.t.jet_drain * delta)
	_wanted_vx = velocity.x
	move_and_slide()
	for i in get_slide_collision_count():            # against a rock: none of his speed is left going into it
		var n := get_slide_collision(i).get_normal()
		if velocity.dot(n) < 0.0:
			velocity -= n * velocity.dot(n)
	if bounds.has_area():                            # the barrier round the field
		var held := position.clamp(bounds.position + Vector2(HALF_W, HALF_H), bounds.end - Vector2(HALF_W, HALF_H))
		if held.x != position.x:
			velocity.x = 0.0
		if held.y != position.y:
			velocity.y = 0.0
		position = held


## The two drones that carry him back to the hatch, and the line they come out along.
func _draw_haul() -> void:
	if not haul.active():
		return
	var t := Game.t
	var size := Vector2(DroneBuilder.SIZE)
	var now := Time.get_ticks_msec() / 1000.0
	if hatch != Vector2.INF:
		_haul_fx.draw_dashed_line(hatch, haul.drones, Color(t.color_line, 0.55), 1.0, 3.0)
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = haul.drones + Vector2(side * (HALF_W + size.x * 0.5 + 1.0), -HALF_H - 2.0 + sin(now * 6.0 + side) * 1.5)
		if haul.state == Weightless.Haul.CARRYING:   # their beams hold him by the shoulders
			_haul_fx.draw_line(at + Vector2(0.0, size.y * 0.5), global_position + Vector2(side * 3.0, -HALF_H * 0.4), Color(t.color_astronaut, 0.7), 1.0)
		_haul_fx.draw_texture_rect_region(ArtProvider.texture(ArtProvider.DRONE), Rect2((at - size * 0.5).round(), size), Rect2(0.0, 0.0, size.x, size.y))


## Home: whatever the pack holds, resources and parts, goes into the ship.
func _unload() -> void:
	var any := not pack.items.is_empty()
	for item in pack.take_items():
		Game.ship_parts.add(item)
	for kind in Pack.RESOURCES:
		var n := pack.take_resource(kind)
		if n > 0:
			Game.stored[kind] = Game.stored.get(kind, 0) + n
			any = true
	if any:
		Events.resources_stored.emit(player_id)


## Every few ticks: are we in sunlight (near the generated surface with only air overhead),
## and is there a glow crystal within reach? Both walk tile data, so they are throttled.
func _scan(t: Tunables) -> void:
	_sun_in -= 1
	if _sun_in > 0:
		return
	_sun_in = t.sun_check_ticks
	var cell := WorldCoords.px_to_cell(position)
	_in_sun = not weightless and cell.y <= Game.surface_y(cell.x) + t.sun_max_depth     # no sunlight charge in space (M6 section 8)
	var top := -Game.planet.highest_ground() - 2
	var y := cell.y - 1
	while _in_sun and y >= top:
		_in_sun = not Game.is_solid(Vector2i(cell.x, y))
		y -= 1
	_near_glow = false
	_glow_cells.clear()
	var r := t.glow_radius_tiles
	var ring := Game.planet.ring_tiles()
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if Game.tile(cell + Vector2i(dx, dy)) == WorldGen.Tile.GLOW:
				_glow_cells.append(WorldCoords.wrap_cell(cell + Vector2i(dx, dy), ring))
	_glow_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _steps(a, cell, ring) < _steps(b, cell, ring))
	for c in _glow_cells:
		_near_glow = _near_glow or not Game.glow.is_dim(c, Game.now(), t.glow_regrow_s)


static func _steps(a: Vector2i, from: Vector2i, ring: int) -> int:
	var dx := absi(posmod(a.x - from.x + ring / 2, ring) - ring / 2)
	return dx * dx + (a.y - from.y) * (a.y - from.y)


## Energy taken this tick from the lit glow crystals in reach, which run down as they give
## it (GlowCharge). Nothing is taken when the suit is full or when something else
## (`rate`: the ship, the sun) is already charging it as fast.
func _take_glow(delta: float, t: Tunables, rate: float) -> float:
	if _glow_cells.is_empty() or rate >= t.recharge_glow or energy >= stats.energy_max:
		return 0.0
	var went_dim: Array[Vector2i] = []
	var want := minf(t.recharge_glow * delta, stats.energy_max - energy)
	var from := Vector2i.ZERO
	var lit := false
	for c in _glow_cells:                            # the nearest that still holds charge: the one drain takes from first
		if Game.glow.held(c, t.glow_charge, Game.now(), t.glow_regrow_s) > 0.0:
			from = c
			lit = true
			break
	var got := Game.glow.drain(_glow_cells, want, t.glow_charge, Game.now(), t.glow_regrow_s, went_dim)
	if got > 0.0 and lit:
		_tether.hold(from)
	for c in went_dim:
		Events.glow_changed.emit(c)
	return got


## Breaking an energy tile (a glow crystal) pays its energy to the player who broke it.
func _on_tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int) -> void:
	if by == player_id and new_id == WorldGen.Tile.AIR:
		var gain := Game.tile_def(old_id).energy
		if old_id == WorldGen.Tile.GLOW:             # a crystal pays what it still holds: nothing if dim
			gain *= Game.glow.held(cell, Game.t.glow_charge, Game.now(), Game.t.glow_regrow_s) / maxf(Game.t.glow_charge, 0.001)
		if (old_id == WorldGen.Tile.ORE or old_id == WorldGen.Tile.CRYSTAL) and stats.has_perk(&"ore_energy"):
			gain += Game.t.perk_ore_energy           # the battery's perk
		if gain > 0.0:
			set_energy(energy + gain)


## Walks up single-tile ledges without a jump. Uses tile data, not raycasts.
func _auto_step(t: Tunables) -> void:
	if _step_ticks_left > 0:
		position.y -= float(WorldCoords.TILE_PX) / t.auto_step_ticks
		velocity = Vector2(_step_vx, 0.0)
		_step_ticks_left -= 1
		return
	var dir := signf(input.move.x)
	if dir == 0.0 or not is_on_floor() or not is_on_wall() or signf(get_wall_normal().x) == dir:
		return
	var feet_y := position.y + HALF_H - 1.0
	var ahead := WorldCoords.px_to_cell(Vector2(position.x + dir * (HALF_W + 2.0), feet_y))
	var own := WorldCoords.px_to_cell(Vector2(position.x, feet_y))
	# The ledge must be solid with two clear cells above it, and there must be headroom to rise.
	if Game.is_solid(ahead) and not Game.is_solid(ahead + Vector2i(0, -1)) \
			and not Game.is_solid(ahead + Vector2i(0, -2)) and not Game.is_solid(own + Vector2i(0, -2)):
		_step_ticks_left = t.auto_step_ticks
		_step_vx = _wanted_vx if signf(_wanted_vx) == dir else 0.0
		_auto_step(t)


func _animate(delta: float, t: Tunables) -> void:
	if input.aim.x != 0.0:
		facing = 1 if input.aim.x > 0.0 else -1
	elif input.move.x != 0.0:
		facing = 1 if input.move.x > 0.0 else -1
	_sprite.flip_h = facing < 0
	if not is_on_floor() and _step_ticks_left == 0:
		_sprite.frame = AstronautSpriteBuilder.Frame.JUMP if velocity.y < 0.0 and not jetting else AstronautSpriteBuilder.Frame.FALL   # legs trail on the jetpack
	elif absf(velocity.x) > RUN_ANIM_MIN_SPEED:
		_anim_t += delta * t.anim_run_fps
		_sprite.frame = AstronautSpriteBuilder.RUN_CYCLE[int(_anim_t) % AstronautSpriteBuilder.RUN_CYCLE.size()]
	else:
		_anim_t = 0.0
		_sprite.frame = AstronautSpriteBuilder.Frame.IDLE
	# The lean: only on the jetpack, by how fast he flies sideways.
	var want := clampf(velocity.x / maxf(stats.jet_fly_speed, 1.0), -1.0, 1.0) if jetting else 0.0
	_lean = lerpf(_lean, want, 1.0 - exp(-LEAN_EASE * delta))
	var tilt := deg_to_rad(LEAN_DEG) * _lean
	_sprite.rotation = tilt
	# Jetpack exhaust from the nozzle under the backpack (the middle of that pixel).
	var nozzle := Vector2(AstronautSpriteBuilder.NOZZLE) + Vector2(0.5, 0.5) - Vector2(AstronautSpriteBuilder.FRAME) * 0.5
	if facing < 0:
		nozzle.x = -nozzle.x
	# weightless, the exhaust goes straight against the way he is pushed
	_jet.show_jet(jetting, _sprite.position + nozzle.rotated(tilt), Vector2.DOWN.angle_to(-_push) if weightless and _push != Vector2.ZERO else deg_to_rad(EXHAUST_DEG) * _lean)
	if _haul_fx != null:
		_haul_fx.queue_redraw()
	# The arm: along the aim while aiming, otherwise at the frame's resting angle.
	var shoulder := Vector2(AstronautSpriteBuilder.SHOULDER) - Vector2(AstronautSpriteBuilder.FRAME) * 0.5
	if facing < 0:
		shoulder.x = -shoulder.x
	_arm.position = _sprite.position + shoulder.rotated(tilt)
	if input.aim != Vector2.ZERO:
		_arm.rotation = input.aim.angle()
	else:
		var rest := deg_to_rad(AstronautSpriteBuilder.ARM_DEG[_sprite.frame])
		_arm.rotation = (rest if facing > 0 else PI - rest) + tilt
	# Pointing left, the picture is mirrored top to bottom so the gun's grip stays underneath.
	var leftward := cos(_arm.rotation) < 0.0
	_arm.flip_v = leftward
	var muzzle := AstronautSpriteBuilder.GUN_MUZZLE
	if leftward:
		muzzle.y = -muzzle.y
	_laser.beam_from = _arm.position + muzzle.rotated(_arm.rotation) - _laser.position
