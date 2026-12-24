extends "res://tests/support/base_test.gd"
## The whole main scene: real Godot input, simulation and view.

const Main: GDScript = preload("res://game/main.gd")

var main: Main


func test_focus_loss_releases_keys() -> void:
	await _open()
	for what: int in [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]:
		var tank: Tank = main.simulation.tanks[0]
		var origin: Vector2i = tank.position
		_press(KEY_W, true)
		await _wait_ticks(5)
		check(tank.position != origin, "tank moves")
		main.notification(what)
		await _wait_ticks(2)
		var stopped: Vector2i = tank.position
		await _wait_ticks(5)
		check_eq(tank.position, stopped, "tank stands still without focus, notification %d" % what)
		_press(KEY_W, false)
	await _close()


func test_play_lose_and_restart() -> void:
	await _open()
	var view: GameView = main.get_node("View")
	var origin_nodes: int = view.get_child_count()
	var game_over: CanvasLayer = main.get_node("GameOver")
	var first: Simulation = main.simulation
	var origin: Vector2i = first.tanks[0].position
	var origin_cells: PackedByteArray = first.field.cells.duplicate()
	check_eq(first.tanks.size(), 1, "one player")

	_press(KEY_D, true)
	await _wait_ticks(30)
	_press(KEY_D, false)
	check(first.tanks[0].position.x > origin.x, "tank moves right")
	_press(KEY_SPACE, true)
	for tick: int in 300:
		if first.state == Simulation.State.GAME_OVER:
			break
		await tree.physics_frame
	_press(KEY_SPACE, false)
	await _wait_ticks(2)
	check_eq(first.state, Simulation.State.GAME_OVER, "base destroyed through the wall")
	check(first.field.cells != origin_cells, "brick destroyed")
	check(game_over.visible, "defeat text is visible")

	_press(KEY_R, true)
	_press(KEY_R, false)
	await _wait_ticks(3)
	check(main.simulation != first, "a new game started")
	check_eq(main.simulation.tanks[0].position, origin, "tank is at its start position")
	check_eq(main.simulation.field.cells, origin_cells, "field is intact")
	check(main.simulation.field.base_alive, "base is intact")
	check(not game_over.visible, "text is hidden")
	check_eq(view.get_child_count(), origin_nodes, "nodes of the previous game are removed")
	await _close()


func _open() -> void:
	var packed: PackedScene = load("res://game/main.tscn")
	main = packed.instantiate()
	tree.root.add_child(main)
	await tree.physics_frame


func _close() -> void:
	main.queue_free()
	await tree.process_frame


func _wait_ticks(count: int) -> void:
	for tick: int in count:
		await tree.physics_frame


func _press(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
