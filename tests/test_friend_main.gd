extends "res://tests/support/two_mains.gd"
## A game with a friend in two whole main scenes with a real relay between them.

const FOCUS_OUT: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT


func test_way_into_the_game() -> void:
	await _open()
	_button(0, "WithFriend").pressed.emit()
	check_eq(_windows(0), ["FriendMenu"], "with a friend")
	check_eq((mains[0].get_node("FriendLobby/FriendMenu/Center/Plate/Items/TankName") as LineEdit).text, "Anna", "remembered name")
	_button(0, "Create").pressed.emit()
	check_eq(_windows(0), ["FriendCode"], "waiting")
	await _until(func() -> bool: return not _code().is_empty())
	check(RoomCode.is_complete(_code()), "a code")
	_button(1, "WithFriend").pressed.emit()
	_button(1, "FriendMenu/Center/Plate/Items/Join").pressed.emit()
	check_eq(_windows(1), ["FriendJoin"], "asks for the code")
	_type(1, "ZZZZ" if _code() != "ZZZZ" else "YYYY")
	_tap(1, KEY_ENTER)
	var status: Label = mains[1].get_node("FriendLobby/FriendJoin/Center/Plate/Items/Status")
	await _until(func() -> bool: return status.text.begins_with("There is no game"))
	check_eq([_windows(1), status.text], [["FriendJoin"], FriendLobby.MESSAGES[FriendGame.Ending.UNKNOWN_CODE]], "a wrong code")
	check_eq([_windows(0), mains[0].state], [["FriendCode"], Main.State.MENU], "the creator still waits")
	for letter: int in 4:
		_tap(1, KEY_BACKSPACE)
	_type(1, _code().to_lower())
	_tap(1, KEY_ENTER)
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	for index: int in 2:
		check_eq([mains[index].state, _windows(index)], [Main.State.OPENING, ["Opening"]], "it starts by itself")
		check_eq(mains[index].simulation.players.size(), 2, "two players")
		var labels: Array = [mains[index].get_node("Opening/Name1"), mains[index].get_node("Opening/Name2")]
		check_eq(labels.map(func(label: Label) -> String: return label.text), NAMES, "names over the tanks")
		check(labels.all(func(label: Label) -> bool: return label.visible), "they are seen")
		check_eq(_tags(index), [["Anna", "0"], ["Борис", "0"]], "names beside the scores")
	check_eq(mains[0].battle_seed, mains[1].battle_seed, "the same battle")
	await _skip_opening()
	var tanks: Array = [mains[0].simulation.players[0].tank, mains[0].simulation.players[1].tank]
	var rows: Array = tanks.map(func(tank: Tank) -> int: return tank.position.y)
	_press(1, KEY_W)
	await _wait(30)
	_press(1, KEY_W, false)
	await _wait(10)
	check(tanks[1].position.y < rows[1] and tanks[0].position.y == rows[0], "the friend drives the second tank on both screens")
	_press(0, KEY_W)
	await _wait(20)
	# Without focus the keys are released, but nobody pauses.
	mains[0].propagate_notification(FOCUS_OUT)
	await _wait(20)
	check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "no pause without focus")
	var place: Vector2i = tanks[0].position
	check(place.y < rows[0], "the creator drives the first one")
	await _wait(20)
	check_eq(tanks[0].position, place, "but stands without focus")
	await _close()


