extends "res://tests/support/main_test.gd"
## Two humans at one keyboard, in the whole main scene.

const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")
const PLAIN: String = "res://tests/data/stage_plain.tres"
const ITEMS: String = "MainMenu/Center/Lines/Plate/Items/"
const FOCUS_OUT: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT
const FOCUS_IN: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_IN
const L: KeyLocation = KEY_LOCATION_LEFT
const R: KeyLocation = KEY_LOCATION_RIGHT

## The location of every Shift key that is down, as on a real keyboard.
var _shifts: Array[KeyLocation] = []


func test_choice_in_the_menu() -> void:
	await _open_menu()
	var button: Button = main.get_node(ITEMS + "TwoPlayers")
	check_eq([button.text, button.get_index()], ["2 players", (main.get_node(ITEMS + "OnePlayer") as Button).get_index() + 1], "after 1 player")
	await _tap(KEY_DOWN)
	check_eq(_selected(), "TwoPlayers", "selected by the keyboard")
	await _tap(KEY_ENTER)
	_check_game("keyboard")
	main.call("_show_menu")
	await _tap(KEY_S)
	await _tap(KEY_S)
	check_eq(_selected(), "WithComputer", "then the computer")
	await _tap(KEY_W)
	await _tap(KEY_SPACE)
	_check_game("W, S and Space")
	main.call("_show_menu")
	await _wait_for_input()
	_accept_clicks()
	await _move(button)
	check_eq(_selected(), "TwoPlayers", "selected by the mouse")
	await _click(button)
	_check_game("mouse")
	main.call("_show_menu")
	await _wait_for_input()
	_accept_clicks()
	await _touch(button, true)
	await _touch(button, false)
	_check_game("touch")
	await _close()


func test_new_games_and_stages_keep_the_mode() -> void:
	await _open_game([PLAIN, PLAIN])
	main.simulation.base_lives = 2
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await _choose("Outcome/Center/Plate/Items/StageAgain")
	_check_game("stage again")
	_skip_opening()
	_win()
	await _wait_for_input()
	await _choose("Outcome/Center/Plate/Items/NextStage")
	_check_game("next stage")
	_skip_opening()
	_win()
	await _wait_for_input()
	await _end_ceremony()
	await _click(main.get_node("Ceremony/Scene/%PlayAgain") as Control)
	_check_game("play again after the ceremony")
	_skip_opening()
	await _tap(KEY_P)
	for press: int in 2:
		await _click(main.get_node("PauseMenu/Center/Plate/Items/NewGame") as Control)
		await _wait_for_lock()
	_check_game("new game")
	for way: String in ["PlayAgain", "R"]:
		_skip_opening()
		main.simulation.base_lives = 1
		main.simulation.field.base_alive = false
		await _wait_for_input()
		if way == "R":
			await _tap(KEY_R)
		else:
			await _choose("Outcome/Center/Plate/Items/PlayAgain")
		_check_game("after a defeat: " + way)
	await _close()


func test_each_drives_the_own_tank() -> void:
	await _open_game()
	for index: int in 2:
		check_eq(main.simulation.players[index].spawn, (load(PLAIN) as Stage).player_spawns[index] * Field.HALF_TILE, "spawn point %d" % index)
	for case: Array in [[KEY_W, [Direction.UP, -1]], [KEY_UP, [-1, Direction.UP]], [KEY_A, [Direction.LEFT, -1]], [KEY_RIGHT, [-1, Direction.RIGHT]]]:
		var places: Array[Vector2i] = _places()
		_press(case[0])
		await _wait_for_input()
		_press(case[0], false)
		await _wait_for_input()
		for index: int in 2:
			var name: String = "%s: tank %d" % [OS.get_keycode_string(case[0]), index + 1]
			check_eq(_places()[index] != places[index], case[1][index] >= 0, name)
			if case[1][index] >= 0:
				check_eq(main.simulation.players[index].tank.direction, case[1][index], "direction of " + name)
	for case: Array in [[KEY_SPACE, [0]], [KEY_SLASH, [1]]]:
		main.simulation.bullets.clear()
		await _tap(case[0])
		check_eq(_shooters(), case[1], OS.get_keycode_string(case[0]))
	for case: Array in [[L, []], [R, [1]]]:
		main.simulation.bullets.clear()
		_shift(case[0], true)
		_shift(case[0], false)
		await _wait_for_input()
		check_eq(_shooters(), case[1], "Shift %d" % case[0])
	await _close()


