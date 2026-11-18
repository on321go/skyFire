class_name Pickup extends RefCounted
## One thing lying in the world waiting to be picked up (tech spec M3 section 5): some of a
## resource now, a component from step 4. Plain data; Pickups moves and draws them all.

var pos: Vector2                  # world px, x kept in [0, ring)
var vel: Vector2
var resource: StringName          # one of Pack.RESOURCES, or empty when it is a component
var count: int = 1
var item: Item                    # the component, or null when it is a resource
var age: float = 0.0
var resting: bool = false
var pulled: bool = false          # sliding to a player
var dropped: bool = false         # put down by a player: left alone until every player has stepped away from it
