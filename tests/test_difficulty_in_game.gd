extends "res://tests/support/main_test.gd"
## The level of difficulty from the settings to the battle.

const ITEMS: String = "MainMenu/Center/Lines/Plate/Items/"
const ROWS: String = "SettingsWindow/Center/Plate/Items/"
const EASY: Difficulty.Level = Difficulty.Level.EASY
const MEDIUM: Difficulty.Level = Difficulty.Level.MEDIUM
const HARD: Difficulty.Level = Difficulty.Level.HARD
const EXPERT: Difficulty.Level = Difficulty.Level.EXPERT


func test_first_start_is_medium() -> void:
	await _open(true, true)
	check(not FileAccess.file_exists(settings_path), "nothing is saved yet")
	main.call("_open_settings")
	check_eq([_selected(), _title(), _slider().value], ["Sounds", "Medium", 1.0], "the settings")
	(main.get_node(ROWS + "Back") as Button).pressed.emit()
	for with_computer: bool in [false, true]:
		_choose_game(with_computer)
		_check_battle(MEDIUM, 0, 3, with_computer, "first start")
		check_eq(RulesFingerprint.of(main.simulation.get("_balance") as Balance, [], []), RulesFingerprint.of(main.balance, [], []), "every value of medium")
		main.call("_leave_game")
	await _close()


func test_choice_by_keys() -> void:
	await _open(true, true)
	main.call("_open_settings")
	for name: String in ["Sounds", "Music", "Level", "Length", "Controls", "Back"]:
		check_eq(_selected(), name, "down")
		await _tap(KEY_DOWN)
	for name: String in ["Controls", "Length", "Level", "Music", "Level"]:
		await _tap(KEY_DOWN if _selected() == "Music" else KEY_UP)
		check_eq(_selected(), name, "up and down")
	for step: Array in [
		[KEY_RIGHT, "Hard", HARD], [KEY_D, "Expert", EXPERT], [KEY_RIGHT, "Expert", EXPERT], [KEY_A, "Hard", HARD], [KEY_LEFT, "Medium", MEDIUM],
		[KEY_A, "Easy", EASY], [KEY_LEFT, "Easy", EASY], [KEY_D, "Medium", MEDIUM], [KEY_D, "Hard", HARD], [KEY_RIGHT, "Expert", EXPERT],
	]:
		await _tap(step[0])
		check_eq([_selected(), _title(), _saved()], ["Level", step[1], step[2]], "after %s" % OS.get_keycode_string(step[0]))
	var settings: GameSettings = GameSettings.new(settings_path)
	check_eq([settings.sounds, settings.music], [10, 10], "the volumes stay")
	await _close(true)
	await _open(true, true, true)
	main.call("_open_settings")
	check_eq([_selected(), _title(), _slider().value], ["Sounds", "Expert", 3.0], "remembered after a new start")
	await _close()


func test_choice_by_pointer() -> void:
	for by_touch: bool in [false, true]:
		var press: Callable = _touch if by_touch else _mouse
		await _open(true, true)
		main.call("_open_settings")
		await _wait_for_input()
		for step: Array in [[1.0, EXPERT], [0.0, EASY], [1.0 / 3.0, MEDIUM], [2.0 / 3.0, HARD], [1.0, EXPERT]]:
			_accept_clicks()
			var place: Control = _place_on_slider(step[0])
			await _move(place)
			await press.call(place, true)
			await press.call(place, false)
			place.free()
			check_eq([_title(), _saved()], [Difficulty.TITLES[step[1]], step[1]], "at %s, touch: %s" % [step[0], by_touch])
		for path: String in [ROWS + "Back", ITEMS + "OnePlayer"]:
			_accept_clicks()
			await press.call(main.get_node(path), true)
			await press.call(main.get_node(path), false)
		_check_battle(EXPERT, 0, 2, false, "touch: %s" % by_touch)
		await _close()


func test_rows_line_up() -> void:
	await _open(true, true)
	main.call("_open_settings")
	await _wait_for_input()
	for part: String in ["Name", "Slider", "Value"]:
		var areas: Array = ["Sounds", "Music", "Level", "Length"].map(func(row: String) -> Rect2: return (main.get_node(ROWS + row + "/" + part) as Control).get_global_rect())
		for area: Rect2 in areas:
			check_eq([area.position.x, area.size.x], [areas[0].position.x, areas[0].size.x], part)
	await _close()


## Everything in a battle follows the level, from the first stage to the next game.
func test_level_lasts_for_the_whole_game() -> void:
	for level: Difficulty.Level in Difficulty.TITLES:
		for with_computer: bool in [false, true]:
			var lives: int = {EASY: 5, MEDIUM: 3, HARD: 2, EXPERT: 2}[level]
			_remove_settings()
			GameSettings.new(settings_path).level = level
			await _open(true, true, true)
			main.balance.base_lives = 3
			_choose_game(with_computer)
			_check_battle(level, 0, lives, with_computer, "first stage")
			_skip_opening()
			for player: Player in main.simulation.players:
				player.lives = 4
				player.tank.stars = 2
			_win()
			await _wait_ticks(3)
			await _press_in_outcome("NextStage")
			_check_battle(level, 1, 4, with_computer, "next stage")
			_skip_opening()
			main.simulation.field.base_alive = false
			await _wait_ticks(3)
			await _press_in_outcome("StageAgain")
			_check_battle(level, 1, lives, with_computer, "stage again")
			for player: Player in main.simulation.players:
				check_eq([player.lives, player.tank.stars], [lives, 0], "a tank as on stage 1")
			_skip_opening()
			await _tap(KEY_P)
			(main.get_node("PauseMenu/Center/Plate/Items/NewGame") as ConfirmButton).confirmed.emit()
			_check_battle(level, 0, lives, with_computer, "new game")
			_skip_opening()
			main.simulation.base_lives = 1
			main.simulation.field.base_alive = false
			await _wait_ticks(3)
			await _press_in_outcome("PlayAgain")
			_check_battle(level, 0, lives, with_computer, "play again")
			await _close()


