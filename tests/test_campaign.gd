extends "res://tests/support/main_test.gd"
## The way from stage to stage in the whole main scene, on stages of any number.

const STAGES: String = "res://game/data/stages"
const ICE: String = "res://tests/data/stage_ice.tres"
const PLAIN: String = "res://tests/data/stage_plain.tres"
const FOCUS_OUT: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]
const FOCUS_IN: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_IN, Node.NOTIFICATION_APPLICATION_FOCUS_IN]
const OPENING_TICKS: int = 120
const QUESTION: String = "Lose this game?"


## The stages themselves are checked in `core/test_stages.gd`.
func test_every_stage_file_is_played_in_order() -> void:
	var campaign: Campaign = load("res://game/data/campaign.tres")
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(STAGES):
		files.append(STAGES.path_join(file))
	files.sort()
	check_eq(campaign.stage_paths, files, "stages")
	# It is drawn behind the menu, so no terrain of a later stage is drawn for the first time during the game.
	var first: Stage = load(campaign.stage_paths[0])
	for symbol: String in Stage.SYMBOLS:
		check("".join(first.rows).contains(symbol), "stage 1 shows terrain '%s'" % symbol)


func test_whole_campaign() -> void:
	await _open_campaign([PLAIN, ICE, PLAIN])
	await _win_with(4, 1500, 2)
	check_eq(_texts(), ["Victory", "Stage 1", "All enemies destroyed", "Score: 1500", "Next stage", "Main menu"], "outcome")
	check_eq(_played_after_outcome(), "mus_victory.wav", "music of a stage")
	await _choose("NextStage")
	_check_opening(2)
	check(main.simulation.field.terrain_at(0, 24) == Field.Terrain.ICE, "the map of stage 2")
	check_eq(_carried(), [4, 1500, 2], "carried over")
	check_eq(_scores(), ["1500"], "score above the field")
	check_eq(_board(), ["4", 2], "player board")
	check_eq(_reserve_models().size(), Stage.ENEMY_COUNT, "a full reserve")
	_skip_opening()
	await _win_with(3, 21000, 0)
	await _choose("NextStage")
	_check_opening(3)
	check(main.simulation.field.terrain_at(0, 24) != Field.Terrain.ICE, "the map of stage 3")
	check_eq(_carried(), [3, 21000, 0], "no life for points that were counted before")
	_skip_opening()
	await _win_with(1, 30000, 3, "Ceremony")
	check_eq(_played_after_outcome(), "mus_campaign_won.wav", "music of the whole game")
	await _end_ceremony()
	await _click(main.get_node("Ceremony/Scene/%PlayAgain") as Control)
	_check_opening(1)
	check_eq(_carried(), [3, 0, 0], "a new game")
	await _close()


func test_campaign_of_one_stage() -> void:
	await _open_campaign([PLAIN])
	await _win_with(3, 100, 0, "Ceremony")
	await _end_ceremony()
	await _tap(KEY_R)
	_check_opening(1)
	await _close()


## Of 31 stages. Those in between are skipped.
func test_game_ends_after_the_chosen_length() -> void:
	for length: int in [10, 20, 30]:
		for with_computer: bool in [false, true]:
			await _open_campaign(_many(31), length, with_computer)
			main.call("_start_game")
			_check_opening(1, length)
			main.call("_open_stage", length - 2, main.simulation.progress(), 3)
			_check_opening(length - 1, length)
			_skip_opening()
			await _win_with(3, 100, 0)
			check_eq(_played_after_outcome(), "mus_victory.wav", "music of a stage")
			await _choose("NextStage")
			_check_opening(length, length)
			_skip_opening()
			await _win_with(3, 100, 0, "Ceremony")
			check_eq(_played_after_outcome(), "mus_campaign_won.wav", "music of the whole game")
			await _end_ceremony()
			await _click(main.get_node("Ceremony/Scene/%PlayAgain") as Control)
			_check_opening(1, length)
			await _close()


