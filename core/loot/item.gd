class_name Item extends RefCounted
## A component the player can find, carry and wear. It is a value, not an object: two green
## jetpacks are the same thing (tech spec M3 section 3).

## The seven suit slots, in the order the hub shows them. A component's type is its slot.
## (Six in the design bible; Joey added the shield, 2026-11-18.)
const TYPES: Array[StringName] = [&"laser", &"jetpack", &"boots", &"battery", &"shield", &"scanner", &"pack"]

## The ship's modules (tech spec M4 section 5): found, carried, stored and fused like suit
## parts, fitted in a hull's slots, not worn. A component's type is still its kind.
const SHIP_TYPES: Array[StringName] = [&"engine", &"tank", &"gyro"]
## Named so that saves and the store will know them, but nothing makes or fits one yet:
## each waits for something to act on (damage, an enemy, a second planet).
const SHIP_TYPES_LATER: Array[StringName] = [&"ship_shield", &"weapon", &"warp"]
## Every kind of part there is: what a save or the ship's store may hold.
const ALL: Array[StringName] = TYPES + SHIP_TYPES + SHIP_TYPES_LATER

var type: StringName
var rarity: int


static func make(item_type: StringName, item_rarity: int) -> Item:
	var item := Item.new()
	item.type = item_type
	item.rarity = clampi(item_rarity, 0, Rarity.COUNT - 1)
	return item


func same_as(other: Item) -> bool:
	return other != null and other.type == type and other.rarity == rarity


## The save's form: ["laser", 2].
func to_array() -> Array:
	return [String(type), rarity]


## Null for anything that is not a known type with a rarity.
static func from_array(a: Array) -> Item:
	if a.size() != 2 or not ALL.has(StringName(str(a[0]))):
		return null
	return make(StringName(str(a[0])), int(a[1]))
