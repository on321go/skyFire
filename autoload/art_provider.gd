extends Node
## ArtProvider: every texture in the game, by id, plus the shared TileSet (tech spec section 5).
## This implementation draws everything in code at start-up. A sprite-sheet provider can
## replace it later without touching callers.

const TILE_ATLAS := &"tile_atlas"
const CRACKS := &"cracks"
const BG_STARS := &"bg_stars"
const BG_FAR := &"bg_far"
const BG_NEAR := &"bg_near"
const GLINT := &"glint"
const ZAPPER := &"zapper"
const ZAPPER_HIT := &"zapper_hit"     # the same frames all in white: flashed while the beam is on it
const STRIDER := &"strider"
const STRIDER_HIT := &"strider_hit"
const ROLLER := &"roller"
const ROLLER_HIT := &"roller_hit"
const LURE := &"lure"
const LURE_HIT := &"lure_hit"
const MAGPIE := &"magpie"
const MAGPIE_HIT := &"magpie_hit"
const CLINGER := &"clinger"
const CLINGER_HIT := &"clinger_hit"
const BURROWER := &"burrower"
const BURROWER_HIT := &"burrower_hit"
const DRONE := &"drone"               # DroneBuilder: two frames, eye open and blinking
const GENERATOR := &"generator"       # GeneratorBuilder: two frames, lamp bright and dim
const FABRICATOR := &"fabricator"     # FabricatorBuilder: the machine, its sockets empty
const CRATE := &"crate"               # CrateBuilder: one frame for each of the crashed ship's sections

const SHIP_AS_PARTS := true           # a built ship is drawn as its parts' own pictures side by side (ship_picture); false: fused into one hull
const BG_WIDTH := 1216      # must divide ring_px * each layer's scroll scale (see surface/background.gd)

## What wreck_art() returns for a cell no hull section draws in.
const WRECK_NONE := Vector3i(-1, 0, 0)


## One placed hull section's art, cut into tiles: a TileSet source of its own.
class WreckArt extends RefCounted:
	var source: int             # TileSet source id
	var origin: Vector2i        # world cell of the art's top-left tile (x canonical)
	var size: Vector2i          # in tiles; larger than the section's footprint (fins, bells, legs)
	var has: PackedByteArray    # size.x * size.y, 1 where the tile has anything drawn in it


