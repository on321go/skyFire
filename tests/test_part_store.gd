extends "res://tests/suite.gd"
## The ship's store of components, and fusing: 3 greys, 5 greens, 8 blues, nothing into orange.

const COSTS: PackedInt32Array = [3, 5, 8]


func _store(type: StringName, rarity: int, n: int) -> PartStore:
	var s := PartStore.new()
	s.add(Item.make(type, rarity), n)
	return s


func test_counts() -> void:
	var s := PartStore.new()
	var green := Item.make(&"jetpack", Rarity.UNCOMMON)
	eq(s.count(green), 0, "empty")
	s.add(green)
	s.add(green, 2)
	s.add(Item.make(&"jetpack", Rarity.RARE))
	eq(s.count(green), 3, "three green jetpacks")
	eq(s.total(), 4, "four parts in all")
	check(s.take(green), "take one")
	eq(s.count(green), 2, "two left")
	check(not s.take(Item.make(&"boots", Rarity.COMMON)), "none to take")
	eq(s.total(), 3, "nothing else changed")


func test_costs_rise() -> void:
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.COMMON), COSTS), 3, "three greys")
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.UNCOMMON), COSTS), 5, "five greens")
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.RARE), COSTS), 8, "eight blues")
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.EPIC), COSTS), 0, "purple does not fuse: legendary is found")
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.LEGENDARY), COSTS), 0, "nor does orange")
	eq(PartStore.fuse_cost(Item.make(&"laser", Rarity.EPIC), PackedInt32Array([3, 5, 8, 2])), 0, "whatever the costs say")
	var t := load("res://data/tunables.tres") as Tunables
	eq(t.fuse_costs(), PackedInt32Array([10, 20, 30]), "the project's costs (Joey, 2026-11-19)")


func test_fuse() -> void:
	var grey := Item.make(&"boots", Rarity.COMMON)
	var s := _store(&"boots", Rarity.COMMON, 2)
	s.add(Item.make(&"boots", Rarity.UNCOMMON))
	s.add(Item.make(&"laser", Rarity.COMMON), 5)
	check(not s.can_fuse(grey, COSTS), "two are not enough, and another kind or colour does not count")
	check(s.fuse(grey, COSTS) == null, "nothing happens")
	eq(s.count(grey), 2, "both still there")
	s.add(grey, 2)
	var made := s.fuse(grey, COSTS)
	check(made != null and made.same_as(Item.make(&"boots", Rarity.UNCOMMON)), "three greys make a green")
	eq(s.count(grey), 1, "exactly three were used")
	eq(s.count(made), 2, "the new green joins the one already there")
	eq(s.count(Item.make(&"laser", Rarity.COMMON)), 5, "the lasers were left alone")


func test_each_step_and_the_end() -> void:
	var s := _store(&"battery", Rarity.UNCOMMON, 5)
	check(s.fuse(Item.make(&"battery", Rarity.UNCOMMON), COSTS).rarity == Rarity.RARE, "five greens make a blue")
	eq(s.total(), 1, "only the blue is left")
	s.add(Item.make(&"battery", Rarity.RARE), 6)
	check(not s.can_fuse(Item.make(&"battery", Rarity.RARE), COSTS), "seven blues are not enough")
	s.add(Item.make(&"battery", Rarity.RARE))
	check(s.fuse(Item.make(&"battery", Rarity.RARE), COSTS).rarity == Rarity.EPIC, "eight blues make a purple")
	s.add(Item.make(&"battery", Rarity.EPIC), 50)
	check(not s.can_fuse(Item.make(&"battery", Rarity.EPIC), COSTS), "no number of purples makes an orange")
	check(s.fuse(Item.make(&"battery", Rarity.EPIC), COSTS) == null, "nothing made")
	eq(s.count(Item.make(&"battery", Rarity.EPIC)), 51, "nothing lost")


func test_save_form() -> void:
	var s := _store(&"scanner", Rarity.RARE, 4)
	s.add(Item.make(&"shield", Rarity.LEGENDARY))
	var back: Dictionary = JSON.parse_string(JSON.stringify(s.to_data()))
	var s2 := PartStore.new()
	s2.add(Item.make(&"pack", Rarity.COMMON), 9)
	s2.load_data(back)
	eq(s2.count(Item.make(&"scanner", Rarity.RARE)), 4, "four blue scanners")
	eq(s2.count(Item.make(&"shield", Rarity.LEGENDARY)), 1, "the orange shield")
	eq(s2.total(), 5, "what was there before is replaced")
	s2.load_data({"hat:1": 3, "laser:9": 2, "laser": 1, "boots:0": -4, "boots:1": 2})
	eq(s2.total(), 2, "rubbish is skipped")
