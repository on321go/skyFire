extends SceneTree
## Headless test runner: godot --headless --path . -s res://tests/run_tests.gd
## Runs every test_*() method of every tests/test_*.gd and exits with the failure count.

const TEST_DIR := "res://tests"
const Suite := preload("res://tests/suite.gd")


func _init() -> void:
	var fail_count := 0
	var check_count := 0
	var files := _test_files()
	if files.is_empty():
		printerr("FAIL no test files found in ", TEST_DIR)
		fail_count += 1
	for file in files:
		var path := TEST_DIR.path_join(file)
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: script did not load" % file)
			fail_count += 1
			continue
		var suite := script.new() as Suite
		if suite == null:
			printerr("FAIL %s: does not extend tests/suite.gd" % file)
			fail_count += 1
			continue
		var ran := 0
		for m in script.get_script_method_list():
			var method: String = m["name"]
			if not method.begins_with("test_"):
				continue
			ran += 1
			var before := suite.failures.size()
			suite.call(method)
			for i in range(before, suite.failures.size()):
				printerr("FAIL %s.%s: %s" % [file, method, suite.failures[i]])
		if ran == 0:
			printerr("FAIL %s: no test_* methods" % file)
			fail_count += 1
		fail_count += suite.failures.size()
		check_count += suite.checks
		print("%s  %s (%d tests)" % ["ok  " if suite.failures.is_empty() and ran > 0 else "FAIL", file, ran])
	print("%d files, %d checks, %d failures" % [files.size(), check_count, fail_count])
	quit(mini(fail_count, 125))


func _test_files() -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(TEST_DIR):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(f)
	out.sort()
	return out
