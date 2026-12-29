extends "res://tests/support/base_test.gd"
## Base of the tests with two whole main scenes that play together through the local relay, each in a screen of its own.

const Main: GDScript = preload("res://game/main.gd")
const RelayServer: GDScript = preload("res://tools/relay/relay_server.gd")
const PLAIN: String = "res://tests/data/stage_plain.tres"
const NAMES: Array[String] = ["Anna", "Борис"]

var relay: RelayServer
var mains: Array[Main] = []
var screens: Array[SubViewport] = []


## Two copies in the main menu. Without enemies unless `peaceful` is false.
func _open(stage_paths: Array[String] = [PLAIN, PLAIN], peaceful: bool = true) -> void:
	relay = RelayServer.new()
	relay.clock = GameClock.msec
	check_eq(relay.start(0), OK, "the relay listens")
	tree.physics_frame.connect(relay.poll)
	for index: int in 2:
		var main: Main = (load("res://game/main.tscn") as PackedScene).instantiate()
		main.settings_path = OS.get_temp_dir().path_join("battle_city_2027_friend_%d_%d.cfg" % [OS.get_process_id(), index])
		main.exit_delay_msec = 0
		main.relay_address = "ws://127.0.0.1:%d" % relay.port()
		main.campaign = Campaign.new()
		main.campaign.stage_paths = stage_paths
		main.balance = main.balance.duplicate()
		main.balance.victory_delay = 0
		if peaceful:
			main.balance.enemy_limit = 0
			main.balance.enemy_limit_per_ally = 0
		var settings: GameSettings = GameSettings.new(main.settings_path)
		settings.tank_name = NAMES[index]
		var screen: SubViewport = SubViewport.new()
		screen.size = Vector2i(1280, 800)
		tree.root.add_child(screen)
		screen.add_child(main)
		screens.append(screen)
		mains.append(main)
	await _wait(2)


func _close() -> void:
	for index: int in mains.size():
		var path: String = mains[index].settings_path
		screens[index].queue_free()
		await tree.process_frame
		DirAccess.remove_absolute(path)
	mains.clear()
	screens.clear()
	await _wait(5)
	tree.physics_frame.disconnect(relay.poll)
	relay.stop()


## Up to the opening of the first stage.
func _meet() -> void:
	_button(0, "WithFriend").pressed.emit()
	_button(0, "Create").pressed.emit()
	await _until(func() -> bool: return not _code().is_empty())
	_button(1, "WithFriend").pressed.emit()
	_button(1, "FriendMenu/Center/Plate/Items/Join").pressed.emit()
	_type(1, _code())
	_tap(1, KEY_ENTER)
	await _until(func() -> bool: return _states() == [Main.State.OPENING, Main.State.OPENING])


## Into the battle.
func _skip_opening() -> void:
	for main: Main in mains:
		main.set("_opening_left", 1)
	await _until(func() -> bool: return _states() == [Main.State.BATTLE, Main.State.BATTLE])
	await _wait(10)


## The code on the first screen, empty before it is there.
func _code() -> String:
	var text: String = (mains[0].get_node("FriendLobby/FriendCode/Center/Plate/Items/Code") as Label).text
	return text if RoomCode.is_complete(text) else ""


func _states() -> Array:
	return mains.map(func(main: Main) -> int: return main.state)


## The names of the windows on a screen.
func _windows(index: int) -> Array:
	var result: Array = []
	for path: String in [
		"MainMenu", "SettingsWindow", "ControlsWindow", "PauseMenu", "Outcome", "Ceremony", "Opening", "LeaveWindow", "FriendLobby/FriendMenu", "FriendLobby/FriendCode",
		"FriendLobby/FriendJoin", "FriendLobby/MessageWindow",
	]:
		if (mains[index].get_node(path) as Control).is_visible_in_tree():
			result.append(path.get_file())
	return result


func _message(index: int) -> String:
	return (mains[index].get_node("FriendLobby/MessageWindow/Center/Plate/Items/Text") as Label).text


## By its name or, if that is not enough, by its path.
func _button(index: int, name: String) -> Button:
	for path: String in ["", "FriendLobby/", "FriendLobby/FriendMenu/Center/Plate/Items/", "MainMenu/Center/Lines/Plate/Items/"]:
		if mains[index].has_node(path + name):
			return mains[index].get_node(path + name)
	return null


## Both screens are in one window, and Godot keeps only one selection per window. On two computers each has its own, so
## the screen that gets a key takes its selection back.
func _press(
	index: int, key: Key, pressed: bool = true, unicode: int = 0, with_shift: bool = false
) -> void:
	if pressed and screens[index].gui_get_focus_owner() == null:
		for window: MenuWindow in mains[index].find_children("*", "MenuWindow", true, false):
			if window.is_visible_in_tree() and window.get("_selected_at_first") != null:
				(window.get("_selected_at_first") as Control).grab_focus()
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.unicode = unicode
	event.shift_pressed = with_shift
	screens[index].push_input(event)


## The right one.
func _press_shift(index: int, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_SHIFT
	event.keycode = KEY_SHIFT
	event.location = KEY_LOCATION_RIGHT
	event.pressed = pressed
	screens[index].push_input(event)


func _tap(index: int, key: Key) -> void:
	_press(index, key)
	_press(index, key, false)


func _type(index: int, text: String) -> void:
	for symbol: String in text:
		_press(index, symbol.unicode_at(0) as Key, true, symbol.to_lower().unicode_at(0))
		_press(index, symbol.unicode_at(0) as Key, false)


func _wait(ticks: int) -> void:
	for tick: int in ticks:
		await tree.physics_frame


## The connections are real and need real time, while the ticks may be faster.
func _until(is_done: Callable) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while not is_done.call() and Time.get_ticks_msec() < deadline:
		await _wait(1)


func _win() -> void:
	await _end_at_once(func(main: Main) -> void: (main.simulation.get("_waiting") as Array).clear())


## In the same tick of the battle on both sides: the last enemies are gone before the next one arrives, for example.
func _end_at_once(change: Callable) -> void:
	var games: Array = mains.map(func(main: Main) -> FriendGame: return main.get("_friend"))
	var end: int = maxi(games[0].get("_tick"), games[1].get("_tick")) + 3
	var is_done: Array[bool] = [false, false]
	while is_done.has(false):
		for index: int in 2:
			if not is_done[index] and games[index].get("_tick") >= end:
				check_eq(games[index].get("_tick"), end, "the tick of the victory")
				change.call(mains[index])
				is_done[index] = true
		await _wait(1)
	await _until(func() -> bool: return _states() == [Main.State.OUTCOME, Main.State.OUTCOME])


## Of a ceremony that has just begun: its last picture is there and the buttons work, or the choice of the friend has
## already begun the next game.
func _end_ceremony(index: int) -> void:
	(mains[index].get_node("Ceremony/Scene/%Timeline") as AnimationPlayer).advance(10.0)
	await _wait(3)
	await tree.create_timer(Ceremony.BUTTON_LOCK_SECONDS, true, false, true).timeout
	check(not (mains[index].get_node("Ceremony") as Ceremony).is_running, "the ceremony is over")
