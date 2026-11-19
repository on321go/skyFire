extends "res://tests/suite.gd"
## Where the Zappers live: open cave, apart from each other, the same every time.

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 123456]

var _planet := load("res://data/planets/home.tres") as PlanetDef
var _table := load("res://data/loot/loot_table.tres") as LootTable
var _finds := load("res://data/loot/placed_finds.tres") as PlacedFinds


func test_posts() -> void:
	var fewest := 99
	for world_seed in SEEDS:
		var sampler := WorldGen.Sampler.new(_planet, world_seed)
		var loot := LootGen.new(_planet, world_seed, sampler, _table, _finds)
		var posts := CreaturePosts.find(_planet, world_seed, sampler, loot, 8)
		eq(posts, CreaturePosts.find(_planet, world_seed, sampler, loot, 8), "seed %d: the same twice" % world_seed)
		fewest = mini(fewest, posts.size())
		check(posts.size() <= 10, "seed %d: at most eight and two guards (%d)" % [world_seed, posts.size()])
		var base := sampler.structures.find(&"base")
		var home := base.cell.x + base.size.x / 2
		var ring := _planet.ring_tiles()
		for cell in posts:
			var open := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					open = open and sampler.tile(cell + Vector2i(dx, dy)) == WorldGen.Tile.AIR
			check(open, "seed %d: post %s is open cave" % [world_seed, cell])
			check(cell.y >= sampler.surface_y(cell.x) + 4, "seed %d: post %s is under the ground" % [world_seed, cell])
			var dist := absi(posmod(cell.x - home + ring / 2, ring) - ring / 2)
			check(dist >= CreaturePosts.KEEP_FROM_BASE, "seed %d: post %s keeps clear of the base" % [world_seed, cell])
	check(fewest >= 8, "every seed has its eight (fewest %d)" % fewest)


## The project's own number: they are spread all round the planet, not only near the start.
func test_all_round_the_planet() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var loot := LootGen.new(_planet, 1, sampler, _table, _finds)
	var posts := CreaturePosts.find(_planet, 1, sampler, loot, t.zapper_count)
	check(posts.size() >= t.zapper_count * 0.8, "seed 1 finds room for most of them (%d of %d)" % [posts.size(), t.zapper_count + 2])
	var base := sampler.structures.find(&"base")
	var home := base.cell.x + base.size.x / 2
	var ring := _planet.ring_tiles()
	var quarters: PackedInt32Array = [0, 0, 0, 0]
	for cell in posts:
		quarters[posmod(cell.x - home, ring) * 4 / ring] += 1
	for q in 4:
		check(quarters[q] >= 5, "quarter %d of the ring has some (%d)" % [q, quarters[q]])


func test_none_when_switched_off() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var loot := LootGen.new(_planet, 1, sampler, _table, _finds)
	eq(CreaturePosts.find(_planet, 1, sampler, loot, 0).size(), 0, "a count of 0 means no Zappers at all")