## Every key of the game with the right Shift held, and both driving and firing at once.
func test_both_at_once() -> void:
	await _open_game()
	main.simulation.bullets.clear()
	var places: Array[Vector2i] = _places()
	_shift(R, true)
	for key: Key in [KEY_UP, KEY_W, KEY_SPACE]:
		_press(key)
	await _wait_ticks(8)
	for index: int in 2:
		check(_places()[index].y < places[index].y, "tank %d drives" % (index + 1))
	check_eq(_shooters(), [0, 1], "both fire")
	for key: Key in [KEY_UP, KEY_W, KEY_SPACE]:
		_press(key, false)
	await _wait_for_input()
	_check_sources([[Direction.NONE, false], [Direction.NONE, true]], "only the Shift is left")
	await _tap(KEY_M)
	check((main.get_node("Audio") as GameAudio).is_muted, "M")
	for key: Key in [KEY_P, KEY_ESCAPE]:
		await _tap(key)
		check_eq(main.state, Main.State.PAUSE, OS.get_keycode_string(key))
		await _tap(key)
		check_eq(main.state, Main.State.BATTLE, "and on")
	main.simulation.base_lives = 1
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await _tap(KEY_R)
	_check_game("R")
	_shift(R, false)
	await _close()


func test_both_shift_keys() -> void:
	await _open_game()
	main.set_physics_process(false)
	for order: Array in [[R, L, R, L], [R, L, L, R], [L, R, R, L], [L, R, L, R]]:
		for location: KeyLocation in order:
			_shift(location, not _shifts.has(location))
			await _wait_for_input()
			_sources()[1].next_command()
			_check_sources([[Direction.NONE, false], [Direction.NONE, _shifts.has(R)]], "order %s, down: %s" % [order, _shifts])
	# One of them is released in the pause.
	_shift(R, true)
	await _tap(KEY_P)
	_shift(L, true)
	await _tap(KEY_P)
	_shift(R, false)
	await _wait_for_input()
	_check_sources([[Direction.NONE, false], [Direction.NONE, false]], "held over a pause and then released")
	_shift(L, false)
	await _close()


func test_held_keys_are_released() -> void:
	await _open_game()
	main.set_physics_process(false)
	var still: Array = [[Direction.NONE, false], [Direction.NONE, false]]
	for way: String in ["pause", "focus", "outcome", "menu"]:
		if main.state != Main.State.BATTLE:
			main.call("_enter", Main.State.BATTLE)
		_shift(R, true)
		for key: Key in [KEY_A, KEY_SPACE, KEY_DOWN, KEY_SLASH]:
			_press(key)
		await _wait_for_input()
		_check_sources([[Direction.LEFT, true], [Direction.DOWN, true]], "before: " + way)
		match way:
			"pause":
				await _tap(KEY_ESCAPE)
				_check_sources(still, "in the pause")
				await _tap(KEY_ESCAPE)
			"focus":
				main.propagate_notification(FOCUS_OUT)
				check_eq(main.state, Main.State.PAUSE, "paused without focus")
				main.propagate_notification(FOCUS_IN)
				_check_sources(still, "without focus")
				await _tap(KEY_P)
			"outcome":
				main.simulation.base_lives = 1
				main.simulation.field.base_alive = false
				main.call("_physics_process", 0.0)
				check_eq(main.state, Main.State.OUTCOME, "the end of the battle")
			"menu":
				main.call("_show_menu")
		_check_sources(still, "after: " + way)
		# Repeats of the keys that are still held.
		for key: Key in [KEY_A, KEY_SPACE, KEY_DOWN, KEY_SLASH]:
			_press(key, true, true)
		await _wait_for_input()
		_check_sources(still, "until a new press: " + way)
		for key: Key in [KEY_A, KEY_SPACE, KEY_DOWN, KEY_SLASH]:
			_press(key, false)
		_shift(R, false)
		await _wait_for_input()
	await _close()


