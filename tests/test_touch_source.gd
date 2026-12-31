extends "res://tests/support/base_test.gd"
## The touch controls without a screen.

const VIEW: Vector2 = Vector2(1739, 800)
const SAFE: Rect2 = Rect2(124, 0, 1491, 758)
const REST: Vector2 = Vector2(300, 500)
const COMPASS: Dictionary[int, Vector2] = {
	Direction.UP: Vector2(0, -1), Direction.RIGHT: Vector2(1, 0), Direction.DOWN: Vector2(0, 1), Direction.LEFT: Vector2(-1, 0),
}

var source: TouchSource = _make()


func test_stick_drives_in_four_directions() -> void:
	_touch(0, REST)
	_check(Direction.NONE, false, "touched")
	check_eq(source.stick_center, REST, "the stick is under the thumb")
	for direction: int in COMPASS:
		for angle: float in [-40.0, 0.0, 40.0]:
			source.release_all()
			_touch(0, REST)
			_drag(0, REST + COMPASS[direction].rotated(deg_to_rad(angle)) * 60.0)
			_check(direction, false, "direction %d, %s degrees beside it" % [direction, angle])
			_check(direction, false, "held")
	_drag(0, REST + Vector2(5, 5))
	_check(Direction.NONE, false, "back in the middle")
	_drag(0, REST + Vector2(0, 60))
	_touch(0, REST, false)
	_check(Direction.NONE, false, "lifted")


func test_dead_zone() -> void:
	var small: float = source.layout.stick_radius * TouchSource.DEAD_ZONE
	check(small >= 10.0 and small <= 30.0, "small: %s" % small)
	_touch(0, REST)
	_drag(0, REST + Vector2(small - 1.0, 0))
	_check(Direction.NONE, false, "inside")
	_drag(0, REST + Vector2(small + 1.0, 0))
	_check(Direction.RIGHT, false, "outside")


## 45 degrees are the diagonal.
func test_direction_does_not_flicker_near_a_diagonal() -> void:
	for first: int in COMPASS:
		for side: float in [-1.0, 1.0]:
			var next: int = posmod(first + int(side), 4)
			source.release_all()
			_touch(0, REST)
			for step: Array in [[0.0, first], [44.0, first], [50.0, first], [44.0, first], [56.0, next], [48.0, next], [40.0, next], [34.0, first]]:
				_drag(0, REST + COMPASS[first].rotated(deg_to_rad(step[0] * side)) * 60.0)
				_check(step[1], false, "from %d, %s degrees towards %d" % [first, step[0], next])
	source.release_all()
	_touch(0, REST)
	_drag(0, REST + Vector2(60, 0))
	_drag(0, REST + Vector2(-60, 0))
	_check(Direction.LEFT, false, "the opposite direction at once")


func test_stick_follows_the_thumb() -> void:
	var radius: float = source.layout.stick_radius
	_touch(0, REST)
	_drag(0, REST + Vector2(radius, 0))
	check_eq(source.stick_center, REST, "stays up to its edge")
	_drag(0, REST + Vector2(radius + 150.0, 0))
	check(source.stick_center.is_equal_approx(REST + Vector2(150, 0)), "follows: %s" % source.stick_center)
	_check(Direction.RIGHT, false, "goes on")
	_drag(0, REST + Vector2(100, 0))
	_check(Direction.LEFT, false, "so the way back is short")
	# Also far into the other half of the screen, and over the fire button.
	_drag(0, source.layout.fire_center)
	_check(Direction.RIGHT, false, "the finger still belongs to the stick")


func test_stick_begins_only_in_the_left_half() -> void:
	for place: Vector2 in [Vector2(5, 5), Vector2(5, 795), Vector2(865, 400)]:
		_touch(0, place)
		check(source.is_steering, "at %s" % place)
		_touch(0, place, false)
	_touch(0, Vector2(875, 400))
	_drag(0, Vector2(300, 400))
	check(not source.is_steering and not source.is_firing, "the right half beside the button does nothing")


