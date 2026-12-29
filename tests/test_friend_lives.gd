extends "res://tests/support/two_mains.gd"
## Taking a life and a lost base in two whole main scenes with a real relay.


func test_taking_a_life_over_the_net() -> void:
	for peaceful: bool in [true, false]:
		for out: int in 2:
			await _open([PLAIN, PLAIN], peaceful)
			await _meet()
			await _skip_opening()
			await _at_once(func(main: Main) -> void: _destroy_last(main, out))
			_check_lives(peaceful, _both(out, 0, 3), "out")
			_tap(out, KEY_SPACE)
			await _wait(40)
			_check_lives(peaceful, _both(out, 0, 3), "too early")
			_press(out, KEY_SPACE)
			await _until(func() -> bool: return mains.all(func(main: Main) -> bool: return main.simulation.can_take_life(out)))
			await _wait(40)
			_check_lives(peaceful, _both(out, 0, 3), "held since before")
			if peaceful:
				check_eq([_hint(out), _hint(1 - out)], ["Fire to take a life", ""], "the hint only for who is out, on the own side")
			_press(out, KEY_SPACE, false)
			await _wait(20)
			_tap(1 - out, KEY_SPACE)
			await _wait(40)
			_check_lives(peaceful, _both(out, 0, 3), "the other one's key takes nothing")
			# Whoever is alone at a computer has the keys of both players.
			_tap(out, [KEY_SPACE, KEY_SLASH][out])
			await _wait(40)
			_check_lives(peaceful, _both(out, 1, 2), "taken on both")
			await _wait(200)
			for main: Main in mains:
				check(main.simulation.players[out].tank != null or not peaceful, "a tank again")
			await _same_battle("peaceful %s, out %d" % [peaceful, out])
			await _close()


## Nothing of "2 players" stays: everybody has one tank and is "You".
func test_after_a_game_of_two_at_one_computer() -> void:
	for out: int in 2:
		await _open([PLAIN])
		for index: int in 2:
			_button(index, "TwoPlayers").pressed.emit()
		await _skip_opening()
		for main: Main in mains:
			check_eq(main.simulation.players.size(), 2, "a game of two")
			main.call("_leave_game")
		await _meet()
		for index: int in 2:
			var tags: Array = mains[index].get_node("Hud/Scores").get_children()
			check_eq(tags.map(func(tag: Node) -> String: return (tag.get_node("Items/Name") as Label).text), NAMES, "names beside the scores")
			check_eq((mains[index].get_node("Hud") as Hud).own_indices, [index] as Array[int], "one player here")
		await _skip_opening()
		await _at_once(func(main: Main) -> void: _destroy_last(main, out))
		await _wait(5)
		check_eq([_hint(out), _hint(1 - out)], ["Take a life in 5", ""], "one sign on the own side")
		await _at_once(func(main: Main) -> void:
			main.simulation.players[0].score = 900
			(main.simulation.get("_waiting") as Array).clear())
		await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
		var signs: Array = mains.map(func(main: Main) -> Array:
			return ["Caption", "FirstName", "SecondName"].map(func(name: String) -> String: return (main.get_node("Ceremony/Scene/%" + name) as Label).text))
		check_eq(signs, [["You win!", "You", NAMES[1]], [NAMES[0] + " wins!", NAMES[0], "You"]], "ceremony")
		await _close()


func test_lost_base_over_the_net() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	# Anna is out at the victory, Boris has points and stars.
	await _at_once(func(main: Main) -> void:
		_destroy_last(main, 0)
		main.simulation.players[1].score = 1200
		main.simulation.players[1].lives = 4
		main.simulation.players[1].tank.stars = 2
		(main.simulation.get("_waiting") as Array).clear())
	await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
	_button(0, "Outcome/Center/Plate/Items/NextStage").pressed.emit()
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	# First the base is hit, then both are out.
	for left: int in [2, 1]:
		var players: Array = [[1, 0, 0], [4, 1200, 2]] if left == 2 else [[3, 0, 0], [3, 1200, 0]]
		for main: Main in mains:
			check_eq(_progress(main), players + [left + 1], "at the start")
		await _skip_opening()
		await _at_once(func(main: Main) -> void:
			main.simulation.players[0].score = 30000
			_destroy_last(main, 1)
			if left == 2:
				main.simulation.field.base_alive = false
			else:
				_destroy_last(main, 0))
		await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
		for main: Main in mains:
			check_eq([main.simulation.state, main.simulation.are_all_out()], [Simulation.State.BASE_LOST, left == 1], "base lost")
		_tap(0, KEY_R)
		await _wait(20)
		check_eq(_states(), [Main.State.OUTCOME, Main.State.OUTCOME], "R does nothing")
		for index: int in 2:
			if left == 2 or index == 0:
				_button(index, "Outcome/Center/Plate/Items/StageAgain").pressed.emit()
		await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
		check_eq(mains.map(func(main: Main) -> int: return main.get("_stage_index")), [1, 1], "same stage")
		check_eq(mains[0].battle_seed, mains[1].battle_seed, "same seed")
	await _skip_opening()
	for main: Main in mains:
		check_eq(_progress(main), [[3, 0, 0], [3, 1200, 0], 1], "fresh tanks again")
	await _same_battle("after two lost bases")
	await _at_once(func(main: Main) -> void: main.simulation.field.base_alive = false)
	await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
	check_eq(mains[0].simulation.state, Simulation.State.GAME_OVER, "the last life")
	_tap(1, KEY_R)
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])
	for main: Main in mains:
		check_eq([_progress(main), main.get("_stage_index")], [[[3, 0, 0], [3, 0, 0], 3], 0], "new game")
	await _close()


