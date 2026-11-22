class_name FuelClouds extends RefCounted
## The fuel clouds (tech spec M5 section 7: "In the air, fuel clouds"): a band of bright
## clouds in the top of the air. A ship that flies through one scoops it, for a share of
## its tank; the cloud is back after a while. The band is also the signal in the sky Joey
## asked for (2026-11-16): the height at which to start flying sideways.
## Pure. Where they are comes from the world's seed: one in each stretch of
## FlightDef.cloud_spacing round the ring, at a height of its own inside the band.

var places: Array[Vector2] = []           # each cloud: (x along the strip, px above the ground)
var _away := PackedFloat32Array()         # seconds until each is back; 0: it is there
var _ring: float


func _init(d: FlightDef, world_seed: int) -> void:
	_ring = d.ring_px
	var count := maxi(roundi(d.ring_px / maxf(d.cloud_spacing, 1.0)), 1)
	var cell := d.ring_px / count
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "fuel clouds"])
	for i in count:
		places.append(Vector2((i + rng.randf_range(0.2, 0.8)) * cell, rng.randf_range(d.cloud_low, d.cloud_high)))
	_away.resize(count)


func there(index: int) -> bool:
	return _away[index] <= 0.0


## 0 just taken, 1 there: how far a cloud has grown back.
func grown(d: FlightDef, index: int) -> float:
	return 1.0 - clampf(_away[index] / maxf(d.cloud_back_s, 0.01), 0.0, 1.0)


func step(dt: float) -> void:
	for i in _away.size():
		if _away[i] > 0.0:
			_away[i] = maxf(_away[i] - dt, 0.0)


## A ship whose middle is at `x` along the strip (any lap of the ring), `height` px up, and
## which reaches `reach` px from its middle (about half its size: a cloud its hull touches
## is taken, not only one its middle is in): every such cloud is taken. Returns how many.
func scoop(d: FlightDef, x: float, height: float, reach: float = 0.0) -> int:
	var taken := 0
	for i in places.size():
		if _away[i] > 0.0:
			continue
		var off := Vector2(wrapf(places[i].x - x, -_ring * 0.5, _ring * 0.5), places[i].y - height)
		if off.length() <= d.cloud_radius + reach:
			_away[i] = d.cloud_back_s
			taken += 1
	return taken
