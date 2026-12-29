extends "res://tests/support/main_test.gd"
## A game with the computer as the second player, in the whole main scene.

const CoreTest: GDScript = preload("res://tests/support/core_test.gd")
const FixedSource: GDScript = preload("res://tests/support/fixed_source.gd")
const PLAIN: String = "res://tests/data/stage_plain.tres"
const FOCUS_OUT: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT
const FOCUS_IN: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_IN


func test_choice_in_the_menu() -> void:
	await _open(true, true)
	var buttons: Array = main.get_node("MainMenu").find_children("*", "Button", true, false).map(func(button: Button) -> String: return button.text)
	check_eq(buttons, ["1 player", "2 players", "With computer", "With a friend", "Settings", "Quit"], "texts")
	check_eq(_selected(), "OnePlayer", "the first one is selected")
	for press: int in 2:
		await _tap(KEY_DOWN)
	check_eq(_selected(), "WithComputer", "the computer")
	await _tap(KEY_ENTER)
	_check_game(2, "with the computer")
	main.call("_show_menu")
	check_eq(_selected(), "OnePlayer", "the first one again")
	await _tap(KEY_ENTER)
	_check_game(1, "one player after a game of two")
	main.call("_show_menu")
	_accept_clicks()
	await _click(_item("MainMenu", "WithComputer"))
	_check_game(2, "by the mouse")
	await _close()


func test_new_games_keep_the_choice() -> void:
	for with_computer: bool in [true, false]:
		var count: int = 2 if with_computer else 1
		await _open_game([PLAIN], with_computer)
		await _tap(KEY_P)
		for press: int in 2:
			await _click(_item("PauseMenu", "NewGame"))
			await _wait_for_lock()
		_check_game(count, "New game")
		_skip_opening()
		main.simulation.field.base_alive = false
		await _wait_for_input()
		await _tap(KEY_R)
		_check_game(count, "R")
		_skip_opening()
		main.simulation.field.base_alive = false
		await _wait_for_input()
		await _enable_buttons()
		await _click(_item("Outcome", "PlayAgain"))
		_check_game(count, "Play again after a defeat")
		_skip_opening()
		_win()
		await _wait_for_input()
		await _end_ceremony()
		await _click(main.get_node("Ceremony/Scene/%PlayAgain") as Control)
		_check_game(count, "Play again after the last stage")
		await _close()


func test_who_drives_which_tank() -> void:
	await _open_game([PLAIN])
	var stage: Stage = load(PLAIN)
	for index: int in 2:
		check_eq(main.simulation.players[index].spawn, stage.player_spawns[index] * Field.HALF_TILE, "spawn point %d" % index)
	var computer: CommandSource = ((main.get("_commands") as BattleCommands).get("_player_sources") as Array)[1]
	check_eq([computer.get("_simulation") == main.simulation, computer.get("_index")], [true, 1], "the computer knows its battle and its place")
	check_eq((computer.get("_generator") as RandomNumberGenerator).seed, main.battle_seed + 3, "its own chance")
	var partner: CommandSource = _hold_partner()
	var tanks: Array[Tank] = [main.simulation.players[0].tank, main.simulation.players[1].tank]
	var places: Array[Vector2i] = [tanks[0].position, tanks[1].position]
	_press(KEY_W)
	await _wait_for_input()
	_press(KEY_W, false)
	await _wait_for_input()
	check(tanks[0].position.y < places[0].y, "the keys drive the first tank")
	check_eq(tanks[1].position, places[1], "and not the second one")
	places[0] = tanks[0].position
	partner.set("command", TankCommand.new(Direction.UP))
	await _wait_ticks(5)
	check(tanks[1].position.y < places[1].y, "the computer drives the second one")
	check_eq(tanks[0].position, places[0], "and not the first one")
	await _close()


