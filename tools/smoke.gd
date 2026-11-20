extends SceneTree
## Headless play smoke test, run by tools/check.sh: boots the surface scene, drives the
## astronaut through a scripted PlayerInput (tunnel, dig down, jetpack), teleports to force
## chunks to unload and reload, then checks every drawn cell against world state.
## Exits non-zero on a mismatch; check.sh also fails on any script error in the log.
## Scripts run with -s compile before autoloads exist, so nothing here may name a class that
## uses Game or ArtProvider: nodes are reached through Node and get().

var _surf: Node2D
var _a: CharacterBody2D
var _mgr: Node
var _game: Node
var _inp: PlayerInput
var _tick := 0
var _stage := 0
var _stage_ms := 0
var _bad := 0
var _lift_ticks := 0
var _nose_called := false

const WAIT_MS := 20000        # worker threads run in real time; headless ticks do not


func _initialize() -> void:
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	_a = _surf.get_node("Astronaut")
	_mgr = _surf.get_node("ChunkManager")
	_game = root.get_node("Game")
	if _a.get_script() == null or _mgr.get_script() == null:
		printerr("smoke: scene scripts failed to load")
		quit(1)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	(_surf.get("_input_source") as Node).set("input", null)      # we are the input source
	if _tick < 30:
		_inp = _a.get("input")
		return false
	_inp.jump_pressed = false
	_inp.jump_held = false
	_inp.move = Vector2.ZERO
	_inp.aim = Vector2.ZERO
	if _tick == 31 or _tick == 32:           # a pickup: an ore tile over the astronaut's head, then broken
		var over := WorldCoords.px_to_cell(_a.position) + Vector2i(0, -3)
		_game.call("set_tile", over, WorldGen.Tile.ORE if _tick == 31 else WorldGen.Tile.AIR, -1 if _tick == 31 else 0)
	if _tick == 33:                          # a buried component: break the green showpiece's tile, a pickup must appear
		var gen := _game.get("loot") as LootGen
		for cell: Vector2i in gen.showpieces:
			if gen.showpieces[cell].rarity == Rarity.UNCOMMON:
				_game.call("set_tile", cell, WorldGen.Tile.AIR, 0)
		var parts := 0
		for p: Pickup in _surf.get_node("Pickups").get("list"):
			if p.item != null:
				parts += 1
		print("smoke: %d component pickup from the green showpiece" % parts)
		if parts != 1 or _game.call("loot_at", gen.showpieces.keys()[0]) != null and gen.showpieces[gen.showpieces.keys()[0]].rarity == Rarity.UNCOMMON:
			printerr("smoke: breaking the showpiece's tile did not free exactly one component")
			quit(1)
			return true
	if _tick < 270:                         # tunnel left through whatever is there
		_inp.move.x = -1.0
		_inp.aim = Vector2(-1.0, 0.12)
	elif _tick < 510:                       # shaft straight down
		_inp.aim = Vector2(0.0, 1.0)
	elif _tick < 600:                       # jetpack back up
		_inp.jump_held = true
		_inp.jump_pressed = _tick == 510
	elif _stage == 0:                       # far away: every chunk unloads, new ones load
		_a.position.x += 6000.0
		_a.velocity = Vector2.ZERO
		_next_stage()
	elif _stage == 1 and _settled():        # and back: edited chunks reload with their edits
		_a.position.x -= 6000.0
		_next_stage()
	elif _stage == 2 and _settled():
		var bad := _mismatches()
		var edits := (_game.get("edits") as WorldEdits).edit_count()
		var live := (_mgr.get("_live") as Dictionary).size()
		print("smoke: %d edits, %d live chunks, %d cells out of step with world state" % [edits, live, bad])
		if edits == 0 or live == 0:
			printerr("smoke: the laser broke nothing, or no chunks loaded")
			bad += 1
		# Wearing a part changes the astronaut's numbers (the hub's EQUIP does exactly this).
		var pack := _a.get("pack") as Pack
		var bare := (_a.get("stats") as SuitStats).jet_fly_speed
		pack.add_item(Item.make(&"jetpack", Rarity.UNCOMMON))
		pack.equip(pack.items.size() - 1, _a.get("suit") as Suit)
		_a.call("refresh_stats")
		var worn := (_a.get("stats") as SuitStats).jet_fly_speed
		print("smoke: jet speed %.0f bare, %.0f wearing a green jetpack" % [bare, worn])
		if worn <= bare:
			printerr("smoke: equipping a jetpack did not change the astronaut's numbers")
			bad += 1
		var ore := (_a.get("pack") as Pack).resource(&"ore") + int((_game.get("stored") as Dictionary).get(&"ore", 0))    # it is unloaded if the ship is near
		print("smoke: %d ore in the pack or the ship" % ore)
		if ore < 1:
			printerr("smoke: the ore dropped over the astronaut was not picked up")
			bad += 1
		# A glow crystal gives its charge and goes dim (GlowCharge): one is put beside the
		# astronaut, his tank is emptied and he is charged from it for long enough to spend it twice over.
		var t: Tunables = _game.get("t")
		var beside := WorldCoords.px_to_cell(_a.position) + Vector2i(1, 0)
		_game.call("set_tile", beside, WorldGen.Tile.GLOW, -1)
		_a.set("_sun_in", 0)
		_a.call("_scan", t)
		var glow := _game.get("glow") as GlowCharge
		var lit := 0
		for c: Vector2i in _a.get("_glow_cells"):
			if not glow.is_dim(c, float(_game.call("now")), t.glow_regrow_s):
				lit += 1
		_a.set("energy", 0.0)
		var given := 0.0
		for i in int(lit * t.glow_charge / t.recharge_glow * 60.0 * 2.0):
			given += float(_a.call("_take_glow", 1.0 / 60.0, t, 0.0))
		print("smoke: %d glow crystal(s) in reach gave %.0f energy and went dim" % [lit, given])
		if lit < 1 or absf(given - lit * t.glow_charge) > 0.5 or not glow.is_dim(WorldCoords.wrap_cell(beside, (_game.get("planet") as PlanetDef).ring_tiles()), float(_game.call("now")), t.glow_regrow_s):
			printerr("smoke: a glow crystal did not give exactly its charge and go dim")
			bad += 1
		_bad = bad
		_start_lift()
		_next_stage()
	elif _stage == 3:                       # the drones carry the cargo section home (M4 step 11)
		var sections := _game.get("sections") as SectionState
		_lift_ticks += 1
		if sections.stage(&"cargo") == SectionState.AT_BASE and not _nose_called:
			# then the nose, which in seed 1 lies the other side of the ring's seam from the base
			_nose_called = true
			if not bool(_surf.get_node("Drones").call("call_to", _index_of(&"nose"))):
				printerr("smoke: the drones would not be called to the nose")
				_bad += 1
		if sections.stage(&"cargo") == SectionState.AT_BASE and sections.stage(&"nose") == SectionState.AT_BASE:
			var cargo := (_game.get("edits") as WorldEdits).sampler.structures.find(&"cargo")
			var gone := int(_game.call("tile", cargo.cell + cargo.size / 2)) == WorldGen.Tile.AIR
			var ore_left := int((_game.get("stored") as Dictionary).get(&"ore", 0))
			print("smoke: the drones carried the cargo and the nose home in %d ticks; the cargo's tiles are %s; %d ore left of 100; %d beacons" % [_lift_ticks, "gone" if gone else "STILL THERE", ore_left, sections.beacons.size()])
			if not gone or ore_left != 100 - 2 * (_game.get("t") as Tunables).lift_ore or sections.beacons.size() != 2:
				printerr("smoke: the lifts did not leave the world as they should")
				_bad += 1
			quit(mini(_bad, 125))
			return true
		if _lift_ticks > 9000:
			printerr("smoke: the parts did not reach the base (cargo %s, nose %s)" % [SectionState.NAMES[sections.stage(&"cargo")], SectionState.NAMES[sections.stage(&"nose")]])
			quit(1)
			return true
		return false
	elif _stage < 3 and Time.get_ticks_msec() - _stage_ms > WAIT_MS:
		printerr("smoke: chunks did not load within %d ms in stage %d" % [WAIT_MS, _stage])
		quit(1)
		return true
	return false


