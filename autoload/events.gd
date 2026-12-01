extends Node
## Events: signal bus, no state (tech spec section 3).
## These are the save diff today and the network messages later.

@warning_ignore("unused_signal")
signal tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int)
@warning_ignore("unused_signal")
signal energy_changed(player: int, value: float)
## A glow crystal went dim or regrew: its tile needs redrawing.
signal glow_changed(cell: Vector2i)
## A player has come across a hull section of the crashed ship for the first time (Salvage).
@warning_ignore("unused_signal")
signal section_found(id: StringName)
## A hull section has been dug out; it is now a recharge point. `done` of `total` so far.
@warning_ignore("unused_signal")
signal section_uncovered(id: StringName, done: int, total: int)
## A buried site (Sites: a part, the pod, the loot wreck) has been dug out. It is a recharge
## point, as a section is, but is not one of the crashed ship's parts and is not counted.
@warning_ignore("unused_signal")
signal site_uncovered(id: StringName)
## The loot wreck's hold has opened (Salvage): its whole hull is drawn from now on.
## `index`: its place in Structures.placements.
@warning_ignore("unused_signal")
signal wreck_opened(index: int)
## The drones have woken (all the buried sections are dug out) and are coming out of the base.
signal drones_woke
## The drones have set the fabricator down (FabricatorState): it is there from now on.
signal fabricator_set_down
## FABRICATOR was pressed at the machine: its screen opens.
signal fabricator_requested
## A line of news from the drones for the HUD ("LIFTING THE CARGO").
signal drone_news(text: String)
## A section's tiles have gone from where it lay (it is in the drones' beam): redraw there.
signal section_lifted(index: int)
## A section reached a new stage or rose a tile: worth a save.
signal section_moved(id: StringName)
## The crashed ship stands again, rebuilt by the drones.
signal ship_assembled
## BUILD was pressed at the rebuilt ship: the Constructor opens.
signal constructor_requested
## SHIP was pressed in the hub: the same screen, to look at (or to build, if he is at the ship).
signal ship_card_requested
## A module was fitted or removed.
signal ship_changed
## How far the section nearest to a player is dug out, 0 to 1 (1 = dug out). Fired when it
## changes; `id` is empty when the player is not beside a section that still needs digging.
@warning_ignore("unused_signal")
signal section_progress(player: int, id: StringName, progress: float)
## The detector: how strong the signal from the nearest hull section still to dig is for a
## player, 0 (out of range) to Salvage.SIGNAL_BARS. No direction. -1 when none are left.
@warning_ignore("unused_signal")
signal section_signal(player: int, bars: int)
## A player picked up some of a resource; `total` is what their pack now holds of it.
@warning_ignore("unused_signal")
signal resource_collected(player: int, kind: StringName, total: int)
## A player's beam is on ground their laser cannot cut; `rarity` is the lowest colour of
## laser that could. Not fired every tick, and not for ground nothing cuts.
@warning_ignore("unused_signal")
signal laser_refused(player: int, rarity: int)
## A player switched their scanner on; it runs for `seconds`.
@warning_ignore("unused_signal")
signal scan_started(player: int, seconds: float)
## A creature touched a player and it cost them `energy` (after any shield).
@warning_ignore("unused_signal")
signal player_hit(player: int, energy: float)
## A player's laser stunned a creature.
@warning_ignore("unused_signal")
signal creature_stunned(player: int)
## A player's laser popped a creature; it left something behind and will be back later.
@warning_ignore("unused_signal")
signal creature_popped(player: int)
## A Magpie took resources from a player's pack. They are in its nest, to be won back.
@warning_ignore("unused_signal")
signal resources_stolen(player: int)
## A player picked up a component; it is in their pack.
@warning_ignore("unused_signal")
signal item_collected(player: int, item: Item)
## A player came home and their pack's resources went into the ship (Game.stored).
@warning_ignore("unused_signal")
signal resources_stored(player: int)
## A player is standing on something their pack has no room for. Not fired every tick.
@warning_ignore("unused_signal")
signal pack_full(player: int)

## A suit in space ran out of energy away from its ship: the drones have set out to carry
## it back to the hatch (Weightless.Haul; M6 step 9).
@warning_ignore("unused_signal")
signal suit_hauled(player: int)

## The TELEPORT button at a lit teleport pad was pressed: the map opens to choose a ground.
signal teleport_requested