## The same seed and the same commands of the human give the same battle, with six enemies at most.
func test_battle_repeats_from_its_seed() -> void:
	await _open(false, false, false, true)
	main.set_physics_process(false)
	main.balance.flashing_enemies = [1]
	main.call("_start_game")
	_skip_opening()
	var battle: Simulation = main.simulation
	var again: Simulation = Simulation.new(
		load(main.campaign.stage_paths[0]) as Stage, main.balance, CoreTest.make_generator(main.battle_seed + 1), 2
	)
	# The sources belong to the simulation of the scene.
	main.simulation = again
	var sources: Array[CommandSource] = main.call("_make_sources")
	main.simulation = battle
	sources[0] = KeyboardSource.new()
	var commands: BattleCommands = BattleCommands.new(
		again, sources, main.balance.enemy_behavior, CoreTest.make_generator(main.battle_seed)
	)
	for tick: int in 900:
		if tick % 100 == 0:
			var event: InputEventKey = InputEventKey.new()
			event.physical_keycode = [KEY_W, KEY_D, KEY_A][tick / 100 % 3]
			event.pressed = true
			(main.get("_keyboard") as KeyboardSource).handle_event(event)
			sources[0].call("handle_event", event)
		main.call("_physics_process", 0.0)
		again.tick(commands.next_commands())
	check_eq(CoreTest.snapshot(battle), CoreTest.snapshot(again), "the same battle")
	await _close()


## The human watches: the battle goes on, the windows work, the keys drive nobody.
func test_human_who_is_out() -> void:
	await _open_game([PLAIN, PLAIN])
	_hold_partner()
	var battle: Simulation = main.simulation
	battle.players[0].score = 700
	_destroy_last_life(0)
	await _wait_for_input()
	check_eq([main.state, battle.state, battle.players[0].lives], [Main.State.BATTLE, Simulation.State.PLAYING, 0], "the battle goes on")
	check_eq([_board_lives(), _is_out(0), _is_out(1)], [["0", "3"], true, false], "boards")
	check_eq(_scores(), ["700", "0"], "scores")
	var hint: Label = main.get_node("Hud/Hint1")
	check_eq([hint.visible, hint.text], [true, "Take a life in 5"], "counts down")
	await _wait_ticks(main.balance.take_life_delay)
	check_eq(hint.text, "Fire to take a life", "over")
	check(hint.visible, "a hint while the partner has lives to spare")
	battle.players[1].lives = 1
	var place: Vector2i = battle.players[1].tank.position
	for key: Key in [KEY_W, KEY_SPACE]:
		_press(key)
	await _wait_ticks(120)
	check_eq([battle.tanks.size(), battle.bullets.size(), battle.players[1].tank.position], [1, 0, place], "the keys do nothing")
	check(not hint.visible, "nothing to take")
	battle.players[1].lives = 3
	for key: Key in [KEY_W, KEY_SPACE]:
		_press(key, false)
	await _tap(KEY_R)
	check(main.simulation == battle and main.state == Main.State.BATTLE, "nor does R")
	await _tap(KEY_ESCAPE)
	check_eq(main.state, Main.State.PAUSE, "pause")
	await _tap(KEY_ESCAPE)
	check_eq(main.state, Main.State.BATTLE, "and on")
	await _click(main.get_node("Hud/Pause") as Control)
	check_eq(main.state, Main.State.PAUSE, "pause button")
	await _tap(KEY_P)
	main.propagate_notification(FOCUS_OUT)
	check_eq(main.state, Main.State.PAUSE, "without focus")
	main.propagate_notification(FOCUS_IN)
	await _tap(KEY_P)
	_win()
	await _wait_for_input()
	check_eq(main.state, Main.State.OUTCOME, "the partner wins alone")
	check_eq(_score_text(), "Player 1: 700\nComputer: 0", "scores")
	await _enable_buttons()
	await _click(_item("Outcome", "NextStage"))
	_check_game(2, "next stage")
	check_eq([main.simulation.players[0].lives, main.simulation.players[0].score], [1, 700], "back with one life")
	check(main.simulation.players[0].tank != null, "and a tank")
	check_eq([_board_lives(), _is_out(0)], [["1", "3"], false], "boards of the next stage")
	_skip_opening()
	_hold_partner()
	place = main.simulation.players[0].tank.position
	_press(KEY_W)
	await _wait_for_input()
	_press(KEY_W, false)
	check(main.simulation.players[0].tank.position != place, "the keys work again")
	# Out again, and to the menu.
	_destroy_last_life(0)
	await _wait_for_input()
	await _tap(KEY_P)
	for press: int in 2:
		await _click(_item("PauseMenu", "MainMenu"))
		await _wait_for_lock()
	check_eq([main.state, _scores()], [Main.State.MENU, []], "main menu")
	await _close()


