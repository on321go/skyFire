class_name PlanetView extends Node2D
## What the planet looks like from the ship (tech spec M2, section 6): two pictures of the
## same world, cross-faded by `round_view`. Redrawn every frame for whatever the camera shows.
##
## Low down, the strip: the round world drawn unrolled and flat, with its scenery (below).
## From space, the round planet: a disc with mountains on its rim, the air as a shell round it,
## and a beacon at the launch pad. It is drawn in the same space as the strip, as a circle
## whose top touches the ground line directly under the ship, so the ship, the camera and
## everything else never change coordinates: near the ship the two pictures coincide, and
## further out the round one curves away. The planet turns under the ship as it flies round.
##
## The strip's scenery, back to front:
## stars; the air (a blue haze, thickest at the ground, gone at
## FlightDef.atmo_height, with a pale band at its top edge: above that band is space); two
## mountain ridgelines on the horizon; clouds at fixed heights; [the ship]; a few clouds in
## front; the ground with the launch pad and its flame trench.
## The ridges, clouds and haze are there to show speed and height (Joey, 2026-11-16).

const PAD_HALF := 128.0        # px: half the launch pad's width
const PAD_DEEP := 7.0
## The flame trench: a pit in the pad under the engine bells, so the flame has somewhere to
## go and can be seen while the ship stands on the pad. x from the pad's middle, y downward.
const TRENCH := Rect2(-68.0, 0.0, 132.0, 56.0)
const STAR_DRIFT := 0.25       # stars slide past at a quarter of the ship's speed: they are far away
## Ridgelines: [texture id, drawn at this many times its size, slides sideways at this share
## of the ship's speed, sinks at this share of the ship's climb]. Sinking slower than the
## ground is what makes them seem to stand up behind it as the ship leaves.
const RIDGES: Array[Array] = [[ArtProvider.BG_FAR, 3.0, 0.3, 0.8], [ArtProvider.BG_NEAR, 2.0, 0.6, 0.92]]
## On a planet of zones a third, taller ridge stands behind the two, faint: the far one's
## picture half as big again, so the zone's skyline still shows from higher up (Joey,
## 2026-11-23: flying high "I tend to skim right over the top point of the back ground
## and I have to fly down every now and then to see where I am"). [scale, slide, sink, alpha].
const TALL_RIDGE: Array[float] = [4.6, 0.18, 0.7, 0.5]
const VIEW_Y_ON_PAD := -200.0  # px: about where the camera's middle is while the ship stands on the pad
const HAZE := 0.6              # how strongly the air tints the sky at the ground
const EDGE_BAND := 60.0        # px: the pale band at the top of the air
## A moon: so far away it hardly moves, which is what makes everything else look near.
const MOON_DRIFT := 0.06
const MOON_AT := Vector2(150.0, -85.0)       # screen px from the middle of the view, while on the pad
const MOON_R := 64.0
## Clouds. Bands of sky, each with one slot every `cell` px along the ring:
## [lowest, highest (px above the ground), cell, chance a slot has a cloud, scale, kind,
##  drift, share drawn in front of the ship]. Drift 1 means fixed in the world: those pass at
## the ship's true speed and mark its height. Lower drift is a distant layer.
enum Kind { PUFF, TOWER, STREAK }
const CLOUD_BANDS: Array[Array] = [
	[200.0, 1500.0, 304.0, 0.55, 0.5, Kind.PUFF, 0.45, 0.0],        # far, small and faint
	[230.0, 360.0, 608.0, 0.85, 1.0, Kind.PUFF, 1.0, 0.3],
	[470.0, 780.0, 608.0, 0.8, 1.35, Kind.PUFF, 1.0, 0.4],
	[850.0, 1350.0, 1216.0, 0.9, 2.0, Kind.TOWER, 1.0, 0.5],        # big stacked ones to fly through
	[1300.0, 1750.0, 608.0, 0.5, 0.9, Kind.PUFF, 1.0, 0.3],
	[1700.0, 2250.0, 608.0, 0.8, 1.5, Kind.STREAK, 1.0, 0.4],       # thin, high streaks
	[2300.0, 2700.0, 1216.0, 0.75, 2.4, Kind.STREAK, 1.0, 0.2],
]
const CLOUD_SHAPES: Array[int] = [6, 4, 4]   # how many different pictures of each kind
## Stars and the moon are drawn no smaller than they look at this zoom, however far the
## camera pulls back: they are a backdrop, not part of the planet's scale.
const SKY_ZOOM_FLOOR := 0.3
## The round planet.
const RIM_POINTS := 360
const PEAKS := 110             # mountains round the rim, so the planet can be seen to turn
const SPECKS := 150            # short streaks of cloud in the shell of air

var def: FlightDef
## The strip x the ship is over: the round planet is centred under it. Set by the scene.
var ship_x: float = 0.0
## 0: the flat strip and its scenery. 1: the round planet. Set by the scene, from the height.
var round_view: float = 0.0

