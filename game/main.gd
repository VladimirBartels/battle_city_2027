extends Node3D
## Connects command sources, the simulation, the view, the sound and the windows, and in a game with a friend the other
## copy of the game.

enum State { MENU, OPENING, BATTLE, PAUSE, OUTCOME }

const PAUSE_KEYS: Array[Key] = [KEY_ESCAPE, KEY_P]
const NEW_GAME_KEY: Key = KEY_R
const MUTE_KEY: Key = KEY_M
## Menus are used with the same keys as the tank. Added to the arrows by physical position, like in `KeyLayout`.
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
## Where the friend is found, unless the command line says `-- --relay=<address>`.
const RELAY_SETTING: String = "battle_city/friend/relay_address"
## For `-- --half=left`: two copies side by side on one computer.
const WINDOW_HALVES: Dictionary[String, WindowLayout.Half] = {
	"left": WindowLayout.Half.LEFT, "right": WindowLayout.Half.RIGHT,
}
## Over the ground, where the name of a tank begins.
const NAME_HEIGHT: float = 1.0

@export var campaign: Campaign
## What all levels of difficulty have in common. In a battle `_level_balance` counts.
@export var balance: Balance
## By `Difficulty.Level`.
@export var levels: Array[Difficulty]
## Tests put their own file here.
@export var settings_path: String = GameSettings.DEFAULT_PATH

## Tests that go on after this scene do not have to wait for it.
@export var exit_delay_msec: int = EXIT_DELAY_MSEC
## Of the relay. Empty: from the command line or the project settings.
@export var relay_address: String = ""

var state: State = State.MENU
## In the menu the first battlefield without tanks, which never ticks.
var simulation: Simulation
## New for every battle. The same seed and input give the same battle.
var battle_seed: int

## All stages of the campaign, loaded at the start. A game may have fewer, see `_stage_count`.
var _stages: Array[Stage] = []
## Of the battle in progress, in `_stages`.
var _stage_index: int = 0
## Ticks until the battle begins.
var _opening_left: int = 0
var _has_focus: bool = true
var _settings: GameSettings
## For the only human at this computer.
var _keyboard: KeyboardSource = KeyboardSource.new()
## For two humans at this computer, in the order of the players.
var _shared_keyboards: Array[KeyboardSource] = [
	KeyboardSource.new(KeyLayout.SHARED[0]), KeyboardSource.new(KeyLayout.SHARED[1]),
]
var _shift_keys: ShiftKeys = ShiftKeys.new()
## For the only human at this device, together with the keyboard. It gets events only on a touch device.
var _touch: TouchSource = TouchSource.new()
var _has_touch: bool = TouchDevice.is_present
## What the places of the interface were last made for on a touch device: the safe area and the size of the view.
var _fitted: Array = []
## Chosen in the main menu and kept for every new game until the next choice there.
var _mode: MainMenu.Mode = MainMenu.Mode.ONE_PLAYER
## Of the game in progress. It comes from the settings when a game is chosen in the main menu, with a friend from the
## creator.
var _level: Difficulty.Level = Difficulty.Level.MEDIUM
## Of the game in progress, one of `Campaign.LENGTHS`. It comes from the same place as the level.
var _game_length: int = Campaign.DEFAULT_LENGTH
## The balance of that level, for everything in a battle. Made anew for every new game.
var _level_balance: Balance
## The game with a friend, null in every other one. What the players choose then counts for both and comes from here.
var _friend: FriendGame = null
var _commands: BattleCommands
## Keys pressed since the last change of the state. Others that are still held must not move the selection.
var _fresh_keys: Dictionary[Key, bool] = {}
## Until this time of the computer the pointer presses nothing.
var _no_clicks_until_msec: int = 0

