extends Node2D
## Ore and crystal twinkle: a few times a second a random on-screen cell is tested, and if
## it is a sparkle tile a small glint flashes on it. Cheap (no per-tile nodes, no shader),
## and it makes veins catch the eye from across the screen.

const POOL := 10

var _sprites: Array[Sprite2D] = []
var _life: PackedFloat32Array = []
var _budget: float = 0.0


func _ready() -> void:
	for i in POOL:
		var s := Sprite2D.new()
		s.texture = ArtProvider.texture(ArtProvider.GLINT)
		s.hframes = 2
		s.visible = false
		add_child(s)
		_sprites.append(s)
		_life.append(0.0)


func _process(delta: float) -> void:
	var t := Game.t
	for i in POOL:
		if _life[i] > 0.0:
			_life[i] -= delta
			_sprites[i].frame = 0 if _life[i] > t.fx_twinkle_s * 0.4 else 1
			_sprites[i].visible = _life[i] > 0.0
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var size := get_viewport_rect().size / cam.zoom
	var origin := cam.get_screen_center_position() - size * 0.5
	_budget += delta * t.fx_twinkle_per_s
	while _budget >= 1.0:
		_budget -= 1.0
		var at := origin + Vector2(randf() * size.x, randf() * size.y)
		var cell := WorldCoords.px_to_cell(at)
		if Game.tile_def(Game.tile(cell)).sparkle:
			_flash(WorldCoords.cell_to_px(cell) + Vector2(randi_range(3, 12), randi_range(3, 12)))


func _flash(at: Vector2) -> void:
	for i in POOL:
		if _life[i] <= 0.0:
			_life[i] = Game.t.fx_twinkle_s
			_sprites[i].position = at
			_sprites[i].frame = 0
			_sprites[i].visible = true
			return
