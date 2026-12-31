class_name FieldCamera
extends Camera3D
## Fixed camera that keeps the field and what stands beside it in frame at any window aspect ratio.
## Half of the frame at a distance of 1 m: what they need in height and in width. The tighter one decides.

const HALF_HEIGHT: float = 0.36
const HALF_WIDTH: float = 0.45
## The near edge of the frame around the field, on the ground.
const NEAR_CORNERS: Array[Vector3] = [Vector3(-0.8, 0.0, 13.8), Vector3(13.8, 0.0, 13.8)]


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


## In the viewport: from the left to the right end of the near edge, where the frame is widest.
func frame_sides() -> Vector2:
	return Vector2(unproject_position(NEAR_CORNERS[0]).x, unproject_position(NEAR_CORNERS[1]).x)


func _fit() -> void:
	var size_in_view: Vector2 = get_viewport().get_visible_rect().size
	fov = rad_to_deg(2.0 * atan(maxf(HALF_HEIGHT, HALF_WIDTH * size_in_view.y / size_in_view.x)))
