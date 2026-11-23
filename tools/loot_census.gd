extends SceneTree
## Debug: counts the parts buried round the base, by colour, averaged over several seeds, and
## prints where each seed's placed finds are. How the loot pace is checked before the
## testers are (tech spec M4, step 1). Counts the world as generated: nothing dug.
##   godot --headless --path . -s res://tools/loot_census.gd
##   godot --headless --path . -s res://tools/loot_census.gd -- --seeds=1,2,3 --lasers
##   godot --headless --path . -s res://tools/loot_census.gd -- --planet=home5 --seeds=1
## On a planet of zones it also prints, zone by zone (tech spec M5 step 15): the ice, ore
## and glow crystal tiles in the top ZONE_DEEP rows, the ship modules there by family, the
## suit's parts, and the creatures by the kind each post's roll asks for (a Lure with no
## wall or a Clinger with no roof becomes a Zapper in play: that needs the scene).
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
	for arg in OS.get_cmdline_user_args():           # --planet=home5: the planet of zones; a table by zone is printed after each seed's line
		if arg.begins_with("--planet="):
			planet = load("res://data/planets/%s.tres" % arg.get_slice("=", 1)) as PlanetDef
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
		if planet.zone_count > 0:
			_by_zone(planet, world_seed, sampler, gen, home)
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


const ZONE_DEEP := 150


func _by_zone(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler, gen: LootGen, home: int) -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var kinds := CreaturePosts.KINDS
	var shares := PackedFloat64Array([t.strider_share, t.roller_share, t.lure_share, t.magpie_share, t.clinger_share])
	var living: Array[Dictionary] = []
	for z in planet.zone_count:
		living.append({})
	var posts := CreaturePosts.find(planet, world_seed, sampler, gen, CreaturePosts.scaled(t.zapper_count, planet))
	for i in posts.size():
		var cell := posts[i]
		var roll := (LootGen._hash(world_seed, cell, 21) % 1000) / 1000.0
		var kind := kinds[CreaturePosts.kind_for(CreaturePosts.leaned(shares, CreaturePosts.look_at(planet, cell.x)), roll) if i >= 2 else 0]
		living[planet.zone_of(cell.x)][kind] = int(living[planet.zone_of(cell.x)].get(kind, 0)) + 1
	for cell in CreaturePosts.burrowers(planet, world_seed, home, CreaturePosts.scaled(t.burrower_count, planet), 40, sampler.surface_y, sampler.tile):
		living[planet.zone_of(cell.x)][&"burrower"] = int(living[planet.zone_of(cell.x)].get(&"burrower", 0)) + 1
	print("  zone look              ice   ore  glow | engine  tank  gyro (leans) | suit parts | %s" % " ".join(PackedStringArray(kinds)))
	for z in planet.zone_count:
		var look := planet.look_of(z)
		var tiles := {}
		var modules := {}
		var parts := 0
		var first := planet.zone_first() + z * planet.zone_tiles()
		for x in range(first, first + planet.zone_tiles()):
			var top := sampler.surface_y(x)
			for dy in ZONE_DEEP:
				var cell := WorldCoords.wrap_cell(Vector2i(x, top + dy), planet.ring_tiles())      # canonical: maybe() hashes the cell it is given
				var id := sampler.tile(cell)
				tiles[id] = int(tiles.get(id, 0)) + 1
				if not gen.maybe(cell):
					continue
				var item := gen.at(cell)
				if item == null:
					continue
				if Item.SHIP_TYPES.has(item.type):
					modules[item.type] = int(modules.get(item.type, 0)) + 1
				else:
					parts += 1
		var line := "  %d    %-16s %5d %5d %5d | %6d %5d %5d (%-6s) | %10d |" % [z, String(look.id).to_upper(), int(tiles.get(WorldGen.Tile.ICE, 0)), int(tiles.get(WorldGen.Tile.ORE, 0)), int(tiles.get(WorldGen.Tile.GLOW, 0)),
				int(modules.get(&"engine", 0)), int(modules.get(&"tank", 0)), int(modules.get(&"gyro", 0)), look.module, parts]
		for kind in kinds:
			line += " %*d%s" % [String(kind).length() - 1, int(living[z].get(kind, 0)), "*" if look.creatures.has(kind) else " "]
		print(line)
