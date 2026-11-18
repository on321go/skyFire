class_name Suit extends RefCounted
## What the astronaut is wearing: six slots (Item.TYPES), each empty or holding one component
## of that slot's type. An empty slot is the bare suit (tech spec M3 section 6).

var _slots: Dictionary[StringName, Item] = {}


## The component in a slot, or null.
func item(type: StringName) -> Item:
	return _slots.get(type)


## Puts a component in its own slot and returns what was there (null if it was empty).
func equip(new_item: Item) -> Item:
	var old := item(new_item.type)
	_slots[new_item.type] = new_item
	return old


## Empties a slot and returns what was there.
func unequip(type: StringName) -> Item:
	var old := item(type)
	_slots.erase(type)
	return old