## Whatever the friend has set, and that stays as it is.
func test_level_of_the_creator_counts_for_both() -> void:
	for levels: Array in [[Difficulty.Level.EXPERT, Difficulty.Level.EASY], [Difficulty.Level.EASY, Difficulty.Level.HARD]]:
		await _open()
		for index: int in 2:
			mains[index].balance.base_lives = 3
			mains[index].call("_open_settings")
			(mains[index].get_node("SettingsWindow/Center/Plate/Items/Level/Slider") as HSlider).value = levels[index]
			(mains[index].get_node("SettingsWindow/Center/Plate/Items/Back") as Button).pressed.emit()
		await _meet()
		_check_level(levels, "first stage")
		await _skip_opening()
		await _win()
		_button(1, "Outcome/Center/Plate/Items/NextStage").pressed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		_check_level(levels, "next stage")
		await _skip_opening()
		await _end_at_once(func(main: Main) -> void: main.simulation.field.base_alive = false)
		_button(1, "Outcome/Center/Plate/Items/StageAgain").pressed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		_check_level(levels, "stage again")
		await _skip_opening()
		_tap(1, KEY_P)
		await _until(func() -> bool: return _states() == [Main.State.PAUSE, Main.State.PAUSE])
		(mains[1].get_node("PauseMenu/Center/Plate/Items/NewGame") as ConfirmButton).confirmed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		_check_level(levels, "new game")
		mains[1].call("_leave_game")
		_button(1, "OnePlayer").pressed.emit()
		check_eq(mains[1].simulation.players[0].lives, {Difficulty.Level.EASY: 5, Difficulty.Level.HARD: 2}[levels[1]], "alone the own level counts again")
		await _close()


## Whatever the friend has set, and that stays as it is. Of twelve stages.
func test_game_length_of_the_creator_counts_for_both() -> void:
	var paths: Array[String] = []
	paths.resize(12)
	paths.fill(PLAIN)
	for lengths: Array in [[10, 30], [30, 10]]:
		var stage_count: int = 10 if lengths[0] == 10 else 12
		await _open(paths)
		for index: int in 2:
			mains[index].call("_open_settings")
			(mains[index].get_node("SettingsWindow/Center/Plate/Items/Length/Slider") as HSlider).value = [10, 20, 30].find(lengths[index])
			(mains[index].get_node("SettingsWindow/Center/Plate/Items/Back") as Button).pressed.emit()
		await _meet()
		_check_length(lengths, 1, stage_count)
		# Straight to stage 10, on both sides before the first tick.
		for main: Main in mains:
			main.call("_open_stage", 9, main.simulation.progress(), 3)
		_check_length(lengths, 10, stage_count)
		await _skip_opening()
		await _win()
		var expected: Array = ["Ceremony"] if stage_count == 10 else ["Outcome"]
		check_eq([_windows(0), _windows(1)], [expected, expected], "after stage 10 of %d" % stage_count)
		if stage_count == 10:
			await _end_ceremony(0)
			await _end_ceremony(1)
			_tap(1, KEY_R)
		else:
			_button(1, "Outcome/Center/Plate/Items/NextStage").pressed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		_check_length(lengths, 1 if stage_count == 10 else 11, stage_count)
		mains[1].call("_leave_game")
		_button(1, "OnePlayer").pressed.emit()
		check_eq(_stage_title(1), "Stage 1 of %d" % (12 if lengths[1] == 30 else 10), "alone the own length counts again")
		await _close()


