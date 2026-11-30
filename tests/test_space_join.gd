extends "res://tests/suite.gd"
## Between a planet and space (SpaceJoin; tech spec M6 section 7 and step 6): the side kept.

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")
const DISC := Vector2(1632.0, 1632.0)      # home's disc in the field, tiles
const RADIUS := 110.0
const AIR := 35.0


func test_leaving_over_a_zone_comes_out_on_that_side() -> void:
	var first := Zones.first_for(DEF.ring_px)
	for zone in Zones.COUNT:
		var angle := SpaceJoin.angle_over(DEF, first, zone)
		var out := SpaceJoin.out_place(DISC, RADIUS, AIR, angle)
		check(out.distance_to(DISC) > RADIUS + AIR, "zone %d: it comes out clear of the disc's air" % zone)
		near(SpaceJoin.side_of(DISC, out), angle, 0.0001, "zone %d: on the side of the disc it left over" % zone)
		eq(SpaceJoin.zone_under(DEF, first, SpaceJoin.side_of(DISC, out)), zone, "zone %d: and flying straight back in from there comes down over it" % zone)
	# the launch pad is at the top of the round planet: home's zone is north of the disc, and the zones run clockwise
	var home := SpaceJoin.out_place(DISC, RADIUS, AIR, SpaceJoin.angle_over(DEF, first, 0))
	check(home.y < DISC.y - RADIUS and absf(home.x - DISC.x) < 1.0, "over home's zone is due north of the disc")
	var east := SpaceJoin.out_place(DISC, RADIUS, AIR, SpaceJoin.angle_over(DEF, first, 1))
	check(east.x > DISC.x, "the next zone east is east of north (clockwise)")
	var far_side := SpaceJoin.out_place(DISC, RADIUS, AIR, SpaceJoin.angle_over(DEF, first, 3))
	check(far_side.y > DISC.y + RADIUS, "the far side of the planet is south of the disc")


func test_flying_in_from_a_side_comes_down_over_it() -> void:
	var first := Zones.first_for(DEF.ring_px)
	for k in 8:
		var angle := wrapf(TAU * k / 8.0, -PI, PI)             # east, south-east, south, ...
		var ship := DISC + Vector2.from_angle(angle) * (RADIUS + AIR - 1.0)      # just into the disc's air on that side
		var s := SpaceJoin.reentry(DEF, SpaceJoin.side_of(DISC, ship), angle + PI, -Vector2.from_angle(angle) * 400.0)      # flying straight in, nose first
		check(FlightModel.altitude(DEF, s) > DEF.atmo_height, "side %d: it comes in above the air" % k)
		check(s.vel.dot(s.pos) < 0.0 and s.from_space, "side %d: coming down, back from space" % k)
		near(s.vel.length(), SpaceJoin.REENTRY_MOST, 0.01, "side %d: no faster than a re-entry may begin" % k)
		near(angle_difference(s.heading, angle + PI), 0.0, 0.0001, "side %d: still nose first, as it flew in" % k)
		near(angle_difference(s.pos.angle(), angle), 0.0, 0.0001, "side %d: over the side it flew in on" % k)
		var zone := Zones.of(DEF.ring_px, first, StripMap.to_strip(DEF, s.pos).x)
		eq(zone, SpaceJoin.zone_under(DEF, first, angle), "side %d: over the zone on that side" % k)
		check(absf(angle_difference(SpaceJoin.angle_over(DEF, first, zone), angle)) <= PI / Zones.COUNT + 0.001, "side %d: whose middle is within half a zone of it" % k)



func test_a_slow_or_sideways_ship_still_comes_down() -> void:
	var s := SpaceJoin.reentry(DEF, -PI / 2.0, 0.3, Vector2(120.0, 0.0))      # north of the disc, drifting east along its air
	check(s.vel.dot(s.pos) < 0.0, "drifting along the air's edge, it still comes down")
	near(-s.vel.dot(s.pos.normalized()), SpaceJoin.REENTRY_SPEED, 0.01, "at the least speed")
	near(s.vel.x, 120.0, 0.01, "with what it had sideways")
	eq(s.heading, 0.3, "pointing as it pointed")
