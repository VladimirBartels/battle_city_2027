extends "res://tests/support/main_test.gd"
## The whole game on a touch device.

const CONTROLS: String = "TouchControls"
const ROWS: String = "SettingsWindow/Center/Plate/Items/"

## Of the imitated phone, in pixels of the window.
var insets: Array[int] = [0, 0, 0, 0]
var keyboard_height: int = 0


func test_stick_and_fire_drive_the_tank() -> void:
	await _open_touch()
	var controls: TouchControls = main.get_node(CONTROLS)
	check(controls.is_visible_in_tree(), "shown in a battle")
	var tank: Tank = main.simulation.players[0].tank
	var place: Vector2i = tank.position
	var start: Vector2 = _layout().stick_rest
	await _finger(1, start, true)
	await _finger_to(1, start + Vector2(0, -60))
	await _wait_ticks(5)
	check(tank.position.y < place.y and tank.position.x == place.x, "drives up")
	check_eq(main.simulation.bullets.size(), 0, "no shot yet")
	await _finger(0, _layout().fire_center, true)
	check_eq(main.simulation.bullets.size(), 1, "shoots meanwhile")
	place = tank.position
	await _wait_ticks(3)
	check(tank.position.y < place.y, "and still drives")
	await _finger(1, start, false)
	await _finger(0, start, false)
	place = tank.position
	await _wait_ticks(5)
	check_eq(tank.position, place, "stands")
	_press(KEY_D)
	await _wait_for_input()
	_press(KEY_D, false)
	check_eq(tank.direction, Direction.RIGHT, "a connected keyboard works as well")
	await _close_touch()


## A tap lies between two ticks: press and release arrive in the same frame.
func test_short_tap_fires() -> void:
	await _open_touch()
	_send_touch(0, _layout().fire_center, true)
	_send_touch(0, _layout().fire_center, false)
	await _wait_for_input()
	check_eq(main.simulation.bullets.size(), 1, "one shot")
	await _close_touch()


func test_controls_are_only_there_in_a_battle() -> void:
	await _open_touch(false)
	var controls: Control = main.get_node(CONTROLS)
	check(not controls.visible, "menu")
	(main.get_node("MainMenu/Center/Lines/Plate/Items/OnePlayer") as Button).pressed.emit()
	check(controls.visible, "opening")
	_skip_opening()
	check(controls.visible, "battle")
	await _wait_for_input()
	var tank: Tank = main.simulation.players[0].tank
	await _finger(1, _layout().stick_rest, true)
	await _finger_to(1, _layout().stick_rest + Vector2(60, 0))
	await _finger(0, _layout().fire_center, true)
	# The pause button is for another finger and never for the controls.
	var pause: Control = main.get_node("Hud/Pause")
	await _finger(2, pause.get_global_rect().get_center(), true)
	await _finger(2, pause.get_global_rect().get_center(), false)
	check_eq([main.state, controls.visible], [Main.State.PAUSE, false], "paused with a third finger")
	main.call("_resume")
	var place: Vector2i = tank.position
	await _finger_to(1, _layout().stick_rest + Vector2(-60, 0))
	await _wait_ticks(5)
	check_eq([tank.position, _touch_source().is_firing], [place, false], "fingers held over a pause count for nothing")
	main.simulation.field.base_alive = false
	await _wait_for_input()
	check_eq([main.state, controls.visible], [Main.State.OUTCOME, false], "outcome")
	await _close_touch()
	await _open()
	check(not (main.get_node(CONTROLS) as Control).visible, "never without a touch screen")
	await _close()


func test_background_pauses_and_releases() -> void:
	for what: int in [Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]:
		await _open_touch()
		await _finger(1, _layout().stick_rest, true)
		await _finger(0, _layout().fire_center, true)
		check(_touch_source().is_steering and _touch_source().is_firing, "two fingers")
		main.propagate_notification(what)
		check_eq(main.state, Main.State.PAUSE, "paused by %d" % what)
		check(not _touch_source().is_steering and not _touch_source().is_firing, "released by %d" % what)
		main.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await _wait_ticks(3)
		check_eq(main.state, Main.State.PAUSE, "does not go on by itself")
		for finger: int in 2:
			await _finger(finger, Vector2(5, 5), false)
		await _close_touch()


