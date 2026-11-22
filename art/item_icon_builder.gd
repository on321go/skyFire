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
	# Ship modules (Item.SHIP_TYPES): the same picture size, in a frame with cut corners.
	&"engine": [     # an engine bell with its flame
		"...####...",
		"...####...",
		"..######..",
		"..#....#..",
		".##....##.",
		".#......#.",
		"##########",
		"...#..#...",
		"....##....",
		"....##....",
	],
	&"tank": [       # a banded drum
		"..######..",
		".#......#.",
		".########.",
		".#......#.",
		".#......#.",
		".########.",
		".#......#.",
		".#......#.",
		".########.",
		"..######..",
	],
	&"gyro": [       # a ring round its hub
		"....##....",
		"..######..",
		".##....##.",
		".#..##..#.",
		"##.####.##",
		"##.####.##",
		".#..##..#.",
		".##....##.",
		"..######..",
		"....##....",
	],
}
const SHIP_CUT := 5            # a ship module's frame has its corners cut this deep: a plate, not a rounded square


## The icon. `frame` is the rarity's colour, `ink` the pictogram's, `bg` fills the inside so
## the icon reads over anything.
static func build_image(type: StringName, frame: Color, ink: Color, bg: Color) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var last := SIZE - 1
	for y in SIZE:
		for x in SIZE:
			var edge_x := mini(x, last - x)
			var edge_y := mini(y, last - y)
			var cut := SHIP_CUT if Item.SHIP_TYPES.has(type) else 2
			if edge_x + edge_y < cut:
				continue                                   # the corner: left clear
			var border := edge_x == 0 or edge_y == 0 or edge_x + edge_y == cut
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
	&"gel": [        # a drop with a shine on it
		"..#...",
		".###..",
		".#o##.",
		"#####.",
		"#####.",
		".###..",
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


# The same four as they lie on the ground: bigger, and outlined in the bright colour so
# they stand out from the dim debris a broken tile throws (the playtest of 2026-11-19: the
# kids took them for drilling rubbish and did not know they could be picked up).
# Redrawn 2026-11-21 after the next playtest: the ore was a round bright-blue ball and the
# ice a hollow white oval, and the kids took each for the other ("the number of ore only
# went up after grabbing what looked like ice crystals"). Now the ore is a dark rock and
# the ice the blue shard, and **the pack's line on the HUD, the hub and the "+1" all use
# these same pictures** (ArtProvider.resource_icon), so what is picked up is what is counted.
const RESOURCE_PICKUP_SIZE := 10
const RESOURCE_PICKUPS: Dictionary[StringName, PackedStringArray] = {
	&"ore": [        # a dark lump of rock with a few specks of ore in it: what its tile looks like, not a shiny ball
		"..oooo....",
		".o....oo..",
		"o..#....o.",
		"o.....#..o",
		"o.#......o",
		".o....#.o.",
		".o.#....o.",
		"..oo...o..",
		"....ooo...",
		"..........",
	],
	&"ice": [        # a solid blue shard with a white streak: ice is the blue one
		"....oo....",
		"...o##o...",
		"..o#o##o..",
		"..o#o##o..",
		".o##o###o.",
		".o#o####o.",
		"..o#o##o..",
		"..o####o..",
		"...o##o...",
		"....oo....",
	],
	&"crystal": [    # a cut gem, all bright
		"....oo....",
		"...oooo...",
		"..oo#ooo..",
		".oo#ooooo.",
		"oo#ooooooo",
		".oooooo#o.",
		"..oooo#o..",
		"...oo#o...",
		"....oo....",
		"..........",
	],
	&"gel": [        # a fat drop
		"....o.....",
		"...o#o....",
		"...o#o....",
		"..o###o...",
		".o#o###o..",
		".o#o###o..",
		".o#####o..",
		".o#####o..",
		"..o###o...",
		"...ooo....",
	],
}


## A resource as it lies on the ground, RESOURCE_PICKUP_SIZE square, on a dark fill so the
## ground's dots do not show through it.
static func resource_pickup_image(kind: StringName, line: Color, bright: Color, bg: Color) -> Image:
	var img := Image.create_empty(RESOURCE_PICKUP_SIZE, RESOURCE_PICKUP_SIZE, false, Image.FORMAT_RGBA8)
	var rows: PackedStringArray = RESOURCE_PICKUPS.get(kind, PackedStringArray())
	for y in rows.size():
		var first := rows[y].find("o")
		var last := rows[y].rfind("o")
		for x in rows[y].length():
			if rows[y][x] == "#":
				img.set_pixel(x, y, line)
			elif rows[y][x] == "o":
				img.set_pixel(x, y, bright)
			elif first >= 0 and x > first and x < last:
				img.set_pixel(x, y, bg)
	return img


## A resource's picture, RESOURCE_SIZE square.
static func resource_image(kind: StringName, line: Color, bright: Color) -> Image:
	var img := Image.create_empty(RESOURCE_SIZE, RESOURCE_SIZE, false, Image.FORMAT_RGBA8)
	var rows: PackedStringArray = RESOURCES.get(kind, PackedStringArray())
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				img.set_pixel(x, y, line if rows[y][x] == "#" else bright)
	return img


## The pips for a rarity, left to right, PIPS_W x PIP. Clear where there is no pip.
static func pips_image(rarity: int, c: Color) -> Image:
	var img := Image.create_empty(PIPS_W, PIP, false, Image.FORMAT_RGBA8)
	for i in Rarity.pips(rarity):
		img.fill_rect(Rect2i(i * (PIP + 1), 0, PIP, PIP), c)
	return img
