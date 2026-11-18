class_name Item extends RefCounted
## A component the player can find, carry and wear. It is a value, not an object: two green
## jetpacks are the same thing (tech spec M3 section 3).

## The seven suit slots, in the order the hub shows them. A component's type is its slot.
## (Six in the design bible; Joey added the shield, 2026-11-18.)
const TYPES: Array[StringName] = [&"laser", &"jetpack", &"boots", &"battery", &"shield", &"scanner", &"pack"]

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
	if a.size() != 2 or not TYPES.has(StringName(str(a[0]))):
		return null
	return make(StringName(str(a[0])), int(a[1]))
