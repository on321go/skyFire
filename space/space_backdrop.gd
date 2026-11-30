class_name SpaceBackdrop extends Control
## What is far behind the stars in each look of space (tech spec M6 section 4): drawn in
## code, in the game's own blues. **The looks differ by shape, not by colour:** strong
## colours stay reserved for rarity.
##   home_orbit      plain stars: the planet itself is in the zone
##   belt            a ringed giant
##   ship_graveyard  a nebula, old hulls small in it
##   spiral_galaxy   the spiral
##   binary_star     two suns
##   many_moons      small far moons
## The scene says what shows (`showing`: [look id, share 0 to 1, where the ship is from
## that zone's middle in tiles]); a picture slides a little against the ship, so it is
## far away, and comes in from the side its zone lies on.

const SLIDE := 0.09               # canvas px a picture moves for a tile the ship flies: half a zone is 49 px
const VIEW := Vector2(480.0, 270.0)      # the canvas the pictures are laid out for; a wider screen has them further right

var showing: Array = []


func _draw() -> void:
	var t := Game.t
	var grow := size / VIEW
	for entry: Array in showing:
		var a := float(entry[1])
		if a <= 0.0:
			continue
		var off: Vector2 = -(entry[2] as Vector2) * SLIDE
		match StringName(entry[0]):
			&"belt":
				_ringed_giant(Vector2(330.0, 104.0) * grow + off, a, t)
			&"ship_graveyard":
				_nebula(Vector2(300.0, 122.0) * grow + off, a, t)
			&"spiral_galaxy":
				_spiral(Vector2(296.0, 124.0) * grow + off, a, t)
			&"binary_star":
				_two_suns(Vector2(300.0, 100.0) * grow + off, a, t)
			&"many_moons":
				_moons(Vector2(280.0, 120.0) * grow + off, a, t)


func _ringed_giant(c: Vector2, a: float, t: Tunables) -> void:
	var r := 60.0
	var ring := PackedVector2Array()
	for i in 65:
		var p := Vector2.from_angle(TAU * i / 64.0) * Vector2(112.0, 21.0)
		ring.append(c + p.rotated(-0.3))
	draw_polyline(ring.slice(32, 65), Color(t.color_line, 0.35 * a), 2.0)      # the far half of the ring, behind the planet
	draw_polyline(Transform2D(0.0, Vector2(0.86, 0.86), 0.0, c * 0.14) * ring.slice(32, 65), Color(t.color_dim, 0.6 * a), 1.0)
	draw_circle(c, r, Color(t.color_bg.lerp(t.color_dim, 0.3), a))      # dimmer than a planet of the field: this one is far off
	for band: Array in [[-0.52, 0.22], [-0.2, 0.35], [0.12, 0.3], [0.45, 0.2]]:    # bands of cloud: chords across the disc
		var y := float(band[0]) * r
		var half := sqrt(r * r - y * y)
		draw_line(c + Vector2(-half, y).rotated(-0.3), c + Vector2(half, y).rotated(-0.3), Color(t.color_dim.lerp(t.color_line, float(band[1])), 0.5 * a), 2.0)
	draw_arc(c, r, 0.0, TAU, 64, Color(t.color_line, 0.4 * a), 1.0)
	draw_polyline(ring.slice(0, 33), Color(t.color_line, 0.5 * a), 2.0)        # the near half, across its face
	draw_polyline(Transform2D(0.0, Vector2(0.86, 0.86), 0.0, c * 0.14) * ring.slice(0, 33), Color(t.color_dim.lerp(t.color_line, 0.4), 0.8 * a), 1.0)


func _nebula(c: Vector2, a: float, t: Tunables) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 13:                                     # the cloud: soft blobs, one over another
		var at := c + Vector2(rng.randf_range(-110.0, 110.0), rng.randf_range(-58.0, 58.0))
		var r := rng.randf_range(26.0, 62.0)
		draw_circle(at, r, Color(t.color_dim.lerp(t.color_line, rng.randf_range(0.0, 0.35)), 0.075 * a))
		draw_arc(at, r, rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU) + 1.2, 24, Color(t.color_dim, 0.35 * a), 1.0)
	for i in 7:                                      # old hulls, small in it: a wedge, a fin, a broken spar
		var at := c + Vector2(rng.randf_range(-120.0, 120.0), rng.randf_range(-60.0, 60.0))
		var k := rng.randf_range(5.0, 11.0)
		var turn := rng.randf_range(0.0, TAU)
		var hull := PackedVector2Array([Vector2(-1.6, -0.5), Vector2(0.9, -0.5), Vector2(1.7, 0.0), Vector2(0.9, 0.5), Vector2(-1.6, 0.5), Vector2(-1.6, -0.5)])
		var pts := PackedVector2Array()
		for p in hull:
			pts.append(at + (p * k).rotated(turn))
		draw_polyline(pts, Color(t.color_line, 0.42 * a), 1.0)
		draw_line(at + (Vector2(-1.2, -0.5) * k).rotated(turn), at + (Vector2(-1.9, -1.2) * k).rotated(turn), Color(t.color_line, 0.42 * a), 1.0)
		draw_line(at + (Vector2(0.2, 0.5) * k).rotated(turn), at + (Vector2(0.5, 1.3) * k).rotated(turn), Color(t.color_dim, 0.8 * a), 1.0)