func test_pause_outcome_and_leaving() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	_tap(1, KEY_P)
	await _until(func() -> bool: return _states() == [Main.State.PAUSE, Main.State.PAUSE])
	check_eq([_windows(0), _windows(1)], [["PauseMenu"], ["PauseMenu"]], "the friend pauses for both")
	_tap(1, KEY_ESCAPE)
	await _until(func() -> bool: return _states() == [Main.State.BATTLE, Main.State.BATTLE])
	check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "and goes on")
	await _win()
	for index: int in 2:
		check_eq(_windows(index), ["Outcome"], "outcome")
		check_eq((mains[index].get_node("Outcome/Center/Plate/Items/Score") as Label).text, "Anna: 0\nБорис: 0", "names in it")
	# Both at the same moment.
	for index: int in 2:
		_button(index, "Outcome/Center/Plate/Items/NextStage").pressed.emit()
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	for main: Main in mains:
		check_eq(main.get("_stage_index"), 1, "one stage farther, not two")
	await _skip_opening()
	await _win()
	await _end_ceremony(0)
	await _end_ceremony(1)
	_tap(1, KEY_R)
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	check_eq(mains[0].get("_stage_index"), 0, "R after the last stage")
	await _skip_opening()
	_tap(0, KEY_P)
	await _until(func() -> bool: return _states() == [Main.State.PAUSE, Main.State.PAUSE])
	(mains[1].get_node("PauseMenu/Center/Plate/Items/MainMenu") as ConfirmButton).confirmed.emit()
	check_eq([mains[1].state, _windows(1)], [Main.State.MENU, ["MainMenu"]], "whoever leaves is in the menu")
	await _until(func() -> bool: return mains[0].state == Main.State.MENU)
	check_eq([_windows(0), _message(0)], [["MessageWindow"], "Борис has left the game."], "the other one is told")
	check_eq(_tags(0), [], "no tags in the menu")
	(mains[0].get_node("FriendLobby/MessageWindow/Center/Plate/Items/MainMenu") as Button).pressed.emit()
	check_eq(_windows(0), ["MainMenu"], "back in the menu")
	# Afterwards the other games are as before.
	_button(0, "OnePlayer").pressed.emit()
	check_eq([mains[0].simulation.players.size(), _tags(0)], [1, [["", "0"]]], "one player")
	await _close()


func test_playing_a_stage_again() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	for main: Main in mains:
		main.simulation.base_lives = 2
	await _win()
	_button(1, "Outcome/Center/Plate/Items/NextStage").pressed.emit()
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	await _skip_opening()
	await _end_at_once(func(main: Main) -> void: main.simulation.field.base_alive = false)
	_button(1, "Outcome/Center/Plate/Items/StageAgain").pressed.emit()
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	for main: Main in mains:
		check_eq([main.get("_stage_index"), main.simulation.base_lives], [1, 1], "the same stage for both")
	await _skip_opening()
	check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "and it goes on")
	await _close()


## The friend pauses, leaves or is lost while we shoot and drive. Nothing of it may press a button.
func test_windows_wait_for_whoever_is_still_playing() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	for by_mouse: bool in [false, true]:
		_tap(0, KEY_P)
		await _until(func() -> bool: return mains[1].state == Main.State.PAUSE)
		await _go_on_playing(1, by_mouse, 0.7)
		check_eq(_states(), [Main.State.PAUSE, Main.State.PAUSE], "the pause of the friend lasts, mouse: %s" % by_mouse)
		_tap(1, KEY_P)
		_tap(1, KEY_ESCAPE)
		await _wait(10)
		check_eq(_states(), [Main.State.PAUSE, Main.State.PAUSE], "a pause of our own that came too late does not end it")
		await _wait_seconds(0.5)
		check_eq((screens[1].gui_get_focus_owner() as Node).name, &"Continue", "selected as at first")
		if by_mouse:
			await _click(1, "PauseMenu/Center/Plate/Items/Continue")
		else:
			_tap(1, KEY_SPACE)
		await _until(func() -> bool: return _states() == [Main.State.BATTLE, Main.State.BATTLE])
		check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "then the button works, mouse: %s" % by_mouse)
		await _wait(10)
	# Whoever has paused does not wait.
	_tap(1, KEY_P)
	await _until(func() -> bool: return mains[1].state == Main.State.PAUSE)
	_tap(1, KEY_SPACE)
	await _until(func() -> bool: return _states() == [Main.State.BATTLE, Main.State.BATTLE])
	check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "at once after the own pause")
	await _close()


