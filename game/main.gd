extends Node3D
## Connects command sources, the simulation, the view, the sound and the windows.

enum State { MENU, BATTLE, PAUSE, OUTCOME }

const PAUSE_KEYS: Array[Key] = [KEY_ESCAPE, KEY_P]
const RESTART_KEY: Key = KEY_R
const MUTE_KEY: Key = KEY_M
## Menus are used with the same keys as the tank. Added to the arrows by physical position, like in `KeyboardSource`.
const MENU_KEYS: Dictionary[StringName, Key] = {
	&"ui_up": KEY_W, &"ui_left": KEY_A, &"ui_down": KEY_S, &"ui_right": KEY_D,
}
## A click that brings the window back must not press what happens to be under it.
const FOCUS_CLICK_MSEC: int = 200
## Enough for the audio thread to let go of stopped sounds.
const EXIT_DELAY_MSEC: int = 100

@export_file("*.tres") var stage_path: String
@export var balance: Balance
## Tests put their own file here.
@export var settings_path: String = GameSettings.DEFAULT_PATH

var state: State = State.MENU
## In the menu a battlefield without tanks that never ticks.
var simulation: Simulation
## New for every battle. The same seed and input give the same battle.
var battle_seed: int

var _stage: Stage
var _settings: GameSettings
var _keyboard: KeyboardSource = KeyboardSource.new()
## One source per player, in spawn point order.
var _sources: Array[CommandSource] = [_keyboard]
var _commands: BattleCommands
## Keys pressed since the last change of the state. Others that are still held must not move the selection.
var _fresh_keys: Dictionary[Key, bool] = {}
var _focus_msec: int = -FOCUS_CLICK_MSEC

@onready var _view: GameView = $View
@onready var _audio: GameAudio = $Audio
@onready var _hud: Hud = $Hud
@onready var _main_menu: MainMenu = $MainMenu
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _outcome: Outcome = $Outcome
@onready var _notice: Notice = $Notice


func _ready() -> void:
	WindowLayout.apply(get_window())
	_add_menu_keys()
	_settings = GameSettings.new(settings_path)
	_settings.changed.connect(_apply_volumes)
	_apply_volumes()
	var loader: StageLoader = StageLoader.new()
	_stage = loader.load_stage(stage_path)
	if _stage == null:
		push_error("Stage %s rejected: %s" % [stage_path, "; ".join(loader.problems)])
		set_physics_process(false)
		return
	_main_menu.play_chosen.connect(_start)
	_main_menu.quit_chosen.connect(get_tree().quit)
	_hud.pause_chosen.connect(_pause)
	_pause_menu.continue_chosen.connect(_resume)
	_pause_menu.restart_chosen.connect(_start)
	_pause_menu.main_menu_chosen.connect(_show_menu)
	_outcome.play_again_chosen.connect(_start)
	_outcome.main_menu_chosen.connect(_show_menu)
	_show_menu()


# This scene goes only when the game ends. Godot reports sounds that still play at that moment as leaks.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_audio.stop()
	OS.delay_msec(EXIT_DELAY_MSEC)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.BATTLE:
			_pause()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_msec = Time.get_ticks_msec()


# Before the windows see it.
func _input(event: InputEvent) -> void:
	var button_event: InputEventMouseButton = event as InputEventMouseButton
	if button_event != null and button_event.pressed and Time.get_ticks_msec() - _focus_msec < FOCUS_CLICK_MSEC:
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
	elif key == RESTART_KEY and (state == State.BATTLE or state == State.OUTCOME):
		_start()
	elif PAUSE_KEYS.has(key):
		if state == State.BATTLE:
			_pause()
		elif state == State.PAUSE:
			_resume()


# After the outcome the ticks go on for the effects and the music that are still due.
func _physics_process(_delta: float) -> void:
	if state != State.BATTLE and state != State.OUTCOME:
		return
	simulation.tick(_commands.next_commands())
	_view.refresh()
	_audio.refresh()
	_hud.refresh(simulation)
	if state == State.BATTLE and simulation.state != Simulation.State.PLAYING:
		_enter(State.OUTCOME)
		_outcome.open(simulation)


func _show_menu() -> void:
	_enter(State.MENU)
	# Without players there are no tanks, and without ticks no enemies.
	simulation = Simulation.new(_stage, balance, RandomNumberGenerator.new(), 0)
	_view.show_simulation(simulation)
	_audio.show_menu()
	_hud.refresh(simulation)
	_main_menu.open(_settings)


func _start() -> void:
	_enter(State.BATTLE)
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.randomize()
	battle_seed = generator.seed
	var bonus_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	bonus_generator.seed = battle_seed + 1
	simulation = Simulation.new(_stage, balance, bonus_generator, _sources.size())
	_commands = BattleCommands.new(simulation, _sources, balance.enemy_behavior, generator)
	_view.show_simulation(simulation)
	var sound_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	sound_generator.seed = battle_seed + 2
	_audio.show_simulation(simulation, sound_generator)
	_hud.refresh(simulation)


func _pause() -> void:
	_enter(State.PAUSE)
	_audio.pause()
	_pause_menu.open(_settings)


func _resume() -> void:
	_enter(State.BATTLE)
	_audio.resume()


# Closes all windows. Keys held at this moment count for nothing until they are pressed again.
func _enter(new_state: State) -> void:
	state = new_state
	_keyboard.release_all()
	_fresh_keys.clear()
	# Stops animations and the `TIME` of shaders. Ticks do not depend on it, `_physics_process` skips them.
	Engine.time_scale = 0.0 if state == State.PAUSE else 1.0
	_hud.visible = state != State.MENU
	_hud.can_pause = state == State.BATTLE
	for window: Control in [_main_menu, _pause_menu, _outcome]:
		window.hide()


func _apply_volumes() -> void:
	_audio.set_volumes(_settings.sounds, _settings.music)


# The arrows, Enter and Space are there by default.
func _add_menu_keys() -> void:
	for action: StringName in MENU_KEYS:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = MENU_KEYS[action]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
