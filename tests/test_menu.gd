extends "res://tests/support/main_test.gd"
## Windows and the way between them.

const PLAY: String = "MainMenu/Center/Lines/Plate/Items/OnePlayer"
const PAUSE_BUTTON: String = "Hud/Pause"
const FOCUS_OUT: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]


func test_game_starts_in_menu() -> void:
	await _open(false, true)
	await _wait_ticks(5)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "start")
	check_eq(main.simulation.tanks.size(), 0, "no tanks")
	check(main.simulation.field.cells.count(Field.Terrain.BRICK) > 0, "but the map")
	check_eq(_reserve_models().size(), Stage.ENEMY_COUNT, "all enemies in the reserve")
	var boards: PlayerBoards = (main.get_node("View") as GameView).get("_player_boards")
	check_eq((boards.get("_boards") as Array).size(), 0, "no player boards")
	check_eq(_scores(), [], "no scores")
	check_eq(_music(), "mus_menu.wav", "theme")
	check(not (main.get_node("Hud") as Control).visible, "no numbers")
	for key: Key in [KEY_R, KEY_P, KEY_ESCAPE]:
		await _tap(key)
		_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", OS.get_keycode_string(key))
	# The key that starts the battle must not fire in it.
	_press(KEY_SPACE)
	await _wait_for_input()
	check_eq(main.state, Main.State.MENU, "only when released")
	_press(KEY_SPACE, false)
	await _wait_for_input()
	_check_state(Main.State.OPENING, ["Opening"], "", "the opening")
	check_eq(_music(), "mus_stage_start.wav", "intro")
	_skip_opening()
	await _wait_ticks(5)
	check_eq(_scores(), ["0"], "one score")
	check(main.simulation.players.size() == 1 and main.simulation.bullets.is_empty(), "no shot")
	check((main.get_node("Hud") as Control).visible, "numbers")
	await _close()


func test_pause_and_back() -> void:
	await _open()
	for key: Key in [KEY_ESCAPE, KEY_P]:
		await _tap(key)
		_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "pause")
		check((main.get_node(PAUSE_BUTTON) as Button).disabled, "the pause button is off in a pause")
		var paused: Simulation = main.simulation
		await _tap(KEY_R)
		check(main.simulation == paused and main.state == Main.State.PAUSE, "R does nothing in a pause")
		await _tap(key)
		_check_state(Main.State.BATTLE, [], "", "back")
		check(main.simulation == paused, "the same battle")
	var first: Simulation = main.simulation
	await _tap(KEY_P)
	await _tap(KEY_ENTER)
	check(main.state == Main.State.BATTLE and main.simulation == first, "Continue")
	await _tap(KEY_P)
	await _tap(KEY_DOWN)
	check_eq(_selected(), "NewGame", "next item")
	await _tap(KEY_ENTER)
	_check_state(Main.State.PAUSE, ["PauseMenu"], "NewGame", "asked first")
	await _wait_for_lock()
	await _tap(KEY_ENTER)
	_check_state(Main.State.OPENING, ["Opening"], "", "a new game")
	check(main.simulation != first, "a new battle")
	_skip_opening()
	await _tap(KEY_P)
	for step: int in 2:
		await _tap(KEY_S)
	check_eq(_selected(), "MainMenu", "last item")
	await _tap(KEY_ENTER)
	await _wait_for_lock()
	await _tap(KEY_ENTER)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "menu")
	check_eq(main.simulation.tanks.size(), 0, "an empty field")
	check_eq(_scores(), [], "no scores")
	check_eq(Engine.time_scale, 1.0, "time runs")
	await _close()


func test_mouse_and_touch() -> void:
	await _open(true, true)
	await _wait_for_input()
	_accept_clicks()
	await _click(main.get_node(PLAY) as Control)
	_check_state(Main.State.OPENING, ["Opening"], "", "1 player")
	_skip_opening()
	await _click(main.get_node(PAUSE_BUTTON) as Control)
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "pause button")
	await _click(main.get_node("PauseMenu/Center/Plate/Items/Title") as Control)
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "a click beside the buttons keeps the selection")
	var button: Control = main.get_node("PauseMenu/Center/Plate/Items/MainMenu")
	for step: int in 4:
		var pressed: bool = step % 2 == 0
		if step == 2:
			await _wait_for_lock()
		await _touch(button, pressed)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "two touches")
	await _close()


