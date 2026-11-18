class_name PartStore extends RefCounted
## The ship's store of components: how many of each kind and colour, with no limit. Packs
## are unloaded into it at the ship, parts are worn from it there, and fusing happens in it
## (Joey, 2026-11-18): several of one kind and colour become one of the next colour, more
## of them at each step, and nothing fuses into legendary: that has to be found.

var _counts: Dictionary[String, int] = {}


static func _key(item: Item) -> String:
	return "%s:%d" % [item.type, item.rarity]


func count(item: Item) -> int:
	return _counts.get(_key(item), 0)


func total() -> int:
	var n := 0
	for k: String in _counts:
		n += _counts[k]
	return n


func add(item: Item, n: int = 1) -> void:
	if n > 0:
		_counts[_key(item)] = count(item) + n


## Takes one out. False, and nothing changes, if there is none.
func take(item: Item) -> bool:
	var have := count(item)
	if have <= 0:
		return false
	if have == 1:
		_counts.erase(_key(item))
	else:
		_counts[_key(item)] = have - 1
	return true


## How many of this part fuse into one of the next colour, or 0 if it does not fuse.
## `costs` is by rarity: [common, uncommon, rare]; anything at or past the end does not fuse.
static func fuse_cost(item: Item, costs: PackedInt32Array) -> int:
	if item.rarity >= costs.size() or item.rarity >= Rarity.LEGENDARY - 1:
		return 0                         # purple and orange are the end of the line
	return maxi(costs[item.rarity], 2)


func can_fuse(item: Item, costs: PackedInt32Array) -> bool:
	var cost := fuse_cost(item, costs)
	return cost > 0 and count(item) >= cost


## Uses up the cost and adds one of the next colour. Returns it, or null if it cannot be done.
func fuse(item: Item, costs: PackedInt32Array) -> Item:
	if not can_fuse(item, costs):
		return null
	var cost := fuse_cost(item, costs)
	var left := count(item) - cost
	if left > 0:
		_counts[_key(item)] = left
	else:
		_counts.erase(_key(item))
	var made := Item.make(item.type, item.rarity + 1)
	add(made)
	return made


## The save's form: { "laser:2": 4, ... }.
func to_data() -> Dictionary:
	return _counts.duplicate()


func load_data(data: Dictionary) -> void:
	_counts.clear()
	for k: Variant in data:
		var parts := str(k).split(":")
		if parts.size() != 2 or not Item.TYPES.has(StringName(parts[0])) or not parts[1].is_valid_int():
			continue
		var n := int(data[k])
		var rarity := parts[1].to_int()
		if n > 0 and rarity >= 0 and rarity < Rarity.COUNT:
			_counts["%s:%d" % [parts[0], rarity]] = n
