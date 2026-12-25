extends Node3D
## Connects command sources, the simulation, the view, the sound and the windows.

enum State { MENU, OPENING, BATTLE, PAUSE, OUTCOME }

const PAUSE_KEYS: Array[Key] = [KEY_ESCAPE, KEY_P]
const NEW_GAME_KEY: Key = KEY_R
const MUTE_KEY: Key = KEY_M
## Menus are used with the same keys as the tank. Added to the arrows by physical position, like in `KeyboardSource`.
const MENU_KEYS: Dictionary[StringName, Key] = {
	&"ui_up": KEY_W, &"ui_left": KEY_A, &"ui_down": KEY_S, &"ui_right": KEY_D,
}
## A click that brings the window back must not press what happens to be under it.
const FOCUS_CLICK_MSEC: int = 200
## An extra click on "Main menu" must not press what lies under it in the main menu.
const MENU_CLICK_MSEC: int = 500
## Enough for the audio thread to let go of stopped sounds.
const EXIT_DELAY_MSEC: int = 100
## How long the name of a stage is shown before its battle.
const OPENING_SECONDS: float = 2.0

@export var campaign: Campaign
@export var balance: Balance
## Tests put their own file here.
@export var settings_path: String = GameSettings.DEFAULT_PATH

var state: State = State.MENU
## In the menu the first battlefield without tanks, which never ticks.
var simulation: Simulation
## New for every battle. The same seed and input give the same battle.
var battle_seed: int

## All stages of the campaign, loaded at the start.
var _stages: Array[Stage] = []
## Of the battle in progress, in `_stages`.
var _stage_index: int = 0
## Ticks until the battle begins.
var _opening_left: int = 0
var _has_focus: bool = true
var _settings: GameSettings
var _keyboard: KeyboardSource = KeyboardSource.new()
## Chosen in the main menu and kept for every new game until the next choice there.
var _with_computer: bool = false
var _commands: BattleCommands
## Keys pressed since the last change of the state. Others that are still held must not move the selection.
var _fresh_keys: Dictionary[Key, bool] = {}
## Until this time of the computer the pointer presses nothing.
var _no_clicks_until_msec: int = 0

@onready var _view: GameView = $View
@onready var _audio: GameAudio = $Audio
@onready var _hud: Hud = $Hud
@onready var _main_menu: MainMenu = $MainMenu
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _outcome: Outcome = $Outcome
@onready var _opening: Opening = $Opening
@onready var _notice: Notice = $Notice


func _ready() -> void:
	WindowLayout.apply(get_window())
	_add_menu_keys()
	_settings = GameSettings.new(settings_path)
	_settings.changed.connect(_apply_volumes)
	_apply_volumes()
	if not _load_stages():
		set_physics_process(false)
		return
	_main_menu.play_chosen.connect(_start_chosen_game)
	_main_menu.quit_chosen.connect(get_tree().quit)
	_hud.pause_chosen.connect(_pause)
	_pause_menu.continue_chosen.connect(_resume)
	_pause_menu.new_game_chosen.connect(_start_game)
	_pause_menu.main_menu_chosen.connect(_show_menu)
	_outcome.next_stage_chosen.connect(_start_next_stage)
	_outcome.play_again_chosen.connect(_start_game)
	_outcome.main_menu_chosen.connect(_show_menu)
	_show_menu()


# This scene goes only when the game ends. Godot reports sounds that still play at that moment as leaks.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_audio.stop()
	OS.delay_msec(EXIT_DELAY_MSEC)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_has_focus = false
		_update_clock()
		if state == State.BATTLE:
			_pause()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true
		_update_clock()
		_ignore_clicks(FOCUS_CLICK_MSEC)


# Before the windows see it. Buttons react to a touch itself, sliders to the mouse button Godot makes from it.
# Without its press a later release does nothing.
func _input(event: InputEvent) -> void:
	var is_click: bool = event is InputEventMouseButton or event is InputEventScreenTouch
	if is_click and event.is_pressed() and Time.get_ticks_msec() < _no_clicks_until_msec:
		get_viewport().set_input_as_handled()
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null:
		return
	var key: Key = key_event.physical_keycode
	if not key_event.pressed:
		_fresh_keys.erase(key)
	elif not key_event.echo:
		_fresh_keys[key] = true
	elif not _fresh_keys.has(key):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.BATTLE:
		_keyboard.handle_event(event)
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode
	if key == MUTE_KEY:
		_audio.is_muted = not _audio.is_muted
		_notice.show_text("Sound off" if _audio.is_muted else "Sound on")
	elif key == NEW_GAME_KEY and state == State.OUTCOME and not _has_next_stage():
		_start_game()
	elif PAUSE_KEYS.has(key):
		if state == State.BATTLE:
			_pause()
		elif state == State.PAUSE:
			_resume()


