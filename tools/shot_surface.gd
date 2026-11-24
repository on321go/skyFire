extends SceneTree
## Debug: real pictures of the digging game, as tools/shot_toy.gd does for the launch toy.
## Needs a GL context; on the assistant's Linux shell that is a virtual display:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_surface.gd -- --at=140,200
## Stands at the start. At tick 100 it puts an ore, an ice and a crystal tile in the air to the
## astronaut's left and breaks them at tick 110 (--drops=N does that N times over, to fill a
## pack), then writes debug_out/surface_<tick>.png for each tick in --at. --walk makes the
## astronaut walk left from tick 130. --cell=X,Y holds him at that cell instead (inside rock
## if need be), to look at somewhere else, such as a buried component's glint; --dig=X,Y
## breaks that cell at tick 110. --hub fills the pack with a spread of parts, wears three and
## opens the hub at tick 60 with one selected. --laser=R wears a laser of rarity R (0 to 4);
## --fire=X,Y holds the beam in that direction from tick 60. --scan=T presses the scanner at tick T. --build opens the Constructor on a part-built ship. --wake=T wakes the drones at tick T. --yard=T puts all three sections at the base; --assemble=T then presses ASSEMBLE (--dig=1,1 clears the lit ground a second later). --lift=ID calls them to a section with him beside it; --shaft=T then opens the ground over it; --follow keeps him beside the load and writes stills of it shrinking to a crate (M4D step 1). --fab=N opens the fabricator's screen in one of five states (see _fab). --map=T opens the dig map (see _map). --panel=N opens the tuning panel on page N. --energy=E sets his suit energy at tick 60. --store=K,R (with --hub) selects a count in the ship's store. --wear=TYPE:R wears any part.
## --stand=X sets him down on the surface at column X and lets him stand (for things that need his feet on the ground). Saves are switched off for the run.
## A still shows layout and art, not motion or sound: those need a person.
var _surf: Node2D
var _tick := 0
var _shots := {}
var _want := -1
var _drops := 1
var _walk := false
var _hub := false
var _build := false              # --build: modules in the store, some fitted, and the Constructor open at tick 60 with one selected
var _yard := -1                  # --yard=T: at tick T all three sections are at the base (cargo and engines repaired), drones awake, ore in the ship
var _assemble := -1              # --assemble=T: at tick T the nose is repaired too and ASSEMBLE is pressed; --dig=1 with it also clears the lit ground
var _lift := &""                # --lift=ID: the drones are called to that section at tick 70, with him held beside it
var _follow := false             # --follow (with --lift and --shaft): he is held beside the load as it rises, and stills are written as it shrinks (three) and of the crate being carried
var _marks := {}
var _packed_ticks := 0
var _fab := -1                   # --fab=N: at tick 70 the drones are awake and the fabricator's screen is opened in state N: 0 two crates in its list, 1 one ready, one placed and chosen, one in the list, one in the ground, 2 all ready, 3 the ship built (BUILD SHIP at tick 70, the screen opened again at 440); 4 is 3 taken apart at 440, the screen closed (the bare pad); 5 is 3 with the screen left closed, to watch the build in beams from tick 70; 6 is 5 taken apart and built again at 440; 8 is free placing part way (Give parts, two test parts down, a flipped wing in hand), 9 a whole ship of test parts ready to build, 10 that ship built (look from tick 470); 11 a ship whose parts overlap on the blueprint, 12 that ship built, 13 and 14 the same with three parts flipped top for bottom; 15 Give parts and nothing put down (the list, Joey's six whole ships in it); 16 his Interceptor alone on the blueprint, 17 it built (look from tick 300), 18 and 19 the same for the Heavy; 20 the SHIPS page after Give parts (the pod found, the rest here), 21 with the Heavy chosen (LAY OUT); 22 the SHIPS page at the start of a game; 7 is 5 with the four parts planned as a tower, the cargo flipped (a ship from another plan: M4D step 10)
var _map := -1                   # --map=T: the dig map is opened at tick T; with --yard, each lifted part has left its generator; --found=ID has that buried part showing
var _found := &""
var _pod := -1                   # --pod=N: see where it is used
var _fins := 0                   # --fins=N (with --fab=2 or 3): the two delta fins from the sites are in the fabricator and N of them are tapped into their places beside the Anvil
var _uncover: Array[StringName] = []   # --uncover=ID,ID: at tick 70 each of those buried sections or sites (Structures ids: cargo, delta.0, pod.6) has the ground cleared from round it, and he is held beside the first
var _shaft := -1                 # --shaft=T (with --lift): at tick T the ground over the part is opened to the sky
var _wake := -1                  # --wake=T: at tick T all three buried sections are called dug out, so the drones wake
var _panel := -1                 # --panel=N: open the tuning panel at tick 60 on page N (0 tuning, 1 loot)
var _energy := -1.0              # --energy=E: his suit energy is set to E at tick 60 (with --cell beside glow crystals, he drains them)
var _store := Vector2i(-1, -1)   # --store=K,R with --hub: select kind K (index into Item.TYPES) of rarity R in the ship's store, holding 12 of it
var _wear_type := &""            # --wear=TYPE:R: wear a part of that type and rarity
var _wear_rarity := 0
var _stand := -99999             # --stand=X: put him down on the surface at column X at tick 60, and leave him be
var _scan := -1                  # --scan=T: press the scanner at tick T
var _wear := -1                  # --laser=R: wear a laser of that rarity (0 to 4)
var _fire := Vector2.ZERO        # --fire=X,Y: hold the beam that way from tick 60
var _hold := Vector2i(0, -99999)
var _dig := Vector2i(0, -99999)
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view-h="):               # --view-h=682: the view is that many canvas px tall, as on an iPad (with --resolution 2730x2046: 910 x 682 at k 3; an iPhone: --view-h=241 --resolution 2620x1205)
			(root.get_node("Game").get("t") as Tunables).desktop_view_height = a.get_slice("=", 1).to_int()
			root.get_node("Game").call("apply_scale")
		if a.begins_with("--drops="):
			_drops = a.get_slice("=", 1).to_int()
		if a.begins_with("--cell=") or a.begins_with("--dig="):
			var v := Vector2i(a.get_slice("=", 1).get_slice(",", 0).to_int(), a.get_slice("=", 1).get_slice(",", 1).to_int())
			if a.begins_with("--cell="):
				_hold = v
			else:
				_dig = v
		if a.begins_with("--laser="):
			_wear = a.get_slice("=", 1).to_int()
		if a.begins_with("--fire="):
			_fire = Vector2(a.get_slice("=", 1).get_slice(",", 0).to_float(), a.get_slice("=", 1).get_slice(",", 1).to_float())
		if a.begins_with("--scan="):
			_scan = a.get_slice("=", 1).to_int()
		if a.begins_with("--stand="):
			_stand = a.get_slice("=", 1).to_int()
		if a.begins_with("--wear="):
			_wear_type = StringName(a.get_slice("=", 1).get_slice(":", 0))
			_wear_rarity = a.get_slice(":", 1).to_int()
		if a.begins_with("--store="):
			_store = Vector2i(a.get_slice("=", 1).get_slice(",", 0).to_int(), a.get_slice("=", 1).get_slice(",", 1).to_int())
		if a.begins_with("--energy="):
			_energy = a.get_slice("=", 1).to_float()
		if a.begins_with("--panel="):
			_panel = a.get_slice("=", 1).to_int()
		if a.begins_with("--wake="):
			_wake = a.get_slice("=", 1).to_int()
		if a.begins_with("--lift="):
			_lift = StringName(a.get_slice("=", 1))
		if a.begins_with("--fab="):
			_fab = a.get_slice("=", 1).to_int()
		if a.begins_with("--map="):
			_map = a.get_slice("=", 1).to_int()
		if a.begins_with("--uncover="):
			for id in a.get_slice("=", 1).split(","):
				_uncover.append(StringName(id))
		if a.begins_with("--pod="):
			_pod = a.get_slice("=", 1).to_int()
		if a.begins_with("--fins="):
			_fins = a.get_slice("=", 1).to_int()
		if a.begins_with("--found="):
			_found = StringName(a.get_slice("=", 1))
		if a == "--follow":
			_follow = true
			_shots[999999] = true                     # not done until the crate has been seen in the air
		if a.begins_with("--shaft="):
			_shaft = a.get_slice("=", 1).to_int()
		if a.begins_with("--yard="):
			_yard = a.get_slice("=", 1).to_int()
		if a.begins_with("--assemble="):
			_assemble = a.get_slice("=", 1).to_int()
		if a == "--build":
			_build = true
		if a == "--hub":
			_hub = true
		if a == "--walk":
			_walk = true
		if a.begins_with("--at="):
			for v in a.get_slice("=", 1).split(","):
				_shots[v.to_int()] = true
	root.get_node("Game").set("saves_enabled", false)
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	RenderingServer.frame_post_draw.connect(_snap)
func _physics_process(_d: float) -> bool:
	_tick += 1
	var game := root.get_node("Game")
	var a: Node2D = _surf.get_node("Astronaut")
	(_surf.get("_input_source") as Node).set("input", null)
	var inp: PlayerInput = a.get("input")
	inp.move = Vector2(-1.0, 0.0) if _walk and _tick >= 130 else Vector2.ZERO
	if _stand != -99999 and _tick <= 60:
		a.position = Vector2(_stand * 16.0 + 8.0, int(game.call("surface_y", _stand)) * 16.0 - 11.0)
		a.set("velocity", Vector2.ZERO)
	if _hold.y != -99999:
		a.position = WorldCoords.cell_center_px(_hold)
		a.set("velocity", Vector2.ZERO)
	if not _uncover.is_empty() and _tick >= 70:
		var st := (game.get("edits") as WorldEdits).sampler.structures
		for n in _uncover.size():
			var p := st.find(_uncover[n])
			if p == null:
				continue
			if _tick == 70:
				for y in range(-3, p.size.y + 3):
					for x in range(-3, p.size.x + 3):
						var c := p.cell + Vector2i(x, y)
						if st.index_at(c) < 0 and int(game.call("tile", c)) != WorldGen.Tile.AIR:
							game.call("set_tile", c, WorldGen.Tile.AIR, -1)
			if n == 0 and (_lift == &"" or _tick >= 140):
				a.position = WorldCoords.cell_center_px(p.cell + Vector2i(-2, p.size.y - 1))
				a.set("velocity", Vector2.ZERO)
	if _dig.y != -99999 and _tick == 110:
		game.call("set_tile", _dig, WorldGen.Tile.AIR, 0)
	if _wear_type != &"" and _tick == 5:
		(a.get("suit") as Suit).equip(Item.make(_wear_type, _wear_rarity))
	if _wear >= 0 and _tick == 5:
		(a.get("suit") as Suit).equip(Item.make(&"laser", _wear))
	if _fire != Vector2.ZERO and _tick >= 60:
		inp.aim = _fire
	inp.interact_pressed = _tick == _scan
	if _tick == 75:
		for arg in OS.get_cmdline_user_args():       # --base=Z: the drones are awake and bring the fabricator to zone Z's ground (Drones.debug_move_base; look from tick 80: they come down and it unfolds; --build=ID then builds that ship there at tick 400)
			if arg.begins_with("--base="):
				for id: StringName in [&"nose", &"cargo", &"engines"]:
					(game.get("sections") as SectionState).advance(id, SectionState.DUG_OUT)
				_surf.get_node("Drones").call("_wake", false)
				if not bool(_surf.get_node("Drones").call("debug_move_base", arg.get_slice("=", 1).to_int())):
					printerr("shot: the base could not be moved")
	if _tick == 400:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--build="):
				_surf.get_node("Drones").call("debug_give_parts")
				_surf.get_node("Fabricator").call("set_free", true)
				if not bool(_surf.get_node("Fabricator").call("lay_out", StringName(arg.get_slice("=", 1)))) or not bool(_surf.get_node("Fabricator").call("build")):
					printerr("shot: it could not be built")
	if "--whole" in OS.get_cmdline_user_args() and bool(_surf.get_node("DigMap").get("is_open")):     # --whole (with --map): the whole planet, not the zone he is in
		_surf.get_node("DigMap").set("whole", true)
	for arg in OS.get_cmdline_user_args():           # --lit=0,1,3: those zones' teleport pads are lit (tick 60); --teleport=T: the TELEPORT button's press at tick T (the map opens to choose)
		if arg.begins_with("--lit=") and _tick == 60:
			for z in arg.get_slice("=", 1).split(","):
				game.call("light_pad", z.to_int())
		if arg.begins_with("--teleport=") and _tick == arg.get_slice("=", 1).to_int():
			root.get_node("Events").emit_signal("teleport_requested")
	if _tick == 60:
		for arg in OS.get_cmdline_user_args():       # --park=hauler,heavy: those ships stand on home's berths (Drones.debug_park; a planet of grounds)
			if arg.begins_with("--park="):
				for id in arg.get_slice("=", 1).split(","):
					if not bool(_surf.get_node("Drones").call("debug_park", StringName(id))):
						printerr("shot: %s could not be parked" % id)
	if _energy >= 0.0 and _tick == 60:
		a.call("set_energy", _energy)
	if _panel >= 0 and _tick == 60:
		_surf.get_node("TuningPanel").call("_toggle")
		if _panel > 0:
			_surf.get_node("TuningPanel").call("show_page", _panel)
	if _wake >= 0 and _tick == _wake:
		for id: StringName in [&"nose", &"cargo", &"engines"]:
			(game.get("sections") as SectionState).advance(id, SectionState.DUG_OUT)
	if _lift != &"":
		var st := (game.get("edits") as WorldEdits).sampler.structures
		var index := 0
		for i in st.placements.size():
			if st.placements[i].id == _lift:
				index = i
		var part := st.placements[index]
		if _uncover.is_empty() or _tick < 140:       # with --uncover as well he goes to that part once this one is on its way: the drones are busy there
			a.position = WorldCoords.cell_center_px(part.cell + Vector2i(part.size.x + 1, 1))
			a.set("velocity", Vector2.ZERO)
		if _tick == 60:                              # dug out all round, as the player would have left it
			for d in part.around:
				game.call("set_tile", part.cell + d, WorldGen.Tile.AIR, -1)
		if _tick == 70:
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				(game.get("sections") as SectionState).advance(id, SectionState.DUG_OUT)
			(game.get("stored") as Dictionary)[&"ore"] = 100
			(game.get("stored") as Dictionary)[&"ice"] = 100
			_surf.get_node("Drones").call("_wake", false)
			_surf.get_node("Drones").call("call_to", index)
		var carried: Variant = _surf.get_node("Drones").get("job")
		if _follow and carried != null and int(carried.get("phase")) >= 2:       # PACKING or RISING on: he goes with the load, and the shrinking photographs itself
			a.position = (carried.get("pos") as Vector2) + Vector2(56.0, 0.0)
			var shrink := float(carried.get("shrink"))
			_packed_ticks += 1 if shrink >= 1.0 else 0
			for mark: Array in [[0.02, 0], [0.5, 1], [0.85, 2]]:
				if shrink >= float(mark[0]) and shrink < 1.0 and not _marks.has(mark[1]):
					_marks[mark[1]] = true
					_shots[_tick + 1] = true
			if _packed_ticks == 45:
				_shots[_tick + 1] = true
			if _packed_ticks >= 46:
				_shots.erase(999999)
		if _tick == _shaft:
			var rect := LiftPath.start_rect(part.cell, part.size)
			for y in range(-40, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					if st.index_at(Vector2i(x, y)) < 0 and int(game.call("tile", Vector2i(x, y))) != WorldGen.Tile.AIR:
						game.call("set_tile", Vector2i(x, y), WorldGen.Tile.AIR, -1)
	if _fab >= 28 and _fab <= 31 and _tick == 560:
		if _fab == 28:
			_surf.get_node("Fabricator").call("toggle")
		else:
			_surf.get_node("Fabricator").call("move_to_berth")
	if (_fab == 30 or _fab == 31) and _tick == 800:
		var ships: Array = game.get("parked")
		if ships.is_empty():
			printerr("shot: no ship on a berth")
		elif _fab == 30:
			_surf.get_node("Drones").call("press", &"build", ships[0])
		else:
			_surf.get_node("Fabricator").call("lay_out", &"heavy")
			_surf.get_node("Fabricator").call("build")
	if _fab == 31 and _tick > 800 and _tick < 1300:
		for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
			game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
	if _fab == 22 and _tick == 70:                   # the SHIPS page at the start of a game: the Anvil found (its base is here), nothing else
		_surf.get_node("Fabricator").call("toggle")
		_surf.get_node("Fabricator").call("set_catalogue", true)
		_surf.get_node("Fabricator").call("tap_ship", &"anvil")
	elif _fab >= 8 and _tick == 70:                  # free placing (M4D step 11): Give parts, FREE, a ship of test parts put down tap by tap
		var free_screen := _surf.get_node("Fabricator")
		_surf.get_node("Drones").call("debug_give_parts")
		_surf.get_node("Drones").call("_wake", false)
		free_screen.call("set_free", true)
		var steps: Array = [[&"spire3", Vector2i(6, 4), false], [&"hull3", Vector2i(6, 8), false], [&"cargo3", Vector2i(6, 10), false], [&"delta", Vector2i(4, 10), false],
			[&"engine3", Vector2i(6, 11), false], [&"deltab", Vector2i(9, 10), true], [&"horn", Vector2i(4, 7), true], [&"hornb", Vector2i(9, 7), false]]
		if _fab == 8:                                # part way: no engines yet, a wing in hand over where it will go
			steps.resize(4)
		if _fab >= 15:                               # 15: nothing put down, to see the list with Joey's whole ships in it
			steps.clear()
			if _fab >= 16 and _fab <= 19:            # 16 to 19: one of his whole ships alone on the blueprint
				if _fab < 18:                        # (18 and 19, the Heavy: laid out from its four pieces below; whole, it is no part since M5 step 14)
					steps.append([&"interceptor", Vector2i(7, 8), false])       # a tap puts its middle on the square
		elif _fab >= 11:                             # parts overlapping: shoulders half on the hull, a wing half on each shoulder, an engine under each
			steps.clear()
			for put: Array in [[&"spire3", Vector2i(5, 2), false], [&"hull3", Vector2i(5, 7), false], [&"cargo3", Vector2i(5, 9), false], [&"engine3", Vector2i(5, 11), false],
					[&"hull2", Vector2i(4, 7), false], [&"hull2b", Vector2i(7, 7), true], [&"wing", Vector2i(4, 6), false], [&"wingb", Vector2i(8, 6), true],
					[&"engine1", Vector2i(4, 9), false], [&"engine1b", Vector2i(8, 9), false],
					[&"delta", Vector2i(2, 7), false, true], [&"deltab", Vector2i(9, 7), true, true], [&"horn", Vector2i(4, 4), true, true]]:
				if put.size() > 3 and _fab < 13:             # 13, 14: with parts turned over as well (fins point down, a horn hangs from the spire)
					continue
				if not bool(free_screen.call("place_at", put[0], put[1], put[2], put.size() > 3)):
					printerr("shot: %s would not go down at %s" % [put[0], put[1]])
		for step: Array in steps:
			free_screen.call("tap", step[0])
			if step[2]:
				free_screen.call("flip")
			free_screen.call("tap_cell", step[1])
		if _fab == 18 or _fab == 19:
			free_screen.call("lay_out", &"heavy")
		if _fab >= 28 and _fab <= 31:                # 28 to 31 (a planet of grounds): the Hauler built on the pad; 28 the fabricator's screen at tick 560 (MOVE SHIP TO BERTH); 29 that pressed at 560 (the carry: look at 650; set down by 760); 30 then BUILD beside it at 800 (its own Constructor); 31 then the Heavy built on the pad from 800 (look at 1400: two ships)
			free_screen.call("lay_out", &"hauler")
		for arg in OS.get_cmdline_user_args():       # --page=N: the parts' page N (from 0) is up
			if arg.begins_with("--page="):
				free_screen.call("turn_page", arg.get_slice("=", 1).to_int())
		if _fab == 25 or _fab == 26:                 # 25, 26: the Needle with the Rocket's nose cone on it, moved half a cell over to its middle (HALF >); 26 built
			free_screen.call("lay_out", &"needle")
			free_screen.call("lift", &"needle_nose")
			free_screen.call("place_at", &"rocket_nose", Vector2i(5, 2))
			free_screen.call("nudge", 1)
		if _fab == 23 or _fab == 24 or _fab == 27:   # 27: built as 24, and at tick 800 its tank is emptied and FUEL pressed: the hose (look from 820)                 # 23, 24: the Rocket laid out from its four pieces by the catalogue (docs/tech-spec-m5.md step 3); 24 built
			free_screen.call("lay_out", &"rocket")
		if _fab == 8:
			free_screen.call("toggle")
			free_screen.call("tap", &"deltab")
			free_screen.call("flip")
			free_screen.set("_hover", Vector2i(9, 10))
		elif _fab == 10 or _fab == 12 or _fab == 14 or _fab == 17 or _fab == 19 or _fab == 24 or _fab == 26 or _fab == 27 or (_fab >= 28 and _fab <= 31):
			free_screen.call("build")
			for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
				game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
		else:
			free_screen.call("toggle")
			if _fab == 20 or _fab == 21:             # the SHIPS page after Give parts: the pod seen in the ground (FOUND), the rest HERE; 21 with the Heavy chosen
				(game.get("sections") as SectionState).advance(&"pod.6", SectionState.DUG_OUT)
				free_screen.call("set_catalogue", true)
				if _fab == 21:
					free_screen.call("tap_ship", &"heavy")
			if _fab == 25:                           # the nose cone chosen: < HALF and HALF > are up under the grid
				free_screen.call("tap_cell", Vector2i(6, 3))
			if _fab == 13:                           # a turned-over fin chosen: both FLIP buttons and REMOVE are up
				free_screen.call("tap_cell", Vector2i(3, 7))
	elif _pod >= 0 and _tick == 70:                  # --pod=N: the pod is in the fabricator; 0 on the blueprint alone with the screen open, 1 built (look from tick 300), 2 with a booster each side on the blueprint
		var sections := game.get("sections") as SectionState
		var fab := game.get("fabricator") as FabricatorState
		var screen := _surf.get_node("Fabricator")
		var drones := _surf.get_node("Drones")
		for id: StringName in [&"nose", &"cargo", &"engines"]:
			sections.advance(id, SectionState.DUG_OUT)
		drones.call("_wake", false)
		for id: StringName in [&"pod.6", &"booster.2", &"booster.3"]:
			for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE]:
				sections.advance(id, to)
			fab.hold(id)
		screen.call("set_free", true)
		screen.call("tap", &"pod.6")
		screen.call("tap_cell", Vector2i(7, 9))
		if _pod == 2:
			screen.call("tap", &"booster.2")
			screen.call("tap_cell", Vector2i(5, 9))
			screen.call("tap", &"booster.3")
			screen.call("flip")
			screen.call("tap_cell", Vector2i(8, 9))
		if _pod == 1:
			screen.call("build")
			for cell: Vector2i in drones.call("_assembly_blocked"):
				game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
		else:
			screen.call("toggle")
	elif _fab >= 0 and _tick == 70:
		var sections := game.get("sections") as SectionState
		var fab := game.get("fabricator") as FabricatorState
		var screen := _surf.get_node("Fabricator")
		var drones := _surf.get_node("Drones")
		for id: StringName in [&"nose", &"cargo", &"engines"]:
			sections.advance(id, SectionState.DUG_OUT)
		(game.get("stored") as Dictionary)[&"ore"] = 35
		(game.get("stored") as Dictionary)[&"ice"] = 12
		drones.call("_wake", false)
		var delivered: Array[StringName] = [&"cargo", &"engines", &"nose"]
		delivered.resize(1 if _fab == 0 else (2 if _fab == 1 else 3))
		for id in delivered:
			sections.advance(id, SectionState.IN_BEAM)
			sections.advance(id, SectionState.AT_BASE)
			fab.hold(id)
		if _fab >= 1:
			screen.call("tap", &"base")
			screen.call("tap", &"cargo")
		if _fab >= 2:
			for kind: StringName in [&"ore", &"ice", &"crystal"]:
				(game.get("stored") as Dictionary)[kind] = 200
			for id in delivered:
				screen.call("tap", id)
				screen.call("repair", id)
		if _fins > 0:                                # --fins=N: both of the Anvil's delta fins are in the fabricator, N of them snapped to their places
			for n in 2:
				var fin := StringName("delta.%d" % n)
				for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE]:
					sections.advance(fin, to)
				fab.hold(fin)
				if n < _fins:
					screen.call("tap", fin)
		if _fab >= 3:
			for cell: Vector2i in drones.call("_assembly_blocked"):
				game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
			if _fab == 7:                            # the four parts as a tower
				var tower: ShipPlan = game.get("plan")
				tower.find(&"nose").at = Vector2i(0, 0)
				tower.find(&"cargo").at = Vector2i(2, 2)
				tower.find(&"cargo").flip = true
				tower.find(&"base").at = Vector2i(1, 4)
				tower.find(&"engines").at = Vector2i(0, 6)
			screen.call("build")
			for cell: Vector2i in drones.call("_assembly_blocked"):
				game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
		if _fab < 3:
			screen.call("toggle")
		if _fab == 1:
			screen.call("tap", &"cargo")
		if _fins == 1:
			screen.call("tap", &"delta.0")               # the fin that is on the blueprint is chosen: REMOVE is up, in SNAP
	if _fab == 3 and _tick == 440:                   # the build takes about five and a half seconds
		_surf.get_node("Fabricator").call("toggle")
	if _fab == 4 and _tick == 440:
		_surf.get_node("Fabricator").call("take_apart")
	if _fab == 6 and _tick == 440:                   # taken apart and built again: every section is drawn in
		_surf.get_node("Fabricator").call("take_apart")
		_surf.get_node("Fabricator").call("build")
	if _map >= 0 and _tick == _map:
		var st := (game.get("edits") as WorldEdits).sampler.structures
		for i in range(1, st.placements.size()):
			var p := st.placements[i]
			if (game.get("sections") as SectionState).stage(p.id) >= SectionState.IN_BEAM:
				(game.get("sections") as SectionState).add_beacon(WorldCoords.wrap_cell(p.cell + p.size / 2, (game.get("planet") as PlanetDef).ring_tiles()))
			if p.id == _found:
				for d in p.around:
					game.call("set_tile", p.cell + d, WorldGen.Tile.AIR, -1)
		_surf.get_node("DigMap").call("toggle")
	if _yard >= 0 and _tick == _yard:
		var sections := game.get("sections") as SectionState
		for id: StringName in [&"nose", &"cargo", &"engines"]:
			for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE]:
				sections.advance(id, to)
		for kind: StringName in [&"ore", &"ice", &"crystal"]:
			(game.get("stored") as Dictionary)[kind] = 200
		_surf.get_node("Drones").call("_wake", false)
		for id: StringName in [&"cargo", &"nose", &"engines"]:
			(game.get("fabricator") as FabricatorState).hold(id)
		for id: StringName in [&"base", &"cargo", &"engines"]:
			_surf.get_node("Fabricator").call("tap", id)
			_surf.get_node("Fabricator").call("repair", id)
	if _assemble >= 0 and _tick == _assemble:
		_surf.get_node("Fabricator").call("tap", &"nose")
		_surf.get_node("Fabricator").call("repair", &"nose")
		_surf.get_node("Fabricator").call("build")
	if _assemble >= 0 and _tick == _assemble + 60 and _dig.y != -99999:
		for cell: Vector2i in _surf.get_node("Drones").call("_assembly_blocked"):
			game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
	if _fab == 27 and _tick == 800:
		(game.get("ship") as Ship).fuel = 0.0
		_surf.get_node("Drones").call("begin_fuel")
	if _build and _tick == 60:
		var store: PartStore = game.get("ship_parts")
		for i in 9:
			store.add(Item.make(Item.SHIP_TYPES[i % 3], i % 4), 1 + i % 3)
		var built: Ship = game.get("ship")
		built.fit(0, Item.make(&"engine", Rarity.COMMON))
		built.fit(1, Item.make(&"engine", Rarity.UNCOMMON))
		built.fit(3, Item.make(&"tank", Rarity.COMMON))
		built.fit(4, Item.make(&"gyro", Rarity.RARE))
		for a2 in OS.get_cmdline_user_args():       # --fuel=N with --build: the tank N% full and nine ice in the ship's store, the drones awake: the FUEL gauge and button
			if a2.begins_with("--fuel="):
				built.fuel = built.hull.fuel * float(a2.get_slice("=", 1)) / 100.0
				(game.get("stored") as Dictionary)[&"ice"] = 9
				_surf.get_node("Drones").call("_wake", false)
		var con := _surf.get_node("Constructor")
		con.set("read_only", _dig.y != -99999)       # --dig=1,1 with --build: as the ship's card, away from the ship
		con.call("toggle")
		con.set("_sel_store", Vector2i(0, 2))
		con.set("_sel_slot", 2)
		con.call("_refresh")
	if _hub and _tick == 60:
		var pack: Pack = a.get("pack")
		var suit: Suit = a.get("suit")
		for i in 9:
			pack.add_item(Item.make(Item.TYPES[i % Item.TYPES.size()], i % Rarity.COUNT))
		pack.add_resource(&"ore", 37)
		pack.add_resource(&"crystal", 4)
		suit.equip(Item.make(&"laser", Rarity.EPIC))
		suit.equip(Item.make(&"jetpack", Rarity.UNCOMMON))
		suit.equip(Item.make(&"battery", Rarity.RARE))
		var ship: PartStore = game.get("ship_parts")
		for i in 14:
			ship.add(Item.make(Item.TYPES[i % Item.TYPES.size()], i % 4), 1 + i % 6)
		for i in 6:                                  # and some ship modules, in the pack and in the store
			ship.add(Item.make(Item.SHIP_TYPES[i % 3], i % 4), 1 + i)
		(a.get("pack") as Pack).add_item(Item.make(&"engine", Rarity.UNCOMMON))
		var hub := _surf.get_node("Hub")
		hub.call("toggle")
		hub.set("_sel_pack", -1)
		hub.set("_sel_ship", Vector2i(-1, -1))
		hub.set("_sel_worn", &"laser")
		if _store.x >= 0:
			ship.add(Item.make(Item.ALL[_store.x], _store.y), 12)
			hub.set("_sel_worn", &"")
			hub.set("_sel_ship", _store)
		hub.call("_refresh")
	if _hub and _tick == 90:
		_surf.get_node("Hub").call("_refresh")      # after the pack has been unloaded, if he is at the ship
	var here := WorldCoords.px_to_cell(a.position)
	var kinds: Array[int] = [WorldGen.Tile.ORE, WorldGen.Tile.ICE, WorldGen.Tile.CRYSTAL]
	for n in (_drops if _hold.y == -99999 and _stand == -99999 else 0):
		for i in kinds.size():
			var cell := here + Vector2i(-3 - i * 2 - (n % 3), -2 - n / 3)
			if _tick == 100:
				game.call("set_tile", cell, kinds[i], -1)
			if _tick == 110:
				game.call("set_tile", cell, WorldGen.Tile.AIR, 0)
	if _shots.has(_tick):
		_want = _tick
		_shots.erase(_tick)
	return _shots.is_empty() and _want < 0 and _tick > 120
func _snap() -> void:
	if _want < 0:
		return
	root.get_texture().get_image().save_png("res://debug_out/surface_%04d.png" % _want)
	_want = -1
