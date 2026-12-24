extends Camera3D
## Неподвижная камера, которая держит поле в кадре при любых пропорциях окна.
## `fov` в сцене задаёт вертикальный угол. В окне уже 4:3 сохраняется ширина кадра 4:3.

const MIN_ASPECT: float = 4.0 / 3.0

@onready var _vertical_fov: float = fov


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var size_in_view: Vector2 = get_viewport().get_visible_rect().size
	if size_in_view.x >= size_in_view.y * MIN_ASPECT:
		keep_aspect = KEEP_HEIGHT
		fov = _vertical_fov
	else:
		keep_aspect = KEEP_WIDTH
		fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_vertical_fov) / 2.0) * MIN_ASPECT))
