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


## ---- Worlds (tech spec M6, section 3)

## Where each player stands now, [x, y] a player: from the scene if one is running, else
## as they were last saved or kept.
func _places_now() -> Array:
	var out := []
	if not Game.players.is_empty():
		for p in Game.players:
			out.append([p.position.x, p.position.y])
		return out
	for saved: Variant in _players:
		if saved is Dictionary and (saved as Dictionary).has("x"):
			out.append([float(saved["x"]), float(saved["y"])])
	return out


## What each player carries and wears now (no place): from the scene if one is running.
func _carried_now() -> Array:
	if Game.players.is_empty():
		var kept := []
		for saved: Variant in _players:
			if saved is Dictionary:
				var d: Dictionary = (saved as Dictionary).duplicate()
				d.erase("x")
				d.erase("y")
				kept.append(d)
		return kept
	var out := []
	for p in Game.players:
		out.append({"energy": p.energy, "look": p.look, "pack": p.pack.to_data(), "suit": p.suit.to_data()})
	return out


func _ground_now() -> Array:
	var pickups := get_tree().current_scene.get_node_or_null("Pickups") as Pickups if get_tree().current_scene != null else null
	return pickups.to_data() if pickups != null else _ground


## Before a world's scene is closed to go to another world: where the players stand, what
## they carry and what lies on the ground are taken from it, for use_world.
func keep_scene() -> void:
	var places := _places_now()
	_ground = _ground_now()
	_players = _carried_now()
	for i in mini(places.size(), _players.size()):
		_players[i]["x"] = places[i][0]
		_players[i]["y"] = places[i][1]


## Makes another world the one in play (Game.use_world), with its art, and has the
## players and the pickups ready for its scene: each player with what they carry, at the
## place they last stood in that world (or, new to it, where that world begins).
## **Call keep_scene first, then close the scene, then this, then open the new scene:**
## no scene of the world left may be running (its chunks draw from the art thrown away here).
func use_world(id: StringName) -> bool:
	if id == Game.world:
		return true
	var places := []
	for saved: Variant in _players:
		if saved is Dictionary and (saved as Dictionary).has("x"):
			places.append([float(saved["x"]), float(saved["y"])])
	if not Game.use_world(id, places, _ground):
		return false
	ArtProvider.forget_world()
	ArtProvider.ensure_world()
	ArtProvider.rebuild_parked()
	_ground = Game.arrived_ground
	for i in _players.size():
		if not _players[i] is Dictionary:
			continue
		_players[i].erase("x")
		_players[i].erase("y")
		if i < Game.arrived_at.size() and Game.arrived_at[i] is Array and (Game.arrived_at[i] as Array).size() == 2:
			_players[i]["x"] = float(Game.arrived_at[i][0])
			_players[i]["y"] = float(Game.arrived_at[i][1])
	_saved_at.clear()
	_dirty = true
	print("[save] now in the world %s (%s, seed %d)" % [id, Game.planet.id, Game.world_seed])
	return true


## From a running scene: to another world and its scene, in one call. The scene is closed
## between frames, never from inside its own code.
func go_to_world(id: StringName, scene: String) -> void:
	keep_scene()
	_go.call_deferred(id, scene)


func _go(id: StringName, scene: String) -> void:
	var tree := get_tree()
	var old := tree.current_scene
	if old != null:
		tree.root.remove_child(old)
		old.free()
	if not use_world(id):
		push_error("[save] no world %s" % id)
	tree.change_scene_to_file(scene)


