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
var _lift_i := 0
var _own := false                 # and again, as a ship of the tester's own from the test parts
var _odd := false                 # the ship has been taken apart again and built as a tower
var _rebuilt := false             # the ship has been taken apart and BUILD pressed again
const NO_FOOT := -99999
var _anvil_foot := NO_FOOT
var _anvil_at := Vector2i.MAX
var _hold_at := -1               # ticks since he was put beside the loot wreck; negative: not yet
var _hold_pickups := 0
var _busy_first := -1.0          # what Drones.busy_seconds said when the fin was first in the beam, and at the last look
var _busy_last := -1.0
var _busy_said := ""
var _resource_mix_up := false
var _fetch := false              # the last thing: a site's part is fetched with a ship standing
var _crated := {}                # the parts seen as crates in the drones' hands
const LIFT_ORDER: Array[StringName] = [&"cargo", &"nose", &"engines"]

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
	if _tick == 36:                          # each resource tile, broken, throws out its own resource, and taken it is counted as itself
		var pickups := _surf.get_node("Pickups")
		var pack := _a.get("pack") as Pack
		var over := WorldCoords.px_to_cell(_a.position) + Vector2i(0, -3)
		var wrong := PackedStringArray()
		for pair: Array in [[WorldGen.Tile.ORE, &"ore"], [WorldGen.Tile.ICE, &"ice"], [WorldGen.Tile.CRYSTAL, &"crystal"]]:
			_game.call("set_tile", over, pair[0], -1)
			var before := (pickups.get("list") as Array).size()
			_game.call("set_tile", over, WorldGen.Tile.AIR, 0)
			var thrown: Array = pickups.get("list")
			var drop: Pickup = thrown[thrown.size() - 1] if thrown.size() == before + 1 else null
			var held := pack.resource(pair[1])
			if drop == null or drop.resource != pair[1] or drop.count != 1:
				wrong.append("%s tile threw out %s" % [pair[1], "nothing" if drop == null else String(drop.resource)])
				continue
			pickups.call("_take", drop, _a)
			thrown.erase(drop)
			if pack.resource(pair[1]) != held + 1:
				wrong.append("%s taken did not add one %s" % [pair[1], pair[1]])
		print("smoke: an ore, an ice and a crystal tile each threw out its own resource and each was counted as itself: %s" % ("yes" if wrong.is_empty() else ", ".join(wrong)))
		if not wrong.is_empty():
			_resource_mix_up = true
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
		if _resource_mix_up:
			printerr("smoke: a broken tile did not come into the pack as its own resource")
			bad += 1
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
	elif _stage == 3:                       # the drones carry all three sections home, one after another (M4 step 11)
		var sections := _game.get("sections") as SectionState
		_lift_ticks += 1
		var carried: Variant = _surf.get_node("Drones").get("job")       # each part must be a crate before it is flown home (M4D step 1)
		if carried != null and float(carried.get("shrink")) >= 1.0:
			_crated[carried.get("id")] = true
		if _lift_i < LIFT_ORDER.size() and sections.stage(LIFT_ORDER[_lift_i]) == SectionState.AT_BASE:
			_lift_i += 1
			if _lift_i < LIFT_ORDER.size():
				_call_to(LIFT_ORDER[_lift_i])
		if _lift_i == LIFT_ORDER.size():
			var cargo := (_game.get("edits") as WorldEdits).sampler.structures.find(&"cargo")
			var gone := int(_game.call("tile", cargo.cell + cargo.size / 2)) == WorldGen.Tile.AIR
			var ore_left := int((_game.get("stored") as Dictionary).get(&"ore", 0))
			print("smoke: the drones carried the cargo, the nose (across the seam) and the engines home in %d ticks; the cargo's tiles are %s; %d ore left of 100; %d beacons" % [_lift_ticks, "gone" if gone else "STILL THERE", ore_left, sections.beacons.size()])
			if not gone or ore_left != 100 - 3 * (_game.get("t") as Tunables).lift_ore or sections.beacons.size() != 3:
				printerr("smoke: the lifts did not leave the world as they should")
				_bad += 1
			var fab := _game.get("fabricator") as FabricatorState          # ... and all are in the fabricator, with the base (M4D step 2)
			var st := (_game.get("edits") as WorldEdits).sampler.structures
			# the fin dug round at the start (M4D step 12): Salvage has it dug out, it is not one
			# of the three ship parts, it still lies where it was, and the drones cannot be called to it yet
			var fin := st.placements[Structures.SECTIONS]
			var fin_out := sections.stage(fin.id) == SectionState.DUG_OUT
			var counted := int(_surf.get_node("Salvage").call("uncovered_count"))
			var fin_there := false                   # one of its hull tiles is still hull
			for y in fin.size.y:
				for x in fin.size.x:
					if fin.solid[y * fin.size.x + x] != 0:
						fin_there = int(_game.call("tile", fin.cell + Vector2i(x, y))) == WorldGen.Tile.WRECK
			print("smoke: a buried site (%s, %d tiles from the pad) dug round is %s; %d ship parts counted" % [fin.id,
				absi(posmod(fin.cell.x - st.placements[0].cell.x + ring_of(st) / 2, ring_of(st)) - ring_of(st) / 2), "dug out" if fin_out else "NOT DUG OUT", counted])
			if not fin_out or counted > 3 or not fin_there or st.placements.size() != Structures.SECTIONS + (59 if (_game.get("planet") as PlanetDef).zone_count > 0 else 20):
				printerr("smoke: the buried site was not left as it should be")
				_bad += 1
			var pad := Rect2i(_pad_cell(st), ShipSpecs.footprint(ShipSpecs.anvil())["size"])
			var ring := (_game.get("planet") as PlanetDef).ring_tiles()
			var off := posmod(fab.cell.x - pad.position.x + ring / 2, ring) - ring / 2      # its left edge from the pad's, the short way round
			var clear := FabricatorSite.clear_of(pad, ring, fab.cell)
			var footing := false
			for i in FabricatorSite.SIZE.x:
				footing = footing or bool(_game.call("is_solid", fab.cell + Vector2i(i, FabricatorSite.SIZE.y)))
			print("smoke: %d of 3 parts were shrunk to crates in the air; the fabricator at %s (%d from the pad) holds %s" % [_crated.size(), fab.cell, off, fab.ids()])
			if _crated.size() != 3 or not fab.is_set or not clear or not footing or fab.ids().size() != 4 or fab.state(&"base") != FabricatorState.HELD or fab.state(&"nose") != FabricatorState.HELD:
				printerr("smoke: the lifts did not end with three crates in a fabricator standing clear of the pad")
				_bad += 1
			_start_assembly()
			_lift_ticks = 0
			_next_stage()
		elif _lift_ticks > 12000:
			printerr("smoke: the parts did not reach the base (cargo %s, nose %s, engines %s)" % [SectionState.NAMES[sections.stage(&"cargo")], SectionState.NAMES[sections.stage(&"nose")], SectionState.NAMES[sections.stage(&"engines")]])
			quit(1)
			return true
		return false
	elif _stage == 4 and _hold_at >= 0:     # the loot wreck's hold: sealed to a green laser, opened by a blue one (M4D step 13)
		_hold_at += 1
		var sections := _game.get("sections") as SectionState
		var st := (_game.get("edits") as WorldEdits).sampler.structures
		var wreck := _wreck(st)
		_a.position = WorldCoords.cell_center_px(wreck.cell + Vector2i(-2, wreck.size.y - 1))
		_a.set("velocity", Vector2.ZERO)
		var lying := _items_lying() - _hold_pickups
		if _hold_at == 5:
			(_a.get("suit") as Suit).equip(Item.make(&"laser", Rarity.UNCOMMON))
		if _hold_at == 90:
			if sections.stage(_wreck(st).id) != SectionState.BURIED or lying > 0 or bool(_game.call("hold_open", st.placements.find(wreck))):
				printerr("smoke: the wreck's hold opened for a green laser")
				_bad += 1
			(_a.get("suit") as Suit).equip(Item.make(&"laser", Rarity.RARE))
		if _hold_at == 200:
			var in_pack := 0                         # what was thrown out is on the ground or already in his pack
			for item: Item in (_a.get("pack") as Pack).items:
				in_pack += 1
			var open := bool(_game.call("hold_open", st.placements.find(wreck)))
			print("smoke: the loot wreck dug round stayed sealed to a green laser; with a blue one its hold is %s and threw out %d things (%d on the ground, %d picked up)" % [
				"open" if open else "STILL SHUT", lying + in_pack, lying, in_pack])
			if not open or sections.stage(_wreck(st).id) != SectionState.DUG_OUT or lying + in_pack < WreckHold.contents(1).size() or bool(_surf.get_node("Drones").call("liftable", st.placements.find(wreck))):
				printerr("smoke: the wreck's hold did not open as it should (stage %s, %d things wanted, liftable %s)" % [SectionState.NAMES[sections.stage(_wreck(st).id)], WreckHold.contents(1).size(), _surf.get_node("Drones").call("liftable", st.placements.find(wreck))])
				_bad += 1
			quit(mini(_bad, 125))
			return true
	elif _stage == 4 and _fetch:            # the fin is fetched from its site with a ship standing (M4D step 16)
		_lift_ticks += 1
		var sections := _game.get("sections") as SectionState
		var fab := _game.get("fabricator") as FabricatorState
		var wait := float(_surf.get_node("Drones").call("busy_seconds"))        # how long the busy button would say they will be
		if wait > 0.0:
			_busy_first = wait if _busy_first < 0.0 else _busy_first
			_busy_last = wait
			var other := (_game.get("edits") as WorldEdits).sampler.structures.placements[Structures.SECTIONS + 1]
			_a.position = WorldCoords.cell_center_px(other.cell + Vector2i(-1, other.size.y - 1))
			_a.set("velocity", Vector2.ZERO)
			var said: Dictionary = _surf.get_node("Drones").call("call_state", _a)
			if _busy_said == "" and String(said["text"]).begins_with("DRONES BUSY") and not bool(said["ok"]):
				_busy_said = String(said["text"]).replace("\n", " ")
		if sections.stage(&"delta.0") == SectionState.AT_BASE:
			print("smoke: while they carried it the drones said they would be busy %.0f s at first and %.1f s at the last look" % [_busy_first, _busy_last])
			var after: Dictionary = _surf.get_node("Drones").call("call_state", _a)
			print("smoke: beside the other fin the button read \"%s\" while they were away, and \"%s\" once they were back" % [_busy_said, after["text"]])
			if not _busy_said.begins_with("DRONES BUSY 0:") or String(after["text"]) != "CALL DRONES":
				printerr("smoke: the drones' button did not say they were busy, then free")
				_bad += 1
			if _busy_first < 5.0 or _busy_first > 120.0 or _busy_last > 1.0 or float(_surf.get_node("Drones").call("busy_seconds")) != 0.0:
				printerr("smoke: the drones' busy time did not count down to nothing")
				_bad += 1
			var st := (_game.get("edits") as WorldEdits).sampler.structures
			var fin := st.placements[Structures.SECTIONS]
			var gone := true
			for y in fin.size.y:
				for x in fin.size.x:
					gone = gone and int(_game.call("tile", fin.cell + Vector2i(x, y))) != WorldGen.Tile.WRECK
			var screen := _surf.get_node("Fabricator")
			print("smoke: with a ship standing the drones fetched the %s from its site in %d ticks; its tiles are %s; the fabricator holds it: %s; %d generators" % [fin.title, _lift_ticks,
				"gone" if gone else "STILL THERE", fab.state(&"delta.0") == FabricatorState.HELD, sections.beacons.size()])
			if not gone or fab.state(&"delta.0") != FabricatorState.HELD or sections.beacons.size() != 4 or not bool(_game.call("ship_assembled")) \
					or String(screen.call("_title", &"delta.0")) != "DELTA FIN":
				printerr("smoke: the site's part did not reach the fabricator as it should")
				_bad += 1
			# M4D step 13: on to the loot wreck. He is put beside it and the ground is cleared from round it.
			_fetch = false
			_hold_at = 0
			var wreck := _wreck(st)
			for y in range(-2, wreck.size.y + 2):
				for x in range(-2, wreck.size.x + 2):
					var c := wreck.cell + Vector2i(x, y)
					if st.index_at(c) < 0 and int(_game.call("tile", c)) != WorldGen.Tile.AIR:
						_game.call("set_tile", c, WorldGen.Tile.AIR, -1)
			_a.position = WorldCoords.cell_center_px(wreck.cell + Vector2i(-2, wreck.size.y - 1))
			_hold_pickups = _items_lying()
			return false
		if _lift_ticks > 6000:
			printerr("smoke: the drones did not bring the fin home in 6000 ticks (stage %d)" % sections.stage(&"delta.0"))
			quit(1)
			return true
	elif _stage == 4:                       # repaired and assembled: the whole ship stands (M4 step 12)
		_lift_ticks += 1
		if bool(_game.call("ship_assembled")):
			var st := (_game.get("edits") as WorldEdits).sampler.structures
			var ship := _pad_cell(st)
			if _anvil_at == Vector2i.MAX:
				_anvil_at = ship                         # where the Anvil stood: the two tiles below are looked at there for every ship after
			ship = _anvil_at
			if _anvil_foot == NO_FOOT:
				_anvil_foot = ship.y + 10                # the row under the Anvil's feet: every ship built after stands on it
			var nose_tile := int(_game.call("tile", ship + Vector2i(5, 0)))          # where there was sky over the base
			var feet_tile := int(_game.call("tile", ship + Vector2i(0, 9)))          # the ship's left foot
			var stored: Dictionary = _game.get("stored")
			print("smoke: repaired and assembled in %d ticks; ship tiles %s and %s; %d ore, %d ice, %d crystal left" % [_lift_ticks,
					WorldGen.Tile.keys()[nose_tile], WorldGen.Tile.keys()[feet_tile], stored.get(&"ore", 0), stored.get(&"ice", 0), stored.get(&"crystal", 0)])
			var t: Tunables = _game.get("t")
			var fab := _game.get("fabricator") as FabricatorState
			if not _own and (not fab.is_set or not fab.ids().is_empty()):
				printerr("smoke: the fabricator should stand empty once the ship is built")
				_bad += 1
			if not _own and (nose_tile != WorldGen.Tile.WRECK or feet_tile != WorldGen.Tile.WRECK \
					or not _rebuilt and int(stored.get(&"ore", 0)) != 500 - t.repair_nose_ore - t.repair_cargo_ore - t.repair_engines_ore \
					or int(stored.get(&"ice", 0)) != 500 - t.repair_cargo_ice - t.repair_engines_ice or int(stored.get(&"crystal", 0)) != 500 - t.repair_engines_crystal):
				printerr("smoke: the assembled ship or the repair bill is not as it should be")
				_bad += 1
			if _odd:                            # the third ship: the same four parts in another shape (M4D step 10)
				var rect := Rect2i(_pad_cell(st, Vector2i(12, 14)), Vector2i(12, 14))
				var top := int(_game.call("tile", rect.position + Vector2i(5, 0)))          # the nose's antenna cell, four tiles higher than the Anvil's
				var waist := int(_game.call("tile", rect.position + Vector2i(1, 5)))        # beside the cargo, which is alone in its rows: open air
				var foot := int(_game.call("tile", rect.position + Vector2i(0, 13)))        # the engines' left end, on the pad's old foot row
				var art: Vector3i = _surf.get_node("/root/ArtProvider").call("wreck_art", rect.position + Vector2i(5, 0))
				print("smoke: the same parts built as a tower stand %d tiles tall on the Anvil's feet; tiles %s, %s, %s; drawn from the ship's own picture: %s" % [rect.size.y,
						WorldGen.Tile.keys()[top], WorldGen.Tile.keys()[waist], WorldGen.Tile.keys()[foot], art.x > 0])
				if rect.end.y != _anvil_foot or top != WorldGen.Tile.WRECK or waist != WorldGen.Tile.AIR or foot != WorldGen.Tile.WRECK or art.x <= 0 \
						or not bool(_surf.get_node("/root/ArtProvider").call("is_ship_art", art.x)):
					printerr("smoke: a ship from another plan does not stand on the pad as its plan says")
					_bad += 1
				# Free placing (M4D step 11): the tower is taken apart, the tester's short cut hands over the
				# test parts, the Anvil's parts come off the blueprint, and a ship is put together from
				# test parts alone on the screen, tap by tap: a nose on a hull on a cargo bay on three
				# engines, a big wing and a booster each side, one wing flipped.
				var free_screen := _surf.get_node("Fabricator")
				free_screen.call("take_apart")
				_surf.get_node("Drones").call("debug_give_parts")
				free_screen.call("set_free", true)
				for id: StringName in [&"nose", &"cargo", &"base", &"engines"]:
					free_screen.call("lift", id)
				for step: Array in [[&"capsule3", Vector2i(6, 4), false], [&"hull3", Vector2i(6, 6), false], [&"cargo3", Vector2i(6, 8), false], [&"engine3", Vector2i(6, 9), false],
						[&"bigwing", Vector2i(4, 7), false], [&"bigwingb", Vector2i(9, 7), true], [&"booster", Vector2i(2, 8), false], [&"boosterb", Vector2i(10, 8), false]]:
					free_screen.call("tap", step[0])
					if step[2]:
						free_screen.call("flip")
					free_screen.call("tap_cell", step[1])
				var own: ShipPlan = _game.get("plan")
				# a part put down wholly on another is refused and stays in hand; half on, it goes down
				# on top; a chosen part moves to an empty square; a second tap on it leaves it; REMOVE takes it off
				free_screen.call("tap", &"hull2")
				free_screen.call("tap_cell", Vector2i(7, 7))
				var refused: bool = own.find(&"hull2") == null and StringName(free_screen.get("_hand")) == &"hull2"
				free_screen.call("tap_cell", Vector2i(6, 3))
				var lapped: bool = own.find(&"hull2") != null and own.find(&"hull2").at == Vector2i(5, 2) and own.parts.back() == own.find(&"hull2") \
						and own.problems().is_empty() and StringName(free_screen.call("_part_at", Vector2i(6, 3))) == &"hull2"
				free_screen.call("tap_cell", Vector2i(1, 13))
				var moved_to := own.find(&"hull2").at if own.find(&"hull2") != null else Vector2i(-1, -1)
				free_screen.call("tap_cell", Vector2i(1, 13))              # a second tap on it leaves it there (it took it off until 2026-11-26); REMOVE takes it off
				var stayed: bool = own.find(&"hull2") != null
				free_screen.call("lift", &"hull2")
				if not refused or not lapped or moved_to != Vector2i(0, 12) or not stayed or own.find(&"hull2") != null:
					printerr("smoke: putting down, overlapping, moving and removing a part did not go as the taps said (refused %s, overlapped %s, moved to %s)" % [refused, lapped, moved_to])
					_bad += 1
				if own.bounds() != Rect2i(2, 3, 9, 7) or not own.find(&"bigwingb").flip or not bool(free_screen.call("build")):
					printerr("smoke: a ship of the tester's own could not be placed and built: %s %s" % [own.rows(), own.problems()])
					_bad += 1
				for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				_odd = false
				_own = true
				_lift_ticks = 0
				return false
			if _own:                            # that ship stands, and the Anvil's parts are still in the fabricator
				var hull: HullDef = (_game.get("ship") as Ship).hull
				var left := fab.ids()
				var sections_now := _game.get("sections") as SectionState
				print("smoke: a ship of test parts alone, placed by taps, stands: %d engine slots, %.0f thrust; %d parts still in the fabricator" % [hull.engine_slots, hull.thrust, left.size()])
				if hull.id != &"custom" or hull.engine_slots != 5 or not is_equal_approx(hull.thrust, 2500.0) or left.size() != 4 + ShipSpecs.given_parts().size() - 8 or not left.has(&"nose") or not left.has(&"hull2") \
						or sections_now.stage(&"nose") != SectionState.REPAIRED or left.has(&"capsule3"):
					printerr("smoke: the tester's own ship is not as it was placed")
					_bad += 1
				# M4D step 16: with that ship standing, the drones are called to the fin dug round at the
				# start (the pod is refused), and carry it home as a crate
				var drones := _surf.get_node("Drones")
				var pod_i := _index_of(&"pod.6")
				if not bool(drones.call("liftable", pod_i)) or not bool(drones.call("liftable", Structures.SECTIONS)) or (drones.call("lift_cost", pod_i) as Dictionary).size() != 2:
					printerr("smoke: the drones should lift a site's part, and the pod for its repair as well")
					_bad += 1
				_own = false
				_fetch = true
				_lift_ticks = 0
				_call_to(&"delta.0")
				# and he goes to the other fin, dug round too: while the first is carried the button there says they are busy, and how long
				var st2 := (_game.get("edits") as WorldEdits).sampler.structures
				var other := st2.placements[Structures.SECTIONS + 1]
				for d in other.around:
					_game.call("set_tile", other.cell + d, WorldGen.Tile.AIR, -1)
				_a.position = WorldCoords.cell_center_px(other.cell + Vector2i(-1, other.size.y - 1))
				return false
			if _fetch:
				quit(1)                             # not reached: the fetch is watched below
				return true
			if _rebuilt:
				# The same parts in another shape: a tower, six cells by seven (the nose, the cargo under its
				# middle, the base, the engines). Taken apart, planned, built.
				var screen2 := _surf.get_node("Fabricator")
				screen2.call("take_apart")
				var tower: ShipPlan = _game.get("plan")
				tower.find(&"nose").at = Vector2i(0, 0)
				tower.find(&"cargo").at = Vector2i(2, 2)
				tower.find(&"base").at = Vector2i(1, 4)
				tower.find(&"engines").at = Vector2i(0, 6)
				if not tower.ok() or not bool(screen2.call("build")):
					printerr("smoke: the tower could not be planned and built (%s)" % tower.problems())
					_bad += 1
				for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				_odd = true
				_lift_ticks = 0
				return false
			# TAKE APART (M4D step 3): the pad is bare, the parts are back in the fabricator, repaired,
			# a fitted module is back in the store; then BUILD SHIP puts it up again for nothing.
			var built: Ship = _game.get("ship")
			var parts: PartStore = _game.get("ship_parts")
			var engine := Item.make(&"engine", 1)
			built.fit(0, engine)
			var screen := _surf.get_node("Fabricator")
			var apart := bool(screen.call("take_apart"))
			var bare := int(_game.call("tile", ship_cell_probe(st))) == WorldGen.Tile.AIR and int(_game.call("tile", st.placements[0].cell + Vector2i(1, 1))) == WorldGen.Tile.AIR
			print("smoke: taken apart %s; the pad is %s; the fabricator holds %s; %d engine back in the store" % [apart, "bare" if bare else "NOT BARE", fab.ids(), parts.count(engine)])
			if not apart or not bare or bool(_game.call("ship_assembled")) or fab.ids().size() != 4 or not fab.ready_to_build() or parts.count(engine) != 1 or built.item(0) != null or not bool(_game.call("section_gone", 0)):
				printerr("smoke: TAKE APART did not leave a bare pad and four repaired parts")
				_bad += 1
			var before := int(stored.get(&"ore", 0))
			if not bool(screen.call("build")) or int(stored.get(&"ore", 0)) != before:
				printerr("smoke: the ship could not be built again for nothing")
				_bad += 1
			_rebuilt = true
			_lift_ticks = 0
			return false
		if _lift_ticks > 600:
			printerr("smoke: the ship was not assembled")
			quit(1)
			return true
		return false
	elif _stage < 3 and Time.get_ticks_msec() - _stage_ms > WAIT_MS:
		printerr("smoke: chunks did not load within %d ms in stage %d" % [WAIT_MS, _stage])
		quit(1)
		return true
	return false


