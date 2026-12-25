class_name MenuWindow
extends Control
## Base of the windows. Only one item ever looks selected: the pointer selects what it moves over, and it touches
## nothing while the keyboard is in use. A pointer that merely rests where a window opens must not select either.

var _items: Array[Control] = []
var _is_pointer_used: bool = true


func _ready() -> void:
	for item: Control in find_children("*", "Control", true, false):
		if item.focus_mode == FOCUS_ALL:
			_items.append(item)
			item.mouse_entered.connect(item.grab_focus)
	# Not `_input`: by then Godot has already looked for the item under the pointer.
	get_window().window_input.connect(_on_window_input)


func _on_window_input(event: InputEvent) -> void:
	var mouse_event: InputEventMouse = event as InputEventMouse
	if mouse_event != null:
		_use_pointer(true)
	elif event is InputEventKey and event.is_pressed() and Input.get_mouse_button_mask() == 0:
		_use_pointer(false)


func _show_with(selected: Control) -> void:
	show()
	selected.grab_focus()


func _use_pointer(is_used: bool) -> void:
	if _is_pointer_used == is_used:
		return
	_is_pointer_used = is_used
	for item: Control in _items:
		item.mouse_filter = MOUSE_FILTER_STOP if is_used else MOUSE_FILTER_IGNORE
