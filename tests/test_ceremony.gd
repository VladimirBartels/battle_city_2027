extends "res://tests/support/main_test.gd"
## The ceremony after the last stage in the whole main scene, for one player and with the computer.

const PLAIN: String = "res://tests/data/stage_plain.tres"
const FOCUS_OUT: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT]
const FOCUS_IN: Array[int] = [Node.NOTIFICATION_WM_WINDOW_FOCUS_IN, Node.NOTIFICATION_APPLICATION_FOCUS_IN]
const PLACES: Array[String] = ["First", "Second", "FirstLeft", "FirstRight"]


func test_who_stands_where() -> void:
	# Scores, stars or -1 for a player who is out, animation, caption, then what is at which place: player, name, score.
	for case: Array in [
		[[1500], [2], &"solo", "Campaign complete!", {"First": [0, "You", "1500"]}],
		[[0], [-1], &"solo", "Campaign complete!", {"First": [0, "You", "0"]}],
		[[900, 800], [3, 1], &"ranked", "You win!", {"First": [0, "Player 1", "900"], "Second": [1, "Computer", "800"]}],
		[[800, 900], [1, 3], &"ranked", "Computer wins!", {"First": [1, "Computer", "900"], "Second": [0, "Player 1", "800"]}],
		[[800, 900], [2, -1], &"ranked", "Computer wins!", {"First": [1, "Computer", "900"], "Second": [0, "Player 1", "800"]}],
		[[700, 700], [0, 2], &"draw", "Draw!", {"FirstLeft": [0, "Player 1", "700"], "FirstRight": [1, "Computer", "700"]}],
	]:
		await _open_last((case[0] as Array).size() > 1)
		_win_last(case[0], case[1])
		await _wait_ticks(1)
		var title: String = "%s, stars %s" % [case[0], case[1]]
		check_eq([_windows(), _timeline().current_animation, _text("Caption")], [["Ceremony"], case[2], case[3]], title)
		var theme: VisualTheme = (main.get_node("View") as GameView).theme
		for place: String in PLACES:
			var models: Array[Node] = _part(place).get_children()
			if not (case[4] as Dictionary).has(place):
				check_eq(models.size(), 0, "nobody at %s: %s" % [place, title])
				continue
			var expected: Array = case[4][place]
			check_eq([_text(place + "Name"), _text(place + "Score")], [expected[1], expected[2]], "sign at %s: %s" % [place, title])
			var scene: PackedScene = theme.player_tank(expected[0], maxi(0, case[1][expected[0]]))
			check_eq(models.map(func(model: Node) -> String: return model.scene_file_path), [scene.resource_path], "tank at %s: %s" % [place, title])
			var original: Node3D = scene.instantiate()
			check_eq((models[0] as Node3D).transform, original.transform, "as it is")
			original.free()
		await _close()


## All other endings have the outcome window, also on the last stage.
func test_only_after_the_victory_on_the_last_stage() -> void:
	await _open_last(false, [PLAIN, PLAIN])
	_win()
	await _wait_for_input()
	check_eq(_windows(), ["Outcome"], "won, but not the last stage")
	main.call("_start_next_stage")
	for base_lives: int in [2, 1]:
		_skip_opening()
		main.simulation.base_lives = base_lives
		main.simulation.field.base_alive = false
		await _wait_for_input()
		check_eq([_windows(), (main.get_node("View") as Node3D).visible], [["Outcome"], true], "the base is destroyed, lives before: %d" % base_lives)
		main.call("_choose", FriendGame.Choice.STAGE_AGAIN)
	await _close()


