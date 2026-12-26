class_name BaseBoard
extends Node3D
## A board beside the field with a small flag for every life of the base. A lost one leaves an empty place.

const FLAG_COUNT: int = 3

var _simulation: Simulation
var _board: Node3D
var _shown: int


func _init(theme: VisualTheme, simulation: Simulation) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_simulation = simulation
	_board = theme.base_board.instantiate()
	add_child(_board)
	_show()


## Once per tick.
func refresh() -> void:
	while _shown > _simulation.base_lives:
		_drop(_flag(_shown))
		_shown -= 1


func _show() -> void:
	_shown = _simulation.base_lives
	for number: int in range(1, FLAG_COUNT + 1):
		_flag(number).visible = number <= _shown


func _flag(number: int) -> Node3D:
	return _board.get_node("Flag%d" % number)


# The place is empty at once. A copy of the flag falls over and disappears.
func _drop(lost: Node3D) -> void:
	var flag: Node3D = lost.duplicate()
	lost.hide()
	_board.add_child(flag)
	var fall: Tween = flag.create_tween()
	fall.tween_property(flag, "rotation:x", deg_to_rad(-38.0), 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(flag, "scale", Vector3.ONE * 0.01, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(0.15)
	fall.tween_callback(flag.queue_free)
