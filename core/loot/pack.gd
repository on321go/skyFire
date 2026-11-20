class_name Pack extends RefCounted
## What the astronaut is carrying: a count of each resource and a list of components (tech
## spec M3 section 6). Sizes come from SuitStats (set_capacity). Nothing is ever destroyed:
## what does not fit is handed back to the caller, and a pack made smaller keeps what it
## holds and simply takes nothing more until there is room.

const RESOURCES: Array[StringName] = [&"ore", &"ice", &"crystal", &"gel"]    # gel is what a popped Zapper leaves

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


## Takes up to `count` resources out, from the biggest stack first, and returns what was
## taken by kind (a Magpie's raid). Parts are never touched.
func take_some(count: int) -> Dictionary[StringName, int]:
	var taken: Dictionary[StringName, int] = {}
	var left := count
	while left > 0:
		var best: StringName = &""
		for kind in RESOURCES:
			if resource(kind) > resource(best):
				best = kind
		if best == &"" or resource(best) <= 0:
			break
		var n := mini(left, resource(best))
		_resources[best] = resource(best) - n
		if _resources[best] == 0:
			_resources.erase(best)
		taken[best] = taken.get(best, 0) + n
		left -= n
	return taken


## Empties the pack of components and returns them (unloading at the ship).
func take_items() -> Array[Item]:
	var out := items.duplicate()
	items.clear()
	return out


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
	if index < 0 or index >= items.size() or not Item.TYPES.has(items[index].type):
		return false                     # ship modules are fitted at the ship, not worn
	var old := suit.equip(items[index])
	if old == null:
		items.remove_at(index)
	else:
		items[index] = old
	return true
