class_name ShipParts
## The hull-section library: shapes lifted from the reference ships (D Anvil, E Bastion,
## F Ark), which set the standard for wings and noses. Each is a flat [x0, y0, ...] polygon
## in cell units, drawn pointing up with its attach point at the origin. place() scales,
## mirrors, turns and moves one onto a hull, for a HullBuilder spec's "shapes" or a window's "poly".

## F Ark's spire: the big nose. Attach at the centre of its base.
const SPIRE: Array = [-2.2, 0.4, -0.95, -5.8, -0.5, -6.0, 0.5, -6.0, 0.95, -5.8, 2.2, 0.4]
const SPIRE_COCKPIT: Array = [-0.45, -5.2, 0.45, -5.2, 0.75, -4.35, -0.75, -4.35]
const SPIRE_SLITS: Array[Array] = [
	[-0.95, -3.4, -0.55, -3.4, -0.75, -2.0, -1.2, -2.0],
	[0.55, -3.5, 0.95, -3.5, 1.15, -2.7, 0.75, -2.7],
	[0.85, -2.4, 1.25, -2.4, 1.4, -1.85, 1.0, -1.85]]
## E Bastion's tower (the left one of the pair). Attach at its base.
const TOWER: Array = [-1.0, 0.0, 0.5, -5.2, 1.3, -5.2, 1.3, -2.4, 0.95, -2.2, 0.95, -0.95, -0.3, 0.0]
## The fork: E Bastion's two towers as one part, with the notch between them. Pointed
## forward it is a pair of mandibles. Attach at the centre of the base.
const FORK_SPREAD := 1.5       # each tower's attach point, left and right of centre


## Two polygons (the fork is two prongs), placed like any other part.
static func fork(at: Vector2, scale: float = 1.0, quarter_turns: int = 0) -> Array[Array]:
	var left: Array = []
	var right: Array = []
	for i in range(0, TOWER.size() - 1, 2):
		left.append(float(TOWER[i]) - FORK_SPREAD)
		left.append(TOWER[i + 1])
		right.append(-(float(TOWER[i]) - FORK_SPREAD))
		right.append(TOWER[i + 1])
	return [place(left, at, scale, quarter_turns), place(right, at, scale, quarter_turns)]


## D Anvil's delta fin (left side). Attach at its top, on the hull wall.
const DELTA: Array = [0.1, 0.0, -1.35, 2.9, 0.1, 2.9]
## F Ark's horn (left shoulder). Attach at its outer bottom corner.
const HORN: Array = [0.05, 0.0, 0.05, -2.7, 0.9, -2.7, 1.9, -0.3]
## Swept wing, root along the hull roof. Attach at the rear of the root.
const WING: Array = [0.3, 0.05, -0.6, -1.9, 0.5, -1.9, 3.6, 0.05]
## Roof tab (B Mule).
const TAB: Array = [-0.9, 0.05, -0.7, -0.45, 0.7, -0.45, 0.9, 0.05]
## Belly pod (H Longhaul). Attach at the centre of its top.
const POD: Array = [-2.1, -0.1, -1.6, 0.45, 1.6, 0.45, 2.1, -0.1]
## Nose cone pointing right (A Dart), for a hull two cells tall. Attach at the hull's front centre.
const CONE: Array = [-0.4, -0.98, 1.9, -0.5, 2.35, -0.2, 2.35, 0.2, 1.9, 0.5, -0.4, 0.98]
## Blunt nose pointing right (H Longhaul), for a hull three cells tall.
const BLUNT: Array = [-0.5, -1.5, 0.4, -1.5, 1.85, -0.7, 2.0, -0.5, 2.0, 0.55, 1.85, 0.75, 0.4, 1.5, -0.5, 1.5]


## Every part can be mirrored left-right (`flip_x`) and top-bottom (`flip_y`), so a player can
## build symmetrical ships: the same wing above and below, the same fin on both sides.
## `quarter_turns` are clockwise: 1 turns an up-pointing part to point right. Flips are
## applied to the part as drawn (pointing up), before the turn.
static func place(part: Array, at: Vector2, scale: float = 1.0, quarter_turns: int = 0, flip_x: bool = false, flip_y: bool = false) -> Array:
	var out: Array = []
	for i in range(0, part.size() - 1, 2):
		var p := Vector2(part[i], part[i + 1])
		if flip_x:
			p.x = -p.x
		if flip_y:
			p.y = -p.y
		p *= scale
		for k in quarter_turns:
			p = Vector2(-p.y, p.x)
		p += at
		out.append(p.x)
		out.append(p.y)
	return out


## The spire's cockpit and slit windows, placed to match a spire placed the same way.
static func spire_windows(at: Vector2, scale: float = 1.0, quarter_turns: int = 0, slits: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"type": "window", "poly": place(SPIRE_COCKPIT, at, scale, quarter_turns)}]
	if slits:
		for s in SPIRE_SLITS:
			out.append({"type": "window", "poly": place(s, at, scale, quarter_turns)})
	return out
