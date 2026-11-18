class_name CreatureBuilder
## Creatures drawn in code. One so far: the Zapper (tech spec M3 section 8), a small cave
## floater, 13 x 13 a frame: drifting (two frames, its tendrils swaying), coming for you
## (two frames, wide-eyed, a spark between its tendrils), stunned (curled up and dim, as it
## falls) and flat on the ground.

const SIZE := 13
enum Frame { DRIFT_A, DRIFT_B, CHASE_A, CHASE_B, STUNNED, FLAT }
const FRAMES := 6

# '#' line colour, 'o' bright, 'd' dim, '.' clear, ' ' the body's fill (background colour)
const ZAPPER: Array = [
	[
		"....#####....",
		"..##     ##..",
		".#         #.",
		"#   o   o   #",
		"#   o   o   #",
		"#           #",
		".#         #.",
		"..#########..",
		"..#..#.#..#..",
		"..#..#.#..#..",
		".#...#.#...#.",
		".#..#...#..#.",
		".....#.#.....",
	],
	[
		"....#####....",
		"..##     ##..",
		".#         #.",
		"#   o   o   #",
		"#   o   o   #",
		"#           #",
		".#         #.",
		"..#########..",
		"..#..#.#..#..",
		"..#..#.#..#..",
		"...#.#.#.#...",
		"...#..#..#...",
		"....#...#....",
	],
	[
		"....#####....",
		"..##     ##..",
		".#  oo oo  #.",
		"#   oo oo   #",
		"#   oo oo   #",
		"#           #",
		".#   ooo   #.",
		"..#########..",
		"..#..#.#..#..",
		"..#.o#.#o.#..",
		".#..o...o..#.",
		".#...ooo...#.",
		"......o......",
	],
	[
		"....#####....",
		"..##     ##..",
		".#  oo oo  #.",
		"#   oo oo   #",
		"#   oo oo   #",
		"#           #",
		".#   ooo   #.",
		"..#########..",
		"..#..#.#..#..",
		"..#o.#.#.o#..",
		"...#o...o#...",
		"...#.ooo.#...",
		"....#.o.#....",
	],
	[
		".............",
		".............",
		".............",
		"....ddddd....",
		"..dd     dd..",
		".d         d.",
		"d  dd   dd  d",
		"d           d",
		"d  d d d d  d",
		".d  d d d  d.",
		"..dd     dd..",
		"....ddddd....",
		".............",
	],
	[                # stunned and fallen: flat on the ground, eyes shut, tendrils splayed
		".............",
		".............",
		".............",
		".............",
		".............",
		".............",
		".............",
		".............",
		"...ddddddd...",
		".dd       dd.",
		"d  dd   dd  d",
		"d           d",
		"dd.d.d.d.d.dd",
	],
]


static func zapper_image(line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	var img := Image.create_empty(SIZE * FRAMES, SIZE, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		for y in SIZE:
			var row: String = ZAPPER[f][y]
			for x in SIZE:
				match row[x]:
					"#":
						img.set_pixel(f * SIZE + x, y, line)
					"o":
						img.set_pixel(f * SIZE + x, y, bright)
					"d":
						img.set_pixel(f * SIZE + x, y, dim.lightened(0.25))
					" ":
						img.set_pixel(f * SIZE + x, y, bg)
	return img
