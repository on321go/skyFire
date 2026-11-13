extends SceneTree
## Compiles every .gd under res:// and exits with the number that failed.
## Needed because `godot --headless --import` exits 0 on GDScript parse and type errors
## in 4.7 (see HANDOFF.md, deviations).

const SKIP_DIRS: PackedStringArray = [".godot", ".git", "docs"]


func _initialize() -> void:
	var paths: PackedStringArray = []
	_collect("res://", paths)
	var failed := 0
	for path in paths:
		var script := ResourceLoader.load(path, "GDScript") as GDScript
		if script == null or not script.can_instantiate():
			printerr("FAIL compile: ", path)
			failed += 1
	print("%d scripts compiled, %d failed" % [paths.size(), failed])
	quit(mini(failed, 125))


func _collect(dir: String, out: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not SKIP_DIRS.has(d):
			_collect(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