## The first press after it fires, also when no other key comes in between.
func test_shift_and_focus() -> void:
	for mode: String in ["OnePlayer", "TwoPlayers"]:
		for case: String in ["released outside", "released later", "both released later", "in the opening"]:
			var title: String = "%s, %s" % [mode, case]
			await _open_menu()
			(main.get_node(ITEMS + mode) as Button).pressed.emit()
			if case != "in the opening":
				_skip_opening()
			_shift(R, true)
			if case == "both released later":
				_shift(L, true)
			await _wait_for_input()
			main.propagate_notification(FOCUS_OUT)
			if case in ["released outside", "in the opening"]:
				_shifts.clear()
			main.propagate_notification(FOCUS_IN)
			if case == "both released later":
				_shift(R, false)
				_shift(L, false)
				await _wait_for_input()
			_accept_clicks()
			if case == "in the opening":
				_skip_opening()
			else:
				check_eq(main.state, Main.State.PAUSE, "paused: " + title)
				await _click(main.get_node("PauseMenu/Center/Plate/Items/Continue") as Control)
			check_eq(main.state, Main.State.BATTLE, "goes on: " + title)
			main.simulation.bullets.clear()
			if case == "released later":
				_shift(R, false)
			await _wait_ticks(10)
			check_eq(_shooters(), [], "nothing by itself: " + title)
			_shift(R, true)
			await _wait_for_input()
			check_eq(_shooters(), [0 if mode == "OnePlayer" else 1], "the first press: " + title)
			_shift(R, false)
			await _close()


## Player 2 may still be shooting while player 1 uses the windows.
func test_windows_work_with_a_held_shift() -> void:
	await _open_game([PLAIN, PLAIN])
	_shift(R, true)
	await _wait_for_input()
	await _tap(KEY_P)
	for step: Array in [[KEY_DOWN, "NewGame"], [KEY_S, "MainMenu"], [KEY_W, "NewGame"], [KEY_UP, "Continue"], [KEY_TAB, "MainMenu"]]:
		await _tap(step[0])
		check_eq(_selected(), step[1], "pause: " + OS.get_keycode_string(step[0]))
	await _tap(KEY_UP)
	await _tap(KEY_UP)
	await _tap(KEY_ENTER)
	check_eq(main.state, Main.State.BATTLE, "Enter continues")
	# The Shift is known to be down all the time.
	_shift(L, true)
	_shift(R, false)
	await _wait_ticks(2)
	main.simulation.bullets.clear()
	await _wait_ticks(10)
	check_eq(_shooters(), [], "its release is one")
	_shift(R, true)
	_shift(L, false)
	await _wait_for_input()
	_win()
	await _wait_for_input()
	(main.get_node("Outcome/Delay") as Timer).timeout.emit()
	await _tap(KEY_DOWN)
	check_eq(_selected(), "MainMenu", "outcome: down")
	await _tap(KEY_W)
	await _tap(KEY_ENTER)
	_check_game("outcome: Enter")
	_skip_opening()
	_win()
	await _wait_for_input()
	await _end_ceremony()
	await _tap(KEY_RIGHT)
	check_eq(_selected(), "MainMenu", "ceremony: right")
	await _tap(KEY_A)
	check_eq(_selected(), "PlayAgain", "ceremony: A")
	await _tap(KEY_ENTER)
	_check_game("ceremony: Enter")
	_shift(R, false)
	await _close()


## The sign is on the side of whoever is out, and only the own fire key takes the life.
func test_player_who_is_out() -> void:
	for out: int in 2:
		for own_key: Key in [KEY_SPACE] if out == 0 else [KEY_SHIFT, KEY_SLASH]:
			await _open_game()
			check_eq(_hint_texts(), ["", ""], "nobody is out")
			_destroy_last_life(out)
			await _wait_for_input()
			check_eq(_hint_texts(), ["Take a life in 5", ""] if out == 0 else ["", "Take a life in 5"], "counts down")
			await _wait_ticks(main.balance.take_life_delay)
			var ready: Array = ["Fire to take a life", ""] if out == 0 else ["", "Fire to take a life"]
			check_eq(_hint_texts(), ready, "ready")
			for key: Key in [KEY_SHIFT, KEY_SLASH, KEY_ENTER] if out == 0 else [KEY_SPACE, KEY_ENTER]:
				await _fire(key)
			_shift(L, true)
			_shift(L, false)
			await _wait_for_input()
			check_eq(_lives(), [0, 3] if out == 0 else [3, 0], "no other key: player %d" % (out + 1))
			check_eq(_hint_texts(), ready, "it still can")
			await _fire(own_key)
			check_eq(_lives(), [1, 2] if out == 0 else [2, 1], "the own key: " + OS.get_keycode_string(own_key))
			check_eq(_hint_texts(), ["", ""], "no sign any more")
			await _wait_ticks(main.balance.respawn_delay)
			check(main.simulation.players[out].tank != null, "a tank again")
			await _close()


