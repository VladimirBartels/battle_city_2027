class_name KeyboardSource
extends CommandSource
## One human at the keyboard. It sees only the keys of its layout.

var _layout: KeyLayout
# Held direction keys in the order they were pressed.
var _held: Array[Key] = []
var _held_fire: Array[Key] = []
# A press shorter than a tick must still fire a shot.
var _fire_tapped: bool = false


func _init(layout: KeyLayout = KeyLayout.ALONE) -> void:
	_layout = layout


## `ShiftKeys` has corrected the event before.
func handle_event(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or key_event.echo:
		return
	var key: Key = key_event.physical_keycode
	if key != KEY_SHIFT and not key_event.shift_pressed:
		# Whatever has become of its release.
		_held_fire.erase(KEY_SHIFT)
	if _layout.is_fire(key_event):
		_held_fire.erase(key)
		if key_event.pressed:
			_held_fire.append(key)
			_fire_tapped = true
	elif _layout.directions.has(key):
		_held.erase(key)
		if key_event.pressed:
			_held.append(key)


## Needed when the window loses focus: key releases do not arrive then.
func release_all() -> void:
	_held.clear()
	_held_fire.clear()
	_fire_tapped = false


func next_command() -> TankCommand:
	var direction: int = Direction.NONE if _held.is_empty() else _layout.directions[_held.back()]
	var command: TankCommand = TankCommand.new(direction, _fire_tapped or not _held_fire.is_empty())
	_fire_tapped = false
	return command