func test_whoever_is_out_takes_a_life_with_the_fire_button() -> void:
	await _open_touch(true, true)
	var player: Player = main.simulation.players[0]
	player.lives = 1
	main.simulation.call("_destroy", player.tank)
	main.simulation.players[1].lives = 3
	await _wait_ticks(2)
	player.respawn_left = 0
	await _wait_ticks(2)
	check_eq((main.get_node("Hud/Hint1") as Label).text, "Fire to take a life", "the hint fits a touch screen as well")
	await _finger(0, _layout().fire_center, true)
	await _finger(0, _layout().fire_center, false)
	check_eq(main.simulation.players[1].lives, 2, "taken")
	await _close_touch()


## `-- --touch` on a computer: Godot makes a touch from the click, and both arrive.
func test_mouse_as_a_finger() -> void:
	await _open_touch()
	Input.emulate_touch_from_mouse = true
	var pauses: Array[int] = [0]
	(main.get_node("Hud") as Hud).pause_chosen.connect(func() -> void: pauses[0] += 1)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = tree.root.get_final_transform() * _layout().fire_center
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _wait_for_input()
	check_eq(main.simulation.bullets.size(), 1, "one shot")
	await _click(main.get_node("Hud/Pause") as Control)
	check_eq([main.state, pauses[0]], [Main.State.PAUSE, 1], "one press of a button")
	Input.emulate_touch_from_mouse = false
	await _close_touch()


func test_steering_is_set_and_remembered() -> void:
	await _open_touch(false)
	for name: String in ["WithComputer", "WithFriend", "Settings", "Settings"]:
		await _tap(KEY_DOWN)
		check_eq(_selected(), name, "down the main menu")
	for name: String in ["WithFriend", "WithComputer", "OnePlayer"]:
		await _tap(KEY_UP)
		check_eq(_selected(), name, "and up again")
	main.call("_open_settings")
	await _wait_for_input()
	check(not (main.get_node(ROWS + "Controls") as Control).is_visible_in_tree(), "no list of keys")
	for name: String in ["Music", "Level", "Length", "Steering", "Back"]:
		await _tap(KEY_DOWN)
		check_eq(_selected(), name, "down the settings")
	await _tap(KEY_UP)
	check_eq((main.get_node(ROWS + "Steering/Value") as Label).text, "Stick", "default")
	await _tap(KEY_RIGHT)
	check_eq((main.get_node(ROWS + "Steering/Value") as Label).text, "Cross", "changed")
	check_eq(GameSettings.new(settings_path).steering, TouchSource.Steering.CROSS, "saved")
	main.call("_start_game")
	_skip_opening()
	await _wait_for_input()
	check((main.get_node(CONTROLS + "/Cross") as Control).visible and not (main.get_node(CONTROLS + "/Stick") as Control).visible, "the cross is shown")
	var tank: Tank = main.simulation.players[0].tank
	var arrow: Control = main.get_node(CONTROLS + "/Cross/Right")
	await _finger(0, arrow.get_global_transform() * (arrow.size / 2.0), true)
	check_eq(tank.direction, Direction.RIGHT, "and its arrow drives")
	check((arrow as TouchShape).is_pressed, "it looks pressed")
	await _finger(0, Vector2.ZERO, false)
	await _close_touch()
	await _open(true, true)
	check(not (main.get_node(ROWS + "Steering") as Control).visible and (main.get_node(ROWS + "Controls") as Control).visible, "without a touch screen as before")
	await _close()