## One other world's entry in the save.
func _world_entry(planet: PlanetDef, world_seed: int, at: Array, ground: Array, nests: Dictionary) -> Dictionary:
	return {"planet": String(planet.id), "seed": world_seed, "gen": WorldGen.fingerprint(planet, world_seed), "at": at, "ground": ground, "nests": nests}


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
	# A ship that was in space when the game was saved (version 6, tech spec M6 section 7):
	# it is still away, its tiles lifted, and the flight is as it was.
	Game.flight = {}
	Game.fly_built = false
	var away: StandingShip = null
	var flying: Dictionary = meta.get("flight", {}) if meta.get("flight") is Dictionary else {}
	if flying.has("pos") and str(meta.get("world", "home")) != "home":
		var index := int(flying.get("ship", -1))
		away = Game.parked[index] if index >= 0 and index < Game.parked.size() else null
		Game.flight = {"ship": away, "from": int(flying.get("from", 0)), "place": StringName(str(flying.get("place", "build"))),
			"space": {"planet": str(flying.get("planet", "home")), "pos": flying["pos"], "heading": float(flying.get("heading", 0.0)),
				"docked": bool(flying.get("docked", false)), "out": bool(flying.get("out", false))}}
		if away != null:
			Game.flight["col"] = int(flying.get("col", 0))
			away.arriving = true
		else:
			ArtProvider.pad_hidden = true
		Game.fly_built = true
	for s in Game.parked:                            # one saved while the drones carried it: it stands now (no tile changes if it stood already)
		if s != away:
			Game.arrive(s)
	Game.hand = away
	Game.nests.clear()
	var nests: Dictionary = meta.get("nests", {})
	for key: Variant in nests:
		if nests[key] is Dictionary:
			Game.nests[str(key)] = nests[key]
	Game.hold.clear()
	if meta.get("hold") is Array:
		for id: Variant in meta["hold"]:
			Game.hold.append(StringName(str(id)))
	Game.loose_gone = []
	if meta.get("loose_gone") is Array:
		for id: Variant in meta["loose_gone"]:
			Game.loose_gone.append(int(id))
	var stored: Dictionary = meta.get("stored", {})
	for kind in Pack.RESOURCES:
		if int(stored.get(String(kind), 0)) > 0:
			Game.stored[kind] = int(stored[String(kind)])
	# The other worlds of this game (version 6). One made by another generator is set
	# aside by itself: only what was dug in it is lost.
	var worlds: Dictionary = meta.get("worlds", {}) if meta.get("worlds") is Dictionary else {}
	var others: Dictionary = data.get("others", {})
	for key: Variant in worlds:
		var entry: Dictionary = worlds[key] if worlds[key] is Dictionary else {}
		var path := "res://data/planets/%s.tres" % str(entry.get("planet", key))
		var planet := load(path) as PlanetDef if ResourceLoader.exists(path) else null
		var world_seed := int(entry.get("seed", 0))
		if planet == null or String(entry.get("gen", "")) != WorldGen.fingerprint(planet, world_seed):
			print("[save] slot %d: the world %s was made with a different generator: what was dug in it is set aside" % [n, key])
			SaveIO.set_aside_world(slot_dir(n), str(key))
			continue
		var state := WorldState.new()
		state.planet = planet
		state.seed = world_seed
		state.edits = WorldEdits.new(planet, world_seed)
		state.edits.load_bytes(others.get(str(key), PackedByteArray()))
		state.at = entry.get("at", []) if entry.get("at") is Array else []
		state.ground = entry.get("ground", []) if entry.get("ground") is Array else []
		var its_nests: Dictionary = entry.get("nests", {}) if entry.get("nests") is Dictionary else {}
		for nest: Variant in its_nests:
			if its_nests[nest] is Dictionary:
				state.nests[str(nest)] = its_nests[nest]
		Game.put_world(StringName(str(key)), state)
	print("[save] loaded slot %d: %d edits, %d s played, %d other world%s" % [n, Game.edits.edit_count(), int(played_s), Game.other_worlds().size(), "" if Game.other_worlds().size() == 1 else "s"])
	var was_in := StringName(str(meta.get("world", "home")))
	if was_in != Game.HOME and Game.has_world(was_in):       # saved in another world: the game opens there
		use_world(was_in)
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


## The scene a game is played in where it is now: space's for a game that is in space
## (one closed there opens there: tech spec M6 section 7), else the digging world's.
const DIG_SCENE := "res://surface/surface.tscn"
const SPACE_SCENE := "res://space/space.tscn"
func scene_now() -> String:
	return SPACE_SCENE if Game.planet.space != null and Game.flight.has("space") else DIG_SCENE


## True while the game is a ship in space with nobody out of it: there is no astronaut in
## the scene, and the save is written from what was kept when the last world was left.
func afloat() -> bool:
	return Game.players.is_empty() and in_space()


## True while a ship of the game floats in space (its astronaut aboard, or out of it):
## the save carries the flight, and a slot opened again opens there.
func in_space() -> bool:
	return Game.world != Game.HOME and Game.flight.has("space") and (Game.flight["space"] as Dictionary).has("pos")


## What each player carries is taken from the scene, with no place: for a scene that is
## about to take its astronaut aboard a ship (space: BOARD), so that the game goes on
## holding his pack and suit while there is nobody in the scene.
func keep_aboard() -> void:
	_ground = _ground_now()
	_players = _carried_now()
	_dirty = true


