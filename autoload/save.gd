extends Node
## Save: slot I/O and autosave timing (tech spec section 9). SLOTS slots (tech spec M5
## section 9); the slot picker (ui/slot_picker.gd) is the game's first scene and chooses
## one: open_slot().
##
## open_slot takes the slot's seed first (everything is generated from it: a new game draws
## a random one), then loads the edits into Game.edits and keeps the players' saved state
## for Surface to place them. Once in a run of the game: the world's art is built for one
## seed. A scene opened without the picker (tools, tests) plays an unsaved game on seed 1
## in slot 0. A save made with a different world generator (WorldGen.fingerprint) is set
## aside, not loaded: its edits would no longer line up with the ground.
##
## Saves happen every AUTOSAVE_S if anything changed, and at once when the app is paused,
## loses focus or is closed. Off in headless runs (tools/check.sh, the smoke test) unless
## the command line has `-- --save`.

const SLOTS := 3
const AUTOSAVE_S := 30.0
## The astronaut a new game in each slot wears (AstronautSpriteBuilder.Look), so the slots
## are told apart at a glance: the first is the white one the game has always started in.
const NEW_LOOKS: PackedInt32Array = [1, 0, 2]

var slot: int = 0               # the slot in play
var new_look: int = -1          # a new game was started in this run: the look its astronaut begins in (Surface asks); -1: not
const MOVED_PX := 16.0          # a player further than this from where they were saved counts as a change

var played_s: float = 0.0

var _players: Array = []        # saved player states ({x, y, energy, pack, suit}), waiting for Surface
var _ground: Array = []         # saved pickups, waiting for Pickups
var _dirty: bool = false
var _since_save: float = 0.0
var _saved_at: Dictionary[int, Vector2] = {}


## Where the slots are kept. A check that writes saves (tools/smoke_slots.gd) points this
## somewhere of its own first, so that it never touches a player's.
var root := "user://slots"


func slot_dir(n: int) -> String:
	return "%s/slot_%d" % [root, n]


func _ready() -> void:
	Events.tile_changed.connect(_on_tile_changed)
	# Anything found, stored or worn is worth a save at the next autosave.
	Events.resource_collected.connect(func(_p: int, _k: StringName, _n: int) -> void: _dirty = true)
	Events.item_collected.connect(func(_p: int, _i: Item) -> void: _dirty = true)
	Events.resources_stored.connect(func(_p: int) -> void: _dirty = true)
	Events.section_moved.connect(func(_id: StringName) -> void: _dirty = true)


## What the slot picker shows of slot `n`: {"empty": no save; "stale": a save of another
## world, which is set aside when the slot is opened; "seed", "played_s", "ships" (standing),
## "zone", "look"}.
## The zone the first astronaut stands in (0 on a planet with none): what a slot's card names.
func _zone_now() -> int:
	return Game.planet.zone_of(floori(Game.players[0].position.x / WorldCoords.TILE_PX)) if not Game.players.is_empty() else 0


func slot_summary(n: int) -> Dictionary:
	var meta := SaveIO.read_meta(slot_dir(n))
	if meta.is_empty():
		return {"empty": true}
	var summary: Dictionary = meta.get("summary", {}) if meta.get("summary") is Dictionary else {}
	var players: Array = meta.get("players", []) if meta.get("players") is Array else []
	var look := Game.t.astronaut_look
	if not players.is_empty() and players[0] is Dictionary:
		look = int((players[0] as Dictionary).get("look", look))
	var seed_n := int(meta.get("seed", 1))
	return {"empty": false, "stale": String(meta.get("gen", "")) != WorldGen.fingerprint(Game.planet, seed_n), "seed": seed_n,
		"played_s": float(meta.get("played_s", 0.0)), "ships": int(summary.get("ships", 0)), "zone": int(summary.get("zone", 0)), "look": look}


## Makes slot `n` the one in play and loads it: the game continues from its save, or, with
## none (or one of another world, which is set aside), a new game begins on a random seed
## (`new_seed` if given: tests). Call before any scene of the world is opened; after leave_game, again.
func open_slot(n: int, new_seed: int = -1) -> void:
	slot = clampi(n, 0, SLOTS - 1)
	var summary := slot_summary(slot)
	var fresh := bool(summary["empty"]) or bool(summary.get("stale", false))
	if fresh:
		Game.world_seed = new_seed if new_seed > 0 else 2 + randi() % 999_998
		new_look = NEW_LOOKS[slot % NEW_LOOKS.size()]
		if not bool(summary["empty"]):
			SaveIO.set_aside(slot_dir(slot))
		print("[save] slot %d: a new game on seed %d" % [slot, Game.world_seed])
	else:
		Game.world_seed = int(summary["seed"])
	Game.edits = null                                # the world of this seed, whatever was asked for before
	Game.loot = null
	ArtProvider.ensure_world()
	if not fresh:
		load_slot(slot)


