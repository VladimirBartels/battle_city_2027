class_name Opening
extends Control
## The sign with the name of the stage, the length of the game and the level of difficulty before the battle. It takes no
## input. In a game with a friend every tank has its name over it.

## Between the names of two tanks that start side by side.
const GAP: float = 12.0

## Places in the world over which the names stand.
var _places: Array[Vector3] = []

@onready var _names: Array[Label] = [$Name1, $Name2]
@onready var _title: Label = $Center/Plate/Items/Title
@onready var _level: Label = $Center/Plate/Items/Level


## `places`: over the tanks, in the order of the names. Without names nothing is there.
func open(
	stage_number: int, stage_count: int, level: Difficulty.Level, names: Array[String] = [], places: Array[Vector3] = []
) -> void:
	_title.text = "Stage %d of %d" % [stage_number, stage_count]
	_level.text = "Difficulty: %s" % Difficulty.TITLES[level]
	_places = places.slice(0, names.size())
	for index: int in _names.size():
		_names[index].visible = index < names.size()
		_names[index].text = names[index] if index < names.size() else ""
	show()
	_place_names()


func _process(_delta: float) -> void:
	if visible and not _places.is_empty():
		_place_names()


# The window may change its size meanwhile.
func _place_names() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _places.is_empty():
		return
	var points: Array[Vector2] = []
	for place: Vector3 in _places:
		points.append(camera.unproject_position(place))
	var most: float = absf(points[0].x - points[-1].x) - GAP if points.size() > 1 else INF
	for index: int in points.size():
		var label: Label = _names[index]
		# A label that may shorten its text has no width of its own.
		var text_size: Vector2 = label.get_theme_font(&"font").get_string_size(
			label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")
		)
		var wanted: Vector2 = text_size.ceil() + label.get_theme_stylebox(&"normal").get_minimum_size() + Vector2.RIGHT
		label.size = Vector2(minf(wanted.x, most), wanted.y)
		label.position = points[index] - Vector2(label.size.x / 2.0, label.size.y)