## "Main menu" lies over other items of the main menu after a pause and after a defeat.
func test_extra_clicks_do_not_reach_the_main_menu() -> void:
	var quits: Array[int] = [0]
	await _open()
	var menu: MainMenu = main.get_node("MainMenu")
	menu.quit_chosen.disconnect(tree.quit)
	menu.quit_chosen.connect(func() -> void: quits[0] += 1)
	var quit: Control = menu.get_node("Center/Lines/Plate/Items/Row/Quit")
	var play: Control = menu.get_node("Center/Lines/Plate/Items/WithComputer")
	for by_touch: bool in [false, true]:
		var press: Callable = _touch if by_touch else _mouse
		for target: Control in [quit, play]:
			main.call("_show_menu")
			var title: String = "%s, touch: %s" % [target.name, by_touch]
			await _move(target)
			await press.call(target, true)
			await press.call(target, false)
			# Again and again, the last press ends after the lock.
			main.call("_ignore_clicks", Main.MENU_CLICK_MSEC)
			await press.call(target, true)
			await tree.create_timer(Main.MENU_CLICK_MSEC / 1000.0 + 0.05).timeout
			await press.call(target, false)
			check_eq([main.state, quits[0]], [Main.State.MENU, 0], "nothing pressed: " + title)
	await _click(quit)
	check_eq(quits[0], 1, "later the button works")
	# The keyboard does not wait, and a click in the battle does not either.
	main.call("_show_menu")
	await _tap(KEY_ENTER)
	check_eq(main.state, Main.State.OPENING, "Enter works at once")
	_skip_opening()
	await _click(main.get_node(PAUSE_BUTTON) as Control)
	check_eq(main.state, Main.State.PAUSE, "the pause button as well")
	await _close()


## Only one item looks selected, and a pointer that nobody moves has no say in it.
func test_pointer_and_keyboard_share_one_selection() -> void:
	await _open(true, true)
	var play: Button = main.get_node(PLAY)
	await _move(main.get_node("PauseMenu/Center/Plate/Items/NewGame") as Control)
	main.call("_open_settings")
	await _wait_for_input()
	var slider: HSlider = main.get_node("SettingsWindow/Center/Plate/Items/Music/Slider")
	await _move(slider)
	check_eq(_selected(), "Music", "the pointer selects")
	await _tap(KEY_UP)
	check_eq(_selected(), "Sounds", "the keyboard goes on from there")
	check_eq(tree.root.gui_get_hovered_control() == slider, false, "the pointer rests")
	await _move(slider)
	check_eq(_selected(), "Music", "until it moves")
	main.call("_open_main_menu")
	await _move(play)
	check_eq(_selected(), "OnePlayer", "button")
	# In a battle the pointer is where a button of the pause window will be.
	play.pressed.emit()
	_skip_opening()
	await _move(main.get_node("PauseMenu/Center/Plate/Items/MainMenu") as Control)
	await _tap(KEY_P)
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "opened under a resting pointer")
	await _tap(KEY_ENTER)
	check_eq(main.state, Main.State.BATTLE, "Enter continues")
	# Without any key: the battle pauses by itself.
	await _move(main.get_node("PauseMenu/Center/Plate/Items/MainMenu") as Control)
	main.propagate_notification(FOCUS_OUT[0])
	await _wait_for_input()
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "paused under a resting pointer")
	await _close()


func test_focus_loss_pauses() -> void:
	for what: int in FOCUS_OUT:
		await _open()
		main.propagate_notification(what)
		_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "without focus")
		for other: int in FOCUS_OUT:
			main.propagate_notification(other)
		main.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await _wait_ticks(5)
		_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "it does not go on by itself")
		# The click that brought the window back.
		var button: Control = main.get_node("PauseMenu/Center/Plate/Items/NewGame")
		main.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		await _click(button)
		check_eq(main.state, Main.State.PAUSE, "it presses nothing")
		await tree.create_timer(0.25, true, false, true).timeout
		check_eq((button as Button).text, "New game", "and asks nothing")
		await _click(button)
		await _wait_for_lock()
		await _click(button)
		check_eq(main.state, Main.State.OPENING, "the next ones do")
		await _close()
	await _open(true, true)
	main.propagate_notification(FOCUS_OUT[0])
	check_eq(main.state, Main.State.MENU, "nothing to pause in the menu")
	await _close()


## On macOS the window can get or lose the focus while the scene is still loading. Any script error fails the test.
func test_focus_changes_before_ready() -> void:
	for has_focus: bool in [true, false]:
		var what: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_IN if has_focus else FOCUS_OUT[0]
		var on_entered: Callable = func(scene: Node) -> void:
			check(not scene.is_node_ready(), "before it is ready")
			scene.propagate_notification(what)
		tree.root.child_entered_tree.connect(on_entered, CONNECT_ONE_SHOT)
		await _open(true, true)
		_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "the menu opens")
		check_eq(Engine.time_scale, 1.0, "the menu moves")
		main.call("_start_game")
		check_eq(Engine.time_scale, 1.0 if has_focus else 0.0, "the opening knows the focus")
		await _close()


