class_name ItemIconBuilder
## Draws a component's icon (tech spec M3 section 6, design bible section 13): a rounded
## square in the rarity's colour with the slot's pictogram inside, and the row of pips that
## goes under it. Rarity is the border and the pips; the pictogram is the same in every colour.

const SIZE := 18               # the icon is SIZE x SIZE
const PIP := 2                 # a pip is PIP x PIP, one pixel apart
const PIPS_W := Rarity.COUNT * (PIP + 1) - 1

# 10 x 10 pictograms, drawn at (4, 4) inside the frame.
const PICTOGRAMS: Dictionary[StringName, PackedStringArray] = {
	&"laser": [      # a bolt
		"......##..",
		".....##...",
		"....##....",
		"...##.....",
		"..#######.",
		".....##...",
		"....##....",
		"...##.....",
		"..##......",
		".##.......",
	],
	&"jetpack": [    # a flame
		"....#.....",
		"....##....",
		"...###....",
		"...####...",
		"..##.###..",
		".###..###.",
		".##....##.",
		".##....##.",
		"..##..##..",
		"...####...",
	],
	&"boots": [      # a boot
		"..####....",
		"..####....",
		"..####....",
		"..####....",
		"..####....",
		"..#####...",
		"..#######.",
		".#########",
		"..........",
		".#########",
	],
	&"battery": [    # a cell with three bars of charge
		"...####...",
		".########.",
		".#......#.",
		".#.####.#.",
		".#......#.",
		".#.####.#.",
		".#......#.",
		".#.####.#.",
		".#......#.",
		".########.",
	],
	&"shield": [
		".########.",
		".#......#.",
		".#..##..#.",
		".#..##..#.",
		".#......#.",
		".#......#.",
		"..#....#..",
		"..#....#..",
		"...#..#...",
		"....##....",
	],
	&"scanner": [    # waves leaving a point
		"..######..",
		".#......#.",
		"#..####..#",
		"..#....#..",
		".#..##..#.",
		"...#..#...",
		"..........",
		"....##....",
		"....##....",
		"..........",
	],
	&"pack": [       # a bag with a pocket
		"...####...",
		"..#....#..",
		".########.",
		".#......#.",
		".#.####.#.",
		".#.#..#.#.",
		".#.####.#.",
		".#......#.",
		".#......#.",
		".########.",
	],
}


## The icon. `frame` is the rarity's colour, `ink` the pictogram's, `bg` fills the inside so
## the icon reads over anything.
static func build_image(type: StringName, frame: Color, ink: Color, bg: Color) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var last := SIZE - 1
	for y in SIZE:
		for x in SIZE:
			var edge_x := mini(x, last - x)
			var edge_y := mini(y, last - y)
			if edge_x + edge_y < 2:
				continue                                   # the rounded corner: left clear
			var border := edge_x == 0 or edge_y == 0 or edge_x + edge_y == 2
			img.set_pixel(x, y, frame if border else bg)
	var rows: PackedStringArray = PICTOGRAMS.get(type, PackedStringArray())
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				img.set_pixel(4 + x, 4 + y, ink)
	return img


# Resource pickups, as they lie on the ground and as the HUD shows them.
# '#' is the line colour, 'o' the bright one.
const RESOURCE_SIZE := 6
const RESOURCES: Dictionary[StringName, PackedStringArray] = {
	&"ore": [        # a lump with a glint
		".###..",
		"####o.",
		"#o####",
		"######",
		".####.",
		"......",
	],
	&"ice": [        # a hollow shard
		"..#...",
		".#o#..",
		"#o..#.",
		"#...#.",
		".#.#..",
		"..#...",
	],
	&"crystal": [    # a bright gem
		".oo...",
		"oooo..",
		"o#oo..",
		"oo#o..",
		".oo...",
		"..o...",
	],
}


## A resource's picture, RESOURCE_SIZE square.
static func resource_image(kind: StringName, line: Color, bright: Color) -> Image:
	var img := Image.create_empty(RESOURCE_SIZE, RESOURCE_SIZE, false, Image.FORMAT_RGBA8)
	var rows: PackedStringArray = RESOURCES.get(kind, PackedStringArray())
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				img.set_pixel(x, y, line if rows[y][x] == "#" else bright)
	return img


# A component lying on the ground: a small box in its rarity's colour with a bright middle.
const PICKUP_SIZE := 8


static func pickup_image(frame: Color, ink: Color, bg: Color) -> Image:
	var img := Image.create_empty(PICKUP_SIZE, PICKUP_SIZE, false, Image.FORMAT_RGBA8)
	var last := PICKUP_SIZE - 1
	for y in PICKUP_SIZE:
		for x in PICKUP_SIZE:
			var edge_x := mini(x, last - x)
			var edge_y := mini(y, last - y)
			if edge_x + edge_y == 0:
				continue
			img.set_pixel(x, y, frame if edge_x == 0 or edge_y == 0 else bg)
	img.fill_rect(Rect2i(3, 3, 2, 2), ink)
	return img


## The pips for a rarity, left to right, PIPS_W x PIP. Clear where there is no pip.
static func pips_image(rarity: int, c: Color) -> Image:
	var img := Image.create_empty(PIPS_W, PIP, false, Image.FORMAT_RGBA8)
	for i in Rarity.pips(rarity):
		img.fill_rect(Rect2i(i * (PIP + 1), 0, PIP, PIP), c)
	return img
