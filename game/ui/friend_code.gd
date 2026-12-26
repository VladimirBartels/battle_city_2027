class_name FriendCode
extends MenuWindow
## The code of a created game, while the friend is not there yet.

signal cancel_chosen

const CONNECTING: String = "Connecting…"
const HINT: String = "Send this code to your friend. The game starts as soon as both of you are there."

@onready var _code: Label = $Center/Plate/Items/Code
@onready var _status: Label = $Center/Plate/Items/Status
@onready var _copy: Button = $Center/Plate/Items/Copy
@onready var _cancel: Button = $Center/Plate/Items/Cancel


func _ready() -> void:
	super()
	_copy.pressed.connect(_on_copy)
	_cancel.pressed.connect(cancel_chosen.emit)


## The code is not known yet.
func open() -> void:
	_code.text = "····"
	_status.text = CONNECTING
	_copy.text = "Copy"
	_copy.disabled = true
	_show_with(_cancel)


func show_code(code: String) -> void:
	if _code.text == code:
		return
	_code.text = code
	_status.text = HINT
	_copy.disabled = false
	_copy.grab_focus()


## The friend is there, and the game begins in a moment.
func show_connecting() -> void:
	_status.text = CONNECTING


func _on_copy() -> void:
	DisplayServer.clipboard_set(_code.text)
	_copy.text = "Copied"
