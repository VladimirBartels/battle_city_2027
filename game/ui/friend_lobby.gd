class_name FriendLobby
extends Control
## The windows between the main menu and a game with a friend, and the message at its end.

## Both are there and have the same rules. From now on somebody else polls the game.
signal game_ready(game: FriendGame)
## Back to the main menu. `after_message`: the player has just closed a message that came in the middle of a battle.
signal closed(after_message: bool)

const MESSAGES: Dictionary[FriendGame.Ending, String] = {
	FriendGame.Ending.LEFT: "%s has left the game.",
	FriendGame.Ending.LOST: "The connection to %s is lost.",
	FriendGame.Ending.DIFFERENT: "The battles on the two computers are no longer the same, so the game was stopped.",
	FriendGame.Ending.BROKEN: "The connection to %s does not work properly, so the game was stopped.",
	FriendGame.Ending.NO_RELAY: "The server for playing with a friend does not answer. Try again later.",
	FriendGame.Ending.UNKNOWN_CODE: "There is no game with this code. Codes are good for one game only.",
	FriendGame.Ending.FULL: "Two players are already in this game.",
	FriendGame.Ending.BUSY: "Too many attempts. Wait a minute and try again.",
	FriendGame.Ending.OTHER_VERSION: "You and your friend have different versions of the game. Both need the same one.",
}
## Before it is known.
const UNKNOWN_NAME: String = "your friend"

## The game that is being prepared.
var _game: FriendGame = null
var _settings: GameSettings
var _fingerprint: PackedByteArray
var _relay_address: String

@onready var _menu: FriendMenu = $FriendMenu
@onready var _code: FriendCode = $FriendCode
@onready var _join: FriendJoin = $FriendJoin
@onready var _message: MessageWindow = $MessageWindow


func _ready() -> void:
	_menu.create_chosen.connect(_create)
	_menu.join_chosen.connect(_ask_code)
	_menu.back_chosen.connect(go_back)
	_code.cancel_chosen.connect(go_back)
	_join.join_chosen.connect(_enter_room)
	_join.back_chosen.connect(go_back)
	_message.closed.connect(go_back)
	visibility_changed.connect(_on_visibility_changed)


## Once, before everything else.
func set_up(settings: GameSettings, fingerprint: PackedByteArray, relay_address: String) -> void:
	_settings = settings
	_fingerprint = fingerprint
	_relay_address = relay_address


func open() -> void:
	_show_only(_menu)
	_menu.open(_settings.tank_name)


## `game` is over.
func show_ending(game: FriendGame) -> void:
	_log_ending(game)
	_open_message(game)


func _open_message(game: FriendGame) -> void:
	_show_only(_message)
	_message.open(message(game))


## One step towards the main menu, giving up the game that is being prepared.
func go_back() -> void:
	_drop_game()
	if _code.visible or _join.visible:
		open()
		return
	if _menu.visible:
		_settings.tank_name = _menu.tank_name
	closed.emit(_message.visible)


static func message(game: FriendGame) -> String:
	var text: String = MESSAGES[game.ending]
	if not text.contains("%s"):
		return text
	return text % (game.names[1 - game.player_index] if game.has_met else UNKNOWN_NAME)


# Before the text fields, which would only stop typing.
func _input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if visible and key_event != null and key_event.physical_keycode == KEY_ESCAPE and key_event.pressed and not key_event.echo:
		get_viewport().set_input_as_handled()
		# `Esc` was a pause a moment ago, and the message has not been read yet.
		if not _message.is_locked:
			go_back()


func _physics_process(_delta: float) -> void:
	if _game == null:
		return
	_game.poll(GameClock.msec())
	match _game.step:
		FriendGame.Step.WAITING:
			_code.show_code(_game.code)
		FriendGame.Step.GREETING, FriendGame.Step.MEASURING:
			_code.show_connecting()
		FriendGame.Step.PLAYING:
			var game: FriendGame = _game
			_game = null
			game_ready.emit(game)
		FriendGame.Step.ENDED:
			var ended: FriendGame = _game
			_game = null
			_log_ending(ended)
			if _join.visible and ended.ending != FriendGame.Ending.OTHER_VERSION:
				_join.show_problem(message(ended))
			else:
				_open_message(ended)


# The player sees only the message. With `-- --network-log` on the command line the real reason is printed.
func _log_ending(game: FriendGame) -> void:
	if OS.get_cmdline_user_args().has("--network-log"):
		print("Game with a friend: ", game.report())


func _create() -> void:
	_settings.tank_name = _menu.tank_name
	_show_only(_code)
	_code.open()
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	generator.randomize()
	_game = FriendGame.new(
		RelayLink.new(_relay_address), 0, _fingerprint, generator.seed, _settings.level, _settings.game_length, _settings.tank_name
	)


func _ask_code() -> void:
	_settings.tank_name = _menu.tank_name
	_show_only(_join)
	_join.open()


func _enter_room(code: String) -> void:
	_drop_game()
	_game = FriendGame.new(
		RelayLink.new(_relay_address, code), 1, _fingerprint, 0, _settings.level, _settings.game_length, _settings.tank_name
	)


func _drop_game() -> void:
	if _game != null:
		_game.leave()
		_game = null


func _show_only(window: MenuWindow) -> void:
	for other: Control in [_menu, _code, _join, _message]:
		if other != window:
			other.hide()
	show()


# A window of the lobby must not be there when the lobby is opened again.
func _on_visibility_changed() -> void:
	if not visible:
		for window: Control in [_menu, _code, _join, _message]:
			window.hide()
