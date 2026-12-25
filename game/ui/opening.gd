class_name Opening
extends Control
## The sign with the name of the stage before its battle. It takes no input.

@onready var _title: Label = $Center/Plate/Title


func open(stage_number: int) -> void:
	_title.text = "Stage %d" % stage_number
	show()