## A finger that is already there steers and fires at once, a tap that is over does nothing.
func test_fingers_put_down_during_the_opening() -> void:
	for is_held: bool in [true, false]:
		await _open_touch(false)
		main.call("_start_game")
		await _finger(1, _layout().stick_rest, true)
		await _finger_to(1, _layout().stick_rest + Vector2(0, -60))
		await _finger(0, _layout().fire_center, true)
		var tank: Tank = main.simulation.players[0].tank
		var place: Vector2i = tank.position
		if not is_held:
			await _finger(0, Vector2.ZERO, false)
			await _finger(1, Vector2.ZERO, false)
		check_eq([main.state, tank.position, main.simulation.bullets.size()], [Main.State.OPENING, place, 0], "nothing moves in the opening")
		main.set("_opening_left", 1)
		await _wait_ticks(4)
		check_eq(main.state, Main.State.BATTLE, "battle")
		check_eq([tank.position.y < place.y, main.simulation.bullets.size()], [is_held, 1 if is_held else 0], "drives and shoots, held: %s" % is_held)
		for finger: int in 2:
			await _finger(finger, Vector2.ZERO, false)
		await _close_touch()


func test_opening_without_focus_releases_the_fingers() -> void:
	await _open_touch(false)
	main.call("_start_game")
	await _finger(0, _layout().fire_center, true)
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	main.set("_opening_left", 1)
	await _wait_ticks(4)
	check_eq([main.state, main.simulation.bullets.size()], [Main.State.BATTLE, 0], "no shot")
	await _finger(0, Vector2.ZERO, false)
	await _close_touch()


func test_opening_covers_no_controls() -> void:
	await _open_touch(false, true)
	var size_before: Vector2i = tree.root.size
	main.set("_mode", MainMenu.Mode.WITH_COMPUTER)
	for size: Vector2i in [Vector2i(1748, 804), Vector2i(1334, 750), Vector2i(1200, 900)]:
		tree.root.size = size
		main.call("_start_game")
		# As in a game with a friend.
		var places: Array[Vector3] = []
		for player: Player in main.simulation.players:
			places.append(GameView.to_world(player.spawn + Vector2i.ONE * Field.HALF_TILE, Main.NAME_HEIGHT))
		(main.get_node("Opening") as Opening).open(1, 20, Difficulty.Level.MEDIUM, ["W".repeat(12), "W".repeat(12)] as Array[String], places)
		await _wait_for_input()
		var stick: Rect2 = Rect2(_layout().stick_rest, Vector2.ZERO).grow(_layout().stick_radius)
		var fire: Rect2 = Rect2(_layout().fire_center, Vector2.ZERO).grow(_layout().fire_radius)
		for path: String in ["Center/Plate", "Name1", "Name2"]:
			var text: Control = main.get_node("Opening/" + path)
			check(text.is_visible_in_tree(), "%s is there" % path)
			for control: Rect2 in [stick, fire, _layout().cross]:
				check(not control.intersects(text.get_global_rect()), "%s at %s: %s, %s" % [path, size, text.get_global_rect(), control])
	tree.root.size = size_before
	await _close_touch()


## A thumb may still rest or move on the screen when a window opens, and a keyboard hides the items from the pointer.
func test_every_tap_presses_a_button() -> void:
	var presses: Array[int] = [0]
	await _open_touch()
	(main.get_node("PauseMenu") as PauseMenu).continue_chosen.connect(func() -> void: presses[0] += 1)
	var rest: Vector2 = _layout().stick_rest
	for case: Array in [["one finger", 0, false, false], ["after a key", 0, true, false], ["another finger rests", 1, false, false], ["another finger moves", 1, false, true], ["after a key as well", 1, true, true]]:
		presses[0] = 0
		if case[1] == 1:
			await _finger(0, rest, true)
		main.call("_pause")
		await _wait_for_input()
		if case[2]:
			await _tap(KEY_F1)
		var place: Vector2 = (main.get_node("PauseMenu/Center/Plate/Items/Continue") as Control).get_global_rect().get_center()
		await _finger(case[1] as int, place, true)
		if case[3]:
			await _finger_to(0, rest + Vector2(80, -80))
		await _finger_to(case[1] as int, place + Vector2(15, 8))
		await _finger(case[1] as int, place + Vector2(15, 8), false)
		check_eq([main.state, presses[0]], [Main.State.BATTLE, 1], "%s" % case[0])
		await _finger(0, rest, false)
	await _close_touch()


