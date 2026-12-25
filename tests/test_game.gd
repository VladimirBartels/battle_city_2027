extends "res://tests/support/base_test.gd"
## The whole main scene: real Godot input, simulation and view.

const Main: GDScript = preload("res://game/main.gd")
const CoreTest: GDScript = preload("res://tests/support/core_test.gd")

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
	# Until the models of the warm-up are gone.
	for frame: int in 3:
		await tree.process_frame
	await _wait_ticks(2)
	var origin_nodes: int = view.get_child_count()
	var outcome: CanvasLayer = main.get_node("Outcome")
	var first: Simulation = main.simulation
	var first_seed: int = main.battle_seed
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
	check(outcome.visible, "defeat text is visible")

	_press(KEY_R, true)
	_press(KEY_R, false)
	await _wait_ticks(3)
	check(main.simulation != first, "a new game started")
	check(main.battle_seed != first_seed, "with a new seed")
	check_eq(main.simulation.tanks[0].position, origin, "tank is at its start position")
	check_eq(main.simulation.field.cells, origin_cells, "field is intact")
	check(main.simulation.field.base_alive, "base is intact")
	check(not outcome.visible, "text is hidden")
	check_eq(view.get_child_count(), origin_nodes, "nodes of the previous game are removed")
	await _close()


func test_battle_runs_and_restarts() -> void:
	await _open(false)
	await _wait_ticks(5)
	var first: Simulation = main.simulation
	check_eq(first.tanks.size(), 2, "the first enemy has arrived")
	var origin: Vector2i = first.tanks[1].position
	await _wait_ticks(20)
	check(first.tanks[1].position != origin, "it drives by itself")
	_check_hud("Lives: 3", "Enemies: 20", "during the battle")
	first.players[0].lives = 2
	first.tanks.remove_at(1)
	await _wait_ticks(2)
	_check_hud("Lives: 2", "Enemies: 19", "after a lost life and a destroyed enemy")
	first.bonus = Bonus.new(0, Bonus.Type.CLOCK, first.players[0].tank.position)
	await _wait_ticks(2)
	check_eq((main.get_node("Hud/Numbers/Score") as Label).text, "Score: 500", "score after a bonus")
	check(first.freeze_left > 0, "the clock works")
	first.field.base_alive = false
	await _wait_ticks(2)
	check_eq(first.state, Simulation.State.GAME_OVER, "defeat")
	_press(KEY_R, true)
	_press(KEY_R, false)
	await _wait_ticks(3)
	check(main.simulation != first, "a new battle")
	check_eq(main.simulation.players[0].lives, 3, "all lives are back")
	check_eq(main.simulation.enemies_left(), 20, "all enemies are back")
	check_eq([main.simulation.players[0].score, main.simulation.freeze_left], [0, 0], "no score, no clock")
	check_eq((main.get_node("Hud/Numbers/Score") as Label).text, "Score: 0", "score after the restart")
	check_eq(main.simulation.state, Simulation.State.PLAYING, "in progress")
	_check_hud("Lives: 3", "Enemies: 20", "after the restart")
	await _close()


func test_sound_can_be_switched_off() -> void:
	await _open()
	var audio: GameAudio = main.get_node("Audio")
	var notice: Notice = main.get_node("Notice")
	var text: Label = notice.get_node("Plate/Text")
	check(not audio.is_muted and not notice.visible, "sound is on at first")
	_press(KEY_M, true)
	await _wait_for_input()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "everything is silent")
	check_eq([notice.visible, text.text], [true, "Sound off"], "note")
	var held: InputEventKey = InputEventKey.new()
	held.physical_keycode = KEY_M
	held.pressed = true
	held.echo = true
	Input.parse_input_event(held)
	await _wait_for_input()
	check(audio.is_muted, "holding the key changes nothing")
	_press(KEY_M, false)
	var first: Simulation = main.simulation
	_press(KEY_R, true)
	_press(KEY_R, false)
	await _wait_for_input()
	check(main.simulation != first and audio.is_muted, "a restart keeps it off")
	await _close()
	await _open()
	audio = main.get_node("Audio")
	check(audio.is_muted, "a new scene as well")
	_press(KEY_M, true)
	_press(KEY_M, false)
	await _wait_for_input()
	check(not audio.is_muted, "on again")
	check_eq((main.get_node("Notice/Plate/Text") as Label).text, "Sound on", "note")
	AudioServer.set_bus_mute(0, false)
	await _close()


