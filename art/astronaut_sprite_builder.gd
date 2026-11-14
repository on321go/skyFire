class_name AstronautSpriteBuilder
## Draws the astronaut in code: side-on, facing right, with a round helmet, a backpack and
## striding legs (art pass 3). 16 x 22 px frames; the capsule it collides with is 10 x 20.
## '#' outline, 'o' suit fill, 'v' visor, 'p' backpack, '.' transparent.
## The arm, holding the laser gun, is a separate little picture (arm_image) so it can swing
## to the aim; the laser beam leaves the gun's muzzle.
##
## Three looks, the same shapes in different colours (Joey, 2026-11-13: keep all three and
## let players unlock them; B is the default).

const FRAME := Vector2i(16, 22)
enum Frame { IDLE, RUN_A, RUN_B, RUN_C, JUMP, FALL }
const FRAME_COUNT := 6
## The run cycle, in order.
const RUN_CYCLE: PackedInt32Array = [Frame.RUN_A, Frame.RUN_B, Frame.RUN_C, Frame.RUN_B]

enum Look { BLUE, WHITE_OUTLINE, WHITE_SOLID }
const LOOK_COUNT := 3
const LOOK_NAMES: PackedStringArray = ["A BLUE", "B WHITE OUTLINE", "C WHITE SOLID"]

## Where the arm joins the body and where the jetpack's exhaust leaves it, in frame pixels.
const SHOULDER := Vector2i(9, 11)
const NOZZLE := Vector2i(3, 16)
const ARM_LENGTH := 10

## The arm and its gun, pointing right. 'h' hand and shoulder (outline colour), 'a' sleeve,
## 'g' gun. The shoulder is at the left end, between rows ARM_PIVOT_Y - 1 and ARM_PIVOT_Y.
const ARM: PackedStringArray = [
	"..............",
	"........ggggg.",
	"haaaahaagggggg",
	"haaaahaagg....",
	"........gg....",
	"..............",
]
const ARM_PIVOT_Y := 3
## Where the beam leaves the gun, measured from the shoulder with the arm pointing right.
const GUN_MUZZLE := Vector2(14.0, -0.5)
## Resting arm angle for each frame, degrees (0 = straight ahead, 90 = straight down).
const ARM_DEG: PackedFloat32Array = [55.0, 20.0, 55.0, 80.0, -25.0, 0.0]

const BODY: PackedStringArray = [
	".......####.....",
	".....########...",
	"....##oooooo##..",
	"....#ooovvvvv#..",
	"....#oovvvvvv#..",
	"....#ooovvvvv#..",
	"....##oooooo##..",
	".....########...",
	".......####.....",
	"..####.#####....",
	".#pppp#oooo##...",
	".#pppp#ooooo#...",
	".#pppp#ooooo#...",
	".#pppp#ooooo#...",
	".#pppp#oooo##...",
	"..####.#####....",
]

## Indexed by Frame.
const LEGS: Array[Array] = [
	[	# IDLE
		"......#oo#oo#...",
		"......#oo#oo#...",
		"......#oo#oo#...",
		"......#oo#oo#...",
		"......#oo#ooo#..",
		"......########..",
	], [	# RUN_A: full stride
		"......#ooooo#...",
		".....#oo##oo#...",
		"....#oo#.#oo#...",
		"...#oo#...#oo#..",
		"..#oo#....#ooo#.",
		"..###.....#####.",
	], [	# RUN_B: legs passing
		"......#oooo#....",
		"......#oooo#....",
		".......#ooo#....",
		".......#oo#.....",
		".......#ooo#....",
		".......#####....",
	], [	# RUN_C: the other stride
		"......#ooooo#...",
		".....#oo##oo#...",
		".....#oo#.#oo#..",
		"....#oo#...#oo#.",
		"...#ooo#...#oo#.",
		"...####....####.",
	], [	# JUMP: knees up
		"......#ooooo#...",
		".....#oo#ooo#...",
		".....#oo##oo#...",
		".....###.#oo#...",
		".........####...",
		"................",
	], [	# FALL (and flying on the jetpack): legs trailing
		"......#oooo#....",
		".....#oo#oo#....",
		"....#oo#.#oo#...",
		"....#oo#.#oo#...",
		"....###..#oo#...",
		".........####...",
	],
]


## The colours of a look: [outline, suit fill, visor, backpack, sleeve, laser gun].
static func palette(look: int, white: Color, line: Color, background: Color) -> Array[Color]:
	match look:
		Look.BLUE:
			return [line, line, background, line.darkened(0.35), line.lightened(0.35), white]
		Look.WHITE_SOLID:
			return [white, white, background, line, line, white]
	return [white, background, line, background, white, line]


## The sprite sheet for one look: FRAME_COUNT frames side by side.
static func build_image(look: int, white: Color, line: Color, background: Color) -> Image:
	var c := palette(look, white, line, background)
	var img := Image.create_empty(FRAME.x * FRAME_COUNT, FRAME.y, false, Image.FORMAT_RGBA8)
	for f in FRAME_COUNT:
		var rows := BODY.duplicate()
		rows.append_array(PackedStringArray(LEGS[f]))
		assert(rows.size() == FRAME.y, "astronaut frame %d has %d rows" % [f, rows.size()])
		for y in FRAME.y:
			assert(rows[y].length() == FRAME.x, "astronaut frame %d row %d width" % [f, y])
			for x in FRAME.x:
				var at := "#ovp".find(rows[y][x])
				if at >= 0:
					img.set_pixel(f * FRAME.x + x, y, c[at])
	return img


## The arm and gun for one look (see ARM).
static func arm_image(look: int, white: Color, line: Color, background: Color) -> Image:
	var c := palette(look, white, line, background)
	var img := Image.create_empty(ARM[0].length(), ARM.size(), false, Image.FORMAT_RGBA8)
	for y in ARM.size():
		for x in ARM[y].length():
			match ARM[y][x]:
				"h":
					img.set_pixel(x, y, c[0])
				"a":
					img.set_pixel(x, y, c[4])
				"g":
					img.set_pixel(x, y, c[5])
	return img
