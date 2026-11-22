class_name FlightCamera extends Camera2D
## The launch toy's camera: rides with the ship, shakes with the engines, and pulls back as
## the ship leaves the ground (Joey, 2026-11-16: zoom out at lift-off so the player sees the
## surroundings). Closer on the pad for the ignition; the pull-back starts the instant the ship is released and is complete one
## ship-length up; a second pull-back follows as it leaves the atmosphere. The whole planet
## is a view the player switches to (below), not a height.

const ZOOM_PAD := 0.5          # Joey, 2026-11-16: 50% on the pad, 30% once it has lifted off
const ZOOM_AIR := 0.3
const ZOOM_SPACE := 0.2        # Joey, 2026-11-16: out again once the ship leaves the atmosphere
const ZOOM_SPACE_OVER := 500.0 # px above the top of the air over which that second pull-back happens
## The planet view: the whole planet on screen, the camera sliding from the ship to the
## planet's middle. A mode the player switches on and off at any height (Joey, 2026-11-16:
## "a toggle instead of automatic", for deciding where to go), not something height does.
const FAR_S := 0.9             # seconds for the move out or back
const PLANET_FILL := 0.82      # the share of the view's height the planet and the ship's height above it take then
const ZOOM_FULL_AT := 185.0    # px of height at which the pull-back is complete: one ship-length
const ZOOM_EASE := 2.5         # per second: how quickly the zoom follows (eased, never stepped)
## Where the ship sits on screen, in screen px below the middle: low on the pad, so the sky
## it is about to climb into is in view; near the middle in flight, a little high to show the flame.
const SHIP_BELOW_PAD := 50.0
const SHIP_BELOW_AIR := -15.0
const FOOT_ROOM := 18.0       # screen px kept under the ship's foot: a ship taller than the Anvil (Joey's Heavy is 408 px) is not put so low that its engines leave the screen

var target: Node2D
## The ship's height above the ground in px. Set by the scene.
var height: float = 0.0
## How far the ship's foot is below its middle, px. Set by the scene; 0: not known.
var foot: float = 0.0
## Where the air ends and space begins, px above the ground. Set by the scene.
var space_at: float = INF
## The planet's radius in px, for the far view. Set by the scene; 0 keeps the camera on the ship.
var planet_radius: float = 0.0
## The planet view is wanted. Set by the scene.
var planet_view: bool = false
## 0 to 1: how far the camera has gone over from the ship to the whole planet.
var far: float = 0.0

var _far_t: float = 0.0        # the same, before easing
## Shake strength in screen pixels; a new random offset every frame. Set by the scene.
var shake: float = 0.0
## A one-off jolt in screen pixels (a hard landing); dies away by itself.
var kick: float = 0.0


func _ready() -> void:
	zoom = Vector2(ZOOM_PAD, ZOOM_PAD)


func _process(delta: float) -> void:
	var goal := lerpf(ZOOM_PAD, ZOOM_AIR, smoothstep(0.0, ZOOM_FULL_AT, height))
	goal = lerpf(goal, ZOOM_SPACE, smoothstep(space_at, space_at + ZOOM_SPACE_OVER, height))
	_far_t = move_toward(_far_t, 1.0 if planet_view and planet_radius > 0.0 else 0.0, delta / FAR_S)
	far = smoothstep(0.0, 1.0, _far_t)
	if far > 0.0:
		# Room for the planet, all of its air, and the ship however high it is
		var fit := get_viewport_rect().size.y * PLANET_FILL / (2.0 * (planet_radius + maxf(height, space_at + 300.0)))
		goal = exp(lerpf(log(goal), log(fit), far))          # zoom is a ratio: blend its logarithm
	# The move to and from the planet view is timed by `far` itself; height changes are eased.
	var z := goal if _far_t > 0.0 and _far_t < 1.0 else exp(lerpf(log(zoom.x), log(goal), 1.0 - exp(-ZOOM_EASE * delta)))
	zoom = Vector2(z, z)
	# Offsets are in world px: divide by the zoom so they stay the same size on screen.
	if target != null:
		var below := lerpf(SHIP_BELOW_PAD, SHIP_BELOW_AIR, clampf(inverse_lerp(ZOOM_PAD, ZOOM_AIR, z), 0.0, 1.0))
		if foot > 0.0:
			below = minf(below, get_viewport_rect().size.y * 0.5 - FOOT_ROOM - foot * z)
		# On the way out the ship climbs from just above the middle of the screen to near the
		# top, by exactly as much as puts the planet's middle at the screen's middle at the end.
		var above := lerpf(-below, get_viewport_rect().size.y * PLANET_FILL * 0.5 * (planet_radius + height) / (planet_radius + maxf(height, space_at + 300.0)), far)
		position = target.position + Vector2(0.0, above / z)
	kick = move_toward(kick, 0.0, delta * 30.0)
	var rattle := shake + kick
	offset = (Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * rattle).round() / z if rattle > 0.0 else Vector2.ZERO
