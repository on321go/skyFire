extends "res://tests/suite.gd"
## Milestone 3, step 2: the pack and the suit.


func _pack_of(type: StringName, rarity: int, count: int) -> Pack:
	var pack := Pack.new()
	for i in count:
		pack.add_item(Item.make(type, rarity))
	return pack


func test_stacks() -> void:
	var pack := Pack.new()
	eq(pack.add_resource(&"ore", 15), 0, "15 ore fit")
	eq(pack.add_resource(&"ore", 8), 3, "8 more: 3 do not fit")
	eq(pack.resource(&"ore"), 20, "stack is full")
	eq(pack.resource(&"ice"), 0, "ice untouched")
	eq(pack.add_resource(&"ore", 1), 1, "a full stack takes nothing")
	pack.set_capacity(12, 30)
	eq(pack.add_resource(&"ore", 12), 2, "a bigger stack takes 10 more")
	eq(pack.take_resource(&"ore"), 30, "unloading hands over the lot")
	eq(pack.resource(&"ore"), 0, "and leaves none")
	eq(pack.take_resource(&"ice"), 0, "nothing to unload is nothing")


func test_component_slots() -> void:
	var pack := _pack_of(&"boots", Rarity.COMMON, 12)
	eq(pack.items.size(), 12, "twelve fit")
	check(not pack.has_room(), "then it is full")
	check(not pack.add_item(Item.make(&"laser", Rarity.EPIC)), "a thirteenth is refused")
	eq(pack.items.size(), 12, "and nothing changed")
	pack.set_capacity(8, 20)
	eq(pack.items.size(), 12, "a smaller pack keeps what it holds")
	check(not pack.has_room(), "and takes nothing more")


func test_equip() -> void:
	var pack := Pack.new()
	var suit := Suit.new()
	pack.add_item(Item.make(&"laser", Rarity.COMMON))
	pack.add_item(Item.make(&"laser", Rarity.RARE))
	check(pack.equip(0, suit), "equip the grey laser")
	eq(pack.items.size(), 1, "it left the pack")
	eq(suit.item(&"laser").rarity, Rarity.COMMON, "and is worn")
	check(pack.equip(0, suit), "equip the blue one")
	eq(suit.item(&"laser").rarity, Rarity.RARE, "blue is worn")
	eq(pack.items.size(), 1, "the pack still holds one")
	eq(pack.items[0].rarity, Rarity.COMMON, "the grey one came back")
	check(suit.item(&"boots") == null, "other slots untouched")
	check(not pack.equip(5, suit), "a bad index is refused")
	eq(suit.unequip(&"laser").rarity, Rarity.RARE, "unequip hands it back")
	check(suit.item(&"laser") == null, "and the slot is empty")


func test_fuse() -> void:
	var suit := Suit.new()
	var grey := Item.make(&"jetpack", Rarity.COMMON)
	var pack := _pack_of(&"jetpack", Rarity.COMMON, 2)
	check(not pack.can_fuse(grey, suit), "two are not enough")
	check(pack.fuse(grey, suit) == null, "and nothing happens")
	eq(pack.items.size(), 2, "both still there")
	pack.add_item(Item.make(&"jetpack", Rarity.UNCOMMON))
	pack.add_item(Item.make(&"boots", Rarity.COMMON))
	check(not pack.can_fuse(grey, suit), "another colour or type does not count")
	pack.add_item(Item.make(&"jetpack", Rarity.COMMON))
	pack.add_item(Item.make(&"jetpack", Rarity.COMMON))
	var made := pack.fuse(grey, suit)
	check(made != null and made.type == &"jetpack" and made.rarity == Rarity.UNCOMMON, "three greys make a green")
	eq(pack.count_of(grey, suit), 1, "exactly three were used")
	eq(pack.count_of(Item.make(&"jetpack", Rarity.UNCOMMON), suit), 2, "the new green is in the pack")
	eq(pack.count_of(Item.make(&"boots", Rarity.COMMON), suit), 1, "the boots were left alone")


func test_fuse_with_the_worn_one() -> void:
	var suit := Suit.new()
	var blue := Item.make(&"battery", Rarity.RARE)
	suit.equip(Item.make(&"battery", Rarity.RARE))
	var pack := _pack_of(&"battery", Rarity.RARE, 2)
	check(pack.can_fuse(blue, suit), "two in the pack and the one worn make three")
	var made := pack.fuse(blue, suit)
	eq(made.rarity, Rarity.EPIC, "a purple")
	eq(pack.items.size(), 0, "the pack's two are gone")
	check(made.same_as(suit.item(&"battery")), "and the purple is worn in its place")


## Through the save's form and through JSON, which hands numbers back as floats.
func test_save_form() -> void:
	var pack := Pack.new()
	pack.add_resource(&"ore", 12)
	pack.add_resource(&"crystal", 3)
	pack.add_item(Item.make(&"laser", Rarity.EPIC))
	pack.add_item(Item.make(&"boots", Rarity.COMMON))
	var suit := Suit.new()
	suit.equip(Item.make(&"jetpack", Rarity.UNCOMMON))
	suit.equip(Item.make(&"shield", Rarity.LEGENDARY))
	var text := JSON.stringify({"pack": pack.to_data(), "suit": suit.to_data()})
	var back: Dictionary = JSON.parse_string(text)
	var pack2 := Pack.new()
	pack2.add_item(Item.make(&"pack", Rarity.RARE))          # whatever was there is replaced
	pack2.load_data(back["pack"])
	eq(pack2.resource(&"ore"), 12, "ore")
	eq(pack2.resource(&"crystal"), 3, "crystal")
	eq(pack2.resource(&"ice"), 0, "no ice")
	eq(pack2.items.size(), 2, "two parts")
	check(pack2.items[0].same_as(Item.make(&"laser", Rarity.EPIC)), "the purple laser, in order")
	check(pack2.items[1].same_as(Item.make(&"boots", Rarity.COMMON)), "the grey boots")
	var suit2 := Suit.new()
	suit2.equip(Item.make(&"laser", Rarity.COMMON))
	suit2.load_data(back["suit"])
	check(suit2.item(&"jetpack").same_as(Item.make(&"jetpack", Rarity.UNCOMMON)), "the jetpack is worn")
	check(suit2.item(&"shield").same_as(Item.make(&"shield", Rarity.LEGENDARY)), "the shield is worn")
	check(suit2.item(&"laser") == null, "what was worn before is gone")
	pack2.load_data({"items": [["hat", 1], "junk", ["laser"]], "resources": {"gold": 5}})
	eq(pack2.items.size(), 0, "rubbish is skipped")
	eq(pack2.resource(&"ore"), 0, "and an unknown resource")
	pack2.load_data({})
	eq(pack2.items.size(), 0, "an empty save is an empty pack")


func test_orange_does_not_fuse() -> void:
	var suit := Suit.new()
	var pack := _pack_of(&"laser", Rarity.LEGENDARY, 3)
	check(not pack.can_fuse(Item.make(&"laser", Rarity.LEGENDARY), suit), "orange is the top")
	check(pack.fuse(Item.make(&"laser", Rarity.LEGENDARY), suit) == null, "nothing made")
	eq(pack.items.size(), 3, "nothing lost")
