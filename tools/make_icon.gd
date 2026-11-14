extends SceneTree
## Regenerates res://icon.png (1024 x 1024, opaque) from the code-drawn art.
## iOS export needs a project icon; this is the one image file in the repo, and it is
## produced by this script, not hand-made:
##   godot --headless --path . -s res://tools/make_icon.gd

const SIZE := 1024
const SCALE := 32          # one sprite pixel


func _init() -> void:
	var t := load("res://data/tunables.tres") as Tunables
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(t.color_bg)
	# ground: outline with dirt dots under it
	var ground_y := 26 * SCALE
	img.fill_rect(Rect2i(0, ground_y, SIZE, SCALE / 2), t.color_line)
	for gy in range(ground_y + SCALE * 2, SIZE, SCALE * 2):
		for gx in range(SCALE, SIZE, SCALE * 2):
			img.fill_rect(Rect2i(gx, gy, SCALE / 2, SCALE / 2), t.color_dim)
	# astronaut, idle frame, standing on the line
	var sheet := AstronautSpriteBuilder.build_image(t.astronaut_look, t.color_astronaut, t.color_line, t.color_bg)
	var frame := sheet.get_region(Rect2i(Vector2i.ZERO, AstronautSpriteBuilder.FRAME))
	frame.resize(frame.get_width() * SCALE, frame.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	img.blend_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), Vector2i((SIZE - frame.get_width()) / 2, ground_y - frame.get_height()))
	img.convert(Image.FORMAT_RGB8)
	print("icon.png: ", error_string(img.save_png("res://icon.png")))
	quit()
