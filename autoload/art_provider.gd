extends Node
## ArtProvider: every texture in the game, by id, plus the shared TileSet (tech spec section 5).
## This implementation draws everything in code at start-up. A sprite-sheet provider can
## replace it later without touching callers.

const TILE_ATLAS := &"tile_atlas"
const ASTRONAUT := &"astronaut"
const CRACKS := &"cracks"
const BG_STARS := &"bg_stars"
const BG_FAR := &"bg_far"
const BG_NEAR := &"bg_near"
const SHIP_ANVIL := &"ship_anvil"
const GLINT := &"glint"

const BG_WIDTH := 1216      # must divide ring_px * each layer's scroll scale (see surface/background.gd)

var _textures: Dictionary[StringName, Texture2D] = {}
var _tileset: TileSet


func _ready() -> void:
	RenderingServer.set_default_clear_color(Game.t.color_bg)
	var atlas := ImageTexture.create_from_image(
		TileAtlasBuilder.build_image(Game.tile_defs, Game.t.color_line, Game.t.color_dim, Game.t.color_astronaut))
	_textures[TILE_ATLAS] = atlas
	_tileset = TileAtlasBuilder.build_tileset(atlas, Game.tile_defs)
	_textures[ASTRONAUT] = ImageTexture.create_from_image(
		AstronautSpriteBuilder.build_image(Game.t.color_astronaut, Game.t.color_bg))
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
	_textures[SHIP_ANVIL] = ImageTexture.create_from_image(
		HullBuilder.build(ShipSpecs.anvil(), t.color_line, t.color_dim, t.color_bg, t.color_astronaut, 103))


func tileset() -> TileSet:
	return _tileset


func texture(id: StringName) -> Texture2D:
	assert(_textures.has(id), "ArtProvider: unknown texture id %s" % id)
	return _textures[id]
