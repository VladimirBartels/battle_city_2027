extends "res://tests/support/two_mains.gd"
## A game with a friend on touch devices.


func test_fingers_drive_the_own_tank_on_both_screens() -> void:
	TouchDevice.is_present = true
	await _open()
	await _meet()
	# The creator's finger is there before the battle.
	var fire: Vector2 = (mains[0].get("_touch") as TouchSource).layout.fire_center
	_touch(0, 0, fire, true)
	await _skip_opening()
	for main: Main in mains:
		check(main.simulation.bullets.any(func(bullet: Bullet) -> bool: return bullet.player == main.simulation.players[0]), "a finger put down in the opening fires")
	_touch(0, 0, Vector2.ZERO, false)
	await _wait(60)
	var tanks: Array = [mains[0].simulation.players[0].tank, mains[0].simulation.players[1].tank]
	var rows: Array = tanks.map(func(tank: Tank) -> int: return tank.position.y)
	var layout: TouchLayout = (mains[1].get("_touch") as TouchSource).layout
	_touch(1, 0, layout.stick_rest, true)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.position = layout.stick_rest + Vector2(0, -60)
	screens[1].push_input(drag)
	await _wait(30)
	check(tanks[1].position.y < rows[1] and tanks[0].position.y == rows[0], "the friend's thumb drives the second tank")
	_touch(1, 0, layout.stick_rest, false)
	_touch(0, 0, fire, true)
	_touch(0, 0, Vector2.ZERO, false)
	await _wait(12)
	for main: Main in mains:
		check(main.simulation.bullets.any(func(bullet: Bullet) -> bool: return bullet.player == main.simulation.players[0]), "a tap fires")
	_press(0, KEY_D)
	await _wait(20)
	_press(0, KEY_D, false)
	await _wait(10)
	for main: Main in mains:
		var first: Tank = main.simulation.players[0].tank
		check_eq(first.direction, Direction.RIGHT, "the keyboard of the other one as well")
	check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "the two battles are the same")
	await _close()
	TouchDevice.is_present = false


## Everything by touch: the sign, the question and the way back.
func test_waiting_for_the_friend() -> void:
	TouchDevice.is_present = true
	await _open()
	await _meet()
	await _skip_opening()
	tree.physics_frame.disconnect(relay.poll)
	var sign: WaitingSign = mains[0].get_node("WaitingSign")
	await _until(func() -> bool: return sign.visible)
	check_eq((sign.get_node("Plate/Text") as Label).text, "Waiting for Борис… Pause: leave", "names no key")
	var source: TouchSource = mains[0].get("_touch")
	_touch(0, 0, source.layout.fire_center, true)
	check(source.is_firing, "a finger is down")
	_tap_control(0, 1, "Hud/Pause")
	check_eq([_windows(0), source.is_firing], [["LeaveWindow"], false], "the pause button asks and lets go")
	_touch(0, 2, source.layout.fire_center, true)
	check(not source.is_firing, "touches belong to the window")
	await tree.create_timer(LeaveWindow.LOCK_SECONDS + 0.1, true, false, true).timeout
	_tap_control(0, 1, "LeaveWindow/Center/Plate/Items/Stay")
	check_eq(_windows(0), [], "waits on")
	tree.physics_frame.connect(relay.poll)
	await _close()
	TouchDevice.is_present = false


func _tap_control(index: int, finger: int, path: String) -> void:
	var place: Vector2 = (mains[index].get_node(path) as Control).get_global_rect().get_center()
	_touch(index, finger, place, true)
	_touch(index, finger, place, false)


func _touch(index: int, finger: int, place: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = finger
	event.position = place
	event.pressed = pressed
	screens[index].push_input(event)
