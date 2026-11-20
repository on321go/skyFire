class_name CrateBuilder
## The crate a big ship part is shrunk into for the flight home (Joey, 2026-11-20; tech
## spec M4D section 3), drawn in code: 12 x 10 a frame, a box on two feet with the part's
## pictogram on it. One frame for each of the crashed ship's sections, the base too (it
## is never carried, but the fabricator lists it), in FRAMES' order.

const SIZE := Vector2i(12, 10)
const FRAMES: Array[StringName] = [&"cargo", &"engines", &"nose", &"base"]

# '#' line colour, 'o' bright, 'd' dim, '.' clear, ' ' the box's fill (background colour)
const CRATES: Array = [
	[   # cargo: a hold with its shelves
		"############",
		"#          #",
		"#  oooooo  #",
		"#  o    o  #",
		"#  oooooo  #",
		"#  o    o  #",
		"#  oooooo  #",
		"#          #",
		"############",
		".##......##.",
	],
	[   # engines: a bell and its flame
		"############",
		"#   oooo   #",
		"#   oooo   #",
		"#  oooooo  #",
		"# oooooooo #",
		"#          #",
		"#   d  d   #",
		"#    dd    #",
		"############",
		".##......##.",
	],
	[   # nose: a cone
		"############",
		"#    oo    #",
		"#    oo    #",
		"#   oooo   #",
		"#   oooo   #",
		"#  oooooo  #",
		"#  oooooo  #",
		"#          #",
		"############",
		".##......##.",
	],
	[   # base: the cabin and its window
		"############",
		"#          #",
		"# oooooooo #",
		"# o      o #",
		"# o dddd o #",
		"# o      o #",
		"# oooooooo #",
		"#          #",
		"############",
		".##......##.",
	],
]


static func image(line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	return CreatureBuilder.sheet(CRATES, line, bright, dim, bg)


## Which frame is this part's; an unknown part gets the cargo's.
static func frame(id: StringName) -> int:
	return maxi(FRAMES.find(id), 0)