func test_message_is_not_shot_away() -> void:
	for by_mouse: bool in [false, true]:
		await _open()
		await _meet()
		await _skip_opening()
		mains[0].call("_leave_game")
		await _until(func() -> bool: return mains[1].state == Main.State.MENU)
		await _go_on_playing(1, by_mouse, 0.7)
		_tap(1, KEY_ESCAPE)
		check_eq(_windows(1), ["MessageWindow"], "the message stays, mouse: %s" % by_mouse)
		await _wait_seconds(0.5)
		if by_mouse:
			await _click(1, "FriendLobby/MessageWindow/Center/Plate/Items/MainMenu")
		else:
			_tap(1, KEY_SPACE)
		check_eq(_windows(1), ["MainMenu"], "closed later, mouse: %s" % by_mouse)
		await _go_on_playing(1, by_mouse, 0.7)
		check_eq([_windows(1), mains[1].state], [["MainMenu"], Main.State.MENU], "no game begins by itself")
		await _wait_seconds(0.5)
		_tap(1, KEY_SPACE)
		check_eq([mains[1].state, mains[1].simulation.players.size()], [Main.State.OPENING, 1], "then the menu works")
		await _close()


## The way out while waiting: opened by hand, but perhaps for a pause.
func test_leave_window_is_not_shot_away() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	tree.physics_frame.disconnect(relay.poll)
	await _until(func() -> bool: return mains[0].get_node("WaitingSign").visible)
	_tap(0, KEY_ESCAPE)
	await _go_on_playing(0, false, 0.7)
	check_eq([_windows(0), mains[0].state], [["LeaveWindow"], Main.State.BATTLE], "neither closed nor left")
	await _wait_seconds(0.5)
	check_eq((screens[0].gui_get_focus_owner() as Node).name, &"Stay", "selected as at first")
	_tap(0, KEY_SPACE)
	check_eq(_windows(0), [], "then it works")
	tree.physics_frame.connect(relay.poll)
	await _close()


## Over a window the sign promises nothing: `Esc` belongs to the window, and that has a way out of its own.
func test_sign_over_the_pause() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	_tap(0, KEY_P)
	await _until(func() -> bool: return _states() == [Main.State.PAUSE, Main.State.PAUSE])
	tree.physics_frame.disconnect(relay.poll)
	_tap(0, KEY_SPACE)
	await _until(func() -> bool: return mains[0].get_node("WaitingSign").visible)
	check_eq((mains[0].get_node("WaitingSign/Plate/Text") as Label).text, "Waiting for Борис…", "without Esc")
	(mains[0].get_node("PauseMenu/Center/Plate/Items/MainMenu") as ConfirmButton).confirmed.emit()
	check_eq(_windows(0), ["MainMenu"], "the button of the window leaves")
	tree.physics_frame.connect(relay.poll)
	await _close()


func test_lost_connection() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	relay.stop()
	await _until(func() -> bool: return _states() == [Main.State.MENU, Main.State.MENU])
	check_eq([_message(0), _message(1)], ["The connection to Борис is lost.", "The connection to Anna is lost."], "messages")
	# Nobody answers any more.
	for index: int in 2:
		mains[index].call("_open_lobby")
	_button(0, "Create").pressed.emit()
	await _until(func() -> bool: return _windows(0) == ["MessageWindow"])
	check_eq(_message(0), FriendLobby.MESSAGES[FriendGame.Ending.NO_RELAY], "no relay")
	await _close()


func test_opening_and_waiting_screen_can_end() -> void:
	await _open()
	await _meet()
	# The program of the friend is closed during the opening.
	(mains[1].get("_friend") as FriendGame).leave()
	await _until(func() -> bool: return mains[0].state == Main.State.MENU)
	check_eq(_message(0), "Борис has left the game.", "in the opening")
	mains[0].call("_open_lobby")
	_button(0, "Create").pressed.emit()
	await _until(func() -> bool: return relay.room_count() == 1 and not _code().is_empty())
	_tap(0, KEY_ESCAPE)
	check_eq(_windows(0), ["FriendMenu"], "cancelled")
	await _until(func() -> bool: return relay.room_count() == 0)
	check_eq(relay.room_count(), 0, "the room is closed")
	_tap(0, KEY_ESCAPE)
	check_eq(_windows(0), ["MainMenu"], "Esc once more")
	await _close()


