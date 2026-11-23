extends "res://tests/suite.gd"
## The looks underground (tech spec M5 section 3 and step 10): a look a zone, their dials
## mixed at the borders so that no wall shows, a pattern a look, the seam on each border.

var _home: PlanetDef = load("res://data/planets/home_m4.tres")
var _p: PlanetDef = load("res://data/planets/home.tres")


func test_a_look_a_zone() -> void:
	eq(_p.looks.size(), _p.zone_count, "a look for each zone")
	for z in _p.zone_count:
		eq(_p.look_of(z).id, Zones.look(z), "zone %d is %s" % [z, Zones.look(z)])
		check(_p.look_of(z).id != _p.look_of(z + 1).id, "and not its neighbour's look")
		var mid := _p.zone_middle(z)
		eq(_p.dials_at(mid), _p.look_of(z).dials(), "at its middle the dials are the look's own")
		eq(_p.dials_at(mid + 250), _p.look_of(z).dials(), "and still 250 tiles on")
		eq(_p.pattern_at(mid), int(_p.look_of(z).pattern), "drawn in its pattern")
	eq((load("res://data/looks/mountains.tres") as LookDef).dials(), LookDef.of_planet(_home), "the home look is today's dials, unchanged")
	eq(_home.dials_at(700), LookDef.of_planet(_home), "a planet with no looks is its own dials everywhere")
	eq(_home.pattern_at(700), 0, "in today's pattern")
	eq(_home.highest_ground(), 26, "today's ground rises 26 tiles at most")
	eq(_p.highest_ground(), 34 + Landforms.MAX_TALL, "the new planet's 34, the ice spires', and a landform on top")


func test_the_blend() -> void:
	var ring := _p.ring_tiles()
	var worst := 0.0
	for x in ring:
		var a := _p.dials_at(x)
		var b := _p.dials_at(x + 1)
		for i in LookDef.Dial.Y_SCALE:
			var apart := 0.0                        # how far apart any two looks are on this dial
			for l in _p.looks:
				for m in _p.looks:
					apart = maxf(apart, absf((l as LookDef).dials()[i] - (m as LookDef).dials()[i]))
			if apart > 0.0:
				worst = maxf(worst, absf(a[i] - b[i]) / apart)
	check(worst < 0.03, "no dial steps by more than 3%% of the looks' difference from one column to the next (%.3f)" % worst)
	for z in _p.zone_count:
		var edge := _p.zone_first() + z * _p.zone_tiles()          # the first column of zone z
		var west := _p.dials_at(edge - 1)
		var east := _p.dials_at(edge)
		check(absf(west[LookDef.Dial.Y_SHARE] - east[LookDef.Dial.Y_SHARE]) < 0.001, "both sides of border %d mix the two cave fields alike" % z)
		check(west[LookDef.Dial.Y_SHARE] <= 0.5 and east[LookDef.Dial.Y_SHARE] > 0.45, "about half and half (%.3f)" % east[LookDef.Dial.Y_SHARE])
		eq(west[LookDef.Dial.Y_SCALE], east[LookDef.Dial.Y_SCALE_OTHER], "each keeps the other's stretch")
		eq(_p.dials_at(edge + _p.blend_tiles), _p.look_of(z).dials(), "48 tiles in, the look is its own")
		eq(_p.dials_at(edge - 1 - _p.blend_tiles), _p.look_of(z - 1).dials(), "on both sides")
		check(_p.dials_at(edge + _p.blend_tiles - 1) != _p.look_of(z).dials(), "and mixed just before")
	var s := WorldGen.Sampler.new(_p, 1)
	var inside := 0.0                              # the steepest step well inside a zone, and the steepest in a blend
	var blended := 0.0
	for x in ring:
		var step := absf(s.surface_h(x) - s.surface_h(x + 1))
		if _p.dials_at(x) == _p.look_of(_p.zone_of(x)).dials() and _p.dials_at(x + 1) == _p.look_of(_p.zone_of(x + 1)).dials():
			inside = maxf(inside, step)
		else:
			blended = maxf(blended, step)
	check(blended <= inside, "the ground is no steeper where two looks mix than inside a zone (%.2f tiles a column against %.2f)" % [blended, inside])
	check(inside < 5.0, "and nowhere a wall (%.2f)" % inside)


