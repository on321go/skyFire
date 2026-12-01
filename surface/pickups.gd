class_name Pickups extends Node2D
## Every pickup in the world (tech spec M3 section 5). A tile that drops something throws
## it out with a hop when it breaks; it falls, comes to rest, and slides to a player who
## comes within Tunables.pickup_radius_tiles, if their pack has room. No tapping.
## Nothing is ever destroyed: what a pack cannot take stays where it lies.
## Pickups collide with world data (Game.is_solid), not with chunks, so they behave the
## same whether or not their chunk is loaded. One node draws them all.

const HALF := 3.0                 # half a pickup's size, px
const HOP := Vector2(34.0, -80.0) # thrown up to this fast sideways, and this fast upward
const BOUNCE := 0.3               # share of speed kept bouncing off a wall
const PULL_AFTER_S := 0.25        # a fresh pickup is left alone this long, so the hop is seen
const PULL_SPEED := 170.0         # px/s toward the player
const TAKE_DIST := 7.0            # px from the player's middle at which it is collected
const WAKE_DIST := 1.5            # tiles: a tile changing this close sets a resting pickup falling again
const FULL_REPEAT_S := 6.0        # PACK FULL is said at most this often
const BOB_PX := 1.0
const SPARKLE_EVERY_S := 1.4      # a resting resource winks this often, so it reads as something to pick up
const SPARKLE_S := 0.25
const FLOAT_S := 0.7              # the "+1" that rises from the player when something is collected
const FLOAT_RISE_PX := 16.0
const CHIME_FROM := Rarity.RARE   # blue and better get the chime as well as the blip

var list: Array[Pickup] = []
var _full_in: Dictionary[int, float] = {}
var _blip: AudioStreamPlayer
var _chime: AudioStreamPlayer
var _floats: Array[Dictionary] = []      # { at, age, kind, count }: what was just collected, rising and fading
## Where the world in play has no gravity (space; M6 step 9) a tile throws what it held
## out any way, and it slows to rest where it is (Weightless.drift): nothing falls.
var _weightless: bool = false
var _space: SpaceFlightDef               # the dials, read through this variable


func _ready() -> void:
	Events.tile_changed.connect(_on_tile_changed)
	Events.resources_stored.connect(_on_resources_stored)
	_blip = AudioStreamPlayer.new()
	_blip.stream = SfxBuilder.click()
	_blip.max_polyphony = 4
	add_child(_blip)
	_chime = AudioStreamPlayer.new()
	_chime.stream = SfxBuilder.chime()
	add_child(_chime)
	_weightless = Game.planet.gravity <= 0.0
	if _weightless:
		_space = load("res://data/flight/space.tres") as SpaceFlightDef
	load_data(Save.ground_state())


func _on_resources_stored(_player: int) -> void:
	_blip.volume_db = Game.t.sfx_volume_db
	_blip.pitch_scale = 1.1
	_blip.play()


## The save's form of everything lying in the world (see SaveIO).
func to_data() -> Array:
	var out := []
	for p in list:
		if p.item != null:
			out.append({"x": p.pos.x, "y": p.pos.y, "item": p.item.to_array()})    # `dropped` is not kept: after a load it can be picked up
		else:
			out.append({"x": p.pos.x, "y": p.pos.y, "res": String(p.resource), "n": p.count})
	return out


## Puts saved pickups back where they lay. They settle again if the ground has changed.
func load_data(data: Array) -> void:
	for entry: Variant in data:
		if not entry is Dictionary:
			continue
		var d: Dictionary = entry
		var at := Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		var p: Pickup = null
		if d.get("item") is Array:
			var item := Item.from_array(d["item"])
			if item != null:
				p = drop_item(item, at)
		elif Pack.RESOURCES.has(StringName(str(d.get("res", "")))):
			p = drop_resource(StringName(str(d["res"])), maxi(1, int(d.get("n", 1))), at)
		if p != null:
			p.vel = Vector2.ZERO
			p.age = PULL_AFTER_S


## Drops `count` of a resource at a world position, with a hop.
func drop_resource(kind: StringName, count: int, at: Vector2) -> Pickup:
	var p := Pickup.new()
	p.resource = kind
	p.count = count
	p.pos = at
	p.vel = _thrown()
	list.append(p)
	return p


## A player puts a part down at their feet. It stays there until they have walked away and
## come back, so making room for a better find does not pick the old one straight up again.
func put_down(item: Item, at: Vector2) -> void:
	var p := drop_item(item, at)
	p.dropped = true
	p.vel = _thrown() * 0.5


