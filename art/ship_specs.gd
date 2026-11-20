class_name ShipSpecs
## Hull specs the game itself uses (HullBuilder format). The rest of the fleet still lives in
## tools/ship_concepts.gd as concepts; specs move here as ships go into the game.


## D ANVIL: the fat capsule with delta fins. The player's crashed ship (Joey, 2026-11-13).
static func anvil() -> Dictionary:
	return {"name": "D ANVIL", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
		"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 1.9)), ShipParts.place(ShipParts.DELTA, Vector2(6.0, 1.9), 1.0, 0, true)],
		"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]}


## The crashed Anvil cut along cell seams into four hull sections (cut B, Joey 2026-11-13).
## The base stays at spawn; the nose, cargo and engines are buried (core/world/structures.gd).
## The right fin stays on the cabin wall it is welded to; the left fin goes with the cargo.
static func anvil_sections() -> Array[Dictionary]:
	return [
		{"id": &"base", "name": "BASE", "rows": ["##W#", "D#CC"],
			"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(4.0, 0.0), 1.0, 0, true)]},
		{"id": &"nose", "name": "NOSE", "rows": [".1AA2.", "1####2"],
			"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]},
		{"id": &"cargo", "name": "CARGO", "rows": ["#S", "#S"],
			"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 0.0))]},
		{"id": &"engines", "name": "ENGINES", "rows": ["LE#EEL"]}]


## Where each section's top-left hull cell is in the whole Anvil: its blueprint (tech spec
## M4D section 3). The sections' rows laid at these places give anvil()'s rows.
static func anvil_blueprint() -> Dictionary[StringName, Vector2i]:
	return {&"nose": Vector2i(0, 0), &"cargo": Vector2i(0, 2), &"base": Vector2i(2, 2), &"engines": Vector2i(0, 4)}


## The 16 px tiles a spec's core fills when it lies in the world: {"size": Vector2i (tiles),
## "solid": PackedByteArray (row-major, 1 = filled)}. A tile counts when the hull covers at
## least half of it, so a 45 degree wedge cell fills three of its four tiles. Fins, engine
## bells, legs and antennas ("shapes" and features) are drawn but never solid.
static func footprint(spec: Dictionary) -> Dictionary:
	var rows := PackedStringArray(spec["rows"])
	var per := HullBuilder.CELL / WorldCoords.TILE_PX          # tiles per cell side
	var size := Vector2i(rows[0].length(), rows.size()) * per
	var solid := PackedByteArray()
	solid.resize(size.x * size.y)
	for r in rows.size():
		for c in rows[r].length():
			var ch := rows[r][c]
			if ch == ".":
				continue
			for ty in per:
				for tx in per:
					var covered := 0
					for py in WorldCoords.TILE_PX:
						for px in WorldCoords.TILE_PX:
							if HullBuilder._in_cell(ch, tx * WorldCoords.TILE_PX + px, ty * WorldCoords.TILE_PX + py):
								covered += 1
					if covered * 2 >= WorldCoords.TILE_PX * WorldCoords.TILE_PX:
						solid[(r * per + ty) * size.x + c * per + tx] = 1
	return {"size": size, "solid": solid}
