class_name FriendJoin
extends MenuWindow
## Asks for the code of the friend's game. Whatever is selected, letters and digits go into the field.

## With a complete code.
signal join_chosen(code: String)
signal back_chosen

const CONNECTING: String = "Connecting…"

var _is_connecting: bool = false

@onready var _code: LineEdit = $Center/Plate/Items/Code
@onready var _status: Label = $Center/Plate/Items/Status
@onready var _join: Button = $Center/Plate/Items/Join
@onready var _back: Button = $Center/Plate/Items/Back


func _ready() -> void:
	super()
	_code.focus_entered.connect(_code.edit)
	_code.text_changed.connect(func(_text: String) -> void: _set_code(_code.text))
	_code.text_submitted.connect(func(_text: String) -> void: _on_join())
	_type_on_screen(_code, _status)
	_join.pressed.connect(_on_join)
	_back.pressed.connect(back_chosen.emit)


func open() -> void:
	_set_connecting(false)
	_set_code("")
	_status.text = ""
	_show_with(_code)


## The code did not work. It can be corrected.
func show_problem(text: String) -> void:
	_set_connecting(false)
	_status.text = text
	_code.grab_focus()
	_code.edit()


# Before anything else: letters would move the selection or switch the sound off.
func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if not is_visible_in_tree() or key_event == null or key_event.is_command_or_control_pressed() or key_event.alt_pressed:
		return
	var symbol: String = symbol_of(key_event)
	if symbol.is_empty():
		return
	get_viewport().set_input_as_handled()
	if key_event.pressed and not key_event.echo and not _is_connecting:
		_set_code(_code.text + symbol)


## The letter or digit of a key. A layout without Latin letters gives the one that is printed beside it, by the place
## of the key; other layouts keep their own order of letters. Empty for all other keys.
static func symbol_of(event: InputEventKey) -> String:
	var symbol: String = char(event.unicode).to_upper() if event.unicode > 32 else ""
	if _is_latin_or_digit(symbol):
		return symbol
	# Released keys have no letter, but must not reach anybody else either.
	var place: Key = event.physical_keycode
	if (place >= KEY_A and place <= KEY_Z) or (place >= KEY_0 and place <= KEY_9):
		return char(place)
	return ""


static func _is_latin_or_digit(symbol: String) -> bool:
	return symbol.length() == 1 and ((symbol >= "A" and symbol <= "Z") or (symbol >= "0" and symbol <= "9"))


func _set_code(text: String) -> void:
	_code.text = RoomCode.clean(text)
	_code.caret_column = _code.text.length()
	_join.disabled = _is_connecting or not RoomCode.is_complete(_code.text)


func _on_join() -> void:
	if _is_connecting or not RoomCode.is_complete(_code.text):
		return
	_set_connecting(true)
	_status.text = CONNECTING
	join_chosen.emit(_code.text)


func _set_connecting(is_connecting: bool) -> void:
	_is_connecting = is_connecting
	_code.editable = not is_connecting
	_join.disabled = is_connecting or not RoomCode.is_complete(_code.text)
