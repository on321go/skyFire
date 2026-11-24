class_name InputCurve
## Shapes of a stick's travel. No scene or autoload access.


## A stick's -1 to 1 with full reached at `full_at` of its travel.
static func full_early(v: float, full_at: float) -> float:
	return clampf(v / maxf(full_at, 0.05), -1.0, 1.0)
