extends Node
## Events: signal bus, no state (tech spec section 3).
## These are the save diff today and the network messages later.

@warning_ignore("unused_signal")
signal tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int)
@warning_ignore("unused_signal")
signal energy_changed(player: int, value: float)
## A player has come across a buried hull section of the crashed ship (Salvage).
@warning_ignore("unused_signal")
signal section_found(id: StringName, found: int, total: int)
## A hull section has been dug out; it is now a recharge point.
@warning_ignore("unused_signal")
signal section_uncovered(id: StringName)
