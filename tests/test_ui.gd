extends "res://tests/support/core_test.gd"
## Numbers during the battle and messages about its outcome.


func test_every_player_has_a_score() -> void:
	var hud: Hud = _open("res://game/ui/hud.tscn")
	start(Vector2i(0, 24) * HALF, Direction.UP)
	hud.refresh(simulation)
	check_eq(_scores(hud), ["0"], "one player")
	var tag: Node = hud.get_node("Scores").get_child(0)
	simulation.players[0].score = 1300
	hud.refresh(simulation)
	check_eq(_scores(hud), ["1300"], "after a change")
	(tag.get_node("Items/Number") as Label).text = "untouched"
	hud.refresh(simulation)
	check_eq(_scores(hud), ["untouched"], "nothing is done without a change")
	start(Vector2i(0, 24) * HALF, Direction.UP)
	hud.refresh(simulation)
	check_eq(_scores(hud), ["0"], "a new battle")
	check(hud.get_node("Scores").get_child(0) == tag, "with the same tag")
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	simulation.players[1].score = 700
	hud.refresh(simulation)
	check_eq(_scores(hud), ["0", "700"], "two players")
	for child: Node in hud.get_node("Scores").get_children():
		check((child.get_node("Items/Icon") as TextureRect).texture != null, "a picture for everyone")
	hud.refresh(Simulation.new(stage, balance, make_generator(), 0))
	check_eq(_scores(hud), [], "no players")
	hud.free()


## At the logical sizes of 640 x 480, the default window and 21:9.
func test_scores_are_centered_and_do_not_jump() -> void:
	for size: Vector2 in [Vector2(1280, 960), Vector2(1280, 800), Vector2(1867, 800)]:
		for count: int in [1, 2]:
			var hud: Hud = _open("res://game/ui/hud.tscn")
			hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
			hud.size = size
			start(Vector2i(0, 24) * HALF, Direction.UP, 0, count)
			hud.refresh(simulation)
			await tree.process_frame
			var title: String = "%d players at %s" % [count, size]
			var scores: Control = hud.get_node("Scores")
			var before: Array = _places(scores)
			for tag: Node in scores.get_children():
				check_eq([tag.theme_type_variation, tag.get_node("Items/Number").theme_type_variation], [&"ScoreTag", &"ScoreLabel"], "styles")
			var area: Rect2 = scores.get_global_rect()
			check(absf(area.get_center().x - hud.get_global_rect().get_center().x) <= 1.0, "centered: " + title)
			check(hud.get_global_rect().encloses(area), "inside: " + title)
			for player: Player in simulation.players:
				player.score = 888800
			hud.refresh(simulation)
			await tree.process_frame
			check_eq(_places(scores), before, "a larger number moves nothing: " + title)
			check(not scores.get_global_rect().intersects((hud.get_node("Pause") as Control).get_global_rect()), "clear of the pause button: " + title)
			for control: Control in [scores] + scores.find_children("*", "Control", true, false):
				check_eq([control.mouse_filter, control.focus_mode], [Control.MOUSE_FILTER_IGNORE, Control.FOCUS_NONE], "no input: %s, %s" % [control.name, title])
			hud.free()


func test_outcome_says_why() -> void:
	var outcome: Outcome = _open("res://game/ui/outcome.tscn")
	check(not outcome.visible, "hidden at first")
	start(Vector2i(0, 24) * HALF, Direction.UP)
	simulation.state = Simulation.State.WON
	simulation.players[0].score = 1300
	_check_outcome(outcome, "Victory", "All enemies destroyed")
	simulation.state = Simulation.State.GAME_OVER
	simulation.field.base_alive = false
	_check_outcome(outcome, "Defeat", "Base destroyed")
	simulation.players[0].lives = 0
	_check_outcome(outcome, "Defeat", "No lives left")
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	simulation.state = Simulation.State.WON
	simulation.players[1].score = 700
	simulation.players[0].score = 1300
	for state: Simulation.State in [Simulation.State.WON, Simulation.State.GAME_OVER]:
		simulation.state = state
		outcome.open(simulation, 10)
		check_eq(_text(outcome, "Center/Plate/Items/Score"), "Player 1: 1300\nComputer: 700", "scores of two players")
	outcome.free()