func test_campaign_shorter_than_the_game() -> void:
	for case: Array in [[12, 10, 10], [12, 20, 12], [12, 30, 12], [2, 10, 2]]:
		await _open_campaign(_many(case[0]), case[1])
		main.call("_open_stage", case[2] - 1, main.simulation.progress(), 3)
		_check_opening(case[2], case[2])
		_skip_opening()
		await _win_with(3, 100, 0, "Ceremony")
		await _close()


## Only a choice in the main menu begins a game of another length.
func test_length_lasts_for_the_whole_game() -> void:
	await _open_campaign(_many(31), 10)
	var settings: GameSettings = main.get("_settings")
	settings.game_length = 30
	await _tap(KEY_P)
	(main.get_node("PauseMenu/Center/Plate/Items/NewGame") as ConfirmButton).confirmed.emit()
	_check_opening(1, 10)
	_skip_opening()
	main.simulation.base_lives = 1
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await _choose("PlayAgain")
	_check_opening(1, 10)
	main.call("_open_stage", 9, main.simulation.progress(), 3)
	_skip_opening()
	await _win_with(3, 100, 0, "Ceremony")
	await _end_ceremony()
	await _tap(KEY_R)
	_check_opening(1, 10)
	for button: String in ["OnePlayer", "WithComputer"]:
		main.call("_leave_game")
		(main.get_node("MainMenu/Center/Lines/Plate/Items/" + button) as Button).pressed.emit()
		_check_opening(1, 30)
	await _close()


func test_defeat_starts_from_the_beginning() -> void:
	await _open_campaign([PLAIN, ICE])
	for by_base: bool in [true, false]:
		await _win_with(4, 25000, 3)
		await _choose("NextStage")
		_skip_opening()
		main.simulation.base_lives = 1
		if by_base:
			main.simulation.field.base_alive = false
		else:
			main.simulation.players[0].lives = 0
		await _wait_for_input()
		var reason: String = "Base destroyed" if by_base else "No lives left"
		check_eq(_texts(), ["Defeat", "Stage 2", reason, "Score: 25000", "Play again", "Main menu"], "outcome")
		if by_base:
			await _choose("PlayAgain")
		else:
			await _tap(KEY_R)
		_check_opening(1)
		check_eq(_carried(), [3, 0, 0], "from the beginning, by the base: %s" % by_base)
		check_eq([_scores(), _board()], [["0"], ["3", 0]], "shown as well")
		_skip_opening()
	await _close()


func test_base_with_lives_left() -> void:
	await _open_campaign([PLAIN, ICE])
	await _win_with(4, 19000, 2)
	await _choose("NextStage")
	_skip_opening()
	for left: int in [2, 1]:
		var expected: Array = [4, 19000, 2] if left == 2 else [3, 19000, 0]
		check_eq([_carried(), main.simulation.base_lives, _flags()], [expected, left + 1, left + 1], "at the start")
		var player: Player = main.simulation.players[0]
		player.score = 25000
		player.lives = left
		player.tank.stars = 3
		main.simulation.field.base_alive = false
		await _wait_for_input()
		check_eq(_flags(), left, "a flag less")
		check_eq(_texts(), ["Base destroyed", "Stage 2", "Lives of the base left: %d" % left, "Play stage again", "Main menu"], "window")
		await _tap(KEY_R)
		check_eq(main.state, Main.State.OUTCOME, "no new game by a key")
		await _choose("StageAgain")
		_check_opening(2)
		_skip_opening()
	main.simulation.field.base_alive = false
	await _wait_for_input()
	check_eq([_texts()[0], _flags()], ["Defeat", 0], "the last life")
	await _choose("PlayAgain")
	check_eq([main.simulation.base_lives, _flags()], [3, 3], "a new game")
	await _close()