func test_sign_while_waiting() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	tree.physics_frame.disconnect(relay.poll)
	await _wait(15)
	var sign: WaitingSign = mains[0].get_node("WaitingSign")
	var audio: GameAudio = mains[0].get_node("Audio")
	check(not sign.visible and not audio.is_held, "a short wait is not shown")
	var tick: Array = (mains[0].simulation.players[0].tank.state_numbers())
	await _wait(45)
	check(sign.visible and audio.is_held, "a longer one is")
	check_eq((sign.get_node("Plate/Text") as Label).text, "Waiting for Борис… Esc: leave", "text")
	await _wait(30)
	check_eq(Array(mains[0].simulation.players[0].tank.state_numbers()), Array(tick), "the battle stands still")
	tree.physics_frame.connect(relay.poll)
	await _wait(30)
	check(not sign.visible and not audio.is_held, "and goes on")
	check_eq([_states(), Engine.time_scale], [[Main.State.BATTLE, Main.State.BATTLE], 1.0], "both play")
	await _close()


## Whoever waits can go, and nothing happens if the friend comes back meanwhile.
func test_leaving_while_waiting() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	for way_out: int in 3:
		tree.physics_frame.disconnect(relay.poll)
		await _until(func() -> bool: return mains[0].get_node("WaitingSign").visible)
		check_eq(_windows(0), [], "only the sign")
		_tap(0, KEY_ESCAPE)
		check_eq([_windows(0), mains[0].state], [["LeaveWindow"], Main.State.BATTLE], "Esc offers to leave")
		if way_out == 0:
			_tap(0, KEY_ESCAPE)
			check_eq(_windows(0), [], "Esc once more: go on waiting")
		elif way_out == 1:
			# The keys belong to the window.
			_press(0, KEY_W)
		else:
			_button(0, "LeaveWindow/Center/Plate/Items/MainMenu").pressed.emit()
			check_eq([_windows(0), mains[0].state, Engine.time_scale], [["MainMenu"], Main.State.MENU, 1.0], "left at once")
		tree.physics_frame.connect(relay.poll)
		if way_out < 2:
			await _until(func() -> bool: return not mains[0].get_node("WaitingSign").visible)
			await _wait(30)
			check_eq([_windows(0), _states()], [[], [Main.State.BATTLE, Main.State.BATTLE]], "the battle goes on and the window is gone")
			var tank: Tank = mains[0].simulation.players[0].tank
			check_eq(tank.position, tank_place(0), "the tank has not moved")
			_press(0, KEY_W, false)
	await _until(func() -> bool: return mains[1].state == Main.State.MENU)
	check_eq(_message(1), "Anna has left the game.", "the friend is told as soon as possible")
	await _close()


## Whoever still shoots with the Shift can use the window, but the text fields of the lobby need it for themselves.
func test_windows_with_a_held_shift() -> void:
	await _open()
	_button(0, "WithFriend").pressed.emit()
	var field: LineEdit = mains[0].get_node("FriendLobby/FriendMenu/Center/Plate/Items/TankName")
	field.grab_focus()
	field.caret_column = 4
	_press(0, KEY_LEFT, true, 0, true)
	_press(0, KEY_LEFT, false, 0, true)
	check_eq(field.get_selected_text(), "a", "Shift and an arrow select in a text field")
	_tap(0, KEY_ESCAPE)
	await _meet()
	await _skip_opening()
	_press_shift(0, true)
	tree.physics_frame.disconnect(relay.poll)
	await _until(func() -> bool: return mains[0].get_node("WaitingSign").visible)
	_press(0, KEY_ESCAPE, true, 0, true)
	_press(0, KEY_ESCAPE, false, 0, true)
	check_eq(_windows(0), ["LeaveWindow"], "Esc")
	await _wait_seconds(MenuWindow.LOCK_SECONDS + 0.1)
	for key: Key in [KEY_DOWN, KEY_ENTER]:
		_press(0, key, true, 0, true)
		_press(0, key, false, 0, true)
	check_eq([_windows(0), mains[0].state], [["MainMenu"], Main.State.MENU], "Down and Enter leave")
	_press_shift(0, false)
	tree.physics_frame.connect(relay.poll)
	await _until(func() -> bool: return mains[1].state == Main.State.MENU)
	await _close()