@onready var _camera: FieldCamera = $Camera
@onready var _view: GameView = $View
@onready var _audio: GameAudio = $Audio
@onready var _hud: Hud = $Hud
@onready var _touch_controls: TouchControls = $TouchControls
@onready var _main_menu: MainMenu = $MainMenu
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _outcome: Outcome = $Outcome
@onready var _ceremony: Ceremony = $Ceremony
@onready var _opening: Opening = $Opening
@onready var _settings_window: SettingsWindow = $SettingsWindow
@onready var _controls_window: ControlsWindow = $ControlsWindow
@onready var _lobby: FriendLobby = $FriendLobby
@onready var _waiting_sign: WaitingSign = $WaitingSign
@onready var _leave_window: LeaveWindow = $LeaveWindow
@onready var _notice: Notice = $Notice


func _ready() -> void:
	WindowLayout.apply(get_window(), WINDOW_HALVES.get(_option("half"), WindowLayout.Half.NONE))
	_add_menu_keys()
	_touch_controls.source = _touch
	if TouchDevice.is_imitated():
		# Buttons know both events for one click. The touch controls only listen to the touch.
		Input.emulate_touch_from_mouse = true
	if settings_path == GameSettings.DEFAULT_PATH and not _option("settings").is_empty():
		settings_path = _option("settings")
	_settings = GameSettings.new(settings_path)
	_settings.changed.connect(_apply_volumes)
	_apply_volumes()
	if not _load_stages():
		set_physics_process(false)
		return
	_main_menu.play_chosen.connect(_start_chosen_game)
	_main_menu.friend_chosen.connect(_open_lobby)
	_main_menu.settings_chosen.connect(_open_settings)
	_main_menu.quit_chosen.connect(get_tree().quit)
	_settings_window.controls_chosen.connect(_open_controls)
	_settings_window.back_chosen.connect(_open_main_menu)
	_controls_window.back_chosen.connect(_close_controls)
	_lobby.set_up(_settings, RulesFingerprint.of(balance, levels, _stages), _find_relay())
	_lobby.game_ready.connect(_join_friend)
	_lobby.closed.connect(_on_lobby_closed)
	_leave_window.leave_chosen.connect(_leave_game)
	_hud.pause_chosen.connect(_ask_pause)
	_pause_menu.continue_chosen.connect(_choose.bind(FriendGame.Choice.CONTINUE))
	_pause_menu.new_game_chosen.connect(_choose.bind(FriendGame.Choice.NEW_GAME))
	_pause_menu.main_menu_chosen.connect(_leave_game)
	_outcome.next_stage_chosen.connect(_choose.bind(FriendGame.Choice.NEXT_STAGE))
	_outcome.stage_again_chosen.connect(_choose.bind(FriendGame.Choice.STAGE_AGAIN))
	_outcome.play_again_chosen.connect(_choose.bind(FriendGame.Choice.NEW_GAME))
	_outcome.main_menu_chosen.connect(_leave_game)
	_ceremony.skipped.connect(_audio.fade_out_fireworks)
	_ceremony.play_again_chosen.connect(_choose.bind(FriendGame.Choice.NEW_GAME))
	_ceremony.main_menu_chosen.connect(_leave_game)
	_show_menu()


# This scene goes only when the game ends. Godot reports sounds that still play at that moment as leaks.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _friend != null:
		_friend.leave()
	_audio.stop()
	OS.delay_msec(exit_delay_msec)


func _notification(what: int) -> void:
	# In the background an app on a phone is PAUSED, and the focus comes back after that.
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_has_focus = false
		_shift_keys.forget()
		_release_keys()
		_update_clock()
		if _friend == null and state == State.BATTLE:
			_pause()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true
		_update_clock()
		_ignore_clicks(FOCUS_CLICK_MSEC)


