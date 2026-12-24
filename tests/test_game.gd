extends "res://tests/support/base_test.gd"
## Главная сцена целиком: настоящий ввод Godot, симуляция и представление.

const Main: GDScript = preload("res://game/main.gd")

var main: Main


func test_focus_loss_releases_keys() -> void:
	await _open()
	for what: int in [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]:
		var tank: Tank = main.simulation.tanks[0]
		var origin: Vector2i = tank.position
		_press(KEY_W, true)
		await _wait_ticks(5)
		check(tank.position != origin, "танк едет")
		main.notification(what)
		await _wait_ticks(2)
		var stopped: Vector2i = tank.position
		await _wait_ticks(5)
		check_eq(tank.position, stopped, "без фокуса танк стоит, уведомление %d" % what)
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
	check_eq(first.tanks.size(), 1, "игрок один")

	_press(KEY_D, true)
	await _wait_ticks(30)
	_press(KEY_D, false)
	check(first.tanks[0].position.x > origin.x, "танк едет вправо")
	_press(KEY_SPACE, true)
	for tick: int in 300:
		if first.state == Simulation.State.GAME_OVER:
			break
		await tree.physics_frame
	_press(KEY_SPACE, false)
	await _wait_ticks(2)
	check_eq(first.state, Simulation.State.GAME_OVER, "база уничтожена через стену")
	check(first.field.cells != origin_cells, "кирпич разрушен")
	check(game_over.visible, "надпись поражения видна")

	_press(KEY_R, true)
	_press(KEY_R, false)
	await _wait_ticks(3)
	check(main.simulation != first, "началась новая игра")
	check_eq(main.simulation.tanks[0].position, origin, "танк на месте")
	check_eq(main.simulation.field.cells, origin_cells, "поле целое")
	check(main.simulation.field.base_alive, "база цела")
	check(not game_over.visible, "надпись скрыта")
	check_eq(view.get_child_count(), origin_nodes, "узлы прошлой игры убраны")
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
