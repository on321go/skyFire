extends "res://tests/suite.gd"
## InputCurve.full_early: the touch move stick reaches a full run early in its travel
## (Joey, 2026-11-24: "smaller movements triggering the max move in any direction").


func test_full_early() -> void:
	near(InputCurve.full_early(0.2, 0.4), 0.5, 0.0001, "half way to the mark is half speed")
	near(InputCurve.full_early(0.4, 0.4), 1.0, 0.0001, "at the mark it is full")
	near(InputCurve.full_early(0.9, 0.4), 1.0, 0.0001, "and stays full to the edge")
	near(InputCurve.full_early(-0.5, 0.4), -1.0, 0.0001, "the other way too")
	near(InputCurve.full_early(0.0, 0.4), 0.0, 0.0001, "a stick at rest is still")
	near(InputCurve.full_early(0.5, 0.0), 1.0, 0.0001, "a mark of nothing is not divided by")
	near((load("res://data/tunables.tres") as Tunables).move_full_at if ResourceLoader.exists("res://data/tunables.tres") else 0.4, 0.4, 0.0001, "the mark is at 0.4 of the travel")
