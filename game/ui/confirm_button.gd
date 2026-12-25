class_name ConfirmButton
extends Button
## A button that loses the game in progress. The first press only asks, the second one confirms.
## Selecting something else or closing the window takes the question back.

signal confirmed

const QUESTION: String = "Lose this game?"
## A double click must not ask and confirm at once.
const LOCK_MSEC: int = 500

## Without a game to lose the first press counts.
var asks: bool = true

var _is_asking: bool = false
## By the clock of the computer: the game time stands still in a pause.
var _asked_msec: int = 0
## Whether the present press began too soon after the question. It does not count, however late it ends.
var _is_too_early: bool = false

@onready var _text: String = text


func _ready() -> void:
	button_down.connect(_on_button_down)
	pressed.connect(_on_pressed)
	focus_exited.connect(_set_asking.bind(false))


func _on_button_down() -> void:
	_is_too_early = _is_asking and Time.get_ticks_msec() - _asked_msec < LOCK_MSEC


func _on_pressed() -> void:
	if _is_too_early:
		return
	if asks and not _is_asking:
		_asked_msec = Time.get_ticks_msec()
		_set_asking(true)
	else:
		_set_asking(false)
		confirmed.emit()


func _set_asking(is_asking: bool) -> void:
	_is_asking = is_asking
	text = QUESTION if is_asking else _text
