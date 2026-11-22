class_name ShipCatalogue extends RefCounted
## Every whole ship there is to build, and how far the player has come with each
## (docs/tech-spec-ships.md section 5; Joey, 2026-11-21: "seeing all the blueprints
## available would push users to explore and find the ships they want to build ... grey so
## you couldn't construct them without finding them first"; and his "store of completed
## ship blueprints": a ship that is all here is laid out in one press).
## Pure: what the fabricator has and what has been found in the ground are handed in.

enum { NOT_FOUND, FOUND, HERE }

## The ships, in the order the page shows them: {"id", "name", "parts"}. `parts` are the
## kinds of part the ship is made of: the Anvil's four sections; for a ship that is one
## part (the pod, Joey's six), that part's kind.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": &"anvil", "name": "ANVIL", "parts": [&"base", &"nose", &"cargo", &"engines"] as Array[StringName]},
		{"id": &"pod", "name": "POD", "parts": [&"pod"] as Array[StringName]}]
	for spec in ShipSpecs.whole_ships():
		out.append({"id": spec["id"], "name": spec["name"], "parts": [spec["id"]] as Array[StringName]})
	return out


static func entry(id: StringName) -> Dictionary:
	for e in entries():
		if e["id"] == id:
			return e
	return {}


## The part among `have` that is of this kind: the kind's own id (an Anvil section, a
## ship handed out whole), or a part from a buried site of that kind ("pod.6"). None: &"".
static func part_for(kind: StringName, have: Array[StringName], library: Dictionary[StringName, Dictionary]) -> StringName:
	if have.has(kind) and library.has(kind):
		return kind
	for id in have:
		if library.has(id) and library[id].get("kind", &"") == kind:
			return id
	return &""


## How many of the ship's parts are among `have`.
static func parts_here(e: Dictionary, have: Array[StringName], library: Dictionary[StringName, Dictionary]) -> int:
	var n := 0
	for kind: StringName in e["parts"]:
		if part_for(kind, have, library) != &"":
			n += 1
	return n


## HERE: every part of it is in the fabricator (or on the blueprint, or in the standing
## ship: `have`). FOUND: some of it is here, or a part of it has been found in the ground
## (`found`: the kinds of the buried parts that have been seen or dug out). Else NOT_FOUND.
static func state(e: Dictionary, have: Array[StringName], found: Array[StringName], library: Dictionary[StringName, Dictionary]) -> int:
	var here := parts_here(e, have, library)
	if here == (e["parts"] as Array).size():
		return HERE
	if here > 0:
		return FOUND
	for kind: StringName in e["parts"]:
		if found.has(kind):
			return FOUND
	return NOT_FOUND


## The ship laid out on the blueprint grid, from the parts in `have`: the Anvil where SNAP
## puts it, a one-part ship in the middle of the grid. Null unless it is HERE.
static func plan(e: Dictionary, have: Array[StringName], library: Dictionary[StringName, Dictionary]) -> ShipPlan:
	if e.is_empty() or parts_here(e, have, library) != (e["parts"] as Array).size():
		return null
	if e["id"] == &"anvil":
		return ShipPlan.anvil(ShipPlan.SNAP_AT)
	var out := ShipPlan.new()
	var id := part_for(e["parts"][0], have, library)
	var rows := PackedStringArray(library[id]["rows"])
	out.add(library[id], (ShipPlan.GRID - Vector2i(rows[0].length(), rows.size())) / 2)
	return out