func _spiral(c: Vector2, a: float, t: Tunables) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	draw_circle(c, 30.0, Color(t.color_dim, 0.22 * a))
	draw_circle(c, 13.0, Color(t.color_line, 0.4 * a))
	draw_circle(c, 6.0, Color(t.color_astronaut, 0.55 * a))
	for arm in 2:
		for k in 150:
			var turn := k * 0.055 + arm * PI
			var far := 12.0 + k * 1.15
			var at := Vector2.from_angle(turn) * far + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * (2.0 + k * 0.05)
			at = (at * Vector2(1.0, 0.5)).rotated(0.45)
			var fade := 1.0 - k / 150.0
			var dot := 2.0 if rng.randf() < 0.4 * fade + 0.15 else 1.0
			draw_rect(Rect2(c + at, Vector2(dot, dot)), Color(t.color_line.lerp(t.color_astronaut, fade * 0.6), (0.25 + 0.55 * fade) * a))


func _two_suns(c: Vector2, a: float, t: Tunables) -> void:
	for sun: Array in [[Vector2.ZERO, 30.0], [Vector2(82.0, 46.0), 14.0]]:
		var at := c + (sun[0] as Vector2)
		var r := float(sun[1])
		for k in 4:                                  # its glow: rings that thin out
			draw_arc(at, r + 5.0 + k * 7.0, 0.0, TAU, 48, Color(t.color_line, (0.3 - k * 0.07) * a), 1.0)
		for k in 16:                                 # rays
			var dir := Vector2.from_angle(TAU * k / 16.0 + r)
			draw_line(at + dir * (r + 3.0), at + dir * (r + (16.0 if k % 2 == 0 else 9.0)), Color(t.color_line, 0.4 * a), 1.0)
		draw_circle(at, r, Color(t.color_bg, a))
		draw_circle(at, r, Color(t.color_line.lerp(t.color_astronaut, 0.4), 0.3 * a))
		draw_arc(at, r, 0.0, TAU, 48, Color(t.color_astronaut, 0.5 * a), 1.0)
	var bridge := PackedVector2Array()                 # a thread of gas drawn from one to the other
	for i in 17:
		var f := i / 16.0
		bridge.append(c + Vector2(26.0, 14.0).lerp(Vector2(70.0, 40.0), f) + Vector2(0.0, -7.0 * sin(f * PI)))
	draw_polyline(bridge, Color(t.color_line, 0.3 * a), 1.0)


func _moons(c: Vector2, a: float, t: Tunables) -> void:
	for moon: Array in [[Vector2(-150.0, -40.0), 9.0], [Vector2(-70.0, 46.0), 15.0], [Vector2(10.0, -52.0), 6.0], [Vector2(74.0, 26.0), 27.0], [Vector2(140.0, -34.0), 12.0], [Vector2(118.0, 70.0), 5.0], [Vector2(-10.0, 84.0), 7.0]]:
		var at := c + (moon[0] as Vector2)
		var r := float(moon[1])
		draw_circle(at, r, Color(t.color_bg.lerp(t.color_dim, 0.3), a))
		draw_arc(at, r, 0.0, TAU, 40, Color(t.color_dim.lerp(t.color_line, 0.2), 0.8 * a), 1.0)
		draw_arc(at, r, -2.4, -0.2, 20, Color(t.color_line, 0.55 * a), 1.5)            # the lit limb
		if r > 8.0:                                  # a crater or two
			draw_arc(at + Vector2(-r * 0.3, r * 0.2), r * 0.22, 0.0, TAU, 12, Color(t.color_dim.lerp(t.color_line, 0.35), 0.8 * a), 1.0)
			draw_arc(at + Vector2(r * 0.25, -r * 0.3), r * 0.14, 0.0, TAU, 10, Color(t.color_dim.lerp(t.color_line, 0.35), 0.8 * a), 1.0)
