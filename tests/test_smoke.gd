extends "res://tests/suite.gd"
## Trivial test proving the runner works. Replaced by real coverage from step 2.


func test_runner_runs() -> void:
	eq(1 + 1, 2, "arithmetic")
	check(posmod(-1, 1216) == 1215, "posmod wraps negatives")