## Set by a scene while what it shows is not to be written: the astronaut out of the
## free test ship in space (the SPACE button's ship is no ship of the game's, so there is
## no flight to save him with: written then, a slot would open the digging scene on the
## world of space). Out of a built ship he is saved as he floats (in_space).
var hold := false


## Writes the slot now. Nothing to write until a surface with players is running, or a
## ship of the game is in space.
func save_now() -> void:
	if not Game.saves_enabled or hold or (Game.players.is_empty() and not afloat()):
		return
	var players := []
	if Game.players.is_empty():                      # afloat: what each carries, as it was kept (no place: nobody stands in space)
		for kept: Variant in _players:
			if kept is Dictionary:
				var carried: Dictionary = (kept as Dictionary).duplicate(true)
				carried.erase("x")
				carried.erase("y")
				players.append(carried)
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
	# Home's own things are written where they always were, whichever world is in play;
	# every other world has its entry and its file of edits (version 6).
	var kept_players := players.duplicate(true)      # as this scene has them: the world in play's places
	var in_home := Game.world == Game.HOME
	var home: WorldState = null if in_home else Game.other_worlds()[Game.HOME]
	var worlds := {}
	var others := {}
	for id: StringName in Game.other_worlds():
		if id == Game.HOME:
			continue
		var w := Game.other_worlds()[id]
		worlds[String(id)] = _world_entry(w.planet, w.seed, w.at, w.ground, w.nests)
		others[String(id)] = w.edits.to_bytes() if w.edits != null else PackedByteArray()
	if not in_home:
		var places := []
		for p in Game.players:
			places.append([p.position.x, p.position.y])
		worlds[String(Game.world)] = _world_entry(Game.planet, Game.world_seed, places, ground, _nests_to_save())
		others[String(Game.world)] = Game.edits.to_bytes()
		for i in players.size():                     # at the top: where each stood on home
			players[i].erase("x")
			players[i].erase("y")
			if i < home.at.size() and home.at[i] is Array and (home.at[i] as Array).size() == 2:
				players[i]["x"] = home.at[i][0]
				players[i]["y"] = home.at[i][1]
	var meta := {
		"stored": stored,
		"loose_gone": Game.loose_gone,
		"hold": Game.hold.map(func(id: StringName) -> String: return String(id)),
		"ship_parts": Game.ship_parts.to_data(),
		"nests": _nests_to_save() if in_home else home.nests,
		"world": String(Game.world),
		"worlds": worlds,
		"sections": Game.sections.to_data(),
		"beacons": Game.sections.beacons_to_data(),
		"ships": _ships_to_save(),
		"summary": {"ships": Game.standing().size(), "zone": _zone_now()},
		"plan": Game.plan.to_data(),
		"pads": Game.lit_pads.duplicate(),
		"tutorial": Game.tutorial.duplicate(),
		"fabricator": Game.fabricator.to_data(),
		"ground": ground if in_home else home.ground,
		"seed": Game.game_seed(),
		"planet": String((Game.planet if in_home else home.planet).id),
		"gen": WorldGen.fingerprint(Game.planet if in_home else home.planet, Game.game_seed()),
		"played_s": snappedf(played_s, 0.1),
		"players": players,
	}
	if in_space():                                   # the ship in space: which it is, where it left from, where it floats
		var f := Game.flight
		var sp: Dictionary = f["space"]
		meta["flight"] = {"ship": Game.parked.find(f.get("ship")) if f.get("ship") != null else -1, "from": int(f["from"]), "place": String(f["place"]),
			"col": int(f.get("col", 0)), "planet": String(sp.get("planet", Game.HOME)), "pos": sp["pos"], "heading": float(sp.get("heading", 0.0))}
		if bool(sp.get("docked", false)):
			meta["flight"]["docked"] = true
		if not Game.players.is_empty():              # its astronaut is out of it (step 10): his place is the world of space's own
			meta["flight"]["out"] = true
	var home_edits := Game.edits.to_bytes() if in_home else (home.edits.to_bytes() if home.edits != null else PackedByteArray())
	var err := SaveIO.write(slot_dir(slot), meta, home_edits, others)
	if err != OK:
		push_error("[save] could not write slot %d: %s" % [slot, error_string(err)])
		return
	_players = kept_players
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
	Game.loose_gone = []
	Game.hold.clear()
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
	if Game.world == Game.HOME:
		Game.other_worlds().clear()                  # the game's other worlds go with it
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
