extends "res://tests/support/base_test.gd"

var source: KeyboardSource = KeyboardSource.new()


func test_every_key() -> void:
	for key: Key in KeyboardSource.DIRECTION_KEYS:
		_press(key)
		check_eq(source.next_command().direction, KeyboardSource.DIRECTION_KEYS[key], OS.get_keycode_string(key))
		_press(key, false)
		check_eq(source.next_command().direction, Direction.NONE, "key released")


func test_last_pressed_direction_wins() -> void:
	_press(KEY_W)
	_press(KEY_RIGHT)
	check_eq(source.next_command().direction, Direction.RIGHT, "last pressed key")
	_press(KEY_RIGHT, false)
	check_eq(source.next_command().direction, Direction.UP, "back to the key still held")
	_press(KEY_UP)
	_press(KEY_W, false)
	check_eq(source.next_command().direction, Direction.UP, "second key of the same direction")


func test_key_repeat_does_not_change_order() -> void:
	_press(KEY_W)
	_press(KEY_D)
	_press(KEY_W, true, true)
	check_eq(source.next_command().direction, Direction.RIGHT, "key repeat does not count as a new press")


func test_fire_is_held_and_short_tap_is_not_lost() -> void:
	_press(KEY_SPACE)
	check(source.next_command().fire and source.next_command().fire, "held")
	_press(KEY_SPACE, false)
	check(not source.next_command().fire, "released")
	_press(KEY_SPACE)
	_press(KEY_SPACE, false)
	check(source.next_command().fire, "press shorter than a tick")
	check(not source.next_command().fire, "only once")


func test_release_all() -> void:
	_press(KEY_A)
	_press(KEY_SPACE)
	source.release_all()
	var command: TankCommand = source.next_command()
	check_eq(command.direction, Direction.NONE, "direction reset")
	check(not command.fire, "fire reset")


func _press(key: Key, pressed: bool = true, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	source.handle_event(event)
