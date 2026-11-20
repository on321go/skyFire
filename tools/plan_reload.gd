extends SceneTree
## Debug: a ship built to another plan survives a reload (M4D step 10b). Two runs, with
## saves switched on, against this machine's own save slot (it is wiped at both ends: do
## not run it where a real game is saved):
##   godot --headless --path . --fixed-fps 60 -s res://tools/plan_reload.gd -- --save --write
##   godot --headless --path . --fixed-fps 60 -s res://tools/plan_reload.gd -- --save --read
## --write starts a new game, has the Anvil's four parts built as a tower with an engine
## fitted, and saves. --read loads that save and checks the tower stands as it was saved:
## its plan, its tiles, its own picture, its slots and the engine. Exits non-zero if not.
## Scripts run with -s compile before autoloads exist: nodes are reached through get().

var _surf: Node2D
var _write := false
var _tick := 0
var _built_at := -1


func _initialize() -> void:
	_write = "--write" in OS.get_cmdline_user_args()
	if _write:
		root.get_node("Save").call("wipe")
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)


func _tower_rect(st: Structures) -> Rect2i:
	return Rect2i(Structures.ship_cell_for(st.placements[0], Vector2i(12, 14)), Vector2i(12, 14))


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var game := root.get_node("Game")
	var st := (game.get("edits") as WorldEdits).sampler.structures
	var sections := game.get("sections") as SectionState
	if _write:
		if _tick == 30:
			var fab := game.get("fabricator") as FabricatorState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE]:
					sections.advance(id, to)
			_surf.get_node("Drones").call("_wake", false)
			for kind: StringName in [&"ore", &"ice", &"crystal"]:
				(game.get("stored") as Dictionary)[kind] = 500
			for id: StringName in [&"base", &"nose", &"cargo", &"engines"]:
				fab.hold(id)
				_surf.get_node("Fabricator").call("tap", id)
				_surf.get_node("Fabricator").call("repair", id)
			var plan: ShipPlan = game.get("plan")
			plan.find(&"nose").at = Vector2i(0, 0)
			plan.find(&"cargo").at = Vector2i(2, 2)
			plan.find(&"cargo").flip = true
			plan.find(&"base").at = Vector2i(1, 4)
			plan.find(&"engines").at = Vector2i(0, 6)
			(_surf.get_node("Astronaut") as Node2D).position.x -= 640.0
			if not bool(_surf.get_node("Fabricator").call("build")):
				printerr("plan_reload: the tower would not build")
				quit(1)
				return true
			for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
				game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
		if _built_at < 0 and bool(game.call("ship_assembled")):
			_built_at = _tick
			(game.get("ship") as Ship).fit(1, Item.make(&"engine", 2))
			root.get_node("Save").call("save_now")
			print("plan_reload: built at tick %d and saved: %s" % [_tick, (game.get("plan") as ShipPlan).rows()])
			quit(0)
			return true
		if _tick > 1200:
			printerr("plan_reload: the tower was never built")
			quit(1)
			return true
		return false
	if _tick < 40:
		return false
	var plan: ShipPlan = game.get("plan")
	var ship: Ship = game.get("ship")
	var rect := _tower_rect(st)
	var art: Vector3i = root.get_node("ArtProvider").call("wreck_art", rect.position + Vector2i(5, 0))
	var bad := 0
	var checks := {
		"a ship stands": bool(game.call("ship_assembled")),
		"its plan is the tower": plan.rows() == PackedStringArray([".1AA2.", "1####2", "..S#..", "..S#..", ".##W#.", ".D#CC.", "LE#EEL"]),
		"the cargo is still flipped": plan.find(&"cargo") != null and plan.find(&"cargo").flip,
		"its top tile is hull": int(game.call("tile", rect.position + Vector2i(5, 0))) == WorldGen.Tile.WRECK,
		"beside the cargo is air": int(game.call("tile", rect.position + Vector2i(1, 5))) == WorldGen.Tile.AIR,
		"it is drawn from the ship's own picture": art.x > 0 and bool(root.get_node("ArtProvider").call("is_ship_art", art.x)),
		"its hull is its own": ship.hull.id == &"custom" and ship.hull.engine_slots == 3 and ship.hull.open_slots == 6,
		"the engine is still fitted": ship.item(1) != null and ship.item(1).type == &"engine" and ship.item(1).rarity == 2,
		"the base no longer stands alone": (game.get("fabricator") as FabricatorState).base_taken,
	}
	for what: String in checks:
		if not checks[what]:
			printerr("plan_reload: FAILED: " + what)
			bad += 1
	print("plan_reload: after a reload, %d of %d checks hold; the plan is %s" % [checks.size() - bad, checks.size(), plan.rows()])
	root.get_node("Save").call("wipe")
	quit(bad)
	return true