## The three sections are called dug out, so the drones wake; there is ore in the ship; and
## they are called to the first, as the CALL DRONES button would.
func _start_lift() -> void:
	var sections := _game.get("sections") as SectionState
	for id: StringName in LIFT_ORDER:
		sections.advance(id, SectionState.DUG_OUT)
	(_game.get("stored") as Dictionary)[&"ore"] = 100
	# a buried site (M4D step 12): the first delta fin is dug round, as a player would leave it
	var fin := (_game.get("edits") as WorldEdits).sampler.structures.placements[Structures.SECTIONS]
	for d in fin.around:
		_game.call("set_tile", fin.cell + d, WorldGen.Tile.AIR, -1)
	_surf.get_node("Drones").call("_wake", false)
	_call_to(LIFT_ORDER[0])


func ring_of(_st: Structures) -> int:
	return (_game.get("planet") as PlanetDef).ring_tiles()


## The ground over a section is opened to the sky by script (the player's digging), and
## the drones are called to it.
func _call_to(id: StringName) -> void:
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var part := st.placements[_index_of(id)]
	var rect := LiftPath.start_rect(part.cell, part.size)
	for y in range(-40, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if st.index_at(Vector2i(x, y)) < 0 and int(_game.call("tile", Vector2i(x, y))) != WorldGen.Tile.AIR:
				_game.call("set_tile", Vector2i(x, y), WorldGen.Tile.AIR, -1)
	if not bool(_surf.get_node("Drones").call("call_to", _index_of(id))):
		printerr("smoke: the drones would not be called to the %s" % id)
		_bad += 1


## On the fabricator's screen (M4D step 3) every part is tapped onto the blueprint and the
## three that cost something are repaired from a full store; BUILD SHIP is pressed, the
## ground in the ship's footprint is dug by script and the astronaut is moved well clear.
func _start_assembly() -> void:
	var drones := _surf.get_node("Drones")
	var screen := _surf.get_node("Fabricator")
	var fab := _game.get("fabricator") as FabricatorState
	var stored: Dictionary = _game.get("stored")
	for kind: StringName in [&"ore", &"ice", &"crystal"]:
		stored[kind] = 500
	if bool(screen.call("build")):
		printerr("smoke: the fabricator would build a ship from crates")
		_bad += 1
	screen.call("tap", &"base")
	if fab.state(&"base") != FabricatorState.REPAIRED:
		printerr("smoke: the base, which costs nothing, was not ready as soon as it was placed")
		_bad += 1
	# SNAP: the part just put down is chosen, REMOVE is up for it, takes it off, and it goes back on
	var remove := screen.get("_remove") as Button
	var remove_up := remove.visible and not bool(screen.get("free"))
	remove.pressed.emit()
	var off := (_game.get("plan") as ShipPlan).find(&"base") == null
	if not remove_up or not off or remove.visible or not bool(screen.call("place", &"base")) or fab.state(&"base") != FabricatorState.REPAIRED:
		printerr("smoke: in SNAP a chosen part could not be taken off with REMOVE and put back (up %s, off %s)" % [remove_up, off])
		_bad += 1
	# CLEAR ALL takes everything off and leaves the screen in FREE; back to SNAP, the base goes on again
	screen.call("clear_all")
	var cleared := (_game.get("plan") as ShipPlan).parts.is_empty() and bool(screen.get("free")) and fab.state(&"base") == FabricatorState.REPAIRED
	screen.call("set_free", false)
	if not cleared or bool(screen.get("free")) or not bool(screen.call("place", &"base")):
		printerr("smoke: CLEAR ALL did not empty the blueprint and leave the parts to place again")
		_bad += 1
	for id: StringName in LIFT_ORDER:
		screen.call("tap", id)
		if fab.state(id) != FabricatorState.PLACED or bool(screen.call("build")) or not bool(screen.call("repair", id)):
			printerr("smoke: the %s could not be placed and repaired on the fabricator's screen" % id)
			_bad += 1
	_a.position.x -= 640.0
	_a.set("velocity", Vector2.ZERO)
	if not bool(screen.call("build")):
		printerr("smoke: BUILD SHIP would not start the assembly")
		_bad += 1
	for cell: Vector2i in drones.call("_assembly_blocked"):
		_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)