## Of the other modes, also after a game of two: the human has the keys of both players.
func test_the_next_game() -> void:
	await _open_game()
	for with_computer: bool in [false, true]:
		main.call("_show_menu")
		(main.get_node(ITEMS + ("WithComputer" if with_computer else "OnePlayer")) as Button).pressed.emit()
		check_eq(main.get("_opening_left"), 120, "the usual opening")
		check(not _name_label(0).visible and not _name_label(1).visible, "without names")
		_skip_opening()
		check_eq(main.simulation.players.size(), 2 if with_computer else 1, "players")
		if with_computer:
			_sources()[1] = FixedSource.new()
		for key: Key in [KEY_UP, KEY_W]:
			var place: Vector2i = _places()[0]
			_press(key)
			await _wait_for_input()
			_press(key, false)
			await _wait_for_input()
			check(_places()[0].y < place.y, OS.get_keycode_string(key))
		main.simulation.bullets.clear()
		_shift(L, true)
		_shift(L, false)
		await _wait_for_input()
		check_eq(_shooters(), [], "the left Shift does nothing")
		for key: Key in [KEY_SPACE, KEY_SHIFT, KEY_SLASH]:
			main.simulation.bullets.clear()
			await _fire(key)
			check_eq(_shooters(), [0], "%s, with computer: %s" % [OS.get_keycode_string(key), with_computer])
		if with_computer:
			for key: Key in [KEY_SPACE, KEY_SHIFT, KEY_SLASH]:
				main.simulation.players[1].lives = 3
				_destroy_last_life(0)
				await _wait_for_input()
				check_eq(_hint_texts(), ["Take a life in 5", ""], "the sign")
				await _wait_ticks(main.balance.take_life_delay)
				check_eq(_hint_texts(), ["Fire to take a life", ""], "ready")
				await _fire(key)
				check_eq(_lives(), [1, 2], "taken with " + OS.get_keycode_string(key))
				await _wait_ticks(main.balance.respawn_delay)
	await _close()


## The windows must not keep the events of the Shift for themselves: its next press would look like a release.
func test_shift_released_in_the_outcome_window() -> void:
	for mode: String in ["OnePlayer", "TwoPlayers"]:
		await _open_menu([PLAIN, PLAIN])
		(main.get_node(ITEMS + mode) as Button).pressed.emit()
		_skip_opening()
		_shift(R, true)
		await _wait_for_input()
		_win()
		await _wait_for_input()
		check_eq(_windows(), ["Outcome"], "won with the Shift held")
		_shift(R, false)
		await _wait_for_input()
		await _choose("Outcome/Center/Plate/Items/NextStage")
		_skip_opening()
		main.simulation.bullets.clear()
		_shift(R, true)
		await _wait_for_input()
		check_eq(_shooters(), [0 if mode == "OnePlayer" else 1], "the first press fires again: " + mode)
		_shift(R, false)
		await _close()


func test_names_beside_the_scores() -> void:
	await _open_game([PLAIN, PLAIN])
	check_eq(_tag_names(), ["Player 1", "Player 2"], "beside the scores above the field")
	main.simulation.players[0].score = 1300
	main.simulation.players[1].score = 700
	_win()
	await _wait_for_input()
	var score: Label = main.get_node("Outcome/Center/Plate/Items/Score")
	check_eq(score.text, "Player 1: 1300\nPlayer 2: 700", "victory")
	await _choose("Outcome/Center/Plate/Items/NextStage")
	_skip_opening()
	main.simulation.base_lives = 1
	main.simulation.field.base_alive = false
	await _wait_for_input()
	check_eq(score.text, "Player 1: 1300\nPlayer 2: 700", "defeat")
	await _close()


func test_names_in_the_ceremony() -> void:
	for case: Array in [
		[900, 800, "Player 1 wins!", {"First": "Player 1", "Second": "Player 2"}],
		[800, 900, "Player 2 wins!", {"First": "Player 2", "Second": "Player 1"}],
		[700, 700, "Draw!", {"FirstLeft": "Player 1", "FirstRight": "Player 2"}],
	]:
		await _open_game()
		for index: int in 2:
			main.simulation.players[index].score = case[index]
		_win()
		await _wait_for_input()
		check_eq(_windows(), ["Ceremony"], "ceremony")
		check_eq((main.get_node("Ceremony/Scene/%Caption") as Label).text, case[2], "caption")
		for place: String in case[3]:
			check_eq((main.get_node("Ceremony/Scene/%" + place + "Name") as Label).text, case[3][place], "%s: %s" % [case[2], place])
		await _close()


