class_name FlightCamera extends Camera2D
## The launch toy's camera: rides with the ship, shakes with the engines, and pulls back as
## the ship leaves the ground (Joey, 2026-11-16: zoom out at lift-off so the player sees the
## surroundings; the ship ends at about 40% of its size on the pad). Close up on the pad for
## the ignition; the pull-back starts the instant the ship is released and is complete one
## ship-length up. This is the bottom of the altitude-driven zoom of tech spec M2 section 6;
## the rest of it, out to the whole planet, arrives in build step 6.

const LOOK_DOWN := 40.0        # px on screen: the view sits a little below the ship, to show the flame
const ZOOM_PAD := 1.0
const ZOOM_AIR := 0.4
const ZOOM_FULL_AT := 185.0    # px of height at which the pull-back is complete: one ship-length
const ZOOM_EASE := 2.5         # per second: how quickly the zoom follows (eased, never stepped)

var target: Node2D
## The ship's height above the ground in px. Set by the scene.
var height: float = 0.0
## Shake strength in screen pixels; a new random offset every frame. Set by the scene.
var shake: float = 0.0


func _process(delta: float) -> void:
	var goal := lerpf(ZOOM_PAD, ZOOM_AIR, smoothstep(0.0, ZOOM_FULL_AT, height))
	var z := lerpf(zoom.x, goal, 1.0 - exp(-ZOOM_EASE * delta))
	zoom = Vector2(z, z)
	# Offsets are in world px: divide by the zoom so they stay the same size on screen.
	if target != null:
		position = target.position + Vector2(0.0, LOOK_DOWN / z)
	offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake).round() / z if shake > 0.0 else Vector2.ZERO
