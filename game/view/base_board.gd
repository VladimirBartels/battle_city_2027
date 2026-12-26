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
	if _shown != _simulation.base_lives:
		_show()


func _show() -> void:
	_shown = _simulation.base_lives
	for index: int in FLAG_COUNT:
		(_board.get_node("Flag%d" % (index + 1)) as Node3D).visible = index < _shown
