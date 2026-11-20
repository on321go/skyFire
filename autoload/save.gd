extends Node
## Save: slot I/O and autosave timing (tech spec section 9). One slot for now; the slot
## picker is milestone 5.
##
## Start-up: Game reads the slot's seed first (everything is generated from it). Save._ready
## then loads the edits into Game.edits and keeps the players' saved state for Surface to
## place them. A save made with a different world generator (WorldGen.fingerprint) is set
## aside, not loaded: its edits would no longer line up with the ground.
##
## Saves happen every AUTOSAVE_S if anything changed, and at once when the app is paused,
## loses focus or is closed. Off in headless runs (tools/check.sh, the smoke test) unless
## the command line has `-- --save`.

const SLOT := 0
const AUTOSAVE_S := 30.0
const MOVED_PX := 16.0          # a player further than this from where they were saved counts as a change

var played_s: float = 0.0

var _players: Array = []        # saved player states ({x, y, energy, pack, suit}), waiting for Surface
var _ground: Array = []         # saved pickups, waiting for Pickups
var _dirty: bool = false
var _since_save: float = 0.0
var _saved_at: Dictionary[int, Vector2] = {}


static func slot_dir(n: int) -> String:
	return "user://slots/slot_%d" % n


func _ready() -> void:
	Events.tile_changed.connect(_on_tile_changed)
	# Anything found, stored or worn is worth a save at the next autosave.
	Events.resource_collected.connect(func(_p: int, _k: StringName, _n: int) -> void: _dirty = true)
	Events.item_collected.connect(func(_p: int, _i: Item) -> void: _dirty = true)
	Events.resources_stored.connect(func(_p: int) -> void: _dirty = true)
	Events.section_moved.connect(func(_id: StringName) -> void: _dirty = true)
	if Game.saves_enabled:
		load_slot(SLOT)


## Loads slot `n` into the running game. False if there was nothing usable to load.
func load_slot(n: int) -> bool:
	var data := SaveIO.read(slot_dir(n))
	if not data["ok"]:
		return false
	var meta: Dictionary = data["meta"]
	var gen := WorldGen.fingerprint(Game.planet, Game.world_seed)
	if int(meta.get("seed", -1)) != Game.world_seed or String(meta.get("gen", "")) != gen:
		print("[save] slot %d was made with a different world (seed %s, gen %s; now seed %d, gen %s): set aside, starting fresh" % [
			n, meta.get("seed"), meta.get("gen"), Game.world_seed, gen])
		SaveIO.set_aside(slot_dir(n))
		return false
	Game.edits.load_bytes(data["edits"])
	played_s = float(meta.get("played_s", 0.0))
	_players = meta.get("players", [])
	_ground = meta.get("ground", [])
	Game.stored.clear()
	Game.ship_parts.load_data(meta.get("ship_parts", {}))
	Game.sections.load_data(meta.get("sections", {}), meta.get("beacons", []))
	var saved_plan: Variant = meta.get("plan")       # absent (a save from before plans): the Anvil
	Game.plan = ShipPlan.anvil()
	if saved_plan is Array:
		Game.plan = ShipPlan.new()
		Game.plan.load_data(saved_plan, ShipSpecs.library())
	Game.fabricator.load_data(meta.get("fabricator", {}))
	Game.reconcile_plan()                            # the plan holds what is on the blueprint, no more
	Game.refresh_ship_hull()                         # its slots, before what is fitted in them
	ArtProvider.rebuild_ship()                       # and its picture and tiles, before any chunk draws
	Game.ship.load_data(meta.get("ship", {}))
	Game.nests.clear()
	var nests: Dictionary = meta.get("nests", {})
	for key: Variant in nests:
		if nests[key] is Dictionary:
			Game.nests[str(key)] = nests[key]
	var stored: Dictionary = meta.get("stored", {})
	for kind in Pack.RESOURCES:
		if int(stored.get(String(kind), 0)) > 0:
			Game.stored[kind] = int(stored[String(kind)])
	print("[save] loaded slot %d: %d edits, %d s played" % [n, Game.edits.edit_count(), int(played_s)])
	return true


