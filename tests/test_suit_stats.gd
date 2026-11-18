extends "res://tests/suite.gd"
## Milestone 3, step 2: what is worn becomes the astronaut's numbers.

var _t := load("res://data/tunables.tres") as Tunables
var _defs := ComponentDef.load_all()


func _wearing(type: StringName, rarity: int) -> SuitStats:
	var suit := Suit.new()
	suit.equip(Item.make(type, rarity))
	return SuitStats.from(_t, suit, _defs)


func test_bare_suit_is_todays_numbers() -> void:
	var s := SuitStats.from(_t, Suit.new(), _defs)
	eq(s.laser_power, _t.laser_power, "laser power")
	eq(s.laser_tier, _t.laser_tier, "laser tier")
	eq(s.laser_range, _t.laser_range, "laser range")
	eq(s.hit_scale, 1.0, "hits cost what they cost")
	eq(s.jet_fly_speed, _t.jet_fly_speed, "jet fly speed")
	eq(s.jet_max_rise, _t.jet_max_rise, "jet climb")
	eq(s.jump_velocity, _t.jump_velocity, "jump")
	eq(s.run_speed, _t.run_speed, "run")
	eq(s.energy_max, _t.energy_max, "energy")
	eq(s.scanner_radius_tiles, _t.scanner_radius_tiles, "scanner")
	eq(s.scan_active_s, _t.scan_active_s, "scan time")
	eq(s.detector_range_tiles, float(_t.detector_range_tiles), "detector")
	eq(s.pack_slots, 12, "pack slots")
	eq(s.pack_stack, _t.pack_stack, "pack stack")
	for type in Item.TYPES:
		check(not s.has_perk(_defs[type].perk), "no %s perk" % type)


func test_bonus_scales_with_power() -> void:
	near(_wearing(&"laser", Rarity.COMMON).laser_power, _t.laser_power * 1.3, 0.0001, "grey laser +30%")
	near(_wearing(&"laser", Rarity.LEGENDARY).laser_power, _t.laser_power * 1.75, 0.0001, "orange laser +75%")
	near(_wearing(&"battery", Rarity.LEGENDARY).energy_max, _t.energy_max * 2.0, 0.001, "orange battery doubles energy")
	near(_wearing(&"jetpack", Rarity.UNCOMMON).jet_fly_speed, _t.jet_fly_speed * 1.25, 0.001, "green jetpack +25% speed")
	near(_wearing(&"jetpack", Rarity.UNCOMMON).jet_max_rise, _t.jet_max_rise * 1.25, 0.001, "and climb")
	near(_wearing(&"scanner", Rarity.RARE).scanner_radius_tiles, _t.scanner_radius_tiles * 1.64, 0.001, "blue scanner +64%")
	near(_wearing(&"scanner", Rarity.RARE).detector_range_tiles, _t.detector_range_tiles * 1.64, 0.001, "and the detector")
	near(_wearing(&"scanner", Rarity.EPIC).scan_active_s, _t.scan_active_s * 1.5, 0.001, "a purple scanner stays on half as long again")
	for r in Rarity.COUNT - 1:
		check(_wearing(&"boots", r + 1).jump_velocity > _wearing(&"boots", r).jump_velocity, "boots jump rises at %d" % r)


func test_laser_range() -> void:
	near(_wearing(&"laser", Rarity.COMMON).laser_range, _t.laser_range * 1.15, 0.001, "grey laser +15% range")
	near(_wearing(&"laser", Rarity.LEGENDARY).laser_range, _t.laser_range * 1.375, 0.001, "orange laser +37.5% range")


func test_shield() -> void:
	near(_wearing(&"shield", Rarity.COMMON).hit_scale, 0.75, 0.0001, "grey shield soaks up a quarter")
	near(_wearing(&"shield", Rarity.EPIC).hit_scale, 0.5, 0.0001, "purple half")
	near(_wearing(&"shield", Rarity.LEGENDARY).hit_scale, 0.375, 0.0001, "orange five eighths")
	near(_wearing(&"laser", Rarity.LEGENDARY).hit_scale, 1.0, 0.0001, "other parts do not shield")


func test_boots() -> void:
	var s := _wearing(&"boots", Rarity.EPIC)
	# Height goes as speed squared: +30% height at power 2.
	near(s.jump_velocity * s.jump_velocity, _t.jump_velocity * _t.jump_velocity * 1.3, 0.01, "purple boots +30% jump height")
	near(s.run_speed, _t.run_speed * 1.2, 0.001, "and +20% run speed")


func test_pack_sizes() -> void:
	eq(_wearing(&"pack", Rarity.COMMON).pack_slots, 16, "grey pack: 16 slots")
	eq(_wearing(&"pack", Rarity.COMMON).pack_stack, _t.pack_stack + 50, "and 50 more per stack")
	eq(_wearing(&"pack", Rarity.LEGENDARY).pack_slots, 22, "orange pack: 22 slots")
	eq(_wearing(&"pack", Rarity.LEGENDARY).pack_stack, _t.pack_stack + 125, "and 125 more per stack")


func test_tier_follows_laser_colour() -> void:
	var want: PackedInt32Array = [1, 2, 3, 4, 5]
	for r in Rarity.COUNT:
		eq(_wearing(&"laser", r).laser_tier, want[r], "%s laser tier" % Rarity.NAMES[r])
	eq(_wearing(&"boots", Rarity.LEGENDARY).laser_tier, _t.laser_tier, "other parts do not change the tier")


func test_rarity_for_tier() -> void:
	eq(SuitStats.rarity_for_tier(1), Rarity.COMMON, "any laser cuts tier 1")
	eq(SuitStats.rarity_for_tier(2), Rarity.UNCOMMON, "hard rock wants green")
	eq(SuitStats.rarity_for_tier(3), Rarity.RARE, "crystal wants blue")
	eq(SuitStats.rarity_for_tier(4), Rarity.EPIC, "tier 4 wants purple")
	eq(SuitStats.rarity_for_tier(5), Rarity.LEGENDARY, "tier 5 wants legendary")
	eq(SuitStats.rarity_for_tier(99), -1, "nothing cuts bedrock")


func test_perks_only_at_purple_and_orange() -> void:
	for type in Item.TYPES:
		var perk := _defs[type].perk
		check(not _wearing(type, Rarity.RARE).has_perk(perk), "no %s perk on blue" % type)
		check(_wearing(type, Rarity.EPIC).has_perk(perk), "%s perk on purple" % type)
		check(_wearing(type, Rarity.LEGENDARY).has_perk(perk), "%s perk on orange" % type)
	check(not _wearing(&"laser", Rarity.EPIC).has_perk(_defs[&"boots"].perk), "only the worn part's perk")
