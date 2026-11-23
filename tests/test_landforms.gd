extends "res://tests/suite.gd"
## Landforms and border ridges (tech spec M5 section 3 and step 12): the five rules, for
## several seeds, and the ridges.

const SEEDS: Array[int] = [1, 2, 3, 77, 561366]

var _home: PlanetDef = load("res://data/planets/home_m4.tres")
var _p: PlanetDef = load("res://data/planets/home.tres")


func test_todays_planet_has_none() -> void:
	var s := WorldGen.Sampler.new(_home, 1)
	check(not s.landforms.any(), "no landform on a planet without looks")
	eq(s.landforms.index_at(100), -1, "none on any column")
	eq(WorldGen.fingerprint(_home, 1), "e1c6acac7aa5", "and its world is what it was")


func test_the_five_rules() -> void:
	var ring := _p.ring_tiles()
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_p, world_seed)
		var forms := s.landforms.forms
		var ridges := 0
		var by_zone := {}
		for f in forms:
			if f.shape == Landforms.Shape.RIDGE:
				ridges += 1
				eq(f.wide, Landforms.RIDGE_WIDE, "a ridge is 40 tiles wide")
				eq(posmod(f.x + f.wide / 2 - _p.zone_first(), _p.zone_tiles()), 0, "astride its border")
			else:
				by_zone[f.zone] = int(by_zone.get(f.zone, 0)) + 1
				eq(f.shape, _p.look_of(f.zone).skyline, "a landform is its zone's shape")
				eq(_p.zone_of(f.x), f.zone, "and stands in it")
				eq(_p.zone_of(f.x + f.wide - 1), f.zone, "wholly")
				# 1. at most 32 wide
				check(f.wide <= Landforms.MAX_WIDE, "seed %d: a landform is at most 32 tiles wide (%d)" % [world_seed, f.wide])
				# 5. none on a landing ground
				var mid := _p.zone_middle(f.zone)
				check(f.x + f.wide - 1 < mid - _p.landing_half_tiles or f.x > mid + _p.landing_half_tiles, "seed %d: none stands on a landing ground (%d)" % [world_seed, f.x])
			check(f.tall <= Landforms.MAX_TALL and f.root <= Landforms.MAX_ROOT, "none is taller than 18 or rooted deeper than 6")
			# 2. twelve tiles of ordinary ground between any two (a ridge counts)
			for g in forms:
				if g != f:
					var apart := posmod(g.x - (f.x + f.wide), ring)       # from f's east end round to g's west
					check(apart >= Landforms.GAP or apart > ring / 2, "seed %d: %d tiles between the forms at %d and %d" % [world_seed, apart, f.x, g.x])
		eq(ridges, _p.zone_count, "seed %d: a ridge on each border" % world_seed)
		for z in _p.zone_count:
			check(int(by_zone.get(z, 0)) >= 3, "seed %d: zone %d has landforms (%d of the %d asked)" % [world_seed, z, int(by_zone.get(z, 0)), _p.look_of(z).landforms])
		# 3. the root: under every landform column the tile is a landform's for at most six rows, then ordinary ground
		# and what stands is the outline: tiles above the ground on its columns only
		var above := 0
		var deepest := 0
		var highest := 0
		for x in ring:
			var ground := s.surface_y(x)
			var rows := s.form_rows(x)
			if rows == Vector2i.ZERO:
				eq(s.terrain(Vector2i(x, ground - 1)), WorldGen.Tile.AIR, "no landform: sky over column %d" % x)
				continue
			check(s.landforms.covers(x), "a landform's rows only on a landform's columns")
			deepest = maxi(deepest, rows.y - ground)
			highest = maxi(highest, -rows.x)
			above += maxi(0, mini(rows.y, ground) - rows.x)
			eq(s.terrain(Vector2i(x, rows.x)), WorldGen.Tile.LANDFORM, "its top row is landform")
			eq(s.terrain(Vector2i(x, rows.y - 1)), WorldGen.Tile.LANDFORM, "and its last")
			check(s.terrain(Vector2i(x, maxi(rows.y, ground))) != WorldGen.Tile.LANDFORM, "and under it the ground is ordinary: column %d can be tunnelled under" % x)
		check(deepest <= Landforms.MAX_ROOT, "seed %d: no root deeper than six tiles (%d)" % [world_seed, deepest])
		check(highest <= _p.highest_ground(), "seed %d: nothing above the top of the world (%d of %d)" % [world_seed, highest, _p.highest_ground()])
		check(above > 500, "seed %d: landforms stand above the ground (%d tiles)" % [world_seed, above])
		# 4. nothing placed lies in a landform's columns
		for p in s.structures.placements:
			for x in range(p.cell.x - Landforms.CLEAR, p.cell.x + p.size.x + Landforms.CLEAR):
				check(not s.landforms.covers(x), "seed %d: no landform over %s (column %d)" % [world_seed, p.id, x])
		var loot := LootGen.new(_p, world_seed, s, load("res://data/loot/loot_table.tres"), load("res://data/loot/placed_finds.tres"), null)
		for cell: Vector2i in loot.showpieces:
			check(not s.landforms.covers(cell.x), "seed %d: no placed find under a landform (%s)" % [world_seed, cell])
		if world_seed == 1:
			print("      (seed 1: %d forms, %d of them ridges; %d tiles stand above the ground; deepest root %d; highest %d rows up; %d placed finds)" % [
					forms.size(), ridges, above, deepest, highest, loot.showpieces.size()])


## Every outline is whole: a rooted column from the ground up, a cap hanging from its stem.
func test_the_outlines() -> void:
	for shape in 5:
		var f := Landforms.Form.new()
		f.shape = shape
		f.wide = 40 if shape == Landforms.Shape.RIDGE else Landforms.SIZES[shape].y
		f.tall = 18 if shape == Landforms.Shape.RIDGE else Landforms.SIZES[shape].w
		f.salt = 12345
		var tallest := 0
		var rooted := 0
		for i in f.wide:
			var pr := Landforms.profile(f, i)
			tallest = maxi(tallest, pr.y)
			rooted += pr.z
			check(pr.y <= Landforms.MAX_TALL + 2, "shape %d is no taller than it says (%d)" % [shape, pr.y])
			check(pr.z == 0 or pr.x == 0, "a rooted column starts at the ground")
			if shape == Landforms.Shape.RIDGE:
				check(pr.y >= 2 and pr.z == 1, "a ridge has no gap (column %d)" % i)
		check(tallest >= f.tall - 1, "shape %d reaches its height (%d of %d)" % [shape, tallest, f.tall])
		check(rooted >= 1, "and stands on the ground")
		eq(Landforms.profile(f, -1), Vector3i.ZERO, "nothing before it")
		eq(Landforms.profile(f, f.wide), Vector3i.ZERO, "or after")
	eq(Game_tile().min_laser_tier, 99, "no laser cuts a landform")
	check(Game_tile().solid, "and it is solid")


func Game_tile() -> TileDef:
	return load("res://data/tiles/landform.tres")