## Nobody pauses then, and the Shift was released outside.
func test_shift_after_a_time_without_focus() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	_press_shift(0, true)
	await _wait(20)
	mains[0].propagate_notification(FOCUS_OUT)
	mains[0].propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await _until(func() -> bool: return mains[0].simulation.bullets.is_empty())
	check_eq(mains[0].simulation.bullets.size(), 0, "no more shots")
	_press_shift(0, true)
	await _until(func() -> bool: return not mains[0].simulation.bullets.is_empty())
	check(not mains[0].simulation.bullets.is_empty(), "the first press fires")
	_press_shift(0, false)
	await _close()


## Both see it, and it goes by itself.
func test_note_on_a_slow_connection() -> void:
	for delay_msec: int in [0, 170]:
		await _open()
		relay.delay_msec = delay_msec
		await _meet()
		for index: int in 2:
			var notice: Notice = mains[index].get_node("Notice")
			check_eq(notice.visible, delay_msec > 0, "note at %d ms" % delay_msec)
			if delay_msec > 0:
				var text: String = (notice.get_node("Plate/Text") as Label).text
				# The connection is real, so the measured delay is not the same every time.
				var delay: int = (mains[index].get("_friend") as FriendGame).delay
				check(delay >= FriendGame.SLOW_DELAY, "%d ticks" % delay)
				check_eq(text, "Slow connection: tanks react %.1f s late" % (delay / 60.0), "text")
		check_eq((mains[0].get("_friend") as FriendGame).delay, (mains[1].get("_friend") as FriendGame).delay, "the same delay")
		await _close()


## A Russian layout gives other letters, and no key may do what it does elsewhere.
func test_typing_the_code() -> void:
	await _open()
	var audio: GameAudio = mains[1].get_node("Audio")
	var was_muted: bool = audio.is_muted
	_button(1, "WithFriend").pressed.emit()
	_button(1, "FriendMenu/Center/Plate/Items/Join").pressed.emit()
	var field: LineEdit = mains[1].get_node("FriendLobby/FriendJoin/Center/Plate/Items/Code")
	for key: Array in [[KEY_M, "ь"], [KEY_P, "з"], [KEY_R, "к"], [KEY_W, "ц"], [KEY_X, "ч"]]:
		_press(1, key[0], true, (key[1] as String).unicode_at(0))
		_press(1, key[0], false)
	check_eq([field.text, _windows(1), audio.is_muted], ["MPRW", ["FriendJoin"], was_muted], "by the place of the key")
	for count: int in 4:
		_tap(1, KEY_BACKSPACE)
	check_eq(field.text, "", "deleted")
	# A German layout: the letter printed on the key counts, not its place.
	_press(1, KEY_Y, true, "z".unicode_at(0))
	_press(1, KEY_O, true, "o".unicode_at(0))
	_press(1, KEY_SPACE, true, 32)
	_press(1, KEY_7, true, "7".unicode_at(0))
	check_eq(field.text, "Z7", "Latin letters, without O and space")
	(mains[1].get_node("FriendLobby/FriendJoin/Center/Plate/Items/Back") as Button).grab_focus()
	_press(1, KEY_M, true, "m".unicode_at(0))
	check_eq([field.text, audio.is_muted], ["Z7M", was_muted], "also when a button is selected")
	await _close()


