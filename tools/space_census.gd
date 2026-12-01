extends SceneTree
## Debug: what the rocks of space hold, look by look (tech spec M6 step 11): the tiles of
## each kind, how much of the hard ground each laser can cut, the suit's parts and the
## ship's modules lying in them by colour, and how many of those the laser a player is
## likely to have (purple, the best there is before the moon) can free.
## Counts the world as generated: nothing dug.
##   godot --headless --path . -s res://tools/space_census.gd
##   godot --headless --path . -s res://tools/space_census.gd -- --seed=7

const NAMES: Dictionary[int, String] = {WorldGen.Tile.ROCK: "rock", WorldGen.Tile.HARD_ROCK: "hard", WorldGen.Tile.ICE: "ice", WorldGen.Tile.ORE: "ore",
	WorldGen.Tile.CRYSTAL: "crystal", WorldGen.Tile.GLOW: "glow", WorldGen.Tile.SCRAP: "scrap"}
const KINDS: Array[int] = [WorldGen.Tile.ROCK, WorldGen.Tile.HARD_ROCK, WorldGen.Tile.ICE, WorldGen.Tile.ORE, WorldGen.Tile.CRYSTAL, WorldGen.Tile.GLOW, WorldGen.Tile.SCRAP]


func _init() -> void:
	var world_seed := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			world_seed = arg.get_slice("=", 1).to_int()
	var planet := load("res://data/planets/space.tres") as PlanetDef
	var sampler := WorldGen.Sampler.new(planet, world_seed)
	var field := sampler.space
	var loot := LootGen.new(planet, world_seed, sampler, load("res://data/loot/space_table.tres") as LootTable, null, load("res://data/loot/space_modules.tres") as LootTable)
	var defs: Dictionary = {}
	for kind: int in KINDS:
		defs[kind] = (load("res://data/tiles/%s.tres" % {WorldGen.Tile.ROCK: "rock", WorldGen.Tile.HARD_ROCK: "hard_rock", WorldGen.Tile.ICE: "ice", WorldGen.Tile.ORE: "ore",
			WorldGen.Tile.CRYSTAL: "crystal", WorldGen.Tile.GLOW: "glow", WorldGen.Tile.SCRAP: "scrap"}[kind]) as TileDef).min_laser_tier
	var looks: Dictionary = {}       # look id -> { "zones", "tiles": {kind: n}, "tier": [n by laser tier 1..5], "parts": [5], "modules": [5], "locked": n, "air": n }
	var t0 := Time.get_ticks_msec()
	for b in field.bodies:
		if not b.has_tiles():
			continue
		var id := String(field.def.cells[b.zone].look.title)
		if not looks.has(id):
			looks[id] = {"tiles": {}, "tier": [0, 0, 0, 0, 0, 0], "parts": [0, 0, 0, 0, 0], "modules": [0, 0, 0, 0, 0], "locked": 0, "air": 0, "bodies": 0}
		var l: Dictionary = looks[id]
		l["bodies"] += 1
		for y in range(b.cell.y, b.cell.y + b.size.y):
			for x in range(b.cell.x, b.cell.x + b.size.x):
				var at := Vector2i(x, y)
				if b.depth(at) <= 0.0:
					continue
				var tile := sampler.tile(at)
				if tile == WorldGen.Tile.AIR:
					l["air"] += 1
					continue
				l["tiles"][tile] = int(l["tiles"].get(tile, 0)) + 1
				var part := loot.at(at)
				var rarity := part.rarity if part != null else -1
				var need := Gate.tier(int(defs.get(tile, 1)), tile, floori(b.depth(at)), field.def.gate_depths, rarity)
				l["tier"][clampi(need, 1, 5)] += 1
				if part != null:
					l["modules" if Item.SHIP_TYPES.has(part.type) else "parts"][part.rarity] += 1
					if need > 4:
						l["locked"] += 1
	print("space, seed %d: %d bodies, counted in %d ms; fingerprint %s" % [world_seed, field.bodies.size(), Time.get_ticks_msec() - t0, WorldGen.fingerprint(planet, world_seed)])
	print("tiles by look (every zone of the look together), and the share of the solid ones:")
	for id: String in looks:
		var l: Dictionary = looks[id]
		var solid := 0
		for kind: int in KINDS:
			solid += int(l["tiles"].get(kind, 0))
		var line := "  %-15s %4d bodies %7d tiles:" % [id, l["bodies"], solid]
		for kind: int in KINDS:
			var n := int(l["tiles"].get(kind, 0))
			line += "  %s %d (%.1f%%)" % [NAMES[kind], n, 100.0 * n / maxi(solid, 1)]
		print(line + "  caves %d" % l["air"])
	print("the laser each tile needs (grey, green, blue, purple, orange):")
	for id: String in looks:
		var l: Dictionary = looks[id]
		print("  %-15s %s" % [id, (l["tier"] as Array).slice(1)])
	print("suit parts and ship modules in them (grey, green, blue, purple, orange), and how many a purple laser cannot free:")
	for id: String in looks:
		var l: Dictionary = looks[id]
		print("  %-15s parts %s  modules %s  beyond purple %d" % [id, l["parts"], l["modules"], l["locked"]])
	quit(0)