func test_next_game_takes_the_new_choice() -> void:
	await _open(true, true)
	_choose_game(true)
	_check_battle(MEDIUM, 0, 3, true, "at first")
	main.call("_leave_game")
	_set_level(EASY)
	_choose_game(true)
	_check_battle(EASY, 0, 5, true, "changed in between")
	main.call("_leave_game")
	_set_level(HARD)
	_choose_game(false)
	_check_battle(HARD, 0, 2, false, "and again")
	main.call("_leave_game")
	_set_level(EXPERT)
	_choose_game(true)
	_check_battle(EXPERT, 0, 2, true, "the last one")
	main.call("_leave_game")
	_set_level(MEDIUM)
	_choose_game(false)
	_check_battle(MEDIUM, 0, 3, false, "nothing of the others is left")
	await _close()


## With the points of bonuses in a real battle.
func test_points_for_an_extra_life() -> void:
	for level: Difficulty.Level in Difficulty.TITLES:
		var limit: int = {EASY: 20000, MEDIUM: 20000, HARD: 30000, EXPERT: 40000}[level]
		_remove_settings()
		GameSettings.new(settings_path).level = level
		await _open(true, false, true)
		var player: Player = main.simulation.players[0]
		var lives: int = player.lives
		var points: int = main.balance.bonus_points
		# The score after a bonus and the lives gained by then.
		for step: Array in [[limit / 2, 0], [limit - 100, 0], [limit, 1], [2 * limit - 100, 1], [2 * limit, 2]]:
			player.score = step[0] - points
			main.simulation.bonuses = [Bonus.new(0, Bonus.Type.HELMET, player.tank.position)]
			await _wait_ticks(3)
			check_eq([player.score, player.lives - lives], step, Difficulty.TITLES[level])
		await _close()


func _check_battle(level: Difficulty.Level, stage_index: int, lives: int, with_computer: bool, title: String) -> void:
	title = "%s, %s, with computer: %s" % [title, Difficulty.TITLES[level], with_computer]
	check_eq([main.state, main.get("_stage_index")], [Main.State.OPENING, stage_index], title)
	check_eq((main.get_node("Opening/Center/Plate/Items/Level") as Label).text, "Difficulty: " + Difficulty.TITLES[level], "opening: " + title)
	check_eq(main.simulation.players[0].lives, lives, "lives: " + title)
	var commands: BattleCommands = main.get("_commands")
	var rules: Balance = main.simulation.get("_balance")
	var enemy: EnemyBehavior = commands.get("_behavior")
	check_eq(
		[
			rules.enemy_interval, enemy.min_shot_interval, enemy.max_shot_interval, enemy.toward_base_weight, enemy.breakable_weight,
			rules.extra_life_score,
		],
		{
			EASY: [270, 70, 250, 4, 2, 20000], MEDIUM: [180, 45, 165, 4, 2, 20000], HARD: [120, 30, 110, 6, 3, 30000],
			EXPERT: [60, 20, 70, 8, 4, 40000],
		}[level], "enemies and points for a life: " + title
	)
	check_eq(rules.enemy_limit, main.balance.enemy_limit, "the rest comes from the base: " + title)
	check_eq(main.simulation.players.size(), 2 if with_computer else 1, "players: " + title)
	if with_computer:
		var partner: PartnerBehavior = ((commands.get("_player_sources") as Array)[1] as PartnerSource).get("_behavior")
		check_eq(partner == rules.partner_behavior, true, "the partner of the level: " + title)
		check_eq(partner.reaction_time < main.balance.partner_behavior.reaction_time, level == EASY, "faster only on easy: " + title)


func _choose_game(with_computer: bool) -> void:
	(main.get_node(ITEMS + ("WithComputer" if with_computer else "OnePlayer")) as Button).pressed.emit()


func _press_in_outcome(button: String) -> void:
	(main.get_node("Outcome/Delay") as Timer).timeout.emit()
	await _wait_for_input()
	(main.get_node("Outcome/Center/Plate/Items/" + button) as Button).pressed.emit()


## In the settings window and back to the main menu.
func _set_level(level: Difficulty.Level) -> void:
	main.call("_open_settings")
	_slider().value = level
	(main.get_node(ROWS + "Back") as Button).pressed.emit()


func _slider() -> HSlider:
	return main.get_node(ROWS + "Level/Slider")


## The level as the settings show it.
func _title() -> String:
	return (main.get_node(ROWS + "Level/Value") as Label).text


func _saved() -> Difficulty.Level:
	return GameSettings.new(settings_path).level


## Something to aim at, from 0 (left end of the track) to 1. The knob is as wide as its picture.
func _place_on_slider(part: float) -> Control:
	var result: Control = Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(result)
	var half: float = _slider().get_theme_icon(&"grabber").get_width() / 2.0
	var area: Rect2 = _slider().get_global_rect()
	result.global_position = Vector2(lerpf(area.position.x + half, area.end.x - half, part), area.get_center().y)
	return result
