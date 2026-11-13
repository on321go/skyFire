extends Node
## Events: signal bus, no state (tech spec section 3).
## These are the save diff today and the network messages later.

@warning_ignore("unused_signal")
signal tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int)
@warning_ignore("unused_signal")
signal energy_changed(player: int, value: float)