func test_battle_is_heard() -> void:
	await _open(false)
	main.set_physics_process(false)
	var audio: GameAudio = main.get_node("Audio")
	var music: AudioStreamPlayer = audio.get("_music")
	check(music.playing and music.stream == audio.sounds.stage_start, "the intro plays")
	main.simulation.field.base_alive = false
	for tick: int in 100:
		main.call("_physics_process", 0.0)
	check_eq(music.stream, audio.sounds.defeat, "defeat")
	main.call("_start")
	check_eq(music.stream, audio.sounds.stage_start, "the intro after a restart")
	await _close()


func test_battle_repeats_from_its_seed() -> void:
	await _open(false)
	main.set_physics_process(false)
	# The first enemy brings a bonus, so chance for bonuses matters from the start.
	main.balance.flashing_enemies = [1]
	main.call("_start")
	var again: Simulation = Simulation.new(
		load(main.stage_path) as Stage, main.balance, CoreTest.make_generator(main.battle_seed + 1)
	)
	var commands: BattleCommands = BattleCommands.new(
		again, [KeyboardSource.new()] as Array[CommandSource], main.balance.enemy_behavior,
		CoreTest.make_generator(main.battle_seed)
	)
	for tick: int in 600:
		if tick == 20:
			for simulation: Simulation in [main.simulation, again]:
				_hit(simulation, simulation.tanks[1])
		main.call("_physics_process", 0.0)
		again.tick(commands.next_commands())
		if tick == 20:
			# Not `again.bonus`: it may appear right at the player and be taken in the same tick.
			check(
				again.events.any(func(event: GameEvent) -> bool: return event.type == GameEvent.Type.BONUS_SPAWNED),
				"there is a bonus"
			)
	check_eq(CoreTest.snapshot(main.simulation), CoreTest.snapshot(again), "the same battle")
	await _close()


func _hit(simulation: Simulation, enemy: Tank) -> void:
	var bullet: Bullet = Bullet.new()
	bullet.owner_id = -1
	bullet.team = Tank.Team.PLAYER
	bullet.position = enemy.center()
	bullet.direction = Direction.UP
	bullet.speed = Field.CELL
	simulation.bullets.append(bullet)


func _check_hud(lives: String, enemies: String, title: String) -> void:
	check_eq((main.get_node("Hud/Numbers/Lives") as Label).text, lives, "lives " + title)
	check_eq((main.get_node("Hud/Enemies") as Label).text, enemies, "enemies " + title)


func _open(peaceful: bool = true) -> void:
	var packed: PackedScene = load("res://game/main.tscn")
	main = packed.instantiate()
	# The seed is new every time, so enemies would make these tests random.
	main.balance = main.balance.duplicate()
	main.balance.enemy_limit = 0 if peaceful else 4
	tree.root.add_child(main)
	await tree.physics_frame


func _close() -> void:
	main.queue_free()
	# The scene waits a moment when it goes. The ticks missed meanwhile follow in the next frame, before any input.
	for frame: int in 3:
		await tree.process_frame


func _wait_ticks(count: int) -> void:
	for tick: int in count:
		await tree.physics_frame


## Input arrives once per frame, and on a busy computer several ticks fit into one frame.
func _wait_for_input() -> void:
	for frame: int in 2:
		await tree.process_frame
	await _wait_ticks(2)


func _press(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