## An iPhone in both landscape orientations, an iPhone without a notch and an iPad.
func test_interface_stays_in_the_safe_area() -> void:
	await _open_touch(true, true)
	var hud: Hud = main.get_node("Hud")
	hud.own_indices = [0, 1]
	for player: Player in main.simulation.players:
		player.lives = 1
	(main.get_node("WaitingSign") as WaitingSign).show_for("W".repeat(12), true)
	(main.get_node("Notice") as Notice).show_text("Sound off")
	(main.get_node("MainMenu") as Control).show()
	(main.get_node("SettingsWindow") as Control).show()
	var root: Window = tree.root
	var size_before: Vector2i = root.size
	for case: Array in [
		[Vector2i(1748, 804), [124, 0, 124, 42]], [Vector2i(1748, 804), [124, 0, 0, 42]], [Vector2i(1748, 804), [0, 0, 124, 42]],
		[Vector2i(1334, 750), [0, 0, 0, 0]], [Vector2i(1200, 900), [0, 0, 0, 24]],
	]:
		root.size = case[0]
		insets.assign(case[1] as Array)
		await _wait_for_input()
		var view: Vector2 = root.get_visible_rect().size
		var scale: float = view.x / root.size.x
		var area: Rect2 = Rect2(insets[0], insets[1], root.size.x - insets[0] - insets[2], root.size.y - insets[1] - insets[3])
		area = Rect2(area.position * scale, area.size * scale).grow(0.5)
		var title: String = " at %s with %s" % [root.size, insets]
		check(absf((hud.get_node("Scores") as Control).get_global_rect().get_center().x - view.x / 2.0) <= 1.0, "the scores stay over the field" + title)
		for hint: Label in [hud.get_node("Hint1"), hud.get_node("Hint2")]:
			hint.text = "Fire to take a life"
			hint.show()
		await tree.process_frame
		var paths: Array[String] = [
			"Hud/Stage", "Hud/Pause", "Hud/Scores", "Hud/Hint1", "Hud/Hint2", "WaitingSign/Plate", "Notice/Plate", "MainMenu/Corner/Version",
			"TouchControls/Fire", "TouchControls/Stick", "MainMenu/Center/Lines/Plate/Items", "SettingsWindow/Center/Plate/Items",
		]
		for path: String in paths:
			var rect: Rect2 = (main.get_node(path) as Control).get_global_rect()
			check(area.encloses(rect), "%s: %s in %s" % [path, rect, area] + title)
		var fire: Rect2 = (main.get_node("TouchControls/Fire") as Control).get_global_rect()
		var stick: Rect2 = (main.get_node("TouchControls/Stick") as Control).get_global_rect()
		for hint: String in ["Hud/Hint1", "Hud/Hint2"]:
			var rect: Rect2 = (main.get_node(hint) as Control).get_global_rect()
			check(not rect.intersects(fire) and not rect.intersects(stick) and not rect.intersects(_layout().cross), "%s is clear of the controls" % hint + title)
		if view.x > 1400.0:
			var shown: Array[Rect2] = [fire, stick, _layout().cross, (main.get_node("Hud/Hint1") as Control).get_global_rect(), (main.get_node("Hud/Hint2") as Control).get_global_rect()]
			for rect: Rect2 in shown:
				_check_free(rect, title)
	root.size = size_before
	await _close_touch()