## Alone and with the computer, until the base has no life left.
func test_all_out_with_base_lives_left() -> void:
	for with_computer: bool in [false, true]:
		await _open_campaign([PLAIN, ICE], 20, with_computer)
		await _win_with(1, 19000, 2)
		await _choose("NextStage")
		_skip_opening()
		for left: int in [2, 1, 0]:
			for player: Player in main.simulation.players:
				player.score += 500
				player.lives = 1
				main.simulation.call("_destroy", player.tank)
			await _wait_for_input()
			check_eq([main.state, _windows(), _flags()], [Main.State.OUTCOME, ["Outcome"], left], "a flag less")
			if left == 0:
				break
			check_eq(
				_texts(),
				["Base destroyed", "Stage 2", "No tanks left to defend it", "Lives of the base left: %d" % left, "Play stage again", "Main menu"], "window"
			)
			await _choose("StageAgain")
			_check_opening(2)
			check_eq(_carried(), [3, 19000, 0], "as on stage 1, but for the score")
			for player: Player in main.simulation.players:
				check(player.lives == 3 and player.tank != null, "everybody is back")
			_skip_opening()
		check_eq([_texts()[0], _texts()[2], _texts()[4]], ["Defeat", "No lives left", "Play again"], "the last life of the base")
		await _choose("PlayAgain")
		_check_opening(1)
		check_eq([_carried(), main.simulation.base_lives], [[3, 0, 0], 3], "a new game")
		await _close()


## In every kind of this window `Space` does nothing to any button, while `Enter`, the mouse and a touch press it.
func test_fire_key_in_the_outcome_window() -> void:
	await _open_campaign([PLAIN, ICE])
	for kind: String in ["NextStage", "StageAgain", "PlayAgain"]:
		if kind == "NextStage":
			_win()
		else:
			main.simulation.base_lives = 2 if kind == "StageAgain" else 1
			main.simulation.field.base_alive = false
		await _wait_for_input()
		await _enable_buttons()
		var next: Button = main.get_node("Outcome/Center/Plate/Items/" + kind)
		var main_menu: Button = main.get_node("Outcome/Center/Plate/Items/MainMenu")
		check_eq(_selected(), kind, "first item")
		_press(KEY_SPACE)
		await _wait_for_input()
		check(not next.button_pressed, "does not even look pressed: " + kind)
		_press(KEY_SPACE, false)
		await _wait_for_input()
		await _tap(KEY_DOWN)
		await _tap(KEY_SPACE)
		check_eq([main.state, _windows(), main_menu.text], [Main.State.OUTCOME, ["Outcome"], "Main menu"], "nothing happens: " + kind)
		if kind != "PlayAgain":
			await _tap(KEY_ENTER)
			await _wait_for_lock()
			await _tap(KEY_SPACE)
			check_eq([main.state, main_menu.text], [Main.State.OUTCOME, QUESTION], "nor does it confirm: " + kind)
		await _tap(KEY_UP)
		if kind == "NextStage":
			await _tap(KEY_ENTER)
		elif kind == "StageAgain":
			await _click(next)
		else:
			await _touch(next, true)
			await _touch(next, false)
		check_eq([main.state, _windows()], [Main.State.OPENING, ["Opening"]], "pressed in another way: " + kind)
		_skip_opening()
	await _tap(KEY_P)
	await _tap(KEY_SPACE)
	check_eq(main.state, Main.State.BATTLE, "it still works in the pause window")
	await _close()


func test_waiting_for_a_tank_at_the_victory() -> void:
	await _open_campaign([PLAIN, ICE])
	var player: Player = main.simulation.players[0]
	player.tank.stars = 3
	main.simulation.call("_destroy", player.tank)
	_win()
	await _wait_for_input()
	check(main.state == Main.State.OUTCOME and player.tank == null, "won without a tank")
	await _choose("NextStage")
	check_eq(_carried(), [2, 0, 0], "one life less, no stars")
	check(main.simulation.players[0].tank != null, "a new tank")
	check_eq(_board(), ["2", 0], "player board")
	await _close()


