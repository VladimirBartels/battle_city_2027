class_name MessageWindow
extends MenuWindow
## Tells why a game with a friend did not start or is over.

signal closed

@onready var _text: Label = $Center/Plate/Items/Text
@onready var _main_menu: Button = $Center/Plate/Items/MainMenu


func _ready() -> void:
	super()
	_main_menu.pressed.connect(closed.emit)


func open(text: String) -> void:
	_text.text = text
	_show_with(_main_menu)
	lock()