func test_the_seam_and_the_patterns() -> void:
	for z in _p.zone_count:
		var edge := _p.zone_first() + z * _p.zone_tiles()
		for x in range(edge - 4, edge + 4):
			eq(_p.pattern_at(x), int(LookDef.Pattern.SEAM), "column %d, on border %d, is seam" % [x, z])
		eq(_p.pattern_at(edge + 4), int(_p.look_of(z).pattern), "and four columns in, the zone's own")
		eq(_p.pattern_at(edge - 5), int(_p.look_of(z - 1).pattern), "on both sides")
		eq(_p.pattern_at(edge + _p.ring_tiles()), int(LookDef.Pattern.SEAM), "a lap on too")
	var rock := WorldGen.Tile.ROCK
	eq(TileAtlasBuilder.atlas_coords(rock, 5, 2), Vector2i(5 + 2 * 16, 1), "today's rock is where it was in the atlas")
	eq(TileAtlasBuilder.atlas_coords(rock, 5, 2, 3), Vector2i(5 + 2 * 16, 1 + 3 * TileAtlasBuilder.BLOCK), "a look's rock is in its own block")
	eq(TileAtlasBuilder.atlas_coords(WorldGen.Tile.ICE, 5, 2, 3), TileAtlasBuilder.atlas_coords(WorldGen.Tile.ICE, 5, 2), "ice is the same everywhere")
	eq(TileAtlasBuilder.BLOCK, WorldGen.Tile.size(), "a block is every tile type and the decorations' row")
	# every pattern is its own picture, for dirt, rock and hard rock
	var defs: Array[TileDef] = []
	for name: String in ["dirt", "rock", "hard_rock"]:
		defs.append(load("res://data/tiles/%s.tres" % name))
	for d in defs:
		var seen := {}
		for pattern in TileAtlasBuilder.PATTERNS:
			var bits := ""
			for y in 16:
				for x in 16:
					bits += "1" if TileAtlasBuilder._fill_at(d.fill, x, y, 0, d.id, pattern) else "0"
			seen[bits] = true
			var share := bits.count("1") / 256.0
			check(share > 0.03 and share < 0.6, "tile %d in pattern %d is neither bare nor solid (%.2f)" % [d.id, pattern, share])
		eq(seen.size(), TileAtlasBuilder.PATTERNS, "tile %d is drawn five ways" % d.id)


## What each look's dials do to its ground: counted, not judged.
func test_the_looks_differ() -> void:
	var s := WorldGen.Sampler.new(_p, 1)
	var ice := []
	var open := []
	var glow := []
	for z in 4:
		var n := 0
		var c := {WorldGen.Tile.ICE: 0, WorldGen.Tile.AIR: 0, WorldGen.Tile.GLOW: 0}
		for x in range(_p.zone_middle(z) - 200, _p.zone_middle(z) + 200, 4):
			for y in range(s.surface_y(x) + 1, 200, 3):
				var t := s.terrain(Vector2i(x, y))
				n += 1
				if c.has(t):
					c[t] += 1
		ice.append(100.0 * c[WorldGen.Tile.ICE] / n)
		open.append(100.0 * c[WorldGen.Tile.AIR] / n)
		glow.append(100.0 * c[WorldGen.Tile.GLOW] / n)
		print("      (%s, seed 1, the top 200 rows: %.1f%% open, %.2f%% ice, %.2f%% glow)" % [Zones.title(z), open[z], ice[z], glow[z]])
	check(ice[2] > ice[0] * 2.0, "the ice spires hold more than twice the mountains' ice")
	check(ice[1] < ice[0], "the mesas less")
	check(open[3] > open[0], "the mushroom forest is more open than the mountains")
	check(glow[3] > glow[0], "and glows more")
	check(WorldGen.fingerprint(_p, 1) != WorldGen.fingerprint(_home, 1), "the new planet's fingerprint is its own")


## No wall and no void on a border: the ground under the blends is about as open as the
## ground of the zones either side.
func test_a_border_is_neither_wall_nor_void() -> void:
	var s := WorldGen.Sampler.new(_p, 1)
	for z in _p.zone_count:
		var edge := _p.zone_first() + z * _p.zone_tiles()
		var shares := []
		for from: int in [edge - 150, edge - 24, edge + 100]:      # inside the zone west of it, the blend, inside the zone east
			var open := 0
			var n := 0
			for x in range(from, from + 48, 2):
				for y in range(40, 300, 3):
					n += 1
					if s.terrain(Vector2i(x, y)) == WorldGen.Tile.AIR:
						open += 1
			shares.append(100.0 * open / n)
		print("      (border %d, rows 40 to 300: %.0f%% open west of it, %.0f%% in the blend, %.0f%% east)" % [z, shares[0], shares[1], shares[2]])
		check(shares[1] < maxf(shares[0], shares[2]) + 15.0, "the blend at border %d is not a void" % z)
		check(shares[1] > 5.0, "nor solid")