## One line after another at the logical sizes of the default window and of 640 x 480, with and without the reason.
func test_window_of_a_lost_base() -> void:
	for screen: Vector2 in [Vector2(1280, 800), Vector2(1280, 960)]:
		var outcome: Outcome = _open("res://game/ui/outcome.tscn")
		outcome.set_anchors_preset(Control.PRESET_TOP_LEFT)
		outcome.size = screen
		# Twice each: nothing may stay from the time before.
		for lives: Array in [[0, 1], [0, 0], [2, 0], [0, 0]]:
			start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
			simulation.state = Simulation.State.BASE_LOST
			simulation.base_lives = 2
			simulation.field.base_alive = false
			for index: int in 2:
				simulation.players[index].lives = lives[index]
			outcome.open(simulation, 10)
			for frame: int in 2:
				await tree.process_frame
			var title: String = "lives %s at %s" % [lives, screen]
			check_eq(_text(outcome, "Center/Plate/Items/Title"), "Base destroyed", "title: " + title)
			var reason: Label = outcome.get_node("Center/Plate/Items/Reason")
			check_eq(reason.visible, lives == [0, 0], "reason: " + title)
			if reason.visible:
				check_eq(reason.text, "No tanks left to defend it", "reason: " + title)
			check(outcome.get_global_rect().encloses((outcome.get_node("Center/Plate") as Control).get_global_rect()), "inside: " + title)
			var bottom: float = 0.0
			for item: Control in outcome.get_node("Center/Plate/Items").get_children():
				if item.visible:
					var area: Rect2 = item.get_global_rect()
					check(area.position.y >= bottom, "%s is under the line before: %s" % [item.name, title])
					bottom = area.end.y
			var score: Label = outcome.get_node("Center/Plate/Items/Score")
			var flags: Rect2 = (score.get_node("Flags") as Control).get_global_rect()
			var text_top: float = score.global_position.y + score.get_character_bounds(0).position.y
			check(score.get_global_rect().encloses(flags) and flags.end.y <= text_top, "the flags are over their text: " + title)
		outcome.free()


## Letters several times as wide as ours. Nothing may get wider than the window with our widest letters.
func test_number_of_the_stage() -> void:
	var hud: Hud = _open("res://game/ui/hud.tscn")
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.size = Vector2(1280, 960)
	hud.names = ["W".repeat(TankName.MAX_LENGTH), "W".repeat(TankName.MAX_LENGTH)]
	hud.stage_number = 20
	start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
	for player: Player in simulation.players:
		player.score = 888800
	hud.refresh(simulation)
	for frame: int in 2:
		await tree.process_frame
	var tag: Label = hud.get_node("Stage")
	check_eq(tag.text, "Stage 20", "text")
	check(hud.get_global_rect().encloses(tag.get_global_rect()), "inside")
	check(not tag.get_global_rect().intersects((hud.get_node("Scores") as Control).get_global_rect()), "clear of the scores: %s, %s" % [tag.get_global_rect(), (hud.get_node("Scores") as Control).get_global_rect()])
	hud.free()


func test_version_in_the_main_menu() -> void:
	var menu: MainMenu = _open("res://game/ui/main_menu.tscn")
	check_eq(_text(menu, "Corner/Version"), "v%s" % ProjectSettings.get_setting("application/config/version"), "text")
	menu.free()


func test_opening_shows_stage_length_and_level() -> void:
	var opening: Opening = _open("res://game/ui/opening.tscn")
	for level: Difficulty.Level in Difficulty.TITLES:
		opening.open(level + 7, 10 * (level + 1), level)
		check_eq(
			[_text(opening, "Center/Plate/Items/Title"), _text(opening, "Center/Plate/Items/Level")],
			["Stage %d of %d" % [level + 7, 10 * (level + 1)], "Difficulty: " + ["Easy", "Medium", "Hard", "Expert"][level]], "texts"
		)
	opening.free()


