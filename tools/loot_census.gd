extends SceneTree
## Debug: counts the parts buried round the base, by colour, averaged over several seeds, and
## prints where each seed's placed finds are. How the loot pace is checked before the
## testers are (tech spec M4, step 1). Counts the world as generated: nothing dug.
##   godot --headless --path . -s res://tools/loot_census.gd
##   godot --headless --path . -s res://tools/loot_census.gd -- --seeds=1,2,3 --lasers
## A box is "tiles either side of the base" x "tiles below the local surface".

const BOXES: Array[Vector2i] = [Vector2i(60, 90), Vector2i(120, 150)]


func _init() -> void:
	var seeds: PackedInt32Array = [1, 2, 3, 4, 5, 6]
	var lasers := false                  # also count the lasers alone
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = []
			for s in arg.trim_prefix("--seeds=").split(","):
				seeds.append(s.to_int())
		elif arg == "--lasers":
			lasers = true
	var planet := load("res://data/planets/home.tres") as PlanetDef
	var table := load("res://data/loot/loot_table.tres") as LootTable
	var finds := load("res://data/loot/placed_finds.tres") as PlacedFinds
	var modules := load("res://data/loot/module_table.tres") as LootTable
	var module_totals: Array[PackedInt32Array] = []
	var totals: Array[PackedInt32Array] = []
	var laser_totals: Array[PackedInt32Array] = []
	for b in BOXES.size():
		totals.append(_zeros())
		module_totals.append(_zeros())
		laser_totals.append(_zeros())
	for world_seed in seeds:
		var sampler := WorldGen.Sampler.new(planet, world_seed)
		var gen := LootGen.new(planet, world_seed, sampler, table, finds, modules)
		var base := sampler.structures.find(&"base")
		var home := base.cell.x + base.size.x / 2
		for b in BOXES.size():
			for dx in range(-BOXES[b].x, BOXES[b].x + 1):
				var top := sampler.surface_y(home + dx)
				for dy in BOXES[b].y:
					var item := gen.at(Vector2i(home + dx, top + dy))
					if item == null:
						continue
					if Item.SHIP_TYPES.has(item.type):       # ship modules are counted apart from the suit's parts
						module_totals[b][item.rarity] += 1
						continue
					totals[b][item.rarity] += 1
					if item.type == &"laser":
						laser_totals[b][item.rarity] += 1
		var line := "seed %d  base x %d  placed:" % [world_seed, home]
		for cell: Vector2i in gen.showpieces:
			var it: Item = gen.showpieces[cell]
			var out := posmod(cell.x - home + planet.ring_tiles() / 2, planet.ring_tiles()) - planet.ring_tiles() / 2
			line += "  %s %s at %s (%d out, %d down%s)" % [Rarity.NAMES[it.rarity], it.type, cell, out, cell.y - sampler.surface_y(cell.x), "" if not gen.guarded.has(cell) else (", guard" if CreaturePosts.guard_post(cell, planet.ring_tiles(), sampler).y != LootGen.NOWHERE else ", NO GUARD POST")]
		print(line)
	print("per world, over %d seeds:        grey  green   blue purple orange" % seeds.size())
	for b in BOXES.size():
		print(_row("within %d tiles, %d down" % [BOXES[b].x, BOXES[b].y], totals[b], seeds.size()))
		print(_row("  ship modules, as well", module_totals[b], seeds.size()))
		if lasers:
			print(_row("  of which lasers", laser_totals[b], seeds.size()))
	quit()


func _zeros() -> PackedInt32Array:
	var a: PackedInt32Array = []
	a.resize(Rarity.COUNT)
	return a


func _row(label: String, counts: PackedInt32Array, n: int) -> String:
	var s := "%-30s" % label
	for c in counts:
		s += " %6.1f" % (float(c) / n)
	return s