## A phone with its keyboard open: the field and the message under it stay above it.
func test_field_stays_above_the_keyboard() -> void:
	await _open_touch(false)
	var size_before: Vector2i = tree.root.size
	tree.root.size = Vector2i(1748, 804)
	await _wait_for_input()
	main.call("_open_lobby")
	var menu: FriendMenu = main.get_node("FriendLobby/FriendMenu")
	check_eq(_selected(), "Create", "the keyboard waits for a touch on the name")
	var name_field: LineEdit = menu.get_node("Center/Plate/Items/TankName")
	await _check_above_keyboard(menu, name_field)
	(menu.get_node("Center/Plate/Items/Join") as Button).pressed.emit()
	var join: FriendJoin = main.get_node("FriendLobby/FriendJoin")
	var code: LineEdit = join.get_node("Center/Plate/Items/Code")
	check(code.is_editing(), "a code can be typed at once")
	join.show_problem(FriendLobby.MESSAGES[FriendGame.Ending.UNKNOWN_CODE])
	await _check_above_keyboard(join, join.get_node("Center/Plate/Items/Status") as Control)
	for field: LineEdit in [name_field, code]:
		check(field.virtual_keyboard_enabled, "a keyboard for " + field.name)
	(join.get_node("Center/Plate/Items/Back") as Control).mouse_entered.emit()
	check(code.is_editing(), "a button that moves under the finger does not end the typing")
	# The keyboard covers the buttons, so there are two ways to send it away.
	await _tap(KEY_ENTER)
	check(not code.is_editing(), "Return")
	_accept_clicks()
	await _touch(code, true)
	await _touch(code, false)
	check(code.is_editing(), "a touch on the field")
	await _touch(join.get_node("Center/Plate/Items/Title") as Control, true)
	await _touch(join.get_node("Center/Plate/Items/Title") as Control, false)
	check(not code.is_editing(), "a touch beside the field")
	_accept_clicks()
	await _touch(join.get_node("Center/Plate/Items/Back") as Control, true)
	await _touch(join.get_node("Center/Plate/Items/Back") as Control, false)
	check(menu.is_visible_in_tree(), "back without a key")
	tree.root.size = size_before
	await _close_touch()


func _check_above_keyboard(window: Control, lowest: Control) -> void:
	await tree.process_frame
	await tree.process_frame
	var before: float = lowest.get_global_rect().end.y
	for height: int in [418, 200, 418, 0]:
		keyboard_height = height
		for frame: int in 3:
			await tree.process_frame
		var top: float = window.size.y * (1.0 - height / 804.0)
		check(lowest.get_global_rect().end.y <= top, "%s with %d: %s, %s" % [lowest.name, height, lowest.get_global_rect().end.y, top])
	check_eq(lowest.get_global_rect().end.y, before, "back in its place")


## Of the field with its frame and of everything beside it.
func _check_free(rect: Rect2, title: String) -> void:
	var camera: Camera3D = main.get_node("Camera")
	var view: GameView = main.get_node("View")
	var nodes: Array[Node] = [view.find_child("Stand", true, false), (view.get("_reserve") as Node).get_child(0)]
	nodes.append_array((view.get("_player_boards") as Node).get("_boards") as Array)
	nodes.append(view.get("_base_board") as Node)
	for node: Node in nodes:
		if node == null:
			check(false, "everything beside the field is found")
			continue
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var points: PackedVector2Array = []
			for corner: int in 8:
				points.append(camera.unproject_position(mesh.global_transform * mesh.get_aabb().get_endpoint(corner)))
			var outline: PackedVector2Array = Geometry2D.convex_hull(points)
			var corners: PackedVector2Array = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
			check(Geometry2D.intersect_polygons(outline, corners).is_empty(), "%s covers %s of %s" % [rect, mesh.name, node.name] + title)


## A battle on a touch device, or only the main menu.
func _open_touch(in_battle: bool = true, with_computer: bool = false) -> void:
	TouchDevice.is_present = true
	SafeArea.read_area = func() -> Rect2i:
		var root: Window = tree.root
		return Rect2i(root.position + Vector2i(insets[0], insets[1]), root.size - Vector2i(insets[0] + insets[2], insets[1] + insets[3]))
	SafeArea.read_keyboard_height = func() -> int: return keyboard_height
	await _open(true, not in_battle, false, with_computer)
	await _wait_for_input()


func _close_touch() -> void:
	await _close()
	TouchDevice.is_present = false
	SafeArea.read_area = DisplayServer.get_display_safe_area
	SafeArea.read_keyboard_height = func() -> int: return 0


func _touch_source() -> TouchSource:
	return main.get("_touch")


func _layout() -> TouchLayout:
	return _touch_source().layout


## In units of the viewport.
func _finger(index: int, place: Vector2, pressed: bool) -> void:
	_send_touch(index, place, pressed)
	await _wait_for_input()


func _send_touch(index: int, place: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = tree.root.get_final_transform() * place
	event.pressed = pressed
	Input.parse_input_event(event)


func _finger_to(index: int, place: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = tree.root.get_final_transform() * place
	Input.parse_input_event(event)
	await _wait_for_input()