func test_opening_lasts_two_seconds() -> void:
	await _open(false, true)
	(main.get_node("MainMenu/Center/Lines/Plate/Items/OnePlayer") as Button).pressed.emit()
	main.set_physics_process(false)
	_check_opening(1)
	check((main.get_node("Hud") as Control).visible, "numbers")
	check((main.get_node("Hud/Pause") as Button).disabled, "the pause button is off")
	var music: AudioStreamPlayer = main.get_node("Audio").get("_music")
	check(music.playing and music.stream.resource_path.ends_with("mus_stage_start.wav"), "the intro plays")
	for engine: EngineLoop in main.get_node("Audio").call("_engines"):
		check_eq(engine.volume_linear, 0.0, "no engine is heard")
	var protection: int = main.simulation.tanks[0].protection_left
	for tick: int in OPENING_TICKS - 1:
		main.call("_physics_process", 0.0)
	check_eq(main.state, Main.State.OPENING, "until the last tick")
	check_eq([main.simulation.tanks.size(), main.simulation.tanks[0].protection_left], [1, protection], "the battle waits")
	main.call("_physics_process", 0.0)
	check_eq([main.state, _windows()], [Main.State.BATTLE, []], "the battle")
	check(not (main.get_node("Hud/Pause") as Button).disabled, "with a pause button")
	main.call("_physics_process", 0.0)
	check_eq(main.simulation.tanks.size(), 2, "the first enemy arrives at once")
	await _close()


func test_opening_waits_without_focus() -> void:
	await _open_campaign([PLAIN, ICE])
	for index: int in 2:
		main.call("_start_game")
		await _wait_ticks(10)
		main.propagate_notification(FOCUS_OUT[index])
		var left: int = main.get("_opening_left")
		check(left > 0 and left < OPENING_TICKS, "the time was running")
		check_eq(Engine.time_scale, 0.0, "the picture stands still")
		await _wait_ticks(20)
		_check_opening(1)
		check_eq(main.get("_opening_left"), left, "the time as well")
		main.propagate_notification(FOCUS_IN[index])
		check_eq(Engine.time_scale, 1.0, "the picture goes on")
		await _wait_ticks(5)
		check(main.get("_opening_left") < left, "and the time, by itself")
	# A stage that opens without focus waits from the start.
	main.propagate_notification(FOCUS_OUT[0])
	main.call("_start_game")
	await _wait_ticks(5)
	check_eq([main.get("_opening_left"), Engine.time_scale], [OPENING_TICKS, 0.0], "opened without focus")
	main.propagate_notification(FOCUS_IN[0])
	await _close()


func test_keys_do_nothing_in_the_opening() -> void:
	await _open_campaign([PLAIN, ICE])
	main.call("_start_game")
	var opened: Simulation = main.simulation
	for key: Key in [KEY_ESCAPE, KEY_P, KEY_R, KEY_ENTER]:
		await _tap(key)
		_check_opening(1)
	var pause: Control = main.get_node("Hud/Pause")
	await _click(pause)
	_check_opening(1)
	check(main.simulation == opened, "the same battle")
	# Pressed in the opening and held over its end.
	for key: Key in [KEY_W, KEY_SPACE]:
		_press(key)
	await _mouse(pause, true)
	main.set("_opening_left", 1)
	await _wait_ticks(2)
	check_eq(main.state, Main.State.BATTLE, "the battle")
	var tank: Tank = main.simulation.tanks[0]
	var place: Vector2i = tank.position
	for key: Key in [KEY_W, KEY_SPACE]:
		_press(key, true, true)
	await _wait_for_input()
	await _wait_ticks(5)
	check(tank.position == place and main.simulation.bullets.is_empty(), "held keys do not count")
	await _mouse(pause, false)
	check_eq(main.state, Main.State.BATTLE, "nor does a pause button pressed too early")
	for key: Key in [KEY_W, KEY_SPACE]:
		_press(key, false)
	_press(KEY_W)
	await _wait_for_input()
	check(tank.position != place, "a new press does")
	_press(KEY_W, false)
	await _close()


