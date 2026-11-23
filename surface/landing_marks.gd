class_name LandingMarks extends Node2D
## What stands on a landing ground to say what each place is for (tech spec M5 section
## 4): a post at each end of the build pad and of the two berths with its name between
## them, and the teleport pad's ring. Drawing only; the ground is tiles (WorldGen PAD) and
## the places are LandingGrounds'. Only the ground of the zone the camera is over is drawn,
## on the lap of the ring the camera is on. The pad's ring is dark until it is lit (Game.lit_pads): then it glows.

const POST_PX := 10.0
const FONT_SIZE := 8
const NAMES: Dictionary[StringName, String] = {&"build": "BUILD PAD", &"berth_0": "BERTH 1", &"berth_1": "BERTH 2", &"teleport": "TELEPORT"}

var _zone := -1
var _lap := 0


func _ready() -> void:
	z_index = -1                               # behind the astronaut and ships, in front of the sky
	set_process(LandingGrounds.has(Game.planet))


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var x := cam.get_screen_center_position().x
	var zone := Game.planet.zone_of(floori(x / WorldCoords.TILE_PX))
	var lap := floori(x / Game.planet.ring_px())
	if zone != _zone or lap != _lap:
		_zone = zone
		_lap = lap
	queue_redraw()                                   # a lit teleport pad breathes


func _draw() -> void:
	if _zone < 0:
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var sampler := Game.edits.sampler
	var c := LandingGrounds.centre(Game.planet, _zone, sampler.structures)
	var floor_y := sampler.ground_level(_zone) * tile
	var font := ThemeDB.fallback_font
	var places := LandingGrounds.places(c)
	for id: StringName in NAMES:
		var place: Vector2i = places[id]
		for lap: int in [_lap - 1, _lap, _lap + 1]:                    # a ground near the seam shows from both sides of it
			var x0 := place.x * tile + lap * Game.planet.ring_px()
			var x1 := x0 + place.y * tile
			if id == &"teleport":
				var lit := Game.lit_pads.has(_zone)      # lit: bright rings that breathe, and a beam of light up from the pad
				var glow := 0.6 + 0.4 * sin(Game.now() * 3.0)
				draw_arc(Vector2((x0 + x1) * 0.5, floor_y), (x1 - x0) * 0.5, PI, TAU, 16, Color(t.color_astronaut, glow) if lit else t.color_dim, 1.0 if not lit else 2.0)
				draw_arc(Vector2((x0 + x1) * 0.5, floor_y), (x1 - x0) * 0.5 - 4.0, PI, TAU, 12, Color(t.color_line, glow) if lit else t.color_dim, 1.0)
				if lit:
					draw_rect(Rect2(x0 + 6.0, floor_y - 44.0, x1 - x0 - 12.0, 44.0), Color(t.color_astronaut, 0.07 + 0.05 * glow))
			else:
				for x: float in [x0 + 0.5, x1 - 0.5]:
					draw_line(Vector2(x, floor_y), Vector2(x, floor_y - POST_PX), t.color_dim.lightened(0.3), 1.0)
					draw_line(Vector2(x - 2.0, floor_y - POST_PX), Vector2(x + 2.0, floor_y - POST_PX), t.color_line, 1.0)
			var words := NAMES[id]
			var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
			draw_string(font, Vector2((x0 + x1 - w) * 0.5 if id == &"teleport" else x0 + 5.0, floor_y - (x1 - x0) * 0.5 - 4.0 if id == &"teleport" else floor_y - POST_PX + 3.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, t.color_dim.lightened(0.3))