## Forgets slot `n` for good (the picker's DELETE): its save and any set aside.
func delete_slot(n: int) -> void:
	SaveIO.wipe(slot_dir(n))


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
	# The ships that stand away from the pad, before the pad is asked about: an Anvil on a
	# berth or in the open is why the pad is bare though its sections are ASSEMBLED
	# (Game.ship_assembled). Read after, a second Anvil stood on the pad of every game
	# loaded with the first one away (Joey, 2026-11-24: "I had 2 Anvils").
	var ships: Array = meta.get("ships", []) if meta.get("ships") is Array else []
	Game.parked.clear()                              # their tiles are in the edits already
	for i in range(1, ships.size()):
		var parked := StandingShip.from_data(ships[i], ShipSpecs.library()) if ships[i] is Dictionary and LandingGrounds.has(Game.planet) else null
		if parked != null:
			Game.parked.append(parked)
	Game.reconcile_plan()                            # the plan holds what is on the blueprint, no more
	Game.refresh_ship_hull()                         # its slots, before what is fitted in them
	ArtProvider.rebuild_ship()                       # and its picture and tiles, before any chunk draws
	Game.ship.load_data(ships[0] if not ships.is_empty() and ships[0] is Dictionary else {})
	Game.lit_pads.clear()                            # the teleport pads that are lit (a save from before them: Drones lights those it can tell)
	var pads: Variant = meta.get("pads", [])
	if pads is Array:
		for z: Variant in pads:
			if (z is int or z is float) and not Game.lit_pads.has(int(z)):
				Game.lit_pads.append(int(z))
	Game.tutorial = {}
	var told: Variant = meta.get("tutorial", {})
	if told is Dictionary:
		for key: Variant in told:
			if bool(told[key]):
				Game.tutorial[str(key)] = true
	ArtProvider.rebuild_parked()
	for s in Game.parked:                            # one saved while the drones carried it: it stands now (no tile changes if it stood already)
		Game.arrive(s)
	Game.hand = null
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
		players.append({"x": p.position.x, "y": p.position.y, "energy": p.energy, "look": p.look, "pack": p.pack.to_data(), "suit": p.suit.to_data()})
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
		"ships": _ships_to_save(),
		"summary": {"ships": Game.standing().size(), "zone": _zone_now()},
		"plan": Game.plan.to_data(),
		"pads": Game.lit_pads.duplicate(),
		"tutorial": Game.tutorial.duplicate(),
		"fabricator": Game.fabricator.to_data(),
		"ground": ground,
		"seed": Game.world_seed,
		"planet": String(Game.planet.id),
		"gen": WorldGen.fingerprint(Game.planet, Game.world_seed),
		"played_s": snappedf(played_s, 0.1),
		"players": players,
	}
	var err := SaveIO.write(slot_dir(slot), meta, Game.edits.to_bytes())
	if err != OK:
		push_error("[save] could not write slot %d: %s" % [slot, error_string(err)])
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


## Forgets the game that was in play, so the slot picker can open any slot next (open_slot
## was once a run until 2026-11-26). Called by the picker once the game's scene is gone:
## while it runs its nodes still ask for the world.
var leaving := false            # set by the hub's SAVE AND EXIT, which saves; the picker then calls leave_game
func leave_game() -> void:
	leaving = false
	Game.forget_game()
	ArtProvider.forget_world()
	_players = []
	_ground = []
	_saved_at.clear()
	played_s = 0.0
	new_look = -1
	_dirty = false
	_since_save = 0.0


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
	SaveIO.wipe(slot_dir(slot))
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


## The save's "ships": the build pad's first, standing or not (as it always was), then
## each ship on a berth with its plan and its place (StandingShip.to_data).
func _ships_to_save() -> Array:
	var out := [Game.ship.to_data()]
	for s in Game.parked:
		out.append(s.to_data())
	return out
