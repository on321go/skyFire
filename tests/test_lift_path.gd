extends "res://tests/suite.gd"
## Milestone 4, step 10: the shaft a lifted part needs.

const TOP := -30                         # nothing but sky above this row

var _ground: Dictionary[Vector2i, bool] = {}


func _solid(cell: Vector2i) -> bool:
	return _ground.has(cell)


## Ground everywhere from row `from` down to `to`, between two columns, less any holes.
func _fill(x0: int, x1: int, from: int, to: int) -> void:
	for y in range(from, to + 1):
		for x in range(x0, x1 + 1):
			_ground[Vector2i(x, y)] = true


func _dig(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_ground.erase(Vector2i(x, y))


## A whole ship's crate (docs/tech-spec-ships.md section 4): two tiles wide, in the middle of where the ship lies.
func test_a_whole_ships_crate() -> void:
	eq(LiftPath.CRATE_TILES, Vector2i(2, 1), "a crate's shaft is two tiles wide")
	var heavy := LiftPath.crate_rect(Vector2i(100, 40), Vector2i(14, 24))      # the Heavy, standing
	eq(heavy, Rect2i(106, 51, 2, 1), "in the middle of the Heavy as it stands")
	var lying := LiftPath.crate_rect(Vector2i(100, 40), Vector2i(24, 14))      # and on its side
	eq(lying, Rect2i(111, 46, 2, 1), "and as it lies on its side")
	check(Rect2i(Vector2i(100, 40), Vector2i(12, 4)).encloses(LiftPath.crate_rect(Vector2i(100, 40), Vector2i(12, 4))), "inside even the Interceptor")
	# its shaft is its own width whatever the ship's: 2 tiles, where the ship's own would be 14
	eq(LiftPath.carry(Vector2i(14, 24))["size"].x, 14, "carried whole, the Heavy would need a shaft 14 tiles wide")
	var solid := func(cell: Vector2i) -> bool: return cell.y < 30 and cell.y >= 20          # a roof of ground from row 20 to 29
	var in_way := LiftPath.blocked(LiftPath.risen(heavy, 20), 4, solid)                      # the crate just under the roof (row 31)
	var columns := {}
	for cell in in_way:
		columns[cell.x] = true
	eq(columns.size(), 2, "what is lit over the rising crate is two tiles wide")
	var t := Tunables.new()
	eq(t.whole_repair_cost(&"interceptor"), {&"ore": 30, &"ice": 10} as Dictionary[StringName, int], "the Interceptor is mended for the pod's price")
	eq(t.whole_repair_cost(&"pod"), {&"ore": t.repair_pod_ore, &"ice": t.repair_pod_ice} as Dictionary[StringName, int], "the pod's is what it was")
	eq(t.whole_repair_cost(&"rocket"), {&"ore": 110, &"ice": 30} as Dictionary[StringName, int], "the Rocket costs more")
	check(t.whole_repair_cost(&"delta").is_empty(), "a part that is not a whole ship is not mended where it lies")


func test_carried_at_its_narrowest() -> void:
	eq(LiftPath.carry(Vector2i(12, 2)), {"size": Vector2i(2, 12), "turns": 1}, "the engines go up on end")
	eq(LiftPath.carry(Vector2i(2, 12)), {"size": Vector2i(2, 12), "turns": 0}, "and are left alone if they already lie that way")
	eq(LiftPath.carry(Vector2i(4, 4)), {"size": Vector2i(4, 4), "turns": 0}, "the cargo is square")
	eq(LiftPath.carry(Vector2i(12, 4)), {"size": Vector2i(4, 12), "turns": 1}, "the nose goes up on its side")
	for spec in ShipSpecs.anvil_sections():
		var size: Vector2i = ShipSpecs.footprint(spec)["size"]
		var c: Vector2i = LiftPath.carry(size)["size"]
		check(c.x <= c.y and c.x == mini(size.x, size.y), "%s is carried %d wide" % [spec["id"], c.x])


func test_start_rect() -> void:
	# the engines lying flat, 12 x 2 at (100, 50): rows 50 and 51
	var r := LiftPath.start_rect(Vector2i(100, 50), Vector2i(12, 2))
	eq(r, Rect2i(105, 40, 2, 12), "stood on end in the middle, its foot on the bottom row")
	eq(LiftPath.start_rect(Vector2i(100, 50), Vector2i(4, 4)), Rect2i(100, 50, 4, 4), "a square part stands where it lies")
	eq(LiftPath.risen(r, 3), Rect2i(105, 37, 2, 12), "risen three tiles")


func test_blocked_while_it_cannot_stand() -> void:
	_ground.clear()
	_fill(90, 120, 0, 60)                            # ground from the surface (row 0) down
	_dig(Rect2i(99, 49, 14, 4))                      # dug out round the engines; their own tiles count as open
	var r := LiftPath.start_rect(Vector2i(100, 50), Vector2i(12, 2))
	check(not LiftPath.fits(r, _solid), "it cannot stand yet: ground where its top would be")
	var cells := LiftPath.blocked(r, 4, _solid)
	eq(cells.size(), 2 * (9 + 4), "two columns: nine rows inside where it stands, four over it")
	eq(cells[0], Vector2i(105, 48), "lowest first")
	for c in cells:
		check(c.x == 105 or c.x == 106, "only its own two columns")
	eq(LiftPath.may_rise(r, 1, 4, TOP, _solid), 0, "and it goes nowhere")


func test_rises_as_the_shaft_opens() -> void:
	_ground.clear()
	_fill(90, 120, 0, 60)
	_dig(Rect2i(99, 49, 14, 4))
	var r := LiftPath.start_rect(Vector2i(100, 50), Vector2i(12, 2))
	_dig(r)
	check(LiftPath.fits(r, _solid), "dug: it stands")
	eq(LiftPath.blocked(r, 4, _solid).size(), 8, "the four rows over it are lit")
	eq(LiftPath.may_rise(r, 1, 4, TOP, _solid), 0, "a roof right over it: it waits")
	_dig(Rect2i(105, 37, 2, 3))                      # three rows opened over it
	eq(LiftPath.room(r, 10, TOP, _solid), 3, "three rows of room")
	eq(LiftPath.may_rise(r, 1, 4, TOP, _solid), 2, "it rises two and keeps one clear under the roof")
	_dig(Rect2i(105, 37, 1, 40 - 37))                # no change
	_ground[Vector2i(106, 38)] = true                # a tile left in one column
	eq(LiftPath.room(r, 10, TOP, _solid), 1, "one tile left in one column stops the whole width")
	check(not LiftPath.open_sky(r, TOP, _solid), "not out")


func test_out_into_the_sky() -> void:
	_ground.clear()
	_fill(90, 120, 0, 60)
	var r := LiftPath.start_rect(Vector2i(100, 50), Vector2i(12, 2))
	_dig(Rect2i(105, 0, 2, 52))                      # the whole shaft
	check(LiftPath.open_sky(r, TOP, _solid), "open sky over it")
	eq(LiftPath.may_rise(r, 1, 4, TOP, _solid), 4, "it rises freely, no roof to keep clear of")
	eq(LiftPath.blocked(r, 4, _solid).size(), 0, "nothing to light")
	var high := LiftPath.risen(r, 70)                # well above the ground and above TOP
	check(LiftPath.open_sky(high, TOP, _solid), "still open above the top of the world")
	eq(LiftPath.room(high, 5, TOP, _solid), 5, "and room is not asked of rows that are only sky")


## A cave or an overhang part of the way up is simply open rows: it rises through, and
## waits again under the cave's roof.
func test_through_a_cave() -> void:
	_ground.clear()
	_fill(90, 120, 0, 60)
	_dig(Rect2i(95, 30, 20, 8))                      # a cave, rows 30 to 37
	var r := Rect2i(105, 38, 2, 12)                  # the part just under the cave's floor line
	_dig(r)
	eq(LiftPath.room(r, 20, TOP, _solid), 8, "the cave is room")
	eq(LiftPath.may_rise(r, 1, 20, TOP, _solid), 7, "up to one under its roof")
	var cells := LiftPath.blocked(LiftPath.risen(r, 7), 4, _solid)
	eq(cells.size(), 6, "then the roof is lit: three of the four rows looked at, the fourth being the row kept clear")
	eq(cells[0].y, 29, "starting at its lowest row")
