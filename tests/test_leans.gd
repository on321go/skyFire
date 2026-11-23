extends "res://tests/suite.gd"
## The leans by look (tech spec M5 section 8, step 15): each look favours two cave
## creatures and one family of ship module, and ICE SPIRES holds the most ice. On a planet
## with no looks everything is as it was.

var _home: PlanetDef = load("res://data/planets/home_m4.tres")
var _p5: PlanetDef = load("res://data/planets/home.tres")
var _t: Tunables = load("res://data/tunables.tres")
var _table := load("res://data/loot/loot_table.tres") as LootTable
var _modules := load("res://data/loot/module_table.tres") as LootTable


func _shares() -> PackedFloat64Array:
	return PackedFloat64Array([_t.strider_share, _t.roller_share, _t.lure_share, _t.magpie_share, _t.clinger_share])


func test_every_look_names_its_leans() -> void:
	var seen := {}
	for z in _p5.zone_count:
		var look := _p5.look_of(z)
		eq(look.creatures.size(), 2, "%s favours two creatures" % look.id)
		for kind in look.creatures:
			check(CreaturePosts.KINDS.has(kind), "%s: %s is a creature" % [look.id, kind])
		check(look.creatures[0] != look.creatures[1], "%s: two different ones" % look.id)
		check(Item.SHIP_TYPES.has(look.module), "%s favours a family of ship module (%s)" % [look.id, look.module])
		check(look.creature_weight > 1.0 and look.module_weight > 1.0, "%s: and they are commoner, not rarer" % look.id)
		var pair := [String(look.creatures[0]), String(look.creatures[1])]
		pair.sort()
		check(not seen.has(pair) or seen[pair] == look.id, "%s: no other look favours the same two" % look.id)
		seen[pair] = look.id
	eq(CreaturePosts.KINDS.size(), 7, "seven kinds")


## The kind a roll gives is what the game's own chain of shares gave before the leans.
func test_no_look_no_lean() -> void:
	check(CreaturePosts.look_at(_home, 100) == null, "today's planet has no looks")
	var shares := _shares()
	eq(CreaturePosts.leaned(shares, null), shares, "no look: the shares as they are")
	eq(CreaturePosts.leaned(shares, LookDef.new()), shares, "a look that favours none: the same")
	var t := _t
	for n in 1000:
		var roll := n / 1000.0
		var was := 0
		if roll < t.strider_share:
			was = 1
		elif roll < t.strider_share + t.roller_share:
			was = 2
		elif roll < t.strider_share + t.roller_share + t.lure_share:
			was = 3
		elif roll < t.strider_share + t.roller_share + t.lure_share + t.magpie_share:
			was = 4
		elif roll < t.strider_share + t.roller_share + t.lure_share + t.magpie_share + t.clinger_share:
			was = 5
		eq(CreaturePosts.kind_for(shares, roll), was, "roll %.3f gives the kind it gave" % roll)
	eq(CreaturePosts.scaled(50, _home), 50, "today's planet: the counts as set")
	eq(CreaturePosts.scaled(50, _p5), 150, "three times round: three times as many, as thick on the ground")
	for i in 200:
		check(not CreaturePosts.burrower_skipped(_home, 1, i, i * 13), "today's planet: no Burrower's try is passed over")
	for i in 3000:
		eq(ModuleGen.type_for(i * 7919), Item.SHIP_TYPES[(i * 7919) % Item.SHIP_TYPES.size()], "no look: a module's family is the draw's, as it was")


func test_the_shares_lean() -> void:
	var shares := _shares()
	var rest := 1.0
	for s in shares:
		rest -= s
	for z in _p5.zone_count:
		var look := _p5.look_of(z)
		var got := CreaturePosts.leaned(shares, look)
		var total := 0.0
		for s in got:
			total += s
		check(total <= 1.0 + 0.000001, "%s: the five shares are no more than one whole (%.3f)" % [look.id, total])
		var all_was := PackedFloat64Array([rest])
		all_was.append_array(shares)
		var all_now := PackedFloat64Array([1.0 - total])
		all_now.append_array(got)
		for k in 6:
			var kind := CreaturePosts.KINDS[k]
			if look.creatures.has(kind):
				check(all_now[k] > all_was[k], "%s: more %ss (%.3f, was %.3f)" % [look.id, kind, all_now[k], all_was[k]])
			else:
				check(all_now[k] < all_was[k], "%s: fewer %ss (%.3f, was %.3f)" % [look.id, kind, all_now[k], all_was[k]])
		# and the rolls follow the shares
		var counts := PackedInt32Array([0, 0, 0, 0, 0, 0])
		for n in 10000:
			counts[CreaturePosts.kind_for(got, n / 10000.0)] += 1
		for k in 6:
			near(counts[k] / 10000.0, all_now[k], 0.001, "%s: the rolls give %ss their share" % [look.id, CreaturePosts.KINDS[k]])


