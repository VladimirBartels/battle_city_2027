extends "res://tests/support/base_test.gd"
## Base of the tests with the whole main scene: real Godot input, simulation, view and windows.

const Main: GDScript = preload("res://game/main.gd")

var main: Main
## Never the settings of the user.
var settings_path: String = OS.get_temp_dir().path_join("battle_city_2027_test_%d.cfg" % OS.get_process_id())


## Starts a battle right away, without its opening, unless `in_menu` is set. The settings are the default ones unless `keep_settings` is set.
## `with_computer`: a game of two.
func _open(
	peaceful: bool = true, in_menu: bool = false, keep_settings: bool = false, with_computer: bool = false
) -> void:
	if not keep_settings:
		_remove_settings()
	var packed: PackedScene = load("res://game/main.tscn")
	main = packed.instantiate()
	main.settings_path = settings_path
	main.exit_delay_msec = 0
	# Whatever the project settings say, no test may reach a relay on the internet. Nobody listens here.
	main.relay_address = "ws://127.0.0.1:1"
	# The seed is new every time, so enemies would make these tests random.
	main.balance = main.balance.duplicate()
	# A fallen base is a defeat at once.
	main.balance.base_lives = 1
	main.balance.victory_delay = 0
	if peaceful:
		main.balance.enemy_limit = 0
		main.balance.enemy_limit_per_ally = 0
	tree.root.add_child(main)
	if not in_menu:
		(main.get_node("MainMenu/Center/Lines/Plate/Items/" + ("WithComputer" if with_computer else "OnePlayer")) as Button).pressed.emit()
		_skip_opening()
	await tree.physics_frame


## The main menu accepts clicks at once.
func _accept_clicks() -> void:
	main.set("_no_clicks_until_msec", 0)


## The battle begins at once.
func _skip_opening() -> void:
	check_eq(main.state, Main.State.OPENING, "an opening to skip")
	main.call("_enter", Main.State.BATTLE)


## The last enemy is gone in the next tick.
func _win() -> void:
	(main.simulation.get("_waiting") as Array).clear()
	main.simulation.tanks = main.simulation.tanks.filter(func(tank: Tank) -> bool: return tank.team == Tank.Team.PLAYER)


## Of a ceremony that has just begun: its last picture is there and the buttons work.
func _end_ceremony() -> void:
	(main.get_node("Ceremony/Scene/%Timeline") as AnimationPlayer).advance(10.0)
	await _wait_for_input()
	await tree.create_timer(Ceremony.BUTTON_LOCK_SECONDS, true, false, true).timeout
	check((main.get_node("Ceremony") as Ceremony).can_choose, "the ceremony is over")


## After the question of a `ConfirmButton`, until it accepts a press.
func _wait_for_lock() -> void:
	await tree.create_timer(ConfirmButton.LOCK_MSEC / 1000.0 + 0.05, true, false, true).timeout


func _close(keep_settings: bool = false) -> void:
	main.queue_free()
	# The scene waits a moment when it goes. The ticks missed meanwhile follow in the next frame, before any input.
	for frame: int in 3:
		await tree.process_frame
	if not keep_settings:
		_remove_settings()


func _remove_settings() -> void:
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)


func _wait_ticks(count: int) -> void:
	for tick: int in count:
		await tree.physics_frame


## Input arrives once per frame, and on a busy computer several ticks fit into one frame.
func _wait_for_input() -> void:
	for frame: int in 2:
		await tree.process_frame
	await _wait_ticks(2)


func _press(key: Key, pressed: bool = true, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	# Built-in actions compare the character. With a Russian layout only letters have another one.
	event.keycode = KEY_UNKNOWN if key >= KEY_A and key <= KEY_Z else key
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_press(key)
	_press(key, false)
	await _wait_for_input()


func _mouse(control: Control, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = _center(control)
	event.global_position = event.position
	event.pressed = pressed
	Input.parse_input_event(event)
	await _wait_for_input()


func _touch(control: Control, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = _center(control)
	event.pressed = pressed
	Input.parse_input_event(event)
	await _wait_for_input()


func _move(control: Control) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = _center(control)
	event.global_position = event.position
	Input.parse_input_event(event)
	await _wait_for_input()


## In pixels of the window.
func _center(control: Control) -> Vector2:
	return tree.root.get_final_transform() * control.get_global_rect().get_center()


func _click(control: Control) -> void:
	await _move(control)
	await _mouse(control, true)
	await _mouse(control, false)


## Name of the selected item, empty without one.
func _selected() -> String:
	var control: Control = tree.root.gui_get_focus_owner()
	if control == null:
		return ""
	return String(control.name) if control is Button else String(control.get_parent().name)


## Which models are left in the enemy reserve.
func _reserve_models() -> Array:
	var reserve: EnemyReserve = (main.get_node("View") as GameView).get("_reserve")
	return range(Stage.ENEMY_COUNT).filter(reserve.has)


## Numbers in the score tags above the field.
func _scores() -> Array:
	return main.get_node("Hud/Scores").get_children().map(func(tag: Node) -> String: return (tag.get_node("Items/Number") as Label).text)


## Names in the score tags, empty where none is shown.
func _tag_names() -> Array:
	return main.get_node("Hud/Scores").get_children().map(func(tag: Node) -> String:
		var label: Label = tag.get_node("Items/Name")
		return label.text if label.visible else "")


func _windows() -> Array[String]:
	var result: Array[String] = []
	for name: String in ["MainMenu", "SettingsWindow", "ControlsWindow", "FriendLobby", "PauseMenu", "Outcome", "Ceremony", "Opening"]:
		if (main.get_node(name) as Control).visible:
			result.append(name)
	return result
