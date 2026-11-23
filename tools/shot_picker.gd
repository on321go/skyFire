extends SceneTree
## Debug: a picture of the slot picker (ui/slot_picker.gd) with a game in the first slot,
## an empty second and a save of an older world in the third. Its saves are in a folder of
## its own (user://shot_slots). Needs a GL context, as tools/shot_surface.gd:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 -s res://tools/shot_picker.gd
## Writes debug_out/slot_picker.png.
var _tick := 0
var _picker: Control


func _initialize() -> void:
	root.get_node("Save").set("root", "user://shot_slots")


func _physics_process(_d: float) -> bool:
	_tick += 1
	if _tick == 2:
		var save := root.get_node("Save")
		var game := root.get_node("Game")
		for n in 3:
			save.call("delete_slot", n)
		SaveIO.write(String(save.call("slot_dir", 0)), {"seed": 1, "gen": WorldGen.fingerprint(game.get("planet"), 1), "played_s": 4380.0,
			"players": [{"x": 0.0, "y": 0.0, "energy": 100.0, "look": 1}], "summary": {"ships": 2, "zone": 1}}, PackedByteArray())
		SaveIO.write(String(save.call("slot_dir", 2)), {"seed": 9, "gen": "an-older-world", "played_s": 600.0}, PackedByteArray())
		_picker = (load("res://ui/slot_picker.tscn") as PackedScene).instantiate()
		root.add_child(_picker)
	if _tick == 10 and "--new" in OS.get_cmdline_user_args():      # the cards of the new planet's own slots (read, never written)
		_picker.call("toggle_new_planet")
	if _tick == 20:
		RenderingServer.frame_post_draw.connect(_snap, CONNECT_ONE_SHOT)
	return false


func _snap() -> void:
	root.get_texture().get_image().save_png("res://debug_out/slot_picker.png")
	for n in 3:
		root.get_node("Save").call("delete_slot", n)
	quit()
