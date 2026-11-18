class_name Pack extends RefCounted
## What the astronaut is carrying: a count of each resource and a list of components (tech
## spec M3 section 6). Sizes come from SuitStats (set_capacity). Nothing is ever destroyed:
## what does not fit is handed back to the caller, and a pack made smaller keeps what it
## holds and simply takes nothing more until there is room.

const RESOURCES: Array[StringName] = [&"ore", &"ice", &"crystal"]
const FUSE_COUNT := 3

var slots: int = 12            # components
var stack: int = 20            # of each resource
var items: Array[Item] = []
var _resources: Dictionary[StringName, int] = {}


func set_capacity(component_slots: int, per_stack: int) -> void:
	slots = component_slots
	stack = per_stack


func resource(kind: StringName) -> int:
	return _resources.get(kind, 0)


## Adds up to `count` of a resource and returns how many did not fit.
func add_resource(kind: StringName, count: int) -> int:
	var take := clampi(stack - resource(kind), 0, count)
	if take > 0:
		_resources[kind] = resource(kind) + take
	return count - take


## Empties a resource's stack and returns how many there were (unloading at the ship).
func take_resource(kind: StringName) -> int:
	var had := resource(kind)
	_resources.erase(kind)
	return had


## The save's form: { "resources": { "ore": 12 }, "items": [["laser", 2], ...] }.
func to_data() -> Dictionary:
	var res := {}
	for kind in RESOURCES:
		if resource(kind) > 0:
			res[String(kind)] = resource(kind)
	var list := []
	for item in items:
		list.append(item.to_array())
	return {"resources": res, "items": list}


## Replaces what the pack holds with a saved pack. Anything unrecognised is skipped.
func load_data(data: Dictionary) -> void:
	_resources.clear()
	items.clear()
	var res: Dictionary = data.get("resources", {})
	for kind in RESOURCES:
		var n := int(res.get(String(kind), 0))
		if n > 0:
			_resources[kind] = n
	for entry: Variant in data.get("items", []):
		if entry is Array:
			var item := Item.from_array(entry)
			if item != null:
				items.append(item)


func has_room() -> bool:
	return items.size() < slots


## False, and nothing changes, when the pack is full.
func add_item(item: Item) -> bool:
	if not has_room():
		return false
	items.append(item)
	return true


## Wears the component at `index`; whatever was in that slot takes its place in the pack.
func equip(index: int, suit: Suit) -> bool:
	if index < 0 or index >= items.size():
		return false
	var old := suit.equip(items[index])
	if old == null:
		items.remove_at(index)
	else:
		items[index] = old
	return true


## How many of this component the pack and the suit hold together.
func count_of(item: Item, suit: Suit) -> int:
	var n := 0
	for held in items:
		if held.same_as(item):
			n += 1
	if item.same_as(suit.item(item.type)):
		n += 1
	return n


func can_fuse(item: Item, suit: Suit) -> bool:
	return item.rarity < Rarity.LEGENDARY and count_of(item, suit) >= FUSE_COUNT


## Three of the same type and colour become one of the next colour. Copies in the pack are
## used first; if the one being worn is needed, the new part is worn in its place, otherwise
## it goes in the pack (there is always room: three came out). Returns the new part, or
## null if there were not three or it was orange.
func fuse(item: Item, suit: Suit) -> Item:
	if not can_fuse(item, suit):
		return null
	var used := 0
	for i in range(items.size() - 1, -1, -1):
		if used < FUSE_COUNT and items[i].same_as(item):
			items.remove_at(i)
			used += 1
	var made := Item.make(item.type, item.rarity + 1)
	if used < FUSE_COUNT:
		suit.equip(made)
	else:
		items.append(made)
	return made