# After the outcome the ticks go on for the effects and the music that are still due.
func _physics_process(_delta: float) -> void:
	if state == State.OPENING and _has_focus:
		_opening_left -= 1
		if _opening_left <= 0:
			_enter(State.BATTLE)
		return
	if state != State.BATTLE and state != State.OUTCOME:
		return
	simulation.tick(_commands.next_commands())
	_view.refresh()
	_audio.refresh()
	_hud.refresh(simulation)
	if state == State.BATTLE and simulation.state != Simulation.State.PLAYING:
		_enter(State.OUTCOME)
		_outcome.open(simulation, _stage_index + 1, _has_next_stage())


func _show_menu() -> void:
	_enter(State.MENU)
	# Without players there are no tanks, and without ticks no enemies.
	simulation = Simulation.new(_stages[0], balance, RandomNumberGenerator.new(), 0)
	_view.show_simulation(simulation)
	_audio.show_menu()
	_hud.refresh(simulation)
	_main_menu.open(_settings)
	_ignore_clicks(MENU_CLICK_MSEC)


func _start_chosen_game(with_computer: bool) -> void:
	_with_computer = with_computer
	_start_game()


# With the same players as before.
func _start_game() -> void:
	_open_stage(0, [])


func _start_next_stage() -> void:
	_open_stage(_stage_index + 1, simulation.progress())


# The new battle is complete, but its ticks begin only after the opening.
func _open_stage(index: int, carried: Array[PlayerProgress]) -> void:
	_stage_index = index
	_opening_left = roundi(OPENING_SECONDS * Engine.physics_ticks_per_second)
	_enter(State.OPENING)
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.randomize()
	battle_seed = generator.seed
	var bonus_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	bonus_generator.seed = battle_seed + 1
	simulation = Simulation.new(_stages[index], balance, bonus_generator, 2 if _with_computer else 1, carried)
	_commands = BattleCommands.new(simulation, _make_sources(), balance.enemy_behavior, generator)
	_view.show_simulation(simulation)
	var sound_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	sound_generator.seed = battle_seed + 2
	_audio.show_simulation(simulation, sound_generator, _is_last_stage())
	_hud.refresh(simulation)
	_opening.open(index + 1)


# One per player, in the order of `Simulation.players`. Nothing else knows who plays.
func _make_sources() -> Array[CommandSource]:
	var sources: Array[CommandSource] = [_keyboard]
	if _with_computer:
		var generator: RandomNumberGenerator = RandomNumberGenerator.new()
		generator.seed = battle_seed + 3
		sources.append(PartnerSource.new(simulation, 1, balance.partner_behavior, generator))
	return sources


# After a victory, unless it was the last stage.
func _has_next_stage() -> bool:
	return simulation.state == Simulation.State.WON and not _is_last_stage()


func _is_last_stage() -> bool:
	return _stage_index + 1 == _stages.size()


func _pause() -> void:
	_enter(State.PAUSE)
	_audio.pause()
	_pause_menu.open(_settings, _stage_index + 1)


func _resume() -> void:
	_enter(State.BATTLE)
	_audio.resume()


# Closes all windows. Keys held at this moment count for nothing until they are pressed again.
func _enter(new_state: State) -> void:
	state = new_state
	_keyboard.release_all()
	_fresh_keys.clear()
	_no_clicks_until_msec = 0
	_update_clock()
	_hud.visible = state != State.MENU
	_hud.can_pause = state == State.BATTLE
	for window: Control in [_main_menu, _pause_menu, _outcome, _opening]:
		window.hide()


# Stops animations and the `TIME` of shaders. Ticks do not depend on it, `_physics_process` skips them.
func _update_clock() -> void:
	var is_waiting: bool = state == State.PAUSE or (state == State.OPENING and not _has_focus)
	Engine.time_scale = 0.0 if is_waiting else 1.0


# All at once, so that a broken stage is found before the game and not in the middle of it.
func _load_stages() -> bool:
	var loader: StageLoader = StageLoader.new()
	for path: String in campaign.stage_paths:
		var stage: Stage = loader.load_stage(path)
		if stage == null:
			push_error("Stage %s rejected: %s" % [path, "; ".join(loader.problems)])
			return false
		_stages.append(stage)
	if _stages.is_empty():
		push_error("The campaign has no stages")
	return not _stages.is_empty()


func _ignore_clicks(msec: int) -> void:
	_no_clicks_until_msec = maxi(_no_clicks_until_msec, Time.get_ticks_msec() + msec)


func _apply_volumes() -> void:
	_audio.set_volumes(_settings.sounds, _settings.music)


# The arrows, Enter and Space are there by default.
func _add_menu_keys() -> void:
	for action: StringName in MENU_KEYS:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = MENU_KEYS[action]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
