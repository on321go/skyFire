extends SceneTree
## Every ship flown by the autopilot (HopPilot.rehearse) over one, two and three zones each
## way from the pad: a table of whether it landed in the zone, how long it took and the
## fuel it used. For tuning the pilot and for the spec's numbers.
##   godot --headless --path . -s res://tools/hop_table.gd
const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")


func _init() -> void:
	var lib := ShipSpecs.library()
	var ships: Array = [["ANVIL", ShipPlan.anvil()]]
	for id: StringName in [&"pod.6", &"interceptor", &"hauler", &"prong", &"rocket", &"needle", &"heavy"]:
		var spec: Dictionary = lib[id] if lib.has(id) else ShipSpecs.whole_ship(id)
		var plan := ShipPlan.new()
		if lib.has(id):
			plan.add(spec, Vector2i(4, 2))
		else:                                        # found in pieces: laid out from them, as the catalogue does
			var have: Array[StringName] = []
			for piece in ShipSpecs.pieces_of(id):
				have.append(piece["id"])
			plan = ShipCatalogue.plan(ShipCatalogue.entry(id), have, lib)
		ships.append([String(spec["name"]), plan])
	var first := Zones.first_for(DEF.ring_px)
	for entry: Array in ships:
		var def := ShipStats.from(Ship.new((entry[1] as ShipPlan).hull_def()), {} as Dictionary[StringName, ComponentDef], DEF).def
		var line := "%-18s tank %4.1f:" % [entry[0], def.fuel_max]
		for hop: int in [1, 2, 3, -1, -2, -3]:
			var zone := posmod(hop, Zones.COUNT)
			var t0 := Time.get_ticks_msec()
			var got := HopPilot.rehearse(def, FlightModel.on_pad(def), Zones.middle(DEF.ring_px, first, zone))
			var landed_in := Zones.of(DEF.ring_px, first, float(got["x"]))
			line += "  %+d %s %3.0fs %2.0f%%%s" % [hop, "ok " if got["ok"] and landed_in == zone else ("DRY" if got["dry"] else "BAD"), got["seconds"], (1.0 - float(got["fuel"]) / def.fuel_max) * 100.0, "" if hop != 1 else " (%d ms)" % (Time.get_ticks_msec() - t0)]
		print(line)
	quit()
