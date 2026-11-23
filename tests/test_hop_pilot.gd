extends "res://tests/suite.gd"
## The autopilot (tech spec M5 section 6 and step 7): every ship, over one, two and three
## zones each way, lands softly in the zone it was sent to, or says beforehand that it
## cannot.

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")


## Each ship there is, bare: its name and the numbers it flies with.
func _ships() -> Array:
	var lib := ShipSpecs.library()
	var out: Array = [["the Anvil", ShipPlan.anvil()]]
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
		out.append(["the " + String(spec["name"]), plan])
	for entry: Array in out:
		entry.append(ShipStats.from(Ship.new((entry[1] as ShipPlan).hull_def()), {} as Dictionary[StringName, ComponentDef], DEF).def)
	return out


func test_every_ship_every_hop() -> void:
	var first := Zones.first_for(DEF.ring_px)
	var ships := _ships()
	eq(ships.size(), 8, "eight ships")
	for entry: Array in ships:
		var def: FlightDef = entry[2]
		for hop: int in [1, 2, 3, -1, -2, -3]:
			var zone := posmod(hop, Zones.COUNT)
			var got := HopPilot.rehearse(def, FlightModel.on_pad(def), Zones.middle(DEF.ring_px, first, zone))
			var what := "%s, %d zone%s %s" % [entry[0], absi(hop), "" if absi(hop) == 1 else "s", "east" if hop > 0 else "west"]
			check(got["ok"], "%s: it lands softly" % what)
			eq(Zones.of(DEF.ring_px, first, float(got["x"])), zone, "%s: in the zone it was sent to" % what)
			check(float(got["fuel"]) > 0.0 and not got["dry"], "%s: with fuel left (%.1f of %.1f)" % [what, got["fuel"], def.fuel_max])
			check(float(got["seconds"]) < 240.0, "%s: in under four minutes (%.0f s)" % [what, got["seconds"]])


func test_it_says_beforehand_when_it_cannot() -> void:
	var first := Zones.first_for(DEF.ring_px)
	var pod: FlightDef = _ships()[1][2]
	var away := Zones.middle(DEF.ring_px, first, 2)
	var s := FlightModel.on_pad(pod)
	s.fuel = pod.fuel_max * 0.03                     # (a light tank climbs fast: with a tenth of one it still gets there)
	var short := HopPilot.rehearse(pod, s, away)
	check(not short["ok"] and short["dry"], "the pod with a thirtieth of a tank does not reach two zones away, and the rehearsal says it ran dry")
	eq(s.fuel, pod.fuel_max * 0.03, "rehearsing changes nothing of the ship")
	check(s.landed, "it still stands on the pad")
	s.fuel = 0.0
	check(not HopPilot.rehearse(pod, s, away)["ok"], "with an empty tank it does not leave the ground")
	# the same hop rehearsed twice is the same hop: what it says beforehand is what the same steps then do
	var full := FlightModel.on_pad(pod)
	var a := HopPilot.rehearse(pod, full, away)
	var b := HopPilot.rehearse(pod, full, away)
	check(a["ok"] and is_equal_approx(float(a["x"]), float(b["x"])) and is_equal_approx(float(a["fuel"]), float(b["fuel"])), "a hop rehearsed twice ends the same")


func test_switched_on_anywhere() -> void:
	var first := Zones.first_for(DEF.ring_px)
	var anvil: FlightDef = _ships()[0][2]
	var inp := FlightInput.new()
	# standing in the place already: nothing to do
	var home := FlightModel.on_pad(anvil)
	eq(HopPilot.control(anvil, home, Zones.middle(DEF.ring_px, first, 0), inp), HopPilot.Phase.LANDED, "on the pad, sent home: it is there")
	eq(inp.throttle, 0.0, "engines off")
	# on the pad, sent away: it lights its engines and goes straight up
	eq(HopPilot.control(anvil, home, Zones.middle(DEF.ring_px, first, 1), inp), HopPilot.Phase.CLIMB, "sent away, it climbs")
	check(inp.throttle > 0.9 and inp.aim.is_equal_approx(Vector2.UP), "full throttle, nose up (%s, %s)" % [inp.throttle, inp.aim])
	# in the air, falling, half way up, a zone and a half from where it is going
	var falling := FlightModel.on_pad(anvil)
	falling.landed = false
	falling.pos = StripMap.to_circle(anvil, Vector2(3000.0, -1400.0))
	falling.vel = StripMap.vel_to_circle(anvil, Vector2(3000.0, -1400.0), Vector2(60.0, 80.0))
	var got := HopPilot.rehearse(anvil, falling, Zones.middle(DEF.ring_px, first, 5))
	check(got["ok"], "switched on in mid-air it still lands softly")
	eq(Zones.of(DEF.ring_px, first, float(got["x"])), 5, "where it was sent")
	# high over the place and still: it goes down, nose up, engines off until the foot
	var over := FlightModel.on_pad(anvil)
	over.landed = false
	over.pos = StripMap.to_circle(anvil, Vector2(Zones.middle(DEF.ring_px, first, 2), -2000.0))
	eq(HopPilot.control(anvil, over, Zones.middle(DEF.ring_px, first, 2), inp), HopPilot.Phase.DOWN, "over the place and still, it goes down")
	eq(inp.throttle, 0.0, "falling free while the air can still slow it")