# Before the windows see it. Buttons react to a touch itself, sliders to the mouse button Godot makes from it.
# Without its press a later release does nothing.
func _input(event: InputEvent) -> void:
	var is_click: bool = event is InputEventMouseButton or event is InputEventScreenTouch
	if is_click and event.is_pressed() and GameClock.msec() < _no_clicks_until_msec:
		get_viewport().set_input_as_handled()
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null:
		return
	_shift_keys.correct(key_event)
	var key: Key = key_event.physical_keycode
	# With a Shift the arrows and Enter are no `ui_*` actions, and a player may still be shooting with it. The lobby needs
	# it for its text fields, a battle for `KeyboardSource`, Tab for the way back.
	var is_in_game_window: bool = state == State.PAUSE or state == State.OUTCOME or _leave_window.visible
	if is_in_game_window and key != KEY_TAB:
		key_event.shift_pressed = false
	if not key_event.pressed:
		_fresh_keys.erase(key)
	elif not key_event.echo:
		_fresh_keys[key] = true
	elif not _fresh_keys.has(key):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if state == State.BATTLE and not _leave_window.visible:
		for keyboard: KeyboardSource in _keyboards():
			keyboard.handle_event(event)
	# The thumbs may take their places during the opening. Nobody asks for commands before the battle.
	if _has_touch and (state == State.BATTLE or state == State.OPENING) and not _leave_window.visible:
		_touch.handle_event(event)
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode
	if key == MUTE_KEY:
		_audio.is_muted = not _audio.is_muted
		_notice.show_text("Sound off" if _audio.is_muted else "Sound on")
	elif key == NEW_GAME_KEY and state == State.OUTCOME and _choice_after_outcome() == FriendGame.Choice.NEW_GAME:
		if not _ceremony.visible or _ceremony.can_choose:
			_choose(FriendGame.Choice.NEW_GAME)
	elif PAUSE_KEYS.has(key):
		if state == State.BATTLE:
			_ask_pause()
		elif state == State.PAUSE and not _pause_menu.is_locked:
			_choose(FriendGame.Choice.CONTINUE)
		elif _settings_window.visible and key == KEY_ESCAPE:
			_open_main_menu()
		elif _controls_window.visible and key == KEY_ESCAPE:
			_close_controls()


func _process(_delta: float) -> void:
	if _has_touch:
		_fit_to_screen()


# After the outcome the ticks go on for the effects and the music that are still due.
func _physics_process(_delta: float) -> void:
	if _friend != null and not _follow_friend():
		return
	if state == State.OPENING and (_has_focus or _friend != null):
		_opening_left -= 1
		if _opening_left <= 0:
			_enter(State.BATTLE)
		return
	if state != State.BATTLE and state != State.OUTCOME:
		return
	if state == State.BATTLE and _friend != null and not _advance_friend():
		return
	simulation.tick(_commands.next_commands())
	_view.refresh()
	_audio.refresh()
	_hud.refresh(simulation)
	if state != State.BATTLE:
		return
	if _friend != null and _friend.needs_check():
		_friend.add_check(_commands.state_hash())
	if simulation.state != Simulation.State.PLAYING:
		if _friend != null:
			_friend.begin_choice([_choice_after_outcome()], _commands.state_hash())
		_enter(State.OUTCOME)
		if simulation.state == Simulation.State.WON and _is_last_stage():
			_open_ceremony()
		else:
			_outcome.open(simulation, _stage_index + 1, _player_names())


# The camera and the battlefield come back in `_enter`.
func _open_ceremony() -> void:
	var own_index: int = -1 if _is_shared() else _own_index()
	var names: Array[String] = _player_names().duplicate()
	if _friend != null:
		names[own_index] = Ceremony.YOU
	elif names.is_empty():
		names = [Ceremony.YOU]
	_view.hide()
	_hud.hide()
	_ceremony.open(_view.theme, simulation.players, names, own_index)
	_update_clock()


func _show_menu() -> void:
	_friend = null
	_enter(State.MENU)
	# Without players there are no tanks, and without ticks no enemies.
	simulation = Simulation.new(_stages[0], balance, RandomNumberGenerator.new(), 0)
	_view.show_simulation(simulation)
	_audio.show_menu()
	_hud.names = []
	_hud.refresh(simulation)
	_open_main_menu()


#region Windows over the empty battlefield

func _open_main_menu() -> void:
	_show_over_menu(_main_menu)
	_main_menu.open()


# Whoever was still shooting when the message came must not start the next game with it.
func _on_lobby_closed(after_message: bool) -> void:
	_open_main_menu()
	if after_message:
		_main_menu.lock()