var _textures: Dictionary[StringName, Texture2D] = {}
var _section_tex: Dictionary[StringName, Texture2D] = {}     # each hull section upright, for when the drones carry it
var _section_core: Dictionary[StringName, Rect2] = {}        # where its hull (footprint) is in that picture, px
var _tileset: TileSet
var _wrecks: Array[WreckArt] = []
var _space_near: Dictionary[Vector2i, Array] = {}     # space: chunk -> the placements' art that reaches into it (wreck_art)
var _ship: WreckArt                    # the whole ship where it is assembled; drawn only once it is
var _ship_only: Array[WreckArt] = []
var _ship_tex: Texture2D               # the whole ship's picture, for the Constructor
var _ship_origin := Vector2i.ZERO      # where its top-left hull cell is in that picture, px
var _parked: Dictionary[int, WreckArt] = {}     # the ships standing on berths (Game.parked), by TileSet source
var _parked_made := 0                  # how many have had art made this run: each gets a source of its own, never used again
var _parked_tex: Dictionary[int, Texture2D] = {}      # and each one's whole picture, for its Constructor and for the drones carrying it
var _parked_origin: Dictionary[int, Vector2i] = {}
## The build pad's ship is being carried in by the drones (Drones.move_to_pad): not drawn until it is set down.
var pad_hidden := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(Game.t.color_bg)
	var atlas := ImageTexture.create_from_image(
		TileAtlasBuilder.build_image(Game.tile_defs, Game.t.color_line, Game.t.color_dim, Game.t.color_astronaut, Game.t.color_bg))
	_textures[TILE_ATLAS] = atlas
	_tileset = TileAtlasBuilder.build_tileset(atlas, Game.tile_defs)
	for look in AstronautSpriteBuilder.LOOK_COUNT:
		_textures[_astronaut_id(look)] = ImageTexture.create_from_image(
			AstronautSpriteBuilder.build_image(look, Game.t.color_astronaut, Game.t.color_line, Game.t.color_bg))
		_textures[_arm_id(look)] = ImageTexture.create_from_image(
			AstronautSpriteBuilder.arm_image(look, Game.t.color_astronaut, Game.t.color_line, Game.t.color_bg))
	_textures[CRACKS] = ImageTexture.create_from_image(CrackBuilder.build_image(Game.t.color_line))
	var t := Game.t
	var far_line := t.color_dim.lerp(t.color_line, 0.35)       # distance: the far ridge is fainter
	_textures[BG_STARS] = ImageTexture.create_from_image(
		BackgroundBuilder.stars(Vector2i(BG_WIDTH, 512), 420, 11, t.color_line, t.color_dim))
	_textures[BG_FAR] = ImageTexture.create_from_image(
		BackgroundBuilder.ridge(BG_WIDTH, 128, 21, 70, 124, 30, 40, 90, far_line, t.color_dim.darkened(0.35), t.color_bg))
	_textures[BG_NEAR] = ImageTexture.create_from_image(
		BackgroundBuilder.ridge(BG_WIDTH, 80, 22, 34, 76, 14, 28, 64, t.color_line.darkened(0.25), t.color_dim, t.color_bg))
	_textures[GLINT] = ImageTexture.create_from_image(TileAtlasBuilder.glint_image(t.color_astronaut))
	_textures[STRIDER] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.STRIDER, t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[STRIDER_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.STRIDER, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[ROLLER] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.ROLLER, t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[ROLLER_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.ROLLER, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[LURE] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.LURE, t.color_line, t.color_astronaut, t.color_dim, t.color_bg, t.color_epic))
	_textures[LURE_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.LURE, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg, t.color_astronaut))
	_textures[MAGPIE] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.MAGPIE, t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[MAGPIE_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.MAGPIE, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[CLINGER] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.CLINGER, t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[CLINGER_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.CLINGER, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[BURROWER] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.BURROWER, t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[BURROWER_HIT] = ImageTexture.create_from_image(CreatureBuilder.sheet(CreatureBuilder.BURROWER, t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[ZAPPER_HIT] = ImageTexture.create_from_image(CreatureBuilder.zapper_image(t.color_astronaut, t.color_astronaut, t.color_astronaut, t.color_bg))
	_textures[ZAPPER] = ImageTexture.create_from_image(CreatureBuilder.zapper_image(t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[DRONE] = ImageTexture.create_from_image(DroneBuilder.image(t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[GENERATOR] = ImageTexture.create_from_image(GeneratorBuilder.image(t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[FABRICATOR] = ImageTexture.create_from_image(FabricatorBuilder.image(t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	_textures[CRATE] = ImageTexture.create_from_image(CrateBuilder.image(t.color_line, t.color_astronaut, t.color_dim, t.color_bg))
	for kind in Pack.RESOURCES:
		_textures[_resource_id(kind)] = ImageTexture.create_from_image(ItemIconBuilder.resource_image(kind, t.color_line, t.color_astronaut))
		_textures[StringName("pickup_%s" % kind)] = ImageTexture.create_from_image(ItemIconBuilder.resource_pickup_image(kind, t.color_line, t.color_astronaut, t.color_bg))
	# The world's own art now, unless the slot picker is about to choose the world: that is
	# the game run in the ordinary way with saves on. A tool or a test (run with -s) or a
	# headless boot has no picker: its world is seed 1, here and now, as it always was.
	var by_script := "-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args()
	if by_script or not Game.saves_enabled:
		ensure_world()


## The art that belongs to one world (its buried sections and sites, the ship on its pad):
## built once, for Game.world_seed as it is then. In the game that is when the slot picker
## has chosen a slot (Save.open_slot; tech spec M5 section 9), after this node is ready;
## otherwise at the end of _ready. Nothing happens before this node is ready.
var _world_built := false
func ensure_world() -> void:
	if _world_built or _tileset == null:
		return
	_world_built = true
	_build_wrecks()


## The world's own art is thrown away, so ensure_world can make another world's (the slot
## picker opening another slot: Save.leave_game). Every TileSet source but the ground's
## own (0) is one of this world's: its sections and sites, the pad's ship, the parked ships.
## No scene of the world may be running: its chunks draw from those sources.
func forget_world() -> void:
	if _tileset == null:
		return
	for i in range(_tileset.get_source_count() - 1, -1, -1):
		var id := _tileset.get_source_id(i)
		if id != 0:
			_tileset.remove_source(id)
	_wrecks.clear()
	_space_near.clear()
	_ship = null
	_ship_only.clear()
	_ship_tex = null
	_ship_origin = Vector2i.ZERO
	_parked.clear()
	_parked_tex.clear()
	_parked_origin.clear()
	_section_tex.clear()
	_section_core.clear()
	pad_hidden = false
	_world_built = false


## Draws each placed hull section (Structures) turned the way it lies, and adds it to the
## TileSet as its own source: one tile per 16 px of the picture, with collision on the tiles
## the section's footprint fills. Built for Game.world_seed, once (ensure_world). The last source is
## the whole ship, standing where the drones assemble it (Structures.ship_cell): its tiles
## are only asked for once it is assembled.
func _build_wrecks() -> void:
	var t := Game.t
	var specs := ShipSpecs.anvil_sections()
	var placements := Game.edits.sampler.structures.placements
	for i in placements.size():
		var p := placements[i]
		var spec: Dictionary = {}
		for s in specs:
			if s["id"] == p.part:
				spec = s
		if Game.edits.sampler.structures.site(i):                    # a buried site: a part of the kit, the pod or the loot wreck
			spec = ShipSpecs.drawn(ShipSpecs.site_spec(p.part))
		var img := ShipSpecs.picture(spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400 + i)
		_section_tex[p.id] = ImageTexture.create_from_image(img)
		_section_core[p.id] = Rect2(ShipSpecs.origin_px(spec), Vector2(ShipSpecs.footprint(spec)["size"]) * WorldCoords.TILE_PX)
		_wrecks.append(_add_art(spec, img, i + 1, p.cell, p.size, p.solid, p.turns, p.flip))
	if Game.planet.space != null:
		return                                       # space: its derelicts and ship pieces are drawn (M6 step 12); no ship stands there
	rebuild_ship()
	rebuild_parked()


## Art for every ship standing on a berth that has none yet (a loaded game's).
func rebuild_parked() -> void:
	if _tileset == null or not _world_built:
		return                                       # ensure_world ends by calling this
	for s in Game.parked:
		add_parked(s)


## A parked ship's picture, cut into tiles as a TileSet source of its own, standing on its
## berth (LandingGrounds.ship_cell, raised by the rows of engine that hang under its hull).
## Sets its `cell` and `art`. Its tiles are the caller's to set (Game.park) or already in
## the save's edits.
func add_parked(s: StandingShip) -> void:
	if _tileset == null or not _world_built or s.art >= 0 or Game.planet.space != null:
		return
	var whole := s.plan.spec()
	var fp := ShipSpecs.footprint(whole)
	var picture := ship_picture(s.plan)
	var img: Image = picture["image"]
	var origin: Vector2i = picture["origin"]
	if s.place == StandingShip.OPEN:                 # in the open: where it came down, and from then on where it stands
		if not s.placed:
			s.cell = Game.open_cell(s.col, fp["size"], _hang(img, origin, fp["size"]))
			s.placed = true
	else:
		s.cell = LandingGrounds.ship_cell(Game.planet, s.zone, s.place, fp["size"], Game.edits.sampler, _hang(img, origin, fp["size"]))
	_parked_made += 1
	s.art = Game.edits.sampler.structures.placements.size() + 1 + _parked_made
	_parked[s.art] = _add_art(whole, img, s.art, s.cell, fp["size"], fp["solid"], 0, false, origin)
	_parked_tex[s.art] = ImageTexture.create_from_image(img)
	_parked_origin[s.art] = origin


## How many rows of a ship's picture hang under its footprint: its engines.
static func _hang(img: Image, origin: Vector2i, fp_size: Vector2i) -> int:
	var tile := WorldCoords.TILE_PX
	return maxi(0, ceili((img.get_height() - origin.y - fp_size.y * tile) / float(tile)))


## Where a ship of this plan stands on the build pad: its footprint's top-left tile.
func pad_cell(plan: ShipPlan) -> Vector2i:
	var fp := ShipSpecs.footprint(plan.spec())
	var picture := ship_picture(plan)
	return LandingGrounds.ship_cell(Game.planet, Game.fabricator.zone, StandingShip.BUILD, fp["size"], Game.edits.sampler, _hang(picture["image"], picture["origin"], fp["size"]))


## The picture of the ship in hand (Game.ship_now), for its Constructor: a parked ship's
## own, else the build pad's.
func ship_texture_now() -> Texture2D:
	var s := Game.hand
	return _parked_tex[s.art] if s != null and Game.parked.has(s) and _parked_tex.has(s.art) else _ship_tex


## A parked ship's whole picture and where its top-left hull cell is in it, px.
func parked_texture(s: StandingShip) -> Texture2D:
	return _parked_tex.get(s.art)


func parked_origin(s: StandingShip) -> Vector2i:
	return _parked_origin.get(s.art, Vector2i.ZERO)


## Draws the ship of Game.plan as one hull and makes it the ship's TileSet source, in
## place of whatever ship was there, standing where that plan stands on the pad
## (Structures.ship_cell_for). At start-up, and whenever a ship is about to be built: a
## big hull takes a quarter of a second to draw, so never while one stands (no cell may be
## using the source that is replaced) and never every frame.
func rebuild_ship() -> void:
	if _tileset == null:
		return                                       # not ready yet
	if not _world_built:
		ensure_world()                               # which ends by drawing the ship
		return
	if Game.planet.space != null:
		return
	var t := Game.t
	var placements := Game.edits.sampler.structures.placements
	var whole := Game.pad_plan().spec()
	var fp := ShipSpecs.footprint(whole)
	var picture := ship_picture(Game.pad_plan())
	var whole_img: Image = picture["image"]
	_ship_tex = ImageTexture.create_from_image(whole_img)
	_ship_origin = picture["origin"]
	var source := placements.size() + 1
	if _tileset.has_source(source):
		_tileset.remove_source(source)
	_ship = _add_art(whole, whole_img, source, LandingGrounds.ship_cell(Game.planet, Game.fabricator.zone, StandingShip.BUILD, fp["size"], Game.edits.sampler, _hang(whole_img, _ship_origin, fp["size"])), fp["size"], fp["solid"], 0, false, _ship_origin)
	_ship_only = [_ship]
	_ship_only.append_array(_wrecks.slice(Structures.SECTIONS))     # the sites are never part of it


## A ship's picture: {"image", "origin" (where its top-left hull cell is in the image, px)}.
## SHIP_AS_PARTS: every part's own picture, laid where the part is (mirrored if it is
## flipped), so the parts stay themselves when they are fitted together (Joey, 2026-11-21:
## "I also really like seeing the individual parts as they are ... Let try keeping all the
## parts looking individual when you build"). Otherwise the plan drawn as one hull, with one
## outline and panelling across the seams (HullBuilder on ShipPlan.spec), as it was.
func ship_picture(plan: ShipPlan) -> Dictionary:
	var t := Game.t
	if not SHIP_AS_PARTS:
		var whole := plan.spec()
		return {"image": HullBuilder.build(whole, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 400), "origin": HullBuilder.origin_px(whole)}
	var from := plan.bounds().position
	var pieces: Array = []                           # [image, where its top-left goes, measured from the top-left hull cell]
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for p in plan.parts:
		var img := section_texture(p.id).get_image()
		var core := Rect2i(section_core(p.id))
		if p.flip:
			img.flip_x()
			core.position.x = img.get_width() - core.end.x
		if p.flip_v:
			img.flip_y()
			core.position.y = img.get_height() - core.end.y
		var at := (p.at - from) * HullBuilder.CELL - core.position + Vector2i(HullBuilder.CELL / 2 if p.half else 0, 0)
		pieces.append([img, at])
		lo = lo.min(at)
		hi = hi.max(at + img.get_size())
	var out := Image.create_empty(hi.x - lo.x, hi.y - lo.y, false, Image.FORMAT_RGBA8)
	for piece: Array in pieces:
		var img: Image = piece[0]
		out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(piece[1]) - lo)
	return {"image": out, "origin": -lo}


## The whole ship's picture and where its top-left hull cell is in it, px.
func ship_origin() -> Vector2i:
	return _ship_origin


## One hull picture cut into tiles as a TileSet source, its footprint's top-left at `cell`.
func _add_art(spec: Dictionary, img: Image, source: int, cell: Vector2i, fp_size: Vector2i, solid: PackedByteArray, turns: int, flip: bool, core_at: Vector2i = Vector2i(-1, -1)) -> WreckArt:
	var tile := WorldCoords.TILE_PX
	var half := tile * 0.5
	var box := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	# Onto a canvas that is whole tiles in size, with the core's corner on a tile corner.
	var o := ShipSpecs.origin_px(spec) if core_at.x < 0 else core_at       # where the core's corner is in the picture
	var off := Vector2i(posmod(-o.x, tile), posmod(-o.y, tile))
	var size := Vector2i(ceili((img.get_width() + off.x) / float(tile)), ceili((img.get_height() + off.y) / float(tile))) * tile
	var canvas := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), off)
	var core := Rect2i(o + off, Vector2i(ShipSpecs.footprint(spec)["size"]) * tile)   # the footprint, in canvas pixels
	# The same mirror and quarter turns as Structures.turned.
	if flip:
		canvas.flip_x()
		core.position.x = size.x - core.end.x
	for k in turns:
		canvas.rotate_90(CLOCKWISE)
		core = Rect2i(size.y - core.end.y, core.position.x, core.size.y, core.size.x)
		size = Vector2i(size.y, size.x)
	assert(core.size == fp_size * tile, "section art and footprint disagree")
	var art := WreckArt.new()
	art.source = source
	art.size = size / tile
	art.origin = WorldCoords.wrap_cell(cell - core.position / tile, Game.planet.ring_tiles())
	art.has.resize(art.size.x * art.size.y)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(canvas)
	src.texture_region_size = Vector2i(tile, tile)
	_tileset.add_source(src, art.source)
	for ay in art.size.y:
		for ax in art.size.x:
			if canvas.get_region(Rect2i(ax * tile, ay * tile, tile, tile)).is_invisible():
				continue
			art.has[ay * art.size.x + ax] = 1
			src.create_tile(Vector2i(ax, ay))
			var f := Vector2i(ax, ay) - core.position / tile          # this tile in the footprint grid
			if f.x >= 0 and f.y >= 0 and f.x < fp_size.x and f.y < fp_size.y and solid[f.y * fp_size.x + f.x] != 0:
				var td := src.get_tile_data(Vector2i(ax, ay), 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, box)
	return art


## The whole ship's picture.
func ship_texture() -> Texture2D:
	return _ship_tex


## A hull section's whole picture, upright as the ship's plan has it (not as it lies).
func section_texture(id: StringName) -> Texture2D:
	_draw_part_once(id)
	return _section_tex[id]


## A part's shape in flat white, to be tinted: wherever its picture is not clear. For a
## small picture of a whole ship (the fabricator's list), whose lines would not survive.
var _silhouette: Dictionary[StringName, Texture2D] = {}
func section_silhouette(id: StringName) -> Texture2D:
	if not _silhouette.has(id):
		var img := section_texture(id).get_image()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					img.set_pixel(x, y, Color.WHITE)
		_silhouette[id] = ImageTexture.create_from_image(img)
	return _silhouette[id]


## A whole ship's picture brought down to `k` of its size (the fabricator's blueprint, about
## three eighths) so that its lines survive: a pixel of the small picture is line if any
## pixel it stands for is, so his thin outlines stay unbroken where plain shrinking drops
## them. Fainter lines count only where they fill half of it.
var _small: Dictionary[StringName, Texture2D] = {}
var _small_k := 0.0
func section_small(id: StringName, k: float) -> Texture2D:
	if not is_equal_approx(k, _small_k):
		_small.clear()
		_small_k = k
	if not _small.has(id):
		var t := Game.t
		var img := section_texture(id).get_image()
		var size := Vector2i((Vector2(img.get_size()) * k).round())
		var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		for y in size.y:
			for x in size.x:
				var from := Vector2i(floori(x / k), floori(y / k))
				var to := Vector2i(mini(img.get_width(), ceili((x + 1) / k)), mini(img.get_height(), ceili((y + 1) / k)))
				var solid := 0
				var faint := 0
				var best := 0                            # 1 line, 2 bright
				for sy in range(from.y, to.y):
					for sx in range(from.x, to.x):
						var c := img.get_pixel(sx, sy)
						if c.a < 0.5:
							continue
						solid += 1
						if c.is_equal_approx(t.color_astronaut):
							best = 2
						elif c.is_equal_approx(t.color_line):
							best = maxi(best, 1)
						elif c.is_equal_approx(t.color_dim):
							faint += 1
				var n := (to.x - from.x) * (to.y - from.y)
				if best == 2:
					out.set_pixel(x, y, t.color_astronaut)
				elif best == 1:
					out.set_pixel(x, y, t.color_line)
				elif solid * 2 >= n:
					out.set_pixel(x, y, t.color_dim if faint * 2 >= n else t.color_bg)
		_small[id] = ImageTexture.create_from_image(out)
	return _small[id]


## A part that is never in the ground (the test kit) is drawn the first time it is asked for.
func _draw_part_once(id: StringName) -> void:
	if _section_tex.has(id):
		return
	var t := Game.t
	var spec := ShipSpecs.drawn(ShipSpecs.library()[id])
	_section_tex[id] = ImageTexture.create_from_image(ShipSpecs.picture(spec, t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 500))
	_section_core[id] = Rect2(ShipSpecs.origin_px(spec), Vector2(ShipSpecs.footprint(spec)["size"]) * WorldCoords.TILE_PX)


## Where the section's hull is inside section_texture(id), in px.
func section_core(id: StringName) -> Rect2:
	_draw_part_once(id)
	return _section_core[id]


## The cells a placed section's art covers (its footprint and what hangs off it).
## `index` one past the last placement is the assembled ship.
func wreck_rect(index: int) -> Rect2i:
	if _parked.has(index + 1):                       # a ship on a berth: its source is its index and one, as every art's is
		return Rect2i(_parked[index + 1].origin, _parked[index + 1].size)
	var w := _ship if index >= _wrecks.size() else _wrecks[index]
	return Rect2i(w.origin, w.size) if w != null else Rect2i()


## True for the TileSet source that is the assembled ship (always shown, never hidden as ground).
func is_ship_art(source: int) -> bool:
	return (_ship != null and source == _ship.source) or _parked.has(source)


## The hull-section art tile that belongs at a world cell (x wraps): (TileSet source,
## atlas x, atlas y), or WRECK_NONE. Covers footprint tiles and the parts that hang off them.
func wreck_art(cell: Vector2i) -> Vector3i:
	var ring := Game.planet.ring_tiles()
	var all: Array[WreckArt] = []
	for s in Game.parked:                            # the ships on the berths, wherever the pad's has got to
		if _parked.has(s.art) and not s.arriving:
			all.append(_parked[s.art])
	if Game.planet.space != null:                    # space: every placement is a site, and no ship stands. Those near this chunk only
		var chunk := WorldCoords.cell_to_chunk(cell)
		if not _space_near.has(chunk):
			var by: Array[WreckArt] = []
			var box := Rect2i(WorldCoords.chunk_to_cell(chunk), Vector2i(WorldCoords.CHUNK_TILES, WorldCoords.CHUNK_TILES))
			for w in _wrecks:
				if Rect2i(w.origin, w.size).intersects(box):
					by.append(w)
			_space_near[chunk] = by
		all = _space_near[chunk]
	elif pad_hidden:
		all.append_array(_wrecks.slice(Structures.SECTIONS))
	else:
		all.append_array(_ship_only if Game.ship_assembled() else _wrecks)     # assembled, the sections are all part of it; the sites still lie where they are
	for w in all:
		var dy := cell.y - w.origin.y
		if dy < 0 or dy >= w.size.y:
			continue
		var dx := posmod(cell.x - w.origin.x, ring)
		if dx < w.size.x and w.has[dy * w.size.x + dx] != 0:
			return Vector3i(w.source, dx, dy)
	return WRECK_NONE


## True when any section's art reaches into the square of `side` tiles whose top-left is `origin`.
func wreck_near(origin: Vector2i, side: int) -> bool:
	var ring := Game.planet.ring_tiles()
	for w: WreckArt in _wrecks + [_ship] + _parked.values():        # the ship's place too, whether or not it stands there yet
		if w == null:
			continue                                 # (space: no ship's place)
		if w.origin.y >= origin.y + side or w.origin.y + w.size.y <= origin.y:
			continue
		if posmod(w.origin.x - origin.x, ring) < side or posmod(origin.x - w.origin.x, ring) < w.size.x:
			return true
	return false


## The astronaut's sprite sheet and arm for one AstronautSpriteBuilder.Look.
func astronaut(look: int) -> Texture2D:
	return _textures[_astronaut_id(look)]


func astronaut_arm(look: int) -> Texture2D:
	return _textures[_arm_id(look)]


## A component's icon (ItemIconBuilder.SIZE square), built the first time it is asked for.
func item_icon(item: Item) -> Texture2D:
	var id := StringName("item_%s_%d" % [item.type, item.rarity])
	if not _textures.has(id):
		_textures[id] = ImageTexture.create_from_image(
			ItemIconBuilder.build_image(item.type, Rarity.color(Game.t, item.rarity), Game.t.color_astronaut, Game.t.color_bg))
	return _textures[id]


## A resource as it lies on the ground (ItemIconBuilder.RESOURCE_PICKUP_SIZE square).
func resource_pickup(kind: StringName) -> Texture2D:
	return _textures[StringName("pickup_%s" % kind)]


## A resource on the HUD and in the hub (ItemIconBuilder.RESOURCE_SIZE square).
## A resource's picture wherever it is counted (the HUD's pack line, the hub, the "+1"):
## the very picture that lies on the ground (Joey, 2026-11-21: "have the pack stack look
## like what is dropped in the world"). ItemIconBuilder.RESOURCE_PICKUP_SIZE square.
func resource_icon(kind: StringName) -> Texture2D:
	return resource_pickup(kind)


func _resource_id(kind: StringName) -> StringName:
	return StringName("resource_%s" % kind)


func _astronaut_id(look: int) -> StringName:
	return StringName("astronaut_%d" % look)


func _arm_id(look: int) -> StringName:
	return StringName("astronaut_arm_%d" % look)


func tileset() -> TileSet:
	return _tileset


## A look's skyline (BackgroundBuilder.Shape), far or near: today's two ridges for PEAKS;
## the others drawn the first time they are asked for.
## `wrecks`: with old ships half buried in it (PlanetDef.sky_wrecks).
func skyline(shape: int, near: bool, wrecks: bool = false) -> Texture2D:
	if shape == BackgroundBuilder.Shape.PEAKS and not wrecks:
		return _textures[BG_NEAR if near else BG_FAR]
	var id := StringName("bg_%s_%d%s" % ["near" if near else "far", shape, "_w" if wrecks else ""])
	if not _textures.has(id):
		var t := Game.t
		var line := t.color_line.darkened(0.25) if near else t.color_dim.lerp(t.color_line, 0.35)
		var dim := t.color_dim if near else t.color_dim.darkened(0.35)
		var img: Image
		if shape == BackgroundBuilder.Shape.PEAKS:
			img = (_textures[BG_NEAR if near else BG_FAR] as Texture2D).get_image()
		elif near:
			img = BackgroundBuilder.skyline(shape, BG_WIDTH, 80, 40 + shape, 30, 72, 12, line, dim, t.color_bg)
		else:
			img = BackgroundBuilder.skyline(shape, BG_WIDTH, 128, 30 + shape, 62, 122, 26, line, dim, t.color_bg)
		if wrecks:
			if _wreck_pictures.is_empty():
				for spec: Dictionary in ShipSpecs.whole_ships() + ShipSpecs.ship_pieces():
					if spec.has("image"):
						_wreck_pictures.append((load(spec["image"]) as Texture2D).get_image())
			BackgroundBuilder.add_wrecks(img, _wreck_pictures, ShipSpecs.whole_ships().size(), 2 if near else 3, 3.5 if near else 4.5,
					shape == BackgroundBuilder.Shape.SPIRES or shape == BackgroundBuilder.Shape.CAPS, 50 + shape * 2 + int(near), line, dim, t.color_bg)
		_textures[id] = ImageTexture.create_from_image(img)
	return _textures[id]


var _wreck_pictures: Array[Image] = []


func texture(id: StringName) -> Texture2D:
	assert(_textures.has(id), "ArtProvider: unknown texture id %s" % id)
	return _textures[id]
