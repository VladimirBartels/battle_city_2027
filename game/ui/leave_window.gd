class_name LeaveWindow
extends MenuWindow
## While the battle waits for the friend: the way out. It closes by itself when the battle goes on.

signal leave_chosen

@onready var _text: Label = $Center/Plate/Items/Text
@onready var _stay: Button = $Center/Plate/Items/Stay
@onready var _main_menu: Button = $Center/Plate/Items/MainMenu


func _ready() -> void:
	super()
	_stay.pressed.connect(hide)
	_main_menu.pressed.connect(leave_chosen.emit)


func open(friend_name: String) -> void:
	_text.text = "Still waiting for %s. Leave the game?" % friend_name
	_show_with(_stay)
