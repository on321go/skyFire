extends "res://tests/suite.gd"
## The fuel clouds in the top of the air (tech spec M5 section 7 and step 5).

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")


func test_where_they_are() -> void:
	var a := FuelClouds.new(DEF, 1)
	var b := FuelClouds.new(DEF, 1)
	var c := FuelClouds.new(DEF, 2)
	eq(a.places.size(), roundi(DEF.ring_px / DEF.cloud_spacing), "one to each stretch of the ring")
	eq(a.places, b.places, "the same seed has them in the same places")
	check(a.places != c.places, "another seed has them elsewhere")
	var cell := DEF.ring_px / a.places.size()
	for i in a.places.size():
		var p := a.places[i]
		check(p.x >= i * cell and p.x < (i + 1) * cell, "cloud %d is in its own stretch" % i)
		check(p.y >= DEF.cloud_low and p.y <= DEF.cloud_high, "and inside the band (%.0f)" % p.y)
		check(a.there(i), "and there at the start")
	check(DEF.cloud_high + DEF.cloud_radius <= DEF.atmo_height + DEF.cloud_radius and DEF.cloud_low > DEF.atmo_height * 0.5, "the band is in the top of the air")


func test_scooping() -> void:
	var clouds := FuelClouds.new(DEF, 1)
	var p := clouds.places[3]
	eq(clouds.scoop(DEF, p.x, p.y - DEF.cloud_radius - 5.0), 0, "under it is a miss")
	eq(clouds.scoop(DEF, p.x + DEF.cloud_radius + 5.0, p.y), 0, "beside it is a miss")
	eq(clouds.scoop(DEF, p.x + DEF.cloud_radius * 0.5, p.y), 1, "inside it, it is taken")
	check(not clouds.there(3), "and gone")
	eq(clouds.scoop(DEF, p.x, p.y), 0, "it cannot be taken twice")
	var wide := clouds.places[5]
	eq(clouds.scoop(DEF, wide.x + DEF.cloud_radius + 40.0, wide.y), 0, "a small ship 40 px clear of a cloud misses it")
	eq(clouds.scoop(DEF, wide.x + DEF.cloud_radius + 40.0, wide.y, 60.0), 1, "a ship that reaches 60 px from its middle takes it")
	clouds.step(DEF.cloud_back_s * 0.5)
	check(not clouds.there(3) and absf(clouds.grown(DEF, 3) - 0.5) < 0.01, "half way back after half the time")
	clouds.step(DEF.cloud_back_s * 0.5 + 0.1)
	check(clouds.there(3), "back after cloud_back_s")
	eq(clouds.scoop(DEF, p.x, p.y), 1, "and can be taken again")
	# the ship's x keeps counting past the ring's seam: a lap later it is the same cloud
	var q := clouds.places[0]
	eq(clouds.scoop(DEF, q.x + DEF.ring_px * 2.0, q.y), 1, "two laps on, the first cloud is where it was")
	var last := clouds.places[clouds.places.size() - 1]
	eq(clouds.scoop(DEF, last.x - DEF.ring_px, last.y), 1, "and the last, from the other side of the seam")