func _open_settings() -> void:
	_show_over_menu(_settings_window)
	_settings_window.open(_settings)


func _open_controls() -> void:
	_show_over_menu(_controls_window)
	_controls_window.open()


func _close_controls() -> void:
	_show_over_menu(_settings_window)
	_settings_window.reopen()


func _open_lobby() -> void:
	_show_over_menu(_lobby)
	_lobby.open()


# A double click must not press what lies under it in the next window.
func _show_over_menu(window: Control) -> void:
	for other: Control in [_main_menu, _settings_window, _controls_window, _lobby]:
		if other != window:
			other.hide()
	_ignore_clicks(MENU_CLICK_MSEC)


#endregion
#region A game with a friend

# Both are there. The first thing that comes from the game is the choice of a new game.
func _join_friend(game: FriendGame) -> void:
	_friend = game
	_mode = MainMenu.Mode.ONE_PLAYER
	_level = game.level
	_game_length = game.game_length
	if game.is_slow():
		_notice.show_text("Slow connection: tanks react %.1f s late" % (game.delay / float(Engine.physics_ticks_per_second)))


# Returns whether the game goes on in this tick.
func _follow_friend() -> bool:
	_friend.holds_choice = _ceremony.is_running
	_friend.poll(GameClock.msec())
	if _ceremony.is_running:
		# Whatever the friend has chosen, and even if the friend is gone: it is told afterwards.
		return true
	if _friend.step == FriendGame.Step.ENDED:
		var ended: FriendGame = _friend
		_show_menu()
		_show_over_menu(_lobby)
		_lobby.show_ending(ended)
		return false
	var choice: FriendGame.Choice = _friend.take_decision()
	if choice != FriendGame.Choice.NONE:
		_apply(choice)
	_show_waiting(_friend.is_waiting_long())
	return true


# Returns whether there is a tick to play.
func _advance_friend() -> bool:
	match _friend.advance(_human_source()):
		FriendGame.Turn.TICK:
			return true
		FriendGame.Turn.PAUSE:
			_friend.begin_choice([FriendGame.Choice.CONTINUE, FriendGame.Choice.NEW_GAME], _commands.state_hash())
			_pause()
			if not _friend.has_paused:
				_pause_menu.lock()
	return false


# A short wait is only a picture that stands still. In a longer one everything stands, and a sign says why.
func _show_waiting(is_waiting: bool) -> void:
	var sign_of_waiting: WaitingSign = _ceremony.waiting_sign if _ceremony.visible else _waiting_sign
	if is_waiting == sign_of_waiting.visible:
		return
	if is_waiting:
		sign_of_waiting.show_for(_friend.names[1 - _friend.player_index], state == State.BATTLE)
	else:
		sign_of_waiting.hide()
		_leave_window.hide()
	_audio.is_held = is_waiting and state == State.BATTLE
	_update_clock()


func _find_relay() -> String:
	if not relay_address.is_empty():
		return relay_address
	var option: String = _option("relay")
	return option if not option.is_empty() else ProjectSettings.get_setting(RELAY_SETTING, "") as String

#endregion

# What a player chooses in a window. With a friend it counts when both have it.
func _choose(choice: FriendGame.Choice) -> void:
	if _friend != null:
		_friend.choose(choice)
	else:
		_apply(choice)


func _apply(choice: FriendGame.Choice) -> void:
	match choice:
		FriendGame.Choice.CONTINUE:
			_resume()
		FriendGame.Choice.NEXT_STAGE:
			_start_next_stage()
		FriendGame.Choice.STAGE_AGAIN:
			_open_stage(_stage_index, simulation.progress_again(), simulation.base_lives)
		FriendGame.Choice.NEW_GAME:
			_start_game()


# Without the friend there is no next tick and so no pause. Leaving is possible instead.
func _ask_pause() -> void:
	if _waiting_sign.visible:
		if _leave_window.visible:
			_leave_window.hide()
		else:
			_release_keys()
			_leave_window.open(_friend.names[1 - _friend.player_index])
	elif _friend != null:
		_friend.ask_pause()
	else:
		_pause()


