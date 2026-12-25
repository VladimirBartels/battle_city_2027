extends Camera3D
## Fixed camera that keeps the field and what stands beside it in frame at any window aspect ratio.
## Half of the frame at a distance of 1 m: what they need in height and in width. The tighter one decides.

const HALF_HEIGHT: float = 0.36
const HALF_WIDTH: float = 0.45


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var size_in_view: Vector2 = get_viewport().get_visible_rect().size
	fov = rad_to_deg(2.0 * atan(maxf(HALF_HEIGHT, HALF_WIDTH * size_in_view.y / size_in_view.x)))