func test_controls_window_shows_all_keys() -> void:
	# Its texts come from the layouts and not from the scene.
	var layout: KeyLayout = KeyLayout.SHARED[0]
	var names: Array[String] = [layout.drive_name, layout.fire_name]
	for shown: Array[String] in [names, ["Some keys", "Another key"] as Array[String]]:
		layout.drive_name = shown[0]
		layout.fire_name = shown[1]
		var window: ControlsWindow = _open("res://game/ui/controls_window.tscn")
		var texts: Array = window.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		check_eq(texts, [
			"Controls", " ", "Drive", "Fire", "Player 1", shown[0], shown[1], "Player 2", "Arrows", "Right Shift",
			"Pause", "Esc or P", "Sound on or off", "M", "New game after a defeat", "R",
		], "all texts")
		window.free()
	layout.drive_name = names[0]
	layout.fire_name = names[1]
	check_eq(names, ["W A S D", "Space"] as Array[String], "of player 1")


## At the logical sizes of 640 x 480, the default window and 21:9.
func test_hints_on_both_sides() -> void:
	for screen: Vector2 in [Vector2(1280, 960), Vector2(1280, 800), Vector2(1867, 800)]:
		for out: int in 2:
			var hud: Hud = _open("res://game/ui/hud.tscn")
			hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
			hud.size = screen
			hud.own_indices = [0, 1]
			start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
			simulation.players[out].lives = 0
			# The shorter text comes last: the sign must not keep the width of the longer one.
			for left: int in [0, 60]:
				simulation.players[out].respawn_left = left
				hud.refresh(simulation)
				await tree.process_frame
				var hint: Label = hud.get_node("Hint%d" % (out + 1))
				var title: String = "player %d, %d ticks, %s" % [out + 1, left, screen]
				check(hint.visible and not (hud.get_node("Hint%d" % (2 - out)) as Label).visible, "only one: " + title)
				var area: Rect2 = hint.get_rect()
				check_eq(screen.y - area.end.y, 16.0, "from the bottom: " + title)
				check_eq(area.position.x if out == 0 else screen.x - area.end.x, 16.0, "from the side: " + title)
				check_eq(area.size, hint.get_minimum_size(), "as wide as its text: " + title)
			hud.free()


func test_very_wide_names() -> void:
	var wide: String = char(0x12219).repeat(12)
	for screen: Vector2 in [Vector2(1280, 800), Vector2(1280, 960)]:
		for name: String in ["outcome", "waiting_sign", "leave_window", "message_window"]:
			var window: Control = _open("res://game/ui/%s.tscn" % name)
			window.set_anchors_preset(Control.PRESET_TOP_LEFT)
			window.size = screen
			if window is Outcome:
				start(Vector2i(0, 24) * HALF, Direction.UP, 0, 2)
				simulation.state = Simulation.State.WON
				simulation.players[0].score = 123400
				(window as Outcome).open(simulation, 10, [wide, wide] as Array[String])
			elif window is WaitingSign:
				(window as WaitingSign).show_for(wide, true)
				check(_text(window, "Plate/Text").ends_with("… Esc: leave"), "the end of the sign is there")
			elif window is LeaveWindow:
				(window as LeaveWindow).open(wide)
			else:
				(window as MessageWindow).open(FriendLobby.MESSAGES[FriendGame.Ending.BROKEN] % wide)
			for frame: int in 2:
				await tree.process_frame
			for control: Control in window.find_children("*", "Control", true, false):
				if control.is_visible_in_tree():
					check(window.get_global_rect().encloses(control.get_global_rect()), "%s: %s at %s" % [name, control.name, screen])
			window.free()
	var label: Label = Label.new()
	tree.root.add_child(label)
	label.add_theme_font_size_override(&"font_size", 30)
	check_eq(ShortName.fit("W".repeat(12), label), "W".repeat(12), "our widest letters fit")
	check_eq(ShortName.fit("Anna", label), "Anna", "a usual name")
	label.free()


func test_main_menu_on_a_touch_device() -> void:
	for is_touch: bool in [false, true]:
		TouchDevice.is_present = is_touch
		var menu: MainMenu = _open("res://game/ui/main_menu.tscn")
		var shown: Array = menu.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.visible).map(func(button: Button) -> String: return button.text)
		check_eq(shown, ["1 player", "With computer", "With a friend", "Settings"] if is_touch else ["1 player", "2 players", "With computer", "With a friend", "Settings", "Quit"], "items, touch: %s" % is_touch)
		menu.free()
	TouchDevice.is_present = false


