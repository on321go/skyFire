extends SceneTree
## Debug: dumps the whole planet to debug_out/planet_<seed>.png, one pixel per tile
## (1216 x 384 for the home planet: sky_chunks above, depth_chunks below).
##   godot --headless --path . -s res://tools/dump_planet.gd -- --seed=1

const COLORS: PackedColorArray = [
	Color("0f1424"),  # AIR
	Color("2c4a6b"),  # DIRT
	Color("4a78a8"),  # ROCK
	Color("6fb7e8"),  # HARD_ROCK
	Color("d8f4ff"),  # ICE
	Color("ff9a3c"),  # ORE
	Color("c05cff"),  # CRYSTAL
	Color("f2f6fa"),  # BEDROCK
	Color("5cff8a"),  # GLOW
	Color("ff3c6e"),  # WRECK
	Color("ffe14a"),  # LANDFORM
	Color("ffffff"),  # PAD
]


func _init() -> void:
	var world_seed := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			world_seed = arg.trim_prefix("--seed=").to_int()
	var planet := load("res://data/planets/home.tres") as PlanetDef
	var n := WorldCoords.CHUNK_TILES
	var rows := planet.sky_chunks + planet.depth_chunks
	var img := Image.create_empty(planet.ring_chunks * n, rows * n, false, Image.FORMAT_RGB8)
	var counts: PackedInt32Array = []
	counts.resize(COLORS.size())
	var t0 := Time.get_ticks_usec()
	for cy in rows:
		for cx in planet.ring_chunks:
			var data := WorldGen.gen_chunk(planet, world_seed, Vector2i(cx, cy - planet.sky_chunks))
			for ly in n:
				for lx in n:
					var id := data[WorldGen.apron_index(Vector2i(lx, ly))]
					counts[id] += 1
					img.set_pixel(cx * n + lx, cy * n + ly, COLORS[id])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	var path := "res://debug_out/planet_%d.png" % world_seed
	img.save_png(path)
	var chunks := rows * planet.ring_chunks
	print("%s  %d chunks, %.2f ms/chunk (includes PNG writes)" % [path, chunks, ms / chunks])
	var names := WorldGen.Tile.keys()
	var underground := 0
	for id in range(1, counts.size()):
		underground += counts[id]
	for id in counts.size():
		print("  %-10s %7d  %5.1f%% of solid" % [names[id], counts[id], 100.0 * counts[id] / underground if id > 0 else 0.0])
	quit()
