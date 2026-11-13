class_name CrackBuilder
## Draws the three-frame crack overlay (16 x 16 each, side by side) shown over damaged tiles.

const FRAMES := 3
const TILE := WorldCoords.TILE_PX

# Polylines per frame; each later frame adds to the ones before it.
const STROKES: Array[Array] = [
	[[Vector2i(8, 5), Vector2i(7, 8), Vector2i(9, 10)]],
	[[Vector2i(8, 5), Vector2i(10, 2)], [Vector2i(7, 8), Vector2i(3, 9)], [Vector2i(9, 10), Vector2i(8, 13)]],
	[[Vector2i(10, 2), Vector2i(13, 1)], [Vector2i(3, 9), Vector2i(1, 12)], [Vector2i(9, 10), Vector2i(13, 11)], [Vector2i(8, 13), Vector2i(5, 15)]],
]


static func build_image(line: Color) -> Image:
	var img := Image.create_empty(FRAMES * TILE, TILE, false, Image.FORMAT_RGBA8)
	for frame in FRAMES:
		for upto in frame + 1:
			for stroke: Array in STROKES[upto]:
				for i in stroke.size() - 1:
					_line(img, frame * TILE, stroke[i], stroke[i + 1], line)
	return img


static func _line(img: Image, x_off: int, a: Vector2i, b: Vector2i, c: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / maxi(steps, 1)).round()
		img.set_pixel(x_off + int(p.x), int(p.y), c)