func test_held_keys_do_not_reach_a_window() -> void:
	await _open()
	_press(KEY_S)
	_press(KEY_SPACE)
	await _wait_for_input()
	await _tap(KEY_ESCAPE)
	for key: Key in [KEY_S, KEY_SPACE]:
		for count: int in 3:
			_press(key, true, true)
			await _wait_for_input()
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "repeats of held keys")
	_press(KEY_SPACE, false)
	_press(KEY_S, false)
	await _wait_for_input()
	_check_state(Main.State.PAUSE, ["PauseMenu"], "Continue", "released")
	_press(KEY_S)
	_press(KEY_S, true, true)
	_press(KEY_S, false)
	await _wait_for_input()
	check_eq(_selected(), "MainMenu", "a new press repeats as usual")
	await _close()


func test_held_keys_do_not_reach_the_battle() -> void:
	await _open()
	_press(KEY_W)
	await _wait_for_input()
	var tank: Tank = main.simulation.tanks[0]
	await _tap(KEY_P)
	var place: Vector2i = tank.position
	# Pressed in the pause and held over its end.
	_press(KEY_D)
	_press(KEY_SPACE)
	await _wait_for_input()
	await _tap(KEY_P)
	check_eq(main.state, Main.State.BATTLE, "goes on")
	for key: Key in [KEY_W, KEY_D, KEY_SPACE]:
		_press(key, true, true)
	await _wait_ticks(5)
	check(tank.position == place and main.simulation.bullets.is_empty(), "the tank waits for a new press")
	_press(KEY_W, false)
	_press(KEY_W)
	await _wait_for_input()
	check(tank.position != place, "and drives after it")
	for key: Key in [KEY_W, KEY_D, KEY_SPACE]:
		_press(key, false)
	await _close()


func test_outcome_waits_a_second() -> void:
	await _open()
	check_eq((main.get_node("Outcome/Delay") as Timer).wait_time, 1.0, "delay")
	_press(KEY_SPACE)
	_press(KEY_S)
	await _wait_for_input()
	var first: Simulation = main.simulation
	first.field.base_alive = false
	await _wait_for_input()
	_check_state(Main.State.OUTCOME, ["Outcome"], "PlayAgain", "defeat")
	check((main.get_node(PAUSE_BUTTON) as Button).disabled, "the pause button is off")
	_press(KEY_S, true, true)
	_press(KEY_S, false)
	_press(KEY_SPACE, false)
	await _tap(KEY_ENTER)
	await _mouse(main.get_node("Outcome/Center/Plate/Items/MainMenu") as Control, true)
	await _tap(KEY_P)
	main.propagate_notification(FOCUS_OUT[0])
	main.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	_check_state(Main.State.OUTCOME, ["Outcome"], "MainMenu", "too early, and no pause")
	# Pressed too early and held until the buttons work.
	_press(KEY_ENTER)
	await tree.create_timer(1.1).timeout
	_press(KEY_ENTER, false)
	await _wait_for_input()
	await _mouse(main.get_node("Outcome/Center/Plate/Items/MainMenu") as Control, false)
	check_eq(main.state, Main.State.OUTCOME, "early presses of a key and of the mouse do not count")
	await _tap(KEY_UP)
	await _tap(KEY_ENTER)
	_check_state(Main.State.OPENING, ["Opening"], "", "Play again")
	check(main.simulation != first, "a new battle")
	_skip_opening()
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await _tap(KEY_R)
	_check_state(Main.State.OPENING, ["Opening"], "", "R does not wait")
	_skip_opening()
	main.simulation.field.base_alive = false
	await _wait_for_input()
	await tree.create_timer(1.1).timeout
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "main menu")
	await _close()


func test_volume_is_set_and_remembered() -> void:
	await _open(true, true)
	for name: String in ["TwoPlayers", "WithComputer", "WithFriend", "Settings", "Quit"]:
		await _tap(KEY_S)
		check_eq(_selected(), name, "all items one after the other")
	await _tap(KEY_W)
	check_eq(_selected(), "Settings", "and back")
	await _tap(KEY_ENTER)
	_check_state(Main.State.MENU, ["SettingsWindow"], "Sounds", "settings")
	await _tap(KEY_A)
	await _tap(KEY_LEFT)
	await _tap(KEY_DOWN)
	for step: int in 12:
		await _tap(KEY_A)
	await _tap(KEY_D)
	_check_volumes("8", "1")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) < 0.0, "heard at once")
	await _tap(KEY_ESCAPE)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "Esc goes back")
	await _close(true)
	await _open(true, true, true)
	_accept_clicks()
	await _click(main.get_node("MainMenu/Center/Lines/Plate/Items/Row/Settings") as Control)
	_check_volumes("8", "1")
	_accept_clicks()
	await _click(main.get_node("SettingsWindow/Center/Plate/Items/Back") as Control)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "back")
	await _close()
	await _open(true, true)
	check_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), 0.0, "without a file")
	await _close()