## Several times in a row, by both buttons.
func test_the_battlefield_comes_back() -> void:
	await _open_last()
	for round_number: int in 4:
		check_eq(_whats_on(), ["Camera", true, false], "before, round %d" % round_number)
		check((main.get_node("Hud") as Control).visible, "with the numbers")
		_win_last([100 * round_number], [0])
		await _wait_ticks(1)
		check_eq(_whats_on(), ["Scene", false, true], "the ceremony, round %d" % round_number)
		check(not (main.get_node("Hud") as Control).visible, "without the numbers")
		check_eq([_timeline().current_animation, _ceremony().is_running, _buttons().visible], [&"solo", true, false], "from its beginning")
		check(_timeline().current_animation_position < 0.1, "at its first second")
		await _end_ceremony()
		var goes_on: bool = round_number % 2 == 0
		await _click(_part("PlayAgain" if goes_on else "MainMenu") as Control)
		check_eq(_whats_on(), ["Camera", true, false], "after it, round %d" % round_number)
		check_eq([main.state, _windows()], [Main.State.OPENING, ["Opening"]] if goes_on else [Main.State.MENU, ["MainMenu"]], "where to")
		check_eq([_timeline().is_playing(), _part("First").get_child_count()], [false, 0], "nothing is left")
		check_eq((main.get_node("Hud") as Control).visible, goes_on, "numbers only in a battle")
		if not goes_on:
			(main.get_node("MainMenu/Center/Lines/Plate/Items/OnePlayer") as Button).pressed.emit()
		_skip_opening()
		await _wait_ticks(1)
	await _close()


## The melody, the fireworks and the picture, in the tick of the victory.
func test_everything_starts_at_once() -> void:
	await _open_last()
	main.set_physics_process(false)
	_win()
	check_eq(_playing(), ["mus_stage_start.wav", false], "before")
	main.call("_physics_process", 0.0)
	check_eq(_playing(), ["mus_campaign_won.wav", true], "sound")
	check_eq([_timeline().is_playing(), _timeline().current_animation_position], [true, 0.0], "picture")
	await _close()


func test_ten_seconds_and_then_the_buttons() -> void:
	await _open_last()
	_win_last([300], [1])
	await _wait_ticks(1)
	await _wait_until(9.9)
	check_eq([_ceremony().is_running, _buttons().visible, _selected()], [true, false, ""], "no buttons before the end")
	await _wait_ticks(15)
	check_eq([_ceremony().is_running, _buttons().is_visible_in_tree(), _selected()], [false, true, "PlayAgain"], "then they are there")
	check_eq([_timeline().current_animation, _timeline().is_playing()], [&"calm", true], "it goes on calmly")
	# Whoever wants to skip may come a moment too late.
	await _tap(KEY_ENTER)
	check_eq([main.state, _ceremony().can_choose], [Main.State.OUTCOME, false], "a late skip chooses nothing")
	await tree.create_timer(Ceremony.BUTTON_LOCK_SECONDS, true, false, true).timeout
	check(_ceremony().can_choose and not (_part("PlayAgain") as Button).disabled, "they work after half a second")
	await _tap(KEY_D)
	check_eq(_selected(), "MainMenu", "by the keyboard")
	await _wait_ticks(620)
	check_eq([_timeline().current_animation, _timeline().is_playing(), _buttons().visible, _selected()], [&"calm", true, true, "MainMenu"], "for as long as nobody chooses")
	await _tap(KEY_ENTER)
	check_eq(main.state, Main.State.MENU, "main menu")
	await _close()


func test_waits_without_focus() -> void:
	await _open_last()
	_win_last([300], [1])
	await _wait_ticks(30)
	for index: int in 2:
		main.propagate_notification(FOCUS_OUT[index])
		# The frame that has begun already still counts.
		for frame: int in 2:
			await tree.process_frame
		var position: float = _timeline().current_animation_position
		check(position > 0.3, "it was running")
		await _wait_ticks(30)
		check_eq(_timeline().current_animation_position, position, "the picture waits")
		check_eq(_paused(), [true, true], "with music and fireworks")
		main.propagate_notification(FOCUS_IN[index])
		await _wait_ticks(10)
		check(_timeline().current_animation_position > position, "it goes on by itself")
		check_eq(_paused(), [false, false], "with music and fireworks")
	# Whatever comes after it must not find the time standing still.
	main.propagate_notification(FOCUS_OUT[0])
	main.call("_show_menu")
	check_eq(Engine.time_scale, 1.0, "the menu does not wait")
	main.propagate_notification(FOCUS_IN[0])
	await _close()