func test_again_and_leaving_at_once() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	await _at_once(func(main: Main) -> void: main.simulation.field.base_alive = false)
	await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
	_button(0, "Outcome/Center/Plate/Items/StageAgain").pressed.emit()
	(mains[1].get_node("Outcome/Center/Plate/Items/MainMenu") as ConfirmButton).confirmed.emit()
	await _until(func() -> bool: return _states() == [Main.State.MENU, Main.State.MENU])
	check_eq([_states(), _windows(0), _message(0)], [[Main.State.MENU, Main.State.MENU], ["MessageWindow"], "Борис has left the game."], "told")
	await _close()


func test_pause_after_the_last_enemy() -> void:
	await _open([PLAIN, PLAIN])
	for main: Main in mains:
		main.balance.victory_delay = 240
	await _meet()
	await _skip_opening()
	await _at_once(func(main: Main) -> void: (main.simulation.get("_waiting") as Array).clear())
	await _wait(60)
	_tap(1, KEY_P)
	await _until(func() -> bool: return _states() == [Main.State.PAUSE, Main.State.PAUSE])
	var left: Array = mains.map(func(main: Main) -> int: return main.simulation.get("_victory_left"))
	await _wait(300)
	check_eq(mains.map(func(main: Main) -> int: return main.simulation.get("_victory_left")), left, "stands still")
	check(left[0] == left[1] and left[0] > 0, "same: %s" % [left])
	_tap(1, KEY_P)
	await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])
	check_eq(mains[1].simulation.state, Simulation.State.WON, "won")
	await _close()


func test_hash_sees_the_new_state() -> void:
	await _open()
	await _meet()
	await _skip_opening()
	var battle: Simulation = mains[0].simulation
	var before: int = battle.state_numbers().size()
	var numbers: PackedInt64Array = battle.state_numbers()
	battle.players[1].holds_fire = not battle.players[1].holds_fire
	check(numbers != battle.state_numbers(), "holds_fire")
	numbers = battle.state_numbers()
	battle.set("_victory_left", 7)
	check(numbers != battle.state_numbers(), "_victory_left")
	numbers = battle.state_numbers()
	battle.base_lives = 1
	check(numbers != battle.state_numbers() and before == numbers.size(), "base_lives")
	await _until(func() -> bool: return _states() == [Main.State.MENU, Main.State.MENU])
	check_eq(_states(), [Main.State.MENU, Main.State.MENU], "a difference ends the game")
	await _close()


func _destroy_last(main: Main, index: int) -> void:
	var player: Player = main.simulation.players[index]
	player.lives = 1
	if player.tank != null:
		main.simulation.call("_destroy", player.tank)


# Enemies may shoot whoever stands around, so with them only the two copies are compared.
func _check_lives(peaceful: bool, expected: Array, title: String) -> void:
	check_eq(_lives()[0], _lives()[1], title + ", the same on both")
	if peaceful:
		check_eq(_lives(), expected, title)


func _lives() -> Array:
	return mains.map(func(main: Main) -> Array: return main.simulation.players.map(func(player: Player) -> int: return player.lives))


func _both(out: int, own: int, other: int) -> Array:
	var one: Array = [own, other] if out == 0 else [other, own]
	return [one, one]


# On the screen of this player: the sign on the own side. There is never one on the other.
func _hint(index: int) -> String:
	check(not (mains[index].get_node("Hud/Hint%d" % (2 - index)) as Label).is_visible_in_tree(), "nothing on the side of the other one")
	var hint: Label = mains[index].get_node("Hud/Hint%d" % (index + 1))
	return hint.text if hint.is_visible_in_tree() else ""


func _progress(main: Main) -> Array:
	var result: Array = main.simulation.players.map(func(player: Player) -> Array: return [player.lives, player.score, player.tank.stars])
	result.append(main.simulation.base_lives)
	return result


# Checks were exchanged for some seconds without a difference.
func _same_battle(title: String) -> void:
	var tick: int = _games()[0].get("_tick")
	await _wait(200)
	check(_games()[0] != null and _games()[1] != null, title + ": nobody was thrown out")
	if _games()[0] != null:
		check_eq(mains[0].simulation.state, mains[1].simulation.state, title + ": the same state")
		if mains[0].simulation.state == Simulation.State.PLAYING:
			check(_games()[0].get("_tick") >= tick + 100, title + ": it goes on")
			check((_games()[0].get("_own_checks") as Dictionary).size() > 0, title + ": compared")
		else:
			check_eq(_games()[0].get("_own_end"), _games()[1].get("_own_end"), title + ": the same end")


func _games() -> Array:
	return mains.map(func(main: Main) -> FriendGame: return main.get("_friend"))


# In the same tick of the battle on both sides.
func _at_once(change: Callable) -> void:
	var end: int = maxi(_games()[0].get("_tick"), _games()[1].get("_tick")) + 3
	var is_done: Array[bool] = [false, false]
	while is_done.has(false):
		for index: int in 2:
			if not is_done[index] and _games()[index].get("_tick") >= end:
				check_eq(_games()[index].get("_tick"), end, "the same tick")
				change.call(mains[index])
				is_done[index] = true
		await _wait(1)
