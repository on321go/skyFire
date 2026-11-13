extends RefCounted
## Base class for test files. A test file is tests/test_*.gd, extends this script by path,
## and defines methods named test_*() -> void. Tests may only touch core/.

var failures: PackedStringArray = []
var checks: int = 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func eq(got: Variant, want: Variant, msg: String = "") -> void:
	checks += 1
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: got %s, want %s" % [msg, var_to_str(got), var_to_str(want)])


func near(got: float, want: float, eps: float, msg: String = "") -> void:
	checks += 1
	if absf(got - want) > eps:
		failures.append("%s: got %f, want %f (eps %f)" % [msg, got, want, eps])
