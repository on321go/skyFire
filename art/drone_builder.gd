class_name DroneBuilder
## The little levitating robot drones (Joey, 2026-11-19; tech spec M4 section 4), drawn in
## code: the Pod he picked from tools/drone_concepts.gd at the bigger size, 13 x 12 a
## frame. A round body with one big eye-light and a levitation emitter underneath (the
## bright pixel at the bottom middle: beams start there).

const SIZE := Vector2i(13, 12)
enum Frame { OPEN, BLINK }
const EMITTER := Vector2(6.5, 12.0)      # where a beam leaves, from the frame's top-left

# '#' line colour, 'o' bright, 'd' dim, '.' clear, ' ' the body's fill (background colour)
const POD: Array = [
	[
		"....#####....",
		"..##     ##..",
		".#         #.",
		".#  ooooo  #.",
		"##  ooooo  ##",
		"##  ooooo  ##",
		".#         #.",
		".#         #.",
		"..##     ##..",
		"....#####....",
		".....#o#.....",
		"......o......",
	],
	[
		"....#####....",
		"..##     ##..",
		".#         #.",
		".#         #.",
		"##  ooooo  ##",
		"##  ddddd  ##",
		".#         #.",
		".#         #.",
		"..##     ##..",
		"....#####....",
		".....#o#.....",
		"......o......",
	],
]


static func image(line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	return CreatureBuilder.sheet(POD, line, bright, dim, bg)