var _dither: ImageTexture
## The zones on the round planet (tech spec M5 section 6), set by the scene: where zone 0
## begins along the strip, the zone chosen as the destination (-1: none), and where the
## dotted line meets the ground (INF: nowhere in its reach).
var zone_first: float = 0.0
var destination: int = -1
var lands_x: float = INF
## A planet of zones (tech spec M5 section 5, step 19): each zone's skyline shape
## (BackgroundBuilder.Shape), eastward from home; empty on a planet with none, where the
## flight scene is as it always was (mountains, one launch pad). With them: the ridgelines
## under the ship are its zone's, faded at the borders as in the digging world; every
## zone's middle has a landing ground with a beacon; the round planet's rim is each zone's
## own shapes. Set from Game.planet when the scene starts.
var looks: Array[int] = []
## Zones whose berths are both taken (set by the scene on a joined flight): named FULL.
var full: Array[bool] = []
const FADE_TILES := 64             # as surface/background.gd
const BEACON_TALL := 110.0         # px: a ground's mast
const MARKER_FROM := 320.0         # px above the ground: a ground's column of chevrons begins here ...
const MARKER_REACH := 40000.0      # ... and goes as high as anyone flies
const MARKER_STEP := 150.0
var ground: Callable                # set by the scene on a planet of zones (step 23b): (strip tile, rough) -> px its ground stands above the ground line
var open_ships: Array[float] = []   # strip x of each ship that stands in the open
var fuel_clouds: FuelClouds         # set by the scene: the bright clouds to scoop (tech spec M5 section 7)
var _cloud_tex: Array[Array] = []  # per kind, its pictures
var _clouds: Array[Array] = []     # per band, per slot: [] or [x in the slot, height, shape, front]
var _planet := Node2D.new()    # the round planet, behind the strip's scenery
var _back := Node2D.new()      # the strip's sky scenery: haze, ridges, clouds
var _front := Node2D.new()     # the ground: drawn over the ship's flames, which stop at it
var _shell_mesh: ArrayMesh         # the round planet's air, about its centre
var _disc_mesh: ArrayMesh          # the round planet's body
var _peaks: Array[Vector3] = []    # x: angle round the planet from the pad, y: half width (px along the ground), z: height
var _specks: Array[Vector3] = []   # x: angle, y: height above the ground, z: length (px)


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for look in Game.planet.looks:
		looks.append((look as LookDef).skyline)
	var t := Game.t
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(t.color_bg)
	for p: Vector2i in [Vector2i(1, 1), Vector2i(5, 5)]:
		img.set_pixelv(p, t.color_dim)
	_dither = ImageTexture.create_from_image(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var fill := t.color_bg.lerp(t.color_dim, 0.45)
	for kind in CLOUD_SHAPES.size():
		var pics: Array = []
		for i in CLOUD_SHAPES[kind]:
			var pic: Image
			match kind:
				Kind.PUFF:
					pic = _cloud_image(rng, rng.randi_range(120, 300), rng.randi_range(40, 72), 1, fill, t.color_line)
				Kind.TOWER:
					pic = _cloud_image(rng, rng.randi_range(200, 320), rng.randi_range(96, 140), rng.randi_range(2, 3), fill, t.color_line)
				_:
					pic = _streak_image(rng, rng.randi_range(240, 420), t.color_line)
			pics.append(ImageTexture.create_from_image(pic))
		_cloud_tex.append(pics)
	for band in CLOUD_BANDS:
		var slots: Array = []
		var cell: float = band[2]
		for i in roundi(def.ring_px / cell):
			slots.append([rng.randf() * cell * 0.6, rng.randf_range(band[0], band[1]), rng.randi() % CLOUD_SHAPES[band[5]],
					rng.randf() < float(band[7])] if rng.randf() < float(band[3]) else [])
		_clouds.append(slots)
	for i in PEAKS:
		_peaks.append(Vector3(rng.randf() * TAU, rng.randf_range(160.0, 420.0), rng.randf_range(150.0, 420.0)))
	for i in SPECKS:
		_specks.append(Vector3(rng.randf() * TAU, rng.randf_range(250.0, def.atmo_height * 0.9), rng.randf_range(200.0, 700.0)))
	_build_planet_meshes()
	_planet.draw.connect(_draw_planet)
	add_child(_planet)
	_back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_back.draw.connect(_draw_back)
	add_child(_back)
	_front.z_index = 1
	_front.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_front.draw.connect(_draw_ground)
	add_child(_front)


func _process(_delta: float) -> void:
	queue_redraw()
	_planet.visible = round_view > 0.0
	_planet.modulate.a = round_view
	_back.visible = round_view < 1.0
	_back.modulate.a = 1.0 - round_view
	_front.visible = round_view < 1.0
	_front.modulate.a = 1.0 - round_view
	_planet.queue_redraw()
	_back.queue_redraw()
	_front.queue_redraw()


## What is on screen this frame, in world space, with a margin. Taken from the transform the
## frame is actually drawn with, and never rounded: everything that drifts (moon, stars,
## ridges, far clouds) is placed from this rectangle's middle, and a middle rounded to whole
## pixels made those things shiver by a pixel every frame at speed, which showed as a blurred,
## doubled moon in space (Joey, 2026-11-16).
func _view() -> Rect2:
	var size := get_viewport_rect().size
	var to_world := get_viewport().canvas_transform.affine_inverse()
	return Rect2(to_world * Vector2.ZERO, to_world.basis_xform(size)).grow(16.0)


func _draw() -> void:
	var view := _view()
	var zoom := get_viewport().canvas_transform.get_scale().x
	var big := maxf(1.0, SKY_ZOOM_FLOOR / zoom)
	draw_texture_rect_region(ArtProvider.texture(ArtProvider.BG_STARS), view, Rect2(view.position * STAR_DRIFT / big, view.size / big))
	var cam := view.get_center()
	_draw_moon(cam + MOON_AT * (view.size.y - 32.0) / get_viewport_rect().size.y - (cam - Vector2(0.0, VIEW_Y_ON_PAD)) * MOON_DRIFT, MOON_R * big)


func _draw_back() -> void:
	var view := _view()
	if view.position.y >= 0.0:
		return
	var t := Game.t
	var cam := view.get_center()
	# The air: thick and blue at the ground, thinning to nothing, with a pale band at its top edge.
	var top := -def.atmo_height
	var air := Color(t.color_dim, HAZE)
	_band(_back, view, 0.0, top * 0.45, air, Color(t.color_dim, HAZE * 0.3))
	_band(_back, view, top * 0.45, top, Color(t.color_dim, HAZE * 0.3), Color(t.color_line, 0.16))
	_band(_back, view, top, top - EDGE_BAND, Color(t.color_line, 0.16), Color(t.color_line, 0.0))
	_back.draw_rect(Rect2(view.position.x, top - 1.0, view.size.x, 2.0), Color(t.color_line, 0.35))
	_draw_clouds(_back, view, 0, false)                   # the far layer, behind the mountains
	# Ridgelines on the horizon, the far one first. Each stands on a solid body down to the ground.
	var climbed := maxf(VIEW_Y_ON_PAD - cam.y, 0.0)
	var shown := {BackgroundBuilder.Shape.PEAKS: 1.0} if looks.is_empty() else Game.planet.skyline_shares(_column(ship_x), FADE_TILES)
	if not looks.is_empty():                             # the tall one, behind the others
		var tall_lift := climbed * (1.0 - TALL_RIDGE[2])
		for shape: int in shown:
			if float(shown[shape]) <= 0.0:
				continue
			var tex := ArtProvider.skyline(shape, false, false)
			var dst := Rect2(view.position.x, -tall_lift - tex.get_height() * TALL_RIDGE[0], view.size.x, tex.get_height() * TALL_RIDGE[0])
			if dst.position.y < view.end.y:
				_back.draw_texture_rect_region(tex, dst, Rect2((view.position.x - cam.x * (1.0 - TALL_RIDGE[1])) / TALL_RIDGE[0] + 400.0, 0.0, view.size.x / TALL_RIDGE[0], tex.get_height()),
						Color(1.0, 1.0, 1.0, float(shown[shape]) * TALL_RIDGE[3]))
		if -tall_lift < view.end.y:
			_back.draw_rect(Rect2(view.position.x, -tall_lift, view.size.x, tall_lift), t.color_bg)
	for i in RIDGES.size():
		var ridge := RIDGES[i]
		var s: float = ridge[1]
		var lift := climbed * (1.0 - float(ridge[3]))
		for shape: int in shown:                         # the zone's own skyline; two, one fading into the other, across a border
			var share: float = shown[shape]
			if share <= 0.0:
				continue
			var tex := ArtProvider.texture(ridge[0]) if looks.is_empty() else ArtProvider.skyline(shape, i == 1, Game.planet.sky_wrecks)
			var dst := Rect2(view.position.x, -lift - tex.get_height() * s, view.size.x, tex.get_height() * s)
			if dst.position.y < view.end.y:
				_back.draw_texture_rect_region(tex, dst, Rect2((view.position.x - cam.x * (1.0 - float(ridge[2]))) / s, 0.0, view.size.x / s, tex.get_height()), Color(1.0, 1.0, 1.0, share))
		if -lift < view.end.y:
			_back.draw_rect(Rect2(view.position.x, -lift, view.size.x, lift), t.color_bg)
	for b in range(1, CLOUD_BANDS.size()):
		_draw_clouds(_back, view, b, false)
	_draw_fuel_clouds(_back, view)
	if not looks.is_empty():
		_draw_sky_marks(view, cam)


## What tells a pilot where he is from any height (Joey, 2026-11-23: high up "we dont see
## the backgrounds change or the landing area"), all the way up the view:
## over every landing ground a column of chevrons pointing down at it, with the zone's
## name beside it, bright and blinking over the destination's; on every border between two
## zones a dashed line straight up, with the name of the zone on each side.
const MARK_FONT := 16
const MARK_GROW := 4.0             # the most the marks grow
const MARKS_UNTIL := 0.3           # of round_view
func _draw_sky_marks(view: Rect2, cam: Vector2) -> void:
	var t := Game.t
	var font := ThemeDB.fallback_font
	var top := maxf(view.position.y, -MARKER_REACH)
	var blink := 0.55 + 0.45 * sin(Game.now() * 4.0)
	if round_view > MARKS_UNTIL:                     # the round planet names its own zones: the strip's marks are gone before it is half in
		return
	var k := minf(maxf(1.0, 0.75 / get_viewport().canvas_transform.get_scale().x), MARK_GROW)      # as the camera pulls back with height the marks grow, to be read at the same size
	var size := roundi(MARK_FONT * k)
	for z in Zones.COUNT:
		var x := _ground_x(z, cam.x)
		if x > view.position.x - 200.0 and x < view.end.x + 200.0:
			var ink := Color(t.color_astronaut, blink) if z == destination else Color(t.color_line, 0.55)
			var n := 0
			var y := -MARKER_FROM
			while y > top:
				if y < view.end.y:
					_back.draw_polyline(PackedVector2Array([Vector2(x - 26.0 * k, y - 22.0 * k), Vector2(x, y), Vector2(x + 26.0 * k, y - 22.0 * k)]), ink, (4.0 if z == destination else 3.0) * k)
					if n % 4 == 0:
						_back.draw_string(font, Vector2(x + 36.0 * k, y - 6.0 * k), "%s LANDING" % Zones.title(z), HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, ink)
				y -= MARKER_STEP * k                     # and stand as far apart on the screen as they did (at a fixed 150 px, hundreds of them, each with a name in giant letters, were drawn over one another as the planet view came in: Joey, 2026-11-23, "a lot of stutter")
				n += 1
		var border := zone_first + z * Zones.width(def.ring_px)      # where zone z begins: zone z - 1 lies west of it
		border += roundf((cam.x - border) / def.ring_px) * def.ring_px
		if border > view.position.x - 300.0 and border < view.end.x + 300.0:
			var ink := Color(t.color_line, 0.6)
			var y := 0.0
			var n := 0
			while y > top:
				if y - 40.0 * k < view.end.y:
					_back.draw_line(Vector2(border, y), Vector2(border, y - 40.0 * k), ink, 2.0 * k)
					if n % 8 == 3:
						var west := "< %s" % Zones.title(posmod(z - 1, Zones.COUNT))
						_back.draw_string(font, Vector2(border - 14.0 * k - font.get_string_size(west, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x, y - 14.0), west, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, ink)
						_back.draw_string(font, Vector2(border + 14.0 * k, y - 14.0), "%s >" % Zones.title(z), HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, ink)
				y -= 80.0 * k
				n += 1


## The planet's tile column under strip x (the launch pad, strip 0, is home's middle).
func _column(x: float) -> int:
	return Game.planet.zone_middle(0) + floori(x / WorldCoords.TILE_PX)


## Where zone `zone`'s landing ground is along the strip, on the lap nearest `near`.
func _ground_x(zone: int, near: float) -> float:
	var x := Zones.middle(def.ring_px, zone_first, zone)
	return x + roundf((near - x) / def.ring_px) * def.ring_px


## A strip of sky right across the view from height y0 to y1, shading from one colour to the other.
func _band(on: Node2D, view: Rect2, y0: float, y1: float, c0: Color, c1: Color) -> void:
	var l := view.position.x
	var r := view.end.x
	on.draw_polygon(PackedVector2Array([Vector2(l, y0), Vector2(r, y0), Vector2(r, y1), Vector2(l, y1)]), PackedColorArray([c0, c0, c1, c1]))


func _draw_moon(at: Vector2, radius: float) -> void:
	var t := Game.t
	draw_circle(at, radius, t.color_bg.lerp(t.color_dim, 0.55))
	draw_arc(at, radius, 0.0, TAU, 48, t.color_line, radius / 32.0)
	for c: Vector3 in [Vector3(-0.35, -0.3, 0.2), Vector3(0.3, 0.15, 0.28), Vector3(-0.15, 0.5, 0.12), Vector3(0.45, -0.5, 0.1)]:
		draw_arc(at + Vector2(c.x, c.y) * radius, c.z * radius, 0.0, TAU, 20, t.color_dim.lightened(0.15), radius / 43.0)


## A point of the round planet: `angle` round it from the launch pad, `alt` px above the ground.
func _on_planet(angle: float, alt: float) -> Vector2:
	var a := angle - ship_x / def.radius()               # measured from straight under the ship
	return Vector2(ship_x, def.radius()) + Vector2(sin(a), -cos(a)) * (def.radius() + alt)


## The round planet's two big shapes, built once: drawing them as hundreds of separate
## polygons every frame is slow for no gain.
func _build_planet_meshes() -> void:
	var t := Game.t
	var radius := def.radius()
	var top := def.atmo_height
	var heights: Array[float] = [0.0, top * 0.45, top, top + EDGE_BAND]
	var colors: Array[Color] = [Color(t.color_dim, HAZE), Color(t.color_dim, HAZE * 0.3), Color(t.color_line, 0.16), Color(t.color_line, 0.0)]
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var index := PackedInt32Array()
	for i in RIM_POINTS + 1:
		var dir := Vector2.from_angle(TAU * i / RIM_POINTS)
		for k in heights.size():
			verts.append(dir * (radius + heights[k]))
			cols.append(colors[k])
	var per := heights.size()
	for i in RIM_POINTS:
		for k in per - 1:
			var a := i * per + k
			index.append_array(PackedInt32Array([a, a + per, a + per + 1, a, a + per + 1, a + 1]))
	_shell_mesh = _mesh(verts, cols, index)
	var ground := t.color_bg.lerp(t.color_dim, 0.22)
	verts = PackedVector2Array([Vector2.ZERO])
	cols = PackedColorArray([ground])
	index = PackedInt32Array()
	for i in RIM_POINTS + 1:
		verts.append(Vector2.from_angle(TAU * i / RIM_POINTS) * radius)
		cols.append(ground)
	for i in RIM_POINTS:
		index.append_array(PackedInt32Array([0, i + 1, i + 2]))
	_disc_mesh = _mesh(verts, cols, index)


func _mesh(verts: PackedVector2Array, cols: PackedColorArray, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The round planet: the air as a shell, the disc, mountains on the rim, the pad's beacon.
func _draw_planet() -> void:
	var t := Game.t
	var view := _view()
	# One pixel of the actual screen, in world px: lines keep their weight however far out the camera is.
	var px := 1.0 / (get_viewport().canvas_transform.get_scale().x * get_viewport().get_stretch_transform().get_scale().x)
	var radius := def.radius()
	var centre := Vector2(ship_x, radius)
	var top := def.atmo_height
	var reach := view.grow(TAU * (radius + top) / RIM_POINTS)
	# The air: one ready-made mesh, the same three bands as the flat picture
	_planet.draw_set_transform(centre)
	_planet.draw_mesh(_shell_mesh, null)
	_planet.draw_set_transform(Vector2.ZERO)
	_planet.draw_arc(centre, radius + top, 0.0, TAU, RIM_POINTS, Color(t.color_line, 0.35), 2.0 * px)
	for s in _specks:
		var at := _on_planet(s.x, s.y)
		if reach.has_point(at):
			var mid := (at - centre).angle()
			var half := s.z * 0.5 / (radius + s.y)
			_planet.draw_arc(centre, radius + s.y, mid - half, mid + half, 6, Color(t.color_line, 0.45), maxf(3.0 * px, 6.0))
	# Mountains, then the disc over their roots
	var ground := t.color_bg.lerp(t.color_dim, 0.22)
	for p in _peaks:
		var tip := _on_planet(p.x, p.z)
		if not reach.grow(p.y).has_point(tip):
			continue
		var tri := PackedVector2Array([_on_planet(p.x - p.y / radius, -20.0), tip, _on_planet(p.x + p.y / radius, -20.0)])
		if not looks.is_empty():                         # each zone's own shapes on the rim
			tri = _rim_shape(p, looks[Zones.of(def.ring_px, zone_first, p.x * radius) % looks.size()], radius)
		_planet.draw_colored_polygon(tri, ground)
		_planet.draw_polyline(tri, t.color_line, maxf(2.0 * px, 2.0))
	_planet.draw_set_transform(centre)
	_planet.draw_mesh(_disc_mesh, null)
	_planet.draw_set_transform(Vector2.ZERO)
	_planet.draw_arc(centre, radius, 0.0, TAU, RIM_POINTS, t.color_line, maxf(3.0 * px, 2.0))
	_draw_zones(centre, radius, px)
	# The launch pad: a beacon that stays the same size on screen. On a planet of zones, one at every landing ground.
	for z in (1 if looks.is_empty() else Zones.COUNT):
		var pad := _on_planet(Zones.middle(def.ring_px, zone_first, z) / radius if not looks.is_empty() else 0.0, 0.0)
		var up := (pad - centre).normalized()
		var big := 1.0 if looks.is_empty() or z == destination else 0.65
		_planet.draw_line(pad, pad + up * 30.0 * big * px, t.color_astronaut, 4.0 * big * px)
		_planet.draw_arc(pad + up * 40.0 * big * px, 10.0 * big * px, 0.0, TAU, 16, t.color_astronaut, 4.0 * big * px)


## A shape on the round planet's rim for a look's skyline: `p` as _peaks has it.
func _rim_shape(p: Vector3, shape: int, radius: float) -> PackedVector2Array:
	var half := p.y / radius                             # its half width, as an angle
	match shape:
		BackgroundBuilder.Shape.MESAS:                   # flat-topped
			return PackedVector2Array([_on_planet(p.x - half, -20.0), _on_planet(p.x - half * 0.7, p.z * 0.6), _on_planet(p.x + half * 0.7, p.z * 0.6), _on_planet(p.x + half, -20.0)])
		BackgroundBuilder.Shape.SPIRES:                  # thin and tall
			return PackedVector2Array([_on_planet(p.x - half * 0.3, -20.0), _on_planet(p.x, p.z * 1.35), _on_planet(p.x + half * 0.3, -20.0)])
		BackgroundBuilder.Shape.CAPS:                    # a cap on a stem
			return PackedVector2Array([_on_planet(p.x - half * 0.14, -20.0), _on_planet(p.x - half * 0.14, p.z * 0.5), _on_planet(p.x - half * 0.75, p.z * 0.55),
					_on_planet(p.x - half * 0.4, p.z * 0.95), _on_planet(p.x + half * 0.4, p.z * 0.95), _on_planet(p.x + half * 0.75, p.z * 0.55),
					_on_planet(p.x + half * 0.14, p.z * 0.5), _on_planet(p.x + half * 0.14, -20.0)])
	return PackedVector2Array([_on_planet(p.x - half, -20.0), _on_planet(p.x, p.z), _on_planet(p.x + half, -20.0)])


## The six zones on the round planet: a tick out from the rim at each border, each zone's
## name beyond the air over its middle, the destination's stretch of rim bright with its
## name bright, and a bright dot on the rim where the dotted line comes down.
const ZONE_FONT := 9               # in the canvas's own px, as the HUD's words are: the same size on a phone as on a desk
func _draw_zones(centre: Vector2, radius: float, px: float) -> void:
	var t := Game.t
	var font := ThemeDB.fallback_font
	var w := Zones.width(def.ring_px)
	var unit := px * get_viewport().get_stretch_transform().get_scale().x      # one px of the 480 x 270 canvas, in world px
	var out := def.atmo_height + 14.0 * unit             # the names stand clear of the air
	for z in Zones.COUNT:
		var from := (zone_first + z * w) / radius            # angles round from the pad
		var chosen := z == destination
		var edge := _on_planet(from, 0.0)
		_planet.draw_line(edge, edge + (edge - centre).normalized() * 36.0 * px, t.color_line, 3.0 * px)
		if chosen:
			var a0 := (_on_planet(from, 0.0) - centre).angle()
			_planet.draw_arc(centre, radius, a0, a0 + w / radius, 48, t.color_astronaut, 8.0 * px)
		var mid := _on_planet(from + w * 0.5 / radius, out)
		var words := Zones.title(z) + (" (FULL)" if z < full.size() and full[z] else "")
		var size := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ZONE_FONT)
		_planet.draw_set_transform(mid, 0.0, Vector2(unit, unit))
		_planet.draw_string(font, Vector2(-size.x * 0.5, size.y * 0.3), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ZONE_FONT, t.color_astronaut if chosen else t.color_line)
		_planet.draw_set_transform(Vector2.ZERO)
	if lands_x != INF:
		var at := _on_planet(lands_x / radius, 0.0)
		_planet.draw_circle(at, 9.0 * px, t.color_astronaut)
		_planet.draw_arc(at, 16.0 * px, 0.0, TAU, 20, t.color_astronaut, 3.0 * px)


## The zone under a point of the screen's world, on the round planet: any point from the
## planet's middle out to a little beyond its air. -1: off the planet.
func zone_at(world: Vector2) -> int:
	var rel := world - Vector2(ship_x, def.radius())
	if rel.length() > def.radius() + def.atmo_height * 2.0:
		return -1
	var angle := atan2(rel.x, -rel.y) + ship_x / def.radius()      # round from the pad, as _on_planet takes it
	return Zones.of(def.ring_px, zone_first, angle * def.radius())


## The fuel clouds in view: each a bright knot of three rings round a bright heart, slowly
## breathing, big enough to steer for. One that has been scooped is a faint ring that
## closes as it grows back. The same clouds every lap of the ring.
func _draw_fuel_clouds(on: Node2D, view: Rect2) -> void:
	if fuel_clouds == null:
		return
	var t := Game.t
	var r := def.cloud_radius
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 400.0)
	for i in fuel_clouds.places.size():
		var p := fuel_clouds.places[i]
		var x := p.x + roundf((view.get_center().x - p.x) / def.ring_px) * def.ring_px      # the lap of it nearest the view
		var at := Vector2(x, -p.y)
		if not view.grow(r).has_point(at):
			continue
		if not fuel_clouds.there(i):
			on.draw_arc(at, r * 0.5, -PI * 0.5, -PI * 0.5 + TAU * fuel_clouds.grown(def, i), 24, Color(t.color_line, 0.5), 2.0)
			continue
		for k: Vector3 in [Vector3(-0.42, 0.12, 0.5), Vector3(0.4, 0.16, 0.46), Vector3(0.0, -0.2, 0.62)]:
			var c := at + Vector2(k.x, k.y) * r
			on.draw_circle(c, k.z * r, Color(t.color_astronaut, 0.10 + 0.05 * beat))
			on.draw_arc(c, k.z * r, 0.0, TAU, 32, Color(t.color_astronaut, 0.9), 3.0)
		on.draw_circle(at, r * (0.16 + 0.05 * beat), t.color_astronaut)


## The clouds of one band that are in view, either the ones behind the ship or the ones in front.
func _draw_clouds(on: Node2D, view: Rect2, b: int, front: bool) -> void:
	var band := CLOUD_BANDS[b]
	var cell: float = band[2]
	var s: float = band[4]
	var drift: float = band[6]
	# A distant band slides along with the camera, sideways only: its clouds keep their heights.
	var shift := Vector2(view.get_center().x * (1.0 - drift), 0.0)
	var tint := Color(1.0, 1.0, 1.0, 0.5) if front else (Color(1.0, 1.0, 1.0, 0.45) if drift < 1.0 else Color.WHITE)
	var slots: Array = _clouds[b]
	for slot in range(floori((view.position.x - shift.x) / cell) - 1, floori((view.end.x - shift.x) / cell) + 1):
		var c: Array = slots[posmod(slot, slots.size())]
		if c.is_empty() or c[3] != front:
			continue
		var tex: ImageTexture = _cloud_tex[band[5]][c[2]]
		var size := Vector2(tex.get_size()) * s
		var at := Vector2(slot * cell + float(c[0]), -float(c[1]) - size.y) + shift
		if at.y < view.end.y and at.y + size.y > view.position.y:
			on.draw_texture_rect(tex, Rect2(at, size), false, tint)


## One outline cloud: rows of overlapping puffs on a flat base. More than one tier stacks
## narrower rows on top, for a tall cloud.
func _cloud_image(rng: RandomNumberGenerator, w: int, h: int, tiers: int, fill: Color, line: Color) -> Image:
	var mask := BitMap.new()
	mask.create(Vector2i(w, h))
	var tier_h := h / float(tiers)
	var centre := w * rng.randf_range(0.4, 0.6)
	for tier in tiers:
		var base := h - 3 - int(tier * tier_h * 0.8)
		var half := w * 0.5 * (1.0 - 0.3 * tier)             # each tier is narrower than the one below
		var x := centre - half
		var end := centre + half
		while x < end:
			var r := minf(rng.randf_range(tier_h * 0.3, tier_h * 0.52), base * 0.5)
			# lower puffs toward the ends, so the cloud tapers
			var edge := minf(x + r - (centre - half), end - x - r) / half
			r = maxf(r * clampf(0.45 + edge * 1.3, 0.45, 1.0), 6.0)
			var c := Vector2(clampf(x + r, r + 2.0, w - r - 2.0), base - r)
			for py in range(maxi(int(c.y - r), 0), base):
				for px in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, w)):
					if Vector2(px + 0.5, py + 0.5).distance_squared_to(c) <= r * r:
						mask.set_bit(px, py, true)
			x += r * rng.randf_range(0.8, 1.3)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var body := Color(fill, 0.9)
	for py in h:
		for px in w:
			if not mask.get_bit(px, py):
				continue
			var inside := true
			for o: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2)]:
				var q := Vector2i(px, py) + o
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or not mask.get_bit(q.x, q.y):
					inside = false
			img.set_pixel(px, py, body if inside else line)
	return img


