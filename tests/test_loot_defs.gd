extends "res://tests/suite.gd"
## Milestone 3, step 1: the rarity ladder, the item value and the six component definitions.


func test_rarity() -> void:
	eq(Rarity.COUNT, 5, "five rarities")
	eq(Rarity.NAMES.size(), Rarity.COUNT, "a name each")
	eq(Rarity.POWER.size(), Rarity.COUNT, "a power each")
	near(Rarity.power(Rarity.COMMON), 1.0, 0.0001, "common power")
	near(Rarity.power(Rarity.LEGENDARY), 2.5, 0.0001, "legendary power")
	for r in Rarity.COUNT - 1:
		check(Rarity.power(r + 1) > Rarity.power(r), "power rises at %d" % r)
	eq(Rarity.pips(Rarity.COMMON), 1, "one pip for common")
	eq(Rarity.pips(Rarity.LEGENDARY), 5, "five for legendary")
	check(not Rarity.has_perk(Rarity.RARE), "no perk on blue")
	check(Rarity.has_perk(Rarity.EPIC) and Rarity.has_perk(Rarity.LEGENDARY), "perks on purple and orange")


func test_rarity_colours() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var seen: Dictionary[String, bool] = {}
	for r in Rarity.COUNT:
		var c := Rarity.color(t, r).to_html(false)
		check(not seen.has(c), "%s has its own colour" % Rarity.NAMES[r])
		seen[c] = true
		check(c != t.color_line.to_html(false) and c != t.color_astronaut.to_html(false), "%s is not a blueprint colour" % Rarity.NAMES[r])


func test_item() -> void:
	var a := Item.make(&"jetpack", Rarity.UNCOMMON)
	check(a.same_as(Item.make(&"jetpack", Rarity.UNCOMMON)), "two green jetpacks are the same")
	check(not a.same_as(Item.make(&"jetpack", Rarity.RARE)), "a blue one is not")
	check(not a.same_as(Item.make(&"boots", Rarity.UNCOMMON)), "nor are green boots")
	check(not a.same_as(null), "nor is nothing")
	var back := Item.from_array(a.to_array())
	check(a.same_as(back), "round trip through the save's form")
	# JSON hands numbers back as floats.
	check(a.same_as(Item.from_array(["jetpack", 1.0])), "rarity read back as a float")
	check(Item.from_array(["hat", 1]) == null, "unknown type refused")
	check(Item.from_array(["laser"]) == null, "short array refused")
	eq(Item.make(&"laser", 99).rarity, Rarity.LEGENDARY, "rarity clamped")


func test_effect_text() -> void:
	var defs := ComponentDef.load_all()
	eq(defs[&"laser"].effect_text(Rarity.COMMON), "CUTS 30% FASTER", "grey laser")
	eq(defs[&"laser"].effect_text(Rarity.LEGENDARY), "CUTS 75% FASTER", "orange laser")
	eq(defs[&"battery"].effect_text(Rarity.RARE), "HOLDS 64% MORE ENERGY", "blue battery")
	eq(defs[&"pack"].effect_text(Rarity.COMMON), "CARRIES 4 MORE PARTS", "grey pack")
	eq(defs[&"pack"].effect_text(Rarity.LEGENDARY), "CARRIES 10 MORE PARTS", "orange pack")


func test_components() -> void:
	eq(Item.TYPES.size(), 7, "seven suit slots")
	var perks: Dictionary[StringName, bool] = {}
	for type in Item.TYPES:
		var def := load("res://data/loot/%s.tres" % type) as ComponentDef
		check(def != null, "%s.tres loads as ComponentDef" % type)
		if def == null:
			continue
		eq(def.type, type, "type matches file")
		check(def.title != "", "%s has a title" % type)
		check(def.bonus > 0.0, "%s has a bonus" % type)
		check(def.perk != &"" and def.perk_text != "", "%s has a perk" % type)
		check(def.effect.count("%d") == 1, "%s has a card line with one number" % type)
		check(not perks.has(def.perk), "%s perk is its own" % type)
		perks[def.perk] = true
	eq(DirAccess.get_files_at("res://data/loot").size(), Item.TYPES.size() + Item.SHIP_TYPES.size() + 5, "no stray files in data/loot (the components, the modules, loot_table.tres, module_table.tres, placed_finds.tres, and space's two: space_table.tres and space_modules.tres)")


## Milestone 4, step 13: the ship's modules are components of their own kinds.
func test_ship_modules() -> void:
	eq(Item.SHIP_TYPES, [&"engine", &"tank", &"gyro"] as Array[StringName], "three modules are built")
	var defs := ComponentDef.load_all()
	for type in Item.SHIP_TYPES:
		check(not Item.TYPES.has(type), "%s is not a suit slot" % type)
		var def: ComponentDef = defs.get(type)
		check(def != null, "%s.tres loads" % type)
		if def == null:
			continue
		eq(def.type, type, "type matches file")
		check(def.title != "" and def.bonus > 0.0, "%s has a title and a number" % type)
		eq(def.effect.count("%d"), 1, "%s has a card line with one number" % type)
		eq(def.perk, &"", "%s has no perk" % type)
		check(ItemIconBuilder.PICTOGRAMS.has(type), "%s has a pictogram" % type)
	eq(defs[&"engine"].effect_text(Rarity.COMMON), "THRUST +500", "a grey engine")
	eq(defs[&"engine"].effect_text(Rarity.LEGENDARY), "THRUST +2200", "an orange one, on the engine's own ladder")
	eq(defs[&"tank"].effect_text(Rarity.EPIC), "FUEL LASTS 50% LONGER", "a purple tank")
	eq(defs[&"gyro"].effect_text(Rarity.UNCOMMON), "TURNS 31% FASTER", "a green gyro")
	# they are saved and stored like any part; the ones for later are known but nothing more
	check(Item.make(&"engine", 2).same_as(Item.from_array(["engine", 2.0])), "an engine round-trips through the save's form")
	check(Item.from_array(["warp", 1]) != null and Item.from_array(["ship_shield", 1]) != null, "the modules for later are known to saves")
	for type in Item.SHIP_TYPES_LATER:
		check(not Item.SHIP_TYPES.has(type) and not Item.TYPES.has(type), "%s is not made or fitted yet" % type)
	var store := PartStore.new()
	store.add(Item.make(&"tank", Rarity.RARE), 3)
	var back := PartStore.new()
	back.load_data(store.to_data())
	eq(back.count(Item.make(&"tank", Rarity.RARE)), 3, "the ship's store keeps modules")
	# the icon: a plate with cut corners, where a suit part's is a rounded square
	var plate := ItemIconBuilder.build_image(&"engine", Color.RED, Color.WHITE, Color.BLACK)
	var square := ItemIconBuilder.build_image(&"laser", Color.RED, Color.WHITE, Color.BLACK)
	eq(plate.get_pixel(3, 0).a, 0.0, "a module's corner is cut")
	check(square.get_pixel(3, 0).a > 0.0, "a suit part's is not")
