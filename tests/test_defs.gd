extends "res://tests/suite.gd"
## The .tres instances load, have the right script, and tile ids are 0..7 with no gaps.

const TILE_NAMES: PackedStringArray = ["air", "dirt", "rock", "hard_rock", "ice", "ore", "crystal", "bedrock", "glow", "wreck", "landform", "pad", "scrap"]


func test_tiles() -> void:
	for i in TILE_NAMES.size():
		var def := load("res://data/tiles/%s.tres" % TILE_NAMES[i]) as TileDef
		check(def != null, "%s.tres loads as TileDef" % TILE_NAMES[i])
		if def == null:
			continue
		eq(def.id, i, "%s id" % TILE_NAMES[i])
		eq(String(def.name), TILE_NAMES[i], "name matches file")
		check(def.id == 0 or def.solid, "%s solid" % TILE_NAMES[i])
		check(def.id == 0 or def.hardness_s > 0.0, "%s hardness positive" % TILE_NAMES[i])
	eq(DirAccess.get_files_at("res://data/tiles").size(), TILE_NAMES.size(), "no stray files in data/tiles")


## The depth gate (tech spec M3 section 7): hard rock stops a bare laser, crystal a green one.
func test_gate_tiers() -> void:
	eq((load("res://data/tiles/hard_rock.tres") as TileDef).min_laser_tier, 2, "hard rock is tier 2")
	eq((load("res://data/tiles/crystal.tres") as TileDef).min_laser_tier, 3, "crystal is tier 3")
	for n: String in ["dirt", "rock", "ice", "ore", "glow"]:
		eq((load("res://data/tiles/%s.tres" % n) as TileDef).min_laser_tier, 1, "%s is tier 1" % n)


func test_planet() -> void:
	var p := load("res://data/planets/home.tres") as PlanetDef
	check(p != null, "home.tres loads as PlanetDef")
	if p == null:
		return
	eq(p.id, &"home", "id")
	eq(p.ring_tiles(), 3648, "ring_tiles")
	eq(p.ring_px(), 58368, "ring_px")
	eq(p.depth_tiles(), 320, "depth_tiles")
	eq(p.layer_depths, PackedInt32Array([28, 130, 250]), "layer_depths")


func test_tunables() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	check(t != null, "tunables.tres loads as Tunables")
	if t == null:
		return
	near(t.run_speed, 90.0, 0.0001, "run_speed")
	near(t.laser_range, 80.0, 0.0001, "laser_range")
	eq(t.color_line.to_html(false), "6fb7e8", "line colour")