## A high, thin cloud: a few long strokes, each fading at its ends.
func _streak_image(rng: RandomNumberGenerator, w: int, line: Color) -> Image:
	var h := 22
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for i in rng.randi_range(3, 5):
		var y := rng.randi_range(1, h - 4)
		var x0 := rng.randi_range(0, w / 2)
		var length := rng.randi_range(w / 4, w - x0)
		var thick := rng.randi_range(1, 2)
		for px in range(x0, x0 + length):
			var a := clampf(minf(px - x0, x0 + length - px) / 24.0, 0.0, 1.0) * 0.75
			for k in thick:
				img.set_pixel(px, y + k, Color(line, a))
	return img


func _draw_ground() -> void:
	var view := _view()
	for b in CLOUD_BANDS.size():
		_draw_clouds(_front, view, b, true)
	if view.end.y <= (-def.ground_top if ground.is_valid() else 0.0):      # the real ground stands above the line in places
		return
	var t := Game.t
	var pad_x := roundf(view.get_center().x / def.ring_px) * def.ring_px      # once per lap of the ring
	var here := 0
	if not looks.is_empty():                         # a planet of zones: a landing ground at every zone's middle; the one nearest the view is drawn (no two are ever in view together)
		for z in Zones.COUNT:
			var x := _ground_x(z, view.get_center().x)
			if z == 0 or absf(x - view.get_center().x) < absf(pad_x - view.get_center().x):
				pad_x = x
				here = z
	var pit := Rect2(TRENCH.position + Vector2(pad_x, 0.0), TRENCH.size)
	if ground.is_valid():
		_draw_real_ground(view, pit)
	else:
		# Ground: opaque, so neither stars nor flames show through it. Everything but the pit.
		for r: Rect2 in [
				Rect2(view.position.x, 0.0, pit.position.x - view.position.x, view.end.y),
				Rect2(pit.end.x, 0.0, view.end.x - pit.end.x, view.end.y),
				Rect2(pit.position.x, pit.end.y, pit.size.x, view.end.y - pit.end.y)]:
			if r.size.x > 0.0 and r.size.y > 0.0:
				_front.draw_texture_rect_region(_dither, r, r)
		_front.draw_rect(Rect2(view.position.x, 0.0, pit.position.x - view.position.x, 2.0), t.color_line)
		_front.draw_rect(Rect2(pit.end.x, 0.0, view.end.x - pit.end.x, 2.0), t.color_line)
	# Launch pad: a slab let into the ground on each side of the pit
	for slab: Rect2 in [
			Rect2(pad_x - PAD_HALF, 0.0, PAD_HALF + TRENCH.position.x, PAD_DEEP),
			Rect2(pit.end.x, 0.0, PAD_HALF - TRENCH.end.x, PAD_DEEP)]:
		_front.draw_rect(slab, t.color_bg)
		_front.draw_rect(Rect2(slab.position, Vector2(slab.size.x, 2.0)), t.color_astronaut)
		_front.draw_rect(Rect2(slab.position.x, slab.end.y - 1.0, slab.size.x, 1.0), t.color_line)
		for i in int(slab.size.x / 16.0):
			_front.draw_rect(Rect2(slab.position.x + (i + 1) * 16.0 - 1.0, 2.0, 1.0, PAD_DEEP - 3.0), t.color_line)
	# The pit's walls and floor
	_front.draw_rect(Rect2(pit.position.x - 2.0, 0.0, 2.0, pit.size.y + 2.0), t.color_line)
	_front.draw_rect(Rect2(pit.end.x, 0.0, 2.0, pit.size.y + 2.0), t.color_line)
	_front.draw_rect(Rect2(pit.position.x, pit.end.y, pit.size.x, 2.0), t.color_line)
	if not looks.is_empty():                         # the ground's beacon: a mast at each end of the pad, a light on top, the zone's name beside the east one
		var lit := 0.5 + 0.5 * sin(Game.now() * 5.0)
		for side: float in [-1.0, 1.0]:
			var foot := Vector2(pad_x + side * (PAD_HALF + 14.0), 0.0)
			_front.draw_line(foot, foot + Vector2(0.0, -BEACON_TALL), t.color_line, 2.0)
			_front.draw_line(foot + Vector2(-8.0, 0.0), foot + Vector2(0.0, -24.0), t.color_line, 1.0)
			_front.draw_line(foot + Vector2(8.0, 0.0), foot + Vector2(0.0, -24.0), t.color_line, 1.0)
			_front.draw_circle(foot + Vector2(0.0, -BEACON_TALL - 5.0), 5.0, Color(t.color_astronaut, lit if here != destination else 1.0))
			_front.draw_arc(foot + Vector2(0.0, -BEACON_TALL - 5.0), 9.0, 0.0, TAU, 16, Color(t.color_astronaut, 0.5 * lit), 1.5)
		var font := ThemeDB.fallback_font
		var words := Zones.title(here)
		_front.draw_string(font, Vector2(pad_x + PAD_HALF + 30.0, -BEACON_TALL + 2.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, t.color_astronaut if here == destination else t.color_line)      # beside the east mast's light: clear of the ship and of the buttons at the foot of the screen


## The real ground (tech spec M5 step 23b): each column of the digging world as high as it
## stands there now, hills, landforms and border ridges alike, as one opaque body with a
## line along its top. The pad's pit is left open, as on the flat ground. Then a mark on
## every ship that stands in the open.
const MAX_COLUMNS := 200
func _draw_real_ground(view: Rect2, pit: Rect2) -> void:
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var first := floori(view.position.x / tile)
	var last := floori(view.end.x / tile)
	# Zoomed out for the planet view, thousands of columns are on screen at a pixel or less
	# each: one column in `stride` is asked for and drawn, MAX_COLUMNS at most (Joey,
	# 2026-11-23: "When I hit m to see the large map when flying there was a lot of stutter").
	var stride := maxi(1, ceili((last - first) / float(MAX_COLUMNS)))
	first = floori(float(first) / stride) * stride       # the same columns every frame, so the outline does not swim
	var run_from := first
	var run_h := float(ground.call(first, stride > 1))
	var before := run_h                              # the run to the west's height, for the step between them
	for i in range(first + stride, last + stride + 1, stride):
		var h := float(ground.call(i, stride > 1)) if i <= last else INF
		if h == run_h:
			continue
		var x0 := run_from * tile
		var x1 := i * tile
		for r: Rect2 in [
				Rect2(x0, -run_h, minf(x1, pit.position.x) - x0, view.end.y + run_h),
				Rect2(maxf(x0, pit.end.x), -run_h, x1 - maxf(x0, pit.end.x), view.end.y + run_h),
				Rect2(maxf(x0, pit.position.x), pit.end.y, minf(x1, pit.end.x) - maxf(x0, pit.position.x), view.end.y - pit.end.y)]:
			if r.size.x > 0.0 and r.size.y > 0.0:
				_front.draw_texture_rect_region(_dither, r, r)
				if r.position.y < pit.end.y:
					_front.draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), t.color_line)
		if run_from > first and before != run_h:         # the step up or down from the run before
			_front.draw_rect(Rect2(x0 - 1.0, -maxf(before, run_h), 2.0, absf(before - run_h) + 2.0), t.color_line)
		before = run_h
		run_from = i
		run_h = h
	for x: float in open_ships:
		var at := x + roundf((view.get_center().x - x) / def.ring_px) * def.ring_px
		if at < view.position.x - 40.0 or at > view.end.x + 40.0:
			continue
		var foot := Vector2(at, -float(ground.call(floori(at / tile), false)))
		var shape := PackedVector2Array([foot + Vector2(-12.0, -2.0), foot + Vector2(0.0, -44.0), foot + Vector2(12.0, -2.0)])
		_front.draw_colored_polygon(shape, t.color_bg)
		_front.draw_polyline(PackedVector2Array([shape[0], shape[1], shape[2], shape[0]]), t.color_astronaut, 2.0)
		_front.draw_string(ThemeDB.fallback_font, foot + Vector2(18.0, -30.0), "YOUR SHIP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, t.color_astronaut)