func test_human_takes_a_life() -> void:
	await _open_game([PLAIN])
	_destroy_last_life(0)
	await _wait_ticks(main.balance.take_life_delay + 5)
	await _tap(KEY_SPACE)
	check_eq(_board_lives(), ["1", "2"], "one life of the computer")
	check(not (main.get_node("Hud/Hint1") as Label).visible, "no hint any more")
	main.simulation.players[0].lives = 3
	_destroy_last_life(1)
	await _wait_ticks(main.balance.take_life_delay)
	check(main.simulation.can_take_life(1), "it could")
	await _wait_ticks(60)
	check_eq(main.simulation.players[1].lives, 0, "the computer takes none")
	for name: String in ["Hint1", "Hint2"]:
		check(not (main.get_node("Hud/" + name) as Label).visible, "nor a hint for it: " + name)
	await _close()


func test_partner_who_is_out() -> void:
	await _open_game([PLAIN, PLAIN])
	_hold_partner()
	_destroy_last_life(1)
	await _wait_for_input()
	check_eq([main.state, _is_out(0), _is_out(1)], [Main.State.BATTLE, false, true], "the human goes on")
	_destroy_last_life(0)
	await _wait_for_input()
	check_eq([main.state, _score_text()], [Main.State.OUTCOME, "Player 1: 0\nComputer: 0"], "defeat when both are out")
	check_eq((main.get_node("Outcome/Center/Plate/Items/Reason") as Label).text, "No lives left", "reason")
	await _close()


## The computer has nobody left to fight in this time.
func test_time_after_the_last_enemy() -> void:
	await _open_game([PLAIN])
	main.balance.victory_delay = 240
	main.simulation.set("_victory_left", 240)
	_win()
	for tick: int in 240:
		main.call("_physics_process", 0.0)
	check_eq(main.state, Main.State.BATTLE, "the battle goes on")
	main.call("_physics_process", 0.0)
	check_eq([main.state, main.simulation.state], [Main.State.OUTCOME, Simulation.State.WON], "then it is won")
	await _close()


func test_campaign_of_two() -> void:
	await _open_game([PLAIN, PLAIN, PLAIN])
	for number: int in [1, 2]:
		_hold_partner()
		for index: int in 2:
			var player: Player = main.simulation.players[index]
			player.score += 1000 * (index + 1)
			player.lives += 1
			player.tank.stars = number if index == 1 else 0
		_win()
		await _wait_for_input()
		check_eq(main.state, Main.State.OUTCOME, "stage %d" % number)
		check_eq(_score_text(), "Player 1: %d\nComputer: %d" % [number * 1000, number * 2000], "scores of stage %d" % number)
		await _enable_buttons()
		await _click(_item("Outcome", "NextStage"))
		_check_game(2, "stage %d" % (number + 1))
		var progress: Array = main.simulation.progress().map(func(one: PlayerProgress) -> Array: return [one.lives, one.score, one.stars])
		check_eq(progress, [[3 + number, number * 1000, 0], [3 + number, number * 2000, number]], "carried over")
		_skip_opening()
	await _close()


## A stopped tank has a sign around it for exactly as long, in both themes, and nothing of it stays.
func test_sign_of_a_stopped_tank() -> void:
	for theme: String in ["diorama", "placeholder"]:
		await _open_game([PLAIN])
		main.set_physics_process(false)
		var view: GameView = main.get_node("View")
		view.theme = load("res://game/assets/themes/%s/%s.tres" % [theme, theme])
		view.show_simulation(main.simulation)
		_hold_partner()
		var tank: Tank = main.simulation.players[1].tank
		tank.protection_left = 0
		var bullet: Bullet = Bullet.new()
		bullet.owner_id = -1
		bullet.player = main.simulation.players[0]
		bullet.team = Tank.Team.PLAYER
		bullet.position = tank.center()
		bullet.speed = Field.CELL
		main.simulation.bullets.append(bullet)
		var signs: Dictionary = view.get("_stops")
		for tick: int in main.balance.ally_stop_time:
			main.call("_physics_process", 0.0)
			check_eq(signs.keys(), [tank.id], "sign in tick %d" % tick)
			check_eq((signs[tank.id] as Node3D).position, GameView.to_world(tank.center()), "at the tank")
			check_eq((signs[tank.id] as Node3D).scene_file_path, view.theme.stopped.resource_path, "its scene")
		main.call("_physics_process", 0.0)
		check_eq(signs.size(), 0, "gone in " + theme)
		tank.stopped_left = 30
		main.call("_physics_process", 0.0)
		main.simulation.call("_destroy", tank)
		main.call("_physics_process", 0.0)
		check_eq(signs.size(), 0, "gone with the tank")
		await _close()


