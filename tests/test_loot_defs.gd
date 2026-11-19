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
	eq(DirAccess.get_files_at("res://data/loot").size(), Item.TYPES.size() + 2, "no stray files in data/loot (the components, loot_table.tres and placed_finds.tres)")