## Drops a component at a world position, with a hop.
func drop_item(item: Item, at: Vector2) -> Pickup:
	var p := Pickup.new()
	p.item = item
	p.pos = at
	p.vel = _thrown()
	list.append(p)
	return p


## How a thing is thrown out: a hop up and to a side; where nothing falls, any way.
func _thrown() -> Vector2:
	if _weightless:
		return Vector2.from_angle(randf() * TAU) * _space.pickup_throw * randf_range(0.5, 1.0)
	return Vector2(randf_range(-HOP.x, HOP.x), HOP.y)


func _on_tile_changed(cell: Vector2i, old_id: int, new_id: int, _by: int) -> void:
	var centre := WorldCoords.cell_center_px(cell)
	for p in list:                                   # the ground may have gone from under it
		if p.resting and Game.ring_distance(p.pos, centre) < WAKE_DIST * WorldCoords.TILE_PX:
			p.resting = false
	if new_id != WorldGen.Tile.AIR:
		return
	var def := Game.tile_def(old_id)
	if def.drops != &"":
		drop_resource(def.drops, def.drop_count, centre)
	# A buried component: the generated world held one here and this is its own tile going.
	if old_id == Game.edits.sampler.tile(cell):
		var buried := Game.loot.at(cell)
		if buried != null:
			drop_item(buried, centre)


func _physics_process(delta: float) -> void:
	var t := Game.t
	var ring := float(Game.planet.ring_px())
	for player: int in _full_in:
		_full_in[player] = maxf(0.0, _full_in[player] - delta)
	var taken: Array[Pickup] = []
	for p in list:
		p.age += delta
		var who := _puller(p, t)
		p.pulled = who != null
		if who != null:
			var to := _toward(p.pos, who.position, ring)
			if to.length() <= TAKE_DIST:
				_take(p, who)
				taken.append(p)
				continue
			p.pos += to.normalized() * minf(PULL_SPEED * delta, to.length())
			p.vel = Vector2.ZERO
			p.resting = false
		elif not p.resting:
			_fall(p, delta, t)
		p.pos.x = fposmod(p.pos.x, ring)
	for p in taken:
		list.erase(p)
	for f in _floats:
		f["age"] = float(f["age"]) + delta
	_floats = _floats.filter(func(f: Dictionary) -> bool: return float(f["age"]) < FLOAT_S)
	queue_redraw()


## The nearest player close enough to pull this pickup in and with room for it, or null.
func _puller(p: Pickup, t: Tunables) -> Astronaut:
	if p.age < PULL_AFTER_S:
		return null
	if p.dropped:                                # do not hand back what was just put down
		for player in Game.players:
			if Game.ring_distance(p.pos, player.position) <= t.pickup_radius_tiles * WorldCoords.TILE_PX * (t.perk_vacuum if player.stats.has_perk(&"vacuum") else 1.0):
				return null
		p.dropped = false
	var best: Astronaut = null
	var best_d := INF
	for player in Game.players:
		var d := Game.ring_distance(p.pos, player.position)
		var reach := t.pickup_radius_tiles * WorldCoords.TILE_PX * (t.perk_vacuum if player.stats.has_perk(&"vacuum") else 1.0)   # the pack's perk
		if d > reach or d > best_d:
			continue
		if not _fits(p, player):
			if _full_in.get(player.player_id, 0.0) == 0.0:
				_full_in[player.player_id] = FULL_REPEAT_S
				Events.pack_full.emit(player.player_id)
			continue
		best = player
		best_d = d
	return best


func _fits(p: Pickup, player: Astronaut) -> bool:
	if p.item != null:
		return player.pack.has_room()
	return player.pack.resource(p.resource) < player.pack.stack


func _take(p: Pickup, player: Astronaut) -> void:
	_blip.pitch_scale = 2.2
	if p.item != null:
		player.pack.add_item(p.item)
		Events.item_collected.emit(player.player_id, p.item)
		_blip.pitch_scale = 1.6 + 0.2 * p.item.rarity
		if p.item.rarity >= CHIME_FROM:
			_chime.volume_db = Game.t.sfx_volume_db
			_chime.pitch_scale = 1.0 + 0.15 * (p.item.rarity - CHIME_FROM)
			_chime.play()
		if p.item.rarity >= Rarity.EPIC and Game.t.haptics:
			Input.vibrate_handheld(Game.t.haptic_ms * 4)
	else:
		var left := player.pack.add_resource(p.resource, p.count)
		Events.resource_collected.emit(player.player_id, p.resource, player.pack.resource(p.resource))
		if p.count - left > 0:
			_floats.append({"at": player.position + Vector2(randf_range(-4.0, 4.0), -Astronaut.HALF_H), "age": 0.0, "kind": p.resource, "count": p.count - left})
		if left > 0:                                 # only part of it fitted: the rest stays on the ground
			drop_resource(p.resource, left, p.pos)
	_blip.volume_db = Game.t.sfx_volume_db
	_blip.play()


