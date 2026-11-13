class_name AstronautSpriteBuilder
## Draws the astronaut sprite sheet in code: 12 x 22 px frames, facing right.
## '#' suit colour, 'o' opaque background colour (so terrain dots do not show through),
## '.' transparent. The two '#' inside the visor are the face.

const FRAME := Vector2i(12, 22)
enum Frame { IDLE, RUN_A, RUN_B, JUMP, FALL }
const FRAME_COUNT := 5

const BODY: PackedStringArray = [
	"...######...",
	"..########..",
	".##########.",
	".###oooooo#.",
	".###o#oo#o#.",
	".###oooooo#.",
	".##########.",
	"..########..",
	"...######...",
	".##########.",
	"##oooooooo#.",
	"##oooooooo##",
	"##oooooooo##",
	"##oooooooo#.",
	".#oooooooo#.",
	".##########.",
]

const LEGS_IDLE: PackedStringArray = [
	"..#oo##oo#..",
	"..#oo##oo#..",
	"..#oo##oo#..",
	"..#oo##oo#..",
	".##oo##oo##.",
	".####..####.",
]

const LEGS_RUN_A: PackedStringArray = [
	"..#oo##oo#..",
	"..#oo##oo#..",
	".#oo#..#oo#.",
	".#oo#..#oo#.",
	"##oo#..#oo##",
	"####....####",
]

const LEGS_RUN_B: PackedStringArray = [
	"...#oo#o#...",
	"...#oo#o#...",
	"...#ooo#....",
	"...#ooo#....",
	"...#ooo##...",
	"...######...",
]

const LEGS_JUMP: PackedStringArray = [
	"..#oo##oo#..",
	"..#oo##oo#..",
	".##oo##oo##.",
	".####..####.",
	"............",
	"............",
]

const LEGS_FALL: PackedStringArray = [
	"..#oo##oo#..",
	".#oo#..#oo#.",
	".#oo#..#oo#.",
	"#oo#....#oo#",
	"#oo#....#oo#",
	"###......###",
]


static func build_image(suit: Color, background: Color) -> Image:
	var img := Image.create_empty(FRAME.x * FRAME_COUNT, FRAME.y, false, Image.FORMAT_RGBA8)
	for f in FRAME_COUNT:
		var rows := BODY.duplicate()
		rows.append_array(_legs(f))
		assert(rows.size() == FRAME.y, "astronaut frame %d has %d rows" % [f, rows.size()])
		for y in FRAME.y:
			assert(rows[y].length() == FRAME.x, "astronaut frame %d row %d width" % [f, y])
			for x in FRAME.x:
				match rows[y][x]:
					"#":
						img.set_pixel(f * FRAME.x + x, y, suit)
					"o":
						img.set_pixel(f * FRAME.x + x, y, background)
	return img


static func _legs(frame: int) -> PackedStringArray:
	match frame:
		Frame.RUN_A:
			return LEGS_RUN_A
		Frame.RUN_B:
			return LEGS_RUN_B
		Frame.JUMP:
			return LEGS_JUMP
		Frame.FALL:
			return LEGS_FALL
	return LEGS_IDLE