func test_r_only_after_the_end_of_the_game() -> void:
	await _open_campaign([PLAIN, ICE])
	var battle: Simulation = main.simulation
	await _tap(KEY_R)
	check(main.simulation == battle and main.state == Main.State.BATTLE, "not in a battle")
	_win()
	await _wait_for_input()
	await _tap(KEY_R)
	check(main.simulation == battle and main.state == Main.State.OUTCOME, "not before another stage")
	await _choose("NextStage")
	_skip_opening()
	_win()
	await _wait_for_input()
	await _tap(KEY_R)
	check(main.simulation != battle and main.state == Main.State.OUTCOME, "not in the ceremony")
	await _end_ceremony()
	await _tap(KEY_R)
	_check_opening(1)
	await _close()


func test_question_in_the_pause() -> void:
	await _open_campaign([PLAIN, ICE])
	await _tap(KEY_P)
	check_eq((main.get_node("PauseMenu/Center/Plate/Items/Stage") as Label).text, "Stage 1", "number of the stage")
	var new_game: Button = main.get_node("PauseMenu/Center/Plate/Items/NewGame")
	var main_menu: Button = main.get_node("PauseMenu/Center/Plate/Items/MainMenu")
	var size: Vector2 = new_game.size
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	check_eq([main.state, new_game.text, new_game.size], [Main.State.PAUSE, QUESTION, size], "the first press asks")
	await _tap(KEY_DOWN)
	check_eq(new_game.text, "New game", "taken back by the keyboard")
	await _click(main_menu)
	check_eq([main.state, main_menu.text], [Main.State.PAUSE, QUESTION], "each button asks for itself")
	await _move(new_game)
	check_eq(main_menu.text, "Main menu", "taken back by the pointer")
	await _click(new_game)
	check_eq([main.state, new_game.text], [Main.State.PAUSE, QUESTION], "asks again")
	await _tap(KEY_P)
	check_eq([main.state, new_game.text], [Main.State.BATTLE, "New game"], "taken back by going on")
	await _tap(KEY_P)
	await _click(new_game)
	await _wait_for_lock()
	await _click(new_game)
	_check_opening(1)
	check_eq(new_game.text, "New game", "nothing left for the next time")
	_skip_opening()
	await _tap(KEY_P)
	await _click(main_menu)
	await _wait_for_lock()
	await _click(main_menu)
	check_eq([main.state, _windows()], [Main.State.MENU, ["MainMenu"]], "main menu")
	await _close()


## In a pause, where the game time stands still, and after a victory.
func test_question_ignores_hasty_presses() -> void:
	await _open_campaign([PLAIN, ICE])
	await _tap(KEY_P)
	await _check_lock(main.get_node("PauseMenu/Center/Plate/Items/NewGame") as Button, Main.State.PAUSE)
	_check_opening(1)
	_skip_opening()
	_win()
	await _wait_for_input()
	await _enable_buttons()
	await _check_lock(main.get_node("Outcome/Center/Plate/Items/MainMenu") as Button, Main.State.OUTCOME)
	check_eq(main.state, Main.State.MENU, "main menu")
	await _close()


