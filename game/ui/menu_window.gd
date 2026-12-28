class_name MenuWindow
extends Control
## Base of the windows. Only one item ever looks selected: the pointer selects what it moves over, and it touches
## nothing while the keyboard is in use. A pointer that merely rests where a window opens must not select either.

## Whoever still drives and shoots needs about this long to notice a window.
const LOCK_SECONDS: float = 1.0

## The window has just opened by itself, and its buttons do not work yet.
var is_locked: bool:
	get:
		return is_visible_in_tree() and not _lock.is_stopped()

var _items: Array[Control] = []
var _is_pointer_used: bool = true
var _lock: Timer
var _selected_at_first: Control = null


func _ready() -> void:
	for item: Control in find_children("*", "Control", true, false):
		if item.focus_mode == FOCUS_ALL:
			_items.append(item)
			item.mouse_entered.connect(item.grab_focus)
	_lock = Timer.new()
	_lock.one_shot = true
	_lock.ignore_time_scale = true
	_lock.timeout.connect(_unlock)
	add_child(_lock)
	# Not `_input`: by then Godot has already looked for the item under the pointer.
	get_window().window_input.connect(_on_window_input)


func _on_window_input(event: InputEvent) -> void:
	var mouse_event: InputEventMouse = event as InputEventMouse
	if mouse_event != null:
		_use_pointer(true)
	elif event is InputEventKey and event.is_pressed() and Input.get_mouse_button_mask() == 0:
		_use_pointer(false)


func _show_with(selected: Control) -> void:
	if not _lock.is_stopped():
		_lock.stop()
		_set_locked(false)
	_selected_at_first = selected
	show()
	selected.grab_focus()


## After `_show_with`, for a window that opens in the middle of a battle without the player's doing. The next shot must
## not press what is selected in it.
func lock(seconds: float = LOCK_SECONDS) -> void:
	_set_locked(true)
	_lock.start(seconds)


# Keys of the tank that were still pressed may have moved the selection.
func _unlock() -> void:
	_set_locked(false)
	if is_visible_in_tree():
		_selected_at_first.grab_focus()


func _set_locked(value: bool) -> void:
	for item: Control in _items:
		var button: Button = item as Button
		if button != null:
			enable(button, not value)


## A disabled button still remembers a press, and its release would count when it works again. Disabling it anew forgets
## that.
static func enable(button: Button, is_enabled: bool) -> void:
	button.disabled = not is_enabled
	if is_enabled:
		button.disabled = true
		button.disabled = false


func _use_pointer(is_used: bool) -> void:
	if _is_pointer_used == is_used:
		return
	_is_pointer_used = is_used
	for item: Control in _items:
		item.mouse_filter = MOUSE_FILTER_STOP if is_used else MOUSE_FILTER_IGNORE
