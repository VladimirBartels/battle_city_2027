extends "res://tests/support/base_test.gd"

var source: KeyboardSource = KeyboardSource.new()


func test_every_key() -> void:
	for key: Key in KeyLayout.ALONE.directions:
		_press(key)
		check_eq(source.next_command().direction, KeyLayout.ALONE.directions[key], OS.get_keycode_string(key))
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


func test_two_layouts() -> void:
	var expected: Array[Dictionary] = [
		{KEY_W: Direction.UP, KEY_A: Direction.LEFT, KEY_S: Direction.DOWN, KEY_D: Direction.RIGHT},
		{KEY_UP: Direction.UP, KEY_LEFT: Direction.LEFT, KEY_DOWN: Direction.DOWN, KEY_RIGHT: Direction.RIGHT},
	]
	var fire_keys: Array[Array] = [[KEY_SPACE], [KEY_SHIFT, KEY_SLASH]]
	for index: int in 2:
		source = KeyboardSource.new(KeyLayout.SHARED[index])
		for owner: int in 2:
			var is_own: bool = owner == index
			for key: Key in expected[owner]:
				_press(key)
				var command: TankCommand = source.next_command()
				check_eq([command.direction, command.fire], [expected[owner][key] if is_own else Direction.NONE, false], "player %d: %s" % [index + 1, OS.get_keycode_string(key)])
				_press(key, false)
				check_eq(source.next_command().direction, Direction.NONE, "released")
			for key: Key in fire_keys[owner]:
				_press(key, true, false, KEY_LOCATION_RIGHT)
				check_eq([source.next_command().fire, source.next_command().fire], [is_own, is_own], "player %d fires: %s" % [index + 1, OS.get_keycode_string(key)])
				_press(key, false, false, KEY_LOCATION_RIGHT)
				check(not source.next_command().fire, "released")
				_press(key, true, false, KEY_LOCATION_RIGHT)
				_press(key, false, false, KEY_LOCATION_RIGHT)
				check_eq([source.next_command().fire, source.next_command().fire], [is_own, false], "shorter than a tick")


## Each of two sources gets all events.
func test_two_sources_at_once() -> void:
	var sources: Array = KeyLayout.SHARED.map(func(layout: KeyLayout) -> KeyboardSource: return KeyboardSource.new(layout))
	var steps: Array = [
		# Key, pressed, then the direction and shot of both.
		[KEY_W, true, [Direction.UP, false], [Direction.NONE, false]],
		[KEY_LEFT, true, [Direction.UP, false], [Direction.LEFT, false]],
		[KEY_SHIFT, true, [Direction.UP, false], [Direction.LEFT, true]],
		[KEY_D, true, [Direction.RIGHT, false], [Direction.LEFT, true]],
		[KEY_SPACE, true, [Direction.RIGHT, true], [Direction.LEFT, true]],
		[KEY_DOWN, true, [Direction.RIGHT, true], [Direction.DOWN, true]],
		[KEY_D, false, [Direction.UP, true], [Direction.DOWN, true]],
		[KEY_DOWN, false, [Direction.UP, true], [Direction.LEFT, true]],
		[KEY_SPACE, false, [Direction.UP, false], [Direction.LEFT, true]],
		[KEY_SLASH, true, [Direction.UP, false], [Direction.LEFT, true]],
		[KEY_SLASH, false, [Direction.UP, false], [Direction.LEFT, true]],
		[KEY_SHIFT, false, [Direction.UP, false], [Direction.LEFT, false]],
	]
	var is_shifted: bool = false
	for step: Array in steps:
		if step[0] == KEY_SHIFT:
			is_shifted = step[1]
		for index: int in 2:
			source = sources[index]
			_press(step[0], step[1], false, KEY_LOCATION_RIGHT if step[0] == KEY_SHIFT else KEY_LOCATION_UNSPECIFIED, is_shifted)
			var command: TankCommand = source.next_command()
			check_eq([command.direction, command.fire], step[2 + index], "player %d after %s: %s" % [index + 1, OS.get_keycode_string(step[0]), step[1]])