func test_question_after_a_victory() -> void:
	await _open_campaign([ICE, PLAIN])
	await _win_with(5, 3000, 1)
	var main_menu: Button = main.get_node("Outcome/Center/Plate/Items/MainMenu")
	await _enable_buttons()
	check_eq(_selected(), "NextStage", "first item")
	await _tap(KEY_DOWN)
	check_eq(_selected(), "MainMenu", "the hidden button is skipped")
	await _tap(KEY_ENTER)
	check_eq([main.state, main_menu.text], [Main.State.OUTCOME, QUESTION], "asks")
	await _tap(KEY_UP)
	check_eq(main_menu.text, "Main menu", "taken back")
	await _tap(KEY_ENTER)
	_check_opening(2)
	_skip_opening()
	await _win_with(5, 3000, 1, "Ceremony")
	await _end_ceremony()
	await _click(main.get_node("Ceremony/Scene/%MainMenu") as Control)
	check_eq(main.state, Main.State.MENU, "after the last stage there is nothing to lose")
	check(main.simulation.field.terrain_at(0, 24) == Field.Terrain.ICE, "stage 1 behind the menu")
	(main.get_node("MainMenu/Center/Lines/Plate/Items/OnePlayer") as Button).pressed.emit()
	_check_opening(1)
	check_eq(_carried(), [3, 0, 0], "Play starts a new game")
	_skip_opening()
	main.simulation.base_lives = 1
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await _choose("MainMenu")
	check_eq(main.state, Main.State.MENU, "nor after a defeat")
	await _close()


## The second stage looks and sounds like one that was opened first.
func test_next_stage_leaves_nothing_behind() -> void:
	await _open_campaign([ICE])
	main.call("_start_game")
	var expected: Array = _traces()
	await _close()
	await _open_campaign([PLAIN, ICE])
	var simulation: Simulation = main.simulation
	var audio: GameAudio = main.get_node("Audio")
	var player: Tank = simulation.players[0].tank
	simulation.bonuses = [Bonus.new(0, Bonus.Type.SHOVEL, player.position)]
	await _wait_ticks(2)
	simulation.bonuses = [Bonus.new(1, Bonus.Type.CLOCK, player.position)]
	await _wait_ticks(2)
	simulation.bonuses = [Bonus.new(2, Bonus.Type.STAR, Vector2i(2, 2) * Field.HALF_TILE)]
	_press(KEY_SPACE)
	await _wait_ticks(3)
	_press(KEY_SPACE, false)
	_win()
	await _wait_ticks(2)
	check(simulation.freeze_left > 0 and simulation.steel_wall_left > 0 and not simulation.bullets.is_empty(), "much is going on")
	audio.call("_delay", 5.0, func() -> void: pass)
	check(not (audio.get("_delayed") as Array).is_empty(), "sounds are due")
	main.call("_start_next_stage")
	check_eq([main.simulation.freeze_left, main.simulation.steel_wall_left], [0, 0], "no clock, no steel")
	check(main.simulation.bonuses.is_empty() and main.simulation.bullets.is_empty(), "no bonus, no bullets")
	check_eq(_traces(), expected, "models and sounds")
	await _close()


## Ends with the press that confirms.
func _check_lock(button: Button, state: Main.State) -> void:
	var text: String = button.text
	var expected: Array = [state, QUESTION]
	for by_mouse: bool in [true, false]:
		var press: Callable = func(is_down: bool) -> void:
			if by_mouse:
				await _mouse(button, is_down)
			else:
				_press(KEY_ENTER, is_down)
				await _wait_for_input()
		var title: String = "%s, by the mouse: %s" % [text, by_mouse]
		await _move(button)
		await press.call(true)
		await press.call(false)
		check_eq([main.state, button.text], expected, "asked: " + title)
		# As if asked just now: a busy computer may need longer than the lock for the steps before.
		button.set("_asked_msec", GameClock.msec())
		await press.call(true)
		await press.call(false)
		check_eq([main.state, button.text], expected, "a second press at once: " + title)
		button.set("_asked_msec", GameClock.msec())
		await press.call(true)
		await _wait_for_lock()
		await press.call(false)
		check_eq([main.state, button.text], expected, "begun too early, released later: " + title)
		if by_mouse:
			# Taken back and asked anew.
			await _tap(KEY_UP)
			check_eq(button.text, text, "taken back: " + title)
		else:
			await press.call(true)
			await press.call(false)


