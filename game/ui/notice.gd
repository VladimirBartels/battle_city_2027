class_name Notice
extends CanvasLayer
## Short note in a corner that disappears by itself.

@onready var _text: Label = $Plate/Text
@onready var _timer: Timer = $Timer


func _ready() -> void:
	_timer.timeout.connect(hide)


func show_text(text: String) -> void:
	_text.text = text
	show()
	_timer.start()
