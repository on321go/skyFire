class_name FabricatorBuilder
## The fabricator the drones set down beside the base (Joey, 2026-11-20; tech spec M4D
## section 3), drawn in code: 48 x 32, three tiles by two. A squat machine with a hopper
## on top that the crates go into, a blueprint screen, a socket for each crate it holds
## (lit by whoever draws it: SOCKETS), vents and two feet.

const SIZE := Vector2i(48, 32)
const HOPPER := Vector2(24.0, 3.0)            # where a crate goes in, from the picture's top-left
const SOCKETS: Array[Vector2i] = [Vector2i(28, 12), Vector2i(34, 12), Vector2i(40, 12), Vector2i(28, 18), Vector2i(34, 18), Vector2i(40, 18)]     # top-left of each 4 x 4 socket
const SOCKET_PX := 4
const FEET: Array[int] = [7, 40]              # the middle of each foot, x


static func image(line: Color, bright: Color, dim: Color, bg: Color) -> Image:
	var img := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	# the hopper: a funnel, wide at the top
	for y in range(2, 9):
		var half := 10 - (y - 2)
		img.fill_rect(Rect2i(24 - half, y, half * 2, 1), bg)
		img.set_pixel(24 - half, y, line)
		img.set_pixel(24 + half - 1, y, line)
	img.fill_rect(Rect2i(13, 1, 22, 1), line)
	img.fill_rect(Rect2i(17, 3, 14, 1), dim)                  # its dark mouth
	# a mast with a light
	img.fill_rect(Rect2i(42, 3, 1, 6), line)
	img.fill_rect(Rect2i(41, 1, 3, 2), bright)
	# the body, a thick outline as the hulls have
	img.fill_rect(Rect2i(1, 8, 46, 21), line)
	img.fill_rect(Rect2i(3, 10, 42, 17), bg)
	# the blueprint screen: a dim panel with a grid of dots and a bright corner mark
	img.fill_rect(Rect2i(5, 12, 20, 13), line)
	img.fill_rect(Rect2i(6, 13, 18, 11), dim.darkened(0.35))
	for y in range(15, 23, 3):
		for x in range(8, 23, 3):
			img.set_pixel(x, y, line)
	img.fill_rect(Rect2i(7, 14, 3, 1), bright)
	img.fill_rect(Rect2i(7, 14, 1, 3), bright)
	# the sockets, empty
	for s in SOCKETS:
		img.fill_rect(Rect2i(s, Vector2i(SOCKET_PX, SOCKET_PX)), line)
		img.fill_rect(Rect2i(s + Vector2i(1, 1), Vector2i(SOCKET_PX - 2, SOCKET_PX - 2)), bg)
	# a vent under them
	img.fill_rect(Rect2i(28, 24, 16, 1), dim.lightened(0.25))
	# feet
	for x in FEET:
		img.fill_rect(Rect2i(x - 3, 29, 6, 3), line)
		img.fill_rect(Rect2i(x - 2, 29, 4, 2), bg)
	return img