func test_controls() -> void:
	const BUTTON: String = "SettingsWindow/Center/Plate/Items/Controls"
	const BACK: String = "ControlsWindow/Center/Plate/Items/Back"
	await _open(true, true)
	main.call("_open_settings")
	await _tap(KEY_A)
	for step: int in 4:
		await _tap(KEY_DOWN)
	check_eq(_selected(), "Controls", "under the sliders")
	await _tap(KEY_DOWN)
	check_eq(_selected(), "Back", "over Back")
	await _tap(KEY_W)
	for way: String in ["Enter", "Escape", "mouse", "touch"]:
		if way == "mouse":
			_accept_clicks()
			await _click(main.get_node(BUTTON) as Control)
		elif way == "touch":
			_accept_clicks()
			await _touch(main.get_node(BUTTON) as Control, true)
			await _touch(main.get_node(BUTTON) as Control, false)
		else:
			await _tap(KEY_ENTER)
		_check_state(Main.State.MENU, ["ControlsWindow"], "Back", "open: " + way)
		if way == "mouse":
			# Another click at once must not press what lies there now.
			await _click(main.get_node(BACK) as Control)
			_check_state(Main.State.MENU, ["ControlsWindow"], "Back", "an extra click")
			_accept_clicks()
			await _click(main.get_node(BACK) as Control)
		elif way == "touch":
			_accept_clicks()
			await _touch(main.get_node(BACK) as Control, true)
			await _touch(main.get_node(BACK) as Control, false)
		else:
			await _tap(KEY_ENTER if way == "Enter" else KEY_ESCAPE)
		_check_state(Main.State.MENU, ["SettingsWindow"], "Controls", "back: " + way)
		_check_volumes("9", "10")
	await _tap(KEY_ESCAPE)
	_check_state(Main.State.MENU, ["MainMenu"], "OnePlayer", "Esc once more")
	await _close()


func test_game_length_is_set_and_remembered() -> void:
	await _open(true, true)
	main.call("_open_settings")
	_check_game_length("20 stages", 1.0, 20)
	check(not FileAccess.file_exists(settings_path), "nothing is saved yet")
	for key: Key in [KEY_DOWN, KEY_S, KEY_DOWN]:
		await _tap(key)
	for step: Array in [[KEY_RIGHT, 30], [KEY_D, 30], [KEY_A, 20], [KEY_LEFT, 10], [KEY_LEFT, 10]]:
		await _tap(step[0])
		check_eq(_selected(), "Length", "the row stays selected")
		_check_game_length("%d stages" % step[1], step[1] / 10.0 - 1.0, step[1])
	check_eq([GameSettings.new(settings_path).level, GameSettings.new(settings_path).sounds], [Difficulty.Level.MEDIUM, 10], "the rest stays")
	await _close(true)
	await _open(true, true, true)
	main.call("_open_settings")
	_check_game_length("10 stages", 0.0, 10)
	await _wait_for_input()
	_accept_clicks()
	await _click(main.get_node("SettingsWindow/Center/Plate/Items/Length/Slider") as Control)
	_check_game_length("20 stages", 1.0, 20)
	await _close()


func test_sound_off_in_every_state() -> void:
	await _open(true, true)
	var audio: GameAudio = main.get_node("Audio")
	await _tap(KEY_M)
	check(audio.is_muted, "menu")
	(main.get_node(PLAY) as Button).pressed.emit()
	_skip_opening()
	await _tap(KEY_P)
	check(audio.is_muted, "stays off")
	await _tap(KEY_M)
	check(not audio.is_muted and main.state == Main.State.PAUSE, "pause")
	check_eq(_music(), "mus_stage_start.wav", "music of the battle")
	check((audio.get("_music") as AudioStreamPlayer).stream_paused, "which still waits")
	var notice: Notice = main.get_node("Notice")
	check(notice.visible, "note")
	await tree.create_timer(1.6, true, false, true).timeout
	check(not notice.visible, "the note goes in a pause as well")
	await _close()