func test_skip() -> void:
	await _open_last()
	for way: String in ["Enter", "Space", "Escape", "click", "touch"]:
		_win_last([300], [1])
		await _wait_ticks(1)
		await _wait_until(0.7)
		await _press_with(way, true)
		await _press_with(way, false)
		check(_ceremony().is_running, "not in the first second: " + way)
		# Begun too early and held.
		await _press_with(way, true)
		await _wait_until(1.1)
		if way in ["Enter", "Space", "Escape"]:
			_press(OS.find_keycode_from_string(way), true, true)
			await _wait_for_input()
		await _press_with(way, false)
		check(_ceremony().is_running, "nor by a press from the first second: " + way)
		await _press_with(way, true)
		var game: Simulation = main.simulation
		check_eq([_ceremony().is_running, _buttons().visible, _selected()], [false, true, "PlayAgain"], "skipped: " + way)
		check_eq(_timeline().current_animation, &"calm", "the end is there: " + way)
		check(not _ceremony().can_choose, "the buttons wait: " + way)
		check((_part("First") as Node3D).visible and (_part("Caption").get_parent() as Control).visible, "tank and caption are in place: " + way)
		await _press_with(way, false)
		# Once more within the half second.
		await _press_with(way, true)
		await _press_with(way, false)
		await _tap(KEY_R)
		check_eq([main.state, main.simulation == game], [Main.State.OUTCOME, true], "nothing is pressed by it: " + way)
		check_eq(_playing(), ["mus_campaign_won.wav", false], "the melody goes on alone: " + way)
		await tree.create_timer(Ceremony.BUTTON_LOCK_SECONDS, true, false, true).timeout
		check(_ceremony().can_choose, "half a second later: " + way)
		await _tap(KEY_ENTER)
		check_eq(main.state, Main.State.OPENING, "they work: " + way)
		_skip_opening()
	check_eq(Ceremony.BUTTON_LOCK_SECONDS, 0.5, "half a second")
	await _close()


## Shooting at the moment of the victory: the key is held far into the ceremony.
func test_held_fire_skips_nothing() -> void:
	await _open_last()
	_press(KEY_SPACE)
	await _wait_for_input()
	_win_last([300], [1])
	await _wait_ticks(1)
	await _wait_until(1.3)
	for count: int in 3:
		_press(KEY_SPACE, true, true)
		await _wait_for_input()
	_press(KEY_SPACE, false)
	await _wait_for_input()
	check(_ceremony().is_running, "it goes on")
	await _tap(KEY_SPACE)
	check(not _ceremony().is_running, "a fresh press skips")
	await _close()


func test_other_keys() -> void:
	await _open_last()
	var game: Simulation = main.simulation
	_win_last([300], [1])
	await _wait_ticks(1)
	await _wait_until(1.1)
	for key: Key in [KEY_R, KEY_P, KEY_W, KEY_UP, KEY_TAB]:
		await _tap(key)
	for button: MouseButton in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP]:
		for pressed: bool in [true, false]:
			var event: InputEventMouseButton = InputEventMouseButton.new()
			event.button_index = button
			event.pressed = pressed
			Input.parse_input_event(event)
		await _wait_for_input()
	check_eq([_ceremony().is_running, main.simulation == game, _windows()], [true, true, ["Ceremony"]], "they do nothing")
	var audio: GameAudio = main.get_node("Audio")
	await _tap(KEY_M)
	check(audio.is_muted and (main.get_node("Notice") as Control).visible, "M while it runs")
	await _end_ceremony()
	await _tap(KEY_M)
	check(not audio.is_muted, "and afterwards")
	await _tap(KEY_R)
	check_eq(main.state, Main.State.OPENING, "R with the buttons")
	await _close()