## The three sections are called dug out, so the drones wake; the ground over the cargo is
## opened to the sky by script (the player's digging); there is gel in the ship; and the
## drones are called to it as the CALL DRONES button would.
func _start_lift() -> void:
	var sections := _game.get("sections") as SectionState
	for id: StringName in [&"nose", &"cargo", &"engines"]:
		sections.advance(id, SectionState.DUG_OUT)
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var index := _index_of(&"cargo")
	var cargo := st.placements[index]
	var rect := LiftPath.start_rect(cargo.cell, cargo.size)
	for y in range(-40, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if st.index_at(Vector2i(x, y)) < 0 and int(_game.call("tile", Vector2i(x, y))) != WorldGen.Tile.AIR:
				_game.call("set_tile", Vector2i(x, y), WorldGen.Tile.AIR, -1)
	(_game.get("stored") as Dictionary)[&"ore"] = 100
	var drones := _surf.get_node("Drones")
	drones.call("_wake", false)
	if not bool(drones.call("call_to", index)):
		printerr("smoke: the drones would not be called to the cargo")
		_bad += 1


func _index_of(id: StringName) -> int:
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	for i in st.placements.size():
		if st.placements[i].id == id:
			return i
	return -1


func _next_stage() -> void:
	_stage += 1
	_stage_ms = Time.get_ticks_msec()


## The view has caught up with the astronaut and every wanted chunk is drawn.
func _settled() -> bool:
	var cam := root.get_viewport().get_camera_2d()
	return cam != null and absf(cam.position.x - _a.position.x) < 2.0 and int(_mgr.get("pending_count")) == 0 \
			and not bool(_a.get("frozen")) and (_mgr.get("_ready_data") as Dictionary).is_empty()


## Every cell of every live chunk must show the tile, edge mask and look that world state says.
func _mismatches() -> int:
	var bad := 0
	var live: Dictionary = _mgr.get("_live")
	var e := _game.get("edits") as WorldEdits
	var decor_row := WorldGen.Tile.size() - 1
	var art := root.get_node("ArtProvider")
	for coord: Vector2i in live:
		var chunk: TileMapLayer = live[coord]
		for ly in WorldCoords.CHUNK_TILES:
			for lx in WorldCoords.CHUNK_TILES:
				var cell := WorldCoords.chunk_local_to_cell(coord, Vector2i(lx, ly))
				var id := e.tile(cell)
				var got := chunk.get_cell_atlas_coords(Vector2i(lx, ly))
				var source := chunk.get_cell_source_id(Vector2i(lx, ly))
				if source > 0:                      # a hull section's art: on an uncovered WRECK tile, or hanging into open air
					var want: Vector3i = art.call("wreck_art", cell)
					if Vector3i(source, got.x, got.y) != want or not (id == WorldGen.Tile.AIR or (id == WorldGen.Tile.WRECK and e.wreck_shows(cell))):
						bad += 1
					continue
				if id == WorldGen.Tile.WRECK:       # still buried: must be drawn as the ground it lies in
					if e.wreck_shows(cell):
						bad += 1
					id = e.sampler.terrain(cell)
				if id == WorldGen.Tile.AIR:
					if got != Vector2i(-1, -1) and got.y != decor_row:
						bad += 1
					continue
				var m := 0
				if e.tile(cell + Vector2i.UP) == WorldGen.Tile.AIR:
					m |= TileAtlasBuilder.UP
				if e.tile(cell + Vector2i.RIGHT) == WorldGen.Tile.AIR:
					m |= TileAtlasBuilder.RIGHT
				if e.tile(cell + Vector2i.DOWN) == WorldGen.Tile.AIR:
					m |= TileAtlasBuilder.DOWN
				if e.tile(cell + Vector2i.LEFT) == WorldGen.Tile.AIR:
					m |= TileAtlasBuilder.LEFT
				if got != TileAtlasBuilder.atlas_coords(id, m, TileAtlasBuilder.variant_for(id, cell)):
					bad += 1
	return bad