## At the logical sizes of 640 x 480, the default window, 21:9 and an iPad.
func test_windows_fit() -> void:
	for size: Vector2 in [Vector2(1280, 960), Vector2(1280, 800), Vector2(1867, 800)]:
		for name: String in ["main_menu", "pause_menu", "outcome", "hud", "opening", "settings_window", "controls_window", "friend_menu", "friend_code", "friend_join", "message_window", "waiting_sign", "leave_window"]:
			var packed: PackedScene = load("res://game/ui/%s.tscn" % name)
			var window: Control = packed.instantiate()
			tree.root.add_child(window)
			window.show()
			window.set_anchors_preset(Control.PRESET_TOP_LEFT)
			window.size = size
			if window is Outcome:
				# The window shows one of them at a time.
				(window.get_node("Center/Plate/Items/PlayAgain") as Control).hide()
				(window.get_node("Center/Plate/Items/Title") as Label).text = "Base destroyed"
				(window.get_node("Center/Plate/Items/Score") as Label).text = "Player 1: 123400\nComputer: 123400"
			elif window is FriendCode or window is FriendJoin:
				(window.get_node("Center/Plate/Items/Status") as Label).text = FriendCode.HINT
			elif window is MessageWindow:
				(window.get_node("Center/Plate/Items/Text") as Label).text = FriendLobby.MESSAGES[FriendGame.Ending.BROKEN] % "W".repeat(12)
			for frame: int in 2:
				await tree.process_frame
			for control: Control in window.find_children("*", "Control", true, false):
				check(window.get_global_rect().encloses(control.get_global_rect()), "%s: %s at %s" % [name, control.name, size])
			window.free()


## The arrows of the selected button reach far beyond it. The narrowest screen.
func test_selection_covers_no_other_button() -> void:
	for name: String in ["main_menu", "pause_menu", "outcome", "settings_window", "controls_window", "friend_menu", "friend_code", "friend_join", "message_window", "leave_window", "ceremony"]:
		var window: Control = (load("res://game/ui/%s.tscn" % name) as PackedScene).instantiate()
		tree.root.add_child(window)
		window.show()
		window.set_anchors_preset(Control.PRESET_TOP_LEFT)
		window.size = Vector2(1280, 960)
		if window is Ceremony:
			(window.get_node("Scene/%Buttons") as Control).show()
		for frame: int in 2:
			await tree.process_frame
		var buttons: Array[Node] = window.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.is_visible_in_tree())
		check(buttons.size() >= (2 if name in ["main_menu", "ceremony"] else 1), "buttons of " + name)
		for selected: Button in buttons:
			check_eq(selected.focus_mode, Control.FOCUS_ALL, "%s: %s can be selected" % [name, selected.name])
			var area: Rect2 = _drawn_area(selected, &"focus")
			check(area.size.x > selected.size.x, "%s: arrows beside %s" % [name, selected.name])
			for other: Button in buttons:
				check(other == selected or not area.intersects(_drawn_area(other, &"normal")), "%s: %s selected covers %s: %s, %s" % [name, selected.name, other.name, area, _drawn_area(other, &"normal")])
		window.free()


## Of a button in one of its styles, with what the style draws beyond the button.
func _drawn_area(button: Button, style_name: StringName) -> Rect2:
	var style: StyleBox = button.get_theme_stylebox(style_name)
	var margins: Array = [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM].map(func(side: Side) -> float: return style.call(&"get_expand_margin", side))
	return button.get_global_rect().grow_individual(margins[0], margins[1], margins[2], margins[3])


func _check_state(state: Main.State, windows: Array[String], selected: String, title: String) -> void:
	check_eq(main.state, state, "state: " + title)
	check_eq(_windows(), windows, "windows: " + title)
	check_eq(_selected(), selected, "selection: " + title)


func _check_volumes(sounds: String, music: String) -> void:
	var volumes: Node = main.get_node("SettingsWindow/Center/Plate/Items")
	check_eq((volumes.get_node("Sounds/Value") as Label).text, sounds, "sounds")
	check_eq((volumes.get_node("Music/Value") as Label).text, music, "music")
	check_eq((volumes.get_node("Sounds/Slider") as HSlider).value, sounds.to_float(), "slider")


func _check_game_length(text: String, place: float, saved: int) -> void:
	var row: Node = main.get_node("SettingsWindow/Center/Plate/Items/Length")
	check_eq([(row.get_node("Value") as Label).text, (row.get_node("Slider") as HSlider).value], [text, place], "row with the length")
	check_eq(GameSettings.new(settings_path).game_length, saved, "saved length")


func _music() -> String:
	return ((main.get_node("Audio") as GameAudio).get("_music") as AudioStreamPlayer).stream.resource_path.get_file()
