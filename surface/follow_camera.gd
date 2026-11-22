class_name FollowCamera extends Camera2D
## Follows one player. A sibling of the astronaut, not a child, so the ring-wrap shift can
## move both explicitly. Smoothing is done here rather than with Camera2D's built-in
## smoothing, because the built-in state cannot be shifted by a ring length without a pop.

var target: Node2D
## Unit-length aim direction while the target is firing, else zero. Set by the scene each tick.
var look := Vector2.ZERO

## A ship on the pad taller than the screen (Joey's big rockets: the Heavy is 408 px, the
## view 270; Joey, 2026-11-22: "We should probably zoom out a little so the bigger ships fit
## in the screen"). World px, the nearest copy round the ring; no area: nothing to frame.
## Near it the view pulls back until the whole ship is in it, and comes back as he walks
## away or digs down. Set by the scene each tick.
var frame := Rect2()
const FRAME_MARGIN_PX := 72.0     # sky over the ship and ground under it, at the fit
const FRAME_FITS := 0.97          # a ship that needs less pulling back than this is left alone: the Anvil, the Interceptor, the pod
const FRAME_MOST := 0.5           # never further out than half size
const FRAME_NEAR_TILES := 10.0    # this close to its side, the whole ship is in view ...
const FRAME_FAR_TILES := 22.0     # ... and from this far, the view is as it always was
const FRAME_UNDER_TILES := Vector2(3.0, 9.0)   # the same, for how far below its foot he is: underground the view is the digger's
const FRAME_EASE := 2.5           # per second, as the flight camera's zoom: eased, never stepped
const FRAME_TOP_PX := 20.0        # sky kept over the ship's top, screen px at the fit

var _goal := Vector2.ZERO     # where the camera is easing toward
var _nudge_ticks: int = 0
var _framing := 0.0           # 0: the view as it always was; 1: the whole ship in it


func _physics_process(_delta: float) -> void:
	if _nudge_ticks > 0:
		_nudge_ticks -= 1
		if _nudge_ticks == 0:
			offset = Vector2.ZERO
	if target == null:
		return
	_goal.x = target.position.x
	# Vertical dead zone: small hops and auto-steps do not move the view.
	var dead := Game.t.cam_dead_zone_tiles * WorldCoords.TILE_PX
	_goal.y = clampf(_goal.y, target.position.y - dead, target.position.y + dead)


func _process(delta: float) -> void:
	var goal := _goal + look * Game.t.cam_lookahead_px
	var want := _frame_zoom()
	var z := exp(lerpf(log(zoom.x), log(want), 1.0 - exp(-FRAME_EASE * delta)))
	if absf(z - want) < 0.002:
		z = want
	if not is_equal_approx(z, zoom.x):
		zoom = Vector2(z, z)
		# Pulled back, the world is drawn at the screen's own resolution, as the launch toy is:
		# on the 480 x 270 pixel canvas a picture shrunk this far loses whole lines. At rest
		# it is the pixel canvas again, exactly as before.
		var mode := Window.CONTENT_SCALE_MODE_VIEWPORT if z == 1.0 else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		if get_tree().root.content_scale_mode != mode:
			get_tree().root.content_scale_mode = mode
	if _framing > 0.0:                               # and up, so the ship's top is in it
		var half := _view().y * 0.5 / want
		goal.y = lerpf(goal.y, minf(goal.y, frame.position.y - FRAME_TOP_PX / want + half), _framing)
	position = position.lerp(goal, 1.0 - exp(-Game.t.cam_smoothing * delta))


## The zoom the view should have now: 1, or less beside a ship too tall for the screen.
func _frame_zoom() -> float:
	_framing = 0.0
	if target == null or not frame.has_area():
		return 1.0
	var fit := clampf(_view().y / (frame.size.y + FRAME_MARGIN_PX), FRAME_MOST, 1.0)
	if fit >= FRAME_FITS:
		return 1.0
	var tile := float(WorldCoords.TILE_PX)
	var aside := maxf(0.0, maxf(frame.position.x - target.position.x, target.position.x - frame.end.x)) / tile
	var under := (target.position.y - frame.end.y) / tile
	_framing = (1.0 - smoothstep(FRAME_NEAR_TILES, FRAME_FAR_TILES, aside)) * (1.0 - smoothstep(FRAME_UNDER_TILES.x, FRAME_UNDER_TILES.y, under))
	return exp(log(fit) * _framing)                  # zoom is a ratio: blend its logarithm


## The view's size in the game's own pixels, whichever way it is being drawn.
func _view() -> Vector2:
	var size := Vector2(get_tree().root.content_scale_size)
	return size if size.y > 0.0 else get_viewport_rect().size


## Jump straight to the target with no easing (spawn, teleports).
func snap_to_target() -> void:
	if target != null:
		_goal = target.position
		position = _goal


## Ring wrap: move the camera and its goal together so nothing changes on screen.
func shift_x(dx: float) -> void:
	_goal.x += dx
	position.x += dx


## A one-tick kick when a tile breaks.
func nudge() -> void:
	offset = Vector2(0.0, Game.t.fx_nudge_px)
	_nudge_ticks = 2      # set mid-tick, so 2 leaves it visible for one full tick