func test_modules_lean() -> void:
	for z in _p5.zone_count:
		var look := _p5.look_of(z)
		var counts := {}
		for i in 30000:
			var type := ModuleGen.type_for(LootGen._hash(5, Vector2i(i, z), 3), look)
			counts[type] = int(counts.get(type, 0)) + 1
		var share := look.module_weight / (look.module_weight + Item.SHIP_TYPES.size() - 1)
		for type in Item.SHIP_TYPES:
			near(int(counts.get(type, 0)) / 30000.0, share if type == look.module else share / look.module_weight, 0.015, "%s: %s modules have their share" % [look.id, type])


## In the world: the favoured family is the commonest in every zone, the ICE SPIRES hold
## the most ice, every zone has ice to fuel with, and home's ground is as it was.
func test_in_the_world() -> void:
	for world_seed: int in [1, 7]:
		var s := WorldGen.Sampler.new(_p5, world_seed)
		var gen := LootGen.new(_p5, world_seed, s, _table, null, _modules)
		var ice: PackedInt32Array = []
		for z in _p5.zone_count:
			var look := _p5.look_of(z)
			var first := _p5.zone_first() + z * _p5.zone_tiles()
			var counts := {}
			var frozen := 0
			for x in range(first + 40, first + _p5.zone_tiles() - 40):
				var top := s.surface_y(x)
				for dy in 120:
					var cell := WorldCoords.wrap_cell(Vector2i(x, top + dy), _p5.ring_tiles())
					if x % 4 == 0 and s.tile(cell) == WorldGen.Tile.ICE:
						frozen += 1
					if gen.maybe(cell):
						var item := gen.at(cell)
						if item != null and Item.SHIP_TYPES.has(item.type):
							counts[item.type] = int(counts.get(item.type, 0)) + 1
			ice.append(frozen)
			for type in Item.SHIP_TYPES:
				check(type == look.module or int(counts.get(type, 0)) < int(counts.get(look.module, 0)), "seed %d, zone %d (%s): %s modules are the commonest (%s)" % [world_seed, z, look.id, look.module, counts])
			check(frozen > 20, "seed %d, zone %d: there is ice to fuel with (%d)" % [world_seed, z, frozen])
		for z in _p5.zone_count:
			if _p5.look_of(z).id != &"ice_spires":
				check(ice[z] < ice[2] and ice[z] < ice[5], "seed %d: zone %d holds less ice than the ICE SPIRES (%d; %d and %d)" % [world_seed, z, ice[z], ice[2], ice[5]])
	# today's planet: a module's family is still the draw's
	var sh := WorldGen.Sampler.new(_home, 1)
	var gh := LootGen.new(_home, 1, sh, _table, null, _modules)
	var checked := 0
	for x in range(100, 400):
		for dy in 80:
			var cell := Vector2i(x, sh.surface_y(x) + dy)
			if gh.maybe(cell):
				var item := gh.at(cell)
				if item != null and Item.SHIP_TYPES.has(item.type):
					checked += 1
					eq(item.type, Item.SHIP_TYPES[LootGen._hash(1, cell, ModuleGen.SALT + 3) % Item.SHIP_TYPES.size()], "home: the module at %s is the family it was" % cell)
	check(checked > 20, "home: modules were looked at (%d)" % checked)


## The Burrowers: more of them where the look favours them.
func test_burrowers_lean() -> void:
	var favoured := 0
	var others := 0
	for world_seed: int in [1, 2, 3, 4]:
		var s := WorldGen.Sampler.new(_p5, world_seed)
		var base := s.structures.find(&"base")
		var cells := CreaturePosts.burrowers(_p5, world_seed, base.cell.x + base.size.x / 2, CreaturePosts.scaled(_t.burrower_count, _p5), 30, s.surface_y, s.tile)
		eq(cells.size(), 30, "seed %d: thirty Burrowers round the bigger planet" % world_seed)
		for cell in cells:
			eq(s.tile(cell), WorldGen.Tile.DIRT, "seed %d: a Burrower's post is dirt" % world_seed)
			if _p5.look_of(_p5.zone_of(cell.x)).creatures.has(&"burrower"):
				favoured += 1
			else:
				others += 1
	check(favoured / 2.0 > others / 4.0 * 1.5, "two zones favour them and four do not: a favouring zone has half as many again, or more (%d in two, %d in four)" % [favoured, others])