func _leave_game() -> void:
	if _friend != null:
		_friend.leave()
	_show_menu()


func _start_chosen_game(mode: MainMenu.Mode) -> void:
	_mode = mode
	_level = _settings.level
	_game_length = _settings.game_length
	_start_game()


# With the same players, on the same level and as long as before.
func _start_game() -> void:
	_level_balance = levels[_level].make_balance(balance)
	_open_stage(0, [])


func _start_next_stage() -> void:
	_open_stage(_stage_index + 1, simulation.progress(), simulation.base_lives)


# The new battle is complete, but its ticks begin only after the opening. `base_lives` as in `Simulation`.
func _open_stage(index: int, carried: Array[PlayerProgress], base_lives: int = 0) -> void:
	_stage_index = index
	_opening_left = roundi(OPENING_SECONDS * Engine.physics_ticks_per_second)
	_enter(State.OPENING)
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	if _friend != null:
		_friend.begin_battle()
		generator.seed = _friend.next_battle_seed()
	else:
		generator.randomize()
	battle_seed = generator.seed
	var bonus_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	bonus_generator.seed = battle_seed + 1
	simulation = Simulation.new(_stages[index], _level_balance, bonus_generator, _player_count(), carried, base_lives)
	_commands = BattleCommands.new(simulation, _make_sources(), _level_balance.enemy_behavior, generator)
	_view.show_simulation(simulation)
	var sound_generator: RandomNumberGenerator = RandomNumberGenerator.new()
	sound_generator.seed = battle_seed + 2
	_audio.show_simulation(simulation, sound_generator, _is_last_stage())
	_hud.names = _player_names()
	_hud.stage_number = index + 1
	_hud.own_indices = _own_indices()
	_hud.refresh(simulation)
	var name_places: Array[Vector3] = []
	for player: Player in simulation.players:
		name_places.append(GameView.to_world(player.spawn + Vector2i.ONE * Field.HALF_TILE, NAME_HEIGHT))
	_opening.open(index + 1, _stage_count(), _level, _tank_names(), name_places)


# In the order of `Simulation.players`. A player alone has no name.
func _player_names() -> Array[String]:
	if _friend != null:
		return _friend.names
	match _mode:
		MainMenu.Mode.TWO_PLAYERS:
			return Outcome.SHARED_NAMES
		MainMenu.Mode.WITH_COMPUTER:
			return Outcome.NAMES
	return []


# Over the tanks in the opening. Only in a game with a friend.
func _tank_names() -> Array[String]:
	if _friend != null:
		return _friend.names
	return []


# In `Simulation.players`. Two players at this computer have no such index.
func _own_index() -> int:
	return _friend.player_index if _friend != null else 0


# Whether two humans play at this computer.
func _is_shared() -> bool:
	return _mode == MainMenu.Mode.TWO_PLAYERS


# In `Simulation.players`: all who play at this computer.
func _own_indices() -> Array[int]:
	if _is_shared():
		return [0, 1]
	return [_own_index()]


# All of them hear all keys. `_make_sources` decides which of them drive a tank.
func _keyboards() -> Array[KeyboardSource]:
	return [_keyboard, _shared_keyboards[0], _shared_keyboards[1]]


func _release_keys() -> void:
	for keyboard: KeyboardSource in _keyboards():
		keyboard.release_all()
	_touch.release_all()


func _player_count() -> int:
	return 1 if _mode == MainMenu.Mode.ONE_PLAYER and _friend == null else 2


# One per player, in the order of `Simulation.players`. Nothing else knows who plays.
func _make_sources() -> Array[CommandSource]:
	if _friend != null:
		return [_friend.sources[0], _friend.sources[1]]
	if _is_shared():
		return [_shared_keyboards[0], _shared_keyboards[1]]
	var sources: Array[CommandSource] = [_human_source()]
	if _mode == MainMenu.Mode.WITH_COMPUTER:
		var generator: RandomNumberGenerator = RandomNumberGenerator.new()
		generator.seed = battle_seed + 3
		sources.append(PartnerSource.new(simulation, 1, _level_balance.partner_behavior, generator))
	return sources


