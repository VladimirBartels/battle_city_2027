extends "res://tests/support/two_mains.gd"
## The ceremony after the last stage in a game with a friend, in two whole main scenes with a real relay. Every copy has
## its own: nothing that one of them does reaches the other before that one is over.

const FOCUS_OUT: int = Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT


## The two pictures differ in who is "You" and in nothing else.
func test_both_see_themselves_as_you() -> void:
	for case: Array in [
		[[900, 800], [["You win!", "You", "Борис"], ["Anna wins!", "Anna", "You"]]],
		[[800, 900], [["Борис wins!", "Борис", "You"], ["You win!", "You", "Anna"]]],
		[[700, 700], [["Draw!", "You", "Борис"], ["Draw!", "Anna", "You"]]],
	]:
		await _begin(case[0])
		var is_draw: bool = case[0][0] == case[0][1]
		var pictures: Array = [0, 1].map(func(index: int) -> Array:
			var places: Array = ["FirstLeft", "FirstRight"] if is_draw else ["First", "Second"]
			check_eq([_text(index, "Caption"), _text(index, places[0] + "Name"), _text(index, places[1] + "Name")], case[1][index], "signs of copy %d, %s" % [index, case[0]])
			return places.map(func(place: String) -> Array:
				return [_part(index, place).get_child(0).scene_file_path, _text(index, place + "Score")]))
		check_eq(pictures[0], pictures[1], "the same tanks and scores at the same places")
		check_eq(_part(0, "Timeline").get("current_animation"), _part(1, "Timeline").get("current_animation"), "the same ceremony")
		await _close()


func test_skip_and_choice_of_one_wait_for_the_other() -> void:
	for early: int in 2:
		var late: int = 1 - early
		await _begin()
		await _run_until(1.2)
		_tap(early, KEY_SPACE)
		await _wait(30)
		check_eq([_is_running(early), _is_running(late)], [false, true], "skipped only here")
		await _wait_for_buttons(early)
		_tap(early, KEY_ENTER)
		await _wait(FriendGame.PATIENCE_MSEC * 60 / 1000 + 20)
		check_eq([_windows(early), _windows(late)], [["Ceremony"], ["Ceremony"]], "nothing begins")
		check(_is_running(late), "the other one still watches")
		check_eq([_sign(early), _sign(late)], ["Waiting for %s…" % NAMES[late], ""], "a sign only for who waits")
		check(not mains[0].get_node("WaitingSign").visible and not mains[1].get_node("WaitingSign").visible, "not over the buttons")
		await _end_ceremony(late)
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		check_eq([_windows(0), _windows(1)], [["Opening"], ["Opening"]], "then the choice counts for both")
		check_eq(mains[0].battle_seed, mains[1].battle_seed, "the same battle")
		for main: Main in mains:
			check_eq([(main.get_node("View") as Node3D).visible, main.get_node("Ceremony").get("waiting_sign").visible], [true, false], "the battlefield is back")
		await _skip_opening()
		await _wait(100)
		check_eq(_states(), [Main.State.BATTLE, Main.State.BATTLE], "it goes on")
		await _close()


## Both may see their buttons, and one chooses for both as in the outcome window.
func test_play_again_and_again() -> void:
	await _begin()
	for round_number: int in 2:
		for index: int in 2:
			await _end_ceremony(index)
		if round_number == 0:
			_tap(1, KEY_R)
		else:
			(_part(0, "PlayAgain") as Button).pressed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		check_eq(_states(), [Main.State.OPENING, Main.State.OPENING], "a new game for both, round %d" % round_number)
		await _skip_opening()
		await _win()
		check_eq([_is_running(0), _is_running(1)], [true, true], "the next ceremony, round %d" % round_number)
	await _close()


func test_friend_who_has_gone_cuts_nothing_off() -> void:
	for is_lost: bool in [false, true]:
		await _begin()
		await _run_until(1.2)
		if is_lost:
			relay.stop()
		else:
			_tap(0, KEY_ESCAPE)
			await _wait_for_buttons(0)
			(_part(0, "MainMenu") as Button).pressed.emit()
			check_eq(_windows(0), ["MainMenu"], "left at once")
		var game: FriendGame = mains[1].get("_friend")
		await _until(func() -> bool: return game.step == FriendGame.Step.ENDED)
		await _wait(60)
		check_eq([_windows(1), _is_running(1), _sign(1)], [["Ceremony"], true, ""], "the other one goes on, lost: %s" % is_lost)
		_tap(1, KEY_ESCAPE)
		await _until(func() -> bool: return mains[1].state == Main.State.MENU)
		check_eq([_windows(1), _message(1)], [["MessageWindow"], "The connection to Anna is lost." if is_lost else "Anna has left the game."], "told after the skip")
		check((mains[1].get_node("View") as Node3D).visible, "over the battlefield")
		await _close()


func test_goes_on_without_focus() -> void:
	await _begin()
	mains[0].propagate_notification(FOCUS_OUT)
	var before: float = _position(0)
	await _wait(30)
	check(_position(0) > before + 0.4, "the picture")
	for name: String in ["_music", "_fireworks"]:
		check(not (mains[0].get_node("Audio").get(name) as AudioStreamPlayer).stream_paused, name)
	await _close()


## Both copies in the first moments of the ceremony.
func _begin(scores: Array = [900, 800]) -> void:
	await _open([PLAIN])
	await _meet()
	await _skip_opening()
	await _end_at_once(func(main: Main) -> void:
		for index: int in 2:
			main.simulation.players[index].score = scores[index]
		(main.simulation.get("_waiting") as Array).clear())
	check_eq([_windows(0), _windows(1)], [["Ceremony"], ["Ceremony"]], "the ceremony")


func _run_until(seconds: float) -> void:
	while _position(0) < seconds or _position(1) < seconds:
		await _wait(1)


func _wait_for_buttons(index: int) -> void:
	await _until(func() -> bool: return mains[index].get_node("Ceremony").get("can_choose"))


func _is_running(index: int) -> bool:
	return (mains[index].get_node("Ceremony") as Ceremony).is_running


func _position(index: int) -> float:
	return (_part(index, "Timeline") as AnimationPlayer).current_animation_position


## Of waiting, empty without one.
func _sign(index: int) -> String:
	var sign: WaitingSign = (mains[index].get_node("Ceremony") as Ceremony).waiting_sign
	return (sign.get_node("Plate/Text") as Label).text if sign.is_visible_in_tree() else ""


func _text(index: int, name: String) -> String:
	return (_part(index, name) as Label).text


func _part(index: int, name: String) -> Node:
	return mains[index].get_node("Ceremony/Scene/%" + name)