## As in the other modes.
func test_opening() -> void:
	await _open_menu([PLAIN, PLAIN])
	main.set_physics_process(false)
	(main.get_node(ITEMS + "TwoPlayers") as Button).pressed.emit()
	for stage_number: int in [1, 2]:
		check(not _name_label(0).visible and not _name_label(1).visible, "nothing over the tanks on stage %d" % stage_number)
		_check_length(120)
		if stage_number == 1:
			main.call("_start_next_stage")
	await _close()


func _open_menu(paths: Array[String] = [PLAIN]) -> void:
	_remove_settings()
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	main.settings_path = settings_path
	main.exit_delay_msec = 0
	main.relay_address = "ws://127.0.0.1:1"
	main.campaign = Campaign.new()
	main.campaign.stage_paths = paths
	main.balance = main.balance.duplicate()
	main.balance.victory_delay = 0
	main.balance.enemy_limit = 0
	main.balance.enemy_limit_per_ally = 0
	tree.root.add_child(main)
	await _wait_for_input()


func _open_game(paths: Array[String] = [PLAIN]) -> void:
	await _open_menu(paths)
	(main.get_node(ITEMS + "TwoPlayers") as Button).pressed.emit()
	_skip_opening()
	await tree.physics_frame


## While a Shift is held, all other keys come with it.
func _press(key: Key, pressed: bool = true, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.echo = echo
	event.shift_pressed = not _shifts.is_empty()
	Input.parse_input_event(event)


## As Godot 4.8 reports it on macOS: pressed as long as any Shift is down.
func _shift(location: KeyLocation, is_down: bool) -> void:
	_shifts.erase(location)
	if is_down:
		_shifts.append(location)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_SHIFT
	event.keycode = KEY_SHIFT
	event.location = location
	event.pressed = not _shifts.is_empty()
	Input.parse_input_event(event)


func _fire(key: Key) -> void:
	if key == KEY_SHIFT:
		_shift(R, true)
		_shift(R, false)
		await _wait_for_input()
	else:
		await _tap(key)


## A button of the outcome window.
func _choose(path: String) -> void:
	(main.get_node("Outcome/Delay") as Timer).timeout.emit()
	await _wait_for_input()
	await _click(main.get_node(path) as Control)


func _sources() -> Array[CommandSource]:
	return (main.get("_commands") as BattleCommands).get("_player_sources")


## Direction and shot of both.
func _check_sources(expected: Array, title: String) -> void:
	var commands: Array = _sources().map(func(source: CommandSource) -> Array:
		var command: TankCommand = source.next_command()
		return [command.direction, command.fire])
	check_eq(commands, expected, title)


func _check_game(title: String) -> void:
	check_eq([main.state, main.simulation.players.size()], [Main.State.OPENING, 2], "game: " + title)
	check(_sources().size() == 2 and _sources().all(func(source: CommandSource) -> bool: return source is KeyboardSource), "two at the keyboard: " + title)
	check(_sources()[0] != _sources()[1], "each with own keys: " + title)


## To the battle, in ticks.
func _check_length(ticks: int) -> void:
	for tick: int in ticks - 1:
		main.call("_physics_process", 0.0)
	check_eq(main.state, Main.State.OPENING, "until tick %d" % ticks)
	main.call("_physics_process", 0.0)
	check_eq(main.state, Main.State.BATTLE, "the battle after %d ticks" % ticks)


func _destroy_last_life(index: int) -> void:
	var player: Player = main.simulation.players[index]
	player.lives = 1
	main.simulation.call("_destroy", player.tank)


func _name_label(index: int) -> Label:
	return main.get_node("Opening/Name%d" % (index + 1))


## Left and right, empty where nothing is seen.
func _hint_texts() -> Array:
	return ["Hint1", "Hint2"].map(func(name: String) -> String:
		var hint: Label = main.get_node("Hud/" + name)
		return hint.text if hint.is_visible_in_tree() else "")


func _lives() -> Array:
	return main.simulation.players.map(func(player: Player) -> int: return player.lives)


func _places() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for player: Player in main.simulation.players:
		result.append(player.tank.position)
	return result


## The players whose bullets are on the field, each once.
func _shooters() -> Array:
	return range(main.simulation.players.size()).filter(func(index: int) -> bool:
		return main.simulation.bullets.any(func(bullet: Bullet) -> bool: return bullet.player == main.simulation.players[index]))