func test_waiting_sign_on_a_touch_device() -> void:
	TouchDevice.is_present = true
	var sign: WaitingSign = _open("res://game/ui/waiting_sign.tscn")
	sign.show_for("Anna", true)
	check_eq(_text(sign, "Plate/Text"), "Waiting for Anna… Pause: leave", "names no key")
	sign.free()
	TouchDevice.is_present = false


## The designer's theme finds its styles by these names, and is set in one place per scene.
func test_scenes_use_the_theme() -> void:
	var expected: Dictionary[String, Dictionary] = {
		"main_menu": {"Backdrop": "Backdrop", "Center/Lines/Plate/Items/OnePlayer": "PlayButton", "Center/Lines/Plate/Items/TwoPlayers": "PlayButton", "Center/Lines/Plate/Items/WithComputer": "PlayButton"},
		"pause_menu": {"Backdrop": "Backdrop", "Center/Plate/Items/Title": "HeadingLabel", "Center/Plate/Items/Continue": "PlayButton"},
		"outcome": {"Backdrop": "Backdrop", "Center/Plate/Items/Title": "HeadingLabel", "Center/Plate/Items/PlayAgain": "PlayButton", "Center/Plate/Items/NextStage": "PlayButton"},
		"controls_window": {"Backdrop": "Backdrop", "Center/Plate/Items/Title": "HeadingLabel"},
		"opening": {"Center/Plate/Items/Title": "HeadingLabel"},
		"hud": {"Pause": "IconButton"},
		"notice": {"Plate": "NoticePanel"},
	}
	for scene: String in expected:
		var root: Control = _open("res://game/ui/%s.tscn" % scene)
		check_eq(root.theme.resource_path, "res://game/assets/ui/diorama_ui.tres", "theme of " + scene)
		for path: String in expected[scene]:
			check_eq(String((root.get_node(path) as Control).theme_type_variation), expected[scene][path], "%s: %s" % [scene, path])
		for node: Node in root.find_children("*", "Control", true, false):
			check((node as Control).theme == null, "%s: %s has a theme of its own" % [scene, node.name])
		root.free()


func test_notice_disappears() -> void:
	var notice: Notice = _open("res://game/ui/notice.tscn")
	check(not notice.visible, "hidden at first")
	(notice.get_node("Timer") as Timer).wait_time = 0.05
	notice.show_text("Sound off")
	notice.show_text("Sound on")
	check(notice.visible, "visible")
	check_eq(_text(notice, "Plate/Text"), "Sound on", "the last text")
	await tree.create_timer(0.2).timeout
	check(not notice.visible, "gone by itself")
	notice.free()


func _scores(hud: Hud) -> Array:
	return hud.get_node("Scores").get_children().map(func(tag: Node) -> String: return _text(tag, "Items/Number"))


## Of the row and everything in it.
func _places(scores: Control) -> Array:
	return ([scores] + scores.find_children("*", "Control", true, false)).map(func(control: Control) -> Rect2: return control.get_global_rect())


func _check_outcome(outcome: Outcome, title: String, reason: String) -> void:
	outcome.open(simulation, 3)
	check(outcome.visible, "visible: " + reason)
	check_eq(_text(outcome, "Center/Plate/Items/Title"), title, "title")
	check_eq(_text(outcome, "Center/Plate/Items/Reason"), reason, "reason")
	check_eq(_text(outcome, "Center/Plate/Items/Score"), "Score: 1300", "score")
	check_eq(_text(outcome, "Center/Plate/Items/Stage"), "Stage 3", "stage")
	for button: String in ["NextStage", "PlayAgain"]:
		var is_shown: bool = (outcome.get_node("Center/Plate/Items/" + button) as Control).visible
		check_eq(is_shown, (button == "NextStage") == (title == "Victory"), "%s after %s" % [button, title])


func _open(path: String) -> Node:
	var packed: PackedScene = load(path)
	var node: Node = packed.instantiate()
	tree.root.add_child(node)
	return node


func _text(parent: Node, path: String) -> String:
	return (parent.get_node(path) as Label).text