## The saved state of player `index` ({x, y, energy}), or empty if there is none. Surface
## asks once when it places each player.
func player_state(index: int) -> Dictionary:
	if index < 0 or index >= _players.size() or not _players[index] is Dictionary:
		return {}
	return _players[index]


## The pickups that were lying in the world when it was saved (see SaveIO). Pickups asks
## once when the scene starts.
func ground_state() -> Array:
	return _ground


## Marks the game as changed, so the next autosave writes it.
func request_save() -> void:
	_dirty = true


## Writes the slot now. Nothing to write until a surface with players is running.
func save_now() -> void:
	if not Game.saves_enabled or Game.players.is_empty():
		return
	var players := []
	_saved_at.clear()
	for p in Game.players:
		players.append({"x": p.position.x, "y": p.position.y, "energy": p.energy, "pack": p.pack.to_data(), "suit": p.suit.to_data()})
		_saved_at[p.player_id] = p.position
	var stored := {}
	for kind: StringName in Game.stored:
		stored[String(kind)] = Game.stored[kind]
	var ground := []
	var pickups := get_tree().current_scene.get_node_or_null("Pickups") as Pickups if get_tree().current_scene != null else null
	if pickups != null:
		ground = pickups.to_data()
	var meta := {
		"stored": stored,
		"ship_parts": Game.ship_parts.to_data(),
		"nests": _nests_to_save(),
		"sections": Game.sections.to_data(),
		"beacons": Game.sections.beacons_to_data(),
		"ship": Game.ship.to_data(),
		"plan": Game.plan.to_data(),
		"fabricator": Game.fabricator.to_data(),
		"ground": ground,
		"seed": Game.world_seed,
		"planet": String(Game.planet.id),
		"gen": WorldGen.fingerprint(Game.planet, Game.world_seed),
		"played_s": snappedf(played_s, 0.1),
		"players": players,
	}
	var err := SaveIO.write(slot_dir(SLOT), meta, Game.edits.to_bytes())
	if err != OK:
		push_error("[save] could not write slot %d: %s" % [SLOT, error_string(err)])
		return
	_players = players
	_ground = ground
	_dirty = false
	_since_save = 0.0


## The nests, with whatever a Magpie is still carrying counted as already home, so a save
## made mid-raid loses nothing.
func _nests_to_save() -> Dictionary:
	var out := {}
	for key: String in Game.nests:
		out[key] = Game.nests[key].duplicate()
	var creatures := get_tree().current_scene.get_node_or_null("Creatures") as Creatures if get_tree().current_scene != null else null
	if creatures != null:
		for z in creatures.list:
			for kind: StringName in z.carry:
				var nest: Dictionary = out.get(z.nest_key, {})
				nest[String(kind)] = int(nest.get(String(kind), 0)) + z.carry[kind]
				out[z.nest_key] = nest
	return out


## Debug: forget the slot and everything dug, so the next scene load is a new game.
func wipe() -> void:
	Game.stored.clear()
	Game.ship_parts.load_data({})
	Game.nests.clear()
	Game.sections.clear()
	Game.plan = ShipPlan.new()
	Game.fabricator.clear()
	Game.refresh_ship_hull()
	ArtProvider.rebuild_ship()
	Game.ship.load_data({})
	Game.glow.clear()
	SaveIO.wipe(slot_dir(SLOT))
	Game.edits.load_bytes(PackedByteArray())
	_players = []
	_ground = []
	played_s = 0.0
	_dirty = false


func _process(delta: float) -> void:
	if Game.players.is_empty():
		return
	played_s += delta
	_since_save += delta
	if _since_save < AUTOSAVE_S:
		return
	_since_save = 0.0
	if _dirty or _someone_moved():
		save_now()


func _someone_moved() -> bool:
	for p in Game.players:
		if not _saved_at.has(p.player_id) or _saved_at[p.player_id].distance_to(p.position) > MOVED_PX:
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now()


func _on_tile_changed(_cell: Vector2i, _old_id: int, _new_id: int, _by: int) -> void:
	_dirty = true
