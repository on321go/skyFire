extends SceneTree
## Debug: every skyline the background can show, far over near, one row a shape, as the
## game draws them (ArtProvider.skyline). `-- --wrecks` for the ones with old ships in them.
##   godot --headless --path . -s res://tools/skyline_sheet.gd [-- --wrecks]
## Writes debug_out/skylines.png (or skylines_wrecks.png) at 2x.
var _tick := 0


func _physics_process(_d: float) -> bool:
	_tick += 1
	if _tick < 2:
		return false
	var wrecks := "--wrecks" in OS.get_cmdline_user_args()
	var art := root.get_node("ArtProvider")
	var bg: Color = root.get_node("Game").get("t").color_bg
	var sheet := Image.create_empty(1216, 4 * 170, false, Image.FORMAT_RGBA8)
	sheet.fill(bg)
	for shape in 4:
		var far: Image = (art.call("skyline", shape, false, wrecks) as Texture2D).get_image()
		var near: Image = (art.call("skyline", shape, true, wrecks) as Texture2D).get_image()
		sheet.blend_rect(far, Rect2i(Vector2i.ZERO, far.get_size()), Vector2i(0, shape * 170))
		sheet.blend_rect(near, Rect2i(Vector2i.ZERO, near.get_size()), Vector2i(300, shape * 170 + 88))
	sheet.resize(2432, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png("res://debug_out/skylines%s.png" % ("_wrecks" if wrecks else ""))
	print("debug_out/skylines%s.png" % ("_wrecks" if wrecks else ""))
	quit()
	return true
