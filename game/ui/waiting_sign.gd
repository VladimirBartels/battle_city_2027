class_name WaitingSign
extends Control
## Small sign at the lower edge while the friend's command is late.

@onready var _text: Label = $Plate/Text


func show_for(friend_name: String) -> void:
	_text.text = "Waiting for %s… Esc: leave" % friend_name
	show()
