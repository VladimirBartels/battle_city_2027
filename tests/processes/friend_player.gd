extends SceneTree
## One of two copies of the whole game that play the campaign with each other, driven by a bot and as fast as the
## connection allows. Started by tools/test_two_copies.sh, which compares what both of them print.
##
## Options after `--`: --relay=<address>, --code-file=<path>, --join (otherwise it creates the game), --seconds=<most>,
## --real-time (60 ticks per second), --wins=<stages to win before it leaves, default the whole campaign>.

const Main: GDScript = preload("res://game/main.gd")
const BotSource: GDScript = preload("res://tests/support/bot_source.gd")
const LIVES: int = 60
## Ticks per frame of the engine at most.
const STEPS: int = 20


## Plays for the player of this copy in whatever battle is on.
class BotKeyboard:
	extends KeyboardSource
	var main: Main
	var index: int = 0
	var _bot: CommandSource
	var _battle: Simulation


	func next_command() -> TankCommand:
		if _battle != main.simulation:
			_battle = main.simulation
			_bot = BotSource.new(_battle, index)
		return _bot.next_command()


var _main: Main
var _code_file: String
var _joins: bool = false
var _wins_wanted: int = 0
var _wins: int = 0
var _losses: int = 0
var _pauses: int = 0
var _is_real_time: bool = false
var _seconds: int = 600
## Of the hashes of all ticks.
var _digest: int = 0
var _ticks: int = 0
var _calls: int = 0
var _last_state: Main.State = Main.State.MENU
var _leave_msec: int = 0
var _was_playing: bool = false


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--code-file="):
			_code_file = argument.trim_prefix("--code-file=")
		elif argument == "--join":
			_joins = true
		elif argument == "--real-time":
			_is_real_time = true
		elif argument.begins_with("--seconds="):
			_seconds = argument.trim_prefix("--seconds=").to_int()
		elif argument.begins_with("--wins="):
			_wins_wanted = argument.trim_prefix("--wins=").to_int()
	_start.call_deferred()


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_main.settings_path = "user://friend_%s.cfg" % ("join" if _joins else "create")
	# The same on both sides, otherwise there is no game.
	_main.balance = _main.balance.duplicate()
	_main.balance.start_lives = LIVES
	if _wins_wanted == 0:
		_wins_wanted = _main.campaign.stage_paths.size()
	root.add_child(_main)
	_main.set_physics_process(false)
	var bot: BotKeyboard = BotKeyboard.new()
	bot.main = _main
	bot.index = 1 if _joins else 0
	_main.set("_keyboard", bot)
	_main.call("_open_lobby")
	(_lobby("FriendMenu/Center/Plate/Items/" + ("Join" if _joins else "Create")) as Button).pressed.emit()


func _process(_delta: float) -> bool:
	if _main == null:
		return false
	if Time.get_ticks_msec() > _seconds * 1000:
		print("Out of time in state %d" % _main.state)
		quit(1)
		return false
	for step: int in 1 if _is_real_time else STEPS:
		_step()
		if _main.state == Main.State.MENU and _was_playing:
			_finish()
			return false
	if _main.state == Main.State.MENU:
		_find_each_other()
	return false


func _step() -> void:
	var battle: Simulation = _main.simulation
	var friend: FriendGame = _main.get("_friend")
	var tick: int = friend.get("_tick") if friend != null else -1
	_main.call("_physics_process", 1.0 / 60.0)
	if friend == null:
		return
	_was_playing = true
	_calls += 1
	if battle == _main.simulation and _main.state != Main.State.MENU and (friend.get("_tick") as int) > tick:
		_ticks += 1
		_digest = hash([_digest, (_main.get("_commands") as BattleCommands).state_hash()])
	if _main.state == Main.State.OPENING:
		_main.set("_opening_left", 1)
	if _leave_msec > 0 and Time.get_ticks_msec() > _leave_msec:
		_main.call("_leave_game")
	if _main.state != _last_state:
		_last_state = _main.state
		_react()
	# One of the two pauses now and then, the other one goes on.
	if _joins and _main.state == Main.State.BATTLE and _ticks % 3000 == 2999:
		_main.call("_ask_pause")


func _react() -> void:
	if _main.state == Main.State.PAUSE:
		_pauses += 1
		if not _joins:
			_main.call("_choose", FriendGame.Choice.CONTINUE)
	elif _main.state == Main.State.OUTCOME:
		var is_won: bool = _main.simulation.state == Simulation.State.WON
		_wins += 1 if is_won else 0
		_losses += 0 if is_won else 1
		print("battle over: stage %d, won %s, tick %d, digest %d" % [_main.get("_stage_index"), is_won, _ticks, _digest])
		if is_won and _wins_wanted <= (_main.get("_stage_index") as int) + 1:
			# Like a human, who cannot leave in the first second: the other copy may still be on its way to the end.
			if not _joins:
				_leave_msec = Time.get_ticks_msec() + 1000
		elif _joins == (_ticks % 2 == 0):
			_main.call("_choose", FriendGame.Choice.NEXT_STAGE if _main.call("_has_next_stage") else FriendGame.Choice.NEW_GAME)


func _finish() -> void:
	print("played: %d wins, %d losses, %d pauses, %d ticks, digest %d" % [_wins, _losses, _pauses, _ticks, _digest])
	print("# %d ms, %d calls" % [Time.get_ticks_msec(), _calls])
	if _joins:
		print("# message: ", (_lobby("MessageWindow/Center/Plate/Items/Text") as Label).text)
	_main.queue_free()
	_main = null
	# The last words are still on their way.
	await create_timer(0.5).timeout
	quit(0 if _wins > 0 else 1)


## The code goes from one to the other through a file.
func _find_each_other() -> void:
	if _joins:
		if FileAccess.file_exists(_code_file) and (_main.get_node("FriendLobby") as FriendLobby).get("_game") == null:
			var code: String = FileAccess.get_file_as_string(_code_file)
			if RoomCode.is_complete(code):
				(_lobby("FriendJoin") as FriendJoin).join_chosen.emit(code)
	elif not FileAccess.file_exists(_code_file):
		var code: String = (_lobby("FriendCode/Center/Plate/Items/Code") as Label).text
		if RoomCode.is_complete(code):
			var file: FileAccess = FileAccess.open(_code_file, FileAccess.WRITE)
			file.store_string(code)
			file.close()


func _lobby(path: String) -> Node:
	return _main.get_node("FriendLobby/" + path)