func test_only_the_right_shift() -> void:
	source = KeyboardSource.new(KeyLayout.SHARED[1])
	for location: KeyLocation in [KEY_LOCATION_LEFT, KEY_LOCATION_UNSPECIFIED]:
		_press(KEY_SHIFT, true, false, location)
		check(not source.next_command().fire, "location %d" % location)
		_press(KEY_SHIFT, false, false, location)
	_press(KEY_SHIFT, true, false, KEY_LOCATION_RIGHT)
	_press(KEY_SHIFT, true, false, KEY_LOCATION_LEFT)
	_press(KEY_SHIFT, false, false, KEY_LOCATION_LEFT)
	check(source.next_command().fire, "the left one stops nothing")
	_press(KEY_W, true, false, KEY_LOCATION_UNSPECIFIED, true)
	check(source.next_command().fire, "nor another key")
	# As after a time without focus.
	_press(KEY_W, false)
	check(not source.next_command().fire, "a key without Shift shows that its release was lost")


## The keys of both players for whoever is alone.
func test_the_only_player() -> void:
	check_eq(KeyLayout.ALONE.directions, {
		KEY_W: Direction.UP, KEY_D: Direction.RIGHT, KEY_S: Direction.DOWN, KEY_A: Direction.LEFT,
		KEY_UP: Direction.UP, KEY_RIGHT: Direction.RIGHT, KEY_DOWN: Direction.DOWN, KEY_LEFT: Direction.LEFT,
	} as Dictionary[Key, int], "driving")
	for case: Array in [
		[KEY_SPACE, KEY_LOCATION_UNSPECIFIED, true], [KEY_SLASH, KEY_LOCATION_UNSPECIFIED, true], [KEY_SHIFT, KEY_LOCATION_RIGHT, true],
		[KEY_SHIFT, KEY_LOCATION_LEFT, false], [KEY_ENTER, KEY_LOCATION_UNSPECIFIED, false],
	]:
		_press(case[0], true, false, case[1])
		check_eq(source.next_command().fire, case[2], "%s, location %d" % [OS.get_keycode_string(case[0]), case[1]])
		_press(case[0], false, false, case[1])
		check(not source.next_command().fire, "released")


## What Godot 4.8 reports on macOS: with the other one still held, a release looks like a press.
func test_both_shift_keys() -> void:
	const L: KeyLocation = KEY_LOCATION_LEFT
	const R: KeyLocation = KEY_LOCATION_RIGHT
	for order: Array in [[R, L, R, L], [R, L, L, R], [L, R, R, L], [L, R, L, R]]:
		for is_reported_right: bool in [false, true]:
			var shift_keys: ShiftKeys = ShiftKeys.new()
			source = KeyboardSource.new(KeyLayout.SHARED[1])
			for turn: int in 2:
				var held: Array = []
				for location: KeyLocation in order:
					if held.has(location):
						held.erase(location)
					else:
						held.append(location)
					var event: InputEventKey = _event(KEY_SHIFT, held.has(location) if is_reported_right else not held.is_empty(), false, location)
					shift_keys.correct(event)
					source.handle_event(event)
					source.next_command()
					check_eq(source.next_command().fire, held.has(R), "order %s, held %s, turn %d" % [order, held, turn])


func test_shift_released_without_focus() -> void:
	var shift_keys: ShiftKeys = ShiftKeys.new()
	shift_keys.correct(_event(KEY_SHIFT, true, false, KEY_LOCATION_RIGHT))
	shift_keys.correct(_event(KEY_P))
	var event: InputEventKey = _event(KEY_SHIFT, true, false, KEY_LOCATION_RIGHT)
	shift_keys.correct(event)
	check(event.pressed, "a press is a press again")


func _press(
	key: Key, pressed: bool = true, echo: bool = false, location: KeyLocation = KEY_LOCATION_UNSPECIFIED, with_shift: bool = false
) -> void:
	source.handle_event(_event(key, pressed, echo, location, with_shift))


func _event(
	key: Key, pressed: bool = true, echo: bool = false, location: KeyLocation = KEY_LOCATION_UNSPECIFIED, with_shift: bool = false
) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	event.location = location
	event.shift_pressed = with_shift
	return event