## Gravity, then a move of one axis at a time against the world's tiles.
func _fall(p: Pickup, delta: float, t: Tunables) -> void:
	if _weightless:
		var now := Weightless.drift(p.pos, p.vel, HALF, _space.pickup_drag, BOUNCE, delta, Game.is_solid)
		p.pos = now[0]
		p.vel = now[1]
		p.resting = now[2]
		return
	p.vel.y = minf(p.vel.y + Game.planet.gravity * delta, t.max_fall)
	var x := p.pos.x + p.vel.x * delta
	if _solid_at(Vector2(x + signf(p.vel.x) * HALF, p.pos.y)):
		p.vel.x = -p.vel.x * BOUNCE
	else:
		p.pos.x = x
	var y := p.pos.y + p.vel.y * delta
	if p.vel.y >= 0.0 and _solid_at(Vector2(p.pos.x, y + HALF)):
		# Rest on top of the tile it met.
		p.pos.y = floorf((y + HALF) / WorldCoords.TILE_PX) * WorldCoords.TILE_PX - HALF
		p.vel = Vector2.ZERO
		p.resting = true
	elif p.vel.y < 0.0 and _solid_at(Vector2(p.pos.x, y - HALF)):
		p.vel.y = 0.0
	else:
		p.pos.y = y


func _solid_at(px: Vector2) -> bool:
	return Game.is_solid(WorldCoords.px_to_cell(px))


## From a to b the short way round the ring.
func _toward(a: Vector2, b: Vector2, ring: float) -> Vector2:
	return Vector2(fposmod(b.x - a.x + ring * 0.5, ring) - ring * 0.5, b.y - a.y)


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var reach := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(16.0, 16.0)
	var now := Time.get_ticks_msec() / 1000.0
	for p in list:
		# The copy nearest the view: it may be across the seam.
		var at := Vector2(p.pos.x + roundf((centre.x - p.pos.x) / ring) * ring, p.pos.y)
		if absf(at.x - centre.x) > reach.x or absf(at.y - centre.y) > reach.y:
			continue
		if p.resting:
			at.y -= BOB_PX * (0.5 + 0.5 * sin(now * 4.0 + p.pos.x))
		if p.item == null:
			var icon := ArtProvider.resource_pickup(p.resource)
			var corner := Vector2(at.x - icon.get_width() * 0.5, at.y + HALF - icon.get_height()).round()     # standing on the ground it rests on
			draw_texture(icon, corner)
			# A wink now and then: a small four-point star at its top corner, each on its own time.
			if p.resting and fmod(now + p.pos.x * 0.37, SPARKLE_EVERY_S) < SPARKLE_S:
				var star := corner + Vector2(icon.get_width() - 2.0, 1.0)
				draw_rect(Rect2(star - Vector2(2.0, 0.0), Vector2(5.0, 1.0)), Game.t.color_astronaut)
				draw_rect(Rect2(star - Vector2(0.0, 2.0), Vector2(1.0, 5.0)), Game.t.color_astronaut)
		else:
			# A component lies there as its own icon, so you can see what it is before you
			# reach it (Joey, 2026-11-18: the small box was too small to read). It stands
			# on the ground the pickup rests on.
			var icon := ArtProvider.item_icon(p.item)
			draw_texture(icon, Vector2(at.x - icon.get_width() * 0.5, at.y + HALF - icon.get_height()).round())
	# What was just collected: its picture and "+n" rising from the player and fading.
	var font := ThemeDB.fallback_font
	for f in _floats:
		var k := float(f["age"]) / FLOAT_S
		var at: Vector2 = f["at"]
		at = Vector2(at.x + roundf((centre.x - at.x) / ring) * ring, at.y - FLOAT_RISE_PX * k).round()
		var fade := Color(1.0, 1.0, 1.0, 1.0 - k * k)
		draw_texture(ArtProvider.resource_icon(f["kind"]), at + Vector2(-14.0, -9.0), fade)
		draw_string(font, at + Vector2(-2.0, 0.0), "+%d %s" % [int(f["count"]), String(f["kind"]).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Color(Game.t.color_astronaut, 1.0 - k * k))     # named, every time: "+1 ORE"