## `simulation`, `view` and `audio` as they are right after the start of a stage.
func _traces() -> Array:
	var view: GameView = main.get_node("View")
	var audio: GameAudio = main.get_node("Audio")
	var models: Array[String] = []
	for child: Node in view.get_children():
		if not child.is_queued_for_deletion() and child != view.get("_warm_up_models"):
			models.append(child.scene_file_path if not child.scene_file_path.is_empty() else (child.get_script() as Script).resource_path)
	models.sort()
	var playing: Array[String] = []
	for player: AudioStreamPlayer in audio.find_children("*", "AudioStreamPlayer", true, false):
		if player.playing and not player is EngineLoop:
			playing.append(player.stream.resource_path)
	return [models, (view.get("_effects") as Dictionary).values(), playing, (audio.get("_delayed") as Array).size(), Engine.time_scale]


func _many(count: int) -> Array[String]:
	var paths: Array[String] = []
	paths.resize(count)
	paths.fill(PLAIN)
	return paths


func _open_campaign(paths: Array[String], game_length: int = 20, with_computer: bool = false) -> void:
	_remove_settings()
	GameSettings.new(settings_path).game_length = game_length
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	main.settings_path = settings_path
	main.campaign = Campaign.new()
	main.campaign.stage_paths = paths
	main.balance = main.balance.duplicate()
	main.balance.victory_delay = 0
	main.balance.enemy_limit = 0
	tree.root.add_child(main)
	(main.get_node("MainMenu/Center/Lines/Plate/Items/" + ("WithComputer" if with_computer else "OnePlayer")) as Button).pressed.emit()
	_skip_opening()
	await tree.physics_frame


func _win_with(lives: int, score: int, stars: int, window: String = "Outcome") -> void:
	var player: Player = main.simulation.players[0]
	player.lives = lives
	player.score = score
	player.tank.stars = stars
	_win()
	await _wait_for_input()
	check_eq([main.state, _windows()], [Main.State.OUTCOME, [window]], "the stage is won")


## Half a second of the outcome.
func _played_after_outcome() -> String:
	for tick: int in 31:
		main.call("_physics_process", 0.0)
	return ((main.get_node("Audio") as GameAudio).get("_music") as AudioStreamPlayer).stream.resource_path.get_file()


## The second before the buttons work is tested in `test_menu.gd`.
func _enable_buttons() -> void:
	(main.get_node("Outcome/Delay") as Timer).timeout.emit()
	await _wait_for_input()


func _choose(button: String) -> void:
	await _enable_buttons()
	await _click(main.get_node("Outcome/Center/Plate/Items/" + button) as Control)


## `stage_count` 0: as with the default length.
func _check_opening(stage_number: int, stage_count: int = 0) -> void:
	if stage_count == 0:
		stage_count = mini(20, main.campaign.stage_paths.size())
	check_eq([main.state, _windows()], [Main.State.OPENING, ["Opening"]], "opening of stage %d" % stage_number)
	check_eq((main.get_node("Opening/Center/Plate/Items/Title") as Label).text, "Stage %d of %d" % [stage_number, stage_count], "name")


## Everything that can be read in the outcome window.
func _texts() -> Array:
	return main.get_node("Outcome/Center/Plate/Items").get_children().filter(func(item: Control) -> bool: return item.visible).map(
		func(item: Control) -> String: return item.get("text"))


func _carried() -> Array:
	var progress: PlayerProgress = main.simulation.progress()[0]
	return [progress.lives, progress.score, progress.stars]


## Lives of the base on its board.
func _flags() -> int:
	var board: Node = ((main.get_node("View") as GameView).get("_base_board") as BaseBoard).get_child(0)
	return range(1, 4).filter(func(flag: int) -> bool: return (board.get_node("Flag%d" % flag) as Node3D).visible).size()


## Lives and number of stars on the board of the player.
func _board() -> Array:
	var board: Node3D = ((main.get_node("View") as GameView).get("_player_boards") as PlayerBoards).get("_boards")[0]
	var stars: Array = board.get_node("Stars").get_children().filter(func(star: Node3D) -> bool: return star.visible)
	return [(board.get_node("Lives") as Label3D).text, stars.size()]
