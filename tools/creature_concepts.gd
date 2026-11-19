extends SceneTree
## Concept sheet: more hostile life forms for the caves, beside the Zapper that is in the
## game (Joey, 2026-11-18: "a couple more hostile life forms. Ones that are a little more
## weird. Like slime with spidery legs that drag it around. Or a weird [roly-poly] like
## creature"). Drawings only: none of these is built.
##   godot --headless --path . -s res://tools/creature_concepts.gd
## Writes debug_out/creature_concepts.png. The astronaut is the game's, for scale.

const Concepts := preload("res://tools/ship_concepts.gd")       # for its 3 x 5 label font

const SCALE := 6
const COL := 78
const PER_ROW := 3
const TOP := 12
const GROUND := 52

# '#' line colour, 'o' bright, 'd' dim, 'p' purple (a rarity colour), ' ' body fill, '.' clear
const SHEET: Array = [
	["ZAPPER", "IN THE GAME", [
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
	], 16],
	["STRIDER", "REACHING", [                    # the blob lies on the floor; its legs poke out of it, arch over and plant ahead
		".....#............#.........",
		"....#.#..........#.#........",
		"...#...#...#....#...#.......",
		"..#.....#.#.#..#.....#......",
		".#.......#####.#......#.....",
		".#.....##     ##.......#....",
		"#.....#  o  o   #.......#...",
		"#....#           #.......#..",
		"#....#    ddd    #........#.",
		"ddddd#############.........#",
	], 0],
	["STRIDER", "DRAGGING ITSELF", [             # the legs pull, and the blob slides up to where they stand
		"..........#....#............",
		".........#.#..#.#...........",
		"........#...##...#..........",
		".......#....##....#.........",
		"......#..########..#........",
		".....#.##        ##.#.......",
		".....##    o  o    ##.......",
		".....#              #.......",
		".....#      ddd     #.......",
		"ddddd################.......",
	], 0],
	["ROLLER", "WALKING", [
		"....########....",
		"..##  #  #  ##..",
		".# o  #  #  # #.",
		"#  o  #  #  #  #",
		"#     #  #  #  #",
		".##############.",
		"..#.#.#.#.#.#...",
	], 0],
	["ROLLER", "ROLLED UP", [
		"...####...",
		".##    ##.",
		".#  ##  #.",
		"#  #  #  #",
		"# #  o # #",
		"# #    # #",
		"#  ####  #",
		".#      #.",
		".##    ##.",
		"...####...",
	], 0],
	["LURE", "A FALSE GLINT", [
		".......p........",
		"......ppp.......",
		".......p........",
		".......#........",
		".....######.....",
		"...##      ##...",
		"..#  o    o  #..",
		".#            #.",
		".# #o#o#o#o#  #.",
		".#            #.",
		".# #o#o#o#o#  #.",
		"..#          #..",
		"...##########...",
	], 0],
	["BURROWER", "OUT OF THE DIRT", [
		".....####.......",
		"....#o  o#......",
		"...#  ##  #.....",
		"...# #oo# #.....",
		"...#  ##  #.....",
		"....#    #......",
		"....######......",
		"....#    #......",
		"....######......",
		"....#    #......",
		"dddd######dddddd",
	], 0],
	["CLINGER", "FROM THE ROOF", [
		".#....#.",
		".#....#.",
		".######.",
		"#      #",
		"#  oo  #",
		"#  oo  #",
		"#      #",
		".#    #.",
		"..#  #..",
		"...##...",
	], 26],
	["MAGPIE", "TAKES AND RUNS", [
		"....##....",
		"...#oo#...",
		".########.",
		"#  o  o  #",
		".########.",
		".#.#..#.#.",
	], 0],
]


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var sheet := Image.create_empty(COL * PER_ROW + 8, (GROUND + 22) * 3 + 4, false, Image.FORMAT_RGBA8)
	sheet.fill(t.color_bg)
	var man := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg)
	var label := t.color_dim.lightened(0.3)
	for i in SHEET.size():
		var entry: Array = SHEET[i]
		var rows: Array = entry[2]
		var origin := Vector2i(6 + (i % PER_ROW) * COL, TOP + (i / PER_ROW) * (GROUND + 22))
		var ground := origin.y + GROUND - TOP
		for gx in range(origin.x, origin.x + COL - 8, 2):
			sheet.set_pixel(gx, ground, t.color_dim)
		sheet.blend_rect(man, Rect2i(0, 0, 16, 22), Vector2i(origin.x, ground - 22))
		var w: int = (rows[0] as String).length()
		var at := Vector2i(origin.x + 24, ground - rows.size() - int(entry[3]))
		for y in rows.size():
			var row: String = rows[y]
			for x in w:
				var c := Color(0, 0, 0, 0)
				match row[x]:
					"#":
						c = t.color_line
					"o":
						c = t.color_astronaut
					"d":
						c = t.color_dim.lightened(0.25)
					"p":
						c = t.color_epic
					" ":
						c = t.color_bg
				if c.a > 0.0:
					sheet.set_pixel(at.x + x, at.y + y, c)
		_text(sheet, Vector2i(origin.x, ground + 5), entry[0], t.color_line)
		_text(sheet, Vector2i(origin.x, ground + 12), entry[1], label)
	sheet.resize(sheet.get_width() * SCALE, sheet.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	sheet.save_png("res://debug_out/creature_concepts.png")
	print("debug_out/creature_concepts.png  ", sheet.get_size())
	quit()


func _text(img: Image, at: Vector2i, text: String, c: Color) -> void:
	var x := at.x
	for ch in text:
		if Concepts.FONT.has(ch):
			var rows: Array = Concepts.FONT[ch]
			for ry in 5:
				for rx in 3:
					if int(rows[ry]) & (4 >> rx) and x + rx < img.get_width():
						img.set_pixel(x + rx, at.y + ry, c)
		x += 4
