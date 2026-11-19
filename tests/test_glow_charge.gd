extends "res://tests/suite.gd"
## Milestone 4, step 5: glow crystals hold a charge, go dim when it is spent and regrow.

const CAP := 150.0
const REGROW := 240.0
const A := Vector2i(10, 40)
const B := Vector2i(12, 40)


func test_a_crystal_gives_its_charge_and_no_more() -> void:
	var g := GlowCharge.new()
	var dim: Array[Vector2i] = []
	var got := 0.0
	for i in 400:                                    # 400 ticks at 30 a second is 200: more than it holds
		got += g.drain([A], 0.5, CAP, i / 60.0, REGROW, dim)
	near(got, CAP, 0.001, "150 and no more")
	eq(dim, [A] as Array[Vector2i], "it went dim once")
	check(g.is_dim(A, 10.0, REGROW), "and is dim")
	near(g.held(A, CAP, 10.0, REGROW), 0.0, 0.0001, "holding nothing")
	check(not g.is_dim(B, 10.0, REGROW), "a crystal nobody touched is not")
	near(g.held(B, CAP, 10.0, REGROW), CAP, 0.0001, "and is full")


func test_part_used_is_remembered() -> void:
	var g := GlowCharge.new()
	var dim: Array[Vector2i] = []
	near(g.drain([A], 40.0, CAP, 0.0, REGROW, dim), 40.0, 0.0001, "took 40")
	near(g.held(A, CAP, 1.0, REGROW), 110.0, 0.0001, "110 left")
	check(dim.is_empty() and not g.is_dim(A, 1.0, REGROW), "still lit")


func test_regrows() -> void:
	var g := GlowCharge.new()
	var dim: Array[Vector2i] = []
	g.drain([A], CAP, CAP, 100.0, REGROW, dim)
	check(g.is_dim(A, 100.0 + REGROW - 1.0, REGROW), "dim until the time is up")
	eq(g.regrown(100.0 + REGROW - 1.0, REGROW).size(), 0, "nothing back yet")
	check(not g.is_dim(A, 100.0 + REGROW, REGROW), "lit again after it")
	near(g.held(A, CAP, 100.0 + REGROW, REGROW), CAP, 0.0001, "and full")
	eq(g.regrown(100.0 + REGROW, REGROW), [A] as Array[Vector2i], "reported once")
	eq(g.regrown(100.0 + REGROW + 5.0, REGROW).size(), 0, "and only once")
	check(not g.any_dim(), "nothing is dim any more")
	near(g.drain([A], 10.0, CAP, 100.0 + REGROW, REGROW, dim), 10.0, 0.0001, "and it gives again")


func test_nearest_first() -> void:
	var g := GlowCharge.new()
	var dim: Array[Vector2i] = []
	near(g.drain([A, B], 200.0, CAP, 0.0, REGROW, dim), 200.0, 0.0001, "two in reach give more than one holds")
	check(g.is_dim(A, 1.0, REGROW), "the nearest is spent first")
	near(g.held(B, CAP, 1.0, REGROW), 100.0, 0.0001, "the next gave the rest")
	near(g.drain([A, B], 500.0, CAP, 2.0, REGROW, dim), 100.0, 0.0001, "and then there is no more")
	eq(dim.size(), 2, "both went dim")


func test_forget_and_clear() -> void:
	var g := GlowCharge.new()
	var dim: Array[Vector2i] = []
	g.drain([A], CAP, CAP, 0.0, REGROW, dim)
	g.forget(A)
	check(not g.is_dim(A, 1.0, REGROW), "a mined crystal is forgotten")
	g.drain([B], CAP, CAP, 0.0, REGROW, dim)
	g.clear()
	check(not g.any_dim(), "clear forgets them all")