func test_cross() -> void:
	source.steering = TouchSource.Steering.CROSS
	var center: Vector2 = source.layout.cross.get_center()
	var arrow: float = source.layout.cross.size.x * 0.35
	for direction: int in COMPASS:
		_touch(0, center + COMPASS[direction] * arrow)
		_check(direction, false, "arrow %d at once" % direction)
		_touch(0, center, false)
		_check(Direction.NONE, false, "lifted")
	_touch(0, center + Vector2(arrow, 0))
	for step: Array in [[Vector2(0.4, -1.0), Direction.UP], [Vector2(-1, 0), Direction.LEFT], [Vector2(0, 0), Direction.NONE], [Vector2(0, 1), Direction.DOWN], [Vector2(4, 1), Direction.RIGHT]]:
		_drag(0, center + (step[0] as Vector2) * arrow)
		_check(step[1], false, "slides to %s" % step[0])
	_touch(0, center, false)
	_touch(0, center + Vector2(arrow, 0))
	_drag(0, center + Vector2(arrow * 8.0, 0))
	_drag(0, center + Vector2(-arrow, 0))
	_check(Direction.LEFT, false, "the cross stays in its place")
	_touch(0, center, false)
	_touch(0, Vector2(600, 300))
	check(not source.is_steering, "nothing happens far away from it")


func test_fire() -> void:
	var button: Vector2 = source.layout.fire_center
	_touch(3, button)
	_check(Direction.NONE, true, "pressed")
	_check(Direction.NONE, true, "held")
	_drag(3, Vector2(300, 300))
	_check(Direction.NONE, true, "held, wherever the finger goes: it does not steer")
	_touch(3, Vector2(300, 300), false)
	_check(Direction.NONE, false, "lifted")
	_touch(3, button)
	_touch(3, button, false)
	_check(Direction.NONE, true, "a tap shorter than a tick")
	_check(Direction.NONE, false, "only once")
	_touch(3, button + Vector2(0, -source.layout.fire_radius * 1.2))
	_check(Direction.NONE, true, "beside the picture")
	_touch(4, button)
	_touch(3, button, false)
	_check(Direction.NONE, true, "another finger still holds it")
	_touch(4, button, false)
	_check(Direction.NONE, false, "until that is lifted as well")


func test_every_finger_keeps_its_control() -> void:
	_touch(0, source.layout.fire_center)
	_touch(1, REST)
	_drag(1, REST + Vector2(0, -60))
	_check(Direction.UP, true, "both at once")
	_touch(2, REST + Vector2(100, 0))
	_drag(2, REST + Vector2(200, 0))
	_check(Direction.UP, true, "a third finger does not steer")
	_touch(2, REST, false)
	_check(Direction.UP, true, "nor does it stop the tank")
	_touch(0, REST, false)
	_check(Direction.UP, false, "one lifted")
	_touch(1, REST, false)
	_check(Direction.NONE, false, "both lifted")


func test_release_all() -> void:
	_touch(0, source.layout.fire_center)
	_touch(1, REST)
	_drag(1, REST + Vector2(60, 0))
	source.release_all()
	_drag(1, REST + Vector2(0, 60))
	_check(Direction.NONE, false, "fingers that are still there do nothing")
	_touch(1, REST, false)
	_touch(1, REST)
	_drag(1, REST + Vector2(0, 60))
	_check(Direction.DOWN, false, "until they touch again")
	source.steering = TouchSource.Steering.CROSS
	_check(Direction.NONE, false, "another way of steering lets go")
	_touch(0, source.layout.fire_center)
	source.layout = _layout()
	_check(Direction.NONE, false, "and so does another layout")


func test_forget_tap() -> void:
	_touch(0, source.layout.fire_center)
	_touch(0, source.layout.fire_center, false)
	source.forget_tap()
	_check(Direction.NONE, false, "a tap is forgotten")
	_touch(0, source.layout.fire_center)
	source.forget_tap()
	_check(Direction.NONE, true, "a finger still there is not")


func test_canceled_and_lost_touches() -> void:
	_touch(0, source.layout.fire_center)
	_touch(1, REST)
	_drag(1, REST + Vector2(60, 0))
	_check(Direction.RIGHT, true, "both")
	for finger: int in 2:
		var event: InputEventScreenTouch = _event(finger, REST, false)
		event.canceled = true
		source.handle_event(event)
	_check(Direction.NONE, false, "taken away by the system")
	_touch(0, source.layout.fire_center)
	var early: InputEventScreenTouch = _event(0, REST, false)
	early.canceled = true
	source.handle_event(early)
	_check(Direction.NONE, false, "a gesture of the system is no shot")
	# The same finger comes down again without having been lifted.
	_touch(1, REST)
	_drag(1, REST + Vector2(60, 0))
	_touch(1, source.layout.fire_center)
	_check(Direction.NONE, true, "it belongs only to the new control")


