extends "res://tests/support/base_test.gd"

var source: KeyboardSource = KeyboardSource.new()


func test_every_key() -> void:
	for key: Key in KeyboardSource.DIRECTION_KEYS:
		_press(key)
		check_eq(source.next_command().direction, KeyboardSource.DIRECTION_KEYS[key], OS.get_keycode_string(key))
		_press(key, false)
		check_eq(source.next_command().direction, Direction.NONE, "клавиша отпущена")


func test_last_pressed_direction_wins() -> void:
	_press(KEY_W)
	_press(KEY_RIGHT)
	check_eq(source.next_command().direction, Direction.RIGHT, "последняя нажатая")
	_press(KEY_RIGHT, false)
	check_eq(source.next_command().direction, Direction.UP, "возврат к ещё зажатой")
	_press(KEY_UP)
	_press(KEY_W, false)
	check_eq(source.next_command().direction, Direction.UP, "вторая клавиша того же направления")


func test_key_repeat_does_not_change_order() -> void:
	_press(KEY_W)
	_press(KEY_D)
	_press(KEY_W, true, true)
	check_eq(source.next_command().direction, Direction.RIGHT, "повтор не считается новым нажатием")


func test_fire_is_held_and_short_tap_is_not_lost() -> void:
	_press(KEY_SPACE)
	check(source.next_command().fire and source.next_command().fire, "удержание")
	_press(KEY_SPACE, false)
	check(not source.next_command().fire, "отпущено")
	_press(KEY_SPACE)
	_press(KEY_SPACE, false)
	check(source.next_command().fire, "нажатие короче тика")
	check(not source.next_command().fire, "только один раз")


func test_release_all() -> void:
	_press(KEY_A)
	_press(KEY_SPACE)
	source.release_all()
	var command: TankCommand = source.next_command()
	check_eq(command.direction, Direction.NONE, "направление сброшено")
	check(not command.fire, "огонь сброшен")


func _press(key: Key, pressed: bool = true, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	source.handle_event(event)
