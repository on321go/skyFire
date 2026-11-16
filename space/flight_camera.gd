class_name FlightCamera extends Camera2D
## The launch toy's camera: rides with the ship, shakes with the engines, and pulls back as
## the ship leaves the ground (Joey, 2026-11-16: zoom out at lift-off so the player sees the
## surroundings). Closer on the pad for the ignition; the pull-back starts the instant the ship is released and is complete one
## ship-length up. This is the bottom of the altitude-driven zoom of tech spec M2 section 6;
## the rest of it, out to the whole planet, arrives in build step 6.

const ZOOM_PAD := 0.5          # Joey, 2026-11-16: 50% on the pad, 30% once it has lifted off
const ZOOM_AIR := 0.3
const ZOOM_FULL_AT := 185.0    # px of height at which the pull-back is complete: one ship-length
const ZOOM_EASE := 2.5         # per second: how quickly the zoom follows (eased, never stepped)
## Where the ship sits on screen, in screen px below the middle: low on the pad, so the sky
## it is about to climb into is in view; near the middle in flight, a little high to show the flame.
const SHIP_BELOW_PAD := 50.0
const SHIP_BELOW_AIR := -15.0

var target: Node2D
## The ship's height above the ground in px. Set by the scene.
var height: float = 0.0
## Shake strength in screen pixels; a new random offset every frame. Set by the scene.
var shake: float = 0.0


func _ready() -> void:
	zoom = Vector2(ZOOM_PAD, ZOOM_PAD)


func _process(delta: float) -> void:
	var goal := lerpf(ZOOM_PAD, ZOOM_AIR, smoothstep(0.0, ZOOM_FULL_AT, height))
	var z := lerpf(zoom.x, goal, 1.0 - exp(-ZOOM_EASE * delta))
	zoom = Vector2(z, z)
	# Offsets are in world px: divide by the zoom so they stay the same size on screen.
	if target != null:
		var below := remap(z, ZOOM_PAD, ZOOM_AIR, SHIP_BELOW_PAD, SHIP_BELOW_AIR)
		position = target.position - Vector2(0.0, below / z)
	offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake).round() / z if shake > 0.0 else Vector2.ZERO