func test_mouse_events_do_not_count() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = source.layout.fire_center
	click.pressed = true
	click.device = InputEvent.DEVICE_ID_EMULATION
	source.handle_event(click)
	_check(Direction.NONE, false, "made from a touch")


func test_keyboard_and_touch_together() -> void:
	var keyboard: KeyboardSource = KeyboardSource.new()
	var both: CombinedSource = CombinedSource.new([source, keyboard])
	var results: Array = []
	var take: Callable = func() -> void:
		var command: TankCommand = both.next_command()
		results.append([command.direction, command.fire])
	take.call()
	keyboard.handle_event(_key(KEY_W, true))
	take.call()
	_touch(1, REST)
	_drag(1, REST + Vector2(60, 0))
	take.call()
	_touch(1, REST, false)
	keyboard.handle_event(_key(KEY_W, false))
	_touch(0, source.layout.fire_center)
	_touch(0, source.layout.fire_center, false)
	keyboard.handle_event(_key(KEY_SPACE, true))
	keyboard.handle_event(_key(KEY_SPACE, false))
	take.call()
	take.call()
	check_eq(results, [[Direction.NONE, false], [Direction.UP, false], [Direction.RIGHT, false], [Direction.NONE, true], [Direction.NONE, false]], "commands")


## iPhone with a notch, iPhone SE, 16:10 and iPad: everything in the safe area, free of the field if there is room.
func test_layout() -> void:
	for case: Array in [
		[VIEW, SAFE, 384.0, 1355.0, true], [Vector2(1422, 800), Rect2(0, 0, 1422, 800), 226.0, 1196.0, true],
		[Vector2(1280, 800), Rect2(0, 0, 1280, 800), 155.0, 1125.0, false], [Vector2(1280, 960), Rect2(0, 0, 1280, 935), 58.0, 1222.0, false],
	]:
		var view: Vector2 = case[0]
		var safe: Rect2 = case[1]
		var layout: TouchLayout = TouchLayout.new(view, safe, case[2], case[3])
		var title: String = " at %s" % view
		var stick: Rect2 = Rect2(layout.stick_rest, Vector2.ZERO).grow(layout.stick_radius)
		var fire: Rect2 = Rect2(layout.fire_center, Vector2.ZERO).grow(layout.fire_radius)
		for shown: Rect2 in [layout.cross, stick, fire]:
			check(safe.encloses(shown), "in the safe area: %s" % shown + title)
		if case[4]:
			check(layout.cross.end.x <= case[2] and stick.end.x <= case[2] and fire.position.x >= case[3], "beside the field" + title)
		else:
			# The frame is about 80 units wide there.
			check(maxf(layout.cross.end.x, stick.end.x) - case[2] <= 110.0 and case[3] - fire.position.x <= 85.0, "hardly over the field" + title)
		check(layout.cross_area.encloses(layout.cross) and layout.fire_area.encloses(fire) and layout.stick_area.encloses(stick), "reacts in the whole picture" + title)
		check(layout.fire_area.get_area() > fire.get_area() * 1.5, "and around it" + title)
		check(not layout.fire_area.intersects(layout.stick_area) and not layout.fire_area.intersects(layout.cross_area), "one control for every place" + title)
		check(layout.fire_area.position.y > 200.0, "far from the pause button" + title)


func _make() -> TouchSource:
	var result: TouchSource = TouchSource.new()
	result.layout = _layout()
	return result


func _layout() -> TouchLayout:
	return TouchLayout.new(VIEW, SAFE, 384.0, 1355.0)


func _check(direction: int, fire: bool, title: String) -> void:
	var command: TankCommand = source.next_command()
	check_eq([command.direction, command.fire], [direction, fire], title)


func _touch(finger: int, place: Vector2, pressed: bool = true) -> void:
	source.handle_event(_event(finger, place, pressed))


func _event(finger: int, place: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = finger
	event.position = place
	event.pressed = pressed
	return event


func _drag(finger: int, place: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = finger
	event.position = place
	source.handle_event(event)


func _key(key: Key, pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	return event