# The only human at this device, also in a game with a friend.
func _human_source() -> CommandSource:
	return CombinedSource.new([_touch, _keyboard]) if _has_touch else _keyboard


# After a victory, unless it was the last stage.
func _has_next_stage() -> bool:
	return simulation.state == Simulation.State.WON and not _is_last_stage()


# The only thing to choose then besides leaving.
func _choice_after_outcome() -> FriendGame.Choice:
	if simulation.state == Simulation.State.BASE_LOST:
		return FriendGame.Choice.STAGE_AGAIN
	return FriendGame.Choice.NEXT_STAGE if _has_next_stage() else FriendGame.Choice.NEW_GAME


func _is_last_stage() -> bool:
	return _stage_index + 1 == _stage_count()


# Of the game in progress.
func _stage_count() -> int:
	return mini(_game_length, _stages.size())


func _pause() -> void:
	_enter(State.PAUSE)
	_audio.pause()
	_pause_menu.open(_stage_index + 1)


func _resume() -> void:
	if _friend != null:
		_friend.begin_battle()
	_enter(State.BATTLE)
	_audio.resume()


# Closes all windows. Keys held at this moment count for nothing until they are pressed again. So do fingers, except when
# the opening gives way to the battle.
func _enter(new_state: State) -> void:
	var is_battle_after_opening: bool = state == State.OPENING and new_state == State.BATTLE
	state = new_state
	if is_battle_after_opening:
		_touch.forget_tap()
	else:
		_release_keys()
	_fresh_keys.clear()
	_no_clicks_until_msec = 0
	_waiting_sign.hide()
	_audio.is_held = false
	_audio.plays_without_focus = _friend != null
	_camera.make_current()
	_view.show()
	_hud.visible = state != State.MENU
	_hud.can_pause = state == State.BATTLE
	_touch.steering = _settings.steering
	_touch_controls.visible = _has_touch and (state == State.BATTLE or state == State.OPENING)
	for window: Control in [
		_main_menu, _settings_window, _controls_window, _lobby, _pause_menu, _outcome, _ceremony, _opening, _leave_window,
	]:
		window.hide()
	_update_clock()


# Stops animations and the `TIME` of shaders. Ticks do not depend on it, `_physics_process` skips them.
# On macOS the focus can change before `_ready`, when the nodes of the scene are not known yet. `_enter` sets the clock later.
func _update_clock() -> void:
	if not is_node_ready():
		return
	var is_waiting: bool = state == State.PAUSE or (state == State.BATTLE and _waiting_sign.visible)
	if (state == State.OPENING or _ceremony.visible) and not _has_focus and _friend == null:
		is_waiting = true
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


# On a touch device: keeps the interface clear of the notch and the rounded corners, and the touch controls clear of the
# field. Looks every time, because the system does not tell when a phone is turned over from one landscape to the other.
func _fit_to_screen() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var area: Rect2 = SafeArea.of(self)
	if _fitted == [area, view]:
		return
	_fitted = [area, view]
	var sides: Vector2 = _camera.frame_sides()
	_touch.layout = TouchLayout.new(view, area, sides.x, sides.y)
	_hud.fit(area, view, _touch.layout.text_inset)
	_main_menu.fit(area, view)
	for window: Control in [_notice, _waiting_sign]:
		SafeArea.fit(window, area, view)


func _ignore_clicks(msec: int) -> void:
	_no_clicks_until_msec = maxi(_no_clicks_until_msec, GameClock.msec() + msec)


func _apply_volumes() -> void:
	_audio.set_volumes(_settings.sounds, _settings.music)


# The arrows, Enter and Space are there by default.
func _add_menu_keys() -> void:
	for action: StringName in MENU_KEYS:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = MENU_KEYS[action]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


# Given to the game after `--` on the command line, like `-- --relay=ws://127.0.0.1:8765`. Empty without it.
static func _option(name: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name):
			return argument.trim_prefix("--%s=" % name)
	return ""