func test_typing_a_name() -> void:
	await _open()
	var audio: GameAudio = mains[0].get_node("Audio")
	var was_muted: bool = audio.is_muted
	_button(0, "WithFriend").pressed.emit()
	var field: LineEdit = mains[0].get_node("FriendLobby/FriendMenu/Center/Plate/Items/TankName")
	field.text = ""
	field.grab_focus()
	for key: Array in [[KEY_M, "M"], [KEY_P, "ь"], [KEY_R, "é"], [KEY_W, "<"], [KEY_S, "7"], [KEY_A, " "], [KEY_D, "-"]]:
		_press(0, key[0], true, (key[1] as String).unicode_at(0))
		_press(0, key[0], false)
	await _wait(3)
	check_eq([field.text, audio.is_muted, field.has_focus()], ["Mьé7 -", was_muted, true], "only what is allowed")
	_type(0, "WWWWWWWWWWWWWW")
	await _wait(3)
	check_eq(field.text.length(), 12, "not longer")
	_tap(0, KEY_ESCAPE)
	check_eq(_windows(0), ["MainMenu"], "back")
	check_eq(GameSettings.new(mains[0].settings_path).tank_name, "Mьé7 -wwwwww", "remembered")
	await _close()


## Shoots and turns ten times a second, or clicks where the first button of every window is.
func _go_on_playing(index: int, by_mouse: bool, seconds: float) -> void:
	for count: int in roundi(seconds * 10.0):
		if by_mouse:
			for path: String in ["PauseMenu/Center/Plate/Items/Continue", "FriendLobby/MessageWindow/Center/Plate/Items/MainMenu", "MainMenu/Center/Lines/Plate/Items/OnePlayer"]:
				await _click(index, path)
		else:
			_tap(index, KEY_SPACE)
			_tap(index, KEY_S)
			_tap(index, KEY_ENTER)
		await _wait_seconds(0.1)


func _click(index: int, path: String) -> void:
	var control: Control = mains[index].get_node(path)
	if not control.is_visible_in_tree():
		return
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.pressed = pressed
		screens[index].push_input(event)
	await _wait(1)


func _wait_seconds(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, true).timeout


func tank_place(index: int) -> Vector2i:
	return mains[0].simulation.players[index].spawn


func _tags(index: int) -> Array:
	return mains[index].get_node("Hud/Scores").get_children().map(func(tag: Node) -> Array:
		return [(tag.get_node("Items/Name") as Label).text, (tag.get_node("Items/Number") as Label).text])


func _stage_title(index: int) -> String:
	return (mains[index].get_node("Opening/Center/Plate/Items/Title") as Label).text


## `lengths`: in the settings of both.
func _check_length(lengths: Array, stage_number: int, stage_count: int) -> void:
	for index: int in 2:
		check_eq(_stage_title(index), "Stage %d of %d" % [stage_number, stage_count], "opening %d: %s" % [index, lengths])
		check_eq(GameSettings.new(mains[index].settings_path).game_length, lengths[index], "own setting %d: %s" % [index, lengths])


## `levels`: in the settings of both. Every battle is on the first one.
func _check_level(levels: Array, title: String) -> void:
	title = "%s, %s" % [title, levels]
	for index: int in 2:
		var main: Main = mains[index]
		check_eq((main.get_node("Opening/Center/Plate/Items/Level") as Label).text, "Difficulty: " + Difficulty.TITLES[levels[0]], "opening %d: %s" % [index, title])
		var rules: Balance = main.simulation.get("_balance")
		var behavior: EnemyBehavior = (main.get("_commands") as BattleCommands).get("_behavior")
		check_eq(
			[
				rules.start_lives, rules.enemy_interval, behavior.min_shot_interval, behavior.max_shot_interval, behavior.toward_base_weight,
				behavior.breakable_weight, rules.extra_life_score,
			],
			{Difficulty.Level.EASY: [5, 270, 70, 250, 4, 2, 20000], Difficulty.Level.EXPERT: [2, 60, 20, 70, 8, 4, 40000]}[levels[0]], "values %d: %s" % [index, title]
		)
		check_eq(GameSettings.new(main.settings_path).level, levels[index], "own setting %d: %s" % [index, title])