## The skylines (step 11): a shape a look, which shows by where the camera is, and the
## rule that keeps a layer from jumping at the ring's seam.
func test_the_skylines() -> void:
	var seen := {}
	for z in _p.zone_count:
		var shape: int = _p.look_of(z).skyline
		seen[shape] = true
		eq(_p.skyline_shares(_p.zone_middle(z)), {shape: 1.0}, "over the middle of zone %d only its own skyline shows" % z)
	eq(seen.size(), 4, "four shapes on the planet")
	var worst := 0.0
	var last: Dictionary = _p.skyline_shares(-1)
	for x in _p.ring_tiles():
		var now: Dictionary = _p.skyline_shares(x)
		var whole := false
		for shape: int in now:
			whole = whole or is_equal_approx(now[shape], 1.0)
			worst = maxf(worst, absf(float(now[shape]) - float(last.get(shape, 0.0))))
		for shape: int in last:
			worst = maxf(worst, absf(float(last[shape]) - float(now.get(shape, 0.0))))
		check(whole, "over column %d one skyline is whole" % x)
		last = now
	check(worst < 0.02, "no skyline's share steps by more than 2%% a column (%.3f)" % worst)
	var edge := _p.zone_first() + _p.zone_tiles()           # the border of zones 0 and 1
	var before: Dictionary = _p.skyline_shares(edge - 40)
	check(is_equal_approx(before[0], 1.0) and before[1] > 0.1 and before[1] < 0.5, "40 tiles before a border the next skyline is coming in over the whole one")
	var after: Dictionary = _p.skyline_shares(edge + 40)
	check(is_equal_approx(after[1], 1.0) and after[0] > 0.1 and after[0] < 0.5, "40 after, the last is going out under it")
	for scale: float in [0.125, 0.25, 0.5]:
		check(is_zero_approx(fmod(_p.ring_px() * scale, 1216.0)), "a 1,216 px layer at scale %.3f does not jump at the bigger ring's seam" % scale)
	# each shape is its own picture, joins at its ends, and is opaque at the bottom
	var pics := {}
	for shape: int in [BackgroundBuilder.Shape.MESAS, BackgroundBuilder.Shape.SPIRES, BackgroundBuilder.Shape.CAPS]:
		var img := BackgroundBuilder.skyline(shape, 1216, 128, 30 + shape, 62, 122, 26, Color.WHITE, Color.GRAY, Color.BLACK)
		pics[img.get_data().hex_encode().md5_text()] = true
		var tops := []
		for x: int in [0, 1215]:
			var y := 0
			while img.get_pixel(x, y).a == 0.0:
				y += 1
			tops.append(y)
		check(absi(tops[0] - tops[1]) <= 2, "shape %d joins at its ends (%d and %d)" % [shape, tops[0], tops[1]])
		var solid := true
		for x in 1216:
			solid = solid and img.get_pixel(x, 127).a == 1.0
		check(solid, "and has no hole along its foot")
	eq(pics.size(), 3, "three pictures")


## Old wrecks in a skyline (step 11b): drawn on sky only, the same every time, and the
## picture still joins and has its whole foot.
func test_wrecks_in_the_skyline() -> void:
	var ships: Array[Image] = []
	for spec: Dictionary in ShipSpecs.whole_ships() + ShipSpecs.ship_pieces():
		ships.append((load(spec["image"]) as Texture2D).get_image())
	check(ships.size() > ShipSpecs.whole_ships().size(), "his whole ships and their pieces: %d pictures" % ships.size())
	var bare := BackgroundBuilder.skyline(BackgroundBuilder.Shape.MESAS, 1216, 128, 31, 62, 122, 26, Color.WHITE, Color.GRAY, Color.BLACK)
	var with := bare.duplicate() as Image
	BackgroundBuilder.add_wrecks(with, ships, ShipSpecs.whole_ships().size(), 3, 4.5, false, 7, Color.WHITE, Color.GRAY, Color.BLACK)
	var again := bare.duplicate() as Image
	BackgroundBuilder.add_wrecks(again, ships, ShipSpecs.whole_ships().size(), 3, 4.5, false, 7, Color.WHITE, Color.GRAY, Color.BLACK)
	eq(with.get_data(), again.get_data(), "the same wrecks every time")
	var added := 0
	var ground_changed := 0
	var marks := 0
	for y in 128:
		for x in 1216:
			var was := bare.get_pixel(x, y)
			var now := with.get_pixel(x, y)
			if was.a == 0.0 and now.a > 0.0:
				added += 1
			elif was != now:
				ground_changed += 1
			if now == Color(1.0, 0.0, 1.0, 1.0):
				marks += 1
	check(added > 300, "wrecks stand in the sky (%d px)" % added)
	eq(ground_changed, 0, "and no pixel of the ridge itself is touched: the ground hides what is buried")
	eq(marks, 0, "nothing is left in the working colour")
