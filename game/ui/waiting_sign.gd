class_name WaitingSign
extends Control
## Small sign at the lower edge while the friend's command is late.

@onready var _text: Label = $Plate/Text


## `can_leave`: there is no other window, so `Esc` offers to leave the game.
func show_for(friend_name: String, can_leave: bool) -> void:
	_text.text = "Waiting for %s…" % ShortName.fit(friend_name, _text)
	if can_leave:
		_text.text += " Esc: leave"
	show()
