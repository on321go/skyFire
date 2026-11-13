extends Node
## ArtProvider: every texture in the game, by id, plus the shared TileSet (tech spec section 5).
## This implementation draws everything in code at start-up. A sprite-sheet provider can
## replace it later without touching callers.

const TILE_ATLAS := &"tile_atlas"
const ASTRONAUT := &"astronaut"
const CRACKS := &"cracks"

var _textures: Dictionary[StringName, Texture2D] = {}
var _tileset: TileSet


func _ready() -> void:
	RenderingServer.set_default_clear_color(Game.t.color_bg)
	var atlas := ImageTexture.create_from_image(
		TileAtlasBuilder.build_image(Game.tile_defs, Game.t.color_line, Game.t.color_dim))
	_textures[TILE_ATLAS] = atlas
	_tileset = TileAtlasBuilder.build_tileset(atlas, Game.tile_defs)
	_textures[ASTRONAUT] = ImageTexture.create_from_image(
		AstronautSpriteBuilder.build_image(Game.t.color_astronaut, Game.t.color_bg))
	_textures[CRACKS] = ImageTexture.create_from_image(CrackBuilder.build_image(Game.t.color_line))


func tileset() -> TileSet:
	return _tileset


func texture(id: StringName) -> Texture2D:
	assert(_textures.has(id), "ArtProvider: unknown texture id %s" % id)
	return _textures[id]
