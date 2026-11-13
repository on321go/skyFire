class_name TouchArtBuilder
## Code-drawn art for the touch layer.


## A 1 px ring of the given diameter, optionally filled.
static func ring(diameter: int, line: Color, fill: Color) -> Image:
	var img := Image.create_empty(diameter, diameter, false, Image.FORMAT_RGBA8)
	var r := diameter * 0.5
	for y in diameter:
		for x in diameter:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			if d <= r and d > r - 1.0:
				img.set_pixel(x, y, line)
			elif d <= r - 1.0 and fill.a > 0.0:
				img.set_pixel(x, y, fill)
	return img
