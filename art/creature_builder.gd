class_name CreatureBuilder
## Creatures drawn in code: the Zapper, the Strider and the Roller (below). The Zapper
## (tech spec M3 section 8) is a small cave floater, 13 x 13 a frame: drifting (two frames, its tendrils swaying), coming for you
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


# The Strider (Joey's): a blob of slime lying on the floor, its legs poking up out of it,
# arching over and planting ahead to drag it along. Drawn facing right, 28 x 10 a frame:
# reaching, dragging, and a puddle with its legs folded in (stunned).
const STRIDER_SIZE := Vector2i(28, 10)
const STRIDER_BODY_X := 11            # the column of the blob's middle, which stands on the creature's position
enum StriderFrame { REACH, DRAG, PUDDLE }
const STRIDER: Array = [
	[
		".....#............#.........",
		"....#.#..........#.#........",
		"...#...#...#....#...#.......",
		"..#.....#.#.#..#.....#......",
		".#.......#####.#......#.....",
		".#.....##     ##.......#....",
		"#.....#  o  o   #.......#...",
		"#....#           #.......#..",
		"#....#    ddd    #........#.",
		"#....#############.........#",
	],
	[
		"..........#....#............",
		".........#.#..#.#...........",
		"........#...##...#..........",
		".......#....##....#.........",
		"......#..########..#........",
		".....#.##        ##.#.......",
		".....##    o  o    ##.......",
		".....#              #.......",
		".....#      ddd     #.......",
		".....################.......",
	],
	[
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"............................",
		"........dd....dd............",
		".....dddddddddddddd.........",
		"...dd    d    d    dd.......",
		"..dddddddddddddddddddd......",
	],
]

# The Roller (Joey's): an armoured roly-poly. 16 x 10 a frame, facing left as drawn:
# walking (two frames), rolled up (two frames, turning), and on its back.
const ROLLER_SIZE := Vector2i(16, 10)
enum RollerFrame { WALK_A, WALK_B, BALL_A, BALL_B, BACK }
const ROLLER: Array = [
	[
		"................",
		"................",
		"................",
		"....########....",
		"..##  #  #  ##..",
		".# o  #  #  # #.",
		"#  o  #  #  #  #",
		"#     #  #  #  #",
		".##############.",
		"..#.#.#.#.#.#...",
	],
	[
		"................",
		"................",
		"................",
		"....########....",
		"..##  #  #  ##..",
		".# o  #  #  # #.",
		"#  o  #  #  #  #",
		"#     #  #  #  #",
		".##############.",
		"...#.#.#.#.#.#..",
	],
	[
		"......####......",
		"....##    ##....",
		"....#  ##  #....",
		"...#  #  #  #...",
		"...# #  o # #...",
		"...# #    # #...",
		"...#  ####  #...",
		"....#      #....",
		"....##    ##....",
		"......####......",
	],
	[
		"......####......",
		"....##    ##....",
		"....#  ##  #....",
		"...#  #  #  #...",
		"...# #    # #...",
		"...# # o  # #...",
		"...#  ####  #...",
		"....#      #....",
		"....##    ##....",
		"......####......",
	],
	[
		"................",
		"................",
		"................",
		"..#.#.#.#.#.#...",
		".##############.",
		"#     #  #  #  #",
		"#  o  #  #  #  #",
		".# o  #  #  # #.",
		"..##  #  #  ##..",
		"....########....",
	],
]


## The frames of one creature side by side, each as wide and tall as the first frame's rows.
static func sheet(frames: Array, line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	var h: int = (frames[0] as Array).size()
	var w: int = ((frames[0] as Array)[0] as String).length()
	var img := Image.create_empty(w * frames.size(), h, false, Image.FORMAT_RGBA8)
	for f in frames.size():
		for y in h:
			var row: String = frames[f][y]
			for x in w:
				match row[x]:
					"#":
						img.set_pixel(f * w + x, y, line)
					"o":
						img.set_pixel(f * w + x, y, bright)
					"d":
						img.set_pixel(f * w + x, y, dim.lightened(0.25))
					" ":
						img.set_pixel(f * w + x, y, bg)
	return img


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