## A cell that is hull only while the ship stands: the top of its nose, over the base.
func ship_cell_probe(st: Structures) -> Vector2i:
	return _pad_cell(st) + Vector2i(5, 0)


## Where the ship of the plan there is now stands on the build pad, its footprint's top-left
## tile: on a planet of landing grounds it stands on its engines on the ground's floor
## (ArtProvider.pad_cell); on the planet of milestones 1 to 4 its feet are in the ground.
func _pad_cell(st: Structures, size: Vector2i = Vector2i.ZERO) -> Vector2i:
	if (_game.get("planet") as PlanetDef).zone_count > 0:
		return root.get_node("ArtProvider").call("pad_cell", _game.call("pad_plan"))
	return Structures.ship_cell(st.placements[0]) if size == Vector2i.ZERO else Structures.ship_cell_for(st.placements[0], size)


## The components lying on the ground. Not the resources: clearing the ground round the
## wreck throws out whatever ore and ice was in it, which he then gathers, so the list as
## a whole grows and shrinks for reasons that are not the hold's.
func _items_lying() -> int:
	var n := 0
	for p: Variant in _surf.get_node("Pickups").get("list") as Array:
		n += 1 if p.get("item") != null else 0
	return n


## The loot wreck: wreck.10 on the old planet; on the planet of zones wherever the seed put it.
func _wreck(st: Structures) -> Structures.Placement:
	for p in st.placements:
		if p.part == &"wreck":
			return p
	return null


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
				if got != TileAtlasBuilder.atlas_coords(id, m, TileAtlasBuilder.variant_for(id, cell), (_game.get("planet") as PlanetDef).pattern_at(cell.x)):
					bad += 1
	return bad