## At the logical sizes of 640 x 480, the default window, 21:9 and a narrow one, with the widest names.
func test_everything_fits() -> void:
	var wide: Array[String] = [char(0x12219).repeat(12), "W".repeat(12)]
	var players: Array[Player] = []
	for score: int in [888800, 888800]:
		players.append(Player.new(Vector2i.ZERO, 3))
		players[-1].score = score
	for size: Vector2i in [Vector2i(1280, 960), Vector2i(1280, 800), Vector2i(1867, 800), Vector2i(1280, 1400)]:
		var screen: SubViewport = SubViewport.new()
		screen.size = size
		tree.root.add_child(screen)
		var ceremony: Ceremony = (load("res://game/ui/ceremony.tscn") as PackedScene).instantiate()
		screen.add_child(ceremony)
		check(not (ceremony.get_node("Scene/Interface") as Control).is_visible_in_tree(), "hidden at first")
		for difference: int in [0, 100, -100]:
			players[0].score = 888800 + difference
			ceremony.open(load("res://game/assets/themes/diorama/diorama.tres") as VisualTheme, players, wide, -1)
			(ceremony.get_node("Scene/%Timeline") as AnimationPlayer).advance(10.0)
			ceremony.waiting_sign.show_for(wide[1], false)
			for frame: int in 3:
				await tree.process_frame
			var areas: Dictionary[String, Rect2] = {"waiting": (ceremony.waiting_sign.get_node("Plate") as Control).get_global_rect()}
			for name: String in ["Caption", "PlayAgain", "MainMenu"]:
				areas[name] = (ceremony.get_node("Scene/%" + name) as Control).get_global_rect()
			for name: String in PLACES:
				var card: Control = ceremony.get_node("Scene/%" + name + "Name").get_parent().get_parent()
				if card.is_visible_in_tree():
					areas[name] = card.get_global_rect()
			check_eq(areas.size(), 6, "all of them")
			for name: String in areas:
				check(Rect2(Vector2.ZERO, size).encloses(areas[name]), "%s at %s: %s" % [name, size, areas[name]])
				for other: String in areas:
					check(name == other or not areas[name].intersects(areas[other]), "%s and %s at %s: %s, %s" % [name, other, size, areas[name], areas[other]])
		screen.free()


func _open_last(with_computer: bool = false, stage_paths: Array[String] = [PLAIN]) -> void:
	_remove_settings()
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	main.settings_path = settings_path
	main.exit_delay_msec = 0
	main.relay_address = "ws://127.0.0.1:1"
	main.campaign = Campaign.new()
	main.campaign.stage_paths = stage_paths
	main.balance = main.balance.duplicate()
	main.balance.victory_delay = 0
	main.balance.enemy_limit = 0
	main.balance.enemy_limit_per_ally = 0
	tree.root.add_child(main)
	(main.get_node("MainMenu/Center/Lines/Plate/Items/" + ("WithComputer" if with_computer else "OnePlayer")) as Button).pressed.emit()
	_skip_opening()
	await tree.physics_frame


## In the next tick. `stars`: -1 for a player who is out.
func _win_last(scores: Array, stars: Array) -> void:
	for index: int in scores.size():
		var player: Player = main.simulation.players[index]
		player.score = scores[index]
		player.tank.stars = maxi(0, stars[index])
		if stars[index] < 0:
			player.lives = 1 if scores.size() > 1 else 2
			player.tank.stars = 3
			main.simulation.call("_destroy", player.tank)
	_win()


func _ceremony() -> Ceremony:
	return main.get_node("Ceremony")


func _part(name: String) -> Node:
	return main.get_node("Ceremony/Scene/%" + name)


func _text(name: String) -> String:
	return (_part(name) as Label).text


func _timeline() -> AnimationPlayer:
	return _part("Timeline")


func _buttons() -> Control:
	return _part("Buttons")


## Whose camera shows the picture, and which of the two scenes is there. Every light belongs to one of them.
func _whats_on() -> Array:
	var camera: Camera3D = tree.root.get_camera_3d()
	var battlefield: Node3D = main.get_node("View")
	var scene: Node3D = main.get_node("Ceremony/Scene")
	check_eq((scene.get_node("Interface") as Control).is_visible_in_tree(), scene.visible, "signs with their scene")
	return [String(camera.get_parent().name) if camera.get_parent() == scene else String(camera.name), battlefield.visible, scene.visible]


## The music, and whether there are fireworks.
func _playing() -> Array:
	var audio: GameAudio = main.get_node("Audio")
	return [(audio.get("_music") as AudioStreamPlayer).stream.resource_path.get_file(), (audio.get("_fireworks") as AudioStreamPlayer).playing]


func _paused() -> Array:
	return ["_music", "_fireworks"].map(func(name: String) -> bool: return (main.get_node("Audio").get(name) as AudioStreamPlayer).stream_paused)


func _wait_until(seconds: float) -> void:
	while _ceremony().is_running and _timeline().current_animation_position < seconds:
		await tree.process_frame


## A key by its name, or a click or a touch where a button will be.
func _press_with(way: String, pressed: bool) -> void:
	if way == "click":
		await _mouse(_part("MainMenu") as Control, pressed)
	elif way == "touch":
		await _touch(_part("MainMenu") as Control, pressed)
	else:
		_press(OS.find_keycode_from_string(way), pressed)
		await _wait_for_input()
