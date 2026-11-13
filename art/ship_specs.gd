class_name ShipSpecs
## Hull specs the game itself uses (HullBuilder format). The rest of the fleet still lives in
## tools/ship_concepts.gd as concepts; specs move here as ships go into the game.


## D ANVIL: the fat capsule with delta fins. The player's crashed ship (Joey, 2026-11-13).
static func anvil() -> Dictionary:
	return {"name": "D ANVIL", "rows": [".1AA2.", "1####2", "#S##W#", "#SD#CC", "LE#EEL"],
		"shapes": [ShipParts.place(ShipParts.DELTA, Vector2(0.0, 1.9)), ShipParts.place(ShipParts.DELTA, Vector2(6.0, 1.9), 1.0, 0, true)],
		"features": [{"type": "window", "poly": [2.35, 0.55, 3.65, 0.55, 4.05, 1.45, 1.95, 1.45]}]}