func test_every_player_looks_different() -> void:
	await _open_game([PLAIN])
	_hold_partner()
	var view: GameView = main.get_node("View")
	main.simulation.players[0].tank.stars = 1
	main.simulation.players[1].tank.stars = 2
	await _wait_ticks(3)
	var tanks: Dictionary = view.get("_tanks")
	var looks: Array = main.simulation.players.map(func(player: Player) -> String: return (tanks[player.tank.id] as Node).scene_file_path)
	var expected: Array = [view.theme.player_tanks[1].resource_path, view.theme.player_2_tanks[2].resource_path]
	check_eq(looks, expected, "tanks on the field")
	check_eq(_boards().map(func(board: Node3D) -> String: return board.get_node("Tank").get_child(0).scene_file_path), expected, "tanks on the boards")
	var icons: Array = main.get_node("Hud/Scores").get_children().map(func(tag: Node) -> String: return (tag.get_node("Items/Icon") as TextureRect).texture.resource_path.get_file())
	check_eq(icons, ["icon_player_1.svg", "icon_player_2.svg"], "pictures of the scores")
	check_eq(_tag_names(), ["Player 1", "Computer"], "names beside the scores")
	main.call("_show_menu")
	_item("MainMenu", "OnePlayer").pressed.emit()
	check_eq(_tag_names(), [""], "a player alone has none")
	await _close()


func _open_game(paths: Array[String], with_computer: bool = true) -> void:
	_remove_settings()
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	main.settings_path = settings_path
	main.exit_delay_msec = 0
	main.relay_address = "ws://127.0.0.1:1"
	main.campaign = Campaign.new()
	main.campaign.stage_paths = paths
	main.balance = main.balance.duplicate()
	# A fallen base is a defeat at once.
	main.balance.base_lives = 1
	main.balance.victory_delay = 0
	main.balance.enemy_limit = 0
	main.balance.enemy_limit_per_ally = 0
	tree.root.add_child(main)
	_item("MainMenu", "WithComputer" if with_computer else "OnePlayer").pressed.emit()
	_skip_opening()
	await tree.physics_frame


## Replaces the computer by a source that stands still, for the present stage.
func _hold_partner() -> CommandSource:
	var source: CommandSource = FixedSource.new()
	var sources: Array[CommandSource] = (main.get("_commands") as BattleCommands).get("_player_sources")
	sources[1] = source
	return source


func _destroy_last_life(index: int) -> void:
	var player: Player = main.simulation.players[index]
	player.lives = 1
	main.simulation.call("_destroy", player.tank)


func _check_game(player_count: int, title: String) -> void:
	check_eq([main.state, main.simulation.players.size()], [Main.State.OPENING, player_count], "game: " + title)
	check_eq([_scores().size(), _boards().size()], [player_count, player_count], "tags and boards: " + title)
	check_eq(((main.get("_commands") as BattleCommands).get("_player_sources") as Array).size(), player_count, "sources: " + title)


func _item(window: String, name: String) -> Button:
	return main.get_node(window).find_child(name, true, false)


func _enable_buttons() -> void:
	(main.get_node("Outcome/Delay") as Timer).timeout.emit()
	await _wait_for_input()


func _score_text() -> String:
	return (main.get_node("Outcome/Center/Plate/Items/Score") as Label).text


func _boards() -> Array[Node3D]:
	return ((main.get_node("View") as GameView).get("_player_boards") as PlayerBoards).get("_boards")


func _board_lives() -> Array:
	return _boards().map(func(board: Node3D) -> String: return (board.get_node("Lives") as Label3D).text)


func _is_out(index: int) -> bool:
	return (_boards()[index].get_node("Out") as Node3D).visible
