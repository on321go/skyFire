class_name GeneratorBuilder
## The small generator the drones leave where they lifted a part (Joey, 2026-11-20: "the 3
## parts you find ... also leave behind small generators"; tech spec M4D section 4), drawn
## in code: 10 x 12, a box on two feet with a lit top. Two frames: the lamp bright and dim.

const SIZE := Vector2i(10, 12)
enum Frame { BRIGHT, DIM }

# '#' line colour, 'o' bright, 'd' dim, '.' clear, ' ' the box's fill (background colour)
const FRAMES: Array = [
	[
		"...oooo...",
		"..oooooo..",
		"..######..",
		".########.",
		".#      #.",
		".# oooo #.",
		".#      #.",
		".# dddd #.",
		".#      #.",
		".########.",
		".##....##.",
		"###....###",
	],
	[
		"..........",
		"...dddd...",
		"..######..",
		".########.",
		".#      #.",
		".# oooo #.",
		".#      #.",
		".# dddd #.",
		".#      #.",
		".########.",
		".##....##.",
		"###....###",
	],
]


static func image(line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	return CreatureBuilder.sheet(FRAMES, line, bright, dim, bg)
